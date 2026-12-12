#!/usr/bin/env python3
"""
PHA 4 — Sinh cặp RGB Mask 1024x1024 khớp 100% UV mới của `khi_tu_nam.glb` & `kiem_tu_nu.glb`
(model áo dài Tiên Hiệp đã chuẩn hóa 55-bone Mixamo + 24 animation thống nhất):
- 0 (Đen) : Khuôn mặt, mắt, da cổ, tóc búi & trâm cài, toàn bộ bao tay/găng tay (từ cổ tay áo xuống đầu ngón tay) và đôi ủng dưới cổ chân (không bao giờ lem màu).
- R (Đỏ)  : Áo choàng ngoài dài (thân áo, ống tay áo trên, vạt tà áo xẻ trước & sau).
- G (Lục) : Quần trong (từ hông xuống cổ ủng) & lớp áo lót vạt chéo ngực trong.
- B (Lam) : Đai lưng thắt eo + toàn bộ viền trắng cổ áo, viền dọc tà xẻ trước & viền gấu áo dài!
"""

import os
import io
import json
import struct
import math
import numpy as np
import cv2
from PIL import Image

PROJECT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ASSETS_DIR = os.path.join(PROJECT_DIR, "assets_3d")
MASKS_DIR = os.path.join(ASSETS_DIR, "masks")
PROCESSED_DIR = os.path.join(ASSETS_DIR, "raw_meshy", "processed")
ARTIFACT_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630"
OUT_SIZE = 1024


def load_glb(path: str):
    with open(path, "rb") as f:
        _m, _v, _l = struct.unpack("<4sII", f.read(12))
        jl, _jt = struct.unpack("<II", f.read(8))
        gltf = json.loads(f.read(jl).decode("utf-8"))
        bl, _bt = struct.unpack("<II", f.read(8))
        bdata = f.read(bl)
    return gltf, bdata


