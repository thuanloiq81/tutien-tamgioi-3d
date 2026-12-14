"""
AAA Mobile-Optimized Botanical Foliage Tree Generator for all 7 active Tree GLBs:
  1. assets_3d/tien_thanh/fairy_ancient_tree.glb      (Đào Tiên Cổ Thụ — Peach Blossom)
  2. assets_3d/tien_thanh/ornamental_pine.glb         (Tùng Tiên — Layered Pine Needle Fans)
  3. assets_3d/dao_dong_bang/tree_plains_small.glb    (Cây Đồng Bằng Nhỏ)
  4. assets_3d/dao_dong_bang/tree_plains_med.glb      (Cây Đồng Bằng Trung)
  5. assets_3d/dao_dong_bang/tree_ancient_hero.glb    (Cổ Thụ Đồng Bằng)
  6. assets_3d/dai_dao_5_vung/forest_ancient_tree.glb (Cổ Thụ Rừng Rậm)
  7. assets_3d/dai_dao_5_vung/swamp_submerged_tree.glb (Cây Đầm Lầy Rêu Rủ)

Uses Curved Crossed Leaf-Cluster Cards + Alpha-Scissor (NO Alpha-Blend -> 0 Mobile overdraw spike)
+ Spherical Outward Custom Normals (silky sunlit canopy shading, zero harsh card seams)
+ Compact 512x512 RGBA leaf textures + sculpted bark trunks with root flares.

Run via Blender 5.2 CLI:
  blender --background --python tools/build_upgraded_trees.py
"""
import os
import math
import random
import numpy as np
import bpy
import bmesh
from mathutils import Vector, Matrix

PROJ = r"d:\Games\game-3d"
TEX_CACHE = os.path.join(PROJ, "tools", "_tree_tex_cache")
ART_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630"
os.makedirs(TEX_CACHE, exist_ok=True)


# ==============================================================================
# 1. PROCEDURAL BOTANICAL LEAF-CLUSTER & BARK TEXTURE GENERATOR (512x512)
# ==============================================================================
def _save_rgba(path: str, rgba: np.ndarray, is_srgb: bool = True, as_jpeg: bool = False):
    h, w = rgba.shape[:2]
    if rgba.shape[2] == 3:
        rgba = np.concatenate([rgba, np.ones((h, w, 1), dtype=np.float32)], axis=-1)
    rgba = np.clip(rgba, 0.0, 1.0)
    # Premultiply color bleed into transparent pixels so mipmaps NEVER show dark black fringes!
    if not as_jpeg:
        a = rgba[:, :, 3:4]
        rgb = rgba[:, :, :3].copy()
        opaque = a[:, :, 0] > 0.35
        if np.any(opaque):
            avg_c = rgb[opaque].mean(axis=0)
            rgb[~opaque] = avg_c * 0.92
            # 3-pass dilation bleed of opaque colors into border transparent pixels
            cur_rgb = rgb.copy()
            cur_m = opaque.copy()
            for _ in range(4):
                for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    sh_m = np.roll(np.roll(cur_m, dy, axis=0), dx, axis=1)
                    sh_c = np.roll(np.roll(cur_rgb, dy, axis=0), dx, axis=1)
                    fill = (~cur_m) & sh_m
                    cur_rgb[fill] = sh_c[fill]
                    cur_m[fill] = True
            rgba[:, :, :3] = np.where(a > 0.05, rgba[:, :, :3], cur_rgb)

    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=(not as_jpeg))
    img.colorspace_settings.name = "sRGB" if is_srgb else "Non-Color"
    img.pixels.foreach_set(np.flipud(rgba).ravel().astype(np.float32))
    img.filepath_raw = path
    img.file_format = "JPEG" if as_jpeg else "PNG"
    if as_jpeg:
        bpy.context.scene.render.image_settings.quality = 85
    img.save()
    bpy.data.images.remove(img)


def _draw_leaf(canvas: np.ndarray, cx: float, cy: float, angle: float, length: float, width: float,
               col_base, col_tip, vein_col=None, shape: str = "broad"):
    """Draw a botanical leaf or flower petal cluster onto an RGBA float canvas [H,W,4]."""
    H, W = canvas.shape[:2]
    rad = int(max(length, width) * 1.35) + 3
    x0, x1 = max(0, int(cx - rad)), min(W, int(cx + rad + 1))
    y0, y1 = max(0, int(cy - rad)), min(H, int(cy + rad + 1))
    if x1 <= x0 or y1 <= y0:
        return
    yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    dx, dy = xx - cx, yy - cy
    ca, sa = math.cos(-angle), math.sin(-angle)
    lx = dx * ca - dy * sa  # along leaf axis [0 .. length]
    ly = dx * sa + dy * ca  # across leaf width

    t = lx / max(1.0, length)
    if shape == "needle":
        # Pine needle spray (narrow tapered sharp blade)
        half_w = width * (1.0 - np.clip(t, 0.0, 1.0) ** 1.35) * 0.55
        mask = (t >= 0.0) & (t <= 1.0) & (np.abs(ly) <= half_w)
    elif shape == "petal":
        # Rounded peach blossom petal
        u = (t - 0.5) * 2.0
        v = ly / max(1.0, width * 0.52)
        d = u * u + v * v - 0.12 * u
        mask = d <= 1.0
    else:
        # Pointed botanical broad leaf (pointed tip + midrib)
        u = np.clip(t, 0.0, 1.0)
        profile = np.sin(u * math.pi) ** 0.78 * (1.0 - 0.18 * u)
        mask = (t >= 0.0) & (t <= 1.0) & (np.abs(ly) <= width * 0.5 * profile)

    if not np.any(mask):
        return
    u_c = np.clip(t, 0.0, 1.0)
    cb = np.array(col_base, dtype=np.float32)
    ct = np.array(col_tip, dtype=np.float32)
    col = cb * (1.0 - u_c[..., None]) + ct * u_c[..., None]
    # Subtle center midrib vein highlight
    if vein_col is not None and shape != "petal":
        vein = np.exp(-((ly / max(1.0, width * 0.09)) ** 2)) * (1.0 - u_c * 0.7)
        vc = np.array(vein_col, dtype=np.float32)
        col = col * (1.0 - 0.35 * vein[..., None]) + vc * (0.35 * vein[..., None])
    # Side shading across leaf halves for 3D crispness
    side_sh = 1.0 + 0.08 * np.sign(ly)
    col = np.clip(col * side_sh[..., None], 0.0, 1.0)

    patch = canvas[y0:y1, x0:x1]
    patch[mask, :3] = col[mask]
    patch[mask, 3] = 1.0


