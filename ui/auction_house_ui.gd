extends CanvasLayer

# Giao diện Nhà Đấu Giá Vạn Giới
# Nơi giao dịch tập trung của toàn bộ tu sĩ - Thu phí 5%
# Đấu giá thời gian: 30, 60, 90, 120 phút - Ai trả giá cao nhất khi hết giờ sẽ nhận vật phẩm!

@onready var main_window: PanelContainer = $MainWindow
@onready var dark_overlay: ColorRect = $DarkOverlay
@onready var btn_close: Button = $MainWindow/VBox/HeaderBar/BtnClose
@onready var player_lt_counter: Label = $MainWindow/VBox/HeaderBar/PlayerLTCounter

# Tab Buttons
@onready var btn_tab_market: Button = $MainWindow/VBox/TabBar/BtnTabMarket
@onready var btn_tab_sell: Button = $MainWindow/VBox/TabBar/BtnTabSell
@onready var btn_tab_my_listings: Button = $MainWindow/VBox/TabBar/BtnTabMyListings

# Panels
@onready var market_panel: VBoxContainer = $MainWindow/VBox/ContentStack/MarketPanel
@onready var sell_panel: HBoxContainer = $MainWindow/VBox/ContentStack/SellPanel
@onready var my_listings_panel: VBoxContainer = $MainWindow/VBox/ContentStack/MyListingsPanel

# Market Controls
@onready var search_input: LineEdit = $MainWindow/VBox/ContentStack/MarketPanel/FilterBar/SearchInput
@onready var type_filter_option: OptionButton = $MainWindow/VBox/ContentStack/MarketPanel/FilterBar/TypeFilterOption
@onready var quality_filter_option: OptionButton = $MainWindow/VBox/ContentStack/MarketPanel/FilterBar/QualityFilterOption
@onready var btn_refresh_market: Button = $MainWindow/VBox/ContentStack/MarketPanel/FilterBar/BtnRefreshMarket
@onready var market_list_vbox: VBoxContainer = $MainWindow/VBox/ContentStack/MarketPanel/ScrollMarket/MarketListVBox

# Sell Controls
@onready var inv_list_vbox: VBoxContainer = $MainWindow/VBox/ContentStack/SellPanel/InventorySide/ScrollInv/InvListVBox
@onready var lbl_selected_item: Label = $MainWindow/VBox/ContentStack/SellPanel/ConfigSide/VBoxConfig/LblSelectedItem
@onready var spin_qty: SpinBox = $MainWindow/VBox/ContentStack/SellPanel/ConfigSide/VBoxConfig/HBoxQty/SpinQty
@onready var spin_price: SpinBox = $MainWindow/VBox/ContentStack/SellPanel/ConfigSide/VBoxConfig/HBoxPrice/SpinPrice
@onready var lbl_price_range: Label = $MainWindow/VBox/ContentStack/SellPanel/ConfigSide/VBoxConfig/LblPriceRange
@onready var option_duration: OptionButton = $MainWindow/VBox/ContentStack/SellPanel/ConfigSide/VBoxConfig/HBoxDuration/OptionDuration
@onready var lbl_tax_estimate: Label = $MainWindow/VBox/ContentStack/SellPanel/ConfigSide/VBoxConfig/LblTaxEstimate
@onready var btn_confirm_list: Button = $MainWindow/VBox/ContentStack/SellPanel/ConfigSide/VBoxConfig/BtnConfirmList

# My Listings Controls
@onready var lbl_pending_revenue: Label = $MainWindow/VBox/ContentStack/MyListingsPanel/RevenueBox/LblPendingRevenue
@onready var btn_claim_revenue: Button = $MainWindow/VBox/ContentStack/MyListingsPanel/RevenueBox/BtnClaimRevenue
@onready var my_listings_vbox: VBoxContainer = $MainWindow/VBox/ContentStack/MyListingsPanel/ScrollMyListings/MyListingsVBox

# Footer
@onready var lbl_status: Label = $MainWindow/VBox/FooterBar/LblStatus

var current_tab: String = "market"
var selected_inv_slot_index: int = -1
var selected_item_data: Dictionary = {}
var ticker_timer: float = 0.0

const TYPE_FILTERS: Array[String] = [
	"Tất cả loại", "equipment", "potion", "ore", "herb", "cong_phap", "tran_ban", "Linh Thạch"
]

const QUALITY_FILTERS: Array[String] = [
	"Tất cả phẩm", "Hạ phẩm", "Trung phẩm", "Thượng phẩm", "Cực phẩm", "Tiên phẩm", "Hậu Thiên Linh Bảo", "Tiên Thiên Linh Bảo", "Thánh Khí"
]

const DURATION_VALUES: Array[int] = [30, 60, 90, 120]

