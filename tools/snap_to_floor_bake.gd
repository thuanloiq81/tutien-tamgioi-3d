extends SceneTree
# Công cụ sắp xếp chuẩn Tiên Thành 3D + Bake Native Trimesh StaticBody + Snap Object to Floor
# Chạy: godot --headless --path "d:\Games\game-2d" --script res://tools/snap_to_floor_bake.gd -- --save

const SCENE_PATH := "res://world/test_world_3d.tscn"

var world: Node3D
var frames: int = 0
var tm_cache: Dictionary = {}

func _initialize() -> void:
	var g = load("res://core/global.gd").new()
	g.name = "Global"
	root.add_child(g)
	world = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)

func _process(_delta: float) -> bool:
	frames += 1
	if frames < 3:
		return false
	_arrange_and_bake()
	quit(0)
	return true

func _meshes_of(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out.append(n)
	for c in n.get_children():
		_meshes_of(c, out)

func _ground_hit(meshes: Array, x: float, z: float) -> float:
	var best: float = NAN
	for mi: MeshInstance3D in meshes:
		if not tm_cache.has(mi):
			tm_cache[mi] = mi.mesh.generate_triangle_mesh()
		var tm: TriangleMesh = tm_cache[mi]
		if tm == null:
			continue
		var inv: Transform3D = mi.global_transform.affine_inverse()
		var from: Vector3 = inv * Vector3(x, 300.0, z)
		var to: Vector3 = inv * Vector3(x, -300.0, z)
		var res: Dictionary = tm.intersect_ray(from, (to - from).normalized())
		if res.is_empty():
			continue
		var wy: float = (mi.global_transform * (res["position"] as Vector3)).y
		if is_nan(best) or wy > best:
			best = wy
	return best

func _world_aabb(n: Node3D) -> AABB:
	var ms: Array = []
	_meshes_of(n, ms)
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in ms:
		var a: AABB = mi.mesh.get_aabb()
		var xf: Transform3D = mi.global_transform
		for i in range(8):
			var p: Vector3 = xf * a.get_endpoint(i)
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	return box

func _snap_object(n: Node3D, ground: Array, lift: float = 0.0) -> float:
	var box := _world_aabb(n)
	if box.size == Vector3.ZERO:
		return _snap_point(n, ground, lift)
	var xs := [box.position.x + box.size.x * 0.15, box.position.x + box.size.x * 0.5, box.position.x + box.size.x * 0.85]
	var zs := [box.position.z + box.size.z * 0.15, box.position.z + box.size.z * 0.5, box.position.z + box.size.z * 0.85]
	var top: float = NAN
	for x in xs:
		for z in zs:
			var h := _ground_hit(ground, x, z)
			if not is_nan(h) and (is_nan(top) or h > top):
				top = h
	if is_nan(top):
		return NAN
	var d: float = (top + lift) - box.position.y
	n.global_position.y += d
	return d

func _snap_point(n: Node3D, ground: Array, lift: float = 0.0) -> float:
	var h := _ground_hit(ground, n.global_position.x, n.global_position.z)
	if is_nan(h):
		return NAN
	var d: float = (h + lift) - n.global_position.y
	n.global_position.y += d
	return d

func _face_toward(n: Node3D, target_xz: Vector3) -> void:
	var dir := target_xz - n.global_position
	dir.y = 0.0
	if dir.length_squared() > 0.01:
		n.rotation.y = atan2(dir.x, dir.z)

func _bake_native_trimesh_collider(root_node: Node3D, body_name: String) -> void:
	var old := root_node.get_node_or_null(body_name)
	if old:
		old.queue_free()
		root_node.remove_child(old)

	var ms: Array = []
	_meshes_of(root_node, ms)
	if ms.is_empty():
		return

	var sb := StaticBody3D.new()
	sb.name = body_name
	root_node.add_child(sb)
	sb.owner = world

	var inv_root: Transform3D = root_node.global_transform.affine_inverse()
	for i in range(ms.size()):
		var mi: MeshInstance3D = ms[i]
		var shape: ConcavePolygonShape3D = mi.mesh.create_trimesh_shape()
		if shape == null:
			continue
		var col := CollisionShape3D.new()
		col.name = "TrimeshCol_%d" % i
		col.shape = shape
		col.transform = inv_root * mi.global_transform
		sb.add_child(col)
		col.owner = world

func _arrange_central_island_layout() -> void:
	# Căn chỉnh cân đối Quảng Trường, Đài Pháp, Công Trình và 9 NPC nhìn về tâm Quảng Trường
	var lkd := world.get_node_or_null("LoiKiepDai3D") as Node3D
	if lkd:
		lkd.position.x = 0.0
		lkd.position.z = 0.0
	var cdc := world.get_node_or_null("CongDichChuyen3D") as Node3D
	if cdc:
		cdc.position.x = 6.5
		cdc.position.z = 0.0
	var p3d := world.get_node_or_null("Player3D") as Node3D
	if p3d:
		p3d.position.x = 0.0
		p3d.position.z = 3.5
		p3d.rotation.y = PI

	var npc_grp := world.get_node_or_null("=== BAY_VI_DAI_SU_NPC ===")
	if npc_grp:
		for npc in npc_grp.get_children():
			if npc is Node3D:
				_face_toward(npc as Node3D, Vector3(0.0, 0.0, 0.0))

func _arrange_and_bake() -> void:
	var save := "--save" in OS.get_cmdline_user_args()
	_arrange_central_island_layout()

	var islands: Array = []
	var bridges: Array = []
	var road_nodes: Array = []
	var floors_grp := world.get_node("=== QUAN_DAO_VA_CAU_DA ===")
	for c in floors_grp.get_children():
		if c.name.begins_with("Dao"):
			_meshes_of(c, islands)
		elif c.name.begins_with("CauDa_"):
			_meshes_of(c, bridges)
	for c in world.get_node("=== HE_THONG_DUONG_DA_6_DAO ===").get_children():
		road_nodes.append(c)

	# 1. Hít gạch đá / quảng trường / đường lên mặt đảo
	for c: Node3D in road_nodes:
		_snap_object(c, islands, 0.012)

	var roads: Array = []
	for c: Node3D in road_nodes:
		_meshes_of(c, roads)
	var ground_all: Array = islands + bridges + roads

	# 2. Hít công trình, cảnh quan, mỏ tài nguyên lên mặt gạch đá hoặc mặt đảo
	for grp_name in ["=== CONG_TRINH_TIEN_THANH ===", "=== CANH_QUAN_5_VUNG_SINH_THAI ===", "=== MO_KHAI_THAC_TAI_NGUYEN_3D ==="]:
		for c: Node3D in world.get_node(grp_name).get_children():
			_snap_object(c, ground_all, 0.0)

	# 3. Hít NPC, quái vật, player, đài pháp xuống đúng mặt nền
	for grp_name in ["=== BAY_VI_DAI_SU_NPC ===", "=== QUAI_VAT_5_DAO_VE_TINH ==="]:
		for c: Node3D in world.get_node(grp_name).get_children():
			_snap_point(c, ground_all, 0.0)

	for single in ["Player3D", "LoiKiepDai3D", "CongDichChuyen3D"]:
		var sn := world.get_node_or_null(single) as Node3D
		if sn:
			_snap_point(sn, ground_all, 0.02 if single != "Player3D" else 0.0)

	# 4. Bake Native Trimesh StaticBody3D trực tiếp vào scene cho 6 Đảo, 5 Cầu Đá, Đường, Công Trình & Cảnh Quan
	var baked_count := 0
	for c in floors_grp.get_children():
		if c is Node3D and (c.name.begins_with("Dao") or c.name.begins_with("CauDa_")):
			_bake_native_trimesh_collider(c as Node3D, "BakedTrimeshBody")
			baked_count += 1
	for c: Node3D in road_nodes:
		_bake_native_trimesh_collider(c, "BakedTrimeshBody")
		baked_count += 1
	for solid_grp in ["=== CONG_TRINH_TIEN_THANH ===", "=== CANH_QUAN_5_VUNG_SINH_THAI ==="]:
		var sg := world.get_node_or_null(solid_grp)
		if sg:
			for c in sg.get_children():
				if c is Node3D:
					_bake_native_trimesh_collider(c as Node3D, "BakedTrimeshBody")
					baked_count += 1
	print("Đã bake Native Trimesh StaticBody3D cho ", baked_count, " đối tượng nền/cầu/đường/công trình/cảnh quan!")

	if not save:
		print("(Chạy thử - chưa lưu)")
		return
	var out := PackedScene.new()
	var err := out.pack(world)
	if err != OK:
		push_error("Pack lỗi: %d" % err)
		return
	print("Lưu scene thành công: ", ResourceSaver.save(out, SCENE_PATH))
