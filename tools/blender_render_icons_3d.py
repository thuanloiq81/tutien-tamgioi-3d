"""
Blender 5.2 Studio Icon Renderer
Renders 256x256 transparent-background 3/4 hero PNG icons for ALL 40 .glb item models
in assets_3d/items/ -> Assets/icons_3d/<name>.png so 2D inventory icons match 3D drops 100%.

Run:
  "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python tools/blender_render_icons_3d.py
"""

import glob
import math
import os
import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ITEMS_DIR = os.path.join(ROOT, "assets_3d", "items")
OUT_DIR = os.path.join(ROOT, "Assets", "icons_3d")
os.makedirs(OUT_DIR, exist_ok=True)


def setup_studio(scene, target_center, max_dim):
    # Use EEVEE for fast PBR + Emission rendering with transparent background
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.film_transparent = True
    scene.render.resolution_x = 256
    scene.render.resolution_y = 256
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 16

    # Soft studio world ambient
    world = bpy.data.worlds.new("IconWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.16, 0.18, 0.24, 1.0)
        bg.inputs["Strength"].default_value = 0.7

    # 3-point studio lights (Key, Fill, Rim)
    lights = [
        ("KeyLight", "AREA", (2.4, -2.6, 3.0), 180.0, (1.0, 0.96, 0.90), 2.2),
        ("FillLight", "AREA", (-2.6, -1.8, 1.8), 75.0, (0.76, 0.88, 1.0), 2.5),
        ("RimLight", "AREA", (0.2, 2.8, 2.4), 120.0, (0.90, 0.95, 1.0), 2.0),
    ]
    for lname, ltype, loc, energy, col, sz in lights:
        ld = bpy.data.lights.new(name=lname, type=ltype)
        ld.energy = energy
        ld.color = col
        ld.size = sz
        lo = bpy.data.objects.new(name=lname, object_data=ld)
        bpy.context.collection.objects.link(lo)
        lo.location = loc
        direction = target_center - Vector(loc)
        lo.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # 3/4 Hero Isometric-style Orthographic Camera framing the full model cleanly
    cam_d = bpy.data.cameras.new("IconCam")
    cam_d.type = "ORTHO"
    cam_d.ortho_scale = max(0.85, max_dim * 1.32)
    cam = bpy.data.objects.new("IconCam", cam_d)
    bpy.context.collection.objects.link(cam)
    cam_loc = target_center + Vector((2.2, -2.8, 1.65))
    cam.location = cam_loc
    cam.rotation_euler = (target_center - cam_loc).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam


def main():
    files = sorted(glob.glob(os.path.join(ITEMS_DIR, "*.glb")))
    print(f"[IconRender] Rendering {len(files)} 3D item icons -> {OUT_DIR}")
    for f in files:
        stem = os.path.splitext(os.path.basename(f))[0]
        out_png = os.path.join(OUT_DIR, f"{stem}.png")

        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=f)
        meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
        if not meshes:
            continue

        min_c = Vector((1e9, 1e9, 1e9))
        max_c = Vector((-1e9, -1e9, -1e9))
        for m in meshes:
            for c in m.bound_box:
                wc = m.matrix_world @ Vector(c)
                min_c.x = min(min_c.x, wc.x); min_c.y = min(min_c.y, wc.y); min_c.z = min(min_c.z, wc.z)
                max_c.x = max(max_c.x, wc.x); max_c.y = max(max_c.y, wc.y); max_c.z = max(max_c.z, wc.z)

        center = (min_c + max_c) * 0.5
        dims = max_c - min_c
        max_dim = max(dims.x, dims.y, dims.z, 0.35)

        setup_studio(bpy.context.scene, center, max_dim)
        bpy.context.scene.render.filepath = out_png
        bpy.ops.render.render(write_still=True)
        print(f"  [OK] {stem}.png")

    print(f"[ALL DONE] Rendered {len(files)} studio 3D icons to {OUT_DIR}")


if __name__ == "__main__":
    main()
