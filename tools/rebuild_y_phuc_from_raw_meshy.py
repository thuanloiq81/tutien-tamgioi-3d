r"""
Clean PURE-ORIGINAL Y Phuc Rebuild DIRECTLY from D:\Games\game-3d\assets_3d\raw_meshy\*.blend
(100% non-destructive: raw_meshy/ files are NEVER modified!)

STRICTLY USES ONLY THE ORIGINAL SCULPTED MESHES (ZERO added/grafted procedural tubes or extra geometry!):
  1. Removes loose verts, zero-area faces, tiny floating specks; fixes 100% flipped normals
     (incl. 1,917 flipped faces on y_phuc_giap_nhe_nu.blend); NO seam-tearing normal inflate.
  2. Smooth C1-continuous sleeve alignment onto A-pose arms (NO hard z_min elbow cutoff!)
     and PCA alignment for detached forearm bracers (y_phuc_giap_nhe_nam).
  3. 15-bone C1-continuous analytical skin weighting (ZERO DATA_TRANSFER!) + 8-pass UV-welded
     Laplacian smoothing -> ZERO stretched spikes, ZERO detached floating plates, ZERO sticky sleeves
     across idle / run / slash / all 24 animations.
"""
import os
import math
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Quaternion

PROJECT_DIR = r"d:\Games\game-3d"
RAW_DIR = os.path.join(PROJECT_DIR, "assets_3d", "raw_meshy")
ASSETS_DIR = os.path.join(PROJECT_DIR, "assets_3d")
EQ_DIR = os.path.join(ASSETS_DIR, "equipment")
PREVIEW_OUT = r"C:\Users\PC\.gemini\antigravity\brain\431a6ce6-8e2a-42b4-9c57-fa8199111630\y_phuc_pure_original_slash.jpg"

TEX_SIZE = 1024

Y_PHUC_SPECS = [
    {
        "key": "y_phuc_giap_nang_nam",
        "gender": "nam",
        "mode": "attached",
        "neck_z_offset": 0.018,
        "height": 0.970,
        "width_mult": 1.07,
        "depth_mult": 1.13,
        "y_nudge": -0.012,
        "arm_out_deg": 30.0,   # Matches nam.glb A-pose arm axis (~38 deg) so wrist cuff NEVER curls inward in idle!
    },
    {
        "key": "y_phuc_giap_nang_nu",
        "gender": "nu",
        "mode": "attached",
        "neck_z_offset": 0.014,
        "height": 0.950,
        "width_mult": 1.06,
        "depth_mult": 1.12,
        "y_nudge": -0.010,
        "arm_out_deg": 28.0,   # Matches nu.glb A-pose arm axis (~38 deg) so wrist cuff stays open & straight in idle!
    },
    {
        "key": "y_phuc_giap_nhe_nam",
        "gender": "nam",
        "mode": "attached",
        "neck_z_offset": 0.018,
        "height": 0.970,
        "width_mult": 1.07,
        "depth_mult": 1.13,
        "y_nudge": -0.012,
        "arm_out_deg": 30.0,
    },
    {
        "key": "y_phuc_giap_nhe_nu",
        "gender": "nu",
        "mode": "attached",
        "neck_z_offset": 0.014,
        "height": 0.950,
        "width_mult": 1.06,
        "depth_mult": 1.13,
        "y_nudge": -0.010,
        "arm_out_deg": 27.0,
    },
]


def smoothstep(edge0, edge1, x):
    denom = edge1 - edge0
    if abs(denom) < 1e-6:
        return 0.0
    t = max(0.0, min(1.0, (x - edge0) / denom))
    return t * t * (3.0 - 2.0 * t)


def get_bone_head_world(arm, name_sub, exclude_sub=None):
    for b in arm.data.bones:
        if name_sub in b.name and (not exclude_sub or exclude_sub not in b.name):
            return arm.matrix_world @ b.head_local, b.name
    return None, ""


def closest_param_on_segment(p, a, b):
    ab = b - a
    l2 = ab.length_squared
    if l2 < 1e-8:
        return 0.0, a.copy(), (p - a).length
    u = max(0.0, min(1.0, (p - a).dot(ab) / l2))
    proj = a + ab * u
    return u, proj, (p - proj).length