static func matches_market_type_filter(item_type: String, item_category: String, filter_type: String) -> bool:
	match filter_type:
		"Tất cả loại":
			return true
		"equipment":
			return item_type in ["Pháp Bảo", "Y Phục", "Nón Mão", "Phụ Kiện", "Giày", "Trận Bàn", "Vũ Khí", "Pháp Y", "Phi Kiếm", "weapon", "armor", "sword", "formation", "equipment"]
		"potion":
			return item_type in ["Đan Dược", "Linh Đan", "potion"]
		"ore":
			return item_type in ["Khoáng Thạch", "ore"]
		"herb":
			return item_type in ["Thảo Dược", "herb"]
		"cong_phap":
			return item_type in ["Công Pháp", "Tâm Pháp", "cong_phap"]
		"tran_ban":
			return item_type in ["Trận Bàn", "tran_ban"]
		"Linh Thạch":
			return item_type == "Linh Thạch"
		_:
			return item_type == filter_type or item_category == filter_type

func _ready() -> void:
	layer = 58
	visible = true
	if is_instance_valid(main_window):
		main_window.visible = false
	if is_instance_valid(dark_overlay):
		dark_overlay.visible = false
		dark_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	Global.register_focusable_ui(self, main_window)
	if is_instance_valid(main_window):
		UITheme.apply_ancient_window(main_window, Vector2(820, 520))
		main_window.clip_contents = true
		var mv := main_window.get_node_or_null("MainVBox") as VBoxContainer
		if mv and not mv.get_node_or_null("XianxiaHeaderDivider"):
			var div := UITheme.make_header_divider()
			mv.add_child(div)
			var hb := mv.get_node_or_null("HeaderHBox")
			if hb:
				mv.move_child(div, hb.get_index() + 1)
	if is_instance_valid(lbl_status):
		lbl_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl_status.custom_minimum_size = Vector2(0, 18)
	if is_instance_valid(btn_close):
		UITheme.apply_close_button(btn_close)
		btn_close.pressed.connect(close_ui)
	if is_instance_valid(search_input):
		UITheme.apply_input_style(search_input, UITheme.GOLD_BRIGHT)
	var th: float = 40.0 if UITheme.is_mobile() else 34.0
	for tb in [btn_tab_market, btn_tab_sell, btn_tab_my_listings]:
		if is_instance_valid(tb):
			tb.custom_minimum_size = Vector2(0, th)
			tb.focus_mode = Control.FOCUS_NONE
			UITheme.apply_gold_button(tb, false)
	btn_tab_market.pressed.connect(func(): _switch_tab("market"))
	btn_tab_sell.pressed.connect(func(): _switch_tab("sell"))
	btn_tab_my_listings.pressed.connect(func(): _switch_tab("my_listings"))

	# Market filters
	_setup_filters()
	search_input.text_changed.connect(func(_t): _refresh_market_list())
	type_filter_option.item_selected.connect(func(_i): _refresh_market_list())
	quality_filter_option.item_selected.connect(func(_i): _refresh_market_list())
	btn_refresh_market.pressed.connect(func():
		GameSFX.play("equip", -7.0)
		_refresh_market_list()
	)

	# Duration options setup
	option_duration.clear()
	for d in DURATION_VALUES:
		option_duration.add_item("%d Phút" % d)
	option_duration.selected = 1 # Mặc định 60 phút

	# Sell bindings
	spin_qty.value_changed.connect(func(_v): _update_tax_estimate())
	spin_price.value_changed.connect(func(_v): _update_tax_estimate())
	option_duration.item_selected.connect(func(_i): _update_tax_estimate())
	btn_confirm_list.pressed.connect(_on_confirm_list_pressed)

	# My listings bindings
	btn_claim_revenue.pressed.connect(_on_claim_revenue_pressed)

	# Listen to AuctionManager events
	if get_node_or_null("/root/AuctionManager"):
		AuctionManager.listing_created.connect(func(_l): _on_auction_data_changed())
		AuctionManager.listing_bid_placed.connect(func(_l, _b, _a): _on_auction_data_changed())
		AuctionManager.listing_bought.connect(func(_l, _b): _on_auction_data_changed())
		AuctionManager.listing_settled.connect(func(_l, _w): _on_auction_data_changed())
		AuctionManager.listing_cancelled.connect(func(_l): _on_auction_data_changed())
		AuctionManager.revenue_claimed.connect(func(_a): _on_auction_data_changed())
		if AuctionManager.has_signal("server_action_result"):
			AuctionManager.server_action_result.connect(_on_server_auction_result)

func _process(delta: float) -> void:
	if not is_instance_valid(main_window) or not main_window.visible:
		return
	ticker_timer += delta
	# Cập nhật đồng hồ đếm ngược mỗi giây
	if ticker_timer >= 1.0:
		ticker_timer = 0.0
		_update_active_time_labels()

func _input(event: InputEvent) -> void:
	if Global.is_hotkey_blocked():
		return
	if is_instance_valid(main_window) and main_window.visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close_ui()
			get_viewport().set_input_as_handled()

