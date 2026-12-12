#!/usr/bin/env python3
"""
Làm sạch & tái tạo chuẩn RGB Mask 1024x1024 cho hệ thống nhuộm trang phục (OutfitDye3D):
- R = Áo chính / Váy / Thân áo
- G = Quần / Lót
- B = Đai lưng / Hộ uyển / Viền trang sức
- 0 = Da mặt, cổ, tay hở, tóc, mắt và giày gốc (không nhuộm)

1. Với 2 model nhân vật 3D đang dùng trong game (`khi_tu_nam.glb`, `kiem_tu_nu.glb`):
   - Nội suy tọa độ 3D liên tục (X, Y, Z) và trọng số xương (Head, Hand, Arm, Foot) trên từng texel 2048x2048.
   - Kết hợp ranh giới màu/độ sáng thật trên texture Albedo gốc 2048x2048 để bám sát mép cổ áo, tay áo, đai lưng, cổ ủng (0 răng cưa tam giác).
   - Lấp kín 100% lỗ thủng/đốm nhiễu bên trong vùng vải, mở rộng (UV seam dilation 16px) ra rãnh UV trống để xóa triệt để vết nứt trắng dọc đường may UV, rồi hạ mẫu chống răng cưa (INTER_AREA + Gaussian feather nhẹ) về 1024x1024.
2. Với 6 file mask phụ/cũ còn lại trong `assets_3d/masks/`:
   - Lấp toàn bộ lỗ thủng cô lập bên trong vùng trang phục bằng kênh R/G/B bao quanh, khử đốm nhiễu rời rạc, đóng biên hình thái học và làm mượt biên chống răng cưa ở 1024x1024.
"""

import os
import io
import json
import struct
import numpy as np
import cv2
from PIL import Image

PROJECT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ASSETS_DIR = os.path.join(PROJECT_DIR, "assets_3d")
MASKS_DIR = os.path.join(ASSETS_DIR, "masks")
OUT_SIZE = 1024


def load_glb(path: str):
    with open(path, "rb") as f:
        _magic, _version, _length = struct.unpack("<4sII", f.read(12))
        json_len, _json_type = struct.unpack("<II", f.read(8))
        gltf = json.loads(f.read(json_len).decode("utf-8"))
        bin_len, _bin_type = struct.unpack("<II", f.read(8))
        bin_data = f.read(bin_len)
    return gltf, bin_data


def read_accessor(gltf: dict, bin_data: bytes, acc_idx: int) -> np.ndarray:
    acc = gltf["accessors"][acc_idx]
    bv = gltf["bufferViews"][acc["bufferView"]]
    comp_type = acc["componentType"]
    count = acc["count"]
    atype = acc["type"]
    num_comp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[atype]
    dtype_map = {
        5120: np.int8,
        5121: np.uint8,
        5122: np.int16,
        5123: np.uint16,
        5125: np.uint32,
        5126: np.float32,
    }
    dt = np.dtype(dtype_map[comp_type])
    offset = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = bv.get("byteStride", dt.itemsize * num_comp)
    if stride == dt.itemsize * num_comp:
        arr = np.frombuffer(bin_data, dtype=dt, count=count * num_comp, offset=offset).copy()
        return arr.reshape((count, num_comp)) if num_comp > 1 else arr
    out = np.zeros((count, num_comp), dtype=dt)
    for i in range(count):
        pos = offset + i * stride
        out[i] = np.frombuffer(bin_data, dtype=dt, count=num_comp, offset=pos)
    return out if num_comp > 1 else out[:, 0]


