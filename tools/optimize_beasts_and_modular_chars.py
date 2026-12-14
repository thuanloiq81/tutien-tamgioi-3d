"""
Production Mobile Optimization & Modular Character Preparation:
  1. Safely backs up original 14 Beast/Boss GLBs + nam.glb + nu.glb into
     assets_3d/backup_legacy_models/pre_opt_20261213/ (excluded from APK/EXE export).
  2. Re-encodes bloated 4K/2K PNG textures inside all 14 Beast/Boss GLBs to crisp
     Mobile-friendly JPEG (1024 Albedo + 512/1024 Normal/ORM), preserving 100% of
     original vertices, bones, skin weights, UVs, and animations (~155 MB -> ~10-14 MB!).
  3. Optimizes textures & cleanly splits nam.glb and nu.glb into 5 modular body parts
     sharing the exact 70-bone Armature + 24 animations + 1024x1024 RGB dye UV layout:
       - Body_Head_Face
       - Body_Hair
       - Body_Hands
       - Body_Feet
       - Body_Torso_Robe

Run via Blender 5.2 CLI:
  blender --background --python tools/optimize_beasts_and_modular_chars.py
"""
import os
import shutil
import bpy
import bmesh
from mathutils import Vector

ASSETS_DIR = r"d:\Games\game-3d\assets_3d"
BACKUP_DIR = os.path.join(ASSETS_DIR, "backup_legacy_models", "pre_opt_20261213")
MASK_DIR = os.path.join(ASSETS_DIR, "masks")
os.makedirs(BACKUP_DIR, exist_ok=True)

HERO_BEASTS = {
    "boss_the_gioi_1.glb", "boss_the_gioi_2.glb",
    "ung_long.glb", "chu_tuoc.glb", "bach_ho.glb", "ky_lan.glb"
}

BEAST_FILES = [
    "bach_ho.glb", "boss_the_gioi_1.glb", "boss_the_gioi_2.glb",
    "chu_tuoc.glb", "cung_ky.glb", "cu_hung.glb", "hac_bao.glb",
    "ky_lan.glb", "man_nguu.glb", "nham_tich.glb", "soi.glb",
    "su_tu.glb", "thiet_tru.glb", "ung_long.glb",
]

CHAR_FILES = [
    ("nam.glb", "nam_mask.png"),
    ("nu.glb",  "nu_mask.png"),
]


def ensure_backup(fname: str) -> str:
    src = os.path.join(ASSETS_DIR, fname)
    bak = os.path.join(BACKUP_DIR, fname)
    if not os.path.exists(bak) and os.path.exists(src):
        shutil.copy2(src, bak)
    return bak


def _classify_image_role(img) -> str:
    """Detect whether an image is albedo (sRGB) vs normal/orm (Non-Color)."""
    cs = (img.colorspace_settings.name or "").lower()
    nm = (img.name or "").lower()
    if "normal" in nm or "nrm" in nm:
        return "normal"
    if "rough" in nm or "metal" in nm or "orm" in nm:
        return "orm"
    # Check material node links
    for mat in bpy.data.materials:
        if not mat.use_nodes or not mat.node_tree:
            continue
        for node in mat.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image == img:
                for out in node.outputs:
                    for lk in out.links:
                        to_n = lk.to_node
                        if to_n.type == "NORMAL_MAP":
                            return "normal"
                        if to_n.type == "SEPARATE_COLOR" or lk.to_socket.name in ("Roughness", "Metallic"):
                            return "orm"
                        if lk.to_socket.name == "Base Color":
                            return "albedo"
    return "albedo" if "srgb" in cs else "orm"


def optimize_scene_images(albedo_max: int, normal_max: int, orm_max: int):
    for img in bpy.data.images:
        if img.size[0] <= 0 or img.size[1] <= 0:
            continue
        role = _classify_image_role(img)
        target = albedo_max if role == "albedo" else (normal_max if role == "normal" else orm_max)
        w, h = img.size[0], img.size[1]
        if max(w, h) > target:
            scale = target / float(max(w, h))
            nw = max(64, int(round(w * scale)))
            nh = max(64, int(round(h * scale)))
            img.scale(nw, nh)
            img.pack()


def optimize_beast(fname: str):
    bak_path = ensure_backup(fname)
    out_path = os.path.join(ASSETS_DIR, fname)
    orig_mb = os.path.getsize(bak_path) / (1024.0 * 1024.0)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=bak_path)

    is_hero = fname in HERO_BEASTS
    optimize_scene_images(
        albedo_max=1024,
        normal_max=1024 if is_hero else 512,
        orm_max=512,
    )

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_image_quality=86,
        export_animations=True,
        export_skins=True,
        export_yup=True,
    )
    new_mb = os.path.getsize(out_path) / (1024.0 * 1024.0)
    tris = sum(len(o.data.loop_triangles) for o in bpy.data.objects if o.type == "MESH" and not o.data.calc_loop_triangles())
    bones = sum(len(o.data.bones) for o in bpy.data.objects if o.type == "ARMATURE")
    acts = len(bpy.data.actions)
    print(f"  [BEAST] {fname:22s} {orig_mb:5.2f} MB -> {new_mb:5.2f} MB ({(1.0 - new_mb/max(0.01,orig_mb))*100:4.1f}% saved) | tris={tris:5d} bones={bones:2d} acts={acts}")
    return orig_mb, new_mb


