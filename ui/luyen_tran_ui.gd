extends CanvasLayer

@onready var panel: Panel = $Panel
@onready var btn_luyen_tran: Button = $Panel/BtnLuyenTran

var is_crafting: bool = false
var selected_recipe_idx: int = -1
var selected_tier_idx: int = 0
var recipe_buttons: Array[Button] = []
var tier_card_buttons: Array[Button] = []
var tier_option: OptionButton = null
var stat_preview_panel: PanelContainer = null
var stat_preview_label: Label = null
var status_label: Label = null
var _stage_overlay: UITheme.CraftStageOverlay = null
var _rate_bar: ProgressBar = null
var _rate_lbl: Label = null
var _result_icon_rect: TextureRect = null
var _result_title_lbl: Label = null
var _slot_stone: Dictionary = {}
var _slot_ore: Dictionary = {}
var _slot_boss: Dictionary = {}
var _slot_rune: Dictionary = {}
var _tier_list_vbox: VBoxContainer = null

func open_ui() -> void:
	if not panel:
		return
	panel.visible = true
	Global.bring_ui_to_front(self)
	GameSFX.play("equip", -7.0)
	refresh_recipe_ui()

func _ready() -> void:
	layer = 57
	panel.visible = false
	Global.register_focusable_ui(self, panel)
	apply_ancient_ui_styling()
	setup_recipe_selector_ui()
	btn_luyen_tran.pressed.connect(_on_luyen_tran_pressed)
	refresh_recipe_ui()

func _apply_gold_button_style(btn: Button, is_primary: bool = false) -> void:
	UITheme.apply_gold_button(btn, is_primary)

func apply_ancient_ui_styling() -> void:
	if not panel: return
	UITheme.apply_ancient_window(panel, Vector2(980, 560))
	UITheme.ensure_modal_backdrop(self, panel)
	var loc_lt := get_node_or_null("/root/Loc")
	if loc_lt and loc_lt.has_signal("language_changed") and not loc_lt.language_changed.is_connected(_on_craft_lang_changed):
		loc_lt.language_changed.connect(_on_craft_lang_changed)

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

func _on_craft_lang_changed(_lang: String) -> void:
	refresh_recipe_ui()
	var loc_n := get_node_or_null("/root/Loc")
	if loc_n and loc_n.has_method("apply_to_scene_tree"):
		loc_n.call("apply_to_scene_tree", self)