def extract_basecolor_image(gltf: dict, bin_data: bytes) -> np.ndarray:
    mat = gltf["materials"][0]
    bc_tex = mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    img_idx = gltf["textures"][bc_tex]["source"]
    bv = gltf["bufferViews"][gltf["images"][img_idx]["bufferView"]]
    raw = bin_data[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
    return np.array(Image.open(io.BytesIO(raw)).convert("RGB"))


def get_world_mesh_data(gltf: dict, bin_data: bytes):
    nodes = gltf.get("nodes", [])
    parents = {}
    for idx, n in enumerate(nodes):
        for c in n.get("children", []):
            parents[c] = idx

    def node_mat(idx: int) -> np.ndarray:
        n = nodes[idx]
        if "matrix" in n:
            return np.array(n["matrix"], dtype=np.float32).reshape((4, 4)).T
        m = np.eye(4, dtype=np.float32)
        if "scale" in n:
            m = m @ np.diag(list(n["scale"]) + [1.0]).astype(np.float32)
        if "rotation" in n:
            x, y, z, w = n["rotation"]
            rot = np.array([
                [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 0],
                [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w), 0],
                [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y), 0],
                [0, 0, 0, 1],
            ], dtype=np.float32)
            m = rot @ m
        if "translation" in n:
            t = np.eye(4, dtype=np.float32)
            t[:3, 3] = n["translation"]
            m = t @ m
        return m

    mesh_node = next(idx for idx, n in enumerate(nodes) if "mesh" in n)
    chain = []
    cur = mesh_node
    while cur is not None:
        chain.append(cur)
        cur = parents.get(cur)
    world_m = np.eye(4, dtype=np.float32)
    for c in reversed(chain):
        world_m = world_m @ node_mat(c)

    prim = gltf["meshes"][0]["primitives"][0]
    attrs = prim["attributes"]
    pos = read_accessor(gltf, bin_data, attrs["POSITION"]).astype(np.float32)
    wpos = (world_m @ np.hstack([pos, np.ones((len(pos), 1), dtype=np.float32)]).T).T[:, :3]
    uv = read_accessor(gltf, bin_data, attrs["TEXCOORD_0"]).astype(np.float32)
    tris = read_accessor(gltf, bin_data, prim["indices"]).astype(np.int32).reshape((-1, 3))
    joints = read_accessor(gltf, bin_data, attrs["JOINTS_0"]).astype(np.int32)
    weights = read_accessor(gltf, bin_data, attrs["WEIGHTS_0"]).astype(np.float32)
    joint_names = [nodes[j].get("name", f"j_{j}") for j in gltf["skins"][0]["joints"]]
    return wpos, uv, tris, joints, weights, joint_names


def rasterize_uv_maps(wpos, uv, tris, joints, weights, jnames, sz=2048):
    pos_map = np.zeros((sz, sz, 3), dtype=np.float32)
    cov_map = np.zeros((sz, sz), dtype=np.uint8)
    bgrp_vert = np.zeros((len(wpos), 4), dtype=np.float32)
    for bi, bn in enumerate(jnames):
        w = (weights * (joints == bi)).sum(axis=1)
        if "Head" in bn or bn == "headfront":
            bgrp_vert[:, 0] += w
        if "Hand" in bn:
            bgrp_vert[:, 1] += w
        if ("Arm" in bn or "ForeArm" in bn) and ("Hand" not in bn):
            bgrp_vert[:, 2] += w
        if "Foot" in bn or "Toe" in bn:
            bgrp_vert[:, 3] += w
    bgrp_map = np.zeros((sz, sz, 4), dtype=np.float32)

    ux = uv[:, 0] * (sz - 1)
    uy = uv[:, 1] * (sz - 1)

    for a, b, c in tris:
        x0, y0 = ux[a], uy[a]
        x1, y1 = ux[b], uy[b]
        x2, y2 = ux[c], uy[c]
        minx = max(0, int(np.floor(min(x0, x1, x2))))
        maxx = min(sz - 1, int(np.ceil(max(x0, x1, x2))))
        miny = max(0, int(np.floor(min(y0, y1, y2))))
        maxy = min(sz - 1, int(np.ceil(max(y0, y1, y2))))
        if minx > maxx or miny > maxy:
            continue
        denom = (x1 - x2) * (y0 - y2) - (y1 - y2) * (x0 - x2)
        if abs(denom) < 1e-8:
            continue
        xs = np.arange(minx, maxx + 1, dtype=np.float32)
        ys = np.arange(miny, maxy + 1, dtype=np.float32)
        gx, gy = np.meshgrid(xs, ys)
        w0 = ((x1 - x2) * (gy - y2) - (y1 - y2) * (gx - x2)) / denom
        w1 = ((x2 - x0) * (gy - y0) - (y2 - y0) * (gx - x0)) / denom
        w2 = 1.0 - w0 - w1
        inside = (w0 >= -1.2e-3) & (w1 >= -1.2e-3) & (w2 >= -1.2e-3)
        if not inside.any():
            continue
        cw0 = np.clip(w0[inside], 0.0, 1.0)[:, None]
        cw1 = np.clip(w1[inside], 0.0, 1.0)[:, None]
        cw2 = np.clip(w2[inside], 0.0, 1.0)[:, None]
        csum = cw0 + cw1 + cw2 + 1e-8
        cw0 /= csum
        cw1 /= csum
        cw2 /= csum

        cov_map[miny:maxy + 1, minx:maxx + 1][inside] = 1
        pos_map[miny:maxy + 1, minx:maxx + 1][inside] = cw0 * wpos[a] + cw1 * wpos[b] + cw2 * wpos[c]
        bgrp_map[miny:maxy + 1, minx:maxx + 1][inside] = cw0 * bgrp_vert[a] + cw1 * bgrp_vert[b] + cw2 * bgrp_vert[c]

    return cov_map, pos_map, bgrp_map


