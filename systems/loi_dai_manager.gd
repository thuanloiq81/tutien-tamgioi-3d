extends Node3D
class_name LoiDaiManager

signal arena_started(stage_data: Dictionary)
signal arena_ended(won: bool, stage_data: Dictionary, reward_text: String)

@export var arena_radius: float = 10.5
const ARENA_CENTER_3D: Vector3 = Vector3(13.5, 0.08, -6.5)
const MONSTER_3D_SCENE: PackedScene = preload("res://combat/Monster3D.tscn")

const REALMS: Array[String] = [
	"Luyện Khí", "Trúc Cơ", "Kim Đan", "Nguyên Anh", "Hóa Thần",
	"Luyện Hư", "Hợp Thể", "Đại Thừa", "Độ Kiếp", "Tán Tiên",
	"Chân Tiên", "Kim Tiên", "Đại La Kim Tiên", "Thánh Nhân"
]

const CLASSES: Array[String] = ["Kiếm Tu", "Pháp Tu", "Thể Tu", "Luyện Đan", "Luyện Khí", "Trận Pháp"]

const NPC_TITLES: Array[String] = [
	"Tán Tu Vô Danh", "Đệ Tử Ngoại Môn", "Chấp Sự Đường", "Nội Môn Tinh Anh",
	"Chân Truyền Đệ Tử", "Hộ Pháp Trưởng Lão", "Phong Chủ Nhất Mạch", "Thái Thượng Trưởng Lão"
]

const TOP100_HERO_NAMES: Array[String] = [
	"Độc Cô Cầu Bại", "Hoang Thiên Đế · Thạch Hạo", "Diệp Thiên Đế · Diệp Phàm",
	"Viêm Đế · Tiêu Viêm", "Hàn Thiên Tôn · Hàn Lập", "Vương Lâm · Đạp Thiên",
	"Mạnh Hạo · Chí Tôn", "Bạch Tiểu Thuần · Vĩnh Hằng", "Tần Vũ · Hồng Mông",
	"Lâm Động · Vũ Tổ", "Tô Minh · Mặc Thổ", "Lý Thất Dạ · Đế Bá",
	"Trần Bắc Huyền", "Phương Hàn · Vĩnh Sinh", "La Phong · Thôn Phệ",
	"Cổ Nguyệt Phương Nguyên", "Từ Khuyết · Tạc Thiên", "Ninh Khuyết · Thư Viện",
	"Kỷ Ninh · Mãng Hoang", "Tần Mục · Mục Thần"
]

var stages: Array[Dictionary] = []
var pvp_opponents: Array[Dictionary] = []
var top100_leaderboard: Array[Dictionary] = []
var is_match_running: bool = false
var is_pvp_match: bool = false
var current_stage: Dictionary = {}
var current_opponent_3d: Node3D = null
var active_player_3d: Node3D = null
var arena_ring_mesh: MeshInstance3D = null
var pre_match_hp: int = 100
var pre_match_mp: int = 100

static func _lt_s(key: String, fallback: String = "", args: Array = []) -> String:
	var ml = Engine.get_main_loop()
	if ml is SceneTree:
		var loc = (ml as SceneTree).root.get_node_or_null("Loc")
		if loc and loc.has_method("t"):
			var r: String = str(loc.call("t", key, args))
			if not r.is_empty() and r != key:
				return r
	var out: String = fallback if not fallback.is_empty() else key
	for i in range(args.size()):
		out = out.replace("{%d}" % i, str(args[i]))
	return out

static func _ltx_s(text: String) -> String:
	var ml = Engine.get_main_loop()
	if ml is SceneTree:
		var loc = (ml as SceneTree).root.get_node_or_null("Loc")
		if loc and loc.has_method("tx"):
			return str(loc.call("tx", text))
	return text

func _ready() -> void:
	add_to_group("loi_dai_manager")
	_build_3d_arena_ring()
	_generate_42_stages()
	_generate_top100_leaderboard()
	refresh_pvp_opponents()
	var loc = get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed") and not loc.language_changed.is_connected(_on_language_changed):
		loc.language_changed.connect(_on_language_changed)

func _on_language_changed(_lang: String) -> void:
	_generate_42_stages()
	refresh_pvp_opponents()

func _exit_tree() -> void:
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("set_arena_phasing"):
		nm.call("set_arena_phasing", false)

func _build_3d_arena_ring() -> void:
	arena_ring_mesh = MeshInstance3D.new()
	arena_ring_mesh.name = "LoiDai3DRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 6.2
	torus.outer_radius = 6.55
	arena_ring_mesh.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.82, 0.25, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.22)
	mat.emission_energy_multiplier = 1.6
	arena_ring_mesh.material_override = mat
	arena_ring_mesh.top_level = true
	add_child(arena_ring_mesh)
	arena_ring_mesh.global_position = get_arena_center()
	arena_ring_mesh.visible = false

