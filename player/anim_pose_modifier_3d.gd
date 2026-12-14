extends Node
class_name AnimPoseModifier3D

## Tinh chỉnh dáng tay chân (đùi/háng, gối, vai, cánh tay, khuỷu tay, lưng, trọng tâm hông)
## theo từng Animation từ VFXTuningConfig, áp dụng chuẩn không gian nhân vật (+X Trái, +Y Lên, +Z Trước)
## chạy ở process_priority = 200 (SAU AnimationPlayer và TRƯỚC khi Skeleton3D upload skinning lên GPU)
## -> đồng bộ 100% trên cả Nam & Nữ, cả khi phát animation lẫn khi tạm dừng soi từng khung hình trong F9!

var skeleton: Skeleton3D = null
var anim_player: AnimationPlayer = null
var fallback_anim_name: String = "idle"
var blend_speed: float = 16.0
var instant_mode: bool = false

var _bones_cached: bool = false
var _b_hips: int = -1
var _b_spine: int = -1
var _b_spine1: int = -1
var _b_l_upleg: int = -1
var _b_r_upleg: int = -1
var _b_l_leg: int = -1
var _b_r_leg: int = -1
var _b_l_shoulder: int = -1
var _b_r_shoulder: int = -1
var _b_l_arm: int = -1
var _b_r_arm: int = -1
var _b_l_forearm: int = -1
var _b_r_forearm: int = -1

var _cur_vals: Dictionary = {}
var _last_anim_key: String = ""
var _last_base_rot: Dictionary = {}
var _last_written_rot: Dictionary = {}
var _has_hips_cache: bool = false
var _last_base_hips_pos: Vector3 = Vector3.ZERO
var _last_written_hips_pos: Vector3 = Vector3.ZERO


static func attach_to_skeleton(skel: Skeleton3D, ap: AnimationPlayer, is_preview: bool = false) -> Node:
	if not is_instance_valid(skel):
		return null
	var existing := skel.get_node_or_null("AnimPoseModifier3D")
	if existing != null:
		existing.set("skeleton", skel)
		existing.set("anim_player", ap)
		existing.set("instant_mode", is_preview)
		if existing.has_method("refresh_bones"):
			existing.call("refresh_bones")
		return existing
	var mod := new()
	mod.name = "AnimPoseModifier3D"
	mod.skeleton = skel
	mod.anim_player = ap
	mod.instant_mode = is_preview
	mod.process_priority = 200
	skel.add_child(mod)
	mod.refresh_bones()
	return mod


func _ready() -> void:
	process_priority = 200
	if not is_instance_valid(skeleton) and get_parent() is Skeleton3D:
		skeleton = get_parent() as Skeleton3D
	refresh_bones()


func refresh_bones() -> void:
	_bones_cached = false
	_last_base_rot.clear()
	_last_written_rot.clear()
	_has_hips_cache = false
	if not is_instance_valid(skeleton):
		return
	_b_hips = _find_bone_any(skeleton, ["mixamorig_Hips", "mixamorig:Hips", "Hips"])
	_b_spine = _find_bone_any(skeleton, ["mixamorig_Spine", "mixamorig:Spine", "Spine"])
	_b_spine1 = _find_bone_any(skeleton, ["mixamorig_Spine1", "mixamorig:Spine1", "Spine1"])
	_b_l_upleg = _find_bone_any(skeleton, ["mixamorig_LeftUpLeg", "mixamorig:LeftUpLeg", "LeftUpLeg"])
	_b_r_upleg = _find_bone_any(skeleton, ["mixamorig_RightUpLeg", "mixamorig:RightUpLeg", "RightUpLeg"])
	_b_l_leg = _find_bone_any(skeleton, ["mixamorig_LeftLeg", "mixamorig:LeftLeg", "LeftLeg"])
	_b_r_leg = _find_bone_any(skeleton, ["mixamorig_RightLeg", "mixamorig:RightLeg", "RightLeg"])
	_b_l_shoulder = _find_bone_any(skeleton, ["mixamorig_LeftShoulder", "mixamorig:LeftShoulder", "LeftShoulder"])
	_b_r_shoulder = _find_bone_any(skeleton, ["mixamorig_RightShoulder", "mixamorig:RightShoulder", "RightShoulder"])
	_b_l_arm = _find_bone_any(skeleton, ["mixamorig_LeftArm", "mixamorig:LeftArm", "LeftArm"])
	_b_r_arm = _find_bone_any(skeleton, ["mixamorig_RightArm", "mixamorig:RightArm", "RightArm"])
	_b_l_forearm = _find_bone_any(skeleton, ["mixamorig_LeftForeArm", "mixamorig:LeftForeArm", "LeftForeArm"])
	_b_r_forearm = _find_bone_any(skeleton, ["mixamorig_RightForeArm", "mixamorig:RightForeArm", "RightForeArm"])
	_bones_cached = true