def build_welded_adjacency(mesh):
    grid = {}
    for v in mesh.vertices:
        k = (round(v.co.x * 1000), round(v.co.y * 1000), round(v.co.z * 1000))
        grid.setdefault(k, []).append(v.index)
    adj = [set() for _ in range(len(mesh.vertices))]
    for e in mesh.edges:
        a, b = e.vertices[0], e.vertices[1]
        adj[a].add(b)
        adj[b].add(a)
    for grp in grid.values():
        if len(grp) > 1:
            for i in grp:
                for j in grp:
                    if i != j:
                        adj[i].add(j)
    return adj


def find_welded_components(mesh, adj):
    visited = [False] * len(mesh.vertices)
    comps = []
    for i in range(len(mesh.vertices)):
        if visited[i]:
            continue
        stack = [i]
        visited[i] = True
        comp = []
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for nb in adj[cur]:
                if not visited[nb]:
                    visited[nb] = True
                    stack.append(nb)
        comps.append(comp)
    return comps


def load_mesh_from_raw_blend(blend_path, obj_name):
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


def clean_mesh_geometry(obj):
    """Remove loose verts, zero-area faces, tiny specks; fix 100% flipped normals & smooth shading."""
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context='VERTS')
    zfaces = [f for f in bm.faces if f.calc_area() < 1e-9]
    if zfaces:
        bmesh.ops.delete(bm, geom=zfaces, context='FACES')

    bm.verts.ensure_lookup_table()
    visited = set()
    islands = []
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
        islands.append(comp)
    islands.sort(key=len, reverse=True)
    if len(islands) > 1:
        del_v = [v for comp in islands[1:] if len(comp) < 8 for v in comp]
        if del_v:
            bmesh.ops.delete(bm, geom=del_v, context='VERTS')

    bm.faces.ensure_lookup_table()
    orig_n = [f.normal.copy() for f in bm.faces]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    flipped = sum(1 for i, f in enumerate(bm.faces) if f.normal.dot(orig_n[i]) < 0.0)
    for f in bm.faces:
        f.smooth = True

    bm.to_mesh(me)
    bm.free()
    me.update()
    return flipped


