#!/usr/bin/env python3
r"""
Render multi-angle preview sheets in Blender 5.2 (EEVEE) for BOTH:
  1. Đảo Thành Chính Mới (Tiên Thành Tam Giới) -> tien_thanh_preview_sheet.jpg
  2. Đại Đảo 5 Vùng Liền Mạch -> dai_dao_5_vung_preview_sheet.jpg
"""

import os
import json
import math
import random
import bpy
from mathutils import Vector

PROJ = r"d:\Games\game-3d"
TT_DIR = os.path.join(PROJ, "assets_3d", "tien_thanh")
DD_DIR = os.path.join(PROJ, "assets_3d", "dai_dao_5_vung")
PL_DIR = os.path.join(PROJ, "assets_3d", "dao_dong_bang")
OUT_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630"
os.makedirs(OUT_DIR, exist_ok=True)


def g2b(gx, gy, gz):
    return Vector((float(gx), float(-gz), float(gy)))


def reset_scene_eevee(w=960, h=540, sky_col=(0.48, 0.70, 0.90, 1.0)):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = w
    sc.render.resolution_y = h
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "JPEG"
    sc.render.image_settings.quality = 92
    if hasattr(sc, "eevee"):
        sc.eevee.taa_render_samples = 16

    world = bpy.data.worlds.new("SkyWorld")
    sc.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = sky_col
        bg.inputs["Strength"].default_value = 0.85

    sun_data = bpy.data.lights.new("Sun", type="SUN")
    sun_data.energy = 3.2
    sun_data.color = (1.0, 0.96, 0.88)
    sun = bpy.data.objects.new("Sun", sun_data)
    bpy.context.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(46), math.radians(15), math.radians(-38))

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 35.0
    cam_data.clip_end = 1000.0
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    sc.camera = cam
    return sc, cam


def aim_camera(cam, pos_godot, target_godot, lens=34.0):
    p = g2b(*pos_godot)
    t = g2b(*target_godot)
    cam.location = p
    cam.data.lens = lens
    direction = t - p
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def import_glb(path, pos_godot=(0, 0, 0), rot_y_godot=0.0, scale=1.0):
    if not os.path.exists(path):
        return []
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new_objs = [o for o in bpy.data.objects if o not in before]
    roots = [o for o in new_objs if o.parent is None]
    for r in roots:
        r.location = g2b(*pos_godot)
        r.rotation_mode = "XYZ"
        # glTF import puts +90 deg X if needed; rotate around Blender Z (Godot Y)
        r.rotation_euler.z += rot_y_godot
        r.scale = (r.scale.x * scale, r.scale.y * scale, r.scale.z * scale)
    return roots


def clone_mesh_instances(path, transforms_godot):
    """Import GLB once and duplicate linked mesh data for fast rich scatter renders."""
    if not os.path.exists(path) or not transforms_godot:
        return
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new_objs = [o for o in bpy.data.objects if o not in before]
    mesh_objs = [o for o in new_objs if o.type == "MESH"]
    if not mesh_objs:
        return
    base = mesh_objs[0]
    # Remove any helper empties and reposition base
    for i, (gx, gy, gz, ry, sc) in enumerate(transforms_godot):
        if i == 0:
            ob = base
        else:
            ob = bpy.data.objects.new(f"{base.name}_{i}", base.data)
            bpy.context.collection.objects.link(ob)
        ob.parent = None
        ob.location = g2b(gx, gy, gz)
        ob.rotation_mode = "XYZ"
        ob.rotation_euler = (0.0, 0.0, ry)
        ob.scale = (sc, sc, sc)
    for o in new_objs:
        if o != base and o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)


def load_hf(path):
    with open(path, "r", encoding="utf-8") as f:
        d = json.load(f)
    wh = float(d["world_half"])
    gn = int(d["grid_size"])
    hs = d["heights"]
    def sample(gx, gz):
        u = max(0.0, min(1.0, (gx + wh) / (2.0 * wh)))
        v = max(0.0, min(1.0, (gz + wh) / (2.0 * wh)))
        fx, fz = u * (gn - 1), v * (gn - 1)
        x0, z0 = min(int(fx), gn - 2), min(int(fz), gn - 2)
        tx, tz = fx - x0, fz - z0
        return ((hs[z0 * gn + x0] * (1 - tx) + hs[z0 * gn + x0 + 1] * tx) * (1 - tz) +
                (hs[(z0 + 1) * gn + x0] * (1 - tx) + hs[(z0 + 1) * gn + x0 + 1] * tx) * tz)
    return sample


