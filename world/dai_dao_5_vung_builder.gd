extends Node3D
class_name DaiDao5VungBuilder
## Dựng ĐẠI ĐẢO 5 VÙNG LIỀN MẠCH (440m x 440m) — Dùng chung cho 3 Map Tam Giới (Hạ / Thượng / Tiên Giới):
## - Lớp 1: Địa hình 5 hệ sinh thái có dải chuyển tiếp mềm (~24m) + PBR Anisotropic Shader
## - Lớp 2: Rải MultiMeshInstance3D chia ô 40m x 40m quản lý qua ZoneStreamManager (0 col cho cỏ/hoa/sậy/dây leo/dương xỉ/lá sen/vũng bùn/đá vụn/bụi khô/xương thú!)
## - Lớp 3: Mặt nước shader thống nhất Y = -0.85m chuyển màu tự động giữa Đồng Bằng / Ao Sen Rừng Rậm / Đầm Lầy
## - Bảo toàn nguyên vẹn 252 Quái (63/vùng: 59 thường + 4 Vương Thú 20x) + 132 Mỏ Tài Nguyên (33/vùng) + Khu Boss Thế Giới (0, +3.60, 0)!

@export_enum("Hạ Giới", "Thượng Giới", "Tiên Giới") var default_realm_tier: String = "Hạ Giới"

const HF_PATH := "res://assets_3d/dai_dao_5_vung/great_island_heightfield.json"
const TERRAIN_GLB := "res://assets_3d/dai_dao_5_vung/dai_dao_terrain.glb"
const WATER_GLB := "res://assets_3d/dai_dao_5_vung/dai_dao_water.glb"

const TEX_ALB := "res://assets_3d/dai_dao_5_vung/textures/great_island_albedo.png"
const TEX_NRM := "res://assets_3d/dai_dao_5_vung/textures/great_island_normal.png"
const TEX_ORM := "res://assets_3d/dai_dao_5_vung/textures/great_island_orm.png"
const TEX_BIO := "res://assets_3d/dai_dao_5_vung/textures/great_island_biomes.png"
const TEX_GRASS_ALB := "res://assets_3d/textures/grass_seamless_albedo.png"
const TEX_GRASS_NRM := "res://assets_3d/textures/grass_seamless_normal.png"
const TEX_GRASS_RGH := "res://assets_3d/textures/grass_seamless_roughness.png"

const TERRAIN_SHADER := "res://world/shaders/great_island_5biome_pbr.gdshader"
const WATER_SHADER := "res://world/shaders/water_great_island.gdshader"
const GRASS_SHADER := "res://world/shaders/plains_grass_3d.gdshader"
const BARRIER_SHADER := "res://world/shaders/sect_rainbow_barrier.gdshader"

const BARRIER_DOME_RADIUS: float = 458.0
const BARRIER_PLAYER_LIMIT: float = 450.0
const BARRIER_MAX_Y: float = 120.0

# Reuse Plains assets + low-profile 21-tri grass cluster + Forest/Swamp/Desert/Boss assets
const P_GRASS_LOW := "res://assets_3d/dao_dong_bang/grass_cluster_low.glb"
const P_GRASS := "res://assets_3d/dao_dong_bang/grass_tuft_a.glb"
const P_FLOWER := "res://assets_3d/dao_dong_bang/grass_wildflower_b.glb"
const P_ROCK_S := "res://assets_3d/dao_dong_bang/rock_shore_small.glb"
const P_BOULDER := "res://assets_3d/dao_dong_bang/rock_boulder_large.glb"
const P_TREE_S := "res://assets_3d/dao_dong_bang/tree_plains_small.glb"
const P_TREE_M := "res://assets_3d/dao_dong_bang/tree_plains_med.glb"
const P_TREE_H := "res://assets_3d/dao_dong_bang/tree_ancient_hero.glb"

const F_VINE := "res://assets_3d/dai_dao_5_vung/forest_vine.glb"
const F_FERN := "res://assets_3d/dai_dao_5_vung/forest_fern_bush.glb"
const F_TREE := "res://assets_3d/dai_dao_5_vung/forest_ancient_tree.glb"
const F_LOTUS := "res://assets_3d/dai_dao_5_vung/forest_lotus_cluster.glb"

const S_MUD := "res://assets_3d/dai_dao_5_vung/swamp_mud_puddle.glb"
const S_TREE := "res://assets_3d/dai_dao_5_vung/swamp_submerged_tree.glb"
const S_REED := "res://assets_3d/dai_dao_5_vung/swamp_reed_clump.glb"

const D_SCREE := "res://assets_3d/dai_dao_5_vung/desert_scree_pebbles.glb"
const D_BOULDER := "res://assets_3d/dai_dao_5_vung/desert_boulder_large.glb"
const D_SCRUB := "res://assets_3d/dai_dao_5_vung/desert_dry_scrub.glb"
const D_CACTUS := "res://assets_3d/dai_dao_5_vung/desert_cactus.glb"
const D_SKELETON := "res://assets_3d/dai_dao_5_vung/desert_beast_skeleton.glb"

const B_PILLAR := "res://assets_3d/dai_dao_5_vung/boss_obsidian_pillar.glb"

const MONSTER_SCENE := "res://combat/Monster3D.tscn"
const GATHER_SCRIPT := "res://world/gather_node_3d.gd"

const CHUNK_SIZE: float = 64.0

var _hf_grid: Array = []
var _hf_size: int = 0
var _world_half: float = 500.0
var _water_y: float = -0.85
var _boss_r: float = 32.0
var _forest_lotus_ponds: Array = [[-265.0, -110.0, 24.0, 20.0], [-115.0, -265.0, 24.0, 20.0], [-295.0, -215.0, 21.0, 18.0]]
var _stream_mgr: ZoneStreamManager = null
var _mesh_cache: Dictionary = {}
var _spawned_monster_count: int = 0
var _spawned_gather_count: int = 0
var _prop_instance_counts: Dictionary = {}
var _barrier_mat: ShaderMaterial = null
var _last_barrier_push_pos: Vector3 = Vector3(99999.0, 0.0, 99999.0)
var _player_ref: Node3D = null
var _barrier_warn_cd: float = 0.0


func _ready() -> void:
	# Đồng bộ giới vực của Map Đại Đảo vào Global ngay trước khi quái & portal khởi tạo!
	Global.current_bi_canh_realm = default_realm_tier
	Global.is_in_safe_zone = false
	Global.active_realm_suppression = "" if default_realm_tier == "Tiên Giới" else default_realm_tier

	_load_heightfield()
	_stream_mgr = ZoneStreamManager.new()
	_stream_mgr.name = "ZoneStreamManager"
	_stream_mgr.chunk_size = CHUNK_SIZE
	add_child(_stream_mgr)

	_build_layer1_terrain()
	_build_terrain_occluders()
	_build_layer3_water()
	_build_layer2_ecosystems()
	_build_zone_signposts()
	_build_rainbow_barrier_dome()
	_spawn_preserved_gameplay_entities()
	var pop_spawner := AmbientCultivatorSpawner.new()
	pop_spawner.name = "IslandLivingPopulation"
	add_child(pop_spawner)
	pop_spawner.setup_map_population(false)
	call_deferred("_apply_pending_spawn_and_ground_player")


