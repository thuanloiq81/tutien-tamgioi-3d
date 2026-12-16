class_name AmbientCultivatorSpawner
extends Node3D

# ==============================================================================
# HỆ THỐNG SINH HOẠT THẾ GIỚI SỐNG ĐỘNG:
# 1. 6 NPC Sinh Hoạt trong Tiên Thành + 3 NPC Sinh Hoạt tại khu an toàn Đại Đảo
# 2. Đạo Hữu AI (đóng vai người chơi thật lúc server mới ít người):
#    - Tự động giảm số lượng về 0 khi có đông người chơi thật online (>=5 ở Thành, >=6 ở Đại Đảo)
#    - Giữ 60 FPS Mobile (0 đèn động, 0 shadow, LOD đóng băng >28m, tái sử dụng nam.glb/nu.glb)
# ==============================================================================

const NPC_SCRIPT := preload("res://combat/npc_3d.gd")

const CITY_AMBIENT_NPCS: Array[Dictionary] = [
	{"persona": "tieu_dong",    "name": "Tiểu Thanh Đồng",   "title": "✦ TIỂU ĐỒNG QUÉT SÂN ✦", "model": "Kiếm Tu (Nam)", "dye": 5, "behavior": "patrol",   "pos": Vector3(-7.2, 0.12, 8.5),   "rot_y": 0.4,  "radius": 4.2},
	{"persona": "tan_tu",       "name": "Bạch Vân Tán Tu",   "title": "✦ TÁN TU ĐÀM ĐẠO ✦",     "model": "Kiếm Tu (Nam)", "dye": 3, "behavior": "meditate", "pos": Vector3(6.8, 0.12, 6.2),    "rot_y": -0.7, "radius": 0.0},
	{"persona": "ve_binh",      "name": "Hộ Thành Kim Vệ",   "title": "✦ VỆ BINH TIÊN THÀNH ✦", "model": "Thể Tu (Nam)",  "dye": 2, "behavior": "patrol",   "pos": Vector3(-2.5, 0.12, 23.0),  "rot_y": 0.0,  "radius": 5.5},
	{"persona": "thuong_khach", "name": "Hồ Tam Lang",       "title": "✦ THƯƠNG KHÁCH VẠN GIỚI ✦","model": "Đan Tu (Nam)", "dye": 4, "behavior": "idle",     "pos": Vector3(-13.5, 0.12, -3.5), "rot_y": 1.2,  "radius": 0.0},
	{"persona": "kiem_khach",   "name": "Lãnh Phong Kiếm",   "title": "✦ KIẾM KHÁCH DU PHƯƠNG ✦","model": "Kiếm Tu (Nữ)", "dye": 8, "behavior": "patrol",   "pos": Vector3(11.8, 0.12, -13.2), "rot_y": -1.8, "radius": 4.8},
	{"persona": "an_si",        "name": "Thanh Hư Ẩn Sĩ",    "title": "✦ ẨN SĨ THƯỞNG TRÀ ✦",   "model": "Đan Tu (Nam)",  "dye": 6, "behavior": "meditate", "pos": Vector3(-12.2, 0.12, 13.5), "rot_y": 0.8,  "radius": 0.0}
]

const ISLAND_AMBIENT_NPCS: Array[Dictionary] = [
	{"persona": "hai_thuoc", "name": "Dược Đồng Sơn Lâm", "title": "✦ HÁI THUỐC LÃO NHÂN ✦", "model": "Đan Tu (Nam)", "dye": 5, "behavior": "idle",   "pos": Vector3(-18.0, 0.5, 22.0), "rot_y": 0.6,  "radius": 0.0},
	{"persona": "tho_mo",    "name": "Thạch Khôi Thợ Mỏ", "title": "✦ THỢ MỎ HUYỀN THIẾT ✦", "model": "Khí Tu (Nam)", "dye": 7, "behavior": "idle",   "pos": Vector3(22.0, 0.5, 18.0),  "rot_y": -0.5, "radius": 0.0},
	{"persona": "tuan_sat",  "name": "Tiên Minh Tuần Sát","title": "✦ TUẦN SÁT SỨ TIÊN MINH ✦","model": "Kiếm Tu (Nữ)","dye": 8, "behavior": "patrol", "pos": Vector3(4.0, 0.5, -16.0),  "rot_y": 0.2,  "radius": 4.5}
]

const AI_CULTIVATOR_PROFILES: Array[Dictionary] = [
	{"name": "Lâm Phong",       "title": "[Kiếm Tu · Trúc Cơ Tầng 6]",   "model": "Kiếm Tu (Nam)", "dye": 3, "behavior": "patrol",   "pos_city": Vector3(8.5, 0.12, 14.5),   "pos_island": Vector3(-8.5, 0.5, 12.0)},
	{"name": "Bạch Tuyết Nhi",  "title": "[Pháp Tu · Kim Đan Tầng 3]",   "model": "Pháp Tu (Nữ)",  "dye": 8, "behavior": "meditate", "pos_city": Vector3(-5.8, 0.12, -5.8),  "pos_island": Vector3(11.0, 0.5, 9.5)},
	{"name": "Trần Mạc",        "title": "[Thể Tu · Kim Đan Tầng 7]",    "model": "Thể Tu (Nam)",  "dye": 1, "behavior": "patrol",   "pos_city": Vector3(15.5, 0.12, 3.2),   "pos_island": Vector3(-12.5, 0.5, -9.0)},
	{"name": "Diệp Thanh Huyền","title": "[Luyện Đan · Trúc Cơ Tầng 9]", "model": "Đan Tu (Nữ)",   "dye": 5, "behavior": "patrol",   "pos_city": Vector3(-16.2, 0.12, 5.4),  "pos_island": Vector3(14.0, 0.5, -11.5)},
	{"name": "Mộ Dung Yên",     "title": "[Trận Pháp · Nguyên Anh Tầng 2]","model":"Kiếm Tu (Nữ)", "dye": 4, "behavior": "meditate", "pos_city": Vector3(4.2, 0.12, -16.5),  "pos_island": Vector3(0.0, 0.5, 16.5)}
]

