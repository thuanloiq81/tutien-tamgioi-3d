extends Node

# ==============================================================================
# WORLD STATE RELAY — Node con /root/NetworkManager/WorldStateRelay
# Bảo vệ bền vững dữ liệu toàn Server qua cả Ổ Đĩa cục bộ + Firebase Firestore
# để khi Server Render ngủ/restart KHÔNG mất:
#   1. Nhà Đấu Giá (Danh sách đang treo, doanh thu chờ nhận, vật phẩm chờ nhận)
#   2. Bảng Xếp Hạng Top 100 Đấu Pháp Đài (Phân thân các Đạo Hữu chiếm giữ)
# Tự động đẩy bản chuẩn từ Server xuống Client ngay khi người chơi đăng nhập!
# ==============================================================================

const LOCAL_STATE_FILE: String = "user://server_world_state.json"
const FIRESTORE_WORLD_DOC_ID: String = "_server_world_state"
const MAX_SERVER_PLAYER_LISTINGS: int = 120
const AUCTION_TAX_RATE: float = 0.08
const SETTLE_INTERVAL_SEC: float = 10.0

var state_revision: int = 0
var updated_at: int = 0
var auction_listings: Array[Dictionary] = []
var auction_pending_revenues: Dictionary = {} # { "player_name": int }
var auction_pending_items: Dictionary = {}    # { "player_name": Array[Dictionary] }
var pvp_top100_records: Dictionary = {}       # { "1".."100": Dictionary }

var _settle_accum: float = 0.0
var _fs_in_flight: bool = false
var _fs_pending_payload: Dictionary = {}
var _has_pending_fs: bool = false
var _server_rl_ms: Dictionary = {} # "peer_id:action" -> last_msec
var _closed_listing_ids: Dictionary = {} # listing_id -> unix_time (chống double-buy cùng 1 đơn đã bán/hủy)

func _nm() -> Node:
	return get_parent()

func _is_server_mode() -> bool:
	var nm := _nm()
	return nm != null and nm.get("is_server") == true

func _is_online_client() -> bool:
	var nm := _nm()
	return nm != null and nm.has_method("is_online_connected") and bool(nm.call("is_online_connected")) and nm.get("is_server") != true

func _allow_rl(peer_id: int, action: String, min_ms: int) -> bool:
	var key: String = "%d:%s" % [peer_id, action]
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_server_rl_ms.get(key, -999999))
	if now_ms - prev_ms < min_ms:
		return false
	_server_rl_ms[key] = now_ms
	return true

func _process(delta: float) -> void:
	if not _is_server_mode():
		return
	_settle_accum += delta
	if _settle_accum >= SETTLE_INTERVAL_SEC:
		_settle_accum = 0.0
		if settle_server_expired_auctions():
			persist_world_state(true)
			broadcast_world_state_to_all_peers()

# ==============================================================================
# 1. KHỞI TẠO & LƯU / NẠP BỀN VỮNG (DISK + FIREBASE FIRESTORE)
# ==============================================================================
func on_server_started() -> void:
	load_world_state_from_disk()
	var settled_local: bool = settle_server_expired_auctions()
	if settled_local:
		save_world_state_to_disk()
	var nm := _nm()
	if nm and nm.has_method("_is_firestore_enabled") and bool(nm.call("_is_firestore_enabled")):
		_firestore_load_world_state()

func export_world_state_dict() -> Dictionary:
	return {
		"state_revision": state_revision,
		"updated_at": updated_at,
		"auction": {
			"listings": auction_listings.duplicate(true),
			"pending_revenues": auction_pending_revenues.duplicate(true),
			"pending_items": auction_pending_items.duplicate(true)
		},
		"pvp_top100": pvp_top100_records.duplicate(true)
	}

func import_world_state_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	state_revision = maxi(0, int(data.get("state_revision", 0)))
	updated_at = maxi(0, int(data.get("updated_at", 0)))

	auction_listings.clear()
	auction_pending_revenues.clear()
	auction_pending_items.clear()
	var auc = data.get("auction", {})
	if auc is Dictionary:
		var raw_list = auc.get("listings", [])
		if raw_list is Array:
			for raw_l in raw_list:
				if raw_l is Dictionary:
					var ld: Dictionary = (raw_l as Dictionary).duplicate(true)
					if ld.get("item") is Dictionary:
						ld["item"] = VatPham.normalize_equipment_item(ld["item"])
					auction_listings.append(ld)
					if auction_listings.size() >= MAX_SERVER_PLAYER_LISTINGS:
						break
		var raw_rev = auc.get("pending_revenues", {})
		if raw_rev is Dictionary:
			for k in (raw_rev as Dictionary).keys():
				var amt: int = maxi(0, int(raw_rev[k]))
				if amt > 0:
					auction_pending_revenues[str(k)] = amt
		var raw_pi = auc.get("pending_items", {})
		if raw_pi is Dictionary:
			for k in (raw_pi as Dictionary).keys():
				var arr = raw_pi[k]
				if arr is Array and not (arr as Array).is_empty():
					var clean_arr: Array = []
					for it in arr:
						if it is Dictionary:
							clean_arr.append(VatPham.normalize_equipment_item(it))
					if not clean_arr.is_empty():
						auction_pending_items[str(k)] = clean_arr

	pvp_top100_records.clear()
	var raw_pvp = data.get("pvp_top100", {})
	if raw_pvp is Dictionary:
		for k in (raw_pvp as Dictionary).keys():
			var rk: int = int(str(k))
			var rec = raw_pvp[k]
			if rk >= 1 and rk <= 100 and rec is Dictionary:
				pvp_top100_records[str(rk)] = (rec as Dictionary).duplicate(true)

func save_world_state_to_disk(custom_path: String = LOCAL_STATE_FILE) -> bool:
	var f := FileAccess.open(custom_path, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(export_world_state_dict(), "\t"))
	f.close()
	return true

func load_world_state_from_disk(custom_path: String = LOCAL_STATE_FILE) -> bool:
	if not FileAccess.file_exists(custom_path):
		return false
	var f := FileAccess.open(custom_path, FileAccess.READ)
	if not f:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		import_world_state_dict(parsed)
		return true
	return false

func persist_world_state(sync_cloud: bool = true) -> void:
	state_revision += 1
	updated_at = int(Time.get_unix_time_from_system())
	save_world_state_to_disk()
	if sync_cloud:
		var nm := _nm()
		if nm and nm.has_method("_is_firestore_enabled") and bool(nm.call("_is_firestore_enabled")):
			_firestore_save_world_state(export_world_state_dict())

func _firestore_world_url() -> String:
	var nm := _nm()
	if nm and nm.has_method("_firestore_doc_url"):
		return str(nm.call("_firestore_doc_url", FIRESTORE_WORLD_DOC_ID))
	return ""

