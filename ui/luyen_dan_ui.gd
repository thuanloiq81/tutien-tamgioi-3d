extends CanvasLayer

@onready var panel: Panel = $Panel
@onready var btn_luyen_dan: Button = $Panel/BtnLuyenDan
@onready var anim_sprite: AnimatedSprite2D = $Panel/CraftAnim if has_node("Panel/CraftAnim") else null

var is_crafting: bool = false
var selected_recipe_idx: int = -1
var selected_tier_idx: int = 0
var aux_tier_1: int = -1 # -1 = không dùng, 0..7 = bậc Thảo Dược phụ 1
var aux_tier_2: int = -1 # -1 = không dùng, 0..7 = bậc Thảo Dược phụ 2
var recipe_buttons: Array[Button] = []
var tier_option: OptionButton = null
var aux_option_1: OptionButton = null
var aux_option_2: OptionButton = null
var btn_auto_aux: Button = null
var stat_preview_panel: PanelContainer = null
var stat_preview_label: Label = null
var status_label: Label = null

func _ready() -> void:
	layer = 57
	panel.visible = false
	Global.register_focusable_ui(self, panel)
	apply_ancient_ui_styling()
	setup_recipe_selector_ui()
	setup_animation_frame()
	btn_luyen_dan.pressed.connect(_on_luyen_dan_pressed)
	refresh_recipe_ui()

func _apply_gold_button_style(btn: Button, is_primary: bool = false) -> void:
	UITheme.apply_gold_button(btn, is_primary)

