extends CanvasLayer

@onready var panel: Panel = $Panel
@onready var btn_luyen_khi: Button = $Panel/BtnLuyenKhi
@onready var anim_sprite: AnimatedSprite2D = $Panel/CraftAnim if has_node("Panel/CraftAnim") else null

@onready var btn_phap_bao: Button = $Panel/CategoryBox/BtnPhapBao
@onready var btn_y_phuc: Button = $Panel/CategoryBox/BtnYPhuc
@onready var btn_non_mao: Button = $Panel/CategoryBox/BtnNonMao
@onready var btn_phu_kien: Button = $Panel/CategoryBox/BtnPhuKien
@onready var btn_giay: Button = $Panel/CategoryBox/BtnGiay

var is_crafting: bool = false
var selected_category: String = "Pháp Bảo"
var category_buttons: Dictionary = {}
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

func _apply_gold_button_style(btn: Button, is_primary: bool = false) -> void:
	UITheme.apply_gold_button(btn, is_primary)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func apply_ancient_ui_styling() -> void:
	if not panel: return
	UITheme.apply_ancient_window(panel, Vector2(720, 480))
	UITheme.ensure_modal_backdrop(self, panel)

	var title_lbl = panel.get_node_or_null("TitleLabel") as Label
	if title_lbl:
		title_lbl.text = "✦ THẦN BINH CÁC — RÈN · CƯỜNG HÓA · SỬA · PHÂN GIẢI ✦"
		title_lbl.position = Vector2(22, 16)
		title_lbl.add_theme_font_size_override("font_size", UITheme.fs(15, 16))
		title_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)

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
	btn_close.pressed.connect(func(): panel.visible = false)

func setup_layout_and_animation() -> void:
	var cat_box = panel.get_node_or_null("CategoryBox") as GridContainer
	if cat_box:
		cat_box.position = Vector2(22, 92)
		cat_box.columns = 3
		cat_box.add_theme_constant_override("h_separation", 8)
		cat_box.add_theme_constant_override("v_separation", 8)
		for btn in category_buttons.values():
			if btn:
				btn.custom_minimum_size = Vector2(114, 34)
				btn.add_theme_font_size_override("font_size", 11)
				_apply_gold_button_style(btn, false)
	
	if btn_luyen_khi:
		btn_luyen_khi.position = Vector2(22, 190)
		btn_luyen_khi.custom_minimum_size = Vector2(358, 54)
		btn_luyen_khi.size = Vector2(358, 54)
		btn_luyen_khi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn_luyen_khi.add_theme_font_size_override("font_size", 12)
		_apply_gold_button_style(btn_luyen_khi, true)
		
	status_label = panel.get_node_or_null("StatusLabel") as Label
	if not status_label:
		status_label = Label.new()
		status_label.name = "StatusLabel"
		panel.add_child(status_label)
	status_label.position = Vector2(22, 258)
	status_label.custom_minimum_size = Vector2(358, 66)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.text = "Tiên Phẩm+ cần Khoáng Thạch Tiên Phẩm + Nguyên Liệu Boss."
	status_label.modulate = Color(1.0, 0.88, 0.45)
	
	var anim_frame := panel.get_node_or_null("AnimFrame") as Panel
	if not anim_frame:
		anim_frame = Panel.new()
		anim_frame.name = "AnimFrame"
		panel.add_child(anim_frame)
	anim_frame_ref = anim_frame
	anim_frame.position = Vector2(404, 92)
	anim_frame.size = Vector2(292, 356)
	anim_frame.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_ANTIQUE, Color(0.06, 0.10, 0.17, 0.94), 2, 8, 6))
	
	if anim_sprite:
		if anim_sprite.get_parent() != anim_frame:
			anim_sprite.get_parent().remove_child(anim_sprite)
			anim_frame.add_child(anim_sprite)
		anim_sprite.centered = true
		anim_sprite.position = Vector2(146, 178)
		anim_sprite.scale = Vector2(0.66, 0.66)
		anim_sprite.visible = true
		anim_sprite.stop()
		anim_sprite.frame = 0

