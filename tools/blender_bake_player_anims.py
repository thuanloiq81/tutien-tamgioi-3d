import os
import math
import zlib
import struct
import bpy
import numpy as np
from mathutils import Vector, Matrix, Euler, Quaternion

GLB_SRC = r"d:\Games\game-2d\assets_3d\kiem_tu_nam.glb"
GLB_OUT = r"d:\Games\game-2d\assets_3d\player_custom_anims.glb"
SCRATCH_DIR = r"C:\Users\PC\.gemini\antigravity\brain\baf6c9a4-8e84-43e8-862c-959ea61fbc5a\scratch"

FPS = 30.0


def write_png_rgba(filepath: str, rgba_u8: np.ndarray) -> None:
    """Write an (H, W, 4) uint8 RGBA image cleanly using stdlib zlib + struct."""
    h, w, _ = rgba_u8.shape
    raw_rows = b"".join(b"\x00" + rgba_u8[y].tobytes() for y in range(h))
    compressed = zlib.compress(raw_rows, level=6)

    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png_bytes = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", compressed)
        + chunk(b"IEND", b"")
    )
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    with open(filepath, "wb") as f:
        f.write(png_bytes)


def make_basis_from_dir(forward_u: Vector, up_hint_u: Vector) -> Matrix:
    """Orthonormal 3x3 basis with col0=right, col1=forward_u, col2=up."""
    y_ax = forward_u.normalized()
    x_ax = y_ax.cross(up_hint_u)
    if x_ax.length_squared < 1e-6:
        x_ax = y_ax.cross(Vector((0.0, 0.0, 1.0)))
    x_ax.normalize()
    z_ax = x_ax.cross(y_ax).normalized()
    return Matrix((x_ax, y_ax, z_ax)).transposed()


def compute_hand_rest_basis(arm, side: str) -> Matrix:
    """Exact orthonormal basis (col0=thumb_to_pinky, col1=fingers, col2=palm_out) in world rest pose."""
    h = arm.data.bones[f"mixamorig:{side}Hand"].head_local
    m_b = arm.data.bones.get(f"mixamorig:{side}HandMiddle1")
    m = m_b.head_local if m_b else arm.data.bones[f"mixamorig:{side}Hand"].tail_local
    idx_b = arm.data.bones.get(f"mixamorig:{side}HandThumb1")
    pnk_b = arm.data.bones.get(f"mixamorig:{side}HandPinky1")
    fingers = (m - h).normalized()
    if idx_b and pnk_b:
        across = (pnk_b.head_local - idx_b.head_local).normalized()
        palm = fingers.cross(across).normalized()
    else:
        palm = Vector((-1.0, 0.0, 0.0)) if side == "Left" else Vector((1.0, 0.0, 0.0))
    expected_inward = Vector((-1.0, 0.0, 0.0)) if side == "Left" else Vector((1.0, 0.0, 0.0))
    if palm.dot(expected_inward) < 0.0:
        palm = -palm
    return make_basis_from_dir(fingers, palm)


def get_rest_world_pos(arm, bone_name: str) -> Vector:
    return (arm.matrix_world @ arm.data.bones[bone_name].head_local).copy()


def get_rest_world_mat3(arm, bone_name: str) -> Matrix:
    return (arm.matrix_world.to_3x3() @ arm.data.bones[bone_name].matrix_local.to_3x3()).normalized()


def set_bone_world_euler(arm, pb_name: str, rx_deg: float, ry_deg: float, rz_deg: float, order: str = "ZYX") -> None:
    """Apply world-space delta rotation cleanly in bone's rest frame (Blender: +X=Left, -Y=Front, +Z=Up)."""
    pb = arm.pose.bones[pb_name]
    r_bone = get_rest_world_mat3(arm, pb_name)
    d_w = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), order).to_matrix()
    q_loc = (r_bone.transposed() @ d_w @ r_bone).to_quaternion()
    pb.rotation_quaternion = q_loc


def set_hips_world_delta(arm, d_xyz: Vector, rx_deg: float, ry_deg: float, rz_deg: float) -> None:
    pb = arm.pose.bones["mixamorig:Hips"]
    r_hips = get_rest_world_mat3(arm, "mixamorig:Hips")
    pb.location = r_hips.transposed() @ d_xyz
    set_bone_world_euler(arm, "mixamorig:Hips", rx_deg, ry_deg, rz_deg, order="ZXY")


def auto_calibrate_pole_angle(arm, ik_pb_name: str, ik_con, mid_rest_pos: Vector) -> float:
    """Test -180..180 deg to find the exact pole angle preserving the rest mid-joint without twist."""
    deps = bpy.context.evaluated_depsgraph_get()
    best_deg = 0.0
    best_err = 1e9
    for deg in range(-180, 180, 2):
        ik_con.pole_angle = math.radians(float(deg))
        deps.update()
        eval_arm = arm.evaluated_get(deps)
        mid_now = (eval_arm.matrix_world @ eval_arm.pose.bones[ik_pb_name].head)
        err = (mid_now - mid_rest_pos).length
        if err < best_err:
            best_err = err
            best_deg = float(deg)
    # Fine refinement +/-2 deg at 0.25 step
    for step in range(-8, 9):
        deg = best_deg + step * 0.25
        ik_con.pole_angle = math.radians(deg)
        deps.update()
        eval_arm = arm.evaluated_get(deps)
        mid_now = (eval_arm.matrix_world @ eval_arm.pose.bones[ik_pb_name].head)
        err = (mid_now - mid_rest_pos).length
        if err < best_err:
            best_err = err
            best_deg = deg
    ik_con.pole_angle = math.radians(best_deg)
    deps.update()
    print(f"Calibrated {ik_pb_name} pole_angle = {best_deg:.2f} deg (err={best_err:.4f}m)")
    return best_deg


def clear_all_pose(arm, rig_objs: dict, rest_info: dict) -> None:
    for pb in arm.pose.bones:
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))
    for k, obj in rig_objs.items():
        obj.location = rest_info[k]["pos"].copy()
        obj.rotation_quaternion = rest_info[k]["rot"].copy()


def set_foot_target(obj, base_pos: Vector, base_rot: Quaternion, offset: Vector, rx_deg: float = 0.0, ry_deg: float = 0.0, rz_deg: float = 0.0) -> None:
    obj.location = base_pos + offset
    dq = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), "ZXY").to_quaternion()
    obj.rotation_quaternion = dq @ base_rot


