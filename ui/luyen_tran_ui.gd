extends CanvasLayer

@onready var panel: Panel = $Panel
@onready var btn_luyen_tran: Button = $Panel/BtnLuyenTran
@onready var anim_sprite: AnimatedSprite2D = (
	$Panel/CraftAnim if has_node("Panel/CraftAnim")
	else ($Panel/AnimatedSprite2D if has_node("Panel/AnimatedSprite2D") else null)
)

var is_crafting: bool = false
var selected_recipe_idx: int = -1
var recipe_buttons: Array[Button] = []
var status_label: Label = null

func _ready() -> void:
	layer = 54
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
	panel.custom_minimum_size = Vector2(700, 460)
	panel.size = Vector2(700, 460)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -350
	panel.offset_top = -230
	panel.offset_right = 350
	panel.offset_bottom = 230
	
	var main_style := StyleBoxFlat.new()
	main_style.bg_color = Color(0.11, 0.16, 0.26, 0.96)
	main_style.border_color = Color(0.95, 0.78, 0.35, 1.0)
	main_style.set_border_width_all(3)
	main_style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", main_style)
	
	var title_lbl = panel.get_node_or_null("TitleLabel") as Label
	if title_lbl:
		title_lbl.text = "✦ ĐÀI LUYỆN TRẬN PHÁP ✦"
		title_lbl.position = Vector2(22, 16)
		title_lbl.add_theme_font_size_override("font_size", 16)
		title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
		
	var btn_close := panel.get_node_or_null("BtnClose") as Button
	if not btn_close:
		btn_close = Button.new()
		btn_close.name = "BtnClose"
		panel.add_child(btn_close)
	btn_close.text = "✕"
	btn_close.position = Vector2(654, 12)
	btn_close.custom_minimum_size = Vector2(32, 28)
	_apply_gold_button_style(btn_close, false)
	btn_close.pressed.connect(func(): panel.visible = false)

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
	title.text = "Chọn Trận Đồ (Tiên Phẩm+ cần Tiên Thạch + NL Boss):"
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

	if btn_luyen_tran:
		btn_luyen_tran.position = Vector2(22, 258)
		btn_luyen_tran.custom_minimum_size = Vector2(354, 52)
		btn_luyen_tran.size = Vector2(354, 52)
		btn_luyen_tran.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn_luyen_tran.add_theme_font_size_override("font_size", 12)
		_apply_gold_button_style(btn_luyen_tran, true)

	status_label = panel.get_node_or_null("StatusLabel") as Label
	if not status_label:
		status_label = Label.new()
		status_label.name = "StatusLabel"
		panel.add_child(status_label)
	status_label.position = Vector2(22, 322)
	status_label.custom_minimum_size = Vector2(354, 70)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.text = "Sẵn sàng khắc họa trận văn linh lực..."
	status_label.modulate = Color(0.45, 0.9, 1.0)

func setup_animation_frame() -> void:
	var anim_frame := panel.get_node_or_null("AnimFrame") as Panel
	if not anim_frame:
		anim_frame = Panel.new()
		anim_frame.name = "AnimFrame"
		panel.add_child(anim_frame)
	anim_frame.position = Vector2(400, 52)
	anim_frame.size = Vector2(276, 380)
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.08, 0.12, 0.20, 0.92)
	frame_style.border_color = Color(0.92, 0.76, 0.32, 0.90)
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(8)
	anim_frame.add_theme_stylebox_override("panel", frame_style)

	if anim_sprite:
		if anim_sprite.get_parent() != anim_frame:
			anim_sprite.get_parent().remove_child(anim_sprite)
			anim_frame.add_child(anim_sprite)
		anim_sprite.centered = true
		anim_sprite.position = Vector2(138, 190)
		anim_sprite.scale = Vector2(0.38, 0.38)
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

