extends CharacterBody3D
class_name RemotePlayer3D

# Avatar đại diện cho Người Chơi khác trên mạng (có thể bấm chỉ định mục tiêu & PK trong Bí Cảnh / khi bật PK)
var peer_id: int = 0
var player_name: String = "Đạo Hữu"
var player_class: String = "Kiếm Tu"
var realm_name: String = "Luyện Khí Tầng 1"
var party_id: String = ""
var gender: String = "Nam"
var dye_index: int = -1
var realm_index: int = 0
var mount_id: String = ""
var is_flying: bool = false
var companion_pet_id: String = ""
var current_hp: int = 200
var max_hp: int = 200
var current_mp: int = 200
var max_mp: int = 200
var combat_speed: float = 0.0
var current_state: int = 0 # 6 = DEAD (đồng bộ quy ước với Monster3D)

var overhead_label: Label3D = null
var overhead_title_label: Label3D = null
var armor_set_id: String = ""
var remote_title_id: String = ""
var _remote_meditate_aura_on: bool = false
var _remote_wp_sub_idx: int = -1
var _remote_wp_enh_lv: int = 0
var _remote_arm_enh_lv: int = 0
var _target_pos: Vector3 = Vector3.ZERO
var _target_rot_y: float = 0.0
var _est_velocity: Vector3 = Vector3.ZERO
var _snapshots: Array[Dictionary] = []
var _render_time_ms: float = 0.0
var _last_pkt_recv_ms: int = 0
const INTERP_DELAY_MS: float = 90.0
var _has_target_transform: bool = false
var _current_anim: String = ""
var _last_skill_tag: String = ""
var _vfx_received_count: int = 0
var _remote_anim_player: AnimationPlayer = null
var _current_model_path: String = ""
var _equipped_weapon_node: Node3D = null
var _lod_timer: float = 0.0
var _shadow_stripped: bool = false
var _is_model_culled: bool = false
var _is_showcase_culled: bool = false

# Hệ thống đồng bộ Đồ Khoe (Pháp Tướng, Thú Cưỡi 3D, Đằng Vân, Linh Thú Đồng Hành) có Mobile Crowd LOD
var _remote_realm_aura: RealmAura3D = null
var _remote_mount_root: Node3D = null
var _remote_mount_anim: AnimationPlayer = null
var _remote_mount_aura: Node3D = null
var _remote_mount_cur_anim: String = ""
var _remote_cloud_mount: CelestialCloudMount = null
var _remote_pet_root: Node3D = null
var _remote_pet_anim: AnimationPlayer = null
var _remote_pet_cur_anim: String = ""
var _remote_saddle_offset: Vector3 = Vector3.ZERO

static var _weapon_offsets_cache: ConfigFile = null
static var _beast_scene_cache: Dictionary = {}
static var _cloud_scene_cache: PackedScene = null

const REMOTE_WEAPON_SCENES: Dictionary = {
	"Thanh Vân Kiếm": "res://player/thanh_van_kiem_weapon.tscn",
	"Phất Trần": "res://player/phat_tran_weapon.tscn",
	"Thần Côn": "res://player/than_con_weapon.tscn",
	"Thần Búa": "res://player/than_bua_weapon.tscn"
}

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

func _ready() -> void:
	add_to_group("remote_player")
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed"):
		loc.connect("language_changed", func(_l: String): _update_overhead())
	collision_layer = 2
	collision_mask = 0
	_lod_timer = randf_range(0.05, 0.35)
	if not has_node("ClickCollision3D"):
		var col := CollisionShape3D.new()
		col.name = "ClickCollision3D"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.55
		cap.height = 1.9
		col.shape = cap
		col.position = Vector3(0.0, 0.95, 0.0)
		add_child(col)
	_target_pos = global_position
	_target_rot_y = rotation.y
	if _is_mobile_client():
		var m := get_node_or_null("RemoteModel3D")
		if m:
			_strip_remote_shadows_recursive(m)
			_shadow_stripped = true

func _exit_tree() -> void:
	if is_instance_valid(_remote_pet_root):
		_remote_pet_root.queue_free()
		_remote_pet_root = null
	_remote_pet_anim = null

func _is_mobile_client() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

func _strip_remote_shadows_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_strip_remote_shadows_recursive(ch)

