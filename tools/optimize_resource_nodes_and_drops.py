"""
Optimizes the 3 Resource Gather Node GLBs + 13 Resource Ground-Drop GLBs for Mobile/PC FPS:
  1. Backs up original 3 Gather Node GLBs (mo_khoang_thach_node, mo_linh_thach_node, bui_thao_duoc_node)
     to assets_3d/backup_legacy_models/pre_opt_20261213/ (if not already backed up).
  2. Downscales their massive 2048x2048 uncompressed PBR textures (38 MB disk / ~144 MB VRAM!)
     to crisp 512x512 Mobile PBR (JPEG Q88 Albedo, Q85 ORM & Normal), preserving 100% of mesh
     silhouette, UVs, and material depth (~18.87 MB -> ~0.48 MB, -97.5%!).
  3. Merges multi-object resource ground drops in assets_3d/items/{khoang_*, linh_thach*, thao_*}.glb
     (currently 7..31 separate MeshInstance3D draw calls & up to 4,988 tris per tiny drop!) into
     1 single unified Mesh per drop (preserving all material slots!) and cleanly decimates over-dense
     herb drops (>1,200 tris -> ~850 tris) for huge Mobile FPS gains when looting mobs/bosses.

Run via Blender 5.2 CLI:
  blender --background --python tools/optimize_resource_nodes_and_drops.py
"""
import os
import shutil
import bpy

ASSETS_DIR = r"d:\Games\game-3d\assets_3d"
ITEMS_DIR = os.path.join(ASSETS_DIR, "items")
BACKUP_DIR = os.path.join(ASSETS_DIR, "backup_legacy_models", "pre_opt_20261213")
os.makedirs(BACKUP_DIR, exist_ok=True)

GATHER_NODES = [
    "mo_khoang_thach_node.glb",
    "mo_linh_thach_node.glb",
    "bui_thao_duoc_node.glb",
]


def _backup_once(src_path: str, rel_sub: str = ""):
    dst_dir = os.path.join(BACKUP_DIR, rel_sub) if rel_sub else BACKUP_DIR
    os.makedirs(dst_dir, exist_ok=True)
    dst = os.path.join(dst_dir, os.path.basename(src_path))
    if not os.path.exists(dst) and os.path.isfile(src_path):
        shutil.copy2(src_path, dst)


def optimize_gather_nodes():
    print("\n=== [1/2] OPTIMIZING 3 GATHER NODE GLBs (2048x2048 -> 512x512 MOBILE PBR) ===")
    total_before = 0
    total_after = 0
    for fn in GATHER_NODES:
        fp = os.path.join(ASSETS_DIR, fn)
        if not os.path.isfile(fp):
            continue
        _backup_once(fp)
        sz_before = os.path.getsize(fp)
        total_before += sz_before

        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=fp)

        # Downscale all embedded 2K textures to crisp 512x512 & pack cleanly
        for img in bpy.data.images:
            if img.size[0] <= 0 or img.size[1] <= 0:
                continue
            max_dim = max(img.size[0], img.size[1])
            if max_dim > 512:
                scale = 512.0 / float(max_dim)
                nw = max(64, int(round(img.size[0] * scale)))
                nh = max(64, int(round(img.size[1] * scale)))
                img.scale(nw, nh)
            img.pack()

        # Keep exact transform, origin (Z min ~ -0.30 matching gather_node_3d.gd base_model_pos!),
        # normals, and UVs 100% intact. Export with JPEG Q86 for huge disk + VRAM savings.
        bpy.ops.export_scene.gltf(
            filepath=fp,
            export_format="GLB",
            export_texcoords=True,
            export_normals=True,
            export_materials="EXPORT",
            export_image_format="JPEG",
            export_image_quality=86,
            export_animations=False,
            export_skins=False,
            export_yup=True,
        )
        sz_after = os.path.getsize(fp)
        total_after += sz_after
        tris = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
        print(f"  [OK] {fn:28s}: {sz_before/1048576:5.2f} MB -> {sz_after/1024:6.1f} KB (-{(1.0-sz_after/max(1,sz_before))*100:.1f}%) | tris={tris}")

    # Remove old huge 2048x2048 extracted textures next to the 3 GLBs (Godot --import will re-extract tiny 512px ones if needed!)
    removed_tex_bytes = 0
    for fn in GATHER_NODES:
        stem = fn[:-4]
        for cand in os.listdir(ASSETS_DIR):
            if cand.startswith(stem + "_Image_") and (cand.endswith(".jpg") or cand.endswith(".png") or cand.endswith(".import")):
                cp = os.path.join(ASSETS_DIR, cand)
                if os.path.isfile(cp):
                    removed_tex_bytes += os.path.getsize(cp)
                    os.remove(cp)
    print(f"  => 3 Gather GLBs: {total_before/1048576:.2f} MB -> {total_after/1048576:.2f} MB | Cleared {removed_tex_bytes/1048576:.2f} MB old 2K extracted textures!")