func get_arena_center() -> Vector3:
	var base_pos: Vector3 = ARENA_CENTER_3D
	if is_inside_tree() and global_position.length() > 0.5:
		base_pos = global_position
	else:
		var sc := get_tree().current_scene if get_tree() else null
		if sc:
			var b := sc.find_child("Building_LoiDaiArena", true, false) as Node3D
			if b:
				base_pos = b.global_position
	# Raycast xuống mặt sàn Lôi Đài (từ +4.5m dưới mái đình) để đặt người chơi & NPC đứng chuẩn trên bục đá
	if is_inside_tree() and get_world_3d():
		var space := get_world_3d().direct_space_state
		if space:
			var q := PhysicsRayQueryParameters3D.create(
				Vector3(base_pos.x, base_pos.y + 4.5, base_pos.z),
				Vector3(base_pos.x, base_pos.y - 4.0, base_pos.z)
			)
			q.collision_mask = 1
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				return Vector3(base_pos.x, float(hit["position"].y) + 0.08, base_pos.z)
	return base_pos

func _ground_duel_pos(pos: Vector3) -> Vector3:
	if is_inside_tree() and get_world_3d():
		var space := get_world_3d().direct_space_state
		if space:
			var q := PhysicsRayQueryParameters3D.create(
				Vector3(pos.x, pos.y + 3.5, pos.z),
				Vector3(pos.x, pos.y - 5.0, pos.z)
			)
			q.collision_mask = 1
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				return Vector3(pos.x, float(hit["position"].y) + 0.12, pos.z)
	return pos

func _process(_delta: float) -> void:
	if not is_match_running:
		return
	if is_instance_valid(active_player_3d):
		var cur_hp: int = int(active_player_3d.get("current_hp"))
		var cur_st: int = int(active_player_3d.get("current_state"))
		var dist_from_center: float = active_player_3d.global_position.distance_to(get_arena_center())
		if cur_hp <= 0 or cur_st == 9 or dist_from_center > maxf(26.0, arena_radius * 2.5):
			# Người chơi bại trận hoặc rời khỏi phạm vi Lôi Đài -> Kết thúc trận & thu hồi NPC ngay
			active_player_3d.set("current_hp", maxi(1, int(active_player_3d.get("MAX_HP"))))
			active_player_3d.set("current_mp", maxi(1, int(active_player_3d.get("MAX_MP"))))
			active_player_3d.set("current_state", 0)
			active_player_3d.set("is_busy", false)
			_finish_3d_arena_match(false)

func _generate_42_stages() -> void:
	stages.clear()
	var sub_layers: Array[int] = [3, 6, 9]
	var tier_names: Array[String] = ["Sơ Kỳ", "Trung Kỳ", "Đỉnh Phong"]
	var diff_mults: Array[float] = [0.85, 1.0, 1.22]

	var pill_pool: Array[Dictionary] = [
		{"sub_name": "Cuồng Lực Đan", "stat": "perm_atk",       "base": 1.0},
		{"sub_name": "Kim Cang Đan",  "stat": "perm_def",       "base": 1.0},
		{"sub_name": "Tụ Khí Đan",    "stat": "perm_atk_speed", "base": 0.02},
		{"sub_name": "Thần Hành Đan", "stat": "perm_speed",     "base": 5.0}
	]

	var stage_id: int = 1
	for r_idx in range(REALMS.size()):
		var stage_realm: String = "Hạ Giới" if r_idx <= 4 else ("Thượng Giới" if r_idx <= 8 else "Tiên Giới")
		var q_idx: int = clampi(int(round(float(r_idx) * float(Global.QUALITY_TIERS.size() - 1) / float(REALMS.size() - 1))), 0, Global.QUALITY_TIERS.size() - 1)
		var realm_quality: String = Global.clamp_quality_to_realm(Global.QUALITY_TIERS[q_idx], stage_realm)

		for t_idx in range(3):
			var cls: String = CLASSES[(stage_id - 1) % CLASSES.size()]
			var sub_l: int = sub_layers[t_idx]
			var title_idx: int = mini(int(floor(float(r_idx) / 2.0)), NPC_TITLES.size() - 1)
			var title_prefix: String = NPC_TITLES[title_idx]
			var stone_reward: int = 20 + int(round(pow(float(stage_id), 1.48) * 3.2))
			var exp_reward: int = int(round(120.0 + (pow(float(stage_id), 1.55) - 1.0) * 105.0))

			var perm_reward: Dictionary = {}
			var cong_phap_reward: Dictionary = {}
			if t_idx == 2:
				var pill_cfg: Dictionary = pill_pool[r_idx % pill_pool.size()]
				# Dùng chung VatPham.create_pill để cân bằng tốc độ/chỉ số vĩnh viễn đồng nhất toàn game (không vỡ trần 520x!)
				perm_reward = VatPham.create_pill(realm_quality, pill_cfg)
				cong_phap_reward = VatPham.create_cong_phap(realm_quality, "", stage_realm)

			stages.append({
				"id": stage_id,
				"floor_name": _lt_s("LDM_FLOOR_NAME", "Tầng {0} - {1} ({2})", [stage_id, _ltx_s(REALMS[r_idx]), _ltx_s(tier_names[t_idx])]),
				"name": "%s · %s" % [_ltx_s(title_prefix), _ltx_s(cls)],
				"class": cls,
				"realm_index": r_idx,
				"sub_layer": sub_l,
				"realm_text": _lt_s("LDM_REALM_LAYER", "{0} Tầng {1}", [_ltx_s(REALMS[r_idx]), sub_l]),
				"diff_mult": diff_mults[t_idx],
				"reward_quality": realm_quality,
				"stone_reward": stone_reward,
				"exp_reward": exp_reward,
				"perm_item": perm_reward,
				"cong_phap_item": cong_phap_reward
			})
			stage_id += 1

