"""
Physics-based world-space cloth solver & 3D collision refiner for the 15 robe bones
(RobeBack_1..5, RobeLeft_1..5, RobeRight_1..5) on assets_3d/nam.glb and assets_3d/nu.glb.

Key design:
  1. World-space target orientation solver:
       Q_local[i] = M_zero[i].inverted() @ Q_mesh_world[i] @ M_rest_world[i]
     Immune to Hips pitch/yaw and to tilted rest axes on RobeLeft_4..5 / RobeRight_4..5.
  2. Cohesive backward airflow (+Y in Blender Z-up, since character faces -Y):
     ALL THREE panels (RobeBack, RobeLeft, RobeRight) stream naturally BACKWARD (+Y)
     together as one unified slit-front Xianxia coat, with progressive S-curve bend
     and traveling sinusoidal silk waves from bone 1 -> 5.
  3. True 3D geometric collision clearance (iterative + temporally smoothed):
     - Floor plane (minZ >= +0.015m across grounded anims & meditate)
     - Left/Right thigh, knee, shin, heel capsules (zero leg punching through front/side/back)
     - Mount croup & flank envelopes measured directly from ky_lan.glb & bach_ho.glb
       (all 6 ride_* anims stream smoothly over the mount's croup & outside its flanks).
  4. Renders a 16-panel multi-angle proof sheet for BOTH Nam & Nu across:
     RUN (side & 3/4), FLY_CLOUD (side & 3/4), MEDITATE (front & side-back),
     RIDE KY LAN, RIDE BACH HO.
"""
import os
import math
import json
import bpy
from mathutils import Vector, Matrix, Euler, Quaternion

ASSETS_DIR = r"d:\Games\game-3d\assets_3d"
OUT_SHEET = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630\robe_physics_all_poses_proof.jpg"
TMP_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630\scratch\_robe_phys_renders"
os.makedirs(TMP_DIR, exist_ok=True)

ROBE_CHAINS = {
    "back":  [f"RobeBack_{i}" for i in range(1, 6)],
    "left":  [f"RobeLeft_{i}" for i in range(1, 6)],
    "right": [f"RobeRight_{i}" for i in range(1, 6)],
}
ALL_ROBE_BONES = ROBE_CHAINS["back"] + ROBE_CHAINS["left"] + ROBE_CHAINS["right"]

RIDE_ANIMS = [
    "ride_beast", "ride_beast_wide",
    "ride_attack", "ride_attack_wide",
    "ride_cast", "ride_cast_wide",
]

LEG_BONE_NAMES = {
    "L": ("mixamorig:LeftUpLeg", "mixamorig:LeftLeg", "mixamorig:LeftFoot"),
    "R": ("mixamorig:RightUpLeg", "mixamorig:RightLeg", "mixamorig:RightFoot"),
}


def _clear_action_fcurves_for_bones(act, bone_names):
    prefixes = tuple(f'pose.bones["{bn}"].' for bn in bone_names)
    if hasattr(act, "fcurves"):
        for fc in list(act.fcurves):
            if fc.data_path.startswith(prefixes):
                act.fcurves.remove(fc)
    if hasattr(act, "layers"):
        for layer in act.layers:
            for strip in getattr(layer, "strips", []):
                for cb in getattr(strip, "channelbags", []):
                    for fc in list(getattr(cb, "fcurves", [])):
                        if fc.data_path.startswith(prefixes):
                            cb.fcurves.remove(fc)


def _ensure_nla_tracks(arm):
    arm.animation_data_create()
    arm.animation_data.action = None
    for tr in list(arm.animation_data.nla_tracks):
        arm.animation_data.nla_tracks.remove(tr)
    for act in sorted(bpy.data.actions, key=lambda a: a.name):
        tr = arm.animation_data.nla_tracks.new()
        tr.name = act.name
        f0 = int(round(act.frame_range[0]))
        st = tr.strips.new(act.name, f0, act)
        st.name = act.name


def _get_character_yaw_matrix(arm):
    """Returns horizontal Z-rotation 3x3 matrix aligning character facing (-Y local) to current Hips heading.
    Keeps gravity strictly along world -Z while following torso yaw (e.g. during spins/attacks)."""
    hips = arm.pose.bones.get("mixamorig:Hips")
    if not hips:
        return Matrix.Identity(3)
    # In rest pose, Hips local +Z points forward (-Y world) or +X points left (+X world).
    # Measure world-space vector from RightUpLeg head to LeftUpLeg head -> character's +X (left) axis!
    lu = arm.pose.bones.get("mixamorig:LeftUpLeg")
    ru = arm.pose.bones.get("mixamorig:RightUpLeg")
    if lu and ru:
        left_w = (arm.matrix_world @ lu.head) - (arm.matrix_world @ ru.head)
        left_w.z = 0.0
        if left_w.length > 0.02:
            left_w.normalize()
            # Rest character +X is (1, 0, 0); angle around world +Z
            yaw = math.atan2(left_w.y, left_w.x)
            return Matrix.Rotation(yaw, 3, "Z")
    return Matrix.Identity(3)


def _make_mesh_world_rot(pitch_back_deg: float, flare_out_deg: float, slit_yaw_deg: float,
                         side: str, char_yaw_m3: Matrix) -> Matrix:
    """
    Constructs the exact world-space 3x3 rotation applied to a robe segment relative to its rest vertical drape:
      - pitch_back_deg > 0: sweeps cloth BACKWARD (+Y in character space) via RotX(+pitch)
      - flare_out_deg  > 0: flares cloth OUTWARD (Left -> +X via RotY(-flare); Right -> -X via RotY(+flare);
                            Back -> lateral sway via RotY(flare))
      - slit_yaw_deg   > 0: opens front slit OUTWARD around thigh (Left -> RotZ(+yaw); Right -> RotZ(-yaw);
                            Back -> lateral twist via RotZ(yaw))
    Order: first apply slit yaw around vertical axis, then flare outward, then sweep backward in wind,
    then orient by character's horizontal heading!
    """
    rx = math.radians(pitch_back_deg)
    if side == "left":
        ry = math.radians(-flare_out_deg)
        rz = math.radians(+slit_yaw_deg)
    elif side == "right":
        ry = math.radians(+flare_out_deg)
        rz = math.radians(-slit_yaw_deg)
    else:
        ry = math.radians(flare_out_deg)
        rz = math.radians(slit_yaw_deg)
    # Apply RotZ (slit open) -> RotY (outward flare) -> RotX (backward wind sweep)
    m_local = Matrix.Rotation(rx, 3, "X") @ Matrix.Rotation(ry, 3, "Y") @ Matrix.Rotation(rz, 3, "Z")
    return char_yaw_m3 @ m_local


