import bpy
import bmesh
import os
import json
import math
from mathutils import Vector, Matrix

PROJECT_DIR = r"d:\Games\game-3d"
RAW_DIR = os.path.join(PROJECT_DIR, "assets_3d", "raw_meshy")
ASSETS_DIR = os.path.join(PROJECT_DIR, "assets_3d")
OUT_DIR = os.path.join(ASSETS_DIR, "equipment")
ICONS_DIR = os.path.join(PROJECT_DIR, "Assets", "icons_3d")
SCRATCH_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630\scratch"
ART_DIR = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630"

os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(ICONS_DIR, exist_ok=True)
os.makedirs(SCRATCH_DIR, exist_ok=True)

TEX_SIZE = 1024

def clean_and_fix_mesh(obj):
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    loose_verts = [v for v in bm.verts if not v.link_faces]
    if loose_verts:
        bmesh.ops.delete(bm, geom=loose_verts, context='VERTS')

    zero_faces = [f for f in bm.faces if f.calc_area() < 1e-9]
    if zero_faces:
        bmesh.ops.delete(bm, geom=zero_faces, context='FACES')

    bm.verts.ensure_lookup_table()
    visited = set()
    islands = []
    for v in bm.verts:
        if v.index in visited:
            continue
        st = [v]
        comp = []
        visited.add(v.index)
        while st:
            c = st.pop()
            comp.append(c)
            for e in c.link_edges:
                ov = e.other_vert(c)
                if ov.index not in visited:
                    visited.add(ov.index)
                    st.append(ov)
        islands.append(comp)
    islands.sort(key=lambda c: -len(c))
    removed_specks = 0
    if len(islands) > 1:
        to_del = []
        for comp in islands[1:]:
            if len(comp) < 6:
                to_del.extend(comp)
                removed_specks += 1
        if to_del:
            bmesh.ops.delete(bm, geom=to_del, context='VERTS')

    bm.faces.ensure_lookup_table()
    orig_normals = [f.normal.copy() for f in bm.faces]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    flipped_fixed = sum(1 for i, f in enumerate(bm.faces) if f.normal.dot(orig_normals[i]) < 0.0)
    for f in bm.faces:
        f.smooth = True

    bm.to_mesh(me)
    bm.free()
    me.update()
    return removed_specks, flipped_fixed

def resize_textures(tex_size=TEX_SIZE):
    for img in bpy.data.images:
        if img.size[0] > tex_size or img.size[1] > tex_size:
            img.scale(tex_size, tex_size)

def load_mesh_from_blend(blend_path, obj_name):
    with bpy.data.libraries.load(blend_path, link=False) as (df, dt):
        dt.objects = df.objects[:]
    mesh_obj = None
    for o in dt.objects:
        if o and o.type == 'MESH':
            if mesh_obj is None:
                mesh_obj = o
            else:
                bpy.data.objects.remove(o, do_unlink=True)
        elif o:
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.scene.collection.objects.link(mesh_obj)
    mesh_obj.name = obj_name
    mesh_obj.data.name = obj_name + "_mesh"
    bpy.ops.object.select_all(action='DESELECT')
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return mesh_obj

def get_world_bounds(obj):
    vs = [obj.matrix_world @ v.co for v in obj.data.vertices]
    xs = [v.x for v in vs]; ys = [v.y for v in vs]; zs = [v.z for v in vs]
    return (min(xs), max(xs), min(ys), max(ys), min(zs), max(zs))

def load_ref_char(gender):
    ref_path = os.path.join(ASSETS_DIR, "nam.glb" if gender == "nam" else "nu.glb")
    bpy.ops.import_scene.gltf(filepath=ref_path)
    arm = next((o for o in bpy.data.objects if o.type == 'ARMATURE'), None)
    body = next((o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.vertices) > 1000), None)
    # Remove stray Icosphere if present
    for o in list(bpy.data.objects):
        if o.type == 'MESH' and o != body and len(o.data.vertices) < 500:
            bpy.data.objects.remove(o, do_unlink=True)
    # Clear animation actions so reference is strictly in Rest Pose
    if arm and arm.animation_data:
        arm.animation_data.action = None
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)
    if arm:
        arm.data.pose_position = 'REST'
    bpy.context.view_layer.update()
    return arm, body

report = {}