def _draw_twig(canvas: np.ndarray, p0, p1, thickness: float, col):
    H, W = canvas.shape[:2]
    x0, y0 = p0
    x1, y1 = p1
    minx, maxx = max(0, int(min(x0, x1) - thickness - 2)), min(W, int(max(x0, x1) + thickness + 3))
    miny, maxy = max(0, int(min(y0, y1) - thickness - 2)), min(H, int(max(y0, y1) + thickness + 3))
    if maxx <= minx or maxy <= miny:
        return
    yy, xx = np.mgrid[miny:maxy, minx:maxx].astype(np.float32)
    vx, vy = x1 - x0, y1 - y0
    l2 = vx * vx + vy * vy + 1e-6
    t = np.clip(((xx - x0) * vx + (yy - y0) * vy) / l2, 0.0, 1.0)
    dist = np.sqrt((xx - (x0 + t * vx)) ** 2 + (yy - (y0 + t * vy)) ** 2)
    mask = dist <= thickness * (1.0 - 0.35 * t)
    patch = canvas[miny:maxy, minx:maxx]
    patch[mask, :3] = np.array(col, dtype=np.float32)
    patch[mask, 3] = 1.0


def gen_bark_texture(name: str, c_dark, c_light, seed: int):
    S = 256
    rng = np.random.default_rng(seed)
    u = np.linspace(0, 1, S, endpoint=False, dtype=np.float32)
    v = np.linspace(0, 1, S, endpoint=False, dtype=np.float32)
    uu, vv = np.meshgrid(u, v)
    g1 = rng.random((16, 8), dtype=np.float32)
    ix = (np.floor(uu * 16).astype(np.int32)) % 16
    iy = (np.floor(vv * 8).astype(np.int32)) % 8
    furrow = np.sin((uu * 18.0 + np.sin(vv * 6.0) * 0.6) * math.pi * 2.0) * 0.5 + 0.5
    fine = g1[ix, iy] * 0.35 + furrow * 0.65
    cd = np.array(c_dark, dtype=np.float32)
    cl = np.array(c_light, dtype=np.float32)
    rgb = cd * (1.0 - fine[..., None]) + cl * fine[..., None]
    _save_rgba(os.path.join(TEX_CACHE, f"{name}.jpg"), rgb, is_srgb=True, as_jpeg=True)


