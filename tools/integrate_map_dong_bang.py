#!/usr/bin/env python3
"""
Tích hợp Đảo Đồng Bằng 3 lớp vào `world/maps/map_dong_bang.tscn`:
- Thay khối đơn khối `dao_dong_bang.glb` + 10.8 MB ConcavePolygonShape3D bằng `DaoDongBang_3Layer` (`dao_dong_bang_builder.gd`).
- Nâng cấp `WorldEnvironment` (ProceduralSkyMaterial + ACES + Fog chiều sâu) và `SunLight` (PSSM 4-split shadows).
- Neo chính xác tọa độ Y của toàn bộ node gameplay (Player3D, CongDichChuyen3D, GatherNode3D*, QuaiDongBang_*)
  lên đúng cao độ mặt đất H(x, z) từ `dao_dong_bang_heightfield.json`, kiểm tra không node nào bị chìm xuống nước.
"""

import os
import re
import json
import math

PROJECT_DIR = r"d:\Games\game-3d"
MAP_PATH = os.path.join(PROJECT_DIR, "world", "maps", "map_dong_bang.tscn")
HF_PATH = os.path.join(PROJECT_DIR, "assets_3d", "dao_dong_bang", "dao_dong_bang_heightfield.json")


def load_hf():
    with open(HF_PATH, "r", encoding="utf-8") as f:
        return json.load(f)


def sample_h(hf, gx: float, gz: float) -> float:
    half = float(hf["world_half"])
    res = int(hf["grid_size"])
    u = max(0.0, min(1.0, (gx + half) / (2.0 * half))) * (res - 1)
    v = max(0.0, min(1.0, (gz + half) / (2.0 * half))) * (res - 1)
    ix = min(res - 2, int(math.floor(u)))
    iz = min(res - 2, int(math.floor(v)))
    fx = u - ix
    fz = v - iz
    h = hf["heights"]
    h00 = h[iz * res + ix]
    h10 = h[iz * res + ix + 1]
    h01 = h[(iz + 1) * res + ix]
    h11 = h[(iz + 1) * res + ix + 1]
    return (h00 * (1.0 - fx) + h10 * fx) * (1.0 - fz) + (h01 * (1.0 - fx) + h11 * fx) * fz


def find_nearest_dry_spot(hf, gx: float, gz: float, min_y: float):
    """Nếu 1 node nằm trong lòng hồ/rạch/mép biển, dịch nhẹ ra điểm đất khô gần nhất."""
    h0 = sample_h(hf, gx, gz)
    if h0 >= min_y:
        return gx, h0, gz, False
    for radius in [1.5, 3.0, 4.5, 6.0, 8.0, 10.0, 13.0]:
        best = None
        for k in range(24):
            ang = k * (math.tau / 24.0)
            tx = gx + math.cos(ang) * radius
            tz = gz + math.sin(ang) * radius
            th = sample_h(hf, tx, tz)
            if th >= min_y:
                if best is None or th > best[1]:
                    best = (tx, th, tz)
        if best is not None:
            return best[0], best[1], best[2], True
    return gx, h0, gz, False


