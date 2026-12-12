#!/usr/bin/env python3
r"""
Render multi-angle preview sheet in Blender 5.2 (EEVEE) for the expanded
1,000m x 1,000m Great Island 5 Biomes (with preserved R=32m World Boss Arena).
"""

import os
import json
import math
import random
import bpy
from mathutils import Vector

PROJ = r"d:\Games\game-3d"
DD_DIR = os.path.join(PROJ, "assets_3d", "dai_dao_5_vung")
PL_DIR = os.path.join(PROJ, "assets_3d", "dao_dong_bang")
OUT_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630"


def g2b(gx, gy, gz):
    return Vector((float(gx), float(-gz), float(gy)))


def reset_scene_eevee(w=960, h=540, sky_col=(0.56, 0.74, 0.88, 1.0)):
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
    bg = world.node_tree.nodes.get("Background")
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
    cam_data.lens = 32.0
    cam_data.clip_end = 2500.0
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    sc.camera = cam
    return sc, cam


def aim_camera(cam, pos_godot, target_godot, lens=32.0):
    p = g2b(*pos_godot)
    t = g2b(*target_godot)
    cam.location = p
    cam.data.lens = lens
    cam.rotation_euler = (t - p).to_track_quat("-Z", "Y").to_euler()


def import_glb(path):
    if os.path.exists(path):
        bpy.ops.import_scene.gltf(filepath=path)


def clone_mesh_instances(path, transforms_godot):
    if not os.path.exists(path) or not transforms_godot:
        return
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new_objs = [o for o in bpy.data.objects if o not in before]
    mesh_objs = [o for o in new_objs if o.type == "MESH"]
    if not mesh_objs:
        return
    base = mesh_objs[0]
    for i, (gx, gy, gz, ry, sc) in enumerate(transforms_godot):
        ob = base if i == 0 else bpy.data.objects.new(f"{base.name}_{i}", base.data)
        if i > 0:
            bpy.context.collection.objects.link(ob)
        ob.parent = None
        ob.location = g2b(gx, gy, gz)
        ob.rotation_mode = "XYZ"
        ob.rotation_euler = (0.0, 0.0, ry)
        ob.scale = (sc, sc, sc)
    for o in new_objs:
        if o != base and o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)


