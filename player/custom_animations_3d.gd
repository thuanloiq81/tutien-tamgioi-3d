class_name CustomAnimations3D
extends RefCounted

# ==============================================================================
# HỆ THỐNG TẠO HOẠT ẢNH 3D CHUẨN BỘ XƯƠNG MIXAMO (Skeleton3D AnimationLibrary)
# - Đọc trực tiếp bone rest & idle pose của TỪNG mô hình trong 8 nhân vật.
# - Chuyển đổi góc xoay theo không gian chuẩn Mô Hình (+X = Trái, +Y = Lên, +Z = Trước)
#   sang Quaternion cục bộ từng khớp xương bằng liên hợp Quaternion chính xác tuyệt đối:
#       q_local = (R_parent_rest^-1 * dQ_model * R_parent_rest) * q_base
#   -> Không bị vặn tay, không gãy khuỷu/gối ngược trên cả 8 mô hình Nam/Nữ.
# ==============================================================================

const TRACKED_BONES: Array[String] = [
	"mixamorig_Hips",
	"mixamorig_Spine",
	"mixamorig_Spine1",
	"mixamorig_Spine2",
	"mixamorig_Neck",
	"mixamorig_Head",
	"mixamorig_LeftShoulder",
	"mixamorig_LeftArm",
	"mixamorig_LeftForeArm",
	"mixamorig_LeftHand",
	"mixamorig_RightShoulder",
	"mixamorig_RightArm",
	"mixamorig_RightForeArm",
	"mixamorig_RightHand",
	"mixamorig_LeftUpLeg",
	"mixamorig_LeftLeg",
	"mixamorig_LeftFoot",
	"mixamorig_RightUpLeg",
	"mixamorig_RightLeg",
	"mixamorig_RightFoot",
]

# Quy ước không gian Mô Hình (đã xác minh từ SmartRigArmature/Skeleton3D):
#   +X = Bên Trái nhân vật | +Y = Lên Trời | +Z = Phía Trước Mặt
#   pitch_x (-): Nâng cánh tay/đùi ra TRƯỚC (+Z); pitch_x (+): Cúi lưng ra trước / Gập gối ra sau (-Z)
#   yaw_y   (+): Xoay mặt/thân sang TRÁI (+X);    yaw_y   (-): Xoay sang PHẢI (-X)
#   roll_z  (+): Dang tay TRÁI lên/ra ngoài;      roll_z  (-): Dang tay PHẢI lên/ra ngoài

const MEDITATE_CFG_PATH: String = "res://player/data/meditate_pose.cfg"
const JUMP_FBX_PATH: String = "res://assets_3d/Jumping.fbx"
const CUSTOM_ANIMS_GLB_PATH: String = "res://assets_3d/player_custom_anims.glb"

const CUSTOM_GLB_LOOP_ANIMS := {
	"fly_cloud": true,
	"ride_beast": true,
	"ride_beast_wide": true,
}

static var _jump_fbx_cache: Dictionary = {}
static var _jump_anim_cache: Dictionary = {}
static var _custom_glb_cache: Dictionary = {}
static var _custom_retarget_cache: Dictionary = {}

static func load_meditate_pose_cfg() -> Dictionary:
	var cfg := {
		"hips": 0.0,
		"spine": 14.0,
		"spine1": 24.0,
		"spine2": -12.0,
		"neck": -12.0,
		"head": 2.0,
		"arm_pitch": 6.0,
		"arm_out": 0.0,
	}
	var f := ConfigFile.new()
	if f.load(MEDITATE_CFG_PATH) == OK:
		for k: String in cfg.keys():
			cfg[k] = float(f.get_value("meditate", k, cfg[k]))
	return cfg

static func save_meditate_pose_cfg(pose_cfg: Dictionary) -> void:
	var f := ConfigFile.new()
	for k: String in pose_cfg.keys():
		f.set_value("meditate", k, float(pose_cfg[k]))
	f.save(MEDITATE_CFG_PATH)

const AnimPoseMod = preload("res://player/anim_pose_modifier_3d.gd")

const UNIFIED_LOOP_ANIMS: Array[String] = [
	"idle", "walk", "run", "meditate", "fly_cloud", "ride_beast", "ride_beast_wide"
]
const UNIFIED_ONCE_ANIMS: Array[String] = [
	"jump", "hit", "death", "mine", "gather",
	"slash", "palm_push", "sword_point", "overhead_slam", "spin_sweep",
	"power_up_buff", "savage_charge", "sky_summon_ult",
	"ride_attack", "ride_attack_wide", "ride_cast", "ride_cast_wide"
]

