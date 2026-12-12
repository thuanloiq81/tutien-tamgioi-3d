#!/usr/bin/env python3
r"""
Render updated Tien Thanh preview showing:
- Perfectly rounded outer island shore (no square corners!)
- 4 outer scenic ponds + outer fairy blossom trees, ornamental pines, coastal pavilions & lotus
- Ethereal translucent 7-color rainbow Xianxia barrier dome arching over the island
"""

import os
import json
import math
import random
import bpy
import bmesh
from mathutils import Vector

PROJ = r"d:\Games\game-3d"
TT_DIR = os.path.join(PROJ, "assets_3d", "tien_thanh")
PL_DIR = os.path.join(PROJ, "assets_3d", "dao_dong_bang")
OUT_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630"


def g2b(gx, gy, gz):
    return Vector((float(gx), float(-gz), float(gy)))


def reset_scene_eevee(w=960, h=540):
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
        bg.inputs["Color"].default_value = (0.48, 0.70, 0.90, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    sun_data = bpy.data.lights.new("Sun", type="SUN")
    sun_data.energy = 3.2
    sun_data.color = (1.0, 0.96, 0.88)
    sun = bpy.data.objects.new("Sun", sun_data)
    bpy.context.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(46), math.radians(15), math.radians(-38))

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 30.0
    cam_data.clip_end = 1000.0
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    sc.camera = cam
    return sc, cam


def aim_camera(cam, pos_g, tgt_g, lens=30.0):
    p, t = g2b(*pos_g), g2b(*tgt_g)
    cam.location = p
    cam.data.lens = lens
    cam.rotation_euler = (t - p).to_track_quat("-Z", "Y").to_euler()


def import_glb(path, pos=(0, 0, 0), ry=0.0, scale=1.0):
    if not os.path.exists(path):
        return
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    roots = [o for o in bpy.data.objects if o not in before and o.parent is None]
    for r in roots:
        r.location = g2b(*pos)
        r.rotation_mode = "XYZ"
        r.rotation_euler.z += ry
        r.scale = (r.scale.x * scale, r.scale.y * scale, r.scale.z * scale)


def clone_mesh_instances(path, xforms):
    if not os.path.exists(path) or not xforms:
        return
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new_objs = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new_objs if o.type == "MESH"]
    if not meshes:
        return
    base = meshes[0]
    for i, (gx, gy, gz, ry, sc) in enumerate(xforms):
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