func reset_pose_cache() -> void:
	_last_base_rot.clear()
	_last_written_rot.clear()
	_has_hips_cache = false


func _find_bone_any(skel: Skeleton3D, names: Array[String]) -> int:
	for n in names:
		var idx := skel.find_bone(n)
		if idx >= 0:
			return idx
	return -1


func get_active_anim_key() -> String:
	var raw := ""
	if is_instance_valid(anim_player) and not anim_player.current_animation.is_empty():
		raw = String(anim_player.current_animation)
	elif not _last_anim_key.is_empty():
		raw = _last_anim_key
	else:
		raw = fallback_anim_name
	var k := VFXTuningConfig.normalize_anim_key(raw)
	if not k.is_empty():
		_last_anim_key = k
	return k


func _process(delta: float) -> void:
	if not is_instance_valid(skeleton) or not skeleton.is_visible_in_tree():
		return
	apply_now(delta)


func apply_now(delta: float = 0.016) -> void:
	if not is_instance_valid(skeleton):
		return
	if not _bones_cached:
		refresh_bones()

	# Nếu người dùng tắt công tắc chỉnh dáng trong F9 -> khôi phục pose gốc sạch sẽ (kể cả khi đang pause)
	if not VFXTuningConfig.get_bool("enable_anim_pose_tuner"):
		_restore_cached_if_paused(skeleton)
		return

	var anim_key := get_active_anim_key()
	var target: Dictionary = VFXTuningConfig.get_anim_pose_tuning(anim_key)

	if _cur_vals.is_empty() or instant_mode or delta <= 0.0:
		_cur_vals = target.duplicate()
	else:
		var alpha: float = clampf(delta * blend_speed, 0.0, 1.0)
		for k in VFXTuningConfig.ANIM_POSE_SLIDER_DEFAULTS.keys():
			var tv: float = float(target.get(k, 0.0))
			var cv: float = float(_cur_vals.get(k, tv))
			_cur_vals[k] = lerpf(cv, tv, alpha)

	var leg_spread: float = float(_cur_vals.get("leg_spread", 0.0))
	var leg_pitch: float = float(_cur_vals.get("leg_pitch", 0.0))
	var leg_twist: float = float(_cur_vals.get("leg_twist", 0.0))
	var knee_spread: float = float(_cur_vals.get("knee_spread", 0.0))
	var knee_bend: float = float(_cur_vals.get("knee_bend", 0.0))
	var shoulder_lift: float = float(_cur_vals.get("shoulder_lift", 0.0))
	var arm_spread: float = float(_cur_vals.get("arm_spread", 0.0))
	var arm_pitch: float = float(_cur_vals.get("arm_pitch", 0.0))
	var arm_twist: float = float(_cur_vals.get("arm_twist", 0.0))
	var elbow_bend: float = float(_cur_vals.get("elbow_bend", 0.0))
	var elbow_out: float = float(_cur_vals.get("elbow_out", 0.0))
	var spine_pitch: float = float(_cur_vals.get("spine_pitch", 0.0))
	var hips_y: float = float(_cur_vals.get("hips_y_offset", 0.0))

	# Early-out FPS Mobile/PC: nếu tất cả 13 thanh trượt của animation hiện tại đều ~0 (ví dụ walk/run mới),
	# bỏ qua toàn bộ 20 phép nhân Quaternion & ghi pose xương mỗi frame!
	if (
		absf(leg_spread) < 0.01 and absf(leg_pitch) < 0.01 and absf(leg_twist) < 0.01
		and absf(knee_spread) < 0.01 and absf(knee_bend) < 0.01 and absf(shoulder_lift) < 0.01
		and absf(arm_spread) < 0.01 and absf(arm_pitch) < 0.01 and absf(arm_twist) < 0.01
		and absf(elbow_bend) < 0.01 and absf(elbow_out) < 0.01 and absf(spine_pitch) < 0.01
		and absf(hips_y) < 0.0005
	):
		if not _last_written_rot.is_empty() or _has_hips_cache:
			reset_pose_cache()
		return

	# 1. Hông (trọng tâm Y)
	if _b_hips >= 0:
		var cur_hp := skeleton.get_bone_pose_position(_b_hips)
		if _has_hips_cache and cur_hp.is_equal_approx(_last_written_hips_pos):
			cur_hp = _last_base_hips_pos
		_last_base_hips_pos = cur_hp
		var new_hp := cur_hp + Vector3(0.0, hips_y, 0.0)
		skeleton.set_bone_pose_position(_b_hips, new_hp)
		_last_written_hips_pos = new_hp
		_has_hips_cache = true

	# 2. Thân trên (Spine + Spine1)
	var q_sp := Quaternion(Vector3.RIGHT, deg_to_rad(spine_pitch * 0.5))
	_apply_char_space_rot(skeleton, _b_spine, q_sp)
	_apply_char_space_rot(skeleton, _b_spine1, q_sp)

	# 3. Đùi (Háng / Pitch / Twist đối xứng trái-phải)
	var q_lu := Quaternion(Vector3.BACK, deg_to_rad(leg_spread)) \
		* Quaternion(Vector3.RIGHT, deg_to_rad(-leg_pitch)) \
		* Quaternion(Vector3.UP, deg_to_rad(leg_twist))
	var q_ru := Quaternion(Vector3.BACK, deg_to_rad(-leg_spread)) \
		* Quaternion(Vector3.RIGHT, deg_to_rad(-leg_pitch)) \
		* Quaternion(Vector3.UP, deg_to_rad(-leg_twist))
	_apply_char_space_rot(skeleton, _b_l_upleg, q_lu)
	_apply_char_space_rot(skeleton, _b_r_upleg, q_ru)

	# 4. Gối & Cẳng chân
	var q_ll := Quaternion(Vector3.BACK, deg_to_rad(knee_spread)) \
		* Quaternion(Vector3.RIGHT, deg_to_rad(knee_bend))
	var q_rl := Quaternion(Vector3.BACK, deg_to_rad(-knee_spread)) \
		* Quaternion(Vector3.RIGHT, deg_to_rad(knee_bend))
	_apply_char_space_rot(skeleton, _b_l_leg, q_ll)
	_apply_char_space_rot(skeleton, _b_r_leg, q_rl)

	# 5. Vai
	_apply_char_space_rot(skeleton, _b_l_shoulder, Quaternion(Vector3.BACK, deg_to_rad(shoulder_lift)))
	_apply_char_space_rot(skeleton, _b_r_shoulder, Quaternion(Vector3.BACK, deg_to_rad(-shoulder_lift)))

	# 6. Cánh tay trên
	var q_la := Quaternion(Vector3.BACK, deg_to_rad(arm_spread)) \
		* Quaternion(Vector3.RIGHT, deg_to_rad(-arm_pitch)) \
		* Quaternion(Vector3.UP, deg_to_rad(arm_twist))
	var q_ra := Quaternion(Vector3.BACK, deg_to_rad(-arm_spread)) \
		* Quaternion(Vector3.RIGHT, deg_to_rad(-arm_pitch)) \
		* Quaternion(Vector3.UP, deg_to_rad(-arm_twist))
	_apply_char_space_rot(skeleton, _b_l_arm, q_la)
	_apply_char_space_rot(skeleton, _b_r_arm, q_ra)

	# 7. Khuỷu tay & Cẳng tay
	var q_lf := Quaternion(Vector3.BACK, deg_to_rad(elbow_out)) \
		* Quaternion(Vector3.RIGHT, deg_to_rad(-elbow_bend))
	var q_rf := Quaternion(Vector3.BACK, deg_to_rad(-elbow_out)) \
		* Quaternion(Vector3.RIGHT, deg_to_rad(-elbow_bend))
	_apply_char_space_rot(skeleton, _b_l_forearm, q_lf)
	_apply_char_space_rot(skeleton, _b_r_forearm, q_rf)


