extends Node3D
class_name CongDichChuyen3D
# Đại Truyền Tống Trận 3D — Hệ Thống 12 Bí Cảnh Tam Giới (Cách B: 4 Scene + 3 Kênh Động)
# - Tiên Thành (map_tien_thanh): Thành chính chung cho Tam Giới, khóa Hòa Bình (cấm PK), KHÔNG áp chế cảnh giới.
# - 12 Bí Cảnh (4 địa hình x 3 giới): Áp chế Cao -> Thấp theo Giới Vực, PK tự do tranh bãi/cướp Boss,
#   đổi động Bầu trời / Ánh sáng / 12 Quái Thú + Vương Thú 20x + Tà Tu (Thượng/Tiên) + Kênh Server tách 3 giới.
# - Đảo Boss (map_dao_boss): Cấm Địa Boss Thế Giới dùng chung ngoài 12 Bí Cảnh.

var current_world_realm: String = "Hạ Giới"
var player_near: bool = false
var target_player: Node3D = null

var outer_ring: MeshInstance3D = null
var inner_ring: MeshInstance3D = null
var core_crystal: MeshInstance3D = null
var label_title: Label3D = null
var label_prompt: Label3D = null

var ui_layer: CanvasLayer = null
var portal_panel: PanelContainer = null
var status_label: Label = null
var realm_btn_map: Dictionary = {}
var realm_title_map: Dictionary = {}
var realm_desc_map: Dictionary = {}
var _win_title_lbl: Label = null
var _realm_sec_lbl: Label = null
var _island_sec_lbl: Label = null
var island_list_vbox: VBoxContainer = null

const REALM_CONFIGS: Dictionary = BiCanhConfig.REALM_RULES

func _lt(key: String, args: Array = []) -> String:
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_method("t"):
		return str(loc.call("t", key, args))
	return key

func _ltx(text: String) -> String:
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_method("tx"):
		return str(loc.call("tx", text))
	return text

func _on_language_changed(_lang: String = "") -> void:
	_update_3d_title()
	if is_instance_valid(label_prompt):
		label_prompt.text = _lt("PRT_WIN_TITLE")
	if is_instance_valid(_win_title_lbl):
		_win_title_lbl.text = _lt("PRT_WIN_TITLE")
	if is_instance_valid(_realm_sec_lbl):
		_realm_sec_lbl.text = _lt("PRT_SEC_1")
	if is_instance_valid(_island_sec_lbl):
		_island_sec_lbl.text = _lt("PRT_SEC_2")
	for r_name in BiCanhConfig.REALM_ORDER:
		var r_cfg: Dictionary = REALM_CONFIGS[r_name]
		if realm_title_map.has(r_name) and is_instance_valid(realm_title_map[r_name]):
			var req_r_name: String = _ltx(Global.REALM_NAMES[int(r_cfg["min_realm"])])
			(realm_title_map[r_name] as Label).text = _lt("PRT_REALM_CARD_T", [_ltx(r_name), req_r_name])
		if realm_desc_map.has(r_name) and is_instance_valid(realm_desc_map[r_name]):
			(realm_desc_map[r_name] as Label).text = _ltx(str(r_cfg["desc"]))
	_refresh_portal_ui()

func _ready() -> void:
	var sc := get_tree().current_scene if is_inside_tree() else null
	var scene_tier := BiCanhConfig.scene_path_to_realm_tier(sc.scene_file_path) if sc else ""
	if not scene_tier.is_empty():
		current_world_realm = scene_tier
		Global.current_bi_canh_realm = scene_tier
	else:
		current_world_realm = Global.current_bi_canh_realm if not Global.current_bi_canh_realm.is_empty() else "Hạ Giới"
	_build_3d_portal_visuals()
	_build_portal_ui()
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed"):
		loc.connect("language_changed", _on_language_changed)
	apply_world_realm_tier.call_deferred(current_world_realm, true)

func _is_current_scene_tien_thanh() -> bool:
	var sc := get_tree().current_scene if is_inside_tree() else null
	if not sc:
		return false
	return BiCanhConfig.scene_path_to_island_id(sc.scene_file_path) == "tien_thanh"