# Xây dựng Bảng Xếp Hạng Top 100 Đấu Pháp Đài với phần thưởng Linh Thạch tăng dần từ Hạng 100 -> Hạng 1
func _generate_top100_leaderboard() -> void:
	top100_leaderboard.clear()
	for rank_num in range(1, 101):
		var step: int = 101 - rank_num # 1..100
		var r_idx: int = clampi(int(floor(float(step - 1) * float(REALMS.size()) / 100.0)), 0, REALMS.size() - 1)
		var sub_l: int = clampi(1 + ((step - 1) % 9), 1, 9)
		var cls: String = CLASSES[rank_num % CLASSES.size()]
		var hero_name: String
		if rank_num <= TOP100_HERO_NAMES.size():
			hero_name = TOP100_HERO_NAMES[rank_num - 1]
		else:
			var t_idx: int = clampi(int(floor(float(r_idx) / 2.0)), 0, NPC_TITLES.size() - 1)
			hero_name = _lt_s("LDM_DAO_TITLE", "{0} · Đạo Hiệu #{1}", [_ltx_s(NPC_TITLES[t_idx]), rank_num])

		var reward_info: Dictionary = Global.get_top100_rank_reward(rank_num)
		var opp_pts: int = 1000 + step * 25
		var diff: float = 0.80 + float(step) * 0.018

		var entry: Dictionary = {
			"id": 1000 + rank_num,
			"is_pvp": true,
			"top_rank": rank_num,
			"is_player_snapshot": false,
			"floor_name": _lt_s("LDM_PRESTIGE_LINE", "{0} · {1} Danh Vọng", [_ltx_s(str(reward_info["title"])), opp_pts]),
			"name": hero_name,
			"class": cls,
			"character_class": cls,
			"realm_index": r_idx,
			"sub_layer": sub_l,
			"realm_text": _lt_s("LDM_REALM_LAYER", "{0} Tầng {1}", [_ltx_s(REALMS[r_idx]), sub_l]),
			"diff_mult": diff,
			"pvp_points": opp_pts,
			"win_points": 20 + int(floor(float(step) / 4.0)),
			"lose_points": 12,
			"reward_quality": reward_info["quality"],
			"stone_reward": reward_info["match_stones"],
			"daily_stone_reward": reward_info["daily_stones"],
			"exp_reward": 150 + step * 120
		}

		# Nếu Hạng này đã bị Người Chơi đánh thắng và chiếm giữ, thay thế bằng thông tin & chỉ số lúc chiến thắng
		if Global.pvp_top100_records.has(str(rank_num)):
			var snap: Dictionary = Global.pvp_top100_records[str(rank_num)]
			entry["is_player_snapshot"] = true
			entry["name"] = str(snap.get("holder_name", Global.player_name))
			entry["class"] = str(snap.get("class", cls))
			entry["character_class"] = str(snap.get("character_class", entry["class"]))
			entry["model_path"] = str(snap.get("model_path", ""))
			entry["outfit_dye_index"] = int(snap.get("outfit_dye_index", -1))
			entry["realm_index"] = int(snap.get("realm_index", r_idx))
			entry["sub_layer"] = int(snap.get("sub_layer", sub_l))
			entry["realm_text"] = str(snap.get("realm_text", entry["realm_text"]))
			entry["snapshot_max_hp"] = int(snap.get("snapshot_max_hp", 0))
			entry["snapshot_atk"] = int(snap.get("snapshot_atk", 0))
			entry["snapshot_def"] = int(snap.get("snapshot_def", 0))
			entry["snapshot_atk_speed"] = float(snap.get("snapshot_atk_speed", 1.0))
			entry["pvp_points"] = int(snap.get("pvp_points", opp_pts))
			entry["captured_time"] = str(snap.get("captured_time", ""))
			entry["floor_name"] = _lt_s("LDM_HOLDER_LINE", "{0} · Đài Chủ Trấn Giữ ({1} Danh Vọng)", [_ltx_s(str(reward_info["title"])), int(entry["pvp_points"])])

		top100_leaderboard.append(entry)

