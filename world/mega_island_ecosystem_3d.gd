extends Node3D
class_name MegaIslandEcosystem3D
# ==============================================================================
# HỆ SINH THÁI ĐẠI ĐẢO 3D (MỞ RỘNG DIỆN TÍCH GẤP 10 LẦN: 120m x 120m MỖI ĐẢO)
# Tự động kiến tạo trên cả 5 Đại Đảo Vệ Tinh:
# 1. Mạng lưới đường đất / đường cát (Trục chính Chữ Thập + Đường Vành Đai + 4 Đường chéo dẫn vào Sào Huyệt Boss)
# 2. 4 Yêu Vương Trấn Góc (Boss Vương) tại 4 đài đá cổ ở 4 góc đảo (+/-38m, +/-38m)
# 3. 20+ Quái nhỏ tuần tra phân bố dọc theo các con đường và thung lũng
# 4. 10+ Mỏ khai thác Thảo Dược, Khoáng Thạch, Linh Thạch rải đều khắp đảo
# 5. Quần thể cảnh quan phong phú: Cụm sinh thái GLB, Rừng Tùng Cổ Thụ, Trúc Tiên, Đá Linh Khí & Hồ Nước / Ốc Đảo / Đầm Lầy 3D
# ==============================================================================

const ISLAND_CONFIGS: Array[Dictionary] = [
	{
		"id": "plains",
		"name": "Đại Đảo Đồng Bằng (Phía Nam)",
		"center": Vector3(0.0, 0.0, 128.0),
		"radius": 52.0,
		"monster_type": "Quái Đồng Bằng",
		"king_type": "Quái Đồng Bằng",
		"king_titles": [
			"👑 Đông Nguyên Thanh Lang Vương",
			"👑 Tây Nguyên Bạch Lang Vương",
			"👑 Nam Nguyên Cuồng Phong Vương",
			"👑 Bắc Nguyên Thiết Giáp Lang Vương"
		],
		"road_color": Color(0.54, 0.42, 0.28),
		"water_color": Color(0.18, 0.62, 0.88, 0.82),
		"cluster_glb": "res://assets_3d/cum_dong_bang.glb",
		"default_tier": "Hạ Giới",
		"primary_res": "Thảo Dược"
	},
	{
		"id": "forest",
		"name": "Đại Đảo Rừng Rậm (Phía Đông)",
		"center": Vector3(128.0, 0.0, 0.0),
		"radius": 52.0,
		"monster_type": "Quái Rừng Rậm",
		"king_type": "Quái Rừng Rậm",
		"king_titles": [
			"👑 Đông Lâm Cổ Mộc Yêu Vương",
			"👑 Tây Lâm Thanh Đằng Yêu Vương",
			"👑 Nam Lâm Vạn Độc Thụ Vương",
			"👑 Bắc Lâm Huyền Vũ Mộc Vương"
		],
		"road_color": Color(0.38, 0.30, 0.20),
		"water_color": Color(0.14, 0.72, 0.68, 0.84),
		"cluster_glb": "res://assets_3d/cum_rung_ram.glb",
		"default_tier": "Hạ Giới",
		"primary_res": "Thảo Dược"
	},
	{
		"id": "desert",
		"name": "Đại Đảo Sa Mạc (Phía Tây)",
		"center": Vector3(-128.0, 0.0, 0.0),
		"radius": 52.0,
		"monster_type": "Quái Sa Mạc",
		"king_type": "Quái Sa Mạc",
		"king_titles": [
			"👑 Đông Sa Kim Giáp Thạch Vương",
			"👑 Tây Sa Liệt Hỏa Sa Vương",
			"👑 Nam Sa Cuồng Bạo Thạch Vương",
			"👑 Bắc Sa Hoàng Kim Cự Nhân Vương"
		],
		"road_color": Color(0.78, 0.60, 0.34),
		"water_color": Color(0.22, 0.75, 0.85, 0.85),
		"cluster_glb": "res://assets_3d/cum_sa_mac.glb",
		"default_tier": "Hạ Giới",
		"primary_res": "Khoáng Thạch"
	},
	{
		"id": "swamp",
		"name": "Đại Đảo Đầm Lầy (Phía Bắc)",
		"center": Vector3(0.0, 0.0, -128.0),
		"radius": 52.0,
		"monster_type": "Quái Đầm Lầy",
		"king_type": "Quái Đầm Lầy",
		"king_titles": [
			"👑 Đông Đầm Hắc Thủy Yêu Vương",
			"👑 Tây Đầm Tử Khí Độc Vương",
			"👑 Nam Đầm Huyết Minh Thi Vương",
			"👑 Bắc Đầm U Minh Quỷ Vương"
		],
		"road_color": Color(0.30, 0.24, 0.32),
		"water_color": Color(0.28, 0.55, 0.32, 0.86),
		"cluster_glb": "res://assets_3d/cum_dam_lay.glb",
		"default_tier": "Hạ Giới",
		"primary_res": "Linh Thạch"
	},
	{
		"id": "boss",
		"name": "Đại Đảo Boss Cực Bắc (Thiên Ma Huyết Đài)",
		"center": Vector3(0.0, 0.0, -262.0),
		"radius": 56.0,
		"monster_type": "Quái Đầm Lầy",
		"king_type": "Boss Thế Giới 1",
		"king_titles": [
			"👑 Đông Cực Lôi Ngục Ma Vương",
			"👑 Tây Cực Huyết Hải Ma Vương",
			"👑 Nam Cực Hắc Viêm Ma Vương",
			"👑 Bắc Cực Thiên Ma Thánh Vương"
		],
		"road_color": Color(0.32, 0.18, 0.22),
		"water_color": Color(0.75, 0.14, 0.18, 0.88),
		"cluster_glb": "res://assets_3d/cum_dam_lay.glb",
		"default_tier": "Hạ Giới",
		"primary_res": "Linh Thạch"
	}
]

