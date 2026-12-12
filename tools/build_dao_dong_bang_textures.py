#!/usr/bin/env python3
r"""
Dựng bản đồ cao độ (Heightfield) đồng nhất + toàn bộ PBR Texture Maps (Albedo, Normal, ORM)
cho Đảo Đồng Bằng mới (`assets_3d/dao_dong_bang/`):
- Mốc mặt đất chuẩn (Quảng trường trung tâm): Y = 0.00 m
- Cao độ mặt nước thống nhất (Hồ Thanh Nguyên + Rạch suối + Biển quanh đảo): WATER_LEVEL_Y = -0.85 m
- Phạm vi đảo chính: bán kính ~92 m (đường kính ~184 m), bảo toàn 100% 99 điểm quái/tài nguyên trên map_dong_bang.tscn.
- Xuất ra:
  * `assets_3d/dao_dong_bang/textures/terrain_albedo.png` (2048x2048)
  * `assets_3d/dao_dong_bang/textures/terrain_normal.png` (2048x2048)
  * `assets_3d/dao_dong_bang/textures/terrain_orm.png`    (2048x2048: R=AO, G=Roughness, B=Metallic)
  * `assets_3d/dao_dong_bang/textures/rock_albedo.png`, `rock_normal.png`, `rock_orm.png` (512x512)
  * `assets_3d/dao_dong_bang/textures/bark_albedo.png`, `bark_normal.png`, `bark_orm.png` (512x512)
  * `assets_3d/dao_dong_bang/textures/foliage_albedo.png`, `foliage_normal.png`, `foliage_orm.png` (512x512)
  * `assets_3d/dao_dong_bang/textures/stone_bridge_albedo.png`, `stone_bridge_normal.png`, `stone_bridge_orm.png` (512x512)
  * `assets_3d/dao_dong_bang/textures/wood_pier_albedo.png`, `wood_pier_normal.png`, `wood_pier_orm.png` (512x512)
  * `assets_3d/dao_dong_bang/dao_dong_bang_heightfield.json` (lưới 257x257 cao độ & mask đường/nước/quảng trường cho Godot & Blender dùng chung!)
"""

import os
import json
import math
import numpy as np
import cv2
from PIL import Image

PROJECT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT_DIR = os.path.join(PROJECT_DIR, "assets_3d", "dao_dong_bang")
TEX_DIR = os.path.join(OUT_DIR, "textures")
os.makedirs(TEX_DIR, exist_ok=True)

# === THÔNG SỐ CAO ĐỘ & KÍCH THƯỚC THỐNG NHẤT TOÀN ĐẢO ===
WORLD_HALF = 104.0          # Lưới địa hình trải từ [-104m, +104m] (tổng 208m x 208m)
WATER_LEVEL_Y = -0.85       # Mực nước thống nhất cho cả hồ nội đảo, rạch suối và biển bao quanh
PLAZA_CENTER = (-2.0, 12.0) # Quảng trường Truyền Tống Trận (Player3D spawn (-4.17, 13.49), Portal (-1.18, 11.95))
PLAZA_RADIUS = 11.0
POND_CENTER = (6.0, -14.0)  # Hồ Thanh Nguyên nằm ngay phía trước tầm nhìn từ quảng trường (không đụng quái/tài nguyên!)
CORNER_KINGS = [
    (-45.0, -46.2), # NW Vương Thú
    ( 42.7, -46.6), # NE Vương Thú
    (-43.4,  45.5), # SW Vương Thú
    ( 43.7,  46.2), # SE Vương Thú
]

# Rạch suối uốn lượn từ Hồ Thanh Nguyên (6, -14) chảy ra bờ Đông-Nam (+98, +34)
STREAM_POLY = [
    (  6.0, -14.0, 9.5),
    ( 15.0, -11.0, 5.2),
    ( 22.0,  -4.0, 4.4),
    ( 24.0,   6.0, 4.2),
    ( 20.0,  16.0, 4.3),  # Vị trí Cầu Đá Thanh Nguyên bắc qua!
    ( 25.0,  26.0, 4.8),
    ( 36.0,  31.0, 5.2),
    ( 52.0,  32.0, 5.8),
    ( 72.0,  34.0, 7.2),
    ( 96.0,  36.0, 10.0),
]