func _physics_process(delta: float) -> void:
	if _barrier_warn_cd > 0.0:
		_barrier_warn_cd = maxf(0.0, _barrier_warn_cd - delta)
	if not is_instance_valid(_player_ref):
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node3D:
			_player_ref = players[0] as Node3D
	if not is_instance_valid(_player_ref):
		return

	var pos := _player_ref.global_position
	if _barrier_mat != null and pos.distance_squared_to(_last_barrier_push_pos) > 0.12:
		_last_barrier_push_pos = pos
		_barrier_mat.set_shader_parameter("player_world_pos", pos)

	# Ngăn tuyệt đối người chơi chạy/cưỡi thú/ngự kiếm bay vượt ra ngoài Vòm Kết Giới Đại Đảo!
	var center := Vector3(0.0, 0.0, 0.0)
	var offset := pos - center
	var dist_3d: float = offset.length()
	var dist_xz: float = Vector2(pos.x, pos.z).length()
	var clamped := false

	if dist_3d > BARRIER_PLAYER_LIMIT or dist_xz > BARRIER_PLAYER_LIMIT or pos.y > BARRIER_MAX_Y:
		var new_pos := pos
		if dist_3d > BARRIER_PLAYER_LIMIT:
			new_pos = center + offset.normalized() * BARRIER_PLAYER_LIMIT
		var new_xz := Vector2(new_pos.x, new_pos.z)
		if new_xz.length() > BARRIER_PLAYER_LIMIT:
			new_xz = new_xz.normalized() * BARRIER_PLAYER_LIMIT
			new_pos.x = new_xz.x
			new_pos.z = new_xz.y
		new_pos.y = minf(new_pos.y, BARRIER_MAX_Y)
		_player_ref.global_position = new_pos
		if _player_ref is CharacterBody3D:
			var cb := _player_ref as CharacterBody3D
			var outward := (new_pos - center).normalized()
			var out_spd: float = cb.velocity.dot(outward)
			if out_spd > 0.0:
				cb.velocity -= outward * out_spd
		clamped = true

	if clamped and _barrier_warn_cd <= 0.0:
		_barrier_warn_cd = 2.6
		if _player_ref.has_method("show_floating_text"):
			_player_ref.call(
				"show_floating_text",
				_player_ref.global_position + Vector3(0.0, 2.4, 0.0),
				_lt("BARRIER_ISLAND_WARN"),
				Color(0.76, 0.92, 1.0)
			)


func _build_rainbow_barrier_dome() -> void:
	var holder := Node3D.new()
	holder.name = "GreatIslandRainbowBarrierDome"
	add_child(holder)

	var dome_mi := MeshInstance3D.new()
	dome_mi.name = "BarrierVisualDome"
	var sph := SphereMesh.new()
	sph.radius = BARRIER_DOME_RADIUS
	sph.height = BARRIER_DOME_RADIUS * 2.0
	sph.radial_segments = 72
	sph.rings = 32
	dome_mi.mesh = sph
	dome_mi.position = Vector3(0.0, -2.0, 0.0)
	dome_mi.layers = 2 # Hiển thị trên camera chính, ẩn khỏi camera Minimap/FullMap (mask=1) để bản đồ sắc nét
	dome_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh: Shader = load(BARRIER_SHADER)
	if sh != null:
		_barrier_mat = ShaderMaterial.new()
		_barrier_mat.shader = sh
		_barrier_mat.set_shader_parameter("dome_radius", BARRIER_DOME_RADIUS)
		_barrier_mat.set_shader_parameter("base_opacity", 0.22)
		_barrier_mat.set_shader_parameter("flow_speed", 0.24)
		dome_mi.material_override = _barrier_mat
	holder.add_child(dome_mi)

	# Vỏ va chạm vật lý hình bán cầu ngăn người chơi đi bộ, cưỡi thú hoặc bay vượt biên đảo
	var faces := PackedVector3Array()
	var seg_a: int = 36
	var seg_el: int = 8
	var r_col: float = BARRIER_DOME_RADIUS - 2.0
	for ie in range(seg_el):
		var el0: float = lerpf(-0.04, PI * 0.48, float(ie) / float(seg_el))
		var el1: float = lerpf(-0.04, PI * 0.48, float(ie + 1) / float(seg_el))
		var y0: float = sin(el0) * r_col
		var r0: float = cos(el0) * r_col
		var y1: float = sin(el1) * r_col
		var r1: float = cos(el1) * r_col
		for ia in range(seg_a):
			var a0: float = float(ia) * TAU / float(seg_a)
			var a1: float = float(ia + 1) * TAU / float(seg_a)
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			faces.append(p00); faces.append(p11); faces.append(p10)
			faces.append(p00); faces.append(p01); faces.append(p11)

	var sb := StaticBody3D.new()
	sb.name = "BarrierDomeCollision"
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	cs.shape = shape
	sb.add_child(cs)
	holder.add_child(sb)


func _load_heightfield() -> void:
	if not FileAccess.file_exists(HF_PATH):
		push_error("DaiDao5VungBuilder: Missing %s" % HF_PATH)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(HF_PATH))
	if data is Dictionary:
		_world_half = float(data.get("world_half", 500.0))
		_water_y = float(data.get("water_level_y", -0.85))
		_boss_r = float(data.get("boss_arena_radius", 32.0))
		_hf_size = int(data.get("grid_size", 0))
		_hf_grid = data.get("heights", [])
		if data.has("forest_lotus_ponds") and data["forest_lotus_ponds"] is Array:
			_forest_lotus_ponds = data["forest_lotus_ponds"]


