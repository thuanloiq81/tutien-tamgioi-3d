extends Node

# Quản lý Nhà Đấu Giá / Sàn Giao Dịch Vạn Giới
# Mọi giao dịch giữa các tu sĩ đều phải qua Nhà Đấu Giá, phí sàn 5%
# Hỗ trợ Đấu Giá theo Thời Gian (30, 60, 90, 120 phút) ai trả giá cao nhất sẽ thắng!
# Bổ sung GIỚI HẠN GIÁ SÀN (MIN & MAX PRICE) chống bơm tiền và gian lận dồn tài nguyên.

signal listing_created(listing: Dictionary)
signal listing_bid_placed(listing: Dictionary, bidder_name: String, bid_amount: int)
signal listing_bought(listing: Dictionary, buyer_name: String)
signal listing_settled(listing: Dictionary, winner_name: String)
signal listing_cancelled(listing: Dictionary)
signal revenue_claimed(amount: int)
signal server_action_result(action: String, success: bool, message: String, extra: Dictionary)

const TAX_RATE: float = 0.08 # 8% phí sàn giao dịch (chống lạm phát Linh Thạch Không Khóa)
const LISTING_FEE_RATE: float = 0.02 # 2% phí niêm yết (tối thiểu 2 LT, chống dùng Sàn làm kho miễn phí/spam)
const SAVE_PATH: String = "user://auction_data.dat"

# Các mốc thời gian đấu giá (phút)
const DURATION_OPTIONS: Array[int] = [30, 60, 90, 120]

# ================= ĐỊNH NGHĨA KHUNG GIÁ QUY ĐỊNH (MIN / MAX) =================
# Ngăn chặn tình trạng cày clone tạo rác giá hàng triệu LT để dồn Linh Thạch sang acc chính.
# Giá cơ bản theo phẩm cấp (Base Reference Price cho 1 đơn vị)
const QUALITY_BASE_PRICE: Dictionary = {
	"Hạ phẩm": 15,
	"Trung phẩm": 40,
	"Thượng phẩm": 110,
	"Cực phẩm": 320,
	"Tiên phẩm": 900,
	"Hậu Thiên Linh Bảo": 2000,
	"Tiên Thiên Linh Bảo": 4500,
	"Thánh Khí": 10000
}

# Hệ số nhân theo loại vật phẩm
const TYPE_PRICE_MULTIPLIER: Dictionary = {
	"equipment": 2.0,
	"weapon": 2.0,
	"armor": 2.0,
	"sword": 2.0,
	"formation": 2.0,
	"Pháp Bảo": 2.0,
	"Y Phục": 2.0,
	"Nón Mão": 2.0,
	"Phụ Kiện": 2.0,
	"Giày": 2.0,
	"Vũ Khí": 2.0,
	"Pháp Y": 2.0,
	"Phi Kiếm": 2.0,
	"Trận Bàn": 2.0,
	"Công Pháp": 2.5,
	"Tâm Pháp": 2.5,
	"cong_phap": 2.5,
	"tran_ban": 2.0,
	"potion": 1.0,
	"Đan Dược": 1.0,
	"Linh Đan": 1.0,
	"ore": 0.4,
	"Khoáng Thạch": 0.4,
	"herb": 0.4,
	"Thảo Dược": 0.4,
	"Nguyên Liệu Boss": 3.0,
	"Linh Thạch": 1.0,
	"Phế Liệu": 0.1,
	"material": 0.5
}

var listings: Array[Dictionary] = []
var pending_revenues: Dictionary = {} # { "player_name": int }
var pending_items: Dictionary = {} # { "player_name": Array[Dictionary] } — bảo toàn vật phẩm thắng/hết hạn khi túi đầy!

# Biến đếm thời gian kiểm tra kết thúc đấu giá
var check_timer: float = 0.0
var _is_restocking_npc: bool = false

func _lt(key: String, fallback: String = "", args: Array = []) -> String:
	var loc = get_node_or_null("/root/Loc")
	if loc and loc.has_method("t"):
		var r: String = str(loc.call("t", key, args))
		if not r.is_empty() and r != key:
			return r
	var out: String = fallback if not fallback.is_empty() else key
	for i in range(args.size()):
		out = out.replace("{%d}" % i, str(args[i]))
	return out

func _ltx(text: String) -> String:
	var loc = get_node_or_null("/root/Loc")
	if loc and loc.has_method("tx"):
		return str(loc.call("tx", text))
	return text

func _ready() -> void:
	load_auction_data()
	settle_expired_auctions()
	ensure_npc_market_stock()

func ensure_npc_market_stock(min_npc_items: int = 4) -> void:
	if _is_restocking_npc:
		return
	var now: int = int(Time.get_unix_time_from_system())
	var npc_active: int = 0
	for l in listings:
		if not bool(l.get("seller_is_player", false)):
			var et: int = int(l.get("end_time", 0))
			if et == 0 or et > now:
				npc_active += 1
	if npc_active < min_npc_items:
		_is_restocking_npc = true
		_init_initial_market()
		_is_restocking_npc = false

func _process(delta: float) -> void:
	check_timer += delta
	# Cứ mỗi 3 giây kiểm tra các phiên đấu giá đã hết giờ để chốt người chiến thắng
	if check_timer >= 3.0:
		check_timer = 0.0
		settle_expired_auctions()

func get_listings() -> Array[Dictionary]:
	return listings