static func install_custom_animations(anim_player: AnimationPlayer, skel: Skeleton3D, idle_anim_name: String = "idle", meditate_override: Dictionary = {}) -> void:
	if not is_instance_valid(anim_player) or not is_instance_valid(skel):
		return

	# Tự động gắn bộ chỉnh dáng tay chân theo Animation (VFXTuningConfig F9) cho mọi nhân vật Nam/Nữ
	AnimPoseMod.attach_to_skeleton(skel, anim_player, false)

	# Đường nhanh cho Bộ Model & 24 Animation Thống Nhất (nam_unified / nu_unified):
	# Toàn bộ 24 clip cơ sinh học đã được bake trực tiếp vào GLB -> thiết lập loop chuẩn tức thì (0ms), không cần retarget runtime!
	if anim_player.has_animation("idle") and anim_player.has_animation("palm_push") and anim_player.has_animation("ride_beast"):
		for a_loop in UNIFIED_LOOP_ANIMS:
			if anim_player.has_animation(a_loop):
				anim_player.get_animation(a_loop).loop_mode = Animation.LOOP_LINEAR
		for a_once in UNIFIED_ONCE_ANIMS:
			if anim_player.has_animation(a_once):
				anim_player.get_animation(a_once).loop_mode = Animation.LOOP_NONE
		return

	var root_node := anim_player.get_node_or_null(anim_player.root_node)
	if not root_node:
		return
	var skel_path := String(root_node.get_path_to(skel))

	# 1. Thu thập pose cơ bản từ khung đầu của idle (để chuyển cảnh vào/ra mượt 100%, không bị khựng)
	var base_rots: Dictionary = {}
	var parent_rest_q: Dictionary = {}
	var idle_anim: Animation = anim_player.get_animation(idle_anim_name) if anim_player.has_animation(idle_anim_name) else null

	for bname in TRACKED_BONES:
		var bidx := skel.find_bone(bname)
		if bidx == -1:
			continue
		var rest_q := skel.get_bone_rest(bidx).basis.get_rotation_quaternion().normalized()
		var q0 := rest_q
		if idle_anim:
			var t_path := NodePath(skel_path + ":" + bname)
			var tidx := idle_anim.find_track(t_path, Animation.TYPE_ROTATION_3D)
			if tidx != -1 and idle_anim.track_get_key_count(tidx) > 0:
				q0 = idle_anim.rotation_track_interpolate(tidx, 0.0).normalized()
		base_rots[bname] = q0

		var pidx := skel.get_bone_parent(bidx)
		if pidx >= 0:
			parent_rest_q[bname] = skel.get_bone_global_rest(pidx).basis.get_rotation_quaternion().normalized()
		else:
			parent_rest_q[bname] = Quaternion.IDENTITY

	var base_hips_pos := Vector3.ZERO
	var hips_idx_main := skel.find_bone("mixamorig_Hips")
	if hips_idx_main >= 0:
		base_hips_pos = skel.get_bone_rest(hips_idx_main).origin
		if idle_anim:
			var hp_path := NodePath(skel_path + ":mixamorig_Hips")
			var hp_ti := idle_anim.find_track(hp_path, Animation.TYPE_POSITION_3D)
			if hp_ti != -1 and idle_anim.track_get_key_count(hp_ti) > 0:
				base_hips_pos = idle_anim.position_track_interpolate(hp_ti, 0.0)

	# 2. Khởi tạo AnimationLibrary "custom" (Chuỗi động học võ thuật cổ phong: Hạ tấn -> Xoay hông -> Xoắn sống lưng -> Mở bả vai -> Phát kình -> Định thế -> Thu chiêu)
	var lib := AnimationLibrary.new()

	# --- 1. THÔI CHƯỞNG PHÁP ẤN (Pháp Tu / Luyện Đan / Trận Pháp — Thu tay hộ đan điền, chùng gối đẩy chưởng xoáy kình) ---
	lib.add_animation("palm_push", _build_anim(skel_path, base_rots, parent_rest_q, 0.56, Animation.LOOP_NONE, [
		[0.00, {}],
		[0.11, {
			"_hips_pos": Vector3(0.0, -0.04, -0.02),
			"mixamorig_Hips": Vector3(4, -22, 0),
			"mixamorig_Spine": Vector3(4, -10, 0),
			"mixamorig_Spine1": Vector3(4, -10, 0),
			"mixamorig_Spine2": Vector3(3, -8, 0),
			"mixamorig_Neck": Vector3(-2, 22, 0),
			"mixamorig_Head": Vector3(-2, 26, 0),
			"mixamorig_RightShoulder": Vector3(0, -10, 0),
			"mixamorig_RightArm": Vector3(28, -16, -18),
			"mixamorig_RightForeArm": Vector3(-104, 18, 0),
			"mixamorig_RightHand": Vector3(42, 0, 0),
			"mixamorig_LeftShoulder": Vector3(0, 8, 0),
			"mixamorig_LeftArm": Vector3(-52, -18, 16),
			"mixamorig_LeftForeArm": Vector3(-68, -16, 0),
			"mixamorig_LeftHand": Vector3(48, 0, 0),
			"mixamorig_LeftUpLeg": Vector3(-16, 6, 4),
			"mixamorig_LeftLeg": Vector3(26, 0, 0),
			"mixamorig_LeftFoot": Vector3(-10, 0, 0),
			"mixamorig_RightUpLeg": Vector3(10, -8, -4),
			"mixamorig_RightLeg": Vector3(20, 0, 0),
			"mixamorig_RightFoot": Vector3(-14, 0, 0),
		}],
		[0.22, {
			"_hips_pos": Vector3(0.0, -0.07, 0.05),
			"mixamorig_Hips": Vector3(7, 20, 0),
			"mixamorig_Spine": Vector3(6, 9, 0),
			"mixamorig_Spine1": Vector3(6, 9, 0),
			"mixamorig_Spine2": Vector3(5, 10, 0),
			"mixamorig_Neck": Vector3(-4, -22, 0),
			"mixamorig_Head": Vector3(-6, -24, 0),
			"mixamorig_RightShoulder": Vector3(0, 18, -4),
			"mixamorig_RightArm": Vector3(-90, 12, -8),
			"mixamorig_RightForeArm": Vector3(-14, 0, 0),
			"mixamorig_RightHand": Vector3(64, 0, -8),
			"mixamorig_LeftShoulder": Vector3(0, -12, 0),
			"mixamorig_LeftArm": Vector3(26, 14, 22),
			"mixamorig_LeftForeArm": Vector3(-88, -22, 0),
			"mixamorig_LeftHand": Vector3(28, 0, 0),
			"mixamorig_LeftUpLeg": Vector3(-28, 6, 5),
			"mixamorig_LeftLeg": Vector3(36, 0, 0),
			"mixamorig_LeftFoot": Vector3(-8, 0, 0),
			"mixamorig_RightUpLeg": Vector3(20, -10, -5),
			"mixamorig_RightLeg": Vector3(16, 0, 0),
			"mixamorig_RightFoot": Vector3(-18, 0, 0),
		}],
		[0.34, {
			"_hips_pos": Vector3(0.0, -0.06, 0.04),
			"mixamorig_Hips": Vector3(6, 16, 0),
			"mixamorig_Spine": Vector3(5, 7, 0),
			"mixamorig_Spine1": Vector3(5, 7, 0),
			"mixamorig_Spine2": Vector3(4, 8, 0),
			"mixamorig_Neck": Vector3(-3, -18, 0),
			"mixamorig_Head": Vector3(-5, -18, 0),
			"mixamorig_RightShoulder": Vector3(0, 14, -3),
			"mixamorig_RightArm": Vector3(-84, 10, -10),
			"mixamorig_RightForeArm": Vector3(-20, 0, 0),
			"mixamorig_RightHand": Vector3(52, 0, -6),
			"mixamorig_LeftArm": Vector3(20, 10, 18),
			"mixamorig_LeftForeArm": Vector3(-76, -18, 0),
			"mixamorig_LeftUpLeg": Vector3(-22, 4, 4),
			"mixamorig_LeftLeg": Vector3(28, 0, 0),
			"mixamorig_LeftFoot": Vector3(-6, 0, 0),
			"mixamorig_RightUpLeg": Vector3(14, -6, -4),
			"mixamorig_RightLeg": Vector3(14, 0, 0),
			"mixamorig_RightFoot": Vector3(-12, 0, 0),
		}],
		[0.56, {}],
	], base_hips_pos))

	# --- 2. CHỈ KIẾM QUYẾT / NGỰ KIẾM PHÁP (Nghiêng thân kiếm tiên, tay trái bắt kiếm quyết hộ ngực, tay phải điểm thẳng mục tiêu) ---
	lib.add_animation("sword_point", _build_anim(skel_path, base_rots, parent_rest_q, 0.58, Animation.LOOP_NONE, [
		[0.00, {}],
		[0.12, {
			"_hips_pos": Vector3(0.0, -0.04, -0.02),
			"mixamorig_Hips": Vector3(3, -26, 0),
			"mixamorig_Spine": Vector3(3, -10, 0),
			"mixamorig_Spine1": Vector3(3, -10, 0),
			"mixamorig_Spine2": Vector3(2, -10, 0),
			"mixamorig_Neck": Vector3(-2, 24, 0),
			"mixamorig_Head": Vector3(-3, 28, 0),
			"mixamorig_RightShoulder": Vector3(0, -8, -6),
			"mixamorig_RightArm": Vector3(-116, -20, -28),
			"mixamorig_RightForeArm": Vector3(-62, 10, 0),
			"mixamorig_RightHand": Vector3(-12, 0, 0),
			"mixamorig_LeftShoulder": Vector3(0, 10, 0),
			"mixamorig_LeftArm": Vector3(-64, -38, 16),
			"mixamorig_LeftForeArm": Vector3(-84, -24, 0),
			"mixamorig_LeftHand": Vector3(18, 0, 0),
			"mixamorig_LeftUpLeg": Vector3(-14, 6, 4),
			"mixamorig_LeftLeg": Vector3(22, 0, 0),
			"mixamorig_LeftFoot": Vector3(-8, 0, 0),
		}],
		[0.24, {
			"_hips_pos": Vector3(0.0, -0.06, 0.05),
			"mixamorig_Hips": Vector3(5, 22, 0),
			"mixamorig_Spine": Vector3(5, 9, 0),
			"mixamorig_Spine1": Vector3(5, 9, 0),
			"mixamorig_Spine2": Vector3(4, 10, 0),
			"mixamorig_Neck": Vector3(-3, -22, 0),
			"mixamorig_Head": Vector3(-5, -26, 0),
			"mixamorig_RightShoulder": Vector3(0, 18, -4),
			"mixamorig_RightArm": Vector3(-92, 8, -6),
			"mixamorig_RightForeArm": Vector3(-12, 0, 0),
			"mixamorig_RightHand": Vector3(-18, 0, 0),
			"mixamorig_LeftShoulder": Vector3(0, -10, 4),
			"mixamorig_LeftArm": Vector3(28, 20, 42),
			"mixamorig_LeftForeArm": Vector3(-28, 0, 0),
			"mixamorig_LeftUpLeg": Vector3(-24, 6, 4),
			"mixamorig_LeftLeg": Vector3(32, 0, 0),
			"mixamorig_LeftFoot": Vector3(-8, 0, 0),
			"mixamorig_RightUpLeg": Vector3(18, -8, -4),
			"mixamorig_RightLeg": Vector3(14, 0, 0),
			"mixamorig_RightFoot": Vector3(-16, 0, 0),
		}],
		[0.39, {
			"_hips_pos": Vector3(0.0, -0.05, 0.04),
			"mixamorig_Hips": Vector3(4, 18, 0),
			"mixamorig_Spine": Vector3(4, 7, 0),
			"mixamorig_Spine1": Vector3(4, 7, 0),
			"mixamorig_Spine2": Vector3(3, 8, 0),
			"mixamorig_Neck": Vector3(-2, -18, 0),
			"mixamorig_Head": Vector3(-4, -20, 0),
			"mixamorig_RightShoulder": Vector3(0, 14, -3),
			"mixamorig_RightArm": Vector3(-88, 6, -8),
			"mixamorig_RightForeArm": Vector3(-16, 0, 0),
			"mixamorig_LeftArm": Vector3(20, 14, 30),
			"mixamorig_LeftForeArm": Vector3(-24, 0, 0),
			"mixamorig_LeftUpLeg": Vector3(-18, 4, 3),
			"mixamorig_LeftLeg": Vector3(24, 0, 0),
			"mixamorig_LeftFoot": Vector3(-6, 0, 0),
		}],
		[0.58, {}],
	], base_hips_pos))

	# --- 3. BỔ MẠNH HAI TAY TỪ TRÊN CAO (Phách Sơn Côn, Lôi Đình Thần Búa — Vươn ngực lấy đà cao, sập Cung Bộ giáng lực có nhịp dừng chấn động) ---
	lib.add_animation("overhead_slam", _build_anim(skel_path, base_rots, parent_rest_q, 0.72, Animation.LOOP_NONE, [
		[0.00, {}],
		[0.17, {
			"_hips_pos": Vector3(0.0, 0.03, -0.03),
			"mixamorig_Hips": Vector3(-6, -14, 0),
			"mixamorig_Spine": Vector3(-6, -6, 0),
			"mixamorig_Spine1": Vector3(-7, -6, 0),
			"mixamorig_Spine2": Vector3(-8, -6, 0),
			"mixamorig_Neck": Vector3(6, 14, 0),
			"mixamorig_Head": Vector3(8, 16, 0),
			"mixamorig_RightShoulder": Vector3(-8, -6, -10),
			"mixamorig_RightArm": Vector3(-156, 12, -14),
			"mixamorig_RightForeArm": Vector3(-36, 12, 0),
			"mixamorig_LeftShoulder": Vector3(-8, 6, 10),
			"mixamorig_LeftArm": Vector3(-150, -16, 14),
			"mixamorig_LeftForeArm": Vector3(-42, -14, 0),
			"mixamorig_LeftUpLeg": Vector3(-18, 4, 4),
			"mixamorig_LeftLeg": Vector3(22, 0, 0),
			"mixamorig_LeftFoot": Vector3(-4, 0, 0),
			"mixamorig_RightUpLeg": Vector3(8, -6, -4),
			"mixamorig_RightLeg": Vector3(14, 0, 0),
		}],
		[0.30, {
			"_hips_pos": Vector3(0.0, -0.11, 0.07),
			"mixamorig_Hips": Vector3(15, 16, 0),
			"mixamorig_Spine": Vector3(10, 6, 0),
			"mixamorig_Spine1": Vector3(10, 6, 0),
			"mixamorig_Spine2": Vector3(9, 6, 0),
			"mixamorig_Neck": Vector3(-14, -16, 0),
			"mixamorig_Head": Vector3(-16, -18, 0),
			"mixamorig_RightShoulder": Vector3(8, 14, 4),
			"mixamorig_RightArm": Vector3(-34, 14, -10),
			"mixamorig_RightForeArm": Vector3(-20, 0, 0),
			"mixamorig_RightHand": Vector3(-24, 0, 0),
			"mixamorig_LeftShoulder": Vector3(8, -10, -4),
			"mixamorig_LeftArm": Vector3(-40, -18, 12),
			"mixamorig_LeftForeArm": Vector3(-26, 0, 0),
			"mixamorig_LeftUpLeg": Vector3(-38, 6, 6),
			"mixamorig_LeftLeg": Vector3(52, 0, 0),
			"mixamorig_LeftFoot": Vector3(-14, 0, 0),
			"mixamorig_RightUpLeg": Vector3(24, -8, -6),
			"mixamorig_RightLeg": Vector3(26, 0, 0),
			"mixamorig_RightFoot": Vector3(-22, 0, 0),
		}],
		[0.42, {
			"_hips_pos": Vector3(0.0, -0.10, 0.06),
			"mixamorig_Hips": Vector3(13, 14, 0),
			"mixamorig_Spine": Vector3(8, 5, 0),
			"mixamorig_Spine1": Vector3(8, 5, 0),
			"mixamorig_Spine2": Vector3(7, 5, 0),
			"mixamorig_Neck": Vector3(-12, -14, 0),
			"mixamorig_Head": Vector3(-14, -14, 0),
			"mixamorig_RightArm": Vector3(-40, 12, -10),
			"mixamorig_RightForeArm": Vector3(-24, 0, 0),
			"mixamorig_LeftArm": Vector3(-44, -14, 12),
			"mixamorig_LeftForeArm": Vector3(-28, 0, 0),
			"mixamorig_LeftUpLeg": Vector3(-30, 5, 5),
			"mixamorig_LeftLeg": Vector3(42, 0, 0),
			"mixamorig_LeftFoot": Vector3(-12, 0, 0),
			"mixamorig_RightUpLeg": Vector3(18, -6, -5),
			"mixamorig_RightLeg": Vector3(20, 0, 0),
			"mixamorig_RightFoot": Vector3(-16, 0, 0),
		}],
		[0.72, {}],
	], base_hips_pos))

	# --- 4. QUÉT NGANG VẶN EO TOÀN LỰC (Hoành Tảo Thiên Quân, Phi Chùy Trấn Kích — Hạ Mã Bộ xoay hông dẫn côn quét vòm rộng) ---
	lib.add_animation("spin_sweep", _build_anim(skel_path, base_rots, parent_rest_q, 0.64, Animation.LOOP_NONE, [
		[0.00, {}],
		[0.12, {
			"_hips_pos": Vector3(0.0, -0.06, -0.02),
			"mixamorig_Hips": Vector3(6, -38, 0),
			"mixamorig_Spine": Vector3(4, -14, 0),
			"mixamorig_Spine1": Vector3(4, -14, 0),
			"mixamorig_Spine2": Vector3(3, -14, 0),
			"mixamorig_Neck": Vector3(-2, 34, 0),
			"mixamorig_Head": Vector3(-3, 40, 0),
			"mixamorig_RightShoulder": Vector3(0, -16, 0),
			"mixamorig_RightArm": Vector3(-76, -48, -44),
			"mixamorig_RightForeArm": Vector3(-28, 0, 0),
			"mixamorig_LeftArm": Vector3(-58, -36, 20),
			"mixamorig_LeftForeArm": Vector3(-56, 0, 0),
			"mixamorig_RightUpLeg": Vector3(-22, -8, -6),
			"mixamorig_RightLeg": Vector3(32, 0, 0),
			"mixamorig_RightFoot": Vector3(-10, 0, 0),
			"mixamorig_LeftUpLeg": Vector3(-14, 8, 6),
			"mixamorig_LeftLeg": Vector3(22, 0, 0),
			"mixamorig_LeftFoot": Vector3(-8, 0, 0),
		}],
		[0.28, {
			"_hips_pos": Vector3(0.0, -0.08, 0.05),
			"mixamorig_Hips": Vector3(9, 42, 0),
			"mixamorig_Spine": Vector3(6, 14, 0),
			"mixamorig_Spine1": Vector3(5, 14, 0),
			"mixamorig_Spine2": Vector3(4, 14, 0),
			"mixamorig_Neck": Vector3(-4, -36, 0),
			"mixamorig_Head": Vector3(-5, -42, 0),
			"mixamorig_RightShoulder": Vector3(0, 20, 0),
			"mixamorig_RightArm": Vector3(-84, 54, -22),
			"mixamorig_RightForeArm": Vector3(-16, 0, 0),
			"mixamorig_LeftArm": Vector3(24, 24, 46),
			"mixamorig_LeftForeArm": Vector3(-26, 0, 0),
			"mixamorig_LeftUpLeg": Vector3(-28, 8, 6),
			"mixamorig_LeftLeg": Vector3(38, 0, 0),
			"mixamorig_LeftFoot": Vector3(-10, 0, 0),
			"mixamorig_RightUpLeg": Vector3(16, -8, -6),
			"mixamorig_RightLeg": Vector3(18, 0, 0),
			"mixamorig_RightFoot": Vector3(-14, 0, 0),
		}],
		[0.44, {
			"_hips_pos": Vector3(0.0, -0.05, 0.03),
			"mixamorig_Hips": Vector3(6, 26, 0),
			"mixamorig_Spine": Vector3(4, 9, 0),
			"mixamorig_Spine1": Vector3(4, 9, 0),
			"mixamorig_Spine2": Vector3(3, 8, 0),
			"mixamorig_Neck": Vector3(-2, -22, 0),
			"mixamorig_Head": Vector3(-3, -26, 0),
			"mixamorig_RightArm": Vector3(-64, 34, -16),
			"mixamorig_RightForeArm": Vector3(-22, 0, 0),
			"mixamorig_LeftArm": Vector3(14, 16, 28),
			"mixamorig_LeftUpLeg": Vector3(-18, 4, 4),
			"mixamorig_LeftLeg": Vector3(24, 0, 0),
			"mixamorig_LeftFoot": Vector3(-6, 0, 0),
		}],
		[0.64, {}],
	], base_hips_pos))

	# --- 5. TRẦM ĐAN ĐIỀN KHAI MÀN SÁNG BẢO HỘ (Kim Cang Thể, Bát Quái Hỏa, Cuồng Bạo Ấn, Giáp Hộ Thân, Tụ Linh Trận) ---
	lib.add_animation("power_up_buff", _build_anim(skel_path, base_rots, parent_rest_q, 0.80, Animation.LOOP_NONE, [
		[0.00, {}],
		[0.20, {
			"_hips_pos": Vector3(0.0, -0.10, 0.0),
			"mixamorig_Hips": Vector3(8, 0, 0),
			"mixamorig_Spine": Vector3(7, 0, 0),
			"mixamorig_Spine1": Vector3(6, 0, 0),
			"mixamorig_Spine2": Vector3(6, 0, 0),
			"mixamorig_Neck": Vector3(6, 0, 0),
			"mixamorig_Head": Vector3(10, 0, 0),
			"mixamorig_LeftArm": Vector3(-66, -42, 16),
			"mixamorig_LeftForeArm": Vector3(-84, -22, 0),
			"mixamorig_RightArm": Vector3(-66, 42, -16),
			"mixamorig_RightForeArm": Vector3(-84, 22, 0),
			"mixamorig_LeftUpLeg": Vector3(-28, 10, 10),
			"mixamorig_LeftLeg": Vector3(44, 0, 0),
			"mixamorig_LeftFoot": Vector3(-16, 0, 0),
			"mixamorig_RightUpLeg": Vector3(-28, -10, -10),
			"mixamorig_RightLeg": Vector3(44, 0, 0),
			"mixamorig_RightFoot": Vector3(-16, 0, 0),
		}],
		[0.38, {
			"_hips_pos": Vector3(0.0, -0.03, 0.0),
			"mixamorig_Hips": Vector3(-3, 0, 0),
			"mixamorig_Spine": Vector3(-5, 0, 0),
			"mixamorig_Spine1": Vector3(-6, 0, 0),
			"mixamorig_Spine2": Vector3(-8, 0, 0),
			"mixamorig_Neck": Vector3(-8, 0, 0),
			"mixamorig_Head": Vector3(-12, 0, 0),
			"mixamorig_LeftShoulder": Vector3(0, -10, 8),
			"mixamorig_LeftArm": Vector3(-28, 22, 104),
			"mixamorig_LeftForeArm": Vector3(-22, 0, 0),
			"mixamorig_LeftHand": Vector3(36, 0, 0),
			"mixamorig_RightShoulder": Vector3(0, 10, -8),
			"mixamorig_RightArm": Vector3(-28, -22, -104),
			"mixamorig_RightForeArm": Vector3(-22, 0, 0),
			"mixamorig_RightHand": Vector3(36, 0, 0),
			"mixamorig_LeftUpLeg": Vector3(-12, 8, 8),
			"mixamorig_LeftLeg": Vector3(18, 0, 0),
			"mixamorig_LeftFoot": Vector3(-6, 0, 0),
			"mixamorig_RightUpLeg": Vector3(-12, -8, -8),
			"mixamorig_RightLeg": Vector3(18, 0, 0),
			"mixamorig_RightFoot": Vector3(-6, 0, 0),
		}],
		[0.58, {
			"_hips_pos": Vector3(0.0, -0.02, 0.0),
			"mixamorig_Spine": Vector3(-4, 0, 0),
			"mixamorig_Spine1": Vector3(-4, 0, 0),
			"mixamorig_Spine2": Vector3(-6, 0, 0),
			"mixamorig_Head": Vector3(-8, 0, 0),
			"mixamorig_LeftArm": Vector3(-22, 16, 82),
			"mixamorig_RightArm": Vector3(-22, -16, -82),
		}],
		[0.80, {}],
	], base_hips_pos))

	# --- 6. MAN HOANG XUNG KÍCH (Thiết Sơn Kháo — Hạ thấp trọng tâm lao vai húc phá trận) ---
	lib.add_animation("savage_charge", _build_anim(skel_path, base_rots, parent_rest_q, 0.62, Animation.LOOP_NONE, [
		[0.00, {}],
		[0.12, {
			"_hips_pos": Vector3(0.0, -0.10, 0.06),
			"mixamorig_Hips": Vector3(16, 22, 0),
			"mixamorig_Spine": Vector3(10, 8, 0),
			"mixamorig_Spine1": Vector3(10, 8, 0),
			"mixamorig_Spine2": Vector3(8, 8, 0),
			"mixamorig_Neck": Vector3(-12, -20, 0),
			"mixamorig_Head": Vector3(-16, -24, 0),
			"mixamorig_RightShoulder": Vector3(4, 24, 0),
			"mixamorig_RightArm": Vector3(-56, 36, -18),
			"mixamorig_RightForeArm": Vector3(-92, 22, 0),
			"mixamorig_LeftArm": Vector3(36, 12, 34),
			"mixamorig_LeftForeArm": Vector3(-38, 0, 0),
			"mixamorig_LeftUpLeg": Vector3(-42, 6, 6),
			"mixamorig_LeftLeg": Vector3(52, 0, 0),
			"mixamorig_LeftFoot": Vector3(-12, 0, 0),
			"mixamorig_RightUpLeg": Vector3(32, -8, -6),
			"mixamorig_RightLeg": Vector3(24, 0, 0),
			"mixamorig_RightFoot": Vector3(-20, 0, 0),
		}],
		[0.38, {
			"_hips_pos": Vector3(0.0, -0.08, 0.05),
			"mixamorig_Hips": Vector3(14, 18, 0),
			"mixamorig_Spine": Vector3(8, 6, 0),
			"mixamorig_Spine1": Vector3(8, 6, 0),
			"mixamorig_Spine2": Vector3(6, 6, 0),
			"mixamorig_Neck": Vector3(-10, -16, 0),
			"mixamorig_Head": Vector3(-14, -20, 0),
			"mixamorig_RightArm": Vector3(-52, 32, -16),
			"mixamorig_RightForeArm": Vector3(-84, 18, 0),
			"mixamorig_LeftArm": Vector3(30, 10, 28),
			"mixamorig_LeftUpLeg": Vector3(-34, 4, 4),
			"mixamorig_LeftLeg": Vector3(40, 0, 0),
			"mixamorig_LeftFoot": Vector3(-10, 0, 0),
			"mixamorig_RightUpLeg": Vector3(24, -6, -4),
			"mixamorig_RightLeg": Vector3(18, 0, 0),
		}],
		[0.62, {}],
	], base_hips_pos))

	# --- 7. DẪN CỬU TIÊU ĐẠI PHÁP (Chiêu 4 Tuyệt Kỹ — Hai tay nâng thiên địa linh khí rồi ấn pháp quyết giáng xuống mục tiêu) ---
	lib.add_animation("sky_summon_ult", _build_anim(skel_path, base_rots, parent_rest_q, 0.92, Animation.LOOP_NONE, [
		[0.00, {}],
		[0.22, {
			"_hips_pos": Vector3(0.0, 0.02, -0.02),
			"mixamorig_Hips": Vector3(-4, 0, 0),
			"mixamorig_Spine": Vector3(-5, 0, 0),
			"mixamorig_Spine1": Vector3(-6, 0, 0),
			"mixamorig_Spine2": Vector3(-8, 0, 0),
			"mixamorig_Neck": Vector3(-10, 0, 0),
			"mixamorig_Head": Vector3(-14, 0, 0),
			"mixamorig_LeftShoulder": Vector3(-8, 0, 12),
			"mixamorig_LeftArm": Vector3(-148, 10, 28),
			"mixamorig_LeftForeArm": Vector3(-22, 0, 0),
			"mixamorig_LeftHand": Vector3(32, 0, 0),
			"mixamorig_RightShoulder": Vector3(-8, 0, -12),
			"mixamorig_RightArm": Vector3(-148, -10, -28),
			"mixamorig_RightForeArm": Vector3(-22, 0, 0),
			"mixamorig_RightHand": Vector3(32, 0, 0),
			"mixamorig_LeftUpLeg": Vector3(-12, 6, 6),
			"mixamorig_LeftLeg": Vector3(16, 0, 0),
			"mixamorig_RightUpLeg": Vector3(-12, -6, -6),
			"mixamorig_RightLeg": Vector3(16, 0, 0),
		}],
		[0.44, {
			"_hips_pos": Vector3(0.0, -0.08, 0.05),
			"mixamorig_Hips": Vector3(8, 16, 0),
			"mixamorig_Spine": Vector3(7, 6, 0),
			"mixamorig_Spine1": Vector3(7, 6, 0),
			"mixamorig_Spine2": Vector3(6, 6, 0),
			"mixamorig_Neck": Vector3(-8, -14, 0),
			"mixamorig_Head": Vector3(-10, -18, 0),
			"mixamorig_RightShoulder": Vector3(0, 16, 0),
			"mixamorig_RightArm": Vector3(-78, 12, -10),
			"mixamorig_RightForeArm": Vector3(-16, 0, 0),
			"mixamorig_RightHand": Vector3(44, 0, 0),
			"mixamorig_LeftArm": Vector3(-56, -32, 18),
			"mixamorig_LeftForeArm": Vector3(-78, -16, 0),
			"mixamorig_LeftUpLeg": Vector3(-26, 6, 5),
			"mixamorig_LeftLeg": Vector3(34, 0, 0),
			"mixamorig_LeftFoot": Vector3(-8, 0, 0),
			"mixamorig_RightUpLeg": Vector3(18, -8, -5),
			"mixamorig_RightLeg": Vector3(16, 0, 0),
			"mixamorig_RightFoot": Vector3(-16, 0, 0),
		}],
		[0.68, {
			"_hips_pos": Vector3(0.0, -0.05, 0.03),
			"mixamorig_Hips": Vector3(6, 12, 0),
			"mixamorig_Spine": Vector3(5, 4, 0),
			"mixamorig_Spine1": Vector3(5, 4, 0),
			"mixamorig_Spine2": Vector3(4, 4, 0),
			"mixamorig_Neck": Vector3(-5, -10, 0),
			"mixamorig_Head": Vector3(-7, -12, 0),
			"mixamorig_RightArm": Vector3(-72, 10, -10),
			"mixamorig_LeftArm": Vector3(-48, -26, 16),
			"mixamorig_LeftForeArm": Vector3(-68, -14, 0),
		}],
		[0.92, {}],
	], base_hips_pos))

	# --- 8. TƯ THẾ NGỰ VÂN TIÊN NHÂN (Đằng Vân / Ngự Ma Vân — Ngực mở uy nghi, tay chắp sau lưng / đỡ pháp quyết, hít thở bồng bềnh) ---
	lib.add_animation("fly_cloud", _build_anim(skel_path, base_rots, parent_rest_q, 2.40, Animation.LOOP_LINEAR, [
		[0.00, {
			"mixamorig_Hips": Vector3(4, -10, 0),
			"mixamorig_Spine": Vector3(4, -4, 0),
			"mixamorig_Spine1": Vector3(-3, -4, 0),
			"mixamorig_Spine2": Vector3(-6, -4, 0),
			"mixamorig_Neck": Vector3(-2, 10, 0),
			"mixamorig_Head": Vector3(-3, 12, 0),
			"mixamorig_LeftArm": Vector3(52, 0, 14),
			"mixamorig_LeftForeArm": Vector3(16, 0, -68),
			"mixamorig_RightArm": Vector3(48, 0, -14),
			"mixamorig_RightForeArm": Vector3(14, 0, 64),
			"mixamorig_LeftUpLeg": Vector3(-8, 6, 5),
			"mixamorig_LeftLeg": Vector3(16, 0, 0),
			"mixamorig_LeftFoot": Vector3(8, 0, 0),
			"mixamorig_RightUpLeg": Vector3(8, -6, -5),
			"mixamorig_RightLeg": Vector3(18, 0, 0),
			"mixamorig_RightFoot": Vector3(10, 0, 0),
		}],
		[1.20, {
			"mixamorig_Hips": Vector3(7, -8, 0),
			"mixamorig_Spine": Vector3(6, -3, 0),
			"mixamorig_Spine1": Vector3(-4, -3, 0),
			"mixamorig_Spine2": Vector3(-9, -3, 0),
			"mixamorig_Neck": Vector3(-3, 8, 0),
			"mixamorig_Head": Vector3(-5, 11, 0),
			"mixamorig_LeftArm": Vector3(56, 0, 16),
			"mixamorig_LeftForeArm": Vector3(18, 0, -70),
			"mixamorig_RightArm": Vector3(52, 0, -16),
			"mixamorig_RightForeArm": Vector3(16, 0, 66),
			"mixamorig_LeftUpLeg": Vector3(-12, 6, 5),
			"mixamorig_LeftLeg": Vector3(22, 0, 0),
			"mixamorig_LeftFoot": Vector3(12, 0, 0),
			"mixamorig_RightUpLeg": Vector3(12, -6, -5),
			"mixamorig_RightLeg": Vector3(24, 0, 0),
			"mixamorig_RightFoot": Vector3(14, 0, 0),
		}],
		[2.40, {
			"mixamorig_Hips": Vector3(4, -10, 0),
			"mixamorig_Spine": Vector3(4, -4, 0),
			"mixamorig_Spine1": Vector3(-3, -4, 0),
			"mixamorig_Spine2": Vector3(-6, -4, 0),
			"mixamorig_Neck": Vector3(-2, 10, 0),
			"mixamorig_Head": Vector3(-3, 12, 0),
			"mixamorig_LeftArm": Vector3(52, 0, 14),
			"mixamorig_LeftForeArm": Vector3(16, 0, -68),
			"mixamorig_RightArm": Vector3(48, 0, -14),
			"mixamorig_RightForeArm": Vector3(14, 0, 64),
			"mixamorig_LeftUpLeg": Vector3(-8, 6, 5),
			"mixamorig_LeftLeg": Vector3(16, 0, 0),
			"mixamorig_LeftFoot": Vector3(8, 0, 0),
			"mixamorig_RightUpLeg": Vector3(8, -6, -5),
			"mixamorig_RightLeg": Vector3(18, 0, 0),
			"mixamorig_RightFoot": Vector3(10, 0, 0),
		}],
	]))

	# --- 9. NGỒI KIẾT GIÀ TỌA THIỀN THẲNG LƯNG & MẮT NHÌN THẲNG (dựa trên Sit_Cross_Legged_on_Floor) ---
	var sit_anim: Animation = anim_player.get_animation("Sit_Cross_Legged_on_Floor") if anim_player.has_animation("Sit_Cross_Legged_on_Floor") else null
	if sit_anim:
		var m_cfg: Dictionary = meditate_override if not meditate_override.is_empty() else load_meditate_pose_cfg()
		lib.add_animation("meditate_upright", _build_upright_meditate(skel, skel_path, sit_anim, m_cfg))

	# --- 10. HOẠT ẢNH NHẢY KHINH CÔNG TỪ Jumping.fbx (Retarget T-Pose -> A-Pose chuẩn 0.9999 cho toàn bộ 8 nhân vật) ---
	var jump_anim: Animation = _build_jump_from_fbx(skel, skel_path)
	if jump_anim:
		lib.add_animation("jump", jump_anim)

	# --- 11. TƯ THẾ NGỒI CƯỠI THÚ & CHIẾN ĐẤU TRÊN LƯNG THÚ (ride_beast / ride_attack / ride_cast) ---
	lib.add_animation("ride_beast", _build_ride_beast_anim(skel_path, base_rots, parent_rest_q, false))
	lib.add_animation("ride_beast_wide", _build_ride_beast_anim(skel_path, base_rots, parent_rest_q, true))
	lib.add_animation("ride_attack", _build_ride_attack_anim(skel_path, base_rots, parent_rest_q, false))
	lib.add_animation("ride_attack_wide", _build_ride_attack_anim(skel_path, base_rots, parent_rest_q, true))
	lib.add_animation("ride_cast", _build_ride_cast_anim(skel_path, base_rots, parent_rest_q, false))
	lib.add_animation("ride_cast_wide", _build_ride_cast_anim(skel_path, base_rots, parent_rest_q, true))

	if anim_player.has_animation_library("custom"):
		anim_player.remove_animation_library("custom")
	# Ưu tiên ghi đè bằng hoạt ảnh IK chuẩn hóa từ Blender (assets_3d/player_custom_anims.glb) nếu khả dụng!
	var blender_names: Array[String] = [
		"palm_push", "sword_point", "overhead_slam", "spin_sweep",
		"power_up_buff", "savage_charge", "sky_summon_ult", "fly_cloud",
		"ride_beast", "ride_beast_wide", "ride_attack", "ride_attack_wide",
		"ride_cast", "ride_cast_wide",
	]
	for b_anim_name in blender_names:
		var baked_anim: Animation = _build_anim_from_custom_glb(b_anim_name, skel, skel_path)
		if baked_anim:
			lib.add_animation(b_anim_name, baked_anim)
	anim_player.add_animation_library("custom", lib)