# ==============================================================================
# 1. PROCESS 4 NON MAO (HELMETS / CROWNS) -> Rigid mesh, Origin at Head Brow Rim
# ==============================================================================
NON_MAO_CFGS = {
    "non_mao_giap_nang_nam": {"gender": "nam", "target_x": 0.250, "origin_z_ratio": 0.30},
    "non_mao_giap_nang_nu":  {"gender": "nu",  "target_x": 0.238, "origin_z_ratio": 0.30},
    "non_mao_giap_nhe_nam":  {"gender": "nam", "target_x": 0.212, "origin_z_ratio": 0.05},
    "non_mao_giap_nhe_nu":   {"gender": "nu",  "target_x": 0.202, "origin_z_ratio": 0.18},
}

for key, cfg in NON_MAO_CFGS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obj = load_mesh_from_blend(os.path.join(RAW_DIR, key + ".blend"), key)
    specks, flipped = clean_and_fix_mesh(obj)
    min_x, max_x, min_y, max_y, min_z, max_z = get_world_bounds(obj)
    s = cfg["target_x"] / max(max_x - min_x, 1e-5)
    obj.scale = (s, s, s)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    min_x, max_x, min_y, max_y, min_z, max_z = get_world_bounds(obj)
    cx = (min_x + max_x) * 0.5
    cy = (min_y + max_y) * 0.5
    oz = min_z + (max_z - min_z) * cfg["origin_z_ratio"]
    shift = Vector((-cx, -cy, -oz))
    for v in obj.data.vertices:
        v.co += shift
    obj.data.update()
    obj.location = (0, 0, 0)
    obj.rotation_euler = (0, 0, 0)
    obj.scale = (1, 1, 1)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    resize_textures(TEX_SIZE)
    out_glb = os.path.join(OUT_DIR, key + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=out_glb, export_format='GLB', use_selection=True,
        export_apply=True, export_yup=True, export_texcoords=True,
        export_normals=True, export_materials='EXPORT', export_image_format='AUTO',
    )
    b = get_world_bounds(obj)
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    report[key] = {
        "slot": "Nón Mão", "rigged": False, "size_kb": round(os.path.getsize(out_glb)/1024, 1),
        "tris": tris, "flipped_fixed": flipped,
        "dim_m": [round(b[1]-b[0], 4), round(b[3]-b[2], 4), round(b[5]-b[4], 4)],
    }
    print(f"[NON_MAO] {key}.glb -> {report[key]['size_kb']} KB | tris={tris} | dim={report[key]['dim_m']}")

# ==============================================================================
# 2. PROCESS 4 Y PHUC (BODY ARMOR) -> Fit (align sleeves to A-pose arms!) & Skin to exact 57-bone skeleton!
# ==============================================================================
Y_PHUC_CFGS = {
    "y_phuc_giap_nang_nam": {
        "gender": "nam", "neck_z_offset": 0.018, "height": 0.960,
        "width_mult": 1.08, "depth_mult": 1.14, "y_nudge": -0.014,
        "arm_out_deg": 24.0, "arm_x_start": 0.165, "arm_x_full": 0.215, "arm_z_min": 1.04,
        "inflate": 0.010,
    },
    "y_phuc_giap_nang_nu": {
        "gender": "nu", "neck_z_offset": 0.012, "height": 0.935,
        "width_mult": 1.06, "depth_mult": 1.12, "y_nudge": -0.010,
        "arm_out_deg": 20.0, "arm_x_start": 0.150, "arm_x_full": 0.200, "arm_z_min": 1.06,
        "inflate": 0.008,
    },
    "y_phuc_giap_nhe_nam": {
        "gender": "nam", "neck_z_offset": 0.014, "height": 0.945,
        "width_mult": 1.08, "depth_mult": 1.14, "y_nudge": -0.012,
        "arm_out_deg": 0.0, "bracer_fit": True, "inflate": 0.010,
    },
    "y_phuc_giap_nhe_nu": {
        "gender": "nu", "neck_z_offset": 0.014, "height": 0.935,
        "width_mult": 1.07, "depth_mult": 1.14, "y_nudge": -0.010,
        "arm_out_deg": 26.0, "arm_x_start": 0.145, "arm_x_full": 0.195, "arm_z_min": 1.05,
        "inflate": 0.008,
    },
}