func get_my_listings(player_name: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for l in listings:
		if l.get("seller", "") == player_name:
			result.append(l)
	return result

func get_pending_revenue(player_name: String) -> int:
	return int(pending_revenues.get(player_name, 0))

func get_pending_items(player_name: String) -> Array:
	var arr = pending_items.get(player_name, [])
	return arr if arr is Array else []

func _queue_pending_item(owner_name: String, item: Dictionary) -> void:
	if owner_name.is_empty() or item.is_empty():
		return
	if not pending_items.has(owner_name) or not (pending_items[owner_name] is Array):
		pending_items[owner_name] = []
	(pending_items[owner_name] as Array).append(item.duplicate(true))

# ================= TÍNH TOÁN GIÁ MIN / MAX THEO VẬT PHẨM =================
# Trả về Dictionary: { "min_price": int, "max_price": int, "base_price": int } (đơn giá cho 1 đơn vị, đã tính cấp cường hóa)
func get_item_price_bounds(item_data: Dictionary, quantity: int = 1) -> Dictionary:
	var qual: String = Global.normalize_quality(str(item_data.get("quality", "Hạ phẩm")))
	var item_type: String = str(item_data.get("type", ""))
	var item_cat: String = str(item_data.get("category", ""))

	var base_val: float = float(QUALITY_BASE_PRICE.get(qual, 20))
	var mult: float = 1.0

	if TYPE_PRICE_MULTIPLIER.has(item_type):
		mult = float(TYPE_PRICE_MULTIPLIER[item_type])
	elif TYPE_PRICE_MULTIPLIER.has(item_cat):
		mult = float(TYPE_PRICE_MULTIPLIER[item_cat])

	# Tính thêm giá trị cấp cường hóa (+1..+15) để trang bị cộng cao có khung giá hợp lý
	var enh_lv: int = VatPham.get_enhance_level(item_data)
	var enh_mult: float = 1.0 + float(enh_lv) * 0.12

	var qty: int = maxi(1, quantity)
	var ref_price: int = maxi(1, int(round(base_val * mult * enh_mult))) * qty

	# Biên độ cho phép: Min = 30% giá chuẩn (sàn tối thiểu 1 LT), Max = 300% giá chuẩn
	# Giới hạn trần cứng tuyệt đối để không ai có thể đẩy giá 1 món rác lên hàng trăm ngàn LT
	var min_p: int = maxi(1, int(floor(float(ref_price) * 0.3)))
	var max_p: int = maxi(min_p + 1, int(ceil(float(ref_price) * 3.0)))

	return {
		"base_price": ref_price,
		"min_price": min_p,
		"max_price": max_p
	}

func get_listing_fee(starting_price: int) -> int:
	return maxi(2, int(ceil(float(maxi(1, starting_price)) * LISTING_FEE_RATE)))

func is_online_authoritative_mode() -> bool:
	var nm := get_node_or_null("/root/NetworkManager")
	if not nm or nm.get("is_server") == true:
		return false
	return nm.has_method("is_online_connected") and bool(nm.call("is_online_connected")) and bool(Global.get_meta("has_authenticated", false))

## Game 100% Online-Only: chỉ cho phép chạy mô phỏng cục bộ trong môi trường QA Headless;
## trên điện thoại/máy người chơi thật bắt buộc có kết nối Server Online!
func is_local_offline_fallback_allowed() -> bool:
	return DisplayServer.get_name() == "headless"

## Đăng bán từ ô túi đồ: Online -> gửi thẳng lên Server xác thực kho & trừ phí; Offline -> xử lý cục bộ.
func request_list_item_from_slot(slot_idx: int, quantity: int, starting_price: int, duration_minutes: int) -> Dictionary:
	if slot_idx < 0 or slot_idx >= Global.inventory_slots.size():
		return {"success": false, "message": _lt("AM_ERR_BAD_SLOT", "Ô vật phẩm không hợp lệ!")}
	var cur_item = Global.inventory_slots[slot_idx]
	if cur_item == null or not (cur_item is Dictionary) or (cur_item as Dictionary).is_empty():
		return {"success": false, "message": _lt("AM_ERR_NO_ITEM", "Vật phẩm không tồn tại trong túi đồ!")}
	var cur_cnt: int = maxi(1, int(cur_item.get("count", 1)))
	if quantity <= 0 or quantity > cur_cnt:
		return {"success": false, "message": _lt("AUC_ERR_BAD_QTY", "Số lượng bán không hợp lệ!")}
	if bool(cur_item.get("is_bound", false)):
		return {"success": false, "message": _lt("AM_ERR_LOCKED", "Vật phẩm đã bị Khóa, không thể đăng bán!")}
	var bounds: Dictionary = get_item_price_bounds(cur_item, quantity)
	if starting_price < int(bounds["min_price"]):
		return {"success": false, "message": _lt("AM_ERR_MIN_PRICE", "Giá khởi điểm tối thiểu là {0} LT!", [int(bounds["min_price"])])}
	if starting_price > int(bounds["max_price"]):
		return {"success": false, "message": _lt("AM_ERR_MAX_PRICE", "Giá khởi điểm vượt trần tối đa {0} LT!", [int(bounds["max_price"])])}
	var list_fee: int = get_listing_fee(starting_price)
	if Global.count_all_linh_thach(true) < list_fee:
		return {"success": false, "message": _lt("AM_ERR_LIST_FEE", "Không đủ phí niêm yết {0} Linh Thạch!", [list_fee])}

	if is_online_authoritative_mode():
		var nm := get_node_or_null("/root/NetworkManager")
		if nm and nm.has_method("send_authoritative_auction_action"):
			nm.call("send_authoritative_auction_action", "create", {
				"slot_idx": slot_idx,
				"qty": quantity,
				"start_price": starting_price,
				"duration_min": duration_minutes
			})
			return {"success": true, "pending_server": true, "message": _lt("AM_SRV_LISTING", "⏳ Đang gửi đơn niêm yết lên Server xác thực...")}
	elif not is_local_offline_fallback_allowed():
		return {"success": false, "message": _lt("AM_ERR_ONLINE_LIST", "❌ Game yêu cầu kết nối Internet & Server Online 100% để niêm yết!")}

	# Chế độ Offline / QA cục bộ
	var orig_ref: Dictionary = cur_item
	var item_copy: Dictionary = cur_item.duplicate(true)
	if cur_cnt == quantity:
		Global.inventory_slots[slot_idx] = null
	else:
		cur_item["count"] = cur_cnt - quantity
	var res := list_item(item_copy, quantity, starting_price, duration_minutes, Global.player_name, true)
	if not bool(res.get("success", false)):
		orig_ref["count"] = cur_cnt
		Global.inventory_slots[slot_idx] = orig_ref
	Global._notify_character_ui_refresh()
	return res

## Nhận kết quả xác thực chính thức từ Server sau mỗi thao tác Đấu Giá (create / bid / buyout / cancel / claim)
func apply_server_action_result(action: String, success: bool, message: String, server_inv: Array, server_rev: int, extra: Dictionary) -> void:
	if not server_inv.is_empty() and Global.has_method("apply_server_inventory_slots"):
		Global.call("apply_server_inventory_slots", server_inv, server_rev)
	if success:
		var pname: String = str(Global.player_name).strip_edges()
		match action:
			"create":
				var new_l = extra.get("listing", {})
				if new_l is Dictionary and not (new_l as Dictionary).is_empty():
					var new_id: String = str((new_l as Dictionary).get("id", ""))
					var dup := false
					for ex in listings:
						if str(ex.get("id", "")) == new_id:
							dup = true
							break
					if not dup:
						listings.insert(0, (new_l as Dictionary).duplicate(true))
					listing_created.emit(new_l)
			"bid":
				var upd_l = extra.get("listing", {})
				var bid_id: String = str(extra.get("id", ""))
				if upd_l is Dictionary and not bid_id.is_empty():
					for i in range(listings.size()):
						if str(listings[i].get("id", "")) == bid_id:
							listings[i] = (upd_l as Dictionary).duplicate(true)
							listing_bid_placed.emit(listings[i], str(listings[i].get("current_bidder", "")), int(listings[i].get("current_bid", 0)))
							break
			"buyout":
				var buy_id: String = str(extra.get("id", ""))
				for i in range(listings.size() - 1, -1, -1):
					if str(listings[i].get("id", "")) == buy_id:
						var rem_l: Dictionary = listings[i]
						listings.remove_at(i)
						listing_bought.emit(rem_l, pname)
						break
				ensure_npc_market_stock()
			"cancel":
				var can_id: String = str(extra.get("id", ""))
				for i in range(listings.size() - 1, -1, -1):
					if str(listings[i].get("id", "")) == can_id:
						var rem_c: Dictionary = listings[i]
						listings.remove_at(i)
						listing_cancelled.emit(rem_c)
						break
			"claim":
				if not pname.is_empty():
					pending_revenues[pname] = maxi(0, int(extra.get("remaining_revenue", 0)))
					var rem_it = extra.get("remaining_items", [])
					pending_items[pname] = rem_it if (rem_it is Array) else []
				revenue_claimed.emit(int(extra.get("claimed_lt", 0)))
		save_auction_data()
	server_action_result.emit(action, success, message, extra)

# ================= ĐĂNG BÁN ĐẤU GIÁ =================
func list_item(item_data: Dictionary, quantity: int, starting_price: int, duration_minutes: int, seller_name: String, is_player: bool = true) -> Dictionary:
	if quantity <= 0 or starting_price <= 0:
		return {"success": false, "message": _lt("AM_ERR_GT0", "Số lượng và giá khởi điểm phải lớn hơn 0!")}

	# KHÔNG cho phép bán vật phẩm hoặc Linh Thạch đã bị Khóa
	if bool(item_data.get("is_bound", false)):
		return {"success": false, "message": _lt("AM_ERR_LOCKED_LONG", "Vật phẩm này đã bị Khóa, không thể đăng bán trên Nhà Đấu Giá!")}

	# Kiểm tra khung giá chống gian lận (theo tổng số lượng lô hàng)
	var bounds: Dictionary = get_item_price_bounds(item_data, quantity)
	var min_p: int = bounds.min_price
	var max_p: int = bounds.max_price

	if is_player:
		if starting_price < min_p:
			return {
				"success": false,
				"message": _lt("AM_ERR_MIN_PRICE_LONG", "Giá khởi điểm quá thấp! Giá tối thiểu cho phép là {0} Linh Thạch.", [min_p])
			}
		if starting_price > max_p:
			return {
				"success": false,
				"message": _lt("AM_ERR_MAX_PRICE_LONG", "Giá khởi điểm vượt quá mức tối đa ({0} LT) quy định để chống thao túng thị trường!", [max_p])
			}
		var list_fee: int = get_listing_fee(starting_price)
		if not Global.spend_linh_thach(list_fee, true):
			return {
				"success": false,
				"message": _lt("AM_ERR_LIST_FEE_LONG", "Không đủ phí niêm yết {0} Linh Thạch (2% giá khởi điểm)!", [list_fee])
			}

	var valid_duration: int = duration_minutes if duration_minutes in DURATION_OPTIONS else 60
	var now: int = int(Time.get_unix_time_from_system())
	var end_time: int = now + (valid_duration * 60)

	var item_copy: Dictionary = VatPham.normalize_equipment_item(item_data)
	item_copy["count"] = quantity

	var listing_id: String = "auc_%d_%d" % [now, randi() % 10000]

	# Đơn giá mua ngay (tối đa bằng max_p * 1.5 để bảo vệ tính công bằng)
	var buyout_price: int = mini(starting_price * 2, max_p * 2)
	buyout_price = maxi(buyout_price, starting_price + 5)

	var listing: Dictionary = {
		"id": listing_id,
		"seller": seller_name,
		"seller_is_player": is_player,
		"item": item_copy,
		"count": quantity,
		"starting_price": starting_price,
		"current_bid": starting_price,
		"current_bidder": "",
		"bid_count": 0,
		"duration_minutes": valid_duration,
		"start_time": now,
		"end_time": end_time,
		"buyout_price": buyout_price,
		"min_price_bound": min_p,
		"max_price_bound": max_p,
		"status": "active"
	}

	listings.insert(0, listing)
	save_auction_data()
	listing_created.emit(listing)
	if is_player:
		var nm := get_node_or_null("/root/NetworkManager")
		if nm and nm.has_method("send_auction_event"):
			nm.call("send_auction_event", "create", {"listing": listing})
	return {"success": true, "listing": listing}

# ================= TRẢ GIÁ / ĐẤU GIÁ (BID) =================
func place_bid(listing_id: String, bidder_name: String, bid_amount: int) -> Dictionary:
	var target_index: int = -1
	var target_listing: Dictionary = {}

	for i in range(listings.size()):
		if listings[i].get("id", "") == listing_id:
			target_index = i
			target_listing = listings[i]
			break

	if target_index == -1:
		return {"success": false, "message": _lt("AM_ERR_GONE", "Vật phẩm không còn tồn tại trên sàn đấu giá!")}

	var seller_name: String = target_listing.get("seller", "")
	if seller_name == bidder_name:
		return {"success": false, "message": _lt("AM_ERR_SELF_BID", "Không thể tự đấu giá vật phẩm của chính mình!")}

	var now: int = int(Time.get_unix_time_from_system())
	var end_time: int = int(target_listing.get("end_time", 0))
	if now >= end_time:
		return {"success": false, "message": _lt("AM_ERR_ENDED", "Phiên đấu giá cho vật phẩm này đã kết thúc!")}

	var current_bid: int = int(target_listing.get("current_bid", 0))
	var prev_bidder_chk: String = str(target_listing.get("current_bidder", ""))
	var has_bidder: bool = not prev_bidder_chk.is_empty()
	if has_bidder and prev_bidder_chk == bidder_name:
		return {"success": false, "message": _lt("AM_ERR_ALREADY_TOP", "Bạn đang là người trả giá cao nhất cho vật phẩm này!")}

	# Giá đặt tối thiểu: nếu đã có người bid thì phải cao hơn ít nhất 5% hoặc +5 LT
	var min_bid: int = current_bid
	if has_bidder:
		var step: int = maxi(5, int(ceil(current_bid * 0.05)))
		min_bid = current_bid + step

	if bid_amount < min_bid:
		return {"success": false, "message": _lt("AM_ERR_MIN_BID", "Mức giá đấu tối thiểu phải là {0} Linh Thạch!", [min_bid])}

	# Kiểm tra trần tối đa khi đấu giá (không vượt quá 2 lần max_price_bound để chống bơm tiền bằng bid)
	var max_allowed_bid: int = int(target_listing.get("max_price_bound", 999999)) * 2
	if bid_amount > max_allowed_bid:
		return {
			"success": false,
			"message": _lt("AM_ERR_MAX_BID", "Mức giá đấu vượt trần quy định ({0} LT) của hiệp hội đấu giá!", [max_allowed_bid])
		}

	var player_lt: int = Global.count_all_linh_thach(false) # CHỈ tính Linh Thạch Không Khóa
	if player_lt < bid_amount:
		return {"success": false, "message": _lt("AM_ERR_BID_LT", "Bạn không đủ {0} Linh Thạch Không Khóa để trả giá!", [bid_amount])}

	if is_online_authoritative_mode():
		var nm_b := get_node_or_null("/root/NetworkManager")
		if nm_b and nm_b.has_method("send_authoritative_auction_action"):
			nm_b.call("send_authoritative_auction_action", "bid", {"id": listing_id, "amount": bid_amount})
			return {"success": true, "pending_server": true, "message": _lt("AM_SRV_BID", "⏳ Đang gửi mức trả giá {0} LT lên Server xác thực...", [bid_amount])}
	elif not is_local_offline_fallback_allowed():
		return {"success": false, "message": _lt("AM_ERR_ONLINE_BID", "❌ Cần kết nối Internet & Server Online để đấu giá!")}

	var prev_bidder: String = str(target_listing.get("current_bidder", ""))
	var prev_bid: int = current_bid

	# Trừ Linh Thạch Không Khóa của người đấu giá mới
	if not Global.spend_linh_thach(bid_amount, false):
		return {"success": false, "message": _lt("PT_ERR_SPEND_FAIL", "Trừ Linh Thạch thất bại!")}

	# Hoàn tiền cho người bị trả giá cao hơn
	if has_bidder and not prev_bidder.is_empty():
		_refund_outbid_player(prev_bidder, prev_bid)

	# Cập nhật thông tin phiên đấu giá
	target_listing["current_bid"] = bid_amount
	target_listing["current_bidder"] = bidder_name
	target_listing["bid_count"] = int(target_listing.get("bid_count", 0)) + 1

	# Nếu đấu giá trong 2 phút cuối, tự động kéo dài thêm 2 phút (chống sniper bot)
	if end_time - now < 120:
		target_listing["end_time"] = end_time + 120

	save_auction_data()
	listing_bid_placed.emit(target_listing, bidder_name, bid_amount)
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("send_auction_event"):
		nm.call("send_auction_event", "bid", {"id": listing_id, "bidder": bidder_name, "amount": bid_amount})

	return {
		"success": true,
		"message": _lt("AM_BID_OK_MSG", "Đã trả giá thành công: {0} Linh Thạch!", [bid_amount]),
		"current_bid": bid_amount,
		"current_bidder": bidder_name
	}

func apply_remote_auction_event(action: String, payload: Dictionary) -> void:
	var lid: String = str(payload.get("id", ""))
	if action == "bid" and not lid.is_empty():
		for l in listings:
			if str(l.get("id", "")) == lid:
				var prev_bidder: String = str(l.get("current_bidder", "")).strip_edges()
				var prev_bid: int = int(l.get("current_bid", 0))
				var new_bidder: String = str(payload.get("bidder", "")).strip_edges()
				var new_amt: int = int(payload.get("amount", prev_bid))
				if not prev_bidder.is_empty() and prev_bid > 0 and prev_bidder != new_bidder:
					pending_revenues[prev_bidder] = int(pending_revenues.get(prev_bidder, 0)) + prev_bid
				l["current_bid"] = new_amt
				l["current_bidder"] = new_bidder
				l["bid_count"] = int(l.get("bid_count", 0)) + 1
				save_auction_data()
				listing_bid_placed.emit(l, new_bidder, new_amt)
				break
	elif action == "buyout" and not lid.is_empty():
		for i in range(listings.size() - 1, -1, -1):
			if str(listings[i].get("id", "")) == lid:
				var removed: Dictionary = listings[i]
				var seller_n: String = str(removed.get("seller", "")).strip_edges()
				var prev_b: String = str(removed.get("current_bidder", "")).strip_edges()
				var prev_amt: int = int(removed.get("current_bid", 0))
				var total_p: int = maxi(1, int(removed.get("buyout_price", removed.get("current_bid", 1))))
				if not prev_b.is_empty() and prev_amt > 0:
					pending_revenues[prev_b] = int(pending_revenues.get(prev_b, 0)) + prev_amt
				if bool(removed.get("seller_is_player", false)) and not seller_n.is_empty():
					var tax_r: int = int(ceil(float(total_p) * TAX_RATE))
					var pay_r: int = maxi(1, total_p - tax_r)
					pending_revenues[seller_n] = int(pending_revenues.get(seller_n, 0)) + pay_r
				listings.remove_at(i)
				save_auction_data()
				listing_bought.emit(removed, str(payload.get("buyer", "")))
				break
	elif action in ["create", "list"] and payload.has("listing"):
		var new_l = payload["listing"]
		if new_l is Dictionary:
			var new_id := str(new_l.get("id", ""))
			var exists := false
			for existing in listings:
				if str(existing.get("id", "")) == new_id and not new_id.is_empty():
					exists = true
					break
			if not exists:
				var norm_l: Dictionary = (new_l as Dictionary).duplicate(true)
				if norm_l.get("item") is Dictionary:
					norm_l["item"] = VatPham.normalize_equipment_item(norm_l["item"])
				listings.insert(0, norm_l)
				save_auction_data()
				listing_created.emit(norm_l)
	elif action == "cancel" and not lid.is_empty():
		for i in range(listings.size() - 1, -1, -1):
			if str(listings[i].get("id", "")) == lid:
				var cancelled: Dictionary = listings[i]
				listings.remove_at(i)
				save_auction_data()
				listing_cancelled.emit(cancelled)
				break

## Đồng bộ toàn bộ trạng thái Sàn Đấu Giá chuẩn từ Server (khi vừa đăng nhập hoặc sau khi Server khôi phục từ Firestore)
func apply_server_snapshot(server_auc: Dictionary) -> void:
	if server_auc.is_empty():
		return
	# Giữ lại các đơn hàng NPC đang có trên client, thay thế toàn bộ đơn người chơi bằng bản chuẩn của Server
	var npc_only: Array[Dictionary] = []
	for l in listings:
		if not bool(l.get("seller_is_player", false)):
			npc_only.append(l)

	var merged: Array[Dictionary] = []
	var seen_ids: Dictionary = {}
	var raw_srv_list = server_auc.get("listings", [])
	if raw_srv_list is Array:
		for rl in raw_srv_list:
			if rl is Dictionary:
				var ld: Dictionary = (rl as Dictionary).duplicate(true)
				var lid: String = str(ld.get("id", ""))
				if not lid.is_empty() and seen_ids.has(lid):
					continue
				if not lid.is_empty():
					seen_ids[lid] = true
				if ld.get("item") is Dictionary:
					ld["item"] = VatPham.normalize_equipment_item(ld["item"])
				merged.append(ld)
	for nl in npc_only:
		merged.append(nl)
	listings = merged

	var pname: String = str(Global.player_name).strip_edges()
	if not pname.is_empty():
		var srv_rev: int = maxi(0, int(server_auc.get("my_revenue", 0)))
		if srv_rev > 0:
			pending_revenues[pname] = maxi(int(pending_revenues.get(pname, 0)), srv_rev)
		var srv_items = server_auc.get("my_items", [])
		if srv_items is Array and not (srv_items as Array).is_empty():
			var cur_pi: Array = pending_items.get(pname, []) if (pending_items.get(pname) is Array) else []
			# Ghi đè hàng chờ đồng bộ chuẩn theo Server nếu server có nhiều/khác vật phẩm chờ nhận
			var srv_clean: Array = []
			for it in srv_items:
				if it is Dictionary:
					srv_clean.append(VatPham.normalize_equipment_item(it))
			if srv_clean.size() >= cur_pi.size():
				pending_items[pname] = srv_clean

	ensure_npc_market_stock()
	save_auction_data()
	listing_created.emit({})

# ================= MUA NGAY (BUYOUT) =================
func buy_item(listing_id: String, buyer_name: String) -> Dictionary:
	var target_index: int = -1
	var target_listing: Dictionary = {}

	for i in range(listings.size()):
		if listings[i].get("id", "") == listing_id:
			target_index = i
			target_listing = listings[i]
			break

	if target_index == -1:
		return {"success": false, "message": _lt("AM_ERR_GONE", "Vật phẩm không còn tồn tại trên sàn đấu giá!")}

	var seller_name: String = target_listing.get("seller", "")
	if seller_name == buyer_name:
		return {"success": false, "message": _lt("AM_ERR_SELF_BUY", "Không thể tự mua vật phẩm của chính mình!")}

	var now_buy: int = int(Time.get_unix_time_from_system())
	var end_t_buy: int = int(target_listing.get("end_time", 0))
	if end_t_buy > 0 and now_buy >= end_t_buy:
		return {"success": false, "message": _lt("AM_ERR_ENDED_RELOAD", "Phiên đấu giá đã kết thúc, vui lòng tải lại sàn!")}

	var total_price: int = maxi(1, int(target_listing.get("buyout_price", target_listing.get("current_bid", 0))))
	var buyer_lt: int = Global.count_all_linh_thach(false) # CHỈ dùng Linh Thạch Không Khóa
	if buyer_lt < total_price:
		return {"success": false, "message": _lt("AM_ERR_BUY_LT", "Không đủ {0} Linh Thạch Không Khóa để mua ngay vật phẩm này!", [total_price])}

	# Kiểm tra chỗ trống túi đồ TRƯỚC KHI trừ tiền hay hoàn tiền người bid cũ (chống nhân bản tiền tệ!)
	var item_to_give: Dictionary = VatPham.normalize_equipment_item(target_listing.get("item", {}).duplicate(true))
	item_to_give["_skip_gather_quest"] = true
	if not Global.can_add_item_to_inventory(item_to_give):
		return {"success": false, "message": _lt("AM_ERR_BAG_BUY", "Túi đồ đã đầy, không thể nhận thêm vật phẩm!")}

	if is_online_authoritative_mode():
		var nm_buy := get_node_or_null("/root/NetworkManager")
		if nm_buy and nm_buy.has_method("send_authoritative_auction_action"):
			var buy_pay: Dictionary = {"id": listing_id}
			if not bool(target_listing.get("seller_is_player", false)):
				buy_pay["npc_listing"] = target_listing.duplicate(true)
			nm_buy.call("send_authoritative_auction_action", "buyout", buy_pay)
			return {"success": true, "pending_server": true, "message": _lt("AM_SRV_BUY", "⏳ Đang xác thực giao dịch mua ngay với Server...")}
	elif not is_local_offline_fallback_allowed():
		return {"success": false, "message": _lt("AM_ERR_ONLINE_BUY", "❌ Cần kết nối Internet & Server Online để mua vật phẩm!")}

	# Trừ tiền người mua (CHỈ Linh Thạch Không Khóa)
	if not Global.spend_linh_thach(total_price, false):
		return {"success": false, "message": _lt("PT_ERR_SPEND_FAIL", "Trừ Linh Thạch thất bại!")}

	# Chuyển vật phẩm cho người mua
	var give_success: bool = Global.add_item_to_inventory(item_to_give)
	if not give_success:
		# Hoàn lại tiền bằng mệnh giá chuẩn (chống tràn stack 9999)
		if not Global.add_linh_thach_value(total_price, false):
			pending_revenues[buyer_name] = int(pending_revenues.get(buyer_name, 0)) + total_price
		return {"success": false, "message": _lt("AM_ERR_BAG_BUY_REFUND", "Túi đồ đã đầy, đã hoàn lại Linh Thạch!")}

	# Chỉ hoàn tiền cho người đang giữ bid cao nhất SAU KHI giao dịch mua ngay chắc chắn thành công!
	var prev_bidder: String = str(target_listing.get("current_bidder", ""))
	var prev_bid: int = int(target_listing.get("current_bid", 0))
	if not prev_bidder.is_empty() and prev_bid > 0:
		_refund_outbid_player(prev_bidder, prev_bid)

	# Tính phí sàn 5%
	var tax_amount: int = int(ceil(total_price * TAX_RATE))
	var seller_payout: int = total_price - tax_amount

	# Cộng tiền cho người bán
	if target_listing.get("seller_is_player", false):
		var cur_rev: int = pending_revenues.get(seller_name, 0)
		pending_revenues[seller_name] = cur_rev + seller_payout

	# Gỡ khỏi danh sách sàn
	listings.remove_at(target_index)
	save_auction_data()
	listing_bought.emit(target_listing, buyer_name)
	ensure_npc_market_stock()
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("send_auction_event"):
		nm.call("send_auction_event", "buyout", {"id": listing_id, "buyer": buyer_name})

	return {
		"success": true,
		"message": _lt("AM_BUY_OK_MSG", "Giao dịch thành công! Đã mua {0} với giá {1} Linh Thạch.", [_ltx(str(item_to_give.get("name", "Vật phẩm"))), total_price]),
		"tax_deducted": tax_amount,
		"seller_payout": seller_payout
	}

# ================= KẾT THÚC ĐẤU GIÁ KHI HẾT GIỜ =================
func settle_expired_auctions() -> void:
	var now: int = int(Time.get_unix_time_from_system())
	var to_remove: Array[int] = []

	for i in range(listings.size()):
		var l: Dictionary = listings[i]
		var end_time: int = int(l.get("end_time", 0))
		if end_time <= 0 or now < end_time:
			continue

		var winner: String = str(l.get("current_bidder", ""))
		var winning_bid: int = int(l.get("current_bid", 0))
		var seller: String = str(l.get("seller", ""))
		var item: Dictionary = l.get("item", {}).duplicate(true)
		item["_skip_gather_quest"] = true

		if winner.is_empty():
			# Không ai trả giá -> hoàn trả vật phẩm cho người bán (nếu túi đầy, lưu vào kho chờ nhận để 0% mất đồ!)
			if l.get("seller_is_player", false) and seller == Global.player_name:
				if not Global.add_item_to_inventory(item):
					_queue_pending_item(seller, item)
		else:
			# Có người thắng đấu giá!
			var tax: int = int(ceil(winning_bid * TAX_RATE))
			var payout: int = winning_bid - tax

			# Cộng tiền cho người bán
			if l.get("seller_is_player", false):
				var cur_rev: int = pending_revenues.get(seller, 0)
				pending_revenues[seller] = cur_rev + payout

			# Nếu người thắng là người chơi hiện tại -> nhận vật phẩm (nếu túi đầy, đưa vào kho chờ nhận!)
			if winner == Global.player_name:
				if not Global.add_item_to_inventory(item):
					_queue_pending_item(winner, item)
				elif get_node_or_null("/root/GameSFX"):
					GameSFX.play("rune", -2.0)

			listing_settled.emit(l, winner)

		to_remove.append(i)

	if not to_remove.is_empty():
		to_remove.sort()
		to_remove.reverse()
		for idx in to_remove:
			listings.remove_at(idx)
		save_auction_data()
		ensure_npc_market_stock()

# Hoàn tiền cho người chơi bị trả giá cao hơn (quy đổi mệnh giá chuẩn, nếu túi đầy đưa vào pending_revenues)
func _refund_outbid_player(bidder_name: String, amount: int) -> void:
	if amount <= 0:
		return
	if bidder_name == Global.player_name:
		if not Global.add_linh_thach_value(amount, false):
			pending_revenues[bidder_name] = int(pending_revenues.get(bidder_name, 0)) + amount
	else:
		var cur: int = int(pending_revenues.get(bidder_name, 0))
		pending_revenues[bidder_name] = cur + amount

# ================= HỦY ĐƠN HÀNG =================
func cancel_listing(listing_id: String, player_name: String) -> Dictionary:
	var target_index: int = -1
	var target_listing: Dictionary = {}

	for i in range(listings.size()):
		if listings[i].get("id", "") == listing_id:
			target_index = i
			target_listing = listings[i]
			break

	if target_index == -1:
		return {"success": false, "message": _lt("AM_ERR_NO_ORDER", "Đơn hàng không tồn tại hoặc đã được mua!")}

	if target_listing.get("seller", "") != player_name:
		return {"success": false, "message": _lt("AM_ERR_NOT_OWNER", "Bạn không phải chủ nhân của đơn hàng này!")}

	# Nếu đã có người trả giá thì không cho hủy để bảo vệ quyền lợi người đấu giá
	if not str(target_listing.get("current_bidder", "")).is_empty():
		return {"success": false, "message": _lt("AM_ERR_HAS_BID", "Đã có tu sĩ trả giá cho vật phẩm này, không thể tự ý hủy đơn!")}

	if is_online_authoritative_mode():
		var nm_can := get_node_or_null("/root/NetworkManager")
		if nm_can and nm_can.has_method("send_authoritative_auction_action"):
			nm_can.call("send_authoritative_auction_action", "cancel", {"id": listing_id})
			return {"success": true, "pending_server": true, "message": _lt("AM_SRV_CANCEL", "⏳ Đang gửi yêu cầu hủy đơn lên Server xác thực...")}
	elif not is_local_offline_fallback_allowed():
		return {"success": false, "message": _lt("AM_ERR_ONLINE_CANCEL", "❌ Cần kết nối Internet & Server Online để hủy đơn!")}

	var item_to_return: Dictionary = VatPham.normalize_equipment_item(target_listing.get("item", {}).duplicate(true))
	item_to_return["_skip_gather_quest"] = true
	var add_ok: bool = Global.add_item_to_inventory(item_to_return)
	if not add_ok:
		return {"success": false, "message": _lt("AM_ERR_BAG_CANCEL", "Túi đồ đã đầy, không thể thu hồi vật phẩm!")}

	listings.remove_at(target_index)
	save_auction_data()
	listing_cancelled.emit(target_listing)
	var nm_c := get_node_or_null("/root/NetworkManager")
	if nm_c and nm_c.has_method("send_auction_event"):
		nm_c.call("send_auction_event", "cancel", {"id": listing_id})
	return {"success": true, "message": _lt("AM_CANCEL_OK_MSG", "Đã hủy đơn hàng và hoàn trả vật phẩm về túi đồ!")}

# Người chơi rút Linh Thạch doanh thu bán hàng (đã trừ 5% thuế) + vật phẩm chờ nhận khi túi từng đầy
func claim_pending_revenue(player_name: String) -> Dictionary:
	var amount: int = int(pending_revenues.get(player_name, 0))
	var p_items: Array = get_pending_items(player_name)
	if amount <= 0 and p_items.is_empty():
		return {"success": false, "amount": 0, "claimed_items": 0, "message": _lt("AM_ERR_NO_CLAIM", "Không có Linh Thạch hay vật phẩm nào chờ nhận!")}

	if is_online_authoritative_mode():
		var nm_cl_a := get_node_or_null("/root/NetworkManager")
		if nm_cl_a and nm_cl_a.has_method("send_authoritative_auction_action"):
			nm_cl_a.call("send_authoritative_auction_action", "claim", {})
			return {"success": true, "pending_server": true, "amount": 0, "claimed_items": 0, "message": _lt("AM_SRV_CLAIM", "⏳ Đang nhận tiền & vật phẩm từ kho Server...")}
	elif not is_local_offline_fallback_allowed():
		return {"success": false, "amount": 0, "claimed_items": 0, "message": _lt("AM_ERR_ONLINE_CLAIM", "❌ Cần kết nối Internet & Server Online để nhận tiền & vật phẩm!")}

	var claimed_lt: int = 0
	var claimed_items: int = 0
	if amount > 0:
		if Global.add_linh_thach_value(amount, false):
			pending_revenues[player_name] = 0
			claimed_lt = amount
		elif p_items.is_empty():
			return {"success": false, "amount": 0, "claimed_items": 0, "message": _lt("AM_ERR_BAG_CLAIM_LT", "Túi đồ đầy, không thể nhận Linh Thạch!")}

	if not p_items.is_empty():
		var remaining_items: Array = []
		for it in p_items:
			if it is Dictionary:
				var it_c: Dictionary = (it as Dictionary).duplicate(true)
				it_c["_skip_gather_quest"] = true
				if Global.add_item_to_inventory(it_c):
					claimed_items += 1
				else:
					remaining_items.append(it)
		pending_items[player_name] = remaining_items

	if claimed_lt <= 0 and claimed_items <= 0:
		return {"success": false, "amount": 0, "claimed_items": 0, "message": _lt("AM_ERR_BAG_CLAIM_ALL", "Túi đồ đã đầy (49/49 ô), hãy dọn trống ô trước khi nhận!")}

	save_auction_data()
	var nm_cl := get_node_or_null("/root/NetworkManager")
	if nm_cl and nm_cl.has_method("send_auction_event"):
		nm_cl.call("send_auction_event", "claim", {"claimed_lt": claimed_lt, "claimed_items": claimed_items})
	revenue_claimed.emit(claimed_lt)
	var parts: Array[String] = []
	if claimed_lt > 0:
		parts.append("%d %s" % [claimed_lt, _ltx("Linh Thạch")])
	if claimed_items > 0:
		parts.append(_lt("AM_CLAIM_ITEMS_PART", "{0} vật phẩm", [claimed_items]))
	return {"success": true, "amount": claimed_lt, "claimed_items": claimed_items, "message": _lt("AM_CLAIM_OK_MSG", "Đã nhận thành công {0}!", [" & ".join(parts)])}

# ================= LƯU VÀ TẢI DỮ LIỆU ĐẤU GIÁ =================
func save_auction_data() -> void:
	var fa = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if fa:
		var data = {
			"listings": listings,
			"pending_revenues": pending_revenues,
			"pending_items": pending_items
		}
		fa.store_var(data)
		fa.close()

func load_auction_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var fa = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if fa:
		if fa.get_length() < 4:
			fa.close()
			return
		var data = fa.get_var()
		fa.close()
		if typeof(data) == TYPE_DICTIONARY:
			listings.clear()
			var raw_list = data.get("listings", [])
			if raw_list is Array:
				for raw_l in raw_list:
					if raw_l is Dictionary:
						var ld: Dictionary = (raw_l as Dictionary).duplicate(true)
						if ld.has("item") and ld["item"] is Dictionary:
							ld["item"] = VatPham.normalize_equipment_item(ld["item"])
						listings.append(ld)
			var raw_rev = data.get("pending_revenues", {})
			pending_revenues = raw_rev if raw_rev is Dictionary else {}
			var loaded_pi = data.get("pending_items", {})
			if loaded_pi is Dictionary:
				pending_items = loaded_pi

# Khởi tạo thị trường ban đầu với thời gian đấu giá phong phú (30, 60, 90, 120 phút)
func _init_initial_market() -> void:
	var sellers = [
		"Tiêu Diệp Lão Nhân", "Vân Du Đạo Sĩ", "Thiên Cơ Chưởng Quỹ",
		"Bách Thảo Tiên Tử", "Mộ Dung Huyền", "Bắc Đẩu Tán Nhân",
		"Linh Kiếm Tiên Đồng", "Luyện Khí Tông Sư"
	]

	# Trang bị chuẩn đầy đủ 5 slot mặc trên người + Trận Bàn (100% đồng bộ 3 chặng & phối màu)
	var eq1 = VatPham.create_equipment("Pháp Bảo", "Trung phẩm")
	var eq2 = VatPham.create_equipment("Y Phục", "Thượng phẩm")
	var eq3 = VatPham.create_equipment("Pháp Bảo", "Cực phẩm")
	var eq4 = VatPham.create_equipment("Trận Bàn", "Trung phẩm")
	var eq5 = VatPham.create_equipment("Nón Mão", "Thượng phẩm")
	var eq6 = VatPham.create_equipment("Phụ Kiện", "Trung phẩm")
	var eq7 = VatPham.create_equipment("Giày", "Thượng phẩm")

	list_item(eq1, 1, 100, 30, sellers[0], false)
	list_item(eq2, 1, 350, 60, sellers[1], false)
	list_item(eq3, 1, 1100, 120, sellers[4], false)
	list_item(eq4, 1, 120, 90, sellers[7], false)
	list_item(eq5, 1, 280, 60, sellers[6], false)
	list_item(eq6, 1, 110, 90, sellers[2], false)
	list_item(eq7, 1, 260, 120, sellers[5], false)

	# Đan dược chuẩn (dùng hồi HP/MP/EXP được ngay)
	var p1 = VatPham.create_pill("Trung phẩm", Global.PILL_SUBTYPES_DB[0])
	var p2 = VatPham.create_pill("Thượng phẩm", Global.PILL_SUBTYPES_DB[1] if Global.PILL_SUBTYPES_DB.size() > 1 else {})
	var p3 = VatPham.create_pill("Cực phẩm")
	list_item(p1, 5, 40, 30, sellers[3], false)
	list_item(p2, 3, 150, 60, sellers[3], false)
	list_item(p3, 1, 500, 90, sellers[2], false)

	# Khoáng thạch & Thảo dược chuẩn (luyện đan / luyện khí được ngay — giá luôn > giá bán NPC Phường Thị để chặn đầu cơ)
	var o1 = VatPham.create_ore("Trung phẩm", "Huyền Thiết", 1, "Hạ Giới")
	var h1 = VatPham.create_herb("Thượng phẩm", "Ngàn Năm Linh Chi", 1, "Thượng Giới")
	var o2 = VatPham.create_ore("Cực phẩm", "Thiên Ngoại Vẫn Thiết", 1, "Thượng Giới")
	list_item(o1, 10, 35, 30, sellers[5], false)
	list_item(h1, 4, 60, 60, sellers[3], false)
	list_item(o2, 2, 220, 120, sellers[7], false)
