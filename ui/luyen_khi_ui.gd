extends CanvasLayer

@onready var panel: Panel = $Panel
@onready var btn_luyen_khi: Button = $Panel/BtnLuyenKhi

@onready var btn_phap_bao: Button = $Panel/CategoryBox/BtnPhapBao
@onready var btn_y_phuc: Button = $Panel/CategoryBox/BtnYPhuc
@onready var btn_non_mao: Button = $Panel/CategoryBox/BtnNonMao
@onready var btn_phu_kien: Button = $Panel/CategoryBox/BtnPhuKien
@onready var btn_giay: Button = $Panel/CategoryBox/BtnGiay

var is_crafting: bool = false
var selected_category: String = "Pháp Bảo"
var selected_tier_idx: int = 0
var category_buttons: Dictionary = {}
var tier_card_buttons: Array[Button] = []
var tier_box_ref: HBoxContainer = null
var tier_option: OptionButton = null
var stat_preview_panel: PanelContainer = null
var stat_preview_label: Label = null
var status_label: Label = null

var active_mode: String = "craft" # "craft" | "repair" | "enhance" | "dismantle"
var btn_tab_craft: Button = null
var btn_tab_repair: Button = null
var btn_tab_enhance: Button = null
var btn_tab_dismantle: Button = null
var repair_container: VBoxContainer = null
var repair_list_vbox: VBoxContainer = null
var repair_lt_label: Label = null
var repair_feedback_label: Label = null
var btn_repair_all: Button = null
var enhance_container: VBoxContainer = null
var enhance_list_vbox: VBoxContainer = null
var enhance_res_label: Label = null
var enhance_feedback_label: Label = null
var dismantle_container: VBoxContainer = null
var dismantle_list_vbox: VBoxContainer = null
var dismantle_feedback_label: Label = null
var btn_dismantle_low: Button = null
var anim_frame_ref: Panel = null
var _craft_body_hb: HBoxContainer = null
var _mode_body_host: Control = null
var _stage_overlay: UITheme.CraftStageOverlay = null
var _rate_bar: ProgressBar = null
var _rate_lbl: Label = null
var _result_icon_rect: TextureRect = null
var _result_title_lbl: Label = null
var _slot_ore: Dictionary = {}
var _slot_boss: Dictionary = {}
var _slot_cat: Dictionary = {}
var _slot_flame: Dictionary = {}

func open_ui() -> void:
	if not panel:
		return
	panel.visible = true
	Global.bring_ui_to_front(self)
	GameSFX.play("equip", -7.0)
	_switch_mode(active_mode)

func _ready() -> void:
	layer = 57
	panel.visible = false
	Global.register_focusable_ui(self, panel)
	
	category_buttons = {
		"Pháp Bảo": btn_phap_bao,
		"Y Phục": btn_y_phuc,
		"Nón Mão": btn_non_mao,
		"Phụ Kiện": btn_phu_kien,
		"Giày": btn_giay
	}
	
	apply_ancient_ui_styling()
	setup_layout_and_animation()
	setup_mode_tabs_and_repair_ui()
	
	for cat in category_buttons.keys():
		var btn = category_buttons[cat] as Button
		if btn:
			btn.pressed.connect(func(): _on_select_category(cat))
			
	btn_luyen_khi.pressed.connect(_on_luyen_khi_pressed)
	_switch_mode("craft")
	refresh_recipe_ui()
	var loc_lk := get_node_or_null("/root/Loc")
	if loc_lk and loc_lk.has_signal("language_changed") and not loc_lk.language_changed.is_connected(_on_forge_lang_changed):
		loc_lk.language_changed.connect(_on_forge_lang_changed)

func _lt(key: String, args: Array = []) -> String:
	var loc_n := get_node_or_null("/root/Loc")
	if loc_n and loc_n.has_method("t"):
		return str(loc_n.call("t", key, args))
	return key

func _ltx(vi_s: String) -> String:
	var loc_n := get_node_or_null("/root/Loc")
	if loc_n and loc_n.has_method("tx"):
		return str(loc_n.call("tx", vi_s))
	return vi_s

func _on_forge_lang_changed(_lang: String) -> void:
	refresh_recipe_ui()
	var loc_n := get_node_or_null("/root/Loc")
	if loc_n and loc_n.has_method("apply_to_scene_tree"):
		loc_n.call("apply_to_scene_tree", self)

func _apply_gold_button_style(btn: Button, is_primary: bool = false) -> void:
	UITheme.apply_gold_button(btn, is_primary)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func apply_ancient_ui_styling() -> void:
	if not panel: return
	UITheme.apply_ancient_window(panel, Vector2(980, 560))
	UITheme.ensure_modal_backdrop(self, panel)

