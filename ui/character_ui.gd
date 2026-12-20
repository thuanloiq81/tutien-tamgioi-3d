extends CanvasLayer

@onready var panel: Panel = $Panel
@onready var canh_gioi_label: Label = $Panel/CanhGioiLabel
@onready var stats_label: Label = $Panel/StatsLabel
@onready var inventory_grid: GridContainer = $Panel/InventoryGrid

@onready var slot_phap_bao: Button = $Panel/EquipmentSection/SlotPhapBao
@onready var slot_y_phuc: Button = $Panel/EquipmentSection/SlotYPhuc
@onready var slot_non_mao: Button = $Panel/EquipmentSection/SlotNonMao if has_node("Panel/EquipmentSection/SlotNonMao") else null
@onready var slot_phu_kien: Button = $Panel/EquipmentSection/SlotPhuKien
@onready var slot_giay: Button = $Panel/EquipmentSection/SlotGiay if has_node("Panel/EquipmentSection/SlotGiay") else null
@onready var slot_tran_ban: Button = $Panel/EquipmentSection/SlotTranBan if has_node("Panel/EquipmentSection/SlotTranBan") else null

var slot_cong_phap: Button = null
var btn_close_panel: Button = null
var btn_cong_phap_cultivate: Button = null
var cong_phap_popup: PanelContainer = null
var cp_title_lbl: Label = null
var cp_tier_lbl: Label = null
var cp_prog_bar: ProgressBar = null
var cp_prog_lbl: Label = null
var cp_bonus_lbl: Label = null
var cp_feedback_lbl: Label = null
var cp_btn_study: Button = null
var cp_btn_breakthrough: Button = null
var _cp_hold_active: bool = false
var _cp_hold_elapsed: float = 0.0
var _cp_hold_tick_accum: float = 0.0
var _cp_hold_ticks: int = 0
var _cp_hold_total_exp: int = 0
var _cp_hold_total_cost: int = 0
var _cp_hold_dirty: bool = false
var class_passive_label: Label = null
var material_summary_label: Label = null
var btn_do_kiep: Button = null
var tribulation_info_label: Label = null
var class_buttons: Dictionary = {}

var current_inventory_filter: String = "Tất cả"
var filter_buttons: Dictionary = {}
var is_outfit_tab_active: bool = false
var btn_outfit_tab: Button = null
var outfit_section: PanelContainer = null
var outfit_dye_buttons: Array[Button] = []
var outfit_list_box: VBoxContainer = null
var outfit_jade_label: Label = null
var outfit_feedback_label: Label = null

const OUTFIT_CATALOG: Array[Dictionary] = [
	{"id": "default", "name": "Đa Sắc Mặc Định (Theo Hệ Phái / Nguyên Bản)", "cost": 0, "desc": "Dùng bảng màu cơ bản ở trên cho mọi bộ trang phục đang mặc."}
]

var discard_popup: PanelContainer = null
var discard_title_label: Label = null
var discard_spin: SpinBox = null
var discard_slider: HSlider = null
var discard_target_index: int = -1
var item_detail_popup: PanelContainer = null
var item_detail_icon: TextureRect = null
var item_detail_title: Label = null
var item_detail_body: Label = null
var item_detail_btn_use: Button = null
var item_detail_btn_discard: Button = null
var item_detail_index: int = -1
var item_detail_equipped_slot: String = ""
var _inventory_scroll: ScrollContainer = null
var _right_col_vbox: VBoxContainer = null
var char_preview_3d: CharacterPreviewViewport3D = null
var _ui_sub_mode: String = "bag" # "character" (Ảnh 2: Tu Vi/Radar) | "bag" (Ảnh 3: Túi Đồ)
var _tu_vi_panel: PanelContainer = null
var _bag_content_vbox: VBoxContainer = null
var _meridian_diagram: UITheme.CultivationMeridianDiagram = null
var _radar_chart: UITheme.XianxiaRadarHexChart = null
var _tu_vi_exp_bar: ProgressBar = null
var _tu_vi_exp_lbl: Label = null
var _tu_vi_power_lbl: Label = null
var _btn_tu_vi_breakthrough: Button = null
var _bottom_nav_host: HBoxContainer = null

var is_open: bool = false
var player: Node = null
var inventory_slots: Array = []

const MAX_SLOTS: int = 49 # Lưới 7x7 (49 ô)
const MAX_STACK: int = 9999
const STACKABLE_TYPES: Array[String] = [
	"Thảo Dược", "Khoáng Thạch", "Linh Thạch", "Nguyên Liệu Boss", "Đan Dược", "Phế Liệu"
]
const GATHER_QUEST_TYPES: Array[String] = [
	"Thảo Dược", "Khoáng Thạch", "Nguyên Liệu", "herb", "ore", "material"
]

const CLASS_PHYSIQUE_NAMES: Dictionary = {
	"Kiếm Tu":   "⚔️ Kiếm Thể",
	"Pháp Tu":   "⚡ Linh Thể",
	"Thể Tu":    "🛡️ Hoang Thể",
	"Luyện Đan": "🧪 Dược Thể",
	"Luyện Khí": "🔨 Khôi Thể",
	"Trận Pháp": "🌀 Đạo Thể"
}

const CLASS_PHYSIQUE_FULL_NAMES: Dictionary = {
	"Kiếm Tu":   "⚔️ Hỗn Nguyên Kiếm Thể",
	"Pháp Tu":   "⚡ Cửu Tiêu Linh Thể",
	"Thể Tu":    "🛡️ Bất Diệt Hoang Thể",
	"Luyện Đan": "🧪 Dược Vương Thánh Thể",
	"Luyện Khí": "🔨 Thần Công Khôi Thể",
	"Trận Pháp": "🌀 Thiên Cơ Đạo Thể"
}

const CLASS_PASSIVES: Dictionary = {
	"Kiếm Tu":   "Nội tại [Hỗn Nguyên Kiếm Thể]: +15% Sát Thương (ATK) & +20% tốc độ ngự kiếm.",
	"Pháp Tu":   "Nội tại [Cửu Tiêu Linh Thể]: +25% Linh Lực tối đa (MAX_MP) & +15% tầm thi triển kỹ năng.",
	"Thể Tu":    "Nội tại [Bất Diệt Hoang Thể]: +25% Sinh Lực tối đa (MAX_HP) & +35% Phòng Thủ (DEF).",
	"Luyện Đan": "Nội tại [Dược Vương Thánh Thể]: +30% hiệu quả dùng Đan Dược, +10% HP, +15% MP & 20% nhảy bậc luyện đan.",
	"Luyện Khí": "Nội tại [Thần Công Khôi Thể]: +18% chỉ số từ Trang Bị, +5% ATK, +10% DEF & 20% thăng bậc rèn đồ.",
	"Trận Pháp": "Nội tại [Thiên Cơ Đạo Thể]: +30% chỉ số từ Trận Bàn, +10% MP, +0.15 Tốc Đánh & 20% thăng bậc luyện trận."
}

func _ready() -> void:
	layer = 60
	panel.visible = false
	Global.register_focusable_ui(self, panel)
	if Global.inventory_slots.size() < MAX_SLOTS:
		Global.inventory_slots.resize(MAX_SLOTS)
	inventory_slots = Global.inventory_slots

	apply_ancient_ui_styling()
	setup_fixed_layout_positions()
	setup_equipment_section()
	setup_inventory_header_and_filters()
	setup_inventory_slots()
	setup_outfit_section()
	setup_class_and_craft_section()
	_assemble_responsive_layout()
	setup_discard_popup()
	setup_item_detail_popup()
	setup_cong_phap_cultivation_popup()
	_connect_outfit_network_signals()
	var loc_c := get_node_or_null("/root/Loc")
	if loc_c and loc_c.has_signal("language_changed") and not loc_c.language_changed.is_connected(_on_char_language_changed):
		loc_c.language_changed.connect(_on_char_language_changed)
	refresh_inventory_ui.call_deferred()

func _lt(key: String, args: Array = []) -> String:
	var loc_c := get_node_or_null("/root/Loc")
	if loc_c and loc_c.has_method("t"):
		return str(loc_c.call("t", key, args))
	return key

func _ltx(vi_s: String) -> String:
	var loc_c := get_node_or_null("/root/Loc")
	if loc_c and loc_c.has_method("tx"):
		return str(loc_c.call("tx", vi_s))
	return vi_s

func _on_char_language_changed(_lang: String) -> void:
	refresh_class_ui()
	refresh_equipment_ui()
	refresh_inventory_ui()
	update_player_info()
	if is_instance_valid(cong_phap_popup) and cong_phap_popup.visible:
		refresh_cong_phap_popup()
	if is_outfit_tab_active:
		_refresh_outfit_section()
	var loc_c := get_node_or_null("/root/Loc")
	if loc_c and loc_c.has_method("apply_to_scene_tree"):
		loc_c.call("apply_to_scene_tree", self)

# TẠO STYLE VIỀN VÀNG DÙNG CACHE UITheme v2
func _apply_gold_slot_style(btn: Button, is_equipment: bool = false) -> void:
	if not btn: return
	btn.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn, is_equipment, UITheme.GOLD_BRIGHT if is_equipment else UITheme.GOLD_ANTIQUE)

# THIẾT KẾ GIAO DIỆN CỔ PHONG RESPONSIVE (NGỌC GIẢN / ĐẠO THƯ)
func apply_ancient_ui_styling() -> void:
	if not panel: return

	UITheme.apply_ancient_window(panel, Vector2(1060, 560))
	UITheme.ensure_modal_backdrop(self, panel)
	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(_relayout_responsive_character):
		vp.size_changed.connect(_relayout_responsive_character)

	btn_close_panel = panel.get_node_or_null("BtnClosePanel") as Button
	if not btn_close_panel:
		btn_close_panel = Button.new()
		btn_close_panel.name = "BtnClosePanel"
		panel.add_child(btn_close_panel)
	UITheme.apply_close_button(btn_close_panel)
	btn_close_panel.tooltip_text = "Đóng Túi Đồ"
	btn_close_panel.z_index = 25
	btn_close_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if not btn_close_panel.pressed.is_connected(_on_close_panel_pressed):
		btn_close_panel.pressed.connect(_on_close_panel_pressed)

	var title_lbl = panel.get_node_or_null("TitleLabel") as Label
	if title_lbl:
		title_lbl.text = "✦ THÔNG TIN ĐẠO TỬ ✦"
		title_lbl.add_theme_font_size_override("font_size", UITheme.fs(16, 17))
		title_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)

	if canh_gioi_label:
		canh_gioi_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		canh_gioi_label.add_theme_font_size_override("font_size", UITheme.fs(13, 14))
		canh_gioi_label.add_theme_color_override("font_color", Color(0.45, 0.95, 1.0))

	if stats_label:
		stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stats_label.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
		stats_label.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))

func setup_fixed_layout_positions() -> void:
	var equip_sec = panel.get_node_or_null("EquipmentSection")
	if equip_sec:
		equip_sec.add_theme_constant_override("separation", 6)

	if inventory_grid:
		inventory_grid.columns = 7
		inventory_grid.add_theme_constant_override("h_separation", 4)
		inventory_grid.add_theme_constant_override("v_separation", 4)

func _reparent_control(ctrl: Control, new_parent: Node) -> void:
	if not is_instance_valid(ctrl) or not is_instance_valid(new_parent):
		return
	if ctrl.get_parent() == new_parent:
		return
	if ctrl.get_parent():
		ctrl.get_parent().remove_child(ctrl)
	new_parent.add_child(ctrl)

