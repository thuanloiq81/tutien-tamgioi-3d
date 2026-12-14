"""
Splits the 4 brand-new Meshy Pro Full-Set Armor GLBs (assets_3d/armor_sets/*.glb) into:
  1. 12 lightweight 3D Equipment Ground-Drop GLBs in assets_3d/equipment/
     (replacing the old models for LootDrop3D, preserving BootLeft/BootRight on Giày!)
  2. 12 crisp 512x512 Transparent Studio 2D UI Icons in Assets/icons_3d/eq_*.png
     (replacing all Inventory, Crafting/Luyện Khí, Shop & Auction icons!)
  3. 12 UV-matched 1024x1024 Equipment RGB Masks in assets_3d/masks/equip/*_mask.png
     (for clean EquipmentColorSystem variant tinting on ground drops!)

Run via Blender 5.2 CLI:
  blender --background --python tools/split_12_drops_and_render_icons.py
"""
import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

ASSETS_DIR = r"d:\Games\game-3d\assets_3d"
SETS_DIR = os.path.join(ASSETS_DIR, "armor_sets")
EQ_DIR = os.path.join(ASSETS_DIR, "equipment")
ICONS_DIR = r"d:\Games\game-3d\Assets\icons_3d"
MASK_OUT_DIR = os.path.join(ASSETS_DIR, "masks", "equip")
os.makedirs(EQ_DIR, exist_ok=True)
os.makedirs(ICONS_DIR, exist_ok=True)
os.makedirs(MASK_OUT_DIR, exist_ok=True)

SETS = [
    ("nam", "giap_nang"),
    ("nam", "giap_nhe"),
    ("nu",  "giap_nang"),
    ("nu",  "giap_nhe"),
]


def _is_pale_skin(r: float, g: float, b: float) -> bool:
    """Detects fair East Asian face/neck skin pixels so open-face helmets extract cleanly without face flesh."""
    return (r > 0.48 and g > 0.34 and b > 0.26 and r >= g * 0.96 and g >= b * 0.92 and (r - b) < 0.34)


def _sample_albedo_at_uv(pixels, w: int, h: int, u: float, v: float):
    if pixels is None or w <= 0 or h <= 0:
        return (0.2, 0.2, 0.2)
    px = min(w - 1, max(0, int((u % 1.0) * w)))
    py = min(h - 1, max(0, int((v % 1.0) * h)))
    idx = (py * w + px) * 4
    return (pixels[idx], pixels[idx + 1], pixels[idx + 2])


def _extract_heavy_helmet_shells(src_obj, neck_z: float, z_top: float, alb_pixels, aw: int, ah: int, new_name: str):
    """Extracts the exact physical war-helmet shell(s) above the neck using spatial-position island analysis,
    leaving the separate inner human head/face & black ponytail 100% untouched/excluded."""
    dup_data = src_obj.data.copy()
    bm = bmesh.new()
    bm.from_mesh(dup_data)
    uv_lay = bm.loops.layers.uv.active

    # Keep only faces above jaw/neck region
    del_low = [
        f for f in bm.faces
        if (sum((src_obj.matrix_world @ v.co).z for v in f.verts) / len(f.verts)) <= (neck_z + 0.055)
    ]
    if del_low:
        bmesh.ops.delete(bm, geom=del_low, context="FACES")

    # Build spatial-position connected islands (bridges glTF UV seams without welding!)
    pos_to_faces = {}
    face_pos_keys = {}
    for f in bm.faces:
        keys = []
        for v in f.verts:
            p = src_obj.matrix_world @ v.co
            k = (int(round(p.x * 2000.0)), int(round(p.y * 2000.0)), int(round(p.z * 2000.0)))
            keys.append(k)
            pos_to_faces.setdefault(k, []).append(f)
        face_pos_keys[f] = keys

    visited = set()
    islands = []
    for f in bm.faces:
        if f in visited:
            continue
        comp = []
        stack = [f]
        visited.add(f)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for k in face_pos_keys[cur]:
                for nf in pos_to_faces[k]:
                    if nf not in visited:
                        visited.add(nf)
                        stack.append(nf)
        islands.append(comp)

    keep_faces = set()
    for comp in islands:
        if len(comp) < 100:
            continue
        xs = [(src_obj.matrix_world @ v.co).x for f in comp for v in f.verts]
        zs = [(src_obj.matrix_world @ v.co).z for f in comp for v in f.verts]
        width_x = max(xs) - min(xs)
        min_z, max_z = min(zs), max(zs)
        # Average albedo luminance of the island (filters out dark black hair/ponytail shells!)
        lum_sum = 0.0
        for f in comp:
            if uv_lay:
                u = sum(l[uv_lay].uv.x for l in f.loops) / len(f.loops)
                v = sum(l[uv_lay].uv.y for l in f.loops) / len(f.loops)
                r, g, b = _sample_albedo_at_uv(alb_pixels, aw, ah, u, v)
                lum_sum += 0.299 * r + 0.587 * g + 0.114 * b
        avg_lum = lum_sum / max(1, len(comp))
        # Outer war helmet shell is wider than the bare human head (>0.185m) and reaches near crown top,
        # OR is a metallic top helmet crest sitting above the brow (min_z > 1.58m, avg_lum > 0.22).
        is_outer_helmet = (width_x > 0.185 and max_z >= z_top - 0.055 and avg_lum > 0.18)
        is_helmet_crest = (min_z >= 1.585 and max_z >= z_top - 0.055 and avg_lum > 0.22 and len(comp) >= 120)
        if is_outer_helmet or is_helmet_crest:
            keep_faces.update(comp)

    del_other = [f for f in bm.faces if f not in keep_faces]
    if del_other and len(del_other) < len(bm.faces):
        bmesh.ops.delete(bm, geom=del_other, context="FACES")

    loose_vs = [v for v in bm.verts if not v.link_faces]
    if loose_vs:
        bmesh.ops.delete(bm, geom=loose_vs, context="VERTS")

    bm.to_mesh(dup_data)
    bm.free()
    dup_data.name = new_name + "_mesh"
    obj = bpy.data.objects.new(new_name, dup_data)
    bpy.context.collection.objects.link(obj)
    return obj