func apply_ancient_ui_styling() -> void:
	if not panel: return
	UITheme.apply_ancient_window(panel, Vector2(720, 540))
	UITheme.ensure_modal_backdrop(self, panel)

	var title_lbl = panel.get_node_or_null("TitleLabel") as Label
	if title_lbl:
		title_lbl.text = "✦ LÔ ĐỈNH LUYỆN ĐAN ✦"
		title_lbl.position = Vector2(22, 16)
		title_lbl.add_theme_font_size_override("font_size", UITheme.fs(16, 17))
		title_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	if not panel.get_node_or_null("XianxiaHeaderDivider"):
		var div := UITheme.make_header_divider()
		div.position = Vector2(22, 42)
		div.size = Vector2(630, 10)
		panel.add_child(div)

	var btn_close := panel.get_node_or_null("BtnClose") as Button
	if not btn_close:
		btn_close = Button.new()
		btn_close.name = "BtnClose"
		panel.add_child(btn_close)
	UITheme.apply_close_button(btn_close)
	var c_sz := UITheme.close_button_size()
	btn_close.anchor_left = 1.0
	btn_close.anchor_right = 1.0
	btn_close.offset_left = -(c_sz.x + 12.0)
	btn_close.offset_right = -12.0
	btn_close.offset_top = 10.0
	btn_close.offset_bottom = 10.0 + c_sz.y
	btn_close.pressed.connect(func():
		if not is_crafting:
			panel.visible = false
	)
	var loc_ld := get_node_or_null("/root/Loc")
	if loc_ld and loc_ld.has_signal("language_changed") and not loc_ld.language_changed.is_connected(_on_craft_lang_changed):
		loc_ld.language_changed.connect(_on_craft_lang_changed)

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
	var box := panel.get_node_or_null("RecipeBox") as VBoxContainer
	if not box:
		box = VBoxContainer.new()
		box.name = "RecipeBox"
		panel.add_child(box)
	box.position = Vector2(22, 52)
	box.add_theme_constant_override("separation", 6)
	
	var title := box.get_node_or_null("Title") as Label
	if not title:
		title = Label.new()
		title.name = "Title"
		box.add_child(title)
	title.text = "Chọn Đan Phương (1 Chủ Dược cùng phẩm + tối đa 2 Phụ Dược tăng tỷ lệ):"
	title.add_theme_font_size_override("font_size", 11)
	title.modulate = Color(1.0, 0.88, 0.42)
	
	var grid := box.get_node_or_null("Grid") as GridContainer
	if not grid:
		grid = GridContainer.new()
		grid.name = "Grid"
		box.add_child(grid)
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	
	var btn_rand = Button.new()
	btn_rand.text = "Ngẫu Nhiên (8 Loại)"
	btn_rand.custom_minimum_size = Vector2(114, 32)
	btn_rand.add_theme_font_size_override("font_size", 10)
	_apply_gold_button_style(btn_rand, false)
	btn_rand.pressed.connect(func(): _select_recipe(-1))
	grid.add_child(btn_rand)
	recipe_buttons.append(btn_rand)
	
	for i in range(Global.PILL_SUBTYPES_DB.size()):
		var sub: Dictionary = Global.PILL_SUBTYPES_DB[i]
		var btn = Button.new()
		btn.text = sub["sub_name"]
		btn.tooltip_text = sub["label"]
		btn.custom_minimum_size = Vector2(114, 32)
		btn.add_theme_font_size_override("font_size", 10)
		_apply_gold_button_style(btn, false)
		var idx := i
		btn.pressed.connect(func(): _select_recipe(idx))
		grid.add_child(btn)
		recipe_buttons.append(btn)
	
	var tier_hb := HBoxContainer.new()
	tier_hb.name = "TierSelectorBox"
	tier_hb.position = Vector2(22, 180)
	tier_hb.size = Vector2(362, 30)
	tier_hb.add_theme_constant_override("separation", 6)
	panel.add_child(tier_hb)

	var tier_lbl := Label.new()
	tier_lbl.text = "Chủ Dược:"
	tier_lbl.add_theme_font_size_override("font_size", 11)
	tier_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	tier_hb.add_child(tier_lbl)

	tier_option = OptionButton.new()
	tier_option.name = "TierOption"
	tier_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_option.custom_minimum_size = Vector2(180, 28)
	tier_option.focus_mode = Control.FOCUS_NONE
	tier_option.add_theme_font_size_override("font_size", 11)
	for q_name in Global.QUALITY_TIERS:
		tier_option.add_item(q_name)
	tier_option.selected = selected_tier_idx
	tier_option.item_selected.connect(func(idx: int):
		if is_crafting:
			tier_option.selected = selected_tier_idx
			return
		selected_tier_idx = clampi(idx, 0, Global.QUALITY_TIERS.size() - 1)
		GameSFX.play("equip", -7.0)
		refresh_recipe_ui()
	)
	tier_hb.add_child(tier_option)

	btn_auto_aux = Button.new()
	btn_auto_aux.name = "BtnAutoAux"
	btn_auto_aux.text = "⚡ +2 Phụ"
	btn_auto_aux.tooltip_text = "Tự chọn 2 Phụ Dược cùng phẩm để cộng thêm tỷ lệ thành đan (tối đa 100%)"
	btn_auto_aux.custom_minimum_size = Vector2(76, 28)
	btn_auto_aux.focus_mode = Control.FOCUS_NONE
	btn_auto_aux.add_theme_font_size_override("font_size", 10)
	_apply_gold_button_style(btn_auto_aux, false)
	btn_auto_aux.pressed.connect(_on_auto_fill_aux_pressed)
	tier_hb.add_child(btn_auto_aux)

	# Hàng chọn 2 Phụ Dược tùy chọn (bổ sung tỷ lệ thành đan: +5% cùng phẩm / +8% cao hơn / +3% thấp 1 bậc, tối đa 100%)
	var aux_hb := HBoxContainer.new()
	aux_hb.name = "AuxHerbSelectorBox"
	aux_hb.position = Vector2(22, 214)
	aux_hb.size = Vector2(362, 28)
	aux_hb.add_theme_constant_override("separation", 6)
	panel.add_child(aux_hb)

	aux_option_1 = OptionButton.new()
	aux_option_1.name = "AuxHerb1"
	aux_option_1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aux_option_1.custom_minimum_size = Vector2(174, 26)
	aux_option_1.focus_mode = Control.FOCUS_NONE
	aux_option_1.add_theme_font_size_override("font_size", 10)
	aux_option_1.item_selected.connect(func(idx: int):
		if is_crafting:
			return
		aux_tier_1 = aux_option_1.get_item_id(idx)
		GameSFX.play("equip", -8.0)
		refresh_recipe_ui()
	)
	aux_hb.add_child(aux_option_1)

	aux_option_2 = OptionButton.new()
	aux_option_2.name = "AuxHerb2"
	aux_option_2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aux_option_2.custom_minimum_size = Vector2(174, 26)
	aux_option_2.focus_mode = Control.FOCUS_NONE
	aux_option_2.add_theme_font_size_override("font_size", 10)
	aux_option_2.item_selected.connect(func(idx: int):
		if is_crafting:
			return
		aux_tier_2 = aux_option_2.get_item_id(idx)
		GameSFX.play("equip", -8.0)
		refresh_recipe_ui()
	)
	aux_hb.add_child(aux_option_2)

	stat_preview_panel = PanelContainer.new()
	stat_preview_panel.name = "StatPreviewPanel"
	stat_preview_panel.position = Vector2(22, 246)
	stat_preview_panel.size = Vector2(362, 148)
	stat_preview_panel.add_theme_stylebox_override("panel", UITheme.make_parchment_panel_style(14, 10))
	panel.add_child(stat_preview_panel)

	var preview_scroll := ScrollContainer.new()
	preview_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stat_preview_panel.add_child(preview_scroll)

	stat_preview_label = Label.new()
	stat_preview_label.name = "StatPreviewLabel"
	stat_preview_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stat_preview_label.add_theme_font_size_override("font_size", 11)
	stat_preview_label.add_theme_color_override("font_color", UITheme.INK_ON_PARCHMENT)
	preview_scroll.add_child(stat_preview_label)

	if btn_luyen_dan:
		btn_luyen_dan.position = Vector2(22, 400)
		btn_luyen_dan.custom_minimum_size = Vector2(362, 52)
		btn_luyen_dan.size = Vector2(362, 52)
		btn_luyen_dan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn_luyen_dan.add_theme_font_size_override("font_size", 12)
		UITheme.apply_cloud_cta_button(btn_luyen_dan)
		
	status_label = panel.get_node_or_null("StatusLabel") as Label
	if not status_label:
		status_label = Label.new()
		status_label.name = "StatusLabel"
		panel.add_child(status_label)
	status_label.position = Vector2(22, 458)
	status_label.custom_minimum_size = Vector2(362, 66)
	status_label.size = Vector2(362, 66)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.text = "Chọn đan phương & cấp bậc muốn luyện..."
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.modulate = Color(0.55, 0.95, 0.75)