static func _ride_lower_body_dict(is_wide: bool) -> Dictionary:
	var spread_z: float = 48.0 if is_wide else 36.0
	var yaw_out: float = 16.0 if is_wide else 12.0
	var shin_in: float = 26.0 if is_wide else 20.0
	var thigh_fwd: float = -46.0 if is_wide else -50.0
	var knee_bend: float = 64.0
	return {
		"mixamorig_Hips": Vector3(6, 0, 0),
		"mixamorig_LeftUpLeg": Vector3(thigh_fwd, yaw_out, spread_z),
		"mixamorig_LeftLeg": Vector3(knee_bend, 0, -shin_in),
		"mixamorig_LeftFoot": Vector3(14, 0, 0),
		"mixamorig_RightUpLeg": Vector3(thigh_fwd, -yaw_out, -spread_z),
		"mixamorig_RightLeg": Vector3(knee_bend, 0, shin_in),
		"mixamorig_RightFoot": Vector3(14, 0, 0),
	}

static func _merge_pose(base_d: Dictionary, extra_d: Dictionary) -> Dictionary:
	var out := base_d.duplicate()
	for k in extra_d.keys():
		out[k] = extra_d[k]
	return out

static func _build_ride_attack_anim(skel_path: String, base_rots: Dictionary, parent_rest_q: Dictionary, is_wide: bool) -> Animation:
	# Kỵ Chiến Trảm: Nghiêng người giữ thăng bằng trên bàn đạp yên, xoay bả vai và vặn eo chém chéo xuống bên hông thú!
	var legs := _ride_lower_body_dict(is_wide)
	var rest_u := {
		"mixamorig_Spine": Vector3(6, 0, 0),
		"mixamorig_Spine1": Vector3(4, 0, 0),
		"mixamorig_Spine2": Vector3(-6, 0, 0),
		"mixamorig_Neck": Vector3(-3, 0, 0),
		"mixamorig_Head": Vector3(-4, 0, 0),
		"mixamorig_LeftArm": Vector3(-42, 6, -14),
		"mixamorig_LeftForeArm": Vector3(-36, 16, 0),
		"mixamorig_RightArm": Vector3(-24, -4, 14),
		"mixamorig_RightForeArm": Vector3(-28, -14, 0),
	}
	var windup := {
		"mixamorig_Spine": Vector3(4, -12, 0),
		"mixamorig_Spine1": Vector3(2, -12, 0),
		"mixamorig_Spine2": Vector3(-6, -12, 0),
		"mixamorig_Neck": Vector3(-2, 18, 0),
		"mixamorig_Head": Vector3(-3, 22, 0),
		"mixamorig_LeftArm": Vector3(-48, 8, -14),
		"mixamorig_LeftForeArm": Vector3(-42, 18, 0),
		"mixamorig_RightShoulder": Vector3(-6, -10, -8),
		"mixamorig_RightArm": Vector3(-132, -22, -30),
		"mixamorig_RightForeArm": Vector3(-36, -18, 0),
		"mixamorig_RightHand": Vector3(-10, 0, 0),
	}
	var slash := {
		"mixamorig_Spine": Vector3(12, 14, 0),
		"mixamorig_Spine1": Vector3(10, 14, 0),
		"mixamorig_Spine2": Vector3(6, 16, 0),
		"mixamorig_Neck": Vector3(-8, -20, 0),
		"mixamorig_Head": Vector3(-10, -24, 0),
		"mixamorig_LeftArm": Vector3(-38, 12, -20),
		"mixamorig_LeftForeArm": Vector3(-34, 14, 0),
		"mixamorig_RightShoulder": Vector3(6, 18, 4),
		"mixamorig_RightArm": Vector3(-44, 54, 22),
		"mixamorig_RightForeArm": Vector3(-16, 26, 0),
		"mixamorig_RightHand": Vector3(-22, 0, 0),
	}
	var settle := {
		"mixamorig_Spine": Vector3(9, 8, 0),
		"mixamorig_Spine1": Vector3(7, 8, 0),
		"mixamorig_Spine2": Vector3(2, 8, 0),
		"mixamorig_Neck": Vector3(-5, -10, 0),
		"mixamorig_Head": Vector3(-6, -12, 0),
		"mixamorig_LeftArm": Vector3(-40, 8, -16),
		"mixamorig_LeftForeArm": Vector3(-36, 16, 0),
		"mixamorig_RightArm": Vector3(-36, 32, 18),
		"mixamorig_RightForeArm": Vector3(-22, 12, 0),
	}
	return _build_anim(skel_path, base_rots, parent_rest_q, 0.52, Animation.LOOP_NONE, [
		[0.00, _merge_pose(legs, rest_u)],
		[0.12, _merge_pose(legs, windup)],
		[0.25, _merge_pose(legs, slash)],
		[0.36, _merge_pose(legs, settle)],
		[0.52, _merge_pose(legs, rest_u)],
	])

