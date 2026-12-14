"""
Render a 3-angle (Front, Side, Back/Top-Down) structural verification sheet for:
  Row 1: Fortress Wall Watchtower (tien_thanh_wall.glb at South Gate)
  Row 2: Loi Dai Arena (loi_dai_arena_opt.glb — unobstructed top-down check!)
  Row 3: Tran Phap Dai (tran_phap_dai_opt.glb — grounded corner obelisks check!)
  Row 4: Dai Dien Chuong Mon (dai_dien_tong_mon_opt.glb — full 3-angle check!)
"""
import os
import math
import numpy as np
import bpy
from mathutils import Vector

TT_DIR = r"d:\Games\game-3d\assets_3d\tien_thanh"
BLD_DIR = os.path.join(TT_DIR, "buildings")
ART_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630"


def setup_scene(w: int, h: int):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = w
    sc.render.resolution_y = h
    sc.render.image_settings.file_format = "PNG"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.view_settings.exposure = 0.2

    world = bpy.data.worlds.new("AuditWorld")
    sc.world = world
    nt = world.node_tree
    nt.nodes.clear()
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.45, 0.58, 0.72, 1.0)
    bg.inputs["Strength"].default_value = 0.85
    out = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    bpy.ops.mesh.primitive_plane_add(size=240.0, location=(0, 0, -0.02))
    gnd = bpy.context.active_object
    gm = bpy.data.materials.new("Ground")
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.30, 0.37, 0.26, 1.0)
    gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.92
    gnd.data.materials.append(gm)

    sun_d = bpy.data.lights.new("Sun", type="SUN")
    sun_d.energy = 3.8
    sun_d.color = (1.0, 0.93, 0.82)
    sun = bpy.data.objects.new("Sun", sun_d)
    sun.rotation_euler = (math.radians(48), math.radians(10), math.radians(-35))
    bpy.context.collection.objects.link(sun)

    fill_d = bpy.data.lights.new("Fill", type="SUN")
    fill_d.energy = 1.2
    fill_d.color = (0.68, 0.82, 1.0)
    fill = bpy.data.objects.new("Fill", fill_d)
    fill.rotation_euler = (math.radians(52), 0.0, math.radians(145))
    bpy.context.collection.objects.link(fill)


def render_view(glb_path: str, out_png: str, focus: Vector, dist: float, azim_deg: float, elev_deg: float):
    setup_scene(560, 400)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    az = math.radians(azim_deg)
    el = math.radians(elev_deg)
    cam_pos = Vector((
        focus.x + dist * math.cos(el) * math.sin(az),
        focus.y - dist * math.cos(el) * math.cos(az),
        focus.z + dist * math.sin(el),
    ))
    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 38.0
    cam_d.clip_end = 500.0
    cam = bpy.data.objects.new("Cam", cam_d)
    cam.location = cam_pos
    cam.rotation_euler = (focus - cam_pos).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    bpy.context.scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def main():
    tmp = r"d:\Games\game-3d\tools\_render_3ang"
    os.makedirs(tmp, exist_ok=True)
    # 4 subjects x 3 angles (Front, Side, Back/Top-Down)
    rows = [
        # Watchtower at South Gate in Blender coords: Godot (0, 5.2, 72.58) -> Blender (0, -72.58, 7.6)
        (os.path.join(TT_DIR, "tien_thanh_wall.glb"),       Vector((0.0, -72.58, 6.8)), 22.0, [(0, 20), (88, 18), (180, 22)]),
        # Loi Dai Arena: Front (South camera angle 0 deg, 42 deg top-down!), Side (90 deg), Square-facing Back (180 deg)
        (os.path.join(BLD_DIR, "loi_dai_arena_opt.glb"),    Vector((0.0, 0.0, 1.8)),    24.0, [(0, 42), (90, 20), (180, 28)]),
        # Tran Phap Dai: Front, Side, Back
        (os.path.join(BLD_DIR, "tran_phap_dai_opt.glb"),    Vector((0.0, 0.0, 3.6)),    21.0, [(0, 22), (90, 20), (180, 24)]),
        # Dai Dien Chuong Mon: Front, Side, Back
        (os.path.join(BLD_DIR, "dai_dien_tong_mon_opt.glb"),Vector((0.0, 0.0, 5.0)),    32.0, [(0, 20), (90, 18), (180, 22)]),
    ]
    tiles = []
    for r_idx, (glb, foc, dist, angles) in enumerate(rows):
        for c_idx, (az, el) in enumerate(angles):
            out_p = os.path.join(tmp, f"r{r_idx}_c{c_idx}.png")
            render_view(glb, out_p, foc, dist, az, el)
            tiles.append(out_p)

    tw, th = 560, 400
    canvas = np.zeros((th * 4, tw * 3, 4), dtype=np.float32)
    for idx, tp in enumerate(tiles):
        img = bpy.data.images.load(tp)
        arr = np.flipud(np.array(img.pixels[:], dtype=np.float32).reshape((th, tw, 4)))
        r, c = divmod(idx, 3)
        canvas[r * th:(r + 1) * th, c * tw:(c + 1) * tw, :] = arr
        bpy.data.images.remove(img)
    div = np.array([0.82, 0.66, 0.25, 1.0], dtype=np.float32)
    for k in (1, 2, 3):
        canvas[k * th - 2:k * th + 2, :, :] = div
    for k in (1, 2):
        canvas[:, k * tw - 2:k * tw + 2, :] = div

    out_jpg = os.path.join(ART_DIR, "tien_thanh_3angle_structural_audit.jpg")
    out_img = bpy.data.images.new("Audit3A", width=tw * 3, height=th * 4, alpha=False)
    out_img.pixels.foreach_set(np.flipud(canvas).ravel())
    out_img.filepath_raw = out_jpg
    out_img.file_format = "JPEG"
    bpy.context.scene.render.image_settings.quality = 90
    out_img.save()
    bpy.data.images.remove(out_img)
    print(f"[AUDIT] Saved 3-angle structural sheet -> {out_jpg}")


if __name__ == "__main__":
    main()