def render_tien_thanh_views():
    print("=== Rendering New Tien Thanh (Capital Island) 4-Angle Previews ===")
    sc, cam = reset_scene_eevee(960, 540, sky_col=(0.56, 0.76, 0.94, 1.0))
    sh = load_hf(os.path.join(TT_DIR, "tien_thanh_heightfield.json"))

    import_glb(os.path.join(TT_DIR, "tien_thanh_terrain.glb"))
    import_glb(os.path.join(TT_DIR, "tien_thanh_wall.glb"))
    import_glb(os.path.join(TT_DIR, "tien_thanh_grand_stairs.glb"))
    import_glb(os.path.join(TT_DIR, "tien_thanh_water.glb"))

    # 9 Optimized Buildings (Đại Điện Chưởng Môn at summit +6.50m, largest!)
    blds = [
        ("dai_dien_tong_mon_opt.glb", (0, 6.50, -49), 0.0, 1.15),
        ("tang_kinh_cac_opt.glb", (-24, 0.0, -30), 0.45, 1.0),
        ("dau_gia_cac_opt.glb", (24, 0.0, -30), -0.45, 1.0),
        ("dan_duoc_dien_opt.glb", (-34, 0.0, -14), 1.25, 1.0),
        ("than_binh_cac_opt.glb", (-36, 0.0, 4), 1.55, 1.0),
        ("tran_phap_dai_opt.glb", (34, 0.0, -14), -1.25, 1.0),
        ("phuong_thi_shop_opt.glb", (36, 0.0, 4), -1.55, 1.0),
        ("bounty_office_opt.glb", (-20, 0.0, 40), 2.75, 1.0),
        ("loi_dai_arena_opt.glb", (22, 0.0, 40), -2.75, 1.08),
    ]
    for fn, pos, ry, scl in blds:
        import_glb(os.path.join(TT_DIR, "buildings", fn), pos, ry, scl)

    # Fairy ancient trees, ornamental pines, pavilions, lotus
    fairy_pts = [
        (-33, sh(-33, 18), 18, 0.4, 1.18), (-56, sh(-56, 20), 20, 1.9, 1.25),
        (-52, sh(-52, -2), -2, 3.1, 1.10), (33, sh(33, 18), 18, 2.2, 1.15),
        (56, sh(56, 20), 20, 0.8, 1.22), (52, sh(52, -2), -2, 4.4, 1.08),
        (-19.5, 6.50, -52, 1.1, 1.28), (19.5, 6.50, -52, 3.8, 1.28),
        (-52, 0.25, 36, 5.1, 1.12), (-34, 0.0, 52, 2.7, 1.15), (36, 0.0, 52, 0.3, 1.12),
    ]
    clone_mesh_instances(os.path.join(TT_DIR, "fairy_ancient_tree.glb"), fairy_pts)
    pav_pts = [(-59, sh(-59, 11), 11, 0.0, 0.95), (59, sh(59, 11), 11, math.pi, 0.95),
               (-34, sh(-34, -52), -52, 0.6, 0.88), (34, sh(34, -52), -52, -0.6, 0.88)]
    clone_mesh_instances(os.path.join(TT_DIR, "scenic_pavilion.glb"), pav_pts)
    rng = random.Random(101)
    lotus_pts = []
    for cx, cz in [(-47, 11), (47, 11)]:
        for _ in range(24):
            a, d = rng.random() * 6.28, math.sqrt(rng.random()) * 9.0
            gx, gz = cx + math.cos(a) * d, cz + math.sin(a) * d * 0.78
            if sh(gx, gz) < -1.35:
                lotus_pts.append((gx, -1.19, gz, rng.random() * 6.28, rng.uniform(0.8, 1.35)))
    clone_mesh_instances(os.path.join(TT_DIR, "lotus_pond_cluster.glb"), lotus_pts)

    views = [
        ("tt_v1_aerial.jpg",      (0, 92, 112),    (0, 2, -10),    30.0),
        ("tt_v2_wall_patrol.jpg", (54, 15, 64),    (66, 5.2, 26),  32.0),
        ("tt_v3_summit_plaza.jpg",(0, 14, 24),     (0, 8.0, -45),  32.0),
        ("tt_v4_pond_fairy.jpg",  (-24, 12, 34),   (-49, 1.5, 11), 34.0),
    ]
    out_files = []
    for fn, p, t, lens in views:
        aim_camera(cam, p, t, lens)
        fp = os.path.join(OUT_DIR, fn)
        sc.render.filepath = fp
        bpy.ops.render.render(write_still=True)
        out_files.append(fp)
    return out_files