func setup_animation_frame() -> void:
	var anim_frame := panel.get_node_or_null("AnimFrame") as Panel
	if not anim_frame:
		anim_frame = Panel.new()
		anim_frame.name = "AnimFrame"
		panel.add_child(anim_frame)
	anim_frame.position = Vector2(400, 52)
	anim_frame.size = Vector2(298, 466)
	anim_frame.clip_contents = true
	anim_frame.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_ANTIQUE, Color(0.06, 0.10, 0.14, 0.94), 2, 8, 4))

	# Nền Đỉnh Đồng Luyện Đan Cổ Phong (UITheme v4 — Ảnh 4)
	var alch_bg := UITheme.load_ui_tex(UITheme.TEX_BG_ALCHEMY_HALL)
	if alch_bg != null and not anim_frame.get_node_or_null("AlchemyHallBg"):
		var bg_tr := TextureRect.new()
		bg_tr.name = "AlchemyHallBg"
		bg_tr.texture = alch_bg
		bg_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_tr.offset_left = 3.0
		bg_tr.offset_top = 3.0
		bg_tr.offset_right = -3.0
		bg_tr.offset_bottom = -3.0
		bg_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		anim_frame.add_child(bg_tr)
		anim_frame.move_child(bg_tr, 0)
	
	if anim_sprite:
		if anim_sprite.get_parent() != anim_frame:
			anim_sprite.get_parent().remove_child(anim_sprite)
			anim_frame.add_child(anim_sprite)
		anim_sprite.centered = true
		anim_sprite.position = anim_frame.size * 0.5
		anim_sprite.scale = Vector2(0.65, 0.65)
		anim_sprite.visible = true
		anim_sprite.stop()
		anim_sprite.frame = 0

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