func setup_layout_and_animation() -> void:
	var root_vb := VBoxContainer.new()
	root_vb.name = "ForgeMainVBox"
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.offset_left = 14; root_vb.offset_top = 10; root_vb.offset_right = -14; root_vb.offset_bottom = -8
	root_vb.add_theme_constant_override("separation", 6)
	panel.add_child(root_vb)

	# --- HEADER + 4 TAB CHỨC NĂNG RÈN ---
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	root_vb.add_child(hdr)

	var title_lbl := panel.get_node_or_null("TitleLabel") as Label
	if title_lbl:
		title_lbl.get_parent().remove_child(title_lbl)
	else:
		title_lbl = Label.new()
		title_lbl.name = "TitleLabel"
	title_lbl.text = "✦ THẦN BINH CÁC ✦"
	title_lbl.add_theme_font_size_override("font_size", UITheme.fs(15, 16))
	title_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	hdr.add_child(title_lbl)

	var tab_hb := HBoxContainer.new()
	tab_hb.name = "ModeTabHBox"
	tab_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_hb.add_theme_constant_override("separation", 5)
	hdr.add_child(tab_hb)

	btn_tab_craft = Button.new()
	btn_tab_craft.text = "🔥 Rèn Mới"
	btn_tab_craft.custom_minimum_size = Vector2(106, 30)
	btn_tab_craft.focus_mode = Control.FOCUS_NONE
	btn_tab_craft.add_theme_font_size_override("font_size", 11)
	btn_tab_craft.pressed.connect(func(): _switch_mode("craft"))
	tab_hb.add_child(btn_tab_craft)

	btn_tab_enhance = Button.new()
	btn_tab_enhance.text = "✨ Cường Hóa"
	btn_tab_enhance.custom_minimum_size = Vector2(114, 30)
	btn_tab_enhance.focus_mode = Control.FOCUS_NONE
	btn_tab_enhance.add_theme_font_size_override("font_size", 11)
	btn_tab_enhance.pressed.connect(func(): _switch_mode("enhance"))
	tab_hb.add_child(btn_tab_enhance)

	btn_tab_repair = Button.new()
	btn_tab_repair.text = "🔧 Sửa Chữa"
	btn_tab_repair.custom_minimum_size = Vector2(108, 30)
	btn_tab_repair.focus_mode = Control.FOCUS_NONE
	btn_tab_repair.add_theme_font_size_override("font_size", 11)
	btn_tab_repair.pressed.connect(func(): _switch_mode("repair"))
	tab_hb.add_child(btn_tab_repair)

	btn_tab_dismantle = Button.new()
	btn_tab_dismantle.text = "♻ Phân Giải"
	btn_tab_dismantle.custom_minimum_size = Vector2(108, 30)
	btn_tab_dismantle.focus_mode = Control.FOCUS_NONE
	btn_tab_dismantle.add_theme_font_size_override("font_size", 11)
	btn_tab_dismantle.pressed.connect(func(): _switch_mode("dismantle"))
	tab_hb.add_child(btn_tab_dismantle)

	var btn_close := panel.get_node_or_null("BtnClose") as Button
	if btn_close:
		btn_close.get_parent().remove_child(btn_close)
	else:
		btn_close = Button.new()
		btn_close.name = "BtnClose"
	UITheme.apply_close_button(btn_close)
	btn_close.pressed.connect(func():
		if not is_crafting:
			panel.visible = false
	)
	hdr.add_child(btn_close)

	# --- BODY HOST (chứa tab Rèn 3 cột HOẶC tab Cường Hóa / Sửa / Phân Giải) ---
	_mode_body_host = Control.new()
	_mode_body_host.name = "ModeBodyHost"
	_mode_body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mode_body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.add_child(_mode_body_host)

	_craft_body_hb = HBoxContainer.new()
	_craft_body_hb.name = "CraftBodyHBox"
	_craft_body_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	_craft_body_hb.add_theme_constant_override("separation", 10)
	_mode_body_host.add_child(_craft_body_hb)

	# 1. CỘT TRÁI: CUỘN GIẤY CHỌN 5 LOẠI TRANG BỊ + 8 BẬC PHẨM CHẤT
	var left_scroll_panel := PanelContainer.new()
	left_scroll_panel.custom_minimum_size = Vector2(236, 0)
	left_scroll_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll_panel.add_theme_stylebox_override("panel", UITheme.make_parchment_panel_style(10, 10))
	_craft_body_hb.add_child(left_scroll_panel)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 6)
	left_scroll_panel.add_child(left_vb)

	var cat_box := panel.get_node_or_null("CategoryBox") as GridContainer
	if cat_box:
		cat_box.get_parent().remove_child(cat_box)
		cat_box.columns = 3
		cat_box.add_theme_constant_override("h_separation", 4)
		cat_box.add_theme_constant_override("v_separation", 4)
		for btn in category_buttons.values():
			if btn:
				btn.custom_minimum_size = Vector2(64, 26)
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.clip_text = true
				btn.focus_mode = Control.FOCUS_NONE
				btn.add_theme_font_size_override("font_size", 10)
				_apply_gold_button_style(btn, false)
		left_vb.add_child(cat_box)

	var tier_scroll := ScrollContainer.new()
	tier_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tier_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll_container(tier_scroll)
	left_vb.add_child(tier_scroll)

	var tier_list_vb := VBoxContainer.new()
	tier_list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_list_vb.add_theme_constant_override("separation", 5)
	tier_scroll.add_child(tier_list_vb)

	for ti in range(Global.QUALITY_TIERS.size()):
		var t_btn := Button.new()
		t_btn.name = "TierCard_%d" % ti
		t_btn.custom_minimum_size = Vector2(0, 44)
		t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		t_btn.clip_text = true
		t_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t_btn.focus_mode = Control.FOCUS_NONE
		t_btn.expand_icon = true
		t_btn.add_theme_font_size_override("font_size", 11)
		var cap_ti: int = ti
		t_btn.pressed.connect(func():
			if is_crafting:
				return
			selected_tier_idx = cap_ti
			GameSFX.play("equip", -7.0)
			refresh_recipe_ui()
		)
		tier_list_vb.add_child(t_btn)
		tier_card_buttons.append(t_btn)

	# 2. CỘT GIỮA: SẢNH LÒ RÈN THẦN BINH + 4 Ô NGUYÊN LIỆU TRÒN NỐI MẠCH
	var anim_frame := Panel.new()
	anim_frame.name = "AnimFrame"
	anim_frame_ref = anim_frame
	anim_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	anim_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	anim_frame.clip_contents = true
	anim_frame.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_ANTIQUE, Color(0.06, 0.08, 0.11, 0.96), 2, 8, 4))
	_craft_body_hb.add_child(anim_frame)

	var fg_bg := UITheme.load_ui_tex(UITheme.TEX_BG_FORGE_HALL)
	if fg_bg != null:
		var bg_tr := TextureRect.new()
		bg_tr.name = "ForgeHallBg"
		bg_tr.texture = fg_bg
		bg_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_tr.offset_left = 2; bg_tr.offset_top = 2; bg_tr.offset_right = -2; bg_tr.offset_bottom = -2
		bg_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		anim_frame.add_child(bg_tr)

	_stage_overlay = UITheme.CraftStageOverlay.new(Color(1.0, 0.64, 0.24, 0.94))
	anim_frame.add_child(_stage_overlay)

	_slot_ore = UITheme.create_craft_medallion_slot(anim_frame, "SlotOre", Vector2(0.17, 0.25), func():
		if not is_crafting:
			selected_tier_idx = (selected_tier_idx + 1) % Global.QUALITY_TIERS.size()
			GameSFX.play("equip", -7.0)
			refresh_recipe_ui()
	)
	_slot_boss = UITheme.create_craft_medallion_slot(anim_frame, "SlotBoss", Vector2(0.83, 0.25))
	_slot_cat = UITheme.create_craft_medallion_slot(anim_frame, "SlotCat", Vector2(0.17, 0.56), func():
		if not is_crafting:
			var cats := ["Pháp Bảo", "Y Phục", "Nón Mão", "Phụ Kiện", "Giày"]
			var ci: int = cats.find(selected_category)
			_on_select_category(cats[(ci + 1) % cats.size()])
	)
	_slot_flame = UITheme.create_craft_medallion_slot(anim_frame, "SlotFlame", Vector2(0.83, 0.56))

	var stage_bot := PanelContainer.new()
	stage_bot.anchor_left = 0.03; stage_bot.anchor_right = 0.97
	stage_bot.anchor_top = 1.0; stage_bot.anchor_bottom = 1.0
	stage_bot.offset_top = -94; stage_bot.offset_bottom = -8
	stage_bot.add_theme_stylebox_override("panel", UITheme.make_bar_style(Color(0.05, 0.065, 0.095, 0.88), UITheme.GOLD_DIM, 8, 1, 10, 6))
	anim_frame.add_child(stage_bot)

	var sb_vb := VBoxContainer.new()
	sb_vb.add_theme_constant_override("separation", 4)
	stage_bot.add_child(sb_vb)

	_rate_lbl = Label.new()
	_rate_lbl.text = "Tỷ Lệ Thành Khí: 78%"
	_rate_lbl.add_theme_font_size_override("font_size", 11)
	_rate_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	sb_vb.add_child(_rate_lbl)

	_rate_bar = ProgressBar.new()
	_rate_bar.custom_minimum_size = Vector2(0, 12)
	_rate_bar.show_percentage = false
	_rate_bar.max_value = 100.0
	_rate_bar.value = 78.0
	_rate_bar.add_theme_stylebox_override("background", UITheme.make_bar_style(Color(0.06, 0.08, 0.12, 0.95), UITheme.GOLD_DIM, 5, 1))
	_rate_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(Color(0.98, 0.56, 0.20, 0.98), Color(1, 0.88, 0.45, 0.5), 5, 0))
	sb_vb.add_child(_rate_bar)

	status_label = panel.get_node_or_null("StatusLabel") as Label
	if status_label:
		status_label.get_parent().remove_child(status_label)
	else:
		status_label = Label.new()
		status_label.name = "StatusLabel"
	status_label.custom_minimum_size = Vector2(0, 30)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 10)
	status_label.text = "Chọn loại trang bị & cấp bậc muốn rèn..."
	status_label.modulate = Color(1.0, 0.88, 0.45)
	sb_vb.add_child(status_label)

	# 3. CỘT PHẢI: KHUNG THÀNH PHẨM TRANG BỊ + CTA
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(246, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UITheme.make_ornate_dark_panel_style(12, 10))
	_craft_body_hb.add_child(right_panel)

	var r_vb := VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 6)
	right_panel.add_child(r_vb)

	var med_box := PanelContainer.new()
	med_box.custom_minimum_size = Vector2(78, 78)
	med_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	med_box.add_theme_stylebox_override("panel", UITheme.make_round_style(78, Color(0.08, 0.10, 0.15, 0.96), UITheme.GOLD_BRIGHT, 3))
	r_vb.add_child(med_box)

	_result_icon_rect = TextureRect.new()
	_result_icon_rect.custom_minimum_size = Vector2(60, 60)
	_result_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_result_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	med_box.add_child(_result_icon_rect)

	_result_title_lbl = Label.new()
	_result_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_title_lbl.add_theme_font_size_override("font_size", 13)
	_result_title_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	r_vb.add_child(_result_title_lbl)

	stat_preview_panel = PanelContainer.new()
	stat_preview_panel.name = "StatPreviewPanel"
	stat_preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stat_preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_preview_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.GOLD_DIM, 1))
	r_vb.add_child(stat_preview_panel)

	var preview_scroll := ScrollContainer.new()
	preview_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll_container(preview_scroll)
	stat_preview_panel.add_child(preview_scroll)

	stat_preview_label = Label.new()
	stat_preview_label.name = "StatPreviewLabel"
	stat_preview_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stat_preview_label.add_theme_font_size_override("font_size", 11)
	stat_preview_label.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	preview_scroll.add_child(stat_preview_label)

	if btn_luyen_khi:
		btn_luyen_khi.get_parent().remove_child(btn_luyen_khi)
		btn_luyen_khi.custom_minimum_size = Vector2(0, 50)
		btn_luyen_khi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_luyen_khi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn_luyen_khi.add_theme_font_size_override("font_size", 12)
		UITheme.apply_cloud_cta_button(btn_luyen_khi)
		r_vb.add_child(btn_luyen_khi)

	var bnav := UITheme.build_unified_bottom_nav("forge", func(tid: String):
		if tid != "forge" and not is_crafting:
			UITheme.navigate_unified_hub(self, tid)
	)
	root_vb.add_child(bnav)