static func _build_ride_cast_anim(skel_path: String, base_rots: Dictionary, parent_rest_q: Dictionary, is_wide: bool) -> Animation:
	# Bấm ấn pháp quyết / thi triển tiên pháp ngay trên lưng Linh Thú!
	var legs := _ride_lower_body_dict(is_wide)
	var rest_u := {
		"mixamorig_Spine": Vector3(6, 0, 0),
		"mixamorig_Spine1": Vector3(4, 0, 0),
		"mixamorig_Spine2": Vector3(-6, 0, 0),
		"mixamorig_Neck": Vector3(-3, 0, 0),
		"mixamorig_Head": Vector3(-4, 0, 0),
		"mixamorig_LeftArm": Vector3(-42, 6, -14),
		"mixamorig_LeftForeArm": Vector3(-36, 16, 0),
		"mixamorig_RightArm": Vector3(-24, -4, 14),
		"mixamorig_RightForeArm": Vector3(-28, -14, 0),
	}
	var gather := {
		"mixamorig_Spine": Vector3(2, 0, 0),
		"mixamorig_Spine1": Vector3(0, 0, 0),
		"mixamorig_Spine2": Vector3(-10, 0, 0),
		"mixamorig_Neck": Vector3(-4, 0, 0),
		"mixamorig_Head": Vector3(-6, 0, 0),
		"mixamorig_LeftArm": Vector3(-58, 18, -24),
		"mixamorig_LeftForeArm": Vector3(-64, 36, 0),
		"mixamorig_LeftHand": Vector3(38, 0, 0),
		"mixamorig_RightArm": Vector3(-58, -18, 24),
		"mixamorig_RightForeArm": Vector3(-64, -36, 0),
		"mixamorig_RightHand": Vector3(38, 0, 0),
	}
	var release := {
		"mixamorig_Spine": Vector3(10, 0, 0),
		"mixamorig_Spine1": Vector3(8, 0, 0),
		"mixamorig_Spine2": Vector3(4, 0, 0),
		"mixamorig_Neck": Vector3(-6, 0, 0),
		"mixamorig_Head": Vector3(-10, 0, 0),
		"mixamorig_LeftShoulder": Vector3(0, 12, 0),
		"mixamorig_LeftArm": Vector3(-88, 10, -8),
		"mixamorig_LeftForeArm": Vector3(-14, 8, 0),
		"mixamorig_LeftHand": Vector3(58, 0, 0),
		"mixamorig_RightShoulder": Vector3(0, -12, 0),
		"mixamorig_RightArm": Vector3(-92, -10, 8),
		"mixamorig_RightForeArm": Vector3(-14, -8, 0),
		"mixamorig_RightHand": Vector3(58, 0, 0),
	}
	var hold_mudra := {
		"mixamorig_Spine": Vector3(8, 0, 0),
		"mixamorig_Spine1": Vector3(6, 0, 0),
		"mixamorig_Spine2": Vector3(2, 0, 0),
		"mixamorig_Neck": Vector3(-5, 0, 0),
		"mixamorig_Head": Vector3(-8, 0, 0),
		"mixamorig_LeftArm": Vector3(-80, 10, -10),
		"mixamorig_LeftForeArm": Vector3(-20, 10, 0),
		"mixamorig_LeftHand": Vector3(46, 0, 0),
		"mixamorig_RightArm": Vector3(-84, -10, 10),
		"mixamorig_RightForeArm": Vector3(-20, -10, 0),
		"mixamorig_RightHand": Vector3(46, 0, 0),
	}
	return _build_anim(skel_path, base_rots, parent_rest_q, 0.56, Animation.LOOP_NONE, [
		[0.00, _merge_pose(legs, rest_u)],
		[0.14, _merge_pose(legs, gather)],
		[0.29, _merge_pose(legs, release)],
		[0.41, _merge_pose(legs, hold_mudra)],
		[0.56, _merge_pose(legs, rest_u)],
	])