# Các tuyến đường mòn chính có chủ đích từ Quảng Trường (-2, 12) tỏa đi 4 bãi Vương Thú & Bến Gỗ phía Nam
ROAD_POLYS = [
    # 1. Đường Bắc từ Quảng Trường đi vòng tây Hồ Thanh Nguyên lên ngã ba Bắc
    [(-2.0, 12.0), (-8.0, 2.0), (-11.0, -10.0), (-8.0, -24.0), (0.0, -34.0)],
    # 2. Nhánh Tây-Bắc tới Vương Thú NW (-45, -46)
    [(0.0, -34.0), (-18.0, -36.0), (-34.0, -40.0), (-45.0, -46.2)],
    # 3. Nhánh Đông-Bắc tới Vương Thú NE (+42.7, -46.6)
    [(0.0, -34.0), (16.0, -36.0), (30.0, -41.0), (42.7, -46.6)],
    # 4. Đường Đông từ Quảng Trường qua Cầu Đá (20, 16) sang đồng cỏ phía Đông
    [(-2.0, 12.0), (10.0, 14.0), (20.0, 16.0), (34.0, 16.0), (48.0, 14.0)],
    # 5. Đường Đông-Nam men bờ nam rạch suối tới Vương Thú SE (+43.7, +46.2) (không cắt ngang rạch suối lần 2!)
    [(-2.0, 12.0), (8.0, 26.0), (20.0, 39.0), (34.0, 44.0), (43.7, 46.2)],
    # 6. Đường Tây-Nam từ Quảng Trường tới Vương Thú SW (-43.4, +45.5)
    [(-2.0, 12.0), (-16.0, 22.0), (-30.0, 34.0), (-43.4, 45.5)],
    # 7. Đường Nam từ Quảng Trường xuống Bến Gỗ ven hồ phía Nam (0, +76)
    [(-2.0, 12.0), (-1.0, 30.0), (0.0, 52.0), (0.0, 76.0)],
]


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def value_noise_2d(x, z, freq, seed=0):
    """Smooth tile-free 2D value noise (bicubic-like smoothstep interpolation) in NumPy."""
    px = x * freq + seed * 37.17
    pz = z * freq + seed * 91.53
    ix = np.floor(px).astype(np.int64)
    iz = np.floor(pz).astype(np.int64)
    fx = px - ix
    fz = pz - iz
    ux = fx * fx * (3.0 - 2.0 * fx)
    uz = fz * fz * (3.0 - 2.0 * fz)

    def h2(a, b):
        n = (a * 374761393 + b * 668265263 + seed * 1442695041) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        n = n ^ (n >> 16)
        return (n.astype(np.float64) / 4294967295.0)

    v00 = h2(ix, iz)
    v10 = h2(ix + 1, iz)
    v01 = h2(ix, iz + 1)
    v11 = h2(ix + 1, iz + 1)
    nx0 = v00 + (v10 - v00) * ux
    nx1 = v01 + (v11 - v01) * ux
    return (nx0 + (nx1 - nx0) * uz).astype(np.float32)


def fbm_2d(x, z, base_freq, octaves=4, seed=10):
    val = np.zeros_like(x, dtype=np.float32)
    amp = 0.5
    freq = base_freq
    norm = 0.0
    for o in range(octaves):
        val += amp * value_noise_2d(x, z, freq, seed=seed + o * 17)
        norm += amp
        freq *= 2.03
        amp *= 0.5
    return val / norm


def dist_to_segment(px, pz, ax, az, bx, bz):
    abx = bx - ax
    abz = bz - az
    ab2 = abx * abx + abz * abz + 1e-8
    t = np.clip(((px - ax) * abx + (pz - az) * abz) / ab2, 0.0, 1.0)
    cx = ax + t * abx
    cz = az + t * abz
    return np.sqrt((px - cx) ** 2 + (pz - cz) ** 2), t