func _has_space_for_pill(ui: Node, slots_to_consume: Array[int]) -> bool:
	if not ui:
		return false
	for i in range(ui.inventory_slots.size()):
		var item = ui.inventory_slots[i]
		if item == null:
			return true
		if i in slots_to_consume and max(1, int(item.get("count", 1))) <= 1:
			return true
		if item.get("type", "") == "Đan Dược" and max(1, int(item.get("count", 1))) < Global.MAX_STACK:
			if selected_recipe_idx != -1:
				var target_sub: String = Global.PILL_SUBTYPES_DB[selected_recipe_idx]["sub_name"]
				if str(item.get("name", "")).ends_with(target_sub):
					return true
	return false

static func get_aux_herb_bonus(main_tier_idx: int, aux_tier_idx: int) -> float:
	if aux_tier_idx < 0:
		return 0.0
	if aux_tier_idx > main_tier_idx:
		return 0.08
	if aux_tier_idx == main_tier_idx:
		return 0.05
	if aux_tier_idx == main_tier_idx - 1:
		return 0.03
	return 0.01

static func calc_pill_success_rate(main_tier_idx: int, aux1: int, aux2: int) -> Dictionary:
	var t_idx: int = clampi(main_tier_idx, 0, Global.QUALITY_TIERS.size() - 1)
	var qual: String = Global.QUALITY_TIERS[t_idx]
	var base_r: float = Global.get_craft_success_rate(qual, "dan")
	var b1: float = get_aux_herb_bonus(t_idx, aux1)
	var b2: float = get_aux_herb_bonus(t_idx, aux2)
	var has_any_aux: bool = (aux1 >= 0) or (aux2 >= 0)
	var max_cap: float = 1.00 if has_any_aux else 0.98
	var total_r: float = clampf(base_r + b1 + b2, 0.10, max_cap)
	return {
		"base": base_r,
		"aux1_bonus": b1,
		"aux2_bonus": b2,
		"total": total_r,
		"triple_same_tier": (aux1 == t_idx and aux2 == t_idx)
	}

func _count_herbs_by_tier(ui: Node) -> Array[int]:
	var counts: Array[int] = []
	counts.resize(Global.QUALITY_TIERS.size())
	counts.fill(0)
	if not ui:
		return counts
	for item in ui.inventory_slots:
		if item is Dictionary and str(item.get("type", "")) == "Thảo Dược":
			var norm_q: String = Global.normalize_quality(str(item.get("quality", "Hạ phẩm")))
			var qi: int = Global.QUALITY_TIERS.find(norm_q)
			if qi >= 0 and qi < counts.size():
				counts[qi] += maxi(1, int(item.get("count", 1)))
	return counts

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

func _on_auto_fill_aux_pressed() -> void:
	if is_crafting:
		return
	var scene := get_tree().current_scene
	var ui = scene.get_node_or_null("CharacterUI") if scene else null
	var counts := _count_herbs_by_tier(ui)
	# Trừ 1 Chủ Dược cùng phẩm trước, phần dư gán vào Phụ Dược 1 & 2 (ưu tiên cùng phẩm -> bậc gần nhất)
	var rem := counts.duplicate()
	if selected_tier_idx >= 0 and selected_tier_idx < rem.size() and rem[selected_tier_idx] > 0:
		rem[selected_tier_idx] -= 1
	var picks: Array[int] = [-1, -1]
	var order: Array[int] = [selected_tier_idx]
	for delta in range(1, Global.QUALITY_TIERS.size()):
		if selected_tier_idx - delta >= 0:
			order.append(selected_tier_idx - delta)
		if selected_tier_idx + delta < Global.QUALITY_TIERS.size():
			order.append(selected_tier_idx + delta)
	for slot_i in range(2):
		for cand_t in order:
			if rem[cand_t] > 0:
				picks[slot_i] = cand_t
				rem[cand_t] -= 1
				break
	aux_tier_1 = picks[0]
	aux_tier_2 = picks[1]
	GameSFX.play("equip", -7.0)
	refresh_recipe_ui()

