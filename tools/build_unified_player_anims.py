#!/usr/bin/env python3
r"""
PHA 2 (V3 — CHUẨN PHƯƠNG HƯỚNG TIẾN 4 PHA + MỞ KHUỶU TAY TỰ NHIÊN + TỌA THIỀN KIẾT GIÀ SÁT ĐẤT)
Bộ 24 Animation Thống Nhất cho khung xương 55-bone của `nam_processed.glb` và `nu_processed.glb`:
1. Khắc phục triệt để lỗi đi lùi / chạy lùi:
   - Nhân vật nhìn hướng -Y trong Blender (+Z trong Godot).
   - Dùng đường cong dáng đi/chạy 4 pha chuẩn cơ sinh học người thật:
     * Pha 0.00 (Mid-Swing tiến về trước -Y): Gối co cao nhấc chân khỏi đất (+48° walk / +84° run), cổ chân nhấc mũi (-8°).
     * Pha 0.25 (Heel-Strike chạm đất trước -Y): Đùi vươn tối đa ra trước (-25° walk / -42° run), gối duỗi thẳng đón đất (+5° walk / +16° run).
     * Pha 0.50 (Mid-Stance trụ đẩy trên đất): Chân trụ vững dưới hông (+10° walk / +22° run) đạp đất về sau (+Y) đẩy người tiến tới.
     * Pha 0.75 (Toe-Off bật mũi chân sau +Y): Đùi duỗi sau (+20° walk / +34° run), cổ chân đạp mũi (+20° walk / +28° run).
2. Khắc phục triệt để khuỷu tay chụm / tay lóng ngóng:
   - Rest pose vốn là A-pose ~43°: giảm khép Arm ry xuống ±13° kèm xoay mở khuỷu ra ngoài (LeftArm rz=+16°, RightArm rz=-16°).
   - Không cộng dồn BASE_RELAXED lên các keyframe chiến đấu/thi triển để tay mở thoáng, cẳng tay và cổ tay xoay tự nhiên.
3. Tư thế ngồi tu luyện (`meditate`) kiết già sát mặt đất chuẩn 6 góc nhìn:
   - Hạ Hips sát đất (-0.77m), 2 gối mở rộng chạm sàn, 2 cẳng chân xếp bằng ngang gọn phía trước đan điền, 2 khuỷu tay mở thoáng và bàn tay đặt êm trên 2 đầu gối.
4. Giữ nguyên 100% nhóm 6 clip cưỡi thú & chiến đấu trên thú (`ride_beast*`, `ride_attack*`, `ride_cast*`).
r"""

import os
import math
import bpy
from mathutils import Euler, Vector

PROCESSED_DIR = r"d:\Games\game-3d\assets_3d\raw_meshy\processed"
FPS = 30


def clamp(v, lo, hi):
    return lo if v < lo else (hi if v > hi else v)