func sample_height(gx: float, gz: float) -> float:
	if _hf_size < 2 or _hf_grid.is_empty():
		return 0.0
	var u: float = clampf((gx + _world_half) / (2.0 * _world_half), 0.0, 1.0)
	var v: float = clampf((gz + _world_half) / (2.0 * _world_half), 0.0, 1.0)
	var fx: float = u * float(_hf_size - 1)
	var fz: float = v * float(_hf_size - 1)
	var x0: int = mini(int(fx), _hf_size - 2)
	var z0: int = mini(int(fz), _hf_size - 2)
	var tx: float = fx - float(x0)
	var tz: float = fz - float(z0)
	var h00: float = float(_hf_grid[z0 * _hf_size + x0])
	var h10: float = float(_hf_grid[z0 * _hf_size + (x0 + 1)])
	var h01: float = float(_hf_grid[(z0 + 1) * _hf_size + x0])
	var h11: float = float(_hf_grid[(z0 + 1) * _hf_size + (x0 + 1)])
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func _build_terrain_occluders() -> void:
	# Occlusion Culling (Godot 4.7 Mobile): chôn các BoxOccluder3D gọn nhẹ SÂU BÊN DƯỚI mặt địa hình đồi cao
	# & đài Boss trung tâm (top luôn thấp hơn mặt đất >= 1.0m) để cắt draw-call cây/đá/quái khuất sau đồi mà không bao giờ che nhầm!
	var occ_root := Node3D.new()
	occ_root.name = "TerrainOccluders"
	add_child(occ_root)

	# 1. Đài Boss Thế Giới trung tâm (0, +3.60, 0, R=32m)
	var boss_occ := OccluderInstance3D.new()
	boss_occ.name = "Occ_BossPlateau"
	var boss_box := BoxOccluder3D.new()
	boss_box.size = Vector3(38.0, 4.4, 38.0)
	boss_occ.occluder = boss_box
	boss_occ.position = Vector3(0.0, 0.2, 0.0) # Đỉnh hộp tại Y=+2.4m (thấp hơn mặt đài +3.6m 1.2m)
	occ_root.add_child(boss_occ)

	# 2. Quét địa hình các đồi/đụn cát/gò cao trên Đại Đảo (tối đa 28 occluder để Embree CPU < 0.15ms)
	if _hf_size < 2 or _hf_grid.is_empty():
		return
	var placed: int = 0
	var half_fp: float = 14.0
	var gx: float = -360.0
	while gx <= 360.0 and placed < 28:
		var gz: float = -360.0
		while gz <= 360.0 and placed < 28:
			if Vector2(gx, gz).length() > 54.0 and Vector2(gx, gz).length() < 410.0:
				var min_h: float = sample_height(gx, gz)
				for ox in [-half_fp, 0.0, half_fp]:
					for oz in [-half_fp, 0.0, half_fp]:
						min_h = minf(min_h, sample_height(gx + ox, gz + oz))
				if min_h >= 2.2:
					var top_y: float = min_h - 1.05
					var h_box: float = clampf(top_y + 3.0, 2.0, 12.0)
					var occ := OccluderInstance3D.new()
					occ.name = "Occ_Hill_%02d" % placed
					var b := BoxOccluder3D.new()
					b.size = Vector3(half_fp * 1.9, h_box, half_fp * 1.9)
					occ.occluder = b
					occ.position = Vector3(gx, top_y - h_box * 0.5, gz)
					occ_root.add_child(occ)
					placed += 1
			gz += 72.0
		gx += 72.0


func _get_mesh(path: String) -> Mesh:
	if _mesh_cache.has(path):
		return _mesh_cache[path]
	var ps: PackedScene = load(path)
	if ps == null:
		return null
	var inst: Node = ps.instantiate()
	var m := _find_mesh_recursive(inst)
	inst.free()
	_mesh_cache[path] = m
	return m


func _find_mesh_recursive(n: Node) -> Mesh:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		return (n as MeshInstance3D).mesh
	for c in n.get_children():
		var m := _find_mesh_recursive(c)
		if m != null:
			return m
	return null


func _is_mobile_client() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

func _make_grass_shader_mat(base_col: Color, tip_col: Color, with_flowers: bool = false) -> ShaderMaterial:
	var sh: Shader = load(GRASS_SHADER)
	if sh == null:
		return null
	var is_mob: bool = _is_mobile_client()
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var root_col := Color(base_col.r * 0.66, base_col.g * 0.66, base_col.b * 0.66)
	var warm_col := Color(minf(tip_col.r * 1.16, 0.56), minf(tip_col.g * 1.04, 0.56), tip_col.b * 0.94)
	sm.set_shader_parameter("root_color", root_col)
	sm.set_shader_parameter("mid_color", base_col)
	sm.set_shader_parameter("tip_color", tip_col)
	sm.set_shader_parameter("warm_tip_color", warm_col)
	sm.set_shader_parameter("enable_flowers", with_flowers)
	sm.set_shader_parameter("roughness_val", 0.93)
	sm.set_shader_parameter("fade_start", 13.0 if is_mob else 26.0)
	sm.set_shader_parameter("fade_end", 21.0 if is_mob else 40.0)
	return sm


func _sample_slope(x: float, z: float) -> float:
	var hx: float = absf(sample_height(x + 1.0, z) - sample_height(x - 1.0, z)) * 0.5
	var hz: float = absf(sample_height(x, z + 1.0) - sample_height(x, z - 1.0)) * 0.5
	return sqrt(hx * hx + hz * hz)


func _build_layer1_terrain() -> void:
	var m := _get_mesh(TERRAIN_GLB)
	if m == null:
		push_error("DaiDao5VungBuilder: Missing %s" % TERRAIN_GLB)
		return
	var mi := MeshInstance3D.new()
	mi.name = "DaiDaoTerrainMesh"
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh: Shader = load(TERRAIN_SHADER)
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("albedo_tex", load(TEX_ALB))
		sm.set_shader_parameter("normal_tex", load(TEX_NRM))
		sm.set_shader_parameter("orm_tex", load(TEX_ORM))
		sm.set_shader_parameter("biome_tex", load(TEX_BIO))
		if ResourceLoader.exists(TEX_GRASS_ALB):
			sm.set_shader_parameter("grass_albedo_tex", load(TEX_GRASS_ALB))
			sm.set_shader_parameter("grass_normal_tex", load(TEX_GRASS_NRM))
			sm.set_shader_parameter("grass_rough_tex", load(TEX_GRASS_RGH))
			sm.set_shader_parameter("use_seamless_grass", true)
		sm.set_shader_parameter("mobile_lite_mode", _is_mobile_client())
		sm.set_shader_parameter("water_level_y", _water_y)
		var tint := Vector3(1.0, 1.0, 1.0)
		if default_realm_tier == "Thượng Giới":
			tint = Vector3(0.95, 0.96, 1.05)
		elif default_realm_tier == "Tiên Giới":
			tint = Vector3(1.05, 1.01, 0.92)
		sm.set_shader_parameter("realm_tint", tint)
		mi.material_override = sm
	add_child(mi)

	var sb := StaticBody3D.new()
	sb.name = "DaiDaoTerrainCollision"
	var cs := CollisionShape3D.new()
	cs.shape = m.create_trimesh_shape()
	sb.add_child(cs)
	add_child(sb)


func _build_layer3_water() -> void:
	var wm := _get_mesh(WATER_GLB)
	if wm == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "DaiDaoWaterShader"
	mi.mesh = wm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh: Shader = load(WATER_SHADER)
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		mi.material_override = sm
	add_child(mi)