func _update_crowd_lod() -> void:
	var tree := get_tree()
	if not tree:
		return
	var model := get_node_or_null("RemoteModel3D") as Node3D
	if model and not _shadow_stripped and _is_mobile_client():
		_strip_remote_shadows_recursive(model)
		_shadow_stripped = true

	var players := tree.get_nodes_in_group("player")
	if players.is_empty() or not (players[0] is Node3D):
		return
	var local_pos: Vector3 = (players[0] as Node3D).global_position
	var mobile: bool = _is_mobile_client()
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var user_limit: int = int(osm.get("max_visible_players")) if osm else (5 if mobile else 0)
	var show_names_cfg: bool = bool(osm.get("show_overhead_names")) if osm else true
	var max_dist: float = 42.0 if mobile else 115.0
	var label_dist: float = 24.0 if mobile else 60.0
	var max_visible: int = 99999
	# Mobile Crowd Showcase Budget: ưu tiên hiển thị ĐẦY ĐỦ Pháp Tướng + Linh Thú Đồng Hành + Hào Quang Thú
	# trong giới hạn người chơi mà người dùng chọn (5 / 10 / Toàn bộ) để vừa khoe vừa mượt FPS!
	var showcase_dist: float = 26.0 if mobile else 55.0
	var max_showcase: int = 6 if mobile else 18
	if user_limit == 5:
		max_visible = 5
		max_showcase = 5
		max_dist = 42.0 if mobile else 110.0
	elif user_limit == 10:
		max_visible = 10
		max_showcase = 6 if mobile else 10
		max_dist = 52.0 if mobile else 125.0
	else:
		# 0 = Toàn bộ người chơi trong tầm tải map
		max_visible = 99999
		max_showcase = 8 if mobile else 24
		max_dist = 80.0 if mobile else 160.0

	var dist_sq: float = global_position.distance_squared_to(local_pos)
	var show_model: bool = dist_sq <= (max_dist * max_dist)
	var closer_count: int = 0
	if show_model:
		var my_id: int = peer_id if peer_id > 0 else get_instance_id()
		for rp in tree.get_nodes_in_group("remote_player"):
			if rp == self or not (rp is Node3D):
				continue
			var rp_d2: float = (rp as Node3D).global_position.distance_squared_to(local_pos)
			var rp_peer: int = int(rp.get("peer_id")) if rp.get("peer_id") != null else 0
			var rp_id: int = rp_peer if rp_peer > 0 else rp.get_instance_id()
			if rp_d2 < dist_sq - 0.001 or (absf(rp_d2 - dist_sq) <= 0.001 and rp_id < my_id):
				closer_count += 1
				if closer_count >= max_visible:
					show_model = false
					break

	var nm_arena := get_node_or_null("/root/NetworkManager")
	var arena_phased: bool = nm_arena != null and bool(nm_arena.get("arena_phase_hide_remote_players"))
	if arena_phased:
		show_model = false
	var show_showcase: bool = show_model and (dist_sq <= showcase_dist * showcase_dist) and (closer_count < max_showcase)
	var was_culled: bool = _is_model_culled
	_is_model_culled = not show_model
	_is_showcase_culled = not show_showcase
	if was_culled and not _is_model_culled and _has_target_transform:
		global_position = _target_pos
		rotation.y = _target_rot_y
		var now_u: int = Time.get_ticks_msec()
		_snapshots = [{"t": now_u, "pos": _target_pos, "rot": _target_rot_y}]
		_render_time_ms = float(now_u)
		_est_velocity = Vector3.ZERO
	if model:
		model.visible = show_model
	if not is_instance_valid(_remote_anim_player) and model:
		_remote_anim_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if is_instance_valid(_remote_anim_player):
		_remote_anim_player.active = show_model
	if is_instance_valid(_remote_mount_root):
		_remote_mount_root.visible = show_model
	if is_instance_valid(_remote_mount_anim):
		_remote_mount_anim.active = show_model
	if is_instance_valid(_remote_mount_aura):
		_remote_mount_aura.visible = show_showcase
	if is_instance_valid(_remote_cloud_mount):
		_remote_cloud_mount.visible = show_model and is_flying and mount_id.is_empty()
	if is_instance_valid(_remote_realm_aura):
		_remote_realm_aura.set_showcase_visible(show_showcase and realm_index > 0)
	if is_instance_valid(_remote_pet_root):
		_remote_pet_root.visible = show_showcase
	if is_instance_valid(_remote_pet_anim):
		_remote_pet_anim.active = show_showcase
	var want_med_aura: bool = show_showcase and (_current_anim == "meditate")
	if want_med_aura != _remote_meditate_aura_on:
		_remote_meditate_aura_on = want_med_aura
		if want_med_aura:
			var in_city: bool = Vector2(global_position.x, global_position.z).length() <= 28.0 and tree.current_scene != null and tree.current_scene.scene_file_path.ends_with("map_tien_thanh.tscn")
			SkillVFX3D.spawn_meditation_aura(self, in_city)
		else:
			SkillVFX3D.stop_meditation_aura(self)
	var chat_bubble := get_node_or_null("ChatBubble3D") as Node3D
	if is_instance_valid(chat_bubble) and not show_model:
		chat_bubble.visible = false
	if not is_instance_valid(overhead_label):
		overhead_label = get_node_or_null("RemoteOverheadLabel3D") as Label3D
	if is_instance_valid(overhead_label):
		# Khi ẩn bớt mô hình 3D để tối ưu FPS (5 / 10 người), VẪN giữ hiển thị Tên nhân vật để biết số lượng người xung quanh!
		# Riêng khi vào Lôi Đài (arena_phased) vẫn ẩn tuyệt đối cả thân lẫn tên.
		var name_range: float = maxf(label_dist, max_dist)
		var show_name: bool = (not arena_phased) and show_names_cfg and (dist_sq <= name_range * name_range)
		var show_bars: bool = (not arena_phased) and show_model and (dist_sq <= label_dist * label_dist)
		overhead_label.visible = show_name
		if show_name:
			if show_model:
				_update_remote_overhead_height()
				overhead_label.modulate.a = 1.0
			else:
				# Ẩn thân 3D -> đặt Tên gọn ngang tầm đầu đứng & dịu nhẹ độ sáng để không rối mắt
				overhead_label.position.y = 1.85
				overhead_label.modulate.a = 0.86
		if is_instance_valid(overhead_title_label):
			overhead_title_label.visible = show_bars and show_names_cfg and (not remote_title_id.is_empty())
		var bars := get_node_or_null("OverheadBars3D") as Node3D
		if is_instance_valid(bars):
			bars.visible = show_bars

func _physics_process(delta: float) -> void:
	_lod_timer -= delta
	if _lod_timer <= 0.0:
		_lod_timer = 0.25
		_update_crowd_lod()

func _process(delta: float) -> void:
	if not _has_target_transform:
		_tick_remote_mount_and_pet(delta, false)
		return
	if _is_model_culled or _snapshots.is_empty():
		global_position = _target_pos
		rotation.y = _target_rot_y
		return
	var dist_sq: float = global_position.distance_squared_to(_target_pos)
	if dist_sq > 144.0:
		global_position = _target_pos
		rotation.y = _target_rot_y
		_est_velocity = Vector3.ZERO
		_snapshots = [_snapshots[-1]]
		_render_time_ms = float(_snapshots[-1]["t"]) - INTERP_DELAY_MS
		_tick_remote_mount_and_pet(delta, false)
		return

	# Khi người chơi từ xa đã dừng di chuyển (> 260ms không có gói mới hoặc chỉ còn 1 snapshot dừng):
	# Tuyệt đối KHÔNG tua ngược _render_time_ms hay ngoại suy -> đứng im tuyệt đối 100%, chịu được jitter 4G khi chạy!
	var idle_ms: int = Time.get_ticks_msec() - _last_pkt_recv_ms
	if _snapshots.size() <= 1 or idle_ms > 260:
		_est_velocity = Vector3.ZERO
		if _snapshots.size() > 1:
			_snapshots = [_snapshots[-1]]
		_render_time_ms = float(_snapshots[-1]["t"])
		if dist_sq < 0.000025:
			global_position = _target_pos
		else:
			global_position = global_position.lerp(_target_pos, minf(1.0, delta * 18.0))
		if absf(angle_difference(rotation.y, _target_rot_y)) < 0.005:
			rotation.y = _target_rot_y
		else:
			rotation.y = lerp_angle(rotation.y, _target_rot_y, minf(1.0, delta * 18.0))
		_tick_remote_mount_and_pet(delta, dist_sq > 0.01)
		return

	# Snapshot Buffer Interpolation khi đang di chuyển liên tục (chỉ bắt kịp nếu trễ > 450ms, KHÔNG BAO GIỜ tua ngược về quá khứ!)
	var latest_t: float = float(_snapshots[-1]["t"])
	var drift: float = (latest_t - INTERP_DELAY_MS) - _render_time_ms
	if drift > 450.0:
		_render_time_ms = latest_t - INTERP_DELAY_MS
	else:
		var time_scale: float = 1.0
		if drift > 90.0:
			time_scale = 1.16
		elif drift < -45.0:
			time_scale = 0.88
		_render_time_ms = minf(latest_t + 70.0, _render_time_ms + delta * 1000.0 * time_scale)

	while _snapshots.size() >= 3 and float(_snapshots[1]["t"]) <= _render_time_ms:
		_snapshots.remove_at(0)

	if _snapshots.size() >= 2 and _render_time_ms <= latest_t:
		var idx: int = 0
		while idx < _snapshots.size() - 2 and float(_snapshots[idx + 1]["t"]) < _render_time_ms:
			idx += 1
		var s0: Dictionary = _snapshots[idx]
		var s1: Dictionary = _snapshots[idx + 1]
		var span: float = maxf(1.0, float(s1["t"]) - float(s0["t"]))
		var alpha: float = clampf((_render_time_ms - float(s0["t"])) / span, 0.0, 1.0)
		var desired_pos: Vector3 = (s0["pos"] as Vector3).lerp(s1["pos"] as Vector3, alpha)
		var desired_rot: float = lerp_angle(float(s0["rot"]), float(s1["rot"]), alpha)
		global_position = global_position.lerp(desired_pos, minf(1.0, delta * 24.0))
		rotation.y = lerp_angle(rotation.y, desired_rot, minf(1.0, delta * 24.0))
	elif _est_velocity.length_squared() > 0.04:
		var over_sec: float = clampf((_render_time_ms - latest_t) * 0.001, 0.0, 0.07)
		var extrap_pos: Vector3 = _target_pos + _est_velocity * over_sec * maxf(0.0, 1.0 - over_sec * 8.0)
		global_position = global_position.lerp(extrap_pos, minf(1.0, delta * 18.0))
		rotation.y = lerp_angle(rotation.y, _target_rot_y, minf(1.0, delta * 18.0))
	else:
		global_position = global_position.lerp(_target_pos, minf(1.0, delta * 18.0))
		rotation.y = lerp_angle(rotation.y, _target_rot_y, minf(1.0, delta * 18.0))
	_tick_remote_mount_and_pet(delta, _est_velocity.length_squared() > 0.12 or dist_sq > 0.02)