def _extract_submesh_by_face_indices(src_obj, keep_indices: set, new_name: str, min_island_faces: int = 12, keep_largest_only: bool = False):
    """Creates a clean static Mesh object from `keep_indices`, pruning stray disconnected debris islands."""
    dup_data = src_obj.data.copy()
    bm = bmesh.new()
    bm.from_mesh(dup_data)
    bm.faces.ensure_lookup_table()
    del_faces = [f for f in bm.faces if f.index not in keep_indices]
    if del_faces:
        bmesh.ops.delete(bm, geom=del_faces, context="FACES")

    # Prune disconnected debris islands using spatial-position BFS
    # (glTF splits vertices across UV seams/hard edges; grouping by quantized 3D position
    #  links true physical shells across UV seams WITHOUT welding or corrupting UVs/normals!)
    if (keep_largest_only or min_island_faces > 1) and len(bm.faces) > 10:
        pos_to_faces = {}
        face_pos_keys = {}
        for f in bm.faces:
            keys = []
            for v in f.verts:
                k = (int(round(v.co.x * 2000.0)), int(round(v.co.y * 2000.0)), int(round(v.co.z * 2000.0)))
                keys.append(k)
                lst = pos_to_faces.get(k)
                if lst is None:
                    pos_to_faces[k] = [f]
                else:
                    lst.append(f)
            face_pos_keys[f] = keys

        visited = set()
        islands = []
        for f in bm.faces:
            if f in visited:
                continue
            comp = []
            stack = [f]
            visited.add(f)
            while stack:
                cur = stack.pop()
                comp.append(cur)
                for k in face_pos_keys[cur]:
                    for nf in pos_to_faces[k]:
                        if nf not in visited:
                            visited.add(nf)
                            stack.append(nf)
            islands.append(comp)
        if islands:
            islands.sort(key=len, reverse=True)
            if keep_largest_only:
                stray = [f for c in islands[1:] for f in c]
            else:
                largest = len(islands[0])
                thresh = min(min_island_faces, max(8, largest // 10))
                stray = [f for c in islands if len(c) < thresh for f in c]
            if stray and len(stray) < len(bm.faces):
                bmesh.ops.delete(bm, geom=stray, context="FACES")

    loose_vs = [v for v in bm.verts if not v.link_faces]
    if loose_vs:
        bmesh.ops.delete(bm, geom=loose_vs, context="VERTS")

    bm.to_mesh(dup_data)
    bm.free()
    dup_data.name = new_name + "_mesh"
    obj = bpy.data.objects.new(new_name, dup_data)
    bpy.context.collection.objects.link(obj)
    return obj


def _center_and_ground(objs: list, target_max_dim: float = 0.0):
    """Centers objects horizontally at X=0, Y=0, grounds flat on Z=0, optionally normalizes max dimension."""
    all_pts = [v.co for o in objs for v in o.data.vertices]
    if not all_pts:
        return
    cx = (min(p.x for p in all_pts) + max(p.x for p in all_pts)) * 0.5
    cy = (min(p.y for p in all_pts) + max(p.y for p in all_pts)) * 0.5
    zmin = min(p.z for p in all_pts)
    dx = max(p.x for p in all_pts) - min(p.x for p in all_pts)
    dy = max(p.y for p in all_pts) - min(p.y for p in all_pts)
    dz = max(p.z for p in all_pts) - zmin
    max_d = max(dx, dy, dz, 1e-4)
    sc = (target_max_dim / max_d) if target_max_dim > 0.0 else 1.0
    for o in objs:
        for v in o.data.vertices:
            v.co.x = (v.co.x - cx) * sc
            v.co.y = (v.co.y - cy) * sc
            v.co.z = (v.co.z - zmin) * sc
        o.data.update()


def _export_drop_glb(objs: list, out_glb: str):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format="GLB",
        use_selection=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_image_quality=86,
        export_animations=False,
        export_skins=False,
        export_yup=True,
    )


def _render_transparent_icon(objs: list, out_png: str, cam_yaw_deg: float = 20.0, cam_pitch_deg: float = 14.0):
    """Renders a crisp 512x512 transparent PNG studio icon auto-framed around `objs`."""
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 512
    sc.render.resolution_y = 512
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.view_settings.exposure = 0.35

    if not sc.world:
        sc.world = bpy.data.worlds.new("IconWorld")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.35, 0.38, 0.45, 1.0)
        bg.inputs["Strength"].default_value = 0.55

    # Hide everything except target objects + studio lights/cam
    keep = set(objs)
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.hide_render = o not in keep

    # Compute exact bounding box & radius
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    cx = (min(p.x for p in pts) + max(p.x for p in pts)) * 0.5
    cy = (min(p.y for p in pts) + max(p.y for p in pts)) * 0.5
    cz = (min(p.z for p in pts) + max(p.z for p in pts)) * 0.5
    center = Vector((cx, cy, cz))
    ext_x = max(p.x for p in pts) - min(p.x for p in pts)
    ext_y = max(p.y for p in pts) - min(p.y for p in pts)
    ext_z = max(p.z for p in pts) - min(p.z for p in pts)
    span = max(ext_x * 1.05, ext_z * 1.05, ext_y * 0.90, 0.12)

    # Create or reuse icon lights + camera
    for nm in ("IconKey", "IconFill", "IconRim", "IconCam"):
        old = bpy.data.objects.get(nm)
        if old:
            bpy.data.objects.remove(old, do_unlink=True)

    # Distance scaled nicely for 55mm lens (FOV ~35 deg) so object fills ~82% of square!
    dist = span * 1.98
    yaw = math.radians(cam_yaw_deg)
    pitch = math.radians(cam_pitch_deg)
    cam_off = Vector((
        math.sin(yaw) * math.cos(pitch) * dist,
        -math.cos(yaw) * math.cos(pitch) * dist,
        math.sin(pitch) * dist,
    ))
    cd = bpy.data.cameras.new("IconCam")
    cd.lens = 55.0
    cam = bpy.data.objects.new("IconCam", cd)
    bpy.context.collection.objects.link(cam)
    cam.location = center + cam_off
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam

    # Scale studio light positions & power proportionally to object span so tiny crowns & full armors light identically!
    l_sc = max(0.35, span)
    for nm, rel, en, col in (
        ("IconKey",  (1.6, -2.0, 1.8), 110.0 * (l_sc ** 2), (1.0, 0.97, 0.92)),
        ("IconFill", (-2.0, -1.4, 0.8), 55.0 * (l_sc ** 2), (0.80, 0.90, 1.0)),
        ("IconRim",  (-0.5, 2.2, 1.6),  95.0 * (l_sc ** 2), (1.0, 0.88, 0.68)),
    ):
        ld = bpy.data.lights.new(nm, type="AREA")
        ld.energy = en
        ld.color = col
        ld.size = 1.6 * l_sc
        lo = bpy.data.objects.new(nm, ld)
        lo.location = center + Vector(rel) * l_sc
        lo.rotation_euler = (center - lo.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.collection.objects.link(lo)

    sc.render.filepath = out_png
    bpy.ops.render.render(write_still=True)


def _save_uv_rgb_mask_for_set(albedo_img, orm_img, out_paths: list):
    """
    Generates a clean 1024x1024 RGB segmentation mask aligned 100% with the new model's UVs:
      R = Primary armor plates / main fabric
      G = Dark straps / leather / under-cloth
      B = Metallic gold / silver / jade trims
    """
    if albedo_img is None:
        return
    w, h = albedo_img.size[0], albedo_img.size[1]
    alb = list(albedo_img.pixels[:])
    orm = list(orm_img.pixels[:]) if (orm_img and orm_img.size[0] == w and orm_img.size[1] == h) else None
    ow, oh = (orm_img.size[0], orm_img.size[1]) if orm_img else (0, 0)
    orm_raw = list(orm_img.pixels[:]) if orm_img else None

    mask_img = bpy.data.images.new("_tmp_eq_mask", width=w, height=h, alpha=False)
    out_px = [0.0] * (w * h * 4)
    for y in range(h):
        oy = int(y * oh / h) if oh > 0 else 0
        for x in range(w):
            i4 = (y * w + x) * 4
            r, g, b = alb[i4], alb[i4 + 1], alb[i4 + 2]
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            sat = max(r, g, b) - min(r, g, b)
            metal = 0.0
            if orm_raw is not None:
                ox = int(x * ow / w)
                oi4 = (oy * ow + ox) * 4
                metal = orm_raw[oi4 + 2]  # glTF ORM: B = Metallic
            # Classify cleanly into 1 primary channel (0% muddy bleed!)
            is_gold_jade_trim = (metal > 0.42) or (r > 0.55 and g > 0.42 and b < 0.35 and sat > 0.18) or (g > 0.55 and b > 0.50 and r < 0.38)
            if is_gold_jade_trim:
                out_px[i4], out_px[i4 + 1], out_px[i4 + 2], out_px[i4 + 3] = 0.0, 0.0, 1.0, 1.0
            elif lum < 0.18:
                out_px[i4], out_px[i4 + 1], out_px[i4 + 2], out_px[i4 + 3] = 0.0, 1.0, 0.0, 1.0
            else:
                out_px[i4], out_px[i4 + 1], out_px[i4 + 2], out_px[i4 + 3] = 1.0, 0.0, 0.0, 1.0
    mask_img.pixels[:] = out_px
    mask_img.scale(1024, 1024)
    for mp in out_paths:
        mask_img.filepath_raw = mp
        mask_img.file_format = "PNG"
        mask_img.save()
    bpy.data.images.remove(mask_img)


def process_one_set(g_tag: str, branch: str):
    set_key = f"{g_tag}_{branch}"
    set_glb = os.path.join(SETS_DIR, f"{set_key}.glb")
    print(f"\n=== SPLITTING 3 DROPS + 3 ICONS + 3 MASKS FROM {set_key}.glb ===")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=set_glb)
    arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH" and "Icosphere" not in o.name]
    src_obj = max(mesh_objs, key=lambda o: len(o.data.polygons))

    # Force clean Rest A-Pose (clear any active action!)
    if arm.animation_data:
        arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.location = Vector((0, 0, 0))
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.scale = Vector((1, 1, 1))
    bpy.context.view_layer.update()

    # Locate Albedo & ORM images for skin-exclusion & RGB mask generation
    albedo_img, orm_img = None, None
    for mat in src_obj.data.materials:
        if not mat or not mat.node_tree:
            continue
        for n in mat.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image:
                for out in n.outputs:
                    for lk in out.links:
                        if lk.to_socket.name == "Base Color":
                            albedo_img = n.image
                        elif lk.to_node.type == "SEPARATE_COLOR" or lk.to_socket.name in ("Metallic", "Roughness"):
                            orm_img = n.image

    alb_pixels = list(albedo_img.pixels[:]) if albedo_img else None
    aw, ah = (albedo_img.size[0], albedo_img.size[1]) if albedo_img else (0, 0)

    # Export UV-matched 1024x1024 Equipment RGB Masks for all 3 pieces of this set!
    mask_paths = [
        os.path.join(MASK_OUT_DIR, f"non_mao_{branch}_{g_tag}_mask.png"),
        os.path.join(MASK_OUT_DIR, f"y_phuc_{branch}_{g_tag}_mask.png"),
        os.path.join(MASK_OUT_DIR, f"giay_{branch}_{g_tag}_mask.png"),
    ]
    _save_uv_rgb_mask_for_set(albedo_img, orm_img, mask_paths)

    mesh = src_obj.data
    vg_names = {vg.index: vg.name for vg in src_obj.vertex_groups}
    uv_layer = mesh.uv_layers.active.data if mesh.uv_layers.active else None

    # Exact bone Z references
    def _bz(bname, use_tail=False):
        b = arm.data.bones.get(bname)
        if not b:
            return 0.0
        p = arm.matrix_world @ (b.tail_local if use_tail else b.head_local)
        return p.z

    head_b = arm.data.bones["mixamorig:Head"]
    head_c = arm.matrix_world @ ((head_b.head_local + head_b.tail_local) * 0.5)
    neck_z = _bz("mixamorig:Neck")
    knee_z = _bz("mixamorig:LeftLeg")
    z_top = max((src_obj.matrix_world @ v.co).z for v in mesh.vertices)

    # Partition faces cleanly into: helm_faces, armor_faces, boot_l_faces, boot_r_faces
    helm_faces = set()
    armor_faces = set()
    boot_l_faces = set()
    boot_r_faces = set()

    boot_cut_z = (knee_z + 0.035) if branch == "giap_nang" else (knee_z - 0.055)
    crown_cut_z = (z_top - 0.072) if g_tag == "nam" else (z_top - 0.095)

    for poly in mesh.polygons:
        ws = {}
        cx = cy = cz = 0.0
        us = vs = 0.0
        n_v = len(poly.vertices)
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            v = mesh.vertices[vi]
            p = src_obj.matrix_world @ v.co
            cx += p.x; cy += p.y; cz += p.z
            if uv_layer:
                uv = uv_layer[li].uv
                us += uv.x; vs += uv.y
            for g in v.groups:
                bn = vg_names.get(g.group, "")
                ws[bn] = ws.get(bn, 0.0) + g.weight
        cx /= n_v; cy /= n_v; cz /= n_v
        u_m, v_m = us / n_v, vs / n_v
        tot = max(1e-5, sum(ws.values()))

        head_w = sum(w for k, w in ws.items() if ("Head" in k or "head" in k)) / tot
        neck_w = sum(w for k, w in ws.items() if "Neck" in k) / tot
        hand_w = sum(w for k, w in ws.items() if "Hand" in k) / tot
        l_leg_w = sum(w for k, w in ws.items() if any(t in k for t in ("LeftLeg", "LeftFoot", "LeftToe"))) / tot
        r_leg_w = sum(w for k, w in ws.items() if any(t in k for t in ("RightLeg", "RightFoot", "RightToe"))) / tot

        r, g, b = _sample_albedo_at_uv(alb_pixels, aw, ah, u_m, v_m)
        skin = _is_pale_skin(r, g, b)

        # 1. NÓN MÃO (Light Daoist Crown / Jade Tiara — Heavy War Helmets extracted via physical island shells below!)
        if branch == "giap_nhe":
            # Keep gleaming silver/jade crown & horizontal hairpin, strip dark black hair bun cleanly!
            if cz > crown_cut_z and (head_w > 0.30 or cz > z_top - 0.11):
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                if g_tag == "nu":
                    is_hairpin_wing = (abs(cx) > 0.030 and cz > z_top - 0.088)
                    if lum > (0.14 if is_hairpin_wing else 0.26):
                        helm_faces.add(poly.index)
                else:
                    if lum > 0.22:
                        helm_faces.add(poly.index)

        # 2. GIÀY (BootLeft / BootRight)
        if cz < boot_cut_z and (l_leg_w > 0.25 or r_leg_w > 0.25 or cz < 0.20):
            if cx >= 0.0:
                boot_l_faces.add(poly.index)
            else:
                boot_r_faces.add(poly.index)
            continue

        # 3. Y PHỤC (Torso + Pauldrons + Sleeves + Belt + Skirt — excluding Head/Neck skin, Hands & Boots!)
        if head_w > 0.30 or cz > neck_z + 0.025:
            continue
        if neck_w > 0.45 and skin:
            continue
        if hand_w > 0.42:
            continue
        if cz < (knee_z - 0.04) and branch == "giap_nang":
            # Exclude lower trouser/greave below armor skirt on heavy sets
            if abs(cx) < 0.09 or cz < knee_z - 0.08:
                continue
        if cz < (knee_z - 0.16) and branch == "giap_nhe":
            continue
        armor_faces.add(poly.index)

    # Fallback safety if light crown face count is tiny -> include entire topknot crown cap
    if branch == "giap_nhe" and len(helm_faces) < 40:
        for poly in mesh.polygons:
            cz = sum((src_obj.matrix_world @ mesh.vertices[vi].co).z for vi in poly.vertices) / len(poly.vertices)
            if cz > z_top - 0.085:
                helm_faces.add(poly.index)

    # Extract, center/ground, export GLBs, and render 512x512 transparent icons!
    # A. NÓN MÃO
    if branch == "giap_nang":
        nm_obj = _extract_heavy_helmet_shells(src_obj, neck_z, z_top, alb_pixels, aw, ah, f"non_mao_{branch}_{g_tag}_mesh")
    else:
        nm_obj = _extract_submesh_by_face_indices(
            src_obj,
            helm_faces,
            f"non_mao_{branch}_{g_tag}_mesh",
            min_island_faces=25,
            keep_largest_only=(g_tag == "nam"),
        )
    _center_and_ground([nm_obj], target_max_dim=(0.30 if branch == "giap_nang" else 0.22))
    nm_glb = os.path.join(EQ_DIR, f"non_mao_{branch}_{g_tag}.glb")
    nm_ico = os.path.join(ICONS_DIR, f"eq_non_mao_{branch}_{g_tag}.png")
    _export_drop_glb([nm_obj], nm_glb)
    _render_transparent_icon([nm_obj], nm_ico, cam_yaw_deg=16.0, cam_pitch_deg=10.0)
    print(f"  [NON_MAO] {os.path.basename(nm_glb):26s} polys={len(nm_obj.data.polygons):5d} size={os.path.getsize(nm_glb)/1024:.0f}KB -> icon OK")

    # B. Y PHỤC
    yp_obj = _extract_submesh_by_face_indices(src_obj, armor_faces, f"y_phuc_{branch}_{g_tag}_mesh", min_island_faces=80)
    _center_and_ground([yp_obj], target_max_dim=0.95)
    yp_glb = os.path.join(EQ_DIR, f"y_phuc_{branch}_{g_tag}.glb")
    yp_ico = os.path.join(ICONS_DIR, f"eq_y_phuc_{branch}_{g_tag}.png")
    _export_drop_glb([yp_obj], yp_glb)
    _render_transparent_icon([yp_obj], yp_ico, cam_yaw_deg=15.0, cam_pitch_deg=9.0)
    print(f"  [Y_PHUC]  {os.path.basename(yp_glb):26s} polys={len(yp_obj.data.polygons):5d} size={os.path.getsize(yp_glb)/1024:.0f}KB -> icon OK")

    # C. GIÀY (BootLeft & BootRight kept cleanly as single connected boot shells -> ZERO floating coat shards!)
    bl_obj = _extract_submesh_by_face_indices(src_obj, boot_l_faces, f"giay_{branch}_{g_tag}_BootLeft", keep_largest_only=True)
    br_obj = _extract_submesh_by_face_indices(src_obj, boot_r_faces, f"giay_{branch}_{g_tag}_BootRight", keep_largest_only=True)
    _center_and_ground([bl_obj, br_obj], target_max_dim=0.44)
    gi_glb = os.path.join(EQ_DIR, f"giay_{branch}_{g_tag}.glb")
    gi_ico = os.path.join(ICONS_DIR, f"eq_giay_{branch}_{g_tag}.png")
    _export_drop_glb([bl_obj, br_obj], gi_glb)
    _render_transparent_icon([bl_obj, br_obj], gi_ico, cam_yaw_deg=24.0, cam_pitch_deg=16.0)
    print(f"  [GIAY]    {os.path.basename(gi_glb):26s} polys={len(bl_obj.data.polygons)+len(br_obj.data.polygons):5d} size={os.path.getsize(gi_glb)/1024:.0f}KB -> icon OK")


def main():
    for g_tag, branch in SETS:
        process_one_set(g_tag, branch)
    print("\nALL 12 DROP GLBs + 12 TRANSPARENT UI ICONS + 12 RGB MASKS GENERATED SUCCESSFULLY!")


if __name__ == "__main__":
    main()