def render_great_island_views():
    print("=== Rendering Great Island 5-Biome 3D Previews ===")
    sc, cam = reset_scene_eevee(960, 540, sky_col=(0.56, 0.74, 0.88, 1.0))
    sh = load_hf(os.path.join(DD_DIR, "great_island_heightfield.json"))

    import_glb(os.path.join(DD_DIR, "dai_dao_terrain.glb"))
    import_glb(os.path.join(DD_DIR, "dai_dao_water.glb"))

    rng = random.Random(2026)
    # Scatter representative props across all 5 ecosystems for rich visual verification!
    p_trees, f_trees, f_lotus, s_trees, s_reeds, s_mud, d_cacti, d_boulders, d_skel = [], [], [], [], [], [], [], [], []
    for _ in range(55):
        x, z = rng.uniform(-155, -14), rng.uniform(14, 155)
        y = sh(x, z)
        if math.hypot(x, z) > 40 and y > -0.3:
            p_trees.append((x, y - 0.08, z, rng.random() * 6.28, rng.uniform(0.9, 1.3)))
    for _ in range(95):
        x, z = rng.uniform(-158, -14), rng.uniform(-158, -14)
        y = sh(x, z)
        if math.hypot(x, z) > 40 and y > -0.3:
            f_trees.append((x, y - 0.1, z, rng.random() * 6.28, rng.uniform(0.85, 1.3)))
    for cx, cz in [(-112, -44), (-52, -112)]:
        for _ in range(36):
            a, d = rng.random() * 6.28, math.sqrt(rng.random()) * 13.0
            gx, gz = cx + math.cos(a) * d, cz + math.sin(a) * d * 0.8
            if sh(gx, gz) < -1.0:
                f_lotus.append((gx, -0.84, gz, rng.random() * 6.28, rng.uniform(0.9, 1.5)))
    for _ in range(85):
        x, z = rng.uniform(14, 158), rng.uniform(-158, -14)
        y = sh(x, z)
        if math.hypot(x, z) > 40 and y > -1.6:
            s_trees.append((x, max(y, -1.05), z, rng.random() * 6.28, rng.uniform(0.9, 1.3)))
    for _ in range(180):
        x, z = rng.uniform(14, 155), rng.uniform(-155, -14)
        y = sh(x, z)
        if math.hypot(x, z) > 38 and -1.2 < y < 1.2:
            s_reeds.append((x, max(y, -0.95), z, rng.random() * 6.28, rng.uniform(0.9, 1.4)))
    for _ in range(60):
        x, z = rng.uniform(16, 150), rng.uniform(-150, -16)
        y = sh(x, z)
        if math.hypot(x, z) > 38 and -0.65 < y < 0.8:
            s_mud.append((x, y + 0.02, z, rng.random() * 6.28, rng.uniform(0.9, 1.6)))
    for _ in range(80):
        x, z = rng.uniform(16, 158), rng.uniform(16, 158)
        y = sh(x, z)
        if math.hypot(x, z) > 40 and y > -0.2:
            d_cacti.append((x, y - 0.05, z, rng.random() * 6.28, rng.uniform(0.8, 1.35)))
    for _ in range(28):
        x, z = rng.uniform(18, 155), rng.uniform(18, 155)
        y = sh(x, z)
        if math.hypot(x, z) > 42 and y > -0.1:
            d_boulders.append((x, y - 0.15, z, rng.random() * 6.28, rng.uniform(0.9, 1.5)))
    for _ in range(14):
        x, z = rng.uniform(26, 145), rng.uniform(26, 145)
        y = sh(x, z)
        if math.hypot(x, z) > 45 and y > 0.0:
            d_skel.append((x, y - 0.03, z, rng.random() * 6.28, rng.uniform(1.0, 1.45)))

    b_pillars = []
    for i in range(16):
        deg = i * (360.0 / 16.0)
        if any(abs(((deg - d + 180) % 360) - 180) < 13 for d in [45, 135, 225, 315]):
            continue
        rad = math.radians(deg)
        px, pz = math.cos(rad) * 35.5, math.sin(rad) * 35.5
        b_pillars.append((px, sh(px, pz) - 0.15, pz, rad, 1.15))

    clone_mesh_instances(os.path.join(PL_DIR, "tree_plains_med.glb"), p_trees)
    clone_mesh_instances(os.path.join(DD_DIR, "forest_ancient_tree.glb"), f_trees)
    clone_mesh_instances(os.path.join(DD_DIR, "forest_lotus_cluster.glb"), f_lotus)
    clone_mesh_instances(os.path.join(DD_DIR, "swamp_submerged_tree.glb"), s_trees)
    clone_mesh_instances(os.path.join(DD_DIR, "swamp_reed_clump.glb"), s_reeds)
    clone_mesh_instances(os.path.join(DD_DIR, "swamp_mud_puddle.glb"), s_mud)
    clone_mesh_instances(os.path.join(DD_DIR, "desert_cactus.glb"), d_cacti)
    clone_mesh_instances(os.path.join(DD_DIR, "desert_boulder_large.glb"), d_boulders)
    clone_mesh_instances(os.path.join(DD_DIR, "desert_beast_skeleton.glb"), d_skel)
    clone_mesh_instances(os.path.join(DD_DIR, "boss_obsidian_pillar.glb"), b_pillars)

    views = [
        ("dd_v1_aerial.jpg",      (0, 185, 210),    (0, 0, 0),       28.0),
        ("dd_v2_forest_swamp.jpg",(-65, 26, -10),   (-105, 1, -55),  34.0),
        ("dd_v3_desert_boss.jpg", (54, 24, 92),     (88, 2, 72),     34.0),
        ("dd_v4_boss_arena.jpg",  (0, 26, 56),      (0, 3.6, 0),     32.0),
    ]
    out_files = []
    for fn, p, t, lens in views:
        aim_camera(cam, p, t, lens)
        fp = os.path.join(OUT_DIR, fn)
        sc.render.filepath = fp
        bpy.ops.render.render(write_still=True)
        out_files.append(fp)
    return out_files


if __name__ == "__main__":
    render_tien_thanh_views()
    render_great_island_views()
    print("[DONE] All 8 preview frames rendered cleanly.")