func _refresh_aux_dropdowns(ui: Node) -> void:
	var counts := _count_herbs_by_tier(ui)
	var rem := counts.duplicate()
	if selected_tier_idx >= 0 and selected_tier_idx < rem.size() and rem[selected_tier_idx] > 0:
		rem[selected_tier_idx] -= 1
	# Tự bỏ chọn phụ dược nếu túi không còn đủ số lượng sau khi trừ Chủ Dược
	if aux_tier_1 >= 0:
		if aux_tier_1 < rem.size() and rem[aux_tier_1] > 0:
			rem[aux_tier_1] -= 1
		else:
			aux_tier_1 = -1
	if aux_tier_2 >= 0:
		if aux_tier_2 < rem.size() and rem[aux_tier_2] > 0:
			rem[aux_tier_2] -= 1
		else:
			aux_tier_2 = -1

	# Tính số dư khả dụng riêng cho từng dropdown để người chơi thấy chính xác
	var fill_opt := func(opt: OptionButton, cur_val: int, other_val: int, label_prefix: String) -> void:
		if not is_instance_valid(opt):
			return
		opt.clear()
		opt.remove_meta("_loc_orig_items")
		opt.add_item(_lt("LD_AUX_NONE", [label_prefix]), -1)
		var avail := counts.duplicate()
		if selected_tier_idx >= 0 and selected_tier_idx < avail.size() and avail[selected_tier_idx] > 0:
			avail[selected_tier_idx] -= 1
		if other_val >= 0 and other_val < avail.size() and avail[other_val] > 0:
			avail[other_val] -= 1
		var sel_idx: int = 0
		for ti in range(Global.QUALITY_TIERS.size()):
			if avail[ti] > 0 or ti == cur_val:
				var b_pct: int = int(round(get_aux_herb_bonus(selected_tier_idx, ti) * 100.0))
				opt.add_item(_lt("LD_AUX_ITEM", [label_prefix, Global.QUALITY_TIERS[ti], b_pct, avail[ti]]), ti)
				if ti == cur_val:
					sel_idx = opt.item_count - 1
		opt.selected = sel_idx

	fill_opt.call(aux_option_1, aux_tier_1, aux_tier_2, _lt("LD_AUX_1"))
	fill_opt.call(aux_option_2, aux_tier_2, aux_tier_1, _lt("LD_AUX_2"))