func setup_mode_tabs_and_repair_ui() -> void:
	repair_container = VBoxContainer.new()
	repair_container.name = "RepairContainer"
	repair_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	repair_container.add_theme_constant_override("separation", 8)
	repair_container.visible = false
	_mode_body_host.add_child(repair_container)

	var top_info := HBoxContainer.new()
	top_info.add_theme_constant_override("separation", 10)
	repair_container.add_child(top_info)

	repair_lt_label = Label.new()
	repair_lt_label.text = "💎 Linh Thạch: 0 LT"
	repair_lt_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	repair_lt_label.add_theme_font_size_override("font_size", 12)
	repair_lt_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	top_info.add_child(repair_lt_label)

	var tip_lbl := Label.new()
	tip_lbl.text = "⚠ Độ bền ≤20%: còn 75% chỉ số · 0%: mất chỉ số"
	tip_lbl.add_theme_font_size_override("font_size", 11)
	tip_lbl.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
	top_info.add_child(tip_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UITheme.style_scroll_container(scroll)
	repair_container.add_child(scroll)

	repair_list_vbox = VBoxContainer.new()
	repair_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	repair_list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(repair_list_vbox)

	var bot_hb := HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 10)
	repair_container.add_child(bot_hb)

	repair_feedback_label = Label.new()
	repair_feedback_label.text = "Chọn món cần tu sửa hoặc bấm Sửa Tất Cả."
	repair_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	repair_feedback_label.add_theme_font_size_override("font_size", 11)
	repair_feedback_label.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	bot_hb.add_child(repair_feedback_label)

	btn_repair_all = Button.new()
	btn_repair_all.text = "⚒ Sửa Tất Cả (0 LT)"
	btn_repair_all.custom_minimum_size = Vector2(215, 36)
	btn_repair_all.focus_mode = Control.FOCUS_NONE
	btn_repair_all.add_theme_font_size_override("font_size", 12)
	UITheme.apply_gold_button(btn_repair_all, true, Color(0.38, 0.95, 0.65))
	btn_repair_all.pressed.connect(func(): repair_all_equipment())
	bot_hb.add_child(btn_repair_all)

	# --- TAB 3: CƯỜNG HÓA TRANG BỊ (+1 -> +15) ---
	enhance_container = VBoxContainer.new()
	enhance_container.name = "EnhanceContainer"
	enhance_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	enhance_container.add_theme_constant_override("separation", 8)
	enhance_container.visible = false
	_mode_body_host.add_child(enhance_container)

	enhance_res_label = Label.new()
	enhance_res_label.text = "💎 Linh Thạch: 0 LT | ⛏ Khoáng & 🔮 Yêu Đan CÙNG BẬC trang bị (+6↑ cần Yêu Đan · Thất bại không vỡ đồ)"
	enhance_res_label.add_theme_font_size_override("font_size", 11)
	enhance_res_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	enhance_container.add_child(enhance_res_label)

	var enh_scroll := ScrollContainer.new()
	enh_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UITheme.style_scroll_container(enh_scroll)
	enhance_container.add_child(enh_scroll)

	enhance_list_vbox = VBoxContainer.new()
	enhance_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enhance_list_vbox.add_theme_constant_override("separation", 6)
	enh_scroll.add_child(enhance_list_vbox)

	enhance_feedback_label = Label.new()
	enhance_feedback_label.text = "✦ +1→+3 tỷ lệ 100%, +4→+15 giảm dần tới 6% (+6↑ cần thêm Yêu Đan cùng bậc, thất bại giữ nguyên cấp)."
	enhance_feedback_label.add_theme_font_size_override("font_size", 11)
	enhance_feedback_label.add_theme_color_override("font_color", Color(0.75, 0.94, 1.0))
	enhance_container.add_child(enhance_feedback_label)

	# --- TAB 4: PHÂN GIẢI ĐỒ THỪA ---
	dismantle_container = VBoxContainer.new()
	dismantle_container.name = "DismantleContainer"
	dismantle_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	dismantle_container.add_theme_constant_override("separation", 8)
	dismantle_container.visible = false
	_mode_body_host.add_child(dismantle_container)

	var dis_top := HBoxContainer.new()
	dis_top.add_theme_constant_override("separation", 10)
	dismantle_container.add_child(dis_top)

	var dis_tip := Label.new()
	dis_tip.text = "♻ Phân giải trang bị chưa mặc trong túi để thu hồi Linh Thạch & Khoáng Thạch!"
	dis_tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dis_tip.add_theme_font_size_override("font_size", 11)
	dis_tip.add_theme_color_override("font_color", Color(0.84, 0.95, 0.88))
	dis_top.add_child(dis_tip)

	btn_dismantle_low = Button.new()
	btn_dismantle_low.text = "♻ Phân Giải Đồ Hạ/Trung"
	btn_dismantle_low.custom_minimum_size = Vector2(195, 30)
	btn_dismantle_low.focus_mode = Control.FOCUS_NONE
	btn_dismantle_low.add_theme_font_size_override("font_size", 11)
	UITheme.apply_gold_button(btn_dismantle_low, true, Color(1.0, 0.65, 0.30))
	btn_dismantle_low.pressed.connect(func(): dismantle_low_quality_items())
	dis_top.add_child(btn_dismantle_low)

	var dis_scroll := ScrollContainer.new()
	dis_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UITheme.style_scroll_container(dis_scroll)
	dismantle_container.add_child(dis_scroll)

	dismantle_list_vbox = VBoxContainer.new()
	dismantle_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dismantle_list_vbox.add_theme_constant_override("separation", 6)
	dis_scroll.add_child(dismantle_list_vbox)

	dismantle_feedback_label = Label.new()
	dismantle_feedback_label.text = "Chọn trang bị thừa cần phân giải."
	dismantle_feedback_label.add_theme_font_size_override("font_size", 11)
	dismantle_feedback_label.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	dismantle_container.add_child(dismantle_feedback_label)

func _switch_mode(mode_name: String) -> void:
	if is_crafting:
		return
	active_mode = mode_name
	var is_craft := (mode_name == "craft")
	var is_repair := (mode_name == "repair")
	var is_enhance := (mode_name == "enhance")
	var is_dismantle := (mode_name == "dismantle")
	if is_instance_valid(_craft_body_hb): _craft_body_hb.visible = is_craft
	if is_instance_valid(repair_container): repair_container.visible = is_repair
	if is_instance_valid(enhance_container): enhance_container.visible = is_enhance
	if is_instance_valid(dismantle_container): dismantle_container.visible = is_dismantle

	if is_instance_valid(btn_tab_craft):
		UITheme.apply_gold_button(btn_tab_craft, is_craft)
		btn_tab_craft.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45) if is_craft else Color(0.76, 0.82, 0.90))
	if is_instance_valid(btn_tab_enhance):
		UITheme.apply_gold_button(btn_tab_enhance, is_enhance, Color(1.0, 0.80, 0.30))
		btn_tab_enhance.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38) if is_enhance else Color(0.76, 0.82, 0.90))
	if is_instance_valid(btn_tab_repair):
		UITheme.apply_gold_button(btn_tab_repair, is_repair)
		btn_tab_repair.add_theme_color_override("font_color", Color(0.42, 0.96, 0.72) if is_repair else Color(0.76, 0.82, 0.90))
	if is_instance_valid(btn_tab_dismantle):
		UITheme.apply_gold_button(btn_tab_dismantle, is_dismantle, Color(1.0, 0.58, 0.30))
		btn_tab_dismantle.add_theme_color_override("font_color", Color(1.0, 0.72, 0.42) if is_dismantle else Color(0.76, 0.82, 0.90))

	if is_craft:
		refresh_recipe_ui()
	elif is_repair:
		refresh_repair_ui()
	elif is_enhance:
		refresh_enhance_ui()
	elif is_dismantle:
		refresh_dismantle_ui()

func _collect_repairable_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var player_ref: Node = null
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		player_ref = players[0]

	var equip_slots := [
		["equipped_phap_bao", "Pháp Bảo"],
		["equipped_y_phuc", "Y Phục"],
		["equipped_non_mao", "Nón Mão"],
		["equipped_phu_kien", "Phụ Kiện"],
		["equipped_giay", "Giày"],
		["equipped_tran_ban", "Trận Bàn"]
	]
	if is_instance_valid(player_ref):
		for slot_pair in equip_slots:
			var g = player_ref.get(slot_pair[0])
			if g is Dictionary and not g.is_empty() and VatPham.is_repairable_equipment(g):
				VatPham.ensure_durability(g)
				entries.append({"item": g, "source": "Đang Đeo", "cost": VatPham.get_repair_cost(g), "ratio": VatPham.get_durability_ratio(g)})

	var ui := get_parent().get_node_or_null("CharacterUI") if get_parent() else null
	if not ui and get_tree().current_scene:
		ui = get_tree().current_scene.find_child("CharacterUI", true, false)
	var inv: Array = ui.inventory_slots if (ui and "inventory_slots" in ui) else Global.inventory_slots
	for slot_item in inv:
		if slot_item is Dictionary and not slot_item.is_empty() and VatPham.is_repairable_equipment(slot_item):
			VatPham.ensure_durability(slot_item)
			entries.append({"item": slot_item, "source": "Trong Túi", "cost": VatPham.get_repair_cost(slot_item), "ratio": VatPham.get_durability_ratio(slot_item)})

	entries.sort_custom(func(a, b): return float(a["ratio"]) < float(b["ratio"]))
	return entries

func refresh_repair_ui() -> void:
	if not is_instance_valid(repair_list_vbox):
		return
	for ch in repair_list_vbox.get_children():
		ch.queue_free()

	var total_lt: int = Global.count_all_linh_thach()
	if is_instance_valid(repair_lt_label):
		repair_lt_label.text = _lt("LK_LT_OWNED", [total_lt])

	var entries := _collect_repairable_entries()
	var total_repair_cost: int = 0
	var damaged_count: int = 0

	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = _lt("LK_NO_GEAR")
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))
		repair_list_vbox.add_child(empty_lbl)
	else:
		for ent in entries:
			var item: Dictionary = ent["item"]
			var cost: int = int(ent["cost"])
			var ratio: float = float(ent["ratio"])
			var cur_d: int = int(item.get("durability", 100))
			var max_d: int = int(item.get("max_durability", 100))
			var pct: int = int(round(ratio * 100.0))
			if cost > 0:
				total_repair_cost += cost
				damaged_count += 1

			var row_panel := PanelContainer.new()
			var b_col := Color(1.0, 0.28, 0.25) if ratio <= 0.0 else (Color(1.0, 0.72, 0.22) if ratio <= 0.20 else (UITheme.GOLD_ANTIQUE if cost > 0 else Color(0.32, 0.55, 0.45, 0.7)))
			row_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(b_col, 2))
			repair_list_vbox.add_child(row_panel)

			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			row_panel.add_child(hb)

			var icon_rect := TextureRect.new()
			icon_rect.custom_minimum_size = Vector2(36, 36)
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.texture = VatPham.get_item_texture(item)
			hb.add_child(icon_rect)

			var info_vb := VBoxContainer.new()
			info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_vb.add_theme_constant_override("separation", 2)
			hb.add_child(info_vb)

			var name_l := Label.new()
			name_l.text = "[%s] %s" % [_ltx(str(ent["source"])), _ltx(VatPham.get_display_name(item))]
			name_l.add_theme_font_size_override("font_size", 12)
			name_l.add_theme_color_override("font_color", Global.get_quality_color(str(item.get("quality", "Hạ phẩm"))))
			info_vb.add_child(name_l)

			var dur_l := Label.new()
			if cur_d <= 0:
				dur_l.text = _lt("LK_ST_BROKEN", [max_d])
				dur_l.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30))
			elif pct <= 20:
				dur_l.text = _lt("LK_ST_LOW", [cur_d, max_d, pct])
				dur_l.add_theme_color_override("font_color", Color(1.0, 0.78, 0.26))
			else:
				dur_l.text = "⚒ %s %d/%d (%d%%)" % [_ltx("Độ bền:"), cur_d, max_d, pct]
				dur_l.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68) if cost == 0 else Color(0.85, 0.92, 1.0))
			dur_l.add_theme_font_size_override("font_size", 11)
			info_vb.add_child(dur_l)

			var req_txt_r: String = VatPham.format_class_requirement_text(item, Global.selected_class)
			if not req_txt_r.is_empty():
				var req_l_r := Label.new()
				req_l_r.text = req_txt_r
				req_l_r.add_theme_font_size_override("font_size", 10)
				var chk_r := VatPham.can_class_equip(item, Global.selected_class)
				req_l_r.add_theme_color_override("font_color", Color(0.55, 0.95, 0.85) if bool(chk_r.get("ok", true)) else Color(1.0, 0.60, 0.36))
				info_vb.add_child(req_l_r)

			var btn_fix := Button.new()
			btn_fix.custom_minimum_size = Vector2(128, 32)
			btn_fix.focus_mode = Control.FOCUS_NONE
			btn_fix.add_theme_font_size_override("font_size", 11)
			if cost <= 0:
				btn_fix.text = _lt("LK_BTN_INTACT")
				btn_fix.disabled = true
				UITheme.apply_gold_button(btn_fix, false)
			else:
				btn_fix.text = _lt("LK_BTN_REPAIR_ONE", [cost])
				btn_fix.disabled = (total_lt < cost)
				UITheme.apply_gold_button(btn_fix, total_lt >= cost, Color(1.0, 0.85, 0.35))
				var captured_item: Dictionary = item
				btn_fix.pressed.connect(func(): repair_single_item(captured_item))
			hb.add_child(btn_fix)

	if is_instance_valid(btn_repair_all):
		if damaged_count <= 0:
			btn_repair_all.text = _lt("LK_BTN_ALL_INTACT")
			btn_repair_all.disabled = true
		else:
			btn_repair_all.text = _lt("LK_BTN_REPAIR_ALL", [damaged_count, total_repair_cost])
			btn_repair_all.disabled = (total_lt < total_repair_cost)