def align_armor_sleeves_to_apose(obj, arm, cfg):
    l_arm_b = arm.data.bones.get("mixamorig:LeftArm")
    r_arm_b = arm.data.bones.get("mixamorig:RightArm")
    l_fore_b = arm.data.bones.get("mixamorig:LeftForeArm")
    r_fore_b = arm.data.bones.get("mixamorig:RightForeArm")
    if not (l_arm_b and r_arm_b):
        return
    l_sh = arm.matrix_world @ l_arm_b.head_local
    r_sh = arm.matrix_world @ r_arm_b.head_local

    # Special case: sleeveless armor with detached bracers (y_phuc_giap_nhe_nam)
    if cfg.get("bracer_fit") and l_fore_b and r_fore_b:
        me = obj.data
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.verts.ensure_lookup_table()
        visited = set()
        for v in bm.verts:
            if v.index in visited: continue
            st = [v]; comp = []; visited.add(v.index)
            while st:
                c = st.pop(); comp.append(c)
                for e in c.link_edges:
                    ov = e.other_vert(c)
                    if ov.index not in visited:
                        visited.add(ov.index); st.append(ov)
            # Detached forearm bracer islands have ~350..700 verts and |avg_x| > 0.18
            if 200 <= len(comp) <= 900:
                avg_x = sum(vv.co.x for vv in comp) / len(comp)
                avg_y = sum(vv.co.y for vv in comp) / len(comp)
                avg_z = sum(vv.co.z for vv in comp) / len(comp)
                if abs(avg_x) > 0.17 and 0.90 <= avg_z <= 1.25:
                    fb = l_fore_b if avg_x > 0 else r_fore_b
                    fh = arm.matrix_world @ fb.head_local
                    ft = arm.matrix_world @ fb.tail_local
                    fmid = fh.lerp(ft, 0.55)
                    # Rotate bracer around Y to match forearm bone direction in XZ
                    bone_dir = (ft - fh).normalized()
                    cur_dir = Vector((0.18 if avg_x > 0 else -0.18, 0.0, -1.0)).normalized()
                    rot_q = cur_dir.rotation_difference(bone_dir)
                    c_vec = Vector((avg_x, avg_y, avg_z))
                    for vv in comp:
                        rel = vv.co - c_vec
                        vv.co = fmid + (rot_q @ rel)
        bm.to_mesh(me)
        bm.free()
        me.update()
        return

    ang_deg = float(cfg.get("arm_out_deg", 0.0))
    if abs(ang_deg) < 0.5:
        return
    x0 = float(cfg.get("arm_x_start", 0.16))
    x1 = float(cfg.get("arm_x_full", 0.21))
    z_min = float(cfg.get("arm_z_min", 0.90))
    rad = math.radians(ang_deg)

    for v in obj.data.vertices:
        p = v.co
        if p.z < z_min:
            continue
        ax = abs(p.x)
        if ax <= x0:
            continue
        t = min(1.0, max(0.0, (ax - x0) / max(x1 - x0, 1e-4)))
        # Smoothstep blend
        t = t * t * (3.0 - 2.0 * t)
        if p.x > 0:
            # Left arm (+X): rotate around -Y axis (raises +X arm outward/upward toward A-pose!)
            pivot = l_sh
            a = -rad * t
        else:
            # Right arm (-X): rotate around +Y axis
            pivot = r_sh
            a = rad * t
        rel = p - pivot
        ca, sa = math.cos(a), math.sin(a)
        # Rotation around Y axis in Blender Z-up: x' = x*cos + z*sin, z' = -x*sin + z*cos
        nx = rel.x * ca + rel.z * sa
        nz = -rel.x * sa + rel.z * ca
        v.co = Vector((pivot.x + nx, p.y, pivot.z + nz))
    obj.data.update()