func setup_mode_tabs_and_repair_ui() -> void:
	var tab_hb := HBoxContainer.new()
	tab_hb.name = "ModeTabHBox"
	tab_hb.position = Vector2(22, 48)
	tab_hb.add_theme_constant_override("separation", 6)
	panel.add_child(tab_hb)

	btn_tab_craft = Button.new()
	btn_tab_craft.text = "🔥 Rèn Mới"
	btn_tab_craft.custom_minimum_size = Vector2(158, 32)
	btn_tab_craft.focus_mode = Control.FOCUS_NONE
	btn_tab_craft.add_theme_font_size_override("font_size", 11)
	btn_tab_craft.pressed.connect(func(): _switch_mode("craft"))
	tab_hb.add_child(btn_tab_craft)

	btn_tab_enhance = Button.new()
	btn_tab_enhance.text = "✨ Cường Hóa (+15)"
	btn_tab_enhance.custom_minimum_size = Vector2(168, 32)
	btn_tab_enhance.focus_mode = Control.FOCUS_NONE
	btn_tab_enhance.add_theme_font_size_override("font_size", 11)
	btn_tab_enhance.pressed.connect(func(): _switch_mode("enhance"))
	tab_hb.add_child(btn_tab_enhance)

	btn_tab_repair = Button.new()
	btn_tab_repair.text = "🔧 Sửa Chữa"
	btn_tab_repair.custom_minimum_size = Vector2(154, 32)
	btn_tab_repair.focus_mode = Control.FOCUS_NONE
	btn_tab_repair.add_theme_font_size_override("font_size", 11)
	btn_tab_repair.pressed.connect(func(): _switch_mode("repair"))
	tab_hb.add_child(btn_tab_repair)

	btn_tab_dismantle = Button.new()
	btn_tab_dismantle.text = "♻ Phân Giải"
	btn_tab_dismantle.custom_minimum_size = Vector2(154, 32)
	btn_tab_dismantle.focus_mode = Control.FOCUS_NONE
	btn_tab_dismantle.add_theme_font_size_override("font_size", 11)
	btn_tab_dismantle.pressed.connect(func(): _switch_mode("dismantle"))
	tab_hb.add_child(btn_tab_dismantle)

	repair_container = VBoxContainer.new()
	repair_container.name = "RepairContainer"
	repair_container.position = Vector2(22, 92)
	repair_container.size = Vector2(676, 362)
	repair_container.add_theme_constant_override("separation", 8)
	repair_container.visible = false
	panel.add_child(repair_container)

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
	enhance_container.position = Vector2(22, 92)
	enhance_container.size = Vector2(676, 362)
	enhance_container.add_theme_constant_override("separation", 8)
	enhance_container.visible = false
	panel.add_child(enhance_container)

	enhance_res_label = Label.new()
	enhance_res_label.text = "💎 Linh Thạch: 0 LT | ⛏ Khoáng Thạch: 0 | Mỗi cấp +5% chỉ số (Tối đa +75% ở +15, thất bại không mất đồ)"
	enhance_res_label.add_theme_font_size_override("font_size", 11)
	enhance_res_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	enhance_container.add_child(enhance_res_label)

	var enh_scroll := ScrollContainer.new()
	enh_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	enhance_container.add_child(enh_scroll)

	enhance_list_vbox = VBoxContainer.new()
	enhance_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enhance_list_vbox.add_theme_constant_override("separation", 6)
	enh_scroll.add_child(enhance_list_vbox)

	enhance_feedback_label = Label.new()
	enhance_feedback_label.text = "✦ +1→+5 tỷ lệ 100%. Từ +6 trở lên tỷ lệ giảm dần (thất bại giữ nguyên cấp, không vỡ trang bị)."
	enhance_feedback_label.add_theme_font_size_override("font_size", 11)
	enhance_feedback_label.add_theme_color_override("font_color", Color(0.75, 0.94, 1.0))
	enhance_container.add_child(enhance_feedback_label)

	# --- TAB 4: PHÂN GIẢI ĐỒ THỪA ---
	dismantle_container = VBoxContainer.new()
	dismantle_container.name = "DismantleContainer"
	dismantle_container.position = Vector2(22, 92)
	dismantle_container.size = Vector2(676, 362)
	dismantle_container.add_theme_constant_override("separation", 8)
	dismantle_container.visible = false
	panel.add_child(dismantle_container)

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
	var cat_box = panel.get_node_or_null("CategoryBox") as Control
	if cat_box: cat_box.visible = is_craft
	if btn_luyen_khi: btn_luyen_khi.visible = is_craft
	if status_label: status_label.visible = is_craft
	if is_instance_valid(anim_frame_ref): anim_frame_ref.visible = is_craft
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
		repair_lt_label.text = "💎 Linh Thạch hiện có: %d LT" % total_lt

	var entries := _collect_repairable_entries()
	var total_repair_cost: int = 0
	var damaged_count: int = 0

	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Bạn chưa có trang bị nào (Pháp Bảo, Y Phục, Nón Mão, Phụ Kiện, Giày, Trận Bàn)."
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
			name_l.text = "[%s] %s" % [str(ent["source"]), VatPham.get_display_name(item)]
			name_l.add_theme_font_size_override("font_size", 12)
			name_l.add_theme_color_override("font_color", Global.get_quality_color(str(item.get("quality", "Hạ phẩm"))))
			info_vb.add_child(name_l)

			var dur_l := Label.new()
			if cur_d <= 0:
				dur_l.text = "❌ ĐÃ HỎNG (0/%d) — Mất toàn bộ chỉ số!" % max_d
				dur_l.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30))
			elif pct <= 20:
				dur_l.text = "⚠ Sắp hỏng: %d/%d (%d%%) — Chỉ số giảm còn 75%%" % [cur_d, max_d, pct]
				dur_l.add_theme_color_override("font_color", Color(1.0, 0.78, 0.26))
			else:
				dur_l.text = "⚒ Độ bền: %d/%d (%d%%)" % [cur_d, max_d, pct]
				dur_l.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68) if cost == 0 else Color(0.85, 0.92, 1.0))
			dur_l.add_theme_font_size_override("font_size", 11)
			info_vb.add_child(dur_l)

			var btn_fix := Button.new()
			btn_fix.custom_minimum_size = Vector2(128, 32)
			btn_fix.focus_mode = Control.FOCUS_NONE
			btn_fix.add_theme_font_size_override("font_size", 11)
			if cost <= 0:
				btn_fix.text = "✓ Nguyên Vẹn"
				btn_fix.disabled = true
				UITheme.apply_gold_button(btn_fix, false)
			else:
				btn_fix.text = "🔧 Sửa (%d LT)" % cost
				btn_fix.disabled = (total_lt < cost)
				UITheme.apply_gold_button(btn_fix, total_lt >= cost, Color(1.0, 0.85, 0.35))
				var captured_item: Dictionary = item
				btn_fix.pressed.connect(func(): repair_single_item(captured_item))
			hb.add_child(btn_fix)

	if is_instance_valid(btn_repair_all):
		if damaged_count <= 0:
			btn_repair_all.text = "✓ Toàn Bộ Nguyên Vẹn"
			btn_repair_all.disabled = true
		else:
			btn_repair_all.text = "⚒ Sửa Tất Cả (%d món · %d LT)" % [damaged_count, total_repair_cost]
			btn_repair_all.disabled = (total_lt < total_repair_cost)