@export var single_island_id: String = ""
@export var auto_spawn_entities: bool = false

var monster_scene: PackedScene = preload("res://combat/Monster3D.tscn")
var gather_scene: PackedScene = preload("res://world/GatherNode3D.tscn")
var tree_prop_scene: PackedScene = preload("res://assets_3d/co_tung.glb")
var bamboo_prop_scene: PackedScene = preload("res://assets_3d/linh_truc.glb")
var cactus_prop_scene: PackedScene = preload("res://assets_3d/xuong_rong_sa_mac.glb")
var desert_pillar_scene: PackedScene = preload("res://assets_3d/cot_da_sa_mac.glb")
var swamp_tree_scene: PackedScene = preload("res://assets_3d/cay_dam_lay.glb")
var swamp_mushroom_scene: PackedScene = preload("res://assets_3d/nam_dam_lay.glb")
var lantern_prop_scene: PackedScene = preload("res://assets_3d/tru_den.glb")
var rock_prop_scene: PackedScene = null
var herb_prop_scene: PackedScene = null

var _lava_zones_3d: Array[Vector3] = []
var _lava_tick_timer: float = 0.0
var _spirit_motes_3d: CPUParticles3D = null
var _spirit_motes_mat: StandardMaterial3D = null
var _day_night_timer: float = 0.0
var _is_night_3d: bool = false

func _ready() -> void:
	_generate_all_5_mega_islands()
	_setup_3d_atmosphere_and_spirit_particles()
	_snap_all_world_objects_to_surface.call_deferred()
	_sync_bi_canh_and_zone_rules.call_deferred()
	var sc_ready := get_tree().current_scene
	var init_island := single_island_id if not single_island_id.is_empty() else (BiCanhConfig.scene_path_to_island_id(sc_ready.scene_file_path) if sc_ready else "tien_thanh")
	GameSFX.set_zone_bgm_for_island(init_island, true)

