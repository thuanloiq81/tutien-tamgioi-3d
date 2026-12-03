extends SceneTree
# Kiểm tra chân Player/Quái/NPC sau khi vật lý chạy: so Y đứng thực tế với mặt mesh nhìn thấy

var world: Node3D
var ticks: int = 0
var tm_cache: Dictionary = {}

func _initialize() -> void:
	var g = load("res://core/global.gd").new()
	g.name = "Global"
	root.add_child(g)
	world = (load("res://world/test_world_3d.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	current_scene = world

func _meshes_of(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out.append(n)
	for c in n.get_children():
		_meshes_of(c, out)

func _hit(meshes: Array, x: float, z: float) -> float:
	var best := NAN
	for mi: MeshInstance3D in meshes:
		if not tm_cache.has(mi):
			tm_cache[mi] = mi.mesh.generate_triangle_mesh()
		var tm: TriangleMesh = tm_cache[mi]
		var inv: Transform3D = mi.global_transform.affine_inverse()
		var f: Vector3 = inv * Vector3(x, 300.0, z)
		var t: Vector3 = inv * Vector3(x, -300.0, z)
		var r: Dictionary = tm.intersect_ray(f, (t - f).normalized())
		if r.is_empty():
			continue
		var wy: float = (mi.global_transform * (r["position"] as Vector3)).y
		if is_nan(best) or wy > best:
			best = wy
	return best

func _physics_process(_delta: float) -> bool:
	ticks += 1
	if ticks < 150:
		return false
	var ground: Array = []
	_meshes_of(world.get_node("=== QUAN_DAO_VA_CAU_DA ==="), ground)
	_meshes_of(world.get_node("=== HE_THONG_DUONG_DA_6_DAO ==="), ground)
	var worst := 0.0
	var rows: Array = []
	rows.append(world.get_node("Player3D"))
	rows.append_array(world.get_node("=== QUAI_VAT_5_DAO_VE_TINH ===").get_children())
	rows.append_array(world.get_node("=== BAY_VI_DAI_SU_NPC ===").get_children())
	for n: Node3D in rows:
		var h := _hit(ground, n.global_position.x, n.global_position.z)
		if is_nan(h):
			continue
		var d: float = n.global_position.y - h
		worst = maxf(worst, absf(d))
		if absf(d) > 0.03:
			print("LỆCH ", n.name, " chân y=", snappedf(n.global_position.y, 0.001), " mặt nền=", snappedf(h, 0.001), " (", snappedf(d, 0.001), "m)")
	print("Kiểm tra ", rows.size(), " đối tượng, lệch tối đa ", snappedf(worst, 0.001), "m")
	quit(0)
	return true