func apply_network_transform(pos: Vector3, rot_y: float, anim_name: String) -> void:
	var now_ms: int = Time.get_ticks_msec()
	_last_pkt_recv_ms = now_ms
	var pkt_t: int = now_ms
	var clean_anim: String = anim_name.strip_edges()
	var is_still_anim: bool = clean_anim in ["idle", "meditate", "death", "mine", "gather"]

	if not _snapshots.is_empty():
		var last_s: Dictionary = _snapshots[-1]
		if pkt_t <= int(last_s["t"]):
			pkt_t = int(last_s["t"]) + 20
		var delta_pos: Vector3 = pos - (last_s["pos"] as Vector3)
		var moved_sq: float = delta_pos.length_squared()
		if is_still_anim or moved_sq < 0.0009:
			_est_velocity = Vector3.ZERO
		else:
			var dt_sec: float = maxf(0.02, float(pkt_t - int(last_s["t"])) * 0.001)
			var v: Vector3 = delta_pos / dt_sec
			_est_velocity = _est_velocity.lerp(v.limit_length(16.0), 0.45)
	else:
		_est_velocity = Vector3.ZERO

	if is_still_anim and _has_target_transform and pos.distance_squared_to(_target_pos) < 0.01:
		# Vừa dừng hẳn: xóa các snapshot chạy trước đó để tuyệt đối không bao giờ lùi lại!
		_snapshots = [{"t": pkt_t, "pos": pos, "rot": rot_y}]
		_render_time_ms = float(pkt_t)
	else:
		_snapshots.append({"t": pkt_t, "pos": pos, "rot": rot_y})
		if _snapshots.size() > 16:
			_snapshots.remove_at(0)

	_target_pos = pos
	_target_rot_y = rot_y
	if not _has_target_transform:
		global_position = pos
		rotation.y = rot_y
		_render_time_ms = float(pkt_t) - INTERP_DELAY_MS
		_has_target_transform = true
	play_remote_animation(clean_anim)

const REMOTE_ANIM_MAP: Dictionary = {
	"idle": "idle",
	"run": "run",
	"walk": "walk",
	"slash": "slash",
	"spell_cast": "palm_push",
	"meditate": "meditate",
	"mine": "mine",
	"gather": "gather",
	"hit": "hit",
	"death": "death",
	"palm_push": "palm_push",
	"sword_point": "sword_point",
	"overhead_slam": "overhead_slam",
	"spin_sweep": "spin_sweep",
	"power_up_buff": "power_up_buff",
	"savage_charge": "savage_charge",
	"sky_summon_ult": "sky_summon_ult",
	"fly_cloud": "fly_cloud",
	"jump": "jump",
	"ride_beast": "ride_beast",
	"ride_beast_wide": "ride_beast_wide",
	"ride_attack": "ride_attack",
	"ride_attack_wide": "ride_attack_wide",
	"ride_cast": "ride_cast",
	"ride_cast_wide": "ride_cast_wide"
}

func play_remote_animation(anim_name: String) -> void:
	var clean: String = anim_name.strip_edges()
	if clean.is_empty():
		return
	if not is_instance_valid(_remote_anim_player):
		var model := get_node_or_null("RemoteModel3D")
		if model:
			_remote_anim_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not is_instance_valid(_remote_anim_player):
		return
	var target_anim: String = REMOTE_ANIM_MAP.get(clean, clean)
	current_state = 6 if clean == "death" else 0
	if clean == "death" and _current_anim == "death":
		# Giữ nguyên tư thế nằm gục sau khi kết thúc hoạt ảnh death, không phát lại từ đầu khi nhận gói mạng tiếp theo!
		return
	if _current_anim == clean and _remote_anim_player.is_playing() and _remote_anim_player.current_animation == target_anim:
		return
	_current_anim = clean
	var want_med_now: bool = (clean == "meditate") and (not _is_showcase_culled) and (not _is_model_culled)
	if want_med_now != _remote_meditate_aura_on:
		_remote_meditate_aura_on = want_med_now
		if want_med_now:
			var sc_now := get_tree().current_scene if get_tree() else null
			var in_city_now: bool = Vector2(global_position.x, global_position.z).length() <= 28.0 and sc_now != null and sc_now.scene_file_path.ends_with("map_tien_thanh.tscn")
			SkillVFX3D.spawn_meditation_aura(self, in_city_now)
		else:
			SkillVFX3D.stop_meditation_aura(self)
	if not mount_id.is_empty() and is_instance_valid(_remote_mount_anim):
		if clean in ["ride_attack", "ride_attack_wide"]:
			_play_remote_mount_anim("attack")
		elif clean in ["ride_cast", "ride_cast_wide"]:
			_play_remote_mount_anim("skill")
	if _remote_anim_player.has_animation(target_anim):
		if clean in ["idle", "run", "walk", "meditate", "fly_cloud", "ride_beast", "ride_beast_wide"]:
			_remote_anim_player.get_animation(target_anim).loop_mode = Animation.LOOP_LINEAR
		else:
			_remote_anim_player.get_animation(target_anim).loop_mode = Animation.LOOP_NONE
		_remote_anim_player.play(target_anim, 0.12)
	elif _remote_anim_player.has_animation(clean):
		_remote_anim_player.play(clean, 0.12)

func _get_remote_evo_level() -> int:
	# Tính bậc tiến hóa kỹ năng theo Cảnh Giới đã đồng bộ của người chơi khác (giống Player3D!)
	var r_idx: int = 0
	for i in range(Global.REALM_NAMES.size()):
		if realm_name.begins_with(Global.REALM_NAMES[i]):
			r_idx = i
			break
	if r_idx >= 7:
		return 3
	if r_idx >= 5:
		return 2
	if r_idx >= 3:
		return 1
	return 0

func _get_remote_skill_sfx(skill_tag: String) -> String:
	match skill_tag:
		"kiem_0", "sword_slash": return "sfx_sword_slash"
		"kiem_1": return "sfx_phi_kiem"
		"kiem_2": return "sfx_da_trong_kiem"
		"kiem_3": return "sfx_kiem_tran"
		"kiem_4", "ult": return "sfx_khai_thien_mon"
		"phap_0": return "sfx_palm_cast"
		"phap_1": return "sfx_dan_loi"
		"phap_2": return "sfx_bang_suong"
		"phap_3": return "sfx_bat_quai_hoa"
		"phap_4": return "sfx_thai_co_loi"
		"the_0": return "sfx_staff_swing"
		"the_1": return "sfx_phach_son_con"
		"the_2": return "sfx_kim_cang_the"
		"the_3": return "sfx_man_hoang_xung"
		"the_4": return "sfx_dinh_hai_cham"
		"dan_0": return "sfx_palm_cast"
		"dan_1": return "sfx_chan_hoa"
		"dan_2": return "sfx_bao_dinh"
		"dan_3": return "sfx_cuong_bao_an"
		"dan_4": return "sfx_van_linh_sen"
		"khi_0": return "sfx_staff_swing"
		"khi_1": return "sfx_phi_chuy"
		"khi_2": return "sfx_loi_bua"
		"khi_3": return "sfx_giap_ho_than"
		"khi_4": return "sfx_van_binh"
		"tran_0": return "sfx_palm_cast"
		"tran_1": return "sfx_tran_an"
		"tran_2": return "sfx_dinh_than_tran"
		"tran_3": return "sfx_tu_linh_tran"
		"tran_4": return "sfx_cuu_cung_sat"
		_: return ""