func _sync_bi_canh_and_zone_rules() -> void:
	var sc := get_tree().current_scene
	if not sc:
		return
	var island_id := single_island_id if not single_island_id.is_empty() else BiCanhConfig.scene_path_to_island_id(sc.scene_file_path)
	GameSFX.set_zone_bgm_for_island(island_id, false)
	var portal = sc.get_node_or_null("CongDichChuyen3D")

	if island_id == "tien_thanh":
		# Thành Chính Tam Giới: Khóa cứng Hòa Bình (cấm PK) & gỡ bỏ hoàn toàn áp chế cảnh giới!
		Global.is_in_safe_zone = true
		Global.pk_mode_enabled = false
		Global.active_realm_suppression = ""
		for p in get_tree().get_nodes_in_group("player"):
			if p and p.has_method("recalculate_stats"):
				p.call("recalculate_stats")
		var net := get_node_or_null("/root/NetworkManager")
		if net and net.has_method("set_map_channel"):
			net.call("set_map_channel", BiCanhConfig.get_server_channel_id("tien_thanh", Global.current_bi_canh_realm))
		return

	if BiCanhConfig.is_bi_canh_island(island_id):
		# 12 Bí Cảnh: Áp dụng đúng Kênh Giới Vực đã chọn (Hạ / Thượng / Tiên Giới), bật áp chế Cao->Thấp & mở PK tự do
		var tier: String = Global.current_bi_canh_realm if BiCanhConfig.REALM_RULES.has(Global.current_bi_canh_realm) else "Hạ Giới"
		Global.is_in_safe_zone = false
		if portal and portal.has_method("apply_world_realm_tier"):
			portal.call("apply_world_realm_tier", tier, true)
		else:
			Global.active_realm_suppression = "" if tier == "Tiên Giới" else tier
			for m in get_tree().get_nodes_in_group("monster"):
				if m and m.has_method("apply_realm_tier"):
					m.call("apply_realm_tier", tier)
			_set_gather_nodes_tier(sc, tier)
			for p in get_tree().get_nodes_in_group("player"):
				if p and p.has_method("recalculate_stats"):
					p.call("recalculate_stats")
		return

	# Cấm Địa Boss Thế Giới (map_dao_boss): Khu PK ngoài 12 Bí Cảnh, chỉ xuất hiện 1 Boss Thế Giới định kỳ!
	Global.is_in_safe_zone = false
	Global.active_realm_suppression = ""
	# Dọn các Boss tĩnh cũ trong scene để nhường quyền quản lý 1 Boss định kỳ cho WorldBossManager
	var mob_group := sc.get_node_or_null("=== QUAI_VAT_5_DAO_VE_TINH ===")
	if mob_group:
		for ch in mob_group.get_children():
			if ch.name.begins_with("BossTheGioi_"):
				ch.queue_free()
	for p in get_tree().get_nodes_in_group("player"):
		if p and p.has_method("recalculate_stats"):
			p.call("recalculate_stats")
	var net_b := get_node_or_null("/root/NetworkManager")
	if net_b and net_b.has_method("set_map_channel"):
		net_b.call("set_map_channel", BiCanhConfig.get_server_channel_id(island_id, Global.current_bi_canh_realm))
	var wbm := get_node_or_null("/root/WorldBossManager")
	if wbm and wbm.has_method("on_boss_island_entered"):
		wbm.call_deferred("on_boss_island_entered")

static func get_realm_tier_for_player() -> String:
	var r_idx: int = Global.realm_index if "realm_index" in Global else 0
	if r_idx >= 10:
		return "Tiên Giới"
	elif r_idx >= 5:
		return "Thượng Giới"
	return "Hạ Giới"

func _auto_sync_realm_tier_from_player() -> void:
	var target_tier: String = get_realm_tier_for_player()
	var sc := get_tree().current_scene
	if not sc:
		return
	var portal = sc.get_node_or_null("CongDichChuyen3D")
	if portal and portal.has_method("apply_world_realm_tier"):
		portal.call("apply_world_realm_tier", target_tier, true)
	else:
		for m in get_tree().get_nodes_in_group("monster"):
			if m and m.has_method("apply_realm_tier"):
				m.call("apply_realm_tier", target_tier)
		_set_gather_nodes_tier(sc, target_tier)

func _set_gather_nodes_tier(node: Node, tier: String) -> void:
	if node is GatherNode3D:
		(node as GatherNode3D).realm_tier = tier
	for c in node.get_children():
		_set_gather_nodes_tier(c, tier)

func _enable_exact_walkable_trimesh_collisions() -> void:
	var sc := get_tree().current_scene
	if not sc:
		return
	for group_name in ["=== HE_THONG_DUONG_DA_6_DAO ===", "=== QUAN_DAO_VA_CAU_DA ==="]:
		var grp := sc.get_node_or_null(group_name)
		if grp:
			for child in grp.get_children():
				if child.name.begins_with("Dao") or child.name.begins_with("CauDa_") or child.name.begins_with("QuangTruong_") or child.name.begins_with("Road_") or child.name.begins_with("NgaTu_"):
					_add_trimesh_recursive(child)
	_snap_all_world_objects_to_surface.call_deferred()

