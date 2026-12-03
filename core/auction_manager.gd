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

const TAX_RATE: float = 0.05 # 5% phí giao dịch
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

# Biến đếm thời gian kiểm tra kết thúc đấu giá
var check_timer: float = 0.0

func _ready() -> void:
	load_auction_data()
	if listings.is_empty():
		_init_initial_market()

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
	return pending_revenues.get(player_name, 0)

# ================= TÍNH TOÁN GIÁ MIN / MAX THEO VẬT PHẨM =================
# Trả về Dictionary: { "min_price": int, "max_price": int, "base_price": int }
func get_item_price_bounds(item_data: Dictionary) -> Dictionary:
	var qual: String = Global.normalize_quality(str(item_data.get("quality", "Hạ phẩm")))
	var item_type: String = str(item_data.get("type", ""))
	var item_cat: String = str(item_data.get("category", ""))

	var base_val: float = float(QUALITY_BASE_PRICE.get(qual, 20))
	var mult: float = 1.0

	if TYPE_PRICE_MULTIPLIER.has(item_type):
		mult = float(TYPE_PRICE_MULTIPLIER[item_type])
	elif TYPE_PRICE_MULTIPLIER.has(item_cat):
		mult = float(TYPE_PRICE_MULTIPLIER[item_cat])

	var ref_price: int = maxi(1, int(round(base_val * mult)))

	# Biên độ cho phép: Min = 30% giá chuẩn (sàn tối thiểu 1 LT), Max = 300% giá chuẩn
	# Giới hạn trần cứng tuyệt đối để không ai có thể đẩy giá 1 món rác lên hàng trăm ngàn LT
	var min_p: int = maxi(1, int(floor(ref_price * 0.3)))
	var max_p: int = maxi(min_p + 1, int(ceil(ref_price * 3.0)))

	return {
		"base_price": ref_price,
		"min_price": min_p,
		"max_price": max_p
	}

# ================= ĐĂNG BÁN ĐẤU GIÁ =================
func list_item(item_data: Dictionary, quantity: int, starting_price: int, duration_minutes: int, seller_name: String, is_player: bool = true) -> Dictionary:
	if quantity <= 0 or starting_price <= 0:
		return {"success": false, "message": "Số lượng và giá khởi điểm phải lớn hơn 0!"}

	# KHÔNG cho phép bán vật phẩm hoặc Linh Thạch đã bị Khóa
	if bool(item_data.get("is_bound", false)):
		return {"success": false, "message": "Vật phẩm này đã bị Khóa, không thể đăng bán trên Nhà Đấu Giá!"}

	# Kiểm tra khung giá chống gian lận
	var bounds: Dictionary = get_item_price_bounds(item_data)
	var min_p: int = bounds.min_price
	var max_p: int = bounds.max_price

	if is_player:
		if starting_price < min_p:
			return {
				"success": false,
				"message": "Giá khởi điểm quá thấp! Giá tối thiểu cho phép là %d Linh Thạch." % min_p
			}
		if starting_price > max_p:
			return {
				"success": false,
				"message": "Giá khởi điểm vượt quá mức tối đa (%d LT) quy định để chống thao túng thị trường!" % max_p
			}

	var valid_duration: int = duration_minutes if duration_minutes in DURATION_OPTIONS else 60
	var now: int = int(Time.get_unix_time_from_system())
	var end_time: int = now + (valid_duration * 60)

	var item_copy: Dictionary = item_data.duplicate(true)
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
		return {"success": false, "message": "Vật phẩm không còn tồn tại trên sàn đấu giá!"}

	var seller_name: String = target_listing.get("seller", "")
	if seller_name == bidder_name:
		return {"success": false, "message": "Không thể tự đấu giá vật phẩm của chính mình!"}

	var now: int = int(Time.get_unix_time_from_system())
	var end_time: int = int(target_listing.get("end_time", 0))
	if now >= end_time:
		return {"success": false, "message": "Phiên đấu giá cho vật phẩm này đã kết thúc!"}

	var current_bid: int = int(target_listing.get("current_bid", 0))
	var has_bidder: bool = not str(target_listing.get("current_bidder", "")).is_empty()

	# Giá đặt tối thiểu: nếu đã có người bid thì phải cao hơn ít nhất 5% hoặc +5 LT
	var min_bid: int = current_bid
	if has_bidder:
		var step: int = maxi(5, int(ceil(current_bid * 0.05)))
		min_bid = current_bid + step

	if bid_amount < min_bid:
		return {"success": false, "message": "Mức giá đấu tối thiểu phải là %d Linh Thạch!" % min_bid}

	# Kiểm tra trần tối đa khi đấu giá (không vượt quá 2 lần max_price_bound để chống bơm tiền bằng bid)
	var max_allowed_bid: int = int(target_listing.get("max_price_bound", 999999)) * 2
	if bid_amount > max_allowed_bid:
		return {
			"success": false,
			"message": "Mức giá đấu vượt trần quy định (%d LT) của hiệp hội đấu giá!" % max_allowed_bid
		}

	var player_lt: int = Global.count_all_linh_thach(false) # CHỈ tính Linh Thạch Không Khóa
	if player_lt < bid_amount:
		return {"success": false, "message": "Ngươi không đủ %d Linh Thạch Không Khóa để trả giá!" % bid_amount}

	var prev_bidder: String = str(target_listing.get("current_bidder", ""))
	var prev_bid: int = current_bid

	# Trừ Linh Thạch Không Khóa của người đấu giá mới
	if not Global.spend_linh_thach(bid_amount, false):
		return {"success": false, "message": "Trừ Linh Thạch thất bại!"}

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
		"message": "Đã trả giá thành công: %d Linh Thạch!" % bid_amount,
		"current_bid": bid_amount,
		"current_bidder": bidder_name
	}

