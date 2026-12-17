extends CanvasLayer

@export var open_hotkey: Key = KEY_NONE

@onready var panel: PanelContainer = $Panel
@onready var title_label: Label = $Panel/VBoxContainer/Header/TitleLabel
@onready var btn_close: Button = $Panel/VBoxContainer/Header/BtnClose
@onready var header_info_label: Label = $Panel/VBoxContainer/InfoLabel
@onready var mode_bar: HBoxContainer = $Panel/VBoxContainer/ModeBar
@onready var btn_mode_shop: Button = $Panel/VBoxContainer/ModeBar/BtnModeShop
@onready var btn_mode_bounty: Button = $Panel/VBoxContainer/ModeBar/BtnModeBounty
@onready var btn_sell_junk: Button = $Panel/VBoxContainer/ModeBar/BtnSellJunk
@onready var btn_realm_ha: Button = $Panel/VBoxContainer/RealmBar/BtnRealmHa
@onready var btn_realm_thuong: Button = $Panel/VBoxContainer/RealmBar/BtnRealmThuong
@onready var btn_realm_tien: Button = $Panel/VBoxContainer/RealmBar/BtnRealmTien
@onready var list_container: VBoxContainer = $Panel/VBoxContainer/ScrollContainer/ListContainer
@onready var status_label: Label = $Panel/VBoxContainer/StatusLabel

const SHOP_ITEMS: Array[Dictionary] = VatPham.SHOP_ITEMS

const MAX_DAILY_BOUNTIES: int = 10
const BOUNTY_QUESTS: Array[Dictionary] = [
	{"id": "ha_1", "tab": "Hạ Giới", "min_realm": 0, "title": "Trừ Yêu Thanh Vân Sơn", "desc": "Tiêu diệt 5 yêu thú bất kỳ.", "target_kills": 5, "reward_stones": 25, "reward_stone_qual": "Hạ phẩm", "reward_exp": 300},
	{"id": "ha_2", "tab": "Hạ Giới", "min_realm": 0, "title": "Thanh Trừng Sơn Lâm", "desc": "Tiêu diệt 15 yêu thú Hạ Giới.", "target_kills": 15, "reward_stones": 70, "reward_stone_qual": "Hạ phẩm", "reward_exp": 1000},
	{"id": "thuong_1", "tab": "Thượng Giới", "min_realm": 5, "title": "Săn Yêu Vạn Yêu Sâm Lâm", "desc": "Tiêu diệt 10 yêu thú Thượng Giới.", "target_kills": 10, "reward_stones": 180, "reward_stone_qual": "Hạ phẩm", "reward_exp": 4500},
	{"id": "thuong_2", "tab": "Thượng Giới", "min_realm": 5, "title": "Bình Định Yêu Triều", "desc": "Tiêu diệt 25 yêu thú Thượng Giới.", "target_kills": 25, "reward_stones": 420, "reward_stone_qual": "Hạ phẩm", "reward_exp": 12000},
	{"id": "tien_1", "tab": "Tiên Giới", "min_realm": 10, "title": "Chinh Phạt Cửu Trùng Thiên", "desc": "Tiêu diệt 15 hung thú Tiên Giới.", "target_kills": 15, "reward_stones": 650, "reward_stone_qual": "Hạ phẩm", "reward_exp": 40000},
	{"id": "tien_2", "tab": "Tiên Giới", "min_realm": 10, "title": "Trấn Áp Thái Cổ Ma Thần", "desc": "Tiêu diệt 30 hung thú Tiên Giới.", "target_kills": 30, "reward_stones": 1250, "reward_stone_qual": "Hạ phẩm", "reward_exp": 100000}
]

var mode_buttons: Dictionary = {}
var realm_buttons: Dictionary = {}
var current_mode: String = "shop"
var current_realm_tab: String = "Hạ Giới"
var is_npc_locked_mode: bool = false
const REFRESH_SHOP_COST: int = 50
const MAX_SELL_SLOTS: int = 12
const SELL_BASE_PRICES: Dictionary = {
	"Hạ phẩm": 6,
	"Trung phẩm": 16,
	"Thượng phẩm": 42,
	"Cực phẩm": 110,
	"Tiên phẩm": 260,
	"Hậu Thiên Linh Bảo": 520,
	"Tiên Thiên Linh Bảo": 1050,
	"Thánh Khí": 2200
}
var staged_sell_indices: Array[int] = []
var dynamic_cong_phap_stock: Dictionary = {"Hạ Giới": [], "Thượng Giới": [], "Tiên Giới": []}
var btn_refresh_shop: Button = null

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

func _apply_static_localized_labels() -> void:
	if btn_mode_shop:
		btn_mode_shop.text = _ltx("Thương Hội")
	if btn_mode_bounty:
		btn_mode_bounty.text = _lt("PT_TAB_BOUNTY", "Treo Thưởng")
	if btn_sell_junk:
		btn_sell_junk.text = _lt("PT_TAB_SELL", "💰 Bán Đồ")
	var btn_ex: Button = mode_buttons.get("exchange") as Button
	if is_instance_valid(btn_ex):
		btn_ex.text = _lt("PT_TAB_EXCHANGE", "💎 Đổi Ngọc")
	if is_instance_valid(btn_refresh_shop):
		btn_refresh_shop.text = _lt("PT_BTN_REFRESH", "Làm Mới ({0} LT)", [REFRESH_SHOP_COST])
	if btn_realm_ha:
		btn_realm_ha.text = _ltx("Hạ Giới")
	if btn_realm_thuong:
		btn_realm_thuong.text = _ltx("Thượng Giới")
	if btn_realm_tien:
		btn_realm_tien.text = _ltx("Tiên Giới")
	if status_label and status_label.text == "Chào mừng đạo hữu đến với Thiên Cơ Phường Thị!":
		status_label.text = _lt("PT_WELCOME_MARKET", "Chào mừng đạo hữu đến với Thiên Cơ Phường Thị!")

func _on_language_changed(_lang: String) -> void:
	_apply_static_localized_labels()
	if is_instance_valid(panel) and panel.visible:
		refresh_ui()