func _snap_all_world_objects_to_surface() -> void:
	# Địa hình, công trình, NPC, quái, player trong test_world_3d.tscn đã được bake sẵn bằng
	# tools/snap_to_floor_bake.gd (tương đương Snap Object to Floor). Ở đây chỉ hít cảnh quan sinh tự động lúc chạy.
	await get_tree().physics_frame
	if not get_world_3d():
		return
	var space := get_world_3d().direct_space_state
	for eco_child in get_children():
		if eco_child.name.begins_with("MegaIsland_"):
			for prop in eco_child.get_children():
				if prop is Node3D and not prop.name.begins_with("CornerKing_") and not prop.name.begins_with("ExtraMob_"):
					_raycast_snap_node_to_ground(space, prop as Node3D, 0.0)

func _raycast_snap_node_to_ground(space: PhysicsDirectSpaceState3D, node: Node3D, extra_y: float = 0.0) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var origin := Vector3(node.global_position.x, 45.0, node.global_position.z)
	var target := Vector3(node.global_position.x, -45.0, node.global_position.z)
	var query := PhysicsRayQueryParameters3D.create(origin, target)
	query.collision_mask = 1
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return
	var ground_y: float = (hit["position"] as Vector3).y + extra_y
	var min_y: float = _get_world_min_y(node)
	if min_y < 9999.0:
		node.global_position.y += (ground_y - min_y)
	else:
		node.global_position.y = ground_y

func _get_world_min_y(node: Node) -> float:
	var min_y: float = 99999.0
	if node is VisualInstance3D and node is Node3D:
		var vi := node as VisualInstance3D
		var aabb: AABB = vi.get_aabb()
		var xf: Transform3D = (node as Node3D).global_transform
		for ix in [0, 1]:
			for iy in [0, 1]:
				for iz in [0, 1]:
					var corner := Vector3(
						aabb.position.x + aabb.size.x * ix,
						aabb.position.y + aabb.size.y * iy,
						aabb.position.z + aabb.size.z * iz
					)
					min_y = minf(min_y, (xf * corner).y)
	for c in node.get_children():
		min_y = minf(min_y, _get_world_min_y(c))
	return min_y

func _add_trimesh_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh and mi.get_child_count() == 0:
			mi.create_trimesh_collision()
	for c in node.get_children():
		_add_trimesh_recursive(c)

func _setup_3d_atmosphere_and_spirit_particles() -> void:
	_spirit_motes_3d = CPUParticles3D.new()
	_spirit_motes_3d.name = "SpiritAtmosphereParticles3D"
	_spirit_motes_3d.amount = 90
	_spirit_motes_3d.lifetime = 4.5
	_spirit_motes_3d.preprocess = 2.0
	_spirit_motes_3d.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_spirit_motes_3d.emission_box_extents = Vector3(26.0, 5.5, 26.0)
	_spirit_motes_3d.direction = Vector3(0.2, 1.0, 0.1)
	_spirit_motes_3d.spread = 35.0
	_spirit_motes_3d.gravity = Vector3(0.0, 0.35, 0.0)
	_spirit_motes_3d.initial_velocity_min = 0.4
	_spirit_motes_3d.initial_velocity_max = 1.1
	var sph := SphereMesh.new()
	sph.radius = 0.07
	sph.height = 0.14
	var m_mat := StandardMaterial3D.new()
	m_mat.albedo_color = Color(1.0, 0.92, 0.52, 0.85)
	m_mat.emission_enabled = true
	m_mat.emission = Color(1.0, 0.88, 0.42)
	m_mat.emission_energy_multiplier = 2.2
	m_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spirit_motes_mat = m_mat
	sph.material = m_mat
	_spirit_motes_3d.mesh = sph
	add_child(_spirit_motes_3d)
	if BiCanhConfig.is_bi_canh_island(single_island_id):
		apply_realm_spirit_motes(Global.current_bi_canh_realm)

func apply_realm_spirit_motes(realm_tier: String) -> void:
	if not is_instance_valid(_spirit_motes_mat):
		return
	var rule := BiCanhConfig.get_realm_rule(realm_tier)
	var m_col: Color = rule.get("mote_color", Color(1.0, 0.92, 0.52, 0.85))
	var m_em: Color = rule.get("mote_emission", Color(1.0, 0.88, 0.42, 1.0))
	_spirit_motes_mat.albedo_color = m_col
	_spirit_motes_mat.emission = m_em
	_spirit_motes_mat.emission_energy_multiplier = 2.6 if realm_tier == "Tiên Giới" else (2.4 if realm_tier == "Thượng Giới" else 2.0)