func _assemble_responsive_layout() -> void:
	if not is_instance_valid(panel):
		return
	if panel.get_node_or_null("MainMargin"):
		_relayout_responsive_character()
		return

	var title_lbl := panel.get_node_or_null("TitleLabel") as Label
	var equip_sec := panel.get_node_or_null("EquipmentSection") as Control
	var class_sec := panel.get_node_or_null("ClassSection") as Control
	var header_box := panel.get_node_or_null("InventoryHeaderBox") as Control

	# Nền tranh thủy mặc Tiên Sơn & Đài Bát Quái (UITheme v4 — Ảnh 2 & 3)
	var bg_tex := UITheme.load_ui_tex(UITheme.TEX_BG_CHAR_SANCTUARY)
	if bg_tex != null and not panel.get_node_or_null("SanctuaryBackdrop"):
		var bg_rect := TextureRect.new()
		bg_rect.name = "SanctuaryBackdrop"
		bg_rect.texture = bg_tex
		bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_rect.offset_left = 10.0
		bg_rect.offset_top = 10.0
		bg_rect.offset_right = -10.0
		bg_rect.offset_bottom = -10.0
		bg_rect.modulate = Color(0.28, 0.34, 0.38, 0.34)
		bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(bg_rect)
		panel.move_child(bg_rect, 0)

	var margin := MarginContainer.new()
	margin.name = "MainMargin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	var main_vb := VBoxContainer.new()
	main_vb.name = "MainVBox"
	main_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vb.add_theme_constant_override("separation", 8)
	margin.add_child(main_vb)

	# 1. Header Bar
	var hdr_hb := HBoxContainer.new()
	hdr_hb.name = "HeaderBar"
	hdr_hb.add_theme_constant_override("separation", 8)
	main_vb.add_child(hdr_hb)
	if is_instance_valid(title_lbl):
		_reparent_control(title_lbl, hdr_hb)
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if is_instance_valid(btn_close_panel):
		_reparent_control(btn_close_panel, hdr_hb)
	main_vb.add_child(UITheme.make_header_divider())

	# 2. 2-Column Body (Trái: Thông tin + Trang bị + Độ Kiếp | Phải: Bộ lọc + Túi 7x7 / Ngoại Trang)
	var body_hb := HBoxContainer.new()
	body_hb.name = "BodyHBox"
	body_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 12)
	main_vb.add_child(body_hb)

	var left_scroll := ScrollContainer.new()
	left_scroll.name = "LeftScroll"
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_stretch_ratio = 0.50
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_hb.add_child(left_scroll)

	var left_vb := VBoxContainer.new()
	left_vb.name = "LeftVBox"
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 8)
	left_scroll.add_child(left_vb)

	var info_card := PanelContainer.new()
	info_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.GOLD_DIM, 1))
	left_vb.add_child(info_card)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 4)
	info_card.add_child(info_vb)
	if is_instance_valid(canh_gioi_label):
		_reparent_control(canh_gioi_label, info_vb)
		canh_gioi_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_instance_valid(stats_label):
		_reparent_control(stats_label, info_vb)
		stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var equip_card := PanelContainer.new()
	equip_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equip_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.GOLD_DIM, 1))
	left_vb.add_child(equip_card)

	var equip_wrap := VBoxContainer.new()
	equip_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equip_wrap.add_theme_constant_override("separation", 6)
	equip_card.add_child(equip_wrap)

	var equip_hdr := Label.new()
	equip_hdr.text = "✦ XEM TRƯỚC 3D & TRANG BỊ ĐANG MẶC (Chạm ô để xem)"
	equip_hdr.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	equip_hdr.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	equip_wrap.add_child(equip_hdr)

	var equip_split := HBoxContainer.new()
	equip_split.name = "EquipPreviewSplit"
	equip_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equip_split.add_theme_constant_override("separation", 8)
	equip_wrap.add_child(equip_split)

	var preview_col := VBoxContainer.new()
	preview_col.name = "CharPreviewCol"
	preview_col.custom_minimum_size = Vector2(196, 266)
	preview_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_col.add_theme_constant_override("separation", 4)
	equip_split.add_child(preview_col)

	var preview_frame := PanelContainer.new()
	preview_frame.name = "CharPreview3DFrame"
	preview_frame.custom_minimum_size = Vector2(196, 240)
	preview_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_frame.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_BRIGHT, Color(0.05, 0.08, 0.14, 0.98), 2, 8, 3))
	preview_col.add_child(preview_frame)

	char_preview_3d = CharacterPreviewViewport3D.new()
	char_preview_3d.name = "CharPreviewViewport3D"
	char_preview_3d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	char_preview_3d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_frame.add_child(char_preview_3d)

	if is_instance_valid(equip_sec):
		_reparent_control(equip_sec, equip_split)
		equip_sec.custom_minimum_size = Vector2.ZERO
		equip_sec.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Xóa hoàn toàn khối ClassSection dư dưới nút Luyện Công Pháp (Đổi Đạo Hiệu đã nằm gọn trong Cài Đặt [ESC])
	if is_instance_valid(class_sec):
		class_sec.visible = false
		class_sec.queue_free()
	btn_do_kiep = null
	tribulation_info_label = null
	material_summary_label = null
	class_passive_label = null
	class_buttons.clear()

	_right_col_vbox = VBoxContainer.new()
	_right_col_vbox.name = "RightColVBox"
	_right_col_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_col_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_col_vbox.size_flags_stretch_ratio = 0.52
	_right_col_vbox.add_theme_constant_override("separation", 6)
	body_hb.add_child(_right_col_vbox)

	# --- A. KHỐI NHÂN VẬT · TU VI (ẢNH 2: SƠ ĐỒ NHÂN THỂ 12 MẢNH THIÊN ĐẠO + RADAR 6 CHỈ SỐ + ĐỘT PHÁ) ---
	_tu_vi_panel = PanelContainer.new()
	_tu_vi_panel.name = "TuViOverviewPanel"
	_tu_vi_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tu_vi_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tu_vi_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.GOLD_ANTIQUE, 2))
	_tu_vi_panel.visible = false
	_right_col_vbox.add_child(_tu_vi_panel)

	var tv_vb := VBoxContainer.new()
	tv_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tv_vb.add_theme_constant_override("separation", 8)
	_tu_vi_panel.add_child(tv_vb)

	_tu_vi_power_lbl = Label.new()
	_tu_vi_power_lbl.text = "✦ CHIẾN LỰC: 0"
	_tu_vi_power_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tu_vi_power_lbl.add_theme_font_size_override("font_size", UITheme.fs(15, 16))
	_tu_vi_power_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	tv_vb.add_child(_tu_vi_power_lbl)

	var charts_hb := HBoxContainer.new()
	charts_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	charts_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	charts_hb.add_theme_constant_override("separation", 8)
	tv_vb.add_child(charts_hb)

	var mer_card := PanelContainer.new()
	mer_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mer_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mer_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.GOLD_DIM, 1))
	charts_hb.add_child(mer_card)
	_meridian_diagram = UITheme.CultivationMeridianDiagram.new()
	_meridian_diagram.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meridian_diagram.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mer_card.add_child(_meridian_diagram)

	var rad_card := PanelContainer.new()
	rad_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rad_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rad_card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.GOLD_DIM, 1))
	charts_hb.add_child(rad_card)
	_radar_chart = UITheme.XianxiaRadarHexChart.new()
	_radar_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_radar_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rad_card.add_child(_radar_chart)

	_tu_vi_exp_lbl = Label.new()
	_tu_vi_exp_lbl.text = "LINH KHÍ TÍCH LŨY: 0 / 100"
	_tu_vi_exp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tu_vi_exp_lbl.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	_tu_vi_exp_lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.68))
	tv_vb.add_child(_tu_vi_exp_lbl)

	_tu_vi_exp_bar = ProgressBar.new()
	_tu_vi_exp_bar.custom_minimum_size = Vector2(0, 14)
	_tu_vi_exp_bar.show_percentage = false
	_tu_vi_exp_bar.add_theme_stylebox_override("background", UITheme.make_bar_style(Color(0.04, 0.06, 0.09, 0.92), UITheme.GOLD_DIM, 6, 1, 1, 1))
	_tu_vi_exp_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(UITheme.EXP_GOLD, UITheme.GOLD_BRIGHT, 5, 0, 0, 0))
	tv_vb.add_child(_tu_vi_exp_bar)

	_btn_tu_vi_breakthrough = Button.new()
	_btn_tu_vi_breakthrough.text = "⚡ ĐỘT PHÁ · TỚI LÔI KIẾP ĐÀI"
	_btn_tu_vi_breakthrough.custom_minimum_size = Vector2(240, 44 if UITheme.is_mobile() else 38)
	_btn_tu_vi_breakthrough.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_btn_tu_vi_breakthrough.focus_mode = Control.FOCUS_NONE
	_btn_tu_vi_breakthrough.add_theme_font_size_override("font_size", UITheme.fs(13, 14))
	UITheme.apply_cloud_cta_button(_btn_tu_vi_breakthrough)
	_btn_tu_vi_breakthrough.pressed.connect(func():
		toggle_ui()
		if not player: find_player()
		if is_instance_valid(player) and player.has_method("start_quest_auto_path"):
			player.call("start_quest_auto_path", {"type": "realm", "name": "Lôi Kiếp Đài"})
	)
	tv_vb.add_child(_btn_tu_vi_breakthrough)

	# --- B. KHỐI TÚI ĐỒ · TRANG BỊ (ẢNH 3: BỘ LỌC + LƯỚI 7x7 + NGOẠI TRANG) ---
	_bag_content_vbox = VBoxContainer.new()
	_bag_content_vbox.name = "BagContentVBox"
	_bag_content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_content_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bag_content_vbox.add_theme_constant_override("separation", 6)
	_right_col_vbox.add_child(_bag_content_vbox)

	if is_instance_valid(header_box):
		var filter_scroll := ScrollContainer.new()
		filter_scroll.name = "BagFilterScroll"
		filter_scroll.custom_minimum_size = Vector2(0, 42 if UITheme.is_mobile() else 36)
		filter_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		filter_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		UITheme.style_scroll_container(filter_scroll)
		_bag_content_vbox.add_child(filter_scroll)
		_reparent_control(header_box, filter_scroll)
		header_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_inventory_scroll = ScrollContainer.new()
	_inventory_scroll.name = "InventoryScroll"
	_inventory_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inventory_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inventory_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bag_content_vbox.add_child(_inventory_scroll)

	if is_instance_valid(inventory_grid):
		_reparent_control(inventory_grid, _inventory_scroll)
		inventory_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	if is_instance_valid(outfit_section):
		_reparent_control(outfit_section, _bag_content_vbox)
		outfit_section.custom_minimum_size = Vector2.ZERO
		outfit_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		outfit_section.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# 3. Thanh Điều Hướng Đáy Thống Nhất (UITheme v4 — Ảnh 2..5)
	_bottom_nav_host = HBoxContainer.new()
	_bottom_nav_host.name = "BottomNavHost"
	_bottom_nav_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vb.add_child(_bottom_nav_host)
	_rebuild_bottom_nav()

	# Đảm bảo hoa văn góc luôn vẽ trên cùng không bị che
	var ov := panel.get_node_or_null("XianxiaOrnamentOverlay")
	if ov:
		panel.move_child(ov, panel.get_child_count() - 1)
	_relayout_responsive_character()

func _rebuild_bottom_nav() -> void:
	if not is_instance_valid(_bottom_nav_host):
		return
	for ch in _bottom_nav_host.get_children():
		ch.queue_free()
	var active_k: String = "character" if _ui_sub_mode == "character" else "bag"
	var nav := UITheme.build_unified_bottom_nav(active_k, func(tab_id: String):
		if tab_id == "character" or tab_id == "bag":
			open_sub_mode(tab_id)
		else:
			UITheme.navigate_unified_hub(self, tab_id)
	)
	nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_nav_host.add_child(nav)

func open_sub_mode(mode_name: String) -> void:
	_ui_sub_mode = "character" if mode_name == "character" else "bag"
	if is_instance_valid(_tu_vi_panel):
		_tu_vi_panel.visible = (_ui_sub_mode == "character")
	if is_instance_valid(_bag_content_vbox):
		_bag_content_vbox.visible = (_ui_sub_mode == "bag")
	var title_lbl := panel.get_node_or_null("MainMargin/MainVBox/HeaderBar/TitleLabel") as Label
	if is_instance_valid(title_lbl):
		title_lbl.text = _ltx("✦ NHÂN VẬT · TU VI ✦") if _ui_sub_mode == "character" else _ltx("✦ TÚI ĐỒ · TRANG BỊ ✦")
	_rebuild_bottom_nav()
	if not is_open:
		toggle_ui()
	else:
		update_player_info()
		_refresh_3d_preview()

func _relayout_responsive_character() -> void:
	if not is_instance_valid(panel):
		return
	var fitted := UITheme.fit_centered_window(panel, Vector2(1060, 560), 0.94, 0.90)
	if is_instance_valid(inventory_grid):
		var right_w: float = (fitted.x - 48.0) * 0.50
		var slot_d: float = clampf(floorf((right_w - 36.0) / 7.0), 42.0, 56.0)
		for child in inventory_grid.get_children():
			if child is Button:
				(child as Button).custom_minimum_size = Vector2(slot_d, slot_d)
	if is_instance_valid(item_detail_popup):
		UITheme.fit_centered_window(item_detail_popup, Vector2(420, 290), 0.88, 0.82)
	if is_instance_valid(discard_popup):
		UITheme.fit_centered_window(discard_popup, Vector2(320, 175), 0.85, 0.72)
	if is_instance_valid(cong_phap_popup):
		UITheme.fit_centered_window(cong_phap_popup, Vector2(510, 320), 0.90, 0.84)

# --- TỰ ĐỘNG KIỂM TRA ÁP CHẾ CẢNH GIỚI KHI CAO GIỚI XUỐNG HẠ GIỚI ---
func _sync_auto_realm_suppression() -> String:
	if not player:
		find_player()
	if not player:
		return ""

	var scene := get_tree().current_scene
	var map_world_tier: String = ""
	if scene:
		if "WORLD_TIER" in scene:
			map_world_tier = str(scene.WORLD_TIER)
		elif "GIOI_VUC" in scene:
			map_world_tier = str(scene.GIOI_VUC)
		elif "MAP_REALM_TIER" in scene:
			map_world_tier = str(scene.MAP_REALM_TIER)

	var r_idx: int = int(player.get("realm_index")) if player.get("realm_index") != null else 0
	var player_world_rank: int = 0
	if r_idx >= 10:
		player_world_rank = 2 # Tiên Giới
	elif r_idx >= 5:
		player_world_rank = 1 # Thượng Giới

	var map_rank: int = -1
	match map_world_tier:
		"Hạ Giới": map_rank = 0
		"Thượng Giới": map_rank = 1
		"Tiên Giới": map_rank = 2

	var active_sup: String = ""
	if map_rank >= 0 and player_world_rank > map_rank:
		active_sup = map_world_tier

	if "active_realm_suppression" in Global and str(Global.active_realm_suppression) != active_sup:
		Global.active_realm_suppression = active_sup
		if player.has_method("recalculate_stats"):
			player.recalculate_stats()

	return active_sup

func setup_inventory_header_and_filters() -> void:
	var header_box = panel.get_node_or_null("InventoryHeaderBox")
	if not header_box:
		header_box = HBoxContainer.new()
		header_box.name = "InventoryHeaderBox"
		header_box.position = Vector2(470, 35)
		header_box.add_theme_constant_override("separation", 4)
		panel.add_child(header_box)
	
	var tab_h: float = 38.0 if UITheme.is_mobile() else 32.0
	var filters = ["Tất cả", "Trang bị", "Đan dược", "Nguyên liệu"]
	for f_name in filters:
		var f_btn = Button.new()
		f_btn.text = f_name
		f_btn.custom_minimum_size = Vector2(68, tab_h)
		f_btn.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
		_apply_gold_slot_style(f_btn, false)
		var captured = f_name
		f_btn.pressed.connect(func(): _set_inventory_filter(captured))
		header_box.add_child(f_btn)
		filter_buttons[f_name] = f_btn

	var btn_sort = Button.new()
	btn_sort.text = "Sắp Xếp"
	btn_sort.custom_minimum_size = Vector2(68, tab_h)
	btn_sort.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	btn_sort.modulate = Color(0.45, 1.0, 0.75)
	_apply_gold_slot_style(btn_sort, false)
	btn_sort.pressed.connect(sort_inventory)
	header_box.add_child(btn_sort)

	btn_outfit_tab = Button.new()
	btn_outfit_tab.name = "BtnOutfitTab"
	btn_outfit_tab.text = "Đa Sắc"
	btn_outfit_tab.custom_minimum_size = Vector2(88, tab_h)
	btn_outfit_tab.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	_apply_gold_slot_style(btn_outfit_tab, false)
	btn_outfit_tab.pressed.connect(_on_outfit_tab_pressed)
	header_box.add_child(btn_outfit_tab)

func _set_inventory_filter(filter_name: String) -> void:
	GameSFX.play("equip", -7.0)
	is_outfit_tab_active = false
	current_inventory_filter = filter_name
	for f_name in filter_buttons.keys():
		var btn = filter_buttons[f_name] as Button
		if btn:
			btn.modulate = Color(1.0, 0.85, 0.25) if f_name == current_inventory_filter else Color.WHITE
	if is_instance_valid(btn_outfit_tab):
		btn_outfit_tab.modulate = Color.WHITE
	if is_instance_valid(outfit_section):
		outfit_section.visible = false
	if is_instance_valid(_inventory_scroll):
		_inventory_scroll.visible = true
	if is_instance_valid(inventory_grid):
		inventory_grid.visible = true
	refresh_inventory_ui()

func sort_inventory() -> void:
	var active_items: Array = []
	for item in inventory_slots:
		if item != null:
			active_items.append(item)
			
	active_items.sort_custom(func(a, b):
		if a.get("type", "") != b.get("type", ""):
			return a.get("type", "") > b.get("type", "")
		return a.get("name", "") < b.get("name", "")
	)
	
	for i in range(MAX_SLOTS):
		if i < active_items.size():
			inventory_slots[i] = active_items[i]
		else:
			inventory_slots[i] = null
			
	GameSFX.play("equip", -5.0)
	refresh_inventory_ui()
	update_player_info()