for key, cfg in Y_PHUC_CFGS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    arm, body = load_ref_char(cfg["gender"])

    # Measure reference body torso/neck center in rest pose
    neck_b = arm.data.bones.get("mixamorig:Neck")
    spine2_b = arm.data.bones.get("mixamorig:Spine2")
    hips_b = arm.data.bones.get("mixamorig:Hips")
    neck_pos = arm.matrix_world @ neck_b.head_local
    spine2_pos = arm.matrix_world @ spine2_b.head_local
    hips_pos = arm.matrix_world @ hips_b.head_local
    torso_center_x = (neck_pos.x + hips_pos.x) * 0.5
    torso_center_y = (spine2_pos.y + hips_pos.y) * 0.5 + cfg["y_nudge"]
    collar_top_z = neck_pos.z + cfg["neck_z_offset"]

    obj = load_mesh_from_blend(os.path.join(RAW_DIR, key + ".blend"), key)
    specks, flipped = clean_and_fix_mesh(obj)
    min_x, max_x, min_y, max_y, min_z, max_z = get_world_bounds(obj)
    s_z = cfg["height"] / max(max_z - min_z, 1e-5)
    obj.scale = (s_z * cfg["width_mult"], s_z * cfg["depth_mult"], s_z)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    # Align top of armor collar to character neck & center X/Y to character torso
    min_x, max_x, min_y, max_y, min_z, max_z = get_world_bounds(obj)
    cx = (min_x + max_x) * 0.5
    cy = (min_y + max_y) * 0.5
    shift = Vector((torso_center_x - cx, torso_center_y - cy, collar_top_z - max_z))
    for v in obj.data.vertices:
        v.co += shift
    obj.data.update()

    # Align armor sleeves / detached bracers onto the character's exact A-pose arms BEFORE weight transfer!
    align_armor_sleeves_to_apose(obj, arm, cfg)

    # Slight outward normal push on chest/torso so base clothing never z-fights through armor
    inflate = float(cfg.get("inflate", 0.008))
    if inflate > 0.0:
        for v in obj.data.vertices:
            v.co += v.normal * inflate
        obj.data.update()

    obj.location = (0, 0, 0)
    obj.rotation_euler = (0, 0, 0)
    obj.scale = (1, 1, 1)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Transfer exact 57-bone vertex groups from nam.glb / nu.glb onto the armor mesh!
    for vg in body.vertex_groups:
        if vg.name not in obj.vertex_groups:
            obj.vertex_groups.new(name=vg.name)

    dt_mod = obj.modifiers.new(name="WeightTransfer", type='DATA_TRANSFER')
    dt_mod.object = body
    dt_mod.use_vert_data = True
    dt_mod.data_types_verts = {'VGROUP_WEIGHTS'}
    dt_mod.vert_mapping = 'POLYINTERP_NEAREST'
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=dt_mod.name)

    # Normalize, smooth slightly across neighbors, limit to max 4 bone influences per vertex (glTF/Godot standard)
    me_w = obj.data
    adj = [set() for _ in range(len(me_w.vertices))]
    for edge in me_w.edges:
        a, b = edge.vertices[0], edge.vertices[1]
        adj[a].add(b); adj[b].add(a)
    vg_names = [vg.name for vg in obj.vertex_groups]
    spine_fallback = obj.vertex_groups.find("mixamorig:Spine1")
    if spine_fallback < 0:
        spine_fallback = obj.vertex_groups.find("mixamorig:Spine")
    weights = []
    for v in me_w.vertices:
        d = {}
        for g in v.groups:
            if g.weight > 1e-4:
                d[g.group] = g.weight
        if not d and spine_fallback >= 0:
            d[spine_fallback] = 1.0
        weights.append(d)
    for _pass in range(2):
        new_w = []
        for vi, d in enumerate(weights):
            acc = {k: val * 0.65 for k, val in d.items()}
            nbs = adj[vi]
            if nbs:
                inv_n = 0.35 / len(nbs)
                for nb in nbs:
                    for k, val in weights[nb].items():
                        acc[k] = acc.get(k, 0.0) + val * inv_n
            # Limit to top 4 and normalize
            top4 = sorted(acc.items(), key=lambda kv: -kv[1])[:4]
            tot = sum(val for _, val in top4)
            if tot > 1e-6:
                new_w.append({k: val / tot for k, val in top4})
            else:
                new_w.append(d)
        weights = new_w
    for vg in obj.vertex_groups:
        vg.remove(range(len(me_w.vertices)))
    for vi, d in enumerate(weights):
        for gi, val in d.items():
            obj.vertex_groups[gi].add([vi], val, 'REPLACE')

    # Bind armor to reference Armature & delete reference body mesh
    obj.parent = arm
    arm_mod = obj.modifiers.new(name="Armature", type='ARMATURE')
    arm_mod.object = arm
    bpy.data.objects.remove(body, do_unlink=True)

    resize_textures(TEX_SIZE)
    out_glb = os.path.join(OUT_DIR, key + ".glb")
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=out_glb, export_format='GLB', use_selection=True,
        export_apply=False, export_yup=True, export_texcoords=True,
        export_normals=True, export_skins=True, export_all_influences=False,
        export_animations=False, export_materials='EXPORT', export_image_format='AUTO',
    )
    b = get_world_bounds(obj)
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    report[key] = {
        "slot": "Y Phục", "rigged": True, "size_kb": round(os.path.getsize(out_glb)/1024, 1),
        "tris": tris, "flipped_fixed": flipped,
        "dim_m": [round(b[1]-b[0], 4), round(b[3]-b[2], 4), round(b[5]-b[4], 4)],
    }
    print(f"[Y_PHUC] {key}.glb -> {report[key]['size_kb']} KB | tris={tris} | rigged=57bones | dim={report[key]['dim_m']}")

