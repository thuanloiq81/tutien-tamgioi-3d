r"""
Generate a 100% seamless (torus-periodic) 1024x1024 PBR Grass Carpet texture set
(Albedo, Normal, Roughness) AND a lightweight low-profile 3D grass cluster mesh
(grass_cluster_low.glb, ~22 tris, opaque tapered blades, 0 alpha overdraw) for
Godot 4.7.2 islands (Đảo Thành Chính & Đại Đảo 5 Vùng).

Outputs:
  - d:\Games\game-3d\assets_3d\textures\grass_seamless_albedo.png
  - d:\Games\game-3d\assets_3d\textures\grass_seamless_normal.png
  - d:\Games\game-3d\assets_3d\textures\grass_seamless_roughness.png
  - d:\Games\game-3d\assets_3d\dao_dong_bang\grass_cluster_low.glb
  - Preview sheet: C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630\seamless_grass_pbr_preview.jpg
"""
import os
import math
import bpy
import bmesh
import numpy as np
from mathutils import Vector

PROJECT_DIR = r"d:\Games\game-3d"
TEX_DIR = os.path.join(PROJECT_DIR, "assets_3d", "textures")
GRASS_GLB_OUT = os.path.join(PROJECT_DIR, "assets_3d", "dao_dong_bang", "grass_cluster_low.glb")
PREVIEW_OUT = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630\seamless_grass_pbr_refined_preview.jpg"

RES = 1024


def periodic_fbm(res, freqs_amps, seed=2026):
    """Exact torus-periodic multi-octave smooth noise (zero seams at edges!)."""
    rng = np.random.default_rng(seed)
    out = np.zeros((res, res), dtype=np.float32)
    y_idx = np.arange(res, dtype=np.float32)
    x_idx = np.arange(res, dtype=np.float32)

    for freq, amp in freqs_amps:
        grid = rng.random((freq, freq), dtype=np.float32)
        gx = (x_idx * freq) / res
        gy = (y_idx * freq) / res
        ix0 = np.floor(gx).astype(np.int32) % freq
        iy0 = np.floor(gy).astype(np.int32) % freq
        ix1 = (ix0 + 1) % freq
        iy1 = (iy0 + 1) % freq
        fx = gx - np.floor(gx)
        fy = gy - np.floor(gy)
        ux = fx * fx * (3.0 - 2.0 * fx)
        uy = fy * fy * (3.0 - 2.0 * fy)

        c00 = grid[np.ix_(iy0, ix0)]
        c10 = grid[np.ix_(iy0, ix1)]
        c01 = grid[np.ix_(iy1, ix0)]
        c11 = grid[np.ix_(iy1, ix1)]
        val = (c00 * (1.0 - ux[None, :]) + c10 * ux[None, :]) * (1.0 - uy[:, None]) + \
              (c01 * (1.0 - ux[None, :]) + c11 * ux[None, :]) * uy[:, None]
        out += val * amp

    out -= out.min()
    mx = out.max()
    if mx > 1e-6:
        out /= mx
    return out