func _build_3d_portal_visuals() -> void:
	if not has_node("PortalModel3D"):
		var glb_path := "res://assets_3d/truyen_tong_tran.glb"
		if ResourceLoader.exists(glb_path):
			var packed := load(glb_path) as PackedScene
			if packed:
				var inst := packed.instantiate() as Node3D
				inst.name = "PortalModel3D"
				inst.scale = Vector3.ONE * 3.0
				add_child(inst)
				var min_y: float = _get_local_min_y(inst)
				if min_y < 9999.0:
					inst.position.y -= min_y

	label_title = Label3D.new()
	label_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label_title.position = Vector3(0, 3.25, 0)
	label_title.font_size = 26
	label_title.outline_size = 8
	label_title.modulate = Color(0.35, 0.96, 0.92)
	label_title.outline_modulate = Color.BLACK
	add_child(label_title)
	_update_3d_title()

	label_prompt = Label3D.new()
	label_prompt.text = _lt("PRT_WIN_TITLE")
	label_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label_prompt.position = Vector3(0, 2.50, 0)
	label_prompt.font_size = 22
	label_prompt.outline_size = 6
	label_prompt.modulate = Color(1.0, 0.92, 0.38)
	label_prompt.outline_modulate = Color.BLACK
	label_prompt.visible = false
	add_child(label_prompt)

func _get_local_min_y(node: Node) -> float:
	var min_y: float = 99999.0
	if node is VisualInstance3D and node is Node3D:
		var aabb: AABB = (node as VisualInstance3D).get_aabb()
		var sy: float = absf((node as Node3D).scale.y)
		min_y = minf(min_y, (node as Node3D).position.y + aabb.position.y * sy)
	for c in node.get_children():
		var cm: float = _get_local_min_y(c)
		if cm < 9999.0:
			var sy2: float = absf((node as Node3D).scale.y) if node is Node3D else 1.0
			var py2: float = (node as Node3D).position.y if node is Node3D else 0.0
			min_y = minf(min_y, py2 + cm * sy2)
	return min_y

func _update_3d_title() -> void:
	if not label_title:
		return
	var r_loc: String = _ltx(current_world_realm)
	if _is_current_scene_tien_thanh():
		label_title.text = _lt("PRT_3D_CITY", [r_loc])
	else:
		label_title.text = _lt("PRT_3D_REALM", [r_loc])
	var cfg: Dictionary = REALM_CONFIGS.get(current_world_realm, REALM_CONFIGS["Hạ Giới"])
	label_title.modulate = cfg["badge_color"]