func _sync_after_repair() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		var p := players[0]
		if p.has_method("recalculate_stats"):
			p.call("recalculate_stats")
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
			repair_feedback_label.text = "❌ Không đủ Linh Thạch! Cần %d LT để sửa %s." % [cost, str(item.get("name", "Trang Bị"))]
			repair_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.32))
		return false
	VatPham.repair_equipment(item)
	GameSFX.play("craft", -2.0)
	if is_instance_valid(repair_feedback_label):
		repair_feedback_label.text = "✦ Đã tu sửa [%s] về 100%% độ bền (-%d LT)!" % [str(item.get("name", "Trang Bị")), cost]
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
			repair_feedback_label.text = "❌ Không đủ Linh Thạch! Cần tổng cộng %d LT để sửa toàn bộ." % total_cost
			repair_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.32))
		return {"success": false, "repaired": 0, "cost": total_cost}
	for g in to_fix:
		VatPham.repair_equipment(g)
	GameSFX.play("craft", -1.5)
	if is_instance_valid(repair_feedback_label):
		repair_feedback_label.text = "✦ Thần Công Tu Phục: Đã sửa toàn bộ %d trang bị về 100%% (-%d LT)!" % [to_fix.size(), total_cost]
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
		enhance_res_label.text = "💎 Linh Thạch: %d LT  |  ⛏ Khoáng Thạch: %d  |  Mỗi cấp +5%% chỉ số (+15 = +75%%)" % [total_lt, total_ores]

	var entries := _collect_repairable_entries()
	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Bạn chưa có trang bị nào để cường hóa."
		empty_lbl.add_theme_font_size_override("font_size", 12)
		enhance_list_vbox.add_child(empty_lbl)
		return

	for ent in entries:
		var item: Dictionary = ent["item"]
		var cur_lv: int = VatPham.get_enhance_level(item)
		var cost_info := VatPham.get_enhance_cost(item)
		var is_max: bool = cur_lv >= VatPham.MAX_ENHANCE_LEVEL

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
		name_l.text = "[%s] %s" % [str(ent["source"]), VatPham.get_display_name(item)]
		name_l.add_theme_font_size_override("font_size", 12)
		name_l.add_theme_color_override("font_color", Global.get_quality_color(str(item.get("quality", "Hạ phẩm"))))
		info_vb.add_child(name_l)

		var sub_l := Label.new()
		if is_max:
			sub_l.text = "✦ Đã đạt Đỉnh Phong +15 (+75%% chỉ số · Tiên Quang Đế Tôn)!"
			sub_l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
		else:
			var pct_now: int = cur_lv * 5
			var pct_next: int = int(cost_info["next_lv"]) * 5
			var rate_pct: int = int(round(float(cost_info["rate"]) * 100.0))
			sub_l.text = "Chỉ số: +%d%% → +%d%%  |  Tỷ lệ: %d%%  |  Cần: %d LT + %d Khoáng" % [pct_now, pct_next, rate_pct, int(cost_info["lt"]), int(cost_info["ore_qty"])]
			sub_l.add_theme_color_override("font_color", Color(0.82, 0.92, 1.0))
		sub_l.add_theme_font_size_override("font_size", 11)
		info_vb.add_child(sub_l)

		var btn_enh := Button.new()
		btn_enh.custom_minimum_size = Vector2(138, 32)
		btn_enh.focus_mode = Control.FOCUS_NONE
		btn_enh.add_theme_font_size_override("font_size", 11)
		if is_max:
			btn_enh.text = "✦ MAX +15"
			btn_enh.disabled = true
			UITheme.apply_gold_button(btn_enh, false)
		else:
			var can_pay: bool = (total_lt >= int(cost_info["lt"])) and (total_ores >= int(cost_info["ore_qty"]))
			btn_enh.text = "✨ Lên +%d" % int(cost_info["next_lv"])
			btn_enh.disabled = not can_pay
			UITheme.apply_gold_button(btn_enh, can_pay, Color(1.0, 0.85, 0.30))
			var cap_item: Dictionary = item
			btn_enh.pressed.connect(func(): enhance_equipment_item(cap_item))
		hb.add_child(btn_enh)