# Tạo danh sách 6 đối thủ PvP trong Top 100 ngay phía trên thứ hạng hiện tại để người chơi leo hạng nhận thưởng tăng dần
func refresh_pvp_opponents() -> void:
	_generate_top100_leaderboard()
	pvp_opponents.clear()
	var my_rank: int = clampi(Global.pvp_top_rank, 1, 100)
	var candidate_ranks: Array[int] = []
	var offsets: Array[int] = [1, 3, 6, 10, 15, 22]
	for off in offsets:
		var target_r: int = maxi(1, my_rank - off)
		if not (target_r in candidate_ranks):
			candidate_ranks.append(target_r)
	# Bổ sung nếu ở gần Top 1
	for r_fill in [1, 2, 3, 4, 5, 6]:
		if candidate_ranks.size() < 6 and not (r_fill in candidate_ranks):
			candidate_ranks.append(r_fill)
	candidate_ranks.sort()
	candidate_ranks.reverse() # Hiển thị từ hạng dễ tới hạng cao

	for r_num in candidate_ranks:
		var entry: Dictionary = top100_leaderboard[clampi(r_num - 1, 0, top100_leaderboard.size() - 1)].duplicate(true)
		pvp_opponents.append(entry)

func start_top100_rank_challenge(rank_num: int) -> void:
	if is_match_running:
		return
	_generate_top100_leaderboard()
	var idx: int = clampi(rank_num - 1, 0, top100_leaderboard.size() - 1)
	is_pvp_match = true
	_begin_arena_match(top100_leaderboard[idx])

func can_claim_daily_top100_reward() -> bool:
	var today: String = Time.get_date_string_from_system()
	var last_d: String = str(Global.pvp_daily_top100_claimed_date)
	return last_d.is_empty() or today > last_d

func claim_daily_top100_reward() -> Dictionary:
	if not can_claim_daily_top100_reward():
		return {"ok": false, "msg": _lt_s("LDM_ERR_CLAIMED_DAILY", "Hôm nay bạn đã nhận Bổng Lộc Top 100 rồi! Hãy quay lại vào ngày mai.")}
	var info: Dictionary = Global.get_top100_rank_reward(Global.pvp_top_rank)
	var stones: int = int(info["daily_stones"])
	if not Global.can_fit_linh_thach_value(stones, true):
		return {"ok": false, "msg": _lt_s("LDM_ERR_BAG_DAILY", "Túi đồ đã đầy! Hãy dọn túi trước khi nhận Bổng Lộc Top 100.")}
	Global.add_linh_thach_value(stones, true)
	Global.pvp_daily_top100_claimed_date = Time.get_date_string_from_system()
	GameSFX.play("heal", -1.0)
	return {
		"ok": true,
		"msg": _lt_s("LDM_DAILY_CLAIM_OK", "✦ Đã nhận Bổng Lộc Top 100 (Hạng #{0}): +{1} (Khóa)! ✦", [int(info["rank"]), _ltx_s(VatPham.format_linh_thach_price(stones))])
	}

func get_stage_reward_preview(stage_data: Dictionary) -> Dictionary:
	var q: String = str(stage_data.get("reward_quality", "Hạ phẩm"))
	var stones: int = int(stage_data.get("stone_reward", 50))
	var exp_val: int = int(stage_data.get("exp_reward", 50))
	var perm: Dictionary = stage_data.get("perm_item", {})
	var cong_phap: Dictionary = stage_data.get("cong_phap_item", {})

	var first_text: String = _lt_s("LDM_FIRST_REWARD", "Lần đầu: {0} (Khóa) + {1} Tu Vi", [_ltx_s(VatPham.format_linh_thach_price(stones)), exp_val])
	if not perm.is_empty():
		first_text += _lt_s("LDM_PILL_REWARD", "\n★ Đan Dược: {0} ({1})", [_ltx_s(str(perm.get("name", ""))), _ltx_s(str(perm.get("stat_label", "")))])
	if not cong_phap.is_empty():
		first_text += _lt_s("LDM_MAJOR_BOOK", "\n📜 Công Pháp Tầng Lớn: {0} ({1})", [_ltx_s(str(cong_phap.get("name", ""))), _ltx_s(str(cong_phap.get("stat_label", "")))])

	var repeat_text: String = _lt_s("LDM_REPEAT_REWARD", "Đánh lại: {0} (Khóa) + {1} Tu Vi", [_ltx_s(VatPham.format_linh_thach_price(int(stones * 0.35))), int(exp_val * 0.45)])
	return {
		"quality": q,
		"first_clear_text": first_text,
		"repeat_clear_text": repeat_text,
		"has_perm_pill": not perm.is_empty() or not cong_phap.is_empty()
	}

func get_highest_cleared() -> int:
	return Global.arena_highest_cleared

func get_daily_attempts() -> int:
	var today: String = Time.get_date_string_from_system()
	var last_d: String = str(Global.arena_last_reset_date)
	if last_d.is_empty() or today > last_d:
		Global.arena_last_reset_date = today
		Global.arena_daily_attempts = 3
	return Global.arena_daily_attempts