func _firestore_load_world_state() -> void:
	var url: String = _firestore_world_url()
	if url.is_empty():
		return
	var http := HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	var err := http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		return
	var res: Array = await http.request_completed
	http.queue_free()
	var result_code: int = int(res[0])
	var http_code: int = int(res[1])
	var body_txt: String = (res[3] as PackedByteArray).get_string_from_utf8()
	if result_code != HTTPRequest.RESULT_SUCCESS or http_code != 200:
		if http_code == 404:
			print("[WORLD_STATE] Chưa có bản lưu thế giới trên Firestore — sẽ khởi tạo khi có giao dịch đầu tiên.")
		else:
			push_warning("[WORLD_STATE] Không tải được trạng thái từ Firestore (res=%d HTTP %d)" % [result_code, http_code])
		return
	var parsed = JSON.parse_string(body_txt)
	if not (parsed is Dictionary):
		return
	var fields: Dictionary = parsed.get("fields", {})
	var json_str: String = str((fields.get("world_json", {}) as Dictionary).get("stringValue", ""))
	if json_str.is_empty():
		return
	var cloud_state = JSON.parse_string(json_str)
	if not (cloud_state is Dictionary):
		return
	var cloud_rev: int = int(cloud_state.get("state_revision", 0))
	var cloud_upd: int = int(cloud_state.get("updated_at", 0))
	if cloud_rev > state_revision or (cloud_rev == state_revision and cloud_upd >= updated_at) or (auction_listings.is_empty() and pvp_top100_records.is_empty()):
		import_world_state_dict(cloud_state)
		var settled := settle_server_expired_auctions()
		save_world_state_to_disk()
		if settled:
			_firestore_save_world_state(export_world_state_dict())
		print("[WORLD_STATE] Đã khôi phục dữ liệu từ Firestore (rev=%d · %d đơn Đấu Giá · %d Hạng Top 100)." % [
			state_revision, auction_listings.size(), pvp_top100_records.size()
		])
		broadcast_world_state_to_all_peers()

func _firestore_save_world_state(state_dict: Dictionary, retry_left: int = 2) -> void:
	var url: String = _firestore_world_url()
	if url.is_empty():
		return
	if _fs_in_flight:
		_fs_pending_payload = state_dict.duplicate(true)
		_has_pending_fs = true
		return
	_fs_in_flight = true
	var payload: Dictionary = {
		"fields": {
			"doc_type": {"stringValue": "server_world_state"},
			"state_revision": {"integerValue": str(int(state_dict.get("state_revision", 0)))},
			"updated_at": {"integerValue": str(int(state_dict.get("updated_at", 0)))},
			"world_json": {"stringValue": JSON.stringify(state_dict)}
		}
	}
	var http := HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	var sent_copy: Dictionary = state_dict.duplicate(true)
	http.request_completed.connect(func(res_code: int, code: int, _h: PackedStringArray, b: PackedByteArray):
		http.queue_free()
		_fs_in_flight = false
		var failed: bool = (res_code != HTTPRequest.RESULT_SUCCESS or code >= 400)
		if failed:
			push_warning("[WORLD_STATE] Lưu Firestore thất bại (res=%d HTTP %d): %s" % [res_code, code, b.get_string_from_utf8().substr(0, 160)])
			if retry_left > 0 and not _has_pending_fs:
				get_tree().create_timer(1.5).timeout.connect(func():
					_firestore_save_world_state(sent_copy, retry_left - 1)
				, CONNECT_ONE_SHOT)
				return
		if _has_pending_fs:
			var next_p: Dictionary = _fs_pending_payload
			_fs_pending_payload = {}
			_has_pending_fs = false
			_firestore_save_world_state(next_p, 2)
	, CONNECT_ONE_SHOT)
	var err := http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_PATCH, JSON.stringify(payload))
	if err != OK:
		http.queue_free()
		_fs_in_flight = false

# ==============================================================================
# 2. XỬ LÝ AUTHORITATIVE SÀN ĐẤU GIÁ TRÊN SERVER (CHỐNG MẤT ĐƠN / DOUBLE-BUY)
# ==============================================================================
func _mark_listing_closed(lid: String, ts: int) -> void:
	if _closed_listing_ids.size() > 250:
		var ks := _closed_listing_ids.keys()
		for i in range(mini(64, ks.size())):
			_closed_listing_ids.erase(ks[i])
	_closed_listing_ids[lid] = ts

func _queue_server_pending_item(owner_name: String, item: Dictionary) -> void:
	var clean_owner: String = owner_name.strip_edges()
	if clean_owner.is_empty() or item.is_empty():
		return
	if not auction_pending_items.has(clean_owner) or not (auction_pending_items[clean_owner] is Array):
		auction_pending_items[clean_owner] = []
	(auction_pending_items[clean_owner] as Array).append(item.duplicate(true))

func settle_server_expired_auctions(now_override: int = -1) -> bool:
	var now: int = now_override if now_override > 0 else int(Time.get_unix_time_from_system())
	var changed: bool = false
	for i in range(auction_listings.size() - 1, -1, -1):
		var l: Dictionary = auction_listings[i]
		var end_t: int = int(l.get("end_time", 0))
		if end_t <= 0 or now < end_t:
			continue
		var winner: String = str(l.get("current_bidder", "")).strip_edges()
		var win_bid: int = maxi(0, int(l.get("current_bid", 0)))
		var seller: String = str(l.get("seller", "")).strip_edges()
		var item: Dictionary = l.get("item", {}).duplicate(true) if l.get("item") is Dictionary else {}
		if winner.is_empty():
			if bool(l.get("seller_is_player", true)) and not seller.is_empty() and not item.is_empty():
				_queue_server_pending_item(seller, item)
		else:
			if bool(l.get("seller_is_player", true)) and not seller.is_empty() and win_bid > 0:
				var tax: int = int(ceil(float(win_bid) * AUCTION_TAX_RATE))
				var payout: int = maxi(1, win_bid - tax)
				auction_pending_revenues[seller] = int(auction_pending_revenues.get(seller, 0)) + payout
			if not item.is_empty():
				_queue_server_pending_item(winner, item)
		auction_listings.remove_at(i)
		changed = true
	return changed