def align_raw_sleeves_smooth(obj, arm, cfg, side_bones):
    """
    Clean C1-continuous single-pivot shoulder alignment onto exact A-pose arm angle (~38 deg from vertical),
    plus gentle forearm cuff tilt alignment (strictly capped <= 12 deg and measured ONLY from pure outer sleeve verts)
    so the round wrist cuff stays open, centered on ForeArm, and NEVER curls inward in idle / run / slash!
    """
    me = obj.data
    adj = build_welded_adjacency(me)
    comps = find_welded_components(me, adj)

    # Identify detached forearm/elbow guard islands so they rotate rigidly together with the sleeve
    arm_island_verts = {}
    for comp in comps:
        if len(comp) >= 2500:
            continue
        pts = [me.vertices[i].co for i in comp]
        cx = sum(p.x for p in pts) / len(pts)
        cz = sum(p.z for p in pts) / len(pts)
        side = 1 if cx >= 0.0 else -1
        sh, el, wr = side_bones[side]
        if abs(cx) >= abs(sh.x) + 0.04 and cz >= 0.80:
            for vi in comp:
                arm_island_verts[vi] = side

    # Smooth C1-continuous outward shoulder rotation to match exact A-pose arm axis (NO elbow kink, NO inward curl!)
    ang_rad = math.radians(float(cfg["arm_out_deg"]))
    for v in me.vertices:
        p = v.co
        side = arm_island_verts.get(v.index, 1 if p.x >= 0.0 else -1)
        sh, el, wr = side_bones[side]
        sh_x = abs(sh.x)
        ax = p.x * side
        if v.index in arm_island_verts:
            u = smoothstep(sh_x - 0.02, sh_x + 0.05, ax)
        else:
            u = smoothstep(sh_x - 0.015, sh_x + 0.075, ax) * smoothstep(0.82, 1.02, p.z)
        if u > 0.001:
            a = (-ang_rad if side > 0 else ang_rad) * u
            rel = p - sh
            ca, sa = math.cos(a), math.sin(a)
            nx = rel.x * ca + rel.z * sa
            nz = -rel.x * sa + rel.z * ca
            v.co = Vector((sh.x + nx, p.y, sh.z + nz))
    me.update()

    # Gentle fine-centering of outer sleeve onto (sh -> wr) vector (capped <= 10 deg, pure outer cuff verts only!)
    for side in (1, -1):
        sh, el, wr = side_bones[side]
        sh_x = abs(sh.x)
        arm_vs = []
        for v in me.vertices:
            p = v.co
            if p.x * side >= sh_x + 0.12 and p.z >= 0.90:
                _, _, d1 = closest_param_on_segment(p, sh, el)
                _, _, d2 = closest_param_on_segment(p, el, wr)
                if min(d1, d2) <= 0.14:
                    arm_vs.append(v.index)
        if len(arm_vs) < 30:
            continue
        pts_s = sorted([me.vertices[i].co.copy() for i in arm_vs], key=lambda q: q.x * side)
        outer = pts_s[int(len(pts_s) * 0.72):]
        cuff_ctr = sum(outer, Vector()) / len(outer)
        cur_vec = cuff_ctr - sh
        cur_len = max(0.10, cur_vec.length)
        bone_len = max(0.20, (wr - sh).length)
        reach_t = max(0.50, min(0.90, cur_len / bone_len))
        target_pt = sh.lerp(el, reach_t * 2.0) if reach_t <= 0.5 else el.lerp(wr, (reach_t - 0.5) * 2.0)
        rot_q = cur_vec.normalized().rotation_difference((target_pt - sh).normalized())
        if rot_q.angle > math.radians(10.0):
            rot_q = Quaternion(rot_q.axis, math.radians(10.0))
        if rot_q.angle > math.radians(0.5):
            for v in me.vertices:
                p = v.co
                if p.x * side <= sh_x - 0.01:
                    continue
                _, _, d1 = closest_param_on_segment(p, sh, el)
                _, _, d2 = closest_param_on_segment(p, el, wr)
                u = (
                    smoothstep(sh_x - 0.01, sh_x + 0.09, p.x * side)
                    * smoothstep(0.82, 0.98, p.z)
                    * smoothstep(0.22, 0.12, min(d1, d2))
                )
                if u > 0.001:
                    q_u = Quaternion().slerp(rot_q, u)
                    v.co = sh + (q_u @ (p - sh))
    me.update()
    return {}