func _sync_after_repair() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		var p := players[0]
		if p.has_method("recalculate_stats"):
			p.call("recalculate_stats")
		if p.has_method("_sync_worn_equipment_visuals"):
			p.call("_sync_worn_equipment_visuals")
		if p.has_method("save_data_to_global"):
			p.call("save_data_to_global")
	var ui := get_parent().get_node_or_null("CharacterUI") if get_parent() else null
	if not ui and get_tree().current_scene:
		ui = get_tree().current_scene.find_child("CharacterUI", true, false)
	if ui:
		if ui.has_method("refresh_equipment_ui"):
			ui.call("refresh_equipment_ui")
		if ui.has_method("refresh_inventory_ui"):
			ui.call("refresh_inventory_ui")
		if ui.has_method("update_player_info"):
			ui.call("update_player_info")
	refresh_repair_ui()

func repair_single_item(item: Dictionary) -> bool:
	var cost: int = VatPham.get_repair_cost(item)
	if cost <= 0:
		return false
	if not Global.spend_linh_thach(cost):
		if is_instance_valid(repair_feedback_label):
			repair_feedback_label.text = _lt("LK_ERR_REPAIR_LT", [cost, str(item.get("name", "Trang Bị"))])
			repair_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.32))
		return false
	VatPham.repair_equipment(item)
	GameSFX.play("craft", -2.0)
	if is_instance_valid(repair_feedback_label):
		repair_feedback_label.text = _lt("LK_OK_REPAIR_ONE", [str(item.get("name", "Trang Bị")), cost])
		repair_feedback_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.60))
	_sync_after_repair()
	return true

func repair_all_equipment() -> Dictionary:
	var entries := _collect_repairable_entries()
	var total_cost: int = 0
	var to_fix: Array[Dictionary] = []
	for ent in entries:
		var c: int = int(ent["cost"])
		if c > 0:
			total_cost += c
			to_fix.append(ent["item"])
	if to_fix.is_empty():
		return {"success": false, "repaired": 0, "cost": 0}
	if not Global.spend_linh_thach(total_cost):
		if is_instance_valid(repair_feedback_label):
			repair_feedback_label.text = _lt("LK_ERR_REPAIR_ALL_LT", [total_cost])
			repair_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.32))
		return {"success": false, "repaired": 0, "cost": total_cost}
	for g in to_fix:
		VatPham.repair_equipment(g)
	GameSFX.play("craft", -1.5)
	if is_instance_valid(repair_feedback_label):
		repair_feedback_label.text = _lt("LK_OK_REPAIR_ALL", [to_fix.size(), total_cost])
		repair_feedback_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.60))
	_sync_after_repair()
	return {"success": true, "repaired": to_fix.size(), "cost": total_cost}

# ==============================================================================
# CƯỜNG HÓA TRANG BỊ (+1 -> +15) & PHÂN GIẢI ĐỒ THỪA
# ==============================================================================
func _get_bag_inventory() -> Array:
	var ui := get_parent().get_node_or_null("CharacterUI") if get_parent() else null
	if not ui and get_tree().current_scene:
		ui = get_tree().current_scene.find_child("CharacterUI", true, false)
	return ui.inventory_slots if (ui and "inventory_slots" in ui) else Global.inventory_slots

func _count_material_by_quality(item_type: String, target_qual: String) -> int:
	var norm_q: String = Global.normalize_quality(target_qual)
	var total: int = 0
	for it in _get_bag_inventory():
		if it is Dictionary and str(it.get("type", "")) == item_type:
			if Global.normalize_quality(str(it.get("quality", "Hạ phẩm"))) == norm_q:
				total += maxi(1, int(it.get("count", 1)))
	return total

func _consume_material_by_quality(item_type: String, target_qual: String, qty: int) -> bool:
	if qty <= 0:
		return true
	if _count_material_by_quality(item_type, target_qual) < qty:
		return false
	var norm_q: String = Global.normalize_quality(target_qual)
	var inv := _get_bag_inventory()
	var left: int = qty
	# Ưu tiên tiêu nguyên liệu Khóa trước, Không Khóa sau, TUYỆT ĐỐI đúng bậc (không nuốt nhầm khoáng bậc cao!)
	for pass_bound in [true, false]:
		for i in range(inv.size()):
			if left <= 0:
				break
			var it = inv[i]
			if not (it is Dictionary) or str(it.get("type", "")) != item_type:
				continue
			if Global.normalize_quality(str(it.get("quality", "Hạ phẩm"))) != norm_q:
				continue
			if bool(it.get("is_bound", false)) != pass_bound:
				continue
			var cnt: int = maxi(1, int(it.get("count", 1)))
			if cnt <= left:
				left -= cnt
				inv[i] = null
			else:
				it["count"] = cnt - left
				left = 0
	return left <= 0

func _count_total_ores() -> int:
	var total: int = 0
	for it in _get_bag_inventory():
		if it is Dictionary and str(it.get("type", "")) == "Khoáng Thạch":
			total += maxi(1, int(it.get("count", 1)))
	return total

func _consume_ores(qty: int) -> bool:
	if qty <= 0:
		return true
	if _count_total_ores() < qty:
		return false
	var inv := _get_bag_inventory()
	var left: int = qty
	for i in range(inv.size()):
		if left <= 0:
			break
		var it = inv[i]
		if it is Dictionary and str(it.get("type", "")) == "Khoáng Thạch":
			var cnt: int = maxi(1, int(it.get("count", 1)))
			if cnt <= left:
				left -= cnt
				inv[i] = null
			else:
				it["count"] = cnt - left
				left = 0
	return left <= 0