func _process(delta: float) -> void:
	GameSFX.tick_bgm_state(delta)
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node3D:
		var p3d := players[0] as Node3D
		if is_instance_valid(_spirit_motes_3d):
			_spirit_motes_3d.global_position = p3d.global_position + Vector3(0, 2.0, 0)
		_tick_lava_hazard_zones_3d(p3d, delta)
	_tick_day_night_atmosphere_3d(delta)

func _tick_lava_hazard_zones_3d(p3d: Node3D, delta: float) -> void:
	# Hồ Huyết Diễm Dung Nham trên Đại Đảo Boss Cực Bắc (tương đương lava_hazard_zone.gd 2D: bay Đằng Vân sẽ miễn nhiễm)
	if _lava_zones_3d.is_empty():
		return
	_lava_tick_timer += delta
	if _lava_tick_timer < 0.65:
		return
	_lava_tick_timer = 0.0
	if p3d.get("is_flying") == true:
		return
	for l_pos in _lava_zones_3d:
		if Vector2(p3d.global_position.x - l_pos.x, p3d.global_position.z - l_pos.z).length() <= 7.4:
			if p3d.has_method("take_damage"):
				p3d.call("take_damage", 16)
			if p3d.has_method("show_floating_text"):
				p3d.call("show_floating_text", p3d.global_position, "🔥 Huyết Trì Dung Nham! (Hãy Đằng Vân [V] để bay qua)", Color(1.0, 0.38, 0.18))
			break

func _tick_day_night_atmosphere_3d(delta: float) -> void:
	_day_night_timer += delta
	if _day_night_timer < 120.0:
		return
	_day_night_timer = 0.0
	_is_night_3d = not _is_night_3d
	var sc := get_tree().current_scene
	if sc:
		var sun := sc.get_node_or_null("SunLight") as DirectionalLight3D
		if sun:
			var target_e: float = 0.68 if _is_night_3d else 1.30
			var tw := create_tween()
			tw.tween_property(sun, "light_energy", target_e, 3.5)

func _generate_all_5_mega_islands() -> void:
	# Cả 6 đảo hiện đã dùng mô hình 3D hoàn chỉnh (.glb) và tự sắp xếp quái/mỏ trực tiếp trong Godot Editor
	if not auto_spawn_entities or single_island_id == "tien_thanh":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261126 # Cố định seed để bản đồ luôn đồng nhất và cân đối đẹp mắt

	for cfg in ISLAND_CONFIGS:
		if not single_island_id.is_empty() and str(cfg["id"]) != single_island_id:
			continue
		var island_holder := Node3D.new()
		island_holder.name = "MegaIsland_" + str(cfg["id"])
		island_holder.position = Vector3.ZERO if not single_island_id.is_empty() else cfg["center"]
		add_child(island_holder)

		if str(cfg["id"]) != "plains":
			_build_island_dirt_and_sand_roads(island_holder, cfg)
			_build_island_lakes_and_ponds(island_holder, cfg)
		if auto_spawn_entities and str(cfg["id"]) != "plains":
			_spawn_4_corner_boss_kings(island_holder, cfg)
			_spawn_abundant_minions(island_holder, cfg, rng)
			_spawn_abundant_gather_nodes(island_holder, cfg, rng)
		if str(cfg["id"]) != "plains":
			_spawn_dense_scenery_props(island_holder, cfg, rng)

func _build_island_dirt_and_sand_roads(holder: Node3D, cfg: Dictionary) -> void:
	var r: float = float(cfg["radius"])
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = cfg["road_color"]
	road_mat.roughness = 0.94

	var border_mat := StandardMaterial3D.new()
	border_mat.albedo_color = (cfg["road_color"] as Color).darkened(0.22)
	border_mat.roughness = 0.95

	# 1. Đường trục Bắc - Nam & Đông - Tây xuyên tâm đảo (mặt trên phẳng y = 0.005 để chân nhân vật không bị chìm)
	var ns_road := MeshInstance3D.new()
	var ns_box := BoxMesh.new()
	ns_box.size = Vector3(5.2, 0.05, r * 1.92)
	ns_road.mesh = ns_box
	ns_road.position = Vector3(0, -0.02, 0)
	ns_road.material_override = road_mat
	holder.add_child(ns_road)

	var ew_road := MeshInstance3D.new()
	var ew_box := BoxMesh.new()
	ew_box.size = Vector3(r * 1.92, 0.05, 5.2)
	ew_road.mesh = ew_box
	ew_road.position = Vector3(0, -0.02, 0)
	ew_road.material_override = road_mat
	holder.add_child(ew_road)

	# 2. 2 Con đường chéo chữ X nối thẳng từ trung tâm đảo ra 4 Sào Huyệt Boss Vương ở 4 góc
	for diag_angle in [PI * 0.25, -PI * 0.25]:
		var diag_road := MeshInstance3D.new()
		var d_box := BoxMesh.new()
		d_box.size = Vector3(3.8, 0.045, r * 1.98)
		diag_road.mesh = d_box
		diag_road.position = Vector3(0, -0.021, 0)
		diag_road.rotation.y = diag_angle
		diag_road.material_override = road_mat
		holder.add_child(diag_road)

	# 3. Đường Vành Đai Tuần Thú (Bán kính 34m) nối liền 4 góc Boss Vương với nhau
	var ring_road := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 32.0
	torus.outer_radius = 36.2
	torus.rings = 36
	torus.ring_segments = 12
	ring_road.mesh = torus
	ring_road.scale = Vector3(1.0, 0.03, 1.0)
	ring_road.position = Vector3(0, -0.018, 0)
	ring_road.material_override = border_mat
	holder.add_child(ring_road)