func play_remote_skill_vfx(skill_tag: String, origin: Vector3, forward: Vector3, target_pos: Vector3) -> void:
	_last_skill_tag = skill_tag
	_vfx_received_count += 1
	var is_ult: bool = ("4" in skill_tag) or ("ult" in skill_tag)
	if not SkillVFX3D.should_spawn_remote_vfx(is_ult):
		return
	var parent_node := get_parent()
	if not is_instance_valid(parent_node):
		return
	var r_evo: int = _get_remote_evo_level()
	var sfx_key: String = _get_remote_skill_sfx(skill_tag)
	if not sfx_key.is_empty():
		GameSFX.play_3d(sfx_key, origin, -6.5 if is_ult else -8.5, 0.10)
	var fwd: Vector3 = forward.normalized() if forward.length_squared() > 0.001 else Vector3.FORWARD
	match skill_tag:
		"kiem_0", "sword_slash":
			SkillVFX3D.spawn_sword_slash(parent_node, origin, fwd, Color(1.0, 0.88, 0.25), 2.0)
		"kiem_1":
			SkillVFX3D.spawn_flying_sword(parent_node, origin, fwd, Color(0.2, 0.8, 1.0), 14.0, 9.0, 0, null, null, r_evo)
		"kiem_2":
			SkillVFX3D.spawn_fan_swords(parent_node, origin, fwd, Color(1.0, 0.85, 0.25), null, 0, null, r_evo)
		"kiem_3":
			SkillVFX3D.spawn_sword_array(parent_node, target_pos, 3.0, 3.5, 0, Color(0.2, 0.85, 0.7), r_evo, null)
		"kiem_4", "ult":
			SkillVFX3D.spawn_colossal_greatsword(parent_node, target_pos, 4.0, 0, Color(1.0, 0.45, 0.15), r_evo)
		"phap_0":
			SkillVFX3D.spawn_magic_bullet(parent_node, origin, fwd, Color(0.75, 0.35, 1.0), null, 0, null)
		"phap_1":
			SkillVFX3D.spawn_lightning_strike(parent_node, target_pos, 0, null, 1.0, r_evo)
		"phap_2":
			SkillVFX3D.spawn_frost_burst(parent_node, target_pos, 0, r_evo)
		"phap_3":
			SkillVFX3D.spawn_fire_ring(parent_node, self, 3.8, 0, r_evo)
		"phap_4":
			SkillVFX3D.spawn_ancient_thunder(parent_node, target_pos, 0, r_evo)
		"the_0":
			SkillVFX3D.spawn_heavy_swing(parent_node, origin, fwd)
		"the_1":
			SkillVFX3D.spawn_ground_slam(parent_node, origin, fwd, 0, r_evo)
		"the_2":
			SkillVFX3D.spawn_golden_body_buff(parent_node, self, 0, 5.5, r_evo)
		"the_3":
			SkillVFX3D.spawn_savage_dash(parent_node, origin, fwd, 0, r_evo)
		"the_4":
			SkillVFX3D.spawn_colossal_staff(parent_node, target_pos, 0, r_evo)
		"dan_0":
			SkillVFX3D.spawn_fire_spark(parent_node, origin, fwd, null, 0, null)
		"dan_1":
			SkillVFX3D.spawn_fire_orb(parent_node, origin, fwd, null, 0, null, r_evo)
		"dan_2":
			SkillVFX3D.spawn_exploding_cauldron(parent_node, target_pos, 0, r_evo)
		"dan_3":
			SkillVFX3D.spawn_alchemy_buff(parent_node, self, 6.0, r_evo)
		"dan_4":
			SkillVFX3D.spawn_medicine_lotus(parent_node, target_pos, 0, r_evo)
		"khi_0":
			SkillVFX3D.spawn_hammer_strike(parent_node, origin, fwd)
		"khi_1":
			SkillVFX3D.spawn_flying_hammer(parent_node, origin, fwd, null, 0, null, 9.0, 13.5, r_evo)
		"khi_2":
			SkillVFX3D.spawn_lightning_anvil(parent_node, origin, fwd, 0, r_evo)
		"khi_3":
			SkillVFX3D.spawn_shield_barrier(parent_node, self, 6.0, r_evo)
		"khi_4":
			SkillVFX3D.spawn_thousand_weapons(parent_node, target_pos, 0, r_evo)
		"tran_0":
			SkillVFX3D.spawn_formation_sigil(parent_node, origin, fwd, null, 0, null)
		"tran_1":
			SkillVFX3D.spawn_formation_disk(parent_node, origin, fwd, null, 0, null, Color(0.2, 0.95, 0.75), r_evo)
		"tran_2":
			SkillVFX3D.spawn_binding_cage(parent_node, target_pos, 0, r_evo)
		"tran_3":
			SkillVFX3D.spawn_spirit_gathering(parent_node, self, 5.0, r_evo)
		"tran_4":
			SkillVFX3D.spawn_nine_pillars(parent_node, target_pos, 0, r_evo)
		"jump_ring":
			SkillVFX3D.spawn_jump_ring(parent_node, origin, false)
		"jump_ring_double":
			SkillVFX3D.spawn_jump_ring(parent_node, origin, true)
		_:
			SkillVFX3D.spawn_explosion(parent_node, target_pos, Color(0.35, 0.85, 1.0), 1.8, false)

static func _get_weapon_offsets_cfg() -> ConfigFile:
	if _weapon_offsets_cache == null:
		_weapon_offsets_cache = ConfigFile.new()
		_weapon_offsets_cache.load("res://player/data/weapon_offsets.cfg")
	return _weapon_offsets_cache

func _resolve_weapon_section_and_name(p_class: String, g: String) -> Array[String]:
	var is_fem: bool = (g == "Nữ")
	match p_class:
		"Pháp Tu":
			return ["Pháp Tu (Nữ)", "Phất Trần"]
		"Thể Tu":
			return ["Thể Tu (Nam)", "Thần Côn"]
		"Luyện Khí":
			return ["Khí Tu (Nam)", "Thần Búa"]
		"Luyện Đan":
			return ["Đan Tu (Nữ)" if is_fem else "Đan Tu (Nam)", "Thanh Vân Kiếm"]
		"Trận Pháp":
			return ["Trận Tu (Nam)", "Thanh Vân Kiếm"]
		_:
			return ["Kiếm Tu (Nữ)" if is_fem else "Kiếm Tu (Nam)", "Thanh Vân Kiếm"]