func apply_remote_auction_event(action: String, payload: Dictionary) -> void:
	var lid: String = str(payload.get("id", ""))
	if action == "bid" and not lid.is_empty():
		for l in listings:
			if str(l.get("id", "")) == lid:
				l["current_bid"] = int(payload.get("amount", l.get("current_bid", 0)))
				l["current_bidder"] = str(payload.get("bidder", ""))
				l["bid_count"] = int(l.get("bid_count", 0)) + 1
				listing_bid_placed.emit(l, str(l["current_bidder"]), int(l["current_bid"]))
				break
	elif action == "buyout" and not lid.is_empty():
		for i in range(listings.size() - 1, -1, -1):
			if str(listings[i].get("id", "")) == lid:
				var removed: Dictionary = listings[i]
				listings.remove_at(i)
				listing_bought.emit(removed, str(payload.get("buyer", "")))
				break
	elif action == "create" and payload.has("listing"):
		var new_l = payload["listing"]
		if new_l is Dictionary:
			listings.insert(0, new_l)
			listing_created.emit(new_l)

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
		return {"success": false, "message": "Vật phẩm này không còn tồn tại trên sàn đấu giá!"}

	var seller_name: String = target_listing.get("seller", "")
	if seller_name == buyer_name:
		return {"success": false, "message": "Không thể tự mua vật phẩm của chính mình!"}

	var total_price: int = int(target_listing.get("buyout_price", target_listing.get("current_bid", 0)))
	var buyer_lt: int = Global.count_all_linh_thach(false) # CHỈ dùng Linh Thạch Không Khóa
	if buyer_lt < total_price:
		return {"success": false, "message": "Không đủ %d Linh Thạch Không Khóa để mua ngay vật phẩm này!" % total_price}

	# Trừ tiền người mua (CHỈ Linh Thạch Không Khóa)
	if not Global.spend_linh_thach(total_price, false):
		return {"success": false, "message": "Trừ Linh Thạch thất bại!"}

	# Hoàn lại tiền cho người đang giữ bid cao nhất (nếu có)
	var prev_bidder: String = str(target_listing.get("current_bidder", ""))
	var prev_bid: int = int(target_listing.get("current_bid", 0))
	if not prev_bidder.is_empty() and prev_bid > 0:
		_refund_outbid_player(prev_bidder, prev_bid)

	# Chuyển vật phẩm cho người mua
	var item_to_give: Dictionary = target_listing.get("item", {}).duplicate(true)
	var give_success: bool = Global.add_item_to_inventory(item_to_give)
	if not give_success:
		# Hoàn lại tiền nếu túi đồ đầy
		Global.add_item_to_inventory({"name": "Linh Thạch", "type": "Linh Thạch", "count": total_price, "quality": "Hạ phẩm"})
		return {"success": false, "message": "Túi đồ đã đầy, không thể nhận thêm vật phẩm!"}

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
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("send_auction_event"):
		nm.call("send_auction_event", "buyout", {"id": listing_id, "buyer": buyer_name})

	return {
		"success": true,
		"message": "Giao dịch thành công! Đã mua %s với giá %d Linh Thạch." % [item_to_give.get("name", "Vật phẩm"), total_price],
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

		if winner.is_empty():
			# Không ai trả giá -> hoàn trả vật phẩm cho người bán
			if l.get("seller_is_player", false) and seller == Global.player_name:
				Global.add_item_to_inventory(item)
		else:
			# Có người thắng đấu giá!
			var tax: int = int(ceil(winning_bid * TAX_RATE))
			var payout: int = winning_bid - tax

			# Cộng tiền cho người bán
			if l.get("seller_is_player", false):
				var cur_rev: int = pending_revenues.get(seller, 0)
				pending_revenues[seller] = cur_rev + payout

			# Nếu người thắng là người chơi hiện tại -> nhận vật phẩm
			if winner == Global.player_name:
				Global.add_item_to_inventory(item)
				if get_node_or_null("/root/GameSFX"):
					GameSFX.play("rune", -2.0)

			listing_settled.emit(l, winner)

		to_remove.append(i)

	if not to_remove.is_empty():
		to_remove.sort()
		to_remove.reverse()
		for idx in to_remove:
			listings.remove_at(idx)
		save_auction_data()

# Hoàn tiền cho người chơi bị trả giá cao hơn
func _refund_outbid_player(bidder_name: String, amount: int) -> void:
	if bidder_name == Global.player_name:
		Global.add_item_to_inventory({"name": "Linh Thạch", "type": "Linh Thạch", "count": amount, "quality": "Hạ phẩm"})
	else:
		var cur: int = pending_revenues.get(bidder_name, 0)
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
		return {"success": false, "message": "Đơn hàng không tồn tại hoặc đã được mua!"}

	if target_listing.get("seller", "") != player_name:
		return {"success": false, "message": "Ngươi không phải chủ nhân của đơn hàng này!"}

	# Nếu đã có người trả giá thì không cho hủy để bảo vệ quyền lợi người đấu giá
	if not str(target_listing.get("current_bidder", "")).is_empty():
		return {"success": false, "message": "Đã có tu sĩ trả giá cho vật phẩm này, không thể tự ý hủy đơn!"}

	var item_to_return: Dictionary = target_listing.get("item", {}).duplicate(true)
	var add_ok: bool = Global.add_item_to_inventory(item_to_return)
	if not add_ok:
		return {"success": false, "message": "Túi đồ đã đầy, không thể thu hồi vật phẩm!"}

	listings.remove_at(target_index)
	save_auction_data()
	listing_cancelled.emit(target_listing)
	return {"success": true, "message": "Đã hủy đơn hàng và hoàn trả vật phẩm về túi đồ!"}

# Người chơi rút Linh Thạch doanh thu bán hàng (đã trừ 5% thuế)
func claim_pending_revenue(player_name: String) -> Dictionary:
	var amount: int = pending_revenues.get(player_name, 0)
	if amount <= 0:
		return {"success": false, "amount": 0, "message": "Không có Linh Thạch nào chờ nhận!"}

	var added: bool = Global.add_item_to_inventory({"name": "Linh Thạch", "type": "Linh Thạch", "count": amount, "quality": "Hạ phẩm"})
	if not added:
		return {"success": false, "amount": 0, "message": "Túi đồ đầy, không thể nhận Linh Thạch!"}

	pending_revenues[player_name] = 0
	save_auction_data()
	revenue_claimed.emit(amount)
	return {"success": true, "amount": amount, "message": "Đã nhận thành công %d Linh Thạch doanh thu!" % amount}

# ================= LƯU VÀ TẢI DỮ LIỆU ĐẤU GIÁ =================
func save_auction_data() -> void:
	var fa = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if fa:
		var data = {
			"listings": listings,
			"pending_revenues": pending_revenues
		}
		fa.store_var(data)
		fa.close()

func load_auction_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var fa = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if fa:
		var data = fa.get_var()
		fa.close()
		if typeof(data) == TYPE_DICTIONARY:
			listings = data.get("listings", [])
			pending_revenues = data.get("pending_revenues", {})

# Khởi tạo thị trường ban đầu với thời gian đấu giá phong phú (30, 60, 90, 120 phút)
func _init_initial_market() -> void:
	var sellers = [
		"Tiêu Diệp Lão Nhân", "Vân Du Đạo Sĩ", "Thiên Cơ Chưởng Quỹ",
		"Bách Thảo Tiên Tử", "Mộ Dung Huyền", "Bắc Đẩu Tán Nhân",
		"Linh Kiếm Tiên Đồng", "Luyện Khí Tông Sư"
	]

	# Trang bị chuẩn (100% đeo & dùng được sau khi mua)
	var eq1 = VatPham.create_equipment("Pháp Bảo", "Trung phẩm")
	var eq2 = VatPham.create_equipment("Y Phục", "Thượng phẩm")
	var eq3 = VatPham.create_equipment("Pháp Bảo", "Cực phẩm")
	var eq4 = VatPham.create_equipment("Trận Bàn", "Trung phẩm")

	list_item(eq1, 1, 100, 30, sellers[0], false)
	list_item(eq2, 1, 350, 60, sellers[1], false)
	list_item(eq3, 1, 1100, 120, sellers[4], false)
	list_item(eq4, 1, 120, 90, sellers[7], false)

	# Đan dược chuẩn (dùng hồi HP/MP/EXP được ngay)
	var p1 = VatPham.create_pill("Trung phẩm", Global.PILL_SUBTYPES_DB[0])
	var p2 = VatPham.create_pill("Thượng phẩm", Global.PILL_SUBTYPES_DB[1] if Global.PILL_SUBTYPES_DB.size() > 1 else {})
	var p3 = VatPham.create_pill("Cực phẩm")
	list_item(p1, 5, 40, 30, sellers[3], false)
	list_item(p2, 3, 150, 60, sellers[3], false)
	list_item(p3, 1, 500, 90, sellers[2], false)

	# Khoáng thạch & Thảo dược chuẩn (luyện đan / luyện khí được ngay)
	var o1 = VatPham.create_ore("Trung phẩm", "Huyền Thiết", 1, "Hạ Giới")
	var h1 = VatPham.create_herb("Thượng phẩm", "Ngàn Năm Linh Chi", 1, "Thượng Giới")
	var o2 = VatPham.create_ore("Cực phẩm", "Thiên Ngoại Vẫn Thiết", 1, "Thượng Giới")
	list_item(o1, 10, 15, 30, sellers[5], false)
	list_item(h1, 4, 60, 60, sellers[3], false)
	list_item(o2, 2, 220, 120, sellers[7], false)