func enhance_equipment_item(item: Dictionary) -> Dictionary:
	var cur_lv: int = VatPham.get_enhance_level(item)
	if cur_lv >= VatPham.MAX_ENHANCE_LEVEL:
		return {"success": false, "reason": "max"}
	var cost_info := VatPham.get_enhance_cost(item)
	var lt_cost: int = int(cost_info["lt"])
	var ore_qty: int = int(cost_info["ore_qty"])
	if Global.count_all_linh_thach() < lt_cost or _count_total_ores() < ore_qty:
		if is_instance_valid(enhance_feedback_label):
			enhance_feedback_label.text = "❌ Không đủ nguyên liệu! Cần %d LT & %d Khoáng Thạch." % [lt_cost, ore_qty]
			enhance_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.32))
		return {"success": false, "reason": "resources"}
	Global.spend_linh_thach(lt_cost)
	_consume_ores(ore_qty)
	var ok: bool = randf() <= float(cost_info["rate"])
	if ok:
		var next_lv: int = int(cost_info["next_lv"])
		item["enhance_level"] = next_lv
		GameSFX.play("craft", -1.5)
		if is_instance_valid(enhance_feedback_label):
			enhance_feedback_label.text = "✦ Cường hóa thành công [%s] (+%d%% chỉ số)!" % [VatPham.get_display_name(item), next_lv * 5]
			enhance_feedback_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.62))
	else:
		GameSFX.play("slam", -5.0)
		if is_instance_valid(enhance_feedback_label):
			enhance_feedback_label.text = "⚠ Cường hóa thất bại! Trang bị [%s] được bảo toàn nguyên cấp +%d." % [str(item.get("name", "Trang Bị")), cur_lv]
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
			name_l.text = VatPham.get_display_name(item)
			name_l.add_theme_font_size_override("font_size", 12)
			name_l.add_theme_color_override("font_color", Global.get_quality_color(norm_q))
			info_vb.add_child(name_l)

			var sub_l := Label.new()
			sub_l.text = "Thu hồi: +%d LT  &  +%d Khoáng Thạch (%s)" % [int(yld["lt"]), int(yld["ore_qty"]), str(yld["ore_quality"])]
			sub_l.add_theme_font_size_override("font_size", 11)
			sub_l.add_theme_color_override("font_color", Color(0.65, 0.96, 0.78))
			info_vb.add_child(sub_l)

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
		empty_l.text = "Không có trang bị thừa nào trong túi đồ (chỉ hiển thị trang bị chưa mặc)."
		empty_l.add_theme_font_size_override("font_size", 12)
		empty_l.add_theme_color_override("font_color", Color(0.76, 0.82, 0.90))
		dismantle_list_vbox.add_child(empty_l)

	if is_instance_valid(btn_dismantle_low):
		btn_dismantle_low.disabled = (low_count == 0)
		btn_dismantle_low.text = "♻ Phân Giải Hạ/Trung (%d)" % low_count

