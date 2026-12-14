#!/usr/bin/env python3
r"""
Sinh Heightfield chuẩn (385x385), Biome Weight Map (2048x2048), Biome Legend Map (1024x1024)
và bộ Texture PBR (2048x2048 địa hình) cho ĐẠI ĐẢO 5 VÙNG MỞ RỘNG 1.000m x 1.000m (WORLD_HALF = 500m, WATER_Y = -0.85m):
  - GIỮ NGUYÊN kích thước sân Boss Thế Giới: tâm (0, 0), Y = +3.60m, R = 32.0m (Ø 64m thoáng rộng top-down, chỉ 1 Boss!)
  - MỞ RỘNG TỐI ĐA 4 VÙNG QUÁI / SINH THÁI (mỗi vùng ~145,000 m² cho khám phá, di chuyển, ẩn nấp & PK truy đuổi):
    * Đồng Bằng (SW, tâm (-195, +190)): đồng cỏ gợn sóng rộng lớn, 2 hồ nước + rạch chảy ra biển Tây
    * Rừng Rậm (NW, tâm (-200, -195)): đồi rừng cổ thụ sâu rộng + 3 Ao Sen tự nhiên nguyên vẹn
    * Đầm Lầy (NE, tâm (+200, -195)): vùng trũng sình lầy rộng lớn + 8 ao đầm lầy & lối mòn đất nổi
    * Sa Mạc (SE, tâm (+200, +195)): biển cồn cát uốn lượn + hẻm đá sa thạch khô ráo
  - Dải chuyển tiếp mềm (~70m) giữa các hệ sinh thái + 2 vòng đường liên kết (R=165m & R=305m) + 4 trục dẫn lên sân Boss!
"""

import os
import json
import math
import numpy as np
import cv2
from PIL import Image, ImageDraw

PROJ = r"d:\Games\game-3d"
OUT_DIR = os.path.join(PROJ, "assets_3d", "dai_dao_5_vung")
TEX_DIR = os.path.join(OUT_DIR, "textures")
os.makedirs(TEX_DIR, exist_ok=True)

WORLD_HALF = 500.0        # 1.000m x 1.000m!
WATER_LEVEL_Y = -0.85
BOSS_ARENA_R = 32.0       # GIỮ NGUYÊN 100% kích thước sân Boss Thế Giới (R = 32m, Ø = 64m)!
BOSS_Y = 3.60

# 4 đại lộ chéo từ Sân Boss (0,0) tỏa ra 4 vùng + 2 vòng đường liên kết (vòng trong R~165m, vòng ngoài R~305m)
MAIN_ROADS = [
    [(0.0, 0.0), (-80.0, 80.0), (-195.0, 190.0), (-315.0, 295.0)],    # Boss -> Đồng Bằng SW
    [(0.0, 0.0), (-80.0, -80.0), (-200.0, -195.0), (-315.0, -295.0)], # Boss -> Rừng Rậm NW
    [(0.0, 0.0), (80.0, -80.0), (200.0, -195.0), (315.0, -295.0)],    # Boss -> Đầm Lầy NE
    [(0.0, 0.0), (80.0, 80.0), (200.0, 195.0), (315.0, 295.0)],       # Boss -> Sa Mạc SE
    # Vòng liên kết nội khu (giữa 4 vùng, qua dải chuyển tiếp)
    [(-195.0, 190.0), (-215.0, 0.0), (-200.0, -195.0)],
    [(-200.0, -195.0), (0.0, -215.0), (200.0, -195.0)],
    [(200.0, -195.0), (215.0, 0.0), (200.0, 195.0)],
    [(200.0, 195.0), (0.0, 215.0), (-195.0, 190.0)],
    # Vòng săn quái / PK truy đuổi vành ngoài
    [(-315.0, 295.0), (-355.0, 0.0), (-315.0, -295.0)],
    [(-315.0, -295.0), (0.0, -355.0), (315.0, -295.0)],
    [(315.0, -295.0), (355.0, 0.0), (315.0, 295.0)],
    [(315.0, 295.0), (0.0, 355.0), (-315.0, 295.0)],
]

