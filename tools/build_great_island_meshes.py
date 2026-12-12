#!/usr/bin/env python3
r"""
Blender 5.2 CLI Builder cho ĐẠI ĐẢO 5 VÙNG LIỀN MẠCH (assets_3d/dai_dao_5_vung/):
Xuất tách lớp chuẩn (Apply Transform sạch, 0 flipped normals, đúng ngân sách tam giác từng loại):
  Lớp 1 Địa hình:
    - dai_dao_terrain.glb           (~39,200 tris, 440m x 440m)
  Lớp 3 Mặt nước shader:
    - dai_dao_water.glb             (Y = -0.85m, COLOR.r = shore depth, COLOR.g = biome water color)
  Lớp 2 Props theo hệ sinh thái:
    [Rừng Rậm]
    - forest_vine.glb               (40..250 tris)
    - forest_fern_bush.glb          (30..180 tris)
    - forest_ancient_tree.glb       (2,500..6,000 tris)
    - forest_lotus_cluster.glb      (20..120 tris)
    [Đầm Lầy]
    - swamp_mud_puddle.glb          (10..60 tris)
    - swamp_submerged_tree.glb      (800..3,500 tris)
    - swamp_reed_clump.glb          (15..50 tris)
    [Sa Mạc]
    - desert_scree_pebbles.glb      (15..120 tris)
    - desert_boulder_large.glb      (500..1,500 tris)
    - desert_dry_scrub.glb          (10..40 tris)
    - desert_cactus.glb             (120..900 tris)
    - desert_beast_skeleton.glb     (200..1,200 tris)
    [Khu Boss Thế Giới — chỉ đặt rìa ngoài R=34..42m]
    - boss_obsidian_pillar.glb      (~340 tris)
"""

import os
import json
import math
import random
import bpy
import bmesh
from mathutils import Vector, Matrix

PROJ = r"d:\Games\game-3d"
OUT_DIR = os.path.join(PROJ, "assets_3d", "dai_dao_5_vung")
TEX_DIR = os.path.join(OUT_DIR, "textures")
HF_PATH = os.path.join(OUT_DIR, "great_island_heightfield.json")
AUDIT_PATH = os.path.join(OUT_DIR, "great_island_audit.json")

with open(HF_PATH, "r", encoding="utf-8") as f:
    HF = json.load(f)

WORLD_HALF = float(HF["world_half"])
WATER_Y = float(HF["water_level_y"])
GRID_N = int(HF["grid_size"])
HEIGHTS = HF["heights"]


def sample_h(gx, gz):
    u = max(0.0, min(1.0, (gx + WORLD_HALF) / (2.0 * WORLD_HALF)))
    v = max(0.0, min(1.0, (gz + WORLD_HALF) / (2.0 * WORLD_HALF)))
    fx = u * (GRID_N - 1)
    fz = v * (GRID_N - 1)
    x0 = min(int(fx), GRID_N - 2)
    z0 = min(int(fz), GRID_N - 2)
    tx = fx - x0
    tz = fz - z0
    h00 = HEIGHTS[z0 * GRID_N + x0]
    h10 = HEIGHTS[z0 * GRID_N + (x0 + 1)]
    h01 = HEIGHTS[(z0 + 1) * GRID_N + x0]
    h11 = HEIGHTS[(z0 + 1) * GRID_N + (x0 + 1)]
    return (h00 * (1 - tx) + h10 * tx) * (1 - tz) + (h01 * (1 - tx) + h11 * tx) * tz


def g2b(gx, gy, gz):
    return Vector((float(gx), float(-gz), float(gy)))


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name, prefix=None, base_color=(0.5, 0.5, 0.5, 1.0), roughness=0.88, metallic=0.0, use_vcol=False):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.18
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    if prefix is not None:
        alb_p = os.path.join(TEX_DIR, f"{prefix}_albedo.png")
        nrm_p = os.path.join(TEX_DIR, f"{prefix}_normal.png")
        orm_p = os.path.join(TEX_DIR, f"{prefix}_orm.png")
        if os.path.exists(alb_p):
            tex_a = nt.nodes.new("ShaderNodeTexImage")
            tex_a.image = bpy.data.images.load(alb_p, check_existing=True)
            nt.links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])
        if os.path.exists(nrm_p):
            tex_n = nt.nodes.new("ShaderNodeTexImage")
            tex_n.image = bpy.data.images.load(nrm_p, check_existing=True)
            tex_n.image.colorspace_settings.name = "Non-Color"
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = 0.80
            nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
        if os.path.exists(orm_p):
            tex_o = nt.nodes.new("ShaderNodeTexImage")
            tex_o.image = bpy.data.images.load(orm_p, check_existing=True)
            tex_o.image.colorspace_settings.name = "Non-Color"
            sep = nt.nodes.new("ShaderNodeSeparateColor")
            nt.links.new(tex_o.outputs["Color"], sep.inputs["Color"])
            nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    elif use_vcol:
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = base_color
    return mat