func _ready() -> void:
	layer = 55
	visible = true
	panel.visible = false
	Global.register_focusable_ui(self, panel)
	mode_buttons = {"shop": btn_mode_shop, "bounty": btn_mode_bounty, "sell": btn_sell_junk}
	realm_buttons = {"Hạ Giới": btn_realm_ha, "Thượng Giới": btn_realm_thuong, "Tiên Giới": btn_realm_tien}

	apply_ancient_ui_styling()

	if btn_close: btn_close.pressed.connect(close_panel)
	if btn_mode_shop: btn_mode_shop.pressed.connect(func(): current_mode = "shop"; staged_sell_indices.clear(); GameSFX.play("equip", -7.0); refresh_ui())
	if btn_mode_bounty: btn_mode_bounty.pressed.connect(func(): current_mode = "bounty"; staged_sell_indices.clear(); GameSFX.play("equip", -7.0); refresh_ui())
	if btn_mode_shop:
		btn_mode_shop.text = _ltx("Thương Hội")
	if btn_mode_bounty:
		btn_mode_bounty.text = _lt("PT_TAB_BOUNTY", "Treo Thưởng")
	if btn_sell_junk:
		btn_sell_junk.text = _lt("PT_TAB_SELL", "💰 Bán Đồ")
		btn_sell_junk.pressed.connect(func():
			current_mode = "sell"
			GameSFX.play("equip", -7.0)
			refresh_ui()
		)

	if mode_bar:
		mode_bar.add_theme_constant_override("separation", 6)
		var btn_ex := mode_bar.get_node_or_null("BtnExchangeJade") as Button
		if not btn_ex:
			btn_ex = Button.new()
			btn_ex.name = "BtnExchangeJade"
			mode_bar.add_child(btn_ex)
		btn_ex.text = _lt("PT_TAB_EXCHANGE", "💎 Đổi Ngọc")
		btn_ex.custom_minimum_size = Vector2(0, 34)
		btn_ex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_ex.clip_text = true
		_apply_gold_button_style(btn_ex, false)
		btn_ex.pressed.connect(func():
			current_mode = "exchange"
			GameSFX.play("equip", -7.0)
			refresh_ui()
		)
		mode_buttons["exchange"] = btn_ex

		btn_refresh_shop = mode_bar.get_node_or_null("BtnRefreshShop") as Button
		if not btn_refresh_shop:
			btn_refresh_shop = Button.new()
			btn_refresh_shop.name = "BtnRefreshShop"
			mode_bar.add_child(btn_refresh_shop)
		btn_refresh_shop.text = _lt("PT_BTN_REFRESH", "Làm Mới ({0} LT)", [REFRESH_SHOP_COST])
		btn_refresh_shop.custom_minimum_size = Vector2(0, 34)
		btn_refresh_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_refresh_shop.clip_text = true
		_apply_gold_button_style(btn_refresh_shop, false)
		btn_refresh_shop.pressed.connect(func():
			if _count_all_linh_thach() < REFRESH_SHOP_COST:
				GameSFX.play("slam", -6.0)
				status_label.text = _lt("PT_ERR_REFRESH_LT", "Không đủ {0} Linh Thạch để làm mới sạp!", [REFRESH_SHOP_COST])
				status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
				return
			_spend_linh_thach(REFRESH_SHOP_COST)
			refresh_cong_phap_stock()
			GameSFX.play("craft", -4.0)
			refresh_ui()
			status_label.text = _lt("PT_OK_REFRESH", "Đã tiêu {0} Linh Thạch để làm mới ngẫu nhiên sạp Công Pháp!", [REFRESH_SHOP_COST])
			status_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.6))
		)

	refresh_cong_phap_stock()

	for r_tab in realm_buttons.keys():
		var btn: Button = realm_buttons[r_tab]
		if btn:
			var captured: String = r_tab
			btn.pressed.connect(func(): current_realm_tab = captured; GameSFX.play("equip", -7.0); refresh_ui())
	_apply_static_localized_labels()
	var loc = get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed") and not loc.language_changed.is_connected(_on_language_changed):
		loc.language_changed.connect(_on_language_changed)

func _apply_gold_button_style(btn: Button, is_primary: bool = false) -> void:
	UITheme.apply_gold_button(btn, is_primary)

func _make_card_style(border_col: Color, border_w: int = 1) -> StyleBoxFlat:
	return UITheme.make_card_style(border_col, border_w)

func apply_ancient_ui_styling() -> void:
	UITheme.apply_ancient_window(panel, Vector2(740, 500))
	UITheme.ensure_modal_backdrop(self, panel)

	var vbox = panel.get_node_or_null("VBoxContainer") as VBoxContainer
	if vbox:
		vbox.add_theme_constant_override("separation", 8)
		if not vbox.get_node_or_null("XianxiaHeaderDivider"):
			var div := UITheme.make_header_divider()
			vbox.add_child(div)
			var hdr_node := vbox.get_node_or_null("Header")
			if hdr_node:
				vbox.move_child(div, hdr_node.get_index() + 1)

	if title_label:
		title_label.text = _lt("PT_TITLE_MARKET", "✦ THIÊN CƠ PHƯỜNG THỊ ✦")
		title_label.add_theme_font_size_override("font_size", UITheme.fs(16, 17))
		title_label.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)

	if btn_close:
		UITheme.apply_close_button(btn_close)

	if header_info_label:
		header_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		header_info_label.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
		header_info_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))

	var tab_h: float = 40.0 if UITheme.is_mobile() else 34.0
	for b in [btn_mode_shop, btn_mode_bounty, btn_sell_junk, btn_realm_ha, btn_realm_thuong, btn_realm_tien]:
		if b:
			b.custom_minimum_size = Vector2(0, tab_h)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.clip_text = true
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
			_apply_gold_button_style(b, b == btn_sell_junk)

	if list_container:
		list_container.add_theme_constant_override("separation", 6)

	if status_label:
		status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status_label.add_theme_font_size_override("font_size", 12)
		status_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))

func _get_bounty_state() -> Dictionary:
	if not Global.has_meta("bounty_state"):
		Global.set_meta("bounty_state", {})
	return Global.get_meta("bounty_state")

static func record_monster_kill() -> void:
	Global.record_monster_kill()