func setup_recipe_selector_ui() -> void:
	# Bố cục 3 cột đồng bộ 100% với Luyện Đan & Luyện Khí (Cuộn Giấy Trái | Đài Trận Pháp & 4 Ô Nguyên Liệu Tròn Giữa | Thành Phẩm Phải | Thanh Nav Đáy)
	var root_vb := VBoxContainer.new()
	root_vb.name = "FormationMainVBox"
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.offset_left = 14; root_vb.offset_top = 10; root_vb.offset_right = -14; root_vb.offset_bottom = -8
	root_vb.add_theme_constant_override("separation", 6)
	panel.add_child(root_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	root_vb.add_child(hdr)

	var title_lbl := panel.get_node_or_null("TitleLabel") as Label
	if title_lbl:
		title_lbl.get_parent().remove_child(title_lbl)
	else:
		title_lbl = Label.new()
		title_lbl.name = "TitleLabel"
	title_lbl.text = "✦ ĐÀI LUYỆN TRẬN PHÁP ✦"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", UITheme.fs(16, 17))
	title_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	hdr.add_child(title_lbl)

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

	var body_hb := HBoxContainer.new()
	body_hb.name = "FormationBodyHBox"
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 10)
	root_vb.add_child(body_hb)

	# 1. CỘT TRÁI: CUỘN GIẤY CHỌN TRẬN ĐỒ & 8 BẬC PHẨM CHẤT
	var left_scroll_panel := PanelContainer.new()
	left_scroll_panel.custom_minimum_size = Vector2(236, 0)
	left_scroll_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll_panel.add_theme_stylebox_override("panel", UITheme.make_parchment_panel_style(10, 10))
	body_hb.add_child(left_scroll_panel)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 6)
	left_scroll_panel.add_child(left_vb)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	left_vb.add_child(grid)

	var btn_rand := Button.new()
	btn_rand.text = "Ngẫu Nhiên"
	btn_rand.custom_minimum_size = Vector2(64, 24)
	btn_rand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rand.clip_text = true
	btn_rand.focus_mode = Control.FOCUS_NONE
	btn_rand.add_theme_font_size_override("font_size", 9)
	_apply_gold_button_style(btn_rand, false)
	btn_rand.pressed.connect(func(): _select_recipe(-1))
	grid.add_child(btn_rand)
	recipe_buttons.append(btn_rand)

	var tran_ban_subtypes: Array = Global.EQUIP_SUBTYPES_DB["Trận Bàn"]
	for i in range(tran_ban_subtypes.size()):
		var sub: Dictionary = tran_ban_subtypes[i]
		var btn := Button.new()
		btn.text = str(sub["sub_name"])
		btn.tooltip_text = str(sub["label"])
		btn.custom_minimum_size = Vector2(64, 24)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 9)
		_apply_gold_button_style(btn, false)
		var idx := i
		btn.pressed.connect(func(): _select_recipe(idx))
		grid.add_child(btn)
		recipe_buttons.append(btn)

	var tier_scroll := ScrollContainer.new()
	tier_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tier_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll_container(tier_scroll)
	left_vb.add_child(tier_scroll)

	_tier_list_vbox = VBoxContainer.new()
	_tier_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tier_list_vbox.add_theme_constant_override("separation", 5)
	tier_scroll.add_child(_tier_list_vbox)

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
		_tier_list_vbox.add_child(t_btn)
		tier_card_buttons.append(t_btn)

	# 2. CỘT GIỮA: SẢNH ĐÀI TRẬN PHÁP + 4 Ô NGUYÊN LIỆU TRÒN NỐI MẠCH
	var center_panel := Panel.new()
	center_panel.name = "AnimFrame"
	center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_panel.clip_contents = true
	center_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.JADE_ACCENT, Color(0.05, 0.08, 0.11, 0.96), 2, 8, 4))
	body_hb.add_child(center_panel)

	var form_bg := UITheme.load_ui_tex(UITheme.TEX_BG_FORMATION_ALTAR)
	if form_bg != null:
		var bg_tr := TextureRect.new()
		bg_tr.name = "FormationAltarBg"
		bg_tr.texture = form_bg
		bg_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_tr.offset_left = 2; bg_tr.offset_top = 2; bg_tr.offset_right = -2; bg_tr.offset_bottom = -2
		bg_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center_panel.add_child(bg_tr)

	_stage_overlay = UITheme.CraftStageOverlay.new(Color(0.34, 0.92, 0.84, 0.92))
	center_panel.add_child(_stage_overlay)

	_slot_stone = UITheme.create_craft_medallion_slot(center_panel, "SlotStone", Vector2(0.17, 0.25), func():
		if not is_crafting:
			selected_tier_idx = (selected_tier_idx + 1) % Global.QUALITY_TIERS.size()
			GameSFX.play("equip", -7.0)
			refresh_recipe_ui()
	)
	_slot_ore = UITheme.create_craft_medallion_slot(center_panel, "SlotOre", Vector2(0.83, 0.25))
	_slot_boss = UITheme.create_craft_medallion_slot(center_panel, "SlotBoss", Vector2(0.17, 0.56))
	_slot_rune = UITheme.create_craft_medallion_slot(center_panel, "SlotRune", Vector2(0.83, 0.56), func():
		if not is_crafting:
			var sub_cnt: int = Global.EQUIP_SUBTYPES_DB["Trận Bàn"].size()
			_select_recipe(-1 if selected_recipe_idx >= sub_cnt - 1 else selected_recipe_idx + 1)
	)

	var stage_bot := PanelContainer.new()
	stage_bot.anchor_left = 0.03; stage_bot.anchor_right = 0.97
	stage_bot.anchor_top = 1.0; stage_bot.anchor_bottom = 1.0
	stage_bot.offset_top = -94; stage_bot.offset_bottom = -8
	stage_bot.add_theme_stylebox_override("panel", UITheme.make_bar_style(Color(0.04, 0.065, 0.095, 0.88), UITheme.JADE_SOFT, 8, 1, 10, 6))
	center_panel.add_child(stage_bot)

	var sb_vb := VBoxContainer.new()
	sb_vb.add_theme_constant_override("separation", 4)
	stage_bot.add_child(sb_vb)

	_rate_lbl = Label.new()
	_rate_lbl.text = "Tỷ Lệ Thành Trận: 75%"
	_rate_lbl.add_theme_font_size_override("font_size", 11)
	_rate_lbl.add_theme_color_override("font_color", UITheme.JADE_ACCENT)
	sb_vb.add_child(_rate_lbl)

	_rate_bar = ProgressBar.new()
	_rate_bar.custom_minimum_size = Vector2(0, 12)
	_rate_bar.show_percentage = false
	_rate_bar.max_value = 100.0
	_rate_bar.value = 75.0
	_rate_bar.add_theme_stylebox_override("background", UITheme.make_bar_style(Color(0.06, 0.08, 0.12, 0.95), UITheme.GOLD_DIM, 5, 1))
	_rate_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(Color(0.28, 0.86, 0.78, 0.98), Color(0.65, 1.0, 0.95, 0.5), 5, 0))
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
	status_label.text = "Chọn trận đồ & cấp bậc muốn khắc họa..."
	status_label.modulate = Color(0.45, 0.92, 1.0)
	sb_vb.add_child(status_label)

	# 3. CỘT PHẢI: KHUNG THÀNH PHẨM TRẬN BÀN + CTA
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(246, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UITheme.make_ornate_dark_panel_style(12, 10))
	body_hb.add_child(right_panel)

	var r_vb := VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 6)
	right_panel.add_child(r_vb)

	var med_box := PanelContainer.new()
	med_box.custom_minimum_size = Vector2(78, 78)
	med_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	med_box.add_theme_stylebox_override("panel", UITheme.make_round_style(78, Color(0.06, 0.12, 0.16, 0.96), UITheme.JADE_ACCENT, 3))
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

	if btn_luyen_tran:
		btn_luyen_tran.get_parent().remove_child(btn_luyen_tran)
		btn_luyen_tran.custom_minimum_size = Vector2(0, 50)
		btn_luyen_tran.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_luyen_tran.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn_luyen_tran.add_theme_font_size_override("font_size", 12)
		UITheme.apply_cloud_cta_button(btn_luyen_tran)
		r_vb.add_child(btn_luyen_tran)

	var bnav := UITheme.build_unified_bottom_nav("formation", func(tid: String):
		if tid != "formation" and not is_crafting:
			UITheme.navigate_unified_hub(self, tid)
	)
	root_vb.add_child(bnav)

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

