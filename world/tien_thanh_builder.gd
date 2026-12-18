extends Node3D
## Dựng Đảo Thành Chính Mới (Tông Môn Tiên Thành Tam Giới):
## - Địa hình tách lớp + PBR shader fwidth() AA sắc nét (Y=-2.25..+6.50m, water=-1.20m)
## - Tường thành 16 cạnh (R=74m, H=5.20m) có đường tuần đạo rộng 4.6m & 4 cầu thang dốc mượt không kẹt mép
## - Đại Điện Chưởng Môn đặt tại đỉnh cao nhất đảo (0, +6.50, -49) với quy mô lớn nhất + bậc thang lớn
## - Quảng trường chính (0,0,0), Khu Ngồi Tu Luyện (-42,+0.25,+30), Khu Độ Kiếp (+42,+1.80,+30)
## - 2 Ao hồ cảnh quan (mặt nước shader Y=-1.20m), Cây Tiên Cổ Thụ, Đình Vọng Nguyệt & đèn đá (tắt col không cần thiết)

const HF_PATH := "res://assets_3d/tien_thanh/tien_thanh_heightfield.json"
const TERRAIN_GLB := "res://assets_3d/tien_thanh/tien_thanh_terrain.glb"
const WALL_GLB := "res://assets_3d/tien_thanh/tien_thanh_wall.glb"
const WALL_COL_GLB := "res://assets_3d/tien_thanh/tien_thanh_wall_col.glb"
const GRAND_STAIRS_GLB := "res://assets_3d/tien_thanh/tien_thanh_grand_stairs.glb"
const GRAND_STAIRS_COL_GLB := "res://assets_3d/tien_thanh/tien_thanh_grand_stairs_col.glb"
const WATER_GLB := "res://assets_3d/tien_thanh/tien_thanh_water.glb"

const FAIRY_TREE_GLB := "res://assets_3d/tien_thanh/fairy_ancient_tree.glb"
const PINE_GLB := "res://assets_3d/tien_thanh/ornamental_pine.glb"
const PAVILION_GLB := "res://assets_3d/tien_thanh/scenic_pavilion.glb"
const LANTERN_GLB := "res://assets_3d/tien_thanh/stone_lantern.glb"
const LOTUS_GLB := "res://assets_3d/tien_thanh/lotus_pond_cluster.glb"
const GRASS_TUFT_GLB := "res://assets_3d/dao_dong_bang/grass_tuft_a.glb"
const GRASS_LOW_GLB := "res://assets_3d/dao_dong_bang/grass_cluster_low.glb"
const WILDFLOWER_GLB := "res://assets_3d/dao_dong_bang/grass_wildflower_b.glb"
const ROCK_SMALL_GLB := "res://assets_3d/dao_dong_bang/rock_shore_small.glb"
const ROCK_BOULDER_GLB := "res://assets_3d/dao_dong_bang/rock_boulder_large.glb"

const TEX_ALB := "res://assets_3d/tien_thanh/textures/tien_thanh_albedo.png"
const TEX_NRM := "res://assets_3d/tien_thanh/textures/tien_thanh_normal.png"
const TEX_ORM := "res://assets_3d/tien_thanh/textures/tien_thanh_orm.png"
const TEX_GRASS_ALB := "res://assets_3d/textures/grass_seamless_albedo.png"
const TEX_GRASS_NRM := "res://assets_3d/textures/grass_seamless_normal.png"
const TEX_GRASS_RGH := "res://assets_3d/textures/grass_seamless_roughness.png"

const TERRAIN_SHADER := "res://world/shaders/tien_thanh_pbr.gdshader"
const WATER_SHADER := "res://world/shaders/water_great_island.gdshader"
const GRASS_SHADER := "res://world/shaders/plains_grass_3d.gdshader"
const BARRIER_SHADER := "res://world/shaders/sect_rainbow_barrier.gdshader"

const BARRIER_DOME_RADIUS: float = 101.0
const BARRIER_PLAYER_LIMIT: float = 98.0
const BARRIER_MAX_Y: float = 82.0

const BLD_DIR := "res://assets_3d/tien_thanh/buildings/"

var _hf_grid: Array = []
var _stone_grid: Array = []
var _hf_size: int = 0
var _world_half: float = 118.0
var _water_y: float = -1.20
var _barrier_mat: ShaderMaterial = null
var _last_barrier_push_pos: Vector3 = Vector3(99999.0, 0.0, 99999.0)
var _player_ref: Node3D = null
var _barrier_warn_cd: float = 0.0
var _localized_3d_labels: Array[Dictionary] = []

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

func _refresh_3d_labels(_lang: String = "") -> void:
	for entry in _localized_3d_labels:
		var lbl := entry.get("label") as Label3D
		if is_instance_valid(lbl):
			lbl.text = _ltx(str(entry.get("raw", "")))

## Danh sách 9 công trình Tông Môn đã tối ưu trên Blender 5.2 (Đại Điện Chưởng Môn lớn nhất & cao nhất đỉnh +6.50m!)
const SECT_BUILDINGS: Array[Dictionary] = [
	# 1. ĐẠI ĐIỆN CHƯỞNG MÔN — ĐỈNH CAO NHẤT ĐẢO (+6.50m) & QUY MÔ LỚN NHẤT!
	{"name": "Building_DaiDienTongMon", "file": "dai_dien_tong_mon_opt.glb", "pos": Vector3(0.0, 6.50, -49.0), "rot_y": 0.0, "scale": 1.15, "col_r": 9.2, "col_h": 11.0, "stair": [5.6, 6.70, 9.20, 1.56], "label": "ĐẠI ĐIỆN CHƯỞNG MÔN"},
	# 2-3. Cặp Lầu Cận Vệ Bắc Quảng Trường (Tàng Kinh Các & Đấu Giá Các)
	{"name": "Building_TangKinhCac", "file": "tang_kinh_cac_opt.glb", "pos": Vector3(-24.0, 0.0, -30.0), "rot_y": 0.45, "scale": 1.0, "col_r": 5.5, "col_h": 7.5, "stair": [2.7, 5.40, 7.25, 1.23], "label": "Tàng Kinh Các"},
	{"name": "Building_DauGiaCac", "file": "dau_gia_cac_opt.glb", "pos": Vector3(24.0, 0.0, -30.0), "rot_y": -0.45, "scale": 1.0, "col_r": 5.5, "col_h": 7.5, "stair": [3.8, 5.10, 7.00, 1.16], "label": "Đấu Giá Các"},
	# 4-5. Cánh Tây Quảng Trường (Đan Dược Điện & Thần Binh Các)
	{"name": "Building_DanDuocDien", "file": "dan_duoc_dien_opt.glb", "pos": Vector3(-34.0, 0.0, -14.0), "rot_y": 1.25, "scale": 1.0, "col_r": 5.6, "col_h": 7.5, "stair": [3.6, 3.90, 5.65, 1.06], "label": "Đan Dược Điện"},
	{"name": "Building_ThanBinhCac", "file": "than_binh_cac_opt.glb", "pos": Vector3(-36.0, 0.0, 4.0), "rot_y": 1.55, "scale": 1.0, "col_r": 5.4, "col_h": 7.5, "stair": [3.4, 4.00, 5.75, 1.06], "label": "Thần Binh Các"},
	# 6-7. Cánh Đông Quảng Trường (Trận Pháp Đài & Phường Thị)
	{"name": "Building_TranPhapDai", "file": "tran_phap_dai_opt.glb", "pos": Vector3(34.0, 0.0, -14.0), "rot_y": -1.25, "scale": 1.0, "col_r": 5.6, "col_h": 7.5, "stair": [3.0, 5.30, 7.15, 1.13], "label": "Trận Pháp Đài"},
	{"name": "Building_PhuongThiShop", "file": "phuong_thi_shop_opt.glb", "pos": Vector3(36.0, 0.0, 4.0), "rot_y": -1.55, "scale": 1.0, "col_r": 5.6, "col_h": 7.5, "stair": [4.4, 4.00, 5.60, 0.93], "label": "Phường Thị"},
	# 8-9. Cánh Nam Quảng Trường (Sảnh Treo Thưởng & Lôi Đài Arena)
	{"name": "Building_BountyOffice", "file": "bounty_office_opt.glb", "pos": Vector3(-20.0, 0.0, 40.0), "rot_y": 2.75, "scale": 1.0, "col_r": 5.4, "col_h": 7.5, "stair": [3.4, 3.70, 5.35, 0.99], "label": "Sảnh Treo Thưởng"},
	{"name": "Building_LoiDaiArena", "file": "loi_dai_arena_opt.glb", "pos": Vector3(22.0, 0.0, 40.0), "rot_y": -2.75 + PI, "scale": 1.08, "col_r": 0.0, "col_h": 0.0, "stair": [4.4, -7.20, -9.65, 1.16], "label": "Lôi Đài Tỷ Thí"},
]