func _input(event: InputEvent) -> void:
	if Global.is_hotkey_blocked():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if open_hotkey != KEY_NONE and event.keycode == open_hotkey:
			is_npc_locked_mode = false
			toggle_panel()
			get_viewport().set_input_as_handled()
		elif panel.visible and event.keycode == KEY_ESCAPE:
			close_panel()
			get_viewport().set_input_as_handled()

func open_for_npc(mode: String, realm_tab: String) -> void:
	is_npc_locked_mode = true
	current_mode = mode
	current_realm_tab = realm_tab
	panel.visible = true
	Global.bring_ui_to_front(self)
	if get_node_or_null("/root/GameSFX"):
		GameSFX.play("equip", -6.0)
	refresh_ui()

func close_panel() -> void:
	panel.visible = false
	is_npc_locked_mode = false
	staged_sell_indices.clear()

func toggle_panel() -> void:
	panel.visible = not panel.visible
	if panel.visible:
		Global.bring_ui_to_front(self)
		if get_node_or_null("/root/GameSFX"):
			GameSFX.play("equip", -6.0)
		refresh_ui()
	else:
		is_npc_locked_mode = false
		staged_sell_indices.clear()

func _update_mode_visibility() -> void:
	if is_instance_valid(btn_refresh_shop):
		btn_refresh_shop.visible = (current_mode == "shop")
	var realm_bar := panel.get_node_or_null("VBoxContainer/RealmBar") as Control
	if realm_bar:
		realm_bar.visible = (current_mode != "sell" and current_mode != "exchange")

	if is_npc_locked_mode:
		if current_mode == "shop" or current_mode == "sell":
			if title_label:
				title_label.text = _lt("PT_TITLE_TRADE_SELL", "✦ THƯƠNG HỘI GIAO DỊCH — QUẦY THU MUA ✦") if current_mode == "sell" else _lt("PT_TITLE_TRADE", "✦ THƯƠNG HỘI GIAO DỊCH ✦")
			if mode_bar:
				mode_bar.visible = true
			if btn_mode_shop:
				btn_mode_shop.visible = true
			if btn_mode_bounty:
				btn_mode_bounty.visible = false
			if btn_sell_junk:
				btn_sell_junk.visible = true
			if status_label and current_mode == "shop":
				status_label.text = _lt("PT_WELCOME_TRADE", "Chào mừng đạo hữu đến với Thương Hội Giao Dịch!")
		else:
			if title_label:
				title_label.text = _lt("PT_TITLE_BOUNTY", "✦ BẢNG TREO THƯỞNG ✦")
			if mode_bar:
				mode_bar.visible = false
			if status_label:
				status_label.text = _lt("PT_WELCOME_BOUNTY", "Nhận ủy thác trừ yêu để nhận Linh Thạch và Tu Vi!")
	else:
		if title_label:
			title_label.text = _lt("PT_TITLE_MARKET_SELL", "✦ THIÊN CƠ PHƯỜNG THỊ — QUẦY THU MUA ✦") if current_mode == "sell" else _lt("PT_TITLE_MARKET", "✦ THIÊN CƠ PHƯỜNG THỊ ✦")
		if mode_bar:
			mode_bar.visible = true
		if btn_mode_shop:
			btn_mode_shop.visible = true
		if btn_mode_bounty:
			btn_mode_bounty.visible = true
		if btn_sell_junk:
			btn_sell_junk.visible = true

func refresh_ui() -> void:
	_apply_static_localized_labels()
	_update_mode_visibility()

	var realm_idx: int = clamp(Global.realm_index, 0, Global.REALM_NAMES.size() - 1)
	var bd: Dictionary = Global.get_linh_thach_breakdown()
	header_info_label.text = _lt("PT_INFO_BAR", "Cảnh giới: {0} (Tầng {1})  |  💎 Tiên Ngọc: {2}  |  💠 Không Khóa: {3}  |  🔒 Khóa: {4}", [
		_ltx(Global.REALM_NAMES[realm_idx]), Global.sub_layer, int(bd["tien_ngoc"]), int(bd["unbound"]), int(bd["bound"])
	])
	for m_key in mode_buttons.keys():
		if mode_buttons[m_key]:
			mode_buttons[m_key].modulate = Color(1.0, 0.85, 0.25) if m_key == current_mode else Color.WHITE
	for r_key in realm_buttons.keys():
		if realm_buttons[r_key]:
			realm_buttons[r_key].modulate = Color(0.45, 0.95, 1.0) if r_key == current_realm_tab else Color.WHITE

	for c in list_container.get_children():
		c.queue_free()

	if current_mode == "shop":
		_build_shop_rows()
	elif current_mode == "sell":
		_build_npc_sell_counter()
	elif current_mode == "exchange":
		_build_tien_ngoc_exchange_ui()
	else:
		_build_bounty_rows()
	if is_instance_valid(panel):
		UITheme.fit_centered_window(panel, Vector2(740, 500), 0.92, 0.88)

func _build_tien_ngoc_exchange_ui() -> void:
	var intro := Label.new()
	intro.text = _lt("PT_EXCH_HDR", "💎 QUẦY ĐỔI TIÊN NGỌC → LINH THẠCH KHÔNG KHÓA (Đổi 1 chiều · Tỷ lệ: 1 Tiên Ngọc = 10 Hạ phẩm = 1 Trung phẩm LT)")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 12)
	intro.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	list_container.add_child(intro)

	var packs: Array[Dictionary] = [
		{"jade": 1,    "reward": _lt("PT_EXCH_MID", "1 Trung phẩm Linh Thạch (Không Khóa)"), "color": Color(0.75, 0.92, 1.0)},
		{"jade": 10,   "reward": _lt("PT_EXCH_HIGH", "1 Thượng phẩm Linh Thạch (Không Khóa)"), "color": Color(0.35, 0.96, 0.55)},
		{"jade": 100,  "reward": _lt("PT_EXCH_SUP", "1 Cực phẩm Linh Thạch (Không Khóa)"), "color": Color(0.30, 0.80, 1.0)},
		{"jade": 1000, "reward": _lt("PT_EXCH_IMM", "1 Tiên phẩm Linh Thạch (Không Khóa)"), "color": Color(0.88, 0.42, 1.0)},
	]
	for pk in packs:
		var jade_cost: int = int(pk["jade"])
		var col: Color = pk["color"]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _make_card_style(col, 1))
		list_container.add_child(row)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)

		var lbl := Label.new()
		lbl.text = _lt("PT_EXCH_ROW", "💎 {0} Tiên Ngọc  →  💠 {1}", [jade_cost, str(pk["reward"])])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.modulate = col
		hb.add_child(lbl)

		var btn := Button.new()
		btn.text = _lt("PT_BTN_EXCH_NOW", "Đổi Ngay")
		btn.custom_minimum_size = Vector2(115, 38)
		btn.disabled = (Global.tien_ngoc < jade_cost)
		_apply_gold_button_style(btn, true)
		var cap_jade: int = jade_cost
		btn.pressed.connect(func():
			var res: Dictionary = Global.exchange_tien_ngoc_to_linh_thach(cap_jade)
			if res.get("success") == true:
				GameSFX.play("craft", -3.0)
				status_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.60))
			else:
				GameSFX.play("slam", -6.0)
				status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
			status_label.text = _ltx(str(res.get("message", "")))
			refresh_ui()
		)
		hb.add_child(btn)

