"""
Generate crisp, seamless 512x512 Xianxia architectural PBR textures
(Albedo, Normal, Roughness, Emission where needed) for all 9 Tien Thanh buildings.
Run via Blender 5.2 CLI:
  blender --background --python tools/gen_tien_thanh_arch_textures.py
"""
import os
import math
import numpy as np
import bpy

OUT_DIR = r"d:\Games\game-3d\tools\_arch_tex_cache"
os.makedirs(OUT_DIR, exist_ok=True)
SIZE = 512


def _tile_noise(size: int, period: int, seed: int) -> np.ndarray:
    """Smooth tileable 2D value noise in [0, 1]."""
    rng = np.random.default_rng(seed)
    grid = rng.random((period, period), dtype=np.float32)
    y = np.linspace(0, period, size, endpoint=False, dtype=np.float32)
    x = np.linspace(0, period, size, endpoint=False, dtype=np.float32)
    xx, yy = np.meshgrid(x, y)
    x0 = np.floor(xx).astype(np.int32) % period
    y0 = np.floor(yy).astype(np.int32) % period
    x1 = (x0 + 1) % period
    y1 = (y0 + 1) % period
    fx = xx - np.floor(xx)
    fy = yy - np.floor(yy)
    # Quintic smoothstep
    ux = fx * fx * fx * (fx * (fx * 6.0 - 15.0) + 10.0)
    uy = fy * fy * fy * (fy * (fy * 6.0 - 15.0) + 10.0)
    n00 = grid[y0, x0]
    n10 = grid[y0, x1]
    n01 = grid[y1, x0]
    n11 = grid[y1, x1]
    nx0 = n00 * (1.0 - ux) + n10 * ux
    nx1 = n01 * (1.0 - ux) + n11 * ux
    return nx0 * (1.0 - uy) + nx1 * uy