func _scan_materials(ui: Node) -> Dictionary:
	var res := {
		"mortal_idx": -1, "immortal_idx": -1, "boss_idx": -1,
		"mortal_count": 0, "immortal_count": 0, "boss_count": 0,
		"preview_immortal_qual": "", "preview_mortal_qual": ""
	}
	if not ui:
		return res
		
	var best_mortal_tier := -1
	var best_immortal_tier := -1
	var best_boss_tier := -1
	
	for i in range(ui.inventory_slots.size()):
		var item = ui.inventory_slots[i]
		if item == null:
			continue
		var item_type: String = item.get("type", "")
		var qty: int = max(1, int(item.get("count", 1)))
		var norm_q: String = Global.normalize_quality(str(item.get("quality", "Hạ phẩm")))
		
		if item_type == "Linh Thạch":
			var t_idx: int = Global.QUALITY_TIERS.find(norm_q)
			if t_idx >= Global.IMMORTAL_TIER_INDEX:
				res["immortal_count"] += qty
				if t_idx > best_immortal_tier:
					best_immortal_tier = t_idx
					res["immortal_idx"] = i
			else:
				res["mortal_count"] += qty
				if t_idx > best_mortal_tier:
					best_mortal_tier = t_idx
					res["mortal_idx"] = i
		elif item_type == "Nguyên Liệu Boss":
			res["boss_count"] += qty
			var b_idx: int = max(Global.IMMORTAL_TIER_INDEX, Global.QUALITY_TIERS.find(norm_q))
			if b_idx > best_boss_tier:
				best_boss_tier = b_idx
				res["boss_idx"] = i
				
	if best_immortal_tier >= Global.IMMORTAL_TIER_INDEX and best_boss_tier >= Global.IMMORTAL_TIER_INDEX:
		res["preview_immortal_qual"] = Global.QUALITY_TIERS[max(best_immortal_tier, best_boss_tier)]
	if best_mortal_tier >= 0:
		res["preview_mortal_qual"] = Global.QUALITY_TIERS[best_mortal_tier]
	return res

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

	var scene := get_tree().current_scene
	var ui = scene.get_node_or_null("CharacterUI") if scene else null
	var scan := _scan_materials(ui)
	var mortal_cnt: int = scan["mortal_count"]
	var immortal_cnt: int = scan["immortal_count"]
	var boss_cnt: int = scan["boss_count"]
	var preview_qual: String = scan["preview_immortal_qual"]
	
	var tran_ban_subtypes: Array = Global.EQUIP_SUBTYPES_DB["Trận Bàn"]
	var target_name = "Trận Bàn" if selected_recipe_idx == -1 else tran_ban_subtypes[selected_recipe_idx]["sub_name"]
	var target_qual: String = preview_qual if (immortal_cnt > 0 and boss_cnt > 0) else scan["preview_mortal_qual"]
	var success_pct: int = int(round(Global.get_craft_success_rate(target_qual, "tran") * 100.0))

	if immortal_cnt > 0 and boss_cnt > 0:
		btn_luyen_tran.text = "Luyện %s [%s] — TL: %d%%\n(Tiên Thạch: %d + NL Boss: %d)" % [target_name, preview_qual, success_pct, immortal_cnt, boss_cnt]
	elif mortal_cnt > 0:
		btn_luyen_tran.text = "Luyện %s [%s] — TL: %d%%\n(Linh Thạch: %d | Tiên Thạch: %d, NL Boss: %d)" % [target_name, scan["preview_mortal_qual"], success_pct, mortal_cnt, immortal_cnt, boss_cnt]
	elif immortal_cnt > 0 and boss_cnt == 0:
		btn_luyen_tran.text = "Thiếu NL Boss cho %s Tiên Phẩm+\n(Tiên Thạch hiện có: %d)" % [target_name, immortal_cnt]
	else:
		btn_luyen_tran.text = "Luyện %s (Linh Thạch: 0)" % target_name

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Y:
			panel.visible = not panel.visible
			if panel.visible:
				Global.bring_ui_to_front(self)
				GameSFX.play("equip", -7.0)
				refresh_recipe_ui()