static func _build_ride_beast_anim(skel_path: String, base_rots: Dictionary, parent_rest_q: Dictionary, is_wide: bool) -> Animation:
	# Tính toán góc kẹp đùi và cẳng chân theo bề ngang lưng thú:
	# - Thú thân gọn (Sói, Bạch Hổ, Hắc Báo, Kỳ Lân, Chu Tước): mở đùi 36°, cẳng chân ôm vào 20°
	# - Thú thân rộng (Cự Hùng, Man Ngưu, Thiết Trư, Sư Tử, Nham Tích, Cùng Kỳ, Ứng Long): mở đùi 48°, cẳng chân ôm vào 26°
	var spread_z: float = 48.0 if is_wide else 36.0
	var yaw_out: float = 16.0 if is_wide else 12.0
	var shin_in: float = 26.0 if is_wide else 20.0
	var thigh_fwd: float = -46.0 if is_wide else -50.0
	var knee_bend: float = 64.0

	var p0: Dictionary = {
		"mixamorig_Hips": Vector3(6, 0, 0),
		"mixamorig_Spine": Vector3(8, 0, 0),
		"mixamorig_Spine1": Vector3(4, 0, 0),
		"mixamorig_Spine2": Vector3(-6, 0, 0),
		"mixamorig_Head": Vector3(-8, 0, 0),
		"mixamorig_LeftArm": Vector3(-40, 0, -16),
		"mixamorig_LeftForeArm": Vector3(-34, 16, 0),
		"mixamorig_RightArm": Vector3(-22, 0, 14),
		"mixamorig_RightForeArm": Vector3(-28, -14, 0),
		"mixamorig_LeftUpLeg": Vector3(thigh_fwd, yaw_out, spread_z),
		"mixamorig_LeftLeg": Vector3(knee_bend, 0, -shin_in),
		"mixamorig_LeftFoot": Vector3(14, 0, 0),
		"mixamorig_RightUpLeg": Vector3(thigh_fwd, -yaw_out, -spread_z),
		"mixamorig_RightLeg": Vector3(knee_bend, 0, shin_in),
		"mixamorig_RightFoot": Vector3(14, 0, 0),
	}
	var p1: Dictionary = {
		"mixamorig_Hips": Vector3(9, 0, 0),
		"mixamorig_Spine": Vector3(11, 0, 0),
		"mixamorig_Spine1": Vector3(5, 0, 0),
		"mixamorig_Spine2": Vector3(-8, 0, 0),
		"mixamorig_Head": Vector3(-10, 3, 0),
		"mixamorig_LeftArm": Vector3(-44, 0, -18),
		"mixamorig_LeftForeArm": Vector3(-38, 18, 0),
		"mixamorig_RightArm": Vector3(-26, 0, 16),
		"mixamorig_RightForeArm": Vector3(-32, -16, 0),
		"mixamorig_LeftUpLeg": Vector3(thigh_fwd - 3.0, yaw_out, spread_z),
		"mixamorig_LeftLeg": Vector3(knee_bend + 4.0, 0, -shin_in),
		"mixamorig_LeftFoot": Vector3(16, 0, 0),
		"mixamorig_RightUpLeg": Vector3(thigh_fwd - 3.0, -yaw_out, -spread_z),
		"mixamorig_RightLeg": Vector3(knee_bend + 4.0, 0, shin_in),
		"mixamorig_RightFoot": Vector3(16, 0, 0),
	}
	return _build_anim(skel_path, base_rots, parent_rest_q, 1.40, Animation.LOOP_LINEAR, [
		[0.00, p0],
		[0.70, p1],
		[1.40, p0],
	])

static func _eval_pose_fk(skel: Skeleton3D, anim: Animation, skel_path: String, t: float) -> Dictionary:
	var lr: Dictionary = {}
	var lp: Dictionary = {}
	for ti in range(anim.get_track_count()):
		var p := String(anim.track_get_path(ti))
		if not p.begins_with(skel_path + ":"):
			continue
		var bn := p.get_slice(":", 1)
		if anim.track_get_type(ti) == Animation.TYPE_ROTATION_3D:
			lr[bn] = anim.rotation_track_interpolate(ti, t).normalized()
		elif anim.track_get_type(ti) == Animation.TYPE_POSITION_3D:
			lp[bn] = anim.position_track_interpolate(ti, t)
	var g_rot: Dictionary = {}
	for b in range(skel.get_bone_count()):
		var bn := skel.get_bone_name(b)
		var rest := skel.get_bone_rest(b)
		var q_loc: Quaternion = lr[bn] if lr.has(bn) else rest.basis.get_rotation_quaternion().normalized()
		var par := skel.get_bone_parent(b)
		if par >= 0:
			var pbn := skel.get_bone_name(par)
			g_rot[bn] = (g_rot[pbn] * q_loc).normalized()
		else:
			g_rot[bn] = q_loc
	return {"local_rot": lr, "global_rot": g_rot}