func refresh_cong_phap_stock() -> void:
	dynamic_cong_phap_stock["Hạ Giới"] = _generate_realm_cong_phap_stock("Hạ Giới")
	dynamic_cong_phap_stock["Thượng Giới"] = _generate_realm_cong_phap_stock("Thượng Giới")
	dynamic_cong_phap_stock["Tiên Giới"] = _generate_realm_cong_phap_stock("Tiên Giới")

func _generate_realm_cong_phap_stock(realm: String) -> Array[Dictionary]:
	var stock: Array[Dictionary] = []
	var pool_qualities: Array[String] = []
	var min_realm_req: int = 0

	match realm:
		"Hạ Giới":
			pool_qualities = ["Hạ phẩm", "Trung phẩm", "Thượng phẩm", "Cực phẩm"]
			min_realm_req = 0
		"Thượng Giới":
			pool_qualities = ["Thượng phẩm", "Cực phẩm", "Tiên phẩm", "Hậu Thiên Linh Bảo"]
			min_realm_req = 5
		"Tiên Giới":
			pool_qualities = ["Tiên phẩm", "Hậu Thiên Linh Bảo", "Tiên Thiên Linh Bảo", "Thánh Khí"]
			min_realm_req = 10

	var price_map: Dictionary = {
		"Hạ phẩm": 40,
		"Trung phẩm": 100,
		"Thượng phẩm": 300,
		"Cực phẩm": 800,
		"Tiên phẩm": 2000,
		"Hậu Thiên Linh Bảo": 5000,
		"Tiên Thiên Linh Bảo": 10000,
		"Thánh Khí": 25000
	}

	for i in range(3):
		var raw_q: String = pool_qualities[randi() % pool_qualities.size()]
		var safe_q: String = VatPham.clamp_quality_to_realm(raw_q, realm)
		var cp: Dictionary = VatPham.create_cong_phap(safe_q, "", realm)
		var cost: int = int(price_map.get(safe_q, 100))
		stock.append({
			"tab": realm,
			"min_realm": min_realm_req,
			"cost": cost,
			"desc": "Công pháp tu luyện: " + cp.get("stat_label", ""),
			"item": cp,
			"is_dynamic": true
		})
	return stock

func _build_shop_rows() -> void:
	var player_realm: int = Global.realm_index
	for entry in SHOP_ITEMS:
		if entry["tab"] != current_realm_tab: continue
		_render_shop_entry(entry, player_realm)

	var dyn_list: Array = dynamic_cong_phap_stock.get(current_realm_tab, [])
	for entry in dyn_list:
		_render_shop_entry(entry, player_realm)

func _render_shop_entry(entry: Dictionary, player_realm: int) -> void:
	var item_dict: Dictionary = VatPham.normalize_equipment_item(entry["item"])
	var cost: int = int(entry["cost"])
	var req_realm: int = int(entry["min_realm"])
	var req_name: String = Global.REALM_NAMES[clamp(req_realm, 0, Global.REALM_NAMES.size() - 1)]
	var unlocked: bool = player_realm >= req_realm
	var q_color: Color = Global.get_quality_color(str(item_dict.get("quality", "Hạ phẩm")))

	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _make_card_style(q_color if unlocked else Color(0.45, 0.40, 0.35, 0.7), 1))
	list_container.add_child(row)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	row.add_child(hbox)

	var icon_rect := TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(40, 40)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture = VatPham.get_item_texture(item_dict)
	hbox.add_child(icon_rect)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 3)
	hbox.add_child(info_vb)

	var lbl_name := Label.new()
	lbl_name.text = _lt("PT_ITEM_ROW", "[{0}] {1} — Giá: {2}", [_ltx(str(item_dict["type"])), _ltx(str(item_dict["name"])), _ltx(VatPham.format_linh_thach_price(cost))])
	lbl_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_name.custom_minimum_size = Vector2(140, 0)
	lbl_name.add_theme_font_size_override("font_size", 13)
	lbl_name.modulate = q_color if unlocked else Color(1.0, 0.45, 0.45)
	info_vb.add_child(lbl_name)

	var lbl_desc := Label.new()
	lbl_desc.text = _lt("PT_ITEM_REQ", "{0} (Yêu cầu: {1})", [_ltx(str(entry["desc"])), _ltx(req_name)])
	lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_desc.custom_minimum_size = Vector2(140, 0)
	lbl_desc.add_theme_font_size_override("font_size", 11)
	lbl_desc.modulate = Color(0.82, 0.88, 0.96)
	info_vb.add_child(lbl_desc)

	var req_txt: String = VatPham.format_class_requirement_text(item_dict, Global.selected_class)
	if not req_txt.is_empty():
		var lbl_req := Label.new()
		lbl_req.text = _ltx(req_txt)
		lbl_req.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_req.custom_minimum_size = Vector2(140, 0)
		lbl_req.add_theme_font_size_override("font_size", 10)
		var chk := VatPham.can_class_equip(item_dict, Global.selected_class)
		lbl_req.modulate = Color(0.55, 0.95, 0.85) if bool(chk.get("ok", true)) else Color(1.0, 0.62, 0.38)
		info_vb.add_child(lbl_req)

	var btn_buy := Button.new()
	btn_buy.custom_minimum_size = Vector2(120, 42)
	btn_buy.add_theme_font_size_override("font_size", 11)
	_apply_gold_button_style(btn_buy, unlocked)
	if not unlocked:
		btn_buy.text = _lt("PT_BTN_LOW_REALM", "Chưa Đủ\nCảnh Giới")
		btn_buy.disabled = true
	else:
		btn_buy.text = _lt("PT_BTN_BUY", "Mua ({0} LT)", [cost])
		var captured: Dictionary = entry
		btn_buy.pressed.connect(func(): _on_buy_item(captured))
	hbox.add_child(btn_buy)