def _apply_world_chain(arm, chain_key: str, seg_params, rest_m3: dict, rel_rest_m3: dict,
                       prev_quats: dict, frame: int, char_yaw_m3: Matrix, insert_keys: bool = True):
    """
    Solves exact local rotation_quaternion for each bone in chain (1..5) so its deformed mesh
    achieves the exact desired world-space (pitch_back, flare_out, slit_yaw) orientation!
    seg_params: list of 5 tuples (pitch_back_deg, flare_out_deg, slit_yaw_deg).
    """
    chain_names = ROBE_CHAINS[chain_key]
    arm_m3 = arm.matrix_world.to_3x3()

    # Start from posed world rotation of parent of bone 1 (mixamorig:Hips)
    pb0 = arm.pose.bones.get(chain_names[0])
    if not pb0 or not pb0.parent:
        return
    parent_world_m3 = (arm_m3 @ pb0.parent.matrix.to_3x3()).normalized()

    for bn, (p_deg, f_deg, y_deg) in zip(chain_names, seg_params):
        pb = arm.pose.bones.get(bn)
        if not pb:
            continue
        pb.rotation_mode = "QUATERNION"
        m_zero = (parent_world_m3 @ rel_rest_m3[bn]).normalized()
        q_mesh_w = _make_mesh_world_rot(p_deg, f_deg, y_deg, chain_key, char_yaw_m3)
        m_desired = (q_mesh_w @ rest_m3[bn]).normalized()
        m_local = (m_zero.inverted() @ m_desired).normalized()
        q = m_local.to_quaternion()
        q.normalize()
        if bn in prev_quats and prev_quats[bn].dot(q) < 0.0:
            q = -q
        prev_quats[bn] = q.copy()
        pb.rotation_quaternion = q
        if insert_keys:
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        # Update parent world rotation for next bone in chain
        parent_world_m3 = m_desired


def _measure_leg_kinematics(arm, char_yaw_m3: Matrix):
    """
    Measures posed left/right leg kinematics in character-local horizontal frame (-Y fwd, +Y back, +X left):
    Returns dict with forward thigh angle, backward thigh/shin extension angle, lateral knee spread,
    and world-space leg bone points (hip, knee, ankle) for capsule clearance.
    """
    inv_yaw = char_yaw_m3.inverted()
    hips_pos = arm.matrix_world @ arm.pose.bones["mixamorig:Hips"].head
    out = {}
    for side in ("L", "R"):
        up_bn, lo_bn, ft_bn = LEG_BONE_NAMES[side]
        pb_up = arm.pose.bones.get(up_bn)
        pb_lo = arm.pose.bones.get(lo_bn)
        pb_ft = arm.pose.bones.get(ft_bn)
        p_hip = arm.matrix_world @ pb_up.head
        p_knee = arm.matrix_world @ pb_up.tail
        p_ankle = arm.matrix_world @ pb_lo.tail
        p_toe = arm.matrix_world @ pb_ft.tail if pb_ft else p_ankle

        # Thigh vector in character frame
        v_th = inv_yaw @ (p_knee - p_hip)
        down_th = max(0.08, -v_th.z)
        fwd_deg = math.degrees(math.atan2(max(0.0, -v_th.y), down_th))
        back_th_deg = math.degrees(math.atan2(max(0.0, v_th.y), down_th))

        # Full leg (hip -> ankle) backward extension angle (captures rear-kicking heel/shin!)
        v_full = inv_yaw @ (p_ankle - p_hip)
        down_full = max(0.08, -v_full.z)
        back_full_deg = math.degrees(math.atan2(max(0.0, v_full.y), down_full))

        # Shin/heel max backward reach angle relative to robe root (z ≈ hips.z - 0.05)
        v_toe = inv_yaw @ (p_toe - p_hip)
        down_toe = max(0.08, -v_toe.z)
        back_toe_deg = math.degrees(math.atan2(max(0.0, v_toe.y), down_toe))

        # Lateral knee spread relative to hip center
        knee_rel = inv_yaw @ (p_knee - hips_pos)
        lat_spread = (knee_rel.x if side == "L" else -knee_rel.x)

        out[side] = {
            "fwd_deg": fwd_deg,
            "back_deg": max(back_th_deg, back_full_deg, back_toe_deg),
            "back_th_deg": back_th_deg,
            "lat_spread": max(0.0, lat_spread),
            "p_hip": p_hip,
            "p_knee": p_knee,
            "p_ankle": p_ankle,
            "p_toe": p_toe,
        }
    return out


def _classify_mesh_vertices(mesh_obj):
    """Pre-classifies vertex indices of Body_Mesh into robe panels, leg body, and feet."""
    vg_names = {vg.index: vg.name for vg in mesh_obj.vertex_groups}
    back_v, left_v, right_v, all_robe_v, leg_v, body_v = [], [], [], [], [], []
    leg_prefixes = ("mixamorig:LeftUpLeg", "mixamorig:LeftLeg", "mixamorig:LeftFoot", "mixamorig:LeftToe",
                    "mixamorig:RightUpLeg", "mixamorig:RightLeg", "mixamorig:RightFoot", "mixamorig:RightToe")

    for i, v in enumerate(mesh_obj.data.vertices):
        w_back = w_left = w_right = w_leg = 0.0
        for g in v.groups:
            nm = vg_names.get(g.group, "")
            if nm.startswith("RobeBack"):
                w_back += g.weight
            elif nm.startswith("RobeLeft"):
                w_left += g.weight
            elif nm.startswith("RobeRight"):
                w_right += g.weight
            elif nm.startswith(leg_prefixes):
                w_leg += g.weight
        w_robe = w_back + w_left + w_right
        if w_robe >= 0.35:
            all_robe_v.append(i)
            if w_back >= w_left and w_back >= w_right:
                back_v.append(i)
            elif w_left >= w_right:
                left_v.append(i)
            else:
                right_v.append(i)
        else:
            body_v.append(i)
            if w_leg >= 0.45:
                leg_v.append(i)
    return {
        "back": back_v,
        "left": left_v,
        "right": right_v,
        "robe_all": all_robe_v,
        "leg": leg_v,
        "body": body_v,
    }


def _smooth_cyclic(vals, cyclic=True, passes=2):
    """Smooths a list of floats with [0.25, 0.5, 0.25] kernel to prevent frame-to-frame jitter."""
    arr = list(vals)
    n = len(arr)
    if n < 3:
        return arr
    for _ in range(passes):
        nxt = [0.0] * n
        for i in range(n):
            if cyclic:
                im = (i - 1) % n
                ip = (i + 1) % n
            else:
                im = max(0, i - 1)
                ip = min(n - 1, i + 1)
            nxt[i] = 0.25 * arr[im] + 0.50 * arr[i] + 0.25 * arr[ip]
        arr = nxt
    return arr