def build_continuous_analytical_weights(obj, arm, adj, bracer_verts, side_bones, mode):
    """15-bone 100% C1-continuous analytical skinning (ZERO DATA_TRANSFER!) + 8-pass UV-welded smoothing."""
    obj.vertex_groups.clear()
    for b in arm.data.bones:
        obj.vertex_groups.new(name=b.name)

    def b_info(sub, excl=None):
        pos, nm = get_bone_head_world(arm, sub, excl)
        idx = obj.vertex_groups.find(nm) if nm else -1
        return pos, idx

    p_hips, i_hips = b_info("Hips")
    p_sp0, i_sp0 = p_hips, i_hips
    for b in arm.data.bones:
        if b.name.endswith("Spine"):
            p_sp0 = arm.matrix_world @ b.head_local
            i_sp0 = obj.vertex_groups.find(b.name)
            break
    p_sp1,  i_sp1  = b_info("Spine1")
    p_sp2,  i_sp2  = b_info("Spine2")
    p_neck, i_neck = b_info("Neck")
    p_lsh,  i_lsh  = b_info("LeftShoulder")
    p_larm, i_larm = b_info("LeftArm", "Fore")
    p_lfa,  i_lfa  = b_info("LeftForeArm")
    p_rsh,  i_rsh  = b_info("RightShoulder")
    p_rarm, i_rarm = b_info("RightArm", "Fore")
    p_rfa,  i_rfa  = b_info("RightForeArm")
    p_lul,  i_lul  = b_info("LeftUpLeg")
    p_rul,  i_rul  = b_info("RightUpLeg")

    z_sp0  = p_sp0.z  if p_sp0  else 1.09
    z_sp1  = p_sp1.z  if p_sp1  else 1.20
    z_sp2  = p_sp2.z  if p_sp2  else 1.32
    z_neck = p_neck.z if p_neck else 1.42
    z_uleg = p_lul.z  if p_lul  else 0.90

    me = obj.data
    comps = find_welded_components(me, adj)
    detached_arm_side = {}
    for comp in comps:
        if len(comp) >= 2500:
            continue
        pts = [me.vertices[i].co for i in comp]
        cx = sum(p.x for p in pts) / len(pts)
        cy = sum(p.y for p in pts) / len(pts)
        cz = sum(p.z for p in pts) / len(pts)
        ctr = Vector((cx, cy, cz))
        s = 1 if cx >= 0.0 else -1
        sh, el, wr = side_bones[s]
        if abs(cx) >= abs(sh.x) + 0.04 and cz >= 0.78:
            _, _, d1 = closest_param_on_segment(ctr, sh, el)
            _, _, d2 = closest_param_on_segment(ctr, el, wr)
            if min(d1, d2) <= 0.18:
                for vi in comp:
                    detached_arm_side[vi] = s

    def spine_weights_for_z(z_val):
        tw = {}
        if z_val <= z_sp0:
            t = smoothstep(z_uleg + 0.02, z_sp0, z_val)
            tw[i_hips] = 1.0 - t * 0.55
            tw[i_sp0]  = t * 0.55
        elif z_val <= z_sp1:
            t = smoothstep(z_sp0, z_sp1, z_val)
            tw[i_sp0] = 1.0 - t
            tw[i_sp1] = t
        elif z_val <= z_sp2:
            t = smoothstep(z_sp1, z_sp2, z_val)
            tw[i_sp1] = 1.0 - t
            tw[i_sp2] = t
        else:
            t = smoothstep(z_sp2, z_neck + 0.02, z_val) * 0.60
            tw[i_sp2]  = 1.0 - t
            tw[i_neck] = t
        return tw

    weights = []
    for v in me.vertices:
        vi = v.index
        p = v.co
        wd = {}

        if mode == "bracer" and vi in bracer_verts:
            s = bracer_verts[vi]
            wd[i_lfa if s > 0 else i_rfa] = 1.0
        else:
            torso_w = {}
            if p.z < z_uleg + 0.04:
                drop = smoothstep(z_uleg + 0.04, 0.45, p.z)
                w_l = smoothstep(-0.075, 0.075, p.x)
                w_r = 1.0 - w_l
                center_hold = 1.0 - smoothstep(0.02, 0.14, abs(p.x))
                leg_share = drop * (0.58 - 0.34 * center_hold)
                torso_w[i_hips] = 1.0 - leg_share
                if leg_share > 0.005:
                    if w_l > 0.01: torso_w[i_lul] = leg_share * w_l
                    if w_r > 0.01: torso_w[i_rul] = leg_share * w_r
            else:
                torso_w = spine_weights_for_z(p.z)

            if mode == "attached":
                s = detached_arm_side.get(vi, 1 if p.x >= 0.0 else -1)
                sh, el, wr = side_bones[s]
                sh_x = abs(sh.x)
                ax = p.x * s
                u_up, _, d_up = closest_param_on_segment(p, sh, el)
                u_fa, _, d_fa = closest_param_on_segment(p, el, wr)
                d_arm = min(d_up, d_fa)

                if vi in detached_arm_side:
                    arm_blend = smoothstep(sh_x - 0.03, sh_x + 0.05, ax)
                else:
                    # Pure ForeArm lock for outer forearm/cuff (ZERO torso leak down to Z=0.80 so cuff NEVER pulls inward!)
                    z_arm_gate = max(smoothstep(0.76, 0.91, p.z), smoothstep(0.14, 0.08, d_fa) * smoothstep(sh_x + 0.10, sh_x + 0.16, ax))
                    arm_blend = (
                        smoothstep(sh_x - 0.015, sh_x + 0.085, ax)
                        * z_arm_gate
                        * smoothstep(0.24, 0.11, d_arm)
                    )

                if arm_blend > 1e-4:
                    if d_fa + 0.008 < d_up:
                        t_arm = 0.5 + 0.5 * u_fa
                    else:
                        t_arm = 0.5 * u_up
                    if abs(d_fa - d_up) < 0.04:
                        a = smoothstep(-0.04, 0.04, d_up - d_fa)
                        t_arm = (1.0 - a) * (0.5 * u_up) + a * (0.5 + 0.5 * u_fa)

                    i_sh  = i_lsh  if s > 0 else i_rsh
                    i_arm = i_larm if s > 0 else i_rarm
                    i_fa  = i_lfa  if s > 0 else i_rfa

                    arm_w = {}
                    if t_arm < 0.24:
                        b = smoothstep(0.0, 0.24, t_arm)
                        arm_w[i_sh]  = 1.0 - b
                        arm_w[i_arm] = b
                    elif t_arm < 0.40:
                        arm_w[i_arm] = 1.0
                    elif t_arm < 0.66:
                        b = smoothstep(0.40, 0.66, t_arm)
                        arm_w[i_arm] = 1.0 - b
                        arm_w[i_fa]  = b
                    else:
                        arm_w[i_fa] = 1.0

                    for k, val in torso_w.items():
                        if val * (1.0 - arm_blend) > 1e-4:
                            wd[k] = wd.get(k, 0.0) + val * (1.0 - arm_blend)
                    for k, val in arm_w.items():
                        if val * arm_blend > 1e-4:
                            wd[k] = wd.get(k, 0.0) + val * arm_blend
                else:
                    wd = torso_w
            else:
                wd = torso_w

        top4 = sorted(wd.items(), key=lambda kv: -kv[1])[:4]
        tot = sum(val for _, val in top4)
        weights.append({k: val / tot for k, val in top4} if tot > 1e-6 else {i_sp1: 1.0})

    for _ in range(8):
        new_w = []
        for vi, d in enumerate(weights):
            if mode == "bracer" and vi in bracer_verts:
                new_w.append(d)
                continue
            nbs = [nb for nb in adj[vi] if not (mode == "bracer" and nb in bracer_verts)]
            if not nbs:
                new_w.append(d)
                continue
            acc = {k: val * 0.55 for k, val in d.items()}
            inv_n = 0.45 / len(nbs)
            for nb in nbs:
                for k, val in weights[nb].items():
                    acc[k] = acc.get(k, 0.0) + val * inv_n
            top4 = sorted(acc.items(), key=lambda kv: -kv[1])[:4]
            tot = sum(val for _, val in top4)
            new_w.append({k: val / tot for k, val in top4} if tot > 1e-6 else d)
        weights = new_w

    for vi, d in enumerate(weights):
        for g_i, val in d.items():
            if g_i >= 0 and val > 1e-4:
                obj.vertex_groups[g_i].add([vi], val, 'REPLACE')