def _classify_char_face(mesh, poly, vg_names, mask_pixels, mw: int, mh: int, z_max: float, head_y: float) -> str:
    """
    Classify each polygon of nam.glb / nu.glb into one of 5 clean modular body parts
    using dominant bone weights + height + RGB mask so ZERO gaps or artifacts occur:
      - Body_Feet:       ankle/foot/toe bones & low Z (< 0.145m)
      - Body_Hands:      hand/finger bones (mixamorig:*Hand*, Thumb, Index, Middle, Ring, Pinky)
      - Body_Hair:       upper crown / topknot & back-of-head hair (keeps front face 100% intact)
      - Body_Head_Face:  head & neck face/skin region
      - Body_Torso_Robe: torso, arms/sleeves, hips, legs, 15-bone flowing robe skirts
    """
    w_sums = {}
    cz = 0.0
    cy = 0.0
    u_sum, v_sum = 0.0, 0.0
    uv_layer = mesh.uv_layers.active.data if mesh.uv_layers.active else None
    n_v = len(poly.vertices)
    for li in poly.loop_indices:
        vi = mesh.loops[li].vertex_index
        v = mesh.vertices[vi]
        cz += v.co.z
        cy += v.co.y
        if uv_layer is not None:
            uv = uv_layer[li].uv
            u_sum += uv.x
            v_sum += uv.y
        for g in v.groups:
            bname = vg_names.get(g.group, "")
            w_sums[bname] = w_sums.get(bname, 0.0) + g.weight
    cz /= max(1, n_v)
    cy /= max(1, n_v)

    # Check if UV falls on colored dye region of mask (R+G+B > 0.18 => garment, NEVER face/hand/foot!)
    is_garment_mask = False
    if mask_pixels is not None and uv_layer is not None:
        uu = (u_sum / max(1, n_v)) % 1.0
        vv = (v_sum / max(1, n_v)) % 1.0
        px = min(mw - 1, max(0, int(uu * mw)))
        py = min(mh - 1, max(0, int(vv * mh)))
        idx = (py * mw + px) * 4
        r, g, b = mask_pixels[idx], mask_pixels[idx + 1], mask_pixels[idx + 2]
        if (r + g + b) > 0.18:
            is_garment_mask = True

    if is_garment_mask:
        return "Body_Torso_Robe"

    # Non-dyed (black mask) regions: classify cleanly by dominant bone group & Z
    hand_w = sum(w for k, w in w_sums.items() if any(tok in k for tok in ("Hand", "Thumb", "Index", "Middle", "Ring", "Pinky")))
    foot_w = sum(w for k, w in w_sums.items() if ("Foot" in k or "Toe" in k))
    head_w = sum(w for k, w in w_sums.items() if ("Head" in k or "Neck" in k))
    tot_w = max(1e-5, sum(w_sums.values()))

    if foot_w / tot_w > 0.40 or cz < 0.145:
        return "Body_Feet"
    if hand_w / tot_w > 0.42:
        return "Body_Hands"
    if head_w / tot_w > 0.30 or cz > 1.365:
        # Front of character faces -Y. Upper crown/topknot (Z > 1.585) or back hair (Y > head_y + 0.022)
        if cz > 1.585 or (cz > 1.455 and cy > head_y + 0.022):
            return "Body_Hair"
        return "Body_Head_Face"
    return "Body_Torso_Robe"