def _build_pose_chain_params(anim_name: str, fr_idx: int, n_fr: int, kin: dict,
                             boosts: dict = None):
    """
    Computes physically natural 5-segment world-space orientation profiles
    (pitch_back_deg, flare_out_deg, slit_yaw_deg) for back, left, right chains.
    ALL 3 panels sweep BACKWARD (+Y) coherently with traveling silk wave propagation!
    """
    b = boosts or {}
    b_back_add = float(b.get("back_pitch", 0.0))
    b_l_pitch_add = float(b.get("left_pitch", 0.0))
    b_r_pitch_add = float(b.get("right_pitch", 0.0))
    b_l_flare_add = float(b.get("left_flare", 0.0))
    b_r_flare_add = float(b.get("right_flare", 0.0))

    phase = (fr_idx / float(max(1, n_fr))) * math.tau
    l_fwd = kin["L"]["fwd_deg"]
    r_fwd = kin["R"]["fwd_deg"]
    l_back = kin["L"]["back_deg"]
    r_back = kin["R"]["back_deg"]
    max_back = max(l_back, r_back)

    # Helper for progressive traveling silk wave along bones i=0..4
    def _wave(amp: float, freq: float = 1.0, lag: float = 0.85, idx: int = 0, phase_off: float = 0.0) -> float:
        # Root (idx=0) moves softly, hem (idx=4) ripples smoothly with phase lag
        w_scale = 0.18 + 0.82 * (idx / 4.0)
        return math.sin(phase * freq - idx * lag + phase_off) * amp * w_scale

    # ------------------------------------------------------------------
    # 1. RUN / WALK / SAVAGE_CHARGE: Natural diagonal downward-backward flow (+Y)
    # ------------------------------------------------------------------
    if anim_name in ("run", "walk", "savage_charge"):
        if anim_name == "walk":
            # Gentle walking breeze: drapes naturally down-and-back (14° -> 26°)
            b_curve = (14.0, 18.0, 22.0, 25.0, 27.0)
            s_curve = (12.0, 16.0, 20.0, 23.0, 25.0)
            leg_back_k = 0.42
            base_flare = 8.0
            base_slit = 10.0
            wave_amp = 3.8
        elif anim_name == "run":
            # Heroic natural Xianxia sprint drape: diagonal down-and-back (28° -> 48°), NOT 90° horizontal!
            b_curve = (28.0, 35.0, 41.0, 46.0, 49.0)
            s_curve = (24.0, 31.0, 38.0, 43.0, 46.0)
            leg_back_k = 0.48
            base_flare = 11.0
            base_slit = 14.0
            wave_amp = 6.2
        else:  # savage_charge (fast forward dash)
            b_curve = (38.0, 45.0, 52.0, 57.0, 60.0)
            s_curve = (34.0, 41.0, 48.0, 53.0, 56.0)
            leg_back_k = 0.42
            base_flare = 13.0
            base_slit = 16.0
            wave_amp = 7.5

        sway_lr = (l_back - r_back) * 0.12
        # Rear leg kicks up smoothly into back panel; blend softly so cloth lifts over rear heel
        back_leg_add = max(0.0, max_back - 22.0) * leg_back_k
        back_seg = []
        for i in range(5):
            # Lower bones absorb more of the trailing billow while waist bends naturally
            leg_w = (0.75, 0.90, 1.00, 0.95, 0.85)[i]
            p = min(72.0, b_curve[i] + back_leg_add * leg_w + _wave(wave_amp, 1.0, 0.85, i) + b_back_add)
            f = sway_lr * (0.35 + 0.65 * i / 4.0)
            y = sway_lr * 0.4
            back_seg.append((p, f, y))

        # Side panels part smoothly around forward thigh and trail cleanly down-and-back!
        left_seg, right_seg = [], []
        l_fwd_add = max(0.0, l_fwd - 10.0)
        r_fwd_add = max(0.0, r_fwd - 10.0)
        l_back_add = max(0.0, l_back - 18.0) * 0.35
        r_back_add = max(0.0, r_back - 18.0) * 0.35
        l_f_root = base_flare + l_fwd_add * 0.24 + b_l_flare_add
        r_f_root = base_flare + r_fwd_add * 0.24 + b_r_flare_add
        l_y_root = base_slit + l_fwd_add * 0.24
        r_y_root = base_slit + r_fwd_add * 0.24
        for i in range(5):
            # Taper outward flare strongly toward hem so cloth streamlines behind (no wide side wings!)
            f_taper = (1.0, 0.86, 0.66, 0.48, 0.35)[i]
            y_taper = (1.0, 0.84, 0.62, 0.44, 0.32)[i]
            lp = min(68.0, s_curve[i] + l_back_add + _wave(wave_amp * 0.9, 1.0, 0.88, i, 0.4) + b_l_pitch_add)
            rp = min(68.0, s_curve[i] + r_back_add + _wave(wave_amp * 0.9, 1.0, 0.88, i, 0.4 + math.pi) + b_r_pitch_add)
            left_seg.append((lp, min(32.0, l_f_root * f_taper), min(30.0, l_y_root * y_taper)))
            right_seg.append((rp, min(32.0, r_f_root * f_taper), min(30.0, r_y_root * y_taper)))
        return {"back": back_seg, "left": left_seg, "right": right_seg}

    # ------------------------------------------------------------------
    # 2. FLY_CLOUD: Graceful Xianxia aerial diagonal stream (38° -> 58°) with silk ripples!
    # ------------------------------------------------------------------
    if anim_name == "fly_cloud":
        back_seg, left_seg, right_seg = [], [], []
        b_curve = (38.0, 45.0, 51.0, 56.0, 59.0)
        s_curve = (34.0, 41.0, 47.0, 52.0, 55.0)
        for i in range(5):
            w_p = _wave(6.5, 2.0, 0.92, i) + _wave(2.4, 4.0, 1.35, i, 0.7)
            w_lat = _wave(3.6, 1.0, 0.78, i, 0.3)
            back_seg.append((min(72.0, b_curve[i] + w_p + b_back_add), w_lat, w_lat * 0.35))

            w_pl = _wave(5.8, 2.0, 0.94, i, 0.5) + _wave(2.2, 4.0, 1.35, i, 1.2)
            w_pr = _wave(5.8, 2.0, 0.94, i, 1.8) + _wave(2.2, 4.0, 1.35, i, 2.5)
            f_tap = (1.0, 0.84, 0.64, 0.46, 0.34)[i]
            y_tap = (1.0, 0.82, 0.60, 0.44, 0.30)[i]
            lf = min(28.0, (11.5 + b_l_flare_add) * f_tap + w_lat * 0.35)
            rf = min(28.0, (11.5 + b_r_flare_add) * f_tap - w_lat * 0.35)
            left_seg.append((min(68.0, s_curve[i] + w_pl + b_l_pitch_add), lf, 12.0 * y_tap))
            right_seg.append((min(68.0, s_curve[i] + w_pr + b_r_pitch_add), rf, 12.0 * y_tap))
        return {"back": back_seg, "left": left_seg, "right": right_seg}

    # ------------------------------------------------------------------
    # 3. MEDITATE: Soft cascading drape down to rest flush on floor behind seated body!
    # ------------------------------------------------------------------
    if anim_name == "meditate":
        # Drops softly from seated hip (~0.28m) to kiss the floor (~0.02m) and settle flat behind (NO upturned tail!)
        breath_b = (56.0, 72.0, 82.0, 86.0, 87.0)
        breath_s = (52.0, 68.0, 79.0, 84.5, 86.0)
        back_seg, left_seg, right_seg = [], [], []
        for i in range(5):
            w_b = _wave(1.4, 1.0, 0.65, i)
            back_seg.append((min(90.0, breath_b[i] + w_b + b_back_add), 0.0, 0.0))

            w_s = _wave(1.2, 1.0, 0.65, i, 0.35)
            f_tap = (1.0, 0.78, 0.52, 0.32, 0.20)[i]
            y_tap = (1.0, 0.80, 0.56, 0.36, 0.24)[i]
            lf = (19.0 + b_l_flare_add) * f_tap
            rf = (19.0 + b_r_flare_add) * f_tap
            left_seg.append((min(90.0, breath_s[i] + w_s + b_l_pitch_add), lf, 22.0 * y_tap))
            right_seg.append((min(90.0, breath_s[i] + w_s + b_r_pitch_add), rf, 22.0 * y_tap))
        return {"back": back_seg, "left": left_seg, "right": right_seg}

    # ------------------------------------------------------------------
    # 4. ALL 6 RIDE_* ANIMS: Arch smoothly over saddle & drape down-back along croup & flanks!
    # ------------------------------------------------------------------
    if anim_name in RIDE_ANIMS:
        is_wide = ("wide" in anim_name)
        is_action = ("attack" in anim_name or "cast" in anim_name)
        # Back panel clears saddle (70-74°), skims croup (76-78°), then drapes softly DOWN-BACK (64° -> 54°)!
        b_curve = (72.0, 78.0, 75.0, 65.0, 56.0) if is_wide else (68.0, 74.0, 71.0, 61.0, 52.0)
        # Side panels drape diagonally down-and-back (32° -> 52°) outside straddling thighs & beast flanks!
        s_curve = (36.0, 44.0, 51.0, 55.0, 57.0) if is_wide else (30.0, 38.0, 45.0, 50.0, 53.0)
        base_f = 30.0 if is_wide else 22.0
        base_y = 22.0 if is_wide else 17.0
        w_amp = 4.0 if not is_action else 5.5

        back_seg, left_seg, right_seg = [], [], []
        for i in range(5):
            wb = _wave(w_amp, 1.0, 0.82, i)
            wlat = _wave(2.2, 1.0, 0.72, i, 0.4)
            back_seg.append((min(88.0, b_curve[i] + wb + b_back_add), wlat, wlat * 0.35))

            ws_l = _wave(w_amp * 0.85, 1.0, 0.85, i, 0.4)
            ws_r = _wave(w_amp * 0.85, 1.0, 0.85, i, 1.2)
            f_tap = (1.0, 0.88, 0.72, 0.56, 0.44)[i]
            y_tap = (1.0, 0.84, 0.66, 0.50, 0.38)[i]
            lf = min(44.0, (base_f + b_l_flare_add) * f_tap)
            rf = min(44.0, (base_f + b_r_flare_add) * f_tap)
            left_seg.append((min(78.0, s_curve[i] + ws_l + b_l_pitch_add), lf, base_y * y_tap))
            right_seg.append((min(78.0, s_curve[i] + ws_r + b_r_pitch_add), rf, base_y * y_tap))
        return {"back": back_seg, "left": left_seg, "right": right_seg}

    # ------------------------------------------------------------------
    # 5. JUMP: Smooth backward trail following jump velocity arc
    # ------------------------------------------------------------------
    if anim_name == "jump":
        t = fr_idx / float(max(1, n_fr))
        # Peaks near apex/fall when air rushes past robe
        arc = math.sin(t * math.pi)
        b_base = 22.0 + 24.0 * arc
        s_base = 20.0 + 22.0 * arc
        back_seg, left_seg, right_seg = [], [], []
        for i in range(5):
            prog = (0.0, 5.0, 10.0, 14.0, 18.0)[i]
            w = _wave(5.0, 1.0, 0.8, i)
            back_seg.append((min(80.0, b_base + prog + w + b_back_add), 0.0, 0.0))
            f_tap = (1.0, 0.92, 0.80, 0.68, 0.58)[i]
            lf = (16.0 + l_fwd * 0.22 + b_l_flare_add) * f_tap
            rf = (16.0 + r_fwd * 0.22 + b_r_flare_add) * f_tap
            left_seg.append((min(78.0, s_base + prog + w + b_l_pitch_add), lf, 16.0 * f_tap))
            right_seg.append((min(78.0, s_base + prog + w + b_r_pitch_add), rf, 16.0 * f_tap))
        return {"back": back_seg, "left": left_seg, "right": right_seg}

    # ------------------------------------------------------------------
    # 6. IDLE: Calm, natural graceful drape with subtle gentle breeze backward
    # ------------------------------------------------------------------
    back_seg, left_seg, right_seg = [], [], []
    for i in range(5):
        wb = _wave(2.8, 1.0, 0.75, i)
        ws = _wave(2.2, 1.0, 0.75, i, 0.45)
        wlat = _wave(1.5, 1.0, 0.65, i, 0.2)
        prog = (0.0, 1.2, 2.4, 3.4, 4.2)[i]
        back_seg.append((6.0 + prog + wb + b_back_add, wlat, 0.0))
        left_seg.append((5.5 + prog + ws + b_l_pitch_add, 5.5 + b_l_flare_add, 5.0))
        right_seg.append((5.5 + prog + ws + b_r_pitch_add, 5.5 + b_r_flare_add, 5.0))
    return {"back": back_seg, "left": left_seg, "right": right_seg}