func setup_discard_popup() -> void:
	discard_popup = panel.get_node_or_null("DiscardQuantityPopup") as PanelContainer
	if not discard_popup:
		discard_popup = PanelContainer.new()
		discard_popup.name = "DiscardQuantityPopup"
		panel.add_child(discard_popup)
	discard_popup.visible = false
	discard_popup.z_index = 50
	discard_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	UITheme.fit_centered_window(discard_popup, Vector2(310, 170), 0.85, 0.72)
	discard_popup.add_theme_stylebox_override("panel", UITheme.make_ornate_dark_panel_style(16, 14))
	if UITheme.load_ui_tex(UITheme.TEX_FRAME_DARK_GOLD) == null:
		UITheme.decorate_xianxia_panel(discard_popup, UITheme.GOLD_BRIGHT, 10.0, false)

	var vbox := discard_popup.get_node_or_null("VBox") as VBoxContainer
	if not vbox:
		vbox = VBoxContainer.new()
		vbox.name = "VBox"
		discard_popup.add_child(vbox)
	vbox.add_theme_constant_override("separation", 8)

	discard_title_label = vbox.get_node_or_null("DiscardTitleLabel") as Label
	if not discard_title_label:
		discard_title_label = Label.new()
		discard_title_label.name = "DiscardTitleLabel"
		vbox.add_child(discard_title_label)
	discard_title_label.text = "Chọn số lượng vứt bỏ:"
	discard_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	discard_title_label.add_theme_font_size_override("font_size", 12)
	discard_title_label.modulate = Color(1.0, 0.85, 0.35)

	var input_hbox := vbox.get_node_or_null("InputHBox") as HBoxContainer
	if not input_hbox:
		input_hbox = HBoxContainer.new()
		input_hbox.name = "InputHBox"
		vbox.add_child(input_hbox)
	input_hbox.add_theme_constant_override("separation", 8)

	discard_slider = input_hbox.get_node_or_null("DiscardSlider") as HSlider
	if not discard_slider:
		discard_slider = HSlider.new()
		discard_slider.name = "DiscardSlider"
		input_hbox.add_child(discard_slider)
	discard_slider.min_value = 1
	discard_slider.max_value = 99
	discard_slider.step = 1
	discard_slider.value = 1
	discard_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	discard_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	discard_spin = input_hbox.get_node_or_null("DiscardSpin") as SpinBox
	if not discard_spin:
		discard_spin = SpinBox.new()
		discard_spin.name = "DiscardSpin"
		input_hbox.add_child(discard_spin)
	discard_spin.min_value = 1
	discard_spin.max_value = 99
	discard_spin.step = 1
	discard_spin.value = 1
	discard_spin.custom_minimum_size = Vector2(74, 26)

	discard_slider.value_changed.connect(func(v: float):
		if int(discard_spin.value) != int(v):
			discard_spin.value = int(v)
	)
	discard_spin.value_changed.connect(func(v: float):
		if int(discard_slider.value) != int(v):
			discard_slider.value = int(v)
	)

	var action_hbox := vbox.get_node_or_null("ActionHBox") as HBoxContainer
	if not action_hbox:
		action_hbox = HBoxContainer.new()
		action_hbox.name = "ActionHBox"
		vbox.add_child(action_hbox)
	action_hbox.add_theme_constant_override("separation", 10)
	action_hbox.alignment = BoxContainer.ALIGNMENT_CENTER

	var btn_confirm := action_hbox.get_node_or_null("BtnConfirm") as Button
	if not btn_confirm:
		btn_confirm = Button.new()
		btn_confirm.name = "BtnConfirm"
		action_hbox.add_child(btn_confirm)
	btn_confirm.text = "Vứt Bỏ"
	btn_confirm.custom_minimum_size = Vector2(95, 28)
	btn_confirm.modulate = Color(1.0, 0.45, 0.45)
	_apply_gold_slot_style(btn_confirm, false)
	btn_confirm.pressed.connect(_confirm_discard_amount)

	var btn_cancel := action_hbox.get_node_or_null("BtnCancel") as Button
	if not btn_cancel:
		btn_cancel = Button.new()
		btn_cancel.name = "BtnCancel"
		action_hbox.add_child(btn_cancel)
	btn_cancel.text = "Hủy"
	btn_cancel.custom_minimum_size = Vector2(85, 28)
	_apply_gold_slot_style(btn_cancel, false)
	btn_cancel.pressed.connect(func():
		discard_popup.visible = false
		discard_target_index = -1
	)

func setup_class_and_craft_section() -> void:
	var class_box = panel.get_node_or_null("ClassSection") as VBoxContainer
	if not class_box:
		class_box = VBoxContainer.new()
		class_box.name = "ClassSection"
		panel.add_child(class_box)
	class_box.position = Vector2(20, 260)
	class_box.custom_minimum_size = Vector2(280, 200)
	class_box.add_theme_constant_override("separation", 6)
	
	var top_bar = class_box.get_node_or_null("TopBar") as HBoxContainer
	if not top_bar:
		top_bar = HBoxContainer.new()
		top_bar.name = "TopBar"
		class_box.add_child(top_bar)
	top_bar.add_theme_constant_override("separation", 10)
	
	var title = top_bar.get_node_or_null("Title") as Label
	if not title:
		title = Label.new()
		title.name = "Title"
		top_bar.add_child(title)
	title.text = "Tiên Thiên Thể Chất:"
	title.add_theme_font_size_override("font_size", 11)
	title.modulate = Color(1.0, 0.85, 0.35)

	var btn_switch_acc = top_bar.get_node_or_null("BtnSwitchAcc") as Button
	if not btn_switch_acc:
		btn_switch_acc = Button.new()
		btn_switch_acc.name = "BtnSwitchAcc"
		btn_switch_acc.text = "🔄 Đổi Đạo Hiệu"
		btn_switch_acc.custom_minimum_size = Vector2(85, 20)
		btn_switch_acc.add_theme_font_size_override("font_size", 9)
		btn_switch_acc.focus_mode = Control.FOCUS_NONE
		btn_switch_acc.modulate = Color(0.7, 0.85, 1.0)
		btn_switch_acc.pressed.connect(_on_switch_account_pressed)
		top_bar.add_child(btn_switch_acc)
	
	var action_bar = class_box.get_node_or_null("ActionBar") as HBoxContainer
	if not action_bar:
		action_bar = HBoxContainer.new()
		action_bar.name = "ActionBar"
		class_box.add_child(action_bar)
	action_bar.add_theme_constant_override("separation", 4)
	
	btn_do_kiep = action_bar.get_node_or_null("BtnDoKiep") as Button
	if not btn_do_kiep:
		btn_do_kiep = Button.new()
		btn_do_kiep.name = "BtnDoKiep"
		action_bar.add_child(btn_do_kiep)
	btn_do_kiep.text = "Độ Kiếp"
	btn_do_kiep.custom_minimum_size = Vector2(88, 24)
	btn_do_kiep.add_theme_font_size_override("font_size", 10)
	_apply_gold_slot_style(btn_do_kiep, false)
	btn_do_kiep.pressed.connect(_on_do_kiep_pressed)
	
	var craft_configs = [
		{"label": "Đan", "node": "LoDinhUI", "color": Color(0.4, 1.0, 0.6)},
		{"label": "Khí", "node": "LuyenKhiUI", "color": Color(1.0, 0.75, 0.35)},
		{"label": "Trận", "node": "LuyenTranUI", "color": Color(0.4, 0.85, 1.0)}
	]
	for cfg in craft_configs:
		var btn = Button.new()
		btn.text = cfg["label"]
		btn.visible = false
		btn.custom_minimum_size = Vector2(58, 24)
		btn.add_theme_font_size_override("font_size", 10)
		btn.modulate = cfg["color"]
		_apply_gold_slot_style(btn, false)
		var target_node_name: String = cfg["node"]
		btn.pressed.connect(func(): _toggle_craft_window(target_node_name))
		action_bar.add_child(btn)

	tribulation_info_label = class_box.get_node_or_null("TribulationInfoLabel") as Label
	if not tribulation_info_label:
		tribulation_info_label = Label.new()
		tribulation_info_label.name = "TribulationInfoLabel"
		class_box.add_child(tribulation_info_label)
	tribulation_info_label.add_theme_font_size_override("font_size", 10)
	
	material_summary_label = class_box.get_node_or_null("MaterialSummaryLabel") as Label
	if not material_summary_label:
		material_summary_label = Label.new()
		material_summary_label.name = "MaterialSummaryLabel"
		class_box.add_child(material_summary_label)
	material_summary_label.add_theme_font_size_override("font_size", 10)
	material_summary_label.modulate = Color(0.95, 0.9, 0.65)
	
	var grid = class_box.get_node_or_null("ClassGrid") as GridContainer
	if not grid:
		grid = GridContainer.new()
		grid.name = "ClassGrid"
		class_box.add_child(grid)
	for ch in grid.get_children():
		ch.queue_free()
	class_buttons.clear()
	grid.columns = 3
	grid.visible = false
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	
	var all_classes = ["Kiếm Tu", "Pháp Tu", "Thể Tu", "Luyện Đan", "Luyện Khí", "Trận Pháp"]
	for cls_name in all_classes:
		var btn = Button.new()
		btn.text = CLASS_PHYSIQUE_NAMES.get(cls_name, cls_name)
		btn.custom_minimum_size = Vector2(88, 24)
		btn.add_theme_font_size_override("font_size", 9)
		_apply_gold_slot_style(btn, false)
		btn.pressed.connect(func(): _on_select_class_pressed(cls_name))
		grid.add_child(btn)
		class_buttons[cls_name] = btn
		
	class_passive_label = class_box.get_node_or_null("ClassPassiveLabel") as Label
	if not class_passive_label:
		class_passive_label = Label.new()
		class_passive_label.name = "ClassPassiveLabel"
		class_box.add_child(class_passive_label)
	class_passive_label.visible = false
	class_passive_label.add_theme_font_size_override("font_size", 10)
	class_passive_label.modulate = Color(0.6, 0.95, 0.75)

func _on_do_kiep_pressed() -> void:
	if not player: find_player()
	var scene := get_tree().current_scene
	if scene:
		var altar = scene.find_child("LoiKiepDai", true, false)
		if altar and altar.get("player_near") == true and altar.has_method("try_start_tribulation"):
			toggle_ui()
			altar.try_start_tribulation()
			return
	if player and player.has_method("show_floating_text"):
		var f_pos: Variant = player.global_position if player is Node3D else (player.global_position + Vector2(0, -150))
		player.show_floating_text(f_pos, _lt("CHAR_GO_TRIB_MSG"), Color(1.0, 0.85, 0.25))

func _toggle_craft_window(node_name: String) -> void:
	GameSFX.play("equip", -6.0)
	var scene := get_tree().current_scene
	var target_ui = scene.find_child(node_name, true, false) if scene else null
	if target_ui and target_ui.has_node("Panel"):
		var p = target_ui.get_node("Panel")
		p.visible = not p.visible
		if p.visible and target_ui.has_method("refresh_recipe_ui"):
			target_ui.refresh_recipe_ui()

func _on_select_class_pressed(cls_name: String) -> void:
	GameSFX.play("rune", -6.0)
	if not player: find_player()
	if player and player.has_method("set_class"):
		player.set_class(cls_name)
		update_player_info()

func refresh_class_ui() -> void:
	var cur_cls = player.selected_class if player else Global.selected_class
	for cls_name in class_buttons.keys():
		var btn = class_buttons[cls_name] as Button
		btn.modulate = Color(1.0, 0.85, 0.25) if cls_name == cur_cls else Color.WHITE
	if class_passive_label:
		class_passive_label.text = _ltx(CLASS_PASSIVES.get(cur_cls, ""))
	update_material_summary()

func update_material_summary() -> void:
	if not material_summary_label: return
	var herb_cnt := 0; var ore_cnt := 0; var stone_cnt := 0; var boss_cnt := 0
	for item in inventory_slots:
		if item != null:
			var qty: int = max(1, int(item.get("count", 1)))
			match item.get("type", ""):
				"Thảo Dược": herb_cnt += qty
				"Khoáng Thạch": ore_cnt += qty
				"Linh Thạch": stone_cnt += qty
				"Nguyên Liệu Boss": boss_cnt += qty
	material_summary_label.text = _lt("CHAR_MAT_SUMMARY", [herb_cnt, ore_cnt, stone_cnt, boss_cnt])

func setup_equipment_section() -> void:
	var equip_sec = panel.get_node_or_null("EquipmentSection")
	if equip_sec:
		if not slot_non_mao:
			slot_non_mao = Button.new()
			slot_non_mao.name = "SlotNonMao"
			slot_non_mao.text = "Nón Mão"
			equip_sec.add_child(slot_non_mao)
		if not slot_giay:
			slot_giay = Button.new()
			slot_giay.name = "SlotGiay"
			slot_giay.text = "Giày"
			equip_sec.add_child(slot_giay)
		if not slot_tran_ban:
			slot_tran_ban = Button.new()
			slot_tran_ban.name = "SlotTranBan"
			slot_tran_ban.text = "Trận Bàn"
			equip_sec.add_child(slot_tran_ban)
			
		slot_cong_phap = equip_sec.get_node_or_null("SlotCongPhap") as Button
		if not slot_cong_phap:
			slot_cong_phap = Button.new()
			slot_cong_phap.name = "SlotCongPhap"
			slot_cong_phap.text = "Công Pháp"
			equip_sec.add_child(slot_cong_phap)

		btn_cong_phap_cultivate = equip_sec.get_node_or_null("BtnCongPhapCultivate") as Button
		if not btn_cong_phap_cultivate:
			btn_cong_phap_cultivate = Button.new()
			btn_cong_phap_cultivate.name = "BtnCongPhapCultivate"
			btn_cong_phap_cultivate.text = "📖 Luyện Công Pháp"
			btn_cong_phap_cultivate.custom_minimum_size = Vector2(140, 34)
			btn_cong_phap_cultivate.focus_mode = Control.FOCUS_NONE
			btn_cong_phap_cultivate.mouse_filter = Control.MOUSE_FILTER_STOP
			btn_cong_phap_cultivate.add_theme_font_size_override("font_size", 11)
			UITheme.apply_gold_button(btn_cong_phap_cultivate, true, Color(0.45, 0.95, 1.0))
			btn_cong_phap_cultivate.pressed.connect(_open_cong_phap_popup)
			equip_sec.add_child(btn_cong_phap_cultivate)

	var eq_h: float = 42.0 if UITheme.is_mobile() else 36.0
	if is_instance_valid(btn_cong_phap_cultivate):
		btn_cong_phap_cultivate.custom_minimum_size = Vector2(0, eq_h)
		btn_cong_phap_cultivate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_cong_phap_cultivate.add_theme_font_size_override("font_size", UITheme.fs(12, 13))

	var slot_map = {
		"Pháp Bảo": slot_phap_bao, "Y Phục": slot_y_phuc, "Nón Mão": slot_non_mao,
		"Phụ Kiện": slot_phu_kien, "Giày": slot_giay, "Trận Bàn": slot_tran_ban, "Công Pháp": slot_cong_phap
	}
	for gear_type in slot_map.keys():
		var btn = slot_map[gear_type]
		if btn:
			btn.custom_minimum_size = Vector2(0, eq_h)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
			btn.clip_text = true
			btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_apply_gold_slot_style(btn, true)
			if not btn.has_meta("_unequip_bound"):
				btn.set_meta("_unequip_bound", true)
				var captured = gear_type
				btn.pressed.connect(func(): _open_equipped_detail_popup(captured))

func handle_unequip_slot(type: String) -> void:
	if not player: find_player()
	if not player: return
	
	var empty_idx = -1
	for i in range(MAX_SLOTS):
		if inventory_slots[i] == null:
			empty_idx = i
			break
			
	if empty_idx == -1:
		GameSFX.play("slam", -6.0)
		Global.show_announcement(_lt("CHAR_BAG_FULL_UNEQUIP"), Color(1.0, 0.42, 0.32))
		return
		
	var unequipped = player.unequip_gear(type, true)
	if not unequipped.is_empty():
		GameSFX.play("equip", -5.0)
		_sync_inventory_ref()
		inventory_slots[empty_idx] = unequipped
		if player.has_method("save_data_to_global"):
			player.call("save_data_to_global", true)
		refresh_equipment_ui()
		refresh_inventory_ui()
		update_player_info()

func setup_inventory_slots() -> void:
	if inventory_grid and inventory_grid.get_child_count() == 0:
		for i in range(MAX_SLOTS):
			var slot = Button.new()
			slot.custom_minimum_size = Vector2(56, 56)
			slot.clip_text = true 
			slot.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS 
			slot.add_theme_font_size_override("font_size", 9)
			slot.text = ""
			_apply_gold_slot_style(slot, false)
			
			var slot_idx = i
			slot.gui_input.connect(func(event): _on_slot_gui_input(event, slot_idx))
			inventory_grid.add_child(slot)

func _on_slot_gui_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if discard_popup and discard_popup.visible:
				discard_popup.visible = false
			if index >= 0 and index < inventory_slots.size() and inventory_slots[index] != null:
				_open_item_detail_popup(index)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			discard_item(index)

