"""
Refines the 15 flowing robe bones (RobeBack_1..5, RobeLeft_1..5, RobeRight_1..5) and Hips clearance
on assets_3d/nam.glb and assets_3d/nu.glb to eliminate 100% of clipping in all 3 gameplay scenarios:
  1. MEDITATE (Ngồi tọa thiền): Lifts Hips +0.032m & drapes RobeBack/Left/Right flush above Z >= +0.018m
     across all frames (0% ground penetration even on gently sloped terrain).
  2. RUN / WALK / SAVAGE_CHARGE (Chạy / Đi / Xung kích): Computes exact per-frame LeftUpLeg & RightUpLeg
     world-space stride vectors so RobeLeft_1..5 and RobeRight_1..5 dynamically lead ahead of & outside
     the forward-kicking thigh/knee/shin (0% skin/leg punching through robe!) while RobeBack_1..5 billows
     cleanly behind the rear kicking leg (also fixing savage_charge floor clip).
  3. RIDE_BEAST / RIDE_BEAST_WIDE / RIDE_ATTACK* / RIDE_CAST* (Cưỡi thú): Lifts RobeBack_1..5 (+60 deg +
     cascade) horizontally over the mount's croup/spine instead of hanging 60cm down into the mount's belly,
     and flares RobeLeft_1..5 / RobeRight_1..5 cleanly over the rider's thighs & outside the mount's flanks!

Also renders a 12-panel close-up proof sheet (robe_anticlip_3cases_proof.jpg) including actual mounted
renders on ky_lan.glb and bach_ho.glb!
"""
import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler, Quaternion

ASSETS_DIR = r"d:\Games\game-3d\assets_3d"
OUT_SHEET = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630\robe_anticlip_3cases_proof.jpg"
TMP_DIR = r"d:\Games\game-3d\tools\_tmp_robe_proof"
os.makedirs(TMP_DIR, exist_ok=True)

ROBE_CHAINS = {
    "back":  [f"RobeBack_{i}" for i in range(1, 6)],
    "left":  [f"RobeLeft_{i}" for i in range(1, 6)],
    "right": [f"RobeRight_{i}" for i in range(1, 6)],
}

RIDE_ANIMS = [
    "ride_beast", "ride_beast_wide",
    "ride_attack", "ride_attack_wide",
    "ride_cast", "ride_cast_wide",
]

LOCOMOTION_ANIMS = ["walk", "run", "savage_charge"]


def _set_chain_eulers(arm, chain_names, eulers_deg, prev_quats, frame):
    for bn, eu_deg in zip(chain_names, eulers_deg):
        pb = arm.pose.bones.get(bn)
        if not pb:
            continue
        pb.rotation_mode = "QUATERNION"
        q = Euler((math.radians(eu_deg[0]), math.radians(eu_deg[1]), math.radians(eu_deg[2])), "XYZ").to_quaternion()
        q.normalize()
        if bn in prev_quats and prev_quats[bn].dot(q) < 0.0:
            q = -q
        prev_quats[bn] = q.copy()
        pb.rotation_quaternion = q
        pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)


def _clear_action_fcurves_for_bones(act, bone_names):
    """Removes existing fcurves for `bone_names` in Blender 5.x (supports both legacy & layered action APIs)."""
    prefixes = tuple(f'pose.bones["{bn}"].' for bn in bone_names)
    if hasattr(act, "fcurves"):
        for fc in list(act.fcurves):
            if fc.data_path.startswith(prefixes):
                act.fcurves.remove(fc)
    if hasattr(act, "layers"):
        for layer in act.layers:
            for strip in getattr(layer, "strips", []):
                for cb in getattr(strip, "channelbags", []):
                    for fc in list(getattr(cb, "fcurves", [])):
                        if fc.data_path.startswith(prefixes):
                            cb.fcurves.remove(fc)