func _ready() -> void:
	_load_heightfield()
	_build_layer1_terrain()
	_build_fortress_wall_and_stairs()
	_build_sect_buildings()
	_build_city_occluders()
	_build_meditation_and_tribulation_zones()
	_build_layer3_water()
	_build_scenic_props_and_flora()
	_build_rainbow_barrier_dome()
	var pop_spawner := AmbientCultivatorSpawner.new()
	pop_spawner.name = "CityLivingPopulation"
	add_child(pop_spawner)
	pop_spawner.setup_map_population(true)
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed"):
		loc.connect("language_changed", _refresh_3d_labels)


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

	# Ngăn tuyệt đối người chơi chạy/cưỡi thú/đằng vân bay vượt ra ngoài Vòm Kết Giới 7 Màu!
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
				_lt("BARRIER_CITY_WARN"),
				Color(0.76, 0.92, 1.0)
			)


func _build_rainbow_barrier_dome() -> void:
	var holder := Node3D.new()
	holder.name = "SectRainbowBarrierDome"
	add_child(holder)

	# 1. Vòm cầu kết giới 7 màu hào quang lưu chuyển mờ ảo (SphereMesh bán cầu R=101m úp xuống mặt biển)
	var dome_mi := MeshInstance3D.new()
	dome_mi.name = "BarrierVisualDome"
	var sph := SphereMesh.new()
	sph.radius = BARRIER_DOME_RADIUS
	sph.height = BARRIER_DOME_RADIUS * 2.0
	sph.radial_segments = 64
	sph.rings = 32
	dome_mi.mesh = sph
	dome_mi.position = Vector3(0.0, -2.0, 0.0)
	dome_mi.layers = 2 # Hiển thị trên camera chính (mask mặc định gồm layer 2), ẩn trên camera Minimap/FullMap (mask=1)
	dome_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh: Shader = load(BARRIER_SHADER)
	if sh != null:
		_barrier_mat = ShaderMaterial.new()
		_barrier_mat.shader = sh
		_barrier_mat.set_shader_parameter("dome_radius", BARRIER_DOME_RADIUS)
		_barrier_mat.set_shader_parameter("base_opacity", 0.24)
		_barrier_mat.set_shader_parameter("flow_speed", 0.28)
		dome_mi.material_override = _barrier_mat
	holder.add_child(dome_mi)

	# 2. Vỏ va chạm vật lý dạng vòm bán cầu (ngăn cả đi bộ, cưỡi thú & bay lên vòm!)
	var faces := PackedVector3Array()
	var seg_a: int = 32
	var seg_el: int = 8
	var r_col: float = BARRIER_DOME_RADIUS - 1.2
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
			# Mặt hướng vào trong tâm đảo để chặn người chơi bên trong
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
		push_error("TienThanhBuilder: Missing heightfield %s" % HF_PATH)
		return
	var txt := FileAccess.get_file_as_string(HF_PATH)
	var data: Variant = JSON.parse_string(txt)
	if data is Dictionary:
		_world_half = float(data.get("world_half", 108.0))
		_water_y = float(data.get("water_level_y", -1.20))
		_hf_size = int(data.get("grid_size", 0))
		_hf_grid = data.get("heights", [])
		_stone_grid = data.get("stone_mask", [])


func _sample_grid_bilinear(grid: Array, gx: float, gz: float) -> float:
	if _hf_size < 2 or grid.is_empty():
		return 0.0
	var u: float = clampf((gx + _world_half) / (2.0 * _world_half), 0.0, 1.0)
	var v: float = clampf((gz + _world_half) / (2.0 * _world_half), 0.0, 1.0)
	var fx: float = u * float(_hf_size - 1)
	var fz: float = v * float(_hf_size - 1)
	var x0: int = mini(int(fx), _hf_size - 2)
	var z0: int = mini(int(fz), _hf_size - 2)
	var tx: float = fx - float(x0)
	var tz: float = fz - float(z0)
	var h00: float = float(grid[z0 * _hf_size + x0])
	var h10: float = float(grid[z0 * _hf_size + (x0 + 1)])
	var h01: float = float(grid[(z0 + 1) * _hf_size + x0])
	var h11: float = float(grid[(z0 + 1) * _hf_size + (x0 + 1)])
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func sample_height(gx: float, gz: float) -> float:
	return _sample_grid_bilinear(_hf_grid, gx, gz)


func sample_stone_mask(gx: float, gz: float) -> float:
	return _sample_grid_bilinear(_stone_grid, gx, gz)


func sample_max_stone_mask(gx: float, gz: float, rad: float) -> float:
	var m: float = sample_stone_mask(gx, gz)
	if rad <= 0.05:
		return m
	m = maxf(m, sample_stone_mask(gx + rad, gz))
	m = maxf(m, sample_stone_mask(gx - rad, gz))
	m = maxf(m, sample_stone_mask(gx, gz + rad))
	m = maxf(m, sample_stone_mask(gx, gz - rad))
	return m


func sample_min_height_footprint(gx: float, gz: float, rad: float) -> float:
	var h: float = sample_height(gx, gz)
	if rad <= 0.05:
		return h
	h = minf(h, sample_height(gx + rad, gz))
	h = minf(h, sample_height(gx - rad, gz))
	h = minf(h, sample_height(gx, gz + rad))
	h = minf(h, sample_height(gx, gz - rad))
	return h


func sample_terrain_slope(gx: float, gz: float, span: float = 1.6) -> float:
	var half_s: float = maxf(0.4, span * 0.5)
	var hx: float = absf(sample_height(gx + half_s, gz) - sample_height(gx - half_s, gz)) / (2.0 * half_s)
	var hz: float = absf(sample_height(gx, gz + half_s) - sample_height(gx, gz - half_s)) / (2.0 * half_s)
	return sqrt(hx * hx + hz * hz)


func _extract_first_mesh(glb_path: String) -> Mesh:
	var ps: PackedScene = load(glb_path)
	if ps == null:
		return null
	var inst: Node = ps.instantiate()
	var found: Mesh = _find_mesh_recursive(inst)
	inst.free()
	return found


func _find_mesh_recursive(n: Node) -> Mesh:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		return (n as MeshInstance3D).mesh
	for c in n.get_children():
		var m := _find_mesh_recursive(c)
		if m != null:
			return m
	return null


func _add_trimesh_collision(parent: Node3D, mesh: Mesh, body_name: String) -> void:
	if mesh == null:
		return
	var sb := StaticBody3D.new()
	sb.name = body_name
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	sb.add_child(cs)
	parent.add_child(sb)