def evaluate_island(x, z):
    """
    Trả về (height_y, road_mask, plaza_mask, water_carve_mask, king_mask) cho lưới tọa độ (X, Z) tính bằng mét.
    """
    r = np.sqrt(x * x + z * z)
    ang = np.arctan2(z, x)

    # 1. Đường bờ đảo hữu cơ (bán kính ~86m..96m, bảo đảm toàn bộ 99 điểm gameplay trong [-72..+72] luôn ở đất liền cao ráo!)
    coast_wobble = (
        4.2 * np.sin(ang * 3.0 + 0.5)
        + 2.8 * np.cos(ang * 5.0 - 1.1)
        + 1.9 * np.sin(ang * 7.0 + 2.3)
        + (fbm_2d(x, z, 0.025, 3, seed=101) - 0.5) * 9.0
    )
    # Vịnh nhỏ tự nhiên ở phía Nam (Z > 68, |X| < 16) cho bến thuyền gỗ & bờ dốc đẹp
    south_cove = 7.5 * np.exp(-((x - 0.0) / 14.0) ** 2) * smoothstep(55.0, 82.0, z)
    coast_r = 87.5 + coast_wobble - south_cove

    # Mặt đất cơ sở: đồng bằng gợn sóng nhẹ tự nhiên (0.05m .. +2.5m), rìa ngoài thoải dần xuống mặt nước -0.85m và đáy -3.2m
    hills = (
        (fbm_2d(x, z, 0.018, 4, seed=7) - 0.46) * 2.8
        + (fbm_2d(x, z, 0.055, 3, seed=31) - 0.5) * 0.65
    )
    # Gò đồi cảnh quan nhẹ ở rìa Bắc, rìa Tây và giữa các bãi quái (tạo tầm nhìn chiều sâu)
    mound_n = 2.1 * np.exp(-((x + 6.0) ** 2 + (z + 62.0) ** 2) / (18.0 ** 2))
    mound_e = 1.9 * np.exp(-((x - 62.0) ** 2 + (z + 8.0) ** 2) / (16.0 ** 2))
    mound_w = 1.7 * np.exp(-((x + 66.0) ** 2 + (z - 16.0) ** 2) / (16.0 ** 2))
    mound_se = 1.6 * np.exp(-((x - 14.0) ** 2 + (z - 42.0) ** 2) / (15.0 ** 2))

    base_h = 0.25 + hills + mound_n + mound_e + mound_w + mound_se

    # Độ thoải từ mặt đảo xuống bờ nước & đáy biển
    land_mask = 1.0 - smoothstep(coast_r - 12.0, coast_r + 6.5, r)
    # Rìa bờ nước có gờ dốc nhẹ tự nhiên trước khi xuống bãi sỏi
    h = base_h * land_mask + (-3.15) * (1.0 - land_mask)

    # 2. 4 Đài Vương Thú 4 góc (san phẳng nhẹ ở cao độ +1.35m, dốc thoai thoải xung quanh)
    king_mask = np.zeros_like(x, dtype=np.float32)
    for kx, kz in CORNER_KINGS:
        dk = np.sqrt((x - kx) ** 2 + (z - kz) ** 2)
        km = 1.0 - smoothstep(8.5, 16.5, dk)
        h = h * (1.0 - km) + 1.35 * km
        king_mask = np.maximum(king_mask, 1.0 - smoothstep(7.5, 10.5, dk))

    # 3. Quảng trường trung tâm (-2, +12): PHẲNG TUYỆT ĐỐI TẠI MỐC CHUẨN Y = 0.00 m!
    dp = np.sqrt((x - PLAZA_CENTER[0]) ** 2 + (z - PLAZA_CENTER[1]) ** 2)
    plaza_blend = 1.0 - smoothstep(PLAZA_RADIUS - 1.5, PLAZA_RADIUS + 8.5, dp)
    plaza_wob = (fbm_2d(x, z, 0.35, 2, seed=61) - 0.5) * 0.36
    plaza_mask = 1.0 - smoothstep(PLAZA_RADIUS - 0.55, PLAZA_RADIUS + 0.55, dp + plaza_wob)
    h = h * (1.0 - plaza_blend) + 0.00 * plaza_blend

    # 4. Hệ thống Đường Mòn / Sân Đá nối từ Quảng Trường -> 4 Vương Thú & Bến Gỗ
    road_dist = np.full_like(x, 999.0, dtype=np.float32)
    for poly in ROAD_POLYS:
        for i in range(len(poly) - 1):
            d_seg, _ = dist_to_segment(x, z, poly[i][0], poly[i][1], poly[i + 1][0], poly[i + 1][1])
            road_dist = np.minimum(road_dist, d_seg)
    road_wob = (fbm_2d(x, z, 0.14, 2, seed=55) - 0.5) * 1.05 + (fbm_2d(x, z, 0.42, 2, seed=59) - 0.5) * 0.45
    road_mask = (1.0 - smoothstep(1.65, 4.15, road_dist + road_wob)) * smoothstep(-0.35, 0.15, h)
    # Làm êm nhẹ dọc đường mòn để nhân vật chạy mượt không xóc
    h_smooth = cv2.GaussianBlur(h.astype(np.float32), (0, 0), sigmaX=max(1.0, h.shape[0] / 90.0)) if h.ndim == 2 else h
    h = h * (1.0 - road_mask * 0.65) + h_smooth * (road_mask * 0.65)

    # 5. Hồ Thanh Nguyên (6, -14) & Rạch Suối uốn lượn đổ ra bờ Đông-Nam (đáy sâu -2.10m < mặt nước -0.85m!)
    # Hồ hữu cơ (elip méo tự nhiên)
    dx_p = (x - POND_CENTER[0]) / 12.2
    dz_p = (z - POND_CENTER[1]) / 9.2
    pond_wob = (fbm_2d(x, z, 0.08, 3, seed=77) - 0.5) * 0.24
    pond_d = np.sqrt(dx_p * dx_p + dz_p * dz_p) + pond_wob
    pond_carve = 1.0 - smoothstep(0.68, 1.24, pond_d)

    # Rạch suối nối từ Hồ ra bờ Đông-Nam
    stream_carve = np.zeros_like(x, dtype=np.float32)
    swob = (fbm_2d(x, z, 0.09, 2, seed=88) - 0.5) * 1.4
    for i in range(len(STREAM_POLY) - 1):
        ax, az, wa = STREAM_POLY[i]
        bx, bz, wb = STREAM_POLY[i + 1]
        d_seg, t_seg = dist_to_segment(x, z, ax, az, bx, bz)
        w_cur = wa + (wb - wa) * t_seg
        sc = 1.0 - smoothstep(w_cur * 0.55, w_cur * 1.38, d_seg + swob)
        stream_carve = np.maximum(stream_carve, sc)

    water_carve = np.maximum(pond_carve, stream_carve)
    # Khoét lòng hồ & rạch suối xuống sâu -2.15m (bờ dốc tự nhiên, rõ ràng)
    target_bed = -2.15 + (fbm_2d(x, z, 0.12, 2, seed=91) - 0.5) * 0.35
    h = h * (1.0 - water_carve) + np.minimum(h, target_bed) * water_carve

    # Tắt road_mask bên trong lòng nước (chỗ rạch suối có Cầu Đá vòm bắc qua!)
    road_mask = road_mask * (1.0 - smoothstep(0.20, 0.55, water_carve))

    # Đảm bảo vị trí 2 mố Cầu Đá (14, 15) và (26, 17) trên bờ khô ráo chắc chắn (>= +0.02m)
    for ax, az in [(13.5, 14.8), (26.5, 17.5)]:
        da = np.sqrt((x - ax) ** 2 + (z - az) ** 2)
        ab = 1.0 - smoothstep(2.4, 4.8, da)
        h = np.maximum(h, h * (1.0 - ab) + 0.08 * ab)

    # Đảm bảo khu vực Quảng Trường trung tâm luôn giữ chuẩn Y = 0.00m
    h = h * (1.0 - plaza_mask) + 0.00 * plaza_mask
    # Độ sâu dưới mực nước (dùng cho mask bờ nước)
    return h.astype(np.float32), road_mask.astype(np.float32), plaza_mask.astype(np.float32), water_carve.astype(np.float32), king_mask.astype(np.float32)