def set_hand_target(obj, pos: Vector, rest_basis: Matrix, rest_rot: Quaternion, fingers_dir: Vector, palm_dir: Vector) -> None:
    obj.location = pos
    target_b = make_basis_from_dir(fingers_dir, palm_dir)
    dR = target_b @ rest_basis.transposed()
    obj.rotation_quaternion = dR.to_quaternion() @ rest_rot


def set_spine_and_head(arm, sp_pitch: float, sp_yaw: float, sp_roll: float, head_pitch_bias: float = 0.0, head_yaw_counter: float = 1.0, sh_l=(0.0, 0.0, 0.0), sh_r=(0.0, 0.0, 0.0)) -> None:
    """Distribute torso pitch/yaw/roll cleanly across Spine/Spine1/Spine2 and stabilize head gaze."""
    w = (0.30, 0.35, 0.35)
    for bn, frac in zip(("mixamorig:Spine", "mixamorig:Spine1", "mixamorig:Spine2"), w):
        set_bone_world_euler(arm, bn, sp_pitch * frac, sp_roll * frac, sp_yaw * frac, order="ZYX")
    hips_yaw = 0.0
    # Counter-rotate neck + head toward target (-Y)
    nk_yaw = -sp_yaw * head_yaw_counter * 0.45
    hd_yaw = -sp_yaw * head_yaw_counter * 0.55
    nk_pitch = -sp_pitch * 0.40 + head_pitch_bias * 0.40
    hd_pitch = -sp_pitch * 0.45 + head_pitch_bias * 0.60
    set_bone_world_euler(arm, "mixamorig:Neck", nk_pitch, -sp_roll * 0.35, nk_yaw, order="ZYX")
    set_bone_world_euler(arm, "mixamorig:Head", hd_pitch, -sp_roll * 0.45, hd_yaw, order="ZYX")
    set_bone_world_euler(arm, "mixamorig:LeftShoulder", sh_l[0], sh_l[1], sh_l[2], order="ZYX")
    set_bone_world_euler(arm, "mixamorig:RightShoulder", sh_r[0], sh_r[1], sh_r[2], order="ZYX")


def keyframe_rig_objects(rig_objs: dict, frame: int) -> None:
    for obj in rig_objs.values():
        obj.keyframe_insert(data_path="location", frame=frame)
        obj.keyframe_insert(data_path="rotation_quaternion", frame=frame)


def keyframe_spine_and_hips(arm, frame: int) -> None:
    bones = [
        "mixamorig:Hips",
        "mixamorig:Spine",
        "mixamorig:Spine1",
        "mixamorig:Spine2",
        "mixamorig:Neck",
        "mixamorig:Head",
        "mixamorig:LeftShoulder",
        "mixamorig:RightShoulder",
    ]
    for bn in bones:
        pb = arm.pose.bones[bn]
        if bn == "mixamorig:Hips":
            pb.keyframe_insert(data_path="location", frame=frame)
        pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)


def make_smooth_bezier(obj_or_arm) -> None:
    ad = obj_or_arm.animation_data
    if not ad or not ad.action:
        return
    act = ad.action
    # Handle Blender 5.2 layered/slotted actions and legacy fcurves cleanly
    fcurves = []
    if hasattr(act, "layers") and len(act.layers) > 0:
        for layer in act.layers:
            for strip in layer.strips:
                for cb in getattr(strip, "channelbags", []):
                    fcurves.extend(cb.fcurves)
    elif hasattr(act, "fcurves"):
        fcurves.extend(act.fcurves)
    for fc in fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.handle_left_type = "AUTO_CLAMPED"
            kp.handle_right_type = "AUTO_CLAMPED"


def assign_new_action(obj, name: str):
    if obj.animation_data is None:
        obj.animation_data_create()
    act = bpy.data.actions.new(name=name)
    obj.animation_data.action = act
    if hasattr(act, "slots") and len(act.slots) == 0:
        slot = act.slots.new(id_type="OBJECT", name=obj.name)
        obj.animation_data.action_slot = slot
    elif hasattr(act, "slots") and len(act.slots) > 0:
        obj.animation_data.action_slot = act.slots[0]
    return act