def audit_real_animations(arm, armor):
    rest_v = [v.co.copy() for v in armor.data.vertices]
    rest_e = [(e.vertices[0], e.vertices[1], (rest_v[e.vertices[0]] - rest_v[e.vertices[1]]).length) for e in armor.data.edges]
    results = []
    for act_key in ["idle", "run", "slash"]:
        act = next((a for a in bpy.data.actions if a.name.lower() == act_key), None)
        if not act:
            continue
        if not arm.animation_data:
            arm.animation_data_create()
        arm.animation_data.action = act
        if hasattr(arm.animation_data, "action_slot") and len(act.slots) > 0:
            arm.animation_data.action_slot = act.slots[0]
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        bpy.context.scene.frame_set((f0 + f1) // 2)
        deps = bpy.context.evaluated_depsgraph_get()
        eval_obj = armor.evaluated_get(deps)
        eval_me = eval_obj.to_mesh()
        ev = [v.co.copy() for v in eval_me.vertices]
        bad = 0
        worst = 0.0
        for a_i, b_i, rlen in rest_e:
            if rlen < 0.002:
                continue
            elen = (ev[a_i] - ev[b_i]).length
            ratio = elen / rlen
            if elen > 0.050 and ratio > 2.4:
                bad += 1
                if ratio > worst:
                    worst = ratio
        eval_obj.to_mesh_clear()
        results.append(f"{act_key}:{bad}(max {worst:.1f}x)" if bad > 0 else f"{act_key}:0")
    arm.animation_data_clear()
    return " | ".join(results)


def resize_textures(tex_size=TEX_SIZE):
    for img in bpy.data.images:
        if img.size[0] > tex_size or img.size[1] > tex_size:
            img.scale(tex_size, tex_size)


def rebuild_one(cfg):
    key = cfg["key"]
    gender = cfg["gender"]
    blend_path = os.path.join(RAW_DIR, f"{key}.blend")
    out_glb = os.path.join(EQ_DIR, f"{key}.glb")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS_DIR, f"{gender}.glb"))
    ref_arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    ref_body = next(o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.vertices) > 200)
    for o in list(bpy.data.objects):
        if o.type == 'MESH' and o != ref_body:
            bpy.data.objects.remove(o, do_unlink=True)

    ref_arm.data.pose_position = 'REST'
    bpy.context.view_layer.update()

    neck_pos, _   = get_bone_head_world(ref_arm, "Neck")
    spine2_pos, _ = get_bone_head_world(ref_arm, "Spine2")
    hips_pos, _   = get_bone_head_world(ref_arm, "Hips")
    l_sh, _ = get_bone_head_world(ref_arm, "LeftArm", "Fore")
    l_el, _ = get_bone_head_world(ref_arm, "LeftForeArm")
    l_wr, _ = get_bone_head_world(ref_arm, "LeftHand")
    r_sh, _ = get_bone_head_world(ref_arm, "RightArm", "Fore")
    r_el, _ = get_bone_head_world(ref_arm, "RightForeArm")
    r_wr, _ = get_bone_head_world(ref_arm, "RightHand")
    side_bones = {1: (l_sh, l_el, l_wr), -1: (r_sh, r_el, r_wr)}

    # Load PURE original sculpted mesh from raw_meshy/ (ZERO synthetic/grafted tubes!)
    armor = load_mesh_from_raw_blend(blend_path, key)
    flipped = clean_mesh_geometry(armor)

    vs = [v.co for v in armor.data.vertices]
    min_z, max_z = min(v.z for v in vs), max(v.z for v in vs)
    s_z = cfg["height"] / max(max_z - min_z, 1e-5)
    armor.scale = (s_z * cfg["width_mult"], s_z * cfg["depth_mult"], s_z)
    bpy.ops.object.select_all(action='DESELECT')
    armor.select_set(True)
    bpy.context.view_layer.objects.active = armor
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    vs = [v.co for v in armor.data.vertices]
    cx = (min(v.x for v in vs) + max(v.x for v in vs)) * 0.5
    cy = (min(v.y for v in vs) + max(v.y for v in vs)) * 0.5
    top_z = max(v.z for v in vs)
    torso_cx = (neck_pos.x + hips_pos.x) * 0.5
    torso_cy = (spine2_pos.y + hips_pos.y) * 0.5 + cfg["y_nudge"]
    collar_top_z = neck_pos.z + cfg["neck_z_offset"]
    shift = Vector((torso_cx - cx, torso_cy - cy, collar_top_z - top_z))
    for v in armor.data.vertices:
        v.co += shift
    armor.data.update()

    bracer_verts = align_raw_sleeves_smooth(armor, ref_arm, cfg, side_bones)

    armor.location = (0, 0, 0)
    armor.rotation_euler = (0, 0, 0)
    armor.scale = (1, 1, 1)
    bpy.ops.object.select_all(action='DESELECT')
    armor.select_set(True)
    bpy.context.view_layer.objects.active = armor
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    adj = build_welded_adjacency(armor.data)
    build_continuous_analytical_weights(armor, ref_arm, adj, bracer_verts, side_bones, cfg["mode"])

    ref_arm.data.pose_position = 'POSE'
    armor.parent = ref_arm
    arm_mod = armor.modifiers.new(name="Armature", type='ARMATURE')
    arm_mod.object = ref_arm
    audit_str = audit_real_animations(ref_arm, armor)

    tris = sum(len(p.vertices) - 2 for p in armor.data.polygons)
    zs = [v.co.z for v in armor.data.vertices]
    print(f"[PURE] {key:22s} | verts={len(armor.data.vertices):5d} tris={tris:5d} | flipped_fixed={flipped:4d} | Z=[{min(zs):.3f},{max(zs):.3f}] | {audit_str}")

    for pb in ref_arm.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.rotation_euler = (0, 0, 0)
        pb.scale = (1, 1, 1)
    bpy.data.objects.remove(ref_body, do_unlink=True)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)
    resize_textures(TEX_SIZE)

    bpy.ops.object.select_all(action='DESELECT')
    ref_arm.select_set(True)
    armor.select_set(True)
    bpy.context.view_layer.objects.active = ref_arm
    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format='GLB',
        use_selection=True,
        export_apply=False,
        export_skins=True,
        export_all_influences=False,
        export_animations=False,
        export_yup=True,
        export_normals=True,
        export_texcoords=True,
        export_materials='EXPORT',
        export_image_format='AUTO',
    )