static func _build_upright_meditate(skel: Skeleton3D, skel_path: String, sit_anim: Animation, pose_cfg: Dictionary = {}) -> Animation:
	var anim: Animation = sit_anim.duplicate(true)
	anim.loop_mode = Animation.LOOP_LINEAR
	var m_cfg: Dictionary = pose_cfg if not pose_cfg.is_empty() else load_meditate_pose_cfg()

	# Chỉnh thẳng lưng theo trục đứng thực (+Y, không bị ngửa ra sau) + mắt nhìn ngang thẳng (+Z)
	# + bù trừ khớp vai/tay để 2 bàn tay đặt êm ngay trên 2 đầu gối!
	var spine_bones: Array[String] = [
		"mixamorig_Spine",
		"mixamorig_Spine1",
		"mixamorig_Spine2",
		"mixamorig_Neck",
		"mixamorig_Head",
	]
	var arm_comp_bones: Array[String] = [
		"mixamorig_LeftShoulder",
		"mixamorig_RightShoulder",
		"mixamorig_LeftArm",
		"mixamorig_RightArm",
	]
	var leg_comp_bones: Array[String] = [
		"mixamorig_LeftUpLeg",
		"mixamorig_RightUpLeg",
	]
	var all_edit_bones: Array[String] = ["mixamorig_Hips"]
	all_edit_bones.append_array(spine_bones)
	all_edit_bones.append_array(arm_comp_bones)
	all_edit_bones.append_array(leg_comp_bones)

	var dur: float = maxf(0.5, anim.length)
	var sample_steps := 12

	# Lấy dữ liệu FK gốc từ sit_anim trước khi sửa track
	var orig_samples: Array[Dictionary] = []
	for s in range(sample_steps + 1):
		var t: float = (float(s) / float(sample_steps)) * dur
		orig_samples.append(_eval_pose_fk(skel, sit_anim, skel_path, t))

	# Xóa sạch track cũ của các xương cần sửa trước (tránh lệch index!)
	for bn in all_edit_bones:
		var t_path := NodePath(skel_path + ":" + bn)
		var old_ti := anim.find_track(t_path, Animation.TYPE_ROTATION_3D)
		if old_ti != -1:
			anim.remove_track(old_ti)

	# Tạo lại track mới với index cố định
	var bone_tracks: Dictionary = {}
	for bn in all_edit_bones:
		var bi := skel.find_bone(bn)
		if bi == -1:
			continue
		var t_path := NodePath(skel_path + ":" + bn)
		var ti := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(ti, t_path)
		anim.track_set_interpolation_type(ti, Animation.INTERPOLATION_CUBIC)
		bone_tracks[bn] = {"bi": bi, "ti": ti}

	var hips_pitch_deg: float = float(m_cfg.get("hips", 0.0))
	var spine_pitch_offsets_deg := {
		"mixamorig_Spine": float(m_cfg.get("spine", 14.0)),
		"mixamorig_Spine1": float(m_cfg.get("spine1", 24.0)),
		"mixamorig_Spine2": float(m_cfg.get("spine2", -12.0)),
		"mixamorig_Neck": float(m_cfg.get("neck", -12.0)),
		"mixamorig_Head": float(m_cfg.get("head", 2.0)),
	}
	var arm_pitch_deg: float = float(m_cfg.get("arm_pitch", 6.0))
	var arm_out_deg: float = float(m_cfg.get("arm_out", 0.0))

	for s in range(sample_steps + 1):
		var t: float = (float(s) / float(sample_steps)) * dur
		var breath_deg: float = sin((float(s) / float(sample_steps)) * TAU) * 1.1
		var orig_g: Dictionary = orig_samples[s]["global_rot"]

		# 0. Chỉnh góc vùng eo / hông (Hips) & bù trừ đùi (Left/RightUpLeg) để chân xếp bằng vẫn nằm yên trên mặt đất!
		var q_hips_orig: Quaternion = orig_g.get("mixamorig_Hips", Quaternion.IDENTITY)
		var q_hips_new: Quaternion = (Quaternion(Vector3.RIGHT, deg_to_rad(hips_pitch_deg)) * q_hips_orig).normalized()
		if bone_tracks.has("mixamorig_Hips"):
			anim.rotation_track_insert_key(bone_tracks["mixamorig_Hips"]["ti"], t, q_hips_new)
		for side_l: String in ["Left", "Right"]:
			var uleg_bn: String = "mixamorig_" + side_l + "UpLeg"
			if bone_tracks.has(uleg_bn):
				var uleg_bi: int = bone_tracks[uleg_bn]["bi"]
				var uleg_ti: int = bone_tracks[uleg_bn]["ti"]
				var q_ul_orig_g: Quaternion = orig_g.get(uleg_bn, skel.get_bone_global_rest(uleg_bi).basis.get_rotation_quaternion())
				var q_ul_local := (q_hips_new.inverse() * q_ul_orig_g).normalized()
				anim.rotation_track_insert_key(uleg_ti, t, q_ul_local)

		var cur_global_q: Quaternion = q_hips_new
		var new_g: Dictionary = {"mixamorig_Hips": cur_global_q}

		# 1. Dựng thẳng cột sống & đầu nhìn ngang thẳng về phía trước (+Z)
		for bn in spine_bones:
			if not bone_tracks.has(bn):
				continue
			var bi: int = bone_tracks[bn]["bi"]
			var ti: int = bone_tracks[bn]["ti"]
			var rest_g := skel.get_bone_global_rest(bi).basis.get_rotation_quaternion().normalized()
			var p_deg: float = float(spine_pitch_offsets_deg.get(bn, 0.0))
			if bn == "mixamorig_Spine2":
				p_deg += breath_deg
			elif bn == "mixamorig_Head":
				p_deg -= breath_deg * 0.4
			var target_g := (Quaternion(Vector3.RIGHT, deg_to_rad(p_deg)) * rest_g).normalized()
			var local_q := (cur_global_q.inverse() * target_g).normalized()
			anim.rotation_track_insert_key(ti, t, local_q)
			cur_global_q = target_g
			new_g[bn] = target_g

		# 2. Bù trừ vai & hạ nhẹ cánh tay xuống để 2 bàn tay đặt êm ngay trên 2 đầu gối!
		var q_sp2_new: Quaternion = new_g.get("mixamorig_Spine2", orig_g.get("mixamorig_Spine2", Quaternion.IDENTITY))
		var q_sp2_orig: Quaternion = orig_g.get("mixamorig_Spine2", Quaternion.IDENTITY)
		for side: String in ["Left", "Right"]:
			var sh_bn: String = "mixamorig_" + side + "Shoulder"
			var arm_bn: String = "mixamorig_" + side + "Arm"
			if bone_tracks.has(sh_bn):
				var sh_bi: int = bone_tracks[sh_bn]["bi"]
				var sh_ti: int = bone_tracks[sh_bn]["ti"]
				var q_sh_orig_g: Quaternion = orig_g.get(sh_bn, skel.get_bone_global_rest(sh_bi).basis.get_rotation_quaternion())
				# Giữ nguyên hướng vai toàn cục như dáng ngồi gốc -> cánh tay không bị hất lên trời!
				var q_sh_local := (q_sp2_new.inverse() * q_sh_orig_g).normalized()
				anim.rotation_track_insert_key(sh_ti, t, q_sh_local)
				new_g[sh_bn] = q_sh_orig_g
			if bone_tracks.has(arm_bn):
				var arm_bi: int = bone_tracks[arm_bn]["bi"]
				var arm_ti: int = bone_tracks[arm_bn]["ti"]
				var q_arm_orig_g: Quaternion = orig_g.get(arm_bn, skel.get_bone_global_rest(arm_bi).basis.get_rotation_quaternion())
				var q_sh_cur_g: Quaternion = new_g.get(sh_bn, q_sp2_orig)
				var roll_sign: float = 1.0 if side == "Left" else -1.0
				var q_arm_delta := (Quaternion(Vector3.RIGHT, deg_to_rad(arm_pitch_deg)) * Quaternion(Vector3.BACK, deg_to_rad(arm_out_deg * roll_sign))).normalized()
				var q_arm_target_g := (q_arm_delta * q_arm_orig_g).normalized()
				var q_arm_local := (q_sh_cur_g.inverse() * q_arm_target_g).normalized()
				anim.rotation_track_insert_key(arm_ti, t, q_arm_local)

	return anim

static func _model_euler_to_quat(deg: Vector3) -> Quaternion:
	# Thứ tự Y -> X -> Z trong không gian Mô Hình (+X Trái, +Y Lên, +Z Trước)
	var qy := Quaternion(Vector3.UP, deg_to_rad(deg.y))
	var qx := Quaternion(Vector3.RIGHT, deg_to_rad(deg.x))
	var qz := Quaternion(Vector3.BACK, deg_to_rad(deg.z))
	return (qy * qx * qz).normalized()

static func _build_anim(skel_path: String, base_rots: Dictionary, parent_rest_q: Dictionary, length: float, loop_mode: Animation.LoopMode, keyframes: Array, base_hips_pos: Vector3 = Vector3.ZERO) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = loop_mode
	var is_loop := (loop_mode != Animation.LOOP_NONE)

	for bname in base_rots.keys():
		var track_idx := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(track_idx, NodePath(skel_path + ":" + bname))
		anim.track_set_interpolation_type(track_idx, Animation.INTERPOLATION_CUBIC)
		anim.track_set_interpolation_loop_wrap(track_idx, is_loop)
		var q_base: Quaternion = base_rots[bname]
		var r_par: Quaternion = parent_rest_q.get(bname, Quaternion.IDENTITY)
		var r_par_inv: Quaternion = r_par.inverse()

		for kf in keyframes:
			var t: float = float(kf[0])
			var pose_dict: Dictionary = kf[1]
			var q_local: Quaternion = q_base
			if pose_dict.has(bname):
				var dq_model := _model_euler_to_quat(pose_dict[bname] as Vector3)
				var dq_local := (r_par_inv * dq_model * r_par).normalized()
				q_local = (dq_local * q_base).normalized()
			anim.rotation_track_insert_key(track_idx, t, q_local)

	# Nếu có nhịp chùng tấn hạ trọng tâm (_hips_pos) -> thêm track vị trí mượt cho mixamorig_Hips!
	var has_hips_pos := false
	for kf in keyframes:
		if (kf[1] as Dictionary).has("_hips_pos"):
			has_hips_pos = true
			break
	if has_hips_pos and base_hips_pos != Vector3.ZERO:
		var hp_ti := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(hp_ti, NodePath(skel_path + ":mixamorig_Hips"))
		anim.track_set_interpolation_type(hp_ti, Animation.INTERPOLATION_CUBIC)
		anim.track_set_interpolation_loop_wrap(hp_ti, is_loop)
		for kf in keyframes:
			var t_hp: float = float(kf[0])
			var pd: Dictionary = kf[1]
			var dp: Vector3 = pd.get("_hips_pos", Vector3.ZERO)
			anim.position_track_insert_key(hp_ti, t_hp, base_hips_pos + dp)

	return anim