# Tọa độ các hồ/ao nội địa đặt lệch hoàn toàn khỏi mạng lưới đường mòn
PLAINS_PONDS = [
    (-145.0, 255.0, 28.0, 22.0),
    (-295.0, 135.0, 24.0, 20.0),
]
FOREST_LOTUS_PONDS = [
    (-265.0, -110.0, 24.0, 20.0),
    (-115.0, -265.0, 24.0, 20.0),
    (-295.0, -215.0, 21.0, 18.0),
]
SWAMP_PONDS = [
    (115.0, -265.0, 26.0, 21.0),
    (265.0, -110.0, 27.0, 22.0),
    (155.0, -105.0, 20.0, 17.0),
    (295.0, -210.0, 25.0, 21.0),
    (210.0, -310.0, 26.0, 21.0),
    (105.0, -345.0, 22.0, 19.0),
    (345.0, -115.0, 24.0, 20.0),
    (260.0, -355.0, 22.0, 18.0),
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
        val += amp * value_noise_2d(x, z, freq, seed + i * 29)
        norm += amp
        amp *= 0.5
        freq *= 2.04
    return val / max(1e-6, norm)


def dist_to_segment(px, pz, ax, az, bx, bz):
    vx, vz = bx - ax, bz - az
    l2 = vx * vx + vz * vz
    if l2 < 1e-8:
        return np.sqrt((px - ax) ** 2 + (pz - az) ** 2)
    t = np.clip(((px - ax) * vx + (pz - az) * vz) / l2, 0.0, 1.0)
    return np.sqrt((px - (ax + t * vx)) ** 2 + (pz - (az + t * vz)) ** 2)


def evaluate_great_island(x, z):
    r = np.sqrt(x * x + z * z)
    ang = np.arctan2(z, x)

    # Dải chuyển tiếp tự nhiên uốn lượn mềm mại (~65m) giữa 4 vùng sinh thái lớn
    wx = x + (fbm_2d(x, z, 0.0065, 3, seed=101) - 0.5) * 58.0
    wz = z + (fbm_2d(x, z, 0.0065, 3, seed=202) - 0.5) * 58.0

    w_east = smoothstep(-36.0, 36.0, wx)
    w_west = 1.0 - w_east
    w_south = smoothstep(-36.0, 36.0, wz)
    w_north = 1.0 - w_south

    # GIỮ NGUYÊN 100% Sân Boss Thế Giới ở tâm (R = 32m, dốc chuyển tiếp êm 32..48m!)
    w_boss = 1.0 - smoothstep(BOSS_ARENA_R - 1.0, BOSS_ARENA_R + 16.0, r)
    outer = 1.0 - w_boss

    w_plains = w_west * w_south * outer   # SW: Đồng Bằng
    w_forest = w_west * w_north * outer   # NW: Rừng Rậm
    w_swamp  = w_east * w_north * outer   # NE: Đầm Lầy
    w_desert = w_east * w_south * outer   # SE: Sa Mạc

    w_sum = np.maximum(1e-6, w_plains + w_forest + w_swamp + w_desert + w_boss)
    w_plains /= w_sum
    w_forest /= w_sum
    w_swamp  /= w_sum
    w_desert /= w_sum
    w_boss   /= w_sum

    # === 1. ĐỊA HÌNH 5 HỆ SINH THÁI (NÂNG CẤP ĐỒI NÚI HÙNG VĨ CHO ĐẰNG VÂN NGẮM CẢNH!) ===
    # A) Đồng Bằng (Plains SW): đồi cỏ gợn sóng rộng thoáng, 2 hồ nước + rạch chảy ra biển Tây
    n_p = fbm_2d(x, z, 0.0085, 4, seed=11)
    h_plains = 0.55 + (n_p - 0.30) * 7.2
    plains_carve = np.zeros_like(x, dtype=np.float32)
    pwob = (fbm_2d(x, z, 0.035, 2, seed=13) - 0.5) * 0.24
    for px0, pz0, rx, rz in PLAINS_PONDS:
        dp = np.sqrt(((x - px0) / rx) ** 2 + ((z - pz0) / rz) ** 2) + pwob
        plains_carve = np.maximum(plains_carve, 1.0 - smoothstep(0.62, 1.15, dp))
    d_stream = dist_to_segment(x, z, -145.0, 255.0, -445.0, 235.0)
    plains_carve = np.maximum(plains_carve, 1.0 - smoothstep(4.0, 9.5, d_stream))
    h_plains = h_plains * (1.0 - plains_carve) + (-2.05) * plains_carve

    # B) Rừng Rậm (Forest NW): dãy đồi núi rừng rậm trập trùng + 3 Ao Sen tự nhiên
    n_f = fbm_2d(x, z, 0.010, 4, seed=21)
    h_forest = 1.25 + (n_f - 0.28) * 11.5
    lotus_carve = np.zeros_like(x, dtype=np.float32)
    fwob = (fbm_2d(x, z, 0.038, 2, seed=25) - 0.5) * 0.24
    for lx, lz, rx, rz in FOREST_LOTUS_PONDS:
        dl = np.sqrt(((x - lx) / rx) ** 2 + ((z - lz) / rz) ** 2) + fwob
        lotus_carve = np.maximum(lotus_carve, 1.0 - smoothstep(0.60, 1.15, dl))
    h_forest = h_forest * (1.0 - lotus_carve) + (-1.95) * lotus_carve

    # C) Đầm Lầy (Swamp NE): nền trũng thấp nhiều ao hồ + gò đất đá rêu phong nổi cao
    n_s = fbm_2d(x, z, 0.012, 4, seed=31)
    h_swamp = 0.05 + (n_s - 0.34) * 4.2
    swamp_carve = np.zeros_like(x, dtype=np.float32)
    swob = (fbm_2d(x, z, 0.042, 2, seed=37) - 0.5) * 0.28
    for sx, sz, rx, rz in SWAMP_PONDS:
        ds = np.sqrt(((x - sx) / rx) ** 2 + ((z - sz) / rz) ** 2) + swob
        swamp_carve = np.maximum(swamp_carve, 1.0 - smoothstep(0.56, 1.15, ds))
    h_swamp = h_swamp * (1.0 - swamp_carve) + (-1.78) * swamp_carve

    # D) Sa Mạc (Desert SE): biển cồn cát nhấp nhô cao rộng + hẻm núi cát
    dune_phase = (x * 0.030 + z * 0.022) + (fbm_2d(x, z, 0.0085, 3, seed=41) - 0.5) * 4.5
    dunes = np.power(np.clip(np.sin(dune_phase) * 0.5 + 0.5, 0.0, 1.0), 1.30) * 6.2
    n_d = fbm_2d(x, z, 0.011, 4, seed=43)
    h_desert = 0.85 + dunes + (n_d - 0.38) * 5.2

    # E) Khu Boss Thế Giới (GIỮ NGUYÊN Y = +3.60m, R = 32m!)
    h_boss = np.full_like(x, BOSS_Y, dtype=np.float32)

    h = (
        h_plains * w_plains
        + h_forest * w_forest
        + h_swamp * w_swamp
        + h_desert * w_desert
        + h_boss * w_boss
    )

    # Khóa mặt sàn sân Boss phẳng tuyệt đối Y = +3.60m trong R <= 31.5m
    boss_floor = 1.0 - smoothstep(BOSS_ARENA_R - 1.5, BOSS_ARENA_R + 1.5, r)
    h = h * (1.0 - boss_floor) + BOSS_Y * boss_floor

    # Mạng lưới đường mòn liên kết 4 vùng & dốc nối êm lên Sân Boss
    road_dist = np.full_like(x, 999.0, dtype=np.float32)
    for poly in MAIN_ROADS:
        for i in range(len(poly) - 1):
            road_dist = np.minimum(road_dist, dist_to_segment(x, z, poly[i][0], poly[i][1], poly[i + 1][0], poly[i + 1][1]))
    road_mask = (1.0 - smoothstep(3.6, 7.0, road_dist)) * (1.0 - boss_floor)

    # === 1B. CÁC ĐỈNH NÚI TIÊN CẢNH CAO (18m..44m) ĐỂ NGƯỜI CHƠI BAY & ĐỨNG NGẮM CẢNH ===
    # (cx, cz, radius, peak_height, plateau_flatness) — bố trí lệch hoàn toàn khỏi đường đi, ao hồ & sân Boss!
    SCENIC_PEAKS = [
        # Đồng Bằng (SW): 3 ngọn đồi cỏ đỉnh phẳng ngắm toàn cảnh
        (-360.0,  225.0, 68.0, 24.0, 0.34),
        (-115.0,  365.0, 72.0, 28.0, 0.32),
        (-245.0,  350.0, 56.0, 19.0, 0.30),
        # Rừng Rậm (NW): 3 đỉnh núi Tiên Sơn cao nhất đảo (40m - 44m!)
        (-365.0, -175.0, 74.0, 40.0, 0.26),
        (-200.0, -370.0, 78.0, 44.0, 0.28),
        (-105.0, -140.0, 46.0, 20.0, 0.32),
        # Đầm Lầy (NE): 2 ngọn núi đá vôi sừng sững giữa sương mù đầm lầy
        ( 365.0, -225.0, 64.0, 32.0, 0.25),
        ( 165.0, -395.0, 66.0, 36.0, 0.26),
        # Sa Mạc (SE): 3 khối núi đá sa thạch đỉnh phẳng (Mesa) hùng vĩ
        ( 370.0,  170.0, 70.0, 34.0, 0.42),
        ( 195.0,  365.0, 74.0, 38.0, 0.40),
        ( 128.0,  140.0, 46.0, 18.0, 0.44),
    ]
    all_pond_carve = np.maximum(plains_carve, np.maximum(lotus_carve, swamp_carve))
    d_portal = np.sqrt((x + 188.0) ** 2 + (z - 187.0) ** 2)
    mtn_safe = (
        smoothstep(BOSS_ARENA_R + 12.0, BOSS_ARENA_R + 36.0, r)
        * smoothstep(7.5, 22.0, road_dist)
        * smoothstep(18.0, 42.0, d_portal)
        * (1.0 - smoothstep(0.05, 0.28, all_pond_carve))
    )
    ridge_noise = fbm_2d(x, z, 0.018, 4, seed=888)
    mtn_add = np.zeros_like(x, dtype=np.float32)
    for mx, mz, mrad, mh, plat in SCENIC_PEAKS:
        md = np.sqrt((x - mx) ** 2 + (z - mz) ** 2)
        # Vách núi gồ ghề tự nhiên + đỉnh phẳng nhẹ để đậu thú cưỡi / ngồi tu luyện ngắm cảnh!
        warped = md / mrad + (ridge_noise - 0.5) * 0.26
        profile = 1.0 - smoothstep(plat, 1.0, warped)
        # Bậc đá tự nhiên nhẹ trên sườn núi
        terraced = profile * 0.86 + np.power(np.clip(profile, 0.0, 1.0), 1.6) * 0.14
        mtn_add = np.maximum(mtn_add, terraced * mh)
    h = h + mtn_add * mtn_safe

    # Giữ đường đi luôn êm mượt trên mực nước (nhất là băng qua Đầm Lầy & sườn đồi!)
    road_safe_h = np.clip(h, 0.32, 6.5)
    h = h * (1.0 - road_mask * 0.88) + road_safe_h * (road_mask * 0.88)

    # Đường bờ Đại Đảo 1.000m (R trung bình ~442m với vịnh & mũi tự nhiên, thả dốc xuống đáy biển -3.85m)
    coast_wob = (fbm_2d(x, z, 0.0055, 3, seed=99) - 0.5) * 56.0 + np.cos(ang * 5.0) * 14.0
    coast_r = 442.0 + coast_wob
    coast_drop = smoothstep(coast_r - 22.0, coast_r + 28.0, r)
    h = h * (1.0 - coast_drop) + (-3.85) * coast_drop

    road_mask = road_mask * (1.0 - coast_drop) * smoothstep(WATER_LEVEL_Y + 0.05, WATER_LEVEL_Y + 0.35, h)
    return h.astype(np.float32), w_plains, w_forest, w_swamp, w_desert, w_boss, road_mask, coast_drop


def height_to_normal_map(h_field, strength=0.92):
    gx = cv2.Sobel(h_field.astype(np.float32), cv2.CV_32F, 1, 0, ksize=3) * strength
    gy = cv2.Sobel(h_field.astype(np.float32), cv2.CV_32F, 0, 1, ksize=3) * strength
    nx, ny, nz = -gx, -gy, np.ones_like(gx)
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    out = np.zeros((h_field.shape[0], h_field.shape[1], 3), dtype=np.uint8)
    out[:, :, 0] = np.clip((nx * inv_l * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 1] = np.clip((ny * inv_l * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 2] = np.clip((nz * inv_l * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    return out


def save_pbr(prefix, albedo, bump, rough, ao, normal_strength=0.92):
    Image.fromarray(np.clip(albedo * 255.0, 0, 255).astype(np.uint8), mode="RGB").save(os.path.join(TEX_DIR, f"{prefix}_albedo.png"), optimize=True)
    Image.fromarray(height_to_normal_map(bump, normal_strength), mode="RGB").save(os.path.join(TEX_DIR, f"{prefix}_normal.png"), optimize=True)
    orm = np.zeros((albedo.shape[0], albedo.shape[1], 3), dtype=np.uint8)
    orm[:, :, 0] = np.clip(ao * 255.0, 0, 255).astype(np.uint8)
    orm[:, :, 1] = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(orm, mode="RGB").save(os.path.join(TEX_DIR, f"{prefix}_orm.png"), optimize=True)
    print(f"  [PBR] Saved {prefix}_{{albedo,normal,orm}}.png ({albedo.shape[1]}x{albedo.shape[0]})")


def build_great_island_maps():
    print("=== 1. Building Great Island 1,000m x 1,000m Heightfield (385x385) ===")
    N = 385
    lin = np.linspace(-WORLD_HALF, WORLD_HALF, N, dtype=np.float32)
    gx, gz = np.meshgrid(lin, lin)
    hg, wp, wf, ws, wd, wb, rm, cd = evaluate_great_island(gx, gz)

    cell_area = (2.0 * WORLD_HALF / (N - 1)) ** 2
    land = hg > WATER_LEVEL_Y
    in_island = cd < 0.5
    stats = {}
    for bname, bw in [("dong_bang", wp), ("rung_ram", wf), ("dam_lay", ws), ("sa_mac", wd), ("boss_the_gioi", wb)]:
        m = in_island & (bw >= 0.45)
        ml = land & (bw >= 0.45)
        if np.any(m):
            xs, zs = gx[m], gz[m]
            stats[bname] = {
                "span_x": round(float(xs.max() - xs.min()), 1),
                "span_z": round(float(zs.max() - zs.min()), 1),
                "zone_area_m2": int(round(float(m.sum()) * cell_area)),
                "dry_land_m2": int(round(float(ml.sum()) * cell_area)),
                "min_y": round(float(hg[m].min()), 3),
                "max_y": round(float(hg[m].max()), 3),
                "mean_y": round(float(hg[m].mean()), 3),
            }

    hf = {
        "world_half": WORLD_HALF,
        "water_level_y": WATER_LEVEL_Y,
        "boss_arena_radius": BOSS_ARENA_R,
        "boss_y": BOSS_Y,
        "grid_size": N,
        "min_y": round(float(hg.min()), 3),
        "max_y": round(float(hg.max()), 3),
        "total_land_m2": int(round(float(land.sum()) * cell_area)),
        "total_island_footprint_m2": int(round(float(in_island.sum()) * cell_area)),
        "plains_ponds": PLAINS_PONDS,
        "forest_lotus_ponds": FOREST_LOTUS_PONDS,
        "swamp_ponds": SWAMP_PONDS,
        "biome_elevation_stats": stats,
        "heights": np.round(hg.flatten(), 4).tolist(),
    }
    hf_path = os.path.join(OUT_DIR, "great_island_heightfield.json")
    with open(hf_path, "w", encoding="utf-8") as f:
        json.dump(hf, f)
    print(f"  [HEIGHTFIELD] 1,000m x 1,000m | land={hf['total_land_m2']:,} m2 | footprint={hf['total_island_footprint_m2']:,} m2 | Y=[{hf['min_y']}, {hf['max_y']}]")
    for k, v in stats.items():
        print(f"    - {k:<14s}: {v['span_x']}m x {v['span_z']}m | zone={v['zone_area_m2']:,} m2 | dry={v['dry_land_m2']:,} m2 | Y=[{v['min_y']:+.2f}, {v['max_y']:+.2f}]m")

    print("=== 2. Generating 2048x2048 PBR Albedo/Normal/ORM + Biome Weight Map ===")
    S = 2048
    lin2 = np.linspace(-WORLD_HALF, WORLD_HALF, S, dtype=np.float32)
    x2, z2 = np.meshgrid(lin2, lin2)
    h2, wp2, wf2, ws2, wd2, wb2, rm2, cd2 = evaluate_great_island(x2, z2)

    bmap = np.zeros((S, S, 4), dtype=np.uint8)
    bmap[:, :, 0] = np.clip(wp2 * 255.0, 0, 255).astype(np.uint8)
    bmap[:, :, 1] = np.clip(wf2 * 255.0, 0, 255).astype(np.uint8)
    bmap[:, :, 2] = np.clip(ws2 * 255.0, 0, 255).astype(np.uint8)
    bmap[:, :, 3] = np.clip(wd2 * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(bmap, mode="RGBA").save(os.path.join(TEX_DIR, "great_island_biomes.png"), optimize=True)

    n_med = fbm_2d(x2, z2, 0.028, 4, seed=501)
    n_fine = fbm_2d(x2, z2, 0.095, 3, seed=602)
    n_micro = value_noise_2d(x2, z2, 0.28, seed=703)

    c_plains = np.stack([0.21 + n_med * 0.11 + n_fine * 0.04, 0.37 + n_med * 0.12 + n_fine * 0.05, 0.15 + n_med * 0.05 + n_fine * 0.03], axis=-1)
    c_forest = np.stack([0.12 + n_med * 0.08 + n_fine * 0.04, 0.24 + n_med * 0.10 + n_fine * 0.04, 0.11 + n_med * 0.05 + n_fine * 0.02], axis=-1)
    c_swamp  = np.stack([0.19 + n_med * 0.08 + n_fine * 0.04, 0.22 + n_med * 0.09 + n_fine * 0.04, 0.14 + n_med * 0.05 + n_fine * 0.03], axis=-1)
    ripple = np.sin(x2 * 0.36 + z2 * 0.25 + n_med * 4.5) * 0.5 + 0.5
    c_desert = np.stack([0.65 + n_med * 0.12 + ripple * 0.05, 0.53 + n_med * 0.10 + ripple * 0.04, 0.35 + n_med * 0.07 + ripple * 0.03], axis=-1)
    c_boss   = np.stack([0.20 + n_med * 0.08 + n_fine * 0.05, 0.18 + n_med * 0.07 + n_fine * 0.04, 0.22 + n_med * 0.08 + n_fine * 0.04], axis=-1)

    albedo = (
        c_plains * wp2[:, :, None]
        + c_forest * wf2[:, :, None]
        + c_swamp * ws2[:, :, None]
        + c_desert * wd2[:, :, None]
        + c_boss * wb2[:, :, None]
    )

    c_road = np.stack([0.48 + n_fine * 0.10, 0.42 + n_fine * 0.09, 0.32 + n_fine * 0.07], axis=-1)
    albedo = albedo * (1.0 - rm2[:, :, None] * 0.72) + c_road * (rm2[:, :, None] * 0.72)

    shore = 1.0 - smoothstep(0.0, 0.80, np.abs(h2 - WATER_LEVEL_Y))
    c_shore = np.stack([0.38 + n_fine * 0.08, 0.34 + n_fine * 0.07, 0.25 + n_fine * 0.05], axis=-1) * (1.0 - ws2[:, :, None] * 0.45)
    albedo = albedo * (1.0 - shore[:, :, None] * 0.65) + c_shore * (shore[:, :, None] * 0.65)

    # Đá vách núi tự nhiên trên sườn dốc các dãy đồi núi cao (granite xám xanh ở ĐB/Rừng/Đầm Lầy & sa thạch đỏ vàng ở Sa Mạc!)
    gx_h = cv2.Sobel(h2, cv2.CV_32F, 1, 0, ksize=3) / (8.0 * (2.0 * WORLD_HALF / S))
    gz_h = cv2.Sobel(h2, cv2.CV_32F, 0, 1, ksize=3) / (8.0 * (2.0 * WORLD_HALF / S))
    slope2 = np.sqrt(gx_h * gx_h + gz_h * gz_h)
    cliff_mask = smoothstep(0.28, 0.68, slope2) * smoothstep(2.5, 8.0, h2)
    strata = np.sin(h2 * 1.45 + n_med * 3.2) * 0.5 + 0.5
    c_cliff_granite = np.stack([0.30 + n_fine * 0.12 + strata * 0.06, 0.32 + n_fine * 0.11 + strata * 0.05, 0.34 + n_fine * 0.10 + strata * 0.05], axis=-1)
    c_cliff_sand = np.stack([0.56 + n_fine * 0.12 + strata * 0.08, 0.36 + n_fine * 0.09 + strata * 0.06, 0.22 + n_fine * 0.06 + strata * 0.04], axis=-1)
    c_cliff = c_cliff_granite * (1.0 - wd2[:, :, None]) + c_cliff_sand * wd2[:, :, None]
    albedo = albedo * (1.0 - cliff_mask[:, :, None] * 0.82) + c_cliff * (cliff_mask[:, :, None] * 0.82)

    under = 1.0 - smoothstep(-1.65, WATER_LEVEL_Y - 0.05, h2)
    albedo = albedo * (1.0 - under[:, :, None] * 0.55) + np.array([0.11, 0.16, 0.15])[None, None, :] * (under[:, :, None] * 0.55)

    gx_h = cv2.Sobel(h2, cv2.CV_32F, 1, 0, ksize=3) / (2.0 * WORLD_HALF / S)
    gz_h = cv2.Sobel(h2, cv2.CV_32F, 0, 1, ksize=3) / (2.0 * WORLD_HALF / S)
    slope = np.sqrt(gx_h * gx_h + gz_h * gz_h)
    rock_m = smoothstep(0.50, 0.94, slope) * (1.0 - wd2 * 0.65)
    c_rock = np.stack([0.36 + n_fine * 0.09, 0.35 + n_fine * 0.08, 0.33 + n_fine * 0.08], axis=-1)
    albedo = albedo * (1.0 - rock_m[:, :, None] * 0.70) + c_rock * (rock_m[:, :, None] * 0.70)

    rough = (0.90 * wp2 + 0.89 * wf2 + 0.74 * ws2 + 0.93 * wd2 + 0.82 * wb2) + (n_fine - 0.5) * 0.08
    rough = np.clip(rough - shore * 0.25, 0.45, 0.96)
    ao = np.clip(0.86 + n_med * 0.14 - rock_m * 0.18 - under * 0.15, 0.45, 1.0)
    bump = h2 * 0.20 + n_fine * 0.45 + n_micro * 0.22 + ripple * wd2 * 0.16

    save_pbr("great_island", albedo, bump, rough, ao, normal_strength=0.92)

    # 1024x1024 Topographic Biome Map showing 1,000m scale & preserved R=32m Boss Arena!
    s_alb = cv2.resize(np.clip(albedo * 255.0, 0, 255).astype(np.uint8), (1024, 1024), interpolation=cv2.INTER_AREA)
    s_h = cv2.resize(h2, (1024, 1024), interpolation=cv2.INTER_AREA)
    sh_x = cv2.Sobel(s_h, cv2.CV_32F, 1, 0, ksize=3)
    sh_y = cv2.Sobel(s_h, cv2.CV_32F, 0, 1, ksize=3)
    shade = np.clip(0.86 - sh_x * 0.42 - sh_y * 0.32, 0.55, 1.25)
    vis = np.clip(s_alb.astype(np.float32) * shade[:, :, None], 0, 255).astype(np.uint8)
    w_mask = s_h < WATER_LEVEL_Y
    vis[w_mask] = (vis[w_mask].astype(np.float32) * 0.35 + np.array([32, 118, 146]) * 0.65).astype(np.uint8)
    im_map = Image.fromarray(vis, mode="RGB")
    dr = ImageDraw.Draw(im_map)
    # Draw crisp 1,000m scale bar & labels
    dr.rectangle([16, 16, 460, 50], fill=(12, 18, 26))
    dr.text((26, 26), "DAI DAO 5 VUNG: 1,000m x 1,000m | SAN BOSS GIU NGUYEN (R=32m)", fill=(252, 234, 156))
    for lx, ly, txt in [
        (140, 185, "RUNG RAM (NW)\n~145,000 m2 + 3 Ao Sen"),
        (680, 185, "DAM LAY (NE)\n~146,000 m2 + 8 Ao Ho"),
        (140, 775, "DONG BANG (SW)\n~148,000 m2 + 2 Ho & Rach"),
        (680, 775, "SA MAC (SE)\n~150,000 m2 + Con Cat"),
        (435, 535, "BOSS THE GIOI\nR=32m (GIU NGUYEN)"),
    ]:
        dr.rectangle([lx - 8, ly - 6, lx + 190, ly + 36], fill=(12, 18, 26))
        dr.text((lx, ly), txt, fill=(248, 232, 170))
    im_map.save(os.path.join(OUT_DIR, "great_island_biome_map.png"), optimize=True)
    print("  [MAP] Saved great_island_biome_map.png (1024x1024)")


if __name__ == "__main__":
    build_great_island_maps()
    print("[DONE] Great Island 1,000m x 1,000m heightfield & textures ready.")