## Xử lý sự kiện Đấu Giá gửi từ Client lên Server. Trả về true nếu hợp lệ để broadcast tới các peer khác.
func handle_server_auction_event(real_name: String, action: String, clean_payload: Dictionary) -> bool:
	var lid: String = str(clean_payload.get("id", "")).strip_edges()
	var now: int = int(Time.get_unix_time_from_system())

	if action in ["create", "list"]:
		var raw_l = clean_payload.get("listing", {})
		if not (raw_l is Dictionary) or (raw_l as Dictionary).is_empty():
			return false
		var listing: Dictionary = (raw_l as Dictionary).duplicate(true)
		var new_id: String = str(listing.get("id", "")).strip_edges()
		if new_id.is_empty():
			new_id = "auc_%d_%d" % [now, randi() % 99999]
			listing["id"] = new_id
		for ex in auction_listings:
			if str(ex.get("id", "")) == new_id:
				return false
		if auction_listings.size() >= MAX_SERVER_PLAYER_LISTINGS:
			return false
		listing["seller"] = real_name
		listing["seller_is_player"] = true
		if listing.get("item") is Dictionary:
			listing["item"] = VatPham.normalize_equipment_item(listing["item"])
		if int(listing.get("end_time", 0)) <= now:
			listing["end_time"] = now + 3600
		clean_payload["listing"] = listing
		auction_listings.insert(0, listing)
		persist_world_state(true)
		return true

	elif action == "bid" and not lid.is_empty():
		var amount: int = maxi(1, int(clean_payload.get("amount", 0)))
		for l in auction_listings:
			if str(l.get("id", "")) == lid:
				if str(l.get("seller", "")) == real_name:
					return false
				var end_t: int = int(l.get("end_time", 0))
				if end_t > 0 and now >= end_t:
					return false
				var prev_bidder: String = str(l.get("current_bidder", "")).strip_edges()
				var prev_bid: int = int(l.get("current_bid", 0))
				if not prev_bidder.is_empty() and amount <= prev_bid:
					return false
				if not prev_bidder.is_empty() and prev_bid > 0:
					auction_pending_revenues[prev_bidder] = int(auction_pending_revenues.get(prev_bidder, 0)) + prev_bid
				l["current_bid"] = amount
				l["current_bidder"] = real_name
				l["bid_count"] = int(l.get("bid_count", 0)) + 1
				if end_t > 0 and (end_t - now) < 120:
					l["end_time"] = end_t + 120
				persist_world_state(true)
				return true
		return false

	elif action == "buyout" and not lid.is_empty():
		if _closed_listing_ids.has(lid):
			return false
		for i in range(auction_listings.size() - 1, -1, -1):
			var l: Dictionary = auction_listings[i]
			if str(l.get("id", "")) == lid:
				var seller: String = str(l.get("seller", "")).strip_edges()
				if seller == real_name:
					return false
				var total_price: int = maxi(1, int(l.get("buyout_price", l.get("current_bid", 1))))
				var prev_bidder: String = str(l.get("current_bidder", "")).strip_edges()
				var prev_bid: int = int(l.get("current_bid", 0))
				if not prev_bidder.is_empty() and prev_bid > 0:
					auction_pending_revenues[prev_bidder] = int(auction_pending_revenues.get(prev_bidder, 0)) + prev_bid
				if bool(l.get("seller_is_player", true)) and not seller.is_empty():
					var tax: int = int(ceil(float(total_price) * AUCTION_TAX_RATE))
					var payout: int = maxi(1, total_price - tax)
					auction_pending_revenues[seller] = int(auction_pending_revenues.get(seller, 0)) + payout
				auction_listings.remove_at(i)
				_mark_listing_closed(lid, now)
				persist_world_state(true)
				return true
		# Nếu là đơn NPC (không nằm trong auction_listings người chơi), vẫn cho phép broadcast bình thường
		return true

	elif action == "cancel" and not lid.is_empty():
		for i in range(auction_listings.size() - 1, -1, -1):
			var l: Dictionary = auction_listings[i]
			if str(l.get("id", "")) == lid:
				if str(l.get("seller", "")) != real_name:
					return false
				if not str(l.get("current_bidder", "")).strip_edges().is_empty():
					return false
				auction_listings.remove_at(i)
				_mark_listing_closed(lid, now)
				persist_world_state(true)
				return true
		return false

	elif action == "claim":
		var claimed_lt: int = maxi(0, int(clean_payload.get("claimed_lt", 0)))
		var claimed_cnt: int = maxi(0, int(clean_payload.get("claimed_items", 0)))
		var dirty: bool = false
		if claimed_lt > 0 and auction_pending_revenues.has(real_name):
			var cur_r: int = int(auction_pending_revenues.get(real_name, 0))
			var left_r: int = maxi(0, cur_r - claimed_lt)
			if left_r <= 0:
				auction_pending_revenues.erase(real_name)
			else:
				auction_pending_revenues[real_name] = left_r
			dirty = true
		if claimed_cnt > 0 and auction_pending_items.has(real_name):
			var arr: Array = auction_pending_items[real_name] if auction_pending_items[real_name] is Array else []
			var cut: int = mini(claimed_cnt, arr.size())
			for _c in range(cut):
				arr.pop_front()
			if arr.is_empty():
				auction_pending_items.erase(real_name)
			else:
				auction_pending_items[real_name] = arr
			dirty = true
		if dirty:
			persist_world_state(true)
		return false # claim chỉ cập nhật Server, không cần broadcast tới người khác

	return false

# ==============================================================================
# 3. ĐỒNG BỘ BẢNG XẾP HẠNG TOP 100 LÔI ĐÀI TOÀN SERVER
# ==============================================================================
func send_pvp_top100_occupation(rank_num: int, snapshot: Dictionary) -> bool:
	if not _is_online_client():
		return false
	var r: int = clampi(rank_num, 1, 100)
	rpc_id(1, "rpc_server_pvp_top100_update", r, snapshot)
	return true

func sanitize_pvp_snapshot(rank_num: int, real_name: String, raw_snap: Dictionary) -> Dictionary:
	var r: int = clampi(rank_num, 1, 100)
	var r_idx: int = clampi(int(raw_snap.get("realm_index", 0)), 0, 13)
	var sub_l: int = clampi(int(raw_snap.get("sub_layer", 1)), 1, 9)
	var cls: String = str(raw_snap.get("class", "Kiếm Tu")).strip_edges().substr(0, 24)
	var char_cls: String = str(raw_snap.get("character_class", cls)).strip_edges().substr(0, 32)
	var m_path: String = str(raw_snap.get("model_path", "")).strip_edges().substr(0, 96)
	return {
		"rank": r,
		"is_player_snapshot": true,
		"holder_name": real_name.strip_edges().substr(0, 32),
		"class": cls,
		"character_class": char_cls,
		"model_path": m_path,
		"outfit_dye_index": clampi(int(raw_snap.get("outfit_dye_index", -1)), -1, 30),
		"realm_index": r_idx,
		"sub_layer": sub_l,
		"realm_text": str(raw_snap.get("realm_text", "%s Tầng %d" % [Global.REALM_NAMES[r_idx], sub_l])).substr(0, 48),
		"snapshot_max_hp": clampi(int(raw_snap.get("snapshot_max_hp", 300)), 100, 500000),
		"snapshot_atk": clampi(int(raw_snap.get("snapshot_atk", 30)), 10, 80000),
		"snapshot_def": clampi(int(raw_snap.get("snapshot_def", 12)), 0, 60000),
		"snapshot_atk_speed": clampf(float(raw_snap.get("snapshot_atk_speed", 1.1)), 0.5, 3.0),
		"snapshot_combat_speed": clampf(float(raw_snap.get("snapshot_combat_speed", 120.0)), 50.0, 5000.0),
		"snapshot_armor_pierce": clampf(float(raw_snap.get("snapshot_armor_pierce", 0.15)), 0.0, 0.50),
		"updated_at": int(Time.get_unix_time_from_system())
	}