def gen_all_foliage_textures():
    S = 512
    # Bark textures (256x256 compact JPEGs)
    gen_bark_texture("bark_peach",  (0.18, 0.11, 0.09), (0.34, 0.23, 0.18), seed=11)
    gen_bark_texture("bark_pine",   (0.20, 0.13, 0.09), (0.38, 0.26, 0.18), seed=12)
    gen_bark_texture("bark_plains", (0.22, 0.16, 0.11), (0.40, 0.30, 0.21), seed=13)
    gen_bark_texture("bark_forest", (0.14, 0.11, 0.08), (0.26, 0.22, 0.16), seed=14)
    gen_bark_texture("bark_swamp",  (0.14, 0.15, 0.11), (0.24, 0.27, 0.18), seed=15)

    # 1. PEACH BLOSSOM CLUSTER (Hoa Đào Tiên — lush 5-petal blossoms + young green leaves + dark twigs!)
    rng = random.Random(101)
    c = np.zeros((S, S, 4), dtype=np.float32)
    # Branching twigs from bottom-center
    twigs = [((256, 480), (256, 120)), ((256, 360), (110, 175)), ((256, 340), (400, 170)),
             ((256, 240), (140, 95)), ((256, 230), (370, 90)), ((165, 245), (85, 290)), ((345, 235), (430, 280))]
    for p0, p1 in twigs:
        _draw_twig(c, p0, p1, 6.0, (0.22, 0.13, 0.10))
    # Back shadow leaves & dark-pink blossom underlayer (fills >65% of card for low Mobile overdraw!)
    for _ in range(55):
        a = rng.uniform(0, math.tau)
        r = math.sqrt(rng.random()) * 178.0
        px, py = 256 + math.cos(a) * r, 250 + math.sin(a) * r * 0.92
        if rng.random() < 0.30:
            _draw_leaf(c, px, py, rng.uniform(0, math.tau), rng.uniform(42, 68), rng.uniform(22, 34),
                       (0.16, 0.38, 0.18), (0.30, 0.56, 0.24), (0.42, 0.66, 0.30))
        else:
            # 5-petal shadow blossom
            for pi in range(5):
                pa = pi * math.tau / 5.0 + rng.uniform(-0.1, 0.1)
                _draw_leaf(c, px, py, pa, rng.uniform(26, 38), rng.uniform(22, 32),
                           (0.72, 0.28, 0.42), (0.90, 0.54, 0.66), shape="petal")
    # Crisp bright foreground peach blossoms with golden stamens!
    for _ in range(42):
        a = rng.uniform(0, math.tau)
        r = math.sqrt(rng.random()) * 165.0
        px, py = 256 + math.cos(a) * r, 245 + math.sin(a) * r * 0.90
        base_a = rng.uniform(0, math.tau)
        sz = rng.uniform(24, 38)
        for pi in range(5):
            pa = base_a + pi * math.tau / 5.0
            _draw_leaf(c, px, py, pa, sz, sz * 0.82,
                       (0.86, 0.42, 0.56), (1.00, 0.84, 0.90), shape="petal")
        # Golden stamen center dot
        _draw_leaf(c, px - 4, py, 0.0, 9.0, 9.0, (0.98, 0.80, 0.25), (1.0, 0.94, 0.55), shape="petal")
    _save_rgba(os.path.join(TEX_CACHE, "leaf_peach_blossom.png"), c, is_srgb=True, as_jpeg=False)

    # 2. CHINESE SCHOLAR PINE FAN (Tùng Tiên — crisp radiating pine needle fans!)
    rng = random.Random(202)
    c = np.zeros((S, S, 4), dtype=np.float32)
    for p0, p1 in [((256, 470), (256, 170)), ((256, 340), (115, 220)), ((256, 340), (395, 220))]:
        _draw_twig(c, p0, p1, 6.5, (0.28, 0.18, 0.12))
    # 26 radial pine-needle rosettes overlapping into a lush pad
    rosettes = []
    for _ in range(34):
        a = rng.uniform(0, math.tau)
        r = math.sqrt(rng.random()) * 155.0
        rosettes.append((256 + math.cos(a) * r, 250 + math.sin(a) * r * 0.88))
    for idx, (rx, ry) in enumerate(rosettes):
        bright = 0.72 + 0.34 * (idx / len(rosettes))
        n_needles = 16
        for ni in range(n_needles):
            na = ni * math.tau / n_needles + rng.uniform(-0.08, 0.08)
            _draw_leaf(c, rx, ry, na, rng.uniform(54, 78), rng.uniform(11, 15),
                       (0.08 * bright, 0.22 * bright, 0.12 * bright),
                       (0.24 * bright, 0.48 * bright, 0.22 * bright), shape="needle")
    _save_rgba(os.path.join(TEX_CACHE, "leaf_pine_fan.png"), c, is_srgb=True, as_jpeg=False)

    # 3. PLAINS BROAD-LEAF CLUSTER (Cây Đồng Bằng — sunlit vibrant olive-emerald foliage)
    rng = random.Random(303)
    c = np.zeros((S, S, 4), dtype=np.float32)
    for p0, p1 in [((256, 480), (256, 130)), ((256, 360), (110, 190)), ((256, 350), (405, 185)),
                   ((256, 240), (145, 105)), ((256, 235), (365, 105))]:
        _draw_twig(c, p0, p1, 6.0, (0.26, 0.18, 0.12))
    for layer, (cnt, mul) in enumerate([(52, 0.68), (48, 0.90), (36, 1.10)]):
        for _ in range(cnt):
            a = rng.uniform(0, math.tau)
            r = math.sqrt(rng.random()) * (175.0 - layer * 14.0)
            px, py = 256 + math.cos(a) * r, 248 + math.sin(a) * r * 0.92
            la = math.atan2(py - 320, px - 256) + rng.uniform(-0.85, 0.85)
            _draw_leaf(c, px, py, la, rng.uniform(50, 82), rng.uniform(28, 44),
                       (0.14 * mul, 0.34 * mul, 0.11 * mul),
                       (0.32 * mul, 0.56 * mul, 0.16 * mul),
                       (0.45 * mul, 0.66 * mul, 0.22 * mul), shape="broad")
    _save_rgba(os.path.join(TEX_CACHE, "leaf_plains_broad.png"), c, is_srgb=True, as_jpeg=False)

    # 4. FOREST EMERALD ANCIENT CLUSTER (Cổ Thụ Rừng Rậm — deep misty jade-emerald leaves)
    rng = random.Random(404)
    c = np.zeros((S, S, 4), dtype=np.float32)
    for p0, p1 in [((256, 480), (256, 120)), ((256, 350), (105, 180)), ((256, 350), (405, 180))]:
        _draw_twig(c, p0, p1, 6.5, (0.18, 0.14, 0.10))
    for layer, (cnt, mul) in enumerate([(56, 0.62), (50, 0.86), (38, 1.08)]):
        for _ in range(cnt):
            a = rng.uniform(0, math.tau)
            r = math.sqrt(rng.random()) * (178.0 - layer * 14.0)
            px, py = 256 + math.cos(a) * r, 248 + math.sin(a) * r * 0.92
            la = math.atan2(py - 320, px - 256) + rng.uniform(-0.9, 0.9)
            _draw_leaf(c, px, py, la, rng.uniform(54, 86), rng.uniform(30, 46),
                       (0.08 * mul, 0.26 * mul, 0.13 * mul),
                       (0.19 * mul, 0.46 * mul, 0.22 * mul),
                       (0.28 * mul, 0.58 * mul, 0.29 * mul), shape="broad")
    _save_rgba(os.path.join(TEX_CACHE, "leaf_forest_emerald.png"), c, is_srgb=True, as_jpeg=False)

    # 5. SWAMP WILLOW & MOSS FROND CLUSTER (Cây Đầm Lầy — trailing weeping willow leaves)
    rng = random.Random(505)
    c = np.zeros((S, S, 4), dtype=np.float32)
    # 7 draping vertical tendrils from top arch
    for tx in range(86, 435, 56):
        _draw_twig(c, (tx, 48), (tx + rng.randint(-18, 18), 465), 4.0, (0.18, 0.20, 0.13))
        for ty in range(70, 455, 22):
            for sgn in (-1.0, 1.0):
                mul = 0.72 + 0.35 * (1.0 - ty / 480.0)
                ang = math.pi * 0.5 + sgn * rng.uniform(0.32, 0.78)
                _draw_leaf(c, tx + rng.uniform(-8, 8), ty, ang, rng.uniform(46, 72), rng.uniform(16, 24),
                           (0.15 * mul, 0.27 * mul, 0.14 * mul),
                           (0.28 * mul, 0.42 * mul, 0.19 * mul),
                           (0.38 * mul, 0.50 * mul, 0.24 * mul), shape="broad")
    _save_rgba(os.path.join(TEX_CACHE, "leaf_swamp_willow.png"), c, is_srgb=True, as_jpeg=False)
    print("[TREE-TEX] Generated 5 botanical RGBA leaf-cluster textures + 5 bark textures.")