func _build_portal_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "Portal3DUILayer"
	ui_layer.layer = 54
	add_child(ui_layer)

	portal_panel = PanelContainer.new()
	portal_panel.visible = false
	ui_layer.add_child(portal_panel)
	UITheme.apply_ancient_window(portal_panel, Vector2(780, 520))
	UITheme.ensure_modal_backdrop(ui_layer, portal_panel)
	Global.register_focusable_ui(ui_layer, portal_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	portal_panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	vbox.add_child(header)

	var title := Label.new()
	title.text = _lt("PRT_WIN_TITLE")
	_win_title_lbl = title
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", UITheme.fs(16, 17))
	title.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	header.add_child(title)

	var btn_close := Button.new()
	UITheme.apply_close_button(btn_close)
	btn_close.pressed.connect(func(): portal_panel.visible = false)
	header.add_child(btn_close)
	vbox.add_child(UITheme.make_header_divider())

	status_label = Label.new()
	status_label.clip_text = true
	status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	vbox.add_child(status_label)

	# Phần 1: Chọn Kênh Giới Vực cho 12 Bí Cảnh
	var realm_section_lbl := Label.new()
	realm_section_lbl.text = _lt("PRT_SEC_1")
	_realm_sec_lbl = realm_section_lbl
	realm_section_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	realm_section_lbl.custom_minimum_size = Vector2(360, 0)
	realm_section_lbl.add_theme_font_size_override("font_size", 12)
	realm_section_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
	vbox.add_child(realm_section_lbl)

	var realm_hbox := HBoxContainer.new()
	realm_hbox.add_theme_constant_override("separation", 8)
	vbox.add_child(realm_hbox)

	for r_name in BiCanhConfig.REALM_ORDER:
		var r_cfg: Dictionary = REALM_CONFIGS[r_name]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.clip_contents = true
		card.add_theme_stylebox_override("panel", UITheme.make_card_style(r_cfg["badge_color"], 2))
		realm_hbox.add_child(card)

		var r_vb := VBoxContainer.new()
		r_vb.add_theme_constant_override("separation", 4)
		card.add_child(r_vb)

		var r_title := Label.new()
		var req_r_name: String = _ltx(Global.REALM_NAMES[int(r_cfg["min_realm"])])
		r_title.text = _lt("PRT_REALM_CARD_T", [_ltx(r_name), req_r_name])
		r_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r_title.clip_text = true
		r_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		r_title.add_theme_font_size_override("font_size", 12)
		r_title.modulate = r_cfg["badge_color"]
		r_vb.add_child(r_title)
		realm_title_map[r_name] = r_title

		var r_desc := Label.new()
		r_desc.text = _ltx(str(r_cfg["desc"]))
		r_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r_desc.custom_minimum_size = Vector2(180, 0)
		r_desc.add_theme_font_size_override("font_size", 10)
		r_desc.modulate = Color(0.85, 0.90, 0.96)
		r_vb.add_child(r_desc)
		realm_desc_map[r_name] = r_desc

		var btn_switch := Button.new()
		btn_switch.custom_minimum_size = Vector2(0, 32)
		btn_switch.clip_text = true
		btn_switch.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn_switch.add_theme_font_size_override("font_size", 11)
		UITheme.apply_gold_button(btn_switch, true)
		var captured_realm: String = r_name
		btn_switch.pressed.connect(func(): _on_select_world_realm(captured_realm))
		r_vb.add_child(btn_switch)
		realm_btn_map[r_name] = btn_switch

	# Phần 2: Danh sách Truyền Tống động (Tiên Thành + 4 Bí Cảnh của Giới đang chọn + Đảo Boss Thế Giới)
	var island_section_lbl := Label.new()
	island_section_lbl.text = _lt("PRT_SEC_2")
	_island_sec_lbl = island_section_lbl
	island_section_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	island_section_lbl.custom_minimum_size = Vector2(360, 0)
	island_section_lbl.add_theme_font_size_override("font_size", 12)
	island_section_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 1.0))
	vbox.add_child(island_section_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll_container(scroll)
	vbox.add_child(scroll)

	island_list_vbox = VBoxContainer.new()
	island_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	island_list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(island_list_vbox)

	_rebuild_destination_rows()
	UITheme.fit_centered_window(portal_panel, Vector2(780, 520), 0.92, 0.88)

func _rebuild_destination_rows() -> void:
	if not island_list_vbox:
		return
	for c in island_list_vbox.get_children():
		c.queue_free()

	var tier := current_world_realm
	var tier_loc := _ltx(tier)
	var rule := BiCanhConfig.get_realm_rule(tier)
	var tame_pct: int = int(round(float(rule.get("tame_rate", 0.10)) * 100.0))
	var ta_tu_txt := _lt("PRT_TATU_YES") if bool(rule.get("has_ta_tu", false)) else _lt("PRT_TATU_NO")
	var cap_txt := _lt("PRT_CAP_NONE") if tier == "Tiên Giới" else _lt("PRT_CAP_FMT", [_ltx(Global.REALM_NAMES[int(rule.get("cap_realm", 4))])])

	var destinations: Array[Dictionary] = [
		{
			"name": _lt("PRT_DEST_CITY_NAME"),
			"scene": "res://world/maps/map_tien_thanh.tscn",
			"pos": Vector3(0, 0.2, 3.5),
			"desc": _lt("PRT_DEST_CITY_DESC"),
			"is_bi_canh": false,
			"color": Color(0.42, 0.95, 0.72)
		}
	]

	var idx_num := 2
	for island_id in ["plains", "forest", "swamp", "desert"]:
		var bc := BiCanhConfig.get_bi_canh_info(tier, island_id)
		var beast := BiCanhConfig.get_beast_for_bi_canh(tier, island_id)
		var fly_tag := _ltx(" [Thần Thú Bay]") if bool(beast.get("can_fly", false)) else ""
		var sp: Vector3 = bc.get("spawn", BiCanhConfig.GREAT_ISLAND_ZONE_SPAWNS.get(island_id, Vector3(0, 0.5, 6.0)))
		destinations.append({
			"name": "%d. ⚔ %s [%s]" % [idx_num, _ltx(str(bc.get("name", island_id))), tier_loc],
			"scene": str(bc.get("scene", BiCanhConfig.GREAT_ISLAND_SCENES.get(tier, ""))),
			"pos": sp,
			"desc": _lt("PRT_DEST_BC_DESC", [
				_ltx(str(beast.get("name", ""))), fly_tag, ta_tu_txt,
				_ltx(str(beast.get("king_name", ""))), tame_pct, cap_txt
			]),
			"is_bi_canh": true,
			"color": rule.get("badge_color", Color(1.0, 0.90, 0.42))
		})
		idx_num += 1

	destinations.append({
		"name": _lt("PRT_DEST_BOSS_NAME", [tier_loc]),
		"scene": str(BiCanhConfig.GREAT_ISLAND_SCENES.get(tier, "res://world/maps/map_dai_dao_ha_gioi.tscn")),
		"pos": BiCanhConfig.GREAT_ISLAND_ZONE_SPAWNS.get("boss", Vector3(0, 3.75, 25.0)),
		"desc": _lt("PRT_DEST_BOSS_DESC", [tier_loc, cap_txt]),
		"is_bi_canh": true,
		"color": Color(1.0, 0.45, 0.35)
	})

	var p_realm: int = Global.realm_index
	var is_test_mode: bool = false
	if is_instance_valid(target_player):
		p_realm = int(target_player.get("realm_index"))
		is_test_mode = (target_player.get("test_unlock_all_skills") == true)
	var req_realm: int = int(rule.get("min_realm", 0))
	var tier_unlocked: bool = (p_realm >= req_realm) or is_test_mode

	for dest in destinations:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.make_card_style(dest["color"], 1))
		island_list_vbox.add_child(row)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)

		var ivb := VBoxContainer.new()
		ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(ivb)

		var l_name := Label.new()
		l_name.text = dest["name"]
		l_name.add_theme_font_size_override("font_size", 12)
		l_name.modulate = dest["color"]
		ivb.add_child(l_name)

		var l_desc := Label.new()
		l_desc.text = dest["desc"]
		l_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l_desc.add_theme_font_size_override("font_size", 10)
		l_desc.modulate = Color(0.84, 0.90, 0.96)
		ivb.add_child(l_desc)

		var btn_tp := Button.new()
		var locked_bc: bool = bool(dest.get("is_bi_canh", false)) and not tier_unlocked
		btn_tp.text = _lt("PRT_BTN_NEED", [_ltx(Global.REALM_NAMES[req_realm])]) if locked_bc else _lt("PRT_BTN_GO")
		btn_tp.disabled = locked_bc
		btn_tp.custom_minimum_size = Vector2(120, 36)
		btn_tp.add_theme_font_size_override("font_size", 11)
		UITheme.apply_gold_button(btn_tp, not locked_bc)
		var target_pos: Vector3 = dest["pos"]
		var target_name: String = dest["name"]
		var target_scene: String = str(dest.get("scene", ""))
		var is_bc: bool = bool(dest.get("is_bi_canh", false))
		btn_tp.pressed.connect(func(): _teleport_player_to_island(target_pos, target_name, target_scene, is_bc))
		hb.add_child(btn_tp)

