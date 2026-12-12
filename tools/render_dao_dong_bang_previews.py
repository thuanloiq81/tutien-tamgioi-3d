#!/usr/bin/env python3
r"""
Render ảnh xem trước đa góc nhìn cho Đảo Đồng Bằng 3 lớp bằng Blender 5.2 CLI:
1. overview_aerial.png   — Toàn cảnh góc cao (thấy sân trung tâm, đường đi, hồ Thanh Nguyên, rạch suối, cầu đá, bến gỗ, 4 góc đảo)
2. view_shore_bridge.png — Góc ngang mép nước / hồ & cầu đá vòm (thấy mực nước -0.85m, đá bờ, cây cổ thụ, chiều sâu sương)
3. view_ground_meadow.png — Góc mặt đất từ sân trung tâm nhìn ra thảo nguyên & rừng cây
4. closeup_pbr_props.png — Cận cảnh vật liệu địa hình PBR + các asset Lớp 2 (cỏ, hoa dại, đá nhỏ, đá tảng, 3 loại cây)
"""

import os
import json
import math
import random
import bpy
from mathutils import Vector, Euler

PROJECT_DIR = r"d:\Games\game-3d"
ASSET_DIR = os.path.join(PROJECT_DIR, "assets_3d", "dao_dong_bang")
PREVIEW_DIR = os.path.join(ASSET_DIR, "previews")
HF_PATH = os.path.join(ASSET_DIR, "dao_dong_bang_heightfield.json")
os.makedirs(PREVIEW_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_render(width=1280, height=760):
    scene = bpy.context.scene
    # Blender 5.2 EEVEE (BLENDER_EEVEE) cho tốc độ nhanh + PBR + bóng đổ rõ nét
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
            scene.eevee.taa_render_samples = 24
        except Exception:
            pass
        try:
            scene.eevee.use_shadows = True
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
        sky.sun_elevation = math.radians(32.0)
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

    # Đèn mặt trời chính (ánh nắng ấm nhẹ + bóng đổ rõ chiều sâu)
    sun_data = bpy.data.lights.new("SunMain", type="SUN")
    sun_data.energy = 3.1
    sun_data.color = (1.0, 0.94, 0.84)
    sun_data.angle = math.radians(1.4)
    sun_obj = bpy.data.objects.new("SunMain", sun_data)
    scene.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = Euler((math.radians(56.0), math.radians(12.0), math.radians(-42.0)), "XYZ")

    # Đèn phụ bầu trời dịu (tránh bóng đen đặc)
    fill_data = bpy.data.lights.new("SkyFill", type="SUN")
    fill_data.energy = 0.55
    fill_data.color = (0.62, 0.80, 0.98)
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


def make_water_preview_material(attr_name="Col"):
    mat = bpy.data.materials.new("WaterPreviewMat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.14
    bsdf.inputs["Specular IOR Level"].default_value = 0.42
    if "Transmission Weight" in bsdf.inputs:
        bsdf.inputs["Transmission Weight"].default_value = 0.08
    bsdf.inputs["Alpha"].default_value = 0.88

    # Pha màu nông (ngọc lam) -> sâu (xanh lam đậm) dựa trên vertex color COLOR_0/Col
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

    # Sóng gợn nhẹ trên Normal
    tc = nt.nodes.new("ShaderNodeTexCoord")
    noise_tex = nt.nodes.new("ShaderNodeTexNoise")
    noise_tex.inputs["Scale"].default_value = 0.42
    noise_tex.inputs["Detail"].default_value = 4.0
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.12
    bump.inputs["Distance"].default_value = 0.06
    nt.links.new(tc.outputs["Object"], noise_tex.inputs["Vector"])
    nt.links.new(noise_tex.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def load_hf():
    with open(HF_PATH, "r", encoding="utf-8") as f:
        return json.load(f)


def sample_h(hf, gx: float, gz: float) -> float:
    half = float(hf["world_half"])
    res = int(hf["grid_size"])
    u = max(0.0, min(1.0, (gx + half) / (2.0 * half)))
    v = max(0.0, min(1.0, (gz + half) / (2.0 * half)))
    fx = u * (res - 1)
    fz = v * (res - 1)
    ix0 = min(res - 2, int(fx))
    iz0 = min(res - 2, int(fz))
    tx = fx - ix0
    tz = fz - iz0
    h = hf["heights"]
    h00 = h[iz0 * res + ix0]
    h10 = h[iz0 * res + ix0 + 1]
    h01 = h[(iz0 + 1) * res + ix0]
    h11 = h[(iz0 + 1) * res + ix0 + 1]
    return (h00 * (1 - tx) + h10 * tx) * (1 - tz) + (h01 * (1 - tx) + h11 * tx) * tz


def dist_seg(px, pz, ax, az, bx, bz):
    vx, vz = bx - ax, bz - az
    wx, wz = px - ax, pz - az
    l2 = vx * vx + vz * vz
    if l2 < 1e-8:
        return math.hypot(wx, wz)
    t = max(0.0, min(1.0, (wx * vx + wz * vz) / l2))
    return math.hypot(px - (ax + t * vx), pz - (az + t * vz))


def is_on_road_or_plaza(gx, gz):
    if math.hypot(gx + 2.0, gz - 12.0) < 12.8:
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
            if dist_seg(gx, gz, poly[i][0], poly[i][1], poly[i + 1][0], poly[i + 1][1]) < 4.0:
                return True
    return False


def instance_meshes(template_meshes, coll, gx, gy, gz, yaw=0.0, scale=1.0, tilt_x=0.0, tilt_y=0.0):
    bx, by, bz = gx, -gz, gy
    for idx, src in enumerate(template_meshes):
        obj = bpy.data.objects.new(f"{src.name}_i", src.data)
        obj.location = (bx, by, bz)
        obj.rotation_euler = Euler((tilt_x, tilt_y, yaw), "XYZ")
        obj.scale = (scale, scale, scale)
        coll.objects.link(obj)


def look_at(cam_obj, target_pt):
    direction = Vector(target_pt) - cam_obj.location
    rot_quat = direction.to_track_quat("-Z", "Y")
    cam_obj.rotation_euler = rot_quat.to_euler()


def render_camera(name: str, godot_pos, godot_target, lens=35.0, out_name="out.png"):
    cam_data = bpy.data.cameras.new(name)
    cam_data.lens = lens
    cam_data.clip_start = 0.1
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


def render_full_island_views(hf):
    clear_scene()
    setup_render(1280, 760)
    setup_sky_and_sun()

    # Import Layer 1 terrain
    import_glb_as_collection(os.path.join(ASSET_DIR, "dao_dong_bang_terrain.glb"), "Terrain")

    # Import Layer 3 water & assign translucent turquoise water preview mat at Y = water_level_y (-0.85m)
    water_y = float(hf["water_level_y"])
    water_meshes = import_glb_as_collection(os.path.join(ASSET_DIR, "dao_dong_bang_water.glb"), "Water")
    attr_name = water_meshes[0].data.color_attributes[0].name if water_meshes and len(water_meshes[0].data.color_attributes) > 0 else "Col"
    wmat = make_water_preview_material(attr_name)
    for wm in water_meshes:
        wm.location.z = water_y
        wm.data.materials.clear()
        wm.data.materials.append(wmat)

    # Bridge & Pier
    bridge_meshes = import_glb_as_collection(os.path.join(ASSET_DIR, "stone_bridge.glb"), "BridgeTemplate")
    pier_meshes = import_glb_as_collection(os.path.join(ASSET_DIR, "wooden_pier.glb"), "PierTemplate")
    for m in bridge_meshes + pier_meshes:
        m.hide_render = True
        m.hide_viewport = True

    struct_coll = bpy.data.collections.new("Structures")
    bpy.context.scene.collection.children.link(struct_coll)
    # Bridge at (20.2, -0.26, 14.6) spanning stream cleanly with both ramps anchored into banks
    instance_meshes(bridge_meshes, struct_coll, 20.2, -0.26, 14.6, yaw=math.radians(-10.0), scale=1.10)
    # Wooden pier at South shore (0, -0.22, 76.0)
    instance_meshes(pier_meshes, struct_coll, 0.0, -0.22, 76.0, yaw=0.0, scale=1.0)

    # Load Layer 2 modular prop templates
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
            m.hide_viewport = True
        templates[key] = ms

    scat_coll = bpy.data.collections.new("ScatteredProps")
    bpy.context.scene.collection.children.link(scat_coll)

    water_y = float(hf["water_level_y"])
    rng = random.Random(20260417)

    # 1. Hero Ancient Trees (7 điểm nhấn quang cảnh đẹp — cách xa đường mòn >= 7m)
    hero_spots = [
        (-20.0, 6.0, 1.05),
        (16.0, -30.0, 1.08),
        (-36.0, -14.0, 1.02),
        (36.0, 21.0, 1.00),
        (-13.0, 44.0, 1.06),
        (24.0, 52.0, 0.98),
        (-6.0, -52.0, 1.12),
    ]
    for gx, gz, sc in hero_spots:
        gy = sample_h(hf, gx, gz)
        if gy > water_y + 0.55:
            instance_meshes(templates["tree_h"], scat_coll, gx, gy - 0.08, gz, yaw=rng.uniform(0, math.tau), scale=sc)

    # 2. Small & Medium Plains Trees (rải tự nhiên quanh đồi cỏ & ven rìa đảo)
    tree_placed = [(x, z) for x, z, _ in hero_spots]
    for target_count, key, sc_lo, sc_hi in [(46, "tree_s", 0.85, 1.18), (32, "tree_m", 0.88, 1.22)]:
        placed = 0
        tries = 0
        while placed < target_count and tries < 2500:
            tries += 1
            gx = rng.uniform(-76.0, 76.0)
            gz = rng.uniform(-76.0, 76.0)
            if math.hypot(gx, gz) > 77.0 or is_on_road_or_plaza(gx, gz):
                continue
            gy = sample_h(hf, gx, gz)
            if gy < water_y + 0.72:
                continue
            if any(math.hypot(gx - px, gz - pz) < 6.8 for px, pz in tree_placed):
                continue
            tree_placed.append((gx, gz))
            instance_meshes(templates[key], scat_coll, gx, gy - 0.06, gz, yaw=rng.uniform(0, math.tau),
                            scale=rng.uniform(sc_lo, sc_hi))
            placed += 1

    # 3. Large Boulders (~34 tảng dọc sườn dốc, gò đá và ven hồ)
    boulder_placed = []
    tries = 0
    while len(boulder_placed) < 34 and tries < 2000:
        tries += 1
        gx = rng.uniform(-78.0, 78.0)
        gz = rng.uniform(-78.0, 78.0)
        if is_on_road_or_plaza(gx, gz):
            continue
        gy = sample_h(hf, gx, gz)
        if not (water_y + 0.15 <= gy <= 2.6):
            continue
        if any(math.hypot(gx - px, gz - pz) < 6.5 for px, pz in boulder_placed):
            continue
        boulder_placed.append((gx, gz))
        instance_meshes(templates["rock_l"], scat_coll, gx, gy - 0.18, gz, yaw=rng.uniform(0, math.tau),
                        scale=rng.uniform(0.75, 1.35))

    # 4. Small Shore Rocks (~150 viên dọc mép hồ, rạch suối và bờ biển)
    shore_placed = 0
    tries = 0
    while shore_placed < 150 and tries < 4000:
        tries += 1
        gx = rng.uniform(-86.0, 86.0)
        gz = rng.uniform(-86.0, 86.0)
        if math.hypot(gx - 20.0, gz - 16.0) < 5.5 or math.hypot(gx, gz - 76.0) < 5.5:
            continue
        gy = sample_h(hf, gx, gz)
        if water_y - 0.12 <= gy <= water_y + 0.68:
            instance_meshes(templates["rock_s"], scat_coll, gx, gy - 0.08, gz, yaw=rng.uniform(0, math.tau),
                            scale=rng.uniform(0.65, 1.38))
            shore_placed += 1

    # 5. Grass tufts & Wildflowers (mật độ dày ở tiền cảnh & phủ đều đồng bằng)
    for key, count, sc_lo, sc_hi in [("grass_a", 1300, 0.80, 1.45), ("grass_b", 420, 0.85, 1.35)]:
        placed = 0
        tries = 0
        while placed < count and tries < count * 6:
            tries += 1
            gx = rng.uniform(-78.0, 78.0)
            gz = rng.uniform(-78.0, 78.0)
            if is_on_road_or_plaza(gx, gz):
                continue
            gy = sample_h(hf, gx, gz)
            if gy < water_y + 0.48:
                continue
            instance_meshes(templates[key], scat_coll, gx, gy - 0.02, gz, yaw=rng.uniform(0, math.tau),
                            scale=rng.uniform(sc_lo, sc_hi))
            placed += 1

    # Render 3 góc nhìn toàn đảo & mặt đất (góc cao thấy đủ bến gỗ bờ Nam + toàn bộ địa hình 3 lớp)
    render_camera("CamAerial", (-52.0, 64.0, 122.0), (4.0, -0.5, 14.0), lens=30.0, out_name="overview_aerial.png")
    render_camera("CamShoreBridge", (36.5, 5.0, 26.5), (12.0, -0.2, 2.0), lens=36.0, out_name="view_shore_bridge.png")
    render_camera("CamGroundMeadow", (-9.0, 3.9, 24.5), (8.0, 1.0, -10.0), lens=35.0, out_name="view_ground_meadow.png")


def render_closeup_showcase(hf):
    """Dựng sân khấu cận cảnh trưng bày vật liệu địa hình PBR + toàn bộ asset Lớp 2 (cỏ, hoa, đá nhỏ, đá tảng, 3 loại cây)."""
    clear_scene()
    setup_render(1280, 760)
    setup_sky_and_sun()

    # Dùng chính địa hình thật tại góc đồng bằng phẳng gần (12, 6) để soi trực tiếp độ sâu PBR + normal
    import_glb_as_collection(os.path.join(ASSET_DIR, "dao_dong_bang_terrain.glb"), "Terrain")
    water_y = float(hf["water_level_y"])
    water_meshes = import_glb_as_collection(os.path.join(ASSET_DIR, "dao_dong_bang_water.glb"), "Water")
    attr_name = water_meshes[0].data.color_attributes[0].name if water_meshes and len(water_meshes[0].data.color_attributes) > 0 else "Col"
    wmat = make_water_preview_material(attr_name)
    for wm in water_meshes:
        wm.location.z = water_y
        wm.data.materials.clear()
        wm.data.materials.append(wmat)

    stage = bpy.data.collections.new("ShowcaseStage")
    bpy.context.scene.collection.children.link(stage)

    def place(fname, gx, gz, sc=1.0, yaw=0.0, y_off=0.0):
        ms = import_glb_as_collection(os.path.join(ASSET_DIR, fname), f"Show_{fname}")
        gy = sample_h(hf, gx, gz) + y_off
        for m in ms:
            m.location = (gx, -gz, gy)
            m.rotation_euler = Euler((0.0, 0.0, yaw), "XYZ")
            m.scale = (sc, sc, sc)

    # Sắp xếp hàng mẫu đẹp mắt bên cạnh mép hồ để thấy cùng lúc: cỏ + hoa + đá nhỏ + đá tảng + 3 loại cây + mặt nước
    rng = random.Random(77)
    for gx, gz in [(-6.5, 4.5), (-5.8, 5.0), (-5.1, 4.4), (-4.4, 5.2), (-3.8, 4.6), (-3.0, 5.1), (-2.2, 4.5)]:
        place("grass_tuft_a.glb", gx, gz, sc=rng.uniform(1.0, 1.35), yaw=rng.uniform(0, math.tau), y_off=-0.02)
    for gx, gz in [(-6.1, 5.4), (-4.7, 5.6), (-3.4, 5.5), (-2.6, 5.3)]:
        place("grass_wildflower_b.glb", gx, gz, sc=rng.uniform(1.05, 1.3), yaw=rng.uniform(0, math.tau), y_off=-0.02)

    place("rock_shore_small.glb", -1.2, 4.6, sc=1.1, yaw=0.4, y_off=-0.06)
    place("rock_shore_small.glb", -0.2, 5.1, sc=0.85, yaw=2.1, y_off=-0.06)
    place("rock_boulder_large.glb", 1.8, 4.2, sc=1.05, yaw=0.7, y_off=-0.16)

    place("tree_plains_small.glb", -6.2, 0.8, sc=0.95, yaw=0.5, y_off=-0.05)
    place("tree_plains_med.glb", -1.5, -0.5, sc=0.92, yaw=1.4, y_off=-0.05)
    place("tree_ancient_hero.glb", 4.6, -1.2, sc=0.85, yaw=-0.6, y_off=-0.08)

    render_camera("CamCloseup", (-1.5, 3.6, 16.5), (-0.5, 2.4, 0.2), lens=34.0, out_name="closeup_pbr_props.png")


def main():
    hf = load_hf()
    render_full_island_views(hf)
    render_closeup_showcase(hf)
    print("[DONE] All 4 Dao Dong Bang preview renders completed.")


if __name__ == "__main__":
    main()