func refresh_enhance_ui() -> void:
	if not is_instance_valid(enhance_list_vbox):
		return
	for ch in enhance_list_vbox.get_children():
		ch.queue_free()

	var total_lt: int = Global.count_all_linh_thach()
	var total_ores: int = _count_total_ores()
	if is_instance_valid(enhance_res_label):
		enhance_res_label.text = _lt("LK_ENH_BAR", [total_lt, total_ores])

	var entries := _collect_repairable_entries()
	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = _lt("LK_ENH_NO_GEAR")
		empty_lbl.add_theme_font_size_override("font_size", 12)
		enhance_list_vbox.add_child(empty_lbl)
		return

	for ent in entries:
		var item: Dictionary = ent["item"]
		var cur_lv: int = VatPham.get_enhance_level(item)
		var cost_info := VatPham.get_enhance_cost(item)
		var is_max: bool = cur_lv >= VatPham.MAX_ENHANCE_LEVEL
		var item_qual: String = str(cost_info.get("ore_quality", "Hạ phẩm"))
		var have_ore: int = _count_material_by_quality("Khoáng Thạch", item_qual)
		var req_ore: int = int(cost_info["ore_qty"])
		var req_boss: int = int(cost_info.get("boss_qty", 0))
		var have_boss: int = _count_material_by_quality("Nguyên Liệu Boss", item_qual) if req_boss > 0 else 0

		var row_panel := PanelContainer.new()
		var b_col := Color(1.0, 0.84, 0.25) if cur_lv >= 10 else (Color(0.45, 0.92, 1.0) if cur_lv >= 5 else UITheme.GOLD_ANTIQUE)
		row_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(b_col, 2))
		enhance_list_vbox.add_child(row_panel)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row_panel.add_child(hb)

		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(36, 36)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture = VatPham.get_item_texture(item)
		hb.add_child(icon_rect)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 2)
		hb.add_child(info_vb)

		var name_l := Label.new()
		name_l.text = "[%s] %s" % [_ltx(str(ent["source"])), _ltx(VatPham.get_display_name(item))]
		name_l.add_theme_font_size_override("font_size", 12)
		name_l.add_theme_color_override("font_color", Global.get_quality_color(str(item.get("quality", "Hạ phẩm"))))
		info_vb.add_child(name_l)

		var sub_l := Label.new()
		if is_max:
			sub_l.text = _lt("LK_ENH_MAXED")
			sub_l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
		else:
			var pct_now: int = cur_lv * 5
			var pct_next: int = int(cost_info["next_lv"]) * 5
			var rate_pct: int = int(round(float(cost_info["rate"]) * 100.0))
			var boss_part: String = _lt("LK_ENH_CORE_PART", [req_boss, item_qual, have_boss]) if req_boss > 0 else ""
			sub_l.text = _lt("LK_ENH_COST_LINE", [pct_now, pct_next, rate_pct, int(cost_info["lt"]), req_ore, item_qual, have_ore, boss_part])
			sub_l.add_theme_color_override("font_color", Color(0.82, 0.92, 1.0))
		sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub_l.add_theme_font_size_override("font_size", 11)
		info_vb.add_child(sub_l)

		var req_txt_e: String = VatPham.format_class_requirement_text(item, Global.selected_class)
		if not req_txt_e.is_empty():
			var req_l_e := Label.new()
			req_l_e.text = req_txt_e
			req_l_e.add_theme_font_size_override("font_size", 10)
			var chk_e := VatPham.can_class_equip(item, Global.selected_class)
			req_l_e.add_theme_color_override("font_color", Color(0.55, 0.95, 0.85) if bool(chk_e.get("ok", true)) else Color(1.0, 0.60, 0.36))
			info_vb.add_child(req_l_e)

		var btn_enh := Button.new()
		btn_enh.custom_minimum_size = Vector2(138, 32)
		btn_enh.focus_mode = Control.FOCUS_NONE
		btn_enh.add_theme_font_size_override("font_size", 11)
		if is_max:
			btn_enh.text = "✦ MAX +15"
			btn_enh.disabled = true
			UITheme.apply_gold_button(btn_enh, false)
		else:
			var can_pay: bool = (total_lt >= int(cost_info["lt"])) and (have_ore >= req_ore) and (have_boss >= req_boss)
			btn_enh.text = _lt("LK_ENH_BTN", [int(cost_info["next_lv"])])
			btn_enh.disabled = not can_pay
			UITheme.apply_gold_button(btn_enh, can_pay, Color(1.0, 0.85, 0.30))
			var cap_item: Dictionary = item
			btn_enh.pressed.connect(func(): enhance_equipment_item(cap_item))
		hb.add_child(btn_enh)

func enhance_equipment_item(item: Dictionary) -> Dictionary:
	if is_crafting:
		return {"success": false, "reason": "busy"}
	var cur_lv: int = VatPham.get_enhance_level(item)
	if cur_lv >= VatPham.MAX_ENHANCE_LEVEL:
		return {"success": false, "reason": "max"}
	# Xác minh trang bị vẫn còn thuộc sở hữu người chơi (đang mặc hoặc trong túi) để chống thao tác trên tham chiếu cũ
	var still_owned: bool = false
	for ent in _collect_repairable_entries():
		if ent["item"] == item:
			still_owned = true
			break
	if not still_owned:
		refresh_enhance_ui()
		return {"success": false, "reason": "missing"}
	var cost_info := VatPham.get_enhance_cost(item)
	var item_qual: String = str(cost_info.get("ore_quality", "Hạ phẩm"))
	var lt_cost: int = int(cost_info["lt"])
	var ore_qty: int = int(cost_info["ore_qty"])
	var boss_qty: int = int(cost_info.get("boss_qty", 0))
	var have_ore: int = _count_material_by_quality("Khoáng Thạch", item_qual)
	var have_boss: int = _count_material_by_quality("Nguyên Liệu Boss", item_qual) if boss_qty > 0 else 0
	if Global.count_all_linh_thach() < lt_cost or have_ore < ore_qty or have_boss < boss_qty:
		if is_instance_valid(enhance_feedback_label):
			var boss_msg: String = (" + %d %s [%s]" % [boss_qty, _ltx("Yêu Đan"), _ltx(item_qual)]) if boss_qty > 0 else ""
			enhance_feedback_label.text = _lt("LK_ENH_ERR_MAT", [lt_cost, ore_qty, item_qual, boss_msg])
			enhance_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.32))
		return {"success": false, "reason": "resources"}
	if not Global.spend_linh_thach(lt_cost):
		return {"success": false, "reason": "lt_failed"}
	if not _consume_material_by_quality("Khoáng Thạch", item_qual, ore_qty):
		Global.add_linh_thach_value(lt_cost, true)
		return {"success": false, "reason": "ore_failed"}
	if boss_qty > 0 and not _consume_material_by_quality("Nguyên Liệu Boss", item_qual, boss_qty):
		Global.add_linh_thach_value(lt_cost, true)
		var refund_ore := VatPham.create_ore(item_qual, "Tinh Thiết (Khóa)", ore_qty)
		refund_ore["is_bound"] = true
		refund_ore["_skip_gather_quest"] = true
		Global.add_item_to_inventory(refund_ore)
		return {"success": false, "reason": "boss_failed"}
	var ok: bool = randf() <= float(cost_info["rate"])
	if ok:
		var next_lv: int = int(cost_info["next_lv"])
		item["enhance_level"] = next_lv
		GameSFX.play("craft", -1.5)
		if is_instance_valid(enhance_feedback_label):
			enhance_feedback_label.text = _lt("LK_ENH_OK", [VatPham.get_display_name(item), next_lv * 5])
			enhance_feedback_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.62))
	else:
		GameSFX.play("slam", -5.0)
		if is_instance_valid(enhance_feedback_label):
			enhance_feedback_label.text = _lt("LK_ENH_FAIL", [int(round(float(cost_info["rate"]) * 100.0)), str(item.get("name", "Trang Bị")), cur_lv])
			enhance_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.28))
	_sync_after_repair()
	refresh_enhance_ui()
	return {"success": ok, "level": VatPham.get_enhance_level(item)}

func refresh_dismantle_ui() -> void:
	if not is_instance_valid(dismantle_list_vbox):
		return
	for ch in dismantle_list_vbox.get_children():
		ch.queue_free()

	var inv := _get_bag_inventory()
	var count_found: int = 0
	var low_count: int = 0
	for idx in range(inv.size()):
		var item = inv[idx]
		if item is Dictionary and not item.is_empty() and VatPham.is_repairable_equipment(item):
			count_found += 1
			var norm_q: String = VatPham.normalize_quality(str(item.get("quality", "Hạ phẩm")))
			if norm_q in ["Hạ phẩm", "Trung phẩm"] and VatPham.get_enhance_level(item) == 0:
				low_count += 1
			var yld := VatPham.get_dismantle_yield(item)

			var row_panel := PanelContainer.new()
			row_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.GOLD_ANTIQUE, 1))
			dismantle_list_vbox.add_child(row_panel)

			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			row_panel.add_child(hb)

			var icon_rect := TextureRect.new()
			icon_rect.custom_minimum_size = Vector2(34, 34)
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.texture = VatPham.get_item_texture(item)
			hb.add_child(icon_rect)

			var info_vb := VBoxContainer.new()
			info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(info_vb)

			var name_l := Label.new()
			name_l.text = _ltx(VatPham.get_display_name(item))
			name_l.add_theme_font_size_override("font_size", 12)
			name_l.add_theme_color_override("font_color", Global.get_quality_color(norm_q))
			info_vb.add_child(name_l)

			var sub_l := Label.new()
			if int(yld["ore_qty"]) > 0:
				sub_l.text = _lt("LK_DIS_YIELD_ORE", [int(yld["lt"]), int(yld["ore_qty"]), str(yld["ore_quality"])])
			else:
				sub_l.text = _lt("LK_DIS_YIELD_LT", [int(yld["lt"])])
			sub_l.add_theme_font_size_override("font_size", 11)
			sub_l.add_theme_color_override("font_color", Color(0.65, 0.96, 0.78))
			info_vb.add_child(sub_l)

			var req_txt_d: String = VatPham.format_class_requirement_text(item, Global.selected_class)
			if not req_txt_d.is_empty():
				var req_l_d := Label.new()
				req_l_d.text = req_txt_d
				req_l_d.add_theme_font_size_override("font_size", 10)
				var chk_d := VatPham.can_class_equip(item, Global.selected_class)
				req_l_d.add_theme_color_override("font_color", Color(0.55, 0.95, 0.85) if bool(chk_d.get("ok", true)) else Color(1.0, 0.60, 0.36))
				info_vb.add_child(req_l_d)

			var btn_dis := Button.new()
			btn_dis.text = "♻ Phân Giải"
			btn_dis.custom_minimum_size = Vector2(116, 30)
			btn_dis.focus_mode = Control.FOCUS_NONE
			btn_dis.add_theme_font_size_override("font_size", 11)
			UITheme.apply_gold_button(btn_dis, true, Color(1.0, 0.62, 0.28))
			var cap_idx: int = idx
			btn_dis.pressed.connect(func(): dismantle_bag_slot(cap_idx))
			hb.add_child(btn_dis)

	if count_found == 0:
		var empty_l := Label.new()
		empty_l.text = _lt("LK_DIS_EMPTY")
		empty_l.add_theme_font_size_override("font_size", 12)
		empty_l.add_theme_color_override("font_color", Color(0.76, 0.82, 0.90))
		dismantle_list_vbox.add_child(empty_l)

	if is_instance_valid(btn_dismantle_low):
		btn_dismantle_low.disabled = (low_count == 0)
		btn_dismantle_low.text = _lt("LK_DIS_QUICK_CNT", [low_count])