# ==============================================================================
# RETARGET HOẠT ẢNH NHẢY TỪ res://assets_3d/Jumping.fbx (Mixamo T-Pose -> SmartRig A-Pose)
# - Đọc dữ liệu Jumping.fbx 1 lần duy nhất vào bộ nhớ đệm (không rò rỉ Node).
# - Khử dịch chuyển ngang X/Z (in-place) để không bị lệch Capsule va chạm.
# - Áp dụng biến đổi T-Pose Swing chuẩn xác cho cả 8 mô hình Nam/Nữ.
# ==============================================================================
static func _ensure_jump_fbx_cache() -> bool:
	if not _jump_fbx_cache.is_empty():
		return bool(_jump_fbx_cache.get("ok", false))
	_jump_fbx_cache["ok"] = false
	if not ResourceLoader.exists(JUMP_FBX_PATH):
		return false
	var fbx_ps := load(JUMP_FBX_PATH) as PackedScene
	if not fbx_ps:
		return false
	var fbx_root := fbx_ps.instantiate()
	if not fbx_root:
		return false

	var src_skel: Skeleton3D = _find_node_by_type_skel(fbx_root)
	var src_ap: AnimationPlayer = _find_node_by_type_ap(fbx_root)
	if not src_skel or not src_ap:
		fbx_root.free()
		return false
	var anim_list := src_ap.get_animation_list()
	if anim_list.is_empty():
		fbx_root.free()
		return false
	var src_anim: Animation = src_ap.get_animation(anim_list[0])
	if not src_anim:
		fbx_root.free()
		return false

	var start_t: float = 0.24
	var end_t: float = minf(src_anim.length, 1.16)
	var dur: float = maxf(0.4, end_t - start_t)
	var steps: int = 28

	var tracked_bones: Array[String] = []
	var src_rest_g: Dictionary = {}
	var src_dirs: Dictionary = {}

	for ti in range(src_anim.get_track_count()):
		if src_anim.track_get_type(ti) != Animation.TYPE_ROTATION_3D:
			continue
		var tp := src_anim.track_get_path(ti)
		if tp.get_subname_count() == 0:
			continue
		var bn := String(tp.get_subname(0))
		if "HandIndex" in bn or "HandPinky" in bn or "HandThumb" in bn or "HandMiddle" in bn or "HandRing" in bn or "Toe" in bn:
			continue
		var si := src_skel.find_bone(bn)
		if si == -1:
			continue
		tracked_bones.append(bn)
		src_rest_g[bn] = src_skel.get_bone_global_rest(si).basis.orthonormalized().get_rotation_quaternion().normalized()
		src_dirs[bn] = _get_bone_dir(src_skel, si)

	# Đảm bảo luôn lưu hướng cẳng tay nguồn cho việc căn bàn tay
	for fa_bn in ["mixamorig_LeftForeArm", "mixamorig_RightForeArm"]:
		if not src_dirs.has(fa_bn):
			var fai := src_skel.find_bone(fa_bn)
			if fai != -1:
				src_dirs[fa_bn] = _get_bone_dir(src_skel, fai)

	var samples: Array[Dictionary] = []
	for s in range(steps + 1):
		var t_src: float = start_t + (float(s) / float(steps)) * dur
		var g_rots := _eval_fbx_global_rots(src_skel, src_anim, t_src)
		var dq_map: Dictionary = {}
		for bn in tracked_bones:
			var q_src_g: Quaternion = g_rots.get(bn, src_rest_g[bn])
			dq_map[bn] = (q_src_g * (src_rest_g[bn] as Quaternion).inverse()).normalized()
		samples.append(dq_map)

	_jump_fbx_cache = {
		"ok": true,
		"dur": dur,
		"steps": steps,
		"bones": tracked_bones,
		"src_dirs": src_dirs,
		"samples": samples,
	}
	fbx_root.free()
	return true

static func _build_jump_from_fbx(dst_skel: Skeleton3D, dst_skel_path: String) -> Animation:
	if not _ensure_jump_fbx_cache():
		return null

	var hips_i := dst_skel.find_bone("mixamorig_Hips")
	var larm_i := dst_skel.find_bone("mixamorig_LeftArm")
	var hips_y: float = dst_skel.get_bone_rest(hips_i).origin.y if hips_i >= 0 else 0.95
	var larm_dir: Vector3 = _get_bone_dir(dst_skel, larm_i) if larm_i >= 0 else Vector3.RIGHT
	var cache_key := "%s|%d|%.4f|%.4f" % [dst_skel_path, dst_skel.get_bone_count(), hips_y, larm_dir.x]
	if _jump_anim_cache.has(cache_key):
		return (_jump_anim_cache[cache_key] as Animation).duplicate(true)

	var dur: float = float(_jump_fbx_cache["dur"])
	var steps: int = int(_jump_fbx_cache["steps"])
	var tracked_bones: Array = _jump_fbx_cache["bones"]
	var src_dirs: Dictionary = _jump_fbx_cache["src_dirs"]
	var samples: Array = _jump_fbx_cache["samples"]

	var swing_bones := {
		"mixamorig_LeftArm": true,
		"mixamorig_LeftForeArm": true,
		"mixamorig_RightArm": true,
		"mixamorig_RightForeArm": true,
		"mixamorig_LeftUpLeg": true,
		"mixamorig_LeftLeg": true,
		"mixamorig_RightUpLeg": true,
		"mixamorig_RightLeg": true,
	}

	var dst_rest_g: Dictionary = {}
	var align_q: Dictionary = {}
	var mapped_bones: Array[String] = []

	for bn_v in tracked_bones:
		var bn := String(bn_v)
		var di := dst_skel.find_bone(bn)
		if di == -1:
			continue
		mapped_bones.append(bn)
		dst_rest_g[bn] = dst_skel.get_bone_global_rest(di).basis.orthonormalized().get_rotation_quaternion().normalized()
		if swing_bones.has(bn):
			var d_dir := _get_bone_dir(dst_skel, di)
			var s_dir: Vector3 = src_dirs.get(bn, Vector3.ZERO)
			align_q[bn] = Quaternion(d_dir, s_dir).normalized() if (d_dir.length_squared() > 0.1 and s_dir.length_squared() > 0.1) else Quaternion.IDENTITY
		elif bn == "mixamorig_LeftHand":
			var d_fa := _get_bone_dir(dst_skel, dst_skel.find_bone("mixamorig_LeftForeArm"))
			var s_fa: Vector3 = src_dirs.get("mixamorig_LeftForeArm", Vector3.ZERO)
			align_q[bn] = Quaternion(d_fa, s_fa).normalized() if (d_fa.length_squared() > 0.1 and s_fa.length_squared() > 0.1) else Quaternion.IDENTITY
		elif bn == "mixamorig_RightHand":
			var d_fa := _get_bone_dir(dst_skel, dst_skel.find_bone("mixamorig_RightForeArm"))
			var s_fa: Vector3 = src_dirs.get("mixamorig_RightForeArm", Vector3.ZERO)
			align_q[bn] = Quaternion(d_fa, s_fa).normalized() if (d_fa.length_squared() > 0.1 and s_fa.length_squared() > 0.1) else Quaternion.IDENTITY
		else:
			align_q[bn] = Quaternion.IDENTITY

	mapped_bones.sort_custom(func(a: String, b: String) -> bool:
		return dst_skel.find_bone(a) < dst_skel.find_bone(b)
	)

	var anim := Animation.new()
	anim.length = dur
	anim.loop_mode = Animation.LOOP_NONE

	var rot_tracks: Dictionary = {}
	for bn in mapped_bones:
		var ti := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(ti, NodePath(dst_skel_path + ":" + bn))
		anim.track_set_interpolation_type(ti, Animation.INTERPOLATION_LINEAR)
		rot_tracks[bn] = ti

	var hips_pos_ti := -1
	var dst_hips_rest_pos := Vector3.ZERO
	if hips_i >= 0:
		dst_hips_rest_pos = dst_skel.get_bone_rest(hips_i).origin
		hips_pos_ti = anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(hips_pos_ti, NodePath(dst_skel_path + ":mixamorig_Hips"))
		anim.track_set_interpolation_type(hips_pos_ti, Animation.INTERPOLATION_LINEAR)

	for s in range(steps + 1):
		var frac: float = float(s) / float(steps)
		var t_out: float = frac * dur
		var dq_map: Dictionary = samples[s]

		var dst_g_rot: Dictionary = {}
		for bi in range(dst_skel.get_bone_count()):
			var bn := dst_skel.get_bone_name(bi)
			if rot_tracks.has(bn):
				var dq_w: Quaternion = dq_map[bn]
				dst_g_rot[bn] = (dq_w * (align_q[bn] as Quaternion) * (dst_rest_g[bn] as Quaternion)).normalized()
			else:
				var par := dst_skel.get_bone_parent(bi)
				var loc_rest_q := dst_skel.get_bone_rest(bi).basis.orthonormalized().get_rotation_quaternion().normalized()
				if par >= 0:
					dst_g_rot[bn] = ((dst_g_rot[dst_skel.get_bone_name(par)] as Quaternion) * loc_rest_q).normalized()
				else:
					dst_g_rot[bn] = loc_rest_q

		for bn in mapped_bones:
			var bi := dst_skel.find_bone(bn)
			var par := dst_skel.get_bone_parent(bi)
			var q_loc: Quaternion
			if par >= 0:
				var p_q: Quaternion = dst_g_rot[dst_skel.get_bone_name(par)]
				q_loc = (p_q.inverse() * (dst_g_rot[bn] as Quaternion)).normalized()
			else:
				q_loc = (dst_g_rot[bn] as Quaternion).normalized()
			anim.rotation_track_insert_key(rot_tracks[bn], t_out, q_loc)

		if hips_pos_ti != -1:
			# Khử hoàn toàn dịch chuyển X/Z (in-place) và giữ đường cong Y tự nhiên theo pha bật nhảy / trên không / tiếp đất
			var dy: float = 0.0
			if frac < 0.14:
				dy = lerpf(-0.08, 0.0, frac / 0.14)
			elif frac < 0.82:
				dy = 0.04 * sin(PI * ((frac - 0.14) / 0.68))
			else:
				dy = -0.06 * sin(PI * ((frac - 0.82) / 0.18))
			anim.position_track_insert_key(hips_pos_ti, t_out, Vector3(dst_hips_rest_pos.x, dst_hips_rest_pos.y + dy, dst_hips_rest_pos.z))

	_jump_anim_cache[cache_key] = anim.duplicate(true)
	return anim

static func _get_bone_dir(sk: Skeleton3D, idx: int) -> Vector3:
	if idx < 0:
		return Vector3.ZERO
	var p0 := sk.get_bone_global_rest(idx).origin
	for c in range(sk.get_bone_count()):
		if sk.get_bone_parent(c) == idx:
			var p1 := sk.get_bone_global_rest(c).origin
			if p1.distance_to(p0) > 0.001:
				return (p1 - p0).normalized()
	return Vector3.ZERO

static func _eval_fbx_global_rots(sk: Skeleton3D, anim: Animation, t: float) -> Dictionary:
	var local_q: Dictionary = {}
	for i in range(sk.get_bone_count()):
		local_q[sk.get_bone_name(i)] = sk.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion().normalized()
	for ti in range(anim.get_track_count()):
		if anim.track_get_type(ti) != Animation.TYPE_ROTATION_3D:
			continue
		var tp := anim.track_get_path(ti)
		if tp.get_subname_count() == 0:
			continue
		var bn := String(tp.get_subname(0))
		if local_q.has(bn):
			local_q[bn] = anim.rotation_track_interpolate(ti, t).normalized()
	var g_rot: Dictionary = {}
	for i in range(sk.get_bone_count()):
		var bn := sk.get_bone_name(i)
		var par := sk.get_bone_parent(i)
		if par >= 0:
			g_rot[bn] = ((g_rot[sk.get_bone_name(par)] as Quaternion) * (local_q[bn] as Quaternion)).normalized()
		else:
			g_rot[bn] = local_q[bn]
	return g_rot

static func _normalize_mixamo_bone(bn: String) -> String:
	return bn.replace(":", "_")