func _emit_chunked_multimesh(tag: String, glb_path: String, xforms: Array[Transform3D], is_fine: bool, cast_shadows: bool, mat_override: Material = null, col_type: String = "", col_radius: float = 0.0, col_height: float = 4.0, wind_sway: float = 0.0, wind_hang: bool = false) -> void:
	var mesh := _get_mesh(glb_path)
	if mesh == null or xforms.is_empty():
		return
	var is_mob: bool = _is_mobile_client()
	if wind_sway > 0.001 and mat_override == null:
		# PC: áp shader gió cắt lá; Mobile: tự động chuyển tán lá BLEND -> ALPHA_SCISSOR (Early-Z) chống tụt FPS khi đi qua tán cây!
		mesh = WorldAtmosphere.apply_tree_wind_to_mesh(mesh, wind_sway, 0.28, wind_sway * 0.22, wind_hang)
	var render_xforms: Array[Transform3D] = xforms
	if is_mob and is_fine and xforms.size() > 12:
		# Mobile FPS boost: giảm ~67% mật độ cụm cỏ/hoa/dương xỉ/sậy/bụi khô (vẫn giữ 100% va chạm cây & đá tảng!)
		render_xforms = []
		for idx in range(0, xforms.size(), 3):
			render_xforms.append(xforms[idx])
	var eff_cast_shadows: bool = cast_shadows and not is_mob
	_prop_instance_counts[tag] = render_xforms.size()

	# Bucket transforms into spatial chunks for smooth ZoneStreamManager culling
	var buckets: Dictionary = {}
	for xf in render_xforms:
		var cx: int = int(floor(xf.origin.x / CHUNK_SIZE))
		var cz: int = int(floor(xf.origin.z / CHUNK_SIZE))
		var key := Vector2i(cx, cz)
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(xf)

	var parent := Node3D.new()
	parent.name = "Layer2_%s" % tag
	add_child(parent)

	for key in buckets.keys():
		var arr: Array = buckets[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = arr.size()
		for i in range(arr.size()):
			mm.set_instance_transform(i, arr[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [tag, key.x, key.y]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if eff_cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_mob:
			mmi.visibility_range_end = 25.0 if is_fine else 56.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if mat_override != null:
			mmi.material_override = mat_override
		parent.add_child(mmi)

		var center_xz := Vector2((float(key.x) + 0.5) * CHUNK_SIZE, (float(key.y) + 0.5) * CHUNK_SIZE)
		_stream_mgr.register_chunk(mmi, center_xz, is_fine, arr.size())

	# Add ONLY essential solid colliders (tree trunks & large boulders — NEVER on grass/reeds/pebbles/skeletons!)
	if col_type == "trunk" and col_radius > 0.05:
		var sb := StaticBody3D.new()
		sb.name = "%s_TrunkColliders" % tag
		for xf in xforms:
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			var sc: float = xf.basis.get_scale().x
			cyl.radius = col_radius * sc
			cyl.height = col_height
			cs.shape = cyl
			cs.position = Vector3(xf.origin.x, xf.origin.y + col_height * 0.5, xf.origin.z)
			sb.add_child(cs)
		parent.add_child(sb)
	elif col_type == "boulder" and col_radius > 0.05:
		var sb := StaticBody3D.new()
		sb.name = "%s_BoulderColliders" % tag
		for xf in xforms:
			var cs := CollisionShape3D.new()
			var sph := SphereShape3D.new()
			sph.radius = col_radius * xf.basis.get_scale().x
			cs.shape = sph
			cs.position = Vector3(xf.origin.x, xf.origin.y + sph.radius * 0.55, xf.origin.z)
			sb.add_child(cs)
		parent.add_child(sb)


const GREAT_ISLAND_ROADS: Array = [
	[Vector2(0.0, 0.0), Vector2(-80.0, 80.0), Vector2(-195.0, 190.0), Vector2(-315.0, 295.0)],
	[Vector2(0.0, 0.0), Vector2(-80.0, -80.0), Vector2(-200.0, -195.0), Vector2(-315.0, -295.0)],
	[Vector2(0.0, 0.0), Vector2(80.0, -80.0), Vector2(200.0, -195.0), Vector2(315.0, -295.0)],
	[Vector2(0.0, 0.0), Vector2(80.0, 80.0), Vector2(200.0, 195.0), Vector2(315.0, 295.0)],
	[Vector2(-195.0, 190.0), Vector2(-215.0, 0.0), Vector2(-200.0, -195.0)],
	[Vector2(-200.0, -195.0), Vector2(0.0, -215.0), Vector2(200.0, -195.0)],
	[Vector2(200.0, -195.0), Vector2(215.0, 0.0), Vector2(200.0, 195.0)],
	[Vector2(200.0, 195.0), Vector2(0.0, 215.0), Vector2(-195.0, 190.0)],
	[Vector2(-315.0, 295.0), Vector2(-355.0, 0.0), Vector2(-315.0, -295.0)],
	[Vector2(-315.0, -295.0), Vector2(0.0, -355.0), Vector2(315.0, -295.0)],
	[Vector2(315.0, -295.0), Vector2(355.0, 0.0), Vector2(315.0, 295.0)],
	[Vector2(315.0, 295.0), Vector2(0.0, 355.0), Vector2(-315.0, 295.0)],
]


func _dist_sq_to_seg_2d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 < 0.0001:
		return p.distance_squared_to(a)
	var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_squared_to(a + ab * t)


func _is_clear_of_boss_and_roads(x: float, z: float, min_boss_r: float = 36.0, min_road_d: float = 6.2) -> bool:
	var r: float = sqrt(x * x + z * z)
	if r < min_boss_r or r > 416.0:
		return false
	# Loại trừ toàn bộ 4 đại lộ chéo + cả 2 vòng đường đất nội khu & vành ngoài trên Đại Đảo 1.000m x 1.000m!
	var p2 := Vector2(x, z)
	var min_d_sq: float = min_road_d * min_road_d
	for poly in GREAT_ISLAND_ROADS:
		var pts: Array = poly
		for i in range(pts.size() - 1):
			if _dist_sq_to_seg_2d(p2, pts[i], pts[i + 1]) < min_d_sq:
				return false
	# Giữ quang đãng quanh Truyền Tống Trận (-184, 184) và điểm hồi sinh người chơi (-195, 190)
	var dx_p: float = x + 184.0
	var dz_p: float = z - 184.0
	if dx_p * dx_p + dz_p * dz_p < 132.25: # R = 11.5m
		return false
	var dx_s: float = x + 195.0
	var dz_s: float = z - 190.0
	if dx_s * dx_s + dz_s * dz_s < 72.25: # R = 8.5m
		return false
	return true


func _make_organic_grass_xf(rng: RandomNumberGenerator, x: float, y: float, z: float, sc: float, h_mult: float, sink: float) -> Transform3D:
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	b = b.rotated(Vector3.RIGHT, rng.randf_range(-0.065, 0.065))
	b = b.rotated(Vector3.FORWARD, rng.randf_range(-0.065, 0.065))
	b = b.scaled_local(Vector3(sc, sc * h_mult, sc))
	return Transform3D(b, Vector3(x, y - sink, z))


func _build_layer2_ecosystems() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261209

	# ==========================================================================
	# 1. ĐỒNG BẰNG (Plains — SW: x < -14, z > 14, mở rộng ~148,000 m²)
	# ==========================================================================
	var p_grass_low: Array[Transform3D] = []
	var p_grass: Array[Transform3D] = []
	var p_flowers: Array[Transform3D] = []
	var p_rocks_s: Array[Transform3D] = []
	var p_boulders: Array[Transform3D] = []
	var p_trees_s: Array[Transform3D] = []
	var p_trees_m: Array[Transform3D] = []
	var p_trees_h: Array[Transform3D] = []
	var p_tree_centers: Array[Vector2] = []
	var p_boulder_centers: Array[Vector2] = []

	# Dựng đá & cây trước để cụm cỏ 3D mọc ôm tự nhiên quanh gốc cây/chân đá tảng và không đâm xuyên thân đá!
	for _i in range(280):
		var x: float = rng.randf_range(-410.0, -16.0)
		var z: float = rng.randf_range(16.0, 410.0)
		if not _is_clear_of_boss_and_roads(x, z, 38.0, 5.2):
			continue
		var y: float = sample_height(x, z)
		if y < _water_y - 0.25 or y > 1.35:
			continue
		var sc: float = rng.randf_range(0.68, 1.50)
		p_rocks_s.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 0.75, sc)), Vector3(x, y - 0.08, z)))

	for _i in range(68):
		var x: float = rng.randf_range(-400.0, -24.0)
		var z: float = rng.randf_range(24.0, 400.0)
		if not _is_clear_of_boss_and_roads(x, z, 42.0, 7.5):
			continue
		var y: float = sample_height(x, z)
		if y < _water_y + 0.45:
			continue
		var sc: float = rng.randf_range(0.88, 1.45)
		p_boulders.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 0.85, sc)), Vector3(x, y - 0.14, z)))
		p_boulder_centers.append(Vector2(x, z))

	for _i in range(280):
		var x: float = rng.randf_range(-405.0, -20.0)
		var z: float = rng.randf_range(20.0, 405.0)
		if not _is_clear_of_boss_and_roads(x, z, 42.0, 7.2):
			continue
		var y: float = sample_height(x, z)
		if y < _water_y + 0.55:
			continue
		var sc: float = rng.randf_range(0.88, 1.30)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(x, y - 0.08, z))
		var pick: float = rng.randf()
		if pick < 0.48:
			p_trees_s.append(xf)
		elif pick < 0.88:
			p_trees_m.append(xf)
		else:
			p_trees_h.append(xf)
		p_tree_centers.append(Vector2(x, z))

	var is_plains_grass_ok := func(gx: float, gz: float) -> bool:
		if gx > -14.0 or gz < 14.0:
			return false
		if not _is_clear_of_boss_and_roads(gx, gz, 37.5, 5.8):
			return false
		var y: float = sample_height(gx, gz)
		if y < _water_y + 0.42 or _sample_slope(gx, gz) > 0.32:
			return false
		return true

	# 1a. Cụm cỏ tự nhiên ôm chân đá tảng & gốc cây Đồng Bằng
	for bc in p_boulder_centers:
		var cnt_b: int = rng.randi_range(4, 6)
		for k in range(cnt_b):
			var a: float = float(k) * (TAU / float(cnt_b)) + rng.randf_range(-0.35, 0.35)
			var d: float = rng.randf_range(2.1, 4.3)
			var gx: float = bc.x + cos(a) * d
			var gz: float = bc.y + sin(a) * d
			if not is_plains_grass_ok.call(gx, gz):
				continue
			var y: float = sample_height(gx, gz)
			if k == 0:
				p_grass.append(_make_organic_grass_xf(rng, gx, y, gz, rng.randf_range(0.68, 1.02), rng.randf_range(0.84, 1.06), 0.025))
			else:
				p_grass_low.append(_make_organic_grass_xf(rng, gx, y, gz, rng.randf_range(0.80, 1.24), rng.randf_range(0.84, 1.10), 0.022))

	for tc in p_tree_centers:
		var cnt_t: int = rng.randi_range(4, 6)
		for k in range(cnt_t):
			var a: float = float(k) * (TAU / float(cnt_t)) + rng.randf_range(-0.35, 0.35)
			var d: float = rng.randf_range(1.45, 4.4)
			var gx: float = tc.x + cos(a) * d
			var gz: float = tc.y + sin(a) * d
			if not is_plains_grass_ok.call(gx, gz):
				continue
			var y: float = sample_height(gx, gz)
			if k == 0 and rng.randf() < 0.35:
				p_flowers.append(_make_organic_grass_xf(rng, gx, y, gz, rng.randf_range(0.66, 0.98), rng.randf_range(0.84, 1.04), 0.024))
			elif k < 2:
				p_grass.append(_make_organic_grass_xf(rng, gx, y, gz, rng.randf_range(0.66, 1.04), rng.randf_range(0.82, 1.06), 0.025))
			else:
				p_grass_low.append(_make_organic_grass_xf(rng, gx, y, gz, rng.randf_range(0.80, 1.26), rng.randf_range(0.84, 1.10), 0.022))

	# 1b. Các dải/cụm cỏ đồng bằng tự nhiên theo sóng địa hình (chừa khoảng thoáng tự nhiên giữa các dải, 0% chấm đều vô hồn!)
	for _c in range(960):
		var cx: float = rng.randf_range(-412.0, -16.0)
		var cz: float = rng.randf_range(16.0, 412.0)
		if not is_plains_grass_ok.call(cx, cz):
			continue
		# Sóng mật độ hữu cơ tạo thành các dải đồng cỏ xen kẽ khoảng thảm cỏ mượt thoáng
		var band_wave: float = sin(cx * 0.028 + cos(cz * 0.022) * 1.4) * 0.5 + 0.5
		if rng.randf() > lerpf(0.28, 0.95, band_wave):
			continue
		var is_fl_pocket: bool = rng.randf() < 0.22
		var clump_n: int = rng.randi_range(4, 6)
		for j in range(clump_n):
			var jr: float = 0.0 if j == 0 else rng.randf_range(0.55, 3.2)
			var ja: float = rng.randf() * TAU
			var gx: float = cx + cos(ja) * jr
			var gz: float = cz + sin(ja) * jr
			if not is_plains_grass_ok.call(gx, gz):
				continue
			var y: float = sample_height(gx, gz)
			if is_fl_pocket and j < 2:
				p_flowers.append(_make_organic_grass_xf(rng, gx, y, gz, rng.randf_range(0.66, 1.04), rng.randf_range(0.84, 1.06), 0.024))
			elif j == 0 or (j == 1 and rng.randf() < 0.55):
				p_grass.append(_make_organic_grass_xf(rng, gx, y, gz, rng.randf_range(0.66, 1.06), rng.randf_range(0.84, 1.08), 0.025))
			else:
				p_grass_low.append(_make_organic_grass_xf(rng, gx, y, gz, rng.randf_range(0.78, 1.24), rng.randf_range(0.82, 1.10), 0.022))

	var plains_grass_mat := _make_grass_shader_mat(Color(0.20, 0.35, 0.11), Color(0.32, 0.48, 0.17), false)
	var plains_flower_mat := _make_grass_shader_mat(Color(0.21, 0.36, 0.12), Color(0.33, 0.49, 0.18), true)
	_emit_chunked_multimesh("Plains_GrassLow", P_GRASS_LOW, p_grass_low, true, false, plains_grass_mat)
	_emit_chunked_multimesh("Plains_Grass", P_GRASS, p_grass, true, false, plains_grass_mat)
	_emit_chunked_multimesh("Plains_Wildflowers", P_FLOWER, p_flowers, true, false, plains_flower_mat)
	_emit_chunked_multimesh("Plains_ShoreRocks", P_ROCK_S, p_rocks_s, true, false)
	_emit_chunked_multimesh("Plains_Boulders", P_BOULDER, p_boulders, false, true, null, "boulder", 1.55)
	_emit_chunked_multimesh("Plains_TreesSmall", P_TREE_S, p_trees_s, false, true, null, "trunk", 0.45, 4.0, 0.20)
	_emit_chunked_multimesh("Plains_TreesMed", P_TREE_M, p_trees_m, false, true, null, "trunk", 0.58, 4.5, 0.24)
	_emit_chunked_multimesh("Plains_TreesHero", P_TREE_H, p_trees_h, false, true, null, "trunk", 0.78, 5.0, 0.28)

	# ==========================================================================
	# 2. RỪNG RẬM (Forest — NW: x < -14, z < -14, mở rộng ~145,000 m² + 3 Ao Sen)
	# ==========================================================================
	var f_grass_low: Array[Transform3D] = []
	var f_ferns: Array[Transform3D] = []
	var f_vines: Array[Transform3D] = []
	var f_trees: Array[Transform3D] = []
	var f_lotus: Array[Transform3D] = []
	var f_tree_centers: Array[Vector2] = []

	for _i in range(420):
		var x: float = rng.randf_range(-405.0, -20.0)
		var z: float = rng.randf_range(-405.0, -20.0)
		if not _is_clear_of_boss_and_roads(x, z, 42.0, 7.2):
			continue
		var y: float = sample_height(x, z)
		if y < _water_y + 0.50:
			continue
		var sc: float = rng.randf_range(0.85, 1.35)
		var ry: float = rng.randf() * TAU
		f_trees.append(Transform3D(Basis(Vector3.UP, ry).scaled(Vector3(sc, sc, sc)), Vector3(x, y - 0.12, z)))
		f_tree_centers.append(Vector2(x, z))
		for _v in range(2):
			var va: float = rng.randf() * TAU
			var vr: float = rng.randf_range(1.6, 3.2) * sc
			f_vines.append(Transform3D(Basis(Vector3.UP, va).scaled(Vector3(sc, sc, sc)), Vector3(x + cos(va) * vr, y + 3.2 * sc, z + sin(va) * vr)))

	var is_forest_floor_ok := func(gx: float, gz: float) -> bool:
		if gx > -14.0 or gz > -14.0:
			return false
		if not _is_clear_of_boss_and_roads(gx, gz, 37.5, 5.6):
			return false
		var y: float = sample_height(gx, gz)
		if y < _water_y + 0.40 or _sample_slope(gx, gz) > 0.34:
			return false
		return true

	# 2a. Khóm cỏ rừng & dương xỉ ôm tự nhiên quanh gốc cổ thụ Rừng Rậm
	for ftc in f_tree_centers:
		var cnt_ft: int = rng.randi_range(3, 5)
		for k in range(cnt_ft):
			var a: float = float(k) * (TAU / float(cnt_ft)) + rng.randf_range(-0.4, 0.4)
			var d: float = rng.randf_range(1.5, 4.4)
			var gx: float = ftc.x + cos(a) * d
			var gz: float = ftc.y + sin(a) * d
			if not is_forest_floor_ok.call(gx, gz):
				continue
			var y: float = sample_height(gx, gz)
			if k < 2:
				f_ferns.append(_make_organic_grass_xf(rng, gx, y, gz, rng.randf_range(0.84, 1.44), rng.randf_range(0.88, 1.12), 0.025))
			else:
				f_grass_low.append(_make_organic_grass_xf(rng, gx, y, gz, rng.randf_range(0.76, 1.20), rng.randf_range(0.82, 1.08), 0.022))

	# 2b. Cụm dương xỉ & cỏ rêu thấp xen kẽ trên nền rừng (tránh ngập 3 Ao Sen)
	for _c in range(620):
		var cx: float = rng.randf_range(-412.0, -16.0)
		var cz: float = rng.randf_range(-412.0, -16.0)
		if not is_forest_floor_ok.call(cx, cz):
			continue
		var clump_n: int = rng.randi_range(3, 5)
		for j in range(clump_n):
			var jr: float = 0.0 if j == 0 else rng.randf_range(0.55, 3.0)
			var ja: float = rng.randf() * TAU
			var gx: float = cx + cos(ja) * jr
			var gz: float = cz + sin(ja) * jr
			if not is_forest_floor_ok.call(gx, gz):
				continue
			var y: float = sample_height(gx, gz)
			if j < 2:
				f_ferns.append(_make_organic_grass_xf(rng, gx, y, gz, rng.randf_range(0.82, 1.46), rng.randf_range(0.86, 1.10), 0.025))
			else:
				f_grass_low.append(_make_organic_grass_xf(rng, gx, y, gz, rng.randf_range(0.78, 1.22), rng.randf_range(0.82, 1.08), 0.022))

	for lp in _forest_lotus_ponds:
		var px0: float = float(lp[0])
		var pz0: float = float(lp[1])
		var rx0: float = float(lp[2]) * 0.78
		var rz0: float = float(lp[3]) * 0.78
		for _k in range(62):
			var ang: float = rng.randf() * TAU
			var dist: float = sqrt(rng.randf())
			var gx: float = px0 + cos(ang) * dist * rx0
			var gz: float = pz0 + sin(ang) * dist * rz0
			if sample_height(gx, gz) < _water_y - 0.16:
				var sc: float = rng.randf_range(0.82, 1.55)
				f_lotus.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(gx, _water_y + 0.01, gz)))

	var forest_fern_mat := _make_grass_shader_mat(Color(0.11, 0.25, 0.10), Color(0.22, 0.39, 0.15), false)
	_emit_chunked_multimesh("Forest_GrassLow", P_GRASS_LOW, f_grass_low, true, false, forest_fern_mat)
	_emit_chunked_multimesh("Forest_Ferns", F_FERN, f_ferns, true, false, forest_fern_mat)
	_emit_chunked_multimesh("Forest_Vines", F_VINE, f_vines, true, false, null, "", 0.0, 4.0, 0.26, true)
	_emit_chunked_multimesh("Forest_Lotus", F_LOTUS, f_lotus, true, false)
	_emit_chunked_multimesh("Forest_AncientTrees", F_TREE, f_trees, false, true, null, "trunk", 0.72, 5.5, 0.26)

	# ==========================================================================
	# 3. ĐẦM LẦY (Swamp — NE: x > 14, z < -14, mở rộng ~146,000 m² + 8 Ao Hồ)
	# ==========================================================================
	var s_reeds: Array[Transform3D] = []
	var s_mud: Array[Transform3D] = []
	var s_trees: Array[Transform3D] = []

	for _i in range(3000):
		var x: float = rng.randf_range(14.0, 415.0)
		var z: float = rng.randf_range(-415.0, -14.0)
		if not _is_clear_of_boss_and_roads(x, z, 37.0, 4.8):
			continue
		var y: float = sample_height(x, z)
		if y < _water_y - 0.45 or y > 1.45:
			continue
		var sc: float = rng.randf_range(0.78, 1.45)
		s_reeds.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.25), sc)), Vector3(x, maxf(y, _water_y - 0.15) - 0.02, z)))

	for _i in range(420):
		var x: float = rng.randf_range(18.0, 405.0)
		var z: float = rng.randf_range(-405.0, -18.0)
		if not _is_clear_of_boss_and_roads(x, z, 39.0, 5.5):
			continue
		var y: float = sample_height(x, z)
		if y < _water_y + 0.12 or y > 0.90:
			continue
		var sc: float = rng.randf_range(0.85, 1.85)
		s_mud.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, 1.0, sc)), Vector3(x, y + 0.015, z)))

	for _i in range(380):
		var x: float = rng.randf_range(20.0, 405.0)
		var z: float = rng.randf_range(-405.0, -20.0)
		if not _is_clear_of_boss_and_roads(x, z, 42.0, 6.8):
			continue
		var y: float = sample_height(x, z)
		if y < _water_y - 0.95:
			continue
		var sc: float = rng.randf_range(0.88, 1.38)
		s_trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(x, maxf(y, _water_y - 0.25), z)))

	var swamp_reed_mat := _make_grass_shader_mat(Color(0.14, 0.22, 0.10), Color(0.32, 0.40, 0.18))
	_emit_chunked_multimesh("Swamp_Reeds", S_REED, s_reeds, true, false, swamp_reed_mat)
	_emit_chunked_multimesh("Swamp_MudPuddles", S_MUD, s_mud, true, false)
	_emit_chunked_multimesh("Swamp_SubmergedTrees", S_TREE, s_trees, false, true, null, "trunk", 0.58, 4.5, 0.22)

	# ==========================================================================
	# 4. SA MẠC (Desert — SE: x > 14, z > 14, mở rộng ~150,000 m²)
	# ==========================================================================
	var d_scree: Array[Transform3D] = []
	var d_scrub: Array[Transform3D] = []
	var d_boulders: Array[Transform3D] = []
	var d_cacti: Array[Transform3D] = []
	var d_skeletons: Array[Transform3D] = []

	for _i in range(1600):
		var x: float = rng.randf_range(14.0, 415.0)
		var z: float = rng.randf_range(14.0, 415.0)
		if not _is_clear_of_boss_and_roads(x, z, 37.0, 4.8):
			continue
		var y: float = sample_height(x, z)
		if y < _water_y + 0.45:
			continue
		var sc: float = rng.randf_range(0.75, 1.55)
		d_scree.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 0.85, sc)), Vector3(x, y - 0.02, z)))

	for _i in range(1950):
		var x: float = rng.randf_range(14.0, 415.0)
		var z: float = rng.randf_range(14.0, 415.0)
		if not _is_clear_of_boss_and_roads(x, z, 37.0, 4.8):
			continue
		var y: float = sample_height(x, z)
		if y < _water_y + 0.45:
			continue
		var sc: float = rng.randf_range(0.80, 1.48)
		d_scrub.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(x, y - 0.02, z)))

	for _i in range(118):
		var x: float = rng.randf_range(24.0, 405.0)
		var z: float = rng.randf_range(24.0, 405.0)
		if not _is_clear_of_boss_and_roads(x, z, 44.0, 7.8):
			continue
		var y: float = sample_height(x, z)
		if y < _water_y + 0.55:
			continue
		var sc: float = rng.randf_range(0.88, 1.65)
		d_boulders.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 0.9, sc)), Vector3(x, y - 0.18, z)))

	for _i in range(340):
		var x: float = rng.randf_range(20.0, 405.0)
		var z: float = rng.randf_range(20.0, 405.0)
		if not _is_clear_of_boss_and_roads(x, z, 42.0, 6.2):
			continue
		var y: float = sample_height(x, z)
		if y < _water_y + 0.55:
			continue
		var sc: float = rng.randf_range(0.78, 1.42)
		d_cacti.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(x, y - 0.05, z)))

	for _i in range(64):
		var x: float = rng.randf_range(32.0, 395.0)
		var z: float = rng.randf_range(32.0, 395.0)
		if not _is_clear_of_boss_and_roads(x, z, 46.0, 7.0):
			continue
		var y: float = sample_height(x, z)
		if y < _water_y + 0.55:
			continue
		var sc: float = rng.randf_range(0.95, 1.55)
		d_skeletons.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(x, y - 0.04, z)))

	var desert_scrub_mat := _make_grass_shader_mat(Color(0.38, 0.30, 0.16), Color(0.62, 0.52, 0.30))
	_emit_chunked_multimesh("Desert_ScreePebbles", D_SCREE, d_scree, true, false)
	_emit_chunked_multimesh("Desert_DryScrub", D_SCRUB, d_scrub, true, false, desert_scrub_mat)
	_emit_chunked_multimesh("Desert_Boulders", D_BOULDER, d_boulders, false, true, null, "boulder", 1.85)
	_emit_chunked_multimesh("Desert_Cacti", D_CACTUS, d_cacti, false, true, null, "trunk", 0.38, 3.0)
	_emit_chunked_multimesh("Desert_BeastSkeletons", D_SKELETON, d_skeletons, false, true)

	# ==========================================================================
	# 5. KHU BOSS THẾ GIỚI — GIỮ NGUYÊN R=32m (chỉ đặt 12 trụ rìa R=35.5m, lòng sân trống 100%!)
	# ==========================================================================
	var b_pillars: Array[Transform3D] = []
	for i in range(16):
		var deg: float = float(i) * (360.0 / 16.0)
		# Chừa rộng 4 lối vào chéo 45°, 135°, 225°, 315° nối 4 hệ sinh thái!
		var near_diag := false
		for d_ang in [45.0, 135.0, 225.0, 315.0]:
			if absf(fposmod(deg - d_ang + 180.0, 360.0) - 180.0) < 13.0:
				near_diag = true
		if near_diag:
			continue
		var rad: float = deg_to_rad(deg)
		var px: float = cos(rad) * 35.5
		var pz: float = sin(rad) * 35.5
		var py: float = sample_height(px, pz)
		var sc: float = 1.05 + (0.22 if i % 2 == 0 else 0.0)
		b_pillars.append(Transform3D(Basis(Vector3.UP, rad + PI).scaled(Vector3(sc, sc, sc)), Vector3(px, py - 0.15, pz)))
	_emit_chunked_multimesh("Boss_ObsidianPillars", B_PILLAR, b_pillars, false, true, null, "trunk", 0.95, 6.5)