func _build_island_lakes_and_ponds(holder: Node3D, cfg: Dictionary) -> void:
	# Tạo 2 Hồ Nước Linh Tuyền / Ốc Đảo / Đầm Lầy ở 2 bên sườn đảo kèm đá ven hồ
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = cfg["water_color"]
	water_mat.metallic = 0.25
	water_mat.roughness = 0.12
	water_mat.emission_enabled = true
	water_mat.emission = (cfg["water_color"] as Color).darkened(0.35)
	water_mat.emission_energy_multiplier = 0.6

	var pond_offsets := [Vector3(-22.0, 0.03, 18.0), Vector3(22.0, 0.03, -18.0)]
	for p_off in pond_offsets:
		var pond := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 7.5
		cyl.bottom_radius = 7.8
		cyl.height = 0.06
		pond.mesh = cyl
		pond.position = p_off
		pond.material_override = water_mat
		holder.add_child(pond)
		if cfg["id"] == "boss":
			_lava_zones_3d.append((cfg["center"] as Vector3) + p_off)

		# Đá và trúc/cây quanh bờ hồ
		for k in range(5):
			var ang: float = float(k) * TAU / 5.0
			var edge_pos: Vector3 = p_off + Vector3(cos(ang) * 7.6, 0.0, sin(ang) * 7.6)
			if rock_prop_scene:
				var r_inst := rock_prop_scene.instantiate() as Node3D
				r_inst.position = edge_pos
				r_inst.scale = Vector3.ONE * 1.35
				r_inst.rotation.y = ang
				holder.add_child(r_inst)
			if k % 2 == 0 and bamboo_prop_scene and cfg["id"] != "desert":
				var b_inst := bamboo_prop_scene.instantiate() as Node3D
				b_inst.position = p_off + Vector3(cos(ang + 0.3) * 8.4, 0.0, sin(ang + 0.3) * 8.4)
				b_inst.scale = Vector3.ONE * 1.4
				holder.add_child(b_inst)

func _spawn_4_corner_boss_kings(holder: Node3D, cfg: Dictionary) -> void:
	var corner_dist: float = 36.0
	var corners := [
		Vector3(corner_dist, 0.0, corner_dist),   # Đông Nam
		Vector3(-corner_dist, 0.0, corner_dist),  # Tây Nam
		Vector3(corner_dist, 0.0, -corner_dist),  # Đông Bắc
		Vector3(-corner_dist, 0.0, -corner_dist)  # Tây Bắc
	]
	var titles: Array = cfg["king_titles"]

	var altar_mat := StandardMaterial3D.new()
	altar_mat.albedo_color = Color(0.22, 0.20, 0.26)
	altar_mat.roughness = 0.8

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.32, 0.18)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.28, 0.15)
	glow_mat.emission_energy_multiplier = 1.5

	for i in range(4):
		var c_pos: Vector3 = corners[i]
		# Bệ đá Huyết Đài trấn góc của Yêu Vương
		var altar := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 4.2
		cyl.bottom_radius = 4.8
		cyl.height = 0.24
		altar.mesh = cyl
		altar.position = c_pos + Vector3(0, 0.12, 0)
		altar.material_override = altar_mat
		holder.add_child(altar)

		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 3.85
		torus.outer_radius = 4.15
		ring.mesh = torus
		ring.position = c_pos + Vector3(0, 0.26, 0)
		ring.material_override = glow_mat
		holder.add_child(ring)

		# Triệu hồi Boss Vương Trấn Góc
		if monster_scene:
			var king := monster_scene.instantiate() as CharacterBody3D
			king.name = "CornerKing_%d" % (i + 1)
			king.position = c_pos + Vector3(0, 0.3, 0)
			king.scale = Vector3.ONE * 1.48
			king.set("monster_type", cfg["king_type"])
			king.set("is_corner_king", true)
			king.set("custom_title", titles[i])
			king.set("attack_range", 2.5)
			king.set("aggro_range", 16.0)
			king.set("move_speed", 3.9)
			holder.add_child(king)