static func _ensure_custom_glb_cache() -> bool:
	if not _custom_glb_cache.is_empty():
		return bool(_custom_glb_cache.get("ok", false))
	_custom_glb_cache["ok"] = false
	if not ResourceLoader.exists(CUSTOM_ANIMS_GLB_PATH):
		return false
	var ps := load(CUSTOM_ANIMS_GLB_PATH) as PackedScene
	if not ps:
		return false
	var root := ps.instantiate()
	if not root:
		return false

	var src_skel: Skeleton3D = _find_node_by_type_skel(root)
	var src_ap: AnimationPlayer = _find_node_by_type_ap(root)
	if not src_skel or not src_ap:
		root.free()
		return false

	var src_bone_lookup: Dictionary = {}
	for i in range(src_skel.get_bone_count()):
		var raw_bn := src_skel.get_bone_name(i)
		src_bone_lookup[_normalize_mixamo_bone(raw_bn)] = {"idx": i, "raw": raw_bn}

	var src_hips_idx: int = int((src_bone_lookup.get("mixamorig_Hips", {}) as Dictionary).get("idx", -1))
	var src_hips_rest_pos: Vector3 = src_skel.get_bone_rest(src_hips_idx).origin if src_hips_idx >= 0 else Vector3(0.0, 1.0, 0.0)
	var src_hips_y: float = maxf(0.2, absf(src_hips_rest_pos.y))

	var tracked_bones: Array[String] = []
	var src_rest_g: Dictionary = {}
	var src_dirs: Dictionary = {}
	for bn in TRACKED_BONES:
		if not src_bone_lookup.has(bn):
			continue
		var si: int = int(src_bone_lookup[bn]["idx"])
		tracked_bones.append(bn)
		src_rest_g[bn] = src_skel.get_bone_global_rest(si).basis.orthonormalized().get_rotation_quaternion().normalized()
		src_dirs[bn] = _get_bone_dir(src_skel, si)

	var anim_data_map: Dictionary = {}
	for anim_name in src_ap.get_animation_list():
		var src_anim: Animation = src_ap.get_animation(anim_name)
		if not src_anim or src_anim.length <= 0.02:
			continue
		var dur: float = src_anim.length
		var steps: int = clampi(int(round(dur * 30.0)), 14, 72)

		var hips_pos_ti := -1
		for ti in range(src_anim.get_track_count()):
			if src_anim.track_get_type(ti) != Animation.TYPE_POSITION_3D:
				continue
			var tp := src_anim.track_get_path(ti)
			if tp.get_subname_count() > 0 and _normalize_mixamo_bone(String(tp.get_subname(0))) == "mixamorig_Hips":
				hips_pos_ti = ti
				break

		var samples: Array[Dictionary] = []
		var hips_dps: Array[Vector3] = []
		for s in range(steps + 1):
			var t_src: float = (float(s) / float(steps)) * dur
			var g_rots := _eval_fbx_global_rots(src_skel, src_anim, t_src)
			var dq_map: Dictionary = {}
			for bn in tracked_bones:
				var raw_bn: String = String(src_bone_lookup[bn]["raw"])
				var q_src_g: Quaternion = g_rots.get(raw_bn, g_rots.get(bn, src_rest_g[bn]))
				dq_map[bn] = (q_src_g * (src_rest_g[bn] as Quaternion).inverse()).normalized()
			samples.append(dq_map)

			var dp := Vector3.ZERO
			if hips_pos_ti != -1 and src_anim.track_get_key_count(hips_pos_ti) > 0:
				dp = src_anim.position_track_interpolate(hips_pos_ti, t_src) - src_hips_rest_pos
			hips_dps.append(dp)

		anim_data_map[String(anim_name)] = {
			"dur": dur,
			"steps": steps,
			"samples": samples,
			"hips_dps": hips_dps,
			"is_loop": CUSTOM_GLB_LOOP_ANIMS.has(String(anim_name)),
		}

	_custom_glb_cache = {
		"ok": not anim_data_map.is_empty(),
		"src_hips_y": src_hips_y,
		"bones": tracked_bones,
		"src_dirs": src_dirs,
		"anims": anim_data_map,
	}
	root.free()
	return bool(_custom_glb_cache["ok"])

static func _build_anim_from_custom_glb(anim_name: String, dst_skel: Skeleton3D, dst_skel_path: String) -> Animation:
	if not _ensure_custom_glb_cache():
		return null
	var anims_map: Dictionary = _custom_glb_cache.get("anims", {})
	if not anims_map.has(anim_name):
		return null

	var hips_i := dst_skel.find_bone("mixamorig_Hips")
	var larm_i := dst_skel.find_bone("mixamorig_LeftArm")
	var hips_y: float = dst_skel.get_bone_rest(hips_i).origin.y if hips_i >= 0 else 0.95
	var larm_dir: Vector3 = _get_bone_dir(dst_skel, larm_i) if larm_i >= 0 else Vector3.RIGHT
	var cache_key := "%s|%s|%d|%.4f|%.4f" % [anim_name, dst_skel_path, dst_skel.get_bone_count(), hips_y, larm_dir.x]
	if _custom_retarget_cache.has(cache_key):
		return (_custom_retarget_cache[cache_key] as Animation).duplicate(true)

	var entry: Dictionary = anims_map[anim_name]
	var dur: float = float(entry["dur"])
	var steps: int = int(entry["steps"])
	var samples: Array = entry["samples"]
	var hips_dps: Array = entry["hips_dps"]
	var is_loop: bool = bool(entry["is_loop"])
	var src_hips_y: float = float(_custom_glb_cache["src_hips_y"])
	var y_scale: float = clampf(absf(hips_y) / maxf(0.2, src_hips_y), 0.65, 1.45)

	var tracked_bones: Array = _custom_glb_cache["bones"]
	var src_dirs: Dictionary = _custom_glb_cache["src_dirs"]

	var swing_bones := {
		"mixamorig_LeftArm": true,
		"mixamorig_LeftForeArm": true,
		"mixamorig_RightArm": true,
		"mixamorig_RightForeArm": true,
		"mixamorig_LeftUpLeg": true,
		"mixamorig_LeftLeg": true,
		"mixamorig_RightUpLeg": true,
		"mixamorig_RightLeg": true,
	}

	var dst_rest_g: Dictionary = {}
	var align_q: Dictionary = {}
	var mapped_bones: Array[String] = []
	for bn_v in tracked_bones:
		var bn := String(bn_v)
		var di := dst_skel.find_bone(bn)
		if di == -1:
			continue
		mapped_bones.append(bn)
		dst_rest_g[bn] = dst_skel.get_bone_global_rest(di).basis.orthonormalized().get_rotation_quaternion().normalized()
		if swing_bones.has(bn):
			var d_dir := _get_bone_dir(dst_skel, di)
			var s_dir: Vector3 = src_dirs.get(bn, Vector3.ZERO)
			align_q[bn] = Quaternion(d_dir, s_dir).normalized() if (d_dir.length_squared() > 0.1 and s_dir.length_squared() > 0.1) else Quaternion.IDENTITY
		elif bn == "mixamorig_LeftHand":
			var d_fa := _get_bone_dir(dst_skel, dst_skel.find_bone("mixamorig_LeftForeArm"))
			var s_fa: Vector3 = src_dirs.get("mixamorig_LeftForeArm", Vector3.ZERO)
			align_q[bn] = Quaternion(d_fa, s_fa).normalized() if (d_fa.length_squared() > 0.1 and s_fa.length_squared() > 0.1) else Quaternion.IDENTITY
		elif bn == "mixamorig_RightHand":
			var d_fa := _get_bone_dir(dst_skel, dst_skel.find_bone("mixamorig_RightForeArm"))
			var s_fa: Vector3 = src_dirs.get("mixamorig_RightForeArm", Vector3.ZERO)
			align_q[bn] = Quaternion(d_fa, s_fa).normalized() if (d_fa.length_squared() > 0.1 and s_fa.length_squared() > 0.1) else Quaternion.IDENTITY
		else:
			align_q[bn] = Quaternion.IDENTITY

	mapped_bones.sort_custom(func(a: String, b: String) -> bool:
		return dst_skel.find_bone(a) < dst_skel.find_bone(b)
	)

	var anim := Animation.new()
	anim.length = dur
	anim.loop_mode = Animation.LOOP_LINEAR if is_loop else Animation.LOOP_NONE

	var rot_tracks: Dictionary = {}
	for bn in mapped_bones:
		var ti := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(ti, NodePath(dst_skel_path + ":" + bn))
		anim.track_set_interpolation_type(ti, Animation.INTERPOLATION_LINEAR)
		anim.track_set_interpolation_loop_wrap(ti, is_loop)
		rot_tracks[bn] = ti

	var hips_pos_ti := -1
	var dst_hips_rest_pos := Vector3.ZERO
	if hips_i >= 0:
		dst_hips_rest_pos = dst_skel.get_bone_rest(hips_i).origin
		hips_pos_ti = anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(hips_pos_ti, NodePath(dst_skel_path + ":mixamorig_Hips"))
		anim.track_set_interpolation_type(hips_pos_ti, Animation.INTERPOLATION_LINEAR)
		anim.track_set_interpolation_loop_wrap(hips_pos_ti, is_loop)

	for s in range(steps + 1):
		var frac: float = float(s) / float(steps)
		var t_out: float = frac * dur
		var dq_map: Dictionary = samples[s]

		var dst_g_rot: Dictionary = {}
		for bi in range(dst_skel.get_bone_count()):
			var bn := dst_skel.get_bone_name(bi)
			if rot_tracks.has(bn):
				var dq_w: Quaternion = dq_map[bn]
				dst_g_rot[bn] = (dq_w * (align_q[bn] as Quaternion) * (dst_rest_g[bn] as Quaternion)).normalized()
			else:
				var par := dst_skel.get_bone_parent(bi)
				var loc_rest_q := dst_skel.get_bone_rest(bi).basis.orthonormalized().get_rotation_quaternion().normalized()
				if par >= 0:
					dst_g_rot[bn] = ((dst_g_rot[dst_skel.get_bone_name(par)] as Quaternion) * loc_rest_q).normalized()
				else:
					dst_g_rot[bn] = loc_rest_q

		for bn in mapped_bones:
			var bi := dst_skel.find_bone(bn)
			var par := dst_skel.get_bone_parent(bi)
			var q_loc: Quaternion
			if par >= 0:
				var p_q: Quaternion = dst_g_rot[dst_skel.get_bone_name(par)]
				q_loc = (p_q.inverse() * (dst_g_rot[bn] as Quaternion)).normalized()
			else:
				q_loc = (dst_g_rot[bn] as Quaternion).normalized()
			anim.rotation_track_insert_key(rot_tracks[bn], t_out, q_loc)

		if hips_pos_ti != -1:
			var dp: Vector3 = (hips_dps[s] as Vector3) * y_scale
			# Giữ nhân vật xoay tại chỗ (khử trôi X quá đà nhưng giữ nhịp nhún Y & lao chồm Z vừa phải)
			anim.position_track_insert_key(hips_pos_ti, t_out, dst_hips_rest_pos + dp)

	_custom_retarget_cache[cache_key] = anim.duplicate(true)
	return anim

static func _find_node_by_type_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var f := _find_node_by_type_skel(c)
		if f:
			return f
	return null

static func _find_node_by_type_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var f := _find_node_by_type_ap(c)
		if f:
			return f
	return null