func setup_item_detail_popup() -> void:
	item_detail_popup = panel.get_node_or_null("ItemDetailPopup") as PanelContainer
	if not item_detail_popup:
		item_detail_popup = PanelContainer.new()
		item_detail_popup.name = "ItemDetailPopup"
		panel.add_child(item_detail_popup)
	item_detail_popup.visible = false
	item_detail_popup.z_index = 60
	# Phong cách Cuộn Giấy Cổ (UITheme v4 — Ảnh 3)
	item_detail_popup.add_theme_stylebox_override("panel", UITheme.make_parchment_panel_style(16, 14))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	item_detail_popup.add_child(vb)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 10)
	vb.add_child(top_hb)

	item_detail_icon = TextureRect.new()
	item_detail_icon.custom_minimum_size = Vector2(48, 48)
	item_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_hb.add_child(item_detail_icon)

	item_detail_title = Label.new()
	item_detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_detail_title.custom_minimum_size = Vector2(220, 0)
	item_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item_detail_title.add_theme_font_size_override("font_size", 14)
	top_hb.add_child(item_detail_title)

	vb.add_child(UITheme.make_header_divider())

	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll_container(body_scroll)
	vb.add_child(body_scroll)

	item_detail_body = Label.new()
	item_detail_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_detail_body.custom_minimum_size = Vector2(320, 0)
	item_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item_detail_body.add_theme_font_size_override("font_size", 12)
	item_detail_body.add_theme_color_override("font_color", UITheme.INK_ON_PARCHMENT)
	body_scroll.add_child(item_detail_body)

	var act_hb := HBoxContainer.new()
	act_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	act_hb.add_theme_constant_override("separation", 8)
	vb.add_child(act_hb)

	item_detail_btn_use = Button.new()
	item_detail_btn_use.text = "Sử Dụng"
	item_detail_btn_use.custom_minimum_size = Vector2(118, 34)
	item_detail_btn_use.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(item_detail_btn_use, true, Color(0.35, 1.0, 0.65))
	item_detail_btn_use.pressed.connect(func():
		var idx: int = item_detail_index
		var eq_slot: String = item_detail_equipped_slot
		item_detail_popup.visible = false
		item_detail_index = -1
		item_detail_equipped_slot = ""
		if not eq_slot.is_empty():
			handle_unequip_slot(eq_slot)
		elif idx >= 0:
			use_item(idx)
	)
	act_hb.add_child(item_detail_btn_use)

	item_detail_btn_discard = Button.new()
	item_detail_btn_discard.text = "Vứt Bỏ"
	item_detail_btn_discard.custom_minimum_size = Vector2(96, 34)
	item_detail_btn_discard.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(item_detail_btn_discard, false, Color(1.0, 0.45, 0.45))
	item_detail_btn_discard.pressed.connect(func():
		var idx: int = item_detail_index
		var eq_slot: String = item_detail_equipped_slot
		item_detail_popup.visible = false
		item_detail_index = -1
		item_detail_equipped_slot = ""
		if eq_slot == "Công Pháp":
			_open_cong_phap_popup()
		elif idx >= 0:
			discard_item(idx)
	)
	act_hb.add_child(item_detail_btn_discard)

	var btn_close_d := Button.new()
	btn_close_d.text = "Đóng"
	btn_close_d.custom_minimum_size = Vector2(82, 34)
	btn_close_d.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_close_d, false)
	btn_close_d.pressed.connect(func():
		item_detail_popup.visible = false
		item_detail_index = -1
		item_detail_equipped_slot = ""
	)
	act_hb.add_child(btn_close_d)
	UITheme.attach_responsive_window(item_detail_popup, Vector2(420, 290), 0.88, 0.82)

func _get_equipped_item_by_slot(slot_type: String) -> Dictionary:
	if not is_instance_valid(player):
		find_player()
	match slot_type:
		"Pháp Bảo":
			return player.equipped_phap_bao if (is_instance_valid(player) and "equipped_phap_bao" in player and player.equipped_phap_bao is Dictionary) else Global.equipped_phap_bao
		"Y Phục":
			return player.equipped_y_phuc if (is_instance_valid(player) and "equipped_y_phuc" in player and player.equipped_y_phuc is Dictionary) else Global.equipped_y_phuc
		"Nón Mão":
			return player.equipped_non_mao if (is_instance_valid(player) and "equipped_non_mao" in player and player.equipped_non_mao is Dictionary) else Global.equipped_non_mao
		"Phụ Kiện":
			return player.equipped_phu_kien if (is_instance_valid(player) and "equipped_phu_kien" in player and player.equipped_phu_kien is Dictionary) else Global.equipped_phu_kien
		"Giày":
			return player.equipped_giay if (is_instance_valid(player) and "equipped_giay" in player and player.equipped_giay is Dictionary) else Global.equipped_giay
		"Trận Bàn":
			return player.equipped_tran_ban if (is_instance_valid(player) and "equipped_tran_ban" in player and player.equipped_tran_ban is Dictionary) else Global.equipped_tran_ban
		"Công Pháp":
			return player.active_cong_phap if (is_instance_valid(player) and "active_cong_phap" in player and player.active_cong_phap is Dictionary) else Global.active_cong_phap
	return {}

func _open_equipped_detail_popup(slot_type: String) -> void:
	if not is_instance_valid(item_detail_popup):
		setup_item_detail_popup()
	var item: Dictionary = _get_equipped_item_by_slot(slot_type)
	if item.is_empty():
		GameSFX.play("equip", -9.0)
		Global.show_announcement(_lt("CHAR_SLOT_EMPTY_HINT", [slot_type]), Color(0.85, 0.90, 1.0))
		return
	item_detail_index = -1
	item_detail_equipped_slot = slot_type
	var q: String = Global.normalize_quality(str(item.get("quality", "Hạ phẩm")))
	var disp_name: String = _ltx(VatPham.get_display_name(item))
	item_detail_icon.texture = VatPham.get_item_texture(item)
	item_detail_title.text = "%s\n[%s · %s · %s]" % [disp_name, _ltx("Đang Mặc"), _ltx(slot_type), _ltx(q)]
	item_detail_title.add_theme_color_override("font_color", Global.get_quality_color(q).darkened(0.32))
	item_detail_title.add_theme_color_override("font_outline_color", Color(1.0, 0.96, 0.86, 0.55))
	item_detail_title.add_theme_constant_override("outline_size", 1)

	var lines: Array[String] = []
	if bool(item.get("is_bound", false)):
		lines.append(_lt("CHAR_ITEM_BOUND_STATE"))
	var stat_info: String = _format_gear_suppressed_hint(item)
	if not stat_info.is_empty():
		lines.append(stat_info)
	if slot_type == "Công Pháp":
		var cp_tier: int = VatPham.get_cong_phap_tier(item)
		var cp_exp: int = VatPham.get_cong_phap_exp(item)
		var cp_req: int = VatPham.get_cong_phap_req_exp(cp_tier)
		lines.append(_lt("CHAR_CP_LAYER_LINE", [cp_tier, VatPham.MAX_CONG_PHAP_TIER, (cp_tier - 1) * 12, cp_exp, cp_req]))
	var vis_eq := VatPham.resolve_equipment_visual(item, Global.gender)
	if not vis_eq.is_empty():
		var pal_nm: String = str(vis_eq.get("palette_name", ""))
		var br_lbl: String = str(vis_eq.get("branch_label", ""))
		if not pal_nm.is_empty():
			lines.append(_lt("CHAR_VARIANT_LINE", [pal_nm, br_lbl]))
	if lines.is_empty():
		lines.append(_lt("CHAR_EQUIPPED_DESC"))
	item_detail_body.text = "\n".join(lines)

	item_detail_btn_use.visible = true
	item_detail_btn_use.text = _ltx("🔓 Tháo Ra")
	UITheme.apply_gold_button(item_detail_btn_use, true, Color(1.0, 0.62, 0.28))

	if slot_type == "Công Pháp":
		item_detail_btn_discard.visible = true
		item_detail_btn_discard.text = _lt("CHAR_BTN_CULTIVATE")
		UITheme.apply_gold_button(item_detail_btn_discard, true, Color(0.42, 0.94, 1.0))
	else:
		item_detail_btn_discard.visible = false

	item_detail_popup.visible = true
	item_detail_popup.move_to_front()
	GameSFX.play("equip", -8.0)

func _open_item_detail_popup(index: int) -> void:
	if index < 0 or index >= inventory_slots.size():
		return
	var item = inventory_slots[index]
	if item == null or not (item is Dictionary):
		return
	item_detail_index = index
	item_detail_equipped_slot = ""
	item_detail_btn_discard.visible = true
	item_detail_btn_discard.text = _lt("CHAR_DROP_BTN")
	UITheme.apply_gold_button(item_detail_btn_discard, false, Color(1.0, 0.45, 0.45))
	var q: String = Global.normalize_quality(str(item.get("quality", "Hạ phẩm")))
	var disp_name: String = _ltx(VatPham.get_display_name(item))
	var item_type: String = str(item.get("type", "Vật phẩm"))
	var qty: int = maxi(1, int(item.get("count", 1)))
	item_detail_icon.texture = VatPham.get_item_texture(item)
	item_detail_title.text = "%s\n[%s · %s]" % [disp_name, _ltx(item_type), _ltx(q)]
	item_detail_title.add_theme_color_override("font_color", Global.get_quality_color(q).darkened(0.32))
	item_detail_title.add_theme_color_override("font_outline_color", Color(1.0, 0.96, 0.86, 0.55))
	item_detail_title.add_theme_constant_override("outline_size", 1)

	var lines: Array[String] = []
	if is_item_stackable(item):
		lines.append(_lt("CHAR_QTY_LINE", [qty, MAX_STACK]))
	if bool(item.get("is_bound", false)):
		lines.append(_lt("CHAR_ITEM_BOUND_STATE"))
	var stat_info: String = _format_gear_suppressed_hint(item)
	if not stat_info.is_empty():
		lines.append(stat_info)
	if item.get("hp_restore", 0) > 0:
		lines.append(_lt("CHAR_RESTORE_HP", [int(item["hp_restore"])]))
	if item.get("mp_restore", 0) > 0:
		lines.append(_lt("CHAR_RESTORE_MP", [int(item["mp_restore"])]))
	if item.get("exp_gain", 0) > 0:
		lines.append(_lt("CHAR_GAIN_EXP", [int(item["exp_gain"])]))
	if lines.is_empty():
		lines.append(_lt("CHAR_MAT_USAGE_DESC"))
	item_detail_body.text = "\n".join(lines)

	var is_consumable: bool = (item_type == "Đan Dược")
	var is_gear: bool = item_type in ["Pháp Bảo", "Y Phục", "Nón Mão", "Phụ Kiện", "Giày", "Trận Bàn", "Công Pháp"]
	item_detail_btn_use.visible = is_consumable or is_gear
	if is_consumable:
		item_detail_btn_use.text = _lt("CHAR_BTN_USE_PILL")
		UITheme.apply_gold_button(item_detail_btn_use, true, Color(0.35, 1.0, 0.65))
	else:
		var cur_cls: String = str(player.selected_class) if (is_instance_valid(player) and "selected_class" in player) else str(Global.selected_class)
		var cls_chk := VatPham.can_class_equip(item, cur_cls)
		if bool(cls_chk.get("ok", true)):
			item_detail_btn_use.text = _ltx("Trang Bị")
			UITheme.apply_gold_button(item_detail_btn_use, true, Color(0.35, 1.0, 0.65))
		else:
			item_detail_btn_use.text = _lt("CHAR_BTN_MISMATCH")
			UITheme.apply_gold_button(item_detail_btn_use, false, Color(1.0, 0.42, 0.35))
	item_detail_popup.visible = true
	item_detail_popup.move_to_front()
	GameSFX.play("equip", -8.0)

func _is_perm_stat_pill(item: Dictionary) -> bool:
	return (
		item.get("perm_hp", 0) > 0 or item.get("perm_mp", 0) > 0 or
		item.get("perm_atk", 0) > 0 or item.get("perm_def", 0) > 0 or
		item.get("perm_atk_speed", 0.0) > 0.0 or item.get("perm_speed", 0.0) > 0.0
	)

func count_pills_by_stat(stat_key: String) -> int:
	var total: int = 0
	for slot_item in inventory_slots:
		if slot_item is Dictionary and str(slot_item.get("type", "")) == "Đan Dược":
			if float(slot_item.get(stat_key, 0.0)) > 0.0:
				total += maxi(1, int(slot_item.get("count", 1)))
	return total

func quick_consume_pill(stat_key: String, silent_if_missing: bool = false) -> bool:
	var best_idx: int = -1
	var best_val: float = -1.0
	for i in range(inventory_slots.size()):
		var slot_item = inventory_slots[i]
		if slot_item is Dictionary and str(slot_item.get("type", "")) == "Đan Dược":
			var v: float = float(slot_item.get(stat_key, 0.0))
			if v > best_val and v > 0.0:
				best_val = v
				best_idx = i
	if best_idx >= 0:
		use_item(best_idx)
		return true
	if not silent_if_missing:
		if not player:
			find_player()
		if player and player.has_method("show_floating_text"):
			var label_txt := _lt("CHAR_NO_HP_PILL") if stat_key == "hp_restore" else _lt("CHAR_NO_MP_PILL")
			player.show_floating_text(player.global_position, label_txt, Color(1.0, 0.45, 0.35))
	return false

func use_item(index: int) -> void:
	var item = inventory_slots[index]
	if item == null: return
	if not player: find_player()

	if item["type"] == "Đan Dược":
		if player:
			var bal: Dictionary = player.CLASS_BALANCE.get(player.selected_class, {}) if "CLASS_BALANCE" in player else {}
			var pill_mult: float = float(bal.get("pill_effect_mult", 1.3 if player.selected_class == "Luyện Đan" else 1.0))
			if _is_perm_stat_pill(item):
				if player.has_method("consume_perm_stat_pill"):
					if not player.consume_perm_stat_pill(item, pill_mult): return
			else:
				GameSFX.play("heal", -3.0)
			
			if item.get("hp_restore", 0) > 0: player.heal_hp(int(item["hp_restore"] * pill_mult))
			if item.get("mp_restore", 0) > 0: player.heal_mp(int(item["mp_restore"] * pill_mult))
			if item.get("exp_gain", 0) > 0: player.add_exp(int(item["exp_gain"] * pill_mult))

			var t_crit_c: float = float(item.get("temp_crit_chance", 0.0))
			var t_crit_d: float = float(item.get("temp_crit_dmg", 0.0))
			if t_crit_c > 0.0 or t_crit_d > 0.0:
				var dur: float = float(item.get("crit_duration", 30.0))
				if player.has_method("apply_temp_crit_pill"):
					player.apply_temp_crit_pill(t_crit_c * pill_mult, t_crit_d * pill_mult, dur)
				
			player.recalculate_stats()
			player.save_data_to_global()
			
			var remain: int = max(1, int(item.get("count", 1))) - 1
			if remain <= 0: inventory_slots[index] = null
			else: item["count"] = remain
				
			refresh_inventory_ui()
			update_player_info()

	elif item["type"] in ["Pháp Bảo", "Y Phục", "Nón Mão", "Phụ Kiện", "Giày", "Trận Bàn", "Công Pháp"]:
		var cur_cls: String = str(player.selected_class) if (is_instance_valid(player) and "selected_class" in player) else str(Global.selected_class)
		var cls_chk := VatPham.can_class_equip(item, cur_cls)
		if not bool(cls_chk.get("ok", true)):
			var err_msg: String = str(cls_chk.get("reason", _lt("CHAR_ERR_MISMATCH_PB")))
			GameSFX.play("slam", -6.0)
			Global.show_announcement(err_msg, Color(1.0, 0.42, 0.32))
			if is_instance_valid(player) and player.has_method("show_floating_text"):
				player.show_floating_text(player.global_position + Vector3(0.0, 2.0, 0.0), err_msg, Color(1.0, 0.42, 0.32))
			return
		GameSFX.play("equip", -4.0)
		_sync_inventory_ref()
		var old_item = player.equip_gear(item, true)
		if not old_item.is_empty(): inventory_slots[index] = old_item
		else: inventory_slots[index] = null
		if player.has_method("save_data_to_global"):
			player.call("save_data_to_global", true)
			
		refresh_equipment_ui()
		refresh_inventory_ui()
		update_player_info()