def add_rainbow_dome_preview(radius=101.0):
    """Build translucent 7-color Fresnel rainbow dome in Blender EEVEE matching sect_rainbow_barrier.gdshader."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=64, v_segments=32, radius=radius)
    # Remove lower half below sea level Z = -1.8
    for v in list(bm.verts):
        if v.co.z < -2.2:
            bm.verts.remove(v)
    me = bpy.data.meshes.new("RainbowDome")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new("RainbowDome", me)
    bpy.context.collection.objects.link(ob)
    ob.location = (0, 0, -1.5)

    mat = bpy.data.materials.new("Mat_RainbowBarrier")
    mat.use_nodes = True
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    mix_sh = nt.nodes.new("ShaderNodeMixShader")
    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    emis = nt.nodes.new("ShaderNodeEmission")
    emis.inputs["Strength"].default_value = 1.65

    # Rainbow gradient driven by object normal/position swirl
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geom.outputs["Position"], sep.inputs["Vector"])
    # Combine X + Y + Z*1.6 into flowing 7-color ramp
    m1 = nt.nodes.new("ShaderNodeMath"); m1.operation = "MULTIPLY"; m1.inputs[1].default_value = 0.0045
    m2 = nt.nodes.new("ShaderNodeMath"); m2.operation = "MULTIPLY"; m2.inputs[1].default_value = 0.0075
    add1 = nt.nodes.new("ShaderNodeMath"); add1.operation = "ADD"
    wrap = nt.nodes.new("ShaderNodeMath"); wrap.operation = "FRACT"
    nt.links.new(sep.outputs["X"], m1.inputs[0])
    nt.links.new(sep.outputs["Z"], m2.inputs[0])
    nt.links.new(m1.outputs["Value"], add1.inputs[0])
    nt.links.new(m2.outputs["Value"], add1.inputs[1])
    nt.links.new(add1.outputs["Value"], wrap.inputs[0])

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cols = [
        (0.00, (0.98, 0.34, 0.38, 1)),
        (0.16, (1.00, 0.62, 0.26, 1)),
        (0.32, (0.98, 0.90, 0.36, 1)),
        (0.48, (0.32, 0.92, 0.56, 1)),
        (0.64, (0.24, 0.78, 0.98, 1)),
        (0.80, (0.40, 0.46, 0.98, 1)),
        (0.96, (0.84, 0.42, 0.98, 1)),
    ]
    cr.elements[0].position, cr.elements[0].color = cols[0]
    cr.elements[1].position, cr.elements[1].color = cols[-1]
    for pos, col in cols[1:-1]:
        e = cr.elements.new(pos)
        e.color = col
    nt.links.new(wrap.outputs["Value"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], emis.inputs["Color"])

    # Fresnel opacity: dreamy translucent rim (~0.38), ultra-clear center (~0.04)
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.28
    fac_m = nt.nodes.new("ShaderNodeMath"); fac_m.operation = "MULTIPLY"; fac_m.inputs[1].default_value = 0.44
    nt.links.new(lw.outputs["Facing"], fac_m.inputs[0])

    nt.links.new(fac_m.outputs["Value"], mix_sh.inputs["Fac"])
    nt.links.new(trans.outputs["BSDF"], mix_sh.inputs[1])
    nt.links.new(emis.outputs["Emission"], mix_sh.inputs[2])
    nt.links.new(mix_sh.outputs["Shader"], out.inputs["Surface"])
    ob.data.materials.append(mat)
    return ob


def main():
    with open(os.path.join(TT_DIR, "tien_thanh_heightfield.json"), "r", encoding="utf-8") as f:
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
    import_glb(os.path.join(TT_DIR, "tien_thanh_terrain.glb"))
    import_glb(os.path.join(TT_DIR, "tien_thanh_wall.glb"))
    import_glb(os.path.join(TT_DIR, "tien_thanh_grand_stairs.glb"))
    import_glb(os.path.join(TT_DIR, "tien_thanh_water.glb"))

    for fn, pos, ry, scl in [
        ("dai_dien_tong_mon_opt.glb", (0, 6.50, -49), 0.0, 1.15),
        ("tang_kinh_cac_opt.glb", (-24, 0.0, -30), 0.45, 1.0),
        ("dau_gia_cac_opt.glb", (24, 0.0, -30), -0.45, 1.0),
        ("dan_duoc_dien_opt.glb", (-34, 0.0, -14), 1.25, 1.0),
        ("than_binh_cac_opt.glb", (-36, 0.0, 4), 1.55, 1.0),
        ("tran_phap_dai_opt.glb", (34, 0.0, -14), -1.25, 1.0),
        ("phuong_thi_shop_opt.glb", (36, 0.0, 4), -1.55, 1.0),
        ("bounty_office_opt.glb", (-20, 0.0, 40), 2.75, 1.0),
        ("loi_dai_arena_opt.glb", (22, 0.0, 40), -2.75, 1.08),
    ]:
        import_glb(os.path.join(TT_DIR, "buildings", fn), pos, ry, scl)

    fairy_coords = [
        (-33, 18, 1.18, 0.4), (-56, 20, 1.25, 1.9), (-52, -2, 1.10, 3.1),
        (33, 18, 1.15, 2.2), (56, 20, 1.22, 0.8), (52, -2, 1.08, 4.4),
        (-15, -50.5, 1.24, 1.1), (15, -50.5, 1.24, 3.8),
        (-52, 36, 1.12, 5.1), (-34, 52, 1.15, 2.7), (36, 52, 1.12, 0.3),
        (-24, 84, 1.18, 0.9), (24, 84, 1.18, 2.5), (-76, 44, 1.14, 1.4), (76, 44, 1.14, 4.1),
        (-86, -14, 1.20, 3.3), (86, -14, 1.20, 0.6), (-75, -48, 1.16, 5.2), (75, -48, 1.16, 2.1),
        (-28, -84, 1.22, 1.8), (28, -84, 1.22, 4.7), (-48, 74, 1.10, 3.6), (48, 74, 1.10, 0.2),
    ]
    clone_mesh_instances(os.path.join(TT_DIR, "fairy_ancient_tree.glb"), [(x, sh(x, z) - 0.22, z, ry, sc) for x, z, sc, ry in fairy_coords])

    pines = []
    for k in range(22):
        ang = k * math.tau / 22.0 + 0.14
        rr = 87.0 if k % 2 == 0 else 81.5
        px, pz = math.cos(ang) * rr, math.sin(ang) * rr
        if abs(px) < 9 and pz > 68:
            continue
        if sh(px, pz) > -0.25:
            pines.append((px, sh(px, pz) - 0.1, pz, k * 1.1, 1.08))
    clone_mesh_instances(os.path.join(TT_DIR, "ornamental_pine.glb"), pines)

    pavs = [
        (-59, sh(-59, 11) - 0.06, 11, 0.0, 0.95), (59, sh(59, 11) - 0.06, 11, math.pi, 0.95),
        (-34, sh(-34, -52) - 0.06, -52, 0.6, 0.88), (34, sh(34, -52) - 0.06, -52, -0.6, 0.88),
        (-87, sh(-87, 12) - 0.06, 12, 0.1, 0.82), (87, sh(87, 12) - 0.06, 12, math.pi - 0.1, 0.82),
        (0, sh(0, -88) - 0.06, -88, -math.pi * 0.5, 0.84),
    ]
    clone_mesh_instances(os.path.join(TT_DIR, "scenic_pavilion.glb"), pavs)

    rng = random.Random(2026)
    lotus = []
    for cx, cz, rad, cnt in [(-47, 11, 9.5, 22), (47, 11, 9.5, 22), (-61, -61, 5.6, 12), (61, -61, 5.6, 12), (-61, 61, 5.6, 12), (61, 61, 5.6, 12)]:
        for _ in range(cnt):
            a, rr = rng.random() * math.tau, math.sqrt(rng.random()) * rad
            gx, gz = cx + math.cos(a) * rr, cz + math.sin(a) * rr * 0.8
            if sh(gx, gz) < -1.35:
                lotus.append((gx, -1.19, gz, rng.random() * math.tau, rng.uniform(0.8, 1.35)))
    clone_mesh_instances(os.path.join(TT_DIR, "lotus_pond_cluster.glb"), lotus)

    boulders = []
    for i in range(14):
        a = i * math.tau / 14.0 + 0.22
        gx, gz = math.cos(a) * 92.8, math.sin(a) * 92.8
        if abs(gx) < 10 and gz > 75:
            continue
        if sh(gx, gz) > -1.0:
            boulders.append((gx, sh(gx, gz) - 0.2, gz, i * 1.3, 0.85))
    clone_mesh_instances(os.path.join(PL_DIR, "rock_boulder_large.glb"), boulders)

    dome = add_rainbow_dome_preview(101.0)

    views = [
        ("tt_round_v1_dome_far.jpg",   (0, 118, 185),   (0, 14, 0),      30.0),
        ("tt_round_v2_outer_pond.jpg", (52, 22, 108),   (62, 1.5, 58),   32.0),
        ("tt_round_v3_summit_fix.jpg", (0, 16, 18),     (0, 8.0, -50),   32.0),
        ("tt_round_v4_top_round.jpg",  (0, 210, 85),    (0, 0, 0),       30.0),
    ]
    for fn, p, t, lens in views:
        # Turn dome off only on top-down pure coastline verification shot? Keep ON on v1,v2,v3 and subtle on v4 so user sees both round shore & dome!
        aim_camera(cam, p, t, lens)
        sc.render.filepath = os.path.join(OUT_DIR, fn)
        bpy.ops.render.render(write_still=True)
    print("[DONE] Rendered rounded Tien Thanh + 7-color barrier dome previews.")


if __name__ == "__main__":
    main()