# ==============================================================================
# 2. BLENDER TREE & CURVED LEAF-CLUSTER CANOPY BUILDER (Spherical Normals!)
# ==============================================================================
def make_bark_mat(name: str, tex_name: str, rough: float = 0.90):
    mat = bpy.data.materials.new(name)
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = rough
    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(os.path.join(TEX_CACHE, f"{tex_name}.jpg"), check_existing=True)
    img.colorspace_settings.name = "sRGB"
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_leaf_cutout_mat(name: str, tex_name: str, rough: float = 0.82):
    """Alpha-Scissor Cutout Double-Sided Leaf Material (exports cleanly to Godot TRANSPARENCY_ALPHA_SCISSOR!)."""
    mat = bpy.data.materials.new(name)
    mat.use_backface_culling = False
    mat.alpha_threshold = 0.42
    # In Blender 5.2 glTF exporter, setting Alpha Clip via Principled Alpha link + material alpha_threshold exports alphaMode="MASK"
    if hasattr(mat, "blend_method"):
        mat.blend_method = "CLIP"
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Specular IOR Level"].default_value = 0.15

    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(os.path.join(TEX_CACHE, f"{tex_name}.png"), check_existing=True)
    img.colorspace_settings.name = "sRGB"
    tex.image = img
    tex.extension = "CLIP"

    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Col"
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    nt.links.new(tex.outputs["Color"], mix.inputs["A"])
    nt.links.new(vcol.outputs["Color"], mix.inputs["B"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def add_branch_tube(bm: bmesh.types.BMesh, pts, radii, sides: int = 6, mat_idx: int = 0):
    uv_layer = bm.loops.layers.uv.verify()
    col_layer = bm.loops.layers.color.verify()
    rings = []
    cum = 0.0
    for i, (p, r) in enumerate(zip(pts, radii)):
        p = Vector(p)
        if i > 0:
            cum += (p - Vector(pts[i - 1])).length
        if i == 0:
            tang = (Vector(pts[1]) - p).normalized()
        elif i == len(pts) - 1:
            tang = (p - Vector(pts[-2])).normalized()
        else:
            tang = (Vector(pts[i + 1]) - Vector(pts[i - 1])).normalized()
        up = Vector((1, 0, 0)) if abs(tang.z) > 0.9 else Vector((0, 0, 1))
        s1 = tang.cross(up).normalized()
        s2 = s1.cross(tang).normalized()
        ring = [bm.verts.new(p + (s1 * math.cos(k * math.tau / sides) + s2 * math.sin(k * math.tau / sides)) * r) for k in range(sides)]
        rings.append((ring, cum))
    for i in range(len(rings) - 1):
        r0, l0 = rings[i]
        r1, l1 = rings[i + 1]
        for k in range(sides):
            nk = (k + 1) % sides
            f = bm.faces.new((r0[k], r0[nk], r1[nk], r1[k]))
            f.material_index = mat_idx
            f.smooth = True
            u0, u1 = k / sides, (k + 1) / sides
            for lp, uv in zip(f.loops, [(u0, l0 * 0.45), (u1, l0 * 0.45), (u1, l1 * 0.45), (u0, l1 * 0.45)]):
                lp[uv_layer].uv = uv
                lp[col_layer] = (1.0, 1.0, 1.0, 1.0)
    # Cap tip
    if radii[-1] > 0.01:
        f = bm.faces.new(rings[-1][0])
        f.material_index = mat_idx
        for lp in f.loops:
            lp[uv_layer].uv = (0.5, 0.5)
            lp[col_layer] = (1.0, 1.0, 1.0, 1.0)


def add_curved_leaf_cluster(bm: bmesh.types.BMesh, center: Vector, crown_center: Vector,
                            radius: float, rng: random.Random, mat_idx: int = 1,
                            mode: str = "star", tint=(1.0, 1.0, 1.0)):
    """
    Add a 3-card gently bowed botanical leaf cluster (only 12 tris total!) with
    radial AO vertex coloring so canopy cores look richly shaded & outer tips glow in sunlight!
    """
    uv_layer = bm.loops.layers.uv.verify()
    col_layer = bm.loops.layers.color.verify()

    # Radial crown AO tint: darker near inner crown, brighter sunlit tips!
    rel = center - crown_center
    ao_h = max(0.0, min(1.0, (rel.z + 2.2) / 4.2))
    ao_r = max(0.0, min(1.0, rel.length / 3.8))
    shade = 0.64 + 0.24 * ao_h + 0.20 * ao_r
    vc = (min(1.12, tint[0] * shade), min(1.12, tint[1] * shade), min(1.12, tint[2] * shade), 1.0)

    if mode == "pine_pad":
        # Horizontal layered scholar-pine fan pad (2 gently domed crossed cards + 1 flat upper fan)
        cards = [
            (rng.uniform(0, math.tau), 0.16, radius * 1.15, radius * 0.72),
            (rng.uniform(0, math.tau), 0.24, radius * 1.05, radius * 0.68),
            (rng.uniform(0, math.tau), -0.18, radius * 0.95, radius * 0.62),
        ]
    elif mode == "weeping":
        # Vertical drooping swamp willow fronds
        cards = [
            (0.0 + rng.uniform(-0.3, 0.3), 1.38, radius * 0.85, radius * 1.35),
            (math.pi * 0.33 + rng.uniform(-0.3, 0.3), 1.42, radius * 0.85, radius * 1.35),
            (math.pi * 0.66 + rng.uniform(-0.3, 0.3), 1.40, radius * 0.85, radius * 1.35),
        ]
    else:
        # Organic 3-plane crossed bowed botanical cluster (looks full from top-down AND side!)
        base_yaw = rng.uniform(0, math.tau)
        cards = [
            (base_yaw,                    rng.uniform(0.35, 0.62), radius, radius * 0.96),
            (base_yaw + math.pi * 0.35,   rng.uniform(0.55, 0.95), radius * 0.96, radius * 0.94),
            (base_yaw + math.pi * 0.70,   rng.uniform(0.85, 1.25), radius * 0.92, radius * 0.92),
        ]

    for yaw, pitch, w_sz, h_sz in cards:
        rot = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(pitch, 4, "X")
        hw, hh = w_sz * 0.5, h_sz * 0.5
        bow = radius * 0.16  # gentle curved bend so card never looks like a flat billboard!
        # 2x2 quad grid (4 quads = 8 tris per card, wait: 1x2 = 2 quads = 4 tris per card -> 12 tris per 3-card cluster!)
        local_pts = [
            Vector((-hw, -hh, -bow)), Vector((0.0, -hh, 0.0)), Vector((hw, -hh, -bow)),
            Vector((-hw,  hh, -bow)), Vector((0.0,  hh, 0.0)), Vector((hw,  hh, -bow)),
        ]
        vs = [bm.verts.new(center + (rot @ lp)) for lp in local_pts]
        uvs = [(0.0, 0.0), (0.5, 0.0), (1.0, 0.0), (0.0, 1.0), (0.5, 1.0), (1.0, 1.0)]
        for q_idx in ((0, 1, 4, 3), (1, 2, 5, 4)):
            f = bm.faces.new([vs[k] for k in q_idx])
            f.material_index = mat_idx
            f.smooth = True
            for lp, k in zip(f.loops, q_idx):
                lp[uv_layer].uv = uvs[k]
                lp[col_layer] = vc


def finalize_and_export_tree(bm: bmesh.types.BMesh, name: str, bark_mat, leaf_mat,
                             crown_center: Vector, out_rel_path: str):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    mesh.materials.append(bark_mat)
    mesh.materials.append(leaf_mat)

    # Apply Spherical Outward Normals on foliage loops (mat_idx == 1) so leaf cards catch soft painterly sunlight!
    mesh.calc_loop_triangles()
    loop_normals = []
    for poly in mesh.polygons:
        is_leaf = (poly.material_index == 1)
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            v_co = mesh.vertices[vi].co
            if is_leaf:
                n = (v_co - crown_center)
                n.z += 0.55  # upward sky bounce bias
                n = n.normalized() if n.length > 1e-4 else Vector((0, 0, 1))
                loop_normals.append(tuple(n))
            else:
                loop_normals.append(tuple(mesh.vertices[vi].normal))
    mesh.normals_split_custom_set(loop_normals)

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = (0, 0, 0)
    obj.rotation_euler = (0, 0, 0)
    obj.scale = (1, 1, 1)

    out_path = os.path.join(PROJ, out_rel_path)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_vertex_color="MATERIAL",
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_yup=True,
    )
    tris = len(mesh.loop_triangles)
    kb = os.path.getsize(out_path) / 1024.0
    xs = [v.co.x for v in mesh.vertices]
    zs = [v.co.z for v in mesh.vertices]
    print(f"  [TREE] {out_rel_path:46s} tris={tris:5d} size={kb:6.1f} KB H={max(zs)-min(zs):.2f}m W={max(xs)-min(xs):.2f}m")
    return out_path


# ==============================================================================
# 3. ALL 7 BOTANICAL TREE RECIPES
# ==============================================================================
def build_tree_fairy_peach():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(1001)
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    bm.loops.layers.color.new("Col")
    bark = make_bark_mat("M_BarkPeach", "bark_peach", 0.92)
    leaf = make_leaf_cutout_mat("M_LeafPeach", "leaf_peach_blossom", 0.78)

    # Graceful gnarled Xianxia Peach trunk + 5 spreading roots
    trunk = [Vector((0, 0, -0.25)), Vector((0.22, -0.10, 1.35)), Vector((-0.18, 0.24, 2.95)), Vector((0.14, 0.08, 4.45))]
    add_branch_tube(bm, trunk, [0.76, 0.56, 0.42, 0.24], sides=7, mat_idx=0)
    for ri in range(5):
        ra = ri * math.tau / 5.0 + 0.3
        add_branch_tube(bm, [Vector((math.cos(ra) * 0.40, math.sin(ra) * 0.40, 0.75)),
                             Vector((math.cos(ra) * 1.15, math.sin(ra) * 1.15, 0.10)),
                             Vector((math.cos(ra) * 1.65, math.sin(ra) * 1.65, -0.28))],
                        [0.24, 0.14, 0.06], sides=5, mat_idx=0)
    # 7 arching boughs holding cascading peach blossom clusters
    crown_c = Vector((0.0, 0.0, 5.1))
    bough_tips = []
    for bi in range(7):
        ba = bi * math.tau / 7.0 + rng.uniform(-0.18, 0.18)
        reach = rng.uniform(3.1, 4.3)
        z0 = rng.uniform(3.0, 4.1)
        z1 = rng.uniform(4.7, 6.2)
        p0 = Vector((0.05, 0.05, z0))
        pm = Vector((math.cos(ba) * reach * 0.55, math.sin(ba) * reach * 0.55, (z0 + z1) * 0.55))
        p1 = Vector((math.cos(ba) * reach, math.sin(ba) * reach, z1))
        add_branch_tube(bm, [p0, pm, p1], [0.22, 0.14, 0.06], sides=5, mat_idx=0)
        bough_tips.extend([pm + Vector((0, 0, 0.45)), p1])
        # Sub-bough fork
        ba2 = ba + rng.choice((-0.45, 0.45))
        p2 = pm + Vector((math.cos(ba2) * 1.75, math.sin(ba2) * 1.75, 0.75))
        add_branch_tube(bm, [pm, p2], [0.12, 0.05], sides=4, mat_idx=0)
        bough_tips.append(p2)

    # 68 lush blossom clusters (only ~816 tris for entire foliage crown!)
    for tp in bough_tips:
        for _ in range(3):
            off = Vector((rng.uniform(-1.05, 1.05), rng.uniform(-1.05, 1.05), rng.uniform(-0.55, 0.85)))
            add_curved_leaf_cluster(bm, tp + off, crown_c, rng.uniform(1.85, 2.65), rng, 1, "star", (1.0, 0.96, 0.98))
    # Upper crown dome clusters
    for _ in range(14):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.0, 2.2)
        cpos = Vector((math.cos(a) * r, math.sin(a) * r, rng.uniform(5.6, 7.1)))
        add_curved_leaf_cluster(bm, cpos, crown_c, rng.uniform(1.95, 2.75), rng, 1, "star", (1.02, 0.97, 1.0))

    return finalize_and_export_tree(bm, "FairyAncientTree", bark, leaf, crown_c, r"assets_3d\tien_thanh\fairy_ancient_tree.glb")