var is_city_map: bool = true
var _ambient_nodes: Array[Node] = []
var _ai_nodes: Array[Node] = []
var _sync_timer: float = 0.0

static func compute_target_ai_count(real_peer_count: int, city_mode: bool) -> int:
	var rp: int = maxi(0, real_peer_count)
	if city_mode:
		return maxi(0, 5 - rp)
	return maxi(0, 3 - int(floor(float(rp) / 2.0)))

func setup_map_population(city_mode: bool) -> void:
	is_city_map = city_mode
	_spawn_ambient_npcs()
	_reconcile_ai_cultivators()

func _ready() -> void:
	add_to_group("ambient_cultivator_spawner")

func _process(delta: float) -> void:
	_sync_timer += delta
	if _sync_timer >= 6.0:
		_sync_timer = 0.0
		_reconcile_ai_cultivators()

func _ground_position(raw_pos: Vector3) -> Vector3:
	if not is_inside_tree() or get_world_3d() == null:
		return raw_pos
	var space := get_world_3d().direct_space_state
	if space == null:
		return raw_pos
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(raw_pos.x, raw_pos.y + 35.0, raw_pos.z),
		Vector3(raw_pos.x, raw_pos.y - 25.0, raw_pos.z)
	)
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		return Vector3(raw_pos.x, float((hit["position"] as Vector3).y) + 0.08, raw_pos.z)
	return raw_pos

func _spawn_one_npc(cfg: Dictionary, as_ai: bool) -> CharacterBody3D:
	var n := CharacterBody3D.new()
	n.set_script(NPC_SCRIPT)
	n.name = ("AICultivator_" if as_ai else "AmbientNPC_") + str(cfg.get("name", "NPC")).validate_node_name()
	n.set("npc_name", str(cfg.get("name", "Tu Sĩ")))
	n.set("npc_title", str(cfg.get("title", "✦ ĐẠO HỮU ✦")))
	n.set("character_model", str(cfg.get("model", "Kiếm Tu (Nam)")))
	n.set("interaction_type", "ambient")
	n.set("persona_id", "dao_huu_ai" if as_ai else str(cfg.get("persona", "tan_tu")))
	n.set("ambient_behavior", str(cfg.get("behavior", "idle")))
	n.set("patrol_radius", float(cfg.get("radius", 4.8 if as_ai else 0.0)))
	n.set("outfit_dye_index", int(cfg.get("dye", 0)))
	n.set("show_aura_ring", false)
	n.set("is_ai_cultivator", as_ai)
	# Tắt va chạm cản bước người chơi (nhưng vẫn tương tác qua khoảng cách gần & [E])
	n.collision_layer = 0
	n.collision_mask = 0
	add_child(n)
	var raw_p: Vector3 = cfg.get("pos", Vector3.ZERO) if not as_ai else (cfg.get("pos_city", Vector3.ZERO) if is_city_map else cfg.get("pos_island", Vector3.ZERO))
	n.global_position = _ground_position(raw_p)
	n.set("_home_pos", n.global_position)
	n.set("_patrol_target", n.global_position)
	n.rotation.y = float(cfg.get("rot_y", randf_range(-PI, PI)))
	n.set("default_rotation_y", n.rotation.y)
	return n

func _spawn_ambient_npcs() -> void:
	for old in _ambient_nodes:
		if is_instance_valid(old):
			old.queue_free()
	_ambient_nodes.clear()
	var list: Array[Dictionary] = CITY_AMBIENT_NPCS if is_city_map else ISLAND_AMBIENT_NPCS
	for cfg in list:
		_ambient_nodes.append(_spawn_one_npc(cfg, false))

func get_real_remote_player_count() -> int:
	if not is_inside_tree():
		return 0
	return get_tree().get_nodes_in_group("remote_player").size()

func get_active_ai_count() -> int:
	var cnt: int = 0
	for n in _ai_nodes:
		if is_instance_valid(n):
			cnt += 1
	return cnt

func reconcile_ai_for_peer_count(real_peer_count: int) -> int:
	var target: int = compute_target_ai_count(real_peer_count, is_city_map)
	# Dọn node hỏng
	var valid_ai: Array[Node] = []
	for n in _ai_nodes:
		if is_instance_valid(n):
			valid_ai.append(n)
	_ai_nodes = valid_ai

	while _ai_nodes.size() > target:
		var rem: Node = _ai_nodes.pop_back()
		if is_instance_valid(rem):
			rem.queue_free()

	while _ai_nodes.size() < target and _ai_nodes.size() < AI_CULTIVATOR_PROFILES.size():
		var prof: Dictionary = AI_CULTIVATOR_PROFILES[_ai_nodes.size()]
		_ai_nodes.append(_spawn_one_npc(prof, true))

	return _ai_nodes.size()

func _reconcile_ai_cultivators() -> void:
	reconcile_ai_for_peer_count(get_real_remote_player_count())
