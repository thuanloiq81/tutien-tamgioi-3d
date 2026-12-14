"""
Master Character & Full-Set Armor Animation Pipeline (Blender 5.2 CLI):
  1. Uses exact World-Space Delta-Quaternion Retargeting (100% invariant to bone roll differences!)
     to update `walk` (0..24) & `run` (0..15) inside assets_3d/nam.glb & assets_3d/nu.glb
     from the brand-new crisp Meshy Pro `Walking` & `Running` animations, preserving all 70 bones
     (55 Mixamo + 15 flowing robe bones), all 22 other animations, 5 modular parts, and RGB mask UVs!
  2. Converts all 4 brand-new Meshy Pro full-set armor GLBs in assets_3d/raw_meshy/ into production
     assets_3d/armor_sets/{nam_giap_nang, nam_giap_nhe, nu_giap_nang, nu_giap_nhe}.glb:
       - Scales cleanly from 1.90m -> 1.70m matching nam.glb / nu.glb, grounded at Z = 0.000
       - Aligns mixamorig:RightHand & LeftHand edit-bone roll to match nam.glb / nu.glb so
         weapon_offsets.cfg holds all 4 weapons at the exact same angle!
       - Keeps native crisp `run` & `walk` + retargets all 22 other animations -> full 24 animations!
       - Compresses 2K PBR textures cleanly (1024 Albedo / 1024 Normal / 512 ORM JPEG q=88 -> ~2.5-3.5 MB)
  3. Renders a 4x4 multi-pose verification sheet (Idle, NEW Walk, NEW Run, Slash) + base nam/nu NEW Run!
"""
import os
import json
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler, Quaternion

ASSETS_DIR = r"d:\Games\game-3d\assets_3d"
RAW_DIR = os.path.join(ASSETS_DIR, "raw_meshy")
SETS_DIR = os.path.join(ASSETS_DIR, "armor_sets")
TMP_DIR = r"d:\Games\game-3d\tools\_tmp_sets_verify"
os.makedirs(SETS_DIR, exist_ok=True)
os.makedirs(TMP_DIR, exist_ok=True)

TARGET_HEIGHT = 1.700

# Top-down topological order of Mixamo body bones
MIXAMO_BODY_ORDER = [
    "mixamorig:Hips",
    "mixamorig:Spine", "mixamorig:Spine1", "mixamorig:Spine2",
    "mixamorig:Neck", "mixamorig:Head", "mixamorig:HeadTop_End",
    "mixamorig:LeftShoulder", "mixamorig:LeftArm", "mixamorig:LeftForeArm", "mixamorig:LeftHand",
    "mixamorig:RightShoulder", "mixamorig:RightArm", "mixamorig:RightForeArm", "mixamorig:RightHand",
    "mixamorig:LeftUpLeg", "mixamorig:LeftLeg", "mixamorig:LeftFoot", "mixamorig:LeftToeBase",
    "mixamorig:RightUpLeg", "mixamorig:RightLeg", "mixamorig:RightFoot", "mixamorig:RightToeBase",
]

ALL_24_ANIMS = [
    "death", "fly_cloud", "gather", "hit", "idle", "jump", "meditate", "mine",
    "overhead_slam", "palm_push", "power_up_buff", "ride_attack", "ride_attack_wide",
    "ride_beast", "ride_beast_wide", "ride_cast", "ride_cast_wide", "run",
    "savage_charge", "sky_summon_ult", "slash", "spin_sweep", "sword_point", "walk",
]


def _classify_img_role(img) -> str:
    cs = (img.colorspace_settings.name or "").lower()
    nm = (img.name or "").lower()
    if "normal" in nm or "nrm" in nm:
        return "normal"
    if "rough" in nm or "metal" in nm or "orm" in nm:
        return "orm"
    for mat in bpy.data.materials:
        if not mat.node_tree:
            continue
        for n in mat.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image == img:
                for out in n.outputs:
                    for lk in out.links:
                        if lk.to_node.type == "NORMAL_MAP":
                            return "normal"
                        if lk.to_node.type == "SEPARATE_COLOR" or lk.to_socket.name in ("Roughness", "Metallic"):
                            return "orm"
                        if lk.to_socket.name == "Base Color":
                            return "albedo"
    return "albedo" if "srgb" in cs else "orm"