# ==============================================================================
# 3. PROCESS 4 GIAY (BOOTS) -> Split cleanly into BootLeft & BootRight with Ankle/Sole Origins!
# ==============================================================================
GIAY_CFGS = {
    "giay_giap_nang_nam": {"gender": "nam", "height": 0.415, "pair_half_x": 0.125},
    "giay_giap_nang_nu":  {"gender": "nu",  "height": 0.395, "pair_half_x": 0.115},
    "giay_giap_nhe_nam":  {"gender": "nam", "height": 0.365, "pair_half_x": 0.120},
    "giay_giap_nhe_nu":   {"gender": "nu",  "height": 0.345, "pair_half_x": 0.110},
}

def split_boot_pair(obj, base_key, target_h, pair_half_x):
    # Scale whole pair first
    min_x, max_x, min_y, max_y, min_z, max_z = get_world_bounds(obj)
    s = target_h / max(max_z - min_z, 1e-5)
    obj.scale = (s, s, s)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    # Identify connected islands and assign each island to Left (center_x >= 0) or Right (center_x < 0)
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    visited = set()
    left_v_idxs = set()
    right_v_idxs = set()
    for v in bm.verts:
        if v.index in visited:
            continue
        st = [v]; comp = []; visited.add(v.index)
        while st:
            c = st.pop(); comp.append(c)
            for e in c.link_edges:
                ov = e.other_vert(c)
                if ov.index not in visited:
                    visited.add(ov.index); st.append(ov)
        avg_x = sum(vv.co.x for vv in comp) / len(comp)
        if avg_x >= 0.0:
            for vv in comp: left_v_idxs.add(vv.index)
        else:
            for vv in comp: right_v_idxs.add(vv.index)
    bm.free()

    created = []
    for side_name, keep_idxs, place_x in [("BootLeft", left_v_idxs, pair_half_x), ("BootRight", right_v_idxs, -pair_half_x)]:
        dup = obj.copy()
        dup.data = obj.data.copy()
        dup.name = side_name
        dup.data.name = base_key + "_" + side_name
        bpy.context.scene.collection.objects.link(dup)

        bm2 = bmesh.new()
        bm2.from_mesh(dup.data)
        bm2.verts.ensure_lookup_table()
        del_vs = [v for v in bm2.verts if v.index not in keep_idxs]
        if del_vs:
            bmesh.ops.delete(bm2, geom=del_vs, context='VERTS')
        bm2.to_mesh(dup.data)
        bm2.free()
        dup.data.update()

        # Center each single boot around its own ankle/sole pivot (cx, cy_heel_mid, min_z=0)
        bx0, bx1, by0, by1, bz0, bz1 = get_world_bounds(dup)
        cx = (bx0 + bx1) * 0.5
        # Place origin slightly behind geometric Y center (toward ankle/heel at ~58% from toe min_y to heel max_y)
        cy = by0 + (by1 - by0) * 0.62
        oz = bz0
        shift = Vector((-cx, -cy, -oz))
        for v in dup.data.vertices:
            v.co += shift
        dup.data.update()
        dup.location = (place_x, 0.0, 0.0)
        dup.rotation_euler = (0.0, 0.0, 0.0)
        dup.scale = (1.0, 1.0, 1.0)
        created.append(dup)

    bpy.data.objects.remove(obj, do_unlink=True)
    return created