func _restore_cached_if_paused(skel: Skeleton3D) -> void:
	if _has_hips_cache and _b_hips >= 0:
		var cur_hp := skel.get_bone_pose_position(_b_hips)
		if cur_hp.is_equal_approx(_last_written_hips_pos):
			skel.set_bone_pose_position(_b_hips, _last_base_hips_pos)
			_last_written_hips_pos = _last_base_hips_pos
	for b_idx in _last_written_rot.keys():
		var idx: int = int(b_idx)
		var cur_r := skel.get_bone_pose_rotation(idx)
		if cur_r.is_equal_approx(_last_written_rot[idx]):
			skel.set_bone_pose_rotation(idx, _last_base_rot[idx])
			_last_written_rot[idx] = _last_base_rot[idx]


func _apply_char_space_rot(skel: Skeleton3D, bone_idx: int, q_char: Quaternion) -> void:
	if bone_idx < 0:
		return
	var cur_local: Quaternion = skel.get_bone_pose_rotation(bone_idx)
	if _last_written_rot.has(bone_idx) and cur_local.is_equal_approx(_last_written_rot[bone_idx]):
		cur_local = _last_base_rot[bone_idx]
	_last_base_rot[bone_idx] = cur_local

	var new_local: Quaternion = cur_local
	if not q_char.is_equal_approx(Quaternion.IDENTITY):
		var parent_idx := skel.get_bone_parent(bone_idx)
		var parent_g_rot: Quaternion = Quaternion.IDENTITY
		if parent_idx >= 0:
			parent_g_rot = skel.get_bone_global_pose(parent_idx).basis.get_rotation_quaternion()
		var delta_local: Quaternion = parent_g_rot.inverse() * q_char * parent_g_rot
		new_local = (delta_local * cur_local).normalized()

	skel.set_bone_pose_rotation(bone_idx, new_local)
	_last_written_rot[bone_idx] = new_local