func _attach_remote_weapon(skel: Skeleton3D, p_class: String, g: String) -> Node3D:
	if not is_instance_valid(skel):
		return null
	var bone_idx: int = skel.find_bone("mixamorig_RightHand")
	if bone_idx == -1:
		bone_idx = skel.find_bone("mixamorig:RightHand")
	if bone_idx == -1:
		bone_idx = skel.find_bone("RightHand")
	if bone_idx == -1:
		return null
	var attach := skel.get_node_or_null("RemoteWeaponAttach") as BoneAttachment3D
	if not attach:
		attach = BoneAttachment3D.new()
		attach.name = "RemoteWeaponAttach"
		skel.add_child(attach)
	attach.bone_name = skel.get_bone_name(bone_idx)
	attach.bone_idx = bone_idx
	for ch in attach.get_children():
		attach.remove_child(ch)
		ch.queue_free()
	var info := _resolve_weapon_section_and_name(p_class, g)
	var sec: String = info[0]
	var w_name: String = info[1]
	var w_path: String = str(REMOTE_WEAPON_SCENES.get(w_name, "res://player/thanh_van_kiem_weapon.tscn"))
	if not ResourceLoader.exists(w_path):
		return null
	var ps := load(w_path) as PackedScene
	if not ps:
		return null
	var w_inst := ps.instantiate() as Node3D
	if not w_inst:
		return null
	w_inst.name = "RemoteEquippedWeapon"
	var cfg := _get_weapon_offsets_cfg()
	var base_pos: Vector3 = cfg.get_value(sec, "pos", Vector3(0.105, -0.035, 0.08))
	var base_rot: Vector3 = cfg.get_value(sec, "rot", Vector3(3.43, 130.7, -55.13))
	var base_scl: Vector3 = cfg.get_value(sec, "scale", Vector3(1.12, 1.12, 1.12))
	EquipmentVisual3D.apply_weapon_grip_transform(w_inst, _current_model_path, base_pos, base_rot, base_scl)
	attach.add_child(w_inst)
	if _is_mobile_client():
		_strip_remote_shadows_recursive(w_inst)
	return w_inst

func apply_avatar_appearance(new_gender: String, new_dye_index: int, new_class: String, new_armor_set_id: String = "") -> void:
	var prev_class: String = player_class
	var prev_gender: String = gender
	var prev_wp_sub: int = _remote_wp_sub_idx
	var dec: Dictionary = EquipmentVisual3D.decode_network_appearance(new_class, new_armor_set_id)
	var eff_class: String = str(dec.get("base_class", "Kiếm Tu"))
	if eff_class.is_empty():
		eff_class = player_class if not player_class.is_empty() else "Kiếm Tu"
	player_class = eff_class
	var eff_set_id: String = str(dec.get("armor_set_id", ""))
	armor_set_id = eff_set_id
	_remote_wp_sub_idx = int(dec.get("weapon_sub_idx", -1))
	_remote_wp_enh_lv = int(dec.get("weapon_enhance_lv", 0))
	_remote_arm_enh_lv = int(dec.get("armor_enhance_lv", 0))
	remote_title_id = str(dec.get("title_id", ""))
	var mock_pb: Dictionary = dec.get("mock_phap_bao", {}) if dec.get("mock_phap_bao") is Dictionary else {}

	var eff_gender: String = new_gender if (new_gender == "Nam" or new_gender == "Nữ") else ("Nữ" if eff_class == "Pháp Tu" else "Nam")
	gender = eff_gender
	var eff_dye: int = new_dye_index if new_dye_index >= 0 else OutfitDye3D.get_class_default_dye(eff_class)
	dye_index = eff_dye
	var base_glb: String = "res://assets_3d/nu.glb" if eff_gender == "Nữ" else "res://assets_3d/nam.glb"
	var glb_path: String = EquipmentVisual3D.resolve_armor_set_model_path(eff_set_id, base_glb)

	var model_inst := get_node_or_null("RemoteModel3D") as Node3D
	var model_rebuilt: bool = false
	if not is_instance_valid(model_inst) or _current_model_path != glb_path:
		model_rebuilt = true
		if is_instance_valid(model_inst):
			remove_child(model_inst)
			model_inst.queue_free()
		_remote_anim_player = null
		_equipped_weapon_node = null
		if ResourceLoader.exists(glb_path):
			var packed := load(glb_path) as PackedScene
			if packed:
				model_inst = packed.instantiate() as Node3D
				model_inst.name = "RemoteModel3D"
				add_child(model_inst)
				_current_model_path = glb_path
				var r_ap := model_inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
				var r_skel := model_inst.find_child("Skeleton3D", true, false) as Skeleton3D
				if r_ap and r_skel:
					CustomAnimations3D.install_custom_animations(r_ap, r_skel, "idle")
					for loop_anim in ["idle", "run", "walk", "meditate", "fly_cloud", "ride_beast", "ride_beast_wide"]:
						if r_ap.has_animation(loop_anim):
							r_ap.get_animation(loop_anim).loop_mode = Animation.LOOP_LINEAR
					_remote_anim_player = r_ap
					var play_now: String = _current_anim if not _current_anim.is_empty() else "idle"
					var mapped: String = REMOTE_ANIM_MAP.get(play_now, "idle")
					if r_ap.has_animation(mapped):
						r_ap.play(mapped, 0.0)
					elif r_ap.has_animation("idle"):
						r_ap.play("idle", 0.0)
	if is_instance_valid(model_inst):
		if model_rebuilt or not is_instance_valid(_equipped_weapon_node) or prev_class != eff_class or prev_gender != eff_gender or prev_wp_sub != _remote_wp_sub_idx:
			var r_skel2 := model_inst.find_child("Skeleton3D", true, false) as Skeleton3D
			if r_skel2:
				_equipped_weapon_node = _attach_remote_weapon(r_skel2, eff_class, eff_gender)
		# Đồng bộ Gói Đa Sắc (Chroma) lên MỌI bộ trang phục đang hóa thân (nam/nu.glb & 4 bộ Giáp 3/3)!
		OutfitDye3D.apply_outfit_dye(model_inst, glb_path, eff_dye, _equipped_weapon_node)
		# Đồng bộ 100% phối màu biến thể + ánh sáng cường hóa (+5..+15) cho Pháp Bảo cầm tay giữa các màn hình!
		if is_instance_valid(_equipped_weapon_node):
			var g_tag_r: String = "nu" if eff_gender == "Nữ" else "nam"
			if not mock_pb.is_empty():
				var wp_prof := EquipmentColorSystem.resolve_color_profile(mock_pb, g_tag_r)
				EquipmentVisual3D.apply_variant_material(_equipped_weapon_node, wp_prof)
			else:
				EquipmentVisual3D.clear_variant_material(_equipped_weapon_node)
		if _is_mobile_client():
			_strip_remote_shadows_recursive(model_inst)
			_shadow_stripped = true
		if realm_index > 0:
			_sync_remote_realm_aura()
			if model_rebuilt and is_instance_valid(_remote_realm_aura) and _remote_realm_aura.has_method("refresh_avatar_rig"):
				_remote_realm_aura.refresh_avatar_rig()
		if not mount_id.is_empty():
			model_inst.position = _remote_saddle_offset
	_sync_remote_title_label()
	_update_overhead()

func _sync_remote_title_label() -> void:
	if remote_title_id.is_empty():
		if is_instance_valid(overhead_title_label):
			overhead_title_label.visible = false
		return
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var t_name: String = ""
	var t_col: Color = Color(1.0, 0.90, 0.35)
	if osm and osm.get("TITLES_DB") is Array:
		for entry in (osm.get("TITLES_DB") as Array):
			if entry is Dictionary and str(entry.get("id", "")) == remote_title_id:
				t_name = str(entry.get("name", ""))
				t_col = entry.get("color", t_col)
				break
	if t_name.is_empty():
		if is_instance_valid(overhead_title_label):
			overhead_title_label.visible = false
		return
	if not is_instance_valid(overhead_title_label):
		overhead_title_label = Label3D.new()
		overhead_title_label.name = "RemoteOverheadTitle3D"
		overhead_title_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		overhead_title_label.font_size = 22
		overhead_title_label.outline_size = 10
		overhead_title_label.shaded = false
		overhead_title_label.outline_modulate = Color(0.02, 0.01, 0.01, 1.0)
		add_child(overhead_title_label)
	overhead_title_label.text = t_name
	overhead_title_label.modulate = t_col
	_update_remote_overhead_height()
	var osm_cfg := get_node_or_null("/root/OnlineSystemsManager")
	var show_n: bool = bool(osm_cfg.get("show_overhead_names")) if osm_cfg else true
	overhead_title_label.visible = show_n and (not _is_model_culled)