var _zone_sign_entries: Array[Dictionary] = []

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

func _refresh_zone_signposts(_lang: String = "") -> void:
	var tier_loc: String = _ltx(default_realm_tier)
	for entry in _zone_sign_entries:
		var lbl := entry.get("label") as Label3D
		if is_instance_valid(lbl):
			lbl.text = _lt(str(entry.get("key", "")), [tier_loc])

func _build_zone_signposts() -> void:
	var tier_loc: String = _ltx(default_realm_tier)
	var signs: Array[Array] = [
		[Vector2(-195.0, 190.0), "SIGN_PLAINS", Color(0.55, 0.98, 0.55)],
		[Vector2(-200.0, -195.0), "SIGN_FOREST", Color(0.32, 0.92, 0.62)],
		[Vector2(200.0, -195.0), "SIGN_SWAMP", Color(0.68, 0.90, 0.45)],
		[Vector2(200.0, 195.0), "SIGN_DESERT", Color(1.0, 0.84, 0.42)],
		[Vector2(0.0, 0.0), "SIGN_BOSS_ALTAR", Color(1.0, 0.42, 0.35)],
	]
	var holder := Node3D.new()
	holder.name = "ZoneSignposts"
	add_child(holder)
	for s in signs:
		var v2: Vector2 = s[0]
		var skey: String = String(s[1])
		var lbl := Label3D.new()
		lbl.text = _lt(skey, [tier_loc])
		lbl.font_size = 52
		lbl.outline_size = 10
		lbl.modulate = s[2]
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(v2.x, sample_height(v2.x, v2.y) + 6.8, v2.y)
		holder.add_child(lbl)
		_zone_sign_entries.append({"label": lbl, "key": skey})
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed") and not loc.is_connected("language_changed", _refresh_zone_signposts):
		loc.connect("language_changed", _refresh_zone_signposts)