for key, cfg in GIAY_CFGS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obj = load_mesh_from_blend(os.path.join(RAW_DIR, key + ".blend"), key)
    specks, flipped = clean_and_fix_mesh(obj)
    boots = split_boot_pair(obj, key, cfg["height"], cfg["pair_half_x"])

    resize_textures(TEX_SIZE)
    out_glb = os.path.join(OUT_DIR, key + ".glb")
    bpy.ops.object.select_all(action='DESELECT')
    for b_o in boots:
        b_o.select_set(True)
    bpy.context.view_layer.objects.active = boots[0]
    bpy.ops.export_scene.gltf(
        filepath=out_glb, export_format='GLB', use_selection=True,
        export_apply=True, export_yup=True, export_texcoords=True,
        export_normals=True, export_materials='EXPORT', export_image_format='AUTO',
    )
    tris = sum(sum(len(p.vertices) - 2 for p in b_o.data.polygons) for b_o in boots)
    bl_b = get_world_bounds(boots[0])
    report[key] = {
        "slot": "Giày", "rigged": False, "split_nodes": ["BootLeft", "BootRight"],
        "size_kb": round(os.path.getsize(out_glb)/1024, 1),
        "tris": tris, "flipped_fixed": flipped,
        "single_boot_dim_m": [round(bl_b[1]-bl_b[0], 4), round(bl_b[3]-bl_b[2], 4), round(bl_b[5]-bl_b[4], 4)],
    }
    print(f"[GIAY] {key}.glb -> {report[key]['size_kb']} KB | tris={tris} | split=BootLeft+BootRight | single_dim={report[key]['single_boot_dim_m']}")

# ==============================================================================
# 4. RENDER 16 CRISP TRANSPARENT 2D ICONS (256x256) DIRECTLY FROM REAL 3D MODELS
#    (4 weapons + 12 equipment GLBs) -> 100% visual sync Drop <-> Inventory <-> Worn!
# ==============================================================================
def render_icon(glb_path, out_png, rot_z_deg=20.0, rot_x_deg=12.0, fit_margin=1.22):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.studio_light = 'Default'
    scene.display.shading.color_type = 'TEXTURE'
    scene.display.shading.show_backface_culling = True
    scene.render.film_transparent = True
    scene.render.resolution_x = 256
    scene.render.resolution_y = 256
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'

    bpy.ops.import_scene.gltf(filepath=glb_path)
    meshes = [o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.vertices) > 10]
    if not meshes:
        return
    # Detach from any Armature so icon renders strictly centered at world origin!
    for m in meshes:
        world_mat = m.matrix_world.copy()
        for mod in list(m.modifiers):
            if mod.type == 'ARMATURE':
                m.modifiers.remove(mod)
        m.parent = None
        m.matrix_world = world_mat
    for o in list(bpy.data.objects):
        if o.type == 'ARMATURE':
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.view_layer.update()

    xs0, ys0, zs0 = [], [], []
    for m in meshes:
        for v in m.data.vertices:
            w = m.matrix_world @ v.co
            xs0.append(w.x); ys0.append(w.y); zs0.append(w.z)
    c0 = Vector(((min(xs0)+max(xs0))*0.5, (min(ys0)+max(ys0))*0.5, (min(zs0)+max(zs0))*0.5))

    piv = bpy.data.objects.new("Pivot", None)
    scene.collection.objects.link(piv)
    piv.location = (0.0, 0.0, 0.0)
    for m in meshes:
        m.location -= c0
        m.parent = piv
    piv.rotation_euler = (math.radians(rot_x_deg), 0.0, math.radians(rot_z_deg))
    bpy.context.view_layer.update()

    xs, ys, zs = [], [], []
    for m in meshes:
        for v in m.data.vertices:
            w = m.matrix_world @ v.co
            xs.append(w.x); ys.append(w.y); zs.append(w.z)
    cx = (min(xs) + max(xs)) * 0.5
    cy = (min(ys) + max(ys)) * 0.5
    cz = (min(zs) + max(zs)) * 0.5
    span = max(max(xs)-min(xs), max(zs)-min(zs), 0.05)

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = 'ORTHO'
    cam_data.ortho_scale = span * fit_margin
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (cx, cy - 4.0, cz)
    cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    scene.camera = cam

    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)

# 4 main weapons
for w_id, w_glb, rz, rx in [
    ("wp_thanh_van_kiem", "thanh_van_kiem.glb", 15.0, 0.0),
    ("wp_phat_tran",      "phat_tran.glb",      15.0, 0.0),
    ("wp_than_con",       "than_con.glb",       15.0, 0.0),
    ("wp_than_bua",       "than_bua.glb",       20.0, 0.0),
]:
    render_icon(os.path.join(ASSETS_DIR, w_glb), os.path.join(ICONS_DIR, w_id + ".png"), rot_z_deg=rz, rot_x_deg=rx, fit_margin=1.15)