def main():
    print("=== Rendering 1,000m x 1,000m Great Island 5-Biome Previews ===")
    with open(os.path.join(DD_DIR, "great_island_heightfield.json"), "r", encoding="utf-8") as f:
        d = json.load(f)
    wh, gn, hs = float(d["world_half"]), int(d["grid_size"]), d["heights"]

    def sh(gx, gz):
        u = max(0.0, min(1.0, (gx + wh) / (2.0 * wh)))
        v = max(0.0, min(1.0, (gz + wh) / (2.0 * wh)))
        fx, fz = u * (gn - 1), v * (gn - 1)
        x0, z0 = min(int(fx), gn - 2), min(int(fz), gn - 2)
        tx, tz = fx - x0, fz - z0
        return ((hs[z0 * gn + x0] * (1 - tx) + hs[z0 * gn + x0 + 1] * tx) * (1 - tz) +
                (hs[(z0 + 1) * gn + x0] * (1 - tx) + hs[(z0 + 1) * gn + x0 + 1] * tx) * tz)

    sc, cam = reset_scene_eevee(960, 540)
    import_glb(os.path.join(DD_DIR, "dai_dao_terrain.glb"))
    import_glb(os.path.join(DD_DIR, "dai_dao_water.glb"))

    rng = random.Random(1000)
    p_trees, f_trees, f_lotus, s_trees, s_reeds, d_cacti, d_boulders, d_skel = [], [], [], [], [], [], [], []
    for _ in range(180):
        x, z = rng.uniform(-395, -24), rng.uniform(24, 395)
        y = sh(x, z)
        if 44 < math.hypot(x, z) < 405 and y > -0.2:
            p_trees.append((x, y - 0.08, z, rng.random() * 6.28, rng.uniform(0.9, 1.35)))
    for _ in range(280):
        x, z = rng.uniform(-395, -24), rng.uniform(-395, -24)
        y = sh(x, z)
        if 44 < math.hypot(x, z) < 405 and y > -0.2:
            f_trees.append((x, y - 0.10, z, rng.random() * 6.28, rng.uniform(0.9, 1.38)))
    for px, pz, rx, rz in d.get("forest_lotus_ponds", []):
        for _ in range(42):
            a, rr = rng.random() * 6.28, math.sqrt(rng.random())
            gx, gz = px + math.cos(a) * rr * rx * 0.78, pz + math.sin(a) * rr * rz * 0.78
            if sh(gx, gz) < -1.0:
                f_lotus.append((gx, -0.84, gz, rng.random() * 6.28, rng.uniform(0.9, 1.5)))
    for _ in range(240):
        x, z = rng.uniform(24, 395), rng.uniform(-395, -24)
        y = sh(x, z)
        if 44 < math.hypot(x, z) < 405 and y > -1.6:
            s_trees.append((x, max(y, -1.05), z, rng.random() * 6.28, rng.uniform(0.9, 1.35)))
    for _ in range(260):
        x, z = rng.uniform(24, 395), rng.uniform(-395, -24)
        y = sh(x, z)
        if 42 < math.hypot(x, z) < 400 and -1.2 < y < 1.2:
            s_reeds.append((x, max(y, -0.95), z, rng.random() * 6.28, rng.uniform(0.9, 1.45)))
    for _ in range(240):
        x, z = rng.uniform(24, 395), rng.uniform(24, 395)
        y = sh(x, z)
        if 44 < math.hypot(x, z) < 405 and y > -0.2:
            d_cacti.append((x, y - 0.05, z, rng.random() * 6.28, rng.uniform(0.85, 1.45)))
    for _ in range(85):
        x, z = rng.uniform(28, 395), rng.uniform(28, 395)
        y = sh(x, z)
        if 46 < math.hypot(x, z) < 400 and y > -0.1:
            d_boulders.append((x, y - 0.15, z, rng.random() * 6.28, rng.uniform(0.95, 1.65)))
    for _ in range(42):
        x, z = rng.uniform(36, 385), rng.uniform(36, 385)
        y = sh(x, z)
        if 50 < math.hypot(x, z) < 390 and y > 0.0:
            d_skel.append((x, y - 0.03, z, rng.random() * 6.28, rng.uniform(1.0, 1.55)))

    b_pillars = []
    for i in range(16):
        deg = i * (360.0 / 16.0)
        if any(abs(((deg - dd + 180) % 360) - 180) < 13 for dd in [45, 135, 225, 315]):
            continue
        rad = math.radians(deg)
        px, pz = math.cos(rad) * 35.5, math.sin(rad) * 35.5
        b_pillars.append((px, sh(px, pz) - 0.15, pz, rad, 1.15))

    clone_mesh_instances(os.path.join(PL_DIR, "tree_plains_med.glb"), p_trees)
    clone_mesh_instances(os.path.join(DD_DIR, "forest_ancient_tree.glb"), f_trees)
    clone_mesh_instances(os.path.join(DD_DIR, "forest_lotus_cluster.glb"), f_lotus)
    clone_mesh_instances(os.path.join(DD_DIR, "swamp_submerged_tree.glb"), s_trees)
    clone_mesh_instances(os.path.join(DD_DIR, "swamp_reed_clump.glb"), s_reeds)
    clone_mesh_instances(os.path.join(DD_DIR, "desert_cactus.glb"), d_cacti)
    clone_mesh_instances(os.path.join(DD_DIR, "desert_boulder_large.glb"), d_boulders)
    clone_mesh_instances(os.path.join(DD_DIR, "desert_beast_skeleton.glb"), d_skel)
    clone_mesh_instances(os.path.join(DD_DIR, "boss_obsidian_pillar.glb"), b_pillars)

    views = [
        ("dd1000_v1_aerial.jpg",      (0, 420, 490),       (0, 0, 0),          28.0),
        ("dd1000_v2_forest_lotus.jpg",(-185, 34, -45),     (-260, 1, -115),    34.0),
        ("dd1000_v3_desert_dunes.jpg",(145, 32, 240),      (215, 2, 185),      34.0),
        ("dd1000_v4_boss_arena.jpg",  (0, 28, 62),         (0, 3.6, 0),        32.0),
    ]
    for fn, p, t, lens in views:
        aim_camera(cam, p, t, lens)
        sc.render.filepath = os.path.join(OUT_DIR, fn)
        bpy.ops.render.render(write_still=True)
    print("[DONE] Rendered 1,000m Great Island 4 views.")


if __name__ == "__main__":
    main()