def height_to_normal_map(h_field: np.ndarray, strength: float = 2.0) -> np.ndarray:
    """Chuyển bản đồ độ cao float32 sang OpenGL Tangent-Space Normal Map uint8 (R,G,B)."""
    gx = cv2.Sobel(h_field.astype(np.float32), cv2.CV_32F, 1, 0, ksize=3) * strength
    gy = cv2.Sobel(h_field.astype(np.float32), cv2.CV_32F, 0, 1, ksize=3) * strength
    nx = -gx
    ny = -gy
    nz = np.ones_like(nx)
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nx *= inv_l; ny *= inv_l; nz *= inv_l
    out = np.zeros((h_field.shape[0], h_field.shape[1], 3), dtype=np.uint8)
    out[:, :, 0] = np.clip((nx * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 1] = np.clip((ny * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 2] = np.clip((nz * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    return out


def save_pbr_set(prefix: str, albedo: np.ndarray, bump: np.ndarray, rough: np.ndarray, ao: np.ndarray, metallic=None, normal_strength: float = 2.2):
    Image.fromarray(np.clip(albedo * 255.0, 0, 255).astype(np.uint8), mode="RGB").save(os.path.join(TEX_DIR, f"{prefix}_albedo.png"), optimize=True)
    nrm = height_to_normal_map(bump, strength=normal_strength)
    Image.fromarray(nrm, mode="RGB").save(os.path.join(TEX_DIR, f"{prefix}_normal.png"), optimize=True)
    orm = np.zeros((albedo.shape[0], albedo.shape[1], 3), dtype=np.uint8)
    orm[:, :, 0] = np.clip(ao * 255.0, 0, 255).astype(np.uint8)
    orm[:, :, 1] = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    if metallic is not None:
        orm[:, :, 2] = np.clip(metallic * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(orm, mode="RGB").save(os.path.join(TEX_DIR, f"{prefix}_orm.png"), optimize=True)
    print(f"  [PBR] Saved {prefix}_{{albedo,normal,orm}}.png ({albedo.shape[1]}x{albedo.shape[0]})")


def build_terrain_pbr_and_heightfield():
    print("=== 1. Building Unified Heightfield (257x257) & 2048x2048 Terrain PBR ===")
    # A. Export 257x257 heightfield JSON for exact Blender <-> Godot sync
    N = 257
    lin = np.linspace(-WORLD_HALF, WORLD_HALF, N, dtype=np.float32)
    gx, gz = np.meshgrid(lin, lin)  # shape (N, N): row=z, col=x
    h_grid, r_grid, p_grid, w_grid, k_grid = evaluate_island(gx, gz)

    hf_data = {
        "world_half": WORLD_HALF,
        "grid_size": N,
        "water_level_y": WATER_LEVEL_Y,
        "plaza_center": list(PLAZA_CENTER),
        "plaza_radius": PLAZA_RADIUS,
        "pond_center": list(POND_CENTER),
        "corner_kings": [list(c) for c in CORNER_KINGS],
        "bridge_center": [20.0, 0.0, 16.0],
        "bridge_yaw_deg": 12.0,
        "pier_center": [0.0, 0.0, 76.5],
        "heights": np.round(h_grid.flatten(), 4).tolist(),
        "road_mask": np.round(r_grid.flatten(), 3).tolist(),
        "plaza_mask": np.round(p_grid.flatten(), 3).tolist(),
        "water_mask": np.round(w_grid.flatten(), 3).tolist(),
    }
    hf_path = os.path.join(OUT_DIR, "dao_dong_bang_heightfield.json")
    with open(hf_path, "w", encoding="utf-8") as f:
        json.dump(hf_data, f)
    print(f"  [HEIGHTFIELD] {hf_path} | min_y={h_grid.min():.2f}m max_y={h_grid.max():.2f}m water={WATER_LEVEL_Y:.2f}m")

    # B. Bake 2048x2048 Rich Multi-Biome PBR Terrain Textures
    # UV mapping on terrain mesh: u = (x + WORLD_HALF) / (2*WORLD_HALF), v_img = (z + WORLD_HALF) / (2*WORLD_HALF)
    S = 2048
    lin_hi = np.linspace(-WORLD_HALF, WORLD_HALF, S, dtype=np.float32)
    hx, hz = np.meshgrid(lin_hi, lin_hi)
    h, road_m, plaza_m, water_m, king_m = evaluate_island(hx, hz)

    # Slope computation (meters per meter)
    step = (2.0 * WORLD_HALF) / (S - 1)
    dhdx = cv2.Sobel(h, cv2.CV_32F, 1, 0, ksize=3) / (8.0 * step)
    dhdz = cv2.Sobel(h, cv2.CV_32F, 0, 1, ksize=3) / (8.0 * step)
    slope = np.sqrt(dhdx * dhdx + dhdz * dhdz)

    # Multi-scale organic noise layers
    n_macro = fbm_2d(hx, hz, 0.032, 4, seed=201)
    n_mid   = fbm_2d(hx, hz, 0.14,  4, seed=202)
    n_fine  = fbm_2d(hx, hz, 0.58,  3, seed=203)
    n_micro = value_noise_2d(hx, hz, 1.85, seed=204)

    # 1) Lush Natural Meadow Grass (sunlit sage + warm olive + deep moss shadows, NOT neon cartoon green!)
    g_sun  = np.array([0.33, 0.45, 0.19], dtype=np.float32)
    g_mid  = np.array([0.22, 0.35, 0.15], dtype=np.float32)
    g_deep = np.array([0.14, 0.24, 0.11], dtype=np.float32)
    g_dry  = np.array([0.42, 0.41, 0.22], dtype=np.float32)

    t1 = smoothstep(0.28, 0.72, n_macro)[:, :, None]
    t2 = smoothstep(0.32, 0.75, n_mid)[:, :, None]
    grass_col = g_deep * (1.0 - t1) + g_mid * t1
    grass_col = grass_col * (1.0 - t2 * 0.65) + g_sun * (t2 * 0.65)
    # Warm sunlit hilltop dry grass tufts
    hill_dry = (smoothstep(1.1, 2.4, h) * smoothstep(0.45, 0.75, n_macro))[:, :, None]
    grass_col = grass_col * (1.0 - hill_dry * 0.45) + g_dry * (hill_dry * 0.45)
    # Micro grass blade shading
    grass_col *= (0.86 + 0.28 * n_fine[:, :, None]) * (0.94 + 0.12 * n_micro[:, :, None])
    grass_bump = n_mid * 0.12 + n_fine * 0.48 + n_micro * 0.40
    grass_rough = 0.90 + (n_fine - 0.5) * 0.08

    # 2) Packed Earth & Pebble Trail (warm natural loam + embedded gravel)
    d_dark = np.array([0.31, 0.25, 0.18], dtype=np.float32)
    d_warm = np.array([0.48, 0.40, 0.29], dtype=np.float32)
    pebble = smoothstep(0.62, 0.80, n_fine * 0.6 + n_micro * 0.4)
    dirt_col = d_dark * (1.0 - n_mid[:, :, None]) + d_warm * n_mid[:, :, None]
    dirt_col = dirt_col * (1.0 - pebble[:, :, None] * 0.25) + np.array([0.56, 0.53, 0.47], dtype=np.float32) * (pebble[:, :, None] * 0.25)
    dirt_bump = n_mid * 0.10 + n_fine * 0.40 + pebble * 0.35
    dirt_rough = 0.88 - pebble * 0.10 + (n_mid - 0.5) * 0.06

    # 3) Ancient Carved Stone Plaza (khử răng cưa smoothstep cho rãnh đá & chuyển tiếp viền mềm mại)
    px_rel = hx - PLAZA_CENTER[0]
    pz_rel = hz - PLAZA_CENTER[1]
    pr_rad = np.sqrt(px_rel * px_rel + pz_rel * pz_rel)
    pr_ang = np.arctan2(pz_rel, px_rel)
    ring_step = 1.25
    ring_id = np.floor(pr_rad / ring_step)
    ring_f = (pr_rad / ring_step) - ring_id
    d_ring_m = np.minimum(ring_f, 1.0 - ring_f) * ring_step
    arc_n = np.maximum(8.0, np.round((ring_id + 0.5) * 6.283185))
    ang_f = ((pr_ang + math.pi) / (2.0 * math.pi) * arc_n + (ring_id % 2) * 0.5) % 1.0
    arc_len_m = np.maximum(0.65, (2.0 * math.pi * np.maximum(pr_rad, 0.55)) / arc_n)
    d_ang_m = np.minimum(ang_f, 1.0 - ang_f) * arc_len_m
    # Khử răng cưa mượt theo mét (không dùng mask nhị phân cứng!)
    seam_r = 1.0 - smoothstep(0.030, 0.085, d_ring_m)
    seam_a = (1.0 - smoothstep(0.028, 0.080, d_ang_m)) * smoothstep(0.65, 1.25, pr_rad)
    outer_seam = 1.0 - smoothstep(0.035, 0.095, np.abs(pr_rad - (PLAZA_RADIUS - 0.65)))
    mortar = np.clip(np.maximum(np.maximum(seam_r, seam_a), outer_seam), 0.0, 1.0).astype(np.float32)
    # Border trim ring mềm mịn quanh vành sân
    trim_ring = (smoothstep(PLAZA_RADIUS - 1.35, PLAZA_RADIUS - 1.05, pr_rad) * (1.0 - smoothstep(PLAZA_RADIUS - 0.65, PLAZA_RADIUS - 0.40, pr_rad))).astype(np.float32)
    stone_var = value_noise_2d(ring_id, np.floor(((pr_ang + math.pi) / (2.0 * math.pi) * arc_n)), 1.0, seed=309)
    p_base = np.array([0.56, 0.55, 0.51], dtype=np.float32) * (0.88 + 0.22 * stone_var[:, :, None])
    p_base = p_base * (1.0 - trim_ring[:, :, None] * 0.28) + np.array([0.72, 0.66, 0.54], dtype=np.float32) * (trim_ring[:, :, None] * 0.28)
    # Moss creeping into mortar seams near outer plaza edge
    moss_seam = mortar * smoothstep(4.2, PLAZA_RADIUS, pr_rad)
    plaza_col = p_base * (1.0 - mortar[:, :, None] * 0.48) + np.array([0.20, 0.28, 0.14], dtype=np.float32) * (moss_seam[:, :, None] * 0.65)
    plaza_col *= (0.91 + 0.16 * n_fine[:, :, None])
    plaza_bump = (1.0 - mortar * 0.45) * (0.70 + 0.30 * n_fine)
    plaza_rough = 0.74 + mortar * 0.16 + (n_fine - 0.5) * 0.10

    # 4) Cliff / Embankment Rock Strata (exposed on steeper slopes & pond/shore banks)
    strata = 0.5 + 0.5 * np.sin(h * 5.2 + n_mid * 4.5)
    rk_lo = np.array([0.27, 0.26, 0.24], dtype=np.float32)
    rk_hi = np.array([0.48, 0.46, 0.42], dtype=np.float32)
    rock_col = rk_lo * (1.0 - strata[:, :, None]) + rk_hi * strata[:, :, None]
    rock_col *= (0.82 + 0.34 * n_fine[:, :, None])
    rock_bump = strata * 0.45 + n_fine * 0.40 + n_micro * 0.15
    rock_rough = 0.76 + (n_fine - 0.5) * 0.14

    # 5) Wet Shore Sand, Pebbles & Underwater Riverbed (around & below WATER_LEVEL_Y = -0.85m)
    shore_sand = np.array([0.52, 0.46, 0.34], dtype=np.float32) * (0.84 + 0.30 * n_fine[:, :, None])
    wet_bed = np.array([0.20, 0.25, 0.20], dtype=np.float32) * (0.80 + 0.36 * n_fine[:, :, None])
    wet_zone = 1.0 - smoothstep(WATER_LEVEL_Y - 0.10, WATER_LEVEL_Y + 0.52, h)
    deep_bed = 1.0 - smoothstep(WATER_LEVEL_Y - 1.15, WATER_LEVEL_Y - 0.08, h)
    shore_col = shore_sand * (1.0 - deep_bed[:, :, None]) + wet_bed * deep_bed[:, :, None]
    # Wet darkening right above waterline
    shore_col *= (1.0 - 0.28 * smoothstep(WATER_LEVEL_Y + 0.38, WATER_LEVEL_Y - 0.05, h)[:, :, None])
    shore_bump = n_fine * 0.55 + n_micro * 0.45
    shore_rough = 0.34 + 0.44 * smoothstep(WATER_LEVEL_Y - 0.05, WATER_LEVEL_Y + 0.48, h)

    # Composite all 5 biomes cleanly!
    rock_w = smoothstep(0.24, 0.54, slope) * (1.0 - plaza_m)
    king_ring_w = king_m * 0.55  # Subtle packed-earth sacred arena floor for 4 Corner Kings
    path_w = np.clip(np.maximum(road_m, king_ring_w), 0.0, 1.0) * (1.0 - plaza_m)

    col = grass_col.copy()
    bump = grass_bump.copy()
    rough = grass_rough.copy()

    # Blend roads/arenas
    w = path_w[:, :, None]
    col = col * (1.0 - w) + dirt_col * w
    bump = bump * (1.0 - path_w) + dirt_bump * path_w
    rough = rough * (1.0 - path_w) + dirt_rough * path_w

    # Blend rock slopes
    w = rock_w[:, :, None]
    col = col * (1.0 - w) + rock_col * w
    bump = bump * (1.0 - rock_w) + rock_bump * rock_w
    rough = rough * (1.0 - rock_w) + rock_rough * rock_w

    # Blend wet shore & riverbed
    w = wet_zone[:, :, None]
    col = col * (1.0 - w) + shore_col * w
    bump = bump * (1.0 - wet_zone) + shore_bump * wet_zone
    rough = rough * (1.0 - wet_zone) + shore_rough * wet_zone

    # Blend central stone plaza on top (crisp!)
    w = plaza_m[:, :, None]
    col = col * (1.0 - w) + plaza_col * w
    bump = bump * (1.0 - plaza_m) + plaza_bump * plaza_m
    rough = rough * (1.0 - plaza_m) + plaza_rough * plaza_m

    # Ambient Occlusion: cavity darkening on steep banks, mortar seams, and stream bed
    ao = np.clip(1.0 - slope * 0.28 - mortar * plaza_m * 0.35 - deep_bed * 0.22 - (1.0 - n_fine) * 0.12, 0.42, 1.0)

    save_pbr_set("terrain", col, bump, rough, ao, normal_strength=0.85)


def build_prop_pbr_textures():
    print("=== 2. Building Modular Prop PBR Textures (512x512) ===")
    S = 512
    u = np.linspace(0.0, 1.0, S, dtype=np.float32)
    gx, gy = np.meshgrid(u, u)

    # 1) Rock / Boulder PBR (layered weathered granite + subtle moss patches)
    rn1 = fbm_2d(gx, gy, 5.0, 4, seed=401)
    rn2 = fbm_2d(gx, gy, 18.0, 3, seed=402)
    cracks = smoothstep(0.45, 0.52, np.abs(fbm_2d(gx, gy, 9.0, 3, seed=403) - 0.5) * 2.0)
    rk_c = np.array([0.33, 0.32, 0.30], dtype=np.float32) * (0.72 + 0.56 * rn1[:, :, None])
    rk_c *= (0.76 + 0.32 * rn2[:, :, None]) * (0.68 + 0.32 * cracks[:, :, None])
    # Top-half subtle moss hint
    moss = smoothstep(0.55, 0.82, rn1 * 0.7 + gy * 0.35)
    rk_c = rk_c * (1.0 - moss[:, :, None] * 0.42) + np.array([0.20, 0.31, 0.14], dtype=np.float32) * (moss[:, :, None] * 0.42)
    rk_bump = rn1 * 0.45 + rn2 * 0.35 + cracks * 0.20
    rk_rough = 0.78 + (rn2 - 0.5) * 0.18 + moss * 0.10
    rk_ao = np.clip(0.55 + 0.45 * cracks * (0.7 + 0.3 * rn1), 0.35, 1.0)
    save_pbr_set("rock", rk_c, rk_bump, rk_rough, rk_ao, normal_strength=3.2)

    # 2) Tree Bark PBR (vertical fibrous ridges + knots)
    bn1 = fbm_2d(gx * 4.5, gy * 0.85, 6.0, 4, seed=501)
    bn2 = fbm_2d(gx * 10.0, gy * 1.8, 8.0, 3, seed=502)
    furrow = smoothstep(0.25, 0.75, bn1 * 0.65 + bn2 * 0.35)
    bk_c = np.array([0.16, 0.11, 0.08], dtype=np.float32) * (1.0 - furrow[:, :, None]) + np.array([0.34, 0.26, 0.19], dtype=np.float32) * furrow[:, :, None]
    bk_rough = 0.86 + (1.0 - furrow) * 0.10
    bk_ao = np.clip(0.50 + 0.50 * furrow, 0.35, 1.0)
    save_pbr_set("bark", bk_c, furrow, bk_rough, bk_ao, normal_strength=3.4)

    # 3) Tree Foliage / Canopy Cluster PBR (rich multi-tone Xianxia emerald-jade leaves, matte roughness)
    fn1 = fbm_2d(gx, gy, 7.0, 4, seed=601)
    fn2 = fbm_2d(gx, gy, 24.0, 3, seed=602)
    leaf_dot = smoothstep(0.32, 0.68, fn2)
    fl_c = np.array([0.11, 0.25, 0.10], dtype=np.float32) * (1.0 - fn1[:, :, None]) + np.array([0.28, 0.46, 0.17], dtype=np.float32) * fn1[:, :, None]
    fl_c *= (0.78 + 0.40 * leaf_dot[:, :, None])
    fl_rough = 0.74 + (1.0 - leaf_dot) * 0.18
    fl_ao = np.clip(0.55 + 0.45 * leaf_dot, 0.40, 1.0)
    save_pbr_set("foliage", fl_c, fn1 * 0.35 + leaf_dot * 0.65, fl_rough, fl_ao, normal_strength=2.6)

    # 4) Carved Stone Bridge PBR (ashlar stone blocks + subtle moss)
    row_i = np.floor(gy * 8.0)
    col_f = (gx * 4.0 + (row_i % 2) * 0.5) % 1.0
    row_f = (gy * 8.0) % 1.0
    st_seam = ((col_f < 0.04) | (col_f > 0.96) | (row_f < 0.06) | (row_f > 0.94)).astype(np.float32)
    sn = fbm_2d(gx, gy, 10.0, 4, seed=701)
    st_c = np.array([0.56, 0.54, 0.50], dtype=np.float32) * (0.80 + 0.34 * sn[:, :, None]) * (1.0 - st_seam[:, :, None] * 0.45)
    st_bump = (1.0 - st_seam * 0.75) * (0.65 + 0.35 * sn)
    st_rough = 0.74 + st_seam * 0.20 + (sn - 0.5) * 0.12
    st_ao = np.clip(1.0 - st_seam * 0.48 - (1.0 - sn) * 0.15, 0.40, 1.0)
    save_pbr_set("stone_bridge", st_c, st_bump, st_rough, st_ao, normal_strength=3.0)

    # 5) Weathered Timber Pier PBR (planks + wood grain)
    pl_f = (gx * 6.0) % 1.0
    pl_seam = ((pl_f < 0.035) | (pl_f > 0.965)).astype(np.float32)
    grain = fbm_2d(gx * 16.0, gy * 2.0, 4.0, 4, seed=801)
    wd_c = np.array([0.38, 0.27, 0.18], dtype=np.float32) * (0.74 + 0.44 * grain[:, :, None]) * (1.0 - pl_seam[:, :, None] * 0.55)
    wd_bump = (1.0 - pl_seam * 0.80) * (0.55 + 0.45 * grain)
    wd_rough = 0.78 + pl_seam * 0.18 + (1.0 - grain) * 0.10
    wd_ao = np.clip(1.0 - pl_seam * 0.50 - (1.0 - grain) * 0.14, 0.40, 1.0)
    save_pbr_set("wood_pier", wd_c, wd_bump, wd_rough, wd_ao, normal_strength=2.8)


def main():
    build_terrain_pbr_and_heightfield()
    build_prop_pbr_textures()
    print("\n[DONE] Unified heightfield & all PBR maps generated in:", OUT_DIR)


if __name__ == "__main__":
    main()