const TRAN_STONE_BY_TIER: Array[int] = [10, 3, 1, 1, 1, 2, 3, 5]
const TRAN_ORE_BY_TIER: Array[int] = [1, 2, 3, 4, 5, 6, 8, 10]
const TRAN_BOSS_BY_TIER: Array[int] = [1, 1, 1, 2, 2, 3, 4, 5]

static func get_required_stone_qty(tier_idx: int) -> int:
	return TRAN_STONE_BY_TIER[clampi(tier_idx, 0, TRAN_STONE_BY_TIER.size() - 1)]

static func get_required_ore_qty(tier_idx: int) -> int:
	return TRAN_ORE_BY_TIER[clampi(tier_idx, 0, TRAN_ORE_BY_TIER.size() - 1)]

static func get_required_boss_qty(tier_idx: int) -> int:
	return TRAN_BOSS_BY_TIER[clampi(tier_idx, 0, TRAN_BOSS_BY_TIER.size() - 1)]

func _consume_material_qty(ui: Node, item_type: String, target_qual: String, req_qty: int) -> bool:
	var used_bound: bool = false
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

func _will_free_slot_for(ui: Node, item_type: String, target_qual: String, req_qty: int) -> bool:
	if req_qty <= 0:
		return false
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

func _has_space_after_consume_tran(ui: Node, stone_qual: String, stone_qty: int, target_qual: String, ore_qty: int, boss_qty: int) -> bool:
	if not ui:
		return false
	for i in range(ui.inventory_slots.size()):
		if ui.inventory_slots[i] == null:
			return true
	if _will_free_slot_for(ui, "Linh Thạch", stone_qual, stone_qty):
		return true
	if _will_free_slot_for(ui, "Khoáng Thạch", target_qual, ore_qty):
		return true
	if _will_free_slot_for(ui, "Nguyên Liệu Boss", target_qual, boss_qty):
		return true
	return false