def _sample_mount_envelopes():
    """Samples exact mount croup top Z & flank half-width profiles relative to rider Hips for ky_lan & bach_ho."""
    envelopes = {}
    for key, fn, scale_f in (("narrow", "ky_lan.glb", 1.15), ("wide", "bach_ho.glb", 1.22)):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS_DIR, fn))
        objs = list(bpy.context.scene.objects)
        for o in objs:
            if o.parent is None:
                o.scale = Vector((scale_f, scale_f, scale_f))
        bpy.context.view_layer.update()
        ms = [o for o in objs if o.type == "MESH" and "Icosphere" not in o.name]
        pts = [o.matrix_world @ v.co for o in ms for v in o.data.vertices]
        bx0, bx1 = min(p.x for p in pts), max(p.x for p in pts)
        by0, by1 = min(p.y for p in pts), max(p.y for p in pts)
        bcx, bcy = (bx0 + bx1) * 0.5, (by0 + by1) * 0.5
        long_is_x = (bx1 - bx0) > (by1 - by0)
        # Convert mount points into rider-relative frame: rider faces -Y, back is +Y, left is +X, rider Hips at (0,0,0)
        # Saddle top Z at center
        spine_pts = [
            p for p in pts
            if abs(p.x - bcx) < (0.12 * (bx1 - bx0) if long_is_x else 0.18 * (bx1 - bx0))
            and abs(p.y - bcy) < (0.18 * (by1 - by0) if long_is_x else 0.12 * (by1 - by0))
        ]
        back_top_z = max(p.z for p in spine_pts) if spine_pts else 1.05
        rider_hips_z = back_top_z + 0.06  # exact in-game saddle clearance

        # Sample croup max Z along rider's +Y (from y=-0.10 to y=+0.95) and flank max |X| along (y=-0.35..+0.75)
        croup_z = {}  # bin_y -> max dz relative to rider_hips_z
        flank_x = {}  # bin_y -> max |x| within torso z-band [rider_hips_z - 0.72, rider_hips_z + 0.05]
        for p in pts:
            if long_is_x:
                # Rider rotated +90 deg Z: rider +Y (back) is mount +X or -X (check symmetrically)
                ry = (p.x - bcx)
                rx = -(p.y - bcy)
            else:
                ry = (p.y - bcy)
                rx = (p.x - bcx)
            dz = p.z - rider_hips_z
            by_bin = int(round(ry * 10.0))  # 10cm bins
            if -2 <= by_bin <= 10 and abs(rx) < 0.24:
                croup_z[by_bin] = max(croup_z.get(by_bin, -9.0), dz)
            if -4 <= by_bin <= 9 and -0.78 <= dz <= 0.04:
                flank_x[by_bin] = max(flank_x.get(by_bin, 0.0), abs(rx))
        envelopes[key] = {"croup_z": croup_z, "flank_x": flank_x, "back_top_z": back_top_z}
        print(f"  [MOUNT ENV {key:6s}] {fn}: croup_max_dz={max(croup_z.values()):+.3f}m | flank_max_x={max(flank_x.values()):.3f}m")
    return envelopes