func _build_bounty_rows() -> void:
	var player_realm: int = Global.realm_index
	var state := _get_bounty_state()
	for q in BOUNTY_QUESTS:
		if q["tab"] != current_realm_tab: continue
		var q_id: String = q["id"]
		var target_kills: int = int(q["target_kills"])
		var unlocked: bool = player_realm >= int(q["min_realm"])
		var q_prog: Dictionary = state.get(q_id, {"status": "available", "kills": 0})
		var q_status: String = q_prog.get("status", "available")
		var cur_kills: int = int(q_prog.get("kills", 0))

		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _make_card_style(Color(0.85, 0.68, 0.28, 0.85) if unlocked else Color(0.45, 0.40, 0.35, 0.7), 1))
		list_container.add_child(row)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		row.add_child(hbox)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 3)
		hbox.add_child(info_vb)

		var lbl_title := Label.new()
		lbl_title.text = _lt("PT_BNT_PROG_ROW", "{0} (Tiến độ: {1}/{2})", [_ltx(str(q["title"])), min(cur_kills, target_kills), target_kills])
		lbl_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_title.custom_minimum_size = Vector2(140, 0)
		lbl_title.add_theme_font_size_override("font_size", 13)
		lbl_title.modulate = Color(1.0, 0.88, 0.42) if unlocked else Color(0.75, 0.75, 0.78)
		info_vb.add_child(lbl_title)

		var lbl_desc := Label.new()
		lbl_desc.text = _lt("PT_BNT_ROW", "{0} | Thưởng: +{1} {2} Linh Thạch & +{3} Tu Vi", [_ltx(str(q["desc"])), q["reward_stones"], _ltx(str(q["reward_stone_qual"])), q["reward_exp"]])
		lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_desc.custom_minimum_size = Vector2(140, 0)
		lbl_desc.add_theme_font_size_override("font_size", 11)
		lbl_desc.modulate = Color(0.82, 0.88, 0.96)
		info_vb.add_child(lbl_desc)

		var btn_act := Button.new()
		btn_act.custom_minimum_size = Vector2(125, 42)
		btn_act.add_theme_font_size_override("font_size", 11)
		_apply_gold_button_style(btn_act, unlocked)
		var captured_q: Dictionary = q
		if not unlocked:
			btn_act.text = _lt("PT_BNT_LOCKED", "Chưa Mở Khóa")
			btn_act.disabled = true
		elif q_status == "available":
			btn_act.text = _lt("PT_BNT_ACCEPT", "Nhận Nhiệm Vụ")
			btn_act.pressed.connect(func():
				state[q_id] = {"status": "active", "kills": 0}
				GameSFX.play("equip", -6.0)
				refresh_ui()
				var qm = get_node_or_null("/root/QuestManager")
				if qm and qm.has_method("refresh_bounty_tracker"):
					qm.refresh_bounty_tracker()
				status_label.text = _lt("PT_BNT_ACCEPTED_MSG", "Đã nhận ủy thác: {0}", [_ltx(str(captured_q["title"]))])
				status_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
			)
		elif q_status == "active":
			if cur_kills >= target_kills:
				btn_act.text = _lt("PT_BNT_CLAIM", "Nhận Thưởng!")
				btn_act.modulate = Color(0.45, 1.0, 0.5)
				btn_act.pressed.connect(func(): _claim_bounty_reward(captured_q))
			else:
				btn_act.text = _lt("PT_BNT_IN_PROG", "Đang Làm ({0}/{1})", [cur_kills, target_kills])
				btn_act.disabled = true
		hbox.add_child(btn_act)

func _on_buy_item(entry: Dictionary) -> void:
	var cost: int = maxi(1, int(entry.get("cost", 0)))
	var req_realm: int = int(entry.get("min_realm", 0))
	if Global.realm_index < req_realm:
		GameSFX.play("slam", -6.0)
		status_label.text = _lt("PT_ERR_BUY_REALM", "Chưa đủ cảnh giới để mua vật phẩm này!")
		status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
		return
	var item_copy: Dictionary = VatPham.normalize_equipment_item(entry["item"])
	item_copy["_skip_gather_quest"] = true
	# Khóa hàng mua từ NPC Phường Thị để tuyệt đối cấm rửa LT Khóa -> LT Không Khóa qua Sàn Đấu Giá!
	item_copy["is_bound"] = true
	var bound_before: int = int(Global.get_linh_thach_breakdown().get("bound", 0))
	if _count_all_linh_thach() < cost:
		GameSFX.play("slam", -6.0)
		status_label.text = _lt("PT_ERR_NO_CURR", "Không đủ {0}!", [_ltx(VatPham.format_linh_thach_price(cost))])
		status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
		return
	if not Global.can_add_item_to_inventory(item_copy):
		GameSFX.play("slam", -6.0)
		status_label.text = _lt("PT_ERR_BAG_FULL", "Túi đồ đã đầy (49/49 ô)!")
		status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
		return
	if not _spend_linh_thach(cost):
		GameSFX.play("slam", -6.0)
		status_label.text = _lt("PT_ERR_SPEND_FAIL", "Trừ Linh Thạch thất bại!")
		status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
		return
	if not _give_item(item_copy):
		Global.add_linh_thach_value(cost, bound_before > 0)
		GameSFX.play("slam", -6.0)
		status_label.text = _lt("PT_ERR_BAG_REFUND", "Túi đồ đã đầy (49/49 ô), đã hoàn trả Linh Thạch!")
		status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
		return
	if entry.get("is_dynamic") == true:
		var stock: Array = dynamic_cong_phap_stock.get(current_realm_tab, [])
		stock.erase(entry)
	var players_b := get_tree().get_nodes_in_group("player")
	if not players_b.is_empty() and players_b[0].has_method("save_data_to_global"):
		players_b[0].call("save_data_to_global")
	GameSFX.play("craft", -4.0)
	refresh_ui()
	var extra_note := ""
	var eq_chk := VatPham.can_class_equip(item_copy, Global.selected_class)
	if not bool(eq_chk.get("ok", true)):
		extra_note = _lt("PT_MISMATCH_NOTE", " · (Lệch hệ — giữ túi/bán/đấu giá)")
	status_label.text = _lt("PT_BUY_OK", "Đã mua: {0} (-{1}){2}", [_ltx(str(item_copy["name"])), _ltx(VatPham.format_linh_thach_price(cost)), extra_note])
	status_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))