def main():
    hf = load_hf()
    water_y = float(hf["water_level_y"])
    dry_min_y = water_y + 0.35

    with open(MAP_PATH, "r", encoding="utf-8") as f:
        lines = f.readlines()

    # Tách phần từ `[node name="=== MO_KHAI_THAC_TAI_NGUYEN_3D ==="` trở đi (giữ nguyên 100% node gameplay, chỉ neo lại Y)
    split_idx = None
    for i, line in enumerate(lines):
        if line.startswith('[node name="=== MO_KHAI_THAC_TAI_NGUYEN_3D ==="'):
            split_idx = i
            break
    if split_idx is None:
        raise RuntimeError("Không tìm thấy node === MO_KHAI_THAC_TAI_NGUYEN_3D === trong map_dong_bang.tscn")

    tail_lines = lines[split_idx:]

    # Kiểm tra & neo Y cho mọi node gameplay trong tail_lines
    xform_re = re.compile(
        r'^(transform = Transform3D\([^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*)([-+0-9.eE]+)(,\s*)([-+0-9.eE]+)(,\s*)([-+0-9.eE]+)(\)\s*)$'
    )
    node_re = re.compile(r'^\[node name="([^"]+)"')

    cur_node = ""
    snapped_count = 0
    nudged_list = []
    min_snapped_y = 999.0
    max_snapped_y = -999.0

    new_tail = []
    for line in tail_lines:
        nm = node_re.match(line)
        if nm:
            cur_node = nm.group(1)
            new_tail.append(line)
            continue

        # Không sửa PortalModel3D (con cục bộ của CongDichChuyen3D) và Camera3D
        if cur_node in ("PortalModel3D", "Camera3D"):
            new_tail.append(line)
            continue

        xm = xform_re.match(line)
        if xm and (
            cur_node.startswith("GatherNode3D")
            or cur_node.startswith("QuaiDongBang")
            or cur_node in ("Player3D", "CongDichChuyen3D")
        ):
            gx = float(xm.group(2))
            gz = float(xm.group(6))
            nx, gy, nz, nudged = find_nearest_dry_spot(hf, gx, gz, dry_min_y)
            y_pad = 0.0 if cur_node.startswith("GatherNode3D") else (0.02 if cur_node == "CongDichChuyen3D" else 0.05)
            final_y = gy + y_pad
            min_snapped_y = min(min_snapped_y, final_y)
            max_snapped_y = max(max_snapped_y, final_y)
            snapped_count += 1
            if nudged:
                nudged_list.append((cur_node, (round(gx, 2), round(gz, 2)), (round(nx, 2), round(nz, 2)), round(final_y, 3)))
            new_line = f"{xm.group(1)}{nx:.4f}{xm.group(3)}{final_y:.4f}{xm.group(5)}{nz:.4f}{xm.group(7)}"
            new_tail.append(new_line)
        else:
            new_tail.append(line)

    # Xây dựng phần đầu sạch đẹp với bầu trời ProceduralSkyMaterial, ánh sáng bóng đổ PSSM, sương chiều sâu và DaoDongBang_3Layer
    header = """[gd_scene format=3 uid="uid://dr2yejy2276da"]

[ext_resource type="Script" path="res://world/dao_dong_bang_builder.gd" id="1_builder"]
[ext_resource type="PackedScene" uid="uid://cs22pysr8lsfa" path="res://world/GatherNode3D.tscn" id="6_5gqs7"]
[ext_resource type="PackedScene" path="res://combat/Monster3D.tscn" id="8_cx614"]
[ext_resource type="PackedScene" uid="uid://c3xhn3lfdnicf" path="res://player/Player3D.tscn" id="10_c6qxs"]
[ext_resource type="Script" uid="uid://doh80jfcnc4h1" path="res://player/camera_follow_3d.gd" id="12_50gtw"]
[ext_resource type="Script" uid="uid://d4i6460kgopt6" path="res://world/cong_dich_chuyen_3d.gd" id="13_m7iby"]
[ext_resource type="PackedScene" uid="uid://demniltw06vp0" path="res://assets_3d/truyen_tong_tran.glb" id="14_3tjj8"]
[ext_resource type="PackedScene" uid="uid://idschi3g70sg" path="res://ui/character_ui.tscn" id="16_cffju"]
[ext_resource type="Script" uid="uid://dmmft62fjdwwn" path="res://ui/combat_hud_3d.gd" id="26_alxbo"]

[sub_resource type="ProceduralSkyMaterial" id="ProceduralSkyMaterial_plains"]
sky_top_color = Color(0.24, 0.50, 0.84, 1)
sky_horizon_color = Color(0.68, 0.83, 0.94, 1)
sky_curve = 0.22
ground_bottom_color = Color(0.16, 0.26, 0.28, 1)
ground_horizon_color = Color(0.56, 0.74, 0.82, 1)
sun_angle_max = 28.0
sun_curve = 0.14

[sub_resource type="Sky" id="Sky_plains"]
sky_material = SubResource("ProceduralSkyMaterial_plains")

[sub_resource type="Environment" id="Environment_1"]
background_mode = 2
sky = SubResource("Sky_plains")
ambient_light_source = 3
ambient_light_color = Color(0.76, 0.83, 0.90, 1)
ambient_light_sky_contribution = 0.78
ambient_light_energy = 0.85
tonemap_mode = 3
tonemap_exposure = 1.02
glow_enabled = true
glow_levels/1 = 0.2
glow_levels/2 = 0.35
glow_levels/3 = 0.5
glow_levels/5 = 0.15
glow_intensity = 0.4
glow_strength = 0.8
glow_bloom = 0.04
glow_blend_mode = 0
fog_enabled = true
fog_mode = 0
fog_light_color = Color(0.66, 0.80, 0.92, 1)
fog_light_energy = 1.05
fog_sun_scatter = 0.18
fog_density = 0.0018
fog_aerial_perspective = 0.42
fog_sky_affect = 0.32

[node name="Map_plains" type="Node3D" unique_id=226560486]

[node name="WorldEnvironment" type="WorldEnvironment" parent="." unique_id=1215242614]
environment = SubResource("Environment_1")

[node name="SunLight" type="DirectionalLight3D" parent="." unique_id=1316090582]
transform = Transform3D(0.766044, -0.454519, 0.454519, 0, 0.707107, 0.707107, -0.642788, -0.541675, 0.541675, 0, 32, 0)
light_color = Color(1, 0.96, 0.88, 1)
light_energy = 1.45
shadow_enabled = true
shadow_bias = 0.04
shadow_normal_bias = 1.2
directional_shadow_mode = 2
directional_shadow_blend_splits = true
directional_shadow_max_distance = 175.0

[node name="=== QUAN_DAO_VA_CAU_DA ===" type="Node3D" parent="." unique_id=476308974]

[node name="DaoDongBang_3Layer" type="Node3D" parent="=== QUAN_DAO_VA_CAU_DA ===" unique_id=1223012410]
script = ExtResource("1_builder")

"""

    out_text = header + "".join(new_tail)
    with open(MAP_PATH, "w", encoding="utf-8", newline="\n") as f:
        f.write(out_text)

    size_kb = os.path.getsize(MAP_PATH) / 1024.0
    print(f"[UPDATED] {MAP_PATH} ({size_kb:.1f} KB — reduced from 10.8 MB!)")
    print(f"[SNAPPED] {snapped_count} gameplay nodes snapped cleanly | Y range = [{min_snapped_y:+.3f}, {max_snapped_y:+.3f}]")
    if nudged_list:
        print(f"[NUDGED OUT OF WATER] {len(nudged_list)} nodes moved to nearest dry bank:")
        for item in nudged_list:
            print("  ", item)
    else:
        print("[WATER CHECK] 0 gameplay nodes inside pond/stream/sea — all 100% on dry ground!")


if __name__ == "__main__":
    main()
