extends CharacterBody3D
class_name RemotePlayer3D

# Avatar đại diện cho Người Chơi khác trên mạng (có thể bấm chỉ định mục tiêu & PK trong Bí Cảnh / khi bật PK)
var peer_id: int = 0
var player_name: String = "Đạo Hữu"
var player_class: String = "Kiếm Tu"
var realm_name: String = "Luyện Khí Tầng 1"
var current_hp: int = 200
var max_hp: int = 200
var current_mp: int = 200
var max_mp: int = 200
var combat_speed: float = 0.0
var current_state: int = 0 # 6 = DEAD (đồng bộ quy ước với Monster3D)

var overhead_label: Label3D = null
var _target_pos: Vector3 = Vector3.ZERO
var _target_rot_y: float = 0.0
var _est_velocity: Vector3 = Vector3.ZERO
var _snapshots: Array[Dictionary] = []
var _render_time_ms: float = 0.0
const INTERP_DELAY_MS: float = 90.0
var _has_target_transform: bool = false
var _current_anim: String = ""
var _last_skill_tag: String = ""
var _vfx_received_count: int = 0
var _remote_anim_player: AnimationPlayer = null
var _lod_timer: float = 0.0
var _shadow_stripped: bool = false
var _is_model_culled: bool = false

func _ready() -> void:
	add_to_group("remote_player")
	collision_layer = 2
	collision_mask = 0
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
	var max_dist: float = 55.0 if mobile else 110.0
	var label_dist: float = 35.0 if mobile else 60.0
	var max_visible: int = 16 if mobile else 32

	var dist_sq: float = global_position.distance_squared_to(local_pos)
	var show_model: bool = dist_sq <= (max_dist * max_dist)
	if show_model:
		var closer_count: int = 0
		for rp in tree.get_nodes_in_group("remote_player"):
			if rp != self and rp is Node3D and (rp as Node3D).global_position.distance_squared_to(local_pos) < dist_sq:
				closer_count += 1
				if closer_count >= max_visible:
					show_model = false
					break

	_is_model_culled = not show_model
	if model:
		model.visible = show_model
	if not is_instance_valid(_remote_anim_player) and model:
		_remote_anim_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if is_instance_valid(_remote_anim_player):
		_remote_anim_player.active = show_model
	if not is_instance_valid(overhead_label):
		overhead_label = get_node_or_null("RemoteOverheadLabel3D") as Label3D
	if is_instance_valid(overhead_label):
		var show_overhead: bool = show_model and (dist_sq <= label_dist * label_dist)
		overhead_label.visible = show_overhead
		var bars := get_node_or_null("OverheadBars3D") as Node3D
		if is_instance_valid(bars):
			bars.visible = show_overhead

func _physics_process(delta: float) -> void:
	_lod_timer -= delta
	if _lod_timer <= 0.0:
		_lod_timer = 0.25
		_update_crowd_lod()

func _process(delta: float) -> void:
	if not _has_target_transform:
		return
	if _is_model_culled or _snapshots.is_empty():
		global_position = _target_pos
		rotation.y = _target_rot_y
		return
	var dist_sq: float = global_position.distance_squared_to(_target_pos)
	if dist_sq > 144.0:
		global_position = _target_pos
		rotation.y = _target_rot_y
		_render_time_ms = float(_snapshots[-1]["t"]) - INTERP_DELAY_MS
		return

	# Snapshot Buffer Interpolation (chuẩn MMORPG WAN): triệt tiêu giật/khựng do WebSocket jitter
	var latest_t: float = float(_snapshots[-1]["t"])
	var drift: float = (latest_t - INTERP_DELAY_MS) - _render_time_ms
	if absf(drift) > 600.0:
		_render_time_ms = latest_t - INTERP_DELAY_MS
	else:
		var time_scale: float = 1.0
		if drift > 90.0:
			time_scale = 1.18
		elif drift < -45.0:
			time_scale = 0.86
		_render_time_ms += delta * 1000.0 * time_scale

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
	else:
		var over_sec: float = clampf((_render_time_ms - latest_t) * 0.001, 0.0, 0.14)
		var extrap_pos: Vector3 = _target_pos + _est_velocity * over_sec * maxf(0.0, 1.0 - over_sec * 4.0)
		global_position = global_position.lerp(extrap_pos, minf(1.0, delta * 16.0))
		rotation.y = lerp_angle(rotation.y, _target_rot_y, minf(1.0, delta * 16.0))