func _claim_bounty_reward(q: Dictionary) -> void:
	var state := _get_bounty_state()
	var q_prog: Dictionary = state.get(q["id"], {})
	if str(q_prog.get("status", "")) != "active" or int(q_prog.get("kills", 0)) < int(q["target_kills"]):
		refresh_ui()
		return
	var today_str: String = Time.get_date_string_from_system()
	var prev_date: String = str(state.get("_daily_date", ""))
	if prev_date.is_empty() or today_str > prev_date:
		state["_daily_date"] = today_str
		state["_daily_count"] = 0
	var used_today: int = int(state.get("_daily_count", 0))
	if used_today >= MAX_DAILY_BOUNTIES:
		GameSFX.play("slam", -6.0)
		status_label.text = _lt("PT_BNT_DAILY_CAP", "Đã đạt giới hạn {0}/{1} nhiệm vụ Treo Thưởng hôm nay!", [used_today, MAX_DAILY_BOUNTIES])
		status_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.32))
		return
	var lt_val: int = maxi(1, int(q["reward_stones"]))
	if not Global.can_fit_linh_thach_value(lt_val, true):
		GameSFX.play("slam", -6.0)
		status_label.text = _lt("PT_BNT_BAG_FULL", "Túi đồ đầy (49/49 ô), không thể nhận thưởng!")
		status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
		return
	Global.add_linh_thach_value(lt_val, true)
	state["_daily_count"] = used_today + 1
	state[q["id"]] = {"status": "available", "kills": 0}
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0].has_method("add_exp"):
		players[0].add_exp(int(q["reward_exp"]))
	var sm_b := get_node_or_null("/root/SectManager")
	if sm_b and sm_b.has_method("add_contribution"):
		sm_b.call("add_contribution", int(q.get("reward_contrib", 25)))
	GameSFX.play("craft", -3.0)
	refresh_ui()
	var qm = get_node_or_null("/root/QuestManager")
	if qm and qm.has_method("refresh_bounty_tracker"):
		qm.refresh_bounty_tracker()
	status_label.text = _lt("PT_BNT_DONE_MSG", "Hoàn thành ({0}/{1} hôm nay)! Nhận +{2} (Khóa) & +{3} Tu Vi", [used_today + 1, MAX_DAILY_BOUNTIES, _ltx(VatPham.format_linh_thach_price(lt_val)), q["reward_exp"]])
	status_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))

func _get_live_inventory() -> Array:
	var scene := get_tree().current_scene
	if scene:
		var ui = scene.find_child("CharacterUI", true, false)
		if ui and "inventory_slots" in ui:
			return ui.inventory_slots
	return Global.inventory_slots

func _is_item_sellable(item: Variant) -> bool:
	if not (item is Dictionary) or item.is_empty():
		return false
	var t := str(item.get("type", ""))
	if t == "Linh Thạch":
		return false
	return true

func get_item_sell_price(item: Dictionary) -> int:
	if not _is_item_sellable(item):
		return 0
	var t := str(item.get("type", ""))
	if t == "Phế Liệu":
		return maxi(1, int(item.get("count", 1)))
	var norm_q := Global.normalize_quality(str(item.get("quality", "Hạ phẩm")))
	var base_p: int = int(SELL_BASE_PRICES.get(norm_q, 6))
	var is_gear: bool = t in ["Pháp Bảo", "Y Phục", "Nón Mão", "Phụ Kiện", "Giày", "Trận Bàn", "Công Pháp"]
	var unit_p: int = base_p
	if not is_gear:
		if t in ["Thảo Dược", "Khoáng Thạch"]:
			unit_p = maxi(1, int(round(float(base_p) * 0.15)))
		elif t == "Đan Dược":
			unit_p = maxi(2, int(round(float(base_p) * 0.25)))
		elif t == "Nguyên Liệu Boss":
			unit_p = maxi(8, int(round(float(base_p) * 0.40)))
		else:
			unit_p = maxi(1, int(round(float(base_p) * 0.20)))
	else:
		var enh_lv: int = VatPham.get_enhance_level(item)
		if enh_lv > 0:
			unit_p = int(round(float(unit_p) * (1.0 + float(enh_lv) * 0.12)))
	var qty: int = maxi(1, int(item.get("count", 1)))
	return maxi(1, unit_p * qty)

func stage_item_for_sell(inv_idx: int) -> bool:
	var inv := _get_live_inventory()
	if inv_idx < 0 or inv_idx >= inv.size():
		return false
	if inv_idx in staged_sell_indices:
		return false
	if staged_sell_indices.size() >= MAX_SELL_SLOTS:
		GameSFX.play("slam", -6.0)
		status_label.text = _lt("PT_SELL_FULL", "Quầy thu mua NPC đã đầy ({0}/{1} ô)! Hãy bấm Xác Nhận Bán trước.", [MAX_SELL_SLOTS, MAX_SELL_SLOTS])
		status_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.35))
		return false
	if not _is_item_sellable(inv[inv_idx]):
		return false
	staged_sell_indices.append(inv_idx)
	GameSFX.play("equip", -7.0)
	refresh_ui()
	return true

func unstage_item_for_sell(inv_idx: int) -> void:
	if inv_idx in staged_sell_indices:
		staged_sell_indices.erase(inv_idx)
		GameSFX.play("equip", -8.0)
		refresh_ui()