func dismantle_bag_slot(slot_idx: int) -> Dictionary:
	var inv := _get_bag_inventory()
	if slot_idx < 0 or slot_idx >= inv.size():
		return {"success": false}
	var item = inv[slot_idx]
	if not (item is Dictionary) or item.is_empty() or not VatPham.is_repairable_equipment(item):
		return {"success": false}
	var yld := VatPham.get_dismantle_yield(item)
	var item_name := VatPham.get_display_name(item)
	inv[slot_idx] = null
	Global.add_linh_thach(int(yld["lt"]), "Hạ phẩm", true)
	var ore_item := VatPham.create_ore(str(yld["ore_quality"]), "Tinh Thiết", int(yld["ore_qty"]))
	ore_item["_skip_gather_quest"] = true
	Global.add_item_to_inventory(ore_item)
	GameSFX.play("craft", -3.0)
	if is_instance_valid(dismantle_feedback_label):
		dismantle_feedback_label.text = "✦ Đã phân giải [%s] → +%d LT & +%d Khoáng Thạch (%s)!" % [item_name, int(yld["lt"]), int(yld["ore_qty"]), str(yld["ore_quality"])]
		dismantle_feedback_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
	_sync_after_repair()
	refresh_dismantle_ui()
	return {"success": true, "lt": int(yld["lt"]), "ore_qty": int(yld["ore_qty"])}