func discard_item(index: int) -> void:
	_sync_inventory_ref()
	var item = inventory_slots[index]
	if item == null: return
	var cur_qty: int = max(1, int(item.get("count", 1)))
	if cur_qty <= 1:
		GameSFX.play("equip", -9.0)
		inventory_slots[index] = null
		Global.mark_inventory_dirty(true)
		refresh_inventory_ui()
		return

	discard_target_index = index
	discard_title_label.text = _lt("CHAR_DROP_ITEM_LBL", [str(item.get("name", "Vật phẩm")), cur_qty])
	discard_slider.min_value = 1; discard_slider.max_value = cur_qty; discard_slider.value = cur_qty
	discard_spin.min_value = 1; discard_spin.max_value = cur_qty; discard_spin.value = cur_qty
	discard_popup.visible = true
	GameSFX.play("equip", -7.0)

func _confirm_discard_amount() -> void:
	if discard_target_index < 0 or discard_target_index >= inventory_slots.size():
		discard_popup.visible = false; return
	var item = inventory_slots[discard_target_index]
	if item != null:
		var cur_qty: int = max(1, int(item.get("count", 1)))
		var drop_qty: int = clamp(int(discard_spin.value), 1, cur_qty)
		var remain: int = cur_qty - drop_qty
		if remain <= 0: inventory_slots[discard_target_index] = null
		else: item["count"] = remain
		GameSFX.play("equip", -9.0)
		Global.mark_inventory_dirty(true)
		refresh_inventory_ui()
	discard_popup.visible = false
	discard_target_index = -1

func is_item_stackable(item_data: Dictionary) -> bool:
	if item_data.get("stackable", true) == false: return false
	return item_data.get("type", "") in STACKABLE_TYPES

func can_stack_together(slot_item: Dictionary, incoming_item: Dictionary) -> bool:
	if not is_item_stackable(slot_item) or not is_item_stackable(incoming_item): return false
	return (
		slot_item.get("name", "") == incoming_item.get("name", "") and
		slot_item.get("type", "") == incoming_item.get("type", "") and
		bool(slot_item.get("is_bound", false)) == bool(incoming_item.get("is_bound", false)) and
		Global.normalize_quality(slot_item.get("quality", "Hạ phẩm")) == Global.normalize_quality(incoming_item.get("quality", "Hạ phẩm"))
	)

func _sync_inventory_ref() -> void:
	if inventory_slots != Global.inventory_slots:
		inventory_slots = Global.inventory_slots

func add_item(item_data: Dictionary) -> bool:
	_sync_inventory_ref()
	var item_copy: Dictionary = item_data.duplicate(true)
	var skip_gather_count: bool = bool(item_copy.get("_from_gather_node", false)) or bool(item_copy.get("_skip_gather_quest", false))
	item_copy.erase("_from_gather_node")
	item_copy.erase("_skip_gather_quest")
	item_copy = VatPham.normalize_equipment_item(item_copy)
	if item_copy.has("quality"): item_copy["quality"] = Global.normalize_quality(str(item_copy["quality"]))
	var incoming_count: int = max(1, int(item_copy.get("count", 1)))
	var item_type: String = str(item_copy.get("type", ""))
	var added_ok: bool = false

	if is_item_stackable(item_copy):
		var available_capacity: int = 0
		for i in range(MAX_SLOTS):
			var slot_item = inventory_slots[i]
			if slot_item == null: available_capacity += MAX_STACK
			elif can_stack_together(slot_item, item_copy):
				available_capacity += max(0, MAX_STACK - int(slot_item.get("count", 1)))
				
		if available_capacity < incoming_count: return false
		var remaining: int = incoming_count
		for i in range(MAX_SLOTS):
			if remaining <= 0: break
			var slot_item = inventory_slots[i]
			if slot_item != null and can_stack_together(slot_item, item_copy):
				var cur_cnt: int = int(slot_item.get("count", 1))
				if cur_cnt < MAX_STACK:
					var add_now: int = min(remaining, MAX_STACK - cur_cnt)
					slot_item["count"] = cur_cnt + add_now
					remaining -= add_now
					
		for i in range(MAX_SLOTS):
			if remaining <= 0: break
			if inventory_slots[i] == null:
				var new_stack: Dictionary = item_copy.duplicate(true)
				var put_now: int = min(remaining, MAX_STACK)
				new_stack["count"] = put_now
				inventory_slots[i] = new_stack
				remaining -= put_now
				
		added_ok = (remaining == 0)
	else:
		for i in range(MAX_SLOTS):
			if inventory_slots[i] == null:
				var single_item: Dictionary = item_copy.duplicate(true)
				single_item.erase("count")
				inventory_slots[i] = single_item
				added_ok = true
				break

	if added_ok:
		if not skip_gather_count and item_type in GATHER_QUEST_TYPES:
			var qm = get_node_or_null("/root/QuestManager")
			if qm and qm.has_method("record_gather"):
				qm.record_gather(item_type)
		refresh_inventory_ui()
		Global.mark_inventory_dirty(not is_item_stackable(item_copy))
	return added_ok

func get_total_item_count(item_name: String, quality: String = "") -> int:
	var total: int = 0
	var norm_q := Global.normalize_quality(quality) if not quality.is_empty() else ""
	for item in inventory_slots:
		if item != null and item.get("name", "") == item_name:
			if norm_q.is_empty() or Global.normalize_quality(item.get("quality", "")) == norm_q:
				total += max(1, int(item.get("count", 1)))
	return total

func consume_stacked_item(item_name: String, amount: int, quality: String = "") -> bool:
	if get_total_item_count(item_name, quality) < amount: return false
	var norm_q := Global.normalize_quality(quality) if not quality.is_empty() else ""
	var need: int = amount
	for i in range(MAX_SLOTS):
		if need <= 0: break
		var item = inventory_slots[i]
		if item != null and item.get("name", "") == item_name:
			if norm_q.is_empty() or Global.normalize_quality(item.get("quality", "")) == norm_q:
				var cur: int = max(1, int(item.get("count", 1)))
				if cur <= need: need -= cur; inventory_slots[i] = null
				else: item["count"] = cur - need; need = 0
	refresh_inventory_ui()
	Global.mark_inventory_dirty(false)
	return true

# --- HIỂN THỊ CHỈ SỐ TRANG BỊ KÈM ÁP CHẾ GIỚI & ĐỘ BỀN NẾU CÓ ---
func _format_gear_suppressed_hint(gear_data: Dictionary) -> String:
	var base_tip := str(gear_data.get("stat_label", ""))
	var cur_cls: String = str(player.selected_class) if (is_instance_valid(player) and "selected_class" in player) else str(Global.selected_class)
	var cls_req_line: String = VatPham.format_class_requirement_text(gear_data, cur_cls)
	if not cls_req_line.is_empty():
		base_tip += ("\n" if not base_tip.is_empty() else "") + cls_req_line
	if "get_effective_item_stat_scale" in Global and gear_data.has("quality"):
		var sc: float = float(Global.get_effective_item_stat_scale(str(gear_data["quality"])))
		if sc < 0.9999:
			base_tip += _lt("CHAR_SUPPRESS_LINE", [int(round(sc * 100.0))])
	if VatPham.is_repairable_equipment(gear_data):
		var enh_lv: int = VatPham.get_enhance_level(gear_data)
		if enh_lv > 0:
			var g_info := VatPham.get_enhance_glow_info(gear_data)
			var g_tag := (" · ✨ %s" % _ltx(str(g_info["name"]))) if int(g_info["tier"]) > 0 else ""
			base_tip += _lt("CHAR_ENH_LINE_TAG", [enh_lv, enh_lv * 5, g_tag])
		var dur_txt := VatPham.format_durability_text(gear_data)
		if not dur_txt.is_empty():
			base_tip += "\n" + dur_txt
	elif str(gear_data.get("type", "")) == "Công Pháp":
		var cp_tier: int = VatPham.get_cong_phap_tier(gear_data)
		base_tip += _lt("CHAR_CP_TIP_LINE", [cp_tier, VatPham.MAX_CONG_PHAP_TIER, (cp_tier - 1) * 12])
	return _ltx(base_tip)

func _apply_equip_slot_visual(btn: Button, default_title: String, gear_data: Dictionary) -> void:
	if not btn: return
	if gear_data.is_empty():
		btn.text = _ltx(default_title)
		btn.icon = null
		btn.modulate = Color.WHITE
		btn.tooltip_text = _lt("CHAR_EMPTY_SLOT_TIP", [default_title])
		_apply_gold_slot_style(btn, true)
	else:
		var q := Global.normalize_quality(gear_data.get("quality", "Hạ phẩm"))
		var disp_name: String = _ltx(VatPham.get_display_name(gear_data))
		var col := Global.get_quality_color(q)
		var glow_info := VatPham.get_enhance_glow_info(gear_data)
		if int(glow_info.get("tier", 0)) > 0:
			var g_col: Color = glow_info["color"]
			var st := StyleBoxFlat.new()
			st.bg_color = Color(g_col.r * 0.18 + 0.08, g_col.g * 0.18 + 0.10, g_col.b * 0.18 + 0.16, 0.96)
			st.border_color = g_col
			st.set_border_width_all(3 if int(glow_info["tier"]) >= 3 else 2)
			st.set_corner_radius_all(6)
			st.set_content_margin_all(4)
			st.shadow_color = Color(g_col.r, g_col.g, g_col.b, 0.55 if int(glow_info["tier"]) >= 3 else 0.35)
			st.shadow_size = 6 if int(glow_info["tier"]) >= 3 else 4
			btn.add_theme_stylebox_override("normal", st)
		else:
			_apply_gold_slot_style(btn, true)
		if VatPham.is_repairable_equipment(gear_data):
			var ratio := VatPham.get_durability_ratio(gear_data)
			var pct := int(round(ratio * 100.0))
			if ratio <= 0.0:
				disp_name += _lt("CHAR_BROKEN_BADGE")
				col = Color(1.0, 0.30, 0.28)
			elif ratio <= 0.20:
				disp_name += " [⚠%d%%]" % pct
				col = Color(1.0, 0.72, 0.24)
			else:
				disp_name += " (%d%%)" % pct
		btn.text = "%s: %s" % [_ltx(default_title), disp_name]
		btn.icon = VatPham.get_item_texture(gear_data)
		btn.expand_icon = true
		btn.modulate = col
		btn.tooltip_text = _lt("CHAR_EQUIP_TIP_HINT", [default_title, q, str(gear_data.get("name", "")), _format_gear_suppressed_hint(gear_data)])

func _refresh_3d_preview() -> void:
	if is_instance_valid(char_preview_3d):
		if not player:
			find_player()
		char_preview_3d.sync_from_player(player)

func refresh_equipment_ui() -> void:
	if not player: find_player()
	if not player: return
	_apply_equip_slot_visual(slot_phap_bao, "Pháp Bảo", player.equipped_phap_bao)
	_apply_equip_slot_visual(slot_y_phuc, "Y Phục", player.equipped_y_phuc)
	_apply_equip_slot_visual(slot_non_mao, "Nón Mão", player.equipped_non_mao)
	_apply_equip_slot_visual(slot_phu_kien, "Phụ Kiện", player.equipped_phu_kien)
	_apply_equip_slot_visual(slot_giay, "Giày", player.equipped_giay)
	_apply_equip_slot_visual(slot_tran_ban, "Trận Bàn", player.equipped_tran_ban)
	_apply_equip_slot_visual(slot_cong_phap, "Công Pháp", player.active_cong_phap)
	if is_open:
		_refresh_3d_preview()

func refresh_ui() -> void:
	_sync_auto_realm_suppression()
	refresh_inventory_ui()
	if is_open: update_player_info()

func _item_matches_filter(item: Dictionary, filter_type: String) -> bool:
	if filter_type == "Tất cả": return true
	var t: String = item.get("type", "")
	if filter_type == "Trang bị": return t in ["Pháp Bảo", "Y Phục", "Nón Mão", "Phụ Kiện", "Giày", "Trận Bàn", "Công Pháp"]
	elif filter_type == "Đan dược": return t == "Đan Dược"
	elif filter_type == "Nguyên liệu": return t in ["Thảo Dược", "Khoáng Thạch", "Nguyên Liệu Boss", "Linh Thạch"]
	return true

func _ensure_slot_badges(slot_btn: Button) -> Array:
	var qty_lbl := slot_btn.get_node_or_null("QtyBadge") as Label
	if not qty_lbl:
		qty_lbl = Label.new()
		qty_lbl.name = "QtyBadge"
		qty_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		qty_lbl.offset_left = 2.0
		qty_lbl.offset_right = -3.0
		qty_lbl.offset_top = 2.0
		qty_lbl.offset_bottom = -2.0
		qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		qty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		qty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		qty_lbl.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
		qty_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
		qty_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 1.0))
		qty_lbl.add_theme_constant_override("outline_size", 4)
		slot_btn.add_child(qty_lbl)
	var top_lbl := slot_btn.get_node_or_null("TopBadge") as Label
	if not top_lbl:
		top_lbl = Label.new()
		top_lbl.name = "TopBadge"
		top_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		top_lbl.offset_left = 2.0
		top_lbl.offset_right = -3.0
		top_lbl.offset_top = 1.0
		top_lbl.offset_bottom = -2.0
		top_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		top_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_lbl.add_theme_font_size_override("font_size", 10)
		top_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
		top_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 1.0))
		top_lbl.add_theme_constant_override("outline_size", 4)
		slot_btn.add_child(top_lbl)
	return [qty_lbl, top_lbl]

var _inventory_ui_dirty: bool = true