func apply_network_transform(pos: Vector3, rot_y: float, anim_name: String) -> void:
	var now_ms: int = Time.get_ticks_msec()
	var pkt_t: int = now_ms
	if not _snapshots.is_empty():
		var last_s: Dictionary = _snapshots[-1]
		if pkt_t <= int(last_s["t"]):
			pkt_t = int(last_s["t"]) + 20
		var dt_sec: float = maxf(0.02, float(pkt_t - int(last_s["t"])) * 0.001)
		var v: Vector3 = (pos - (last_s["pos"] as Vector3)) / dt_sec
		if v.length_squared() < 0.25:
			_est_velocity = Vector3.ZERO
		else:
			_est_velocity = _est_velocity.lerp(v.limit_length(16.0), 0.45)
	else:
		_est_velocity = Vector3.ZERO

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
	play_remote_animation(anim_name)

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
	if _current_anim == clean and _remote_anim_player.is_playing() and _remote_anim_player.current_animation == target_anim:
		return
	_current_anim = clean
	if _remote_anim_player.has_animation(target_anim):
		if clean in ["idle", "run", "walk", "meditate", "fly_cloud", "ride_beast", "ride_beast_wide"]:
			_remote_anim_player.get_animation(target_anim).loop_mode = Animation.LOOP_LINEAR
		_remote_anim_player.play(target_anim, 0.12)
	elif _remote_anim_player.has_animation(clean):
		_remote_anim_player.play(clean, 0.12)

func play_remote_skill_vfx(skill_tag: String, origin: Vector3, forward: Vector3, target_pos: Vector3) -> void:
	_last_skill_tag = skill_tag
	_vfx_received_count += 1
	var is_ult: bool = ("4" in skill_tag) or ("ult" in skill_tag)
	if not SkillVFX3D.should_spawn_remote_vfx(is_ult):
		return
	var parent_node := get_parent()
	if not is_instance_valid(parent_node):
		return
	var fwd: Vector3 = forward.normalized() if forward.length_squared() > 0.001 else Vector3.FORWARD
	match skill_tag:
		"kiem_0", "sword_slash":
			SkillVFX3D.spawn_sword_slash(parent_node, origin, fwd, Color(1.0, 0.88, 0.25), 2.0)
		"kiem_1":
			SkillVFX3D.spawn_flying_sword(parent_node, origin, fwd, Color(0.2, 0.8, 1.0), 14.0, 9.0, 0, null, null, 0)
		"kiem_2":
			SkillVFX3D.spawn_fan_swords(parent_node, origin, fwd, Color(1.0, 0.85, 0.25), null, 0, null, 0)
		"kiem_3":
			SkillVFX3D.spawn_sword_array(parent_node, target_pos, 3.0, 3.5, 0, Color(0.2, 0.85, 0.7), 0, null)
		"kiem_4", "ult":
			SkillVFX3D.spawn_colossal_greatsword(parent_node, target_pos, 4.0, 0, Color(1.0, 0.45, 0.15), 0)
		"phap_1":
			SkillVFX3D.spawn_lightning_strike(parent_node, target_pos, 0, null, 1.0, 0)
		"phap_2":
			SkillVFX3D.spawn_frost_burst(parent_node, target_pos, 0, 0)
		"phap_4":
			SkillVFX3D.spawn_ancient_thunder(parent_node, target_pos, 0, 0)
		"the_1":
			SkillVFX3D.spawn_ground_slam(parent_node, origin, fwd, 0, 0)
		"the_4":
			SkillVFX3D.spawn_colossal_staff(parent_node, target_pos, 0, 0)
		"dan_2":
			SkillVFX3D.spawn_exploding_cauldron(parent_node, target_pos, 0, 0)
		"dan_4":
			SkillVFX3D.spawn_medicine_lotus(parent_node, target_pos, 0, 0)
		"khi_1":
			SkillVFX3D.spawn_flying_hammer(parent_node, origin, fwd, null, 0, null, 9.0, 13.5, 0)
		"khi_4":
			SkillVFX3D.spawn_thousand_weapons(parent_node, target_pos, 0, 0)
		"tran_2":
			SkillVFX3D.spawn_binding_cage(parent_node, target_pos, 0, 0)
		"tran_4":
			SkillVFX3D.spawn_nine_pillars(parent_node, target_pos, 0, 0)
		_:
			SkillVFX3D.spawn_explosion(parent_node, target_pos, Color(0.35, 0.85, 1.0), 1.8, false)

func setup_remote_info(p_id: int, p_name: String, p_class: String, p_realm: String, hp_val: int = 200, max_hp_val: int = 200, mp_val: int = 200, max_mp_val: int = 200) -> void:
	peer_id = p_id
	player_name = p_name if not p_name.is_empty() else "Đạo Hữu"
	player_class = p_class if not p_class.is_empty() else "Kiếm Tu"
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
	if is_instance_valid(overhead_label):
		overhead_label.text = "✦ %s ✦\n[%s · %s]" % [player_name, player_class, realm_name]
		show_overhead = overhead_label.visible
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
			var miss_txt: String = "💨 HỤT! (ÁP ĐẢO TỐC %.1fx)" % ratio_v if ratio_v >= 5.0 else "💨 HỤT!"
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