func open_ui() -> void:
	visible = true
	if is_instance_valid(dark_overlay):
		dark_overlay.visible = true
	if is_instance_valid(main_window):
		main_window.visible = true
		UITheme.fit_centered_window(main_window, Vector2(820, 520), 0.92, 0.88)
	Global.bring_ui_to_front(self)
	if not is_inside_tree() or not is_node_ready():
		return
	_update_player_lt_counter()
	_switch_tab(current_tab)
	GameSFX.play("equip", -6.0)

func close_ui() -> void:
	if is_instance_valid(main_window):
		main_window.visible = false
	if is_instance_valid(dark_overlay):
		dark_overlay.visible = false
	selected_inv_slot_index = -1
	selected_item_data = {}

func _update_player_lt_counter() -> void:
	var breakdown = Global.get_linh_thach_breakdown()
	var unbound_val: int = breakdown.get("unbound", 0)
	var bound_val: int = breakdown.get("bound", 0)
	player_lt_counter.text = "Linh Thạch: %s LT (Khóa: %s LT)" % [
		_format_number(unbound_val), _format_number(bound_val)
	]

func _setup_filters() -> void:
	type_filter_option.clear()
	for t in TYPE_FILTERS:
		var display_name = t
		match t:
			"Tất cả loại": display_name = "Tất cả loại"
			"equipment": display_name = "Trang Bị"
			"potion": display_name = "Đan Dược"
			"ore": display_name = "Khoáng Thạch"
			"herb": display_name = "Dược Liệu"
			"cong_phap": display_name = "Công Pháp"
			"tran_ban": display_name = "Trận Bàn"
			"Linh Thạch": display_name = "Linh Thạch"
		type_filter_option.add_item(display_name)

	quality_filter_option.clear()
	for q in QUALITY_FILTERS:
		quality_filter_option.add_item(q)

func _switch_tab(tab_name: String) -> void:
	current_tab = tab_name
	market_panel.visible = (tab_name == "market")
	sell_panel.visible = (tab_name == "sell")
	my_listings_panel.visible = (tab_name == "my_listings")

	_style_tab_btn(btn_tab_market, tab_name == "market")
	_style_tab_btn(btn_tab_sell, tab_name == "sell")
	_style_tab_btn(btn_tab_my_listings, tab_name == "my_listings")

	_update_player_lt_counter()

	match tab_name:
		"market":
			_refresh_market_list()
		"sell":
			_refresh_sell_inventory()
			_reset_sell_form()
		"my_listings":
			_refresh_my_listings()

func _style_tab_btn(btn: Button, active: bool) -> void:
	var sb = StyleBoxFlat.new()
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	if active:
		sb.bg_color = Color(0.18, 0.16, 0.1, 0.95)
		sb.border_width_bottom = 2
		sb.border_color = Color(1.0, 0.85, 0.35, 1.0)
		btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
	else:
		sb.bg_color = Color(0.08, 0.1, 0.15, 0.8)
		sb.border_width_bottom = 1
		sb.border_color = Color(0.35, 0.45, 0.6, 0.5)
		btn.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))
	btn.add_theme_stylebox_override("normal", sb)

func _on_auction_data_changed() -> void:
	if not is_instance_valid(main_window) or not main_window.visible: return
	_update_player_lt_counter()
	match current_tab:
		"market": _refresh_market_list()
		"sell": _refresh_sell_inventory()
		"my_listings": _refresh_my_listings()

# Cập nhật thời gian còn lại trực tiếp trên các card
func _update_active_time_labels() -> void:
	var now = int(Time.get_unix_time_from_system())
	for card in market_list_vbox.get_children():
		if card.has_meta("end_time"):
			var end_t = int(card.get_meta("end_time"))
			var lbl_time = card.find_child("LblTimeLeft", true, false) as Label
			if lbl_time:
				lbl_time.text = "⏱ Còn lại: %s" % _format_time_remaining(end_t - now)
				if end_t - now <= 120:
					lbl_time.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3))

