#!/usr/bin/env python3
r"""
Sinh Heightfield chuẩn (257x257) & bộ Texture PBR (2048x2048 địa hình + 512x512 công trình/cây tiên)
cho Đảo Thành Chính Mới (Tông Môn Tiên Thành Tam Giới):
- Quảng trường chính: (0, 0), Y = 0.00 m, R = 21 m
- Đỉnh Đại Điện Chưởng Môn (CAO NHẤT ĐẢO): (0, -48), Y = +6.50 m, R = 19 m + bậc thang lớn nối từ Z = -20..-34
- Khu Ngồi Tu Luyện yên tĩnh: (-42, +30), Y = +0.20 m, cạnh Ao Liên Trì (-48, +12)
- Khu Độ Kiếp thoáng đãng: (+42, +30), Y = +1.80 m, cạnh Ao Ngọc Bích (+48, +12)
- Vành đai Tường Thành tuần đạo: R = 74 m, nền phẳng đều Y = 0.00 m quanh đảo
- Mực nước thống nhất: Y = -1.20 m
"""

import os
import json
import math
import numpy as np
import cv2
from PIL import Image

PROJ = r"d:\Games\game-3d"
OUT_DIR = os.path.join(PROJ, "assets_3d", "tien_thanh")
TEX_DIR = os.path.join(OUT_DIR, "textures")
os.makedirs(TEX_DIR, exist_ok=True)

WORLD_HALF = 118.0
WATER_LEVEL_Y = -1.20
WALL_RADIUS = 74.0

PLAZA_CENTER = (0.0, 0.0)
PLAZA_RADIUS = 20.5

SUMMIT_CENTER = (0.0, -49.0)
SUMMIT_RADIUS = 17.5
SUMMIT_Y = 6.50

MEDITATE_CENTER = (-42.0, 30.0)
MEDITATE_RADIUS = 12.5
MEDITATE_Y = 0.25

TRIBULATION_CENTER = (42.0, 30.0)
TRIBULATION_RADIUS = 13.5
TRIBULATION_Y = 1.80

POND_WEST = (-47.0, 11.0, 12.5, 9.5)
POND_EAST = (47.0, 11.0, 12.5, 9.5)

# 4 Ao hồ nhỏ cảnh quan trên dải đất tròn vòng ngoài tường thành (R ~ 86 m)
OUTER_PONDS = [
    (-61.0, -61.0, 7.2, 5.8),
    (61.0, -61.0, 7.2, 5.8),
    (-61.0, 61.0, 7.2, 5.8),
    (61.0, 61.0, 7.2, 5.8),
]