func stage_low_tier_items() -> int:
	var inv := _get_live_inventory()
	var added: int = 0
	for i in range(inv.size()):
		if staged_sell_indices.size() >= MAX_SELL_SLOTS:
			break
		if i in staged_sell_indices:
			continue
		var item = inv[i]
		if _is_item_sellable(item) and str(item.get("type", "")) != "Nguyên Liệu Boss" and Global.normalize_quality(str(item.get("quality", ""))) == "Hạ phẩm":
			staged_sell_indices.append(i)
			added += 1
	if added > 0:
		GameSFX.play("equip", -6.0)
		status_label.text = _lt("PT_SELL_QUICK_OK", "Đã đặt nhanh {0} món Hạ phẩm lên quầy NPC! Kiểm tra rồi bấm Xác Nhận Bán.", [added])
		status_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	else:
		GameSFX.play("slam", -6.0)
		status_label.text = _lt("PT_SELL_QUICK_NONE", "Không còn đồ Hạ phẩm nào để đặt thêm (hoặc quầy đã đầy).")
		status_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.35))
	refresh_ui()
	return added

func confirm_sell_staged_items() -> Dictionary:
	var inv := _get_live_inventory()
	var total_lt: int = 0
	var sold_slots: int = 0
	var valid_indices: Array[int] = []
	for idx in staged_sell_indices:
		if idx >= 0 and idx < inv.size() and _is_item_sellable(inv[idx]):
			var it: Dictionary = inv[idx]
			total_lt += get_item_sell_price(it)
			valid_indices.append(idx)
	if valid_indices.is_empty():
		GameSFX.play("slam", -6.0)
		status_label.text = _lt("PT_SELL_EMPTY_ERR", "Hãy chọn trang bị từ túi bên trái đặt vào ô thu mua của NPC trước!")
		status_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.35))
		return {"success": false, "sold": 0, "lt": 0}

	for idx in valid_indices:
		inv[idx] = null
		sold_slots += 1
	staged_sell_indices.clear()

	# Siết chống lạm phát: Bán đồ cho NPC Thương Hội LUÔN trả Linh Thạch KHÓA!
	# (Muốn nhận Linh Thạch Không Khóa phải giao dịch với người chơi qua Sàn Đấu Giá, đánh Boss Thế Giới hoặc đổi Tiên Ngọc.)
	if total_lt > 0:
		Global.add_linh_thach_value(total_lt, true)
	var scene := get_tree().current_scene
	if scene:
		var ui = scene.find_child("CharacterUI", true, false)
		if ui and ui.has_method("refresh_inventory_ui"):
			ui.call("refresh_inventory_ui")
	var players_s := get_tree().get_nodes_in_group("player")
	if not players_s.is_empty() and players_s[0].has_method("save_data_to_global"):
		players_s[0].call("save_data_to_global")
	GameSFX.play("craft", -3.0)
	refresh_ui()
	status_label.text = _lt("PT_SELL_OK", "✦ Giao dịch thành công! Đã bán {0} món cho NPC Thương Hội (+{1} Linh Thạch)!", [sold_slots, total_lt])
	status_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.58))
	return {"success": true, "sold": sold_slots, "lt": total_lt}