# ================= TAB 1: THỊ TRƯỜNG ĐẤU GIÁ =================
func _refresh_market_list() -> void:
	for child in market_list_vbox.get_children():
		child.queue_free()

	if not get_node_or_null("/root/AuctionManager"):
		return
	if AuctionManager.has_method("settle_expired_auctions"):
		AuctionManager.settle_expired_auctions()
	if AuctionManager.has_method("ensure_npc_market_stock"):
		AuctionManager.ensure_npc_market_stock()

	var all_listings: Array[Dictionary] = AuctionManager.get_listings()
	var kw = search_input.text.strip_edges().to_lower()
	var selected_type_idx = type_filter_option.selected
	var filter_type = TYPE_FILTERS[selected_type_idx] if selected_type_idx >= 0 and selected_type_idx < TYPE_FILTERS.size() else "Tất cả loại"
	var selected_qual_idx = quality_filter_option.selected
	var filter_qual = QUALITY_FILTERS[selected_qual_idx] if selected_qual_idx >= 0 and selected_qual_idx < QUALITY_FILTERS.size() else "Tất cả phẩm"

	var count_rendered: int = 0
	var my_name: String = Global.player_name
	var now = int(Time.get_unix_time_from_system())

	for l in all_listings:
		var item: Dictionary = l.get("item", {})
		var item_name: String = item.get("name", "Vật phẩm")
		var item_type: String = item.get("type", "")
		var item_qual: String = item.get("quality", "Hạ phẩm")
		var seller: String = l.get("seller", "Tu sĩ giang hồ")

		# Áp dụng bộ lọc
		if not kw.is_empty():
			if not (item_name.to_lower().contains(kw) or seller.to_lower().contains(kw)):
				continue

		if filter_type != "Tất cả loại":
			if not matches_market_type_filter(item_type, str(item.get("category", "")), filter_type):
				continue

		if filter_qual != "Tất cả phẩm":
			if Global.normalize_quality(item_qual) != Global.normalize_quality(filter_qual):
				continue

		_render_market_card(l, my_name, now)
		count_rendered += 1

	if count_rendered == 0:
		var empty_lbl = Label.new()
		empty_lbl.text = "Không tìm thấy vật phẩm nào phù hợp trên sàn đấu giá."
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
		market_list_vbox.add_child(empty_lbl)