const MIN_ARENA_REALM_INDEX: int = 2 # Kim Đan Kỳ trở lên mới được mở & thi đấu Lôi Đài!

static func can_enter_arena() -> Dictionary:
	if Global.realm_index < MIN_ARENA_REALM_INDEX:
		return {
			"ok": false,
			"reason": _lt_s("LDM_GATE_KIMDAN", "⛔ Lôi Đài Luận Kiếm chỉ khai mở từ cảnh giới Kim Đan Kỳ trở lên! (Hiện tại: {0})", [_ltx_s(Global.get_realm_display_name())])
		}
	return {"ok": true, "reason": ""}

func start_challenge(stage_id: int) -> void:
	if is_match_running: return
	var gate := can_enter_arena()
	if not bool(gate["ok"]):
		var pls := get_tree().get_nodes_in_group("player")
		if not pls.is_empty() and pls[0].has_method("show_floating_text"):
			pls[0].call("show_floating_text", (pls[0] as Node3D).global_position + Vector3(0, 2.2, 0), str(gate["reason"]), Color(1.0, 0.55, 0.32))
		return
	var is_repeat: bool = stage_id <= get_highest_cleared()
	if is_repeat and get_daily_attempts() <= 0:
		return

	var idx: int = clampi(stage_id - 1, 0, stages.size() - 1)
	is_pvp_match = false
	_begin_arena_match(stages[idx])

func start_pvp_challenge(pvp_idx: int) -> void:
	if is_match_running or pvp_opponents.is_empty(): return
	var gate := can_enter_arena()
	if not bool(gate["ok"]):
		var pls := get_tree().get_nodes_in_group("player")
		if not pls.is_empty() and pls[0].has_method("show_floating_text"):
			pls[0].call("show_floating_text", (pls[0] as Node3D).global_position + Vector3(0, 2.2, 0), str(gate["reason"]), Color(1.0, 0.55, 0.32))
		return
	var idx: int = clampi(pvp_idx, 0, pvp_opponents.size() - 1)
	is_pvp_match = true
	_begin_arena_match(pvp_opponents[idx])

func _begin_arena_match(stage_dict: Dictionary) -> void:
	current_stage = stage_dict
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty(): return
	var p_node: Node = players[0]
	if p_node is Node3D:
		_spawn_3d_arena_opponent_and_duel(p_node as Node3D, stage_dict)

func _give_reward_item(item_dict: Dictionary) -> bool:
	var norm_item: Dictionary = VatPham.normalize_equipment_item(item_dict)
	var scene := get_tree().current_scene
	var char_ui = scene.find_child("CharacterUI", true, false) if scene else null
	var ok: bool = false
	if char_ui and char_ui.has_method("add_item"):
		ok = bool(char_ui.call("add_item", norm_item))
	else:
		ok = Global.add_item_to_inventory(norm_item)
	if not ok:
		# Fallback an toàn khi túi đồ đầy 49/49 ô: không để thất thoát thưởng Lôi Đài!
		var am := get_node_or_null("/root/AuctionManager")
		if am and am.has_method("_queue_pending_item") and not Global.player_name.is_empty():
			am.call("_queue_pending_item", Global.player_name, norm_item)
			am.call("save_auction_data")
			if is_instance_valid(active_player_3d) and active_player_3d.has_method("show_floating_text"):
				active_player_3d.call("show_floating_text", active_player_3d.global_position + Vector3(0, 2.2, 0), _lt_s("LDM_SENT_VAULT", "📦 Túi đầy — Đã gửi thưởng [{0}] vào Kho Chờ Đấu Giá!", [_ltx_s(str(norm_item.get("name", "Vật phẩm")))]), Color(1.0, 0.85, 0.35))
			return true
	return ok