STONE_ROADS = [
    [(0.0, 0.0), (0.0, -48.0)],               # Trục Thần Đạo lên Đại Điện Chưởng Môn
    [(0.0, 0.0), (-36.0, -14.0)],             # Cánh Tây: Đan Dược Điện
    [(0.0, 0.0), (-36.0, 4.0)],               # Cánh Tây: Thần Binh Các
    [(0.0, 0.0), (-24.0, -30.0)],             # Tàng Kinh Các
    [(0.0, 0.0), (36.0, -14.0)],              # Cánh Đông: Trận Pháp Đài
    [(0.0, 0.0), (36.0, 4.0)],                # Cánh Đông: Phường Thị
    [(0.0, 0.0), (24.0, -30.0)],              # Đấu Giá Các
    [(0.0, 0.0), (-20.0, 40.0)],              # Sảnh Treo Thưởng
    [(0.0, 0.0), (22.0, 40.0)],               # Lôi Đài Arena
    [(0.0, 0.0), (-22.0, 18.0), (-42.0, 30.0)],  # Tới Khu Ngồi Tu Luyện
    [(0.0, 0.0), (22.0, 18.0), (42.0, 30.0)],    # Tới Khu Độ Kiếp
    [(0.0, 0.0), (0.0, 68.0)],                # Nam Môn
    # Đường nối ra 4 cầu thang lên đường tuần đạo tường thành (4 góc NE/NW/SE/SW tại R=64)
    [(-24.0, -30.0), (-45.0, -45.0)],
    [(24.0, -30.0), (45.0, -45.0)],
    [(-42.0, 30.0), (-46.0, 46.0)],
    [(42.0, 30.0), (46.0, 46.0)],
]


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / np.maximum(1e-6, e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def value_noise_2d(x, z, freq, seed=0):
    rng = np.random.RandomState(seed)
    p = rng.permutation(256).astype(np.int32)
    p = np.concatenate([p, p])
    xf = x * freq
    zf = z * freq
    xi = np.floor(xf).astype(np.int32) & 255
    zi = np.floor(zf).astype(np.int32) & 255
    tx = xf - np.floor(xf)
    tz = zf - np.floor(zf)
    u = tx * tx * (3.0 - 2.0 * tx)
    v = tz * tz * (3.0 - 2.0 * tz)
    aa = p[p[xi] + zi] / 255.0
    ba = p[p[xi + 1] + zi] / 255.0
    ab = p[p[xi] + zi + 1] / 255.0
    bb = p[p[xi + 1] + zi + 1] / 255.0
    return ((aa * (1 - u) + ba * u) * (1 - v) + (ab * (1 - u) + bb * u) * v).astype(np.float32)


def fbm_2d(x, z, base_freq, octaves=4, seed=10):
    val = np.zeros_like(x, dtype=np.float32)
    amp = 0.5
    norm = 0.0
    freq = base_freq
    for i in range(octaves):
        val += amp * value_noise_2d(x, z, freq, seed + i * 31)
        norm += amp
        amp *= 0.5
        freq *= 2.05
    return val / max(1e-6, norm)


def dist_to_segment(px, pz, ax, az, bx, bz):
    vx, vz = bx - ax, bz - az
    l2 = vx * vx + vz * vz
    if l2 < 1e-8:
        return np.sqrt((px - ax) ** 2 + (pz - az) ** 2)
    t = np.clip(((px - ax) * vx + (pz - az) * vz) / l2, 0.0, 1.0)
    return np.sqrt((px - (ax + t * vx)) ** 2 + (pz - (az + t * vz)) ** 2)


def evaluate_tien_thanh(x, z):
    r = np.sqrt(x * x + z * z)
    ang = np.arctan2(z, x)
    # Đường bờ đảo BO TRÒN hoàn hảo (R ~ 96 m — bao ngoài tường thành R=74 m là dải vườn tròn rộng ~20 m ven biển!)
    coast_wob = (fbm_2d(x, z, 0.024, 3, seed=7) - 0.5) * 4.5 + np.cos(ang * 8.0) * 1.1
    coast_r = 96.5 + coast_wob

    # Nền mặt bằng chính êm ái tại Y = 0.00 m + gợn nhẹ dải vườn ngoài tường
    gentle = (fbm_2d(x, z, 0.032, 3, seed=19) - 0.5) * 0.42 * smoothstep(26.0, 68.0, r)
    # Giữ phẳng hoàn hảo tại vành tường thành R ∈ [66..79] để tường thành & 4 cầu thang neo chuẩn Y=0.00!
    wall_ring_flat = smoothstep(62.0, 67.0, r) * (1.0 - smoothstep(78.0, 82.0, r))
    h = gentle * (1.0 - wall_ring_flat)

    # 1. ĐỈNH CAO ĐẠI ĐIỆN CHƯỞNG MÔN (North Peak: Z = -49, Y = +6.50 m — CAO NHẤT TOÀN ĐẢO!)
    ds = np.sqrt((x - SUMMIT_CENTER[0]) ** 2 + (z - SUMMIT_CENTER[1]) ** 2)
    summit_flat = 1.0 - smoothstep(SUMMIT_RADIUS - 0.5, SUMMIT_RADIUS + 6.5, ds)
    summit_mask = 1.0 - smoothstep(SUMMIT_RADIUS - 0.6, SUMMIT_RADIUS + 0.5, ds)
    h = np.where(summit_flat > 0.001, np.maximum(h, SUMMIT_Y * summit_flat), h)

    # Dốc bậc thang lớn nối thông suốt từ Quảng Trường (Z = -19, Y = 0.0) lên Đỉnh Đại Điện (Z = -33, Y = +6.50)
    ramp_t = np.clip((-19.0 - z) / 14.0, 0.0, 1.0)
    ramp_w = (1.0 - smoothstep(4.8, 7.6, np.abs(x))) * (1.0 - smoothstep(-19.5, -17.5, z)) * smoothstep(-35.0, -32.5, z)
    ramp_h = ramp_t * SUMMIT_Y
    h = h * (1.0 - ramp_w) + np.maximum(h, ramp_h) * ramp_w

    # 2. KHU ĐỘ KIẾP THOÁNG ĐÃNG (+42, +30, Y = +1.80 m)
    dt = np.sqrt((x - TRIBULATION_CENTER[0]) ** 2 + (z - TRIBULATION_CENTER[1]) ** 2)
    trib_flat = 1.0 - smoothstep(TRIBULATION_RADIUS - 1.0, TRIBULATION_RADIUS + 5.5, dt)
    trib_mask = 1.0 - smoothstep(TRIBULATION_RADIUS - 0.6, TRIBULATION_RADIUS + 0.5, dt)
    h = h * (1.0 - trib_flat) + TRIBULATION_Y * trib_flat

    # 3. KHU NGỒI TU LUYỆN YÊN TĨNH (-42, +30, Y = +0.25 m)
    dm = np.sqrt((x - MEDITATE_CENTER[0]) ** 2 + (z - MEDITATE_CENTER[1]) ** 2)
    med_flat = 1.0 - smoothstep(MEDITATE_RADIUS - 0.5, MEDITATE_RADIUS + 4.5, dm)
    med_mask = 1.0 - smoothstep(MEDITATE_RADIUS - 0.6, MEDITATE_RADIUS + 0.5, dm)
    h = h * (1.0 - med_flat) + MEDITATE_Y * med_flat

    # 4. 2 AO HỒ NỘI THÀNH + 4 AO HỒ CẢNH QUAN VÒNG NGOÀI TƯỜNG THÀNH (đáy -2.25 m < mực nước -1.20 m)
    pond_carve = np.zeros_like(x, dtype=np.float32)
    pwob = (fbm_2d(x, z, 0.08, 3, seed=71) - 0.5) * 0.22
    for cx, cz, rx, rz in [POND_WEST, POND_EAST] + OUTER_PONDS:
        pd = np.sqrt(((x - cx) / rx) ** 2 + ((z - cz) / rz) ** 2) + pwob
        pc = 1.0 - smoothstep(0.62, 1.15, pd)
        pond_carve = np.maximum(pond_carve, pc)
    h = h * (1.0 - pond_carve) + (-2.25) * pond_carve

    # 5. BỜ DỐC TRÒN BAO NGOÀI ĐẢO XUỐNG BIỂN (-3.45 m) — áp dụng SAU cùng để bo tròn sạch 100%, không còn góc vuông!
    drop = smoothstep(coast_r - 5.5, coast_r + 6.5, r)
    h = h * (1.0 - drop) + (-3.45) * drop

    # 5. QUẢNG TRƯỜNG CHÍNH (0, 0, phẳng tuyệt đối Y = 0.00 m!)
    dp = np.sqrt(x * x + z * z)
    plaza_mask = 1.0 - smoothstep(PLAZA_RADIUS - 0.5, PLAZA_RADIUS + 0.5, dp)
    plaza_flat = 1.0 - smoothstep(PLAZA_RADIUS, PLAZA_RADIUS + 5.0, dp)
    h = h * (1.0 - plaza_flat) + 0.00 * plaza_flat

    # 6. ĐƯỜNG GẠCH ĐÁ KẾT NỐI TOÀN ĐẢO (nét & mịn)
    road_dist = np.full_like(x, 999.0, dtype=np.float32)
    for poly in STONE_ROADS:
        for i in range(len(poly) - 1):
            d_s = dist_to_segment(x, z, poly[i][0], poly[i][1], poly[i + 1][0], poly[i + 1][1])
            road_dist = np.minimum(road_dist, d_s)
    # Thêm vòng đường nội thành nối thông các Điện/Các quanh R = 36, vành chân tường trong R = 65.5 & đường dạo vòng ngoài R = 82.0!
    ring_inner = np.abs(r - 36.0)
    ring_wall = np.abs(r - 65.5)
    ring_outer = np.abs(r - 82.0)
    road_dist = np.minimum(road_dist, np.minimum(ring_inner, np.minimum(ring_wall, ring_outer)))
    # Đường nối qua Nam Môn ra tới đường dạo vòng ngoài
    south_ext = dist_to_segment(x, z, 0.0, 64.0, 0.0, 91.0)
    road_dist = np.minimum(road_dist, south_ext)
    road_mask = (1.0 - smoothstep(2.4, 3.5, road_dist)) * (1.0 - smoothstep(0.12, 0.40, pond_carve)) * (1.0 - drop)

    # Bảo đảm sân nền dưới 8 công trình phẳng tuyệt đối Y = 0.00 m
    hall_spots = [
        (-34.0, -14.0), (-36.0, 4.0), (-24.0, -30.0),
        (34.0, -14.0),  (36.0, 4.0),  (24.0, -30.0),
        (-20.0, 40.0),  (22.0, 40.0),
    ]
    for hx0, hz0 in hall_spots:
        dh = np.sqrt((x - hx0) ** 2 + (z - hz0) ** 2)
        hf = 1.0 - smoothstep(8.5, 12.5, dh)
        h = h * (1.0 - hf) + 0.00 * hf

    # Khóa lại đỉnh Đại Điện phẳng Y = +6.50 m
    h = h * (1.0 - summit_mask) + SUMMIT_Y * summit_mask

    stone_zone = np.clip(np.maximum.reduce([plaza_mask, summit_mask, trib_mask, med_mask, road_mask]), 0.0, 1.0)
    return h.astype(np.float32), stone_zone.astype(np.float32), pond_carve.astype(np.float32), plaza_mask.astype(np.float32)


def height_to_normal_map(h_field, strength=0.85):
    gx = cv2.Sobel(h_field.astype(np.float32), cv2.CV_32F, 1, 0, ksize=3) * strength
    gy = cv2.Sobel(h_field.astype(np.float32), cv2.CV_32F, 0, 1, ksize=3) * strength
    nx, ny, nz = -gx, -gy, np.ones_like(gx)
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    out = np.zeros((h_field.shape[0], h_field.shape[1], 3), dtype=np.uint8)
    out[:, :, 0] = np.clip((nx * inv_l * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 1] = np.clip((ny * inv_l * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 2] = np.clip((nz * inv_l * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    return out


def save_pbr(prefix, albedo, bump, rough, ao, normal_strength=0.85):
    Image.fromarray(np.clip(albedo * 255.0, 0, 255).astype(np.uint8), mode="RGB").save(os.path.join(TEX_DIR, f"{prefix}_albedo.png"), optimize=True)
    Image.fromarray(height_to_normal_map(bump, normal_strength), mode="RGB").save(os.path.join(TEX_DIR, f"{prefix}_normal.png"), optimize=True)
    orm = np.zeros((albedo.shape[0], albedo.shape[1], 3), dtype=np.uint8)
    orm[:, :, 0] = np.clip(ao * 255.0, 0, 255).astype(np.uint8)
    orm[:, :, 1] = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(orm, mode="RGB").save(os.path.join(TEX_DIR, f"{prefix}_orm.png"), optimize=True)
    print(f"  [PBR] Saved {prefix}_{{albedo,normal,orm}}.png ({albedo.shape[1]}x{albedo.shape[0]})")


def build_terrain_pbr():
    print("=== 1. Building Tien Thanh Heightfield (257x257) & 2048x2048 PBR ===")
    N = 257
    lin = np.linspace(-WORLD_HALF, WORLD_HALF, N, dtype=np.float32)
    gx, gz = np.meshgrid(lin, lin)
    hg, sg, pg, _ = evaluate_tien_thanh(gx, gz)

    hf = {
        "world_half": WORLD_HALF,
        "grid_size": N,
        "water_level_y": WATER_LEVEL_Y,
        "wall_radius": WALL_RADIUS,
        "plaza_center": list(PLAZA_CENTER),
        "summit_center": list(SUMMIT_CENTER),
        "summit_y": SUMMIT_Y,
        "meditate_center": list(MEDITATE_CENTER),
        "tribulation_center": list(TRIBULATION_CENTER),
        "heights": np.round(hg.flatten(), 4).tolist(),
        "stone_mask": np.round(sg.flatten(), 3).tolist(),
    }
    hf_p = os.path.join(OUT_DIR, "tien_thanh_heightfield.json")
    with open(hf_p, "w", encoding="utf-8") as f:
        json.dump(hf, f)
    print(f"  [HEIGHTFIELD] {hf_p} | min_y={hg.min():.2f}m max_y={hg.max():.2f}m water={WATER_LEVEL_Y:.2f}m")

    S = 2048
    lin_hi = np.linspace(-WORLD_HALF, WORLD_HALF, S, dtype=np.float32)
    hx, hz = np.meshgrid(lin_hi, lin_hi)
    h, stone_m, pond_m, plaza_m = evaluate_tien_thanh(hx, hz)

    step = (2.0 * WORLD_HALF) / (S - 1)
    dhdx = cv2.Sobel(h, cv2.CV_32F, 1, 0, ksize=3) / (8.0 * step)
    dhdz = cv2.Sobel(h, cv2.CV_32F, 0, 1, ksize=3) / (8.0 * step)
    slope = np.sqrt(dhdx * dhdx + dhdz * dhdz)

    n_macro = fbm_2d(hx, hz, 0.035, 4, seed=401)
    n_mid = fbm_2d(hx, hz, 0.16, 3, seed=402)
    n_fine = fbm_2d(hx, hz, 0.65, 3, seed=403)

    # Cỏ vườn tiên cung xanh ngọc dịu tự nhiên (lì, không nhựa)
    g1 = np.array([0.16, 0.28, 0.12], dtype=np.float32)
    g2 = np.array([0.27, 0.40, 0.18], dtype=np.float32)
    t_g = smoothstep(0.28, 0.72, n_macro)[:, :, None]
    lawn_col = (g1 * (1 - t_g) + g2 * t_g) * (0.90 + 0.18 * n_fine[:, :, None])
    lawn_bump = n_mid * 0.15 + n_fine * 0.45
    lawn_rough = 0.90 + (n_fine - 0.5) * 0.06

    # Nền lát đá cẩm thạch / sa thạch tiên cung (rãnh khử răng cưa smoothstep)
    gx_tile = np.abs(((hx / 1.4) % 1.0) - 0.5) * 2.0
    gz_tile = np.abs(((hz / 1.4) % 1.0) - 0.5) * 2.0
    seam_grid = np.maximum(smoothstep(0.90, 0.98, gx_tile), smoothstep(0.90, 0.98, gz_tile))
    slab_v = value_noise_2d(np.floor(hx / 1.4), np.floor(hz / 1.4), 1.0, seed=409)
    stone_col = np.array([0.66, 0.65, 0.60], dtype=np.float32) * (0.90 + 0.16 * slab_v[:, :, None])
    stone_col = stone_col * (1.0 - seam_grid[:, :, None] * 0.32) * (0.94 + 0.12 * n_fine[:, :, None])
    stone_bump = (1.0 - seam_grid * 0.35) * (0.72 + 0.28 * n_fine)
    stone_rough = 0.74 + seam_grid * 0.16 + (n_fine - 0.5) * 0.08

    # Đá vách taluy / kè bậc đỉnh Đại Điện
    rk_col = np.array([0.42, 0.41, 0.38], dtype=np.float32) * (0.85 + 0.28 * n_fine[:, :, None])
    rk_bump = n_mid * 0.40 + n_fine * 0.45
    rk_rough = 0.80 + (n_fine - 0.5) * 0.10

    # Đáy ao & bờ kè ẩm
    wet_m = 1.0 - smoothstep(WATER_LEVEL_Y - 0.10, WATER_LEVEL_Y + 0.50, h)
    bed_col = np.array([0.22, 0.28, 0.23], dtype=np.float32) * (0.86 + 0.24 * n_fine[:, :, None])

    col = lawn_col.copy()
    bump = lawn_bump.copy()
    rough = lawn_rough.copy()

    w_st = stone_m[:, :, None]
    col = col * (1 - w_st) + stone_col * w_st
    bump = bump * (1 - stone_m) + stone_bump * stone_m
    rough = rough * (1 - stone_m) + stone_rough * stone_m

    rk_w = smoothstep(0.28, 0.55, slope) * (1.0 - plaza_m)
    col = col * (1 - rk_w[:, :, None]) + rk_col * rk_w[:, :, None]
    bump = bump * (1 - rk_w) + rk_bump * rk_w
    rough = rough * (1 - rk_w) + rk_rough * rk_w

    col = col * (1 - wet_m[:, :, None]) + bed_col * wet_m[:, :, None]
    rough = rough * (1 - wet_m) + 0.42 * wet_m

    ao = np.clip(1.0 - slope * 0.25 - seam_grid * stone_m * 0.20 - wet_m * 0.18, 0.48, 1.0)
    save_pbr("tien_thanh", col, bump, rough, ao, normal_strength=0.80)


def build_prop_textures():
    print("=== 2. Building Wall, Pavilion & Fairy Tree PBR Textures (512x512) ===")
    S = 512
    u = np.linspace(0, 1, S, dtype=np.float32)
    gx, gy = np.meshgrid(u, u)

    # 1. Tường thành đá trắng xám cổ thành (ashlar masonry)
    row = np.floor(gy * 8.0)
    col_u = ((gx * 4.0 + (row % 2) * 0.5) % 1.0)
    row_v = ((gy * 8.0) % 1.0)
    seam = np.maximum(1.0 - smoothstep(0.03, 0.07, np.minimum(col_u, 1 - col_u)),
                      1.0 - smoothstep(0.04, 0.09, np.minimum(row_v, 1 - row_v)))
    nf = fbm_2d(gx, gy, 18.0, 4, seed=501)
    bv = value_noise_2d(np.floor(gx * 4.0 + (row % 2) * 0.5), row, 1.0, seed=502)
    wall_c = np.array([0.62, 0.61, 0.57], dtype=np.float32) * (0.86 + 0.22 * bv[:, :, None]) * (0.90 + 0.18 * nf[:, :, None])
    wall_c *= (1.0 - seam[:, :, None] * 0.42)
    save_pbr("wall_stone", wall_c, (1.0 - seam * 0.65) * (0.7 + 0.3 * nf), 0.76 + seam * 0.14, 1.0 - seam * 0.30, normal_strength=1.8)

    # 2. Mái ngói lưu ly xanh lam-vàng & cột gỗ đỏ đình ngắm cảnh
    tile_x = np.abs(((gx * 16.0) % 1.0) - 0.5) * 2.0
    tile_y = np.abs(((gy * 10.0) % 1.0) - 0.5) * 2.0
    ridge = smoothstep(0.75, 0.96, tile_x)
    roof_c = np.array([0.16, 0.38, 0.44], dtype=np.float32) * (0.86 + 0.22 * (1.0 - ridge[:, :, None])) * (0.92 + 0.14 * nf[:, :, None])
    save_pbr("pavilion_roof", roof_c, (1.0 - ridge * 0.6) * (0.7 + 0.3 * tile_y), 0.58 + ridge * 0.16, 1.0 - ridge * 0.22, normal_strength=1.8)

    # 3. Hoa đào tiên / lá ngọc cây cổ thụ tiên cảnh
    nf2 = fbm_2d(gx, gy, 14.0, 4, seed=511)
    blossom_c = np.array([0.86, 0.52, 0.64], dtype=np.float32) * (0.75 + 0.35 * nf2[:, :, None])
    blossom_c += np.array([0.12, 0.20, 0.08], dtype=np.float32) * smoothstep(0.55, 0.85, nf2)[:, :, None]
    save_pbr("fairy_blossom", np.clip(blossom_c, 0, 1), nf2, 0.78 + (nf2 - 0.5) * 0.10, 0.75 + 0.25 * nf2, normal_strength=1.3)

    # 4. Vỏ cây cổ thụ tiên cảnh trầm ấm
    bark_n = fbm_2d(gx * 4.0, gy * 1.1, 8.0, 4, seed=521)
    bark_c = np.array([0.30, 0.22, 0.17], dtype=np.float32) * (0.76 + 0.42 * bark_n[:, :, None])
    save_pbr("fairy_bark", bark_c, bark_n, 0.86 + (bark_n - 0.5) * 0.10, 0.65 + 0.35 * bark_n, normal_strength=2.1)


if __name__ == "__main__":
    build_terrain_pbr()
    build_prop_textures()
    print("[DONE] Tien Thanh textures & heightfield ready.")