func apply_server_pvp_top100_record(rank_num: int, real_name: String, raw_snap: Dictionary) -> Dictionary:
	var r: int = clampi(rank_num, 1, 100)
	var clean_snap: Dictionary = sanitize_pvp_snapshot(r, real_name, raw_snap)
	var holder: String = str(clean_snap["holder_name"])
	# Xóa vị trí hạng cũ của cùng người chơi để 1 người không chiếm nhiều ghế cùng lúc
	var to_del: Array[String] = []
	for k in pvp_top100_records.keys():
		var old_r = pvp_top100_records[k]
		if old_r is Dictionary and str(old_r.get("holder_name", "")) == holder and int(str(k)) != r:
			to_del.append(str(k))
	for kd in to_del:
		pvp_top100_records.erase(kd)
	pvp_top100_records[str(r)] = clean_snap
	persist_world_state(true)
	return clean_snap

@rpc("any_peer", "call_remote", "reliable")
func rpc_server_pvp_top100_update(rank_num: int, snapshot: Dictionary) -> void:
	if not _is_server_mode():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var nm := _nm()
	var connected_players: Dictionary = nm.get("connected_players")
	if not connected_players.has(sender_id):
		return
	if not _allow_rl(sender_id, "pvp_top100", 800):
		return
	var real_name: String = str(connected_players[sender_id].get("name", "Đạo Hữu"))
	var clean_snap: Dictionary = apply_server_pvp_top100_record(rank_num, real_name, snapshot)
	for pid in connected_players.keys():
		if int(pid) != sender_id:
			rpc_id(int(pid), "rpc_client_pvp_top100_update", int(clean_snap["rank"]), clean_snap)

@rpc("authority", "call_remote", "reliable")
func rpc_client_pvp_top100_update(rank_num: int, snapshot: Dictionary) -> void:
	if Global.has_method("record_pvp_top100_occupation"):
		Global.record_pvp_top100_occupation(rank_num, snapshot)
	_refresh_active_loi_dai_managers()

# ==============================================================================
# 4. ĐẨY SNAPSHOT ĐẦY ĐỦ KHI ĐĂNG NHẬP / SAU KHI SERVER KHÔI PHỤC TỪ FIRESTORE
# ==============================================================================
func build_peer_world_snapshot(player_name: String) -> Dictionary:
	var pname: String = player_name.strip_edges()
	var my_rev: int = int(auction_pending_revenues.get(pname, 0)) if not pname.is_empty() else 0
	var my_items: Array = []
	if not pname.is_empty() and auction_pending_items.has(pname) and auction_pending_items[pname] is Array:
		my_items = (auction_pending_items[pname] as Array).duplicate(true)
	return {
		"state_revision": state_revision,
		"auction": {
			"listings": auction_listings.duplicate(true),
			"my_revenue": my_rev,
			"my_items": my_items
		},
		"pvp_top100": pvp_top100_records.duplicate(true)
	}

func push_world_state_to_peer(peer_id: int, player_name: String) -> void:
	if not _is_server_mode() or peer_id <= 1:
		return
	rpc_id(peer_id, "rpc_client_world_state_snapshot", build_peer_world_snapshot(player_name))

func broadcast_world_state_to_all_peers() -> void:
	if not _is_server_mode():
		return
	var nm := _nm()
	if not nm:
		return
	var connected_players: Dictionary = nm.get("connected_players")
	for pid in connected_players.keys():
		var pname: String = str(connected_players[pid].get("name", ""))
		rpc_id(int(pid), "rpc_client_world_state_snapshot", build_peer_world_snapshot(pname))