func _scan_materials_for_tier(ui: Node, target_tier: int) -> Dictionary:
	var t_idx: int = clampi(target_tier, 0, Global.QUALITY_TIERS.size() - 1)
	var target_qual: String = Global.QUALITY_TIERS[t_idx]
	# Linh Thạch có tối đa bậc Tiên phẩm -> từ Tiên phẩm trở lên dùng Tiên phẩm LT + Khoáng & Yêu Đan đúng bậc chọn!
	var req_stone_qual: String = VatPham.clamp_spirit_stone_quality(target_qual)
	var req_stone_qty: int = get_required_stone_qty(t_idx)
	var req_ore_qty: int = get_required_ore_qty(t_idx)
	var req_boss_qty: int = get_required_boss_qty(t_idx)
	var res := {
		"tier_idx": t_idx,
		"quality": target_qual,
		"req_stone_qual": req_stone_qual,
		"req_stone_qty": req_stone_qty,
		"ore_req": req_ore_qty,
		"boss_req": req_boss_qty,
		"needs_boss": (req_boss_qty > 0),
		"is_immortal_tier": (t_idx >= Global.IMMORTAL_TIER_INDEX),
		"stone_idx": -1,
		"stone_count": 0,
		"ore_idx": -1,
		"ore_count": 0,
		"boss_idx": -1,
		"boss_count": 0,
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
		if item_type == "Linh Thạch" and norm_q == req_stone_qual:
			res["stone_count"] += qty
			if res["stone_idx"] == -1:
				res["stone_idx"] = i
		elif item_type == "Khoáng Thạch" and norm_q == target_qual:
			res["ore_count"] += qty
			if res["ore_idx"] == -1:
				res["ore_idx"] = i
		elif item_type == "Nguyên Liệu Boss" and norm_q == target_qual:
			res["boss_count"] += qty
			if res["boss_idx"] == -1:
				res["boss_idx"] = i

	if int(res["stone_count"]) < req_stone_qty:
		res["missing_reasons"].append(_lt("LT_MISS_LT", [req_stone_qty, req_stone_qual, int(res["stone_count"])]))
	if int(res["ore_count"]) < req_ore_qty:
		res["missing_reasons"].append(_lt("LT_MISS_ORE", [req_ore_qty, target_qual, int(res["ore_count"])]))
	if int(res["boss_count"]) < req_boss_qty:
		res["missing_reasons"].append(_lt("LT_MISS_CORE", [req_boss_qty, target_qual, int(res["boss_count"])]))
	res["can_craft"] = (res["missing_reasons"] as Array).is_empty()
	return res

func _build_tran_stat_preview_text(target_qual: String, scan: Dictionary) -> String:
	var success_pct: int = int(round(Global.get_craft_success_rate(target_qual, "tran") * 100.0))
	var max_dur: int = VatPham.get_max_durability_for_quality(target_qual)
	var tran_ban_subtypes: Array = Global.EQUIP_SUBTYPES_DB["Trận Bàn"]
	var lines: Array[String] = []
	lines.append(_lt("LT_PREVIEW_HDR", [target_qual, success_pct, max_dur]))
	if selected_recipe_idx >= 0 and selected_recipe_idx < tran_ban_subtypes.size():
		var sub: Dictionary = tran_ban_subtypes[selected_recipe_idx]
		var sample: Dictionary = VatPham.create_equipment("Trận Bàn", target_qual, sub)
		lines.append("• %s: %s" % [_ltx("Trận Bàn"), _ltx(str(sample.get("name", "")))])
		lines.append(_lt("LT_BASE_EFF", [str(sample.get("stat_label", ""))]))
		if Global.selected_class == "Trận Pháp":
			lines.append(_lt("LT_PASSIVE_NOTE"))
	else:
		lines.append(_lt("LT_RAND_DESC", [target_qual]))
		for sub in tran_ban_subtypes:
			var sample: Dictionary = VatPham.create_equipment("Trận Bàn", target_qual, sub)
			var st_key: String = str(sub["stat"])
			lines.append("  - %s: %s" % [_ltx(str(sub["sub_name"])), _ltx(VatPham.format_stat_piece(st_key, float(sample.get(st_key, 0.0))))])
	lines.append("──────────────────────────")
	var req_sq: String = str(scan["req_stone_qual"])
	var req_sqty: int = int(scan.get("req_stone_qty", 1))
	var req_oqty: int = int(scan.get("ore_req", 1))
	var req_bqty: int = int(scan.get("boss_req", 1))
	lines.append(_lt("LT_REQ_LINE", [
		req_sqty, req_sq, int(scan["stone_count"]),
		req_oqty, target_qual, int(scan["ore_count"]),
		req_bqty, target_qual, int(scan["boss_count"])
	]))
	var missing: Array = scan["missing_reasons"]
	if missing.is_empty():
		lines.append(_lt("LT_READY_OK", [target_qual]))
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
			var tag: String = _lt("CRAFT_OPT_HAVE", [int(s.get("stone_count", 0))]) if ok else _lt("CRAFT_OPT_MISSING")
			tier_option.set_item_text(ti, _ltx(q_name) + tag)
	return ready_tiers

func _select_recipe(idx: int) -> void:
	if is_crafting:
		return
	GameSFX.play("equip", -7.0)
	selected_recipe_idx = idx
	refresh_recipe_ui()

func refresh_recipe_ui() -> void:
	if not is_node_ready() or not btn_luyen_tran:
		return

	for i in range(recipe_buttons.size()):
		var mapped_idx := i - 1
		recipe_buttons[i].modulate = Color(1.0, 0.85, 0.25) if mapped_idx == selected_recipe_idx else Color.WHITE

	if is_instance_valid(tier_option) and tier_option.selected != selected_tier_idx:
		tier_option.selected = selected_tier_idx

	var scene := get_tree().current_scene
	var ui = scene.get_node_or_null("CharacterUI") if scene else null
	var ready_tiers: Array[String] = _refresh_tier_option_labels(ui)
	var scan := _scan_materials_for_tier(ui, selected_tier_idx)
	scan["ready_tiers"] = ready_tiers
	var tran_ban_subtypes: Array = Global.EQUIP_SUBTYPES_DB["Trận Bàn"]
	var target_name: String = "Trận Bàn" if selected_recipe_idx == -1 else tran_ban_subtypes[selected_recipe_idx]["sub_name"]
	var target_qual: String = str(scan["quality"])
	var success_pct: int = int(round(Global.get_craft_success_rate(target_qual, "tran") * 100.0))

	if is_instance_valid(stat_preview_label):
		stat_preview_label.text = _build_tran_stat_preview_text(target_qual, scan)
		stat_preview_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0) if bool(scan["can_craft"]) else Color(1.0, 0.80, 0.68))
	if is_instance_valid(stat_preview_panel):
		stat_preview_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(Global.get_quality_color(target_qual) if bool(scan["can_craft"]) else Color(0.95, 0.35, 0.32), 1))

	var disk_tex := UITheme.load_ui_tex("res://Assets/icons_2d/ico_formation_disk.png")
	var stone_tex := UITheme.load_ui_tex("res://Assets/icons_2d/ico_spirit_stone.png")
	var ore_tex := UITheme.load_ui_tex("res://Assets/icons_2d/ico_ore.png")
	var core_tex := UITheme.load_ui_tex("res://Assets/icons_2d/ico_beast_core.png")

	for ti in range(tier_card_buttons.size()):
		var tb := tier_card_buttons[ti]
		if not is_instance_valid(tb): continue
		var qn: String = Global.QUALITY_TIERS[ti]
		var sc_t := _scan_materials_for_tier(ui, ti)
		var ok_t: bool = bool(sc_t.get("can_craft", false))
		var is_sel: bool = (ti == selected_tier_idx)
		tb.icon = disk_tex
		tb.text = "%s\n%s" % [_ltx(qn), _ltx("Sẵn sàng") if ok_t else _ltx("Thiếu NL")]
		var bg_c := Color(0.84, 0.75, 0.55, 0.96) if is_sel else Color(0.92, 0.87, 0.76, 0.92)
		var bd_c := UITheme.GOLD_BRIGHT if is_sel else (Color(0.24, 0.62, 0.38, 0.85) if ok_t else Color(0.55, 0.44, 0.30, 0.55))
		tb.add_theme_stylebox_override("normal", UITheme.make_bar_style(bg_c, bd_c, 6, 2 if is_sel else 1, 6, 4))
		tb.add_theme_stylebox_override("hover", UITheme.make_bar_style(bg_c.lightened(0.06), UITheme.GOLD_BRIGHT, 6, 2, 6, 4))
		tb.add_theme_color_override("font_color", UITheme.INK_ON_PARCHMENT)

	if not _slot_stone.is_empty():
		var sc_n: int = int(scan.get("stone_count", 0))
		var sr_n: int = int(scan.get("req_stone_qty", 1))
		(_slot_stone["icon"] as TextureRect).texture = stone_tex
		(_slot_stone["name"] as Label).text = _ltx("Linh Thạch") + " · " + _ltx(str(scan.get("req_stone_qual", target_qual)))
		(_slot_stone["qty"] as Label).text = "(%d/%d)" % [sc_n, sr_n]
		(_slot_stone["qty"] as Label).add_theme_color_override("font_color", Color(0.45, 0.96, 0.62) if sc_n >= sr_n else Color(1.0, 0.42, 0.36))
		(_slot_stone["badge"] as Label).text = "✓" if sc_n >= sr_n else "!"
	if not _slot_ore.is_empty():
		var oc_n: int = int(scan.get("ore_count", 0))
		var or_n: int = int(scan.get("ore_req", 1))
		(_slot_ore["icon"] as TextureRect).texture = ore_tex
		(_slot_ore["name"] as Label).text = _ltx("Khoáng Thạch") + " · " + _ltx(target_qual)
		(_slot_ore["qty"] as Label).text = "(%d/%d)" % [oc_n, or_n]
		(_slot_ore["qty"] as Label).add_theme_color_override("font_color", Color(0.45, 0.96, 0.62) if oc_n >= or_n else Color(1.0, 0.42, 0.36))
		(_slot_ore["badge"] as Label).text = "✓" if oc_n >= or_n else "!"
	if not _slot_boss.is_empty():
		var bc_n: int = int(scan.get("boss_count", 0))
		var br_n: int = int(scan.get("boss_req", 1))
		(_slot_boss["icon"] as TextureRect).texture = core_tex
		(_slot_boss["name"] as Label).text = _ltx("Yêu Đan") + " · " + _ltx(target_qual)
		(_slot_boss["qty"] as Label).text = "(%d/%d)" % [bc_n, br_n]
		(_slot_boss["qty"] as Label).add_theme_color_override("font_color", Color(0.45, 0.96, 0.62) if bc_n >= br_n else Color(1.0, 0.42, 0.36))
		(_slot_boss["badge"] as Label).text = "✓" if bc_n >= br_n else "!"
	if not _slot_rune.is_empty():
		(_slot_rune["icon"] as TextureRect).texture = disk_tex
		(_slot_rune["name"] as Label).text = _ltx(target_name)
		(_slot_rune["qty"] as Label).text = "+20% Bậc" if Global.selected_class == "Trận Pháp" else _ltx("Chạm đổi")
		(_slot_rune["qty"] as Label).add_theme_color_override("font_color", UITheme.JADE_ACCENT)
		(_slot_rune["badge"] as Label).text = "🌀"

	if is_instance_valid(_rate_bar):
		_rate_bar.value = float(success_pct)
	if is_instance_valid(_rate_lbl):
		_rate_lbl.text = "%s: %d%%" % [_ltx("Tỷ Lệ Thành Trận"), success_pct]
	if is_instance_valid(_result_icon_rect):
		_result_icon_rect.texture = disk_tex
	if is_instance_valid(_result_title_lbl):
		_result_title_lbl.text = "%s\n[%s]" % [_ltx(target_name).to_upper(), _ltx(target_qual)]
		_result_title_lbl.add_theme_color_override("font_color", Global.get_quality_color(target_qual))

	if bool(scan["can_craft"]):
		btn_luyen_tran.text = _lt("LT_BTN_CRAFT", [
			target_name, target_qual, success_pct,
			int(scan["stone_count"]), int(scan["req_stone_qty"]),
			int(scan["ore_count"]), int(scan["ore_req"]),
			int(scan["boss_count"]), int(scan["boss_req"])
		])
		UITheme.apply_cloud_cta_button(btn_luyen_tran)
	else:
		btn_luyen_tran.text = _lt("CRAFT_BTN_MISSING_TIER", [target_qual])
		UITheme.apply_gold_button(btn_luyen_tran, false, Color(0.95, 0.40, 0.35))