func refresh_inventory_ui(force_when_hidden: bool = false) -> void:
	_sync_inventory_ref()
	update_material_summary()
	if not inventory_grid: return
	if not force_when_hidden and (not is_instance_valid(panel) or not panel.visible):
		_inventory_ui_dirty = true
		return
	_inventory_ui_dirty = false
	var count_limit: int = min(MAX_SLOTS, inventory_grid.get_child_count())
	for i in range(count_limit):
		var slot_btn = inventory_grid.get_child(i) as Button
		var badges := _ensure_slot_badges(slot_btn)
		var qty_badge: Label = badges[0]
		var top_badge: Label = badges[1]
		var item = inventory_slots[i]
		var display_item = (item != null and _item_matches_filter(item, current_inventory_filter))

		if display_item:
			var qty: int = max(1, int(item.get("count", 1)))
			var q := Global.normalize_quality(item.get("quality", "Hạ phẩm"))
			var disp_name: String = VatPham.get_display_name(item)
			var item_col: Color = Global.get_quality_color(q)
			var enh_lv: int = VatPham.get_enhance_level(item)
			var glow_info: Dictionary = VatPham.get_enhance_glow_info(item)
			var glow_tier: int = int(glow_info.get("tier", 0))
			var tex := VatPham.get_item_texture(item)
			slot_btn.icon = tex
			slot_btn.expand_icon = true
			slot_btn.text = "" if tex != null else disp_name

			# Hiển thị số lượng sắc nét ở góc dưới-phải trong ô cho mọi vật phẩm xếp chồng
			if qty > 1 or is_item_stackable(item):
				qty_badge.text = "x%d" % qty
				qty_badge.visible = true
			else:
				qty_badge.text = ""
				qty_badge.visible = false

			# Hiển thị trạng thái hỏng hoặc cấp cường hóa +N ở góc trên-phải
			top_badge.visible = false
			if VatPham.is_repairable_equipment(item):
				var r_d := VatPham.get_durability_ratio(item)
				if r_d <= 0.0:
					top_badge.text = "❌"
					top_badge.add_theme_color_override("font_color", Color(1.0, 0.30, 0.28))
					top_badge.visible = true
					item_col = Color(1.0, 0.30, 0.28)
				elif r_d <= 0.20:
					top_badge.text = "⚠"
					top_badge.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
					top_badge.visible = true
				elif enh_lv > 0:
					top_badge.text = "+%d" % enh_lv
					top_badge.add_theme_color_override("font_color", Color(1.0, 0.90, 0.38))
					top_badge.visible = true
			elif enh_lv > 0:
				top_badge.text = "+%d" % enh_lv
				top_badge.add_theme_color_override("font_color", Color(1.0, 0.90, 0.38))
				top_badge.visible = true

			# Khung ô Túi Đồ Cổ Phong chuẩn Ảnh 2: nền ngọc tối ấm theo phẩm chất, viền vàng/phẩm sắc nét, padding 5px tôn trọn tranh 2D!
			slot_btn.modulate = Color.WHITE
			var border_col: Color = glow_info.get("color", item_col) if glow_tier > 0 else item_col
			slot_btn.add_theme_color_override("font_color", border_col)
			slot_btn.add_theme_color_override("font_hover_color", border_col.lightened(0.2))
			var q_idx: int = VatPham.QUALITY_TIERS.find(q)
			var st := StyleBoxFlat.new()
			st.bg_color = Color(border_col.r * 0.24 + 0.05, border_col.g * 0.22 + 0.06, border_col.b * 0.22 + 0.08, 0.96) if (glow_tier > 0 or q_idx >= 2) else Color(0.075, 0.105, 0.145, 0.95)
			var bw: int = 3 if (glow_tier >= 2 or q_idx >= 5) else 2
			st.border_width_left = bw; st.border_width_right = bw; st.border_width_top = bw; st.border_width_bottom = bw
			st.border_color = border_col
			st.corner_radius_top_left = 7; st.corner_radius_top_right = 7; st.corner_radius_bottom_left = 7; st.corner_radius_bottom_right = 7
			st.set_content_margin_all(5)
			if glow_tier > 0:
				st.shadow_color = Color(border_col.r, border_col.g, border_col.b, 0.55 + float(glow_tier) * 0.10)
				st.shadow_size = 4 + glow_tier * 2
			elif q_idx >= 3:
				st.shadow_color = Color(item_col.r, item_col.g, item_col.b, 0.32 + float(q_idx - 3) * 0.08)
				st.shadow_size = 3 + (q_idx - 3)
			slot_btn.add_theme_stylebox_override("normal", st)
			var st_hov := st.duplicate() as StyleBoxFlat
			st_hov.border_color = UITheme.GOLD_BRIGHT
			st_hov.bg_color = st.bg_color.lightened(0.08)
			slot_btn.add_theme_stylebox_override("hover", st_hov)

			var tip = "[%s] %s" % [_ltx(q), _ltx(disp_name)]
			if enh_lv > 0:
				tip += _lt("CHAR_ENH_LINE_PLAIN", [enh_lv, enh_lv * 5])
				if glow_tier > 0:
					tip += " · %s" % _ltx(str(glow_info.get("name", "")))
			if is_item_stackable(item): tip += "\n" + _lt("CHAR_QTY_LINE", [qty, MAX_STACK])
			if item.has("stat_label") and not str(item["stat_label"]).is_empty(): tip += "\n" + _format_gear_suppressed_hint(item)
			elif VatPham.is_repairable_equipment(item): tip += "\n" + VatPham.format_durability_text(item)
			slot_btn.tooltip_text = tip
			slot_btn.visible = true
		else:
			slot_btn.text = ""
			slot_btn.icon = null
			slot_btn.tooltip_text = ""
			slot_btn.modulate = Color.WHITE
			qty_badge.text = ""
			qty_badge.visible = false
			top_badge.text = ""
			top_badge.visible = false
			slot_btn.remove_theme_color_override("font_color")
			slot_btn.remove_theme_color_override("font_hover_color")
			_apply_gold_slot_style(slot_btn, false)
			slot_btn.visible = (current_inventory_filter == "Tất cả" or item == null)

	var scene = get_tree().current_scene
	if scene:
		for node_name in ["LoDinhUI", "LuyenDanUI", "LuyenKhiUI", "LuyenTranUI"]:
			var craft_ui = scene.find_child(node_name, true, false)
			if craft_ui and craft_ui.has_method("refresh_recipe_ui"): craft_ui.refresh_recipe_ui()

func _on_close_panel_pressed() -> void:
	if is_open:
		toggle_ui()

func _is_typing_or_auth_active() -> bool:
	return Global.is_hotkey_blocked()

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		if _is_typing_or_auth_active():
			return
		if is_open and is_instance_valid(cong_phap_popup) and cong_phap_popup.visible:
			if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				if event.pressed and not event.echo:
					_start_cp_hold()
					get_viewport().set_input_as_handled()
					return
				elif not event.pressed and _cp_hold_active:
					_stop_cp_hold()
					get_viewport().set_input_as_handled()
					return
		if event.pressed and not event.echo:
			if event.keycode == KEY_ESCAPE and is_open:
				if is_instance_valid(cong_phap_popup) and cong_phap_popup.visible:
					_close_cong_phap_popup()
				elif is_instance_valid(item_detail_popup) and item_detail_popup.visible:
					item_detail_popup.visible = false
					item_detail_index = -1
				elif is_instance_valid(discard_popup) and discard_popup.visible:
					discard_popup.visible = false
					discard_target_index = -1
				else:
					toggle_ui()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_C:
				toggle_ui()
				get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not _cp_hold_active:
		return
	if not is_open or not is_instance_valid(cong_phap_popup) or not cong_phap_popup.visible or not is_instance_valid(cp_btn_study) or cp_btn_study.disabled:
		_stop_cp_hold()
		return
	_cp_hold_elapsed += delta
	if _cp_hold_elapsed < 0.28:
		return
	var repeat_interval: float = lerpf(0.16, 0.065, clampf((_cp_hold_elapsed - 0.28) / 1.8, 0.0, 1.0))
	_cp_hold_tick_accum += delta
	while _cp_hold_tick_accum >= repeat_interval and _cp_hold_active:
		_cp_hold_tick_accum -= repeat_interval
		var res := study_active_cong_phap(true)
		if not bool(res.get("success", false)):
			_stop_cp_hold()
			break

func toggle_ui() -> void:
	is_open = not is_open
	if not is_open:
		_stop_cp_hold()
		if is_instance_valid(cong_phap_popup):
			cong_phap_popup.visible = false
	panel.visible = is_open
	if is_instance_valid(char_preview_3d):
		char_preview_3d.set_preview_active(is_open)
	if is_open:
		_relayout_responsive_character()
		Global.bring_ui_to_front(self)
	if not is_open and discard_popup:
		discard_popup.visible = false; discard_target_index = -1
	if is_open: 
		GameSFX.play("equip", -7.0)
		_sync_auto_realm_suppression()
		if _inventory_ui_dirty:
			refresh_inventory_ui(true)
		refresh_equipment_ui()
		update_player_info()
		_refresh_3d_preview()

func find_player() -> void:
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0: player = players[0]

func _on_switch_account_pressed() -> void:
	toggle_ui()
	var scene = get_tree().current_scene
	if scene:
		var auth = scene.find_child("AuthCharacterCreation", true, false)
		if auth and auth.has_method("_show_login"):
			auth._show_login()

func update_player_info() -> void:
	if not player: find_player()
	if player:
		refresh_class_ui()
		var full_phys = _ltx(CLASS_PHYSIQUE_FULL_NAMES.get(player.selected_class, player.selected_class))
		canh_gioi_label.text = _ltx("Cảnh Giới:") + " " + _ltx(str(player.CANH_GIOI)) + " (" + full_phys + ")"
		
		if btn_do_kiep and tribulation_info_label:
			var r_idx: int = player.realm_index
			var strikes_cnt: int = 9 if (r_idx == 4 or r_idx == 9) else 3
			var loai_kiep: String = _lt("CHAR_TRIB_ASC") if strikes_cnt == 9 else _lt("CHAR_TRIB_NORM")
			if player.get("is_ready_for_tribulation") == true:
				btn_do_kiep.disabled = false
				btn_do_kiep.text = _lt("CHAR_BTN_GO_TRIB")
				btn_do_kiep.modulate = Color(1.0, 0.85, 0.25)
				tribulation_info_label.text = _lt("CHAR_TRIB_READY_MSG", [loai_kiep])
				tribulation_info_label.modulate = Color(1.0, 0.85, 0.25)
			else:
				btn_do_kiep.disabled = true
				btn_do_kiep.text = _ltx("Độ Kiếp")
				btn_do_kiep.modulate = Color(0.6, 0.6, 0.6)
				tribulation_info_label.text = _lt("CHAR_TRIB_NEED_MSG", [loai_kiep])
				tribulation_info_label.modulate = Color(0.75, 0.85, 0.95)
		
		var quota_str := ""
		if player.has_method("get_perm_pill_quota_text"):
			quota_str = _lt("CHAR_PERM_PILL_LBL") + _ltx(str(player.get_perm_pill_quota_text()))

		# --- HIỂN THỊ CHÍ MẠNG, TỰ ĐỘNG ÁP CHẾ GIỚI & SUY YẾU 120S ---
		var extra_lines := ""
		if player.has_method("get_total_crit_chance") and player.has_method("get_total_crit_multiplier"):
			var c_pct: float = float(player.call("get_total_crit_chance")) * 100.0
			var cd_pct: float = float(player.call("get_total_crit_multiplier")) * 100.0
			extra_lines += "\n%s: %.1f%% | %s: %.0f%%" % [_ltx("Chí Mạng"), c_pct, _ltx("ST Chí Mạng"), cd_pct]
		var sup_now: String = _sync_auto_realm_suppression()
		if not sup_now.is_empty():
			extra_lines += _lt("CHAR_DAO_SUPPRESS_LBL", [sup_now])
		var weak_rem: float = float(player.get("crit_weakened_timer")) if player.get("crit_weakened_timer") != null else 0.0
		if weak_rem > 0.0:
			extra_lines += _lt("CHAR_WEAKEN_LBL", [int(ceil(weak_rem))])
			
		var fly_speed_txt := str(int(player.get_total_fly_speed()))
		if int(player.get("realm_index")) < 1:
			fly_speed_txt += _lt("CHAR_NEED_FOUNDATION")
		var combat_spd_txt := str(int(round(float(player.call("get_combat_speed"))))) if player.has_method("get_combat_speed") else "100"
		var ap_pct: int = int(round(float(player.call("get_total_armor_pierce")) * 100.0)) if player.has_method("get_total_armor_pierce") else 0
		var ap_txt: String = (" | %s: %d%%" % [_ltx("Xuyên Giáp"), ap_pct]) if ap_pct > 0 else ""
		stats_label.text = _lt("CHAR_STAT_HP_PREFIX") + str(player.current_hp) + "/" + str(player.MAX_HP) + \
						   "\n" + _ltx("Mana (MP):") + " " + str(int(player.current_mp)) + "/" + str(player.MAX_MP) + \
						   "\n" + _ltx("Sát Thương") + " (ATK): " + str(player.get_total_atk()) + ap_txt + \
						   "\n" + _ltx("Phòng Thủ") + " (DEF): " + str(player.get_total_def()) + \
						   "\n" + _ltx("Tốc Đánh") + " (ATK_SPD): " + str(snapped(player.get_total_atk_speed(), 0.01)) + \
						   _lt("CHAR_STAT_SPD_LINE", [int(player.get_total_move_speed()), fly_speed_txt]) + _lt("CHAR_STAT_AGIL_SEP") + combat_spd_txt + \
						   "\n" + _ltx("Tu Vi") + " (EXP): " + str(player.current_exp) + "/" + str(player.max_exp) + quota_str + extra_lines

		# Đồng bộ Biểu Đồ Radar 6 Chỉ Số & Sơ Đồ Nhân Thể 12 Mảnh Thiên Đạo (UITheme v4 — Ảnh 2)
		var tot_atk: float = float(player.get_total_atk())
		var tot_def: float = float(player.get_total_def())
		var tot_hp: float = float(player.MAX_HP)
		var tot_mp: float = float(player.MAX_MP)
		var cp_val: int = int(round(tot_atk * 12.0 + tot_def * 10.0 + tot_hp * 1.2 + tot_mp * 0.8))
		if is_instance_valid(_tu_vi_power_lbl):
			_tu_vi_power_lbl.text = "✦ %s: %d  ·  %s" % [_ltx("Chiến Lực"), cp_val, _ltx(str(player.CANH_GIOI))]
		if is_instance_valid(_radar_chart):
			var r_scale: float = pow(2.15, float(int(player.realm_index)))
			var crit_v: float = float(player.call("get_total_crit_chance")) if player.has_method("get_total_crit_chance") else 0.08
			var spd_v: float = float(player.get_total_move_speed())
			_radar_chart.set_stats(
				PackedStringArray([_ltx("Sát Thương"), _ltx("Phòng Thủ"), "HP", "MP", _ltx("Chí Mạng"), _ltx("Tốc Chạy")]),
				PackedFloat32Array([
					clampf(tot_atk / (65.0 * r_scale), 0.22, 1.0),
					clampf(tot_def / (40.0 * r_scale), 0.22, 1.0),
					clampf(tot_hp / (500.0 * r_scale), 0.22, 1.0),
					clampf(tot_mp / (260.0 * r_scale), 0.22, 1.0),
					clampf(crit_v / 0.50, 0.20, 1.0),
					clampf(spd_v / 420.0, 0.25, 1.0)
				])
			)
		if is_instance_valid(_meridian_diagram):
			var sh_cnt: int = Global.collected_thien_dao_shards.size() if ("collected_thien_dao_shards" in Global) else 0
			var lay_i: int = int(player.get("realm_layer")) if player.get("realm_layer") != null else 1
			var f_txt: String = "%s: %d/12 · %s %d/9" % [_ltx("Mảnh Thiên Đạo"), sh_cnt, _ltx("Tầng"), lay_i]
			_meridian_diagram.update_progress(int(player.realm_index), lay_i, sh_cnt, f_txt)
		if is_instance_valid(_tu_vi_exp_bar) and is_instance_valid(_tu_vi_exp_lbl):
			_tu_vi_exp_bar.max_value = maxf(1.0, float(player.max_exp))
			_tu_vi_exp_bar.value = float(player.current_exp)
			_tu_vi_exp_lbl.text = "%s: %d / %d" % [_ltx("Tu Vi"), int(player.current_exp), int(player.max_exp)]

