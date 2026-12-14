"""
Render a crisp 3x3 showcase sheet of all 9 Tien Thanh buildings (3/4 hero isometric angle)
plus close-up hero renders of Dai Dien Tong Mon & Loi Dai Arena.
"""
import os
import math
import numpy as np
import bpy
from mathutils import Vector

BLD_DIR = r"d:\Games\game-3d\assets_3d\tien_thanh\buildings"
ART_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630"

ITEMS = [
    ("dai_dien_tong_mon_opt.glb", "1. Dai Dien Chuong Mon", 0.0),
    ("tang_kinh_cac_opt.glb",     "2. Tang Kinh Cac",       0.0),
    ("dau_gia_cac_opt.glb",       "3. Dau Gia Cac",         0.0),
    ("dan_duoc_dien_opt.glb",     "4. Dan Duoc Dien",       0.0),
    ("than_binh_cac_opt.glb",     "5. Than Binh Cac",       0.0),
    ("tran_phap_dai_opt.glb",     "6. Tran Phap Dai",       0.0),
    ("phuong_thi_shop_opt.glb",   "7. Phuong Thi",          0.0),
    ("bounty_office_opt.glb",     "8. Sanh Treo Thuong",    0.0),
    ("loi_dai_arena_opt.glb",     "9. Loi Dai Ty Thi",      math.pi),
]


def setup_scene(res_w: int, res_h: int):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = res_w
    sc.render.resolution_y = res_h
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.view_settings.exposure = 0.2

    # Warm sunlit Xianxia sky background
    world = bpy.data.worlds.new("PreviewWorld")
    sc.world = world
    nt = world.node_tree
    nt.nodes.clear()
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.42, 0.56, 0.72, 1.0)
    bg.inputs["Strength"].default_value = 0.85
    out = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Soft stone courtyard ground plane
    bpy.ops.mesh.primitive_plane_add(size=80.0, location=(0, 0, -0.01))
    gnd = bpy.context.active_object
    gm = bpy.data.materials.new("PreviewGround")
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.28, 0.36, 0.24, 1.0)
    gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.92
    gnd.data.materials.append(gm)

    # Golden Sunlight + Cool Sky Fill
    sun_d = bpy.data.lights.new("Sun", type="SUN")
    sun_d.energy = 3.8
    sun_d.color = (1.0, 0.93, 0.80)
    sun = bpy.data.objects.new("Sun", sun_d)
    sun.rotation_euler = (math.radians(48), math.radians(12), math.radians(-35))
    bpy.context.collection.objects.link(sun)

    fill_d = bpy.data.lights.new("Fill", type="SUN")
    fill_d.energy = 1.1
    fill_d.color = (0.68, 0.82, 1.0)
    fill = bpy.data.objects.new("Fill", fill_d)
    fill.rotation_euler = (math.radians(55), 0.0, math.radians(145))
    bpy.context.collection.objects.link(fill)


def render_building(glb_path: str, out_png: str, res_w: int, res_h: int,
                    azim_deg: float = 32.0, elev_deg: float = 28.0, rot_z: float = 0.0):
    setup_scene(res_w, res_h)
    bpy.ops.import_scene.gltf(filepath=glb_path)

    meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.name != "Plane"]
    xs, ys, zs = [], [], []
    for o in meshes:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            xs.append(w.x); ys.append(w.y); zs.append(w.z)

    cx = 0.5 * (min(xs) + max(xs))
    cy = 0.5 * (min(ys) + max(ys))
    cz = 0.44 * (min(zs) + max(zs))
    span = max(max(xs) - min(xs), max(ys) - min(ys), (max(zs) - min(zs)) * 1.18)
    dist = span * 1.48

    az = math.radians(azim_deg) + rot_z
    el = math.radians(elev_deg)
    # Front is -Y in Blender (rot_z=pi swings camera to +Y side for Loi Dai!)
    cam_pos = Vector((
        cx + dist * math.cos(el) * math.sin(az),
        cy - dist * math.cos(el) * math.cos(az),
        cz + dist * math.sin(el),
    ))
    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 42.0
    cam_d.clip_end = 500.0
    cam = bpy.data.objects.new("Cam", cam_d)
    cam.location = cam_pos
    direction = Vector((cx, cy, cz)) - cam_pos
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(cam)
    bpy.context.scene.camera = cam

    bpy.context.scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def stitch_3x3(tile_paths, out_jpg):
    tw, th = 640, 480
    canvas = np.zeros((th * 3, tw * 3, 4), dtype=np.float32)
    for idx, tp in enumerate(tile_paths):
        img = bpy.data.images.load(tp)
        arr = np.array(img.pixels[:], dtype=np.float32).reshape((th, tw, 4))
        arr = np.flipud(arr)  # top-to-bottom
        r, c = divmod(idx, 3)
        canvas[r * th:(r + 1) * th, c * tw:(c + 1) * tw, :] = arr
        bpy.data.images.remove(img)
    # Thin dark gold dividers between tiles
    div = np.array([0.75, 0.58, 0.22, 1.0], dtype=np.float32)
    for k in (1, 2):
        canvas[k * th - 2:k * th + 2, :, :] = div
        canvas[:, k * tw - 2:k * tw + 2, :] = div

    out_flip = np.flipud(canvas).ravel()
    out_img = bpy.data.images.new("Sheet", width=tw * 3, height=th * 3, alpha=False)
    out_img.pixels.foreach_set(out_flip)
    out_img.filepath_raw = out_jpg
    out_img.file_format = "JPEG"
    bpy.context.scene.render.image_settings.quality = 90
    out_img.save()
    bpy.data.images.remove(out_img)


def main():
    tmp_dir = r"d:\Games\game-3d\tools\_render_tmp"
    os.makedirs(tmp_dir, exist_ok=True)
    tiles = []
    for idx, (fname, _label, rz) in enumerate(ITEMS):
        glb = os.path.join(BLD_DIR, fname)
        out_tile = os.path.join(tmp_dir, f"tile_{idx}.png")
        render_building(glb, out_tile, 640, 480, azim_deg=30.0, elev_deg=26.0, rot_z=rz)
        tiles.append(out_tile)

    sheet_path = os.path.join(ART_DIR, "tien_thanh_9_buildings_sheet.jpg")
    stitch_3x3(tiles, sheet_path)

    # Also render 2 crisp 1024x640 hero close-ups (Dai Dien Tong Mon + Loi Dai Arena)
    render_building(os.path.join(BLD_DIR, "dai_dien_tong_mon_opt.glb"),
                    os.path.join(ART_DIR, "tien_thanh_hero_dai_dien.png"), 1024, 640, azim_deg=26.0, elev_deg=20.0, rot_z=0.0)
    render_building(os.path.join(BLD_DIR, "loi_dai_arena_opt.glb"),
                    os.path.join(ART_DIR, "tien_thanh_hero_loi_dai.png"), 1024, 640, azim_deg=28.0, elev_deg=26.0, rot_z=math.pi)
    print(f"[RENDER] Saved 3x3 sheet -> {sheet_path}")


if __name__ == "__main__":
    main()