# Triệu hồi trực tiếp NPC Tu Sĩ Thủ Đài 3D lên Lôi Đài để giao chiến thực tế với người chơi
func _spawn_3d_arena_opponent_and_duel(player3d: Node3D, stage_dict: Dictionary) -> void:
	var scene := get_tree().current_scene
	if not scene or not MONSTER_3D_SCENE:
		return

	if is_instance_valid(current_opponent_3d):
		current_opponent_3d.queue_free()
		current_opponent_3d = null

	is_match_running = true
	active_player_3d = player3d
	pre_match_hp = maxi(1, int(player3d.get("current_hp")))
	pre_match_mp = maxi(1, int(player3d.get("current_mp")))
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("set_arena_phasing"):
		nm.call("set_arena_phasing", true)

	# Đưa người chơi vào Lôi Đài Tiên Thành và hồi đầy HP/MP trước khi khai chiến
	if player3d.get("is_flying") == true and player3d.has_method("toggle_flight"):
		player3d.call("toggle_flight")
	if player3d.get("is_meditating") == true and player3d.has_method("stop_meditation"):
		player3d.call("stop_meditation")

	player3d.set("is_in_arena", true)
	player3d.set("current_hp", int(player3d.get("MAX_HP")))
	player3d.set("current_mp", int(player3d.get("MAX_MP")))
	var arena_center: Vector3 = get_arena_center()
	var player_duel_pos: Vector3 = _ground_duel_pos(arena_center + Vector3(-2.6, 0.25, 1.4))
	var opp_duel_pos: Vector3 = _ground_duel_pos(arena_center + Vector3(2.8, 0.25, -1.6))
	player3d.global_position = player_duel_pos
	if player3d.has_method("face_target_pos"):
		player3d.call("face_target_pos", opp_duel_pos)

	if is_instance_valid(arena_ring_mesh):
		arena_ring_mesh.global_position = arena_center
		arena_ring_mesh.visible = true

	var opp := MONSTER_3D_SCENE.instantiate() as CharacterBody3D
	opp.name = "ArenaOpponent3D"
	scene.add_child(opp)
	opp.global_position = opp_duel_pos
	opp.set("spawn_pos", opp_duel_pos)
	if opp.has_method("setup_as_arena_opponent"):
		opp.call("setup_as_arena_opponent", stage_dict)
	if opp.has_signal("arena_opponent_defeated"):
		opp.connect("arena_opponent_defeated", _on_3d_opponent_defeated, CONNECT_ONE_SHOT)

	current_opponent_3d = opp
	player3d.set("current_target", opp)
	SkillVFX3D.spawn_explosion(scene, opp_duel_pos + Vector3(0, 1.0, 0), Color(1.0, 0.82, 0.25), 2.5)

	arena_started.emit(stage_dict)
	GameSFX.play("sword", -2.0)

	if player3d.has_method("show_floating_text"):
		player3d.call(
			"show_floating_text",
			player3d.global_position + Vector3(0, 2.5, 0),
			_lt_s("LDM_BATTLE_START", "⚔ LÔI ĐÀI KHAI CHIẾN: Hãy xuất chiêu đánh bại {0}! ⚔", [_ltx_s(str(stage_dict.get("name", _lt_s("LDM_GUARDIAN_DEF", "Thủ Đài Tu Sĩ"))))]),
			Color(1.0, 0.88, 0.35)
		)

func _capture_player_combat_snapshot(player3d: Node3D, rank_num: int) -> Dictionary:
	var r_idx: int = clampi(int(player3d.get("realm_index")) if is_instance_valid(player3d) else Global.realm_index, 0, REALMS.size() - 1)
	var sub_l: int = clampi(int(player3d.get("sub_layer")) if is_instance_valid(player3d) else Global.sub_layer, 1, 9)
	var char_cls_full: String = str(player3d.get("character_class")) if is_instance_valid(player3d) else Global.selected_class
	var base_cls: String = str(player3d.call("get_base_class")) if (is_instance_valid(player3d) and player3d.has_method("get_base_class")) else Global.selected_class
	var snap_hp: int = maxi(100, int(player3d.get("MAX_HP")) if is_instance_valid(player3d) else 250)
	var snap_atk: int = maxi(15, int(player3d.call("get_total_atk")) if (is_instance_valid(player3d) and player3d.has_method("get_total_atk")) else 30)
	var snap_def: int = maxi(5, int(player3d.call("get_total_def")) if (is_instance_valid(player3d) and player3d.has_method("get_total_def")) else 12)
	var snap_spd: float = snappedf(float(player3d.call("get_total_atk_speed")) if (is_instance_valid(player3d) and player3d.has_method("get_total_atk_speed")) else 1.0, 0.01)
	var snap_combat_spd: float = round(float(player3d.call("get_combat_speed"))) if (is_instance_valid(player3d) and player3d.has_method("get_combat_speed")) else VatPham.calc_realm_base_combat_speed(r_idx, sub_l)
	var snap_armor_pierce: float = snappedf(float(player3d.call("get_total_armor_pierce")), 0.01) if (is_instance_valid(player3d) and player3d.has_method("get_total_armor_pierce")) else 0.0

	var snap_dye: int = int(player3d.get("outfit_dye_index")) if (is_instance_valid(player3d) and player3d.get("outfit_dye_index") != null) else Global.outfit_dye_index

	return {
		"rank": rank_num,
		"is_player_snapshot": true,
		"holder_name": Global.player_name if not Global.player_name.is_empty() else "Đạo Hữu",
		"class": base_cls,
		"character_class": char_cls_full,
		"outfit_dye_index": snap_dye,
		"realm_index": r_idx,
		"sub_layer": sub_l,
		"realm_text": "%s Tầng %d" % [REALMS[r_idx], sub_l],
		"snapshot_max_hp": snap_hp,
		"snapshot_atk": snap_atk,
		"snapshot_def": snap_def,
		"snapshot_atk_speed": snap_spd,
		"snapshot_combat_speed": snap_combat_spd,
		"snapshot_armor_pierce": snap_armor_pierce,
		"pvp_points": Global.pvp_points,
		"captured_time": Time.get_datetime_string_from_system()
	}