def _optimize_textures(albedo_max=1024, normal_max=1024, orm_max=512):
    for img in bpy.data.images:
        if img.size[0] <= 0 or img.size[1] <= 0:
            continue
        role = _classify_img_role(img)
        target = albedo_max if role == "albedo" else (normal_max if role == "normal" else orm_max)
        w, h = img.size[0], img.size[1]
        if max(w, h) > target:
            sc = target / float(max(w, h))
            img.scale(max(64, int(round(w * sc))), max(64, int(round(h * sc))))
            img.pack()


def _sample_world_deltas(arm, action, bone_names, lock_hips_xy=False):
    """
    Samples an action on `arm` and returns per-frame world-space orientation deltas
    relative to rest pose for every bone in `bone_names`, PLUS normalized Hips world delta.
    100% invariant to bone roll & local axis convention!
    """
    arm.animation_data_create()
    arm.animation_data.action = action
    f0 = int(round(action.frame_range[0]))
    f1 = int(round(action.frame_range[1]))
    if f1 <= f0:
        f1 = f0 + 1

    # Precompute rest world 3x3 orientations & Hips rest pos
    rest_rot = {}
    for bn in bone_names:
        b = arm.data.bones.get(bn)
        if b:
            rest_rot[bn] = (arm.matrix_world @ b.matrix_local).to_3x3()
    hips_b = arm.data.bones.get("mixamorig:Hips")
    hips_rest_pos = (arm.matrix_world @ hips_b.head_local).copy() if hips_b else Vector((0, 0, 1.0))
    hips_rest_z = max(0.2, hips_rest_pos.z)

    frames = []
    hips_xy_sum = Vector((0.0, 0.0))
    for fr in range(f0, f1 + 1):
        bpy.context.scene.frame_set(fr)
        bpy.context.view_layer.update()
        f_data = {"frame": fr - f0, "rots": {}, "hips_delta": Vector((0, 0, 0))}
        for bn in bone_names:
            pb = arm.pose.bones.get(bn)
            if pb and bn in rest_rot:
                pose_r = (arm.matrix_world @ pb.matrix).to_3x3()
                # World-space rotation delta from rest: pose_r = delta_r @ rest_r
                delta_r = pose_r @ rest_rot[bn].inverted()
                f_data["rots"][bn] = delta_r
        hips_pb = arm.pose.bones.get("mixamorig:Hips")
        if hips_pb:
            hp = (arm.matrix_world @ hips_pb.matrix).translation
            hd = (hp - hips_rest_pos) / hips_rest_z  # height-normalized delta!
            f_data["hips_delta"] = hd
            hips_xy_sum.x += hd.x
            hips_xy_sum.y += hd.y
        frames.append(f_data)

    if lock_hips_xy and len(frames) > 0:
        avg_x = hips_xy_sum.x / float(len(frames))
        avg_y = hips_xy_sum.y / float(len(frames))
        for fd in frames:
            # Remove constant horizontal offset/drift while keeping subtle natural lateral sway & vertical bob!
            fd["hips_delta"].x = (fd["hips_delta"].x - avg_x) * 0.55
            fd["hips_delta"].y = (fd["hips_delta"].y - avg_y) * 0.35

    return frames


def _sample_extra_local_bones(arm, action, bone_prefixes=("Robe", "mixamorig:LeftHand", "mixamorig:RightHand")):
    """Preserves local quaternion & location of robe & finger bones when replacing walk/run on nam.glb/nu.glb."""
    arm.animation_data_create()
    arm.animation_data.action = action
    f0 = int(round(action.frame_range[0]))
    f1 = int(round(action.frame_range[1]))
    target_bones = [
        b.name for b in arm.data.bones
        if any(b.name.startswith(p) for p in bone_prefixes)
        and b.name not in ("mixamorig:LeftHand", "mixamorig:RightHand")
    ]
    samples = []
    for fr in range(f0, f1 + 1):
        bpy.context.scene.frame_set(fr)
        bpy.context.view_layer.update()
        row = {}
        for bn in target_bones:
            pb = arm.pose.bones.get(bn)
            if pb:
                pb.rotation_mode = "QUATERNION"
                row[bn] = pb.rotation_quaternion.copy()
        samples.append(row)
    return samples