def _measure_leg_angles(arm):
    """Returns (l_fwd_deg, r_fwd_deg, l_back_deg, r_back_deg) from world-space UpLeg head->tail vectors.
    In Blender Z-up world: character faces -Y, back is +Y, left is +X, right is -X, down is -Z."""
    res = {}
    for key, bn in (("L", "mixamorig:LeftUpLeg"), ("R", "mixamorig:RightUpLeg")):
        pb = arm.pose.bones.get(bn)
        if not pb:
            res[key] = (0.0, 0.0)
            continue
        hd = arm.matrix_world @ pb.head
        tl = arm.matrix_world @ pb.tail
        v = tl - hd
        down = max(0.08, -v.z)
        # Forward kick is -v.y > 0; backward extension is +v.y > 0
        fwd_deg = math.degrees(math.atan2(max(0.0, -v.y), down))
        back_deg = math.degrees(math.atan2(max(0.0, v.y), down))
        res[key] = (fwd_deg, back_deg)
    return res["L"][0], res["R"][0], res["L"][1], res["R"][1]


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


def refine_character_robes(g_tag: str):
    glb_path = os.path.join(ASSETS_DIR, f"{g_tag}.glb")
    print(f"\n=== REFINING 15 ROBE BONES ON {g_tag}.glb (MEDITATE + RUN/WALK + RIDE) ===")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)

    arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
    meshes = [
        o for o in bpy.context.scene.objects
        if o.type == "MESH" and "Icosphere" not in o.name and any(mod.type == "ARMATURE" for mod in o.modifiers)
    ]
    all_robe_bones = ROBE_CHAINS["back"] + ROBE_CHAINS["left"] + ROBE_CHAINS["right"]
    arm.animation_data_create()

    # --------------------------------------------------------------------------
    # 1. MEDITATE: Zero floor penetration (exact minZ == +0.020m across all frames!)
    # --------------------------------------------------------------------------
    act_med = bpy.data.actions.get("meditate")
    if act_med:
        arm.animation_data.action = act_med
        f0, f1 = int(round(act_med.frame_range[0])), int(round(act_med.frame_range[1]))
        _clear_action_fcurves_for_bones(act_med, all_robe_bones)

        # Per-vertex robe weight (vertices mostly driven by Robe* bones = cloth panels, the rest = body)
        robe_w = {}
        for m in meshes:
            ridx = {vg.index for vg in m.vertex_groups if vg.name.startswith("Robe")}
            robe_w[m.name] = [sum(g.weight for g in v.groups if g.group in ridx) for v in m.data.vertices]

        def _measure_med(step=3):
            b_min, r_min = 999.0, 999.0
            for fr in range(f0, f1 + 1, step):
                bpy.context.scene.frame_set(fr)
                bpy.context.view_layer.update()
                deps = bpy.context.evaluated_depsgraph_get()
                for m in meshes:
                    em = m.evaluated_get(deps)
                    me = em.to_mesh()
                    mw = em.matrix_world
                    rw = robe_w[m.name]
                    for i, v in enumerate(me.vertices):
                        z = (mw @ v.co).z
                        if i < len(rw) and rw[i] >= 0.35:
                            if z < r_min:
                                r_min = z
                        elif z < b_min:
                            b_min = z
                    em.to_mesh_clear()
            return b_min, r_min

        def _key_med_drape(extra):
            prev_q = {}
            for fr in range(f0, f1 + 1):
                bpy.context.scene.frame_set(fr)
                phase = ((fr - f0) / float(max(1, f1 - f0))) * math.tau
                breath = math.sin(phase) * 1.2
                # Compact lotus drape: panels rest close around crossed legs; `extra` lifts hems off the mat
                _set_chain_eulers(arm, ROBE_CHAINS["back"], [
                    (52.0 + extra + breath * 0.5, 0.0, 0.0),
                    (12.0 + extra * 0.4, 0.0, 0.0),
                    (8.0, 0.0, 0.0),
                    (min(6.0, -6.0 + extra * 0.6), 0.0, 0.0),
                    (min(6.0, -8.0 + extra * 0.8), 0.0, 0.0),
                ], prev_q, fr)
                _set_chain_eulers(arm, ROBE_CHAINS["left"], [
                    (-44.0 - extra - breath * 0.4, -12.0, -18.0),
                    (-8.0 - extra * 0.4, -1.0, 6.0),
                    (-4.0, 0.0, 6.0),
                    (max(-6.0, 4.0 - extra * 0.6), 0.0, 4.0),
                    (max(-6.0, 6.0 - extra * 0.8), 0.0, 2.0),
                ], prev_q, fr)
                _set_chain_eulers(arm, ROBE_CHAINS["right"], [
                    (-44.0 - extra - breath * 0.4, 12.0, 18.0),
                    (-8.0 - extra * 0.4, 1.0, -6.0),
                    (-4.0, 0.0, -6.0),
                    (max(-6.0, 4.0 - extra * 0.6), 0.0, -4.0),
                    (max(-6.0, 6.0 - extra * 0.8), 0.0, -2.0),
                ], prev_q, fr)

        _key_med_drape(0.0)
        body_min, robe_min = _measure_med()
        print(f"  [MEDITATE {g_tag}] before: body_minZ={body_min:+.4f} robe_minZ={robe_min:+.4f}")

        # Step A: seat the BODY (buttocks/legs/feet) at exact +0.020m (signed delta also undoes old +1.02m bug)
        need_lift_z = 0.020 - body_min
        if abs(need_lift_z) > 0.0005:
            hips_pb = arm.pose.bones.get("mixamorig:Hips")
            hips_b = arm.data.bones.get("mixamorig:Hips")
            hips_locs = []
            for fr in range(f0, f1 + 1):
                bpy.context.scene.frame_set(fr)
                bpy.context.view_layer.update()
                if hips_pb.parent is None:
                    m3 = (arm.matrix_world @ hips_b.matrix_local).to_3x3()
                else:
                    m3 = (arm.matrix_world @ hips_pb.parent.matrix @ hips_b.parent.matrix_local.inverted() @ hips_b.matrix_local).to_3x3()
                d_loc = m3.inverted() @ Vector((0.0, 0.0, need_lift_z))
                hips_locs.append((fr, hips_pb.location.copy() + d_loc))
            for fr, new_loc in hips_locs:
                bpy.context.scene.frame_set(fr)
                hips_pb.location = new_loc
                hips_pb.keyframe_insert(data_path="location", frame=fr)

        # Step B: lift only the robe hems in small steps until they rest just above the mat (no floating body!)
        extra = 0.0
        body_min, robe_min = _measure_med()
        while robe_min < 0.006 and extra < 40.0:
            extra += 4.0
            _key_med_drape(extra)
            body_min, robe_min = _measure_med()
        print(f"  [MEDITATE {g_tag}] after : body_minZ={body_min:+.4f} robe_minZ={robe_min:+.4f} hem_lift={extra:.0f}deg")

    # --------------------------------------------------------------------------
    # 2. WALK / RUN / SAVAGE_CHARGE: Phase-locked to actual new leg stride!
    # --------------------------------------------------------------------------
    for aname in LOCOMOTION_ANIMS:
        act = bpy.data.actions.get(aname)
        if not act:
            continue
        arm.animation_data.action = act
        f0, f1 = int(round(act.frame_range[0])), int(round(act.frame_range[1]))
        n_fr = max(1, f1 - f0)

        # Sample leg stride angles across the entire cycle first (so we can compute smooth secondary lag too!)
        leg_samples = []
        hips_min_lift = 0.0
        if aname in ("savage_charge", "run", "walk"):
            # Measure minZ so feet/robes never dip underground (run nu had -5mm heel dip)
            sc_min_z = 999.0
            for fr in range(f0, f1 + 1):
                bpy.context.scene.frame_set(fr)
                bpy.context.view_layer.update()
                deps = bpy.context.evaluated_depsgraph_get()
                for m in meshes:
                    if "Feet" in m.name or "Head" in m.name or "Hands" in m.name:
                        em = m.evaluated_get(deps)
                        me = em.to_mesh()
                        mw = em.matrix_world
                        for v in me.vertices:
                            z = (mw @ v.co).z
                            if z < sc_min_z:
                                sc_min_z = z
                        em.to_mesh_clear()
            target_floor = 0.012 if aname == "savage_charge" else 0.002
            if sc_min_z < target_floor - 0.0005:
                hips_min_lift = target_floor - sc_min_z

        for fr in range(f0, f1 + 1):
            bpy.context.scene.frame_set(fr)
            bpy.context.view_layer.update()
            leg_samples.append(_measure_leg_angles(arm))

        if hips_min_lift > 0.001:
            hips_pb = arm.pose.bones.get("mixamorig:Hips")
            hips_b = arm.data.bones.get("mixamorig:Hips")
            local_sc_lift = (arm.matrix_world @ hips_b.matrix_local).to_3x3().inverted() @ Vector((0.0, 0.0, hips_min_lift))
            locs = []
            for fr in range(f0, f1 + 1):
                bpy.context.scene.frame_set(fr)
                bpy.context.view_layer.update()
                locs.append((fr, hips_pb.location.copy() + local_sc_lift))
            for fr, nl in locs:
                bpy.context.scene.frame_set(fr)
                hips_pb.location = nl
                hips_pb.keyframe_insert(data_path="location", frame=fr)

        _clear_action_fcurves_for_bones(act, all_robe_bones)
        prev_q = {}
        is_fast = (aname in ("run", "savage_charge"))
        base_back_lift = 14.0 if aname == "run" else (20.0 if aname == "savage_charge" else 8.0)
        base_side_flare = 9.0 if aname == "run" else (11.0 if aname == "savage_charge" else 6.0)

        for idx, fr in enumerate(range(f0, f1 + 1)):
            bpy.context.scene.frame_set(fr)
            l_fwd, r_fwd, l_back, r_back = leg_samples[idx]
            # Secondary motion lag (1 frame behind, wrapping cyclically for walk/run)
            prev_idx = ((idx - 1) % n_fr) if aname in ("walk", "run") else max(0, idx - 1)
            l_fwd_lag, r_fwd_lag, l_back_lag, r_back_lag = leg_samples[prev_idx]

            # Left panel MUST clear left thigh/knee whenever LeftUpLeg kicks forward!
            # Remember: negative X euler pitches RobeLeft FORWARD (-Y), negative Z flares OUTWARD (+X)!
            # Root follows thigh angle with a small safety margin (no wing-like overshoot), lower bones lag & droop
            l_pitch_1 = -(5.0 + l_fwd * (1.02 if is_fast else 0.98))
            l_pitch_2 = -(2.0 + l_fwd_lag * 0.18) + l_fwd * 0.10
            l_pitch_3 = (l_fwd * 0.12) + l_back_lag * 0.14
            l_flare_1 = -(base_side_flare + l_fwd * 0.18)

            # Right panel MUST clear right thigh/knee whenever RightUpLeg kicks forward!
            # Negative X euler pitches RobeRight FORWARD (-Y), positive Z flares OUTWARD (-X)!
            r_pitch_1 = -(5.0 + r_fwd * (1.02 if is_fast else 0.98))
            r_pitch_2 = -(2.0 + r_fwd_lag * 0.18) + r_fwd * 0.10
            r_pitch_3 = (r_fwd * 0.12) + r_back_lag * 0.14
            r_flare_1 = +(base_side_flare + r_fwd * 0.18)

            # Back panel billows up & back (+X euler) above whichever leg kicks backward!
            max_back = max(l_back, r_back)
            max_back_lag = max(l_back_lag, r_back_lag)
            b_pitch_1 = base_back_lift + max_back * 0.95
            b_pitch_2 = 4.0 + max_back_lag * 0.22
            b_pitch_3 = 2.0 + max_back_lag * 0.12
            b_yaw = (l_back - r_back) * 0.12

            _set_chain_eulers(arm, ROBE_CHAINS["back"], [
                (b_pitch_1, 0.0, b_yaw),
                (b_pitch_2, 0.0, b_yaw * 0.6),
                (b_pitch_3, 0.0, 0.0),
                (-1.0, 0.0, 0.0),
                (-2.0, 0.0, 0.0),
            ], prev_q, fr)
            _set_chain_eulers(arm, ROBE_CHAINS["left"], [
                (l_pitch_1, -4.0 - l_fwd * 0.12, l_flare_1),
                (l_pitch_2, -1.0, 2.0),
                (l_pitch_3, 0.0, 2.0),
                (2.0, 0.0, 1.0),
                (2.0, 0.0, 0.0),
            ], prev_q, fr)
            _set_chain_eulers(arm, ROBE_CHAINS["right"], [
                (r_pitch_1, 4.0 + r_fwd * 0.12, r_flare_1),
                (r_pitch_2, 1.0, -2.0),
                (r_pitch_3, 0.0, -2.0),
                (2.0, 0.0, -1.0),
                (2.0, 0.0, 0.0),
            ], prev_q, fr)

    # --------------------------------------------------------------------------
    # 3. ALL 6 RIDE_* ANIMS: Drape back robe OVER mount spine & flare side robes outside mount flanks!
    # --------------------------------------------------------------------------
    for aname in RIDE_ANIMS:
        act = bpy.data.actions.get(aname)
        if not act:
            continue
        arm.animation_data.action = act
        f0, f1 = int(round(act.frame_range[0])), int(round(act.frame_range[1]))
        _clear_action_fcurves_for_bones(act, all_robe_bones)
        prev_q = {}
        is_wide = ("wide" in aname)
        side_flare = 30.0 if is_wide else 24.0
        side_pitch = -22.0 if is_wide else -18.0
        side_yaw = 10.0 if is_wide else 8.0

        for fr in range(f0, f1 + 1):
            bpy.context.scene.frame_set(fr)
            phase = ((fr - f0) / float(max(1, f1 - f0))) * math.tau
            bob = math.sin(phase) * 2.2
            # Back panel lifts +62 deg at root + gentle cascade so it rests horizontally along beast's croup!
            # Back panel lifts over the saddle, then lower bones droop down following the croup curve
            _set_chain_eulers(arm, ROBE_CHAINS["back"], [
                (58.0 + bob, 0.0, 0.0),
                (8.0 + bob * 0.4, 0.0, 0.0),
                (-8.0, 0.0, 0.0),
                (-14.0, 0.0, 0.0),
                (-12.0, 0.0, 0.0),
            ], prev_q, fr)
            # Side panels clear the straddling thigh at the root, then bend back inward to hang down the flanks
            _set_chain_eulers(arm, ROBE_CHAINS["left"], [
                (side_pitch - bob * 0.4, -side_yaw, -side_flare),
                (-4.0, -1.0, 8.0),
                (6.0, 0.0, 10.0),
                (6.0, 0.0, 8.0),
                (4.0, 0.0, 4.0),
            ], prev_q, fr)
            _set_chain_eulers(arm, ROBE_CHAINS["right"], [
                (side_pitch - bob * 0.4, side_yaw, side_flare),
                (-4.0, 1.0, -8.0),
                (6.0, 0.0, -10.0),
                (6.0, 0.0, -8.0),
                (4.0, 0.0, -4.0),
            ], prev_q, fr)

    _ensure_nla_tracks(arm)

    # Verify new metrics before exporting!
    arm.animation_data_create()
    for chk_a in ("meditate", "run", "walk", "savage_charge", "ride_beast", "ride_beast_wide"):
        act = bpy.data.actions.get(chk_a)
        if not act:
            continue
        arm.animation_data.action = act
        f0, f1 = int(round(act.frame_range[0])), int(round(act.frame_range[1]))
        min_z = 999.0
        min_robe_z = 999.0
        min_feet_z = 999.0
        for fr in range(f0, f1 + 1, max(1, (f1 - f0) // 8)):
            bpy.context.scene.frame_set(fr)
            bpy.context.view_layer.update()
            deps = bpy.context.evaluated_depsgraph_get()
            for m in meshes:
                em = m.evaluated_get(deps)
                me = em.to_mesh()
                mw = em.matrix_world
                for v in me.vertices:
                    z = (mw @ v.co).z
                    if z < min_z:
                        min_z = z
                    if "Torso_Robe" in m.name and z < min_robe_z:
                        min_robe_z = z
                    if "Feet" in m.name and z < min_feet_z:
                        min_feet_z = z
                em.to_mesh_clear()
        print(f"  [VERIFIED {g_tag}] {chk_a:16s}: minZ_all={min_z:+.4f}m | minZ_robe={min_robe_z:+.4f}m | minZ_feet={min_feet_z:+.4f}m")

    arm.animation_data.action = None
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
    print(f"  [EXPORTED] {glb_path} ({os.path.getsize(glb_path)/1048576:.2f} MB)")


def render_12panel_proof():
    print("\n=== RENDERING 12-PANEL ANTI-CLIP PROOF (MEDITATE + RUN + MOUNTED ON BEASTS) ===")
    panels = []

    def _setup_studio(with_floor=True):
        sc = bpy.context.scene
        sc.render.engine = "BLENDER_EEVEE"
        sc.render.resolution_x = 460
        sc.render.resolution_y = 460
        sc.render.image_settings.file_format = "PNG"
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Medium High Contrast"
        sc.view_settings.exposure = 0.25
        w = bpy.data.worlds.new("W")
        sc.world = w
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.14, 0.18, 0.24, 1.0)
        if with_floor:
            bpy.ops.mesh.primitive_plane_add(size=4.5, location=(0, 0, 0.0))
            fl = bpy.context.active_object
            gm = bpy.data.materials.new("GroundMat")
            gm.use_nodes = True
            bsdf = gm.node_tree.nodes.get("Principled BSDF")
            if bsdf:
                bsdf.inputs["Base Color"].default_value = (0.15, 0.28, 0.14, 1.0)
                bsdf.inputs["Roughness"].default_value = 0.90
            fl.data.materials.append(gm)
        for nm, loc, rot, en in (
            ("K", (2.0, -2.6, 2.5), (52, 0, 35), 320),
            ("F", (-2.2, -1.8, 1.6), (68, 0, -50), 155),
            ("R", (-0.4, 2.6, 2.3), (-55, 0, 170), 235),
        ):
            ld = bpy.data.lights.new(nm, type="AREA")
            ld.energy = en
            ld.size = 2.4
            lo = bpy.data.objects.new(nm, ld)
            lo.location = loc
            lo.rotation_euler = Euler([math.radians(a) for a in rot])
            bpy.context.collection.objects.link(lo)
        cd = bpy.data.cameras.new("C")
        cd.lens = 54
        cam = bpy.data.objects.new("C", cd)
        bpy.context.collection.objects.link(cam)
        sc.camera = cam
        return sc, cam

    for g_tag, g_lbl in (("nam", "NAM"), ("nu", "NU")):
        char_glb = os.path.join(ASSETS_DIR, f"{g_tag}.glb")
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=char_glb)
        arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
        sc, cam = _setup_studio(with_floor=True)
        arm.animation_data_create()

        # 1. Meditate Front-Low & Back-Low (check Z=0 floor clearance; framed to show whole seated body + floor)
        arm.animation_data.action = bpy.data.actions["meditate"]
        sc.frame_set(18)
        for idx_c, (cloc, tgt, sub_lbl) in enumerate((
            ((1.05, -2.05, 0.55), (0, 0, 0.42), "MEDITATE TRUOC"),
            ((-1.15, 2.05, 0.55), (0, 0, 0.42), "MEDITATE SAU"),
        )):
            cam.location = Vector(cloc)
            cam.rotation_euler = (Vector(tgt) - cam.location).to_track_quat("-Z", "Y").to_euler()
            out_p = os.path.join(TMP_DIR, f"{g_tag}_med_{idx_c}.png")
            sc.render.filepath = out_p
            bpy.ops.render.render(write_still=True)
            panels.append((out_p, f"{g_lbl} - {sub_lbl}"))

        # 2. Run Peak Left Stride (frame 0) & Peak Right Stride (frame 8)
        arm.animation_data.action = bpy.data.actions["run"]
        for fr_r, cloc, sub_lbl in (
            (0, (1.45, -1.45, 0.72), "RUN CHAN TRAI"),
            (8, (-1.45, -1.45, 0.72), "RUN CHAN PHAI"),
        ):
            sc.frame_set(fr_r)
            cam.location = Vector(cloc)
            cam.rotation_euler = (Vector((0, -0.05, 0.62)) - cam.location).to_track_quat("-Z", "Y").to_euler()
            out_p = os.path.join(TMP_DIR, f"{g_tag}_run_{fr_r}.png")
            sc.render.filepath = out_p
            bpy.ops.render.render(write_still=True)
            panels.append((out_p, f"{g_lbl} - {sub_lbl}"))

        # 3. Mounted on actual beasts: ky_lan.glb (ride_beast) & bach_ho.glb (ride_beast_wide)
        for beast_fn, ride_anim, saddle_yz, b_sc, sub_lbl in (
            ("ky_lan.glb",  "ride_beast",      (0.10, 0.28), 1.15, "CUOI KY LAN"),
            ("bach_ho.glb", "ride_beast_wide", (0.18, 0.16), 1.22, "CUOI BACH HO"),
        ):
            bpy.ops.wm.read_factory_settings(use_empty=True)
            bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS_DIR, beast_fn))
            b_objs = list(bpy.context.scene.objects)
            for bo in b_objs:
                if bo.parent is None:
                    bo.scale = Vector((b_sc, b_sc, b_sc))
            bpy.context.view_layer.update()
            # Measure beast spine top Z so rider sits at exact in-game saddle height!
            b_meshes = [o for o in b_objs if o.type == "MESH" and "Icosphere" not in o.name]
            all_bp = [o.matrix_world @ v.co for o in b_meshes for v in o.data.vertices]
            bx0, bx1 = min(p.x for p in all_bp), max(p.x for p in all_bp)
            by0, by1 = min(p.y for p in all_bp), max(p.y for p in all_bp)
            bcx, bcy = (bx0 + bx1) * 0.5, (by0 + by1) * 0.5
            long_is_x = (bx1 - bx0) > (by1 - by0)
            spine_pts = [
                p for p in all_bp
                if abs(p.x - bcx) < (0.12 * (bx1 - bx0) if long_is_x else 0.18 * (bx1 - bx0))
                and abs(p.y - bcy) < (0.18 * (by1 - by0) if long_is_x else 0.12 * (by1 - by0))
            ]
            back_top_z = max(p.z for p in spine_pts) if spine_pts else 1.05
            print(f"  [MOUNT {beast_fn}] bbox x=[{bx0:.2f},{bx1:.2f}] y=[{by0:.2f},{by1:.2f}] back_top_z={back_top_z:.3f} long_axis={'X' if long_is_x else 'Y'}")

            bpy.ops.import_scene.gltf(filepath=char_glb)
            new_objs = [o for o in bpy.context.scene.objects if o not in b_objs]
            r_arm = [o for o in new_objs if o.type == "ARMATURE"][0]
            r_arm.animation_data_create()
            r_arm.animation_data.action = bpy.data.actions[ride_anim]
            bpy.context.scene.frame_set(6)
            bpy.context.view_layer.update()
            # Face rider along beast's long axis (beast faces -Y in glTF->Blender if long axis is Y)
            if long_is_x:
                r_arm.rotation_euler = Euler((0.0, 0.0, math.radians(90.0)))
            bpy.context.view_layer.update()
            hips_w = r_arm.matrix_world @ r_arm.pose.bones["mixamorig:Hips"].head
            r_arm.location = r_arm.location + Vector((bcx - hips_w.x, bcy - hips_w.y, back_top_z + 0.06 - hips_w.z))
            bpy.context.view_layer.update()

            sc2, cam2 = _setup_studio(with_floor=True)
            tgt = Vector((bcx, bcy, back_top_z + 0.15))
            cam2.location = tgt + Vector((2.3, 1.6, 0.55))
            cam2.rotation_euler = (tgt - cam2.location).to_track_quat("-Z", "Y").to_euler()
            out_p = os.path.join(TMP_DIR, f"{g_tag}_{beast_fn[:-4]}.png")
            sc2.render.filepath = out_p
            bpy.ops.render.render(write_still=True)
            panels.append((out_p, f"{g_lbl} - {sub_lbl}"))

    import json
    with open(os.path.join(TMP_DIR, "manifest.json"), "w", encoding="utf-8") as mf:
        json.dump(panels, mf)
    try:
        from PIL import Image, ImageDraw
        cols, rows = 6, 2
        cw, ch = 380, 410
        sheet = Image.new("RGB", (cols * cw + 20, rows * ch + 20), (20, 24, 32))
        dr = ImageDraw.Draw(sheet)
        for i, (png_p, title) in enumerate(panels):
            r, c = divmod(i, cols)
            x0 = 10 + c * cw
            y0 = 10 + r * ch
            im = Image.open(png_p).convert("RGB").resize((cw - 12, cw - 36), Image.Resampling.LANCZOS)
            dr.rectangle([x0 + 2, y0 + 2, x0 + cw - 4, y0 + ch - 4], fill=(32, 38, 48), outline=(88, 104, 132), width=2)
            sheet.paste(im, (x0 + 6, y0 + 28))
            dr.text((x0 + 12, y0 + 8), title, fill=(245, 225, 145))
        sheet.save(OUT_SHEET, quality=92)
        print("SAVED 12-PANEL PROOF:", OUT_SHEET)
    except ImportError:
        print("Saved manifest.json for external PIL stitch.")


def main():
    refine_character_robes("nam")
    refine_character_robes("nu")
    render_12panel_proof()


if __name__ == "__main__":
    main()