def fbm(size: int, base_period: int, octaves: int, seed: int) -> np.ndarray:
    acc = np.zeros((size, size), dtype=np.float32)
    amp = 0.5
    tot = 0.0
    for o in range(octaves):
        p = min(size // 2, base_period * (2 ** o))
        acc += amp * _tile_noise(size, max(2, p), seed + o * 131)
        tot += amp
        amp *= 0.5
    return acc / max(1e-6, tot)


def height_to_normal(h: np.ndarray, strength: float = 2.5) -> np.ndarray:
    """Convert seamless heightmap [0,1] to tangent-space RGB normal map [0,1]."""
    # Sobel periodic wrap
    gx = (
        np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)
        + 0.5 * (np.roll(np.roll(h, -1, axis=1), -1, axis=0) - np.roll(np.roll(h, 1, axis=1), -1, axis=0))
        + 0.5 * (np.roll(np.roll(h, -1, axis=1), 1, axis=0) - np.roll(np.roll(h, 1, axis=1), 1, axis=0))
    ) * 0.5
    gy = (
        np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)
        + 0.5 * (np.roll(np.roll(h, -1, axis=0), -1, axis=1) - np.roll(np.roll(h, 1, axis=0), -1, axis=1))
        + 0.5 * (np.roll(np.roll(h, -1, axis=0), 1, axis=1) - np.roll(np.roll(h, 1, axis=0), 1, axis=1))
    ) * 0.5
    nx = -gx * strength
    ny = gy * strength
    nz = np.ones_like(h, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([nx * inv_len * 0.5 + 0.5, ny * inv_len * 0.5 + 0.5, nz * inv_len * 0.5 + 0.5], axis=-1)
    return np.clip(rgb, 0.0, 1.0)


def _downsample_2x(arr: np.ndarray) -> np.ndarray:
    """Fast box-filter 2x downsample (512 -> 256) for crisp, ultra-lightweight mobile normal/roughness maps."""
    h, w = arr.shape[:2]
    if arr.ndim == 2:
        return arr.reshape(h // 2, 2, w // 2, 2).mean(axis=(1, 3))
    return arr.reshape(h // 2, 2, w // 2, 2, arr.shape[2]).mean(axis=(1, 3))


def save_image(path: str, rgb_or_gray: np.ndarray, is_srgb: bool = True, as_jpeg: bool = False, half_res: bool = False) -> None:
    if half_res:
        rgb_or_gray = _downsample_2x(rgb_or_gray)
    h, w = rgb_or_gray.shape[:2]
    if rgb_or_gray.ndim == 2:
        rgba = np.stack([rgb_or_gray, rgb_or_gray, rgb_or_gray, np.ones((h, w), dtype=np.float32)], axis=-1)
    elif rgb_or_gray.shape[2] == 3:
        rgba = np.concatenate([rgb_or_gray, np.ones((h, w, 1), dtype=np.float32)], axis=-1)
    else:
        rgba = rgb_or_gray
    rgba = np.clip(rgba, 0.0, 1.0)
    # Blender images are bottom-to-top
    rgba_flip = np.flipud(rgba).ravel().astype(np.float32)
    img = bpy.data.images.new(name=os.path.basename(path), width=w, height=h, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "sRGB" if is_srgb else "Non-Color"
    img.pixels.foreach_set(rgba_flip)
    img.filepath_raw = path
    img.file_format = "JPEG" if as_jpeg else "PNG"
    if as_jpeg:
        bpy.context.scene.render.image_settings.quality = 88
    img.save()
    bpy.data.images.remove(img)


def gen_roof_tiles(name: str, base_col, dark_col, hi_col, seed: int, glaze_rough: float = 0.28):
    """Authentic Chinese glazed tubular roof tiles (Lưu Ly) with overlapping rows & weathering."""
    u = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    v = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    uu, vv = np.meshgrid(u, v)

    cols = 14.0
    rows = 10.0
    tx = uu * cols
    ty = vv * rows
    col_id = np.floor(tx).astype(np.int32)
    row_id = np.floor(ty).astype(np.int32)
    fx = tx - np.floor(tx)  # [0, 1) across 1 tile rib
    fy = ty - np.floor(ty)  # [0, 1) down 1 tile course

    # Tubular cylindrical ridge + concave pan channel
    # 0.0..0.38 = semicircular ridge cap (ống ngói), 0.38..1.0 = broad concave pan
    ridge_u = np.clip((fx - 0.19) / 0.19, -1.0, 1.0)
    ridge_h = np.sqrt(np.maximum(0.0, 1.0 - ridge_u * ridge_u)) * (fx < 0.38)
    pan_u = np.clip((fx - 0.69) / 0.31, -1.0, 1.0)
    pan_h = (0.18 + 0.22 * (pan_u * pan_u)) * (fx >= 0.38)
    base_h = np.maximum(ridge_h * 0.82 + 0.18, pan_h)

    # Overlapping horizontal course lip (sawtooth step + shadowed seam at fy ~ 0)
    lap = 0.16 * (1.0 - fy)
    seam_v = np.exp(-((fy / 0.075) ** 2))
    seam_u = np.exp(-(((fx - 0.38) / 0.045) ** 2)) + np.exp(-((np.minimum(fx, 1.0 - fx) / 0.045) ** 2))
    crevice = np.clip(seam_v * 0.85 + seam_u * 0.65, 0.0, 1.0)

    n_fine = fbm(SIZE, 16, 4, seed)
    n_macro = fbm(SIZE, 4, 3, seed + 77)
    height = np.clip(base_h + lap - crevice * 0.28 + (n_fine - 0.5) * 0.05, 0.0, 1.0)

    # Subtle per-tile kiln color variation (characteristic of real ceramic glaze!)
    rng = np.random.default_rng(seed + 19)
    tile_var_grid = rng.uniform(-0.07, 0.07, (int(rows), int(cols))).astype(np.float32)
    tile_var = tile_var_grid[row_id % int(rows), col_id % int(cols)]

    base_c = np.array(base_col, dtype=np.float32)
    dark_c = np.array(dark_col, dtype=np.float32)
    hi_c = np.array(hi_col, dtype=np.float32)

    shade = np.clip(0.55 + 0.45 * ridge_h - 0.42 * crevice + tile_var + (n_macro - 0.5) * 0.14, 0.0, 1.2)
    alb = dark_c * (1.0 - np.clip(shade, 0.0, 1.0))[..., None] + base_c * np.clip(shade, 0.0, 1.0)[..., None]
    # Specular glaze highlight along top of cylindrical ridges
    glaze_hi = np.clip((ridge_h - 0.72) / 0.28, 0.0, 1.0) * (1.0 - seam_v)
    alb = alb * (1.0 - 0.22 * glaze_hi[..., None]) + hi_c * (0.22 * glaze_hi[..., None])
    # Subtle dust/weathering in seams
    dust_c = np.array([0.22, 0.21, 0.18], dtype=np.float32)
    alb = alb * (1.0 - 0.30 * crevice[..., None]) + dust_c * (0.30 * crevice[..., None])

    rough = np.clip(glaze_rough + 0.44 * crevice + (n_fine - 0.5) * 0.12 - 0.08 * glaze_hi, 0.16, 0.92)
    nrm = height_to_normal(height, strength=4.2)

    save_image(os.path.join(OUT_DIR, f"{name}_alb.jpg"), alb, is_srgb=True, as_jpeg=True)
    save_image(os.path.join(OUT_DIR, f"{name}_nrm.jpg"), nrm, is_srgb=False, as_jpeg=True, half_res=True)
    save_image(os.path.join(OUT_DIR, f"{name}_rgh.jpg"), rough, is_srgb=False, as_jpeg=True, half_res=True)


def gen_carved_stone(name: str, base_col, vein_col, mortar_col, seed: int, rows: int = 8, cols: int = 4):
    """Carved imperial marble / granite ashlar masonry with mineral veining & relief bevels."""
    u = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    v = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    uu, vv = np.meshgrid(u, v)

    ty = vv * rows
    row_i = np.floor(ty).astype(np.int32)
    stagger = (row_i % 2) * 0.5
    tx = (uu * cols + stagger) % cols
    col_i = np.floor(tx).astype(np.int32)
    fx = tx - np.floor(tx)
    fy = ty - np.floor(ty)

    # Beveled ashlar joints
    dx = np.minimum(fx, 1.0 - fx)
    dy = np.minimum(fy, 1.0 - fy)
    edge_x = np.clip(dx / 0.035, 0.0, 1.0)
    edge_y = np.clip(dy / 0.065, 0.0, 1.0)
    block_mask = np.minimum(edge_x, edge_y)
    mortar = 1.0 - block_mask

    # Per-block value variation
    rng = np.random.default_rng(seed)
    bvar_g = rng.uniform(-0.065, 0.065, (rows, cols)).astype(np.float32)
    bvar = bvar_g[row_i % rows, col_i % cols]

    # Marble veining via warped fbm
    warp = fbm(SIZE, 4, 4, seed + 11)
    vein_raw = np.sin((uu * 6.0 + vv * 4.0 + warp * 4.5) * math.pi)
    vein = np.clip(1.0 - np.abs(vein_raw) * 3.2, 0.0, 1.0) ** 2.0
    grain = fbm(SIZE, 20, 4, seed + 33)
    macro = fbm(SIZE, 3, 3, seed + 55)

    bc = np.array(base_col, dtype=np.float32)
    vc = np.array(vein_col, dtype=np.float32)
    mc = np.array(mortar_col, dtype=np.float32)

    stone = bc * (1.0 + bvar[..., None] + (macro - 0.5)[..., None] * 0.14 + (grain - 0.5)[..., None] * 0.08)
    stone = stone * (1.0 - 0.35 * vein[..., None]) + vc * (0.35 * vein[..., None])
    alb = stone * (1.0 - mortar[..., None] * 0.78) + mc * (mortar[..., None] * 0.78)

    height = np.clip(block_mask * 0.72 + (grain - 0.5) * 0.12 - vein * 0.05 + bvar * 0.4, 0.0, 1.0)
    rough = np.clip(0.62 + 0.28 * mortar + (grain - 0.5) * 0.18 - 0.08 * vein, 0.42, 0.96)
    nrm = height_to_normal(height, strength=3.0)

    save_image(os.path.join(OUT_DIR, f"{name}_alb.jpg"), alb, is_srgb=True, as_jpeg=True)
    save_image(os.path.join(OUT_DIR, f"{name}_nrm.jpg"), nrm, is_srgb=False, as_jpeg=True, half_res=True)
    save_image(os.path.join(OUT_DIR, f"{name}_rgh.jpg"), rough, is_srgb=False, as_jpeg=True, half_res=True)


def gen_lacquer_wood(name: str, base_col, dark_col, seed: int, base_rough: float = 0.42):
    """Lacquered crimson/dark rosewood architectural timber with fine vertical grain & subtle gold joints."""
    u = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    v = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    uu, vv = np.meshgrid(u, v)

    # Anisotropic vertical wood grain
    n_stretch = _tile_noise(SIZE, 32, seed) * 0.5 + _tile_noise(SIZE, 64, seed + 5) * 0.5
    n_coarse = fbm(SIZE, 4, 3, seed + 23)
    rings = np.sin((uu * 26.0 + n_coarse * 3.8) * math.pi * 2.0) * 0.5 + 0.5
    grain = np.clip(rings * 0.55 + n_stretch * 0.45, 0.0, 1.0)

    # Plank seams every 4 columns
    tx = (uu * 4.0) % 1.0
    seam = np.exp(-((np.minimum(tx, 1.0 - tx) / 0.018) ** 2))

    bc = np.array(base_col, dtype=np.float32)
    dc = np.array(dark_col, dtype=np.float32)
    alb = dc * (1.0 - grain[..., None]) + bc * grain[..., None]
    alb = alb * (1.0 - 0.55 * seam[..., None]) + dc * 0.45 * seam[..., None]

    height = np.clip(0.55 + (grain - 0.5) * 0.25 - seam * 0.40, 0.0, 1.0)
    rough = np.clip(base_rough + (1.0 - grain) * 0.16 + seam * 0.30, 0.24, 0.88)
    nrm = height_to_normal(height, strength=2.2)

    save_image(os.path.join(OUT_DIR, f"{name}_alb.jpg"), alb, is_srgb=True, as_jpeg=True)
    save_image(os.path.join(OUT_DIR, f"{name}_nrm.jpg"), nrm, is_srgb=False, as_jpeg=True, half_res=True)
    save_image(os.path.join(OUT_DIR, f"{name}_rgh.jpg"), rough, is_srgb=False, as_jpeg=True, half_res=True)


def gen_lattice_window(name: str, glow_col, frame_col, gold_col, seed: int):
    """Traditional Chinese carved wooden lattice window/door panel with warm glowing silk paper."""
    u = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    v = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    uu, vv = np.meshgrid(u, v)

    # Outer door frame border
    border = (uu < 0.07) | (uu > 0.93) | (vv < 0.06) | (vv > 0.94)
    # Lower carved wooden wainscot panel (bottom 26%)
    wainscot = vv > 0.74
    # Center vertical mullion split (double doors)
    center_bar = np.abs(uu - 0.5) < 0.032

    # Fine Chinese lattice grid in upper 74% (4x6 panes + diamond inner fretwork)
    gx = (uu * 8.0) % 1.0
    gy = (vv * 10.0) % 1.0
    grid_bar = (np.minimum(gx, 1.0 - gx) < 0.095) | (np.minimum(gy, 1.0 - gy) < 0.095)
    # Octagonal/diamond corner fret in each pane
    d_diag = np.abs((gx - 0.5)) + np.abs((gy - 0.5))
    fret_bar = np.abs(d_diag - 0.42) < 0.055

    wood_mask = (border | wainscot | center_bar | grid_bar | fret_bar).astype(np.float32)

    # Decorative recessed gold trim frame on the lower wainscot
    in_wainscot_trim = (
        (vv > 0.78) & (vv < 0.90)
        & (((uu > 0.11) & (uu < 0.44)) | ((uu > 0.56) & (uu < 0.89)))
    )
    in_wainscot_inner = (
        (vv > 0.80) & (vv < 0.88)
        & (((uu > 0.13) & (uu < 0.42)) | ((uu > 0.58) & (uu < 0.87)))
    )
    gold_trim = (in_wainscot_trim & (~in_wainscot_inner)).astype(np.float32)
    # Brass door knockers (ring bosses)
    k1 = np.sqrt(((uu - 0.44) ** 2) + ((vv - 0.68) ** 2)) < 0.028
    k2 = np.sqrt(((uu - 0.56) ** 2) + ((vv - 0.68) ** 2)) < 0.028
    gold_mask = np.clip(gold_trim + (k1 | k2).astype(np.float32), 0.0, 1.0)

    # Warm mottled rice paper glow behind lattice
    paper_n = fbm(SIZE, 10, 4, seed)
    vig = 1.0 - 0.35 * (((uu - 0.5) * 1.8) ** 2 + ((vv - 0.38) * 1.6) ** 2)
    paper_val = np.clip(vig * (0.85 + 0.25 * paper_n), 0.35, 1.0)

    gc = np.array(glow_col, dtype=np.float32)
    fc = np.array(frame_col, dtype=np.float32)
    au = np.array(gold_col, dtype=np.float32)
    wood_n = fbm(SIZE, 16, 3, seed + 41)

    paper_rgb = gc * paper_val[..., None]
    wood_rgb = fc * (0.82 + 0.30 * wood_n[..., None])
    alb = paper_rgb * (1.0 - wood_mask[..., None]) + wood_rgb * wood_mask[..., None]
    alb = alb * (1.0 - gold_mask[..., None]) + au * gold_mask[..., None]

    # Emission strictly on rice-paper panes (soft warm night lantern glow!)
    emi = paper_rgb * (1.0 - wood_mask[..., None]) * (1.0 - gold_mask[..., None])

    height = np.clip(0.20 + 0.60 * wood_mask + 0.18 * gold_mask + (wood_n - 0.5) * 0.06, 0.0, 1.0)
    rough = np.clip(0.84 * (1.0 - wood_mask) + 0.46 * wood_mask - 0.24 * gold_mask, 0.18, 0.92)
    nrm = height_to_normal(height, strength=3.4)

    save_image(os.path.join(OUT_DIR, f"{name}_alb.jpg"), alb, is_srgb=True, as_jpeg=True)
    save_image(os.path.join(OUT_DIR, f"{name}_emi.jpg"), emi, is_srgb=True, as_jpeg=True, half_res=True)
    save_image(os.path.join(OUT_DIR, f"{name}_nrm.jpg"), nrm, is_srgb=False, as_jpeg=True, half_res=True)
    save_image(os.path.join(OUT_DIR, f"{name}_rgh.jpg"), rough, is_srgb=False, as_jpeg=True, half_res=True)


def gen_plaster_wall(name: str, base_col, stain_col, seed: int):
    """Lime-plaster courtyard wall with organic trowel texture & subtle weathering."""
    n1 = fbm(SIZE, 5, 4, seed)
    n2 = fbm(SIZE, 24, 3, seed + 19)
    u = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    v = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    _, vv = np.meshgrid(u, v)
    # Subtle lower damp patina
    damp = np.clip((vv - 0.72) / 0.28, 0.0, 1.0) * (0.5 + 0.5 * n1)
    bc = np.array(base_col, dtype=np.float32)
    sc = np.array(stain_col, dtype=np.float32)
    alb = bc * (0.90 + 0.18 * n1[..., None] + (n2 - 0.5)[..., None] * 0.07)
    alb = alb * (1.0 - 0.35 * damp[..., None]) + sc * (0.35 * damp[..., None])
    height = np.clip(0.5 + (n1 - 0.5) * 0.22 + (n2 - 0.5) * 0.16, 0.0, 1.0)
    rough = np.clip(0.78 + (n2 - 0.5) * 0.14 + 0.10 * damp, 0.62, 0.96)
    nrm = height_to_normal(height, strength=1.8)

    save_image(os.path.join(OUT_DIR, f"{name}_alb.jpg"), alb, is_srgb=True, as_jpeg=True)
    save_image(os.path.join(OUT_DIR, f"{name}_nrm.jpg"), nrm, is_srgb=False, as_jpeg=True, half_res=True)
    save_image(os.path.join(OUT_DIR, f"{name}_rgh.jpg"), rough, is_srgb=False, as_jpeg=True, half_res=True)


def gen_ornate_metal(name: str, base_col, dark_col, seed: int, rough_base: float = 0.28):
    """Hammered temple gold / aged bronze with subtle cloud-scroll embossed relief."""
    u = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    v = np.linspace(0.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    uu, vv = np.meshgrid(u, v)
    n1 = fbm(SIZE, 8, 4, seed)
    # Cloud-scroll wave motif
    scroll = np.sin(uu * math.pi * 8.0 + np.sin(vv * math.pi * 8.0) * 1.4) * np.cos(vv * math.pi * 8.0)
    emboss = np.clip(scroll * 0.5 + 0.5, 0.0, 1.0)
    bc = np.array(base_col, dtype=np.float32)
    dc = np.array(dark_col, dtype=np.float32)
    mix = np.clip(0.35 + 0.50 * emboss + (n1 - 0.5) * 0.25, 0.0, 1.0)
    alb = dc * (1.0 - mix[..., None]) + bc * mix[..., None]
    height = np.clip(0.35 + 0.45 * emboss + (n1 - 0.5) * 0.18, 0.0, 1.0)
    rough = np.clip(rough_base + (1.0 - emboss) * 0.22 + (n1 - 0.5) * 0.10, 0.16, 0.72)
    nrm = height_to_normal(height, strength=2.6)

    save_image(os.path.join(OUT_DIR, f"{name}_alb.jpg"), alb, is_srgb=True, as_jpeg=True)
    save_image(os.path.join(OUT_DIR, f"{name}_nrm.jpg"), nrm, is_srgb=False, as_jpeg=True, half_res=True)
    save_image(os.path.join(OUT_DIR, f"{name}_rgh.jpg"), rough, is_srgb=False, as_jpeg=True, half_res=True)


def gen_bagua_floor(name: str, rune_col, seed: int):
    """Concentric carved Bagua / Taiji arena stone deck texture with glowing Spirit Qi channels."""
    u = np.linspace(-1.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    v = np.linspace(-1.0, 1.0, SIZE, endpoint=False, dtype=np.float32)
    uu, vv = np.meshgrid(u, v)
    r = np.sqrt(uu * uu + vv * vv)
    ang = np.arctan2(vv, uu)

    # Radial flagstone courses
    ring_step = np.sin(r * math.pi * 10.0)
    ring_seam = np.exp(-((np.abs(ring_step) / 0.055) ** 2))
    spoke_step = np.sin(ang * 8.0)
    spoke_seam = np.exp(-((np.abs(spoke_step) / 0.045) ** 2)) * (r > 0.22)

    # Glowing concentric Qi rings & 8-trigram bars
    qi_ring1 = np.exp(-(((r - 0.32) / 0.016) ** 2))
    qi_ring2 = np.exp(-(((r - 0.68) / 0.018) ** 2))
    qi_ring3 = np.exp(-(((r - 0.86) / 0.015) ** 2))
    # Authentic Taoist Taiji Yin-Yang inlay in center (r < 0.28)
    r_top = np.sqrt(uu * uu + (vv - 0.14) ** 2)
    r_bot = np.sqrt(uu * uu + (vv + 0.14) ** 2)
    in_taiji = r < 0.28
    yin_half = ((uu > 0.0) & (r_bot >= 0.14)) | (r_top < 0.14)
    dot_in_dark = r_top < 0.044
    dot_in_light = r_bot < 0.044
    taiji_dark = (in_taiji & ((yin_half & (~dot_in_dark)) | dot_in_light)).astype(np.float32)
    taiji_light = (in_taiji & ((~yin_half & (~dot_in_light)) | dot_in_dark)).astype(np.float32)

    # 8-trigram dashes between r=0.42 and r=0.62
    sec = ((ang + math.pi) / (2.0 * math.pi) * 8.0) % 1.0
    in_bar_ang = (sec > 0.18) & (sec < 0.82)
    bar_r = (
        (np.abs(r - 0.44) < 0.016)
        | (np.abs(r - 0.51) < 0.016)
        | (np.abs(r - 0.58) < 0.016)
    )
    trigram = (in_bar_ang & bar_r).astype(np.float32)

    rune_mask = np.clip(qi_ring1 + qi_ring2 + qi_ring3 + trigram * 0.85, 0.0, 1.0)
    grain = fbm(SIZE, 14, 4, seed)

    stone_light = np.array([0.74, 0.72, 0.66], dtype=np.float32) * (0.90 + 0.18 * grain[..., None])
    stone_dark = np.array([0.28, 0.30, 0.34], dtype=np.float32) * (0.88 + 0.22 * grain[..., None])
    mortar_c = np.array([0.24, 0.23, 0.21], dtype=np.float32)
    rc = np.array(rune_col, dtype=np.float32)

    alb = stone_light * (1.0 - 0.55 * taiji_dark[..., None]) + stone_dark * (0.55 * taiji_dark[..., None])
    alb = alb * (1.0 + 0.12 * taiji_light[..., None])
    seam = np.clip(ring_seam + spoke_seam, 0.0, 1.0)
    alb = alb * (1.0 - 0.55 * seam[..., None]) + mortar_c * (0.55 * seam[..., None])
    alb = alb * (1.0 - 0.75 * rune_mask[..., None]) + rc * (0.75 * rune_mask[..., None])

    emi = rc * rune_mask[..., None]
    height = np.clip(0.65 - 0.32 * seam - 0.22 * rune_mask + (grain - 0.5) * 0.12, 0.0, 1.0)
    rough = np.clip(0.66 + 0.22 * seam - 0.30 * rune_mask + (grain - 0.5) * 0.14, 0.25, 0.94)
    nrm = height_to_normal(height, strength=3.0)

    save_image(os.path.join(OUT_DIR, f"{name}_alb.jpg"), alb, is_srgb=True, as_jpeg=True)
    save_image(os.path.join(OUT_DIR, f"{name}_emi.jpg"), emi, is_srgb=True, as_jpeg=True, half_res=True)
    save_image(os.path.join(OUT_DIR, f"{name}_nrm.jpg"), nrm, is_srgb=False, as_jpeg=True, half_res=True)
    save_image(os.path.join(OUT_DIR, f"{name}_rgh.jpg"), rough, is_srgb=False, as_jpeg=True, half_res=True)


def main():
    print("[TEX] Generating Xianxia architectural PBR textures...")
    # 5 Distinct Glazed Tile Roof Palettes (high-readability top-down silhouette coding!)
    gen_roof_tiles("roof_gold",    (0.84, 0.62, 0.16), (0.36, 0.22, 0.05), (1.00, 0.88, 0.45), seed=101, glaze_rough=0.24)
    gen_roof_tiles("roof_azure",   (0.14, 0.42, 0.58), (0.05, 0.15, 0.24), (0.45, 0.78, 0.92), seed=102, glaze_rough=0.28)
    gen_roof_tiles("roof_jade",    (0.14, 0.48, 0.36), (0.05, 0.18, 0.14), (0.44, 0.82, 0.66), seed=103, glaze_rough=0.28)
    gen_roof_tiles("roof_crimson", (0.58, 0.15, 0.13), (0.22, 0.05, 0.05), (0.86, 0.38, 0.28), seed=104, glaze_rough=0.30)
    gen_roof_tiles("roof_slate",   (0.24, 0.28, 0.35), (0.09, 0.11, 0.15), (0.50, 0.58, 0.68), seed=105, glaze_rough=0.34)

    # Carved Stonework
    gen_carved_stone("stone_marble",  (0.80, 0.78, 0.72), (0.60, 0.58, 0.54), (0.42, 0.40, 0.37), seed=201, rows=8, cols=4)
    gen_carved_stone("stone_granite", (0.44, 0.45, 0.48), (0.30, 0.32, 0.36), (0.20, 0.21, 0.24), seed=202, rows=6, cols=4)

    # Lacquered Timber
    gen_lacquer_wood("wood_crimson", (0.50, 0.10, 0.09), (0.20, 0.04, 0.04), seed=301, base_rough=0.38)
    gen_lacquer_wood("wood_ebony",   (0.20, 0.13, 0.09), (0.08, 0.05, 0.03), seed=302, base_rough=0.56)

    # Ornate Lattice Windows (Warm Amber & Jade Spirit Glow)
    gen_lattice_window("window_warm", (1.00, 0.76, 0.36), (0.24, 0.10, 0.07), (0.88, 0.68, 0.24), seed=401)
    gen_lattice_window("window_jade", (0.38, 0.92, 0.82), (0.16, 0.18, 0.22), (0.82, 0.72, 0.34), seed=402)

    # Lime Plaster Courtyard Walls
    gen_plaster_wall("plaster_ivory", (0.82, 0.78, 0.70), (0.54, 0.50, 0.43), seed=501)

    # Ornate Metals (Temple Gold & Aged Bronze)
    gen_ornate_metal("metal_gold",   (0.94, 0.74, 0.24), (0.56, 0.38, 0.08), seed=601, rough_base=0.24)
    gen_ornate_metal("metal_bronze", (0.44, 0.38, 0.26), (0.16, 0.22, 0.18), seed=602, rough_base=0.40)

    # Bagua Stone Floors (Golden Martial Arena & Azure Formation Altar)
    gen_bagua_floor("bagua_gold",  (1.00, 0.76, 0.26), seed=701)
    gen_bagua_floor("bagua_azure", (0.26, 0.88, 1.00), seed=702)

    print(f"[TEX] Done! Generated PBR sets in {OUT_DIR}")


if __name__ == "__main__":
    main()