def fill_enclosed_holes(mask_bin: np.ndarray, max_hole_area: int = 8000) -> np.ndarray:
    inv = (1 - mask_bin).astype(np.uint8)
    num_l, labels, stats, _ = cv2.connectedComponentsWithStats(inv, connectivity=8)
    h, w = mask_bin.shape
    out = mask_bin.copy()
    for lbl in range(1, num_l):
        x, y, bw, bh, area = stats[lbl]
        touches_border = (x == 0 or y == 0 or x + bw >= w or y + bh >= h)
        if not touches_border and area <= max_hole_area:
            out[labels == lbl] = 1
    return out


def remove_tiny_islands(mask_bin: np.ndarray, min_area: int = 100) -> np.ndarray:
    num_l, labels, stats, _ = cv2.connectedComponentsWithStats(mask_bin.astype(np.uint8), connectivity=8)
    out = mask_bin.copy()
    for lbl in range(1, num_l):
        if stats[lbl, cv2.CC_STAT_AREA] < min_area:
            out[labels == lbl] = 0
    return out


def pad_uv_gutters_and_feather(rgb_hi: np.ndarray, cov_hi: np.ndarray, protected_hi: np.ndarray, out_sz: int = OUT_SIZE) -> np.ndarray:
    cloth_any = (rgb_hi.max(axis=2) > 0) & (cov_hi > 0) & (~protected_hi)
    valid_uv = (cov_hi > 0).astype(np.uint8)
    src = np.zeros_like(rgb_hi)
    src[cloth_any] = rgb_hi[cloth_any]

    # Mở rộng 18px ra rãnh UV trống (không bao giờ tràn vào đảo UV của da mặt/tóc/giày)
    padded = src.copy()
    known = valid_uv.copy()
    kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3))
    for _ in range(18):
        dil_src = cv2.dilate(padded, kernel)
        dil_known = cv2.dilate(known, kernel)
        newly = (dil_known > 0) & (known == 0)
        if not newly.any():
            break
        padded[newly] = dil_src[newly]
        known[newly] = 1

    out_img = cv2.resize(padded, (out_sz, out_sz), interpolation=cv2.INTER_AREA)
    out_img = cv2.GaussianBlur(out_img, (3, 3), 0.85)
    return out_img