var _prox_timer: float = 0.0
var _in_anim_range: bool = true

func _process(delta: float) -> void:
	if _in_anim_range:
		if outer_ring:
			outer_ring.rotate_y(-delta * 1.1)
		if inner_ring:
			inner_ring.rotate_y(delta * 1.6)
		if core_crystal:
			core_crystal.rotate_y(delta * 2.0)
			core_crystal.position.y = 1.25 + sin(Time.get_ticks_msec() * 0.003) * 0.15

	_prox_timer -= delta
	if _prox_timer > 0.0:
		return
	_prox_timer = 0.18 if not _in_anim_range else 0.14
	if not is_instance_valid(target_player):
		var players := get_tree().get_nodes_in_group("player")
		if players.size() > 0 and players[0] is Node3D:
			target_player = players[0] as Node3D
	var d_sq: float = global_position.distance_squared_to(target_player.global_position) if is_instance_valid(target_player) else 999999.0
	_in_anim_range = (d_sq <= 5625.0) # 75m (ngoài tầm sương mù tự ngưng xoay nhẫn/tinh thể!)
	var is_close: bool = d_sq <= 14.44 # 3.8^2
	if is_close != player_near:
		player_near = is_close
		if label_prompt:
			label_prompt.visible = player_near
		if not player_near and portal_panel and portal_panel.visible:
			portal_panel.visible = false