def build_tree_ornamental_pine():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(2002)
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    bm.loops.layers.color.new("Col")
    bark = make_bark_mat("M_BarkPine", "bark_pine", 0.92)
    leaf = make_leaf_cutout_mat("M_LeafPine", "leaf_pine_fan", 0.84)

    trunk = [Vector((0, 0, -0.25)), Vector((0.18, -0.10, 1.65)), Vector((-0.14, 0.14, 3.35)), Vector((0.06, 0.0, 4.95))]
    add_branch_tube(bm, trunk, [0.46, 0.34, 0.22, 0.09], sides=7, mat_idx=0)
    crown_c = Vector((0.0, 0.0, 4.0))
    tiers = [(2.4, 2.15, 4, 1.75), (3.6, 1.75, 4, 1.55), (4.65, 1.25, 3, 1.38)]
    for tz, reach, cnt, pad_r in tiers:
        for i in range(cnt):
            ang = i * math.tau / cnt + tz * 0.75
            p0 = Vector((0, 0, tz))
            p1 = Vector((math.cos(ang) * reach, math.sin(ang) * reach, tz + 0.18))
            add_branch_tube(bm, [p0, p1], [0.14, 0.05], sides=5, mat_idx=0)
            for _ in range(4):
                off = Vector((rng.uniform(-0.65, 0.65), rng.uniform(-0.65, 0.65), rng.uniform(-0.14, 0.24)))
                add_curved_leaf_cluster(bm, p1 + off, crown_c, pad_r * rng.uniform(0.88, 1.16), rng, 1, "pine_pad", (0.96, 1.0, 0.96))
    for _ in range(6):
        off = Vector((rng.uniform(-0.55, 0.55), rng.uniform(-0.55, 0.55), rng.uniform(0.0, 0.45)))
        add_curved_leaf_cluster(bm, Vector((0, 0, 5.25)) + off, crown_c, rng.uniform(1.45, 1.95), rng, 1, "pine_pad", (1.0, 1.04, 0.98))

    return finalize_and_export_tree(bm, "OrnamentalPine", bark, leaf, crown_c, r"assets_3d\tien_thanh\ornamental_pine.glb")