def apply_pose_from_spec(arm, rig_objs: dict, rest_info: dict, spec: dict) -> None:
    """Apply a biomechanical keyframe spec dict cleanly onto Hips, Spine/Head, and all 4 IK/Pole targets."""
    clear_all_pose(arm, rig_objs, rest_info)

    hips_d = Vector(spec.get("hips_d", (0.0, 0.0, 0.0)))
    hips_r = spec.get("hips_r", (0.0, 0.0, 0.0))  # (pitch_x, roll_y, yaw_z)
    set_hips_world_delta(arm, hips_d, hips_r[0], hips_r[1], hips_r[2])

    sp = spec.get("spine_r", (0.0, 0.0, 0.0))  # (pitch, yaw, roll)
    hd_pitch = spec.get("head_pitch", 0.0)
    # Head counters BOTH hips yaw and spine yaw so eyes track target at -Y!
    total_yaw_to_counter = sp[1] + hips_r[2] * 0.75
    set_spine_and_head(
        arm,
        sp_pitch=sp[0],
        sp_yaw=sp[1],
        sp_roll=sp[2],
        head_pitch_bias=hd_pitch - hips_r[0] * 0.5,
        head_yaw_counter=(total_yaw_to_counter / sp[1]) if abs(sp[1]) > 0.5 else 0.0,
        sh_l=spec.get("sh_l", (0.0, 0.0, 0.0)),
        sh_r=spec.get("sh_r", (0.0, 0.0, 0.0)),
    )
    if abs(sp[1]) <= 0.5 and abs(hips_r[2]) > 0.5:
        set_bone_world_euler(arm, "mixamorig:Neck", -sp[0] * 0.4 + hd_pitch * 0.4, 0.0, -hips_r[2] * 0.40)
        set_bone_world_euler(arm, "mixamorig:Head", -sp[0] * 0.45 + hd_pitch * 0.6, 0.0, -hips_r[2] * 0.50)

    # Feet IK (keep ankle rest X/Y/Z as baseline, default planted on Z=0 plane!)
    fl_off = Vector(spec.get("fl_off", (0.0, 0.0, 0.0)))
    fr_off = Vector(spec.get("fr_off", (0.0, 0.0, 0.0)))
    fl_rot = spec.get("fl_rot", (0.0, 0.0, 0.0))
    fr_rot = spec.get("fr_rot", (0.0, 0.0, 0.0))
    set_foot_target(rig_objs["IK_Foot_L"], rest_info["IK_Foot_L"]["pos"], rest_info["IK_Foot_L"]["rot"], fl_off, *fl_rot)
    set_foot_target(rig_objs["IK_Foot_R"], rest_info["IK_Foot_R"]["pos"], rest_info["IK_Foot_R"]["rot"], fr_off, *fr_rot)

    rig_objs["Pole_Knee_L"].location = Vector(spec.get("pole_kl", rest_info["Pole_Knee_L"]["pos"]))
    rig_objs["Pole_Knee_R"].location = Vector(spec.get("pole_kr", rest_info["Pole_Knee_R"]["pos"]))

    # Hands IK (optional: if not specified, natural combat idle guard)
    hl_pos = Vector(spec.get("hl_pos", (0.24, -0.18, 1.02)))
    hr_pos = Vector(spec.get("hr_pos", (-0.24, -0.16, 1.02)))
    hl_f = Vector(spec.get("hl_f", (0.0, -0.7, -0.7)))
    hl_p = Vector(spec.get("hl_p", (-1.0, 0.0, 0.0)))
    hr_f = Vector(spec.get("hr_f", (0.0, -0.7, -0.7)))
    hr_p = Vector(spec.get("hr_p", (1.0, 0.0, 0.0)))

    set_hand_target(rig_objs["IK_Hand_L"], hl_pos, rest_info["hand_basis_L"], rest_info["IK_Hand_L"]["rot"], hl_f, hl_p)
    set_hand_target(rig_objs["IK_Hand_R"], hr_pos, rest_info["hand_basis_R"], rest_info["IK_Hand_R"]["rot"], hr_f, hr_p)
    rig_objs["Pole_Elbow_L"].location = Vector(spec.get("pole_el", (0.62, 0.35, 1.12)))
    rig_objs["Pole_Elbow_R"].location = Vector(spec.get("pole_er", (-0.62, 0.35, 1.12)))