def save_png(arr_rgb, path):
    """Save (H, W, 3) float32 [0..1] array as PNG via Blender's native image writer."""
    h, w, _ = arr_rgb.shape
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(arr_rgb, 0.0, 1.0)
    # Flip Y so row 0 is bottom (Blender convention)
    rgba_bl = np.flipud(rgba)
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=False)
    img.pixels.foreach_set(rgba_bl.ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def generate_seamless_grass_textures():
    os.makedirs(TEX_DIR, exist_ok=True)
    print(f"[GRASS PBR] Synthesizing seamless {RES}x{RES} Albedo / Normal / Roughness...")

    # 1. Organic soil & mossy thatch underlayer (periodic torus fBM)
    # Use ONLY medium/high frequencies (12..128) on the tile so ZERO repeating macro blotches appear from high angles!
    # Large-scale sunlit/shaded meadow patches are driven purely in world space by the terrain shader.
    med_n   = periodic_fbm(RES, [(12, 0.40), (24, 0.35), (48, 0.25)], seed=4201)
    micro_n = periodic_fbm(RES, [(32, 0.35), (64, 0.35), (128, 0.30)], seed=4202)
    dry_n   = periodic_fbm(RES, [(16, 0.45), (32, 0.35), (64, 0.20)], seed=4203)

    # Balanced sunlit sage-emerald thatch bed calibrated for Filmic tonemap + warm SunLight (1.38) + cool sky ambient (0.65) + SSAO (1.15)
    soil_col = np.zeros((RES, RES, 3), dtype=np.float32)
    soil_col[:, :, 0] = 0.155 + 0.045 * med_n + 0.030 * micro_n
    soil_col[:, :, 1] = 0.255 + 0.065 * med_n + 0.040 * micro_n
    soil_col[:, :, 2] = 0.085 + 0.025 * med_n + 0.015 * micro_n

    albedo = soil_col.copy()
    height = 0.14 + 0.11 * micro_n + 0.05 * med_n
    rough  = 0.94 - 0.03 * micro_n

    # 2. Vectorized 3-layer periodic grass blade synthesis (26,000+ curved tapered blades, statistically uniform across tile!)
    rng = np.random.default_rng(20261212)
    layers = [
        # (count, len_min, len_max, width_px, col_root, col_tip, h_base, h_tip, r_tip)
        (11000, 15.0, 32.0, 2.6, np.array([0.125, 0.235, 0.070]), np.array([0.220, 0.370, 0.115]), 0.22, 0.56, 0.90),
        (9500,  13.0, 28.0, 2.2, np.array([0.160, 0.290, 0.090]), np.array([0.295, 0.455, 0.148]), 0.40, 0.78, 0.86),
        (6000,  10.0, 22.0, 1.8, np.array([0.200, 0.345, 0.110]), np.array([0.365, 0.515, 0.175]), 0.58, 0.98, 0.82),
    ]

    for li, (cnt, lmin, lmax, wpx, c_root, c_tip, h0, h1, r_tip) in enumerate(layers):
        # Sample blade start positions, directions, curvature, length, and subtle natural hue variation
        bx = rng.uniform(0.0, RES, cnt).astype(np.float32)
        by = rng.uniform(0.0, RES, cnt).astype(np.float32)
        ang = rng.uniform(0.0, 2.0 * math.pi, cnt).astype(np.float32)
        blen = rng.uniform(lmin, lmax, cnt).astype(np.float32)
        curve = rng.uniform(-0.36, 0.36, cnt).astype(np.float32)
        tone_var = rng.uniform(0.88, 1.12, cnt).astype(np.float32)
        warm_mix = rng.uniform(0.0, 1.0, cnt).astype(np.float32)
        is_dry = (rng.random(cnt) < (0.035 if li == 2 else 0.015)).astype(np.float32)

        dx = np.cos(ang)
        dy = np.sin(ang)
        px_perp = -dy
        py_perp = dx

        # Stamp 11 samples along each curved blade (vectorized over all `cnt` blades at once!)
        n_steps = 11
        for s in range(n_steps):
            t = s / float(n_steps - 1)
            bend = curve * (t * t) * blen * 0.42
            cx = bx + dx * (t * blen) + px_perp * bend
            cy = by + dy * (t * blen) + py_perp * bend

            # Taper width from base to sharp tip
            half_w = max(0.45, wpx * (1.0 - 0.72 * t) * 0.5)
            h_val = h0 + (h1 - h0) * (t ** 0.85)
            r_val = 0.94 * (1.0 - t) + r_tip * t

            # Natural sunlit meadow color + subtle olive/dry straw flecks (zero harsh neon!)
            base_c = c_root * (1.0 - t) + c_tip * t
            dry_c = np.array([0.41, 0.39, 0.19], dtype=np.float32)
            col_r = (base_c[0] * (1.0 - is_dry) + dry_c[0] * is_dry) * tone_var * (0.95 + 0.10 * warm_mix)
            col_g = (base_c[1] * (1.0 - is_dry) + dry_c[1] * is_dry) * tone_var
            col_b = (base_c[2] * (1.0 - is_dry) + dry_c[2] * is_dry) * tone_var * (0.94 + 0.08 * (1.0 - warm_mix))

            # Stamp center + 2 side offsets across blade width for smooth anti-aliased blade body
            offsets = [(0.0, 1.0)] if half_w < 0.75 else [(0.0, 1.0), (-half_w * 0.75, 0.90), (half_w * 0.75, 0.90)]
            for off, shade_m in offsets:
                ix = np.floor(cx + px_perp * off).astype(np.int32) % RES
                iy = np.floor(cy + py_perp * off).astype(np.int32) % RES
                cur_h = height[iy, ix]
                upd = (h_val * shade_m) >= cur_h - 0.06
                if np.any(upd):
                    ux = ix[upd]
                    uy = iy[upd]
                    # Subtle micro-clump modulation only (no macro blotches!)
                    m_mod = 0.95 + 0.10 * med_n[uy, ux]
                    d_mod = 1.0 + 0.05 * (dry_n[uy, ux] - 0.5)
                    albedo[uy, ux, 0] = np.clip(col_r[upd] * shade_m * m_mod * d_mod, 0.0, 1.0)
                    albedo[uy, ux, 1] = np.clip(col_g[upd] * shade_m * m_mod, 0.0, 1.0)
                    albedo[uy, ux, 2] = np.clip(col_b[upd] * shade_m * m_mod, 0.0, 1.0)
                    height[uy, ux] = np.maximum(cur_h[upd], h_val * shade_m)
                    rough[uy, ux] = r_val

    # 3. Periodic high-pass luminance equalizer (FFT torus low-freq suppression) -> GUARANTEES ZERO repeating macro squares!
    # Removes any accidental spatial brightness clustering below ~6 cycles/tile while keeping 100% crisp blade detail!
    fy = np.fft.fftfreq(RES) * RES
    fx = np.fft.fftfreq(RES) * RES
    f_r2 = fx[None, :] ** 2 + fy[:, None] ** 2
    low_pass = np.exp(-f_r2 / (2.0 * (4.5 ** 2))).astype(np.float32)
    for ch in range(3):
        chan = albedo[:, :, ch]
        chan_mean = float(np.mean(chan))
        low_field = np.fft.ifft2(np.fft.fft2(chan) * low_pass).real.astype(np.float32)
        # Flatten 88% of low-frequency tile drift so every sub-patch has identical average brightness
        albedo[:, :, ch] = chan - (low_field - chan_mean) * 0.88

    # Very light 3x3 periodic Gaussian smoothing on height (22%) & albedo (12%) so mipmaps stay crisp & zero pixel sparkle
    def periodic_blur(arr, amt):
        nb = (
            np.roll(arr, 1, axis=0) + np.roll(arr, -1, axis=0) +
            np.roll(arr, 1, axis=1) + np.roll(arr, -1, axis=1)
        ) * 0.25
        return arr * (1.0 - amt) + nb * amt

    albedo = periodic_blur(albedo, 0.12)
    height_n = periodic_blur(height, 0.24)
    albedo = np.clip(albedo, 0.05, 0.72)

    mean_rgb = albedo.mean(axis=(0, 1))
    print(f"[GRASS PBR] Calibrated seamless albedo mean RGB = ({mean_rgb[0]:.3f}, {mean_rgb[1]:.3f}, {mean_rgb[2]:.3f}) | std={albedo.std():.3f}")

    # 4. Periodic tangent-space Normal map from heightfield (OpenGL/Godot +Y green convention!)
    # Scharr periodic finite differences on torus -> 100% seamless!
    gx = (
        3.0 * (np.roll(height_n, -1, axis=1) - np.roll(height_n, 1, axis=1))
        + 10.0 * (np.roll(height_n, -1, axis=1) - np.roll(height_n, 1, axis=1))
        + 3.0 * (np.roll(np.roll(height_n, -1, axis=1), 1, axis=0) - np.roll(np.roll(height_n, 1, axis=1), 1, axis=0))
    ) / 16.0
    gy = (
        3.0 * (np.roll(height_n, -1, axis=0) - np.roll(height_n, 1, axis=0))
        + 10.0 * (np.roll(height_n, -1, axis=0) - np.roll(height_n, 1, axis=0))
        + 3.0 * (np.roll(np.roll(height_n, -1, axis=0), 1, axis=1) - np.roll(np.roll(height_n, 1, axis=0), 1, axis=1))
    ) / 16.0

    strength = 2.35
    nx = -gx * strength
    ny = gy * strength   # Godot OpenGL tangent-space (+Y up when flipped for PNG)
    nz = np.ones_like(nx)
    n_len = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    normal_rgb = np.stack([(nx / n_len) * 0.5 + 0.5, (ny / n_len) * 0.5 + 0.5, (nz / n_len) * 0.5 + 0.5], axis=-1)

    rough_clamped = np.clip(periodic_blur(rough, 0.22), 0.80, 0.96)
    rough_rgb = np.stack([rough_clamped, rough_clamped, rough_clamped], axis=-1)

    alb_path = os.path.join(TEX_DIR, "grass_seamless_albedo.png")
    nrm_path = os.path.join(TEX_DIR, "grass_seamless_normal.png")
    rgh_path = os.path.join(TEX_DIR, "grass_seamless_roughness.png")
    save_png(albedo, alb_path)
    save_png(normal_rgb, nrm_path)
    save_png(rough_rgb, rgh_path)
    print(f"[GRASS PBR] Saved:\n  - {alb_path}\n  - {nrm_path}\n  - {rgh_path}")
    return alb_path, nrm_path, rgh_path


def build_low_profile_grass_cluster_glb():
    """
    Create a super lightweight, ground-hugging 3D grass cluster (21 triangles, opaque tapered blades,
    ZERO alpha transparency -> ZERO overdraw!).
    7 curved grass blades fanning outward (radius ~0.28m, height 0.22..0.31m) with UV.y=0 at root, 1 at tip.
    """
    bpy.ops.wm.read_factory_settings(use_empty=True)
    me = bpy.data.meshes.new("GrassClusterLowMesh")
    obj = bpy.data.objects.new("GrassClusterLow", me)
    bpy.context.scene.collection.objects.link(obj)

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    vcol_layer = bm.loops.layers.color.new("Col")

    # 7 natural radiating blades (each blade = 3 tris: quad base + tapered tip tri = 21 tris total!)
    # Refined ground-hugging silhouette (height 0.19..0.26m, natural fanning tips) for zero visual clutter!
    blade_specs = [
        # (ang_deg, base_r, height, lean_out, width)
        (4.0,    0.035, 0.24, 0.15, 0.042),
        (54.0,   0.055, 0.20, 0.18, 0.038),
        (108.0,  0.045, 0.26, 0.14, 0.044),
        (160.0,  0.065, 0.19, 0.19, 0.036),
        (214.0,  0.045, 0.23, 0.16, 0.040),
        (266.0,  0.055, 0.21, 0.17, 0.038),
        (316.0,  0.035, 0.25, 0.13, 0.042),
    ]

    for ang_deg, br, h, lean, w in blade_specs:
        ang = math.radians(ang_deg)
        dir_xy = Vector((math.cos(ang), math.sin(ang), 0.0))
        perp_xy = Vector((-math.sin(ang), math.cos(ang), 0.0))

        p_root = dir_xy * br + Vector((0.0, 0.0, -0.02))
        p_mid  = dir_xy * (br + lean * 0.42) + Vector((0.0, 0.0, h * 0.56))
        p_tip  = dir_xy * (br + lean) + Vector((0.0, 0.0, h))

        v0 = bm.verts.new(p_root - perp_xy * (w * 0.50))
        v1 = bm.verts.new(p_root + perp_xy * (w * 0.50))
        v2 = bm.verts.new(p_mid  + perp_xy * (w * 0.34))
        v3 = bm.verts.new(p_mid  - perp_xy * (w * 0.34))
        v4 = bm.verts.new(p_tip)

        f1 = bm.faces.new((v0, v1, v2, v3))
        f2 = bm.faces.new((v3, v2, v4))
        f1.smooth = True
        f2.smooth = True

        uv_map = {v0: (0.0, 0.0), v1: (1.0, 0.0), v2: (0.85, 0.56), v3: (0.15, 0.56), v4: (0.5, 1.0)}
        vc_map = {v0: (0.05, 0.20, 0.05, 1.0), v1: (0.05, 0.20, 0.05, 1.0),
                  v2: (0.14, 0.45, 0.10, 1.0), v3: (0.14, 0.45, 0.10, 1.0),
                  v4: (0.24, 0.65, 0.14, 1.0)}
        for f in (f1, f2):
            for lp in f.loops:
                lp[uv_layer].uv = uv_map[lp.vert]
                lp[vcol_layer] = vc_map[lp.vert]

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    me.update()

    # Attach clean fallback material
    mat = bpy.data.materials.new("GrassClusterLowMat")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.18, 0.35, 0.11, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.90
    obj.data.materials.append(mat)

    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    bpy.ops.export_scene.gltf(
        filepath=GRASS_GLB_OUT,
        export_format='GLB',
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_normals=True,
        export_texcoords=True,
        export_materials='EXPORT',
    )
    print(f"[GRASS MESH] Exported {GRASS_GLB_OUT} | verts={len(me.vertices)} tris={tris} (0 alpha overdraw!)")
    return tris


def render_preview(alb_path, nrm_path, rgh_path):
    """Render a sunlit 3D terrain patch with our seamless PBR grass + 3D low grass clusters to verify ZERO tiling & lush look!"""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 640
    scene.render.filepath = PREVIEW_OUT
    scene.render.image_settings.file_format = 'JPEG'
    scene.render.image_settings.quality = 90

    world = bpy.data.worlds.new("Sky")
    scene.world = world
    bg = world.node_tree.nodes.get("Background") if world.node_tree else None
    if bg:
        bg.inputs[0].default_value = (0.48, 0.66, 0.85, 1.0)
        bg.inputs[1].default_value = 0.75

    bpy.ops.object.light_add(type='SUN', location=(6, -6, 10))
    sun = bpy.context.active_object
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(42), 0, math.radians(38))

    # Create broad undulating 32m x 32m terrain patch with 10x10 tiled seamless PBR grass + clustered 3D grass pockets!
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=48, y_subdivisions=48, size=32.0)
    ground = bpy.context.active_object
    for v in ground.data.vertices:
        v.co.z = 0.28 * math.sin(v.co.x * 0.22) * math.cos(v.co.y * 0.20)
    for f in ground.data.polygons:
        f.use_smooth = True
    ground.data.update()

    mat = bpy.data.materials.new("SeamlessGrassPreview")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (10.0, 10.0, 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    t_alb = nt.nodes.new("ShaderNodeTexImage"); t_alb.image = bpy.data.images.load(alb_path)
    t_nrm = nt.nodes.new("ShaderNodeTexImage"); t_nrm.image = bpy.data.images.load(nrm_path); t_nrm.image.colorspace_settings.name = 'Non-Color'
    t_rgh = nt.nodes.new("ShaderNodeTexImage"); t_rgh.image = bpy.data.images.load(rgh_path); t_rgh.image.colorspace_settings.name = 'Non-Color'
    nrm_node = nt.nodes.new("ShaderNodeNormalMap"); nrm_node.inputs["Strength"].default_value = 0.78

    nt.links.new(mp.outputs["Vector"], t_alb.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], t_nrm.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], t_rgh.inputs["Vector"])
    nt.links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(t_nrm.outputs["Color"], nrm_node.inputs["Color"])
    nt.links.new(nrm_node.outputs["Normal"], bsdf.inputs["Normal"])
    ground.data.materials.append(mat)

    # Scatter 18 organic clumps (6 tufts per clump = 108 clusters) to preview organic clumping!
    bpy.ops.import_scene.gltf(filepath=GRASS_GLB_OUT)
    proto = next(o for o in bpy.data.objects if o.type == 'MESH' and o != ground)
    rng = np.random.default_rng(77)
    for _c in range(18):
        cx = float(rng.uniform(-9.5, 9.5))
        cy = float(rng.uniform(-9.5, 9.5))
        for k in range(6):
            r = 0.0 if k == 0 else float(rng.uniform(0.35, 1.45))
            a = float(rng.uniform(0, math.tau))
            gx = cx + math.cos(a) * r
            gy = cy + math.sin(a) * r
            gz = 0.28 * math.sin(gx * 0.22) * math.cos(gy * 0.20)
            dup = proto.copy()
            dup.location = (gx, gy, gz - 0.015)
            dup.rotation_euler = (float(rng.uniform(-0.07, 0.07)), float(rng.uniform(-0.07, 0.07)), float(rng.uniform(0, math.tau)))
            sc = float(rng.uniform(0.95, 1.25)) if k == 0 else float(rng.uniform(0.68, 1.05))
            dup.scale = (sc, sc, sc * float(rng.uniform(0.84, 1.12)))
            bpy.context.scene.collection.objects.link(dup)
    bpy.data.objects.remove(proto, do_unlink=True)

    bpy.ops.object.camera_add(location=(0.0, -11.5, 7.2))
    cam = bpy.context.active_object
    cam.rotation_euler = (math.radians(54), 0, 0)
    cam.data.lens = 36.0
    scene.camera = cam

    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW] Rendered seamless PBR grass + 3D clusters -> {PREVIEW_OUT}")


def main():
    alb, nrm, rgh = generate_seamless_grass_textures()
    build_low_profile_grass_cluster_glb()
    render_preview(alb, nrm, rgh)
    print("=== SEAMLESS GRASS PBR & LOW CLUSTER DONE ===")


if __name__ == "__main__":
    main()