# ==============================================================================
# ĐỒNG BỘ PHÁP TƯỚNG CẢNH GIỚI, THÚ CƯỠI 3D, ĐẰNG VÂN & LINH THÚ ĐỒNG HÀNH
# ==============================================================================
static func _get_cached_beast_scene(path: String) -> PackedScene:
	if _beast_scene_cache.has(path):
		return _beast_scene_cache[path] as PackedScene
	var ps: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
	_beast_scene_cache[path] = ps
	return ps

func apply_avatar_showcase(new_realm_idx: int, new_mount_id: String, flying: bool, new_pet_id: String) -> void:
	var clean_r: int = clampi(new_realm_idx, 0, RealmAura3D.REALM_STYLES.size() - 1)
	var clean_m: String = new_mount_id.strip_edges()
	var clean_p: String = new_pet_id.strip_edges()
	var realm_changed: bool = (clean_r != realm_index)
	var mount_changed: bool = (clean_m != mount_id)
	var fly_changed: bool = (flying != is_flying)
	var pet_changed: bool = (clean_p != companion_pet_id)

	realm_index = clean_r
	mount_id = clean_m
	is_flying = flying
	companion_pet_id = clean_p

	if mount_changed:
		_sync_remote_mount()
	elif fly_changed and is_instance_valid(_remote_mount_aura) and _remote_mount_aura.has_method("set_flight_boost"):
		_remote_mount_aura.call("set_flight_boost", is_flying)
	if mount_changed or fly_changed or realm_changed:
		_sync_remote_cloud()
		_update_remote_overhead_height()
	if realm_changed or (realm_index > 0 and not is_instance_valid(_remote_realm_aura)):
		_sync_remote_realm_aura()
	if pet_changed:
		_sync_remote_pet()

func _sync_remote_realm_aura() -> void:
	if realm_index <= 0:
		if is_instance_valid(_remote_realm_aura):
			_remote_realm_aura.queue_free()
			_remote_realm_aura = null
		return
	var model_inst := get_node_or_null("RemoteModel3D") as Node3D
	if not is_instance_valid(model_inst):
		return
	if not is_instance_valid(_remote_realm_aura):
		_remote_realm_aura = RealmAura3D.new()
		_remote_realm_aura.name = "RemoteRealmAura3D"
		_remote_realm_aura.remote_lite_mode = true
		add_child(_remote_realm_aura)
	var preset := OutfitDye3D.get_preset(maxi(0, dye_index))
	_remote_realm_aura.sync_outfit_accent(preset["main"], bool(preset.get("enabled", false)))
	_remote_realm_aura.apply_realm(realm_index, model_inst, _equipped_weapon_node)
	_remote_realm_aura.set_showcase_visible((not _is_showcase_culled) and (not _is_model_culled))

func _sync_remote_mount() -> void:
	if is_instance_valid(_remote_mount_root):
		if _remote_mount_root.get_parent():
			_remote_mount_root.get_parent().remove_child(_remote_mount_root)
		_remote_mount_root.queue_free()
	_remote_mount_root = null
	_remote_mount_anim = null
	_remote_mount_aura = null
	_remote_mount_cur_anim = ""
	_remote_saddle_offset = Vector3.ZERO

	var model_inst := get_node_or_null("RemoteModel3D") as Node3D
	if mount_id.is_empty():
		if is_instance_valid(model_inst):
			model_inst.position = Vector3.ZERO
		if is_instance_valid(_remote_realm_aura):
			_remote_realm_aura.call("_sync_phap_tuong_transform", 0.0)
		return

	var cfg := BiCanhConfig.get_mount_info(mount_id)
	var path: String = str(cfg.get("model_path", ""))
	if cfg.is_empty() or path.is_empty():
		return
	var packed := _get_cached_beast_scene(path)
	if not packed:
		return

	_remote_mount_root = packed.instantiate() as Node3D
	_remote_mount_root.name = "RemoteBeastMount3D"
	var mt_m: Dictionary = VFXTuningConfig.get_mount_tuning(mount_id)
	var sc_val: float = float(cfg.get("mount_scale", 1.10)) * clampf(float(mt_m.get("mount_scale_mult", 1.0)), 0.5, 2.2)
	_remote_mount_root.scale = Vector3.ONE * sc_val
	add_child(_remote_mount_root)

	if _is_mobile_client():
		_strip_remote_shadows_recursive(_remote_mount_root)

	var b_skel := _remote_mount_root.find_child("Skeleton3D", true, false) as Skeleton3D
	var b_ap := _remote_mount_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not b_ap:
		b_ap = AnimationPlayer.new()
		b_ap.name = "RemoteBeastAnimPlayer"
		_remote_mount_root.add_child(b_ap)
	b_ap.root_node = NodePath("..")
	if b_skel:
		BeastAnimations3D.install_beast_animations(b_ap, b_skel, mount_id)
	_remote_mount_anim = b_ap
	_play_remote_mount_anim("fly" if is_flying else "idle")

	_remote_mount_aura = MountAura3D.attach_to_mount(_remote_mount_root, mount_id, cfg, true)
	if is_instance_valid(_remote_mount_aura):
		if _remote_mount_aura.has_method("set_flight_boost"):
			_remote_mount_aura.call("set_flight_boost", is_flying)
		_remote_mount_aura.visible = not _is_showcase_culled

	var char_hips_y: float = 0.99
	if is_instance_valid(model_inst):
		var p_skel := model_inst.find_child("Skeleton3D", true, false) as Skeleton3D
		if p_skel:
			var h_idx: int = p_skel.find_bone("mixamorig_Hips")
			if h_idx == -1:
				h_idx = p_skel.find_bone("mixamorig:Hips")
			if h_idx >= 0:
				char_hips_y = p_skel.get_bone_global_rest(h_idx).origin.y
	var back_top_y: float = float(cfg.get("back_top_y", 1.48)) * sc_val
	var seat_z: float = float(cfg.get("seat_z", 0.35)) * sc_val
	var seat_off := Vector3(
		float(mt_m.get("seat_x", 0.0)),
		float(mt_m.get("seat_y", 0.0)),
		float(mt_m.get("seat_z", 0.0))
	)
	_remote_saddle_offset = Vector3(0.0, back_top_y - char_hips_y * 0.89, seat_z) + seat_off
	if is_instance_valid(model_inst):
		model_inst.position = _remote_saddle_offset
	if is_instance_valid(_remote_realm_aura):
		_remote_realm_aura.call("_sync_phap_tuong_transform", 0.0)