func _scan_materials_for_tier(ui: Node, target_tier: int) -> Dictionary:
	var t_idx: int = clampi(target_tier, 0, Global.QUALITY_TIERS.size() - 1)
	var target_qual: String = Global.QUALITY_TIERS[t_idx]
	var needs_boss: bool = (t_idx >= Global.IMMORTAL_TIER_INDEX)
	var res := {
		"tier_idx": t_idx,
		"quality": target_qual,
		"needs_boss": needs_boss,
		"herb_idx": -1,
		"herb_count": 0,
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
		if item_type == "Thảo Dược" and norm_q == target_qual:
			res["herb_count"] += qty
			if res["herb_idx"] == -1:
				res["herb_idx"] = i
		elif needs_boss and item_type == "Nguyên Liệu Boss" and norm_q == target_qual:
			res["boss_count"] += qty
			if res["boss_idx"] == -1:
				res["boss_idx"] = i

	if res["herb_idx"] == -1:
		res["missing_reasons"].append(_lt("LD_MISS_MAIN", [target_qual]))
	if needs_boss and res["boss_idx"] == -1:
		res["missing_reasons"].append(_lt("LD_MISS_CORE", [target_qual]))
	res["can_craft"] = (res["missing_reasons"] as Array).is_empty()
	return res

func _build_pill_stat_preview_text(target_qual: String, scan: Dictionary) -> String:
	var t_idx: int = int(scan.get("tier_idx", selected_tier_idx))
	var rate_info := calc_pill_success_rate(t_idx, aux_tier_1, aux_tier_2)
	var base_pct: int = int(round(float(rate_info["base"]) * 100.0))
	var b1_pct: int = int(round(float(rate_info["aux1_bonus"]) * 100.0))
	var b2_pct: int = int(round(float(rate_info["aux2_bonus"]) * 100.0))
	var total_pct: int = int(round(float(rate_info["total"]) * 100.0))
	var lines: Array[String] = []
	if b1_pct > 0 or b2_pct > 0:
		lines.append(_lt("LD_RATE_LINE", [target_qual, base_pct, b1_pct, b2_pct, total_pct]))
	else:
		lines.append(_lt("LD_PREVIEW_HDR", [target_qual, total_pct]))
	if selected_recipe_idx >= 0 and selected_recipe_idx < Global.PILL_SUBTYPES_DB.size():
		var sub: Dictionary = Global.PILL_SUBTYPES_DB[selected_recipe_idx]
		var sample: Dictionary = VatPham.create_pill(target_qual, sub)
		lines.append("• %s: %s — %s" % [_ltx("Đan Dược"), _ltx(str(sample.get("name", ""))), _ltx(str(sample.get("stat_label", "")))])
		if Global.selected_class == "Luyện Đan":
			lines.append(_lt("LD_PASSIVE_NOTE"))
	else:
		lines.append(_lt("LD_RAND_DESC", [target_qual]))
		for sub in Global.PILL_SUBTYPES_DB:
			var sample: Dictionary = VatPham.create_pill(target_qual, sub)
			lines.append("  - %s: %s" % [_ltx(str(sub["sub_name"])), _ltx(str(sample.get("stat_label", "")))])
	lines.append("──────────────────────────")
	if bool(scan["needs_boss"]):
		lines.append(_lt("LD_REQ_BOSS", [target_qual, int(scan["herb_count"]), target_qual, int(scan["boss_count"])]))
	else:
		lines.append(_lt("LD_REQ_STD", [target_qual, int(scan["herb_count"]), (1 if aux_tier_1 >= 0 else 0) + (1 if aux_tier_2 >= 0 else 0)]))
	var missing: Array = scan["missing_reasons"]
	if missing.is_empty():
		lines.append(_lt("LD_READY_OK", [target_qual]))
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
			var tag: String = _lt("CRAFT_OPT_HAVE", [int(s.get("herb_count", 0))]) if ok else _lt("CRAFT_OPT_MISSING")
			tier_option.set_item_text(ti, _ltx(q_name) + tag)
	return ready_tiers

func _select_recipe(idx: int) -> void:
	if is_crafting:
		return
	GameSFX.play("equip", -7.0)
	selected_recipe_idx = idx
	refresh_recipe_ui()

func refresh_recipe_ui() -> void:
	if not is_node_ready() or not btn_luyen_dan:
		return

	for i in range(recipe_buttons.size()):
		var mapped_idx := i - 1
		recipe_buttons[i].modulate = Color(1.0, 0.85, 0.25) if mapped_idx == selected_recipe_idx else Color.WHITE

	if is_instance_valid(tier_option) and tier_option.selected != selected_tier_idx:
		tier_option.selected = selected_tier_idx

	var scene := get_tree().current_scene
	var ui = scene.get_node_or_null("CharacterUI") if scene else null
	var ready_tiers: Array[String] = _refresh_tier_option_labels(ui)
	_refresh_aux_dropdowns(ui)
	var scan := _scan_materials_for_tier(ui, selected_tier_idx)
	scan["ready_tiers"] = ready_tiers
	var target_qual: String = str(scan["quality"])
	var target_name: String = "Đan Dược" if selected_recipe_idx == -1 else Global.PILL_SUBTYPES_DB[selected_recipe_idx]["sub_name"]
	var rate_info := calc_pill_success_rate(selected_tier_idx, aux_tier_1, aux_tier_2)
	var success_pct: int = int(round(float(rate_info["total"]) * 100.0))
	var aux_cnt: int = (1 if aux_tier_1 >= 0 else 0) + (1 if aux_tier_2 >= 0 else 0)

	if is_instance_valid(stat_preview_label):
		stat_preview_label.text = _build_pill_stat_preview_text(target_qual, scan)
		stat_preview_label.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0) if bool(scan["can_craft"]) else Color(1.0, 0.78, 0.65))
	if is_instance_valid(stat_preview_panel):
		stat_preview_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(Global.get_quality_color(target_qual) if bool(scan["can_craft"]) else Color(0.95, 0.35, 0.32), 1))

	if bool(scan["can_craft"]):
		btn_luyen_dan.text = _lt("LD_BTN_CRAFT", [
			target_name, target_qual, success_pct, aux_cnt,
			(" + 1 " + _ltx("Yêu Đan") if bool(scan["needs_boss"]) else "")
		])
		UITheme.apply_gold_button(btn_luyen_dan, true, Global.get_quality_color(target_qual))
	else:
		btn_luyen_dan.text = _lt("CRAFT_BTN_MISSING_TIER", [target_qual])
		UITheme.apply_gold_button(btn_luyen_dan, false, Color(0.95, 0.40, 0.35))