@rpc("authority", "call_remote", "reliable")
func rpc_client_world_state_snapshot(snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	var auc = snapshot.get("auction", {})
	var am := get_node_or_null("/root/AuctionManager")
	if am and am.has_method("apply_server_snapshot") and auc is Dictionary:
		am.call("apply_server_snapshot", auc)
	var pvp_rec = snapshot.get("pvp_top100", {})
	if pvp_rec is Dictionary and Global.has_method("apply_server_pvp_top100"):
		Global.call("apply_server_pvp_top100", pvp_rec)
	_refresh_active_loi_dai_managers()

func _refresh_active_loi_dai_managers() -> void:
	var tree := get_tree()
	if not tree:
		return
	for mgr in tree.get_nodes_in_group("loi_dai_manager"):
		if is_instance_valid(mgr):
			if mgr.has_method("_generate_top100_leaderboard"):
				mgr.call("_generate_top100_leaderboard")
			if mgr.has_method("refresh_pvp_opponents"):
				mgr.call("refresh_pvp_opponents")

# ==============================================================================
# 5. KHO ĐỒ & LINH THẠCH CHUẨN SERVER (SERVER-AUTHORITATIVE AUCTION & ANTI-CHEAT)
# ==============================================================================
const STONE_TIERS_ASC: Array[String] = ["Hạ phẩm", "Trung phẩm", "Thượng phẩm", "Cực phẩm", "Tiên phẩm"]
const STONE_TIERS_DESC: Array[String] = ["Tiên phẩm", "Cực phẩm", "Thượng phẩm", "Trung phẩm", "Hạ phẩm"]
const AUCTION_LISTING_FEE_RATE: float = 0.02

static func _ensure_inv_size(inv: Array) -> void:
	var target_sz: int = Global.MAX_INVENTORY_SLOTS
	if inv.size() < target_sz:
		inv.resize(target_sz)

static func count_inv_linh_thach(inv: Array, include_bound: bool = true) -> int:
	var total: int = 0
	for it in inv:
		if it is Dictionary and str((it as Dictionary).get("type", "")) == "Linh Thạch":
			var is_b: bool = bool((it as Dictionary).get("is_bound", false))
			if not include_bound and is_b:
				continue
			var cnt: int = maxi(0, int((it as Dictionary).get("count", 0)))
			if cnt <= 0:
				continue
			var q: String = Global.normalize_quality(str((it as Dictionary).get("quality", "Hạ phẩm")))
			total += cnt * Global.get_stone_rate(q)
	return total

static func can_fit_inv_linh_thach(inv: Array, base_amount: int, is_bound: bool = false) -> bool:
	if base_amount <= 0:
		return true
	_ensure_inv_size(inv)
	var free_slots: int = 0
	for i in range(Global.MAX_INVENTORY_SLOTS):
		if inv[i] == null or (inv[i] is Dictionary and (inv[i] as Dictionary).is_empty()):
			free_slots += 1
	var rem: int = base_amount
	var needed_slots: int = 0
	for q in STONE_TIERS_DESC:
		if rem <= 0:
			break
		var rate: int = Global.get_stone_rate(q)
		var q_cnt: int = int(floor(float(rem) / float(rate)))
		if q_cnt <= 0:
			continue
		rem -= q_cnt * rate
		var target_name: String = q + " Linh Thạch" + (" (Khóa)" if is_bound else "")
		var cap_existing: int = 0
		for s_it in inv:
			if s_it is Dictionary and str((s_it as Dictionary).get("type", "")) == "Linh Thạch" and str((s_it as Dictionary).get("name", "")) == target_name and bool((s_it as Dictionary).get("is_bound", false)) == is_bound and Global.normalize_quality(str((s_it as Dictionary).get("quality", "Hạ phẩm"))) == q:
				cap_existing += maxi(0, Global.MAX_STACK - int((s_it as Dictionary).get("count", 1)))
		var overflow: int = maxi(0, q_cnt - cap_existing)
		if overflow > 0:
			needed_slots += int(ceil(float(overflow) / float(Global.MAX_STACK)))
	return free_slots >= needed_slots

static func _make_stone_dict(q: String, qty: int, is_bound: bool) -> Dictionary:
	var norm_q: String = VatPham.clamp_spirit_stone_quality(q)
	return {
		"name": norm_q + " Linh Thạch" + (" (Khóa)" if is_bound else ""),
		"type": "Linh Thạch",
		"quality": norm_q,
		"count": qty,
		"is_bound": is_bound,
		"description": "Linh thạch hàm chứa linh khí trời đất." + (" [Khóa - Không thể giao dịch]" if is_bound else " [Không khóa - Có thể giao dịch]")
	}

static func add_inv_linh_thach(inv: Array, base_amount: int, is_bound: bool = false) -> bool:
	if base_amount <= 0:
		return true
	if not can_fit_inv_linh_thach(inv, base_amount, is_bound):
		return false
	_ensure_inv_size(inv)
	var rem: int = base_amount
	for q in STONE_TIERS_DESC:
		if rem <= 0:
			break
		var rate: int = Global.get_stone_rate(q)
		var q_cnt: int = int(floor(float(rem) / float(rate)))
		if q_cnt <= 0:
			continue
		rem -= q_cnt * rate
		var target_name: String = q + " Linh Thạch" + (" (Khóa)" if is_bound else "")
		var left_to_add: int = q_cnt
		for i in range(Global.MAX_INVENTORY_SLOTS):
			if left_to_add <= 0:
				break
			var s_it = inv[i]
			if s_it is Dictionary and str((s_it as Dictionary).get("type", "")) == "Linh Thạch" and str((s_it as Dictionary).get("name", "")) == target_name and bool((s_it as Dictionary).get("is_bound", false)) == is_bound and Global.normalize_quality(str((s_it as Dictionary).get("quality", "Hạ phẩm"))) == q:
				var cur_c: int = maxi(0, int((s_it as Dictionary).get("count", 0)))
				var space: int = maxi(0, Global.MAX_STACK - cur_c)
				if space > 0:
					var put: int = mini(space, left_to_add)
					(s_it as Dictionary)["count"] = cur_c + put
					left_to_add -= put
		for i in range(Global.MAX_INVENTORY_SLOTS):
			if left_to_add <= 0:
				break
			if inv[i] == null or (inv[i] is Dictionary and (inv[i] as Dictionary).is_empty()):
				var put: int = mini(Global.MAX_STACK, left_to_add)
				inv[i] = _make_stone_dict(q, put, is_bound)
				left_to_add -= put
	return true

static func spend_inv_linh_thach(inv: Array, base_amount: int, include_bound: bool = false) -> bool:
	if base_amount <= 0:
		return true
	if count_inv_linh_thach(inv, include_bound) < base_amount:
		return false
	_ensure_inv_size(inv)
	var remaining: int = base_amount
	# 1. Nếu include_bound=true, ưu tiên trừ Linh Thạch Khóa trước (đúng quy tắc Global.spend_linh_thach)
	var passes: Array = [true, false] if include_bound else [false]
	for pass_bound in passes:
		if remaining <= 0:
			break
		for target_q in STONE_TIERS_ASC:
			if remaining <= 0:
				break
			var rate: int = Global.get_stone_rate(target_q)
			for i in range(Global.MAX_INVENTORY_SLOTS):
				if remaining <= 0:
					break
				var it = inv[i]
				if not (it is Dictionary):
					continue
				var itd: Dictionary = it as Dictionary
				if str(itd.get("type", "")) != "Linh Thạch" or bool(itd.get("is_bound", false)) != pass_bound:
					continue
				if Global.normalize_quality(str(itd.get("quality", "Hạ phẩm"))) != target_q:
					continue
				var cnt: int = maxi(0, int(itd.get("count", 0)))
				if cnt <= 0:
					inv[i] = null
					continue
				var item_val: int = cnt * rate
				if item_val <= remaining:
					remaining -= item_val
					inv[i] = null
				else:
					var stones_needed: int = int(ceil(float(remaining) / float(rate)))
					var val_spent: int = stones_needed * rate
					var change: int = val_spent - remaining
					var left_cnt: int = cnt - stones_needed
					if left_cnt <= 0:
						inv[i] = null
					else:
						itd["count"] = left_cnt
					remaining = 0
					if change > 0:
						add_inv_linh_thach(inv, change, pass_bound)
	return remaining == 0

static func _is_item_stackable(item: Dictionary) -> bool:
	if item.has("stackable") and item["stackable"] == false:
		return false
	return str(item.get("type", "")) in Global.STACKABLE_TYPES

static func can_fit_inv_item(inv: Array, item: Dictionary) -> bool:
	if item.is_empty():
		return false
	_ensure_inv_size(inv)
	var qty: int = maxi(1, int(item.get("count", 1)))
	var is_stack: bool = _is_item_stackable(item)
	var norm_q: String = Global.normalize_quality(str(item.get("quality", "Hạ phẩm")))
	var i_name: String = str(item.get("name", ""))
	var i_type: String = str(item.get("type", ""))
	var i_bound: bool = bool(item.get("is_bound", false))
	var free_slots: int = 0
	var cap_existing: int = 0
	for i in range(Global.MAX_INVENTORY_SLOTS):
		var s = inv[i]
		if s == null or (s is Dictionary and (s as Dictionary).is_empty()):
			free_slots += 1
		elif is_stack and s is Dictionary:
			var sd: Dictionary = s as Dictionary
			if str(sd.get("name", "")) == i_name and str(sd.get("type", "")) == i_type and Global.normalize_quality(str(sd.get("quality", "Hạ phẩm"))) == norm_q and bool(sd.get("is_bound", false)) == i_bound:
				cap_existing += maxi(0, Global.MAX_STACK - int(sd.get("count", 1)))
	if not is_stack:
		return free_slots >= 1
	var overflow: int = maxi(0, qty - cap_existing)
	if overflow <= 0:
		return true
	var need: int = int(ceil(float(overflow) / float(Global.MAX_STACK)))
	return free_slots >= need

static func add_inv_item(inv: Array, item: Dictionary) -> bool:
	if not can_fit_inv_item(inv, item):
		return false
	_ensure_inv_size(inv)
	var clean_it: Dictionary = VatPham.normalize_equipment_item(item.duplicate(true))
	clean_it.erase("_skip_gather_quest")
	var qty: int = maxi(1, int(clean_it.get("count", 1)))
	var is_stack: bool = _is_item_stackable(clean_it)
	if not is_stack:
		clean_it["count"] = 1
		for i in range(Global.MAX_INVENTORY_SLOTS):
			if inv[i] == null or (inv[i] is Dictionary and (inv[i] as Dictionary).is_empty()):
				inv[i] = clean_it
				return true
		return false
	var norm_q: String = Global.normalize_quality(str(clean_it.get("quality", "Hạ phẩm")))
	var i_name: String = str(clean_it.get("name", ""))
	var i_type: String = str(clean_it.get("type", ""))
	var i_bound: bool = bool(clean_it.get("is_bound", false))
	var left: int = qty
	for i in range(Global.MAX_INVENTORY_SLOTS):
		if left <= 0:
			break
		var s = inv[i]
		if s is Dictionary:
			var sd: Dictionary = s as Dictionary
			if str(sd.get("name", "")) == i_name and str(sd.get("type", "")) == i_type and Global.normalize_quality(str(sd.get("quality", "Hạ phẩm"))) == norm_q and bool(sd.get("is_bound", false)) == i_bound:
				var cur_c: int = maxi(0, int(sd.get("count", 0)))
				var sp: int = maxi(0, Global.MAX_STACK - cur_c)
				if sp > 0:
					var put: int = mini(sp, left)
					sd["count"] = cur_c + put
					left -= put
	for i in range(Global.MAX_INVENTORY_SLOTS):
		if left <= 0:
			break
		if inv[i] == null or (inv[i] is Dictionary and (inv[i] as Dictionary).is_empty()):
			var chunk: int = mini(Global.MAX_STACK, left)
			var copy_it: Dictionary = clean_it.duplicate(true)
			copy_it["count"] = chunk
			inv[i] = copy_it
			left -= chunk
	return left <= 0

## Thực thi giao dịch Sàn Đấu Giá 100% Server-Authoritative trực tiếp trên peer_entry["data"]["inventory_slots"]!
## Mọi bước kiểm tra số dư, trừ/cộng Linh Thạch & kiểm tra vật phẩm đều thực hiện tại Server.
func execute_authoritative_auction_action(peer_entry: Dictionary, action: String, payload: Dictionary) -> Dictionary:
	var real_name: String = str(peer_entry.get("name", "Đạo Hữu")).strip_edges()
	var pdata: Dictionary = peer_entry.get("data", {}) if peer_entry.get("data") is Dictionary else {}
	if not (pdata.get("inventory_slots") is Array):
		pdata["inventory_slots"] = []
	var inv: Array = pdata["inventory_slots"]
	_ensure_inv_size(inv)
	var now: int = int(Time.get_unix_time_from_system())
	var am := get_node_or_null("/root/AuctionManager")

	match action:
		"create":
			var slot_idx: int = int(payload.get("slot_idx", -1))
			var qty: int = int(payload.get("qty", 0))
			var start_price: int = int(payload.get("start_price", 0))
			var dur_min: int = int(payload.get("duration_min", 60))
			if slot_idx < 0 or slot_idx >= inv.size() or inv[slot_idx] == null or not (inv[slot_idx] is Dictionary):
				return {"success": false, "message": "Ô vật phẩm trên Server không tồn tại hoặc đã thay đổi!"}
			var srv_item: Dictionary = inv[slot_idx] as Dictionary
			if srv_item.is_empty():
				return {"success": false, "message": "Ô vật phẩm trống!"}
			if str(srv_item.get("type", "")) == "Linh Thạch":
				return {"success": false, "message": "Không thể đăng bán trực tiếp Linh Thạch!"}
			if bool(srv_item.get("is_bound", false)):
				return {"success": false, "message": "Vật phẩm đã Khóa, không thể đăng bán lên Sàn!"}
			var have_qty: int = maxi(1, int(srv_item.get("count", 1)))
			if qty <= 0 or qty > have_qty:
				return {"success": false, "message": "Số lượng đăng bán không khớp với kho trên Server (có: %d)!" % have_qty}
			if auction_listings.size() >= MAX_SERVER_PLAYER_LISTINGS:
				return {"success": false, "message": "Sàn Đấu Giá đã đạt giới hạn %d đơn đang treo!" % MAX_SERVER_PLAYER_LISTINGS}

			var bounds: Dictionary = am.call("get_item_price_bounds", srv_item, qty) if (am and am.has_method("get_item_price_bounds")) else {"min_price": 1, "max_price": 999999}
			var min_p: int = int(bounds.get("min_price", 1))
			var max_p: int = int(bounds.get("max_price", 999999))
			if start_price < min_p:
				return {"success": false, "message": "Giá khởi điểm thấp hơn sàn quy định (%d LT)!" % min_p}
			if start_price > max_p:
				return {"success": false, "message": "Giá khởi điểm vượt trần quy định (%d LT)!" % max_p}

			var list_fee: int = maxi(2, int(ceil(float(start_price) * AUCTION_LISTING_FEE_RATE)))
			if count_inv_linh_thach(inv, true) < list_fee:
				return {"success": false, "message": "Không đủ phí niêm yết %d Linh Thạch trên Server!" % list_fee}

			# Trừ phí niêm yết & trừ vật phẩm trên kho Server (atomic!)
			if not spend_inv_linh_thach(inv, list_fee, true):
				return {"success": false, "message": "Trừ phí niêm yết thất bại!"}

			var item_for_list: Dictionary = VatPham.normalize_equipment_item(srv_item.duplicate(true))
			item_for_list["count"] = qty
			if have_qty == qty:
				inv[slot_idx] = null
			else:
				srv_item["count"] = have_qty - qty

			var valid_dur: int = dur_min if (dur_min in [30, 60, 90, 120]) else 60
			var lid: String = "auc_%d_%d" % [now, randi() % 99999]
			var buyout_price: int = maxi(mini(start_price * 2, max_p * 2), start_price + 5)
			var listing: Dictionary = {
				"id": lid,
				"seller": real_name,
				"seller_is_player": true,
				"item": item_for_list,
				"count": qty,
				"starting_price": start_price,
				"current_bid": start_price,
				"current_bidder": "",
				"bid_count": 0,
				"duration_minutes": valid_dur,
				"start_time": now,
				"end_time": now + (valid_dur * 60),
				"buyout_price": buyout_price,
				"min_price_bound": min_p,
				"max_price_bound": max_p,
				"status": "active"
			}
			auction_listings.insert(0, listing)
			pdata["save_revision"] = int(pdata.get("save_revision", 0)) + 1
			peer_entry["data"] = pdata
			persist_world_state(true)
			return {
				"success": true,
				"message": "Đã niêm yết %d %s (Khởi điểm: %d LT · Phí: %d LT) [Xác thực Server]!" % [qty, str(item_for_list.get("name", "")), start_price, list_fee],
				"broadcast_action": "create",
				"broadcast_payload": {"listing": listing},
				"extra": {"listing": listing},
				"inventory_dirty": true
			}

		"bid":
			var lid: String = str(payload.get("id", "")).strip_edges()
			var bid_amount: int = int(payload.get("amount", 0))
			if lid.is_empty() or _closed_listing_ids.has(lid):
				return {"success": false, "message": "Đơn đấu giá đã kết thúc hoặc không tồn tại!"}
			var target_l: Dictionary = {}
			for l in auction_listings:
				if str(l.get("id", "")) == lid:
					target_l = l
					break
			if target_l.is_empty():
				return {"success": false, "message": "Không tìm thấy đơn đấu giá trên Server (có thể đã bán)!"}
			if str(target_l.get("seller", "")) == real_name:
				return {"success": false, "message": "Không thể tự đấu giá vật phẩm của chính mình!"}
			var end_t: int = int(target_l.get("end_time", 0))
			if end_t > 0 and now >= end_t:
				return {"success": false, "message": "Phiên đấu giá này đã hết giờ!"}
			var prev_bidder: String = str(target_l.get("current_bidder", "")).strip_edges()
			var prev_bid: int = int(target_l.get("current_bid", 0))
			if not prev_bidder.is_empty() and prev_bidder == real_name:
				return {"success": false, "message": "Ngươi đang là người trả giá cao nhất!"}
			var min_bid: int = prev_bid if prev_bidder.is_empty() else (prev_bid + maxi(5, int(ceil(float(prev_bid) * 0.05))))
			if bid_amount < min_bid:
				return {"success": false, "message": "Giá đấu tối thiểu phải là %d Linh Thạch!" % min_bid}
			var max_bid: int = int(target_l.get("max_price_bound", 999999)) * 2
			if bid_amount > max_bid:
				return {"success": false, "message": "Giá đấu vượt trần quy định (%d LT)!" % max_bid}

			# Kiểm tra & trừ Linh Thạch Không Khóa trực tiếp trên kho Server!
			var srv_unbound: int = count_inv_linh_thach(inv, false)
			if srv_unbound < bid_amount:
				return {"success": false, "message": "Không đủ %d Linh Thạch Không Khóa (Server xác thực có: %d LT)!" % [bid_amount, srv_unbound]}
			if not spend_inv_linh_thach(inv, bid_amount, false):
				return {"success": false, "message": "Trừ Linh Thạch Không Khóa thất bại!"}

			if not prev_bidder.is_empty() and prev_bid > 0:
				auction_pending_revenues[prev_bidder] = int(auction_pending_revenues.get(prev_bidder, 0)) + prev_bid
			target_l["current_bid"] = bid_amount
			target_l["current_bidder"] = real_name
			target_l["bid_count"] = int(target_l.get("bid_count", 0)) + 1
			if end_t > 0 and (end_t - now) < 120:
				target_l["end_time"] = end_t + 120

			pdata["save_revision"] = int(pdata.get("save_revision", 0)) + 1
			peer_entry["data"] = pdata
			persist_world_state(true)
			return {
				"success": true,
				"message": "Đã trả giá %d Linh Thạch thành công [Xác thực Server]!" % bid_amount,
				"broadcast_action": "bid",
				"broadcast_payload": {"id": lid, "bidder": real_name, "amount": bid_amount},
				"extra": {"id": lid, "listing": target_l.duplicate(true)},
				"inventory_dirty": true
			}

		"buyout":
			var lid: String = str(payload.get("id", "")).strip_edges()
			if lid.is_empty() or _closed_listing_ids.has(lid):
				return {"success": false, "message": "Vật phẩm đã có người mua hoặc đã kết thúc!"}
			var found_idx: int = -1
			var target_l: Dictionary = {}
			var is_npc_fallback: bool = false
			for i in range(auction_listings.size()):
				if str(auction_listings[i].get("id", "")) == lid:
					found_idx = i
					target_l = auction_listings[i]
					break
			if found_idx == -1:
				# Hỗ trợ mua hàng NPC khởi tạo (Server vẫn kiểm tra khung giá chuẩn & trừ LT thật trên Server!)
				var npc_l = payload.get("npc_listing", {})
				if npc_l is Dictionary and not (npc_l as Dictionary).is_empty() and not bool((npc_l as Dictionary).get("seller_is_player", true)):
					var npc_item = (npc_l as Dictionary).get("item", {})
					if npc_item is Dictionary and not (npc_item as Dictionary).is_empty():
						var n_qty: int = maxi(1, int((npc_l as Dictionary).get("count", (npc_item as Dictionary).get("count", 1))))
						var n_bounds: Dictionary = am.call("get_item_price_bounds", npc_item, n_qty) if (am and am.has_method("get_item_price_bounds")) else {"min_price": 10, "base_price": 50}
						var req_buy_p: int = int((npc_l as Dictionary).get("buyout_price", 0))
						var safe_buy_p: int = maxi(req_buy_p, int(n_bounds.get("base_price", 10)))
						target_l = (npc_l as Dictionary).duplicate(true)
						target_l["buyout_price"] = safe_buy_p
						target_l["seller_is_player"] = false
						is_npc_fallback = true
				if target_l.is_empty():
					return {"success": false, "message": "Vật phẩm không còn trên sàn (có thể vừa có người mua)!"}

			var seller_name: String = str(target_l.get("seller", "")).strip_edges()
			if bool(target_l.get("seller_is_player", false)) and seller_name == real_name:
				return {"success": false, "message": "Không thể tự mua vật phẩm của chính mình!"}
			var end_t: int = int(target_l.get("end_time", 0))
			if end_t > 0 and now >= end_t:
				return {"success": false, "message": "Phiên đấu giá đã kết thúc!"}

			var total_price: int = maxi(1, int(target_l.get("buyout_price", target_l.get("current_bid", 1))))
			var item_give: Dictionary = VatPham.normalize_equipment_item((target_l.get("item", {}) as Dictionary).duplicate(true))
			if not can_fit_inv_item(inv, item_give):
				return {"success": false, "message": "Túi đồ trên Server đã đầy (49/49 ô), không thể mua!"}
			var srv_unbound: int = count_inv_linh_thach(inv, false)
			if srv_unbound < total_price:
				return {"success": false, "message": "Không đủ %d Linh Thạch Không Khóa (Server xác thực có: %d LT)!" % [total_price, srv_unbound]}
			if not spend_inv_linh_thach(inv, total_price, false):
				return {"success": false, "message": "Trừ Linh Thạch thất bại!"}
			if not add_inv_item(inv, item_give):
				add_inv_linh_thach(inv, total_price, false)
				return {"success": false, "message": "Thêm vật phẩm thất bại, đã hoàn Linh Thạch!"}

			var prev_b: String = str(target_l.get("current_bidder", "")).strip_edges()
			var prev_amt: int = int(target_l.get("current_bid", 0))
			if not prev_b.is_empty() and prev_amt > 0:
				auction_pending_revenues[prev_b] = int(auction_pending_revenues.get(prev_b, 0)) + prev_amt
			if not is_npc_fallback and bool(target_l.get("seller_is_player", true)) and not seller_name.is_empty():
				var tax: int = int(ceil(float(total_price) * AUCTION_TAX_RATE))
				var payout: int = maxi(1, total_price - tax)
				auction_pending_revenues[seller_name] = int(auction_pending_revenues.get(seller_name, 0)) + payout
			if found_idx >= 0:
				auction_listings.remove_at(found_idx)
			_mark_listing_closed(lid, now)

			pdata["save_revision"] = int(pdata.get("save_revision", 0)) + 1
			peer_entry["data"] = pdata
			persist_world_state(true)
			return {
				"success": true,
				"message": "Mua thành công %s (-%d LT) [Xác thực Server]!" % [str(item_give.get("name", "Vật phẩm")), total_price],
				"broadcast_action": "buyout",
				"broadcast_payload": {"id": lid, "buyer": real_name},
				"extra": {"id": lid},
				"inventory_dirty": true
			}

		"cancel":
			var lid: String = str(payload.get("id", "")).strip_edges()
			if lid.is_empty():
				return {"success": false, "message": "Mã đơn hàng không hợp lệ!"}
			var found_idx: int = -1
			var target_l: Dictionary = {}
			for i in range(auction_listings.size()):
				if str(auction_listings[i].get("id", "")) == lid:
					found_idx = i
					target_l = auction_listings[i]
					break
			if found_idx == -1:
				return {"success": false, "message": "Đơn hàng không tồn tại hoặc đã được mua!"}
			if str(target_l.get("seller", "")) != real_name:
				return {"success": false, "message": "Ngươi không phải chủ nhân đơn hàng này!"}
			if not str(target_l.get("current_bidder", "")).strip_edges().is_empty():
				return {"success": false, "message": "Đã có người trả giá, không thể hủy đơn!"}
			var ret_item: Dictionary = VatPham.normalize_equipment_item((target_l.get("item", {}) as Dictionary).duplicate(true))
			if not can_fit_inv_item(inv, ret_item):
				return {"success": false, "message": "Túi đồ đầy (49/49 ô), không thể thu hồi vật phẩm!"}
			if not add_inv_item(inv, ret_item):
				return {"success": false, "message": "Hoàn trả vật phẩm thất bại!"}

			auction_listings.remove_at(found_idx)
			_mark_listing_closed(lid, now)
			pdata["save_revision"] = int(pdata.get("save_revision", 0)) + 1
			peer_entry["data"] = pdata
			persist_world_state(true)
			return {
				"success": true,
				"message": "Đã hủy đơn và hoàn trả vật phẩm về túi [Xác thực Server]!",
				"broadcast_action": "cancel",
				"broadcast_payload": {"id": lid},
				"extra": {"id": lid},
				"inventory_dirty": true
			}

		"claim":
			var pending_lt: int = maxi(0, int(auction_pending_revenues.get(real_name, 0)))
			var pending_arr: Array = auction_pending_items.get(real_name, []) if (auction_pending_items.get(real_name) is Array) else []
			if pending_lt <= 0 and pending_arr.is_empty():
				return {"success": false, "message": "Không có Linh Thạch hay vật phẩm nào chờ nhận trên Server!"}

			var claimed_lt: int = 0
			var claimed_items: int = 0
			if pending_lt > 0 and add_inv_linh_thach(inv, pending_lt, false):
				claimed_lt = pending_lt
				auction_pending_revenues.erase(real_name)

			var rem_items: Array = []
			for it in pending_arr:
				if it is Dictionary:
					if add_inv_item(inv, it as Dictionary):
						claimed_items += 1
					else:
						rem_items.append(it)
			if rem_items.is_empty():
				auction_pending_items.erase(real_name)
			else:
				auction_pending_items[real_name] = rem_items

			if claimed_lt <= 0 and claimed_items <= 0:
				return {"success": false, "message": "Túi đồ đã đầy (49/49 ô), hãy dọn trống ô trước khi nhận!"}

			pdata["save_revision"] = int(pdata.get("save_revision", 0)) + 1
			peer_entry["data"] = pdata
			persist_world_state(true)
			var parts: Array[String] = []
			if claimed_lt > 0:
				parts.append("%d Linh Thạch" % claimed_lt)
			if claimed_items > 0:
				parts.append("%d vật phẩm" % claimed_items)
			return {
				"success": true,
				"message": "Đã nhận %s [Xác thực Server]!" % " & ".join(parts),
				"broadcast_action": "",
				"broadcast_payload": {},
				"extra": {
					"claimed_lt": claimed_lt,
					"claimed_items": claimed_items,
					"remaining_revenue": int(auction_pending_revenues.get(real_name, 0)),
					"remaining_items": rem_items.duplicate(true)
				},
				"inventory_dirty": true
			}

	return {"success": false, "message": "Hành động Đấu Giá không hợp lệ!"}

func send_authoritative_auction_action(action: String, payload: Dictionary) -> bool:
	if not _is_online_client() or action.is_empty():
		return false
	rpc_id(1, "rpc_server_auction_action", action, payload)
	return true

@rpc("any_peer", "call_remote", "reliable")
func rpc_server_auction_action(action: String, payload: Dictionary) -> void:
	if not _is_server_mode():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var nm := _nm()
	var connected_players: Dictionary = nm.get("connected_players")
	if not connected_players.has(sender_id):
		return
	if not (action in ["create", "bid", "buyout", "cancel", "claim"]):
		return
	if not _allow_rl(sender_id, "auc_auth", 280):
		rpc_id(sender_id, "rpc_client_auction_action_result", action, false, "Thao tác quá nhanh, vui lòng chờ giây lát!", [], 0, {})
		return

	var peer_entry: Dictionary = connected_players[sender_id]
	var res: Dictionary = execute_authoritative_auction_action(peer_entry, action, payload)
	var ok: bool = bool(res.get("success", false))
	var msg: String = str(res.get("message", ""))
	var inv_dirty: bool = bool(res.get("inventory_dirty", false))
	var new_inv: Array = []
	var new_rev: int = 0
	if inv_dirty:
		var pdata: Dictionary = peer_entry.get("data", {})
		new_inv = (pdata.get("inventory_slots", []) as Array).duplicate(true)
		new_rev = int(pdata.get("save_revision", 0))
		if nm and nm.has_method("_save_player_to_disk"):
			nm.call("_save_player_to_disk", sender_id, true)

	rpc_id(sender_id, "rpc_client_auction_action_result", action, ok, msg, new_inv, new_rev, res.get("extra", {}))

	if ok:
		var bc_act: String = str(res.get("broadcast_action", ""))
		var bc_pay: Dictionary = res.get("broadcast_payload", {}) if res.get("broadcast_payload") is Dictionary else {}
		if not bc_act.is_empty():
			for pid in connected_players.keys():
				if int(pid) != sender_id:
					nm.rpc_id(int(pid), "rpc_client_auction_event", bc_act, bc_pay)

@rpc("authority", "call_remote", "reliable")
func rpc_client_auction_action_result(action: String, success: bool, message: String, server_inv: Array, server_rev: int, extra: Dictionary) -> void:
	var am := get_node_or_null("/root/AuctionManager")
	if am and am.has_method("apply_server_action_result"):
		am.call("apply_server_action_result", action, success, message, server_inv, server_rev, extra)

@rpc("authority", "call_remote", "reliable")
func rpc_client_force_inventory_sync(server_inv: Array, server_rev: int, reason: String) -> void:
	if not server_inv.is_empty() and Global.has_method("apply_server_inventory_slots"):
		Global.call("apply_server_inventory_slots", server_inv, server_rev)
	if not reason.is_empty():
		Global.show_announcement(reason, Color(1.0, 0.45, 0.35))