func _input(event: InputEvent) -> void:
	if Global.is_hotkey_blocked():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Y:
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

func _on_luyen_tran_pressed() -> void:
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
			status_label.text = _lt("LT_ERR_CANT", [str(pre_scan["quality"]), miss_str])
			status_label.modulate = Color(1.0, 0.35, 0.35)
		refresh_recipe_ui()
		return

	if not _has_space_after_consume_tran(ui, str(pre_scan["req_stone_qual"]), int(pre_scan.get("req_stone_qty", 1)), str(pre_scan["quality"]), int(pre_scan.get("ore_req", 1)), int(pre_scan.get("boss_req", 1))):
		GameSFX.play("slam", -6.0)
		if status_label:
			status_label.text = _lt("LT_BAG_FULL")
			status_label.modulate = Color(1.0, 0.35, 0.35)
		return
		
	is_crafting = true
	btn_luyen_tran.disabled = true
	if is_instance_valid(tier_option): tier_option.disabled = true
	for b in recipe_buttons:
		if b: b.disabled = true
	GameSFX.play("rune", -4.0)
	if status_label:
		status_label.text = _lt("LT_ENGRAVING", [str(pre_scan["quality"])])
		status_label.modulate = Color(0.4, 0.85, 1.0)
	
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
	var req_sqty_post: int = int(scan.get("req_stone_qty", 1))
	var req_oqty_post: int = int(scan.get("ore_req", 1))
	var req_bqty_post: int = int(scan.get("boss_req", 1))
	var has_space_post: bool = bool(scan["can_craft"]) and _has_space_after_consume_tran(ui, str(scan["req_stone_qual"]), req_sqty_post, str(scan["quality"]), req_oqty_post, req_bqty_post)
	
	if not bool(scan["can_craft"]) or not has_space_post:
		if status_label:
			if not bool(scan["can_craft"]):
				status_label.text = _lt("CRAFT_ERR_MISSING_RES", [str(scan["quality"]), ", ".join(scan["missing_reasons"])])
			else:
				status_label.text = _lt("LT_BAG_FULL_SHORT")
			status_label.modulate = Color(1.0, 0.35, 0.35)
		is_crafting = false
		btn_luyen_tran.disabled = false
		if is_instance_valid(tier_option): tier_option.disabled = false
		for b in recipe_buttons:
			if b: b.disabled = false
		refresh_recipe_ui()
		return

	var tier_idx: int = int(scan["tier_idx"])
	var is_immortal_tier: bool = bool(scan.get("is_immortal_tier", tier_idx >= Global.IMMORTAL_TIER_INDEX))
	var used_bound: bool = _consume_material_qty(ui, "Linh Thạch", str(scan["req_stone_qual"]), req_sqty_post)
	if _consume_material_qty(ui, "Khoáng Thạch", str(scan["quality"]), req_oqty_post):
		used_bound = true
	if _consume_material_qty(ui, "Nguyên Liệu Boss", str(scan["quality"]), req_bqty_post):
		used_bound = true
	
	var upgraded := false
	if Global.selected_class == "Trận Pháp" and randf() < 0.20:
		var max_allowed_idx: int = (Global.QUALITY_TIERS.size() - 1) if is_immortal_tier else (Global.IMMORTAL_TIER_INDEX - 1)
		if tier_idx < max_allowed_idx:
			tier_idx += 1
			upgraded = true
			
	var quality: String = Global.QUALITY_TIERS[tier_idx]
	var success_rate: float = Global.get_craft_success_rate(quality, "tran")
	var is_success: bool = randf() < success_rate

	if not is_success:
		# Thất bại: Trận văn tán loạn / Trận thạch vỡ vụn
		GameSFX.play("slam", -5.0)
		var frag_item: Dictionary = {
			"name": "Trận Văn Toái Phiến",
			"type": "Phế Liệu",
			"quality": "Hạ phẩm",
			"count": 1,
			"description": "Mảnh vỡ trận thạch sinh ra do khắc trận văn thất bại."
		}
		ui.add_item(frag_item)
		ui.refresh_inventory_ui()
		if status_label:
			status_label.text = _lt("LT_FAIL_MSG")
			status_label.modulate = Color(1.0, 0.4, 0.4)
	else:
		# Thành công
		var tran_ban_subtypes: Array = Global.EQUIP_SUBTYPES_DB["Trận Bàn"]
		var sub_override: Dictionary = {} if selected_recipe_idx == -1 else tran_ban_subtypes[selected_recipe_idx]
		var new_array: Dictionary = Global.create_crafted_equipment("Trận Bàn", quality, sub_override)
		if used_bound:
			new_array["is_bound"] = true
		
		GameSFX.play("craft", -3.0)
		ui.add_item(new_array)
		ui.refresh_inventory_ui()
		var qm = get_node_or_null("/root/QuestManager")
		if qm and qm.has_method("record_craft"):
			qm.record_craft()
		if status_label:
			var prefix := _lt("LT_JUMP_PREFIX") if upgraded else _lt("LT_OK_PREFIX")
			var bound_tag := (" (" + _ltx("Khóa") + ")") if used_bound else ""
			status_label.text = prefix + _ltx(str(new_array["name"])) + bound_tag
			status_label.modulate = Color(0.45, 1.0, 0.55)
	
	is_crafting = false
	btn_luyen_tran.disabled = false
	if is_instance_valid(tier_option): tier_option.disabled = false
	for b in recipe_buttons:
		if b: b.disabled = false
	var players_save := get_tree().get_nodes_in_group("player")
	if not players_save.is_empty() and players_save[0].has_method("save_data_to_global"):
		players_save[0].call("save_data_to_global", true)
	refresh_recipe_ui()

func _exit_tree() -> void:
	is_crafting = false