func _render_market_card(listing: Dictionary, my_name: String, now: int) -> void:
	var item: Dictionary = VatPham.normalize_equipment_item(listing.get("item", {}))
	var listing_id: String = listing.get("id", "")
	var item_name: String = item.get("name", "Vật phẩm")
	var item_qual: String = item.get("quality", "Hạ phẩm")
	var count: int = int(listing.get("count", 1))
	var current_bid: int = int(listing.get("current_bid", 0))
	var current_bidder: String = str(listing.get("current_bidder", ""))
	var buyout_price: int = int(listing.get("buyout_price", current_bid * 3))
	var end_time: int = int(listing.get("end_time", 0))
	var seller: String = listing.get("seller", "Tu sĩ")
	var is_mine: bool = (seller == my_name)

	var panel = PanelContainer.new()
	panel.set_meta("end_time", end_time)
	var sb = StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.bg_color = Color(0.08, 0.11, 0.17, 0.85)
	sb.border_width_left = 2
	sb.border_color = Global.get_quality_color(item_qual)
	panel.add_theme_stylebox_override("panel", sb)

	var hbox = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	panel.add_child(hbox)

	# Icon 3D phối màu đồng bộ 1:1
	var icon_rect = TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(44, 44)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture = VatPham.get_item_texture(item)
	hbox.add_child(icon_rect)

	# Cột 1: Thông tin vật phẩm & Thời gian
	var vbox_info = VBoxContainer.new()
	vbox_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_info.add_theme_constant_override("separation", 3)
	hbox.add_child(vbox_info)

	var lbl_name = Label.new()
	lbl_name.text = "【%s】 %s (x%d)" % [item_qual, item_name, count]
	lbl_name.clip_text = true
	lbl_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_name.add_theme_color_override("font_color", Global.get_quality_color(item_qual))
	lbl_name.add_theme_font_size_override("font_size", 13)
	vbox_info.add_child(lbl_name)

	var req_txt: String = VatPham.format_class_requirement_text(item, Global.selected_class)
	if not req_txt.is_empty():
		var lbl_req = Label.new()
		lbl_req.text = req_txt
		lbl_req.clip_text = true
		lbl_req.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var chk := VatPham.can_class_equip(item, Global.selected_class)
		lbl_req.add_theme_color_override("font_color", Color(0.55, 0.95, 0.85) if bool(chk.get("ok", true)) else Color(1.0, 0.58, 0.35))
		lbl_req.add_theme_font_size_override("font_size", 10)
		vbox_info.add_child(lbl_req)

	var lbl_seller = Label.new()
	lbl_seller.text = "Người bán: %s %s" % [seller, "(Bản thân)" if is_mine else ""]
	lbl_seller.clip_text = true
	lbl_seller.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl_seller.add_theme_color_override("font_color", Color(0.55, 0.75, 0.95))
	lbl_seller.add_theme_font_size_override("font_size", 11)
	vbox_info.add_child(lbl_seller)

	var lbl_time = Label.new()
	lbl_time.name = "LblTimeLeft"
	var remain_sec = maxi(0, end_time - now)
	lbl_time.text = "⏱ Còn lại: %s" % _format_time_remaining(remain_sec)
	lbl_time.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4) if remain_sec < 120 else Color(0.4, 0.95, 0.7))
	lbl_time.add_theme_font_size_override("font_size", 11)
	vbox_info.add_child(lbl_time)

	# Cột 2: Giá hiện tại & Người dẫn đầu
	var vbox_bid = VBoxContainer.new()
	vbox_bid.custom_minimum_size = Vector2(170, 0)
	vbox_bid.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_child(vbox_bid)

	var lbl_cur_bid = Label.new()
	lbl_cur_bid.text = "Giá cao nhất: %s LT" % _format_number(current_bid)
	lbl_cur_bid.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	lbl_cur_bid.add_theme_font_size_override("font_size", 13)
	vbox_bid.add_child(lbl_cur_bid)

	var lbl_leader = Label.new()
	if current_bidder.is_empty():
		lbl_leader.text = "Chưa có ai trả giá"
		lbl_leader.add_theme_color_override("font_color", Color(0.65, 0.7, 0.75))
	else:
		var is_my_bid = (current_bidder == my_name)
		lbl_leader.text = "Dẫn đầu: %s %s" % [current_bidder, "(Bạn)" if is_my_bid else ""]
		lbl_leader.add_theme_color_override("font_color", Color(0.4, 1.0, 0.5) if is_my_bid else Color(1.0, 0.7, 0.4))
	lbl_leader.add_theme_font_size_override("font_size", 11)
	vbox_bid.add_child(lbl_leader)

	var lbl_buyout = Label.new()
	lbl_buyout.text = "Mua ngay: %s LT" % _format_number(buyout_price)
	lbl_buyout.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	lbl_buyout.add_theme_font_size_override("font_size", 11)
	vbox_bid.add_child(lbl_buyout)

	# Cột 3: Nút Thao tác (Trả Giá / Mua Ngay / Hủy)
	var vbox_actions = VBoxContainer.new()
	vbox_actions.custom_minimum_size = Vector2(120, 0)
	vbox_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox_actions.add_theme_constant_override("separation", 4)
	hbox.add_child(vbox_actions)

	if is_mine:
		var btn_cancel = Button.new()
		btn_cancel.custom_minimum_size = Vector2(110, 28)
		btn_cancel.focus_mode = Control.FOCUS_NONE
		btn_cancel.text = "Hủy Rao Bán"
		_style_small_btn(btn_cancel, Color(0.9, 0.4, 0.4))
		btn_cancel.pressed.connect(func(): _cancel_listing_action(listing_id))
		vbox_actions.add_child(btn_cancel)
	else:
		# Nút Trả Giá (+5% hoặc +5 LT)
		var btn_bid = Button.new()
		btn_bid.custom_minimum_size = Vector2(110, 26)
		btn_bid.focus_mode = Control.FOCUS_NONE
		var step = maxi(5, int(ceil(current_bid * 0.05)))
		var next_bid = current_bid if current_bidder.is_empty() else current_bid + step
		btn_bid.text = "Đấu Giá (%s)" % _format_number(next_bid)
		_style_small_btn(btn_bid, Color(0.4, 0.85, 1.0))
		btn_bid.pressed.connect(func(): _bid_listing_action(listing_id, next_bid))
		vbox_actions.add_child(btn_bid)

		# Nút Mua Ngay
		var btn_buyout = Button.new()
		btn_buyout.custom_minimum_size = Vector2(110, 26)
		btn_buyout.focus_mode = Control.FOCUS_NONE
		btn_buyout.text = "Mua Ngay"
		_style_small_btn(btn_buyout, Color(1.0, 0.85, 0.35))
		btn_buyout.pressed.connect(func(): _buy_listing_action(listing_id))
		vbox_actions.add_child(btn_buyout)

	market_list_vbox.add_child(panel)

func _on_server_auction_result(action: String, success: bool, message: String, _extra: Dictionary) -> void:
	if not is_instance_valid(lbl_status):
		return
	if success:
		if action == "create" or action == "buyout":
			GameSFX.play("craft", -3.0)
		elif action == "cancel":
			GameSFX.play("equip", -5.0)
		else:
			GameSFX.play("rune", -3.0)
		lbl_status.text = message
		lbl_status.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
		if action == "create":
			_reset_sell_form()
	else:
		GameSFX.play("slam", -6.0)
		lbl_status.text = message
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
	_update_player_lt_counter()
	_refresh_market_list()
	if current_tab == "sell":
		_refresh_sell_inventory()
	elif current_tab == "my_listings":
		_refresh_my_listings()

func _bid_listing_action(listing_id: String, bid_amount: int) -> void:
	if not get_node_or_null("/root/AuctionManager"): return
	var res = AuctionManager.place_bid(listing_id, Global.player_name, bid_amount)
	if bool(res.get("pending_server", false)):
		lbl_status.text = str(res.get("message", "⏳ Đang gửi lên Server..."))
		lbl_status.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
		return
	if res.get("success", false):
		GameSFX.play("rune", -3.0)
		lbl_status.text = res.get("message", "Trả giá thành công!")
		lbl_status.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
	else:
		GameSFX.play("slam", -6.0)
		lbl_status.text = res.get("message", "Trả giá thất bại!")
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
	_update_player_lt_counter()
	_refresh_market_list()

