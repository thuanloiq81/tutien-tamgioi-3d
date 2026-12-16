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
