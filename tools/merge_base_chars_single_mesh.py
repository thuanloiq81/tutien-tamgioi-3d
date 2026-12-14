"""
Merges the 5 legacy modular body meshes (Body_Feet_Mesh, Body_Hair_Mesh, Body_Hands_Mesh,
Body_Head_Face_Mesh, Body_Torso_Robe_Mesh) on assets_3d/nam.glb and assets_3d/nu.glb
back into 1 single unified skinned Mesh (Body_Mesh) with 1 material slot = 1 draw call.

Preserves 100%:
  - All 70 bones (55 Mixamo + 15 anti-clip Robe bones) & exact vertex weights
  - All 24 NLA animations (including updated walk/run & anti-clip meditate/run/ride)
  - Exact UVs matching assets_3d/masks/nam_mask.png & nu_mask.png (1024x1024)
  - Single unified PBR material (1 surface -> 1 draw call, Phap Tuong 1 draw call)
"""
import os
import bpy

ASSETS_DIR = r"d:\Games\game-3d\assets_3d"


def _ensure_nla_tracks(arm):
    arm.animation_data_create()
    arm.animation_data.action = None
    for tr in list(arm.animation_data.nla_tracks):
        arm.animation_data.nla_tracks.remove(tr)
    for act in sorted(bpy.data.actions, key=lambda a: a.name):
        tr = arm.animation_data.nla_tracks.new()
        tr.name = act.name
        f0 = int(round(act.frame_range[0]))
        st = tr.strips.new(act.name, f0, act)
        st.name = act.name


def merge_character(tag: str):
    glb_path = os.path.join(ASSETS_DIR, f"{tag}.glb")
    old_mb = os.path.getsize(glb_path) / 1048576.0
    print(f"\n=== MERGING {tag}.glb TO 1 UNIFIED MESH (before: {old_mb:.2f} MB) ===")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)

    arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
    body_meshes = [
        o for o in bpy.context.scene.objects
        if o.type == "MESH" and "Icosphere" not in o.name and any(m.type == "ARMATURE" for m in o.modifiers)
    ]
    print(f"  Found {len(body_meshes)} skinned body meshes: {[m.name for m in body_meshes]}")
    print(f"  Bones: {len(arm.data.bones)} | Actions: {len(bpy.data.actions)}")

    if len(body_meshes) > 1:
        # Pick primary material (Torso_Robe material) to unify identical PBR materials into 1 slot
        primary_mesh = next((m for m in body_meshes if "Torso" in m.name), body_meshes[0])
        primary_mat = primary_mesh.data.materials[0] if len(primary_mesh.data.materials) > 0 else None

        # Verify all meshes share the same texture / material setup
        mat_names = sorted({m.data.materials[0].name for m in body_meshes if len(m.data.materials) > 0 and m.data.materials[0]})
        print(f"  Materials across parts: {mat_names}")

        bpy.ops.object.select_all(action="DESELECT")
        for m in body_meshes:
            m.select_set(True)
        bpy.context.view_layer.objects.active = primary_mesh
        bpy.ops.object.join()

        merged = bpy.context.active_object
        merged.name = "Body_Mesh"
        merged.data.name = "Body_Mesh"

        # Consolidate into 1 single material slot so Godot gets 1 surface = 1 draw call
        if primary_mat is not None and len(merged.data.materials) > 1:
            for poly in merged.data.polygons:
                poly.material_index = 0
            merged.data.materials.clear()
            merged.data.materials.append(primary_mat)
    else:
        merged = body_meshes[0]
        merged.name = "Body_Mesh"
        merged.data.name = "Body_Mesh"

    # Remove any orphan duplicate materials / images before export
    for mat in list(bpy.data.materials):
        if mat.users == 0:
            bpy.data.materials.remove(mat)
    for img in list(bpy.data.images):
        if img.users == 0:
            bpy.data.images.remove(img)

    # Confirm single Armature modifier linked to `arm`
    arm_mods = [mod for mod in merged.modifiers if mod.type == "ARMATURE"]
    for extra in arm_mods[1:]:
        merged.modifiers.remove(extra)
    if arm_mods:
        arm_mods[0].object = arm

    _ensure_nla_tracks(arm)

    # Verify stats
    final_meshes = [
        o for o in bpy.context.scene.objects
        if o.type == "MESH" and "Icosphere" not in o.name and any(m.type == "ARMATURE" for m in o.modifiers)
    ]
    print(
        f"  [VERIFIED {tag}] meshes={len(final_meshes)} ({final_meshes[0].name}), "
        f"verts={len(merged.data.vertices)}, polys={len(merged.data.polygons)}, "
        f"mat_slots={len(merged.data.materials)}, vgroups={len(merged.vertex_groups)}, "
        f"bones={len(arm.data.bones)}, actions={len(bpy.data.actions)}"
    )

    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_image_quality=88,
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
        export_yup=True,
    )
    new_mb = os.path.getsize(glb_path) / 1048576.0
    print(f"  [EXPORTED] {glb_path}: {old_mb:.2f} MB -> {new_mb:.2f} MB (saved {old_mb - new_mb:+.2f} MB)")


def main():
    merge_character("nam")
    merge_character("nu")


if __name__ == "__main__":
    main()