func _buy_listing_action(listing_id: String) -> void:
	if not get_node_or_null("/root/AuctionManager"): return
	var res = AuctionManager.buy_item(listing_id, Global.player_name)
	if bool(res.get("pending_server", false)):
		lbl_status.text = str(res.get("message", "⏳ Đang gửi lên Server..."))
		lbl_status.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
		return
	if res.get("success", false):
		GameSFX.play("craft", -3.0)
		lbl_status.text = res.get("message", "Mua thành công!")
		lbl_status.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
	else:
		GameSFX.play("slam", -6.0)
		lbl_status.text = res.get("message", "Mua thất bại!")
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
	_update_player_lt_counter()
	_refresh_market_list()

func _cancel_listing_action(listing_id: String) -> void:
	if not get_node_or_null("/root/AuctionManager"): return
	var res = AuctionManager.cancel_listing(listing_id, Global.player_name)
	if bool(res.get("pending_server", false)):
		lbl_status.text = str(res.get("message", "⏳ Đang gửi lên Server..."))
		lbl_status.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
		return
	if res.get("success", false):
		GameSFX.play("equip", -5.0)
		lbl_status.text = res.get("message", "Đã hủy đơn!")
		lbl_status.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
	else:
		GameSFX.play("slam", -6.0)
		lbl_status.text = res.get("message", "Hủy thất bại!")
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
	_refresh_market_list()
	if current_tab == "my_listings":
		_refresh_my_listings()

# ================= TAB 2: TREO BÁN VẬT PHẨM =================
func _refresh_sell_inventory() -> void:
	for c in inv_list_vbox.get_children():
		c.queue_free()

	var slots = Global.inventory_slots
	var items_found: int = 0

	for i in range(slots.size()):
		var it = slots[i]
		if it == null or it.is_empty():
			continue
		var it_name: String = it.get("name", "")
		var it_qual: String = it.get("quality", "Hạ phẩm")
		var it_count: int = max(1, int(it.get("count", 1)))
		var it_type: String = it.get("type", "")

		# Không cho bán trực tiếp đồng tiền Linh Thạch
		if it_type == "Linh Thạch":
			continue

		# Không cho phép bán vật phẩm Khóa
		if bool(it.get("is_bound", false)):
			continue

		var btn = Button.new()
		btn.custom_minimum_size = Vector2(0, 40)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.focus_mode = Control.FOCUS_NONE
		var eq_chk := VatPham.can_class_equip(it, Global.selected_class)
		var mismatch_tag := " [Lệch hệ]" if (it_type == "Pháp Bảo" and not bool(eq_chk.get("ok", true))) else ""
		btn.text = "【%s】 %s%s  (SL: %d)" % [it_qual, it_name, mismatch_tag, it_count]
		btn.icon = VatPham.get_item_texture(it)
		btn.expand_icon = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var req_tt := VatPham.format_class_requirement_text(it, Global.selected_class)
		if not req_tt.is_empty():
			btn.tooltip_text = req_tt

		var is_selected = (selected_inv_slot_index == i)
		_style_inv_item_btn(btn, is_selected, Global.get_quality_color(it_qual))

		var slot_idx = i
		btn.pressed.connect(func(): _select_inv_item_for_sell(slot_idx))
		inv_list_vbox.add_child(btn)
		items_found += 1

	if items_found == 0:
		var empty_lbl = Label.new()
		empty_lbl.text = "Túi đồ không có vật phẩm nào có thể treo bán."
		empty_lbl.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
		inv_list_vbox.add_child(empty_lbl)

func _select_inv_item_for_sell(slot_idx: int) -> void:
	selected_inv_slot_index = slot_idx
	if slot_idx < 0 or slot_idx >= Global.inventory_slots.size():
		_reset_sell_form()
		return

	var it = Global.inventory_slots[slot_idx]
	if it == null:
		_reset_sell_form()
		return

	selected_item_data = it
	var it_name = it.get("name", "Vật phẩm")
	var it_qual = it.get("quality", "Hạ phẩm")
	var it_count = max(1, int(it.get("count", 1)))

	lbl_selected_item.text = "Đang chọn: 【%s】 %s (Có: %d)" % [it_qual, it_name, it_count]
	lbl_selected_item.add_theme_color_override("font_color", Global.get_quality_color(it_qual))

	spin_qty.max_value = it_count
	spin_qty.value = 1

	# Lấy giới hạn min/max giá sàn
	if get_node_or_null("/root/AuctionManager"):
		var bounds = AuctionManager.get_item_price_bounds(it)
		var min_p = bounds.min_price
		var max_p = bounds.max_price
		var base_p = bounds.base_price
		spin_price.min_value = min_p
		spin_price.max_value = max_p
		spin_price.value = base_p
		if lbl_price_range:
			lbl_price_range.text = "Khung giá sàn quy định: %s ~ %s LT/món" % [_format_number(min_p), _format_number(max_p)]
			lbl_price_range.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))

	_update_tax_estimate()
	_refresh_sell_inventory()