func _input(event: InputEvent) -> void:
	if Global.is_hotkey_blocked():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if portal_panel and portal_panel.visible and event.keycode == KEY_ESCAPE:
			portal_panel.visible = false
			get_viewport().set_input_as_handled()
		elif player_near and event.keycode == KEY_E:
			open_portal_ui()
			get_viewport().set_input_as_handled()

func open_portal_ui() -> void:
	if not portal_panel:
		return
	portal_panel.visible = not portal_panel.visible
	if portal_panel.visible:
		Global.bring_ui_to_front(ui_layer)
		GameSFX.play("rune", -4.0)
		_refresh_portal_ui()

func _refresh_portal_ui() -> void:
	var p_realm: int = Global.realm_index
	var is_test_mode: bool = false
	if is_instance_valid(target_player):
		p_realm = int(target_player.get("realm_index"))
		is_test_mode = (target_player.get("test_unlock_all_skills") == true)

	var cur_realm_str: String = _ltx(Global.REALM_NAMES[clampi(p_realm, 0, Global.REALM_NAMES.size() - 1)])
	var zone_str := _lt("PRT_STATUS_CITY") if Global.is_in_safe_zone else _lt("PRT_STATUS_BC", [_ltx(current_world_realm)])
	if status_label:
		status_label.text = _lt("PRT_STATUS_LINE", [
			zone_str, cur_realm_str, Global.sub_layer,
			_lt("PRT_TEST_UNLOCK_TAG") if is_test_mode else ""
		])

	for r_name in realm_btn_map.keys():
		var btn: Button = realm_btn_map[r_name]
		var req: int = int(REALM_CONFIGS[r_name]["min_realm"])
		var unlocked: bool = (p_realm >= req) or is_test_mode
		if r_name == current_world_realm:
			btn.text = _lt("PRT_BTN_SELECTED", [_ltx(r_name)])
			btn.disabled = true
		elif not unlocked:
			btn.text = _lt("PRT_BTN_LOCKED", [_ltx(Global.REALM_NAMES[req])])
			btn.disabled = true
		else:
			btn.text = _lt("PRT_BTN_SELECT", [_ltx(r_name)])
			btn.disabled = false

	_rebuild_destination_rows()

func _on_select_world_realm(new_realm: String) -> void:
	apply_world_realm_tier(new_realm, false)

