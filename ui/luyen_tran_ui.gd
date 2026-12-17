extends CanvasLayer

@onready var panel: Panel = $Panel
@onready var btn_luyen_tran: Button = $Panel/BtnLuyenTran
@onready var anim_sprite: AnimatedSprite2D = (
	$Panel/CraftAnim if has_node("Panel/CraftAnim")
	else ($Panel/AnimatedSprite2D if has_node("Panel/AnimatedSprite2D") else null)
)

var is_crafting: bool = false
var selected_recipe_idx: int = -1
var selected_tier_idx: int = 0
var recipe_buttons: Array[Button] = []
var tier_option: OptionButton = null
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
	btn_luyen_tran.pressed.connect(_on_luyen_tran_pressed)
	refresh_recipe_ui()

func _apply_gold_button_style(btn: Button, is_primary: bool = false) -> void:
	UITheme.apply_gold_button(btn, is_primary)

func apply_ancient_ui_styling() -> void:
	if not panel: return
	UITheme.apply_ancient_window(panel, Vector2(720, 540))
	UITheme.ensure_modal_backdrop(self, panel)

	var title_lbl = panel.get_node_or_null("TitleLabel") as Label
	if title_lbl:
		title_lbl.text = "✦ ĐÀI LUYỆN TRẬN PHÁP ✦"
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
	title.text = "Chọn Trận Đồ (Cần Linh Thạch + Khoáng + Yêu Đan cùng bậc):"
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
	
	var tran_ban_subtypes: Array = Global.EQUIP_SUBTYPES_DB["Trận Bàn"]
	for i in range(tran_ban_subtypes.size()):
		var sub: Dictionary = tran_ban_subtypes[i]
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
	tier_hb.position = Vector2(22, 186)
	tier_hb.size = Vector2(362, 32)
	tier_hb.add_theme_constant_override("separation", 8)
	panel.add_child(tier_hb)

	var tier_lbl := Label.new()
	tier_lbl.text = "Chọn bậc luyện:"
	tier_lbl.add_theme_font_size_override("font_size", 11)
	tier_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	tier_hb.add_child(tier_lbl)

	tier_option = OptionButton.new()
	tier_option.name = "TierOption"
	tier_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_option.custom_minimum_size = Vector2(220, 30)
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

	stat_preview_panel = PanelContainer.new()
	stat_preview_panel.name = "StatPreviewPanel"
	stat_preview_panel.position = Vector2(22, 224)
	stat_preview_panel.size = Vector2(362, 168)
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

	if btn_luyen_tran:
		btn_luyen_tran.position = Vector2(22, 400)
		btn_luyen_tran.custom_minimum_size = Vector2(362, 52)
		btn_luyen_tran.size = Vector2(362, 52)
		btn_luyen_tran.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn_luyen_tran.add_theme_font_size_override("font_size", 12)
		UITheme.apply_cloud_cta_button(btn_luyen_tran)

	status_label = panel.get_node_or_null("StatusLabel") as Label
	if not status_label:
		status_label = Label.new()
		status_label.name = "StatusLabel"
		panel.add_child(status_label)
	status_label.position = Vector2(22, 458)
	status_label.custom_minimum_size = Vector2(362, 66)
	status_label.size = Vector2(362, 66)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.text = "Chọn trận đồ & cấp bậc muốn khắc họa..."
	status_label.modulate = Color(0.45, 0.9, 1.0)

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

	var tr_bg := UITheme.load_ui_tex(UITheme.TEX_BG_FORGE_HALL)
	if tr_bg != null and not anim_frame.get_node_or_null("ForgeHallBg"):
		var bg_tr := TextureRect.new()
		bg_tr.name = "ForgeHallBg"
		bg_tr.texture = tr_bg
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
		# Tự cắt lại 8 khung (4 cột x 2 hàng) theo đúng kích thước texture thực tế đã nạp (chống lệch size_limit Mobile!)
		var sheet_tex := load("res://Assets/tranphap.png") as Texture2D
		if sheet_tex:
			var tex_sz: Vector2 = sheet_tex.get_size()
			var cols: int = 4
			var rows: int = 2
			var fw: float = tex_sz.x / float(cols)
			var fh: float = tex_sz.y / float(rows)
			if fw > 8.0 and fh > 8.0:
				var sf := SpriteFrames.new()
				sf.add_animation("CraftAnim")
				sf.set_animation_loop("CraftAnim", false)
				sf.set_animation_speed("CraftAnim", 6.0)
				for r in range(rows):
					for c in range(cols):
						var at := AtlasTexture.new()
						at.atlas = sheet_tex
						at.region = Rect2(float(c) * fw, float(r) * fh, fw, fh)
						sf.add_frame("CraftAnim", at)
				anim_sprite.sprite_frames = sf
				anim_sprite.animation = &"CraftAnim"
				var fit_sc: float = minf(256.0 / fw, 320.0 / fh)
				anim_sprite.scale = Vector2(fit_sc, fit_sc)
		anim_sprite.centered = true
		anim_sprite.position = anim_frame.size * 0.5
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
		stat_preview_label.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0) if bool(scan["can_craft"]) else Color(1.0, 0.78, 0.65))
	if is_instance_valid(stat_preview_panel):
		stat_preview_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(Global.get_quality_color(target_qual) if bool(scan["can_craft"]) else Color(0.95, 0.35, 0.32), 1))

	if bool(scan["can_craft"]):
		btn_luyen_tran.text = _lt("LT_BTN_CRAFT", [
			target_name, target_qual, success_pct,
			int(scan["stone_count"]), int(scan["req_stone_qty"]),
			int(scan["ore_count"]), int(scan["ore_req"]),
			int(scan["boss_count"]), int(scan["boss_req"])
		])
		UITheme.apply_gold_button(btn_luyen_tran, true, Global.get_quality_color(target_qual))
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
	
	var anim_name := ""
	if anim_sprite and anim_sprite.sprite_frames:
		if anim_sprite.sprite_frames.has_animation("luyentran"):
			anim_name = "luyentran"
		elif anim_sprite.sprite_frames.has_animation("CraftAnim"):
			anim_name = "CraftAnim"

	if anim_sprite and not anim_name.is_empty():
		anim_sprite.frame = 0
		anim_sprite.play(anim_name)
		await anim_sprite.animation_finished
		anim_sprite.stop()
		anim_sprite.frame = 0
	else:
		await get_tree().create_timer(1.0).timeout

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