func dismantle_bag_slot(slot_idx: int) -> Dictionary:
	if is_crafting:
		return {"success": false}
	var inv := _get_bag_inventory()
	if slot_idx < 0 or slot_idx >= inv.size():
		return {"success": false}
	var item = inv[slot_idx]
	if not (item is Dictionary) or item.is_empty() or not VatPham.is_repairable_equipment(item):
		return {"success": false}
	var yld := VatPham.get_dismantle_yield(item)
	var item_name := VatPham.get_display_name(item)
	var out_ore_qty: int = int(yld["ore_qty"])
	var out_ore_qual: String = str(yld["ore_quality"])
	var saved_item: Dictionary = item
	inv[slot_idx] = null
	var ore_ok: bool = true
	var ore_item: Dictionary = {}
	if out_ore_qty > 0 and not out_ore_qual.is_empty():
		ore_item = VatPham.create_ore(out_ore_qual, "Tinh Thiết (Khóa)", out_ore_qty)
		ore_item["is_bound"] = true
		ore_item["_skip_gather_quest"] = true
		ore_ok = Global.can_add_item_to_inventory(ore_item)
	# Kiểm tra đồng thời sức chứa Khoáng + Linh Thạch TRƯỚC khi cộng đồ để hoàn tác 100% nguyên vẹn
	if not ore_ok or not Global.can_fit_linh_thach_value(int(yld["lt"]), true):
		inv[slot_idx] = saved_item
		if is_instance_valid(dismantle_feedback_label):
			dismantle_feedback_label.text = _lt("LK_DIS_BAG_FULL")
			dismantle_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.32))
		return {"success": false, "reason": "bag_full"}
	if out_ore_qty > 0 and not ore_item.is_empty():
		ore_ok = Global.add_item_to_inventory(ore_item)
		if not ore_ok or not Global.can_fit_linh_thach_value(int(yld["lt"]), true):
			if ore_ok:
				_consume_material_by_quality("Khoáng Thạch", out_ore_qual, out_ore_qty)
			inv[slot_idx] = saved_item
			if is_instance_valid(dismantle_feedback_label):
				dismantle_feedback_label.text = _lt("LK_DIS_BAG_FULL")
				dismantle_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.32))
			return {"success": false, "reason": "bag_full"}
	Global.add_linh_thach_value(int(yld["lt"]), true)
	GameSFX.play("craft", -3.0)
	if is_instance_valid(dismantle_feedback_label):
		if out_ore_qty > 0:
			dismantle_feedback_label.text = _lt("LK_DIS_OK_ORE", [item_name, int(yld["lt"]), out_ore_qty, out_ore_qual])
		else:
			dismantle_feedback_label.text = _lt("LK_DIS_OK_LT", [item_name, int(yld["lt"])])
		dismantle_feedback_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
	_sync_after_repair()
	refresh_dismantle_ui()
	return {"success": true, "lt": int(yld["lt"]), "ore_qty": out_ore_qty, "ore_quality": out_ore_qual}

func dismantle_low_quality_items() -> Dictionary:
	if is_crafting:
		return {"success": false, "count": 0}
	var inv := _get_bag_inventory()
	var total_cnt: int = 0
	var total_lt: int = 0
	var total_ore: int = 0
	var ore_by_qual: Dictionary = {}
	var target_indices: Array[int] = []
	for i in range(inv.size()):
		var item = inv[i]
		if item is Dictionary and not item.is_empty() and VatPham.is_repairable_equipment(item):
			var norm_q: String = VatPham.normalize_quality(str(item.get("quality", "Hạ phẩm")))
			if norm_q in ["Hạ phẩm", "Trung phẩm"] and VatPham.get_enhance_level(item) == 0:
				var yld := VatPham.get_dismantle_yield(item)
				target_indices.append(i)
				total_cnt += 1
				total_lt += int(yld["lt"])
				var oq: String = str(yld["ore_quality"])
				var oqty: int = int(yld["ore_qty"])
				if oqty > 0 and not oq.is_empty():
					total_ore += oqty
					ore_by_qual[oq] = int(ore_by_qual.get(oq, 0)) + oqty
	if total_cnt <= 0:
		return {"success": false, "count": 0}
	var empty_before: int = 0
	for s in inv:
		if s == null:
			empty_before += 1
	var needed_slots: int = ore_by_qual.size() + (1 if total_lt > 0 else 0)
	if empty_before + target_indices.size() < needed_slots:
		if is_instance_valid(dismantle_feedback_label):
			dismantle_feedback_label.text = _lt("LK_DIS_BATCH_FULL")
			dismantle_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42))
		return {"success": false, "count": 0}
	for idx in target_indices:
		inv[idx] = null
	for oq in ore_by_qual.keys():
		var ore_item := VatPham.create_ore(str(oq), "Tinh Thiết (Khóa)", int(ore_by_qual[oq]))
		ore_item["is_bound"] = true
		ore_item["_skip_gather_quest"] = true
		Global.add_item_to_inventory(ore_item)
	Global.add_linh_thach_value(total_lt, true)
	GameSFX.play("craft", -1.5)
	if is_instance_valid(dismantle_feedback_label):
		dismantle_feedback_label.text = _lt("LK_DIS_BATCH_OK", [total_cnt, total_lt, total_ore])
		dismantle_feedback_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
	_sync_after_repair()
	refresh_dismantle_ui()
	return {"success": true, "count": total_cnt, "lt": total_lt, "ore": total_ore}

func _on_select_category(cat: String) -> void:
	if is_crafting:
		return
	GameSFX.play("equip", -7.0)
	selected_category = cat
	refresh_recipe_ui()

func _consume_one_from_slot(ui: Node, idx: int) -> void:
	if idx < 0 or idx >= ui.inventory_slots.size():
		return
	var item = ui.inventory_slots[idx]
	if item == null:
		return
	var remain: int = max(1, int(item.get("count", 1))) - 1
	if remain <= 0:
		ui.inventory_slots[idx] = null
	else:
		item["count"] = remain

func _has_space_after_consume(ui: Node, slots_to_consume: Array[int]) -> bool:
	if not ui:
		return false
	for i in range(ui.inventory_slots.size()):
		var item = ui.inventory_slots[i]
		if item == null:
			return true
		if i in slots_to_consume and max(1, int(item.get("count", 1))) <= 1:
			return true
	return false

const ORE_CRAFT_COST: int = 2
const ORE_CRAFT_BY_TIER: Array[int] = [2, 3, 4, 5, 6, 8, 10, 12]
const BOSS_CRAFT_BY_TIER: Array[int] = [1, 1, 2, 2, 3, 4, 5, 6]

static func get_required_ore_qty(tier_idx: int) -> int:
	return ORE_CRAFT_BY_TIER[clampi(tier_idx, 0, ORE_CRAFT_BY_TIER.size() - 1)]

static func get_required_boss_qty(tier_idx: int) -> int:
	return BOSS_CRAFT_BY_TIER[clampi(tier_idx, 0, BOSS_CRAFT_BY_TIER.size() - 1)]

func _consume_material_qty(ui: Node, item_type: String, target_qual: String, req_qty: int) -> bool:
	var used_bound: bool = false
	var left: int = req_qty
	# Ưu tiên tiêu nguyên liệu Khóa trước, Không Khóa sau
	for pass_bound in [true, false]:
		for i in range(ui.inventory_slots.size()):
			if left <= 0:
				break
			var item = ui.inventory_slots[i]
			if not (item is Dictionary):
				continue
			if str(item.get("type", "")) != item_type:
				continue
			if Global.normalize_quality(str(item.get("quality", "Hạ phẩm"))) != target_qual:
				continue
			var is_b: bool = bool(item.get("is_bound", false))
			if is_b != pass_bound:
				continue
			var cnt: int = maxi(1, int(item.get("count", 1)))
			if is_b:
				used_bound = true
			if cnt <= left:
				left -= cnt
				ui.inventory_slots[i] = null
			else:
				item["count"] = cnt - left
				left = 0
	return used_bound

func _will_free_slot_on_consume(ui: Node, item_type: String, target_qual: String, req_qty: int) -> bool:
	var left: int = req_qty
	for pass_bound in [true, false]:
		for i in range(ui.inventory_slots.size()):
			if left <= 0:
				break
			var item = ui.inventory_slots[i]
			if not (item is Dictionary):
				continue
			if str(item.get("type", "")) != item_type:
				continue
			if Global.normalize_quality(str(item.get("quality", "Hạ phẩm"))) != target_qual:
				continue
			if bool(item.get("is_bound", false)) != pass_bound:
				continue
			var cnt: int = maxi(1, int(item.get("count", 1)))
			if cnt <= left:
				return true
			left = 0
	return false

func _has_space_after_consume_qty(ui: Node, ore_qual: String, ore_qty: int, boss_qty: int = 0) -> bool:
	if not ui:
		return false
	for i in range(ui.inventory_slots.size()):
		if ui.inventory_slots[i] == null:
			return true
	if ore_qty > 0 and _will_free_slot_on_consume(ui, "Khoáng Thạch", ore_qual, ore_qty):
		return true
	if boss_qty > 0 and _will_free_slot_on_consume(ui, "Nguyên Liệu Boss", ore_qual, boss_qty):
		return true
	return false