def build_tree_plains(size_kind: str, out_rel_path: str, seed: int):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(seed)
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    bm.loops.layers.color.new("Col")
    bark = make_bark_mat("M_BarkPlains", "bark_plains", 0.90)
    leaf = make_leaf_cutout_mat("M_LeafPlains", "leaf_plains_broad", 0.82)

    if size_kind == "small":
        h_tr, r0, n_bough, reach_m, cl_per, cl_r = 3.2, 0.30, 4, 1.75, 4, 1.65
    elif size_kind == "med":
        h_tr, r0, n_bough, reach_m, cl_per, cl_r = 4.6, 0.44, 5, 2.55, 5, 2.05
    else:  # hero ancient
        h_tr, r0, n_bough, reach_m, cl_per, cl_r = 6.2, 0.78, 7, 3.85, 6, 2.55

    trunk = [
        Vector((0, 0, -0.30)),
        Vector((rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), h_tr * 0.38)),
        Vector((rng.uniform(-0.18, 0.18), rng.uniform(-0.18, 0.18), h_tr * 0.72)),
        Vector((0.0, 0.0, h_tr)),
    ]
    add_branch_tube(bm, trunk, [r0 * 1.35, r0, r0 * 0.72, r0 * 0.34], sides=7, mat_idx=0)
    if size_kind == "hero":
        for ri in range(5):
            ra = ri * math.tau / 5.0 + 0.2
            add_branch_tube(bm, [Vector((math.cos(ra) * 0.45, math.sin(ra) * 0.45, 0.95)),
                                 Vector((math.cos(ra) * 1.55, math.sin(ra) * 1.55, -0.35))],
                            [0.26, 0.08], sides=5, mat_idx=0)

    crown_c = Vector((0.0, 0.0, h_tr * 1.08))
    for bi in range(n_bough):
        ba = bi * math.tau / n_bough + rng.uniform(-0.22, 0.22)
        z0 = h_tr * rng.uniform(0.58, 0.84)
        reach = reach_m * rng.uniform(0.82, 1.15)
        p0 = Vector((0, 0, z0))
        p1 = Vector((math.cos(ba) * reach, math.sin(ba) * reach, z0 + reach * rng.uniform(0.32, 0.58)))
        add_branch_tube(bm, [p0, p0.lerp(p1, 0.55) + Vector((0, 0, 0.25)), p1], [r0 * 0.45, r0 * 0.26, r0 * 0.10], sides=5, mat_idx=0)
        for _ in range(cl_per):
            t_along = rng.uniform(0.50, 1.05)
            pos = p0.lerp(p1, t_along) + Vector((rng.uniform(-0.85, 0.85), rng.uniform(-0.85, 0.85), rng.uniform(-0.35, 0.75)))
            add_curved_leaf_cluster(bm, pos, crown_c, cl_r * rng.uniform(0.82, 1.18), rng, 1, "star", (1.0, 1.0, 0.95))
    # Top crown cap
    for _ in range(6 if size_kind == "small" else 10):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.0, reach_m * 0.55)
        pos = Vector((math.cos(a) * r, math.sin(a) * r, h_tr + rng.uniform(0.35, reach_m * 0.55)))
        add_curved_leaf_cluster(bm, pos, crown_c, cl_r * rng.uniform(0.85, 1.15), rng, 1, "star", (1.04, 1.02, 0.96))

    return finalize_and_export_tree(bm, f"TreePlains_{size_kind}", bark, leaf, crown_c, out_rel_path)