func dismantle_low_quality_items() -> Dictionary:
	var inv := _get_bag_inventory()
	var total_cnt: int = 0
	var total_lt: int = 0
	var total_ore: int = 0
	for i in range(inv.size()):
		var item = inv[i]
		if item is Dictionary and not item.is_empty() and VatPham.is_repairable_equipment(item):
			var norm_q: String = VatPham.normalize_quality(str(item.get("quality", "Hạ phẩm")))
			if norm_q in ["Hạ phẩm", "Trung phẩm"] and VatPham.get_enhance_level(item) == 0:
				var yld := VatPham.get_dismantle_yield(item)
				inv[i] = null
				total_cnt += 1
				total_lt += int(yld["lt"])
				total_ore += int(yld["ore_qty"])
				var ore_item := VatPham.create_ore(str(yld["ore_quality"]), "Tinh Thiết", int(yld["ore_qty"]))
				ore_item["_skip_gather_quest"] = true
				Global.add_item_to_inventory(ore_item)
	if total_cnt <= 0:
		return {"success": false, "count": 0}
	Global.add_linh_thach(total_lt, "Hạ phẩm", true)
	GameSFX.play("craft", -1.5)
	if is_instance_valid(dismantle_feedback_label):
		dismantle_feedback_label.text = "✦ Đã phân giải nhanh %d món Hạ/Trung Phẩm → +%d LT & +%d Khoáng Thạch!" % [total_cnt, total_lt, total_ore]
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
		
		if item_type == "Khoáng Thạch":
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

func refresh_recipe_ui() -> void:
	if not is_node_ready() or not btn_luyen_khi:
		return
	if active_mode == "repair":
		refresh_repair_ui()

	for cat in category_buttons.keys():
		var btn = category_buttons[cat] as Button
		if btn:
			btn.modulate = Color(1.0, 0.85, 0.25) if cat == selected_category else Color.WHITE
			
	var scene := get_tree().current_scene
	var ui = scene.get_node_or_null("CharacterUI") if scene else null
	var scan := _scan_materials(ui)
	var mortal_cnt: int = scan["mortal_count"]
	var immortal_cnt: int = scan["immortal_count"]
	var boss_cnt: int = scan["boss_count"]
	var preview_qual: String = scan["preview_immortal_qual"]
					
	var target_qual: String = preview_qual if (immortal_cnt > 0 and boss_cnt > 0) else scan["preview_mortal_qual"]
	var success_pct: int = int(round(Global.get_craft_success_rate(target_qual, "khi") * 100.0))

	if immortal_cnt > 0 and boss_cnt > 0:
		btn_luyen_khi.text = "Rèn %s [%s] — TL: %d%%\n(Tiên Khoáng: %d + NL Boss: %d)" % [selected_category, preview_qual, success_pct, immortal_cnt, boss_cnt]
	elif mortal_cnt > 0:
		btn_luyen_khi.text = "Rèn %s [%s] — TL: %d%%\n(Khoáng: %d | Tiên Khoáng: %d, NL Boss: %d)" % [selected_category, scan["preview_mortal_qual"], success_pct, mortal_cnt, immortal_cnt, boss_cnt]
	elif immortal_cnt > 0 and boss_cnt == 0:
		btn_luyen_khi.text = "Thiếu NL Boss cho %s Tiên Phẩm+\n(Tiên Khoáng hiện có: %d)" % [selected_category, immortal_cnt]
	else:
		btn_luyen_khi.text = "Rèn %s (Khoáng Thạch: 0)" % selected_category

func _input(event: InputEvent) -> void:
	if Global.is_hotkey_blocked():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_T:
			panel.visible = not panel.visible
			if panel.visible:
				Global.bring_ui_to_front(self)
				GameSFX.play("equip", -7.0)
				refresh_recipe_ui()
			get_viewport().set_input_as_handled()
		elif panel.visible and event.keycode == KEY_ESCAPE:
			panel.visible = false
			get_viewport().set_input_as_handled()

