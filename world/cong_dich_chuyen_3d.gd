extends Node3D
class_name CongDichChuyen3D
# Đại Truyền Tống Trận 3D — Hợp nhất 100% giao diện dịch chuyển vào Bản Đồ Thế Giới Thủy Mặc (OnlineHubUI "fullmap")!
# - Giữ nguyên công trình 3D Truyền Tống Trận, nhãn cảnh giới và cơ chế áp chế/đồng bộ kênh server theo Tam Giới.
# - Khi lại gần nhấn [Dùng / E]: mở thẳng Bản Đồ Thế Giới Thủy Mặc thay vì bật popup dịch chuyển cũ trùng lặp!

var current_world_realm: String = "Hạ Giới"
var player_near: bool = false
var target_player: Node3D = null

var outer_ring: MeshInstance3D = null
var inner_ring: MeshInstance3D = null
var core_crystal: MeshInstance3D = null
var label_title: Label3D = null
var label_prompt: Label3D = null

const REALM_CONFIGS: Dictionary = BiCanhConfig.REALM_RULES

var _prox_timer: float = 0.0
var _in_anim_range: bool = true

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

func _ready() -> void:
	var sc := get_tree().current_scene if is_inside_tree() else null
	var scene_tier := BiCanhConfig.scene_path_to_realm_tier(sc.scene_file_path) if sc else ""
	if not scene_tier.is_empty():
		current_world_realm = scene_tier
		Global.current_bi_canh_realm = scene_tier
	else:
		current_world_realm = Global.current_bi_canh_realm if not Global.current_bi_canh_realm.is_empty() else "Hạ Giới"
	_build_3d_portal_visuals()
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
	_in_anim_range = (d_sq <= 5625.0)
	var is_close: bool = d_sq <= 14.44 # 3.8^2
	if is_close != player_near:
		player_near = is_close
		if label_prompt:
			label_prompt.visible = player_near

func _input(event: InputEvent) -> void:
	if Global.is_hotkey_blocked():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if player_near and event.keycode == KEY_E:
			open_portal_ui()
			get_viewport().set_input_as_handled()

func open_portal_ui() -> void:
	# Hợp nhất 100% vào Bản Đồ Thế Giới Thủy Mặc duy nhất (không còn popup dịch chuyển cũ trùng lặp!)
	GameSFX.play("rune", -4.0)
	var oh := get_node_or_null("/root/OnlineHubUI")
	if oh and oh.has_method("open_modal"):
		oh.set("_world_map_view_mode", "painterly")
		oh.set("_world_map_selected_tier", current_world_realm)
		oh.call("open_modal", "fullmap")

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

	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("set_map_channel"):
		net.call("set_map_channel", BiCanhConfig.get_server_channel_id(island_id, new_realm))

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