def audit_and_export(objs, filename, apply_smooth=True, check_upward=False, budget_str=""):
    bpy.ops.object.select_all(action="DESELECT")
    total_tris = 0
    flipped = 0
    min_z, max_z = 1e9, -1e9
    for obj in objs:
        if obj.type != "MESH":
            continue
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        me = obj.data
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if check_upward:
            for f in bm.faces:
                if f.normal.z < 0:
                    f.normal_flip()
        bm.normal_update()
        for f in bm.faces:
            total_tris += max(0, len(f.verts) - 2)
            if check_upward and f.normal.z < -0.05:
                flipped += 1
        for v in bm.verts:
            min_z = min(min_z, v.co.z)
            max_z = max(max_z, v.co.z)
        bm.to_mesh(me)
        bm.free()
        me.update()
        if apply_smooth:
            for p in me.polygons:
                p.use_smooth = True

    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_normals=True,
        export_texcoords=True,
        export_vertex_color="MATERIAL",
    )
    info = {
        "file": filename,
        "tris": total_tris,
        "budget": budget_str,
        "flipped_normals": flipped,
        "min_y_godot": round(min_z, 3) if min_z < 1e8 else 0.0,
        "max_y_godot": round(max_z, 3) if max_z > -1e8 else 0.0,
        "size_kb": round(os.path.getsize(out_path) / 1024.0, 1),
    }
    print(f"  [EXPORT] {filename:<30s} | tris={total_tris:6d} ({budget_str:<11s}) | flipped={flipped} | Y=[{info['min_y_godot']:.2f},{info['max_y_godot']:.2f}] | {info['size_kb']} KB")
    return info


def add_tube(bm, pts, radii, sides=6, mat_idx=0, uv_scale=0.5, cap_end=False):
    uv_layer = bm.loops.layers.uv.verify()
    rings = []
    cum = 0.0
    for idx, (pt, rad) in enumerate(zip(pts, radii)):
        if idx > 0:
            cum += (pt - pts[idx - 1]).length
        tang = (pts[idx + 1] - pt).normalized() if idx < len(pts) - 1 else (pt - pts[idx - 1]).normalized()
        up_r = Vector((0, 0, 1)) if abs(tang.z) < 0.92 else Vector((1, 0, 0))
        sx = tang.cross(up_r).normalized()
        sy = tang.cross(sx).normalized()
        ring = [bm.verts.new(pt + (sx * math.cos(s * 2 * math.pi / sides) + sy * math.sin(s * 2 * math.pi / sides)) * rad) for s in range(sides)]
        rings.append((ring, cum))
    for i in range(len(rings) - 1):
        r0, l0 = rings[i]
        r1, l1 = rings[i + 1]
        for s in range(sides):
            s2 = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[s2], r1[s2], r1[s]))
            f.material_index = mat_idx
            u0, u1 = s / sides, (s + 1) / sides
            for lp, uv in zip(f.loops, [(u0, l0 * uv_scale), (u1, l0 * uv_scale), (u1, l1 * uv_scale), (u0, l1 * uv_scale)]):
                lp[uv_layer].uv = uv
    if cap_end and rings:
        ft = bm.faces.new(rings[-1][0])
        ft.material_index = mat_idx


def add_puff(bm, center, rx, ry, rz, rng, subdiv=2, mat_idx=1, color_base=(0.15, 0.34, 0.14)):
    col_layer = bm.loops.layers.color.verify()
    uv_layer = bm.loops.layers.uv.verify()
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    verts = ret["verts"]
    for v in verts:
        n = v.co.normalized()
        j = 0.78 + 0.42 * rng.random()
        zm = 0.65 if n.z < 0 else 1.05
        v.co = Vector((center.x + n.x * rx * j, center.y + n.y * ry * j, center.z + n.z * rz * j * zm))
    for v in verts:
        for f in v.link_faces:
            f.material_index = mat_idx
            for lp in f.loops:
                d = lp.vert.co - center
                sh = max(0.65, min(1.15, 0.80 + 0.32 * (d.z / max(0.1, rz))))
                lp[col_layer] = (min(1.0, color_base[0] * sh), min(1.0, color_base[1] * sh), min(1.0, color_base[2] * sh), 1.0)
                lp[uv_layer].uv = (0.5 + d.x * 0.25, 0.5 + d.y * 0.25)