def build_tree_forest_ancient():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(4004)
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    bm.loops.layers.color.new("Col")
    bark = make_bark_mat("M_BarkForest", "bark_forest", 0.94)
    leaf = make_leaf_cutout_mat("M_LeafForest", "leaf_forest_emerald", 0.84)

    # Tall towering ancient rainforest trunk (H ~ 10.5m) + 6 buttress roots
    trunk = [Vector((0, 0, -0.40)), Vector((0.18, -0.12, 2.8)), Vector((-0.14, 0.16, 5.8)), Vector((0.08, 0.0, 8.4))]
    add_branch_tube(bm, trunk, [1.05, 0.72, 0.50, 0.24], sides=7, mat_idx=0)
    for ri in range(6):
        ra = ri * math.tau / 6.0
        add_branch_tube(bm, [Vector((math.cos(ra) * 0.55, math.sin(ra) * 0.55, 1.4)),
                             Vector((math.cos(ra) * 1.85, math.sin(ra) * 1.85, -0.40))],
                        [0.32, 0.10], sides=5, mat_idx=0)
    crown_c = Vector((0.0, 0.0, 8.6))
    for bi in range(7):
        ba = bi * math.tau / 7.0 + rng.uniform(-0.2, 0.2)
        z0 = rng.uniform(5.6, 7.6)
        reach = rng.uniform(3.4, 4.8)
        p0 = Vector((0, 0, z0))
        p1 = Vector((math.cos(ba) * reach, math.sin(ba) * reach, z0 + rng.uniform(1.4, 2.4)))
        add_branch_tube(bm, [p0, p0.lerp(p1, 0.52) + Vector((0, 0, 0.35)), p1], [0.28, 0.16, 0.07], sides=5, mat_idx=0)
        for _ in range(6):
            pos = p0.lerp(p1, rng.uniform(0.45, 1.05)) + Vector((rng.uniform(-1.1, 1.1), rng.uniform(-1.1, 1.1), rng.uniform(-0.45, 0.85)))
            add_curved_leaf_cluster(bm, pos, crown_c, rng.uniform(2.15, 2.95), rng, 1, "star", (0.94, 1.0, 0.95))
    for _ in range(12):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.0, 2.5)
        pos = Vector((math.cos(a) * r, math.sin(a) * r, rng.uniform(8.8, 10.6)))
        add_curved_leaf_cluster(bm, pos, crown_c, rng.uniform(2.2, 3.0), rng, 1, "star", (0.98, 1.04, 0.96))

    return finalize_and_export_tree(bm, "ForestAncientTree", bark, leaf, crown_c, r"assets_3d\dai_dao_5_vung\forest_ancient_tree.glb")