func _input(event: InputEvent) -> void:
	if Global.is_hotkey_blocked():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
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

func _on_luyen_dan_pressed() -> void:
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
			status_label.text = _lt("LD_ERR_CANT", [str(pre_scan["quality"]), miss_str])
			status_label.modulate = Color(1.0, 0.35, 0.35)
		refresh_recipe_ui()
		return

	var pre_slots: Array[int] = [int(pre_scan["herb_idx"])]
	if bool(pre_scan["needs_boss"]):
		pre_slots.append(int(pre_scan["boss_idx"]))

	if not _has_space_for_pill(ui, pre_slots):
		GameSFX.play("slam", -6.0)
		if status_label:
			status_label.text = _lt("LD_BAG_FULL")
			status_label.modulate = Color(1.0, 0.35, 0.35)
		return
		
	is_crafting = true
	btn_luyen_dan.disabled = true
	if is_instance_valid(tier_option): tier_option.disabled = true
	if is_instance_valid(aux_option_1): aux_option_1.disabled = true
	if is_instance_valid(aux_option_2): aux_option_2.disabled = true
	if is_instance_valid(btn_auto_aux): btn_auto_aux.disabled = true
	for b in recipe_buttons:
		if b: b.disabled = true
	GameSFX.play("fire", -4.0)
	if status_label:
		status_label.text = _lt("LD_BREWING", [str(pre_scan["quality"])])
		status_label.modulate = Color(1.0, 0.72, 0.25)
	
	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("luyendan"):
		anim_sprite.frame = 0
		anim_sprite.play("luyendan")
		await anim_sprite.animation_finished
		anim_sprite.stop()
		anim_sprite.frame = 0
	else:
		await get_tree().create_timer(1.0).timeout

	if not is_instance_valid(self) or not is_instance_valid(ui):
		is_crafting = false
		return

	var scan := _scan_materials_for_tier(ui, selected_tier_idx)
	var post_slots: Array[int] = []
	if bool(scan["can_craft"]):
		post_slots.append(int(scan["herb_idx"]))
		if bool(scan["needs_boss"]):
			post_slots.append(int(scan["boss_idx"]))

	if not bool(scan["can_craft"]) or not _has_space_for_pill(ui, post_slots):
		if status_label:
			if not bool(scan["can_craft"]):
				status_label.text = _lt("CRAFT_ERR_MISSING_RES", [str(scan["quality"]), ", ".join(scan["missing_reasons"])])
			else:
				status_label.text = _lt("LD_BAG_FULL_SHORT")
			status_label.modulate = Color(1.0, 0.35, 0.35)
		is_crafting = false
		btn_luyen_dan.disabled = false
		if is_instance_valid(tier_option): tier_option.disabled = false
		if is_instance_valid(aux_option_1): aux_option_1.disabled = false
		if is_instance_valid(aux_option_2): aux_option_2.disabled = false
		if is_instance_valid(btn_auto_aux): btn_auto_aux.disabled = false
		for b in recipe_buttons:
			if b: b.disabled = false
		refresh_recipe_ui()
		return

	var tier_idx: int = int(scan["tier_idx"])
	var use_immortal: bool = bool(scan["needs_boss"])
	# Xác nhận số Thảo Dược phụ thực tế còn đủ trước khi tiêu (tránh thay đổi túi giữa chừng)
	var used_aux1: int = -1
	var used_aux2: int = -1
	var rem_herbs := _count_herbs_by_tier(ui)
	if tier_idx >= 0 and tier_idx < rem_herbs.size() and rem_herbs[tier_idx] > 0:
		rem_herbs[tier_idx] -= 1
	if aux_tier_1 >= 0 and aux_tier_1 < rem_herbs.size() and rem_herbs[aux_tier_1] > 0:
		used_aux1 = aux_tier_1
		rem_herbs[aux_tier_1] -= 1
	if aux_tier_2 >= 0 and aux_tier_2 < rem_herbs.size() and rem_herbs[aux_tier_2] > 0:
		used_aux2 = aux_tier_2
		rem_herbs[aux_tier_2] -= 1

	var used_bound: bool = _consume_material_qty(ui, "Thảo Dược", str(scan["quality"]), 1)
	if used_aux1 >= 0:
		if _consume_material_qty(ui, "Thảo Dược", Global.QUALITY_TIERS[used_aux1], 1):
			used_bound = true
	if used_aux2 >= 0:
		if _consume_material_qty(ui, "Thảo Dược", Global.QUALITY_TIERS[used_aux2], 1):
			used_bound = true
	if use_immortal:
		if _consume_material_qty(ui, "Nguyên Liệu Boss", str(scan["quality"]), 1):
			used_bound = true
	
	var upgraded := false
	if Global.selected_class == "Luyện Đan" and randf() < 0.20:
		var max_allowed_idx: int = (Global.QUALITY_TIERS.size() - 1) if use_immortal else (Global.IMMORTAL_TIER_INDEX - 1)
		if tier_idx < max_allowed_idx:
			tier_idx += 1
			upgraded = true
			
	var quality: String = Global.QUALITY_TIERS[tier_idx]
	var rate_res := calc_pill_success_rate(tier_idx, used_aux1, used_aux2)
	var success_rate: float = float(rate_res["total"])
	var is_success: bool = (success_rate >= 1.0) or (randf() < success_rate)

	if not is_success:
		# Thất bại: Đan nổ / Hóa thành đan cặn
		GameSFX.play("slam", -5.0)
		var ash_item: Dictionary = {
			"name": "Đan Cặn",
			"type": "Phế Liệu",
			"quality": "Hạ phẩm",
			"count": 1,
			"description": "Dược cặn sinh ra do luyện đan thất bại (Đan Bạo)."
		}
		ui.add_item(ash_item)
		ui.refresh_inventory_ui()
		if status_label:
			status_label.text = _lt("LD_FAIL_MSG")
			status_label.modulate = Color(1.0, 0.4, 0.4)
	else:
		# Thành công
		var sub_override: Dictionary = {} if selected_recipe_idx == -1 else Global.PILL_SUBTYPES_DB[selected_recipe_idx]
		var new_pill: Dictionary = Global.create_crafted_pill(quality, sub_override)
		if used_bound:
			new_pill["is_bound"] = true
		
		GameSFX.play("craft", -3.0)
		ui.add_item(new_pill)
		ui.refresh_inventory_ui()
		var qm = get_node_or_null("/root/QuestManager")
		if qm and qm.has_method("record_craft"):
			qm.record_craft()
		var osm = get_node_or_null("/root/OnlineSystemsManager")
		if osm:
			osm.pills_crafted_count = int(osm.pills_crafted_count) + 1
			if osm.has_method("save_data"):
				osm.call("save_data")
			if osm.has_method("check_all_achievements"):
				osm.call("check_all_achievements")
		if status_label:
			var prefix := _lt("LD_JUMP_PREFIX") if upgraded else _lt("CRAFT_SUCCESS_PREFIX")
			var bound_tag := (" (" + _ltx("Khóa") + ")") if used_bound else ""
			status_label.text = prefix + _ltx(str(new_pill["name"])) + bound_tag
			status_label.modulate = Color(0.45, 1.0, 0.55)
	
	is_crafting = false
	btn_luyen_dan.disabled = false
	if is_instance_valid(tier_option): tier_option.disabled = false
	if is_instance_valid(aux_option_1): aux_option_1.disabled = false
	if is_instance_valid(aux_option_2): aux_option_2.disabled = false
	if is_instance_valid(btn_auto_aux): btn_auto_aux.disabled = false
	for b in recipe_buttons:
		if b: b.disabled = false
	var players_save := get_tree().get_nodes_in_group("player")
	if not players_save.is_empty() and players_save[0].has_method("save_data_to_global"):
		players_save[0].call("save_data_to_global", true)
	refresh_recipe_ui()

func _exit_tree() -> void:
	is_crafting = false