def smoothstep(t: float) -> float:
    t = clamp(t, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def ease_out_cubic(t: float) -> float:
    t = clamp(t, 0.0, 1.0)
    return 1.0 - pow(1.0 - t, 3.0)


def ease_in_out_sine(t: float) -> float:
    t = clamp(t, 0.0, 1.0)
    return 0.5 - 0.5 * math.cos(math.pi * t)


def eval_gait_4phase(u: float, p_swing: float, p_strike: float, p_stance: float, p_toeoff: float) -> float:
    r"""Nội suy tuần hoàn mượt Catmull-Rom qua 4 pha chuẩn cơ sinh học:
    u=0.00: Mid-Swing (nhấc gối đưa chân từ sau ra trước)
    u=0.25: Front Strike (chân vươn xa nhất phía trước, duỗi gối đáp đất)
    u=0.50: Mid-Stance (chân trụ thẳng dưới hông đạp đất về sau)
    u=0.75: Toe-Off (chân duỗi xa nhất phía sau, bật mũi chân)
    """
    pts = [p_swing, p_strike, p_stance, p_toeoff]
    x = (u % 1.0) * 4.0
    i = int(math.floor(x)) % 4
    f = x - math.floor(x)
    p0 = pts[(i - 1) % 4]
    p1 = pts[i]
    p2 = pts[(i + 1) % 4]
    p3 = pts[(i + 2) % 4]
    # Periodic Catmull-Rom spline (C1 continuous, passes through all 4 biomechanical landmarks!)
    f2 = f * f
    f3 = f2 * f
    return 0.5 * (
        (2.0 * p1)
        + (-p0 + p2) * f
        + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f2
        + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f3
    )


def lerp_dict(d0: dict, d1: dict, alpha: float) -> dict:
    keys = set(d0.keys()) | set(d1.keys())
    out = {}
    for k in keys:
        a = d0.get(k, (0.0, 0.0, 0.0))
        b = d1.get(k, (0.0, 0.0, 0.0))
        out[k] = (
            a[0] + (b[0] - a[0]) * alpha,
            a[1] + (b[1] - a[1]) * alpha,
            a[2] + (b[2] - a[2]) * alpha,
        )
    return out


def merge_pose(base: dict, over: dict) -> dict:
    out = dict(base)
    for k, v in over.items():
        if k in out:
            a = out[k]
            out[k] = (a[0] + v[0], a[1] + v[1], a[2] + v[2])
        else:
            out[k] = v
    return out


def set_pose(base: dict, over: dict) -> dict:
    r"""Ghi đè trực tiếp các bone trong `over` lên `base` (KHÔNG cộng dồn gây chụm khuỷu tay!)."""
    out = dict(base)
    out.update(over)
    return out


def eval_keyframe_track(keyframes, t_norm: float) -> dict:
    if t_norm <= keyframes[0][0]:
        return dict(keyframes[0][1])
    if t_norm >= keyframes[-1][0]:
        return dict(keyframes[-1][1])
    for i in range(len(keyframes) - 1):
        t0, p0, e0 = keyframes[i]
        t1, p1, _ = keyframes[i + 1]
        if t0 <= t_norm <= t1:
            u = (t_norm - t0) / max(1e-6, t1 - t0)
            if e0 == "smooth":
                u = smoothstep(u)
            elif e0 == "out":
                u = ease_out_cubic(u)
            elif e0 == "sine":
                u = ease_in_out_sine(u)
            return lerp_dict(p0, p1, u)
    return dict(keyframes[-1][1])


# ==============================================================================
# TƯ THẾ NGÓN TAY CHUẨN CƠ SINH HỌC (TAY PHẢI NẮM CÁN VŨ KHÍ, TAY TRÁI THẢ LỎNG TỰ NHIÊN)
# ==============================================================================
def relaxed_fingers_pose(right_grip: float = 0.96, left_grip: float = 0.36) -> dict:
    p = {}
    lg = clamp(left_grip, 0.0, 1.15)
    rg = clamp(right_grip, 0.0, 1.15)
    for fn, mult in [("Index", 0.94), ("Middle", 1.00), ("Ring", 1.06), ("Pinky", 1.12)]:
        for seg, s_m in [(1, 56.0), (2, 74.0), (3, 46.0)]:
            p[f"mixamorig:LeftHand{fn}{seg}"] = (0.0, +s_m * lg * mult, 0.0)
            p[f"mixamorig:RightHand{fn}{seg}"] = (0.0, -s_m * rg * mult, 0.0)
    p["mixamorig:LeftHandThumb1"] = (+14.0 * lg, +36.0 * lg, +24.0 * lg)
    p["mixamorig:LeftHandThumb2"] = (+12.0 * lg, +34.0 * lg, +10.0 * lg)
    p["mixamorig:LeftHandThumb3"] = (+8.0 * lg, +24.0 * lg, 0.0)
    p["mixamorig:RightHandThumb1"] = (+18.0 * rg, -42.0 * rg, -28.0 * rg)
    p["mixamorig:RightHandThumb2"] = (+16.0 * rg, -42.0 * rg, -12.0 * rg)
    p["mixamorig:RightHandThumb3"] = (+10.0 * rg, -28.0 * rg, 0.0)
    return p


# Tư thế đứng chuẩn võ hiệp khung "(  )": vai-khuỷu mở thoáng ngoài sườn, cổ tay thu nhẹ tự nhiên (không xòe chữ A, không ép khuỷu!),
# tay phải buông tự nhiên ngang hông để mũi kiếm chúc chếch xuống phía trước đầy khí chất kiếm khách!
STAND_BODY = {
    "mixamorig:LeftShoulder": (0.0, 2.0, 0.0),
    "mixamorig:RightShoulder": (0.0, -2.0, 0.0),
    "mixamorig:LeftArm": (4.0, 14.0, 8.0),
    "mixamorig:LeftForeArm": (-12.0, 16.0, -10.0),
    "mixamorig:LeftHand": (0.0, -4.0, 0.0),
    "mixamorig:RightArm": (6.0, -14.0, -8.0),
    "mixamorig:RightForeArm": (-10.0, -16.0, 10.0),
    "mixamorig:RightHand": (6.0, 4.0, 0.0),
    "mixamorig:LeftUpLeg": (-2.0, -4.0, 1.5),
    "mixamorig:LeftLeg": (4.0, 0.0, 0.0),
    "mixamorig:LeftFoot": (-2.0, 0.0, 0.0),
    "mixamorig:RightUpLeg": (-2.0, 4.0, -1.5),
    "mixamorig:RightLeg": (4.0, 0.0, 0.0),
    "mixamorig:RightFoot": (-2.0, 0.0, 0.0),
}
STAND_POSE = set_pose(relaxed_fingers_pose(0.96, 0.36), STAND_BODY)

# Giữ riêng BASE_RELAXED cũ chỉ để đảm bảo tương thích nếu hàm phụ nào cần
BASE_RELAXED = dict(STAND_POSE)


# ==============================================================================
# 1. ĐỨNG THỞ & DI CHUYỂN TIẾN CHUẨN CƠ SINH HỌC (IDLE / WALK / RUN / JUMP)
# ==============================================================================
def pose_idle(t: float):
    r"""Đứng thở ung dung Tiên Hiệp: vai-khuỷu mở thoáng tự nhiên, nhịp thở lồng ngực, liếc nhìn nhẹ nhàng.r"""
    br = math.sin(2.0 * math.pi * t * 2.0)
    br2 = math.sin(2.0 * math.pi * t * 2.0 - 0.5)
    look = math.sin(2.0 * math.pi * t)
    sway = math.sin(2.0 * math.pi * t + 0.4)
    p = set_pose(STAND_POSE, {
        "mixamorig:Hips": (0.9 * br, 1.0 * sway, 1.6 * sway),
        "mixamorig:Spine": (-1.1 * br, -0.7 * sway, -0.8 * sway),
        "mixamorig:Spine1": (-1.7 * br, -0.4 * sway, 1.4 * look),
        "mixamorig:Spine2": (-1.9 * br, 0.0, 2.2 * look),
        "mixamorig:LeftShoulder": (0.0, 2.0 - 1.5 * br, 0.0),
        "mixamorig:RightShoulder": (0.0, -2.0 + 1.5 * br, 0.0),
        "mixamorig:LeftArm": (4.0 + 1.6 * br2, 14.0 + 1.0 * br, 8.0 + 1.2 * sway),
        "mixamorig:LeftForeArm": (-12.0 - 1.8 * br2, 16.0, -10.0),
        "mixamorig:RightArm": (6.0 + 1.6 * br2, -14.0 - 1.0 * br, -8.0 - 1.2 * sway),
        "mixamorig:RightForeArm": (-10.0 - 1.8 * br2, -16.0, 10.0),
        "mixamorig:Neck": (1.2 * br, 0.8 * look, 3.8 * look),
        "mixamorig:Head": (-1.2 * br + 1.0 * math.sin(4.0 * math.pi * t), 1.4 * look, 8.0 * look),
        "mixamorig:LeftUpLeg": (-2.0, -4.0 - 0.7 * sway, 1.5),
        "mixamorig:LeftLeg": (4.0, 0.0, 0.0),
        "mixamorig:LeftFoot": (-2.0, 0.0, 0.0),
        "mixamorig:RightUpLeg": (-2.0, 4.0 - 0.7 * sway, -1.5),
        "mixamorig:RightLeg": (4.0, 0.0, 0.0),
        "mixamorig:RightFoot": (-2.0, 0.0, 0.0),
    })
    hips_off = (0.006 * sway, 0.0, -0.003 + 0.004 * br)
    return p, hips_off


def pose_walk(t: float):
    r"""Đi bộ TIẾN VỀ TRƯỚC (-Y Blender / +Z Godot) chuẩn 4 pha cơ sinh học:
    - Chân nhấc gối co cao khi vung TỪ SAU RA TRƯỚC, duỗi thẳng đón gót khi chạm đất phía trước, trụ thẳng khi miết đất về sau!
    - Khuỷu tay mở thoáng tự nhiên, tay đánh nhịp nhàng đối pha với chân.
    """
    u_l = t % 1.0
    u_r = (t + 0.5) % 1.0
    ph = 2.0 * math.pi * u_l
    s = math.sin(ph)   # +1 tại u=0.25 (chân trái vươn trước tối đa), -1 tại u=0.75 (chân trái đạp sau tối đa)
    c = math.cos(ph)   # +1 tại u=0.00 (chân trái co gối vung tới, chân phải trụ giữa), -1 tại u=0.50 (chân trái trụ giữa)

    # Quỹ đạo 4 pha chân tiến chuẩn xác (Mid-Swing -> Front Heel-Strike -> Mid-Stance -> Rear Toe-Off)
    l_hip = eval_gait_4phase(u_l, -8.0, -25.0, +2.0, +19.0)
    r_hip = eval_gait_4phase(u_r, -8.0, -25.0, +2.0, +19.0)
    l_knee = eval_gait_4phase(u_l, +48.0, +5.0, +9.0, +24.0)
    r_knee = eval_gait_4phase(u_r, +48.0, +5.0, +9.0, +24.0)
    l_ankle = eval_gait_4phase(u_l, -8.0, -12.0, -2.0, +18.0)
    r_ankle = eval_gait_4phase(u_r, -8.0, -12.0, -2.0, +18.0)

    # Tay trái đánh tự nhiên đối pha chân trái; tay phải cầm vũ khí đung đưa điềm đạm ngang hông chuẩn kiếm khách
    l_arm_x = 18.0 * s + 4.0
    l_fore_x = -12.0 - 12.0 * max(0.0, -s)
    r_arm_x = -10.0 * s + 6.0
    r_fore_x = -10.0 - 8.0 * max(0.0, s)

    p = set_pose(STAND_POSE, {
        "mixamorig:Hips": (2.5, -2.0 * c, -6.2 * s),
        "mixamorig:Spine": (1.8, 1.2 * c, 4.2 * s),
        "mixamorig:Spine1": (1.4, 0.8 * c, 4.2 * s),
        "mixamorig:Spine2": (1.0, 0.5 * c, 3.2 * s),
        "mixamorig:Neck": (-2.0, -0.5 * c, -3.0 * s),
        "mixamorig:Head": (-2.0, -0.4 * c, -3.4 * s),
        "mixamorig:LeftShoulder": (2.0 * s, 2.0, 1.5 * s),
        "mixamorig:RightShoulder": (-1.5 * s, -2.0, 1.5 * s),
        "mixamorig:LeftArm": (l_arm_x, 14.0, 8.0 - 4.0 * s),
        "mixamorig:LeftForeArm": (l_fore_x, 16.0, -10.0),
        "mixamorig:LeftHand": (0.0, -4.0, 0.0),
        "mixamorig:RightArm": (r_arm_x, -14.0, -8.0 - 3.0 * s),
        "mixamorig:RightForeArm": (r_fore_x, -16.0, 10.0),
        "mixamorig:RightHand": (6.0, 4.0, 0.0),
        "mixamorig:LeftUpLeg": (l_hip, -3.5, 1.5),
        "mixamorig:LeftLeg": (l_knee, 0.0, 0.0),
        "mixamorig:LeftFoot": (l_ankle, 0.0, 0.0),
        "mixamorig:RightUpLeg": (r_hip, 3.5, -1.5),
        "mixamorig:RightLeg": (r_knee, 0.0, 0.0),
        "mixamorig:RightFoot": (r_ankle, 0.0, 0.0),
    })
    # Trọng tâm cao nhất khi qua chân trụ thẳng (u=0.0, 0.5 -> cos(4*pi*t)=+1), hạ thấp khi bước mở hai chân (u=0.25, 0.75)
    dz = -0.014 + 0.013 * math.cos(4.0 * math.pi * u_l)
    dx = -0.014 * c   # u=0.5 (c=-1, chân trái trụ giữa) -> dồn trọng tâm nhẹ sang trái (+X)
    return p, (dx, 0.0, dz)


def pose_run(t: float):
    r"""Chạy TIẾN VỀ TRƯỚC (-Y Blender / +Z Godot) chuẩn võ hiệp Tiên Hiệp:
    - Pha vung chân tới (u=0.0): gối gập cao (+82°) rút gót gọn về trước.
    - Pha vươn đáp đất trước (u=0.25): đùi đưa mạnh ra trước (-41°), gối mở ra (+16°) vươn sải chân tiến tới.
    - Pha trụ nén (u=0.50): chân trụ dưới thân (+22°) hấp lực rồi đạp mạnh ra sau ở Toe-Off (u=0.75: đùi +33°, cổ chân +26°).
    - Tay trái đánh nhịp chạy khỏe khoắn mở khuỷu; tay phải giữ vũ khí thế hộ thân bên hông phải (không quạt kiếm dọc mặt!).
    """
    u_l = t % 1.0
    u_r = (t + 0.5) % 1.0
    ph = 2.0 * math.pi * u_l
    s = math.sin(ph)
    c = math.cos(ph)

    l_hip = eval_gait_4phase(u_l, -14.0, -41.0, +4.0, +33.0)
    r_hip = eval_gait_4phase(u_r, -14.0, -41.0, +4.0, +33.0)
    l_knee = eval_gait_4phase(u_l, +82.0, +16.0, +22.0, +46.0)
    r_knee = eval_gait_4phase(u_r, +82.0, +16.0, +22.0, +46.0)
    l_ankle = eval_gait_4phase(u_l, -10.0, -6.0, -8.0, +26.0)
    r_ankle = eval_gait_4phase(u_r, -10.0, -6.0, -8.0, +26.0)

    # Tay trái đánh võ thuật mở khuỷu; tay phải giữ thế mang kiếm/binh khí lao tới gọn đẹp bên hông phải
    l_arm_x = 36.0 * s - 6.0
    l_fore_x = -52.0 - 18.0 * max(0.0, -s)
    r_arm_x = -14.0 * s + 12.0
    r_fore_x = -28.0 - 8.0 * max(0.0, s)

    p = set_pose(STAND_POSE, {
        "mixamorig:Hips": (10.0, -2.8 * c, -10.0 * s),
        "mixamorig:Spine": (5.5, 1.6 * c, 6.5 * s),
        "mixamorig:Spine1": (4.2, 1.2 * c, 7.0 * s),
        "mixamorig:Spine2": (3.0, 0.8 * c, 5.0 * s),
        "mixamorig:Neck": (-7.5, -0.7 * c, -4.8 * s),
        "mixamorig:Head": (-9.0, -0.5 * c, -6.0 * s),
        "mixamorig:LeftShoulder": (3.5 * s, 2.5, 3.0 * s),
        "mixamorig:RightShoulder": (-2.0 * s, -2.5, 2.0 * s),
        "mixamorig:LeftArm": (l_arm_x, 13.0, 8.0 - 8.0 * max(0.0, -s)),
        "mixamorig:LeftForeArm": (l_fore_x, 16.0, -12.0),
        "mixamorig:LeftHand": (0.0, -4.0, 0.0),
        "mixamorig:RightArm": (r_arm_x, -12.0, -10.0),
        "mixamorig:RightForeArm": (r_fore_x, -14.0, 10.0),
        "mixamorig:RightHand": (8.0, 4.0, 0.0),
        "mixamorig:LeftUpLeg": (l_hip, -4.0, 1.5),
        "mixamorig:LeftLeg": (l_knee, 0.0, 0.0),
        "mixamorig:LeftFoot": (l_ankle, 0.0, 0.0),
        "mixamorig:RightUpLeg": (r_hip, 4.0, -1.5),
        "mixamorig:RightLeg": (r_knee, 0.0, 0.0),
        "mixamorig:RightFoot": (r_ankle, 0.0, 0.0),
    })
    # Trong chạy (run): thân BAY CAO NHẤT ở pha sải chân trên không (u=0.25, 0.75 -> -cos(4*pi*t)=+1) và NÉN THẤP ở pha trụ (u=0.0, 0.5)!
    dz = -0.038 - 0.025 * math.cos(4.0 * math.pi * u_l)
    dx = -0.015 * c
    return p, (dx, 0.0, dz)


def pose_jump(t: float):
    r"""Nhảy khinh công: nhún gối mở khuỷu lấy đà -> bật vọt trên không -> tiếp đất êm.r"""
    p_crouch = set_pose(STAND_BODY, {
        "mixamorig:Hips": (12, 0, 0), "mixamorig:Spine": (10, 0, 0),
        "mixamorig:LeftUpLeg": (-34, -6, 3), "mixamorig:LeftLeg": (58, 0, 0),
        "mixamorig:RightUpLeg": (-34, 6, -3), "mixamorig:RightLeg": (58, 0, 0),
        "mixamorig:LeftArm": (24, 10, 14), "mixamorig:LeftForeArm": (-36, 0, -8),
        "mixamorig:RightArm": (22, -10, -14), "mixamorig:RightForeArm": (-34, 0, 8),
    })
    p_apex = set_pose(STAND_BODY, {
        "mixamorig:Hips": (-4, 0, 6), "mixamorig:Spine": (-5, 0, -4), "mixamorig:Spine2": (-4, 0, -4),
        "mixamorig:LeftUpLeg": (-48, -8, 6), "mixamorig:LeftLeg": (74, 0, 0),
        "mixamorig:RightUpLeg": (14, 6, -3), "mixamorig:RightLeg": (28, 0, 0),
        "mixamorig:LeftArm": (-52, -4, 16), "mixamorig:LeftForeArm": (-42, 0, -10),
        "mixamorig:RightArm": (-28, 2, -14), "mixamorig:RightForeArm": (-32, 0, 8),
    })
    p_glide = set_pose(STAND_BODY, {
        "mixamorig:Hips": (4, 0, 2), "mixamorig:Spine": (4, 0, 0),
        "mixamorig:LeftUpLeg": (-32, -7, 4), "mixamorig:LeftLeg": (48, 0, 0),
        "mixamorig:RightUpLeg": (-14, 6, -3), "mixamorig:RightLeg": (32, 0, 0),
        "mixamorig:LeftArm": (-24, 4, 16), "mixamorig:LeftForeArm": (-32, 0, -8),
        "mixamorig:RightArm": (-18, -4, -16), "mixamorig:RightForeArm": (-30, 0, 8),
    })
    kfs = [
        (0.00, p_crouch, "out"),
        (0.24, p_apex, "sine"),
        (0.62, p_glide, "smooth"),
        (0.84, p_crouch, "smooth"),
        (1.00, STAND_BODY, "smooth"),
    ]
    z_pts = [(0.0, -0.13), (0.24, 0.08), (0.58, 0.04), (0.84, -0.12), (1.0, 0.0)]
    dz = 0.0
    for i in range(len(z_pts) - 1):
        if z_pts[i][0] <= t <= z_pts[i + 1][0]:
            u = smoothstep((t - z_pts[i][0]) / max(1e-5, z_pts[i + 1][0] - z_pts[i][0]))
            dz = z_pts[i][1] + (z_pts[i + 1][1] - z_pts[i][1]) * u
            break
    return set_pose(relaxed_fingers_pose(0.96, 0.38), eval_keyframe_track(kfs, t)), (0.0, 0.0, dz)


# ==============================================================================
# 2. TỌA THIỀN KIẾT GIÀ SÁT ĐẤT CHUẨN 6 GÓC NHÌN (MEDITATE)
# Kiểm chứng tọa độ thực tế trong Blender 5.2:
#   - Hips hạ sát mặt đất (hips_off.z = -0.77m -> Hips.z = 0.24m)
#   - Đầu gối mở rộng sát sàn: LKnee=(+0.334, -0.381, +0.072), RKnee=(-0.338, -0.365, +0.078)
#   - Cổ chân & bàn chân xếp bằng ngang gọn PHÍA TRƯỚC đan điền: LAnk=(+0.008, -0.269, +0.19), RAnk=(-0.015, -0.310, +0.15)
#   - Khuỷu tay mở thoáng (LElb=+0.249, RElb=-0.245), 2 cổ tay đặt êm đúng trên 2 đầu gối!
# ==============================================================================
def pose_meditate(t: float):
    br = math.sin(2.0 * math.pi * t)
    p = set_pose(relaxed_fingers_pose(0.32, 0.32), {
        "mixamorig:Hips": (-3.0 + 0.7 * br, 0.0, 0.0),
        "mixamorig:Spine": (2.5 - 1.0 * br, 0.0, 0.0),
        "mixamorig:Spine1": (1.5 - 1.2 * br, 0.0, 0.0),
        "mixamorig:Spine2": (1.0 - 1.2 * br, 0.0, 0.0),
        "mixamorig:Neck": (2.0 + 0.7 * br, 0.0, 0.0),
        "mixamorig:Head": (3.0 + 0.9 * br, 0.0, 0.0),
        "mixamorig:LeftShoulder": (1.0, 2.0 - 1.5 * br, 0.0),
        "mixamorig:RightShoulder": (1.0, -2.0 + 1.5 * br, 0.0),
        # Khuỷu tay mở thoáng tự nhiên, 2 bàn tay đặt ngay ngắn trên 2 đầu gối
        "mixamorig:LeftArm": (-21.0 + 1.2 * br, 8.0, -15.0),
        "mixamorig:LeftForeArm": (-25.0 - 1.5 * br, 23.0, 13.0),
        "mixamorig:LeftHand": (-12.0, -8.0, 0.0),
        "mixamorig:RightArm": (-21.0 + 1.2 * br, -8.0, 15.0),
        "mixamorig:RightForeArm": (-25.0 - 1.5 * br, -23.0, -13.0),
        "mixamorig:RightHand": (-12.0, 8.0, 0.0),
        # Chân kiết già xếp bằng ngang sát mặt đất (chân trái xếp trên, chân phải xếp dưới lệch nhẹ không xuyên nhau)
        "mixamorig:LeftUpLeg": (-94.0, 51.0, 32.0),
        "mixamorig:LeftLeg": (134.0, -30.0, 45.0),
        "mixamorig:LeftFoot": (14.0, 0.0, 0.0),
        "mixamorig:RightUpLeg": (-89.0, -49.0, -34.0),
        "mixamorig:RightLeg": (130.0, 28.0, -43.0),
        "mixamorig:RightFoot": (14.0, 0.0, 0.0),
    })
    return p, (0.0, 0.0, -0.77 + 0.008 * br)


# ==============================================================================
# 3. PHẢN ỨNG TRÚNG ĐÒN, NGÃ GỤC, KHAI KHOÁNG, HÁI DƯỢC & CHIẾN ĐẤU (MỞ KHUỶU TỰ NHIÊN)
# ==============================================================================
def pose_hit(t: float):
    p_recoil = set_pose(STAND_BODY, {
        "mixamorig:Hips": (-10, 0, -10), "mixamorig:Spine": (-12, -4, -8), "mixamorig:Spine2": (-15, -5, -8),
        "mixamorig:Neck": (-10, 0, 8), "mixamorig:Head": (-14, -6, 12),
        "mixamorig:LeftArm": (-28, 2, 18), "mixamorig:LeftForeArm": (-48, 0, -10),
        "mixamorig:RightArm": (18, -4, -14), "mixamorig:RightForeArm": (-34, 0, 8),
        "mixamorig:LeftUpLeg": (-12, -6, 3), "mixamorig:LeftLeg": (22, 0, 0),
        "mixamorig:RightUpLeg": (8, 6, -3), "mixamorig:RightLeg": (18, 0, 0),
    })
    kfs = [(0.00, STAND_BODY, "out"), (0.22, p_recoil, "smooth"), (1.00, STAND_BODY, "smooth")]
    dy = 0.07 * math.sin(math.pi * clamp(t / 0.55, 0.0, 1.0)) if t < 0.55 else 0.0
    return set_pose(relaxed_fingers_pose(0.96, 0.40), eval_keyframe_track(kfs, t)), (0.0, dy, -0.04 * math.sin(math.pi * t))


def pose_death(t: float):
    p_kneel = set_pose(STAND_BODY, {
        "mixamorig:Hips": (18, 0, -10), "mixamorig:Spine": (18, 0, -8), "mixamorig:Head": (24, 0, 12),
        "mixamorig:LeftUpLeg": (-44, -9, 4), "mixamorig:LeftLeg": (80, 0, 0),
        "mixamorig:RightUpLeg": (-40, 9, -4), "mixamorig:RightLeg": (76, 0, 0),
        "mixamorig:LeftArm": (-22, 8, 14), "mixamorig:RightArm": (-18, -8, -14),
        "mixamorig:LeftForeArm": (-42, 0, -8), "mixamorig:RightForeArm": (-42, 0, 8),
    })
    p_fall = set_pose(STAND_BODY, {
        "mixamorig:Hips": (-84, 8, -12), "mixamorig:Spine": (-6, 0, 0), "mixamorig:Spine2": (-4, 0, 0),
        "mixamorig:Head": (-14, 10, 18),
        "mixamorig:LeftUpLeg": (8, -12, 4), "mixamorig:LeftLeg": (18, 0, 0),
        "mixamorig:RightUpLeg": (10, 12, -4), "mixamorig:RightLeg": (14, 0, 0),
        "mixamorig:LeftArm": (10, -8, 12), "mixamorig:LeftForeArm": (-18, 0, -6),
        "mixamorig:RightArm": (14, 8, -12), "mixamorig:RightForeArm": (-16, 0, 6),
    })
    p_rest = set_pose(p_fall, {
        "mixamorig:Hips": (-88, 8, -14), "mixamorig:Head": (-10, 12, 22),
        "mixamorig:LeftUpLeg": (6, -14, 5), "mixamorig:LeftLeg": (12, 0, 0),
        "mixamorig:RightUpLeg": (8, 14, -5), "mixamorig:RightLeg": (10, 0, 0),
    })
    kfs = [(0.00, STAND_BODY, "smooth"), (0.32, p_kneel, "smooth"), (0.75, p_fall, "out"), (1.00, p_rest, "smooth")]
    z_pts = [(0.0, 0.0), (0.32, -0.26), (0.75, -0.76), (1.0, -0.78)]
    y_pts = [(0.0, 0.0), (0.32, 0.06), (0.75, 0.36), (1.0, 0.38)]
    dz, dy = 0.0, 0.0
    for i in range(len(z_pts) - 1):
        if z_pts[i][0] <= t <= z_pts[i + 1][0]:
            u = smoothstep((t - z_pts[i][0]) / max(1e-5, z_pts[i + 1][0] - z_pts[i][0]))
            dz = z_pts[i][1] + (z_pts[i + 1][1] - z_pts[i][1]) * u
            dy = y_pts[i][1] + (y_pts[i + 1][1] - y_pts[i][1]) * u
            break
    return set_pose(relaxed_fingers_pose(0.28, 0.25), eval_keyframe_track(kfs, t)), (0.0, dy, dz)


def pose_mine(t: float):
    p_raise = set_pose(STAND_BODY, {
        "mixamorig:Hips": (-8, 0, -12), "mixamorig:Spine": (-10, 0, -10), "mixamorig:Spine2": (-14, 0, -8),
        "mixamorig:RightShoulder": (0, 14, 0), "mixamorig:LeftShoulder": (0, -14, 0),
        "mixamorig:RightArm": (-116, 10, -12), "mixamorig:RightForeArm": (-38, 0, 8),
        "mixamorig:LeftArm": (-106, -10, 12), "mixamorig:LeftForeArm": (-42, 0, -8),
        "mixamorig:LeftUpLeg": (-14, -7, 3), "mixamorig:LeftLeg": (24, 0, 0),
        "mixamorig:RightUpLeg": (8, 7, -3), "mixamorig:RightLeg": (18, 0, 0),
    })
    p_strike = set_pose(STAND_BODY, {
        "mixamorig:Hips": (22, 0, 12), "mixamorig:Spine": (18, 0, 10), "mixamorig:Spine2": (16, 0, 8),
        "mixamorig:Head": (-14, 0, -10),
        "mixamorig:RightArm": (-38, -8, 12), "mixamorig:RightForeArm": (-24, 0, 8),
        "mixamorig:LeftArm": (-42, 8, -12), "mixamorig:LeftForeArm": (-28, 0, -8),
        "mixamorig:LeftUpLeg": (-30, -8, 4), "mixamorig:LeftLeg": (46, 0, 0),
        "mixamorig:RightUpLeg": (12, 8, -4), "mixamorig:RightLeg": (26, 0, 0),
    })
    kfs = [(0.00, STAND_BODY, "smooth"), (0.35, p_raise, "out"), (0.62, p_strike, "smooth"), (1.00, STAND_BODY, "smooth")]
    dz = -0.10 * math.sin(math.pi * clamp((t - 0.35) / 0.55, 0.0, 1.0)) if 0.35 < t < 0.90 else 0.0
    return set_pose(relaxed_fingers_pose(0.98, 0.85), eval_keyframe_track(kfs, t)), (0.0, 0.0, dz)


def pose_gather(t: float):
    p_reach = set_pose(STAND_BODY, {
        "mixamorig:Hips": (24, 0, -8), "mixamorig:Spine": (22, 0, 0), "mixamorig:Spine2": (16, 0, 0),
        "mixamorig:Head": (-16, 0, 6),
        "mixamorig:LeftUpLeg": (-50, -10, 8), "mixamorig:LeftLeg": (82, 0, 0),
        "mixamorig:RightUpLeg": (-22, 10, -8), "mixamorig:RightLeg": (64, 0, 0),
        "mixamorig:RightArm": (-60, -6, -8), "mixamorig:RightForeArm": (-26, 0, 8),
        "mixamorig:LeftArm": (-18, 10, 16), "mixamorig:LeftForeArm": (-34, 0, -10),
    })
    p_pick = set_pose(p_reach, {
        "mixamorig:Hips": (26, 0, -4), "mixamorig:Spine": (24, 0, 4),
        "mixamorig:RightArm": (-70, -8, -4), "mixamorig:RightForeArm": (-40, 0, 10),
    })
    kfs = [(0.00, STAND_BODY, "smooth"), (0.32, p_reach, "sine"), (0.66, p_pick, "smooth"), (1.00, STAND_BODY, "smooth")]
    dz = -0.26 * math.sin(math.pi * t)
    return set_pose(relaxed_fingers_pose(0.65, 0.38), eval_keyframe_track(kfs, t)), (0.0, 0.0, dz)


def pose_slash(t: float):
    r"""Chém kiếm võ thuật 3 pha: Khuỷu mở rộng thoáng, xoay hông-vai phóng khoáng, đường kiếm chéo sắc ngọt.r"""
    p_windup = set_pose(STAND_BODY, {
        "mixamorig:Hips": (6, 0, -24), "mixamorig:Spine": (4, 0, -18), "mixamorig:Spine1": (4, 0, -14), "mixamorig:Spine2": (4, 0, -12),
        "mixamorig:Neck": (-4, 0, 22), "mixamorig:Head": (-4, 0, 28),
        "mixamorig:RightShoulder": (-6, 10, -8),
        "mixamorig:RightArm": (-98, 12, -20), "mixamorig:RightForeArm": (-44, 8, 8), "mixamorig:RightHand": (-8, 0, 0),
        "mixamorig:LeftArm": (-26, 8, 22), "mixamorig:LeftForeArm": (-48, 0, -14),
        "mixamorig:LeftUpLeg": (-18, -7, 4), "mixamorig:LeftLeg": (28, 0, 0),
        "mixamorig:RightUpLeg": (14, 7, -4), "mixamorig:RightLeg": (22, 0, 0),
    })
    p_strike = set_pose(STAND_BODY, {
        "mixamorig:Hips": (10, 0, 26), "mixamorig:Spine": (6, 0, 18), "mixamorig:Spine1": (5, 0, 14), "mixamorig:Spine2": (4, 0, 12),
        "mixamorig:Neck": (-5, 0, -20), "mixamorig:Head": (-6, 0, -26),
        "mixamorig:RightShoulder": (4, 4, 14),
        "mixamorig:RightArm": (-58, -4, 34), "mixamorig:RightForeArm": (-16, -6, 10), "mixamorig:RightHand": (14, 4, 12),
        "mixamorig:LeftArm": (24, 6, 12), "mixamorig:LeftForeArm": (-36, 0, -10),
        "mixamorig:LeftUpLeg": (-26, -8, 6), "mixamorig:LeftLeg": (38, 0, 0),
        "mixamorig:RightUpLeg": (18, 8, -4), "mixamorig:RightLeg": (24, 0, 0),
    })
    p_follow = set_pose(STAND_BODY, {
        "mixamorig:Hips": (8, 0, 18), "mixamorig:Spine": (5, 0, 14), "mixamorig:Spine2": (4, 0, 10),
        "mixamorig:Head": (-6, 0, -20),
        "mixamorig:RightArm": (-38, -8, 26), "mixamorig:RightForeArm": (-20, 0, 8), "mixamorig:RightHand": (10, 4, 8),
        "mixamorig:LeftArm": (14, 8, 14), "mixamorig:LeftForeArm": (-30, 0, -10),
        "mixamorig:LeftUpLeg": (-18, -6, 4), "mixamorig:LeftLeg": (26, 0, 0),
        "mixamorig:RightUpLeg": (10, 6, -3), "mixamorig:RightLeg": (16, 0, 0),
    })
    kfs = [(0.00, STAND_BODY, "smooth"), (0.24, p_windup, "out"), (0.50, p_strike, "smooth"), (0.72, p_follow, "smooth"), (1.00, STAND_BODY, "smooth")]
    dz = -0.055 * math.sin(math.pi * clamp(t / 0.8, 0.0, 1.0)) if t < 0.8 else 0.0
    dy = -0.06 * math.sin(math.pi * clamp((t - 0.15) / 0.65, 0.0, 1.0)) if 0.15 < t < 0.80 else 0.0
    return set_pose(relaxed_fingers_pose(0.98, 0.42), eval_keyframe_track(kfs, t)), (0.0, dy, dz)


def pose_palm_push(t: float):
    r"""Đẩy chưởng linh lực: thu chưởng mở khuỷu hai bên sườn -> phát song chưởng dứt khoát về trước.r"""
    p_gather = set_pose(STAND_BODY, {
        "mixamorig:Hips": (6, 0, -16), "mixamorig:Spine": (-4, 0, -12), "mixamorig:Spine2": (-6, 0, -10),
        "mixamorig:Head": (4, 0, 20),
        "mixamorig:RightArm": (22, -6, -18), "mixamorig:RightForeArm": (-76, 10, 16), "mixamorig:RightHand": (-14, 0, 0),
        "mixamorig:LeftArm": (18, 6, 18), "mixamorig:LeftForeArm": (-74, -10, -16), "mixamorig:LeftHand": (-14, 0, 0),
        "mixamorig:LeftUpLeg": (-16, -7, 4), "mixamorig:LeftLeg": (28, 0, 0),
        "mixamorig:RightUpLeg": (10, 7, -4), "mixamorig:RightLeg": (24, 0, 0),
    })
    p_push = set_pose(STAND_BODY, {
        "mixamorig:Hips": (12, 0, 14), "mixamorig:Spine": (10, 0, 12), "mixamorig:Spine2": (8, 0, 10),
        "mixamorig:Head": (-10, 0, -18),
        "mixamorig:RightArm": (-82, -14, 24), "mixamorig:RightForeArm": (-14, -10, 8), "mixamorig:RightHand": (-34, 4, 0),
        "mixamorig:LeftArm": (-78, 14, -24), "mixamorig:LeftForeArm": (-16, 10, -8), "mixamorig:LeftHand": (-34, -4, 0),
        "mixamorig:LeftUpLeg": (-28, -8, 6), "mixamorig:LeftLeg": (40, 0, 0),
        "mixamorig:RightUpLeg": (18, 8, -5), "mixamorig:RightLeg": (20, 0, 0),
    })
    kfs = [(0.00, STAND_BODY, "smooth"), (0.28, p_gather, "out"), (0.54, p_push, "smooth"), (1.00, STAND_BODY, "smooth")]
    dz = -0.05 * math.sin(math.pi * t)
    dy = -0.07 * math.sin(math.pi * clamp((t - 0.2) / 0.65, 0.0, 1.0)) if 0.2 < t < 0.85 else 0.0
    return set_pose(relaxed_fingers_pose(0.88, 0.22), eval_keyframe_track(kfs, t)), (0.0, dy, dz)


def pose_sword_point(t: float):
    r"""Chỉ kiếm quyết điều khiển phi kiếm / trận ấn: khuỷu mở thanh thoát, tay phải vươn chỉ thẳng uy nghiêm.r"""
    p_prep = set_pose(STAND_BODY, {
        "mixamorig:Hips": (4, 0, 18), "mixamorig:Spine": (-4, 0, 12), "mixamorig:Spine2": (-4, 0, 10),
        "mixamorig:Head": (2, 0, -24),
        "mixamorig:RightArm": (-66, 8, 12), "mixamorig:RightForeArm": (-68, 0, 12),
        "mixamorig:LeftArm": (-38, 8, 24), "mixamorig:LeftForeArm": (-68, 12, -20),
        "mixamorig:LeftUpLeg": (-14, -7, 4), "mixamorig:LeftLeg": (24, 0, 0),
        "mixamorig:RightUpLeg": (12, 7, -4), "mixamorig:RightLeg": (18, 0, 0),
    })
    p_point = set_pose(STAND_BODY, {
        "mixamorig:Hips": (8, 0, -16), "mixamorig:Spine": (6, 0, -12), "mixamorig:Spine2": (6, 0, -10),
        "mixamorig:Head": (-6, 0, 20),
        "mixamorig:RightArm": (-88, -4, -4), "mixamorig:RightForeArm": (-10, 0, 4), "mixamorig:RightHand": (12, 4, 0),
        "mixamorig:LeftArm": (-36, 8, 24), "mixamorig:LeftForeArm": (-74, 14, -22),
        "mixamorig:LeftUpLeg": (-24, -8, 5), "mixamorig:LeftLeg": (34, 0, 0),
        "mixamorig:RightUpLeg": (16, 8, -4), "mixamorig:RightLeg": (18, 0, 0),
    })
    kfs = [(0.00, STAND_BODY, "smooth"), (0.25, p_prep, "out"), (0.54, p_point, "smooth"), (1.00, STAND_BODY, "smooth")]
    return set_pose(relaxed_fingers_pose(0.95, 0.30), eval_keyframe_track(kfs, t)), (0.0, -0.04 * math.sin(math.pi * t), -0.04 * math.sin(math.pi * t))


def pose_overhead_slam(t: float):
    r"""Phách Sơn Côn / Lôi Búa bổ trời: hai vai-khuỷu mở rộng nâng vũ khí cao quá đầu -> giáng mạnh xuống.r"""
    p_lift = set_pose(STAND_BODY, {
        "mixamorig:Hips": (-10, 0, -10), "mixamorig:Spine": (-12, 0, -8), "mixamorig:Spine2": (-14, 0, -6),
        "mixamorig:Head": (10, 0, 12),
        "mixamorig:RightShoulder": (0, 18, 0), "mixamorig:LeftShoulder": (0, -18, 0),
        "mixamorig:RightArm": (-124, 14, -12), "mixamorig:RightForeArm": (-30, 0, 8),
        "mixamorig:LeftArm": (-116, -14, 12), "mixamorig:LeftForeArm": (-34, 0, -8),
        "mixamorig:LeftUpLeg": (-18, -8, 4), "mixamorig:LeftLeg": (28, 0, 0),
        "mixamorig:RightUpLeg": (12, 8, -4), "mixamorig:RightLeg": (22, 0, 0),
    })
    p_slam = set_pose(STAND_BODY, {
        "mixamorig:Hips": (24, 0, 14), "mixamorig:Spine": (20, 0, 10), "mixamorig:Spine2": (16, 0, 8),
        "mixamorig:Head": (-16, 0, -14),
        "mixamorig:RightArm": (-42, -6, 14), "mixamorig:RightForeArm": (-18, 0, 8), "mixamorig:RightHand": (16, 4, 0),
        "mixamorig:LeftArm": (-44, 6, -14), "mixamorig:LeftForeArm": (-24, 0, -8),
        "mixamorig:LeftUpLeg": (-34, -9, 6), "mixamorig:LeftLeg": (52, 0, 0),
        "mixamorig:RightUpLeg": (16, 9, -5), "mixamorig:RightLeg": (28, 0, 0),
    })
    p_hold = set_pose(p_slam, {
        "mixamorig:Hips": (18, 0, 10), "mixamorig:Spine": (14, 0, 8),
        "mixamorig:LeftUpLeg": (-26, -7, 4), "mixamorig:LeftLeg": (40, 0, 0),
    })
    kfs = [(0.00, STAND_BODY, "smooth"), (0.32, p_lift, "out"), (0.56, p_slam, "smooth"), (0.76, p_hold, "smooth"), (1.00, STAND_BODY, "smooth")]
    dz = 0.03 * math.sin(math.pi * clamp(t / 0.35, 0.0, 1.0)) if t < 0.35 else -0.11 * math.sin(math.pi * clamp((t - 0.35) / 0.65, 0.0, 1.0))
    return set_pose(relaxed_fingers_pose(0.98, 0.72), eval_keyframe_track(kfs, t)), (0.0, -0.05 * math.sin(math.pi * t), dz)


def pose_spin_sweep(t: float):
    r"""Hoành Tảo Thiên Quân quét ngang 360°: khuỷu mở khoáng đạt, cánh tay vươn quét trọn vòng tròn.r"""
    p_coil = set_pose(STAND_BODY, {
        "mixamorig:Hips": (12, 0, -45), "mixamorig:Spine": (8, 0, -24), "mixamorig:Spine2": (6, 0, -18),
        "mixamorig:RightArm": (-58, 18, -28), "mixamorig:RightForeArm": (-28, 0, 8),
        "mixamorig:LeftArm": (-36, 10, 22), "mixamorig:LeftForeArm": (-46, 0, -12),
        "mixamorig:LeftUpLeg": (-26, -10, 6), "mixamorig:LeftLeg": (44, 0, 0),
        "mixamorig:RightUpLeg": (-22, 10, -6), "mixamorig:RightLeg": (40, 0, 0),
    })
    p_mid = set_pose(STAND_BODY, {
        "mixamorig:Hips": (14, 0, 120), "mixamorig:Spine": (10, 0, 30), "mixamorig:Spine2": (8, 0, 22),
        "mixamorig:RightArm": (-76, -6, 36), "mixamorig:RightForeArm": (-12, 0, 6), "mixamorig:RightHand": (12, 4, 8),
        "mixamorig:LeftArm": (-24, -10, 14), "mixamorig:LeftForeArm": (-36, 0, -10),
        "mixamorig:LeftUpLeg": (-28, -12, 8), "mixamorig:LeftLeg": (48, 0, 0),
        "mixamorig:RightUpLeg": (-20, 12, -8), "mixamorig:RightLeg": (38, 0, 0),
    })
    p_late = set_pose(STAND_BODY, {
        "mixamorig:Hips": (10, 0, 305), "mixamorig:Spine": (8, 0, 20), "mixamorig:Spine2": (6, 0, 16),
        "mixamorig:RightArm": (-60, -8, 26), "mixamorig:RightForeArm": (-18, 0, 8),
        "mixamorig:LeftArm": (-28, 8, 16), "mixamorig:LeftForeArm": (-40, 0, -10),
        "mixamorig:LeftUpLeg": (-22, -8, 5), "mixamorig:LeftLeg": (36, 0, 0),
        "mixamorig:RightUpLeg": (-18, 8, -5), "mixamorig:RightLeg": (30, 0, 0),
    })
    p_end = set_pose(STAND_BODY, {"mixamorig:Hips": (0, 0, 360)})
    kfs = [(0.00, STAND_BODY, "smooth"), (0.18, p_coil, "linear"), (0.45, p_mid, "linear"), (0.74, p_late, "out"), (1.00, p_end, "smooth")]
    dz = -0.09 * math.sin(math.pi * t)
    return set_pose(relaxed_fingers_pose(0.98, 0.45), eval_keyframe_track(kfs, t)), (0.0, 0.0, dz)


def pose_power_up_buff(t: float):
    r"""Gồng hộ thể Kim Cang / Tụ Linh: thu ấn mở khuỷu trước ngực -> bung rộng hai tay tỏa linh áp.r"""
    p_charge = set_pose(STAND_BODY, {
        "mixamorig:Hips": (14, 0, 0), "mixamorig:Spine": (12, 0, 0), "mixamorig:Spine2": (10, 0, 0), "mixamorig:Head": (12, 0, 0),
        "mixamorig:LeftArm": (-42, 8, 24), "mixamorig:LeftForeArm": (-76, 12, -20),
        "mixamorig:RightArm": (-42, -8, -24), "mixamorig:RightForeArm": (-76, -12, 20),
        "mixamorig:LeftUpLeg": (-28, -10, 8), "mixamorig:LeftLeg": (48, 0, 0),
        "mixamorig:RightUpLeg": (-28, 10, -8), "mixamorig:RightLeg": (48, 0, 0),
    })
    p_burst = set_pose(STAND_BODY, {
        "mixamorig:Hips": (-8, 0, 0), "mixamorig:Spine": (-12, 0, 0), "mixamorig:Spine2": (-15, 0, 0), "mixamorig:Head": (-16, 0, 0),
        "mixamorig:LeftShoulder": (0, -8, 0), "mixamorig:RightShoulder": (0, 8, 0),
        "mixamorig:LeftArm": (12, -16, 12), "mixamorig:LeftForeArm": (-38, 0, -10),
        "mixamorig:RightArm": (12, 16, -12), "mixamorig:RightForeArm": (-38, 0, 10),
        "mixamorig:LeftUpLeg": (-18, -14, 10), "mixamorig:LeftLeg": (32, 0, 0),
        "mixamorig:RightUpLeg": (-18, 14, -10), "mixamorig:RightLeg": (32, 0, 0),
    })
    kfs = [(0.00, STAND_BODY, "smooth"), (0.28, p_charge, "out"), (0.56, p_burst, "sine"), (0.78, p_burst, "smooth"), (1.00, STAND_BODY, "smooth")]
    dz = -0.10 * math.sin(math.pi * clamp(t / 0.45, 0.0, 1.0)) if t < 0.45 else -0.04 * (1.0 - (t - 0.45) / 0.55)
    return set_pose(relaxed_fingers_pose(0.92, 0.45), eval_keyframe_track(kfs, t)), (0.0, 0.0, dz)


def pose_savage_charge(t: float):
    r"""Man Hoang Xung Kích: hạ thấp vai lao mạnh VỀ TRƯỚC (-Y), khuỷu mở khỏe khoắn.r"""
    p_coil = set_pose(STAND_BODY, {
        "mixamorig:Hips": (22, 0, -20), "mixamorig:Spine": (18, 0, -12), "mixamorig:Spine2": (14, 0, -10),
        "mixamorig:Head": (-20, 0, 24),
        "mixamorig:LeftArm": (-44, 8, 22), "mixamorig:LeftForeArm": (-72, 10, -18),
        "mixamorig:RightArm": (28, -8, -14), "mixamorig:RightForeArm": (-44, 0, 10),
        "mixamorig:LeftUpLeg": (-36, -8, 5), "mixamorig:LeftLeg": (60, 0, 0),
        "mixamorig:RightUpLeg": (22, 8, -4), "mixamorig:RightLeg": (34, 0, 0),
    })
    p_ram = set_pose(STAND_BODY, {
        "mixamorig:Hips": (26, 0, 22), "mixamorig:Spine": (20, 0, 16), "mixamorig:Spine2": (16, 0, 14),
        "mixamorig:Head": (-24, 0, -22),
        "mixamorig:LeftArm": (-68, 6, 16), "mixamorig:LeftForeArm": (-64, 8, -16),
        "mixamorig:RightArm": (36, 4, -12), "mixamorig:RightForeArm": (-38, 0, 10),
        "mixamorig:LeftUpLeg": (-42, -9, 6), "mixamorig:LeftLeg": (58, 0, 0),
        "mixamorig:RightUpLeg": (32, 9, -5), "mixamorig:RightLeg": (38, 0, 0),
    })
    kfs = [(0.00, STAND_BODY, "smooth"), (0.24, p_coil, "out"), (0.58, p_ram, "smooth"), (1.00, STAND_BODY, "smooth")]
    dz = -0.14 * math.sin(math.pi * t)
    dy = -0.14 * math.sin(math.pi * t)
    return set_pose(relaxed_fingers_pose(0.98, 0.72), eval_keyframe_track(kfs, t)), (0.0, dy, dz)


def pose_sky_summon_ult(t: float):
    r"""Đại Chiêu triệu hồi thiên kiếm / thiên lôi: giương vũ khí chỉ thiên mở rộng vai-khuỷu -> giáng chiêu uy chấn.r"""
    p_sky1 = set_pose(STAND_BODY, {
        "mixamorig:Hips": (-6, 0, -10), "mixamorig:Spine": (-10, 0, -8), "mixamorig:Spine2": (-12, 0, -6),
        "mixamorig:Head": (-16, 0, 8),
        "mixamorig:RightShoulder": (0, 18, 0), "mixamorig:LeftShoulder": (0, -14, 0),
        "mixamorig:RightArm": (-124, 14, -10), "mixamorig:RightForeArm": (-18, 0, 6),
        "mixamorig:LeftArm": (-98, -14, 10), "mixamorig:LeftForeArm": (-28, 0, -8),
        "mixamorig:LeftUpLeg": (-14, -9, 5), "mixamorig:LeftLeg": (24, 0, 0),
        "mixamorig:RightUpLeg": (10, 9, -4), "mixamorig:RightLeg": (18, 0, 0),
    })
    p_sky2 = set_pose(p_sky1, {
        "mixamorig:RightArm": (-128, 12, -8), "mixamorig:RightForeArm": (-14, 0, 6),
        "mixamorig:LeftArm": (-40, 8, 24), "mixamorig:LeftForeArm": (-72, 12, -20),
    })
    p_cast = set_pose(STAND_BODY, {
        "mixamorig:Hips": (16, 0, 18), "mixamorig:Spine": (14, 0, 14), "mixamorig:Spine2": (12, 0, 12),
        "mixamorig:Head": (-14, 0, -16),
        "mixamorig:RightArm": (-62, -6, 18), "mixamorig:RightForeArm": (-16, 0, 8), "mixamorig:RightHand": (12, 4, 6),
        "mixamorig:LeftArm": (18, 8, 12), "mixamorig:LeftForeArm": (-38, 0, -10),
        "mixamorig:LeftUpLeg": (-26, -8, 5), "mixamorig:LeftLeg": (38, 0, 0),
        "mixamorig:RightUpLeg": (14, 8, -4), "mixamorig:RightLeg": (22, 0, 0),
    })
    kfs = [(0.00, STAND_BODY, "smooth"), (0.28, p_sky1, "sine"), (0.56, p_sky2, "out"), (0.76, p_cast, "smooth"), (1.00, STAND_BODY, "smooth")]
    dz = 0.03 * math.sin(math.pi * clamp(t / 0.55, 0.0, 1.0)) if t < 0.55 else -0.06 * math.sin(math.pi * clamp((t - 0.55) / 0.45, 0.0, 1.0))
    return set_pose(relaxed_fingers_pose(0.96, 0.35), eval_keyframe_track(kfs, t)), (0.0, 0.0, dz)


def pose_fly_cloud(t: float):
    r"""Đằng Vân / Ngự Kiếm phi hành: khuỷu mở thanh thoát tiên phong, tay trái chắp nhẹ sau lưng, tay phải cầm kiếm ung dung.r"""
    sw = math.sin(2.0 * math.pi * t)
    br = math.sin(4.0 * math.pi * t)
    p = set_pose(relaxed_fingers_pose(0.96, 0.35), {
        "mixamorig:Hips": (4.5 + 1.2 * sw, 1.6 * sw, 12.0),
        "mixamorig:Spine": (-2.8 - 1.0 * br, -0.8 * sw, -5.0),
        "mixamorig:Spine1": (-2.8 - 1.2 * br, 0.0, -4.0),
        "mixamorig:Spine2": (-2.8 - 1.2 * br, 0.0, -3.0),
        "mixamorig:Neck": (2.0, 0.0, 2.0),
        "mixamorig:Head": (-3.5 + 1.2 * sw, 1.2 * sw, -4.0 + 2.5 * sw),
        "mixamorig:LeftShoulder": (2.0, 2.0, 0.0),
        "mixamorig:RightShoulder": (0.0, -3.0, 0.0),
        # Tay trái chắp sau lưng tự nhiên (khuỷu mở nhẹ ra ngoài, cẳng tay gập ngang thắt lưng sau)
        "mixamorig:LeftArm": (26.0 + 1.5 * sw, 14.0, -18.0),
        "mixamorig:LeftForeArm": (-52.0, -16.0, 26.0),
        # Tay phải giữ vũ khí mở khuỷu thoáng bên sườn phải
        "mixamorig:RightArm": (-16.0 + 2.0 * br, -11.0, -14.0),
        "mixamorig:RightForeArm": (-32.0 - 2.0 * br, 0.0, 10.0),
        "mixamorig:RightHand": (6.0, 4.0, 0.0),
        "mixamorig:LeftUpLeg": (-12.0, -9.0, 4.0),
        "mixamorig:LeftLeg": (18.0, 0.0, 0.0),
        "mixamorig:LeftFoot": (-6.0, 0.0, 0.0),
        "mixamorig:RightUpLeg": (8.0, 9.0, -4.0),
        "mixamorig:RightLeg": (14.0, 0.0, 0.0),
        "mixamorig:RightFoot": (-10.0, 0.0, 0.0),
    })
    return p, (0.0, 0.0, 0.024 * sw)


# ==============================================================================
# 4. NHÓM 6 CLIP CƯỠI THÚ & CHIẾN ĐẤU TRÊN THÚ — GIỮ NGUYÊN 100% NHƯ YÊU CẦU!
# ==============================================================================
def _ride_legs(is_wide: bool, bounce: float) -> dict:
    ry_open = 14.0 if is_wide else 9.0
    rz_open = 26.0 if is_wide else 18.0
    hip_pitch = -58.0 if is_wide else -54.0
    knee = 64.0 if is_wide else 60.0
    return {
        "mixamorig:LeftUpLeg": (hip_pitch + 2.0 * bounce, -ry_open, rz_open),
        "mixamorig:LeftLeg": (knee - 2.0 * bounce, 4.0, -6.0),
        "mixamorig:LeftFoot": (10.0, 0.0, 0.0),
        "mixamorig:RightUpLeg": (hip_pitch + 2.0 * bounce, ry_open, -rz_open),
        "mixamorig:RightLeg": (knee - 2.0 * bounce, -4.0, 6.0),
        "mixamorig:RightFoot": (10.0, 0.0, 0.0),
    }


def pose_ride_beast(t: float, is_wide: bool = False):
    ph = 2.0 * math.pi * t
    b = math.sin(ph)
    sw = math.sin(ph * 0.5)
    p = merge_pose(relaxed_fingers_pose(0.96, 0.78), _ride_legs(is_wide, b))
    p = merge_pose(p, {
        "mixamorig:Hips": (4.0 + 2.0 * b, 1.4 * sw, 0.0),
        "mixamorig:Spine": (3.0 - 1.4 * b, -0.9 * sw, 0.0),
        "mixamorig:Spine1": (2.0 - 1.2 * b, 0.0, 0.0),
        "mixamorig:Spine2": (1.5 - 1.0 * b, 0.0, 0.0),
        "mixamorig:Head": (-4.5 + 1.4 * b, 0.0, 3.5 * sw),
        "mixamorig:LeftArm": (-42.0 + 2.5 * b, 18.0, -12.0),
        "mixamorig:LeftForeArm": (-42.0 - 2.5 * b, 0.0, -10.0),
        "mixamorig:RightArm": (-18.0 + 2.2 * b, -24.0, 8.0),
        "mixamorig:RightForeArm": (-36.0 - 2.0 * b, 0.0, 0.0),
    })
    return p, (0.0, 0.0, 0.014 * b)


def pose_ride_attack(t: float, is_wide: bool = False):
    base_legs = _ride_legs(is_wide, 0.0)
    kfs = [
        (0.00, {"mixamorig:Hips": (4, 0, 0), "mixamorig:LeftArm": (-42, 18, -12), "mixamorig:LeftForeArm": (-42, 0, -10), "mixamorig:RightArm": (-18, -24, 8), "mixamorig:RightForeArm": (-36, 0, 0)}, "smooth"),
        (0.26, {"mixamorig:Hips": (4, 0, -16), "mixamorig:Spine": (2, 0, -18), "mixamorig:Spine2": (2, 0, -16), "mixamorig:Head": (-4, 0, 24), "mixamorig:LeftArm": (-40, 20, -14), "mixamorig:LeftForeArm": (-46, 0, -10), "mixamorig:RightArm": (-108, 24, -24), "mixamorig:RightForeArm": (-42, 0, 0)}, "out"),
        (0.55, {"mixamorig:Hips": (10, 0, 18), "mixamorig:Spine": (8, 0, 18), "mixamorig:Spine2": (6, 0, 16), "mixamorig:Head": (-8, 0, -26), "mixamorig:LeftArm": (-38, 18, -12), "mixamorig:LeftForeArm": (-42, 0, -10), "mixamorig:RightArm": (-52, -24, 44), "mixamorig:RightForeArm": (-16, 0, 10)}, "smooth"),
        (1.00, {"mixamorig:Hips": (4, 0, 0), "mixamorig:LeftArm": (-42, 18, -12), "mixamorig:LeftForeArm": (-42, 0, -10), "mixamorig:RightArm": (-18, -24, 8), "mixamorig:RightForeArm": (-36, 0, 0)}, "smooth"),
    ]
    p = merge_pose(relaxed_fingers_pose(1.00, 0.78), base_legs)
    p = merge_pose(p, eval_keyframe_track(kfs, t))
    return p, (0.0, 0.0, 0.0)


def pose_ride_cast(t: float, is_wide: bool = False):
    base_legs = _ride_legs(is_wide, 0.0)
    kfs = [
        (0.00, {"mixamorig:Hips": (4, 0, 0), "mixamorig:LeftArm": (-42, 18, -12), "mixamorig:LeftForeArm": (-42, 0, -10), "mixamorig:RightArm": (-18, -24, 8), "mixamorig:RightForeArm": (-36, 0, 0)}, "smooth"),
        (0.28, {"mixamorig:Hips": (2, 0, 12), "mixamorig:Spine": (-6, 0, 10), "mixamorig:Spine2": (-8, 0, 10), "mixamorig:Head": (-6, 0, -18), "mixamorig:LeftArm": (-46, 20, -16), "mixamorig:LeftForeArm": (-54, 0, -12), "mixamorig:RightArm": (-116, 12, 12), "mixamorig:RightForeArm": (-56, 0, 0)}, "out"),
        (0.56, {"mixamorig:Hips": (8, 0, -12), "mixamorig:Spine": (6, 0, -10), "mixamorig:Spine2": (6, 0, -10), "mixamorig:Head": (-6, 0, 16), "mixamorig:LeftArm": (-44, 18, -14), "mixamorig:LeftForeArm": (-44, 0, -10), "mixamorig:RightArm": (-90, -10, 6), "mixamorig:RightForeArm": (-12, 0, 0), "mixamorig:RightHand": (-24, 0, 0)}, "smooth"),
        (1.00, {"mixamorig:Hips": (4, 0, 0), "mixamorig:LeftArm": (-42, 18, -12), "mixamorig:LeftForeArm": (-42, 0, -10), "mixamorig:RightArm": (-18, -24, 8), "mixamorig:RightForeArm": (-36, 0, 0)}, "smooth"),
    ]
    p = merge_pose(relaxed_fingers_pose(0.92, 0.78), base_legs)
    p = merge_pose(p, eval_keyframe_track(kfs, t))
    return p, (0.0, 0.0, 0.0)


ANIM_SPECS = [
    ("idle",             4.00, True,  pose_idle),
    ("walk",             1.07, True,  pose_walk),
    ("run",              0.67, True,  pose_run),
    ("jump",             0.87, False, pose_jump),
    ("meditate",         3.20, True,  pose_meditate),
    ("hit",              0.50, False, pose_hit),
    ("death",            1.33, False, pose_death),
    ("mine",             0.93, False, pose_mine),
    ("gather",           1.20, False, pose_gather),
    ("slash",            0.67, False, pose_slash),
    ("palm_push",        0.60, False, pose_palm_push),
    ("sword_point",      0.60, False, pose_sword_point),
    ("overhead_slam",    0.77, False, pose_overhead_slam),
    ("spin_sweep",       0.70, False, pose_spin_sweep),
    ("power_up_buff",    0.83, False, pose_power_up_buff),
    ("savage_charge",    0.63, False, pose_savage_charge),
    ("sky_summon_ult",   0.97, False, pose_sky_summon_ult),
    ("fly_cloud",        2.40, True,  pose_fly_cloud),
    ("ride_beast",       1.40, True,  lambda t: pose_ride_beast(t, False)),
    ("ride_beast_wide",  1.40, True,  lambda t: pose_ride_beast(t, True)),
    ("ride_attack",      0.57, False, lambda t: pose_ride_attack(t, False)),
    ("ride_attack_wide", 0.57, False, lambda t: pose_ride_attack(t, True)),
    ("ride_cast",        0.63, False, lambda t: pose_ride_cast(t, False)),
    ("ride_cast_wide",   0.63, False, lambda t: pose_ride_cast(t, True)),
]


def bake_all_anims_for_model(src_glb: str, dst_glb: str):
    print(f"\n==============================================================")
    print(f"BAKING 24 UNIFIED ANIMS (V3): {os.path.basename(src_glb)} -> {os.path.basename(dst_glb)}")
    print(f"==============================================================")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=src_glb)

    arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
    mesh = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]

    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)
    if arm.animation_data:
        arm.animation_data_clear()
    arm.animation_data_create()

    rest_rot = {}
    rest_rot_inv = {}
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        r3 = (arm.matrix_world @ pb.bone.matrix_local).to_3x3()
        rest_rot[pb.name] = r3
        rest_rot_inv[pb.name] = r3.inverted()

    all_animated_bones = [pb.name for pb in arm.pose.bones if not pb.name.endswith("_End")]

    for anim_name, dur_sec, is_loop, eval_fn in ANIM_SPECS:
        n_frames = max(8, int(round(dur_sec * FPS)))
        action = bpy.data.actions.new(name=anim_name)
        arm.animation_data.action = action

        for pb in arm.pose.bones:
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
            pb.scale = (1.0, 1.0, 1.0)

        prev_q = {}
        sample_frames = list(range(0, n_frames, 2))
        if sample_frames[-1] != n_frames:
            sample_frames.append(n_frames)

        for fr in sample_frames:
            t_norm = float(fr) / float(n_frames)
            if is_loop and fr == n_frames:
                t_norm = 0.0
            rot_dict, hips_off = eval_fn(t_norm)

            for bname in all_animated_bones:
                pb = arm.pose.bones.get(bname)
                if pb is None:
                    continue
                deg = rot_dict.get(bname, (0.0, 0.0, 0.0))
                r_delta = Euler([math.radians(a) for a in deg], "XYZ").to_matrix()
                r_local = rest_rot_inv[bname] @ r_delta @ rest_rot[bname]
                q = r_local.to_quaternion().normalized()
                if bname in prev_q and prev_q[bname].dot(q) < 0.0:
                    q = -q
                prev_q[bname] = q.copy()
                pb.rotation_quaternion = q
                pb.keyframe_insert(data_path="rotation_quaternion", frame=fr)

                if bname == "mixamorig:Hips":
                    loc_local = rest_rot_inv[bname] @ Vector(hips_off)
                    pb.location = loc_local
                    pb.keyframe_insert(data_path="location", frame=fr)

        track = arm.animation_data.nla_tracks.new()
        track.name = anim_name
        strip = track.strips.new(anim_name, 0, action)
        strip.action_frame_start = 0
        strip.action_frame_end = n_frames
        arm.animation_data.action = None

    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm

    bpy.ops.export_scene.gltf(
        filepath=dst_glb,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_skins=True,
        export_all_influences=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_nla_strips_merged_animation_name="",
        export_optimize_animation_size=True,
        export_force_sampling=True,
        export_frame_step=2,
    )
    print(f"  [EXPORTED] {dst_glb} ({os.path.getsize(dst_glb)/1024/1024:.2f} MB) — 24 unified clips!")


def main():
    bake_all_anims_for_model(
        os.path.join(PROCESSED_DIR, "nam_processed.glb"),
        os.path.join(PROCESSED_DIR, "nam_unified.glb"),
    )
    bake_all_anims_for_model(
        os.path.join(PROCESSED_DIR, "nu_processed.glb"),
        os.path.join(PROCESSED_DIR, "nu_unified.glb"),
    )
    print("\n[V3 COMPLETE] Built forward-gait, open-elbow, ground-lotus 24-clip library for Nam & Nu.")


if __name__ == "__main__":
    main()