# ==============================================================================
# HỆ THỐNG LĨNH NGỘ & ĐỘT PHÁ TẦNG CÔNG PHÁP (TẦNG 1 -> TẦNG 9)
# ==============================================================================
func setup_cong_phap_cultivation_popup() -> void:
	cong_phap_popup = PanelContainer.new()
	cong_phap_popup.name = "CongPhapCultivationPopup"
	cong_phap_popup.z_index = 100
	cong_phap_popup.visible = false
	cong_phap_popup.add_theme_stylebox_override("panel", UITheme.make_ornate_dark_panel_style(18, 16))
	if UITheme.load_ui_tex(UITheme.TEX_FRAME_DARK_GOLD) == null:
		UITheme.decorate_xianxia_panel(cong_phap_popup, UITheme.GOLD_BRIGHT, 14.0, true)
	panel.add_child(cong_phap_popup)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	cong_phap_popup.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	cp_title_lbl = Label.new()
	cp_title_lbl.text = "📖 LĨNH NGỘ & ĐỘT PHÁ CÔNG PHÁP"
	cp_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cp_title_lbl.clip_text = true
	cp_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cp_title_lbl.add_theme_font_size_override("font_size", UITheme.fs(14, 15))
	cp_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	hdr.add_child(cp_title_lbl)

	var btn_x := Button.new()
	UITheme.apply_close_button(btn_x)
	btn_x.pressed.connect(_close_cong_phap_popup)
	hdr.add_child(btn_x)
	vb.add_child(UITheme.make_header_divider())
	cong_phap_popup.visibility_changed.connect(func():
		if is_instance_valid(cong_phap_popup) and not cong_phap_popup.visible:
			_stop_cp_hold()
	)

	cp_tier_lbl = Label.new()
	cp_tier_lbl.text = "Chưa trang bị Công Pháp"
	cp_tier_lbl.clip_text = true
	cp_tier_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cp_tier_lbl.add_theme_font_size_override("font_size", 12)
	cp_tier_lbl.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	vb.add_child(cp_tier_lbl)

	cp_bonus_lbl = Label.new()
	cp_bonus_lbl.text = ""
	cp_bonus_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cp_bonus_lbl.custom_minimum_size = Vector2(420, 0)
	cp_bonus_lbl.add_theme_font_size_override("font_size", 11)
	cp_bonus_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 0.88))
	vb.add_child(cp_bonus_lbl)

	cp_prog_bar = ProgressBar.new()
	cp_prog_bar.custom_minimum_size = Vector2(0, 22)
	cp_prog_bar.show_percentage = false
	vb.add_child(cp_prog_bar)

	cp_prog_lbl = Label.new()
	cp_prog_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cp_prog_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cp_prog_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cp_prog_lbl.add_theme_font_size_override("font_size", 11)
	cp_prog_lbl.add_theme_color_override("font_color", Color.WHITE)
	cp_prog_bar.add_child(cp_prog_lbl)

	var btn_hb := HBoxContainer.new()
	btn_hb.add_theme_constant_override("separation", 10)
	vb.add_child(btn_hb)

	cp_btn_study = Button.new()
	cp_btn_study.text = _lt("CP_UI_HOLD_BTN", [25])
	cp_btn_study.tooltip_text = _lt("CP_UI_HOLD_TIP")
	cp_btn_study.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cp_btn_study.custom_minimum_size = Vector2(0, 36)
	cp_btn_study.add_theme_font_size_override("font_size", 11)
	UITheme.apply_gold_button(cp_btn_study, false, Color(0.45, 0.92, 1.0))
	cp_btn_study.button_down.connect(_start_cp_hold)
	cp_btn_study.button_up.connect(_stop_cp_hold)
	cp_btn_study.mouse_exited.connect(func():
		if _cp_hold_active and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_stop_cp_hold()
	)
	btn_hb.add_child(cp_btn_study)

	cp_btn_breakthrough = Button.new()
	cp_btn_breakthrough.text = "⚡ Đột Phá Tầng"
	cp_btn_breakthrough.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cp_btn_breakthrough.custom_minimum_size = Vector2(0, 36)
	cp_btn_breakthrough.add_theme_font_size_override("font_size", 11)
	UITheme.apply_gold_button(cp_btn_breakthrough, true, Color(1.0, 0.85, 0.30))
	cp_btn_breakthrough.pressed.connect(func(): breakthrough_active_cong_phap())
	btn_hb.add_child(cp_btn_breakthrough)

	cp_feedback_lbl = Label.new()
	cp_feedback_lbl.text = "Mỗi tầng Công Pháp tăng +12% toàn bộ chỉ số của Công Pháp (Tối đa Tầng 9 = +96%)."
	cp_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cp_feedback_lbl.custom_minimum_size = Vector2(420, 0)
	cp_feedback_lbl.add_theme_font_size_override("font_size", 10)
	cp_feedback_lbl.add_theme_color_override("font_color", Color(0.85, 0.90, 0.98))
	vb.add_child(cp_feedback_lbl)
	UITheme.attach_responsive_window(cong_phap_popup, Vector2(510, 320), 0.90, 0.84)

func _open_cong_phap_popup() -> void:
	if not player:
		find_player()
	if not is_instance_valid(cong_phap_popup):
		setup_cong_phap_cultivation_popup()
	GameSFX.play("equip", -6.0)
	refresh_cong_phap_popup()
	if is_instance_valid(cong_phap_popup):
		cong_phap_popup.visible = true
		cong_phap_popup.move_to_front()

func _close_cong_phap_popup() -> void:
	_stop_cp_hold()
	if is_instance_valid(cong_phap_popup):
		cong_phap_popup.visible = false

func _start_cp_hold() -> void:
	if _cp_hold_active:
		return
	if not is_instance_valid(cong_phap_popup) or not cong_phap_popup.visible:
		return
	_cp_hold_active = true
	_cp_hold_elapsed = 0.0
	_cp_hold_tick_accum = 0.0
	_cp_hold_ticks = 0
	_cp_hold_total_exp = 0
	_cp_hold_total_cost = 0
	_cp_hold_dirty = false
	var first_res := study_active_cong_phap(true)
	if not bool(first_res.get("success", false)):
		_stop_cp_hold()
		return
	# Nếu sau tick đầu tiên đã đủ Ngộ Tính đột phá hoặc hết LT thì dừng ngay & lưu
	var cp: Dictionary = player.active_cong_phap if (player and "active_cong_phap" in player) else Global.active_cong_phap
	if not cp.is_empty():
		var tier: int = VatPham.get_cong_phap_tier(cp)
		var exp_cur: int = VatPham.get_cong_phap_exp(cp)
		var exp_req: int = VatPham.get_cong_phap_req_exp(tier)
		var study_cost: int = 25 * tier
		if tier >= VatPham.MAX_CONG_PHAP_TIER or exp_cur >= exp_req or Global.count_all_linh_thach() < study_cost:
			_stop_cp_hold()

func _stop_cp_hold() -> void:
	var was_active := _cp_hold_active
	var was_dirty := _cp_hold_dirty
	var total_ticks := _cp_hold_ticks
	var total_exp := _cp_hold_total_exp
	var total_cost := _cp_hold_total_cost
	_cp_hold_active = false
	_cp_hold_elapsed = 0.0
	_cp_hold_tick_accum = 0.0
	_cp_hold_ticks = 0
	_cp_hold_total_exp = 0
	_cp_hold_total_cost = 0
	_cp_hold_dirty = false
	if was_dirty:
		if player and player.has_method("save_data_to_global"):
			player.call("save_data_to_global", true)
		if is_instance_valid(cp_feedback_lbl) and total_ticks > 1:
			var cp: Dictionary = player.active_cong_phap if (player and "active_cong_phap" in player) else Global.active_cong_phap
			var tier: int = VatPham.get_cong_phap_tier(cp) if not cp.is_empty() else 1
			var exp_cur: int = VatPham.get_cong_phap_exp(cp) if not cp.is_empty() else 0
			var exp_req: int = VatPham.get_cong_phap_req_exp(tier) if not cp.is_empty() else 100
			if not cp.is_empty() and exp_cur >= exp_req and tier < VatPham.MAX_CONG_PHAP_TIER:
				cp_feedback_lbl.text = _lt("CP_UI_FULL_INSIGHT", [total_exp, total_cost])
			else:
				cp_feedback_lbl.text = _lt("CP_UI_SAVED_PROG", [total_exp, total_cost, total_ticks])
		refresh_inventory_ui()
	if was_active or was_dirty:
		refresh_cong_phap_popup()

func refresh_cong_phap_popup() -> void:
	if not is_instance_valid(cong_phap_popup):
		return
	var cp: Dictionary = player.active_cong_phap if (player and "active_cong_phap" in player) else Global.active_cong_phap
	var total_lt: int = Global.count_all_linh_thach()
	if cp.is_empty():
		cp_tier_lbl.text = _lt("CP_UI_WARN_NONE")
		cp_bonus_lbl.text = _lt("CP_UI_LT_OWNED", [total_lt])
		cp_prog_bar.max_value = 100
		cp_prog_bar.value = 0
		cp_prog_lbl.text = "0 / 100"
		cp_btn_study.disabled = true
		cp_btn_breakthrough.disabled = true
		return

	var tier: int = VatPham.get_cong_phap_tier(cp)
	var exp_cur: int = VatPham.get_cong_phap_exp(cp)
	var exp_req: int = VatPham.get_cong_phap_req_exp(tier)
	var is_max: bool = tier >= VatPham.MAX_CONG_PHAP_TIER
	var pct_bonus: int = (tier - 1) * 12

	var cp_mult: float = VatPham.get_cong_phap_stat_multiplier(cp)
	var eff_parts: Array[String] = []
	if int(cp.get("hp_bonus", 0)) > 0:
		eff_parts.append("+%d HP" % int(round(float(cp["hp_bonus"]) * cp_mult)))
	if int(cp.get("mp_bonus", 0)) > 0:
		eff_parts.append("+%d MP" % int(round(float(cp["mp_bonus"]) * cp_mult)))
	if int(cp.get("atk_bonus", 0)) > 0:
		eff_parts.append(_lt("CP_UI_ATK_PLUS", [int(round(float(cp["atk_bonus"]) * cp_mult))]))
	if int(cp.get("def_bonus", 0)) > 0:
		eff_parts.append(_lt("CP_UI_DEF_PLUS", [int(round(float(cp["def_bonus"]) * cp_mult))]))
	var eff_line: String = _lt("CP_UI_TIER_EFF", [tier, " · ".join(eff_parts)]) if not eff_parts.is_empty() else _ltx(str(cp.get("stat_label", "")))

	cp_tier_lbl.text = _lt("CP_UI_HDR_LINE", [str(cp.get("name", "Công Pháp")), tier, VatPham.MAX_CONG_PHAP_TIER, pct_bonus])
	cp_bonus_lbl.text = _lt("CP_UI_BODY_LINE", [str(cp.get("stat_label", "")), eff_line, total_lt])
	cp_prog_bar.max_value = exp_req
	cp_prog_bar.value = exp_req if is_max else mini(exp_cur, exp_req)
	var pct_prog: int = 100 if is_max else int(round(clampf(float(exp_cur) / maxf(1.0, float(exp_req)), 0.0, 1.0) * 100.0))
	cp_prog_lbl.text = _lt("CP_UI_MAX_BAR") if is_max else _lt("CP_UI_INSIGHT_BAR", [exp_cur, exp_req, pct_prog])

	var study_cost: int = 25 * tier
	cp_btn_study.text = _lt("CP_UI_HOLD_ACTIVE", [study_cost]) if _cp_hold_active else _lt("CP_UI_HOLD_BTN", [study_cost])
	cp_btn_study.disabled = is_max or (exp_cur >= exp_req) or (total_lt < study_cost)
	cp_btn_breakthrough.text = _lt("CP_UI_MAX_BTN") if is_max else _lt("CP_UI_BT_BTN_N", [tier + 1])
	cp_btn_breakthrough.disabled = is_max or (exp_cur < exp_req)

func study_active_cong_phap(is_hold_tick: bool = false) -> Dictionary:
	if not player:
		find_player()
	var cp: Dictionary = player.active_cong_phap if (player and "active_cong_phap" in player) else Global.active_cong_phap
	if cp.is_empty():
		return {"success": false, "reason": "no_cong_phap"}
	var tier: int = VatPham.get_cong_phap_tier(cp)
	if tier >= VatPham.MAX_CONG_PHAP_TIER:
		if is_instance_valid(cp_feedback_lbl):
			cp_feedback_lbl.text = _lt("CP_UI_MSG_MAXED")
		return {"success": false, "reason": "max_tier"}
	var exp_cur: int = VatPham.get_cong_phap_exp(cp)
	var exp_req: int = VatPham.get_cong_phap_req_exp(tier)
	if exp_cur >= exp_req:
		if is_instance_valid(cp_feedback_lbl):
			cp_feedback_lbl.text = _lt("CP_UI_MSG_FULL")
		refresh_cong_phap_popup()
		return {"success": false, "reason": "ready_breakthrough"}
	var cost: int = 25 * tier
	if not Global.spend_linh_thach(cost):
		if is_instance_valid(cp_feedback_lbl):
			cp_feedback_lbl.text = _lt("CP_UI_MSG_NO_LT", [cost])
		refresh_cong_phap_popup()
		return {"success": false, "reason": "no_linh_thach"}
	cp["cong_phap_exp"] = VatPham.get_cong_phap_exp(cp) + 50
	var new_exp: int = int(cp["cong_phap_exp"])
	if is_hold_tick:
		_cp_hold_ticks += 1
		_cp_hold_total_exp += 50
		_cp_hold_total_cost += cost
		_cp_hold_dirty = true
		if _cp_hold_ticks == 1 or (_cp_hold_ticks % 2 == 1):
			GameSFX.play("rune", -5.0 if _cp_hold_ticks == 1 else -8.0)
		if is_instance_valid(cp_feedback_lbl):
			if new_exp >= exp_req:
				cp_feedback_lbl.text = _lt("CP_UI_FULL_INSIGHT", [_cp_hold_total_exp, _cp_hold_total_cost])
			else:
				cp_feedback_lbl.text = _lt("CP_UI_MSG_HOLDING", [_cp_hold_total_exp, _cp_hold_total_cost, _cp_hold_ticks])
		if _cp_hold_ticks % 6 == 0:
			if player and player.has_method("save_data_to_global"):
				player.call("save_data_to_global")
			refresh_inventory_ui()
		refresh_cong_phap_popup()
		return {"success": true, "exp": new_exp, "ready_breakthrough": new_exp >= exp_req}
	GameSFX.play("rune", -4.0)
	if is_instance_valid(cp_feedback_lbl):
		cp_feedback_lbl.text = _lt("CP_UI_MSG_ONE", [cost])
	if player and player.has_method("save_data_to_global"):
		player.call("save_data_to_global")
	refresh_cong_phap_popup()
	refresh_inventory_ui()
	return {"success": true, "exp": new_exp, "ready_breakthrough": new_exp >= exp_req}

func breakthrough_active_cong_phap() -> Dictionary:
	_stop_cp_hold()
	if not player:
		find_player()
	var cp: Dictionary = player.active_cong_phap if (player and "active_cong_phap" in player) else Global.active_cong_phap
	if cp.is_empty():
		return {"success": false}
	var tier: int = VatPham.get_cong_phap_tier(cp)
	var exp_cur: int = VatPham.get_cong_phap_exp(cp)
	var exp_req: int = VatPham.get_cong_phap_req_exp(tier)
	if tier >= VatPham.MAX_CONG_PHAP_TIER or exp_cur < exp_req:
		return {"success": false}
	cp["cong_phap_tier"] = tier + 1
	cp["cong_phap_exp"] = maxi(0, exp_cur - exp_req)
	GameSFX.play("craft", -1.0)
	if player and player is Node3D and player.get_parent():
		SkillVFX3D.spawn_explosion(player.get_parent(), (player as Node3D).global_position, Color(0.45, 0.95, 1.0), 3.0)
	if player:
		if player.has_method("recalculate_stats"):
			player.call("recalculate_stats")
		if player.has_method("save_data_to_global"):
			player.call("save_data_to_global", true)
	if is_instance_valid(cp_feedback_lbl):
		cp_feedback_lbl.text = _lt("CP_UI_MSG_BT_OK", [str(cp.get("name", "Công Pháp")), tier + 1, tier * 12])
	refresh_equipment_ui()
	update_player_info()
	refresh_cong_phap_popup()
	return {"success": true, "tier": tier + 1}


func _on_outfit_tab_pressed() -> void:
	GameSFX.play("equip", -7.0)
	is_outfit_tab_active = true
	for f_name in filter_buttons.keys():
		var btn := filter_buttons[f_name] as Button
		if btn:
			btn.modulate = Color.WHITE
	if is_instance_valid(btn_outfit_tab):
		btn_outfit_tab.modulate = Color(1.0, 0.85, 0.25)
	if is_instance_valid(_inventory_scroll):
		_inventory_scroll.visible = false
	if is_instance_valid(inventory_grid):
		inventory_grid.visible = false
	if is_instance_valid(outfit_section):
		outfit_section.visible = true
	_refresh_outfit_section()