def read_accessor(gltf: dict, bdata: bytes, acc_idx: int) -> np.ndarray:
    acc = gltf["accessors"][acc_idx]
    bv = gltf["bufferViews"][acc["bufferView"]]
    nc = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[acc["type"]]
    dt = np.dtype({5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[acc["componentType"]])
    off = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = bv.get("byteStride", dt.itemsize * nc)
    if stride == dt.itemsize * nc:
        arr = np.frombuffer(bdata, dtype=dt, count=acc["count"] * nc, offset=off).copy()
        return arr.reshape((acc["count"], nc)) if nc > 1 else arr
    out = np.zeros((acc["count"], nc), dtype=dt)
    for i in range(acc["count"]):
        out[i] = np.frombuffer(bdata, dtype=dt, count=nc, offset=off + i * stride)
    return out if nc > 1 else out[:, 0]


def extract_basecolor(gltf: dict, bdata: bytes) -> np.ndarray:
    bc_t = gltf["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    img_idx = gltf["textures"][bc_t]["source"]
    bv = gltf["bufferViews"][gltf["images"][img_idx]["bufferView"]]
    raw = bdata[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
    return np.array(Image.open(io.BytesIO(raw)).convert("RGB"))


def get_mesh_and_bones(gltf: dict, bdata: bytes):
    prim = gltf["meshes"][0]["primitives"][0]
    attrs = prim["attributes"]
    pos = read_accessor(gltf, bdata, attrs["POSITION"]).astype(np.float32)
    uv = read_accessor(gltf, bdata, attrs["TEXCOORD_0"]).astype(np.float32)
    tris = read_accessor(gltf, bdata, prim["indices"]).astype(np.int32).reshape((-1, 3))
    jnts = read_accessor(gltf, bdata, attrs["JOINTS_0"]).astype(np.int32)
    wgts = read_accessor(gltf, bdata, attrs["WEIGHTS_0"]).astype(np.float32)
    nodes = gltf["nodes"]
    jnames = [nodes[j].get("name", f"j_{j}") for j in gltf["skins"][0]["joints"]]
    return pos, uv, tris, jnts, wgts, jnames


def rasterize_uv_maps(pos, uv, tris, jnts, wgts, jnames, sz=2048):
    pos_map = np.zeros((sz, sz, 3), dtype=np.float32)
    cov_map = np.zeros((sz, sz), dtype=np.uint8)
    # Bone groups: 0=Head/Neck, 1=Hand/Fingers, 2=Foot/Toe, 3=Leg/UpLeg
    bgrp = np.zeros((len(pos), 4), dtype=np.float32)
    for bi, bn in enumerate(jnames):
        w = (wgts * (jnts == bi)).sum(axis=1)
        if "Head" in bn:
            bgrp[:, 0] += w
        if "Hand" in bn:
            bgrp[:, 1] += w
        if "Foot" in bn or "Toe" in bn:
            bgrp[:, 2] += w
        if "UpLeg" in bn or bn.endswith("LeftLeg") or bn.endswith("RightLeg"):
            bgrp[:, 3] += w
    bg_map = np.zeros((sz, sz, 4), dtype=np.float32)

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
        cw0 /= csum; cw1 /= csum; cw2 /= csum
        cov_map[miny:maxy + 1, minx:maxx + 1][inside] = 1
        pos_map[miny:maxy + 1, minx:maxx + 1][inside] = cw0 * pos[a] + cw1 * pos[b] + cw2 * pos[c]
        bg_map[miny:maxy + 1, minx:maxx + 1][inside] = cw0 * bgrp[a] + cw1 * bgrp[b] + cw2 * bgrp[c]
    return cov_map, pos_map, bg_map


def fill_enclosed_holes(mask_bin: np.ndarray, max_hole_area: int = 8000) -> np.ndarray:
    inv = (1 - mask_bin).astype(np.uint8)
    num_l, labels, stats, _ = cv2.connectedComponentsWithStats(inv, connectivity=8)
    h, w = mask_bin.shape
    out = mask_bin.copy()
    for lbl in range(1, num_l):
        x, y, bw, bh, area = stats[lbl]
        if not (x == 0 or y == 0 or x + bw >= w or y + bh >= h) and area <= max_hole_area:
            out[labels == lbl] = 1
    return out


def remove_tiny_islands(mask_bin: np.ndarray, min_area: int = 80) -> np.ndarray:
    num_l, labels, stats, _ = cv2.connectedComponentsWithStats(mask_bin.astype(np.uint8), connectivity=8)
    out = mask_bin.copy()
    for lbl in range(1, num_l):
        if stats[lbl, cv2.CC_STAT_AREA] < min_area:
            out[labels == lbl] = 0
    return out


def pad_and_feather(rgb_hi: np.ndarray, cov_hi: np.ndarray, protected_hi: np.ndarray, out_sz: int = OUT_SIZE) -> np.ndarray:
    cloth_any = (rgb_hi.max(axis=2) > 0) & (cov_hi > 0) & (~protected_hi)
    valid_uv = (cov_hi > 0).astype(np.uint8)
    src = np.zeros_like(rgb_hi)
    src[cloth_any] = rgb_hi[cloth_any]

    padded = src.copy()
    known = valid_uv.copy()
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3))
    for _ in range(18):
        dil_s = cv2.dilate(padded, k)
        dil_k = cv2.dilate(known, k)
        newly = (dil_k > 0) & (known == 0)
        if not newly.any():
            break
        padded[newly] = dil_s[newly]
        known[newly] = 1

    out = cv2.resize(padded, (out_sz, out_sz), interpolation=cv2.INTER_AREA)
    out = cv2.GaussianBlur(out, (3, 3), 0.85)
    return out


def build_long_robe_mask(glb_path: str, belt_y_min: float = 0.920, belt_y_max: float = 1.036, glove_s_cut: float = 0.435):
    gltf, bdata = load_glb(glb_path)
    pos, uv, tris, jnts, wgts, jnames = get_mesh_and_bones(gltf, bdata)
    alb = extract_basecolor(gltf, bdata)
    sz = alb.shape[0]
    cov, pmap, bg = rasterize_uv_maps(pos, uv, tris, jnts, wgts, jnames, sz=sz)

    af = alb.astype(np.float32) / 255.0
    r, g, b = af[:, :, 0], af[:, :, 1], af[:, :, 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    X, Y, Z = pmap[:, :, 0], pmap[:, :, 1], pmap[:, :, 2]
    absX = np.abs(X)
    w_head = bg[:, :, 0]
    w_hand = bg[:, :, 1]
    w_foot = bg[:, :, 2]

    # 1. Vùng KHÔNG NHUỘM (0): Đầu, mặt, mắt, tóc, trâm cài, da cổ, toàn bộ bao tay/găng tay và đôi ủng dưới
    is_head_hair = (w_head > 0.22) | (Y > 1.392)
    is_neck_skin = (Y > 1.28) & (absX < 0.11) & ((r - b) > 0.055) & (r > g + 0.015) & (r > 0.35)
    # Tóc gáy đen phía sau cổ (Y > 1.35, Z < 0.02, tối màu)
    is_nape_hair = (Y > 1.355) & (Z < 0.04) & (lum < 0.16)
    # Toàn bộ vùng bao tay / hộ uyển / găng tay: cắt thẳng góc vuông với trục cẳng tay ngay tại mép gấu tay áo (s >= glove_s_cut)
    # Trục cẳng tay A-pose: khuỷu tay (0.289, 1.115) -> cổ tay (0.432, 0.950)
    dx_f, dy_f = (0.432 - 0.289), (0.950 - 1.115)
    len2_f = dx_f * dx_f + dy_f * dy_f
    s_forearm = ((absX - 0.289) * dx_f + (Y - 1.115) * dy_f) / len2_f
    is_glove = (w_hand > 0.05) | ((absX > 0.305) & (Y > 0.72) & (Y < 1.12) & (s_forearm >= glove_s_cut))
    # Đôi ủng dưới chân (tránh chạm vào gấu áo dài nằm xung quanh ở bán kính ngoài!)
    # Ở model mới: gấu áo dài dừng ở Y ~ 0.19..0.22 bên ngoài ống quần, còn ống ủng bọc sát xương cổ chân/bàn chân (w_foot > 0.20 hoặc Y < 0.175)
    is_boot = (Y < 0.175) | ((w_foot > 0.22) & (Y < 0.30) & (lum < 0.36))

    protected = (cov > 0) & (is_head_hair | is_neck_skin | is_nape_hair | is_glove | is_boot)
    protected_u8 = fill_enclosed_holes(remove_tiny_islands(protected.astype(np.uint8), 80), 900)
    protected = protected_u8 > 0

    cloth = (cov > 0) & (~protected)
    cloth_u8 = fill_enclosed_holes(cloth.astype(np.uint8), max_hole_area=9000)
    hard_zero = (cov > 0) & ((w_head > 0.35) | (Y > 1.402) | is_neck_skin | is_glove | (Y < 0.165))
    cloth = (cloth_u8 > 0) & (~hard_zero)
    protected = (cov > 0) & (~cloth)

    # 2. Kênh B (Lam) = Đai lưng thắt eo + Viền trắng cổ áo, viền dọc tà xẻ trước & viền gấu áo dài!
    #    - Viền trắng/ngà đặc trưng của áo dài Tiên Hiệp: lum > 0.42 (vải áo chính xanh đen chỉ lum ~ 0.10..0.24!)
    #    - Đai lưng thắt eo: Y in [0.922, 1.036] và |X| < 0.195 (tách sạch theo nếp đai ngang)
    is_white_trim = cloth & (lum > 0.40) & (Y < 1.39) & (Y > 0.16)
    is_waist_belt = cloth & (Y >= belt_y_min) & (Y <= belt_y_max) & (absX < 0.20)
    is_B = is_white_trim | is_waist_belt
    is_B = (fill_enclosed_holes(remove_tiny_islands(is_B.astype(np.uint8), 60), 2200) > 0) & cloth

    # 3. Kênh G (Lục) = Quần trong nằm gọn bên trong khe xẻ trước (không lem ra mép ngoài tà áo khoác!)
    #    + lớp áo lót vạt chéo cổ chữ V giữa 2 dải viền trắng trước ngực
    x_slit_front = 0.044 + np.maximum(0.0, belt_y_min - Y) * 0.135
    in_front_slit = (Y >= 0.175) & (Y < belt_y_min) & (absX < x_slit_front) & (Z > -0.045)
    # Lớp vạt lót trong cổ chữ V phía trên đai lưng (giữa 2 dải viền trắng trước ngực)
    x_chest_inner = 0.044 + np.maximum(0.0, 1.34 - Y) * 0.036
    in_chest_inner = (Y > belt_y_max) & (Y < 1.36) & (absX < x_chest_inner) & (Z > 0.045)

    is_G = cloth & (~is_B) & (in_front_slit | in_chest_inner)
    is_G = (fill_enclosed_holes(remove_tiny_islands(is_G.astype(np.uint8), 100), 3500) > 0) & cloth & (~is_B)

    # 4. Kênh R (Đỏ) = Toàn bộ áo khoác dài bên ngoài, vai áo, ống tay áo & vạt tà áo dài!
    is_R = cloth & (~is_B) & (~is_G)

    rgb = np.zeros((sz, sz, 3), dtype=np.uint8)
    rgb[is_R, 0] = 255
    rgb[is_G, 1] = 255
    rgb[is_B, 2] = 255
    mask_1024 = pad_and_feather(rgb, cov, protected, out_sz=OUT_SIZE)
    return mask_1024, pos, uv, tris, alb


def simulate_dye(alb, msk_1024, main_c, sub_c, trim_c):
    H, W = alb.shape[:2]
    m = cv2.resize(msk_1024, (W, H), interpolation=cv2.INTER_LINEAR).astype(np.float32) / 255.0
    base = alb.astype(np.float32) / 255.0
    def ss(e0, e1, x):
        t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)
    lum = base[:, :, 0] * 0.299 + base[:, :, 1] * 0.587 + base[:, :, 2] * 0.114
    lum_ad = lum * 0.35 + np.power(np.maximum(lum, 1e-4), 0.45) * 0.65
    base_curve = 0.38 + 0.88 * ss(0.04, 0.86, lum_ad)
    shade = np.clip(base_curve + (lum_ad - 0.42) * 0.20, 0.22, 1.32)[:, :, None]
    sheen = (np.power(ss(0.66, 0.99, lum_ad), 1.8) * 0.09)[:, :, None]
    dm = np.array(main_c)[None, None, :] * (shade + sheen)
    ds = np.array(sub_c)[None, None, :] * (shade + sheen)
    dt = np.array(trim_c)[None, None, :] * np.clip(shade * 1.06, 0.20, 1.42) + sheen * 0.75
    msum = m[:, :, 0] + m[:, :, 1] + m[:, :, 2]
    cov = ss(0.04, 0.62, msum)[:, :, None]
    inv_s = 1.0 / np.maximum(msum, 1e-4)
    tcol = dm * (m[:, :, 0] * inv_s)[:, :, None] + ds * (m[:, :, 1] * inv_s)[:, :, None] + dt * (m[:, :, 2] * inv_s)[:, :, None]
    out = base * (1.0 - cov * 0.96) + tcol * (cov * 0.96)
    return np.clip(out * 255.0, 0, 255).astype(np.uint8)


def render_ortho(pos, uv, tris, tex, back=False, W=320, H=540):
    img = np.full((H, W, 3), 24, dtype=np.uint8)
    zbuf = np.full((H, W), -1e9, dtype=np.float32)
    pts = pos.copy()
    if back:
        pts[:, 0] = -pts[:, 0]
        pts[:, 2] = -pts[:, 2]
    ymin, ymax = pts[:, 1].min(), pts[:, 1].max()
    scale = (H * 0.86) / max(1e-5, ymax - ymin)
    cx, cy = W * 0.5, H * 0.94
    sx = cx + pts[:, 0] * scale
    sy = cy - (pts[:, 1] - ymin) * scale
    sz = pts[:, 2]
    th, tw = tex.shape[:2]
    for a, b, c in tris:
        x0, y0, z0 = sx[a], sy[a], sz[a]
        x1, y1, z1 = sx[b], sy[b], sz[b]
        x2, y2, z2 = sx[c], sy[c], sz[c]
        area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if area >= 0:
            continue
        minx = max(0, int(np.floor(min(x0, x1, x2))))
        maxx = min(W - 1, int(np.ceil(max(x0, x1, x2))))
        miny = max(0, int(np.floor(min(y0, y1, y2))))
        maxy = min(H - 1, int(np.ceil(max(y0, y1, y2))))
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
        inside = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4)
        if not inside.any():
            continue
        z = w0 * z0 + w1 * z1 + w2 * z2
        sub_z = zbuf[miny:maxy + 1, minx:maxx + 1]
        win = inside & (z > sub_z)
        if not win.any():
            continue
        sub_z[win] = z[win]
        n = np.cross(pts[b] - pts[a], pts[c] - pts[a])
        nl = np.linalg.norm(n)
        ndotl = 0.58 + 0.42 * max(0.0, n[2] / nl) if nl > 1e-8 else 0.8
        u = (w0[win] * uv[a, 0] + w1[win] * uv[b, 0] + w2[win] * uv[c, 0]) % 1.0
        v = (w0[win] * uv[a, 1] + w1[win] * uv[b, 1] + w2[win] * uv[c, 1]) % 1.0
        tx = np.clip((u * (tw - 1)).astype(np.int32), 0, tw - 1)
        ty = np.clip((v * (th - 1)).astype(np.int32), 0, th - 1)
        img[miny:maxy + 1, minx:maxx + 1][win] = np.clip(tex[ty, tx].astype(np.float32) * ndotl, 0, 255).astype(np.uint8)
    return img