func apply_world_realm_tier(new_realm: String, silent: bool = false) -> void:
	if not REALM_CONFIGS.has(new_realm):
		return
	current_world_realm = new_realm
	Global.current_bi_canh_realm = new_realm
	var cfg: Dictionary = REALM_CONFIGS[new_realm]

	var scene := get_tree().current_scene
	var island_id := BiCanhConfig.scene_path_to_island_id(scene.scene_file_path) if scene else ""
	var in_bi_canh := BiCanhConfig.is_bi_canh_island(island_id)
	var in_boss_island: bool = (island_id == "boss")

	# 1. Áp chế Cảnh Giới áp dụng trong Bí Cảnh VÀ Cấm Địa Boss (Thành Chính luôn gỡ áp chế & khóa Hòa Bình!)
	if in_bi_canh or in_boss_island:
		Global.is_in_safe_zone = false
		Global.active_realm_suppression = "" if new_realm == "Tiên Giới" else new_realm
	else:
		if island_id == "tien_thanh":
			Global.is_in_safe_zone = true
			Global.pk_mode_enabled = false
		Global.active_realm_suppression = ""

	if not is_instance_valid(target_player):
		var players := get_tree().get_nodes_in_group("player")
		if players.size() > 0 and players[0] is Node3D:
			target_player = players[0] as Node3D
	if is_instance_valid(target_player) and target_player.has_method("recalculate_stats"):
		target_player.call("recalculate_stats")

	# Cập nhật kênh phòng chơi trên Server (tách riêng 3 giới cho 12 Bí Cảnh, chung 1 kênh cho Tiên Thành)
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("set_map_channel"):
		net.call("set_map_channel", BiCanhConfig.get_server_channel_id(island_id, new_realm))

	# 2. Đồng bộ Bầu trời (ProceduralSkyMaterial) + Sương mù tầm nhìn Top-Down (fog_mode=1 Depth Fog 28..68m, fog_sky_affect=0.25)
	# giúp màu sương & chân trời hòa quyện tự nhiên theo Tam Giới mà KHÔNG ghi đè lệch tông!
	if scene and in_bi_canh:
		var we := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if we and we.environment:
			var env := we.environment
			var sky_top: Color = cfg["sky_color"]
			var fog_col: Color = cfg.get("fog_color", Color(0.68, 0.80, 0.90, 1.0))
			if new_realm == "Thượng Giới":
				fog_col = Color(0.56, 0.54, 0.72, 1.0)
			elif new_realm == "Tiên Giới":
				fog_col = Color(0.84, 0.78, 0.62, 1.0)
			env.fog_enabled = true
			env.fog_mode = Environment.FOG_MODE_DEPTH
			env.fog_depth_begin = 28.0
			env.fog_depth_end = 68.0
			env.fog_depth_curve = 1.25
			env.fog_density = 0.65
			env.fog_sky_affect = 0.25
			if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
				var psm := env.sky.sky_material as ProceduralSkyMaterial
				if silent:
					psm.sky_top_color = sky_top
					psm.sky_horizon_color = fog_col
					psm.ground_horizon_color = fog_col.darkened(0.08)
					env.fog_light_color = fog_col
				else:
					var tw := create_tween().set_parallel(true)
					tw.tween_property(psm, "sky_top_color", sky_top, 0.85)
					tw.tween_property(psm, "sky_horizon_color", fog_col, 0.85)
					tw.tween_property(psm, "ground_horizon_color", fog_col.darkened(0.08), 0.85)
					tw.tween_property(env, "fog_light_color", fog_col, 0.85)
			else:
				if silent:
					env.background_color = sky_top
					env.fog_light_color = fog_col
				else:
					var tw2 := create_tween().set_parallel(true)
					tw2.tween_property(env, "background_color", sky_top, 0.85)
					tw2.tween_property(env, "fog_light_color", fog_col, 0.85)
		_update_spirit_motes_in_scene(scene, new_realm)

		_upgrade_all_monsters_in_scene(scene, new_realm)
		_upgrade_all_gather_nodes_in_scene(scene, new_realm)

		if not silent and is_instance_valid(target_player):
			var bc := BiCanhConfig.get_bi_canh_info(new_realm, island_id)
			SkillVFX3D.spawn_explosion(scene, target_player.global_position + Vector3(0, 1.0, 0), cfg["badge_color"], 2.2)
			if target_player.has_method("show_floating_text"):
				target_player.call("show_floating_text", target_player.global_position + Vector3(0, 2.5, 0), _lt("PRT_SWITCHED_REALM", [_ltx(str(bc.get("name", ""))).to_upper(), _ltx(new_realm).to_upper()]), cfg["badge_color"])

	if not silent:
		GameSFX.play("rune", -2.0)
	_update_3d_title()
	_refresh_portal_ui()