func setup_outfit_section() -> void:
	outfit_section = panel.get_node_or_null("OutfitSection") as PanelContainer
	if is_instance_valid(outfit_section):
		return

	outfit_section = PanelContainer.new()
	outfit_section.name = "OutfitSection"
	outfit_section.position = Vector2(470, 75)
	outfit_section.size = Vector2(420, 416)
	outfit_section.custom_minimum_size = Vector2(420, 416)
	outfit_section.visible = false
	outfit_section.clip_contents = true
	outfit_section.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_DIM, UITheme.BG_INK_DARK, 2, 8, 8))
	panel.add_child(outfit_section)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outfit_section.add_child(scroll)

	var scroll_pad := MarginContainer.new()
	scroll_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_pad.add_theme_constant_override("margin_top", 4)
	scroll_pad.add_theme_constant_override("margin_bottom", 6)
	scroll_pad.add_theme_constant_override("margin_left", 2)
	scroll_pad.add_theme_constant_override("margin_right", 6)
	scroll.add_child(scroll_pad)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 8)
	scroll_pad.add_child(root_vbox)

	# --- Phần 1: Đa Sắc Cơ Bản (Miễn Phí · Áp dụng mọi bộ giáp đang hóa thân) ---
	var dye_title := Label.new()
	dye_title.text = "✦ Đa Sắc Cơ Bản (Áp Dụng Mọi Bộ Trang Phục)"
	dye_title.add_theme_font_size_override("font_size", 13)
	dye_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	root_vbox.add_child(dye_title)

	var dye_grid := GridContainer.new()
	dye_grid.columns = 3
	dye_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dye_grid.add_theme_constant_override("h_separation", 6)
	dye_grid.add_theme_constant_override("v_separation", 6)
	root_vbox.add_child(dye_grid)

	outfit_dye_buttons.clear()
	var dye_count: int = mini(OutfitDye3D.BASE_DYE_COUNT, OutfitDye3D.OUTFIT_PRESETS.size())
	for i in range(dye_count):
		var preset: Dictionary = OutfitDye3D.OUTFIT_PRESETS[i]
		var preset_name: String = str(preset.get("name", _lt("OUTFIT_COLOR_N", [i])))
		var col_main: Color = preset.get("main", Color.WHITE)

		var d_btn := Button.new()
		d_btn.text = _ltx(preset_name)
		d_btn.tooltip_text = _ltx(preset_name) + _lt("OUTFIT_ALL_ARMOR_NOTE")
		d_btn.custom_minimum_size = Vector2(92, 32)
		d_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_btn.clip_text = true
		d_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d_btn.add_theme_font_size_override("font_size", 10)
		_apply_gold_slot_style(d_btn, false)
		d_btn.self_modulate = Color(
			lerpf(0.72, col_main.r, 0.52),
			lerpf(0.72, col_main.g, 0.52),
			lerpf(0.72, col_main.b, 0.52),
			1.0
		)
		var captured_idx: int = i
		d_btn.pressed.connect(func(): _on_dye_preset_pressed(captured_idx))
		dye_grid.add_child(d_btn)
		outfit_dye_buttons.append(d_btn)

	# --- Phần 2: Gói Đa Sắc Cao Cấp (Kèm Phi Phong Vai · Áp dụng mọi bộ giáp đang hóa thân) ---
	var outfit_header := HBoxContainer.new()
	outfit_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(outfit_header)

	var outfit_title := Label.new()
	outfit_title.text = "✦ Gói Đa Sắc Cao Cấp (Mọi Bộ Giáp)"
	outfit_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outfit_title.add_theme_font_size_override("font_size", 13)
	outfit_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	outfit_header.add_child(outfit_title)

	outfit_jade_label = Label.new()
	outfit_jade_label.text = "Tiên Ngọc: 0"
	outfit_jade_label.add_theme_font_size_override("font_size", 11)
	outfit_jade_label.add_theme_color_override("font_color", Color(0.45, 0.95, 1.0))
	outfit_header.add_child(outfit_jade_label)

	outfit_list_box = VBoxContainer.new()
	outfit_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outfit_list_box.add_theme_constant_override("separation", 6)
	root_vbox.add_child(outfit_list_box)

	# --- Phần 3: Nút nhận ngọc quảng cáo (móc nối AdMob SDK & xác thực Server) ---
	var ad_btn := Button.new()
	ad_btn.text = _lt("OUTFIT_WATCH_AD", [OnlineSystemsManager.AD_REWARD_TIEN_NGOC])
	ad_btn.custom_minimum_size = Vector2(0, 32)
	ad_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ad_btn.add_theme_font_size_override("font_size", 11)
	ad_btn.modulate = Color(0.55, 1.0, 0.72)
	_apply_gold_slot_style(ad_btn, true)
	ad_btn.pressed.connect(_on_watch_ad_jade_pressed)
	root_vbox.add_child(ad_btn)

	outfit_feedback_label = Label.new()
	outfit_feedback_label.text = ""
	outfit_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outfit_feedback_label.add_theme_font_size_override("font_size", 11)
	outfit_feedback_label.add_theme_color_override("font_color", Color(0.75, 0.95, 1.0))
	root_vbox.add_child(outfit_feedback_label)


func _refresh_outfit_section() -> void:
	if not is_instance_valid(outfit_section):
		return
	if not is_instance_valid(player):
		find_player()

	var cur_dye: int = int(player.get("outfit_dye_index")) if is_instance_valid(player) and player.get("outfit_dye_index") != null else 0
	for i in range(outfit_dye_buttons.size()):
		var d_btn := outfit_dye_buttons[i]
		if is_instance_valid(d_btn):
			var preset: Dictionary = OutfitDye3D.OUTFIT_PRESETS[i]
			var col_main: Color = preset.get("main", Color.WHITE)
			if i == cur_dye:
				d_btn.modulate = Color(1.15, 1.05, 0.65)
			else:
				d_btn.modulate = Color.WHITE
			d_btn.self_modulate = Color(
				lerpf(0.72, col_main.r, 0.55),
				lerpf(0.72, col_main.g, 0.55),
				lerpf(0.72, col_main.b, 0.55),
				1.0
			)

	if is_instance_valid(outfit_jade_label):
		outfit_jade_label.text = "Tiên Ngọc: %d" % Global.tien_ngoc

	if is_instance_valid(outfit_list_box):
		for child in outfit_list_box.get_children():
			outfit_list_box.remove_child(child)
			child.queue_free()

		var active_id: String = Global.active_outfit_id
		if active_id.is_empty():
			active_id = "default"

		var full_catalog: Array[Dictionary] = []
		for base_entry in OUTFIT_CATALOG:
			full_catalog.append(base_entry)
		for prem_entry in OutfitDye3D.get_premium_shop_catalog():
			full_catalog.append(prem_entry)

		for entry in full_catalog:
			var oid: String = str(entry.get("id", ""))
			var oname: String = str(entry.get("name", oid))
			var ocost: int = int(entry.get("cost", 0))
			var otier: String = str(entry.get("tier", ""))
			var odesc: String = str(entry.get("desc", ""))
			var is_owned: bool = (oid == "default") or (oid in Global.unlocked_outfits)
			var is_active: bool = (active_id == oid)

			var row := PanelContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var border_c: Color = entry.get("trim", UITheme.GOLD_DIM) if not otier.is_empty() else UITheme.GOLD_DIM
			row.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(border_c, Color(0.10, 0.14, 0.22, 0.90), 1, 6, 6))
			outfit_list_box.add_child(row)

			var hbox := HBoxContainer.new()
			hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hbox.add_theme_constant_override("separation", 8)
			row.add_child(hbox)

			# Hiển thị 3 ô swatch phối màu trực quan [Chính | Lót | Viền] cho mỗi Gói Đa Sắc!
			if entry.has("main"):
				var sw_vb := VBoxContainer.new()
				sw_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				sw_vb.add_theme_constant_override("separation", 3)
				hbox.add_child(sw_vb)
				for sw_key in ["main", "sub", "trim"]:
					var sw_box := ColorRect.new()
					sw_box.custom_minimum_size = Vector2(18, 12)
					sw_box.color = entry.get(sw_key, Color.WHITE)
					sw_vb.add_child(sw_box)

			var info_lbl := Label.new()
			info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info_lbl.add_theme_font_size_override("font_size", 11)
			var sub_tag := (" · " + _ltx(otier)) if not otier.is_empty() else ""
			var desc_line := ("\n" + _ltx(odesc)) if not odesc.is_empty() else ""
			if is_active:
				info_lbl.text = _lt("OUTFIT_ACTIVE_TAG", [_ltx(oname), sub_tag, desc_line])
				info_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.72))
			elif is_owned:
				info_lbl.text = "%s%s\n[%s]%s" % [_ltx(oname), sub_tag, _ltx("Đã sở hữu"), desc_line]
				info_lbl.add_theme_color_override("font_color", Color(0.88, 0.93, 1.0))
			else:
				info_lbl.text = _lt("OUTFIT_PRICE_TAG", [_ltx(oname), sub_tag, ocost, desc_line])
				info_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
			hbox.add_child(info_lbl)

			var act_btn := Button.new()
			act_btn.custom_minimum_size = Vector2(118, 34)
			act_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			act_btn.add_theme_font_size_override("font_size", 10)
			_apply_gold_slot_style(act_btn, is_owned)

			if is_owned:
				if is_active:
					act_btn.text = _lt("OUTFIT_BTN_ACTIVE")
					act_btn.disabled = true
				else:
					act_btn.text = _lt("OUTFIT_BTN_APPLY")
					var cap_id: String = oid
					var cap_name: String = oname
					act_btn.pressed.connect(func(): _on_equip_outfit_pressed(cap_id, cap_name))
			else:
				act_btn.text = "%s (%d)" % [_ltx("Mở Khóa"), ocost]
				var cap_id: String = oid
				var cap_name: String = oname
				var cap_cost: int = ocost
				act_btn.pressed.connect(func(): _on_unlock_outfit_pressed(cap_id, cap_name, cap_cost))

			hbox.add_child(act_btn)


func _connect_outfit_network_signals() -> void:
	var nm := get_node_or_null("/root/NetworkManager")
	if not nm:
		return
	if nm.has_signal("outfit_action_result") and not nm.outfit_action_result.is_connected(_on_server_outfit_action_result):
		nm.outfit_action_result.connect(_on_server_outfit_action_result)
	if nm.has_signal("ad_reward_result") and not nm.ad_reward_result.is_connected(_on_server_ad_reward_result):
		nm.ad_reward_result.connect(_on_server_ad_reward_result)

func _on_server_outfit_action_result(success: bool, msg: String, _ngoc: int, _unlocked: Array) -> void:
	if success:
		GameSFX.play("craft", -3.0)
	if is_instance_valid(outfit_feedback_label):
		outfit_feedback_label.text = msg
		outfit_feedback_label.add_theme_color_override("font_color", Color.GREEN if success else Color.RED)
	_refresh_outfit_section()

func _on_server_ad_reward_result(success: bool, msg: String, _ngoc: int, _claims: int) -> void:
	if is_instance_valid(outfit_feedback_label):
		outfit_feedback_label.text = msg
		outfit_feedback_label.add_theme_color_override("font_color", Color.GREEN if success else Color.RED)
	_refresh_outfit_section()

func _on_dye_preset_pressed(idx: int) -> void:
	if not is_instance_valid(player):
		find_player()
	if idx < 0 or idx >= OutfitDye3D.OUTFIT_PRESETS.size():
		return
	var preset_name: String = str(OutfitDye3D.OUTFIT_PRESETS[idx].get("name", ""))
	Global.outfit_dye_index = idx
	if not OutfitDye3D.is_premium_outfit(idx) and OutfitDye3D.get_preset_index_by_shop_id(Global.active_outfit_id) >= 0:
		Global.active_outfit_id = "default"
	if is_instance_valid(player):
		player.set("outfit_dye_index", idx)
	Global.save_online_cache()
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("schedule_sync_player_snapshot"):
		nm.call("schedule_sync_player_snapshot", false)
	GameSFX.play("equip", -5.0)
	Global.show_announcement(_lt("OUTFIT_DYED_MSG", [preset_name]), Color.CYAN)
	if is_instance_valid(outfit_feedback_label):
		outfit_feedback_label.text = _lt("OUTFIT_DYED_MSG", [preset_name])
		outfit_feedback_label.add_theme_color_override("font_color", Color.CYAN)
	_refresh_outfit_section()
	_refresh_3d_preview()


func _on_equip_outfit_pressed(outfit_id: String, outfit_name: String) -> void:
	if not is_instance_valid(player):
		find_player()
	if outfit_id != "default" and not (outfit_id in Global.unlocked_outfits):
		Global.show_announcement(_lt("OUTFIT_NOT_OWNED"), Color.RED)
		return
	Global.active_outfit_id = outfit_id
	Global.save_online_cache()
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("schedule_sync_player_snapshot"):
		nm.call("schedule_sync_player_snapshot", false)
	var equipped_ok: bool = false
	if is_instance_valid(player) and player.has_method("equip_outfit_3d"):
		equipped_ok = bool(player.call("equip_outfit_3d", outfit_id))
	GameSFX.play("equip", -4.0)
	if not equipped_ok and outfit_id != "default":
		var wait_msg: String = _lt("OUTFIT_WAIT_3D")
		Global.show_announcement(wait_msg, Color(1.0, 0.85, 0.35))
		if is_instance_valid(outfit_feedback_label):
			outfit_feedback_label.text = wait_msg
			outfit_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	else:
		var ok_msg: String = _lt("OUTFIT_EQUIPPED_MSG", [outfit_name])
		Global.show_announcement(ok_msg, Color.CYAN)
		if is_instance_valid(outfit_feedback_label):
			outfit_feedback_label.text = ok_msg
			outfit_feedback_label.add_theme_color_override("font_color", Color.CYAN)
	_refresh_outfit_section()
	_refresh_3d_preview()


func _on_unlock_outfit_pressed(outfit_id: String, outfit_name: String, cost: int) -> void:
	if Global.tien_ngoc < cost:
		var err_msg: String = _lt("OUTFIT_NO_JADE")
		Global.show_announcement(err_msg, Color.RED)
		if is_instance_valid(outfit_feedback_label):
			outfit_feedback_label.text = err_msg
			outfit_feedback_label.add_theme_color_override("font_color", Color.RED)
		return
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("is_online_connected") and nm.call("is_online_connected") == true and Global.get_meta("has_authenticated", false):
		# Gửi yêu cầu xác thực mở khóa lên Server (tránh client tự trừ/mở khóa cục bộ)
		if nm.has_method("request_unlock_outfit") and nm.call("request_unlock_outfit", outfit_id) == true:
			var wait_msg: String = _lt("OUTFIT_SENDING_SRV", [outfit_name])
			if is_instance_valid(outfit_feedback_label):
				outfit_feedback_label.text = wait_msg
				outfit_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
			return
	var off_msg: String = _lt("OUTFIT_NEED_ONLINE")
	Global.show_announcement(off_msg, Color.RED)
	if is_instance_valid(outfit_feedback_label):
		outfit_feedback_label.text = off_msg
		outfit_feedback_label.add_theme_color_override("font_color", Color.RED)


func _on_watch_ad_jade_pressed() -> void:
	# TODO: Móc nối AdMob Rewarded Video SDK tại đây — sau khi xem xong mới gọi claim_ad_reward_tien_ngoc()
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var msg: String = _lt("OUTFIT_NO_OSM")
	if osm and osm.has_method("claim_ad_reward_tien_ngoc"):
		msg = str(osm.call("claim_ad_reward_tien_ngoc"))
	if is_instance_valid(outfit_feedback_label):
		outfit_feedback_label.text = msg
		outfit_feedback_label.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0) if msg.begins_with("⏳") else Color.RED)
	Global.show_announcement(msg, Color(0.55, 0.92, 1.0) if msg.begins_with("⏳") else Color.RED)
	_refresh_outfit_section()