func _scan_materials_for_tier(ui: Node, target_tier: int) -> Dictionary:
	var t_idx: int = clampi(target_tier, 0, Global.QUALITY_TIERS.size() - 1)
	var target_qual: String = Global.QUALITY_TIERS[t_idx]
	var ore_req: int = get_required_ore_qty(t_idx)
	var boss_req: int = get_required_boss_qty(t_idx)
	var needs_boss: bool = (boss_req > 0)
	var res := {
		"tier_idx": t_idx,
		"quality": target_qual,
		"needs_boss": needs_boss,
		"is_immortal_tier": (t_idx >= Global.IMMORTAL_TIER_INDEX),
		"ore_idx": -1,
		"ore_count": 0,
		"ore_req": ore_req,
		"boss_idx": -1,
		"boss_count": 0,
		"boss_req": boss_req,
		"can_craft": false,
		"missing_reasons": [] as Array[String]
	}
	if not ui:
		res["missing_reasons"].append(_lt("CRAFT_NO_BAG"))
		return res

	for i in range(ui.inventory_slots.size()):
		var item = ui.inventory_slots[i]
		if item == null:
			continue
		var item_type: String = str(item.get("type", ""))
		var qty: int = maxi(1, int(item.get("count", 1)))
		var norm_q: String = Global.normalize_quality(str(item.get("quality", "Hạ phẩm")))
		if item_type == "Khoáng Thạch" and norm_q == target_qual:
			res["ore_count"] += qty
			if res["ore_idx"] == -1:
				res["ore_idx"] = i
		elif item_type == "Nguyên Liệu Boss" and norm_q == target_qual:
			res["boss_count"] += qty
			if res["boss_idx"] == -1:
				res["boss_idx"] = i

	if int(res["ore_count"]) < ore_req:
		res["missing_reasons"].append(_lt("LK_MISS_ORE", [ore_req, target_qual, int(res["ore_count"])]))
	if boss_req > 0 and int(res["boss_count"]) < boss_req:
		res["missing_reasons"].append(_lt("LK_MISS_CORE", [boss_req, target_qual, int(res["boss_count"])]))
	res["can_craft"] = (res["missing_reasons"] as Array).is_empty()
	return res

func _build_gear_stat_preview_text(target_qual: String, scan: Dictionary) -> String:
	var success_pct: int = int(round(Global.get_craft_success_rate(target_qual, "khi") * 100.0))
	var max_dur: int = VatPham.get_max_durability_for_quality(target_qual)
	var ore_req: int = int(scan.get("ore_req", ORE_CRAFT_COST))
	var boss_req: int = int(scan.get("boss_req", 1))
	var lines: Array[String] = []
	lines.append(_lt("LK_PREVIEW_HDR", [selected_category, target_qual, success_pct, max_dur]))
	var sub_list: Array = VatPham.EQUIP_SUBTYPES_DB.get(selected_category, [])
	for sub in sub_list:
		var sample: Dictionary = VatPham.create_equipment(selected_category, target_qual, sub)
		var st_key: String = str(sub["stat"])
		var piece_txt: String = _ltx(VatPham.format_stat_piece(st_key, float(sample.get(st_key, 0.0))))
		var wb_note: String = (" (%s)" % _ltx(str(sub.get("weapon_base", "")))) if selected_category == "Pháp Bảo" else ""
		lines.append("  • %s%s: %s" % [_ltx(str(sub["sub_name"])), wb_note, piece_txt])
	if Global.selected_class == "Luyện Khí":
		lines.append(_lt("LK_PASSIVE_NOTE"))
	lines.append("──────────────────────────")
	lines.append(_lt("LK_REQ_LINE", [ore_req, target_qual, int(scan["ore_count"]), boss_req, target_qual, int(scan["boss_count"])]))
	var missing: Array = scan["missing_reasons"]
	if missing.is_empty():
		lines.append(_lt("LK_READY_OK", [target_qual]))
	else:
		lines.append(_lt("CRAFT_MISSING_PREFIX") + ", ".join(missing))
	var ready_tiers: Array[String] = scan.get("ready_tiers", [])
	if not ready_tiers.is_empty():
		var tr_rt: Array[String] = []
		for rt in ready_tiers:
			tr_rt.append(_ltx(rt))
		lines.append(_lt("CRAFT_READY_TIERS_PREFIX") + ", ".join(tr_rt))
	return "\n".join(lines)

func _refresh_tier_option_labels(ui: Node) -> Array[String]:
	var ready_tiers: Array[String] = []
	if is_instance_valid(tier_option):
		tier_option.remove_meta("_loc_orig_items")
	for ti in range(Global.QUALITY_TIERS.size()):
		var q_name: String = Global.QUALITY_TIERS[ti]
		var s := _scan_materials_for_tier(ui, ti)
		var ok: bool = bool(s.get("can_craft", false))
		if ok:
			ready_tiers.append(q_name)
		if is_instance_valid(tier_option) and ti < tier_option.item_count:
			var tag: String = _lt("LK_OPT_HAVE", [int(s.get("ore_count", 0)), int(s.get("boss_count", 0))]) if ok else _lt("CRAFT_OPT_MISSING")
			tier_option.set_item_text(ti, _ltx(q_name) + tag)
	return ready_tiers

func refresh_recipe_ui() -> void:
	if not is_node_ready() or not btn_luyen_khi:
		return
	if active_mode == "repair":
		refresh_repair_ui()
	elif active_mode == "enhance":
		refresh_enhance_ui()
	elif active_mode == "dismantle":
		refresh_dismantle_ui()

	for cat in category_buttons.keys():
		var btn = category_buttons[cat] as Button
		if btn:
			btn.modulate = Color(1.0, 0.85, 0.25) if cat == selected_category else Color.WHITE

	if is_instance_valid(tier_option) and tier_option.selected != selected_tier_idx:
		tier_option.selected = selected_tier_idx

	var scene := get_tree().current_scene
	var ui = scene.get_node_or_null("CharacterUI") if scene else null
	var ready_tiers: Array[String] = _refresh_tier_option_labels(ui)
	var scan := _scan_materials_for_tier(ui, selected_tier_idx)
	scan["ready_tiers"] = ready_tiers
	var target_qual: String = str(scan["quality"])
	var success_pct: int = int(round(Global.get_craft_success_rate(target_qual, "khi") * 100.0))

	if is_instance_valid(stat_preview_label):
		stat_preview_label.text = _build_gear_stat_preview_text(target_qual, scan)
		stat_preview_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0) if bool(scan["can_craft"]) else Color(1.0, 0.80, 0.68))
	if is_instance_valid(stat_preview_panel):
		stat_preview_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(Global.get_quality_color(target_qual) if bool(scan["can_craft"]) else Color(0.95, 0.35, 0.32), 1))

	var cat_icon_map := {
		"Pháp Bảo": "res://Assets/icons_2d/ico_sword.png",
		"Y Phục":   "res://Assets/icons_2d/ico_armor.png",
		"Nón Mão":  "res://Assets/icons_2d/ico_helm.png",
		"Phụ Kiện": "res://Assets/icons_2d/ico_jade_pendant.png",
		"Giày":     "res://Assets/icons_2d/ico_boots.png",
	}
	var cat_tex := UITheme.load_ui_tex(str(cat_icon_map.get(selected_category, "res://Assets/icons_2d/ico_sword.png")))
	var ore_tex := UITheme.load_ui_tex("res://Assets/icons_2d/ico_ore.png")
	var core_tex := UITheme.load_ui_tex("res://Assets/icons_2d/ico_beast_core.png")
	var hammer_tex := UITheme.load_ui_tex("res://Assets/icons_2d/ico_hammer.png")

	for ti in range(tier_card_buttons.size()):
		var tb := tier_card_buttons[ti]
		if not is_instance_valid(tb): continue
		var qn: String = Global.QUALITY_TIERS[ti]
		var sc_t := _scan_materials_for_tier(ui, ti)
		var ok_t: bool = bool(sc_t.get("can_craft", false))
		var is_sel: bool = (ti == selected_tier_idx)
		tb.icon = cat_tex
		tb.text = "%s\n%s" % [_ltx(qn), _ltx("Sẵn sàng") if ok_t else _ltx("Thiếu NL")]
		var bg_c := Color(0.84, 0.75, 0.55, 0.96) if is_sel else Color(0.92, 0.87, 0.76, 0.92)
		var bd_c := UITheme.GOLD_BRIGHT if is_sel else (Color(0.24, 0.62, 0.38, 0.85) if ok_t else Color(0.55, 0.44, 0.30, 0.55))
		tb.add_theme_stylebox_override("normal", UITheme.make_bar_style(bg_c, bd_c, 6, 2 if is_sel else 1, 6, 4))
		tb.add_theme_stylebox_override("hover", UITheme.make_bar_style(bg_c.lightened(0.06), UITheme.GOLD_BRIGHT, 6, 2, 6, 4))
		tb.add_theme_color_override("font_color", UITheme.INK_ON_PARCHMENT)

	if not _slot_ore.is_empty():
		var oc: int = int(scan.get("ore_count", 0))
		var orq: int = int(scan.get("ore_req", 1))
		(_slot_ore["icon"] as TextureRect).texture = ore_tex
		(_slot_ore["name"] as Label).text = _ltx("Khoáng Thạch") + " · " + _ltx(target_qual)
		(_slot_ore["qty"] as Label).text = "(%d/%d)" % [oc, orq]
		(_slot_ore["qty"] as Label).add_theme_color_override("font_color", Color(0.45, 0.96, 0.62) if oc >= orq else Color(1.0, 0.42, 0.36))
		(_slot_ore["badge"] as Label).text = "✓" if oc >= orq else "!"
	if not _slot_boss.is_empty():
		var bc: int = int(scan.get("boss_count", 0))
		var brq: int = int(scan.get("boss_req", 1))
		(_slot_boss["icon"] as TextureRect).texture = core_tex
		(_slot_boss["name"] as Label).text = _ltx("Yêu Đan") + " · " + _ltx(target_qual)
		(_slot_boss["qty"] as Label).text = "(%d/%d)" % [bc, brq]
		(_slot_boss["qty"] as Label).add_theme_color_override("font_color", Color(0.45, 0.96, 0.62) if bc >= brq else Color(1.0, 0.42, 0.36))
		(_slot_boss["badge"] as Label).text = "✓" if bc >= brq else "!"
	if not _slot_cat.is_empty():
		(_slot_cat["icon"] as TextureRect).texture = cat_tex
		(_slot_cat["name"] as Label).text = _ltx(selected_category)
		(_slot_cat["qty"] as Label).text = _ltx("Chạm đổi")
		(_slot_cat["qty"] as Label).add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
		(_slot_cat["badge"] as Label).text = "⚒"
	if not _slot_flame.is_empty():
		(_slot_flame["icon"] as TextureRect).texture = hammer_tex
		(_slot_flame["name"] as Label).text = _ltx("Địa Hỏa Rèn")
		(_slot_flame["qty"] as Label).text = "+20% Bậc" if Global.selected_class == "Luyện Khí" else ("%d%%" % success_pct)
		(_slot_flame["qty"] as Label).add_theme_color_override("font_color", Color(1.0, 0.72, 0.32))
		(_slot_flame["badge"] as Label).text = "🔥"

	if is_instance_valid(_rate_bar):
		_rate_bar.value = float(success_pct)
	if is_instance_valid(_rate_lbl):
		_rate_lbl.text = "%s: %d%%" % [_ltx("Tỷ Lệ Thành Khí"), success_pct]
	if is_instance_valid(_result_icon_rect):
		_result_icon_rect.texture = cat_tex
	if is_instance_valid(_result_title_lbl):
		_result_title_lbl.text = "%s\n[%s]" % [_ltx(selected_category).to_upper(), _ltx(target_qual)]
		_result_title_lbl.add_theme_color_override("font_color", Global.get_quality_color(target_qual))

	if bool(scan["can_craft"]):
		btn_luyen_khi.text = _lt("LK_BTN_FORGE", [
			selected_category, target_qual, success_pct,
			int(scan["ore_count"]), int(scan["ore_req"]),
			int(scan["boss_count"]), int(scan["boss_req"])
		])
		UITheme.apply_cloud_cta_button(btn_luyen_khi)
	else:
		btn_luyen_khi.text = _lt("CRAFT_BTN_MISSING_TIER", [target_qual])
		UITheme.apply_gold_button(btn_luyen_khi, false, Color(0.95, 0.40, 0.35))