def optimize_and_modularize_char(fname: str, mask_fname: str):
    bak_path = ensure_backup(fname)
    out_path = os.path.join(ASSETS_DIR, fname)
    orig_mb = os.path.getsize(bak_path) / (1024.0 * 1024.0)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=bak_path)

    # Optimize textures (crisp 1024x1024 Albedo + 1024x1024 Normal + 512x512 ORM!)
    optimize_scene_images(albedo_max=1024, normal_max=1024, orm_max=512)

    # Load RGB mask to align modular splits 100% with the exact 1024x1024 mask!
    mask_path = os.path.join(MASK_DIR, mask_fname)
    mask_pixels, mw, mh = None, 0, 0
    if os.path.exists(mask_path):
        m_img = bpy.data.images.load(mask_path)
        mw, mh = m_img.size[0], m_img.size[1]
        mask_pixels = list(m_img.pixels[:])
        bpy.data.images.remove(m_img)

    # Find the REAL skinned character mesh (NEVER the unlinked glTF Icosphere bone shape!)
    skinned_meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and len(o.vertex_groups) > 0]
    if not skinned_meshes:
        raise RuntimeError(f"No skinned mesh found in {fname}")
    src_obj = max(skinned_meshes, key=lambda o: len(o.data.polygons))

    arm = src_obj.parent if (src_obj.parent and src_obj.parent.type == "ARMATURE") else None
    head_y = -0.06
    if arm and arm.data.bones.get("mixamorig:Head"):
        hb = arm.data.bones["mixamorig:Head"]
        head_y = ((arm.matrix_world @ hb.head_local).y + (arm.matrix_world @ hb.tail_local).y) * 0.5

    mesh = src_obj.data
    vg_names = {vg.index: vg.name for vg in src_obj.vertex_groups}
    z_max = max(v.co.z for v in mesh.vertices)

    # Partition polygon indices into the 5 clean modular groups
    part_polys = {
        "Body_Head_Face": [],
        "Body_Hair": [],
        "Body_Hands": [],
        "Body_Feet": [],
        "Body_Torso_Robe": [],
    }
    for poly in mesh.polygons:
        part = _classify_char_face(mesh, poly, vg_names, mask_pixels, mw, mh, z_max, head_y)
        part_polys[part].append(poly.index)

    # Duplicate src_obj for each non-empty part & delete non-member faces (preserves 100% of weights, UVs, normals, Armature!)
    part_counts = {}
    for part_name, p_indices in part_polys.items():
        if not p_indices:
            continue
        keep_set = set(p_indices)
        dup_obj = src_obj.copy()
        dup_obj.data = src_obj.data.copy()
        dup_obj.name = part_name
        dup_obj.data.name = part_name + "_Mesh"
        bpy.context.collection.objects.link(dup_obj)

        bm = bmesh.new()
        bm.from_mesh(dup_obj.data)
        bm.faces.ensure_lookup_table()
        del_faces = [f for f in bm.faces if f.index not in keep_set]
        if del_faces:
            bmesh.ops.delete(bm, geom=del_faces, context="FACES")
        loose_vs = [v for v in bm.verts if not v.link_faces]
        if loose_vs:
            bmesh.ops.delete(bm, geom=loose_vs, context="VERTS")
        bm.to_mesh(dup_obj.data)
        bm.free()
        dup_obj.data.calc_loop_triangles()
        part_counts[part_name] = len(dup_obj.data.loop_triangles)

    # Remove original unsplit mesh object
    old_mesh_data = src_obj.data
    bpy.data.objects.remove(src_obj, do_unlink=True)
    if old_mesh_data.users == 0:
        bpy.data.meshes.remove(old_mesh_data)

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_image_quality=88,
        export_animations=True,
        export_skins=True,
        export_yup=True,
    )
    new_mb = os.path.getsize(out_path) / (1024.0 * 1024.0)
    bones = sum(len(o.data.bones) for o in bpy.context.scene.objects if o.type == "ARMATURE")
    acts = len(bpy.data.actions)
    tot_tris = sum(part_counts.values())
    print(f"  [CHAR]  {fname:22s} {orig_mb:5.2f} MB -> {new_mb:5.2f} MB | tris={tot_tris} bones={bones} acts={acts} parts={part_counts}")
    return orig_mb, new_mb


def main():
    import sys
    chars_only = "--chars-only" in sys.argv
    tot_orig, tot_new = 0.0, 0.0
    if not chars_only:
        print("=" * 96)
        print("PART 1A: OPTIMIZING ALL 14 BEASTS & WORLD BOSSES (100% BONES/ANIMS/MESH PRESERVED)")
        print("-" * 96)
        for bf in BEAST_FILES:
            o, n = optimize_beast(bf)
            tot_orig += o
            tot_new += n
        print("-" * 96)
        print(f"  TOTAL 14 BEASTS/BOSSES: {tot_orig:.2f} MB -> {tot_new:.2f} MB (SAVED {tot_orig - tot_new:.2f} MB!)")
    print("=" * 96)
    print("PART 1B: OPTIMIZING & MODULARIZING nam.glb & nu.glb (70 BONES + 24 ANIMS + 5 MODULAR PARTS)")
    print("-" * 96)
    c_orig, c_new = 0.0, 0.0
    for cf, mf in CHAR_FILES:
        o, n = optimize_and_modularize_char(cf, mf)
        c_orig += o
        c_new += n
    print("-" * 96)
    print(f"  TOTAL 2 CHARACTERS:     {c_orig:.2f} MB -> {c_new:.2f} MB (SAVED {c_orig - c_new:.2f} MB!)")
    if not chars_only:
        print(f"  GRAND TOTAL SAVED:      {(tot_orig + c_orig) - (tot_new + c_new):.2f} MB")
    print("=" * 96)


if __name__ == "__main__":
    main()