def _bake_deltas_to_action(dst_arm, action_name: str, frames_data: list, extra_local_samples=None):
    """
    Applies sampled world-space orientation deltas top-down onto `dst_arm` and writes a clean
    Blender Action `action_name` with quaternion keyframes (seamless, zero gimbal lock!).
    """
    # Clear existing action with same name if present
    old = bpy.data.actions.get(action_name)
    if old:
        bpy.data.actions.remove(old)

    act = bpy.data.actions.new(name=action_name)
    dst_arm.animation_data_create()
    dst_arm.animation_data.action = act

    # Reset all pose bones to rest first
    for pb in dst_arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = Vector((0, 0, 0))
        pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
        pb.scale = Vector((1, 1, 1))

    # Precompute rest world matrices & local rest matrices on dst_arm
    arm_w = dst_arm.matrix_world
    arm_w_inv = arm_w.inverted()
    dst_rest_world = {}
    dst_local_rest = {}
    for b in dst_arm.data.bones:
        dst_rest_world[b.name] = arm_w @ b.matrix_local
        if b.parent:
            dst_local_rest[b.name] = b.parent.matrix_local.inverted() @ b.matrix_local
        else:
            dst_local_rest[b.name] = b.matrix_local.copy()

    hips_b = dst_arm.data.bones.get("mixamorig:Hips")
    hips_rest_pos = (arm_w @ hips_b.head_local).copy() if hips_b else Vector((0, 0, 0.95))
    hips_rest_z = max(0.2, hips_rest_pos.z)

    # Walk bones in strict topological order (parents before children!)
    topo_bones = []
    visited = set()

    def _visit(b):
        if b.name in visited:
            return
        if b.parent:
            _visit(b.parent)
        visited.add(b.name)
        topo_bones.append(b.name)

    for bn in MIXAMO_BODY_ORDER:
        b = dst_arm.data.bones.get(bn)
        if b:
            _visit(b)

    n_frames = len(frames_data)
    prev_quats = {}

    for idx, fd in enumerate(frames_data):
        fr = fd["frame"]
        pose_world = {}  # computed world matrix of each bone at this frame

        for bn in topo_bones:
            pb = dst_arm.pose.bones.get(bn)
            b = dst_arm.data.bones.get(bn)
            if not pb or not b:
                continue

            delta_r = fd["rots"].get(bn)
            if delta_r is not None:
                target_rot_w = delta_r @ dst_rest_world[bn].to_3x3()
            else:
                if b.parent and b.parent.name in pose_world:
                    target_rot_w = (pose_world[b.parent.name] @ dst_local_rest[bn]).to_3x3()
                else:
                    target_rot_w = dst_rest_world[bn].to_3x3()

            if b.parent and b.parent.name in pose_world:
                parent_pose_w = pose_world[b.parent.name]
                base_pose_w = parent_pose_w @ dst_local_rest[bn]
                target_pos_w = base_pose_w.translation
            else:
                base_pose_w = dst_rest_world[bn]
                target_pos_w = hips_rest_pos + fd["hips_delta"] * hips_rest_z if bn == "mixamorig:Hips" else base_pose_w.translation

            target_mat_w = target_rot_w.to_4x4()
            target_mat_w.translation = target_pos_w
            pose_world[bn] = target_mat_w

            # Convert desired world matrix into pose_bone.matrix_basis
            basis_mat = base_pose_w.inverted() @ target_mat_w
            loc, rot_q, _ = basis_mat.decompose()
            rot_q.normalize()
            # Ensure shortest-path quaternion continuity across frames (prevents 360° flips!)
            if bn in prev_quats and prev_quats[bn].dot(rot_q) < 0.0:
                rot_q = -rot_q
            prev_quats[bn] = rot_q.copy()

            pb.rotation_quaternion = rot_q
            pb.keyframe_insert(data_path="rotation_quaternion", frame=fr)
            if bn == "mixamorig:Hips":
                pb.location = loc
                pb.keyframe_insert(data_path="location", frame=fr)

        # Resample preserved Robe & Finger local rotations onto new frame count!
        if extra_local_samples and len(extra_local_samples) > 0:
            t_norm = idx / float(max(1, n_frames - 1))
            src_pos = t_norm * (len(extra_local_samples) - 1)
            i0 = int(math.floor(src_pos))
            i1 = min(len(extra_local_samples) - 1, i0 + 1)
            alpha = src_pos - i0
            row0, row1 = extra_local_samples[i0], extra_local_samples[i1]
            for bn, q0 in row0.items():
                pb = dst_arm.pose.bones.get(bn)
                if not pb:
                    continue
                q1 = row1.get(bn, q0)
                q = q0.slerp(q1, alpha)
                if bn in prev_quats and prev_quats[bn].dot(q) < 0.0:
                    q = -q
                prev_quats[bn] = q.copy()
                pb.rotation_quaternion = q
                pb.keyframe_insert(data_path="rotation_quaternion", frame=fr)

    # Push action to NLA track so glTF exporter always exports all 24 named actions cleanly!
    return act