func _attach_recursive_trimesh_collision(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		var sb := StaticBody3D.new()
		sb.name = "ArenaTrimeshCol"
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		sb.add_child(cs)
		mi.add_child(sb)
	for c in n.get_children():
		_attach_recursive_trimesh_collision(c)


func _is_mobile_client() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

func _thin_for_mobile(arr: Array[Transform3D], step: int = 3) -> Array[Transform3D]:
	if not _is_mobile_client() or step <= 1 or arr.size() <= 4:
		return arr
	var out: Array[Transform3D] = []
	for i in range(0, arr.size(), step):
		out.append(arr[i])
	return out

func _build_layer1_terrain() -> void:
	var m := _extract_first_mesh(TERRAIN_GLB)
	if m == null:
		push_error("TienThanhBuilder: Missing %s" % TERRAIN_GLB)
		return
	var mi := MeshInstance3D.new()
	mi.name = "TienThanhTerrainMesh"
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh: Shader = load(TERRAIN_SHADER)
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("albedo_tex", load(TEX_ALB))
		sm.set_shader_parameter("normal_tex", load(TEX_NRM))
		sm.set_shader_parameter("orm_tex", load(TEX_ORM))
		if ResourceLoader.exists(TEX_GRASS_ALB):
			sm.set_shader_parameter("grass_albedo_tex", load(TEX_GRASS_ALB))
			sm.set_shader_parameter("grass_normal_tex", load(TEX_GRASS_NRM))
			sm.set_shader_parameter("grass_rough_tex", load(TEX_GRASS_RGH))
			sm.set_shader_parameter("use_seamless_grass", true)
		sm.set_shader_parameter("mobile_lite_mode", _is_mobile_client())
		sm.set_shader_parameter("world_half", _world_half)
		mi.material_override = sm
	add_child(mi)
	_add_trimesh_collision(self, m, "TerrainCollision")


func _build_fortress_wall_and_stairs() -> void:
	var group := Node3D.new()
	group.name = "FortressWallsAndStairs"
	add_child(group)

	# 1. Tường Thành 16 cạnh + 4 Lầu Canh + 4 Cầu Thang (hình ảnh)
	var wall_ps: PackedScene = load(WALL_GLB)
	if wall_ps != null:
		var w_vis := wall_ps.instantiate()
		w_vis.name = "CurtainWallVisual"
		_apply_wall_anti_shimmer(w_vis)
		group.add_child(w_vis)

	# 2. Collision siêu mượt riêng biệt cho đường tuần đạo & 4 mặt dốc cầu thang (không kẹt mép!)
	var wall_col_mesh := _extract_first_mesh(WALL_COL_GLB)
	_add_trimesh_collision(group, wall_col_mesh, "CurtainWallWalkableCollision")

	# 3. Bậc thang lớn lên Đỉnh Đại Điện Chưởng Môn (Y=0 -> +6.50m)
	var stairs_ps: PackedScene = load(GRAND_STAIRS_GLB)
	if stairs_ps != null:
		var s_vis := stairs_ps.instantiate()
		s_vis.name = "GrandSummitStairsVisual"
		_apply_wall_anti_shimmer(s_vis)
		group.add_child(s_vis)

	var stairs_col_mesh := _extract_first_mesh(GRAND_STAIRS_COL_GLB)
	_add_trimesh_collision(group, stairs_col_mesh, "GrandSummitStairsCollision")


func _build_city_occluders() -> void:
	# Occlusion Culling (Godot 4.7 Mobile): đặt các BoxOccluder3D gọn nhẹ nằm hoàn toàn BÊN TRONG
	# lõi công trình kín, đồi Đại Điện và tường thành 16 cạnh để GPU tự động lược bỏ vẽ vật thể khuất sau tường!
	var occ_root := Node3D.new()
	occ_root.name = "CityOccluders"
	add_child(occ_root)

	# 1. Lõi đặc của 8 công trình kín (trừ Lôi Đài lộ thiên col_r == 0)
	for cfg in SECT_BUILDINGS:
		var col_r: float = float(cfg.get("col_r", 0.0))
		var col_h: float = float(cfg.get("col_h", 0.0))
		if col_r < 2.0 or col_h < 3.0:
			continue
		var sc: float = float(cfg.get("scale", 1.0))
		var pos: Vector3 = cfg["pos"]
		var occ := OccluderInstance3D.new()
		occ.name = "Occ_" + String(cfg["name"])
		var box := BoxOccluder3D.new()
		box.size = Vector3(col_r * 1.15 * sc, col_h * 0.52 * sc, col_r * 1.15 * sc)
		occ.occluder = box
		occ.position = pos + Vector3(0.0, col_h * 0.34 * sc, 0.0)
		occ.rotation.y = float(cfg.get("rot_y", 0.0))
		occ_root.add_child(occ)

	# 2. Khối đất đặc nâng đỡ Đỉnh Đại Điện Chưởng Môn (Y = 0 -> +6.50m)
	var summit_occ := OccluderInstance3D.new()
	summit_occ.name = "Occ_SummitMound"
	var summit_box := BoxOccluder3D.new()
	summit_box.size = Vector3(24.0, 4.8, 18.0)
	summit_occ.occluder = summit_box
	summit_occ.position = Vector3(0.0, 2.8, -50.0)
	occ_root.add_child(summit_occ)

	# 3. 16 đoạn tường thành bao quanh (R=74m, H=5.20m) — thu nhỏ gọn bên trong lõi đá để không bao giờ che nhầm
	var wall_box := BoxOccluder3D.new()
	wall_box.size = Vector3(23.0, 3.4, 2.0)
	var seg_count: int = 16
	var wall_r: float = 74.0
	for i in range(seg_count):
		var mid_a: float = (float(i) + 0.5) * TAU / float(seg_count)
		var wx: float = cos(mid_a) * wall_r
		var wz: float = sin(mid_a) * wall_r
		var base_y: float = minf(sample_height(wx, wz), 0.2)
		var wocc := OccluderInstance3D.new()
		wocc.name = "Occ_Wall_%02d" % i
		wocc.occluder = wall_box
		wocc.position = Vector3(wx, base_y + 1.8, wz)
		wocc.rotation.y = -mid_a + PI * 0.5
		occ_root.add_child(wocc)


func _apply_wall_anti_shimmer(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var sc: int = mi.mesh.get_surface_count()
			for si in range(sc):
				var mat := mi.get_active_material(si)
				if mat is BaseMaterial3D:
					var dup := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					if dup.normal_enabled:
						dup.normal_scale = minf(dup.normal_scale, 0.42)
					mi.set_surface_override_material(si, dup)
	for c in node.get_children():
		_apply_wall_anti_shimmer(c)


func _build_sect_buildings() -> void:
	var bld_root := Node3D.new()
	bld_root.name = "SectBuildings"
	add_child(bld_root)

	for cfg in SECT_BUILDINGS:
		var path: String = BLD_DIR + String(cfg["file"])
		var ps: PackedScene = load(path)
		if ps == null:
			push_warning("TienThanhBuilder: Missing building %s" % path)
			continue
		var holder := Node3D.new()
		holder.name = String(cfg["name"])
		var pos: Vector3 = cfg["pos"]
		holder.position = pos
		holder.rotation.y = float(cfg["rot_y"])
		var sc: float = float(cfg["scale"])
		holder.scale = Vector3(sc, sc, sc)

		var inst := ps.instantiate()
		holder.add_child(inst)

		# Tối ưu FPS Mobile: gắn giới hạn tầm vẽ (frustum/distance culling) gọn nhẹ cho công trình ở xa
		var is_mob_bld: bool = _is_mobile_client()
		var b_name: String = String(cfg["name"])
		if is_mob_bld:
			var cull_dist: float = 115.0 if b_name == "Building_DaiDienTongMon" else 88.0
			_apply_mobile_building_cull(inst, cull_dist)

		# Va chạm Trimesh chính xác 1:1 theo hình khối toàn bộ 9 công trình + mặt dốc bậc thang êm:
		# Cho phép người chơi chạy thẳng lên cầu thang, đi dạo hiên nhà, bay đậu và ngồi tu luyện ngắm cảnh trên mọi mái nhà!
		_attach_recursive_trimesh_collision(inst)
		if cfg.has("stair") and cfg["stair"] is Array and (cfg["stair"] as Array).size() == 4:
			var st: Array = cfg["stair"]
			_add_smooth_stair_ramp_col(holder, float(st[0]), float(st[1]), float(st[2]), float(st[3]))
			if b_name == "Building_LoiDaiArena":
				# Thêm 2 mặt dốc mượt cho cầu thang 2 bên hông (+/-X) của Lôi Đài
				_add_smooth_side_stair_ramp_col(holder, 3.2, 7.20, 9.65, 1.16, 1.0)
				_add_smooth_side_stair_ramp_col(holder, 3.2, 7.20, 9.65, 1.16, -1.0)

		# Bảng tên điện các nhẹ nhàng phía trên đỉnh mái (khớp chiều cao 9 công trình kiến trúc mới)
		var lbl := Label3D.new()
		var raw_lbl: String = String(cfg["label"])
		lbl.text = _ltx(raw_lbl)
		_localized_3d_labels.append({"label": lbl, "raw": raw_lbl})
		lbl.font_size = 56 if b_name == "Building_DaiDienTongMon" else 42
		lbl.outline_size = 10
		lbl.modulate = Color(1.0, 0.91, 0.58) if b_name == "Building_DaiDienTongMon" else Color(0.88, 0.96, 1.0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = false
		var lbl_y: float = 11.2
		if b_name == "Building_DaiDienTongMon":
			lbl_y = 14.8
		elif b_name == "Building_TangKinhCac":
			lbl_y = 13.9
		elif b_name == "Building_DauGiaCac":
			lbl_y = 12.6
		elif b_name == "Building_LoiDaiArena":
			lbl_y = 7.4
		lbl.position = Vector3(0.0, lbl_y / sc, 0.0)
		holder.add_child(lbl)

		bld_root.add_child(holder)


func _apply_mobile_building_cull(node: Node, max_dist: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.visibility_range_end = max_dist
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	for c in node.get_children():
		_apply_mobile_building_cull(c, max_dist)


func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_disable_shadows_recursive(c)


func _add_smooth_stair_ramp_col(holder: Node3D, width: float, z_top: float, z_bot: float, height: float) -> void:
	# Tạo mặt dốc vô hình mượt (BoxShape3D nghiêng) phủ sát mép bậc thang giúp CharacterBody3D bước lên êm ái không vấp bậc!
	var dz: float = z_bot - z_top
	var run: float = absf(dz)
	if run < 0.2 or height < 0.1:
		return
	var slope_len: float = sqrt(run * run + height * height)
	var pitch: float = atan2(height, run) * (1.0 if dz > 0.0 else -1.0)
	var sb := StaticBody3D.new()
	sb.name = "SmoothStairRampCol"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 0.18, slope_len + 0.18)
	cs.shape = box
	cs.position = Vector3(0.0, height * 0.5 - 0.07, (z_top + z_bot) * 0.5)
	cs.rotation.x = pitch
	sb.add_child(cs)
	holder.add_child(sb)


func _add_smooth_side_stair_ramp_col(holder: Node3D, width: float, x_top: float, x_bot: float, height: float, sgn: float) -> void:
	var run: float = absf(x_bot - x_top)
	var slope_len: float = sqrt(run * run + height * height)
	var roll: float = atan2(height, run) * (-1.0 if sgn > 0.0 else 1.0)
	var sb := StaticBody3D.new()
	sb.name = "SmoothSideStairRampCol"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(slope_len + 0.18, 0.18, width)
	cs.shape = box
	cs.position = Vector3(sgn * (x_top + x_bot) * 0.5, height * 0.5 - 0.07, 0.0)
	cs.rotation.z = roll
	sb.add_child(cs)
	holder.add_child(sb)


func _build_meditation_and_tribulation_zones() -> void:
	var zones := Node3D.new()
	zones.name = "SpecialZones"
	add_child(zones)

	# 1. Khu Ngồi Tu Luyện yên tĩnh (-42, +0.25, +30) — 7 Bồ Đoàn linh khí tương thích động tác meditate!
	var med_root := Node3D.new()
	med_root.name = "MeditationSanctuary"
	med_root.position = Vector3(-42.0, 0.25, 30.0)
	zones.add_child(med_root)

	var mat_cushion := StandardMaterial3D.new()
	mat_cushion.albedo_color = Color(0.55, 0.24, 0.16)
	mat_cushion.roughness = 0.88
	var mat_aura := StandardMaterial3D.new()
	mat_aura.albedo_color = Color(0.32, 0.92, 0.80, 0.55)
	mat_aura.emission_enabled = true
	mat_aura.emission = Color(0.28, 0.95, 0.82)
	mat_aura.emission_energy_multiplier = 1.6
	mat_aura.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_aura.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var cushion_mesh := CylinderMesh.new()
	cushion_mesh.top_radius = 0.72
	cushion_mesh.bottom_radius = 0.80
	cushion_mesh.height = 0.14
	cushion_mesh.radial_segments = 16

	# 1 bồ đoàn trung tâm + 6 bồ đoàn vòng quanh (không collision để nhân vật bước vào ngồi meditate êm ái!)
	var spots: Array[Vector3] = [Vector3.ZERO]
	for i in range(6):
		var a: float = float(i) * TAU / 6.0
		spots.append(Vector3(cos(a) * 4.8, 0.0, sin(a) * 4.8))
	for sp in spots:
		var cm := MeshInstance3D.new()
		cm.mesh = cushion_mesh
		cm.material_override = mat_cushion
		cm.position = sp + Vector3(0.0, 0.07, 0.0)
		cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		med_root.add_child(cm)

	# Vòng tụ linh khí thanh tịnh (mesh mảnh không va chạm)
	var ring_m := TorusMesh.new()
	ring_m.inner_radius = 7.2
	ring_m.outer_radius = 7.42
	ring_m.rings = 32
	ring_m.ring_segments = 8
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ring_m
	ring_mi.material_override = mat_aura
	ring_mi.position.y = 0.05
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	med_root.add_child(ring_mi)

	var med_lbl := Label3D.new()
	med_lbl.text = _lt("BLD_TU_LINH_DAI")
	_localized_3d_labels.append({"label": med_lbl, "raw": "Tụ Linh Đài · Khu Ngồi Tu Luyện"})
	med_lbl.font_size = 40
	med_lbl.outline_size = 8
	med_lbl.modulate = Color(0.55, 1.0, 0.88)
	med_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	med_lbl.position = Vector3(0.0, 3.6, 0.0)
	med_root.add_child(med_lbl)

	# 2. Khu Độ Kiếp thoáng đãng (+42, +1.80, +30) — 4 Trụ Dẫn Lôi bao ngoài mép R=11.5m, tâm hoàn toàn trống trải cho LoiKiepDai3D!
	var trib_root := Node3D.new()
	trib_root.name = "TribulationTerraceDecor"
	trib_root.position = Vector3(42.0, 1.80, 30.0)
	zones.add_child(trib_root)

	var pillar_m := CylinderMesh.new()
	pillar_m.top_radius = 0.36
	pillar_m.bottom_radius = 0.52
	pillar_m.height = 4.6
	pillar_m.radial_segments = 8
	var mat_stone := StandardMaterial3D.new()
	mat_stone.albedo_color = Color(0.46, 0.49, 0.55)
	mat_stone.roughness = 0.86

	var orb_m := SphereMesh.new()
	orb_m.radius = 0.42
	orb_m.radial_segments = 12
	orb_m.rings = 8
	var mat_bolt := StandardMaterial3D.new()
	mat_bolt.albedo_color = Color(0.52, 0.82, 1.0)
	mat_bolt.emission_enabled = true
	mat_bolt.emission = Color(0.42, 0.78, 1.0)
	mat_bolt.emission_energy_multiplier = 2.4

	for i in range(4):
		var a: float = float(i) * TAU / 4.0 + PI * 0.25
		var p_pos := Vector3(cos(a) * 11.2, 0.0, sin(a) * 11.2)
		var pm := MeshInstance3D.new()
		pm.mesh = pillar_m
		pm.material_override = mat_stone
		pm.position = p_pos + Vector3(0.0, 2.3, 0.0)
		trib_root.add_child(pm)
		var om := MeshInstance3D.new()
		om.mesh = orb_m
		om.material_override = mat_bolt
		om.position = p_pos + Vector3(0.0, 4.95, 0.0)
		trib_root.add_child(om)


func _build_layer3_water() -> void:
	var wm := _extract_first_mesh(WATER_GLB)
	if wm == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "TienThanhWaterShader"
	mi.mesh = wm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh: Shader = load(WATER_SHADER)
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("plains_shallow", Color(0.18, 0.56, 0.60))
		sm.set_shader_parameter("plains_deep", Color(0.05, 0.22, 0.34))
		sm.set_shader_parameter("forest_shallow", Color(0.16, 0.48, 0.46))
		sm.set_shader_parameter("forest_deep", Color(0.06, 0.24, 0.28))
		sm.set_shader_parameter("foam_color", Color(0.86, 0.94, 0.96))
		mi.material_override = sm
	add_child(mi)


func _build_scenic_props_and_flora() -> void:
	var prop_root := Node3D.new()
	prop_root.name = "ScenicPropsAndFlora"
	add_child(prop_root)
	var is_mob: bool = _is_mobile_client()

	# Định nghĩa trước toàn bộ vùng cấm (9 Tòa Điện, 7 Đình, 8 NPC, Tường Thành & 4 Cầu Thang) để lọc cây 100% không bao giờ đâm vào công trình/tường!
	var pav_spots: Array[Array] = [
		[Vector3(-61.2, 0.0, 11.0), 0.0, 0.92],     # Tây Liên Trì (bờ phẳng khô ngoài mép ao!)
		[Vector3(61.2, 0.0, 11.0), PI, 0.92],       # Đông Ngọc Bích Trì (bờ phẳng khô ngoài mép ao!)
		[Vector3(-32.0, 0.0, -54.5), 0.6, 0.88],    # Bắc Tây Vọng Lâu (tránh đường vòng R=65.5m!)
		[Vector3(32.0, 0.0, -54.5), -0.6, 0.88],    # Bắc Đông Vọng Lâu
		# 3 Đình Vọng Hải ven bờ tròn vòng ngoài tường thành (ngắm biển & kết giới 7 màu!)
		[Vector3(-88.5, 0.0, 12.0), 0.1, 0.82],
		[Vector3(88.5, 0.0, 12.0), PI - 0.1, 0.82],
		[Vector3(0.0, 0.0, -88.5), -PI * 0.5, 0.84],
	]
	var pav_excl: Array[Vector2] = []
	for pv_cfg in pav_spots:
		var pv3: Vector3 = pv_cfg[0]
		pav_excl.append(Vector2(pv3.x, pv3.z))
	var npc_excl: Array[Vector2] = [
		Vector2(-26.5, -11.5), Vector2(-28.0, 4.0), Vector2(26.5, -11.5), Vector2(28.0, 4.0),
		Vector2(18.5, -23.5), Vector2(-18.5, -23.5), Vector2(-16.0, 31.5), Vector2(17.0, 31.5),
	]
	var bld_excl: Array[Array] = []
	var bld_tree_excl: Array[Array] = []
	for cfg in SECT_BUILDINGS:
		var bp: Vector3 = cfg["pos"]
		var bname: String = String(cfg["name"])
		var excl_r: float = 21.2 if bname == "Building_DaiDienTongMon" else (12.8 if bname == "Building_LoiDaiArena" else float(cfg["col_r"]) + 2.8)
		var tree_r: float = 18.8 if bname == "Building_DaiDienTongMon" else (14.5 if bname == "Building_LoiDaiArena" else float(cfg["col_r"]) + 5.8)
		bld_excl.append([Vector2(bp.x, bp.z), excl_r])
		bld_tree_excl.append([Vector2(bp.x, bp.z), tree_r])

	var is_valid_tree := func(tx: float, tz: float, allow_stone: bool, min_slope: float = 0.26) -> bool:
		var p2 := Vector2(tx, tz)
		var rad: float = p2.length()
		if rad < 23.0 or rad > 92.0:
			return false
		# Tuyệt đối không mọc đâm vào tường thành 16 cạnh (R_IN=71.7 .. R_OUT=76.3 + tán cây ~4.5m)
		if rad > 66.8 and rad < 80.8:
			return false
		# Tránh 4 cầu thang đá leo tường thành tại 4 góc chéo (45°, 135°, 225°, 315°, R = 52.5..72m)
		if rad > 52.5 and rad < 72.0:
			var deg: float = fposmod(rad_to_deg(atan2(tz, tx)), 360.0)
			for sd in [45.0, 135.0, 225.0, 315.0]:
				var diff: float = absf(fposmod(deg - float(sd) + 180.0, 360.0) - 180.0)
				if diff < 9.5:
					return false
		# Tránh 9 công trình Tông Môn (tính cả mái hiên & tán cây!)
		for bt in bld_tree_excl:
			if p2.distance_to(bt[0]) < float(bt[1]):
				return false
		# Tránh 7 Đình cảnh quan (tính cả mái đình & tán cây!)
		for pv in pav_excl:
			if p2.distance_to(pv) < 8.8:
				return false
		# Tránh Khu Ngồi Tu Luyện & Khu Độ Kiếp
		if p2.distance_to(Vector2(-42.0, 30.0)) < 12.2:
			return false
		if p2.distance_to(Vector2(42.0, 30.0)) < 14.0:
			return false
		# Tránh Bậc Thang Đại Điện, Đại Lộ Nam Môn & Trục Đông-Tây
		if absf(tx) < 9.2 and tz < -16.0 and tz > -39.0:
			return false
		if absf(tx) < 8.2 and tz > 18.0:
			return false
		if absf(tz) < 5.5 and absf(tx) < 68.0:
			return false
		var fh: float = sample_height(tx, tz)
		if fh < -0.15 or sample_terrain_slope(tx, tz, 2.0) > min_slope:
			return false
		if not allow_stone and sample_max_stone_mask(tx, tz, 1.6) > 0.14:
			return false
		return true

	# 1. Cây Tiên Cổ Thụ hoa đào tiên (đã rà soát tránh 100% 9 công trình, 7 đình, tường thành, đường lát đá, ao hồ & vách dốc!)
	var fairy_candidates: Array[Array] = [
		[Vector3(-30.0, 0.0, 22.0), 1.15, 0.4, false],
		[Vector3(-56.5, 0.0, 22.5), 1.22, 1.9, false],
		[Vector3(-52.0, 0.0, -4.5), 1.10, 3.1, false],
		[Vector3(30.0, 0.0, 22.0), 1.15, 2.2, false],
		[Vector3(56.5, 0.0, 22.5), 1.22, 0.8, false],
		[Vector3(52.0, 0.0, -4.5), 1.08, 4.4, false],
		# Cặp Cây Đào Tiên đối xứng 2 bên ngoài khuôn viên Đại Điện (đã dịch rộng ra khỏi mái hiên Đại Điện!)
		[Vector3(-20.2, 0.0, -52.0), 1.18, 1.1, true],
		[Vector3(20.2, 0.0, -52.0), 1.18, 3.8, true],
		[Vector3(-56.5, 0.0, 33.5), 1.12, 5.1, false],
		[Vector3(-32.5, 0.0, 52.5), 1.15, 2.7, false],
		[Vector3(34.5, 0.0, 52.5), 1.12, 0.3, false],
		# 12 Cây Đào Tiên Cổ Thụ rải sinh động quanh dải vườn cỏ ngoài tường thành (R ~ 87..90m, tránh đường vòng R=82m & 4 ao ngoài!)
		[Vector3(-24.0, 0.0, 86.5), 1.18, 0.9, false],
		[Vector3(24.0, 0.0, 86.5), 1.18, 2.5, false],
		[Vector3(-78.5, 0.0, 44.0), 1.14, 1.4, false],
		[Vector3(78.5, 0.0, 44.0), 1.14, 4.1, false],
		[Vector3(-88.5, 0.0, -14.0), 1.20, 3.3, false],
		[Vector3(88.5, 0.0, -14.0), 1.20, 0.6, false],
		[Vector3(-77.5, 0.0, -48.0), 1.16, 5.2, false],
		[Vector3(77.5, 0.0, -48.0), 1.16, 2.1, false],
		[Vector3(-28.0, 0.0, -86.5), 1.22, 1.8, false],
		[Vector3(28.0, 0.0, -86.5), 1.22, 4.7, false],
		[Vector3(-48.5, 0.0, 76.5), 1.10, 3.6, false],
		[Vector3(48.5, 0.0, 76.5), 1.10, 0.2, false],
	]
	var fairy_spots: Array[Array] = []
	for fc in fairy_candidates:
		var fp: Vector3 = fc[0]
		var allow_stone: bool = bool(fc[3])
		if not is_valid_tree.call(fp.x, fp.z, allow_stone, 0.26):
			continue
		fairy_spots.append(fc)

	var fairy_mesh := _extract_first_mesh(FAIRY_TREE_GLB)
	if fairy_mesh != null and not fairy_spots.is_empty():
		fairy_mesh = WorldAtmosphere.apply_tree_wind_to_mesh(fairy_mesh, 0.26, 0.30, 0.055, false)
		var mm_f := MultiMesh.new()
		mm_f.transform_format = MultiMesh.TRANSFORM_3D
		mm_f.mesh = fairy_mesh
		mm_f.instance_count = fairy_spots.size()
		for i in range(fairy_spots.size()):
			var p: Vector3 = fairy_spots[i][0]
			var sc: float = float(fairy_spots[i][1])
			var ry: float = float(fairy_spots[i][2])
			var py: float = sample_min_height_footprint(p.x, p.z, 0.90)
			var xf := Transform3D(Basis(Vector3.UP, ry).scaled(Vector3(sc, sc, sc)), Vector3(p.x, py - 0.30, p.z))
			mm_f.set_instance_transform(i, xf)
			# Trunk-only collider (R = 0.65m)
			var sb := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.65 * sc
			cyl.height = 4.5
			cs.shape = cyl
			cs.position = Vector3(p.x, py + 2.25, p.z)
			sb.add_child(cs)
			prop_root.add_child(sb)
		var mmi_f := MultiMeshInstance3D.new()
		mmi_f.name = "MM_FairyAncientTrees"
		mmi_f.multimesh = mm_f
		if is_mob:
			mmi_f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi_f.visibility_range_end = 78.0
		prop_root.add_child(mmi_f)

	# 2. Tùng Tiên cảnh quan trong thành & vòng ngoài tường thành (lọc cứng tránh tường thành, 9 điện, 7 đình, đường gạch đá & ao hồ!)
	var pine_mesh := _extract_first_mesh(PINE_GLB)
	if pine_mesh != null:
		pine_mesh = WorldAtmosphere.apply_tree_wind_to_mesh(pine_mesh, 0.20, 0.26, 0.045, false)
		var pine_candidates: Array[Vector3] = [
			Vector3(-48.5, 0.0, -30.5), Vector3(48.5, 0.0, -30.5),
			Vector3(-56.0, 0.0, -24.0), Vector3(56.0, 0.0, -24.0),
			Vector3(-52.5, 0.0, 39.0), Vector3(52.5, 0.0, 39.0),
			Vector3(-12.5, 0.0, 56.5), Vector3(12.5, 0.0, 56.5),
			Vector3(-42.5, 0.0, -49.0), Vector3(42.5, 0.0, -49.0),
			Vector3(-46.0, 0.0, -22.0), Vector3(46.0, 0.0, -22.0),
		]
		# Bổ sung Tùng Tiên rải quanh vành cỏ ngoài đường vòng (R = 88.5m, tránh 100% tường, 3 đình ngoài, đường vòng & trục Nam Môn)
		for k in range(22):
			var ang: float = float(k) * TAU / 22.0 + 0.14
			var rr: float = 89.2 if k % 2 == 0 else 86.8
			var px: float = cos(ang) * rr
			var pz: float = sin(ang) * rr
			if absf(px) < 9.5 and pz > 68.0:
				continue
			pine_candidates.append(Vector3(px, 0.0, pz))

		var pine_spots: Array[Vector3] = []
		for pc in pine_candidates:
			if not is_valid_tree.call(pc.x, pc.z, false, 0.24):
				continue
			# Không mọc chồng lên gốc Cây Đào Tiên
			var too_close_fairy := false
			for fs in fairy_spots:
				var fp3: Vector3 = fs[0]
				if Vector2(pc.x, pc.z).distance_to(Vector2(fp3.x, fp3.z)) < 5.0:
					too_close_fairy = true
					break
			if too_close_fairy:
				continue
			pine_spots.append(pc)

		if not pine_spots.is_empty():
			var mm_p := MultiMesh.new()
			mm_p.transform_format = MultiMesh.TRANSFORM_3D
			mm_p.mesh = pine_mesh
			mm_p.instance_count = pine_spots.size()
			for i in range(pine_spots.size()):
				var p: Vector3 = pine_spots[i]
				var py: float = sample_min_height_footprint(p.x, p.z, 0.80)
				var sc: float = 0.95 + float(i % 3) * 0.14
				mm_p.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(i) * 1.1).scaled(Vector3(sc, sc, sc)), Vector3(p.x, py - 0.26, p.z)))
			var mmi_p := MultiMeshInstance3D.new()
			mmi_p.name = "MM_OrnamentalPines"
			mmi_p.multimesh = mm_p
			if is_mob:
				mmi_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi_p.visibility_range_end = 74.0
			prop_root.add_child(mmi_p)

	# 3. Công trình phụ làm cảnh: 4 Đình Vọng Nguyệt nội thành + 3 Đình Vọng Hải vòng ngoài (đặt chuẩn nền phẳng khô, bệ cắm sâu -0.95m, 0 lơ lửng!)
	var pav_ps: PackedScene = load(PAVILION_GLB)
	if pav_ps != null:
		for i in range(pav_spots.size()):
			var inst := pav_ps.instantiate()
			inst.name = "ScenicPavilion_%d" % i
			var p: Vector3 = pav_spots[i][0]
			var py: float = sample_min_height_footprint(p.x, p.z, 2.0)
			inst.position = Vector3(p.x, py - 0.08, p.z)
			inst.rotation.y = float(pav_spots[i][1])
			var sc: float = float(pav_spots[i][2])
			inst.scale = Vector3(sc, sc, sc)
			if is_mob:
				_apply_mobile_building_cull(inst, 72.0)
				_disable_shadows_recursive(inst)
			_attach_recursive_trimesh_collision(inst)
			prop_root.add_child(inst)

	# 4. Đèn Đá Tiên Gia dọc đại lộ Quảng Trường + mép ngoài đường dạo vòng ngoài (MultiMesh, cắm gốc chắc chắn, 0 col)
	var lantern_mesh := _extract_first_mesh(LANTERN_GLB)
	if lantern_mesh != null:
		var l_pts: Array[Vector3] = []
		for z in [-15.0, -8.0, 8.0, 16.0, 26.0, 38.0, 50.0, 60.0, 80.0, 88.0]:
			l_pts.append(Vector3(-4.6, 0.0, z))
			l_pts.append(Vector3(4.6, 0.0, z))
		for i in range(12):
			var a: float = float(i) * TAU / 12.0 + 0.25
			l_pts.append(Vector3(cos(a) * 21.8, 0.0, sin(a) * 21.8))
		for i in range(16):
			var a2: float = float(i) * TAU / 16.0 + 0.18
			var lx: float = cos(a2) * 85.4
			var lz: float = sin(a2) * 85.4
			if sample_height(lx, lz) > -0.10 and sample_terrain_slope(lx, lz, 1.4) < 0.25:
				l_pts.append(Vector3(lx, 0.0, lz))
		var mm_l := MultiMesh.new()
		mm_l.transform_format = MultiMesh.TRANSFORM_3D
		mm_l.mesh = lantern_mesh
		mm_l.instance_count = l_pts.size()
		for i in range(l_pts.size()):
			var p: Vector3 = l_pts[i]
			var py: float = sample_min_height_footprint(p.x, p.z, 0.35)
			mm_l.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, py - 0.08, p.z)))
		var mmi_l := MultiMeshInstance3D.new()
		mmi_l.name = "MM_StoneLanterns"
		mmi_l.multimesh = mm_l
		mmi_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_mob:
			mmi_l.visibility_range_end = 48.0
		prop_root.add_child(mmi_l)

	# 5. Khóm Lá Sen & Hoa Sen rải tự nhiên trên mặt cả 2 ao nội thành & 4 ao cảnh quan vòng ngoài (Y = -1.19m, 0 col)
	var lotus_mesh := _extract_first_mesh(LOTUS_GLB)
	if lotus_mesh != null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 202612
		var lotus_xfs: Array[Transform3D] = []
		var all_ponds: Array[Array] = [
			[Vector2(-47.0, 11.0), 9.5, 28],
			[Vector2(47.0, 11.0), 9.5, 28],
			[Vector2(-61.0, -61.0), 5.6, 14],
			[Vector2(61.0, -61.0), 5.6, 14],
			[Vector2(-61.0, 61.0), 5.6, 14],
			[Vector2(61.0, 61.0), 5.6, 14],
		]
		for pcfg in all_ponds:
			var pond_c: Vector2 = pcfg[0]
			var prad: float = float(pcfg[1])
			var cnt: int = int(pcfg[2])
			for _k in range(cnt):
				var ang: float = rng.randf() * TAU
				var dist: float = sqrt(rng.randf()) * prad
				var gx: float = pond_c.x + cos(ang) * dist
				var gz: float = pond_c.y + sin(ang) * dist * 0.80
				if sample_height(gx, gz) < _water_y - 0.16:
					var sc: float = rng.randf_range(0.75, 1.35)
					lotus_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(gx, _water_y + 0.01, gz)))
		var mm_lo := MultiMesh.new()
		mm_lo.transform_format = MultiMesh.TRANSFORM_3D
		mm_lo.mesh = lotus_mesh
		mm_lo.instance_count = lotus_xfs.size()
		for i in range(lotus_xfs.size()):
			mm_lo.set_instance_transform(i, lotus_xfs[i])
		var mmi_lo := MultiMeshInstance3D.new()
		mmi_lo.name = "MM_PondLotus"
		mmi_lo.multimesh = mm_lo
		mmi_lo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_mob:
			mmi_lo.visibility_range_end = 46.0
		prop_root.add_child(mmi_lo)

	# 6. Đá kè ven 6 ao + đá cảnh dọc bờ biển tròn vòng ngoài (lọc tránh đường lát đá, tường thành & cắm chắc không lơ lửng!)
	var rock_s := _extract_first_mesh(ROCK_SMALL_GLB)
	if rock_s != null:
		var rng_r := RandomNumberGenerator.new()
		rng_r.seed = 8081
		var r_xfs: Array[Transform3D] = []
		var is_valid_rock := func(gx: float, gz: float) -> bool:
			var rad_r: float = Vector2(gx, gz).length()
			if rad_r > 69.2 and rad_r < 78.6:
				return false
			if sample_max_stone_mask(gx, gz, 0.9) > 0.14:
				return false
			for pv_cfg in pav_spots:
				var pv3: Vector3 = pv_cfg[0]
				if Vector2(gx, gz).distance_to(Vector2(pv3.x, pv3.z)) < 5.0:
					return false
			return true
		for pond_c in [Vector2(-47.0, 11.0), Vector2(47.0, 11.0)]:
			for i in range(22):
				var ang: float = float(i) * TAU / 22.0 + rng_r.randf_range(-0.1, 0.1)
				var gx: float = pond_c.x + cos(ang) * rng_r.randf_range(10.8, 12.6)
				var gz: float = pond_c.y + sin(ang) * rng_r.randf_range(8.2, 9.8)
				if not is_valid_rock.call(gx, gz):
					continue
				var py: float = sample_min_height_footprint(gx, gz, 0.65)
				var sc: float = rng_r.randf_range(0.7, 1.45)
				r_xfs.append(Transform3D(Basis(Vector3.UP, rng_r.randf() * TAU).scaled(Vector3(sc, sc * 0.72, sc)), Vector3(gx, py - 0.20, gz)))
		# Đá kè 4 ao vòng ngoài & đường bờ biển bo tròn (R ~ 93..96.5m)
		for op in [Vector2(-61.0, -61.0), Vector2(61.0, -61.0), Vector2(-61.0, 61.0), Vector2(61.0, 61.0)]:
			for i in range(10):
				var a: float = float(i) * TAU / 10.0 + rng_r.randf_range(-0.12, 0.12)
				var gx: float = op.x + cos(a) * rng_r.randf_range(6.4, 7.8)
				var gz: float = op.y + sin(a) * rng_r.randf_range(5.2, 6.4)
				if not is_valid_rock.call(gx, gz):
					continue
				var py: float = sample_min_height_footprint(gx, gz, 0.65)
				var sc: float = rng_r.randf_range(0.65, 1.35)
				r_xfs.append(Transform3D(Basis(Vector3.UP, rng_r.randf() * TAU).scaled(Vector3(sc, sc * 0.7, sc)), Vector3(gx, py - 0.18, gz)))
		for i in range(64):
			var a: float = float(i) * TAU / 64.0 + rng_r.randf_range(-0.04, 0.04)
			var rr: float = rng_r.randf_range(92.5, 96.2)
			var gx: float = cos(a) * rr
			var gz: float = sin(a) * rr
			if not is_valid_rock.call(gx, gz):
				continue
			var py: float = sample_min_height_footprint(gx, gz, 0.75)
			var sc: float = rng_r.randf_range(0.85, 1.85)
			r_xfs.append(Transform3D(Basis(Vector3.UP, rng_r.randf() * TAU).scaled(Vector3(sc, sc * 0.68, sc)), Vector3(gx, py - 0.24, gz)))
		var mm_rs := MultiMesh.new()
		mm_rs.transform_format = MultiMesh.TRANSFORM_3D
		mm_rs.mesh = rock_s
		mm_rs.instance_count = r_xfs.size()
		for i in range(r_xfs.size()):
			mm_rs.set_instance_transform(i, r_xfs[i])
		var mmi_rs := MultiMeshInstance3D.new()
		mmi_rs.name = "MM_ShoreAndPondRocks"
		mmi_rs.multimesh = mm_rs
		mmi_rs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_mob:
			mmi_rs.visibility_range_end = 56.0
		prop_root.add_child(mmi_rs)

	var boulder_m := _extract_first_mesh(ROCK_BOULDER_GLB)
	if boulder_m != null:
		var b_xfs: Array[Transform3D] = []
		for i in range(14):
			var a: float = float(i) * TAU / 14.0 + 0.22
			var rr: float = 92.4
			var gx: float = cos(a) * rr
			var gz: float = sin(a) * rr
			if absf(gx) < 10.0 and gz > 75.0:
				continue
			if sample_max_stone_mask(gx, gz, 1.4) > 0.14:
				continue
			var py: float = sample_min_height_footprint(gx, gz, 1.2)
			if py > -1.0:
				var sc: float = 0.72 + float(i % 3) * 0.22
				b_xfs.append(Transform3D(Basis(Vector3.UP, float(i) * 1.3).scaled(Vector3(sc, sc * 0.78, sc)), Vector3(gx, py - 0.34, gz)))
		if not b_xfs.is_empty():
			var mm_b := MultiMesh.new()
			mm_b.transform_format = MultiMesh.TRANSFORM_3D
			mm_b.mesh = boulder_m
			mm_b.instance_count = b_xfs.size()
			for i in range(b_xfs.size()):
				mm_b.set_instance_transform(i, b_xfs[i])
			var mmi_b := MultiMeshInstance3D.new()
			mmi_b.name = "MM_CoastalBoulders"
			mmi_b.multimesh = mm_b
			if is_mob:
				mmi_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi_b.visibility_range_end = 66.0
			prop_root.add_child(mmi_b)

	# 7. Thảm cỏ 3D thấp gọn nhẹ (grass_cluster_low 21 tris) + cỏ điểm nhấn + hoa dại bằng MultiMeshInstance3D (0 col, tắt shadow!)
	# Bố trí thành cụm/dải tự nhiên quanh gốc cây, bờ ao & vườn nội/ngoại thành — loại trừ tuyệt đối 9 tòa điện, Lôi Đài, 8 NPC, 7 Đình, đường lát đá & vách dốc!
	var grass_low_m := _extract_first_mesh(GRASS_LOW_GLB)
	var grass_m := _extract_first_mesh(GRASS_TUFT_GLB)
	var flower_m := _extract_first_mesh(WILDFLOWER_GLB)

	var is_valid_grass := func(gx: float, gz: float) -> bool:
		var p2 := Vector2(gx, gz)
		var rad: float = p2.length()
		if rad < 22.0 or rad > 92.4:
			return false # Tránh Quảng Trường trung tâm & mép biển ngoài
		if rad > 69.5 and rad < 78.8:
			return false # Tránh chân & nền tường thành 16 cạnh
		if p2.distance_to(Vector2(-42.0, 30.0)) < 14.5:
			return false # Tránh Khu Ngồi Tu Luyện
		if p2.distance_to(Vector2(42.0, 30.0)) < 15.5:
			return false # Tránh Khu Độ Kiếp
		if absf(gx) < 7.8 and gz < 0.0 and gz > -37.0:
			return false # Tránh bậc thang lớn lên Đại Điện
		if absf(gx) < 7.0 and gz > 18.0:
			return false # Tránh đại lộ lát đá Nam Môn
		if absf(gz) < 5.0 and absf(gx) < 69.5:
			return false # Tránh trục đường gạch đá Đông - Tây
		for be in bld_excl:
			if p2.distance_to(be[0]) < float(be[1]):
				return false # Tránh tuyệt đối 9 công trình Tông Môn & sàn Lôi Đài
		for np in npc_excl:
			if p2.distance_to(np) < 3.8:
				return false # Tránh 8 vị Đại Sư NPC quanh Quảng Trường
		for pv in pav_excl:
			if p2.distance_to(pv) < 6.8:
				return false # Tránh đâm xuyên 7 Đình cảnh quan
		for fs in fairy_spots:
			var fp: Vector3 = fs[0]
			if p2.distance_to(Vector2(fp.x, fp.z)) < 1.35:
				return false # Không mọc xuyên gốc Cây Tiên Cổ Thụ
		var py: float = sample_height(gx, gz)
		if py < -0.22:
			return false # Tránh ngập nước & mép bùn ướt quanh 6 ao hồ
		# LOẠI TRỪ TUYỆT ĐỐI mọi tuyến đường gạch đá (16 tuyến chính + 3 đường vòng R=36/65.5/82 + sân đá) bằng stone_mask chuẩn!
		if sample_max_stone_mask(gx, gz, 0.90) > 0.08:
			return false
		# Kiểm tra độ dốc mặt đất: tránh cỏ lơ lửng trên vách dốc bờ ao / sườn đồi Đại Điện
		if sample_terrain_slope(gx, gz, 1.6) > 0.26:
			return false
		return true

	if grass_low_m != null or grass_m != null:
		var rng_g := RandomNumberGenerator.new()
		rng_g.seed = 9095
		var g_low_xfs: Array[Transform3D] = []
		var g_xfs: Array[Transform3D] = []
		var fl_xfs: Array[Transform3D] = []

		var make_tuft_xf := func(gx: float, gz: float, py: float, sc: float, h_mult: float, y_sink: float) -> Transform3D:
			var b := Basis(Vector3.UP, rng_g.randf() * TAU)
			b = b.rotated(Vector3.RIGHT, rng_g.randf_range(-0.06, 0.06))
			b = b.rotated(Vector3.FORWARD, rng_g.randf_range(-0.06, 0.06))
			b = b.scaled_local(Vector3(sc, sc * h_mult, sc))
			return Transform3D(b, Vector3(gx, py - y_sink, gz))

		# 7a. Vòng cỏ thấp tự nhiên ôm quanh gốc 23 Cây Tiên Cổ Thụ (1-2 khóm vừa + 6-7 khóm thấp tạo tầng)
		for fs in fairy_spots:
			var fp: Vector3 = fs[0]
			var ring_cnt: int = rng_g.randi_range(7, 9)
			for k in range(ring_cnt):
				var a: float = float(k) * (TAU / float(ring_cnt)) + rng_g.randf_range(-0.32, 0.32)
				var d: float = rng_g.randf_range(1.65, 4.4)
				var gx: float = fp.x + cos(a) * d
				var gz: float = fp.z + sin(a) * d
				if not is_valid_grass.call(gx, gz):
					continue
				var py: float = sample_height(gx, gz)
				if k < 2 and grass_m != null:
					g_xfs.append(make_tuft_xf.call(gx, gz, py, rng_g.randf_range(0.64, 0.92), rng_g.randf_range(0.80, 1.02), 0.025))
				elif grass_low_m != null:
					g_low_xfs.append(make_tuft_xf.call(gx, gz, py, rng_g.randf_range(0.82, 1.24), rng_g.randf_range(0.84, 1.10), 0.022))

		# 7b. Dải cỏ & hoa điểm xuyết dọc bờ cỏ xanh quanh 6 Ao Hồ cảnh quan (ngoài vòng đá kè)
		var pond_borders: Array[Array] = [
			[Vector2(-47.0, 11.0), 12.6, 10.2, 22],
			[Vector2(47.0, 11.0), 12.6, 10.2, 22],
			[Vector2(-61.0, -61.0), 8.0, 6.8, 12],
			[Vector2(61.0, -61.0), 8.0, 6.8, 12],
			[Vector2(-61.0, 61.0), 8.0, 6.8, 12],
			[Vector2(61.0, 61.0), 8.0, 6.8, 12],
		]
		for pb in pond_borders:
			var pc: Vector2 = pb[0]
			var rx: float = float(pb[1])
			var rz: float = float(pb[2])
			var pcnt: int = int(pb[3])
			for k in range(pcnt):
				var a: float = float(k) * (TAU / float(pcnt)) + rng_g.randf_range(-0.20, 0.20)
				var jitter: float = rng_g.randf_range(0.95, 1.22)
				var gx: float = pc.x + cos(a) * rx * jitter
				var gz: float = pc.y + sin(a) * rz * jitter
				if not is_valid_grass.call(gx, gz):
					continue
				var py: float = sample_height(gx, gz)
				var pk: float = rng_g.randf()
				if pk < 0.62 and grass_low_m != null:
					g_low_xfs.append(make_tuft_xf.call(gx, gz, py, rng_g.randf_range(0.84, 1.26), rng_g.randf_range(0.84, 1.12), 0.022))
				elif pk < 0.84 and grass_m != null:
					g_xfs.append(make_tuft_xf.call(gx, gz, py, rng_g.randf_range(0.64, 0.96), rng_g.randf_range(0.82, 1.04), 0.025))
				elif flower_m != null:
					fl_xfs.append(make_tuft_xf.call(gx, gz, py, rng_g.randf_range(0.66, 0.98), rng_g.randf_range(0.84, 1.04), 0.024))

		# 7c. Mọc thành cụm/dải tự nhiên trên thảm vườn nội thành & vành công viên tròn ngoài tường (không rải chấm đều!)
		for _c in range(360):
			var c_ang: float = rng_g.randf() * TAU
			var c_rad: float = sqrt(rng_g.randf()) * 91.5
			var cx: float = cos(c_ang) * c_rad
			var cz: float = sin(c_ang) * c_rad
			if not is_valid_grass.call(cx, cz):
				continue
			var is_flower_patch: bool = rng_g.randf() < 0.24
			var clump_size: int = rng_g.randi_range(4, 7)
			for j in range(clump_size):
				var jr: float = 0.0 if j == 0 else rng_g.randf_range(0.45, 2.35)
				var ja: float = rng_g.randf() * TAU
				var gx: float = cx + cos(ja) * jr
				var gz: float = cz + sin(ja) * jr
				if not is_valid_grass.call(gx, gz):
					continue
				var py: float = sample_height(gx, gz)
				if j == 0 and is_flower_patch and flower_m != null:
					fl_xfs.append(make_tuft_xf.call(gx, gz, py, rng_g.randf_range(0.68, 1.00), rng_g.randf_range(0.84, 1.04), 0.024))
				elif j < 2 and is_flower_patch and rng_g.randf() < 0.65 and flower_m != null:
					fl_xfs.append(make_tuft_xf.call(gx, gz, py, rng_g.randf_range(0.60, 0.90), rng_g.randf_range(0.82, 1.02), 0.024))
				elif j == 0 and grass_m != null:
					g_xfs.append(make_tuft_xf.call(gx, gz, py, rng_g.randf_range(0.64, 0.96), rng_g.randf_range(0.82, 1.04), 0.025))
				elif j == 1 and rng_g.randf() < 0.45 and grass_m != null:
					g_xfs.append(make_tuft_xf.call(gx, gz, py, rng_g.randf_range(0.58, 0.88), rng_g.randf_range(0.80, 1.00), 0.025))
				elif grass_low_m != null:
					g_low_xfs.append(make_tuft_xf.call(gx, gz, py, rng_g.randf_range(0.76, 1.20), rng_g.randf_range(0.82, 1.08), 0.022))

		var g_sh: Shader = load(GRASS_SHADER)
		var is_mob_g: bool = _is_mobile_client()
		var make_gmat := func(rc: Color, mc: Color, tc: Color, wc: Color, has_fl: bool) -> ShaderMaterial:
			if g_sh == null:
				return null
			var gm := ShaderMaterial.new()
			gm.shader = g_sh
			gm.set_shader_parameter("root_color", rc)
			gm.set_shader_parameter("mid_color", mc)
			gm.set_shader_parameter("tip_color", tc)
			gm.set_shader_parameter("warm_tip_color", wc)
			gm.set_shader_parameter("enable_flowers", has_fl)
			gm.set_shader_parameter("roughness_val", 0.93)
			gm.set_shader_parameter("fade_start", 13.0 if is_mob_g else 26.0)
			gm.set_shader_parameter("fade_end", 21.0 if is_mob_g else 40.0)
			return gm

		g_low_xfs = _thin_for_mobile(g_low_xfs, 3)
		g_xfs = _thin_for_mobile(g_xfs, 3)
		fl_xfs = _thin_for_mobile(fl_xfs, 3)

		if grass_low_m != null and not g_low_xfs.is_empty():
			var mm_gl := MultiMesh.new()
			mm_gl.transform_format = MultiMesh.TRANSFORM_3D
			mm_gl.mesh = grass_low_m
			mm_gl.instance_count = g_low_xfs.size()
			for i in range(g_low_xfs.size()):
				mm_gl.set_instance_transform(i, g_low_xfs[i])
			var mmi_gl := MultiMeshInstance3D.new()
			mmi_gl.name = "MM_CourtyardGrassLow"
			mmi_gl.multimesh = mm_gl
			mmi_gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if is_mob_g:
				mmi_gl.visibility_range_end = 26.0
			mmi_gl.material_override = make_gmat.call(Color(0.11, 0.22, 0.07), Color(0.20, 0.35, 0.12), Color(0.31, 0.47, 0.16), Color(0.38, 0.49, 0.18), false)
			prop_root.add_child(mmi_gl)

		if grass_m != null and not g_xfs.is_empty():
			var mm_g := MultiMesh.new()
			mm_g.transform_format = MultiMesh.TRANSFORM_3D
			mm_g.mesh = grass_m
			mm_g.instance_count = g_xfs.size()
			for i in range(g_xfs.size()):
				mm_g.set_instance_transform(i, g_xfs[i])
			var mmi_g := MultiMeshInstance3D.new()
			mmi_g.name = "MM_CourtyardGrass"
			mmi_g.multimesh = mm_g
			mmi_g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if is_mob_g:
				mmi_g.visibility_range_end = 26.0
			mmi_g.material_override = make_gmat.call(Color(0.10, 0.21, 0.07), Color(0.19, 0.34, 0.11), Color(0.30, 0.45, 0.15), Color(0.37, 0.47, 0.17), false)
			prop_root.add_child(mmi_g)

		if flower_m != null and not fl_xfs.is_empty():
			var mm_fl := MultiMesh.new()
			mm_fl.transform_format = MultiMesh.TRANSFORM_3D
			mm_fl.mesh = flower_m
			mm_fl.instance_count = fl_xfs.size()
			for i in range(fl_xfs.size()):
				mm_fl.set_instance_transform(i, fl_xfs[i])
			var mmi_fl := MultiMeshInstance3D.new()
			mmi_fl.name = "MM_GardenWildflowers"
			mmi_fl.multimesh = mm_fl
			mmi_fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if is_mob_g:
				mmi_fl.visibility_range_end = 26.0
			mmi_fl.material_override = make_gmat.call(Color(0.11, 0.22, 0.07), Color(0.20, 0.35, 0.12), Color(0.32, 0.48, 0.17), Color(0.40, 0.50, 0.19), true)
			prop_root.add_child(mmi_fl)