func _input(event: InputEvent) -> void:
	if Global.is_hotkey_blocked():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_T:
			if panel.visible and is_crafting:
				get_viewport().set_input_as_handled()
				return
			panel.visible = not panel.visible
			if panel.visible:
				Global.bring_ui_to_front(self)
				GameSFX.play("equip", -7.0)
				refresh_recipe_ui()
			get_viewport().set_input_as_handled()
		elif panel.visible and event.keycode == KEY_ESCAPE:
			if not is_crafting:
				panel.visible = false
			get_viewport().set_input_as_handled()

func _on_luyen_khi_pressed() -> void:
	if is_crafting:
		return
	var scene := get_tree().current_scene
	var ui = scene.get_node_or_null("CharacterUI") if scene else null
	if not ui:
		return
	
	var pre_scan := _scan_materials_for_tier(ui, selected_tier_idx)
	if not bool(pre_scan["can_craft"]):
		GameSFX.play("slam", -6.0)
		if status_label:
			var miss_str: String = ", ".join(pre_scan["missing_reasons"])
			status_label.text = _lt("LK_ERR_CANT", [str(pre_scan["quality"]), miss_str])
			status_label.modulate = Color(1.0, 0.35, 0.35)
		refresh_recipe_ui()
		return

	if not _has_space_after_consume_qty(ui, str(pre_scan["quality"]), int(pre_scan["ore_req"]), int(pre_scan["boss_req"])):
		GameSFX.play("slam", -6.0)
		if status_label:
			status_label.text = _lt("LK_BAG_FULL")
			status_label.modulate = Color(1.0, 0.35, 0.35)
		return
		
	is_crafting = true
	btn_luyen_khi.disabled = true
	if is_instance_valid(tier_option): tier_option.disabled = true
	for b in category_buttons.values():
		if b: b.disabled = true
	GameSFX.play("slam", -4.0)
	if status_label:
		status_label.text = _lt("LK_FORGING", [str(pre_scan["quality"])])
		status_label.modulate = Color(1.0, 0.72, 0.25)
	
	if is_instance_valid(_stage_overlay):
		_stage_overlay.is_active_craft = true
		_stage_overlay.craft_progress = 0.0
		var tw := create_tween()
		tw.tween_property(_stage_overlay, "craft_progress", 1.0, 0.85)
		await tw.finished
		if is_instance_valid(_stage_overlay):
			_stage_overlay.is_active_craft = false
			_stage_overlay.queue_redraw()
	else:
		await get_tree().create_timer(0.85).timeout

	if not is_instance_valid(self) or not is_instance_valid(ui):
		is_crafting = false
		return

	var scan := _scan_materials_for_tier(ui, selected_tier_idx)
	var ore_req_post: int = int(scan.get("ore_req", ORE_CRAFT_COST))
	var boss_req_post: int = int(scan.get("boss_req", 1))
	var has_space_post: bool = bool(scan["can_craft"]) and _has_space_after_consume_qty(ui, str(scan["quality"]), ore_req_post, boss_req_post)
	
	if not bool(scan["can_craft"]) or not has_space_post:
		if status_label:
			if not bool(scan["can_craft"]):
				status_label.text = _lt("CRAFT_ERR_MISSING_RES", [str(scan["quality"]), ", ".join(scan["missing_reasons"])])
			else:
				status_label.text = _lt("LK_BAG_FULL_SHORT")
			status_label.modulate = Color(1.0, 0.35, 0.35)
		is_crafting = false
		btn_luyen_khi.disabled = false
		if is_instance_valid(tier_option): tier_option.disabled = false
		for b in category_buttons.values():
			if b: b.disabled = false
		refresh_recipe_ui()
		return

	var tier_idx: int = int(scan["tier_idx"])
	var is_immortal_tier: bool = bool(scan.get("is_immortal_tier", tier_idx >= Global.IMMORTAL_TIER_INDEX))
	var used_bound: bool = _consume_material_qty(ui, "Khoáng Thạch", str(scan["quality"]), ore_req_post)
	if boss_req_post > 0:
		if _consume_material_qty(ui, "Nguyên Liệu Boss", str(scan["quality"]), boss_req_post):
			used_bound = true
	
	var upgraded := false
	if Global.selected_class == "Luyện Khí" and randf() < 0.20:
		var max_allowed_idx: int = (Global.QUALITY_TIERS.size() - 1) if is_immortal_tier else (Global.IMMORTAL_TIER_INDEX - 1)
		if tier_idx < max_allowed_idx:
			tier_idx += 1
			upgraded = true
			
	var quality: String = Global.QUALITY_TIERS[tier_idx]
	var success_rate: float = Global.get_craft_success_rate(quality, "khi")
	var is_success: bool = randf() < success_rate

	if not is_success:
		# Thất bại: Đúc gãy / Hóa thành quặng vụn
		GameSFX.play("slam", -5.0)
		var scrap_item: Dictionary = {
			"name": "Thiết Tiêu Vụn",
			"type": "Phế Liệu",
			"quality": "Hạ phẩm",
			"count": 1,
			"description": "Phế liệu sinh ra do lò đúc luyện khí bị vỡ (Luyện Khí Thất Bại)."
		}
		ui.add_item(scrap_item)
		ui.refresh_inventory_ui()
		if status_label:
			status_label.text = _lt("LK_FAIL_MSG")
			status_label.modulate = Color(1.0, 0.4, 0.4)
	else:
		# Thành công (đồng bộ 3 chặng: Rèn Luyện Khí -> Túi đồ -> Mặc lên người 3D)
		var new_gear: Dictionary = VatPham.normalize_equipment_item(Global.create_crafted_equipment(selected_category, quality))
		if used_bound:
			new_gear["is_bound"] = true
		
		GameSFX.play("craft", -3.0)
		ui.add_item(new_gear)
		ui.refresh_inventory_ui()
		var qm = get_node_or_null("/root/QuestManager")
		if qm and qm.has_method("record_craft"):
			qm.record_craft()
		if status_label:
			var prefix := _lt("LK_JUMP_PREFIX") if upgraded else _lt("LK_OK_PREFIX")
			var vis_info: Dictionary = VatPham.resolve_equipment_visual(new_gear)
			var detail_note := ""
			if not vis_info.is_empty():
				detail_note = " [%s · %s]" % [_ltx(str(vis_info.get("branch_label", ""))), _ltx(str(vis_info.get("palette_name", "")))]
			var bound_tag := (" (" + _ltx("Khóa") + ")") if used_bound else ""
			var eq_chk := VatPham.can_class_equip(new_gear, Global.selected_class)
			if not bool(eq_chk.get("ok", true)):
				var market_note := _lt("LK_MISMATCH_BOUND") if used_bound else _lt("LK_MISMATCH_FREE")
				status_label.text = prefix + _ltx(str(new_gear["name"])) + detail_note + bound_tag + market_note
				status_label.modulate = Color(1.0, 0.78, 0.35)
			else:
				status_label.text = prefix + _ltx(str(new_gear["name"])) + detail_note + bound_tag
				status_label.modulate = Color(0.45, 1.0, 0.55)
	
	is_crafting = false
	btn_luyen_khi.disabled = false
	if is_instance_valid(tier_option): tier_option.disabled = false
	for b in category_buttons.values():
		if b: b.disabled = false
	var players_save := get_tree().get_nodes_in_group("player")
	if not players_save.is_empty() and players_save[0].has_method("save_data_to_global"):
		players_save[0].call("save_data_to_global", true)
	refresh_recipe_ui()

func _exit_tree() -> void:
	is_crafting = false