def define_all_animations():
    """Return {anim_name: (n_frames, is_loop, [(frame, spec_dict), ...])}."""
    # Neutral ready martial-arts stance (feet planted shoulder-width, knees soft, guard poised)
    READY = {
        "hips_d": (0.0, 0.0, -0.025),
        "hips_r": (2.0, 0.0, 4.0),
        "spine_r": (3.0, -4.0, 0.0),
        "head_pitch": -2.0,
        "fl_off": (0.02, -0.05, 0.0),
        "fr_off": (-0.02, 0.05, 0.0),
        "fl_rot": (0.0, 0.0, 6.0),
        "fr_rot": (0.0, 0.0, -8.0),
        "pole_kl": (0.20, -0.78, 0.46),
        "pole_kr": (-0.20, -0.72, 0.46),
        "hl_pos": (0.22, -0.24, 1.06),
        "hl_f": (-0.1, -0.8, 0.5),
        "hl_p": (-0.9, -0.3, 0.0),
        "hr_pos": (-0.24, -0.18, 1.02),
        "hr_f": (0.1, -0.8, 0.4),
        "hr_p": (0.9, -0.3, 0.0),
        "pole_el": (0.58, 0.36, 1.04),
        "pole_er": (-0.58, 0.36, 1.04),
    }

    HORSE_WIDE_LEGS = {
        "fl_off": (0.12, -0.06, 0.0),
        "fr_off": (-0.12, 0.02, 0.0),
        "fl_rot": (0.0, 0.0, 14.0),
        "fr_rot": (0.0, 0.0, -14.0),
        "pole_kl": (0.42, -0.72, 0.44),
        "pole_kr": (-0.42, -0.72, 0.44),
    }

    # --- 1. PALM_PUSH (Thôi Chưởng Phát Kình: Hips lead -> Spine -> Shoulder -> Palm) ---
    palm_wind = {
        **READY,
        "hips_d": (0.0, 0.05, -0.075),
        "hips_r": (5.0, 0.0, -24.0),
        "spine_r": (5.0, -18.0, -2.0),
        "sh_r": (0.0, 0.0, -12.0),
        "sh_l": (0.0, 0.0, 10.0),
        "fl_off": (0.02, -0.14, 0.0),
        "fr_off": (-0.04, 0.16, 0.0),
        "pole_kl": (0.20, -0.85, 0.44),
        "pole_kr": (-0.22, -0.68, 0.44),
        "hr_pos": (-0.21, 0.02, 1.04),  # Chambered cleanly outside right hip
        "hr_f": (0.0, -0.95, 0.3),
        "hr_p": (0.0, 0.0, 1.0),
        "pole_er": (-0.52, 0.56, 1.08),
        "hl_pos": (0.16, -0.34, 1.18),  # Forward guard
        "hl_f": (-0.2, -0.8, 0.5),
        "hl_p": (-0.8, -0.5, 0.0),
        "pole_el": (0.50, 0.25, 1.06),
    }
    palm_strike = {
        **READY,
        "hips_d": (0.0, -0.09, -0.095),
        "hips_r": (7.0, 0.0, 26.0),
        "spine_r": (12.0, 20.0, 2.0),
        "head_pitch": -5.0,
        "sh_r": (0.0, 0.0, 20.0),
        "sh_l": (0.0, 0.0, -14.0),
        "fl_off": (0.02, -0.20, 0.0),
        "fr_off": (-0.04, 0.16, 0.042),
        "fr_rot": (-28.0, 0.0, -10.0),  # Rear heel lift push-off!
        "pole_kl": (0.20, -0.92, 0.44),
        "pole_kr": (-0.22, -0.65, 0.44),
        "hr_pos": (-0.04, -0.66, 1.24),  # Full kinetic extension palm strike
        "hr_f": (0.0, -0.15, 0.98),      # Fingers pointing up
        "hr_p": (0.0, -1.0, 0.0),        # Palm facing front (-Y)
        "pole_er": (-0.40, 0.08, 1.06),
        "hl_pos": (0.25, 0.02, 1.05),    # Hikite counter-pull beside left ribs
        "hl_f": (0.0, -0.9, -0.3),
        "hl_p": (0.0, 0.0, 1.0),
        "pole_el": (0.50, 0.56, 0.96),
    }
    palm_hold = {**palm_strike, "hips_d": (0.0, -0.08, -0.085), "hr_pos": (-0.05, -0.62, 1.23)}

    # --- 2. SWORD_POINT (Chỉ Kiếm Quyết: Noble side-angled stance, sword fingers straight at target) ---
    sp_wind = {
        **READY,
        "hips_d": (0.0, 0.03, -0.065),
        "hips_r": (3.0, 0.0, -28.0),
        "spine_r": (3.0, -16.0, -2.0),
        "fl_off": (0.02, -0.14, 0.0),
        "fr_off": (-0.04, 0.14, 0.0),
        "hr_pos": (-0.34, -0.10, 1.46),
        "hr_f": (0.2, -0.6, 0.75),
        "hr_p": (0.9, -0.2, -0.2),
        "pole_er": (-0.65, 0.35, 1.25),
        "hl_pos": (0.10, -0.26, 1.24),   # Mudra clearly in front of sternum
        "hl_f": (-0.4, -0.2, 0.9),
        "hl_p": (-0.9, -0.2, 0.0),
        "pole_el": (0.48, 0.25, 1.02),
    }
    sp_strike = {
        **READY,
        "hips_d": (0.0, -0.07, -0.085),
        "hips_r": (5.0, 0.0, 22.0),
        "spine_r": (8.0, 18.0, 0.0),
        "sh_r": (0.0, 0.0, 18.0),
        "fl_off": (0.02, -0.18, 0.0),
        "fr_off": (-0.04, 0.16, 0.035),
        "fr_rot": (-22.0, 0.0, -10.0),
        "pole_kl": (0.20, -0.88, 0.44),
        "hr_pos": (-0.04, -0.66, 1.29),  # Straight immortal sword point toward -Y
        "hr_f": (0.0, -1.0, 0.05),
        "hr_p": (1.0, 0.0, 0.0),
        "pole_er": (-0.42, 0.12, 1.08),
        "hl_pos": (0.30, 0.08, 1.05),    # Graceful relaxed sword-finger counter-arm
        "hl_f": (0.4, 0.3, -0.85),
        "hl_p": (-0.8, 0.3, -0.3),
        "pole_el": (0.52, 0.40, 1.04),
    }

    # --- 3. OVERHEAD_SLAM (Phách Sơn Côn / Bổ Hai Tay: Shared grip high overhead -> plunging downward slam) ---
    slam_wind = {
        **READY,
        "hips_d": (0.0, 0.04, -0.015),
        "hips_r": (-6.0, 0.0, 0.0),
        "spine_r": (-12.0, 0.0, 0.0),
        "head_pitch": 10.0,
        "sh_l": (-18.0, 0.0, 0.0),
        "sh_r": (-18.0, 0.0, 0.0),
        "fl_off": (0.03, -0.14, 0.0),
        "fr_off": (-0.03, 0.14, 0.0),
        "hr_pos": (-0.04, 0.02, 1.80),
        "hr_f": (0.2, 0.3, 0.95),
        "hr_p": (1.0, 0.0, 0.0),
        "hl_pos": (0.04, 0.04, 1.74),
        "hl_f": (-0.2, 0.3, 0.95),
        "hl_p": (-1.0, 0.0, 0.0),
        "pole_el": (0.42, -0.45, 1.56),
        "pole_er": (-0.42, -0.45, 1.56),
    }
    slam_hit = {
        **READY,
        "hips_d": (0.0, -0.08, -0.145),
        "hips_r": (16.0, 0.0, 8.0),
        "spine_r": (20.0, 6.0, 0.0),
        "head_pitch": -14.0,
        "sh_l": (12.0, 0.0, 0.0),
        "sh_r": (12.0, 0.0, 0.0),
        "fl_off": (0.03, -0.20, 0.0),
        "fr_off": (-0.03, 0.18, 0.03),
        "fr_rot": (-22.0, 0.0, -8.0),
        "pole_kl": (0.22, -0.94, 0.44),
        "pole_kr": (-0.22, -0.68, 0.44),
        "hr_pos": (-0.03, -0.50, 0.78),
        "hr_f": (0.0, -0.85, -0.5),
        "hr_p": (1.0, 0.0, 0.0),
        "hl_pos": (0.04, -0.46, 0.82),
        "hl_f": (0.0, -0.85, -0.5),
        "hl_p": (-1.0, 0.0, 0.0),
        "pole_el": (0.46, -0.10, 1.08),
        "pole_er": (-0.46, -0.10, 1.08),
    }

    # --- 4. SPIN_SWEEP (Hoành Tảo Thiên Quân: Wide horse stance, coiled right -> horizontal whip sweep left) ---
    sweep_wind = {
        **READY,
        **HORSE_WIDE_LEGS,
        "hips_d": (0.0, 0.04, -0.10),
        "hips_r": (6.0, 0.0, -40.0),
        "spine_r": (6.0, -28.0, 0.0),
        "sh_r": (0.0, 0.0, -16.0),
        "hr_pos": (-0.54, 0.22, 1.08),
        "hr_f": (-0.5, 0.6, -0.3),
        "hr_p": (0.2, -0.9, 0.3),
        "pole_er": (-0.48, 0.56, 1.10),
        "hl_pos": (0.18, -0.32, 1.16),
        "hl_f": (-0.4, -0.8, 0.3),
        "hl_p": (-0.8, -0.4, 0.0),
        "pole_el": (0.55, 0.15, 1.08),
    }
    sweep_mid = {
        **READY,
        **HORSE_WIDE_LEGS,
        "hips_d": (0.0, -0.05, -0.115),
        "hips_r": (9.0, 0.0, 14.0),
        "spine_r": (8.0, 14.0, 0.0),
        "hr_pos": (-0.02, -0.60, 1.08),
        "hr_f": (0.5, -0.85, 0.0),
        "hr_p": (0.0, -0.2, 0.98),
        "pole_er": (-0.44, 0.18, 1.08),
        "hl_pos": (0.34, 0.16, 1.10),
        "hl_f": (0.5, 0.7, -0.2),
        "hl_p": (-0.6, 0.4, 0.0),
        "pole_el": (0.58, 0.46, 1.10),
    }
    sweep_end = {
        **READY,
        **HORSE_WIDE_LEGS,
        "hips_d": (0.0, -0.04, -0.10),
        "hips_r": (7.0, 0.0, 42.0),
        "spine_r": (7.0, 26.0, 0.0),
        "sh_r": (0.0, 0.0, 18.0),
        "hr_pos": (0.42, -0.34, 1.14),
        "hr_f": (0.85, -0.45, 0.1),
        "hr_p": (-0.4, 0.6, 0.6),
        "pole_er": (0.05, -0.42, 1.06),
        "hl_pos": (0.38, 0.24, 1.06),
        "hl_f": (0.4, 0.85, -0.2),
        "hl_p": (-0.7, 0.3, 0.0),
        "pole_el": (0.56, 0.54, 1.10),
    }

    # --- 5. POWER_UP_BUFF (Trầm Đan Điền Khai Màn Bảo Hộ: Gather at Dantian -> Explosive chest-open expansion) ---
    buff_gather = {
        **READY,
        **HORSE_WIDE_LEGS,
        "hips_d": (0.0, 0.02, -0.125),
        "hips_r": (8.0, 0.0, 0.0),
        "spine_r": (10.0, 0.0, 0.0),
        "head_pitch": 10.0,
        "hl_pos": (0.11, -0.26, 0.96),
        "hl_f": (-0.85, -0.4, 0.2),
        "hl_p": (-0.3, 0.2, 0.9),
        "hr_pos": (-0.11, -0.26, 0.96),
        "hr_f": (0.85, -0.4, 0.2),
        "hr_p": (0.3, 0.2, 0.9),
        "pole_el": (0.48, 0.24, 0.98),
        "pole_er": (-0.48, 0.24, 0.98),
    }
    buff_burst = {
        **READY,
        **HORSE_WIDE_LEGS,
        "hips_d": (0.0, 0.0, -0.075),
        "hips_r": (-3.0, 0.0, 0.0),
        "spine_r": (-14.0, 0.0, 0.0),
        "head_pitch": -12.0,
        "sh_l": (-10.0, 0.0, -8.0),
        "sh_r": (-10.0, 0.0, 8.0),
        "hl_pos": (0.42, -0.26, 1.22),
        "hl_f": (0.55, -0.65, 0.50),
        "hl_p": (0.0, -0.95, 0.2),
        "hr_pos": (-0.42, -0.26, 1.22),
        "hr_f": (-0.55, -0.65, 0.50),
        "hr_p": (0.0, -0.95, 0.2),
        "pole_el": (0.58, 0.32, 1.04),
        "pole_er": (-0.58, 0.32, 1.04),
    }

    # --- 6. SAVAGE_CHARGE (Thiết Sơn Kháo: Explosive forward lunge shoulder ram) ---
    charge_coil = {
        **READY,
        "hips_d": (0.0, 0.06, -0.11),
        "hips_r": (14.0, 0.0, -12.0),
        "spine_r": (14.0, -10.0, 0.0),
        "fl_off": (0.02, -0.10, 0.0),
        "fr_off": (-0.02, 0.18, 0.02),
        "fr_rot": (-18.0, 0.0, -8.0),
        "hr_pos": (-0.24, -0.12, 0.98),
        "hl_pos": (0.24, -0.14, 1.00),
    }
    charge_ram = {
        **READY,
        "hips_d": (0.0, -0.10, -0.145),
        "hips_r": (16.0, 0.0, 22.0),
        "spine_r": (20.0, 18.0, -4.0),
        "head_pitch": -12.0,
        "sh_r": (6.0, 0.0, 18.0),
        "fl_off": (0.02, -0.26, 0.0),
        "fr_off": (-0.03, 0.28, 0.055),
        "fr_rot": (-36.0, 0.0, -10.0),
        "pole_kl": (0.22, -0.96, 0.42),
        "pole_kr": (-0.22, -0.52, 0.42),
        "hr_pos": (-0.06, -0.34, 1.12),   # Forearm braced across chest for shoulder ram
        "hr_f": (0.85, -0.35, 0.25),
        "hr_p": (0.0, 1.0, 0.0),
        "pole_er": (-0.58, 0.14, 1.04),
        "hl_pos": (0.38, 0.26, 1.04),    # Trailing drive arm
        "hl_f": (0.3, 0.9, -0.3),
        "hl_p": (-0.9, 0.2, 0.0),
        "pole_el": (0.52, 0.56, 1.14),
    }

    # --- 7. SKY_SUMMON_ULT (Dẫn Cửu Tiêu Đại Pháp: Gather -> Arms raised to sky -> Decree strike) ---
    ult_gather = {
        **READY,
        "hips_d": (0.0, 0.02, -0.105),
        "hips_r": (8.0, 0.0, 0.0),
        "spine_r": (10.0, 0.0, 0.0),
        "hl_pos": (0.10, -0.26, 0.94),
        "hr_pos": (-0.10, -0.26, 0.94),
    }
    ult_sky = {
        **READY,
        "hips_d": (0.0, 0.0, 0.015),
        "hips_r": (-4.0, 0.0, 0.0),
        "spine_r": (-14.0, 0.0, 0.0),
        "head_pitch": -16.0,
        "sh_l": (-20.0, 0.0, 0.0),
        "sh_r": (-20.0, 0.0, 0.0),
        "hl_pos": (0.32, -0.16, 1.76),
        "hl_f": (-0.25, -0.1, 0.96),
        "hl_p": (-0.9, -0.3, 0.1),
        "hr_pos": (-0.32, -0.16, 1.76),
        "hr_f": (0.25, -0.1, 0.96),
        "hr_p": (0.9, -0.3, 0.1),
        "pole_el": (0.62, 0.22, 1.38),
        "pole_er": (-0.62, 0.22, 1.38),
    }
    ult_decree = {
        **READY,
        "hips_d": (0.0, -0.07, -0.095),
        "hips_r": (8.0, 0.0, 18.0),
        "spine_r": (10.0, 14.0, 0.0),
        "fl_off": (0.02, -0.18, 0.0),
        "fr_off": (-0.03, 0.16, 0.035),
        "fr_rot": (-22.0, 0.0, -8.0),
        "hr_pos": (-0.06, -0.58, 1.18),
        "hr_f": (0.0, -0.85, -0.5),
        "hr_p": (0.0, -0.3, -0.95),
        "pole_er": (-0.42, 0.12, 1.08),
        "hl_pos": (0.14, -0.26, 1.20),
        "hl_f": (-0.4, -0.2, 0.9),
        "hl_p": (-0.9, -0.2, 0.0),
        "pole_el": (0.50, 0.24, 1.04),
    }

    # --- 8. FLY_CLOUD (Ngự Vân Tiên Nhân: Standing grounded cleanly on cloud Z=0, hands clasped behind back clear of robe!) ---
    def make_fly_pose(phase: float):
        s = math.sin(phase)
        return {
            "hips_d": (0.0, 0.0, -0.032 + s * 0.018),
            "hips_r": (1.5, 0.0, -8.0),
            "spine_r": (-3.0 - s * 1.5, 6.0, 0.0),
            "head_pitch": -2.0 + s * 1.0,
            "sh_l": (4.0, 0.0, -10.0),
            "sh_r": (4.0, 0.0, 10.0),
            "fl_off": (-0.01, -0.10, 0.0),   # Soles flat at Z=0, crisp staggered stance
            "fr_off": (-0.01, 0.11, 0.0),
            "fl_rot": (0.0, 0.0, 6.0),
            "fr_rot": (0.0, 0.0, -14.0),
            "pole_kl": (0.18, -0.82, 0.46),
            "pole_kr": (-0.18, -0.68, 0.46),
            # Hands clasped cleanly behind lower back (Y = +0.24 -> completely clear of waist & robe!)
            "hr_pos": (-0.03, 0.24, 1.03 + s * 0.012),
            "hr_f": (0.95, 0.10, -0.25),
            "hr_p": (0.0, 1.0, 0.1),
            "hl_pos": (0.03, 0.25, 1.04 + s * 0.012),
            "hl_f": (-0.95, 0.10, -0.25),
            "hl_p": (0.0, 1.0, 0.1),
            "pole_el": (0.42, 0.24, 1.04),
            "pole_er": (-0.42, 0.24, 1.04),
        }

    # --- 9..14. RIDE_BEAST / RIDE_ATTACK / RIDE_CAST (Narrow & Wide mounts) ---
    def make_ride_base(is_wide: bool, bob_z: float = 0.0, sp_pitch: float = 8.0, sp_yaw: float = 0.0):
        # Straddle thigh width & ankle tuck for saddle stirrups
        x_foot = 0.34 if is_wide else 0.25
        x_knee = 0.44 if is_wide else 0.34
        return {
            "hips_d": (0.0, 0.0, bob_z),
            "hips_r": (8.0, 0.0, 0.0),
            "spine_r": (sp_pitch, sp_yaw, 0.0),
            "head_pitch": -7.0,
            "fl_off": (x_foot - 0.16, -0.13, 0.24),
            "fr_off": (-x_foot + 0.154, -0.13, 0.24),
            "fl_rot": (16.0, 0.0, 14.0),
            "fr_rot": (16.0, 0.0, -14.0),
            "pole_kl": (x_knee, -0.68, 0.58),
            "pole_kr": (-x_knee, -0.68, 0.58),
            "hl_pos": (0.12, -0.34, 1.10),   # Left hand holds reins forward
            "hl_f": (-0.2, -0.85, -0.3),
            "hl_p": (-0.7, -0.2, -0.6),
            "hr_pos": (-0.24, -0.18, 1.00),  # Right hand ready at side
            "hr_f": (0.1, -0.75, -0.55),
            "hr_p": (0.85, -0.2, -0.2),
            "pole_el": (0.48, 0.28, 1.04),
            "pole_er": (-0.52, 0.32, 1.04),
        }

    def make_ride_anims(is_wide: bool):
        sfx = "_wide" if is_wide else ""
        r0 = make_ride_base(is_wide, 0.0, 6.0, 0.0)
        r1 = make_ride_base(is_wide, 0.024, 9.0, 0.0)
        # ride_attack: windup high-right -> diagonal slash front-left
        ra_wind = {
            **make_ride_base(is_wide, 0.01, 2.0, -22.0),
            "hr_pos": (-0.42, 0.04, 1.54),
            "hr_f": (0.2, -0.5, 0.8),
            "hr_p": (0.9, -0.2, 0.0),
            "pole_er": (-0.64, 0.34, 1.24),
        }
        ra_slash = {
            **make_ride_base(is_wide, -0.015, 14.0, 22.0),
            "hr_pos": (0.14, -0.52, 0.98),
            "hr_f": (0.7, -0.6, -0.3),
            "hr_p": (0.0, -0.5, -0.8),
            "pole_er": (-0.36, -0.22, 1.06),
        }
        # ride_cast: gather chest mudra -> dual-palm spell push
        rc_gather = {
            **make_ride_base(is_wide, -0.01, 2.0, 0.0),
            "hl_pos": (0.11, -0.30, 1.20),
            "hl_f": (-0.3, -0.4, 0.85),
            "hl_p": (-0.95, 0.0, 0.0),
            "hr_pos": (-0.11, -0.30, 1.20),
            "hr_f": (0.3, -0.4, 0.85),
            "hr_p": (0.95, 0.0, 0.0),
        }
        rc_release = {
            **make_ride_base(is_wide, 0.01, 10.0, 0.0),
            "hl_pos": (0.15, -0.56, 1.22),
            "hl_f": (0.0, -0.2, 0.96),
            "hl_p": (0.0, -1.0, 0.0),
            "hr_pos": (-0.15, -0.56, 1.22),
            "hr_f": (0.0, -0.2, 0.96),
            "hr_p": (0.0, -1.0, 0.0),
            "pole_el": (0.44, 0.08, 1.08),
            "pole_er": (-0.44, 0.08, 1.08),
        }
        return {
            f"ride_beast{sfx}": (42, True, [(1, r0), (22, r1), (42, r0)]),
            f"ride_attack{sfx}": (16, False, [(1, r0), (4, ra_wind), (8, ra_slash), (11, ra_slash), (16, r0)]),
            f"ride_cast{sfx}": (18, False, [(1, r0), (5, rc_gather), (10, rc_release), (13, rc_release), (18, r0)]),
        }

    anims = {
        "palm_push": (18, False, [(1, READY), (5, palm_wind), (8, palm_strike), (11, palm_hold), (18, READY)]),
        "sword_point": (18, False, [(1, READY), (5, sp_wind), (9, sp_strike), (12, sp_strike), (18, READY)]),
        "overhead_slam": (23, False, [(1, READY), (6, slam_wind), (11, slam_hit), (14, slam_hit), (23, READY)]),
        "spin_sweep": (21, False, [(1, READY), (5, sweep_wind), (8, sweep_mid), (11, sweep_end), (13, sweep_end), (21, READY)]),
        "power_up_buff": (25, False, [(1, READY), (7, buff_gather), (13, buff_burst), (17, buff_burst), (25, READY)]),
        "savage_charge": (19, False, [(1, READY), (4, charge_coil), (8, charge_ram), (12, charge_ram), (19, READY)]),
        "sky_summon_ult": (29, False, [(1, READY), (6, ult_gather), (13, ult_sky), (20, ult_decree), (23, ult_decree), (29, READY)]),
        "fly_cloud": (
            72,
            True,
            [(1 + int(round(i * 71.0 / 8.0)), make_fly_pose(i * math.tau / 8.0)) for i in range(9)],
        ),
    }
    anims.update(make_ride_anims(False))
    anims.update(make_ride_anims(True))
    return anims