def build_tree_swamp_submerged():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(5005)
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    bm.loops.layers.color.new("Col")
    bark = make_bark_mat("M_BarkSwamp", "bark_swamp", 0.94)
    leaf = make_leaf_cutout_mat("M_LeafSwamp", "leaf_swamp_willow", 0.86)

    # Gnarled leaning swamp cypress/willow trunk + elevated mangrove roots
    trunk = [Vector((0, 0, -0.60)), Vector((0.35, -0.15, 1.6)), Vector((0.75, 0.20, 3.8)), Vector((0.45, 0.30, 5.6))]
    add_branch_tube(bm, trunk, [0.72, 0.50, 0.34, 0.16], sides=7, mat_idx=0)
    for ri in range(6):
        ra = ri * math.tau / 6.0 + 0.25
        add_branch_tube(bm, [Vector((math.cos(ra) * 0.36, math.sin(ra) * 0.36, 1.1)),
                             Vector((math.cos(ra) * 1.15, math.sin(ra) * 1.15, 0.35)),
                             Vector((math.cos(ra) * 1.65, math.sin(ra) * 1.65, -0.70))],
                        [0.22, 0.14, 0.07], sides=5, mat_idx=0)
    crown_c = Vector((0.5, 0.2, 5.4))
    for bi in range(6):
        ba = bi * math.tau / 6.0 + rng.uniform(-0.25, 0.25)
        z0 = rng.uniform(3.4, 5.0)
        reach = rng.uniform(2.6, 3.8)
        p0 = Vector((0.55, 0.22, z0))
        pm = p0 + Vector((math.cos(ba) * reach * 0.55, math.sin(ba) * reach * 0.55, 0.65))
        p1 = p0 + Vector((math.cos(ba) * reach, math.sin(ba) * reach, 0.15))
        add_branch_tube(bm, [p0, pm, p1], [0.20, 0.12, 0.05], sides=5, mat_idx=0)
        for _ in range(5):
            pos = p0.lerp(p1, rng.uniform(0.42, 1.02)) + Vector((rng.uniform(-0.75, 0.75), rng.uniform(-0.75, 0.75), rng.uniform(-0.95, 0.25)))
            add_curved_leaf_cluster(bm, pos, crown_c, rng.uniform(1.65, 2.35), rng, 1, "weeping", (0.94, 0.98, 0.90))
    for _ in range(8):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.0, 1.6)
        pos = crown_c + Vector((math.cos(a) * r, math.sin(a) * r, rng.uniform(-0.2, 0.9)))
        add_curved_leaf_cluster(bm, pos, crown_c, rng.uniform(1.75, 2.25), rng, 1, "star", (0.92, 0.96, 0.88))

    return finalize_and_export_tree(bm, "SwampSubmergedTree", bark, leaf, crown_c, r"assets_3d\dai_dao_5_vung\swamp_submerged_tree.glb")


# ==============================================================================
# 4. RENDER 7-TREE BOTANICAL SHOWCASE SHEET
# ==============================================================================
def render_trees_showcase(paths):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 1600
    sc.render.resolution_y = 680
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.view_settings.exposure = 0.25

    world = bpy.data.worlds.new("TreeWorld")
    sc.world = world
    nt = world.node_tree
    nt.nodes.clear()
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.46, 0.62, 0.78, 1.0)
    bg.inputs["Strength"].default_value = 0.90
    out = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    bpy.ops.mesh.primitive_plane_add(size=180.0, location=(0, 0, -0.02))
    gnd = bpy.context.active_object
    gm = bpy.data.materials.new("GrassGround")
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.24, 0.36, 0.18, 1.0)
    gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.92
    gnd.data.materials.append(gm)

    sun_d = bpy.data.lights.new("Sun", type="SUN")
    sun_d.energy = 4.0
    sun_d.color = (1.0, 0.94, 0.82)
    sun = bpy.data.objects.new("Sun", sun_d)
    sun.rotation_euler = (math.radians(46), math.radians(10), math.radians(-30))
    bpy.context.collection.objects.link(sun)

    fill_d = bpy.data.lights.new("Fill", type="SUN")
    fill_d.energy = 1.3
    fill_d.color = (0.68, 0.84, 1.0)
    fill = bpy.data.objects.new("Fill", fill_d)
    fill.rotation_euler = (math.radians(52), 0.0, math.radians(150))
    bpy.context.collection.objects.link(fill)

    # Line up all 7 upgraded trees side by side!
    xs_pos = [-24.0, -16.5, -9.5, -2.5, 5.5, 14.5, 23.0]
    for p, xloc in zip(paths, xs_pos):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=p)
        for o in set(bpy.data.objects) - before:
            if o.parent is None:
                o.location.x = xloc

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 36.0
    cam_d.clip_end = 500.0
    cam = bpy.data.objects.new("Cam", cam_d)
    cam.location = Vector((0.0, -40.0, 12.5))
    cam.rotation_euler = (Vector((0.0, 0.0, 4.2)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(cam)
    sc.camera = cam

    out_jpg = os.path.join(ART_DIR, "upgraded_7_trees_foliage_showcase.jpg")
    sc.render.image_settings.file_format = "JPEG"
    sc.render.image_settings.quality = 90
    sc.render.filepath = out_jpg
    bpy.ops.render.render(write_still=True)
    print(f"[TREE-RENDER] Saved 7-tree showcase -> {out_jpg}")


def main():
    gen_all_foliage_textures()
    print("=" * 88)
    paths = [
        build_tree_fairy_peach(),
        build_tree_ornamental_pine(),
        build_tree_plains("small", r"assets_3d\dao_dong_bang\tree_plains_small.glb", 3001),
        build_tree_plains("med",   r"assets_3d\dao_dong_bang\tree_plains_med.glb",   3002),
        build_tree_plains("hero",  r"assets_3d\dao_dong_bang\tree_ancient_hero.glb", 3003),
        build_tree_forest_ancient(),
        build_tree_swamp_submerged(),
    ]
    print("=" * 88)
    render_trees_showcase(paths)


if __name__ == "__main__":
    main()