func _sync_remote_cloud() -> void:
	var should_show_cloud: bool = is_flying and mount_id.is_empty()
	if not should_show_cloud:
		if is_instance_valid(_remote_cloud_mount):
			_remote_cloud_mount.is_flying = false
		return
	if not is_instance_valid(_remote_cloud_mount):
		if _cloud_scene_cache == null and ResourceLoader.exists("res://player/CelestialCloudMount.tscn"):
			_cloud_scene_cache = load("res://player/CelestialCloudMount.tscn") as PackedScene
		if _cloud_scene_cache:
			_remote_cloud_mount = _cloud_scene_cache.instantiate() as CelestialCloudMount
			_remote_cloud_mount.name = "RemoteCelestialCloudMount"
			add_child(_remote_cloud_mount)
			if _is_mobile_client():
				_strip_remote_shadows_recursive(_remote_cloud_mount)
				if _remote_cloud_mount.particles:
					_remote_cloud_mount.particles.visible = false
				if _remote_cloud_mount.sparkles:
					_remote_cloud_mount.sparkles.visible = false
	if is_instance_valid(_remote_cloud_mount):
		var style := RealmAura3D.get_realm_style(realm_index)
		if _remote_cloud_mount.has_method("set_weapon_spirit_for_class"):
			_remote_cloud_mount.call("set_weapon_spirit_for_class", player_class, style.get("primary", Color(0.45, 0.95, 1.0)))
		_remote_cloud_mount.set_realm_color(style["cloud"])
		_remote_cloud_mount.is_flying = true
		if _is_mobile_client():
			if _remote_cloud_mount.particles:
				_remote_cloud_mount.particles.emitting = false
			if _remote_cloud_mount.sparkles:
				_remote_cloud_mount.sparkles.emitting = false

func _sync_remote_pet() -> void:
	if is_instance_valid(_remote_pet_root):
		if _remote_pet_root.get_parent():
			_remote_pet_root.get_parent().remove_child(_remote_pet_root)
		_remote_pet_root.queue_free()
	_remote_pet_root = null
	_remote_pet_anim = null
	_remote_pet_cur_anim = ""
	if companion_pet_id.is_empty() or not is_inside_tree() or not get_parent():
		return
	var cfg := BiCanhConfig.get_mount_info(companion_pet_id)
	var path: String = str(cfg.get("model_path", cfg.get("model", "")))
	if cfg.is_empty() or path.is_empty():
		return
	var packed := _get_cached_beast_scene(path)
	if not packed:
		return

	var pet_root := Node3D.new()
	pet_root.name = "RemoteCompanionPet_%d" % peer_id
	var inst := packed.instantiate() as Node3D
	var pet_sc: float = clampf(float(cfg.get("mount_scale", 1.0)) * 0.50, 0.38, 0.72)
	inst.scale = Vector3.ONE * pet_sc
	pet_root.add_child(inst)
	_strip_remote_shadows_recursive(inst)

	var p_skel := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	var p_ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not p_ap:
		p_ap = AnimationPlayer.new()
		p_ap.name = "RemotePetAnimPlayer"
		inst.add_child(p_ap)
	p_ap.root_node = NodePath("..")
	if p_skel:
		BeastAnimations3D.install_beast_animations(p_ap, p_skel, companion_pet_id)
	_remote_pet_anim = p_ap
	_play_remote_pet_anim("idle")

	var pet_lbl := Label3D.new()
	pet_lbl.text = "🐾 %s" % str(cfg.get("name", "Linh Sủng"))
	pet_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pet_lbl.position = Vector3(0.0, 1.45, 0.0)
	pet_lbl.font_size = 18
	pet_lbl.outline_size = 5
	pet_lbl.shaded = false
	pet_lbl.modulate = Color(0.55, 1.0, 0.78)
	pet_lbl.outline_modulate = Color.BLACK
	pet_root.add_child(pet_lbl)

	get_parent().add_child(pet_root)
	pet_root.global_position = global_position + Vector3(1.6, 0.0, -1.2)
	pet_root.visible = not _is_showcase_culled
	_remote_pet_root = pet_root

func _update_remote_overhead_height() -> void:
	var extra_y: float = 0.75 if not mount_id.is_empty() else (0.32 if is_flying else 0.0)
	if not is_instance_valid(overhead_label):
		overhead_label = get_node_or_null("RemoteOverheadLabel3D") as Label3D
	if is_instance_valid(overhead_label):
		overhead_label.position.y = 2.54 + extra_y
	if is_instance_valid(overhead_title_label):
		overhead_title_label.position.y = 3.00 + extra_y
	var bars := get_node_or_null("OverheadBars3D") as Node3D
	if is_instance_valid(bars):
		bars.position.y = 2.08 + extra_y

func _play_remote_mount_anim(anim_name: String) -> void:
	if not is_instance_valid(_remote_mount_anim):
		return
	var target: String = anim_name
	if not _remote_mount_anim.has_animation(target):
		target = "run" if target == "fly" else "idle"
	if _remote_mount_cur_anim == target and _remote_mount_anim.is_playing():
		return
	if _remote_mount_anim.has_animation(target):
		_remote_mount_cur_anim = target
		_remote_mount_anim.play(target, 0.14)

func _play_remote_pet_anim(anim_name: String) -> void:
	if not is_instance_valid(_remote_pet_anim):
		return
	var target: String = anim_name
	if not _remote_pet_anim.has_animation(target):
		target = "idle"
	if _remote_pet_cur_anim == target and _remote_pet_anim.is_playing():
		return
	if _remote_pet_anim.has_animation(target):
		_remote_pet_cur_anim = target
		_remote_pet_anim.play(target, 0.14)

func _tick_remote_mount_and_pet(delta: float, is_moving: bool) -> void:
	if is_instance_valid(_remote_mount_root):
		var want_anim: String = "fly" if is_flying else ("run" if is_moving else "idle")
		_play_remote_mount_anim(want_anim)
	if is_instance_valid(_remote_pet_root) and _remote_pet_root.visible:
		var fwd := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
		var right := Vector3(cos(rotation.y), 0.0, -sin(rotation.y))
		var dest: Vector3 = global_position - fwd * 1.85 + right * 1.55
		var diff: Vector3 = dest - _remote_pet_root.global_position
		diff.y = 0.0
		var dist: float = diff.length()
		if dist > 18.0:
			_remote_pet_root.global_position = dest
			_play_remote_pet_anim("idle")
		elif dist > 0.55:
			_remote_pet_root.global_position += diff.normalized() * minf(dist, 7.6 * delta)
			_remote_pet_root.global_position.y = lerpf(_remote_pet_root.global_position.y, global_position.y, minf(1.0, delta * 10.0))
			_remote_pet_root.rotation.y = lerp_angle(_remote_pet_root.rotation.y, atan2(diff.x, diff.z), minf(1.0, delta * 10.0))
			_play_remote_pet_anim("run")
		else:
			_remote_pet_root.global_position.y = lerpf(_remote_pet_root.global_position.y, global_position.y, minf(1.0, delta * 10.0))
			_play_remote_pet_anim("idle")

func setup_remote_info(p_id: int, p_name: String, p_class: String, p_realm: String, hp_val: int = 200, max_hp_val: int = 200, mp_val: int = 200, max_mp_val: int = 200) -> void:
	peer_id = p_id
	player_name = p_name if not p_name.is_empty() else "Đạo Hữu"
	# Gói ngoại hình Online có dạng "<class>|<set>|<wp>|<enh>|<title>" -> chỉ giữ tên Môn Phái gốc để hiển thị trên đầu
	var clean_cls: String = p_class.split("|")[0].strip_edges() if not p_class.is_empty() else ""
	player_class = clean_cls if not clean_cls.is_empty() else (player_class if not player_class.is_empty() else "Kiếm Tu")
	realm_name = p_realm if not p_realm.is_empty() else "Luyện Khí"
	max_hp = maxi(1, max_hp_val)
	current_hp = clampi(hp_val, 0, max_hp)
	max_mp = maxi(1, max_mp_val)
	current_mp = clampi(mp_val, 0, max_mp)
	current_state = 6 if current_hp <= 0 else 0
	_update_overhead()