func _spawn_preserved_gameplay_entities() -> void:
	# Cân bằng mật độ trên mặt bằng 1.000m x 1.000m:
	# 448 Quái (4 vùng x 112 con: 104 quái thường + 8 Vương Thú 20x) & 240 Mỏ Tài Nguyên (4 vùng x 60 mỏ)!
	# (Ngưỡng sleep/ẩn quái PC = 48m giữ số quái hoạt động quanh người chơi luôn nhẹ mượt!)
	var m_root := Node3D.new()
	m_root.name = "=== QUAI_VAT_5_VUNG ==="
	add_child(m_root)

	var g_root := Node3D.new()
	g_root.name = "=== MO_KHAI_THAC_5_VUNG ==="
	add_child(g_root)

	var monster_ps: PackedScene = load(MONSTER_SCENE)
	var gather_scr: Script = load(GATHER_SCRIPT)
	if monster_ps == null:
		push_warning("DaiDao5VungBuilder: Missing %s" % MONSTER_SCENE)
		return

	var biomes: Array[Dictionary] = [
		{"id": "plains", "mtype": "Quái Đồng Bằng", "sx": -1.0, "sz": 1.0, "seed": 1101},
		{"id": "forest", "mtype": "Quái Rừng Rậm",  "sx": -1.0, "sz": -1.0, "seed": 2202},
		{"id": "swamp",  "mtype": "Quái Đầm Lầy",   "sx": 1.0,  "sz": -1.0, "seed": 3303},
		{"id": "desert", "mtype": "Quái Sa Mạc",    "sx": 1.0,  "sz": 1.0,  "seed": 4404},
	]
	var res_types: Array[String] = ["Linh Thạch", "Khoáng Thạch", "Thảo Dược"]

	for b in biomes:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(b["seed"])
		var sx: float = float(b["sx"])
		var sz: float = float(b["sz"])
		var mtype: String = String(b["mtype"])
		var bid: String = String(b["id"])

		# 8 Vương Thú 20x (Corner Kings) phân bổ đều từ bãi trung tâm tới vành ngoài mỗi vùng 145,000 m²
		var king_pts: Array[Vector2] = [
			Vector2(sx * 95.0, sz * 185.0),
			Vector2(sx * 185.0, sz * 95.0),
			Vector2(sx * 225.0, sz * 225.0),
			Vector2(sx * 115.0, sz * 320.0),
			Vector2(sx * 320.0, sz * 115.0),
			Vector2(sx * 290.0, sz * 285.0),
			Vector2(sx * 165.0, sz * 255.0),
			Vector2(sx * 255.0, sz * 165.0),
		]
		for k_idx in range(king_pts.size()):
			var kp: Vector2 = king_pts[k_idx]
			var ky: float = maxf(sample_height(kp.x, kp.y), _water_y + 0.12)
			var king := monster_ps.instantiate() as Node3D
			king.name = "King_%s_%d" % [bid, k_idx + 1]
			king.set("monster_type", mtype)
			king.set("realm_tier", default_realm_tier)
			king.set("is_corner_king", true)
			king.position = Vector3(kp.x, ky + 0.08, kp.y)
			m_root.add_child(king)
			_spawned_monster_count += 1

		# 104 Quái thường (Yêu Thú / Tà Tu tùy Giới Vực!) rải đều tự nhiên khắp vùng sinh thái mở rộng
		var spawned: int = 0
		var tries: int = 0
		while spawned < 104 and tries < 1400:
			tries += 1
			var x: float = sx * rng.randf_range(38.0, 385.0)
			var z: float = sz * rng.randf_range(38.0, 385.0)
			var r: float = sqrt(x * x + z * z)
			if r < 52.0 or r > 400.0:
				continue
			var y: float = sample_height(x, z)
			if y < _water_y + 0.15:
				continue
			var mob := monster_ps.instantiate() as Node3D
			mob.name = "Mob_%s_%03d" % [bid, spawned + 1]
			mob.set("monster_type", mtype)
			mob.set("realm_tier", default_realm_tier)
			mob.position = Vector3(x, y + 0.08, z)
			m_root.add_child(mob)
			spawned += 1
			_spawned_monster_count += 1

		# 60 Mỏ Tài Nguyên (20 Linh Thạch, 20 Khoáng Thạch, 20 Thảo Dược) trong mỗi vùng
		if gather_scr != null:
			var g_spawned: int = 0
			var g_tries: int = 0
			while g_spawned < 60 and g_tries < 900:
				g_tries += 1
				var x: float = sx * rng.randf_range(40.0, 385.0)
				var z: float = sz * rng.randf_range(40.0, 385.0)
				var r: float = sqrt(x * x + z * z)
				if r < 48.0 or r > 402.0:
					continue
				var y: float = sample_height(x, z)
				if y < _water_y + 0.25:
					continue
				# Tránh đặt mỏ tài nguyên trên vách núi quá dốc để đế đá bám chắc mặt đất, không hở mép lơ lửng
				var h_dx: float = absf(sample_height(x + 1.2, z) - y)
				var h_dz: float = absf(sample_height(x, z + 1.2) - y)
				if h_dx > 0.65 or h_dz > 0.65:
					continue
				var gn := StaticBody3D.new()
				gn.set_script(gather_scr)
				gn.name = "Gather_%s_%02d" % [bid, g_spawned + 1]
				gn.set("resource_type", res_types[g_spawned % 3])
				gn.set("realm_tier", default_realm_tier)
				gn.position = Vector3(x, y, z)
				gn.rotation.y = rng.randf() * TAU
				g_root.add_child(gn)
				g_spawned += 1
				_spawned_gather_count += 1


func _apply_pending_spawn_and_ground_player() -> void:
	var sc := get_tree().current_scene
	if sc == null:
		return
	var portal := sc.find_child("CongDichChuyen3D", true, false) as Node3D
	if portal != null:
		var pp := portal.global_position
		portal.global_position = Vector3(pp.x, sample_height(pp.x, pp.z) + 0.02, pp.z)
	var player := sc.find_child("Player3D", true, false) as Node3D
	if player == null:
		return
	var target_pos: Vector3 = player.global_position
	if Global.has_meta("pending_great_island_spawn"):
		var pv: Variant = Global.get_meta("pending_great_island_spawn")
		Global.remove_meta("pending_great_island_spawn")
		if pv is Vector3:
			target_pos = pv as Vector3
	target_pos.y = sample_height(target_pos.x, target_pos.z) + 0.15
	player.global_position = target_pos


func get_build_summary() -> Dictionary:
	return {
		"realm_tier": default_realm_tier,
		"monsters": _spawned_monster_count,
		"gather_nodes": _spawned_gather_count,
		"props": _prop_instance_counts,
		"stream_stats": _stream_mgr.get_stream_stats() if _stream_mgr else {},
	}