func _upgrade_all_monsters_in_scene(_root_node: Node, new_realm: String) -> void:
	for m in get_tree().get_nodes_in_group("monster"):
		if m and m.has_method("apply_realm_tier"):
			m.call("apply_realm_tier", new_realm)

func _upgrade_all_gather_nodes_in_scene(node: Node, new_realm: String) -> void:
	if node is GatherNode3D:
		(node as GatherNode3D).realm_tier = new_realm
	for child in node.get_children():
		_upgrade_all_gather_nodes_in_scene(child, new_realm)

func _update_spirit_motes_in_scene(node: Node, new_realm: String) -> void:
	if node.has_method("apply_realm_spirit_motes"):
		node.call("apply_realm_spirit_motes", new_realm)
	for child in node.get_children():
		_update_spirit_motes_in_scene(child, new_realm)

func _teleport_player_to_island(dest_pos: Vector3, island_title: String, scene_path: String = "", is_bi_canh: bool = false) -> void:
	if not is_instance_valid(target_player):
		var players = get_tree().get_nodes_in_group("player")
		if players.size() > 0 and players[0] is Node3D:
			target_player = players[0] as Node3D

	# Kiểm tra điều kiện Phi Thăng khi vào Bí Cảnh Thượng Giới / Tiên Giới
	if is_bi_canh:
		var rule := BiCanhConfig.get_realm_rule(current_world_realm)
		var req_realm: int = int(rule.get("min_realm", 0))
		var p_realm: int = int(target_player.get("realm_index")) if is_instance_valid(target_player) else Global.realm_index
		var test_ok: bool = (target_player.get("test_unlock_all_skills") == true) if is_instance_valid(target_player) else false
		if p_realm < req_realm and not test_ok:
			if is_instance_valid(target_player) and target_player.has_method("show_floating_text"):
				target_player.call("show_floating_text", target_player.global_position + Vector3(0, 2.4, 0), _lt("PRT_NEED_ASCEND", [_ltx(Global.REALM_NAMES[req_realm]), _ltx(current_world_realm)]), Color(1.0, 0.35, 0.25))
			return
		Global.current_bi_canh_realm = current_world_realm

	if is_instance_valid(target_player) and target_player.has_method("save_data_to_global"):
		target_player.call("save_data_to_global")

	GameSFX.play("rune", -3.0)
	if portal_panel:
		portal_panel.visible = false

	if not scene_path.is_empty() and ResourceLoader.exists(scene_path):
		var cur_sc := get_tree().current_scene
		if not cur_sc or cur_sc.scene_file_path != scene_path:
			if BiCanhConfig.scene_path_to_island_id(scene_path) == "great_island":
				Global.set_meta("pending_great_island_spawn", dest_pos)
			var sl := get_node_or_null("/root/SceneLoader")
			if sl and sl.has_method("change_scene_async"):
				sl.call("change_scene_async", scene_path, island_title)
			else:
				get_tree().change_scene_to_file(scene_path)
			return
		# Đang ở sẵn đúng scene Đại Đảo -> dịch chuyển trực tiếp tới vùng sinh thái mục tiêu trên Đại Đảo!
		if is_bi_canh:
			apply_world_realm_tier(current_world_realm, true)
			if BiCanhConfig.scene_path_to_island_id(scene_path) != "great_island":
				return

	if not is_instance_valid(target_player):
		return
	var scene := get_tree().current_scene
	if scene:
		SkillVFX3D.spawn_explosion(scene, target_player.global_position + Vector3(0, 1.0, 0), Color(0.35, 0.95, 1.0), 1.4)
	target_player.global_position = dest_pos
	if scene:
		SkillVFX3D.spawn_explosion(scene, dest_pos + Vector3(0, 1.0, 0), Color(0.35, 0.95, 1.0), 1.6)
	if target_player.has_method("show_floating_text"):
		target_player.call("show_floating_text", dest_pos + Vector3(0, 2.4, 0), _lt("PRT_TELEPORTED_TO", [_ltx(island_title)]), Color(0.45, 0.96, 1.0))