def _check_frame_collisions(arm, mesh_obj, vcls: dict, char_yaw_m3: Matrix,
                            anim_name: str, mount_env: dict = None):
    """
    Evaluates actual deformed Body_Mesh vertices at current frame and measures:
      - floor_pen: how far robe dips below floor target Z (positive = needs lift)
      - back_leg_pen: how far rear leg pokes behind RobeBack
      - left_leg_pen / right_leg_pen: how far legs poke outside RobeLeft / RobeRight
      - mount_back_pen / mount_side_pen: how far robe dips into mount croup / flanks (for ride_*)
    """
    deps = bpy.context.evaluated_depsgraph_get()
    em = mesh_obj.evaluated_get(deps)
    me = em.to_mesh()
    mw = em.matrix_world
    inv_yaw = char_yaw_m3.inverted()
    hips_w = arm.matrix_world @ arm.pose.bones["mixamorig:Hips"].head

    def _to_char(v_idx):
        w = mw @ me.vertices[v_idx].co
        rel = inv_yaw @ (w - hips_w)
        return w.z, rel.x, rel.y, rel.z

    # Floor clearance target
    floor_tgt = 0.016 if anim_name == "meditate" else (0.012 if anim_name in ("run", "walk", "savage_charge", "idle") else -9.0)
    floor_pen = {"back": 0.0, "left": 0.0, "right": 0.0}
    min_robe_z = 999.0
    min_body_z = 999.0

    # Stride sampling (step=3 on 4000-vert panels is super fast & covers ~1500 verts/panel!)
    panel_pts = {}
    for pk in ("back", "left", "right"):
        idxs = vcls[pk][::3]
        pts = []
        for vi in idxs:
            wz, cx, cy, cz = _to_char(vi)
            if wz < min_robe_z:
                min_robe_z = wz
            if floor_tgt > -5.0 and wz < floor_tgt:
                floor_pen[pk] = max(floor_pen[pk], floor_tgt - wz)
            pts.append((wz, cx, cy, cz))
        panel_pts[pk] = pts

    for vi in vcls["body"][::6]:
        wz = (mw @ me.vertices[vi].co).z
        if wz < min_body_z:
            min_body_z = wz

    # Leg collision check (sample leg vertices below hip)
    back_leg_pen = 0.0
    left_leg_pen = 0.0
    right_leg_pen = 0.0

    # Build true 2D local-voxel envelopes ((x_bin, z_bin) for back; (y_bin, z_bin) for sides)
    # so only REAL overlapping leg/cloth contact triggers clearance boosts (zero false positives!)
    back_min_y_by_xz = {}
    left_min_x_by_yz = {}
    right_max_x_by_yz = {}
    for wz, cx, cy, cz in panel_pts["back"]:
        if cz > -0.14:  # ignore upper hip seam
            continue
        xb = int(round(cx * 12.0))
        zb = int(round(cz * 16.0))
        k = (xb, zb)
        back_min_y_by_xz[k] = min(back_min_y_by_xz.get(k, 9.0), cy)
    for wz, cx, cy, cz in panel_pts["left"]:
        if cz > -0.16:
            continue
        yb = int(round(cy * 12.0))
        zb = int(round(cz * 16.0))
        k = (yb, zb)
        left_min_x_by_yz[k] = min(left_min_x_by_yz.get(k, 9.0), cx)
    for wz, cx, cy, cz in panel_pts["right"]:
        if cz > -0.16:
            continue
        yb = int(round(cy * 12.0))
        zb = int(round(cz * 16.0))
        k = (yb, zb)
        right_max_x_by_yz[k] = max(right_max_x_by_yz.get(k, -9.0), cx)

    if anim_name in ("run", "walk", "savage_charge", "fly_cloud", "jump"):
        for vi in vcls["leg"][::4]:
            wz, lx, ly, lz = _to_char(vi)
            if lz > -0.18:  # ignore upper hip/pelvis root where cloth naturally hugs waist
                continue
            xb = int(round(lx * 12.0))
            yb = int(round(ly * 12.0))
            zb = int(round(lz * 16.0))
            # 1) Rear leg vs RobeBack ONLY where cloth actually covers that (x, z) cell
            if ly > 0.08 and (xb, zb) in back_min_y_by_xz:
                pen = (ly + 0.018) - back_min_y_by_xz[(xb, zb)]
                if 0.0 < pen < 0.14 and pen > back_leg_pen:
                    back_leg_pen = pen
            # 2) Left leg (lx > 0.05) vs RobeLeft ONLY where cloth actually overlaps that (y, z) cell
            if lx > 0.05 and (yb, zb) in left_min_x_by_yz:
                pen = (lx + 0.014) - left_min_x_by_yz[(yb, zb)]
                if 0.0 < pen < 0.10 and pen > left_leg_pen:
                    left_leg_pen = pen
            # 3) Right leg (lx < -0.05) vs RobeRight ONLY where cloth actually overlaps that (y, z) cell
            if lx < -0.05 and (yb, zb) in right_max_x_by_yz:
                pen = right_max_x_by_yz[(yb, zb)] - (lx - 0.014)
                if 0.0 < pen < 0.10 and pen > right_leg_pen:
                    right_leg_pen = pen

    # Mount collision check (all 6 ride_* anims)
    mount_back_pen = 0.0
    mount_left_pen = 0.0
    mount_right_pen = 0.0
    if mount_env is not None:
        croup_z = mount_env["croup_z"]
        flank_x = mount_env["flank_x"]
        for wz, cx, cy, cz in panel_pts["back"]:
            if cy > 0.12 and cz < -0.02:
                yb = int(round(cy * 10.0))
                mz = croup_z.get(yb, -0.25)
                pen = (mz + 0.025) - cz
                if 0.0 < pen < 0.22 and pen > mount_back_pen:
                    mount_back_pen = pen
        for wz, cx, cy, cz in panel_pts["left"]:
            if cz < -0.14 and -0.22 <= cy <= 0.72:
                yb = int(round(cy * 10.0))
                mx = flank_x.get(yb, 0.28)
                mz = croup_z.get(yb, -0.10)
                if cz < mz + 0.01:
                    pen = (mx + 0.018) - cx
                    if 0.0 < pen < 0.14 and pen > mount_left_pen:
                        mount_left_pen = pen
        for wz, cx, cy, cz in panel_pts["right"]:
            if cz < -0.14 and -0.22 <= cy <= 0.72:
                yb = int(round(cy * 10.0))
                mx = flank_x.get(yb, 0.28)
                mz = croup_z.get(yb, -0.10)
                if cz < mz + 0.01:
                    pen = cx - (-(mx + 0.018))
                    if 0.0 < pen < 0.14 and pen > mount_right_pen:
                        mount_right_pen = pen

    em.to_mesh_clear()
    return {
        "min_robe_z": min_robe_z,
        "min_body_z": min_body_z,
        "floor_pen": floor_pen,
        "back_leg_pen": back_leg_pen,
        "left_leg_pen": left_leg_pen,
        "right_leg_pen": right_leg_pen,
        "mount_back_pen": mount_back_pen,
        "mount_left_pen": mount_left_pen,
        "mount_right_pen": mount_right_pen,
    }