def main():
    os.makedirs(MASKS_DIR, exist_ok=True)
    presets = [
        ("HUYEN THIEN", [0.09, 0.10, 0.14], [0.34, 0.06, 0.11], [1.00, 0.83, 0.28]),
        ("THAI BACH",   [0.92, 0.96, 1.00], [0.08, 0.20, 0.42], [0.30, 0.92, 1.00]),
        ("PHUONG HOANG",[0.58, 0.06, 0.09], [0.13, 0.08, 0.10], [1.00, 0.62, 0.12]),
        ("CUU U MA TON",[0.09, 0.05, 0.11], [0.48, 0.04, 0.12], [1.00, 0.16, 0.32]),
    ]
    for glb_rel, mask_name, tag, bmin, bmax, gcut in [
        (os.path.join(PROCESSED_DIR, "nam_unified.glb"), "khi_tu_nam_mask.png", "nam", 0.922, 1.036, 0.435),
        (os.path.join(PROCESSED_DIR, "nu_unified.glb"),  "kiem_tu_nu_mask.png", "nu",  0.992, 1.095, 0.435),
    ]:
        glb_p = glb_rel if os.path.exists(glb_rel) else os.path.join(ASSETS_DIR, "khi_tu_nam.glb" if tag == "nam" else "kiem_tu_nu.glb")
        mask_p = os.path.join(MASKS_DIR, mask_name)
        mask_1024, pos, uv, tris, alb = build_long_robe_mask(glb_p, belt_y_min=bmin, belt_y_max=bmax, glove_s_cut=gcut)
        Image.fromarray(mask_1024, mode="RGB").save(mask_p, optimize=True)
        print(f"[OK] Saved {mask_name}: shape={mask_1024.shape}, R={(mask_1024[:,:,0]>128).sum()}, G={(mask_1024[:,:,1]>128).sum()}, B={(mask_1024[:,:,2]>128).sum()}")

        # Kết xuất dải ảnh kiểm thử RGB Mask + 4 bộ nhuộm thực tế!
        msk_up = cv2.resize(mask_1024, (alb.shape[1], alb.shape[0]), interpolation=cv2.INTER_LINEAR)
        panels = [
            ("RGB MASK FRONT", render_ortho(pos, uv, tris, msk_up, back=False)),
            ("RGB MASK BACK",  render_ortho(pos, uv, tris, msk_up, back=True)),
        ]
        for pname, mc, sc, tc in presets:
            dyed = simulate_dye(alb, mask_1024, mc, sc, tc)
            panels.append((pname, render_ortho(pos, uv, tris, dyed, back=False)))
        imgs = []
        for lbl, im in panels:
            cv2.putText(im, lbl, (10, 26), cv2.FONT_HERSHEY_SIMPLEX, 0.56, (255, 240, 130), 2, cv2.LINE_AA)
            imgs.append(im)
        strip = np.hstack(imgs)
        out_art = os.path.join(ARTIFACT_DIR, f"preview_{tag}_mask_dye.jpg")
        out_proc = os.path.join(PROCESSED_DIR, f"preview_{tag}_mask_dye.jpg")
        Image.fromarray(strip).save(out_art, quality=92)
        Image.fromarray(strip).save(out_proc, quality=92)
        print(f"  [PREVIEW] {out_proc}")


if __name__ == "__main__":
    main()