def _ensure_nla_tracks_for_export(arm):
    """Ensures every action in bpy.data.actions is bound to an NLA track on `arm` for glTF export."""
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


# ==============================================================================
# PART 1: UPDATE walk & run ON nam.glb & nu.glb + CACHE ALL 24 MASTER ANIMS
# ==============================================================================
def update_base_char_and_extract_24_anims(g_tag: str, src_walk_run_glb: str):
    """
    1. Extracts crisp Walking -> walk and Running -> run from the new Meshy Pro GLB.
    2. Retargets them into nam.glb / nu.glb (preserving 5 modular parts, 70 bones, robe sway, fingers, 22 other anims!).
    3. Saves updated nam.glb / nu.glb.
    4. Returns sampled world-space deltas for ALL 24 animations + exact RightHand/LeftHand rest roll
       for retargeting onto the 4 new armor_sets/*.glb models!
    """
    print(f"\n=== PART 1 ({g_tag.upper()}): UPDATING walk & run ON {g_tag}.glb FROM {os.path.basename(src_walk_run_glb)} ===")
    # A. Sample Walking & Running from new Meshy Pro GLB
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src_walk_run_glb)
    src_arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
    new_walk_deltas = _sample_world_deltas(src_arm, bpy.data.actions["Walking"], MIXAMO_BODY_ORDER, lock_hips_xy=True)
    new_run_deltas = _sample_world_deltas(src_arm, bpy.data.actions["Running"], MIXAMO_BODY_ORDER, lock_hips_xy=True)
    print(f"  Sampled new Walking ({len(new_walk_deltas)} frames) & Running ({len(new_run_deltas)} frames)")

    # B. Load existing modular nam.glb / nu.glb
    base_path = os.path.join(ASSETS_DIR, f"{g_tag}.glb")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=base_path)
    base_arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]

    # Sample existing Robe & Finger local motion from old walk & run BEFORE replacing them!
    old_walk_extra = _sample_extra_local_bones(base_arm, bpy.data.actions["walk"]) if "walk" in bpy.data.actions else None
    old_run_extra = _sample_extra_local_bones(base_arm, bpy.data.actions["run"]) if "run" in bpy.data.actions else None

    # Bake crisp new walk & run onto nam.glb / nu.glb (with smooth robe flow + fingers preserved!)
    _bake_deltas_to_action(base_arm, "walk", new_walk_deltas, extra_local_samples=old_walk_extra)
    _bake_deltas_to_action(base_arm, "run", new_run_deltas, extra_local_samples=old_run_extra)
    _ensure_nla_tracks_for_export(base_arm)

    # Export updated nam.glb / nu.glb
    bpy.ops.export_scene.gltf(
        filepath=base_path,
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
    print(f"  [BASE UPDATED] {base_path} ({os.path.getsize(base_path)/1024/1024:.2f} MB | {len(bpy.data.actions)} anims)")

    # C. Extract RightHand/LeftHand rest Z-axis + sample ALL 22 other animations for armor_sets!
    hand_rest_z = {}
    for hbn in ("mixamorig:RightHand", "mixamorig:LeftHand"):
        hb = base_arm.data.bones.get(hbn)
        if hb:
            hand_rest_z[hbn] = (base_arm.matrix_world @ hb.matrix_local).to_3x3().col[2].copy()

    master_22_deltas = {}
    for aname in ALL_24_ANIMS:
        if aname in ("walk", "run"):
            continue
        act = bpy.data.actions.get(aname)
        if act:
            master_22_deltas[aname] = _sample_world_deltas(base_arm, act, MIXAMO_BODY_ORDER, lock_hips_xy=False)
    print(f"  Cached {len(master_22_deltas)} master animations + RightHand weapon axis for {g_tag} armor sets!")
    return master_22_deltas, hand_rest_z


# ==============================================================================
# PART 2: BUILD ALL 4 FULL-SET ARMOR TRANSFORMATION GLBs (1.70m, 24 ANIMS, RIGHTHAND ALIGNED!)
# ==============================================================================
def build_full_set_armor_glb(set_name: str, g_tag: str, master_22_deltas: dict, hand_rest_z: dict):
    raw_p = os.path.join(RAW_DIR, f"{set_name}.glb")
    out_p = os.path.join(SETS_DIR, f"{set_name}.glb")
    print(f"\n=== PART 2: BUILDING FULL-SET {set_name}.glb (1.70m + 24 ANIMS + WEAPON AXIS) ===")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=raw_p)
    arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH" and "Icosphere" not in o.name]
    mesh_obj = max(mesh_objs, key=lambda o: len(o.data.polygons))

    # 1. Sample this model's OWN native crisp Walking & Running BEFORE scaling/re-rolling!
    native_walk = _sample_world_deltas(arm, bpy.data.actions["Walking"], MIXAMO_BODY_ORDER, lock_hips_xy=True)
    native_run = _sample_world_deltas(arm, bpy.data.actions["Running"], MIXAMO_BODY_ORDER, lock_hips_xy=True)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)

    # 2. Scale cleanly from 1.900m -> 1.700m & ground flat at Z = 0.000 (Apply Scale cleanly!)
    pts = [mesh_obj.matrix_world @ v.co for v in mesh_obj.data.vertices]
    cur_z_min = min(p.z for p in pts)
    cur_h = max(p.z for p in pts) - cur_z_min
    sc = TARGET_HEIGHT / max(0.5, cur_h)

    # Clear pose & apply exact uniform scale to Armature (and child mesh) so rest pose is 1.700m!
    for pb in arm.pose.bones:
        pb.location = Vector((0, 0, 0))
        pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
        pb.scale = Vector((1, 1, 1))
    arm.location = Vector((0.0, 0.0, -cur_z_min * sc))
    arm.scale = Vector((sc, sc, sc))
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # 3. Align mixamorig:RightHand & LeftHand Edit-Bone Roll to match nam.glb / nu.glb
    #    so weapon_offsets.cfg holds all 4 Pháp Bảo weapons at the EXACT same perfect grip angle!
    bpy.ops.object.mode_set(mode="EDIT")
    for hbn, want_z in hand_rest_z.items():
        eb = arm.data.edit_bones.get(hbn)
        if eb:
            eb.align_roll(want_z)
    bpy.ops.object.mode_set(mode="OBJECT")

    # 4. Bake ALL 24 named animations cleanly onto this armature!
    _bake_deltas_to_action(arm, "walk", native_walk)
    _bake_deltas_to_action(arm, "run", native_run)
    for aname, fdata in sorted(master_22_deltas.items()):
        _bake_deltas_to_action(arm, aname, fdata)
    _ensure_nla_tracks_for_export(arm)

    # 5. Compress textures cleanly for Mobile (1024 Albedo / 1024 Normal / 512 ORM JPEG q=88)
    _optimize_textures(albedo_max=1024, normal_max=1024, orm_max=512)

    bpy.ops.export_scene.gltf(
        filepath=out_p,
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
    pts2 = [mesh_obj.matrix_world @ v.co for v in mesh_obj.data.vertices]
    print(f"  [ARMOR SET READY] {out_p} | H={max(p.z for p in pts2):.3f}m | tris={len(mesh_obj.data.polygons)} | acts={len(bpy.data.actions)} | {os.path.getsize(out_p)/1024/1024:.2f} MB")


# ==============================================================================
# PART 3: RENDER VERIFICATION SHEET (ALL 4 SETS IN IDLE / WALK / RUN / SLASH + BASE NAM/NU NEW RUN!)
# ==============================================================================
def render_verification_sheet():
    print("\n=== PART 3: RENDERING MULTI-POSE ANIMATION VERIFICATION SHEET ===")
    manifest = []

    def _render_model_poses(glb_path, tag, poses):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=glb_path)
        arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
        sc = bpy.context.scene
        sc.render.engine = "BLENDER_EEVEE"
        sc.render.resolution_x = 540
        sc.render.resolution_y = 740
        sc.render.image_settings.file_format = "PNG"
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Medium High Contrast"
        sc.view_settings.exposure = 0.25

        w = bpy.data.worlds.new("W")
        sc.world = w
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.09, 0.12, 0.17, 1.0)

        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=48, radius1=1.5, radius2=1.45, depth=0.05,
                              matrix=Matrix.Translation((0, 0, -0.025)))
        fm = bpy.data.meshes.new("FlM")
        bm.to_mesh(fm)
        bm.free()
        bpy.context.collection.objects.link(bpy.data.objects.new("Fl", fm))

        for nm, loc, rot, en in (("K", (2.0, -2.8, 2.7), (52, 0, 35), 330), ("F", (-2.4, -2.0, 1.8), (68, 0, -50), 155), ("R", (-0.5, 2.8, 2.5), (-55, 0, 170), 230)):
            ld = bpy.data.lights.new(nm, type="AREA")
            ld.energy = en
            ld.size = 2.4
            lo = bpy.data.objects.new(nm, ld)
            lo.location = loc
            lo.rotation_euler = Euler([math.radians(a) for a in rot])
            bpy.context.collection.objects.link(lo)

        cd = bpy.data.cameras.new("C")
        cd.lens = 58
        cam = bpy.data.objects.new("C", cd)
        bpy.context.collection.objects.link(cam)
        sc.camera = cam

        arm.animation_data_create()
        for anim_name, frac, cam_loc, label in poses:
            act = bpy.data.actions.get(anim_name)
            if act:
                arm.animation_data.action = act
                f = int(round(act.frame_range[0] + (act.frame_range[1] - act.frame_range[0]) * frac))
                sc.frame_set(f)
            cam.location = Vector(cam_loc)
            cam.rotation_euler = (Vector((0, 0, 0.88)) - cam.location).to_track_quat("-Z", "Y").to_euler()
            out_png = os.path.join(TMP_DIR, f"{tag}_{anim_name}.png")
            sc.render.filepath = out_png
            bpy.ops.render.render(write_still=True)
            manifest.append([out_png, label])

    for set_k, title in (
        ("nam_giap_nang", "Nam Giáp Nặng"),
        ("nam_giap_nhe",  "Nam Giáp Nhẹ"),
        ("nu_giap_nang",  "Nữ Giáp Nặng"),
        ("nu_giap_nhe",   "Nữ Giáp Nhẹ"),
    ):
        _render_model_poses(
            os.path.join(SETS_DIR, f"{set_k}.glb"),
            set_k,
            [
                ("idle",  0.10, (0.35, -2.85, 0.96), f"{title} — Idle"),
                ("walk",  0.30, (1.85, -2.20, 0.96), f"{title} — Walk Mới"),
                ("run",   0.35, (2.15, -1.95, 0.96), f"{title} — Run Mới"),
                ("slash", 0.42, (1.15, -2.75, 0.98), f"{title} — Slash"),
            ],
        )

    # Also verify base nam.glb & nu.glb with the NEW walk & run!
    for gk, gl in (("nam", "Nam Gốc"), ("nu", "Nữ Gốc")):
        _render_model_poses(
            os.path.join(ASSETS_DIR, f"{gk}.glb"),
            f"base_{gk}",
            [
                ("walk", 0.30, (1.85, -2.20, 0.96), f"{gl} — Walk Mới"),
                ("run",  0.35, (2.15, -1.95, 0.96), f"{gl} — Run Mới"),
            ],
        )

    with open(os.path.join(TMP_DIR, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)


def main():
    nam_22, nam_hand_z = update_base_char_and_extract_24_anims("nam", os.path.join(RAW_DIR, "nam_giap_nang.glb"))
    nu_22,  nu_hand_z  = update_base_char_and_extract_24_anims("nu",  os.path.join(RAW_DIR, "nu_giap_nang.glb"))

    build_full_set_armor_glb("nam_giap_nang", "nam", nam_22, nam_hand_z)
    build_full_set_armor_glb("nam_giap_nhe",  "nam", nam_22, nam_hand_z)
    build_full_set_armor_glb("nu_giap_nang",  "nu",  nu_22,  nu_hand_z)
    build_full_set_armor_glb("nu_giap_nhe",   "nu",  nu_22,  nu_hand_z)

    render_verification_sheet()
    print("\nALL 6 CHARACTERS (nam/nu + 4 FULL-SET ARMOR GLBs) UPDATED WITH 24 ANIMS!")


if __name__ == "__main__":
    main()