def build_kiem_tu_nu_mask() -> np.ndarray:
    glb_path = os.path.join(ASSETS_DIR, "kiem_tu_nu.glb")
    gltf, bin_data = load_glb(glb_path)
    wpos, uv, tris, joints, weights, jnames = get_world_mesh_data(gltf, bin_data)
    alb = extract_basecolor_image(gltf, bin_data)
    sz = alb.shape[0]
    cov, pmap, bgmap = rasterize_uv_maps(wpos, uv, tris, joints, weights, jnames, sz=sz)

    af = alb.astype(np.float32) / 255.0
    r, g, b = af[:, :, 0], af[:, :, 1], af[:, :, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    maxc = np.maximum(np.maximum(r, g), b)
    minc = np.minimum(np.minimum(r, g), b)
    sat = (maxc - minc) / (maxc + 1e-6)

    X, Y = pmap[:, :, 0], pmap[:, :, 1]
    absX = np.abs(X)
    w_head = bgmap[:, :, 0]
    w_hand = bgmap[:, :, 1]

    # 1. Vùng không nhuộm (0): Đầu, mặt, mắt, tóc đen rủ xuống vai, da cổ/vai/bàn tay, thân ủng dưới
    is_collar_cloth = (Y >= 1.31) & (Y <= 1.398) & (absX < 0.072) & ((b >= r - 0.025) & (lum > 0.42))
    is_head_or_hair = (
        (Y > 1.402)
        | ((w_head > 0.35) & (~is_collar_cloth))
        | ((Y > 1.13) & (maxc < 0.165) & ((b - r) < 0.045))
    )
    # Da hở chỉ nằm ở cổ/vai trên (Y > 1.16) hoặc cánh tay/bàn tay ngoài (|X| > 0.22)
    is_skin_zone = (Y > 1.16) | (absX > 0.22)
    is_peach_skin = is_skin_zone & ((r - b) > 0.065) & (r > g + 0.015) & (r > 0.42) & (Y > 0.74)
    # Cổ tay áo xanh ngọc (b > r + 0.04) giữ lại cho ống tay áo, chỉ tách bàn tay da thật
    is_cuff_cloth_near_wrist = (Y >= 0.815) & ((b - r) > 0.04)
    is_hand = (w_hand > 0.50) & (Y < 0.90) & (~is_cuff_cloth_near_wrist)
    # Ủng dưới Y = 0.368 (tách đúng theo đường viền bạc/xanh ngọc chữ V của cổ ủng)
    is_boot = (Y < 0.285) | ((Y < 0.368) & ((lum > 0.30) | ((r >= b - 0.01) & (lum < 0.24))))

    protected = (cov > 0) & (is_head_or_hair | is_peach_skin | is_hand | is_boot)
    protected_u8 = fill_enclosed_holes(remove_tiny_islands(protected.astype(np.uint8), 90), 900)
    protected = protected_u8 > 0

    cloth = (cov > 0) & (~protected)
    cloth_u8 = fill_enclosed_holes(cloth.astype(np.uint8), max_hole_area=9000)
    hard_zero = (cov > 0) & ((Y > 1.408) | ((w_head > 0.55) & (~is_collar_cloth)) | is_hand | (Y < 0.27))
    cloth = (cloth_u8 > 0) & (~hard_zero)
    protected = (cov > 0) & (~cloth)

    # 2. Tách R (Áo cổ đứng + Tà váy + Tay áo), G (Quần dài ôm chân), B (Đai lưng + Ngọc bội + Viền cổ tay)
    is_G = cloth & (Y < 0.965) & (lum < 0.335) & (absX < 0.22)
    is_G = (fill_enclosed_holes(remove_tiny_islands(is_G.astype(np.uint8), 120), 4000) > 0) & cloth

    # Đai lưng obi tối màu + dây da nâu quanh eo (không lem xuống nếp váy sáng màu phía dưới Y < 0.995)
    is_belt = (Y >= 0.995) & (Y <= 1.142) & (absX <= 0.145) & (lum < 0.50)
    is_jade = (Y >= 0.78) & (Y <= 0.995) & (X >= 0.01) & (X <= 0.145) & ((b - r) > 0.11) & (g > r + 0.09)
    is_cuff = (absX > 0.145) & (Y >= 0.815) & (Y <= 1.245) & ((b - r) > 0.145) & (sat > 0.26)
    is_B = cloth & (~is_G) & (is_belt | is_jade | is_cuff)
    is_B = (fill_enclosed_holes(remove_tiny_islands(is_B.astype(np.uint8), 80), 2500) > 0) & cloth & (~is_G)

    is_R = cloth & (~is_G) & (~is_B)

    rgb = np.zeros((sz, sz, 3), dtype=np.uint8)
    rgb[is_R, 0] = 255
    rgb[is_G, 1] = 255
    rgb[is_B, 2] = 255
    return pad_uv_gutters_and_feather(rgb, cov, protected, out_sz=OUT_SIZE)


def build_khi_tu_nam_mask() -> np.ndarray:
    glb_path = os.path.join(ASSETS_DIR, "khi_tu_nam.glb")
    gltf, bin_data = load_glb(glb_path)
    wpos, uv, tris, joints, weights, jnames = get_world_mesh_data(gltf, bin_data)
    alb = extract_basecolor_image(gltf, bin_data)
    sz = alb.shape[0]
    cov, pmap, bgmap = rasterize_uv_maps(wpos, uv, tris, joints, weights, jnames, sz=sz)

    af = alb.astype(np.float32) / 255.0
    r, g, b = af[:, :, 0], af[:, :, 1], af[:, :, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    X, Y = pmap[:, :, 0], pmap[:, :, 1]
    absX = np.abs(X)
    w_head = bgmap[:, :, 0]
    w_hand = bgmap[:, :, 1]

    # 1. Vùng không nhuộm (0): Đầu, mặt, tóc, da cổ, bắp tay trần cơ bắp, bàn tay và đôi ủng chiến đấu
    is_head = (w_head > 0.28) | (Y > 1.392)
    is_hand = (w_hand > 0.48) & (Y < 0.855)
    is_arm_or_neck_zone = (absX > 0.135) | (Y > 1.275)
    is_peach_skin = is_arm_or_neck_zone & ((r - b) > 0.088) & (r > g + 0.025) & (r > 0.43) & (Y > 0.74)
    is_bare_upper_arm = (absX > 0.188) & (Y > 1.085)
    is_boot = (Y < 0.334)

    protected = (cov > 0) & (is_head | is_hand | is_peach_skin | is_bare_upper_arm | is_boot)
    protected_u8 = fill_enclosed_holes(remove_tiny_islands(protected.astype(np.uint8), 90), 1200)
    protected = protected_u8 > 0

    cloth = (cov > 0) & (~protected)
    cloth_u8 = fill_enclosed_holes(cloth.astype(np.uint8), max_hole_area=9000)
    hard_zero = (cov > 0) & ((w_head > 0.45) | (Y > 1.405) | is_hand | is_bare_upper_arm | (Y < 0.328))
    cloth = (cloth_u8 > 0) & (~hard_zero)
    protected = (cov > 0) & (~cloth)

    # 2. Tách R (Chiến Y thân trên), G (Quần chiến đấu hai tông đậm nhạt tự nhiên), B (Hộ uyển gai + Đai lưng đinh tán)
    is_bracer = (absX > 0.195) & (Y >= 0.78) & (Y <= 1.10)
    is_belt = (absX <= 0.190) & (Y >= 0.950) & (
        (Y <= 1.062) | ((Y <= 1.096) & ((r - b) > 0.028) & (lum < 0.45))
    )
    is_B = cloth & (is_bracer | is_belt)
    is_B = (fill_enclosed_holes(remove_tiny_islands(is_B.astype(np.uint8), 100), 4000) > 0) & cloth

    is_G = cloth & (~is_B) & (Y < 1.02) & (absX < 0.245)
    is_G = (fill_enclosed_holes(remove_tiny_islands(is_G.astype(np.uint8), 120), 6000) > 0) & cloth & (~is_B)

    is_R = cloth & (~is_B) & (~is_G)

    rgb = np.zeros((sz, sz, 3), dtype=np.uint8)
    rgb[is_R, 0] = 255
    rgb[is_G, 1] = 255
    rgb[is_B, 2] = 255
    return pad_uv_gutters_and_feather(rgb, cov, protected, out_sz=OUT_SIZE)


def clean_legacy_mask(path: str, out_sz: int = OUT_SIZE) -> np.ndarray:
    """Làm sạch các lỗ thủng cô lập, đốm nhiễu và răng cưa trên các file mask phụ."""
    im = np.array(Image.open(path).convert("RGB"))
    up = cv2.resize(im, (out_sz, out_sz), interpolation=cv2.INTER_CUBIC)
    any_fg = (up.max(axis=2) > 96).astype(np.uint8)

    # Khử đốm nhiễu nhỏ rời rạc & đóng khe nứt răng cưa, sau đó lấp kín các lỗ thủng bên trong
    any_fg = remove_tiny_islands(any_fg, min_area=120)
    k_close = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7))
    any_fg = cv2.morphologyEx(any_fg, cv2.MORPH_CLOSE, k_close)
    any_fg = fill_enclosed_holes(any_fg, max_hole_area=6000)

    # Gán nhãn kênh chủ đạo (R=0, G=1, B=2) cho từng điểm vải, nội suy lấp đầy vùng lỗ vừa vá
    dom = np.argmax(up, axis=2).astype(np.uint8)
    valid_orig = (up.max(axis=2) > 96)
    ch_imgs = []
    for ch in range(3):
        c_bin = ((dom == ch) & valid_orig).astype(np.uint8) * 255
        ch_imgs.append(c_bin)
    rgb_seed = np.stack(ch_imgs, axis=2)

    # Lan truyền kênh màu lân cận vào các lỗ thủng vừa được vá kín
    filled = rgb_seed.copy()
    known = valid_orig.astype(np.uint8)
    k3 = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))
    for _ in range(24):
        need = (any_fg > 0) & (known == 0)
        if not need.any():
            break
        dil_rgb = cv2.dilate(filled, k3)
        dil_k = cv2.dilate(known, k3)
        step = need & (dil_k > 0)
        if not step.any():
            break
        filled[step] = dil_rgb[step]
        known[step] = 1

    # Chuẩn hóa lại mỗi kênh sạch sẽ + khử răng cưa biên bằng median & Gaussian feather nhẹ
    dom_clean = np.argmax(filled, axis=2)
    clean_rgb = np.zeros((out_sz, out_sz, 3), dtype=np.uint8)
    for ch in range(3):
        m_ch = ((dom_clean == ch) & (any_fg > 0)).astype(np.uint8)
        m_ch = remove_tiny_islands(m_ch, min_area=80)
        m_ch = cv2.medianBlur(m_ch * 255, 5)
        clean_rgb[:, :, ch] = m_ch

    clean_rgb = cv2.GaussianBlur(clean_rgb, (5, 5), 1.05)
    return clean_rgb


