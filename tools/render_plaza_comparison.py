#!/usr/bin/env python3
r"""
Render ảnh đối chiếu đúng góc nhìn thực tế từ sân gạch tròn nhìn ra lối mòn,
bụi cỏ nhỏ (xanh lá tự nhiên, hết trắng bạc), cây và đá tảng trên Đảo Đồng Bằng.
"""

import os
import json
import math
import random
import shutil
import bpy
from mathutils import Vector, Euler

PROJECT_DIR = r"d:\Games\game-3d"
ASSET_DIR = os.path.join(PROJECT_DIR, "assets_3d", "dao_dong_bang")
PREVIEW_DIR = os.path.join(ASSET_DIR, "previews")
ARTIFACT_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630"
HF_PATH = os.path.join(ASSET_DIR, "dao_dong_bang_heightfield.json")
os.makedirs(PREVIEW_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_render(width=1440, height=820):
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE"
    except Exception:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    scene.view_settings.exposure = 0.05
    if hasattr(scene, "eevee"):
        try:
            scene.eevee.taa_render_samples = 32
        except Exception:
            pass


def setup_sky_and_sun():
    scene = bpy.context.scene
    world = bpy.data.worlds.new("PlainsSky")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = "NISHITA"
    except Exception:
        pass
    if hasattr(sky, "sun_elevation"):
        sky.sun_elevation = math.radians(33.0)
    if hasattr(sky, "sun_rotation"):
        sky.sun_rotation = math.radians(142.0)
    if hasattr(sky, "air_density"):
        sky.air_density = 1.65
    if hasattr(sky, "dust_density"):
        sky.dust_density = 1.35
    if hasattr(sky, "ozone_density"):
        sky.ozone_density = 2.4
    bg.inputs["Strength"].default_value = 0.28
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    sun_data = bpy.data.lights.new("SunMain", type="SUN")
    sun_data.energy = 3.1
    sun_data.color = (1.0, 0.95, 0.85)
    sun_data.angle = math.radians(1.5)
    sun_obj = bpy.data.objects.new("SunMain", sun_data)
    scene.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = Euler((math.radians(54.0), math.radians(12.0), math.radians(-40.0)), "XYZ")

    fill_data = bpy.data.lights.new("SkyFill", type="SUN")
    fill_data.energy = 0.52
    fill_data.color = (0.64, 0.82, 0.98)
    fill_data.use_shadow = False
    fill_obj = bpy.data.objects.new("SkyFill", fill_data)
    scene.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = Euler((math.radians(65.0), 0.0, math.radians(135.0)), "XYZ")


def import_glb_as_collection(path: str, coll_name: str):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new_objs = [o for o in bpy.data.objects if o not in before]
    coll = bpy.data.collections.new(coll_name)
    bpy.context.scene.collection.children.link(coll)
    for o in new_objs:
        for c in list(o.users_collection):
            c.objects.unlink(o)
        coll.objects.link(o)
    return [o for o in new_objs if o.type == "MESH"]


def make_natural_grass_material(name: str, with_flowers: bool = False):
    """Mô phỏng đúng plains_grass_3d.gdshader: xanh lá tự nhiên, lì ánh sáng (Roughness 0.90, Specular 0.06)."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = False
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.90
    bsdf.inputs["Specular IOR Level"].default_value = 0.06
    bsdf.inputs["Metallic"].default_value = 0.0

    # Gradient gốc -> ngọn theo UV.y
    uv = nt.nodes.new("ShaderNodeTexCoord")
    sep_uv = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(uv.outputs["UV"], sep_uv.inputs["Vector"])

    def srgb_to_lin(rgb):
        return tuple(c ** 2.2 for c in rgb) + (1.0,)

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = srgb_to_lin((0.08, 0.17, 0.05))
    em = ramp.color_ramp.elements.new(0.55)
    em.color = srgb_to_lin((0.16, 0.30, 0.09))
    ramp.color_ramp.elements[1].position = 1.0
    ramp.color_ramp.elements[1].color = srgb_to_lin((0.28, 0.43, 0.14))
    nt.links.new(sep_uv.outputs["Y"], ramp.inputs["Fac"])

    if with_flowers:
        attr = nt.nodes.new("ShaderNodeAttribute")
        attr.attribute_name = "Col"
        sep_c = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(attr.outputs["Color"], sep_c.inputs["Color"])
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = 0.32
        mr.inputs["From Max"].default_value = 0.58
        nt.links.new(sep_c.outputs["Red"], mr.inputs["Value"])

        mix_f = nt.nodes.new("ShaderNodeMix")
        mix_f.data_type = "RGBA"
        mix_f.inputs["B"].default_value = (0.92, 0.86, 0.56, 1.0)
        nt.links.new(mr.outputs["Result"], mix_f.inputs["Factor"])
        nt.links.new(ramp.outputs["Color"], mix_f.inputs["A"])
        nt.links.new(mix_f.outputs["Result"], bsdf.inputs["Base Color"])
    else:
        nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_water_preview_material(attr_name="Col"):
    mat = bpy.data.materials.new("WaterPreviewMat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.14
    bsdf.inputs["Specular IOR Level"].default_value = 0.42
    bsdf.inputs["Alpha"].default_value = 0.88
    attr = nt.nodes.new("ShaderNodeAttribute")
    attr.attribute_name = attr_name
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(attr.outputs["Color"], sep.inputs["Color"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.03
    ramp.color_ramp.elements[0].color = (0.55, 0.86, 0.84, 1.0)
    e_mid = ramp.color_ramp.elements.new(0.24)
    e_mid.color = (0.14, 0.56, 0.60, 1.0)
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = (0.04, 0.24, 0.38, 1.0)
    nt.links.new(sep.outputs["Red"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def load_hf():
    with open(HF_PATH, "r", encoding="utf-8") as f:
        return json.load(f)


def sample_h(hf, gx: float, gz: float) -> float:
    half = float(hf["world_half"])
    res = int(hf["grid_size"])
    u = max(0.0, min(1.0, (gx + half) / (2.0 * half))) * (res - 1)
    v = max(0.0, min(1.0, (gz + half) / (2.0 * half))) * (res - 1)
    ix = min(res - 2, int(math.floor(u)))
    iz = min(res - 2, int(math.floor(v)))
    fx = u - ix
    fz = v - iz
    h = hf["heights"]
    h00 = h[iz * res + ix]
    h10 = h[iz * res + ix + 1]
    h01 = h[(iz + 1) * res + ix]
    h11 = h[(iz + 1) * res + ix + 1]
    return (h00 * (1.0 - fx) + h10 * fx) * (1.0 - fz) + (h01 * (1.0 - fx) + h11 * fx) * fz


def dist_seg(px, pz, ax, az, bx, bz):
    vx, vz = bx - ax, bz - az
    wx, wz = px - ax, pz - az
    l2 = vx * vx + vz * vz
    if l2 < 1e-8:
        return math.hypot(wx, wz)
    t = max(0.0, min(1.0, (wx * vx + wz * vz) / l2))
    return math.hypot(px - (ax + t * vx), pz - (az + t * vz))


def is_on_road_or_plaza(gx, gz, road_w=3.8):
    if math.hypot(gx + 2.0, gz - 12.0) < 12.4:
        return True
    roads = [
        [(-2, 12), (-14, -8), (-28, -28), (-45.1, -46.2)],
        [(-2, 12), (20, 16), (34, 8), (44, -18), (42.7, -46.6)],
        [(-2, 12), (-18, 28), (-33, 39), (-43.4, 45.5)],
        [(-2, 12), (10, 26), (25, 37), (43.7, 46.2)],
        [(-2, 12), (-1, 36), (0, 58), (0, 74)],
    ]
    for poly in roads:
        for i in range(len(poly) - 1):
            if dist_seg(gx, gz, poly[i][0], poly[i][1], poly[i + 1][0], poly[i + 1][1]) < road_w:
                return True
    return False


def instance_meshes(template_meshes, coll, gx, gy, gz, yaw=0.0, scale=1.0):
    bx, by, bz = gx, -gz, gy
    for src in template_meshes:
        obj = bpy.data.objects.new(f"{src.name}_i", src.data)
        obj.location = (bx, by, bz)
        obj.rotation_euler = Euler((0.0, 0.0, yaw), "XYZ")
        obj.scale = (scale, scale, scale)
        coll.objects.link(obj)


def look_at(cam_obj, target_pt):
    direction = Vector(target_pt) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def render_camera(name: str, godot_pos, godot_target, lens=36.0, out_name="out.png"):
    cam_data = bpy.data.cameras.new(name)
    cam_data.lens = lens
    cam_data.clip_start = 0.08
    cam_data.clip_end = 1000.0
    cam_obj = bpy.data.objects.new(name, cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector((godot_pos[0], -godot_pos[2], godot_pos[1]))
    look_at(cam_obj, (godot_target[0], -godot_target[2], godot_target[1]))
    bpy.context.scene.camera = cam_obj
    out_path = os.path.join(PREVIEW_DIR, out_name)
    bpy.context.scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam_obj, do_unlink=True)
    print(f"[RENDER] Saved {out_path}")
    return out_path


def main():
    hf = load_hf()
    clear_scene()
    setup_render(1440, 820)
    setup_sky_and_sun()

    terrain_meshes = import_glb_as_collection(os.path.join(ASSET_DIR, "dao_dong_bang_terrain.glb"), "Terrain")
    # Giảm Specular nền cỏ/đất và thêm vi hạt bump tần số cao mô phỏng đúng plains_terrain_pbr.gdshader
    for tm in terrain_meshes:
        for mat in tm.data.materials:
            if mat and mat.use_nodes:
                nt = mat.node_tree
                bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
                nmap = next((n for n in nt.nodes if n.type == "NORMAL_MAP"), None)
                if bsdf:
                    bsdf.inputs["Specular IOR Level"].default_value = 0.14
                if nmap:
                    nmap.inputs["Strength"].default_value = 0.55
                    tc = nt.nodes.new("ShaderNodeTexCoord")
                    ns = nt.nodes.new("ShaderNodeTexNoise")
                    ns.inputs["Scale"].default_value = 4.6
                    ns.inputs["Detail"].default_value = 8.0
                    ns.inputs["Roughness"].default_value = 0.65
                    bmp = nt.nodes.new("ShaderNodeBump")
                    bmp.inputs["Strength"].default_value = 0.16
                    bmp.inputs["Distance"].default_value = 0.03
                    nt.links.new(tc.outputs["Object"], ns.inputs["Vector"])
                    nt.links.new(ns.outputs["Fac"], bmp.inputs["Height"])
                    nt.links.new(nmap.outputs["Normal"], bmp.inputs["Normal"])
                    nt.links.new(bmp.outputs["Normal"], bsdf.inputs["Normal"])
    water_y = float(hf["water_level_y"])
    water_meshes = import_glb_as_collection(os.path.join(ASSET_DIR, "dao_dong_bang_water.glb"), "Water")
    attr_name = water_meshes[0].data.color_attributes[0].name if water_meshes and len(water_meshes[0].data.color_attributes) > 0 else "Col"
    wmat = make_water_preview_material(attr_name)
    for wm in water_meshes:
        wm.location.z = water_y
        wm.data.materials.clear()
        wm.data.materials.append(wmat)

    bridge_meshes = import_glb_as_collection(os.path.join(ASSET_DIR, "stone_bridge.glb"), "BridgeTemplate")
    for m in bridge_meshes:
        m.hide_render = True
    struct_coll = bpy.data.collections.new("Structures")
    bpy.context.scene.collection.children.link(struct_coll)
    instance_meshes(bridge_meshes, struct_coll, 20.2, -0.26, 14.6, yaw=math.radians(-10.0), scale=1.10)

    # Templates + gán vật liệu cỏ xanh tự nhiên khớp plains_grass_3d.gdshader
    g_mat = make_natural_grass_material("Mat_GrassNatural", with_flowers=False)
    f_mat = make_natural_grass_material("Mat_WildflowerNatural", with_flowers=True)
    templates = {}
    for key, fname in [
        ("grass_a", "grass_tuft_a.glb"),
        ("grass_b", "grass_wildflower_b.glb"),
        ("rock_s", "rock_shore_small.glb"),
        ("rock_l", "rock_boulder_large.glb"),
        ("tree_s", "tree_plains_small.glb"),
        ("tree_m", "tree_plains_med.glb"),
        ("tree_h", "tree_ancient_hero.glb"),
    ]:
        ms = import_glb_as_collection(os.path.join(ASSET_DIR, fname), f"Tpl_{key}")
        for m in ms:
            m.hide_render = True
            if key == "grass_a":
                m.data.materials.clear()
                m.data.materials.append(g_mat)
            elif key == "grass_b":
                m.data.materials.clear()
                m.data.materials.append(f_mat)
        templates[key] = ms

    scat_coll = bpy.data.collections.new("ScatteredProps")
    bpy.context.scene.collection.children.link(scat_coll)
    rng = random.Random(20260417)

    hero_spots = [
        (-20.0, 6.0, 1.05), (16.0, -30.0, 1.08), (-36.0, -14.0, 1.02),
        (36.0, 21.0, 1.00), (-13.0, 44.0, 1.06), (24.0, 52.0, 0.98), (-6.0, -52.0, 1.12),
    ]
    tree_placed = [(x, z) for x, z, _ in hero_spots]
    for gx, gz, sc in hero_spots:
        gy = sample_h(hf, gx, gz)
        if gy > water_y + 0.55:
            instance_meshes(templates["tree_h"], scat_coll, gx, gy - 0.08, gz, yaw=rng.uniform(0, math.tau), scale=sc)

    for target_count, key, sc_lo, sc_hi in [(46, "tree_s", 0.86, 1.18), (32, "tree_m", 0.88, 1.22)]:
        placed = 0; tries = 0
        while placed < target_count and tries < 2500:
            tries += 1
            gx = rng.uniform(-76.0, 76.0); gz = rng.uniform(-76.0, 76.0)
            if math.hypot(gx, gz) > 77.0 or is_on_road_or_plaza(gx, gz, 4.6): continue
            gy = sample_h(hf, gx, gz)
            if gy < water_y + 0.72: continue
            if any(math.hypot(gx - px, gz - pz) < 6.8 for px, pz in tree_placed): continue
            tree_placed.append((gx, gz))
            instance_meshes(templates[key], scat_coll, gx, gy - 0.06, gz, yaw=rng.uniform(0, math.tau), scale=rng.uniform(sc_lo, sc_hi))
            placed += 1

    boulder_placed = []; tries = 0
    while len(boulder_placed) < 34 and tries < 2000:
        tries += 1
        gx = rng.uniform(-78.0, 78.0); gz = rng.uniform(-78.0, 78.0)
        if is_on_road_or_plaza(gx, gz, 4.4): continue
        gy = sample_h(hf, gx, gz)
        if not (water_y + 0.15 <= gy <= 2.6): continue
        if any(math.hypot(gx - px, gz - pz) < 6.5 for px, pz in boulder_placed): continue
        boulder_placed.append((gx, gz))
        instance_meshes(templates["rock_l"], scat_coll, gx, gy - 0.18, gz, yaw=rng.uniform(0, math.tau), scale=rng.uniform(0.78, 1.32))

    # Cỏ dày đặc quanh rìa sân gạch tròn & 2 bên lối mòn để soi trực tiếp độ xanh tự nhiên
    for key, count, sc_lo, sc_hi in [("grass_a", 2200, 0.80, 1.48), ("grass_b", 650, 0.85, 1.38)]:
        placed = 0; tries = 0
        while placed < count and tries < count * 6:
            tries += 1
            gx = rng.uniform(-80.0, 80.0); gz = rng.uniform(-80.0, 80.0)
            if is_on_road_or_plaza(gx, gz, 3.6): continue
            gy = sample_h(hf, gx, gz)
            if gy < water_y + 0.45: continue
            instance_meshes(templates[key], scat_coll, gx, gy - 0.02, gz, yaw=rng.uniform(0, math.tau), scale=rng.uniform(sc_lo, sc_hi))
            placed += 1

    # Góc 1: Đúng góc nhìn từ sân gạch tròn nhìn ra lối mòn Tây-Nam/Nam, bụi cỏ nhỏ, cây & đá tảng
    render_camera("CamPlazaTrail", (-1.5, 2.35, 11.2), (-14.5, 0.55, 27.5), lens=34.0, out_name="plaza_to_trail_fix.png")
    # Góc 2: Cận cảnh rìa sân gạch tròn + rãnh đá + bụi cỏ xanh & vùng chuyển tiếp đất/cỏ
    render_camera("CamPlazaRim", (-6.2, 1.65, 16.5), (-14.2, 0.25, 25.0), lens=40.0, out_name="plaza_rim_grass_closeup.png")

    print("[DONE] Rendered plaza comparison views.")


if __name__ == "__main__":
    main()