# 12 equipment icons
for key in list(NON_MAO_CFGS.keys()) + list(Y_PHUC_CFGS.keys()) + list(GIAY_CFGS.keys()):
    rz = 18.0 if key.startswith("non_mao") else (12.0 if key.startswith("y_phuc") else 22.0)
    rx = 10.0 if key.startswith("giay") else 6.0
    render_icon(os.path.join(OUT_DIR, key + ".glb"), os.path.join(ICONS_DIR, "eq_" + key + ".png"), rot_z_deg=rz, rot_x_deg=rx, fit_margin=1.18)

# ==============================================================================
# 5. RENDER FITTING VERIFICATION (nam & nu wearing Heavy + Light sets!)
# ==============================================================================
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'BLENDER_WORKBENCH'
scene.display.shading.light = 'STUDIO'
scene.display.shading.color_type = 'TEXTURE'
scene.display.shading.show_backface_culling = True
scene.render.resolution_x = 1600
scene.render.resolution_y = 800
scene.render.image_settings.file_format = 'JPEG'
scene.render.image_settings.quality = 92

setups = [
    (-1.35, "nam", "giap_nang"),
    (-0.45, "nam", "giap_nhe"),
    ( 0.45, "nu",  "giap_nang"),
    ( 1.35, "nu",  "giap_nhe"),
]
for px, gender, tier in setups:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS_DIR, gender + ".glb"))
    ch_objs = [o for o in bpy.data.objects if o not in before]
    arm = next((o for o in ch_objs if o.type == 'ARMATURE'), None)
    for o in ch_objs:
        if o.type == 'MESH' and len(o.data.vertices) < 500:
            bpy.data.objects.remove(o, do_unlink=True)
    if arm and arm.animation_data:
        arm.animation_data.action = None
    if arm:
        arm.data.pose_position = 'REST'
        arm.location.x = px
    bpy.context.view_layer.update()

    head_b = arm.data.bones.get("mixamorig:Head")
    head_top = arm.matrix_world @ head_b.tail_local
    lfoot_b = arm.data.bones.get("mixamorig:LeftFoot")
    rfoot_b = arm.data.bones.get("mixamorig:RightFoot")
    lf_pos = arm.matrix_world @ lfoot_b.head_local
    rf_pos = arm.matrix_world @ rfoot_b.head_local

    # Attach Y Phuc
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, f"y_phuc_{tier}_{gender}.glb"))
    for o in [x for x in bpy.data.objects if x not in before]:
        if o.parent is None:
            o.location.x += px

    # Attach Non Mao (calibrated brow/forehead fit!)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, f"non_mao_{tier}_{gender}.glb"))
    for o in [x for x in bpy.data.objects if x not in before]:
        if o.type == 'MESH':
            if tier == "giap_nang":
                z_off = -0.042 if gender == "nam" else -0.052
                y_off = 0.010 if gender == "nam" else 0.014
            else:
                z_off = -0.024 if gender == "nam" else -0.015
                y_off = 0.008 if gender == "nam" else 0.004
            o.location = (head_top.x, head_top.y + y_off, head_top.z + z_off)

    # Attach Giay (BootLeft -> LeftFoot, BootRight -> RightFoot)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, f"giay_{tier}_{gender}.glb"))
    for o in [x for x in bpy.data.objects if x not in before]:
        if o.type == 'MESH':
            if "Left" in o.name:
                o.location = (lf_pos.x, lf_pos.y + 0.01, 0.0)
            elif "Right" in o.name:
                o.location = (rf_pos.x, rf_pos.y + 0.01, 0.0)

cam_data = bpy.data.cameras.new("Cam")
cam_data.type = 'ORTHO'
cam_data.ortho_scale = 3.6
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
cam.location = (0.0, -5.0, 0.90)
cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
scene.camera = cam

fit_img = os.path.join(ART_DIR, "equipment_fit_preview.jpg")
scene.render.filepath = fit_img
bpy.ops.render.render(write_still=True)

with open(os.path.join(SCRATCH_DIR, "equipment_5slots_report.json"), "w", encoding="utf-8") as f:
    json.dump(report, f, indent=2, ensure_ascii=False)
print("ALL_BLENDER_PREP_DONE ->", fit_img)