func _on_luyen_khi_pressed() -> void:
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
				status_label.text = "Cần thêm Nguyên Liệu Boss để rèn trang bị từ bậc Tiên Phẩm trở lên!"
			else:
				status_label.text = "Không đủ Khoáng Thạch trong kho để luyện khí!"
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
			status_label.text = "Kho đồ đã đầy (49/49 ô), hãy dọn bớt trước khi luyện khí!"
			status_label.modulate = Color(1.0, 0.35, 0.35)
		return
		
	is_crafting = true
	btn_luyen_khi.disabled = true
	for b in category_buttons.values():
		if b: b.disabled = true
	GameSFX.play("slam", -4.0)
	if status_label:
		status_label.text = "Đang nung chảy khoáng thạch luyện khí..."
		status_label.modulate = Color(1.0, 0.72, 0.25)
	
	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("luyenkhi"):
		anim_sprite.frame = 0
		anim_sprite.play("luyenkhi")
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
			status_label.text = "Túi trữ vật đã đầy hoặc thiếu khoáng thạch, không thể luyện khí!" if (use_immortal or use_mortal) else "Không đủ khoáng thạch để rèn!"
			status_label.modulate = Color(1.0, 0.35, 0.35)
		is_crafting = false
		btn_luyen_khi.disabled = false
		for b in category_buttons.values():
			if b: b.disabled = false
		refresh_recipe_ui()
		return

	var tier_idx: int = 0
	if use_immortal:
		var ore = ui.inventory_slots[scan["immortal_idx"]]
		var boss_item = ui.inventory_slots[scan["boss_idx"]]
		var o_idx: int = max(Global.IMMORTAL_TIER_INDEX, Global.QUALITY_TIERS.find(Global.normalize_quality(ore.get("quality", "Tiên phẩm"))))
		var b_idx: int = max(Global.IMMORTAL_TIER_INDEX, Global.QUALITY_TIERS.find(Global.normalize_quality(boss_item.get("quality", "Tiên phẩm"))))
		tier_idx = max(o_idx, b_idx)
		_consume_one_from_slot(ui, scan["immortal_idx"])
		_consume_one_from_slot(ui, scan["boss_idx"])
	else:
		var ore = ui.inventory_slots[scan["mortal_idx"]]
		tier_idx = clamp(Global.QUALITY_TIERS.find(Global.normalize_quality(ore.get("quality", "Hạ phẩm"))), 0, Global.IMMORTAL_TIER_INDEX - 1)
		_consume_one_from_slot(ui, scan["mortal_idx"])
	
	var upgraded := false
	if Global.selected_class == "Luyện Khí" and randf() < 0.20:
		var max_allowed_idx: int = (Global.QUALITY_TIERS.size() - 1) if use_immortal else (Global.IMMORTAL_TIER_INDEX - 1)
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
			status_label.text = "Luyện khí thất bại! Phôi đúc bị nứt vỡ, hóa thành Thiết Tiêu Vụn."
			status_label.modulate = Color(1.0, 0.4, 0.4)
	else:
		# Thành công
		var new_gear: Dictionary = Global.create_crafted_equipment(selected_category, quality)
		
		GameSFX.play("craft", -3.0)
		ui.add_item(new_gear)
		ui.refresh_inventory_ui()
		var qm = get_node_or_null("/root/QuestManager")
		if qm and qm.has_method("record_craft"):
			qm.record_craft()
		if status_label:
			var prefix := "Thần Công Quỷ Phủ! " if upgraded else "Rèn thành công: "
			status_label.text = prefix + new_gear["name"]
			status_label.modulate = Color(0.45, 1.0, 0.55)
	
	is_crafting = false
	btn_luyen_khi.disabled = false
	for b in category_buttons.values():
		if b: b.disabled = false
	refresh_recipe_ui()