func _on_3d_opponent_defeated(_opp: Node3D) -> void:
	if not is_match_running:
		return
	_finish_3d_arena_match(true)

func on_player_defeated() -> void:
	if not is_match_running:
		return
	_finish_3d_arena_match(false)

func _finish_3d_arena_match(won: bool) -> void:
	if not is_match_running:
		return
	is_match_running = false
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("set_arena_phasing"):
		nm.call("set_arena_phasing", false)
	if is_instance_valid(arena_ring_mesh):
		arena_ring_mesh.visible = false

	var player3d: Node3D = active_player_3d
	if not is_instance_valid(player3d):
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node3D:
			player3d = players[0] as Node3D

	# Gỡ target của người chơi TRƯỚC khi giải phóng NPC đối thủ để không bao giờ giữ <Freed Object>
	if is_instance_valid(player3d):
		player3d.set("current_target", null)

	if is_instance_valid(current_opponent_3d) and not won:
		current_opponent_3d.queue_free()
	current_opponent_3d = null
	if not won:
		var cur_sc := get_tree().current_scene if get_tree() else null
		if cur_sc:
			for child in cur_sc.get_children():
				if is_instance_valid(child) and child.name.begins_with("ArenaOpponent3D"):
					child.queue_free()

	if is_instance_valid(player3d):
		player3d.set("is_in_arena", false)
		player3d.set("stun_timer", 0.0)
		player3d.set("_cc_immune_timer", 0.0)
		player3d.set("slow_timer", 0.0)
		player3d.set("slow_mult", 1.0)
		player3d.set("burn_timer", 0.0)
		player3d.set("burn_dmg_per_sec", 0)
		if not won:
			player3d.set("current_state", 0)
			player3d.set("current_hp", maxi(1, int(player3d.get("MAX_HP"))))
			player3d.set("current_mp", maxi(1, int(player3d.get("MAX_MP"))))
			if player3d.has_method("update_player_overhead_ui"):
				player3d.call("update_player_overhead_ui")
			if player3d.has_method("save_data_to_global"):
				player3d.call("save_data_to_global")

	var stage_dict: Dictionary = current_stage
	if is_pvp_match:
		if won:
			GameSFX.play("heal", -1.0)
			var opp_rank: int = clampi(int(stage_dict.get("top_rank", Global.pvp_top_rank)), 1, 100)
			var old_rank: int = Global.pvp_top_rank
			var gain_pts: int = int(stage_dict.get("win_points", 25))
			Global.pvp_points += gain_pts
			Global.pvp_wins += 1

			if opp_rank < Global.pvp_top_rank:
				Global.pvp_top_rank = opp_rank

			# Lưu chỉ số sức mạnh tại thời điểm chiến thắng và thay thế vào đúng Hạng vừa đánh bại (VD: Hạng 50)
			var snap_record: Dictionary = _capture_player_combat_snapshot(player3d, opp_rank)
			Global.record_pvp_top100_occupation(opp_rank, snap_record)
			var nm_pvp := get_node_or_null("/root/NetworkManager")
			if nm_pvp and nm_pvp.has_method("send_pvp_top100_occupation"):
				nm_pvp.call("send_pvp_top100_occupation", opp_rank, snap_record)

			var rank_reward: Dictionary = Global.get_top100_rank_reward(Global.pvp_top_rank)
			var stones: int = int(rank_reward["match_stones"])
			var exp_gain_pvp: int = int(stage_dict.get("exp_reward", 150))

			Global.add_linh_thach_value(stones, true)
			if is_instance_valid(player3d) and player3d.has_method("add_exp"):
				player3d.call("add_exp", exp_gain_pvp)
			if is_instance_valid(player3d) and player3d.has_method("save_data_to_global"):
				player3d.call("save_data_to_global", true)

			var rank_up_str: String = _lt_s("LDM_RANK_CAPTURED", " (Chiếm Đài Hạng #{0}!)", [opp_rank]) if opp_rank <= old_rank else _lt_s("LDM_RANK_CUR", " (Hạng #{0})", [Global.pvp_top_rank])
			var msg := _lt_s("LDM_PVP_WIN", "👑 ĐẮC THẮNG PVP{0} [Lưu Phân Thân HP:{1} · ATK:{2} · DEF:{3}] | +{4} (Khóa)", [
				rank_up_str, int(snap_record["snapshot_max_hp"]), int(snap_record["snapshot_atk"]), int(snap_record["snapshot_def"]),
				_ltx_s(VatPham.format_linh_thach_price(stones))
			])
			if is_instance_valid(player3d) and player3d.has_method("show_floating_text"):
				player3d.call("show_floating_text", player3d.global_position + Vector3(0, 2.6, 0), msg, Color(0.35, 1.0, 0.75))
			CelebrationPopupUI.show_loi_dai_victory({
				"mode": "pvp",
				"opponent_name": _ltx_s(str(stage_dict.get("name", _lt_s("LDM_MASTER_DEF", "Cao Thủ Lôi Đài")))),
				"old_rank": old_rank,
				"new_rank": Global.pvp_top_rank,
				"pvp_points_gain": gain_pts,
				"stones": stones,
				"stone_quality": "Hạ phẩm",
				"daily_stones": int(rank_reward.get("daily_stones", 0)),
				"exp_gain": exp_gain_pvp,
				"snapshot": snap_record,
				"items": []
			})
			refresh_pvp_opponents()
			arena_ended.emit(true, stage_dict, msg)
			return
		else:
			GameSFX.play("slam", -3.0)
			var loss_pts: int = int(stage_dict.get("lose_points", 12))
			Global.pvp_points = max(800, Global.pvp_points - loss_pts)
			Global.pvp_losses += 1
			if is_instance_valid(player3d) and player3d.has_method("save_data_to_global"):
				player3d.call("save_data_to_global")
			var msg := _lt_s("LDM_PVP_LOSS", "Thất bại PvP! -{0} Danh Vọng (Hãy nâng cấp cảnh giới hoặc trang bị)", [loss_pts])
			if is_instance_valid(player3d) and player3d.has_method("show_floating_text"):
				player3d.call("show_floating_text", player3d.global_position + Vector3(0, 2.6, 0), msg, Color(1.0, 0.35, 0.35))
			arena_ended.emit(false, stage_dict, msg)
		refresh_pvp_opponents()
		return

	if won:
		GameSFX.play("heal", -1.0)
		var cleared: int = get_highest_cleared()
		var stage_id: int = int(stage_dict.get("id", 1))
		var is_first_clear: bool = stage_id > cleared
		var stones: int = int(stage_dict.get("stone_reward", 50))
		var exp_gain: int = int(stage_dict.get("exp_reward", 50))
		if not is_first_clear:
			stones = int(stones * 0.35)
			exp_gain = int(exp_gain * 0.45)
			Global.arena_daily_attempts = max(0, get_daily_attempts() - 1)
		else:
			Global.arena_highest_cleared = stage_id

		if stones > 0:
			Global.add_linh_thach_value(stones, true)
		if is_instance_valid(player3d) and player3d.has_method("add_exp"):
			player3d.call("add_exp", exp_gain)

		var awarded_items: Array[Dictionary] = []
		var perm_item: Dictionary = stage_dict.get("perm_item", {})
		if is_first_clear and not perm_item.is_empty():
			var pill_to_add: Dictionary = perm_item.duplicate(true)
			pill_to_add["count"] = 1
			pill_to_add["stackable"] = true
			_give_reward_item(pill_to_add)
			awarded_items.append(pill_to_add)

		var cong_phap: Dictionary = stage_dict.get("cong_phap_item", {})
		if is_first_clear and not cong_phap.is_empty():
			var cp_to_add: Dictionary = cong_phap.duplicate(true)
			_give_reward_item(cp_to_add)
			awarded_items.append(cp_to_add)

		if is_instance_valid(player3d) and player3d.has_method("save_data_to_global"):
			player3d.call("save_data_to_global", true)

		var summary := _lt_s("LDM_TOWER_WIN", "VƯỢT TẦNG {0}! +{1} (Khóa), +{2} Tu Vi", [stage_id, _ltx_s(VatPham.format_linh_thach_price(stones)), exp_gain])
		if is_instance_valid(player3d) and player3d.has_method("show_floating_text"):
			player3d.call("show_floating_text", player3d.global_position + Vector3(0, 2.6, 0), summary, Color.GOLD)
		CelebrationPopupUI.show_loi_dai_victory({
			"mode": "pve",
			"stage_id": stage_id,
			"is_first_clear": is_first_clear,
			"floor_name": _ltx_s(str(stage_dict.get("floor_name", _lt_s("LDM_FLOOR_SHORT", "Tầng {0}", [stage_id])))),
			"opponent_name": _ltx_s(str(stage_dict.get("name", _lt_s("LDM_GUARDIAN_SHORT", "Thủ Đài")))),
			"realm_text": _ltx_s(str(stage_dict.get("realm_text", ""))),
			"stones": stones,
			"stone_quality": "Hạ phẩm",
			"exp_gain": exp_gain,
			"items": awarded_items
		})
		arena_ended.emit(true, stage_dict, summary)
	else:
		GameSFX.play("slam", -3.0)
		var summary := _lt_s("LDM_TOWER_LOSS", "Khiêu chiến Tầng {0} thất bại! Hãy nâng cấp Tu Vi & Pháp Bảo.", [int(stage_dict.get("id", 1))])
		if is_instance_valid(player3d) and player3d.has_method("show_floating_text"):
			player3d.call("show_floating_text", player3d.global_position + Vector3(0, 2.6, 0), summary, Color(1.0, 0.35, 0.35))
		arena_ended.emit(false, stage_dict, summary)