func _reset_sell_form() -> void:
	selected_inv_slot_index = -1
	selected_item_data = {}
	lbl_selected_item.text = "Chưa chọn vật phẩm"
	lbl_selected_item.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0))
	spin_qty.value = 1
	spin_qty.max_value = 1
	spin_price.min_value = 1
	spin_price.max_value = 9999999
	spin_price.value = 50
	if lbl_price_range:
		lbl_price_range.text = "Khoảng giá sàn quy định: Chưa chọn vật phẩm"
		lbl_price_range.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	option_duration.selected = 1 # 60 phút
	_update_tax_estimate()

func _update_tax_estimate() -> void:
	var qty: int = int(spin_qty.value)
	var price: int = int(spin_price.value)
	var total: int = qty * price
	var tax_rate: float = float(AuctionManager.TAX_RATE) if AuctionManager else 0.08
	var tax: int = int(ceil(total * tax_rate))
	var list_fee: int = int(AuctionManager.get_listing_fee(total)) if (AuctionManager and AuctionManager.has_method("get_listing_fee")) else maxi(2, int(ceil(total * 0.02)))
	var payout: int = total - tax
	var dur_idx: int = option_duration.selected
	var dur_min: int = DURATION_VALUES[dur_idx] if dur_idx >= 0 and dur_idx < DURATION_VALUES.size() else 60
	lbl_tax_estimate.text = "Giá khởi điểm: %s LT | Thời gian: %d phút\nPhí niêm yết (2%%): %s LT | Phí sàn (%d%%): %s LT\nThực nhận dự tính: %s LT (khi bán thành công)" % [
		_format_number(total), dur_min, _format_number(list_fee), int(round(tax_rate * 100.0)), _format_number(tax), _format_number(payout)
	]

func _on_confirm_list_pressed() -> void:
	if selected_inv_slot_index < 0 or selected_item_data.is_empty():
		lbl_status.text = "Vui lòng chọn vật phẩm cần bán trong túi đồ trước!"
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
		return

	var cur_item = Global.inventory_slots[selected_inv_slot_index]
	if cur_item == null or cur_item.get("name", "") != selected_item_data.get("name", ""):
		lbl_status.text = "Vật phẩm đã thay đổi, vui lòng chọn lại!"
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
		_reset_sell_form()
		return

	var sell_qty: int = int(spin_qty.value)
	var unit_price: int = int(spin_price.value)
	var start_price: int = unit_price * sell_qty
	var cur_cnt: int = max(1, int(cur_item.get("count", 1)))
	var dur_idx: int = option_duration.selected
	var duration_min: int = DURATION_VALUES[dur_idx] if dur_idx >= 0 and dur_idx < DURATION_VALUES.size() else 60

	if sell_qty <= 0 or sell_qty > cur_cnt:
		lbl_status.text = "Số lượng bán không hợp lệ!"
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
		return

	# Treo lên sàn đấu giá (Online -> Server xác thực kho & trừ phí; Offline -> xử lý cục bộ)
	var item_name_lbl: String = str(cur_item.get("name", ""))
	var res = AuctionManager.request_list_item_from_slot(selected_inv_slot_index, sell_qty, start_price, duration_min)
	if bool(res.get("pending_server", false)):
		lbl_status.text = str(res.get("message", "⏳ Đang gửi lên Server..."))
		lbl_status.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
		return
	if res.get("success", false):
		var players_a := get_tree().get_nodes_in_group("player")
		if not players_a.is_empty() and players_a[0].has_method("save_data_to_global"):
			players_a[0].call("save_data_to_global")
		GameSFX.play("craft", -3.0)
		lbl_status.text = "Đã mở đấu giá %d %s (Tổng khởi điểm %d LT, thời gian %d phút)!" % [
			sell_qty, item_name_lbl, start_price, duration_min
		]
		lbl_status.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
		_reset_sell_form()
		_refresh_sell_inventory()
	else:
		lbl_status.text = res.get("message", "Treo bán thất bại!")
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))