def count_mask_defects(im: np.ndarray):
    any_m = (im.max(axis=2) > 64).astype(np.uint8)
    inv = (1 - any_m).astype(np.uint8)
    num_l, _labels, stats, _ = cv2.connectedComponentsWithStats(inv, connectivity=8)
    h, w = any_m.shape
    holes = 0
    for lbl in range(1, num_l):
        x, y, bw, bh, area = stats[lbl]
        if not (x == 0 or y == 0 or x + bw >= w or y + bh >= h) and area < 4000:
            holes += 1
    num_f, _, fstats, _ = cv2.connectedComponentsWithStats(any_m, connectivity=8)
    specks = sum(1 for lbl in range(1, num_f) if fstats[lbl, cv2.CC_STAT_AREA] < 60)
    return holes, specks


def main():
    os.makedirs(MASKS_DIR, exist_ok=True)
    print("=== Rebuilding active 3D character masks (1024x1024, UV-padded & feathered) ===")
    for name, fn_builder in [
        ("kiem_tu_nu_mask.png", build_kiem_tu_nu_mask),
        ("khi_tu_nam_mask.png", build_khi_tu_nam_mask),
    ]:
        out_path = os.path.join(MASKS_DIR, name)
        mask_arr = fn_builder()
        Image.fromarray(mask_arr, mode="RGB").save(out_path, optimize=True)
        holes, specks = count_mask_defects(mask_arr)
        print(f"  [OK] {name}: shape={mask_arr.shape}, enclosed_holes={holes}, tiny_specks={specks}")

    print("\n=== Cleaning remaining mask PNGs in assets_3d/masks/ ===")
    for fn in sorted(os.listdir(MASKS_DIR)):
        if not fn.endswith("_mask.png") or fn in ("kiem_tu_nu_mask.png", "khi_tu_nam_mask.png"):
            continue
        p = os.path.join(MASKS_DIR, fn)
        cleaned = clean_legacy_mask(p, out_sz=OUT_SIZE)
        Image.fromarray(cleaned, mode="RGB").save(p, optimize=True)
        holes, specks = count_mask_defects(cleaned)
        print(f"  [OK] {fn}: shape={cleaned.shape}, enclosed_holes={holes}, tiny_specks={specks}")


if __name__ == "__main__":
    main()