def setup_render_scene(scene):
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 320
    scene.render.resolution_y = 320
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    # Fast clean lighting + light ground plane at Z=0
    bpy.ops.mesh.primitive_plane_add(size=4.0, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.name = "VerifyFloor"
    mat_floor = bpy.data.materials.new("FloorMat")
    mat_floor.use_nodes = True
    bsdf = mat_floor.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.18, 0.20, 0.24, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.85
    floor.data.materials.append(mat_floor)

    # Strong rim/key sun lights for clear silhouette
    for name, rot_deg, energy in [
        ("KeyLight", (48, 0, 32), 3.0),
        ("FillLight", (65, 0, -135), 1.6),
    ]:
        ld = bpy.data.lights.new(name, type="SUN")
        ld.energy = energy
        lo = bpy.data.objects.new(name, ld)
        lo.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        scene.collection.objects.link(lo)

    cam_d = bpy.data.cameras.new("VerifyCam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = 2.25
    cam = bpy.data.objects.new("VerifyCam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam
    return floor, cam


def point_camera(cam, view_mode: str):
    if view_mode == "front":
        cam.location = (0.0, -3.5, 0.92)
        cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        cam.data.ortho_scale = 2.25
    elif view_mode == "side":
        cam.location = (-3.5, 0.0, 0.92)
        cam.rotation_euler = (math.radians(90.0), 0.0, math.radians(-90.0))
        cam.data.ortho_scale = 2.25
    elif view_mode == "top":
        cam.location = (0.0, 0.0, 3.8)
        cam.rotation_euler = (0.0, 0.0, 0.0)
        cam.data.ortho_scale = 2.10


def render_pose_strip(scene, cam, pose_list: list, out_png: str) -> None:
    """Render each (action_name, frame, title) across Front / Side / Top and stitch into a contact sheet."""
    tile_w, tile_h = 260, 260
    scene.render.resolution_x = tile_w
    scene.render.resolution_y = tile_h
    rows = len(pose_list)
    cols = 3
    sheet = np.zeros((rows * tile_h, cols * tile_w, 4), dtype=np.uint8)
    sheet[:, :, :3] = 28
    sheet[:, :, 3] = 255

    tmp_tile = os.path.join(SCRATCH_DIR, "_tmp_tile.png")
    arm = bpy.data.objects["SmartRigArmature"]

    for r_idx, (act_name, frame_no) in enumerate(pose_list):
        act = bpy.data.actions[act_name]
        arm.animation_data.action = act
        if hasattr(act, "slots") and len(act.slots) > 0:
            arm.animation_data.action_slot = act.slots[0]
        scene.frame_set(frame_no)
        bpy.context.evaluated_depsgraph_get().update()

        for c_idx, vmode in enumerate(("front", "side", "top")):
            point_camera(cam, vmode)
            scene.render.filepath = tmp_tile
            bpy.ops.render.render(write_still=True)
            img = bpy.data.images.load(tmp_tile, check_existing=False)
            px = np.array(img.pixels[:], dtype=np.float32).reshape((tile_h, tile_w, 4))
            px_u8 = np.clip(np.flipud(px) * 255.0, 0, 255).astype(np.uint8)
            bpy.data.images.remove(img)
            y0, y1 = r_idx * tile_h, (r_idx + 1) * tile_h
            x0, x1 = c_idx * tile_w, (c_idx + 1) * tile_w
            sheet[y0:y1, x0:x1] = px_u8

    # Thin white grid dividers
    for c in range(1, cols):
        sheet[:, c * tile_w - 1 : c * tile_w + 1, :3] = 95
    for r in range(1, rows):
        sheet[r * tile_h - 1 : r * tile_h + 1, :, :3] = 95

    write_png_rgba(out_png, sheet)
    if os.path.exists(tmp_tile):
        os.remove(tmp_tile)
    print(f"Saved 3-angle sheet: {out_png}")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=GLB_SRC)

    scene = bpy.context.scene
    scene.render.fps = int(FPS)
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    arm.name = "SmartRigArmature"

    # Clear imported animation data
    if arm.animation_data:
        arm.animation_data_clear()
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)

    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="POSE")
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"

    # Record rest positions & orientations before creating IK targets
    rest_info = {
        "hand_basis_L": compute_hand_rest_basis(arm, "Left"),
        "hand_basis_R": compute_hand_rest_basis(arm, "Right"),
    }

    empty_specs = {
        "IK_Foot_L": get_rest_world_pos(arm, "mixamorig:LeftFoot"),
        "IK_Foot_R": get_rest_world_pos(arm, "mixamorig:RightFoot"),
        "Pole_Knee_L": Vector((0.18, -0.75, 0.46)),
        "Pole_Knee_R": Vector((-0.18, -0.75, 0.46)),
        "IK_Hand_L": get_rest_world_pos(arm, "mixamorig:LeftHand"),
        "IK_Hand_R": get_rest_world_pos(arm, "mixamorig:RightHand"),
        "Pole_Elbow_L": Vector((0.62, 0.35, 1.12)),
        "Pole_Elbow_R": Vector((-0.62, 0.35, 1.12)),
    }
    rot_bones = {
        "IK_Foot_L": "mixamorig:LeftFoot",
        "IK_Foot_R": "mixamorig:RightFoot",
        "IK_Hand_L": "mixamorig:LeftHand",
        "IK_Hand_R": "mixamorig:RightHand",
    }

    rig_objs = {}
    for ename, pos in empty_specs.items():
        eo = bpy.data.objects.new(ename, None)
        eo.empty_display_type = "PLAIN_AXES"
        eo.empty_display_size = 0.08
        eo.location = pos.copy()
        eo.rotation_mode = "QUATERNION"
        if ename in rot_bones:
            rq = get_rest_world_mat3(arm, rot_bones[ename]).to_quaternion()
        else:
            rq = Quaternion((1.0, 0.0, 0.0, 0.0))
        eo.rotation_quaternion = rq.copy()
        scene.collection.objects.link(eo)
        rig_objs[ename] = eo
        rest_info[ename] = {"pos": pos.copy(), "rot": rq.copy()}

    # Add 2-bone IK + Pole Targets + Foot/Hand COPY_ROTATION constraints
    ik_defs = [
        ("mixamorig:LeftLeg", "IK_Foot_L", "Pole_Knee_L"),
        ("mixamorig:RightLeg", "IK_Foot_R", "Pole_Knee_R"),
        ("mixamorig:LeftForeArm", "IK_Hand_L", "Pole_Elbow_L"),
        ("mixamorig:RightForeArm", "IK_Hand_R", "Pole_Elbow_R"),
    ]
    for pb_name, tgt_name, pole_name in ik_defs:
        pb = arm.pose.bones[pb_name]
        con = pb.constraints.new("IK")
        con.name = "AutoIK"
        con.target = rig_objs[tgt_name]
        con.pole_target = rig_objs[pole_name]
        con.chain_count = 2
        con.use_stretch = False
        mid_rest = get_rest_world_pos(arm, pb_name)
        auto_calibrate_pole_angle(arm, pb_name, con, mid_rest)

    for tgt_name, pb_name in rot_bones.items():
        pb = arm.pose.bones[pb_name]
        con = pb.constraints.new("COPY_ROTATION")
        con.name = "CopyIKRot"
        con.target = rig_objs[tgt_name]
        con.target_space = "WORLD"
        con.owner_space = "WORLD"
        con.mix_mode = "REPLACE"

    # Author & bake each of the 14 actions cleanly
    anim_defs = define_all_animations()
    baked_actions = []

    bpy.ops.object.mode_set(mode="OBJECT")
    for anim_name, (n_frames, is_loop, kfs) in anim_defs.items():
        # Create driving actions for targets & armature
        drv_acts = [assign_new_action(rig_objs[k], f"_drv_{anim_name}_{k}") for k in rig_objs]
        arm_drv = assign_new_action(arm, f"_drv_{anim_name}_arm")

        for frame_no, spec in kfs:
            scene.frame_set(frame_no)
            apply_pose_from_spec(arm, rig_objs, rest_info, spec)
            keyframe_rig_objects(rig_objs, frame_no)
            keyframe_spine_and_hips(arm, frame_no)

        make_smooth_bezier(arm)
        for eo in rig_objs.values():
            make_smooth_bezier(eo)

        # Bake visual IK results onto pure FK pose bones
        bpy.ops.object.select_all(action="DESELECT")
        arm.select_set(True)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.mode_set(mode="POSE")
        bpy.ops.pose.select_all(action="SELECT")
        bpy.ops.nla.bake(
            frame_start=1,
            frame_end=n_frames,
            step=1,
            only_selected=False,
            visual_keying=True,
            clear_constraints=False,
            use_current_action=False,
            bake_types={"POSE"},
        )
        baked_act = arm.animation_data.action
        baked_act.name = anim_name
        baked_act.use_fake_user = True
        baked_actions.append((anim_name, baked_act, n_frames, is_loop))
        bpy.ops.object.mode_set(mode="OBJECT")

        # Clean driver temp actions
        for a in drv_acts + [arm_drv]:
            if a and a != baked_act:
                bpy.data.actions.remove(a)

    # Remove IK constraints & helper empties BEFORE rendering / exporting so we verify pure baked FK result!
    bpy.ops.object.mode_set(mode="POSE")
    for pb in arm.pose.bones:
        for con in list(pb.constraints):
            pb.constraints.remove(con)
    bpy.ops.object.mode_set(mode="OBJECT")
    for eo in rig_objs.values():
        bpy.data.objects.remove(eo, do_unlink=True)

    # Render 3-Angle Verification Contact Sheets on the actual baked FK animations
    floor, cam = setup_render_scene(scene)
    render_pose_strip(
        scene,
        cam,
        [
            ("palm_push", 8),
            ("sword_point", 9),
            ("overhead_slam", 6),
            ("overhead_slam", 11),
            ("spin_sweep", 8),
        ],
        os.path.join(SCRATCH_DIR, "player_anims_3view_a.png"),
    )
    render_pose_strip(
        scene,
        cam,
        [
            ("power_up_buff", 13),
            ("savage_charge", 8),
            ("sky_summon_ult", 13),
            ("fly_cloud", 18),
            ("ride_beast", 1),
            ("ride_attack", 8),
        ],
        os.path.join(SCRATCH_DIR, "player_anims_3view_b.png"),
    )

    # Clean verification scene objects & heavy mesh before GLB export (keep lightweight skinned proxy if needed, or clean arm + NLA)
    bpy.data.objects.remove(floor, do_unlink=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    for o in list(bpy.data.objects):
        if o != arm:
            bpy.data.objects.remove(o, do_unlink=True)

    # Push every baked action onto its own NLA track so glTF exporter reliably exports all 14 animations!
    arm.animation_data.action = None
    for anim_name, baked_act, n_frames, _ in baked_actions:
        trk = arm.animation_data.nla_tracks.new()
        trk.name = anim_name
        strip = trk.strips.new(anim_name, 1, baked_act)
        strip.action_frame_start = 1.0
        strip.action_frame_end = float(n_frames)
        trk.mute = False

    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm

    bpy.ops.export_scene.gltf(
        filepath=GLB_OUT,
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_bake_animation=True,
        export_optimize_animation_size=False,
        export_frame_step=1,
    )
    print(f"Exported {len(baked_actions)} baked animations to {GLB_OUT}")


if __name__ == "__main__":
    main()