func _spawn_abundant_minions(holder: Node3D, cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	if not monster_scene:
		return
	# Rải 18 quái nhỏ thêm trên mỗi đảo (cộng với 3 quái gốc trong scene = 21 quái nhỏ + 4 Boss Vương = 25 quái/đảo!)
	var spawn_rings := [
		{"r": 14.0, "count": 6},
		{"r": 26.0, "count": 6},
		{"r": 38.0, "count": 6}
	]
	var idx: int = 1
	for ring_cfg in spawn_rings:
		var rad: float = float(ring_cfg["r"])
		var cnt: int = int(ring_cfg["count"])
		for i in range(cnt):
			var ang: float = (float(i) + 0.5) * TAU / float(cnt) + rng.randf_range(-0.18, 0.18)
			var pos := Vector3(cos(ang) * rad, 0.1, sin(ang) * rad)
			# Tránh đặt đè vào đúng tâm 2 hồ nước
			if pos.distance_to(Vector3(-22.0, 0.0, 18.0)) < 8.5 or pos.distance_to(Vector3(22.0, 0.0, -18.0)) < 8.5:
				pos += Vector3(9.0, 0.0, 0.0)

			var mob := monster_scene.instantiate() as CharacterBody3D
			mob.name = "ExtraMob_%d" % idx
			mob.position = pos
			var sc: float = rng.randf_range(0.95, 1.15)
			mob.scale = Vector3.ONE * sc
			mob.set("monster_type", cfg["monster_type"])
			mob.set("move_speed", rng.randf_range(3.3, 3.8))
			holder.add_child(mob)
			idx += 1

func _spawn_abundant_gather_nodes(holder: Node3D, cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	if not gather_scene:
		return
	var res_types := ["Thảo Dược", "Khoáng Thạch", "Linh Thạch"]
	var primary: String = cfg["primary_res"]
	# Thêm 8 mỏ tài nguyên vòng ngoài trên mỗi đảo (cộng với 4 mỏ gốc = 12 mỏ/đảo)
	for i in range(8):
		var ang: float = float(i) * TAU / 8.0 + PI * 0.125
		var rad: float = 21.0 if (i % 2 == 0) else 41.0
		var pos := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var g_node := gather_scene.instantiate() as Node3D
		g_node.name = "ExtraGather_%d" % (i + 1)
		g_node.position = pos
		var chosen_res: String = primary if (i % 2 == 0) else res_types[i % res_types.size()]
		g_node.set("resource_type", chosen_res)
		g_node.set("realm_tier", cfg["default_tier"])
		g_node.set("model_scale", rng.randf_range(2.3, 2.7))
		holder.add_child(g_node)

func _spawn_dense_scenery_props(holder: Node3D, cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	var cluster_scene: PackedScene = null
	var c_path: String = cfg["cluster_glb"]
	if ResourceLoader.exists(c_path):
		cluster_scene = load(c_path) as PackedScene

	# 1. 12 Cụm sinh thái lớn (Cây cối / Đá sa thạch / Đầm lầy GLB) rải dọc theo vành đai đảo
	if cluster_scene:
		for i in range(12):
			var ang: float = float(i) * TAU / 12.0 + 0.15
			var rad: float = 44.0 if (i % 2 == 0) else 29.0
			# Chừa lối vào cầu đá và 4 góc Boss
			if abs(cos(ang)) > 0.94 or abs(sin(ang)) > 0.94:
				continue
			var c_inst := cluster_scene.instantiate() as Node3D
			c_inst.position = Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
			var s: float = rng.randf_range(5.2, 6.8)
			c_inst.scale = Vector3.ONE * s
			c_inst.rotation.y = rng.randf_range(0.0, TAU)
			holder.add_child(c_inst)
			_snap_to_ground(c_inst, 0.05)

	# 2. Đèn Đá Linh Khí dọc trục đường chính tạo chiều sâu & ánh sáng tiên cảnh
	_spawn_road_spirit_lanterns(holder, cfg)

	# 2. 22 Cây Tùng Cổ Thụ, Bụi Trúc Tiên, Cụm Đá Linh Khí & Hoa Linh Thảo
	for i in range(22):
		var ang: float = float(i) * TAU / 22.0 + rng.randf_range(-0.1, 0.1)
		var rad: float = rng.randf_range(12.0, 46.0)
		var pos := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		# Tránh nằm giữa mặt đường trục chính và mặt hồ
		if abs(pos.x) < 4.2 or abs(pos.z) < 4.2:
			continue
		if pos.distance_to(Vector3(-22.0, 0.0, 18.0)) < 8.2 or pos.distance_to(Vector3(22.0, 0.0, -18.0)) < 8.2:
			continue

		var prop_inst: Node3D = null
		var island_id: String = str(cfg["id"])
		if island_id == "plains" or island_id == "forest":
			# Đồng Bằng & Rừng Rậm dùng chung Cổ Tùng + Linh Trúc
			prop_inst = tree_prop_scene.instantiate() if (i % 2 == 0) else bamboo_prop_scene.instantiate()
		elif island_id == "desert":
			# Sa Mạc chỉ dùng Xương Rồng Sa Mạc + Cột Đá Sa Mạc
			prop_inst = cactus_prop_scene.instantiate() if (i % 2 == 0) else desert_pillar_scene.instantiate()
		else:
			# Đầm Lầy & Đảo Boss chỉ dùng Cây Đầm Lầy + Nấm Đầm Lầy
			prop_inst = swamp_tree_scene.instantiate() if (i % 2 == 0) else swamp_mushroom_scene.instantiate()

		if prop_inst:
			prop_inst.position = pos
			prop_inst.rotation.y = rng.randf_range(0.0, TAU)
			var sc: float = rng.randf_range(1.15, 1.75)
			prop_inst.scale = Vector3.ONE * sc
			holder.add_child(prop_inst)
			_snap_to_ground(prop_inst, 0.03)
			_add_solid_trunk_collider(prop_inst, 0.55, 3.2)

func _snap_to_ground(node: Node3D, sink_depth: float = 0.03) -> void:
	var min_y: float = _get_node_min_y(node)
	if min_y < 9999.0:
		node.position.y -= (min_y + sink_depth)

func _get_node_min_y(node: Node) -> float:
	var min_y: float = 99999.0
	if node is VisualInstance3D:
		var aabb: AABB = (node as VisualInstance3D).get_aabb()
		var scale_y: float = absf((node as Node3D).scale.y) if node is Node3D else 1.0
		var pos_y: float = (node as Node3D).position.y if node is Node3D else 0.0
		min_y = minf(min_y, pos_y + aabb.position.y * scale_y)
	for child in node.get_children():
		var c_min: float = _get_node_min_y(child)
		if c_min < 9999.0:
			var p_scale_y: float = absf((node as Node3D).scale.y) if node is Node3D else 1.0
			var p_pos_y: float = (node as Node3D).position.y if node is Node3D else 0.0
			min_y = minf(min_y, p_pos_y + c_min * p_scale_y)
	return min_y

func _add_solid_trunk_collider(prop: Node3D, radius: float = 0.55, height: float = 3.0) -> void:
	var sb := StaticBody3D.new()
	sb.name = "SolidPropBody"
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	col.shape = cyl
	col.position = Vector3(0, height * 0.5, 0)
	sb.add_child(col)
	prop.add_child(sb)

func _spawn_road_spirit_lanterns(holder: Node3D, _cfg: Dictionary) -> void:
	if not lantern_prop_scene:
		return
	var lantern_positions := [
		Vector3(3.4, 0.0, 14.0), Vector3(-3.4, 0.0, -14.0),
		Vector3(14.0, 0.0, -3.4), Vector3(-14.0, 0.0, 3.4),
		Vector3(3.4, 0.0, 30.0), Vector3(-3.4, 0.0, -30.0)
	]
	for l_pos in lantern_positions:
		var l_inst := lantern_prop_scene.instantiate() as Node3D
		l_inst.position = l_pos
		l_inst.scale = Vector3.ONE * 1.4
		holder.add_child(l_inst)
		_snap_to_ground(l_inst, 0.02)
		_add_solid_trunk_collider(l_inst, 0.45, 2.5)