# ================= TAB 3: GIAN HÀNG CỦA TÔI =================
func _refresh_my_listings() -> void:
	for c in my_listings_vbox.get_children():
		c.queue_free()

	if not get_node_or_null("/root/AuctionManager"): return

	var my_name: String = Global.player_name
	var pending_lt: int = AuctionManager.get_pending_revenue(my_name)
	var pending_it_cnt: int = AuctionManager.get_pending_items(my_name).size()
	var item_note: String = ("  |  Vật phẩm chờ nhận: %d" % pending_it_cnt) if pending_it_cnt > 0 else ""
	lbl_pending_revenue.text = "Lợi nhuận bán hàng chờ nhận: %s Linh Thạch (Đã trừ 8%% thuế)%s" % [_format_number(pending_lt), item_note]
	btn_claim_revenue.disabled = (pending_lt <= 0 and pending_it_cnt <= 0)

	var my_listings: Array[Dictionary] = AuctionManager.get_my_listings(my_name)
	if my_listings.is_empty():
		var empty_lbl = Label.new()
		empty_lbl.text = "Ngươi hiện không có đơn hàng nào đang treo trên sàn."
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
		my_listings_vbox.add_child(empty_lbl)
		return

	var now = int(Time.get_unix_time_from_system())

	for l in my_listings:
		var item: Dictionary = l.get("item", {})
		var listing_id: String = l.get("id", "")
		var item_name: String = item.get("name", "Vật phẩm")
		var item_qual: String = item.get("quality", "Hạ phẩm")
		var count: int = int(l.get("count", 1))
		var current_bid: int = int(l.get("current_bid", 0))
		var current_bidder: String = str(l.get("current_bidder", ""))
		var end_time: int = int(l.get("end_time", 0))

		var panel = PanelContainer.new()
		var sb = StyleBoxFlat.new()
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		sb.bg_color = Color(0.08, 0.11, 0.17, 0.85)
		sb.border_width_left = 2
		sb.border_color = Global.get_quality_color(item_qual)
		panel.add_theme_stylebox_override("panel", sb)

		var hbox = HBoxContainer.new()
		panel.add_child(hbox)

		var lbl = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var leader_str = "Chưa có ai" if current_bidder.is_empty() else current_bidder
		lbl.text = "【%s】 %s (x%d) — Giá cao nhất: %s LT (%s) — Còn lại: %s" % [
			item_qual, item_name, count, _format_number(current_bid), leader_str, _format_time_remaining(maxi(0, end_time - now))
		]
		lbl.add_theme_color_override("font_color", Global.get_quality_color(item_qual))
		lbl.add_theme_font_size_override("font_size", 12)
		hbox.add_child(lbl)

		var btn_cancel = Button.new()
		btn_cancel.custom_minimum_size = Vector2(110, 30)
		btn_cancel.text = "Hủy Rao Bán"
		_style_small_btn(btn_cancel, Color(0.9, 0.4, 0.4))
		btn_cancel.disabled = not current_bidder.is_empty() # Đã có người trả giá thì cấm hủy
		btn_cancel.pressed.connect(func(): _cancel_listing_action(listing_id))
		hbox.add_child(btn_cancel)

		my_listings_vbox.add_child(panel)

func _on_claim_revenue_pressed() -> void:
	if not get_node_or_null("/root/AuctionManager"): return
	var res = AuctionManager.claim_pending_revenue(Global.player_name)
	if bool(res.get("pending_server", false)):
		lbl_status.text = str(res.get("message", "⏳ Đang nhận từ kho Server..."))
		lbl_status.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
		return
	if res.get("success", false):
		GameSFX.play("rune", -3.0)
		lbl_status.text = res.get("message", "Đã nhận tiền thành công!")
		lbl_status.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
	else:
		GameSFX.play("slam", -6.0)
		lbl_status.text = res.get("message", "Nhận thất bại!")
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
	_update_player_lt_counter()
	_refresh_my_listings()

# ================= HỖ TRỢ STYLE & ĐỊNH DẠNG =================
func _style_small_btn(btn: Button, border_col: Color) -> void:
	var sb = StyleBoxFlat.new()
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.bg_color = Color(0.12, 0.16, 0.22, 0.95)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 2
	sb.border_color = border_col
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_color_override("font_color", border_col.lerp(Color.WHITE, 0.3))

func _style_inv_item_btn(btn: Button, selected: bool, qual_col: Color) -> void:
	var sb = StyleBoxFlat.new()
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.border_width_left = 2 if selected else 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(1.0, 0.85, 0.35) if selected else Color(0.3, 0.4, 0.55, 0.5)
	sb.bg_color = Color(0.18, 0.16, 0.1, 0.9) if selected else Color(0.08, 0.1, 0.15, 0.8)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_color_override("font_color", qual_col)

func _format_time_remaining(total_seconds: int) -> String:
	if total_seconds <= 0:
		return "Đã kết thúc"
	var m: int = int(floori(total_seconds / 60.0))
	var s: int = total_seconds % 60
	if m >= 60:
		var h: int = int(floori(m / 60.0))
		var rem_m: int = m % 60
		return "%02d:%02d:%02d" % [h, rem_m, s]
	return "%02d:%02d" % [m, s]

func _format_number(n: int) -> String:
	var s := str(n)
	var res := ""
	var cnt := 0
	for i in range(s.length() - 1, -1, -1):
		res = s[i] + res
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			res = "." + res
	return res