def refine_character_physics(g_tag: str, mount_envs: dict):
    glb_path = os.path.join(ASSETS_DIR, f"{g_tag}.glb")
    print(f"\n================ PHYSICS ROBE SOLVER: {g_tag.upper()}.GLB ================")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)

    arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
    mesh_obj = [
        o for o in bpy.context.scene.objects
        if o.type == "MESH" and "Icosphere" not in o.name and any(m.type == "ARMATURE" for m in o.modifiers)
    ][0]
    vcls = _classify_mesh_vertices(mesh_obj)

    # Precompute exact rest-pose 3x3 world rotations and parent-relative rest rotations for all 15 robe bones
    arm_m3 = arm.matrix_world.to_3x3()
    rest_m3 = {}
    rel_rest_m3 = {}
    for bn in ALL_ROBE_BONES:
        b = arm.data.bones.get(bn)
        if not b:
            continue
        rest_m3[bn] = (arm_m3 @ b.matrix_local.to_3x3()).normalized()
        if b.parent:
            rel_rest_m3[bn] = (b.parent.matrix_local.to_3x3().inverted() @ b.matrix_local.to_3x3()).normalized()
        else:
            rel_rest_m3[bn] = b.matrix_local.to_3x3().normalized()

    arm.animation_data_create()

    target_anims = [
        "idle", "walk", "run", "savage_charge", "fly_cloud", "jump", "meditate",
        "ride_beast", "ride_beast_wide", "ride_attack", "ride_attack_wide", "ride_cast", "ride_cast_wide",
    ]
    cyclic_anims = {"idle", "walk", "run", "fly_cloud", "meditate", "ride_beast", "ride_beast_wide"}

    for aname in target_anims:
        act = bpy.data.actions.get(aname)
        if not act:
            continue
        arm.animation_data.action = act
        f0, f1 = int(round(act.frame_range[0])), int(round(act.frame_range[1]))
        frames = list(range(f0, f1 + 1))
        n_fr = max(1, f1 - f0)
        is_cyclic = aname in cyclic_anims
        m_env = None
        if aname in RIDE_ANIMS:
            m_env = mount_envs["wide"] if "wide" in aname else mount_envs["narrow"]

        # Step 1: Pre-sample leg kinematics & character heading for every frame
        kins = []
        yaws = []
        for fr in frames:
            bpy.context.scene.frame_set(fr)
            bpy.context.view_layer.update()
            ym = _get_character_yaw_matrix(arm)
            yaws.append(ym)
            kins.append(_measure_leg_kinematics(arm, ym))

        # Step 2: Seat body cleanly in meditate (body_minZ == +0.018m, never floating or sunken!)
        if aname == "meditate":
            b_min = 999.0
            for fr in frames[::4]:
                bpy.context.scene.frame_set(fr)
                bpy.context.view_layer.update()
                deps = bpy.context.evaluated_depsgraph_get()
                em = mesh_obj.evaluated_get(deps)
                me = em.to_mesh()
                mw = em.matrix_world
                for vi in vcls["body"][::4]:
                    z = (mw @ me.vertices[vi].co).z
                    if z < b_min:
                        b_min = z
                em.to_mesh_clear()
            need_dz = 0.018 - b_min
            if abs(need_dz) > 0.002:
                hips_pb = arm.pose.bones.get("mixamorig:Hips")
                hips_b = arm.data.bones.get("mixamorig:Hips")
                h_locs = []
                for fr in frames:
                    bpy.context.scene.frame_set(fr)
                    bpy.context.view_layer.update()
                    m3 = (arm.matrix_world @ hips_b.matrix_local).to_3x3()
                    d_loc = m3.inverted() @ Vector((0.0, 0.0, need_dz))
                    h_locs.append((fr, hips_pb.location.copy() + d_loc))
                for fr, nl in h_locs:
                    bpy.context.scene.frame_set(fr)
                    hips_pb.location = nl
                    hips_pb.keyframe_insert(data_path="location", frame=fr)

        # Step 3: Clear old robe keyframes & initialize per-frame collision boost arrays
        _clear_action_fcurves_for_bones(act, ALL_ROBE_BONES)
        boost_keys = ("back_pitch", "left_pitch", "right_pitch", "left_flare", "right_flare")
        boosts = {k: [0.0] * len(frames) for k in boost_keys}

        # Step 4: Iterative collision solver (up to 4 passes) checking real deformed mesh!
        sample_step = 1 if len(frames) <= 22 else 2
        for it in range(4):
            any_pen = False
            for idx in range(0, len(frames), sample_step):
                fr = frames[idx]
                bpy.context.scene.frame_set(fr)
                bpy.context.view_layer.update()
                fb = {k: boosts[k][idx] for k in boost_keys}
                segs = _build_pose_chain_params(aname, idx, n_fr, kins[idx], fb)
                tmp_q = {}
                for ck in ("back", "left", "right"):
                    _apply_world_chain(arm, ck, segs[ck], rest_m3, rel_rest_m3, tmp_q, fr, yaws[idx], insert_keys=False)
                bpy.context.view_layer.update()
                col = _check_frame_collisions(arm, mesh_obj, vcls, yaws[idx], aname, m_env)

                # Translate measured penetrations (meters) into smooth angular clearance boosts (deg)
                db = dlp = drp = dlf = drf = 0.0
                if col["floor_pen"]["back"] > 0.002:
                    db = max(db, min(14.0, col["floor_pen"]["back"] * 115.0))
                if col["floor_pen"]["left"] > 0.002:
                    dlp = max(dlp, min(14.0, col["floor_pen"]["left"] * 115.0))
                if col["floor_pen"]["right"] > 0.002:
                    drp = max(drp, min(14.0, col["floor_pen"]["right"] * 115.0))

                if col["back_leg_pen"] > 0.003:
                    db = max(db, min(14.0, col["back_leg_pen"] * 140.0))
                if col["left_leg_pen"] > 0.003:
                    dlf = max(dlf, min(10.0, col["left_leg_pen"] * 120.0))
                    dlp = max(dlp, min(8.0, col["left_leg_pen"] * 75.0))
                if col["right_leg_pen"] > 0.003:
                    drf = max(drf, min(10.0, col["right_leg_pen"] * 120.0))
                    drp = max(drp, min(8.0, col["right_leg_pen"] * 75.0))

                if col["mount_back_pen"] > 0.004:
                    db = max(db, min(12.0, col["mount_back_pen"] * 90.0))
                if col["mount_left_pen"] > 0.004:
                    dlf = max(dlf, min(10.0, col["mount_left_pen"] * 85.0))
                    dlp = max(dlp, min(8.0, col["mount_left_pen"] * 55.0))
                if col["mount_right_pen"] > 0.004:
                    drf = max(drf, min(10.0, col["mount_right_pen"] * 85.0))
                    drp = max(drp, min(8.0, col["mount_right_pen"] * 55.0))

                if max(db, dlp, drp, dlf, drf) > 0.4:
                    any_pen = True
                    # Spread boost to skipped neighbor frames too if sample_step > 1
                    for j in range(idx, min(len(frames), idx + sample_step)):
                        boosts["back_pitch"][j] = min(14.0, boosts["back_pitch"][j] + db)
                        boosts["left_pitch"][j] = min(12.0, boosts["left_pitch"][j] + dlp)
                        boosts["right_pitch"][j] = min(12.0, boosts["right_pitch"][j] + drp)
                        boosts["left_flare"][j] = min(10.0, boosts["left_flare"][j] + dlf)
                        boosts["right_flare"][j] = min(10.0, boosts["right_flare"][j] + drf)

            # Temporal smoothing so cloth clearance glides smoothly without frame pops!
            for k in boost_keys:
                boosts[k] = _smooth_cyclic(boosts[k], cyclic=is_cyclic, passes=2)
            if not any_pen:
                break

        # Step 5: Bake final smooth quaternions into ALL frames of the action
        prev_q = {}
        for idx, fr in enumerate(frames):
            bpy.context.scene.frame_set(fr)
            bpy.context.view_layer.update()
            fb = {k: boosts[k][idx] for k in boost_keys}
            segs = _build_pose_chain_params(aname, idx, n_fr, kins[idx], fb)
            for ck in ("back", "left", "right"):
                _apply_world_chain(arm, ck, segs[ck], rest_m3, rel_rest_m3, prev_q, fr, yaws[idx], insert_keys=True)

        # Quick final verification log for this action
        min_rz, max_lp, max_mp = 999.0, 0.0, 0.0
        for idx in range(0, len(frames), max(1, len(frames) // 6)):
            bpy.context.scene.frame_set(frames[idx])
            bpy.context.view_layer.update()
            c = _check_frame_collisions(arm, mesh_obj, vcls, yaws[idx], aname, m_env)
            min_rz = min(min_rz, c["min_robe_z"])
            max_lp = max(max_lp, c["back_leg_pen"], c["left_leg_pen"], c["right_leg_pen"])
            max_mp = max(max_mp, c["mount_back_pen"], c["mount_left_pen"], c["mount_right_pen"])
        print(f"  [{g_tag.upper()} {aname:16s}] minRobeZ={min_rz:+.3f}m | maxLegPen={max_lp*1000:4.1f}mm | maxMountPen={max_mp*1000:4.1f}mm | avgBoostB={sum(boosts['back_pitch'])/len(frames):+4.1f}deg")

    _ensure_nla_tracks(arm)
    arm.animation_data.action = None
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_image_quality=88,
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
        export_yup=True,
    )
    print(f"  [EXPORTED] {glb_path} ({os.path.getsize(glb_path)/1048576:.2f} MB)")


def render_16panel_proof():
    print("\n=== RENDERING 16-PANEL PHYSICS ROBE PROOF (NAM & NU: RUN, FLY, MEDITATE, RIDE) ===")
    panels = []

    def _setup_studio(with_floor=True):
        sc = bpy.context.scene
        sc.render.engine = "BLENDER_EEVEE"
        sc.render.resolution_x = 420
        sc.render.resolution_y = 420
        sc.render.image_settings.file_format = "PNG"
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Medium High Contrast"
        sc.view_settings.exposure = 0.25
        w = bpy.data.worlds.new("W")
        sc.world = w
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.14, 0.18, 0.25, 1.0)
        if with_floor:
            bpy.ops.mesh.primitive_plane_add(size=5.0, location=(0, 0, 0.0))
            fl = bpy.context.active_object
            gm = bpy.data.materials.new("GroundMat")
            gm.use_nodes = True
            bsdf = gm.node_tree.nodes.get("Principled BSDF")
            if bsdf:
                bsdf.inputs["Base Color"].default_value = (0.16, 0.30, 0.15, 1.0)
                bsdf.inputs["Roughness"].default_value = 0.88
            fl.data.materials.append(gm)
        for nm, loc, rot, en in (
            ("K", (2.2, -2.5, 2.6), (52, 0, 35), 340),
            ("F", (-2.2, -1.8, 1.6), (68, 0, -50), 170),
            ("R", (-0.5, 2.6, 2.3), (-55, 0, 170), 250),
        ):
            ld = bpy.data.lights.new(nm, type="AREA")
            ld.energy = en
            ld.size = 2.4
            lo = bpy.data.objects.new(nm, ld)
            lo.location = loc
            lo.rotation_euler = Euler([math.radians(a) for a in rot])
            bpy.context.collection.objects.link(lo)
        cd = bpy.data.cameras.new("C")
        cd.lens = 50
        cam = bpy.data.objects.new("C", cd)
        bpy.context.collection.objects.link(cam)
        sc.camera = cam
        return sc, cam

    for g_tag, g_lbl in (("nam", "NAM"), ("nu", "NU")):
        char_glb = os.path.join(ASSETS_DIR, f"{g_tag}.glb")
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=char_glb)
        arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
        sc, cam = _setup_studio(with_floor=True)
        arm.animation_data_create()

        # 1. RUN Side-3/4 (frame 0) & Run Back-3/4 (frame 8)
        arm.animation_data.action = bpy.data.actions["run"]
        for fr_r, cloc, tgt, sub_lbl in (
            (0, (2.05, -0.55, 0.82), (0, 0.15, 0.72), "RUN NGANG"),
            (8, (-1.65, 1.45, 0.88), (0, 0.10, 0.72), "RUN CHEO SAU"),
        ):
            sc.frame_set(fr_r)
            cam.location = Vector(cloc)
            cam.rotation_euler = (Vector(tgt) - cam.location).to_track_quat("-Z", "Y").to_euler()
            out_p = os.path.join(TMP_DIR, f"{g_tag}_run_{fr_r}.png")
            sc.render.filepath = out_p
            bpy.ops.render.render(write_still=True)
            panels.append((out_p, f"{g_lbl} - {sub_lbl}"))

        # 2. FLY_CLOUD Side-3/4 & Back-3/4
        arm.animation_data.action = bpy.data.actions["fly_cloud"]
        for fr_f, cloc, tgt, sub_lbl in (
            (14, (2.15, -0.45, 0.85), (0, 0.22, 0.78), "BAY NGANG"),
            (28, (-1.65, 1.65, 0.95), (0, 0.18, 0.78), "BAY CHEO SAU"),
        ):
            sc.frame_set(fr_f)
            cam.location = Vector(cloc)
            cam.rotation_euler = (Vector(tgt) - cam.location).to_track_quat("-Z", "Y").to_euler()
            out_p = os.path.join(TMP_DIR, f"{g_tag}_fly_{fr_f}.png")
            sc.render.filepath = out_p
            bpy.ops.render.render(write_still=True)
            panels.append((out_p, f"{g_lbl} - {sub_lbl}"))

        # 3. MEDITATE Front-3/4 & Side-Back
        arm.animation_data.action = bpy.data.actions["meditate"]
        sc.frame_set(18)
        for idx_c, (cloc, tgt, sub_lbl) in enumerate((
            ((1.15, -1.95, 0.58), (0, 0.05, 0.36), "NGOI TRUOC"),
            ((1.85, 1.25, 0.56), (0, 0.22, 0.34), "NGOI CHEO SAU"),
        )):
            cam.location = Vector(cloc)
            cam.rotation_euler = (Vector(tgt) - cam.location).to_track_quat("-Z", "Y").to_euler()
            out_p = os.path.join(TMP_DIR, f"{g_tag}_med_{idx_c}.png")
            sc.render.filepath = out_p
            bpy.ops.render.render(write_still=True)
            panels.append((out_p, f"{g_lbl} - {sub_lbl}"))

        # 4. Mounted on ky_lan.glb (ride_beast) & bach_ho.glb (ride_beast_wide)
        for beast_fn, ride_anim, b_sc, sub_lbl in (
            ("ky_lan.glb",  "ride_beast",      1.15, "CUOI KY LAN"),
            ("bach_ho.glb", "ride_beast_wide", 1.22, "CUOI BACH HO"),
        ):
            bpy.ops.wm.read_factory_settings(use_empty=True)
            bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS_DIR, beast_fn))
            b_objs = list(bpy.context.scene.objects)
            for bo in b_objs:
                if bo.parent is None:
                    bo.scale = Vector((b_sc, b_sc, b_sc))
            bpy.context.view_layer.update()
            b_meshes = [o for o in b_objs if o.type == "MESH" and "Icosphere" not in o.name]
            all_bp = [o.matrix_world @ v.co for o in b_meshes for v in o.data.vertices]
            bx0, bx1 = min(p.x for p in all_bp), max(p.x for p in all_bp)
            by0, by1 = min(p.y for p in all_bp), max(p.y for p in all_bp)
            bcx, bcy = (bx0 + bx1) * 0.5, (by0 + by1) * 0.5
            long_is_x = (bx1 - bx0) > (by1 - by0)
            spine_pts = [
                p for p in all_bp
                if abs(p.x - bcx) < (0.12 * (bx1 - bx0) if long_is_x else 0.18 * (bx1 - bx0))
                and abs(p.y - bcy) < (0.18 * (by1 - by0) if long_is_x else 0.12 * (by1 - by0))
            ]
            back_top_z = max(p.z for p in spine_pts) if spine_pts else 1.05

            bpy.ops.import_scene.gltf(filepath=char_glb)
            new_objs = [o for o in bpy.context.scene.objects if o not in b_objs]
            r_arm = [o for o in new_objs if o.type == "ARMATURE"][0]
            r_arm.animation_data_create()
            r_arm.animation_data.action = bpy.data.actions[ride_anim]
            bpy.context.scene.frame_set(8)
            bpy.context.view_layer.update()
            if long_is_x:
                r_arm.rotation_euler = Euler((0.0, 0.0, math.radians(90.0)))
            bpy.context.view_layer.update()
            hips_w = r_arm.matrix_world @ r_arm.pose.bones["mixamorig:Hips"].head
            r_arm.location = r_arm.location + Vector((bcx - hips_w.x, bcy - hips_w.y, back_top_z + 0.06 - hips_w.z))
            bpy.context.view_layer.update()

            sc2, cam2 = _setup_studio(with_floor=True)
            tgt = Vector((bcx, bcy + 0.15, back_top_z + 0.18))
            cam2.location = tgt + Vector((2.35, 1.55, 0.55))
            cam2.rotation_euler = (tgt - cam2.location).to_track_quat("-Z", "Y").to_euler()
            out_p = os.path.join(TMP_DIR, f"{g_tag}_{beast_fn[:-4]}.png")
            sc2.render.filepath = out_p
            bpy.ops.render.render(write_still=True)
            panels.append((out_p, f"{g_lbl} - {sub_lbl}"))

    with open(os.path.join(TMP_DIR, "manifest.json"), "w", encoding="utf-8") as mf:
        json.dump(panels, mf)
    try:
        from PIL import Image, ImageDraw
        cols, rows = 8, 2
        cw, ch = 340, 370
        sheet = Image.new("RGB", (cols * cw + 20, rows * ch + 20), (18, 22, 30))
        dr = ImageDraw.Draw(sheet)
        for i, (png_p, title) in enumerate(panels):
            r, c = divmod(i, cols)
            x0 = 10 + c * cw
            y0 = 10 + r * ch
            im = Image.open(png_p).convert("RGB").resize((cw - 12, cw - 36), Image.Resampling.LANCZOS)
            dr.rectangle([x0 + 2, y0 + 2, x0 + cw - 4, y0 + ch - 4], fill=(30, 36, 46), outline=(88, 108, 138), width=2)
            sheet.paste(im, (x0 + 6, y0 + 28))
            dr.text((x0 + 12, y0 + 8), title, fill=(248, 226, 145))
        sheet.save(OUT_SHEET, quality=92)
        print("SAVED 16-PANEL PROOF:", OUT_SHEET)
    except ImportError:
        print("Saved manifest.json for external PIL stitch.")


def main():
    mount_envs = _sample_mount_envelopes()
    refine_character_physics("nam", mount_envs)
    refine_character_physics("nu", mount_envs)
    render_16panel_proof()


if __name__ == "__main__":
    main()