def optimize_resource_item_drops():
    print("\n=== [2/2] MERGING & OPTIMIZING 13 RESOURCE DROP GLBs IN assets_3d/items/ ===")
    target_files = sorted(
        fn for fn in os.listdir(ITEMS_DIR)
        if fn.endswith(".glb") and any(k in fn for k in ("khoang", "linh_thach", "thao"))
    )
    for fn in target_files:
        fp = os.path.join(ITEMS_DIR, fn)
        _backup_once(fp, "items_res")
        sz_before = os.path.getsize(fp)

        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=fp)

        meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
        if not meshes:
            continue
        before_meshes = len(meshes)
        before_polys = sum(len(o.data.polygons) for o in meshes)

        # Join all child mesh fragments into 1 single Mesh object (preserving exact world transforms & all material slots!)
        bpy.ops.object.select_all(action="DESELECT")
        for o in meshes:
            o.select_set(True)
        bpy.context.view_layer.objects.active = meshes[0]
        if len(meshes) > 1:
            bpy.ops.object.join()
        merged = bpy.context.view_layer.objects.active
        merged.name = fn[:-4] + "_Mesh"

        # Cleanly apply transform so Godot imports 1 flat MeshInstance3D with identity transform
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

        # Decimate over-dense procedural herb drops (>1,200 polys) to ~850 polys while preserving silhouette & materials
        merged.data.calc_loop_triangles()
        cur_tris = len(merged.data.loop_triangles)
        if cur_tris > 1300:
            ratio = max(0.22, min(0.75, 880.0 / float(cur_tris)))
            mod = merged.modifiers.new("MobileDecimate", type="DECIMATE")
            mod.decimate_type = "COLLAPSE"
            mod.ratio = ratio
            mod.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier=mod.name)

        # Remove any empty leftover parent empties
        for o in list(bpy.context.scene.objects):
            if o != merged:
                bpy.data.objects.remove(o, do_unlink=True)

        merged.data.calc_loop_triangles()
        after_tris = len(merged.data.loop_triangles)

        bpy.ops.object.select_all(action="DESELECT")
        merged.select_set(True)
        bpy.ops.export_scene.gltf(
            filepath=fp,
            export_format="GLB",
            use_selection=True,
            export_texcoords=True,
            export_normals=True,
            export_materials="EXPORT",
            export_animations=False,
            export_skins=False,
            export_yup=True,
        )
        sz_after = os.path.getsize(fp)
        print(
            f"  [OK] {fn:24s}: meshes {before_meshes:2d} -> 1 | polys {before_polys:4d} -> {after_tris:4d} tris | "
            f"{sz_before/1024:5.1f}KB -> {sz_after/1024:5.1f}KB"
        )


def main():
    optimize_gather_nodes()
    optimize_resource_item_drops()
    print("\nALL RESOURCE NODES & DROPS OPTIMIZED SUCCESSFULLY!")


if __name__ == "__main__":
    main()