func _build_npc_sell_counter() -> void:
	var inv := _get_live_inventory()
	# Lọc bỏ các chỉ số đã bị xóa khỏi túi
	var cleaned: Array[int] = []
	for idx in staged_sell_indices:
		if idx >= 0 and idx < inv.size() and _is_item_sellable(inv[idx]):
			cleaned.append(idx)
	staged_sell_indices = cleaned

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_container.add_child(cols)

	# === CỘT TRÁI: TÚI TRANG BỊ CỦA NGƯỜI CHƠI (CLICK ĐỂ ĐẶT VÀO Ô NPC MUA) ===
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.55, 0.85, 1.0, 0.78), 2))
	cols.add_child(left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 6)
	left_panel.add_child(left_vb)

	var l_hdr := Label.new()
	l_hdr.text = _lt("PT_SELL_BAG_HDR", "🎒 Túi Đồ Của Bạn (Chạm chọn để đặt lên quầy bán)")
	l_hdr.add_theme_font_size_override("font_size", 11)
	l_hdr.add_theme_color_override("font_color", Color(0.62, 0.92, 1.0))
	left_vb.add_child(l_hdr)

	var bag_grid := GridContainer.new()
	bag_grid.columns = 3
	bag_grid.add_theme_constant_override("h_separation", 5)
	bag_grid.add_theme_constant_override("v_separation", 5)
	left_vb.add_child(bag_grid)

	var unit_ss: String = _lt("UNIT_SS", "LT")
	var shown_bag: int = 0
	for i in range(inv.size()):
		if i in staged_sell_indices:
			continue
		var item = inv[i]
		if not _is_item_sellable(item):
			continue
		shown_bag += 1
		var price: int = get_item_sell_price(item)
		var q_col: Color = Global.get_quality_color(str(item.get("quality", "Hạ phẩm")))
		var qty: int = maxi(1, int(item.get("count", 1)))
		var disp_name: String = _ltx(str(item.get("name", "Vật Phẩm")))
		var b := Button.new()
		b.custom_minimum_size = Vector2(98, 56)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 9)
		b.clip_text = true
		b.text = "%s%s\n+%d %s" % [disp_name, (" x%d" % qty) if qty > 1 else "", price, unit_ss]
		b.icon = VatPham.get_item_texture(item)
		b.expand_icon = true
		b.modulate = q_col
		var cls_hint: String = _ltx(VatPham.format_class_requirement_text(item, Global.selected_class))
		var extra_tt: String = ("\n" + cls_hint) if not cls_hint.is_empty() else ""
		b.tooltip_text = _lt("PT_SELL_ITEM_TIP", "[{0}] {1}{2}\nGiá thu mua: +{3} Linh Thạch\n(Chạm để đặt vào quầy NPC)", [_ltx(str(item.get("quality", ""))), disp_name, extra_tt, price])
		UITheme.apply_gold_button(b, false, q_col)
		var cap_i: int = i
		b.pressed.connect(func(): stage_item_for_sell(cap_i))
		bag_grid.add_child(b)

	if shown_bag == 0:
		var empty_l := Label.new()
		empty_l.text = _lt("PT_SELL_NO_ITEMS", "Không có trang bị/vật phẩm nào có thể bán trong túi.")
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_l.add_theme_font_size_override("font_size", 11)
		empty_l.add_theme_color_override("font_color", Color(0.75, 0.80, 0.86))
		left_vb.add_child(empty_l)

	# === CỘT PHẢI: 12 Ô THU MUA PHÍA NPC THƯƠNG HỘI ===
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _make_card_style(UITheme.GOLD_BRIGHT, 2))
	cols.add_child(right_panel)

	var right_vb := VBoxContainer.new()
	right_vb.add_theme_constant_override("separation", 6)
	right_panel.add_child(right_vb)

	var r_hdr := Label.new()
	r_hdr.text = _lt("PT_SELL_CTR_HDR", "🏪 Quầy Thu Mua Của NPC ({0}/{1} ô · Chạm ô để lấy lại)", [staged_sell_indices.size(), MAX_SELL_SLOTS])
	r_hdr.add_theme_font_size_override("font_size", 11)
	r_hdr.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	right_vb.add_child(r_hdr)

	var npc_grid := GridContainer.new()
	npc_grid.columns = 3
	npc_grid.add_theme_constant_override("h_separation", 6)
	npc_grid.add_theme_constant_override("v_separation", 6)
	right_vb.add_child(npc_grid)

	var total_preview_lt: int = 0
	for slot_i in range(MAX_SELL_SLOTS):
		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = Vector2(98, 56)
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.add_theme_font_size_override("font_size", 9)
		slot_btn.clip_text = true
		if slot_i < staged_sell_indices.size():
			var inv_idx: int = staged_sell_indices[slot_i]
			var item: Dictionary = inv[inv_idx]
			var price: int = get_item_sell_price(item)
			total_preview_lt += price
			var q_col: Color = Global.get_quality_color(str(item.get("quality", "Hạ phẩm")))
			var s_disp_name: String = _ltx(str(item.get("name", "")))
			slot_btn.text = "%s\n+%d %s" % [s_disp_name, price, unit_ss]
			slot_btn.icon = VatPham.get_item_texture(item)
			slot_btn.expand_icon = true
			slot_btn.modulate = q_col
			slot_btn.tooltip_text = _lt("PT_SELL_SLOT_TIP", "Đang đặt bán: {0} (+{1} LT)\n(Chạm để rút về túi)", [s_disp_name, price])
			UITheme.apply_gold_button(slot_btn, true, q_col)
			var cap_idx: int = inv_idx
			slot_btn.pressed.connect(func(): unstage_item_for_sell(cap_idx))
		else:
			slot_btn.text = _lt("PT_SELL_EMPTY_SLOT", "Ô Trống")
			slot_btn.disabled = true
			slot_btn.modulate = Color(0.65, 0.70, 0.78, 0.75)
			UITheme.apply_gold_button(slot_btn, false, Color(0.45, 0.48, 0.56, 0.6))
		npc_grid.add_child(slot_btn)

	var sum_lbl := Label.new()
	sum_lbl.text = _lt("PT_SELL_TOTAL", "💎 Tổng Linh Thạch NPC Trả: +{0} LT ({1} món)", [total_preview_lt, staged_sell_indices.size()])
	sum_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sum_lbl.add_theme_font_size_override("font_size", 12)
	sum_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.62))
	right_vb.add_child(sum_lbl)

	var act_hb := HBoxContainer.new()
	act_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	act_hb.add_theme_constant_override("separation", 6)
	right_vb.add_child(act_hb)

	var btn_quick_low := Button.new()
	btn_quick_low.text = _lt("PT_SELL_BTN_LOW", "⚡ Đặt Hạ Phẩm")
	btn_quick_low.custom_minimum_size = Vector2(102, 32)
	btn_quick_low.focus_mode = Control.FOCUS_NONE
	btn_quick_low.add_theme_font_size_override("font_size", 10)
	UITheme.apply_gold_button(btn_quick_low, false, Color(0.65, 0.90, 1.0))
	btn_quick_low.pressed.connect(func(): stage_low_tier_items())
	act_hb.add_child(btn_quick_low)

	var btn_clear := Button.new()
	btn_clear.text = _lt("PT_SELL_BTN_CLEAR", "↩ Rút Hết")
	btn_clear.custom_minimum_size = Vector2(78, 32)
	btn_clear.focus_mode = Control.FOCUS_NONE
	btn_clear.add_theme_font_size_override("font_size", 10)
	btn_clear.disabled = staged_sell_indices.is_empty()
	UITheme.apply_gold_button(btn_clear, false, Color(1.0, 0.65, 0.45))
	btn_clear.pressed.connect(func(): staged_sell_indices.clear(); GameSFX.play("equip", -8.0); refresh_ui())
	act_hb.add_child(btn_clear)

	var btn_confirm := Button.new()
	btn_confirm.text = _lt("PT_SELL_BTN_CONFIRM", "💰 Xác Nhận Bán (+{0} LT)", [total_preview_lt])
	btn_confirm.custom_minimum_size = Vector2(142, 32)
	btn_confirm.focus_mode = Control.FOCUS_NONE
	btn_confirm.add_theme_font_size_override("font_size", 10)
	btn_confirm.disabled = staged_sell_indices.is_empty()
	UITheme.apply_gold_button(btn_confirm, not staged_sell_indices.is_empty(), Color(0.38, 0.96, 0.62))
	btn_confirm.pressed.connect(func(): confirm_sell_staged_items())
	act_hb.add_child(btn_confirm)

func _on_sell_low_tier_items() -> void:
	current_mode = "sell"
	stage_low_tier_items()

func _count_all_linh_thach() -> int:
	return Global.count_all_linh_thach()

func _spend_linh_thach(amount: int) -> bool:
	return Global.spend_linh_thach(amount)

func _give_item(item_data: Dictionary) -> bool:
	var scene := get_tree().current_scene
	if scene:
		var ui = scene.find_child("CharacterUI", true, false)
		if ui and ui.has_method("add_item"):
			return ui.add_item(item_data)
	return Global.add_item_to_inventory(item_data)