func apply_network_vitals(hp_val: int, max_hp_val: int, mp_val: int, max_mp_val: int) -> void:
	max_hp = maxi(1, max_hp_val)
	current_hp = clampi(hp_val, 0, max_hp)
	max_mp = maxi(1, max_mp_val)
	current_mp = clampi(mp_val, 0, max_mp)
	current_state = 6 if current_hp <= 0 else 0
	_update_overhead()

func _update_overhead() -> void:
	if not is_instance_valid(overhead_label):
		overhead_label = get_node_or_null("RemoteOverheadLabel3D") as Label3D
	var show_overhead: bool = true
	var is_ally: bool = false
	var pm := get_node_or_null("/root/PartyManager")
	if pm and pm.has_method("is_in_party") and bool(pm.call("is_in_party")):
		var my_pid: String = str(pm.get("party_id"))
		if not party_id.is_empty() and party_id == my_pid:
			is_ally = true
	if is_instance_valid(overhead_label):
		var prefix: String = _lt("REMOTE_PARTY_PREFIX") if is_ally else "✦ "
		overhead_label.text = "%s%s ✦\n[%s · %s]" % [prefix, player_name, _ltx(player_class), _ltx(realm_name)]
		var base_col: Color = Color(0.45, 1.0, 0.62) if is_ally else Color(0.65, 0.96, 1.0)
		base_col.a = 0.86 if _is_model_culled else 1.0
		overhead_label.modulate = base_col
		show_overhead = overhead_label.visible and (not _is_model_culled)
	SkillVFX3D.update_overhead_bars_3d(self, current_hp, max_hp, current_mp, max_mp, show_overhead)

func get_combat_speed() -> float:
	if combat_speed > 0.0:
		return combat_speed
	return VatPham.estimate_combat_speed_from_realm_text(realm_name)

func _spawn_miss_floating_text(msg: String) -> void:
	var p_parent := get_parent()
	if not p_parent:
		return
	SkillVFX3D.spawn_combat_callout(p_parent, global_position, msg, "miss")

func take_damage(amount: int, attacker: Node = null) -> bool:
	if current_state == 6:
		return false
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var is_duel_target: bool = (osm != null and osm.has_method("is_dueling_peer") and bool(osm.call("is_dueling_peer", peer_id)))
	if not is_duel_target:
		# Ngoài Tỷ Thí: Khóa Hòa Bình tại Tiên Thành (cấm PvP) & không đánh đồng đội trong Tổ Đội
		if Global.is_in_safe_zone:
			return false
		var pm = get_node_or_null("/root/PartyManager")
		if is_instance_valid(attacker) and pm and pm.has_method("are_allies") and pm.call("are_allies", self, attacker):
			return false
	# Kiểm tra đánh hụt theo chênh lệch Tốc Độ (Thân Pháp) trong PvP / Tỷ Thí
	if amount > 0 and is_instance_valid(attacker):
		var eva: Dictionary = VatPham.roll_speed_evasion(attacker, self)
		if bool(eva.get("missed", false)):
			var ratio_v: float = float(eva.get("ratio", 2.0))
			var miss_txt: String = _lt("COMBAT_MISS_SPEED", ["%.1f" % ratio_v]) if ratio_v >= 5.0 else _lt("COMBAT_MISS")
			_spawn_miss_floating_text(miss_txt)
			GameSFX.play_3d("sfx_palm_cast", global_position, -12.0, 0.14)
			return false

	var dmg: int = maxi(1, amount)
	if is_duel_target:
		# Luật Tỷ Thí: Dừng tại đúng ngưỡng 10% HP tối đa, chặn sát thương vượt ngưỡng & không tử vong
		var duel_floor_hp: int = maxi(1, int(ceil(float(max_hp) * 0.10)))
		if current_hp <= duel_floor_hp:
			return false
		var shown_dmg: int = mini(dmg, current_hp - duel_floor_hp)
		current_hp = maxi(duel_floor_hp, current_hp - dmg)
		_update_overhead()
		var p_parent_d := get_parent()
		if p_parent_d and shown_dmg > 0:
			SkillVFX3D.spawn_damage_text(p_parent_d, global_position + Vector3(0.0, 1.65, 0.0), shown_dmg, false, "normal")
		var net_d := get_node_or_null("/root/NetworkManager")
		if net_d and net_d.has_method("send_pvp_damage") and peer_id > 0:
			net_d.call("send_pvp_damage", peer_id, dmg)
		return true

	current_hp = maxi(0, current_hp - dmg)
	if current_hp <= 0:
		current_state = 6
	_update_overhead()

	var p_parent := get_parent()
	if p_parent:
		SkillVFX3D.spawn_damage_text(p_parent, global_position + Vector3(0.0, 1.65, 0.0), dmg, false, "normal")

	# Gửi sát thương PvP lên Server nếu đang kết nối mạng
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("send_pvp_damage") and peer_id > 0:
		net.call("send_pvp_damage", peer_id, dmg)
	return true

func _can_forward_pvp_status() -> bool:
	if current_state == 6:
		return false
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var is_duel_target: bool = (osm != null and osm.has_method("is_dueling_peer") and bool(osm.call("is_dueling_peer", peer_id)))
	if not is_duel_target and Global.is_in_safe_zone:
		return false
	return true

func apply_stun(duration: float, label_text: String = "") -> void:
	if not _can_forward_pvp_status():
		return
	var shown_lbl: String = _ltx(label_text) if not label_text.is_empty() else _lt("CC_STUN")
	_spawn_miss_floating_text("⚡ " + shown_lbl)
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("send_pvp_status") and peer_id > 0:
		net.call("send_pvp_status", peer_id, "stun", clampf(duration, 0.25, 2.2), 0.0, label_text if not label_text.is_empty() else _lt("CC_STUN"))

func apply_slow(duration: float, mult: float = 0.50) -> void:
	if not _can_forward_pvp_status():
		return
	_spawn_miss_floating_text(_lt("CC_SLOW_ICON"))
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("send_pvp_status") and peer_id > 0:
		net.call("send_pvp_status", peer_id, "slow", clampf(duration, 0.5, 4.0), clampf(mult, 0.40, 0.90), _lt("CC_SLOW"))

func apply_burn(duration: float, tick_dmg: int = 12) -> void:
	if not _can_forward_pvp_status() or tick_dmg <= 0:
		return
	_spawn_miss_floating_text(_lt("CC_BURN_ICON"))
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("send_pvp_status") and peer_id > 0:
		net.call("send_pvp_status", peer_id, "burn", clampf(duration, 1.0, 5.0), float(clampi(tick_dmg, 1, 10000)), _lt("CC_BURN"))

func apply_knockback(dir_vec: Vector3, distance: float = 2.5) -> void:
	if not _can_forward_pvp_status():
		return
	var flat_dir: Vector3 = Vector3(dir_vec.x, 0.0, dir_vec.z)
	if flat_dir.length_squared() < 0.0001:
		return
	flat_dir = flat_dir.normalized()
	_spawn_miss_floating_text(_lt("CC_KNOCKBACK_ICON"))
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("send_pvp_status") and peer_id > 0:
		net.call("send_pvp_status", peer_id, "knockback", clampf(distance, 0.5, 4.0), atan2(flat_dir.x, flat_dir.z), _lt("CC_KNOCKBACK"))