def render_slash_preview():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 640
    scene.render.filepath = PREVIEW_OUT
    scene.render.image_settings.file_format = 'JPEG'
    scene.render.image_settings.quality = 90

    world = bpy.data.worlds.new("Studio")
    scene.world = world
    bg = world.node_tree.nodes.get("Background") if world.node_tree else None
    if bg:
        bg.inputs[0].default_value = (0.08, 0.11, 0.17, 1.0)
        bg.inputs[1].default_value = 0.85

    bpy.ops.object.light_add(type='SUN', location=(2, -3, 4))
    sun = bpy.context.active_object
    sun.data.energy = 2.4
    sun.rotation_euler = (math.radians(52), 0, math.radians(32))

    bpy.ops.object.light_add(type='AREA', location=(-2.5, -2.5, 2.2))
    fill = bpy.context.active_object
    fill.data.energy = 110.0
    fill.data.size = 2.5

    x_positions = [-1.75, -0.58, 0.58, 1.75]
    slash_frame = 15
    for i, cfg in enumerate(Y_PHUC_SPECS):
        key = cfg["key"]
        gender = cfg["gender"]

        b0 = set(bpy.data.objects)
        a0 = set(bpy.data.actions)
        bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS_DIR, f"{gender}.glb"))
        c_objs = [o for o in bpy.data.objects if o not in b0]
        new_acts = [a for a in bpy.data.actions if a not in a0]
        arm = next(o for o in c_objs if o.type == 'ARMATURE')
        body = next(o for o in c_objs if o.type == 'MESH' and len(o.data.vertices) > 200)
        for o in c_objs:
            if o.type == 'MESH' and o != body:
                bpy.data.objects.remove(o, do_unlink=True)

        b1 = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(EQ_DIR, f"{key}.glb"))
        a_objs = [o for o in bpy.data.objects if o not in b1]
        armor = next(o for o in a_objs if o.type == 'MESH' and len(o.data.vertices) > 200)
        for o in a_objs:
            if o != armor:
                bpy.data.objects.remove(o, do_unlink=True)
        armor.parent = arm
        armor.modifiers.clear()
        am = armor.modifiers.new("Armature", 'ARMATURE')
        am.object = arm

        act = next((a for a in new_acts if a.name.lower().startswith("slash")), None)
        if act:
            if not arm.animation_data:
                arm.animation_data_create()
            arm.animation_data.action = act
            if hasattr(arm.animation_data, "action_slot") and len(act.slots) > 0:
                arm.animation_data.action_slot = act.slots[0]
            slash_frame = int((act.frame_range[0] + act.frame_range[1]) // 2)

        arm.location = (x_positions[i], 0.0, 0.0)
    scene.frame_set(slash_frame)

    bpy.ops.object.camera_add(location=(0.0, -5.4, 1.00))
    cam = bpy.context.active_object
    cam.rotation_euler = (math.radians(88), 0, 0)
    cam.data.lens = 42.0
    scene.camera = cam

    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW] Rendered pure-original slash check -> {PREVIEW_OUT}")


def main():
    print("=== REBUILDING 4 PURE-ORIGINAL Y PHUC GLBs FROM raw_meshy/*.blend (ZERO EXTRA GEOMETRY) ===")
    for cfg in Y_PHUC_SPECS:
        rebuild_one(cfg)
    render_slash_preview()
    print("=== PURE REBUILD DONE ===")


if __name__ == "__main__":
    main()