func _on_luyen_tran_pressed() -> void:
	if is_crafting:
		return
	
	var scene := get_tree().current_scene
	var ui = scene.get_node_or_null("CharacterUI") if scene else null
	if not ui:
		return
	
	var pre_scan := _scan_materials(ui)
	var can_craft_immortal: bool = pre_scan["immortal_idx"] != -1 and pre_scan["boss_idx"] != -1
	var can_craft_mortal: bool = pre_scan["mortal_idx"] != -1
	
	if not can_craft_immortal and not can_craft_mortal:
		GameSFX.play("slam", -6.0)
		if status_label:
			if pre_scan["immortal_idx"] != -1 and pre_scan["boss_idx"] == -1:
				status_label.text = "Cần thêm Nguyên Liệu Boss để luyện Trận Bàn từ bậc Tiên Phẩm trở lên!"
			else:
				status_label.text = "Không đủ Linh Thạch trong kho để luyện trận!"
			status_label.modulate = Color(1.0, 0.35, 0.35)
		return

	var pre_slots: Array[int] = []
	if can_craft_immortal:
		pre_slots = [int(pre_scan["immortal_idx"]), int(pre_scan["boss_idx"])]
	else:
		pre_slots = [int(pre_scan["mortal_idx"])]

	if not _has_space_after_consume(ui, pre_slots):
		GameSFX.play("slam", -6.0)
		if status_label:
			status_label.text = "Kho đồ đã đầy (49/49 ô), hãy dọn bớt trước khi luyện trận!"
			status_label.modulate = Color(1.0, 0.35, 0.35)
		return
		
	is_crafting = true
	btn_luyen_tran.disabled = true
	for b in recipe_buttons:
		if b: b.disabled = true
	GameSFX.play("rune", -4.0)
	if status_label:
		status_label.text = "Đang khắc họa trận văn linh lực..."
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

	var scan := _scan_materials(ui)
	var use_immortal: bool = scan["immortal_idx"] != -1 and scan["boss_idx"] != -1
	var use_mortal: bool = (not use_immortal) and scan["mortal_idx"] != -1
	var post_slots: Array[int] = []
	if use_immortal:
		post_slots = [int(scan["immortal_idx"]), int(scan["boss_idx"])]
	elif use_mortal:
		post_slots = [int(scan["mortal_idx"])]
	
	if (not use_immortal and not use_mortal) or not _has_space_after_consume(ui, post_slots):
		if status_label:
			status_label.text = "Túi trữ vật đã đầy hoặc thiếu linh thạch, không thể luyện trận!" if (use_immortal or use_mortal) else "Không đủ linh thạch để luyện trận!"
			status_label.modulate = Color(1.0, 0.35, 0.35)
		is_crafting = false
		btn_luyen_tran.disabled = false
		for b in recipe_buttons:
			if b: b.disabled = false
		refresh_recipe_ui()
		return

	var tier_idx: int = 0
	if use_immortal:
		var stone = ui.inventory_slots[scan["immortal_idx"]]
		var boss_item = ui.inventory_slots[scan["boss_idx"]]
		var s_idx: int = max(Global.IMMORTAL_TIER_INDEX, Global.QUALITY_TIERS.find(Global.normalize_quality(stone.get("quality", "Tiên phẩm"))))
		var b_idx: int = max(Global.IMMORTAL_TIER_INDEX, Global.QUALITY_TIERS.find(Global.normalize_quality(boss_item.get("quality", "Tiên phẩm"))))
		tier_idx = max(s_idx, b_idx)
		_consume_one_from_slot(ui, scan["immortal_idx"])
		_consume_one_from_slot(ui, scan["boss_idx"])
	else:
		var stone = ui.inventory_slots[scan["mortal_idx"]]
		tier_idx = clamp(Global.QUALITY_TIERS.find(Global.normalize_quality(stone.get("quality", "Hạ phẩm"))), 0, Global.IMMORTAL_TIER_INDEX - 1)
		_consume_one_from_slot(ui, scan["mortal_idx"])
	
	var upgraded := false
	if Global.selected_class == "Trận Pháp" and randf() < 0.20:
		var max_allowed_idx: int = (Global.QUALITY_TIERS.size() - 1) if use_immortal else (Global.IMMORTAL_TIER_INDEX - 1)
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
			status_label.text = "Luyện trận thất bại! Trận văn phản phệ, trận bàn vỡ nát thành Toái Phiến."
			status_label.modulate = Color(1.0, 0.4, 0.4)
	else:
		# Thành công
		var tran_ban_subtypes: Array = Global.EQUIP_SUBTYPES_DB["Trận Bàn"]
		var sub_override: Dictionary = {} if selected_recipe_idx == -1 else tran_ban_subtypes[selected_recipe_idx]
		var new_array: Dictionary = Global.create_crafted_equipment("Trận Bàn", quality, sub_override)
		
		GameSFX.play("craft", -3.0)
		ui.add_item(new_array)
		ui.refresh_inventory_ui()
		var qm = get_node_or_null("/root/QuestManager")
		if qm and qm.has_method("record_craft"):
			qm.record_craft()
		if status_label:
			var prefix := "Trận Đạo Thông Thần! " if upgraded else "Luyện thành công: "
			status_label.text = prefix + new_array["name"]
			status_label.modulate = Color(0.45, 1.0, 0.55)
	
	is_crafting = false
	btn_luyen_tran.disabled = false
	for b in recipe_buttons:
		if b: b.disabled = false
	refresh_recipe_ui()