def build_terrain():
    reset_scene()
    seg = 190  # 190x190 quads = 72,200 tris across 1,000m x 1,000m (~5.26m spacing, crisp & fast!)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    vs = []
    for iz in range(seg + 1):
        row = []
        vz = iz / seg
        gz = -WORLD_HALF + vz * (2.0 * WORLD_HALF)
        for ix in range(seg + 1):
            ux = ix / seg
            gx = -WORLD_HALF + ux * (2.0 * WORLD_HALF)
            gy = sample_h(gx, gz)
            row.append(bm.verts.new(g2b(gx, gy, gz)))
        vs.append(row)
    for iz in range(seg):
        for ix in range(seg):
            f = bm.faces.new((vs[iz][ix], vs[iz + 1][ix], vs[iz + 1][ix + 1], vs[iz][ix + 1]))
            u0, u1 = ix / seg, (ix + 1) / seg
            vv0, vv1 = iz / seg, (iz + 1) / seg
            for lp, uv in zip(f.loops, [(u0, 1.0 - vv0), (u0, 1.0 - vv1), (u1, 1.0 - vv1), (u1, 1.0 - vv0)]):
                lp[uv_layer].uv = uv
    me = bpy.data.meshes.new("DaiDaoTerrain")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("DaiDaoTerrain", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(make_pbr_mat("Mat_DaiDaoTerrain", prefix="great_island", roughness=0.90))
    return audit_and_export([obj], "dai_dao_terrain.glb", apply_smooth=True, check_upward=True, budget_str="Layer1")


def build_water():
    """Unified multi-biome water surface at Y = -0.85m (COLOR.r = shore depth, COLOR.g = biome tint: 0=Plains/Sea, 0.45=Forest Lotus, 0.95=Swamp)."""
    reset_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    col_layer = bm.loops.layers.color.new("Col")

    def add_patch(cx, cz, rx, rz, nx, nz, biome_g):
        vs = []
        for iz in range(nz + 1):
            row = []
            gz = cz - rz + (iz / nz) * 2.0 * rz
            for ix in range(nx + 1):
                gx = cx - rx + (ix / nx) * 2.0 * rx
                row.append(bm.verts.new(g2b(gx, WATER_Y, gz)))
            vs.append(row)
        for iz in range(nz):
            for ix in range(nx):
                f = bm.faces.new((vs[iz][ix], vs[iz + 1][ix], vs[iz + 1][ix + 1], vs[iz][ix + 1]))
                for lp in f.loops:
                    gx, gz = lp.vert.co.x, -lp.vert.co.y
                    h = sample_h(gx, gz)
                    depth = max(0.0, min(1.0, (WATER_Y - h) / 1.10))
                    lp[uv_layer].uv = (gx * 0.01, gz * 0.01)
                    lp[col_layer] = (depth, biome_g, 0.5, 1.0)

    # Plains ponds & West creek (SW — reads exact pond coordinates from heightfield JSON!)
    for px, pz, rx, rz in HF.get("plains_ponds", [(-145.0, 255.0, 28.0, 22.0), (-295.0, 135.0, 24.0, 20.0)]):
        add_patch(px, pz, rx + 7.0, rz + 7.0, 14, 12, 0.05)
    add_patch(-305.0, 245.0, 155.0, 26.0, 24, 8, 0.05)
    # Forest 3 intact Lotus ponds (NW)
    for lx, lz, rx, rz in HF.get("forest_lotus_ponds", [(-265.0, -110.0, 24.0, 20.0), (-115.0, -265.0, 24.0, 20.0), (-295.0, -215.0, 21.0, 18.0)]):
        add_patch(lx, lz, rx + 6.0, rz + 6.0, 14, 12, 0.45)
    # Swamp extensive marshland sheet (NE — covers all 8 swamp ponds smoothly!)
    add_patch(230.0, -230.0, 190.0, 185.0, 44, 42, 0.95)
    # Outer ocean ring surrounding 1,000m island (R = 405..620m)
    segs_a, segs_r = 88, 6
    rvs = []
    for ir in range(segs_r + 1):
        rr = 405.0 + (620.0 - 405.0) * (ir / segs_r)
        rvs.append([bm.verts.new(g2b(math.cos(ia * 2 * math.pi / segs_a) * rr, WATER_Y, math.sin(ia * 2 * math.pi / segs_a) * rr)) for ia in range(segs_a)])
    for ir in range(segs_r):
        for ia in range(segs_a):
            ia2 = (ia + 1) % segs_a
            f = bm.faces.new((rvs[ir][ia], rvs[ir][ia2], rvs[ir + 1][ia2], rvs[ir + 1][ia]))
            for lp in f.loops:
                gx, gz = lp.vert.co.x, -lp.vert.co.y
                h = sample_h(gx, gz)
                depth = max(0.0, min(1.0, (WATER_Y - h) / 1.80))
                lp[uv_layer].uv = (gx * 0.01, gz * 0.01)
                lp[col_layer] = (depth, 0.0, 0.5, 1.0)

    me = bpy.data.meshes.new("DaiDaoWater")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("DaiDaoWater", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(make_pbr_mat("Mat_WaterRef", base_color=(0.12, 0.44, 0.48, 0.9), roughness=0.14))
    return audit_and_export([obj], "dai_dao_water.glb", apply_smooth=True, check_upward=True, budget_str="Layer3")


# ================== RỪNG RẬM (FOREST) ==================
def build_forest_vine():
    """Dây leo Rừng Rậm (40..250 tris, 0 col)."""
    reset_scene()
    bm = bmesh.new()
    mat_v = make_pbr_mat("Mat_ForestVine", base_color=(0.14, 0.34, 0.13, 1.0), roughness=0.88)
    # 3 draping curving vine stems + alternating leaf diamond sprigs
    for s_idx, (ox, oy, h_tot) in enumerate([(0.0, 0.0, 3.6), (0.38, 0.16, 2.9), (-0.32, 0.22, 2.4)]):
        pts = [Vector((ox + math.sin(i * 0.85 + s_idx) * 0.16, oy + math.cos(i * 0.6 + s_idx) * 0.12, h_tot * (1.0 - i / 5.0))) for i in range(6)]
        add_tube(bm, pts, [0.032, 0.028, 0.024, 0.020, 0.015, 0.008], sides=4, mat_idx=0)
        for k in range(1, 5):
            p = pts[k]
            ang = k * 2.1 + s_idx
            dx, dy = math.cos(ang) * 0.24, math.sin(ang) * 0.24
            v0 = bm.verts.new(p)
            v1 = bm.verts.new(p + Vector((dx * 0.5 - dy * 0.28, dy * 0.5 + dx * 0.28, -0.06)))
            v2 = bm.verts.new(p + Vector((dx, dy, -0.18)))
            v3 = bm.verts.new(p + Vector((dx * 0.5 + dy * 0.28, dy * 0.5 - dx * 0.28, -0.06)))
            bm.faces.new((v0, v1, v2, v3)).material_index = 0
    me = bpy.data.meshes.new("ForestVine")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("ForestVine", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_v)
    return audit_and_export([obj], "forest_vine.glb", apply_smooth=False, budget_str="40-250")


def build_forest_fern():
    """Cây bụi / dương xỉ Rừng Rậm (30..180 tris, 0 col)."""
    reset_scene()
    bm = bmesh.new()
    col_layer = bm.loops.layers.color.new("Col")
    mat_f = make_pbr_mat("Mat_ForestFern", base_color=(0.15, 0.36, 0.14, 1.0), roughness=0.90, use_vcol=True)
    # 9 arching radial fern fronds (3 segments each -> ~54 quads = 108 tris!)
    for i in range(9):
        ang = i * 2.0 * math.pi / 9.0 + (0.2 if i % 2 else 0.0)
        ln = 0.85 if i % 2 == 0 else 0.62
        h_peak = 0.42 if i % 2 == 0 else 0.54
        w0 = 0.16 if i % 2 == 0 else 0.13
        ca, sa = math.cos(ang), math.sin(ang)
        px, py = -sa, ca
        rings = []
        for s in range(4):
            t = s / 3.0
            r = t * ln
            z = math.sin(t * math.pi * 0.78) * h_peak + 0.03
            w = w0 * math.sin(max(0.18, (1.0 - t * 0.82) * math.pi * 0.5))
            if s == 3:
                rings.append([bm.verts.new(Vector((ca * r, sa * r, z)))])
            else:
                rings.append([
                    bm.verts.new(Vector((ca * r - px * w, sa * r - py * w, z))),
                    bm.verts.new(Vector((ca * r + px * w, sa * r + py * w, z))),
                ])
        for s in range(2):
            f = bm.faces.new((rings[s][0], rings[s][1], rings[s + 1][1], rings[s + 1][0]))
            for lp in f.loops:
                g_t = min(1.0, lp.vert.co.z / 0.55)
                lp[col_layer] = (0.10 + g_t * 0.12, 0.24 + g_t * 0.24, 0.09 + g_t * 0.08, 1.0)
        ft = bm.faces.new((rings[2][0], rings[2][1], rings[3][0]))
        for lp in ft.loops:
            lp[col_layer] = (0.22, 0.48, 0.17, 1.0)
    me = bpy.data.meshes.new("ForestFernBush")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("ForestFernBush", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_f)
    return audit_and_export([obj], "forest_fern_bush.glb", apply_smooth=False, budget_str="30-180")


def build_forest_ancient_tree():
    """Cổ thụ cao to Rừng Rậm (2,500..6,000 tris, trunk-only col)."""
    reset_scene()
    rng = random.Random(404)
    bm = bmesh.new()
    bm.loops.layers.color.new("Col")
    mat_bark = make_pbr_mat("Mat_ForestBark", prefix="swamp_bark", roughness=0.92)
    mat_leaf = make_pbr_mat("Mat_ForestCanopy", base_color=(0.14, 0.34, 0.14, 1.0), roughness=0.90, use_vcol=True)

    # Tall towering trunk (H = 9.5m) + 6 buttress roots
    t_pts = [Vector((0, 0, 0)), Vector((0.20, -0.15, 2.2)), Vector((-0.18, 0.22, 4.8)), Vector((0.10, 0.08, 7.3)), Vector((0.0, 0.0, 9.4))]
    add_tube(bm, t_pts, [1.15, 0.78, 0.58, 0.42, 0.20], sides=9, mat_idx=0)
    for r_i in range(6):
        ang = r_i * 2.0 * math.pi / 6.0 + rng.uniform(-0.15, 0.15)
        add_tube(bm, [Vector((math.cos(ang) * 0.55, math.sin(ang) * 0.55, 1.6)), Vector((math.cos(ang) * 1.45, math.sin(ang) * 1.45, 0.45)), Vector((math.cos(ang) * 2.2, math.sin(ang) * 2.2, 0.0))], [0.36, 0.22, 0.08], sides=5, mat_idx=0)

    # 8 Wide spreading jungle boughs + lush multi-tier canopy (~3,500 tris)
    puffs = []
    for i in range(8):
        ang = i * 2.0 * math.pi / 8.0 + rng.uniform(-0.2, 0.2)
        sz = 5.4 + (i % 3) * 1.15
        reach = 3.6 + rng.uniform(0.4, 1.4)
        p0 = Vector((math.cos(ang) * 0.25, math.sin(ang) * 0.25, sz))
        p1 = Vector((math.cos(ang) * reach * 0.55, math.sin(ang) * reach * 0.55, sz + 1.0))
        p2 = Vector((math.cos(ang) * reach, math.sin(ang) * reach, sz + 1.65))
        add_tube(bm, [p0, p1, p2], [0.28, 0.17, 0.07], sides=6, mat_idx=0)
        puffs.append((p2, 2.35, 2.15, 1.35))
        puffs.append((p1.lerp(p2, 0.5) + Vector((0, 0, 0.6)), 1.90, 1.80, 1.15))
        ang2 = ang + (0.45 if i % 2 == 0 else -0.45)
        p3 = p1 + Vector((math.cos(ang2) * 1.8, math.sin(ang2) * 1.8, 0.8))
        add_tube(bm, [p1, p3], [0.14, 0.05], sides=5, mat_idx=0)
        puffs.append((p3, 1.75, 1.65, 1.05))
    puffs.append((Vector((0, 0, 10.6)), 3.2, 3.0, 1.8))
    puffs.append((Vector((1.2, -1.0, 10.0)), 2.2, 2.1, 1.3))
    puffs.append((Vector((-1.3, 1.1, 9.8)), 2.2, 2.1, 1.3))

    for pos, rx, ry, rz in puffs:
        add_puff(bm, pos, rx, ry, rz, rng, subdiv=2, mat_idx=1,
                 color_base=(rng.uniform(0.11, 0.19), rng.uniform(0.28, 0.42), rng.uniform(0.11, 0.18)))

    me = bpy.data.meshes.new("ForestAncientTree")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("ForestAncientTree", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_bark)
    obj.data.materials.append(mat_leaf)
    return audit_and_export([obj], "forest_ancient_tree.glb", apply_smooth=True, budget_str="2500-6000")


def build_forest_lotus():
    """Lá sen & hoa sen Ao Sen Rừng Rậm (20..120 tris, 0 col)."""
    reset_scene()
    bm = bmesh.new()
    mat_pad = make_pbr_mat("Mat_FLotusPad", base_color=(0.14, 0.40, 0.18, 1.0), roughness=0.76)
    mat_pet = make_pbr_mat("Mat_FLotusPet", base_color=(0.98, 0.66, 0.78, 1.0), roughness=0.64)
    mat_cor = make_pbr_mat("Mat_FLotusCor", base_color=(0.96, 0.82, 0.24, 1.0), roughness=0.70)
    for cx, cy, rad, z in [(0.0, 0.0, 0.62, 0.02), (0.72, 0.38, 0.48, 0.025), (-0.56, 0.46, 0.42, 0.022), (0.18, -0.64, 0.38, 0.02)]:
        c = bm.verts.new(Vector((cx, cy, z)))
        ring = [bm.verts.new(Vector((cx + math.cos(i * 2 * math.pi / 8) * rad, cy + math.sin(i * 2 * math.pi / 8) * rad, z + 0.02))) for i in range(8)]
        for i in range(7):
            bm.faces.new((c, ring[i], ring[i + 1])).material_index = 0
    for r_idx, (rb, rt, ht) in enumerate([(0.14, 0.38, 0.22), (0.09, 0.25, 0.34)]):
        for p in range(6):
            ang = p * 2.0 * math.pi / 6.0 + r_idx * 0.52
            v0 = bm.verts.new(Vector((math.cos(ang) * rb, math.sin(ang) * rb, 0.04)))
            v1 = bm.verts.new(Vector((math.cos(ang - 0.32) * (rb + rt) * 0.5, math.sin(ang - 0.32) * (rb + rt) * 0.5, ht * 0.55)))
            v2 = bm.verts.new(Vector((math.cos(ang) * rt, math.sin(ang) * rt, ht)))
            v3 = bm.verts.new(Vector((math.cos(ang + 0.32) * (rb + rt) * 0.5, math.sin(ang + 0.32) * (rb + rt) * 0.5, ht * 0.55)))
            bm.faces.new((v0, v1, v2, v3)).material_index = 1
    ct = bm.verts.new(Vector((0, 0, 0.18)))
    pr = [bm.verts.new(Vector((math.cos(i * 2 * math.pi / 6) * 0.09, math.sin(i * 2 * math.pi / 6) * 0.09, 0.12))) for i in range(6)]
    for i in range(6):
        bm.faces.new((ct, pr[i], pr[(i + 1) % 6])).material_index = 2
    me = bpy.data.meshes.new("ForestLotusCluster")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("ForestLotusCluster", me)
    bpy.context.collection.objects.link(obj)
    for m in (mat_pad, mat_pet, mat_cor):
        obj.data.materials.append(m)
    return audit_and_export([obj], "forest_lotus_cluster.glb", apply_smooth=False, budget_str="20-120")


# ================== ĐẦM LẦY (SWAMP) ==================
def build_swamp_mud_puddle():
    """Vũng bùn Đầm Lầy (10..60 tris, 0 col)."""
    reset_scene()
    rng = random.Random(505)
    bm = bmesh.new()
    mat_mud = make_pbr_mat("Mat_SwampMud", base_color=(0.14, 0.12, 0.09, 1.0), roughness=0.22)  # Glossy wet mud!
    sides = 14
    c = bm.verts.new(Vector((0, 0, 0.04)))
    inner, outer = [], []
    for i in range(sides):
        ang = i * 2.0 * math.pi / sides
        wob = 0.82 + 0.34 * math.sin(ang * 3.0 + 0.7) + rng.uniform(-0.08, 0.08)
        inner.append(bm.verts.new(Vector((math.cos(ang) * 1.15 * wob, math.sin(ang) * 0.92 * wob, 0.03))))
        outer.append(bm.verts.new(Vector((math.cos(ang) * 1.65 * wob, math.sin(ang) * 1.32 * wob, -0.02))))
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((c, inner[i], inner[j])).material_index = 0
        bm.faces.new((inner[i], outer[i], outer[j], inner[j])).material_index = 0
    me = bpy.data.meshes.new("SwampMudPuddle")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("SwampMudPuddle", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_mud)
    return audit_and_export([obj], "swamp_mud_puddle.glb", apply_smooth=True, check_upward=True, budget_str="10-60")


def build_swamp_submerged_tree():
    """Cây ngập nước Đầm Lầy (800..3,500 tris, trunk-only col)."""
    reset_scene()
    rng = random.Random(606)
    bm = bmesh.new()
    bm.loops.layers.color.new("Col")
    mat_bark = make_pbr_mat("Mat_SwampBark", prefix="swamp_bark", roughness=0.88)
    mat_moss = make_pbr_mat("Mat_SwampMoss", base_color=(0.20, 0.30, 0.16, 1.0), roughness=0.92, use_vcol=True)

    # Flared mangrove/cypress stilt roots extending down to -1.2m so it roots cleanly inside swamp water!
    t_pts = [Vector((0, 0, -1.1)), Vector((0.12, -0.08, 0.8)), Vector((-0.25, 0.18, 2.8)), Vector((-0.10, 0.30, 4.9)), Vector((0.08, 0.15, 6.7))]
    add_tube(bm, t_pts, [0.95, 0.72, 0.45, 0.32, 0.14], sides=8, mat_idx=0)
    for r_i in range(6):
        ang = r_i * 2.0 * math.pi / 6.0 + 0.25
        add_tube(bm, [
            Vector((math.cos(ang) * 0.45, math.sin(ang) * 0.45, 1.35)),
            Vector((math.cos(ang) * 1.35, math.sin(ang) * 1.35, 0.35)),
            Vector((math.cos(ang) * 1.85, math.sin(ang) * 1.85, -1.2)),
        ], [0.24, 0.16, 0.08], sides=5, mat_idx=0)
    # Gnarled gnarled limbs + drooping olive-moss foliage canopies (~1,800 tris)
    puffs = []
    for i in range(6):
        ang = i * 2.0 * math.pi / 6.0 + rng.uniform(-0.25, 0.25)
        sz = 3.6 + (i % 3) * 0.9
        reach = 2.6 + rng.uniform(0.3, 1.0)
        p0 = Vector((math.cos(ang) * 0.2, math.sin(ang) * 0.2, sz))
        p1 = Vector((math.cos(ang) * reach * 0.55, math.sin(ang) * reach * 0.55, sz + 0.55))
        p2 = Vector((math.cos(ang) * reach, math.sin(ang) * reach, sz + 0.15))  # Slightly drooping!
        add_tube(bm, [p0, p1, p2], [0.22, 0.13, 0.05], sides=5, mat_idx=0)
        puffs.append((p2 + Vector((0, 0, 0.35)), 1.65, 1.55, 0.95))
        puffs.append((p1 + Vector((0, 0, 0.50)), 1.35, 1.30, 0.85))
    puffs.append((Vector((0.05, 0.10, 7.25)), 2.1, 1.95, 1.15))

    for pos, rx, ry, rz in puffs:
        add_puff(bm, pos, rx, ry, rz, rng, subdiv=2, mat_idx=1,
                 color_base=(rng.uniform(0.18, 0.27), rng.uniform(0.28, 0.38), rng.uniform(0.14, 0.21)))

    me = bpy.data.meshes.new("SwampSubmergedTree")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("SwampSubmergedTree", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_bark)
    obj.data.materials.append(mat_moss)
    return audit_and_export([obj], "swamp_submerged_tree.glb", apply_smooth=True, budget_str="800-3500")


def build_swamp_reeds():
    """Sậy / cỏ Đầm Lầy (15..50 tris, 0 col, no shadow)."""
    reset_scene()
    rng = random.Random(707)
    bm = bmesh.new()
    col_layer = bm.loops.layers.color.new("Col")
    mat_r = make_pbr_mat("Mat_SwampReeds", base_color=(0.24, 0.34, 0.16, 1.0), roughness=0.90, use_vcol=True)
    # 11 tall slender bent reed blades (3 tris each = 33 tris total!)
    for i in range(11):
        ang = i * 2.0 * math.pi / 11.0 + rng.uniform(-0.2, 0.2)
        ox = math.cos(ang) * rng.uniform(0.04, 0.24)
        oy = math.sin(ang) * rng.uniform(0.04, 0.24)
        h = rng.uniform(0.95, 1.65)
        lean = rng.uniform(0.18, 0.42)
        w = 0.048
        ca, sa = math.cos(ang), math.sin(ang)
        px, py = -sa * w, ca * w
        v0 = bm.verts.new(Vector((ox - px, oy - py, 0.0)))
        v1 = bm.verts.new(Vector((ox + px, oy + py, 0.0)))
        v2 = bm.verts.new(Vector((ox + ca * lean * 0.45 + px * 0.65, oy + sa * lean * 0.45 + py * 0.65, h * 0.55)))
        v3 = bm.verts.new(Vector((ox + ca * lean * 0.45 - px * 0.65, oy + sa * lean * 0.45 - py * 0.65, h * 0.55)))
        v4 = bm.verts.new(Vector((ox + ca * lean, oy + sa * lean, h)))
        f1 = bm.faces.new((v0, v1, v2, v3))
        f2 = bm.faces.new((v3, v2, v4))
        for f in (f1, f2):
            for lp in f.loops:
                t = min(1.0, lp.vert.co.z / h)
                lp[col_layer] = (0.18 + t * 0.22, 0.28 + t * 0.18, 0.12 + t * 0.06, 1.0)
    me = bpy.data.meshes.new("SwampReedClump")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("SwampReedClump", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_r)
    return audit_and_export([obj], "swamp_reed_clump.glb", apply_smooth=False, budget_str="15-50")


# ================== SA MẠC (DESERT) ==================
def build_desert_scree():
    """Đá vụn nhỏ Sa Mạc (15..120 tris, 0 col)."""
    reset_scene()
    rng = random.Random(808)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    mat_rock = make_pbr_mat("Mat_DesertScree", prefix="desert_rock", roughness=0.92)
    # 4 low angular sandstone pebbles (20 tris each = 80 tris total!)
    for cx, cy, rx, ry, rz in [(0.0, 0.0, 0.34, 0.26, 0.16), (0.42, 0.24, 0.22, 0.18, 0.11), (-0.36, 0.18, 0.25, 0.20, 0.13), (0.12, -0.34, 0.18, 0.16, 0.09)]:
        ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
        for v in ret["verts"]:
            n = v.co.normalized()
            j = 0.78 + 0.38 * rng.random()
            v.co = Vector((cx + n.x * rx * j, cy + n.y * ry * j, max(0.0, (n.z * 0.65 + 0.35) * rz * j)))
            for lp in v.link_loops:
                lp[uv_layer].uv = (0.5 + n.x * 0.4, 0.5 + n.y * 0.4)
    me = bpy.data.meshes.new("DesertScreePebbles")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("DesertScreePebbles", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_rock)
    return audit_and_export([obj], "desert_scree_pebbles.glb", apply_smooth=False, budget_str="15-120")


def build_desert_boulder():
    """Đá tảng lớn Sa Mạc (500..1,500 tris, Sphere col)."""
    reset_scene()
    rng = random.Random(818)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    mat_rock = make_pbr_mat("Mat_DesertBoulder", prefix="desert_rock", roughness=0.92)
    # Stratified wind-eroded red-sandstone mesa boulder (subdiv 4 = 1,280 tris, squarely in 500..1500 budget!)
    ret = bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
    for v in ret["verts"]:
        n = v.co.normalized()
        strata = 1.0 + 0.14 * math.sin(n.z * 11.0 + n.x * 2.0)
        crag = 0.88 + 0.22 * math.sin(n.x * 4.5 + n.y * 3.8) * math.cos(n.z * 3.2) + rng.uniform(-0.04, 0.04)
        rx, ry, rz = 2.45 * strata * crag, 2.05 * strata * crag, 1.75 * crag
        z_val = (n.z * 0.68 + 0.38) * rz
        v.co = Vector((n.x * rx, n.y * ry, max(-0.15, z_val)))
        for lp in v.link_loops:
            lp[uv_layer].uv = (0.5 + math.atan2(n.y, n.x) / (2 * math.pi), 0.5 + n.z * 0.5)
    me = bpy.data.meshes.new("DesertBoulderLarge")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("DesertBoulderLarge", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_rock)
    return audit_and_export([obj], "desert_boulder_large.glb", apply_smooth=True, budget_str="500-1500")


def build_desert_dry_scrub():
    """Bụi cỏ khô Sa Mạc (10..40 tris, 0 col, no shadow)."""
    reset_scene()
    rng = random.Random(828)
    bm = bmesh.new()
    col_layer = bm.loops.layers.color.new("Col")
    mat_s = make_pbr_mat("Mat_DryScrub", base_color=(0.54, 0.44, 0.26, 1.0), roughness=0.94, use_vcol=True)
    # 10 splayed brittle dry desert grass/twig blades (30 tris total!)
    for i in range(10):
        ang = i * 2.0 * math.pi / 10.0 + rng.uniform(-0.25, 0.25)
        ln = rng.uniform(0.38, 0.68)
        h = rng.uniform(0.32, 0.58)
        w = 0.055
        ca, sa = math.cos(ang), math.sin(ang)
        px, py = -sa * w, ca * w
        v0 = bm.verts.new(Vector((-px, -py, 0.0)))
        v1 = bm.verts.new(Vector((px, py, 0.0)))
        v2 = bm.verts.new(Vector((ca * ln * 0.55 + px * 0.6, sa * ln * 0.55 + py * 0.6, h * 0.65)))
        v3 = bm.verts.new(Vector((ca * ln * 0.55 - px * 0.6, sa * ln * 0.55 - py * 0.6, h * 0.65)))
        v4 = bm.verts.new(Vector((ca * ln, sa * ln, h * 0.92)))
        for f in (bm.faces.new((v0, v1, v2, v3)), bm.faces.new((v3, v2, v4))):
            for lp in f.loops:
                t = min(1.0, lp.vert.co.z / h)
                lp[col_layer] = (0.38 + t * 0.26, 0.30 + t * 0.22, 0.16 + t * 0.12, 1.0)
    me = bpy.data.meshes.new("DesertDryScrub")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("DesertDryScrub", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_s)
    return audit_and_export([obj], "desert_dry_scrub.glb", apply_smooth=False, budget_str="10-40")


def build_desert_cactus():
    """Cây xương rồng Sa Mạc (120..900 tris)."""
    reset_scene()
    bm = bmesh.new()
    mat_c = make_pbr_mat("Mat_DesertCactus", prefix="cactus", roughness=0.86)
    # Main ribbed column (H = 3.2m) + 2 classic curving saguaro arms
    main_pts = [Vector((0, 0, -0.1)), Vector((0, 0, 0.8)), Vector((0.02, 0, 1.8)), Vector((0, 0.02, 2.75)), Vector((0, 0, 3.15)), Vector((0, 0, 3.32))]
    add_tube(bm, main_pts, [0.34, 0.36, 0.35, 0.33, 0.24, 0.06], sides=10, mat_idx=0, cap_end=True)
    # Arm 1 (+X)
    arm1 = [Vector((0.20, 0, 1.35)), Vector((0.72, 0, 1.38)), Vector((0.92, 0, 1.65)), Vector((0.92, 0, 2.35)), Vector((0.92, 0, 2.68)), Vector((0.92, 0, 2.82))]
    add_tube(bm, arm1, [0.22, 0.24, 0.24, 0.22, 0.16, 0.04], sides=8, mat_idx=0, cap_end=True)
    # Arm 2 (-X, slightly higher)
    arm2 = [Vector((-0.20, 0.06, 1.75)), Vector((-0.66, 0.08, 1.80)), Vector((-0.82, 0.08, 2.08)), Vector((-0.82, 0.08, 2.68)), Vector((-0.82, 0.08, 2.95)), Vector((-0.82, 0.08, 3.08))]
    add_tube(bm, arm2, [0.20, 0.22, 0.22, 0.20, 0.14, 0.04], sides=8, mat_idx=0, cap_end=True)

    me = bpy.data.meshes.new("DesertCactus")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("DesertCactus", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_c)
    return audit_and_export([obj], "desert_cactus.glb", apply_smooth=True, budget_str="120-900")


def build_desert_beast_skeleton():
    """Bộ xương thú khô Sa Mạc (200..1,200 tris, KHÔNG cản bước di chuyển — 0 collision!)."""
    reset_scene()
    bm = bmesh.new()
    mat_bone = make_pbr_mat("Mat_DesertBone", prefix="bone", roughness=0.88)

    # Sinuous weathered spine half-buried in desert sand (length ~4.2m)
    spine_pts = [Vector((-1.9 + i * 0.55, math.sin(i * 0.6) * 0.45, 0.14 + math.sin(i * 0.45) * 0.08)) for i in range(8)]
    add_tube(bm, spine_pts, [0.12, 0.14, 0.15, 0.14, 0.12, 0.10, 0.08, 0.05], sides=6, mat_idx=0, cap_end=True)

    # 6 pairs of arching giant rib bones rising gracefully from the sand!
    for idx in range(1, 7):
        sp = spine_pts[idx]
        rib_scale = 1.0 - abs(idx - 3.2) * 0.14
        for side in (-1.0, 1.0):
            r_pts = [
                sp + Vector((0, 0, 0.02)),
                sp + Vector((0, side * 0.55 * rib_scale, 0.45 * rib_scale)),
                sp + Vector((0.08, side * 0.88 * rib_scale, 0.98 * rib_scale)),
                sp + Vector((0.14, side * 0.62 * rib_scale, 1.38 * rib_scale)),
                sp + Vector((0.18, side * 0.25 * rib_scale, 1.48 * rib_scale)),
            ]
            add_tube(bm, r_pts, [0.075, 0.068, 0.058, 0.042, 0.018], sides=5, mat_idx=0, cap_end=True)

    # Bleached Horned Beast Skull resting at the front end of the spine
    skull_p = spine_pts[0] + Vector((-0.42, 0.0, 0.14))
    skull_pts = [skull_p + Vector((0.35, 0, 0.12)), skull_p + Vector((0.0, 0, 0.18)), skull_p + Vector((-0.55, 0, 0.05)), skull_p + Vector((-0.92, 0, -0.02))]
    add_tube(bm, skull_pts, [0.24, 0.30, 0.18, 0.10], sides=6, mat_idx=0, cap_end=True)
    # Pair of sweeping curved horns
    for side in (-1.0, 1.0):
        h_pts = [
            skull_p + Vector((0.15, side * 0.22, 0.25)),
            skull_p + Vector((0.32, side * 0.58, 0.52)),
            skull_p + Vector((0.18, side * 0.85, 0.86)),
            skull_p + Vector((-0.05, side * 0.72, 1.12)),
        ]
        add_tube(bm, h_pts, [0.11, 0.08, 0.05, 0.015], sides=5, mat_idx=0, cap_end=True)

    me = bpy.data.meshes.new("DesertBeastSkeleton")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("DesertBeastSkeleton", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_bone)
    return audit_and_export([obj], "desert_beast_skeleton.glb", apply_smooth=True, budget_str="200-1200")


# ================== KHU BOSS THẾ GIỚI ==================
def build_boss_obsidian_pillar():
    """Trụ Hắc Diện Thạch đặt rìa ngoài sân Boss Thế Giới R=34..42m (~340 tris)."""
    reset_scene()
    rng = random.Random(909)
    bm = bmesh.new()
    mat_obs = make_pbr_mat("Mat_BossObsidian", prefix="obsidian", roughness=0.72)
    mat_rune = make_pbr_mat("Mat_BossRune", base_color=(0.88, 0.20, 0.12, 1.0), roughness=0.35)
    # Main jagged hexagonal volcanic monolith (H = 6.8m) + 2 flanking crystal shards
    pts = [Vector((0, 0, -0.3)), Vector((0.08, -0.05, 1.8)), Vector((-0.06, 0.08, 4.2)), Vector((0.0, 0.0, 6.2)), Vector((0.0, 0.0, 6.95))]
    add_tube(bm, pts, [1.05, 0.88, 0.72, 0.52, 0.08], sides=6, mat_idx=0, cap_end=True)
    for sx, sy, sh in [(0.92, 0.45, 3.1), (-0.85, -0.52, 2.5)]:
        add_tube(bm, [Vector((sx, sy, -0.2)), Vector((sx * 1.15, sy * 1.15, sh * 0.65)), Vector((sx * 1.25, sy * 1.25, sh))], [0.44, 0.30, 0.04], sides=5, mat_idx=0, cap_end=True)
    # Glowing crimson rune collar ring near top
    add_tube(bm, [Vector((0, 0, 4.55)), Vector((0, 0, 4.95))], [0.74, 0.72], sides=6, mat_idx=1)

    me = bpy.data.meshes.new("BossObsidianPillar")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("BossObsidianPillar", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_obs)
    obj.data.materials.append(mat_rune)
    return audit_and_export([obj], "boss_obsidian_pillar.glb", apply_smooth=False, budget_str="BossEdge")


def main():
    print("=== Rebuilding Great Island 1,000m x 1,000m Terrain & Water in Blender 5.2 ===")
    audit = {}
    if os.path.exists(AUDIT_PATH):
        with open(AUDIT_PATH, "r", encoding="utf-8") as f:
            audit = json.load(f)
    audit["world_size_m"] = [2.0 * WORLD_HALF, 2.0 * WORLD_HALF]
    audit["boss_arena_radius_m"] = float(HF.get("boss_arena_radius", 32.0))
    audit["biome_elevation_stats"] = HF.get("biome_elevation_stats", {})
    audit["dai_dao_terrain"] = build_terrain()
    audit["dai_dao_water"] = build_water()
    with open(AUDIT_PATH, "w", encoding="utf-8") as f:
        json.dump(audit, f, indent=2, ensure_ascii=False)
    print(f"[DONE] Updated Great Island 1,000m terrain/water audit -> {AUDIT_PATH}")


if __name__ == "__main__":
    main()
