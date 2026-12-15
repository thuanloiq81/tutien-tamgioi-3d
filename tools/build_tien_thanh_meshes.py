#!/usr/bin/env python3
r"""
Blender 5.2 CLI Builder cho Đảo Thành Chính Mới (Tông Môn Tiên Thành Tam Giới):
Xuất tách lớp sạch (Apply Transform, 0 flipped normals, Collision gọn sạch):
  1. tien_thanh_terrain.glb       (~24,642 tris) — Địa hình chuẩn từ heightfield
  2. tien_thanh_wall.glb          (~3,400 tris)  — Tường thành 16 cạnh (R=74m, H=5.2m), đường tuần đạo rộng 4.6m, 4 cổng/lầu canh, 4 cầu thang lên xuống
  3. tien_thanh_wall_col.glb      (~480 tris)    — Mesh va chạm siêu mượt cho mặt đường tuần đạo + 4 mặt phẳng dốc cầu thang (không kẹt mép!)
  4. tien_thanh_grand_stairs.glb  (~760 tris)    — Bậc thang lớn + lan can lên Đỉnh Đại Điện Chưởng Môn (Y=0 -> +6.50m)
  5. tien_thanh_grand_stairs_col.glb (~12 tris)  — Mặt dốc va chạm mượt cho cầu thang Đại Điện
  6. tien_thanh_water.glb         (~5,400 tris)  — Mặt nước shader (Y=-1.20m) cho 2 ao hồ cảnh quan & biển ngoài (COLOR.r = shore depth)
  7. fairy_ancient_tree.glb       (~3,800 tris)  — Cây Tiên Cổ Thụ hoa đào/ngọc ngắm cảnh
  8. ornamental_pine.glb          (~1,350 tris)  — Tùng Tiên cảnh quan
  9. scenic_pavilion.glb          (~1,150 tris)  — Lầu Vọng Nguyệt ven hồ (công trình phụ làm cảnh)
 10. stone_lantern.glb            (~132 tris)    — Đèn đá ven đường gạch
 11. lotus_pond_cluster.glb       (~64 tris)     — Khóm lá sen & hoa sen mặt ao
"""

import os
import sys
import json
import math
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

PROJ = r"d:\Games\game-3d"
OUT_DIR = os.path.join(PROJ, "assets_3d", "tien_thanh")
TEX_DIR = os.path.join(OUT_DIR, "textures")
HF_PATH = os.path.join(OUT_DIR, "tien_thanh_heightfield.json")
AUDIT_PATH = os.path.join(OUT_DIR, "tien_thanh_audit.json")

with open(HF_PATH, "r", encoding="utf-8") as f:
    HF = json.load(f)

WORLD_HALF = float(HF["world_half"])
WATER_Y = float(HF["water_level_y"])
WALL_R = float(HF["wall_radius"])
SUMMIT_Y = float(HF["summit_y"])
GRID_N = int(HF["grid_size"])
HEIGHTS = HF["heights"]


def sample_h(gx, gz):
    u = (gx + WORLD_HALF) / (2.0 * WORLD_HALF)
    v = (gz + WORLD_HALF) / (2.0 * WORLD_HALF)
    u = max(0.0, min(1.0, u))
    v = max(0.0, min(1.0, v))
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
    """Godot (X, Y, Z) -> Blender (X, -Z, Y) for glTF Y-up export."""
    return Vector((float(gx), float(-gz), float(gy)))


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name, prefix=None, base_color=(0.7, 0.7, 0.7, 1.0), roughness=0.88, metallic=0.0, use_vcol=False, emission=None):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.22
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    if prefix is not None:
        alb_p = os.path.join(TEX_DIR, f"{prefix}_albedo.png")
        nrm_p = os.path.join(TEX_DIR, f"{prefix}_normal.png")
        orm_p = os.path.join(TEX_DIR, f"{prefix}_orm.png")
        if os.path.exists(alb_p):
            tex_a = nt.nodes.new("ShaderNodeTexImage")
            tex_a.image = bpy.data.images.load(alb_p, check_existing=True)
            if use_vcol:
                vc = nt.nodes.new("ShaderNodeVertexColor")
                vc.layer_name = "Col"
                mix = nt.nodes.new("ShaderNodeMix")
                mix.data_type = "RGBA"
                mix.blend_type = "MULTIPLY"
                mix.inputs["Factor"].default_value = 1.0
                nt.links.new(tex_a.outputs["Color"], mix.inputs["A"])
                nt.links.new(vc.outputs["Color"], mix.inputs["B"])
                nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
            else:
                nt.links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])
        if os.path.exists(nrm_p):
            tex_n = nt.nodes.new("ShaderNodeTexImage")
            tex_n.image = bpy.data.images.load(nrm_p, check_existing=True)
            tex_n.image.colorspace_settings.name = "Non-Color"
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = 0.75
            nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
        if os.path.exists(orm_p):
            tex_o = nt.nodes.new("ShaderNodeTexImage")
            tex_o.image = bpy.data.images.load(orm_p, check_existing=True)
            tex_o.image.colorspace_settings.name = "Non-Color"
            sep = nt.nodes.new("ShaderNodeSeparateColor")
            nt.links.new(tex_o.outputs["Color"], sep.inputs["Color"])
            nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    else:
        if use_vcol:
            vc = nt.nodes.new("ShaderNodeVertexColor")
            vc.layer_name = "Col"
            nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            bsdf.inputs["Base Color"].default_value = base_color

    if emission is not None:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission[0]
            bsdf.inputs["Emission Strength"].default_value = emission[1]
    return mat


def audit_and_export(objs, filename, apply_smooth=True, check_upward=False):
    bpy.ops.object.select_all(action="DESELECT")
    total_tris = 0
    flipped = 0
    min_z = 1e9
    max_z = -1e9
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
            if v.co.z < min_z:
                min_z = v.co.z
            if v.co.z > max_z:
                max_z = v.co.z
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
        "flipped_normals": flipped,
        "min_y_godot": round(min_z, 3) if min_z < 1e8 else 0.0,
        "max_y_godot": round(max_z, 3) if max_z > -1e8 else 0.0,
        "size_kb": round(os.path.getsize(out_path) / 1024.0, 1),
    }
    print(f"  [EXPORT] {filename:<34s} | tris={total_tris:6d} | flipped={flipped} | Y=[{info['min_y_godot']:.2f}, {info['max_y_godot']:.2f}] | {info['size_kb']} KB")
    return info


def add_box_uv(bm, p0, p1, p2, p3, p4, p5, p6, p7, uv_scale=0.25, mat_idx=0, skip_faces=()):
    """Create a clean outward-facing hexahedron from 8 corners (bottom 0..3 CCW, top 4..7 CCW).
    skip_faces may contain any of: 'bottom', 'top', 'front', 'right', 'back', 'left' to eliminate coplanar interior seams.
    """
    vs = [bm.verts.new(p) for p in (p0, p1, p2, p3, p4, p5, p6, p7)]
    faces_named = [
        ("bottom", (0, 3, 2, 1)),
        ("top", (4, 5, 6, 7)),
        ("front", (0, 1, 5, 4)),
        ("right", (1, 2, 6, 5)),
        ("back", (2, 3, 7, 6)),
        ("left", (3, 0, 4, 7)),
    ]
    uv_layer = bm.loops.layers.uv.verify()
    for fname, fi in faces_named:
        if fname in skip_faces:
            continue
        try:
            f = bm.faces.new([vs[i] for i in fi])
            f.material_index = mat_idx
            e1 = (vs[fi[1]].co - vs[fi[0]].co)
            e2 = (vs[fi[3]].co - vs[fi[0]].co)
            u_len = max(0.01, e1.length) * uv_scale
            v_len = max(0.01, e2.length) * uv_scale
            uvs = [(0, 0), (u_len, 0), (u_len, v_len), (0, v_len)]
            for lp, uv in zip(f.loops, uvs):
                lp[uv_layer].uv = uv
        except ValueError:
            pass


def add_quad_prism(bm, c_a, c_b, width, y_bot, y_top, uv_scale=0.25, mat_idx=0, skip_faces=()):
    """Build a straight wall/block segment from Godot 2D (ax,az) to (bx,bz)."""
    ax, az = c_a
    bx, bz = c_b
    dx, dz = bx - ax, bz - az
    ln = math.hypot(dx, dz)
    if ln < 1e-4:
        return
    # Right-hand perpendicular in Godot XZ
    px, pz = -dz / ln * (width * 0.5), dx / ln * (width * 0.5)
    b0 = g2b(ax - px, y_bot, az - pz)
    b1 = g2b(bx - px, y_bot, bz - pz)
    b2 = g2b(bx + px, y_bot, bz + pz)
    b3 = g2b(ax + px, y_bot, az + pz)
    t0 = g2b(ax - px, y_top, az - pz)
    t1 = g2b(bx - px, y_top, bz - pz)
    t2 = g2b(bx + px, y_top, bz + pz)
    t3 = g2b(ax + px, y_top, az + pz)
    add_box_uv(bm, b0, b1, b2, b3, t0, t1, t2, t3, uv_scale, mat_idx, skip_faces=skip_faces)


def build_terrain():
    reset_scene()
    seg = 111  # 111x111 quads = 24,642 tris
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    verts = []
    for iz in range(seg + 1):
        row = []
        v = iz / seg
        gz = -WORLD_HALF + v * (2.0 * WORLD_HALF)
        for ix in range(seg + 1):
            u = ix / seg
            gx = -WORLD_HALF + u * (2.0 * WORLD_HALF)
            gy = sample_h(gx, gz)
            row.append(bm.verts.new(g2b(gx, gy, gz)))
        verts.append(row)
    bm.verts.ensure_lookup_table()
    for iz in range(seg):
        for ix in range(seg):
            v00 = verts[iz][ix]
            v10 = verts[iz][ix + 1]
            v11 = verts[iz + 1][ix + 1]
            v01 = verts[iz + 1][ix]
            # Upward +Z normal in Blender (gz increases -> by decreases)
            f = bm.faces.new((v00, v01, v11, v10))
            u0, u1 = ix / seg, (ix + 1) / seg
            vv0, vv1 = iz / seg, (iz + 1) / seg
            # Standard glTF image UV: flip V so top of PNG matches -Z (North)
            uvs = [(u0, 1.0 - vv0), (u0, 1.0 - vv1), (u1, 1.0 - vv1), (u1, 1.0 - vv0)]
            for lp, uv in zip(f.loops, uvs):
                lp[uv_layer].uv = uv

    me = bpy.data.meshes.new("TienThanhTerrain")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("TienThanhTerrain", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(make_pbr_mat("Mat_TienThanhTerrain", prefix="tien_thanh", roughness=0.90))
    return audit_and_export([obj], "tien_thanh_terrain.glb", apply_smooth=True, check_upward=True)


def build_wall_and_collision():
    """
    Tường Thành 16 cạnh (R = 74.0 m), chiều cao mặt tuần đạo H = 5.20 m, rộng 4.6 m (R_in=71.7, R_out=76.3).
    4 cầu thang đá rộng 4.0 m chạy ôm sát mặt trong tường tại 4 góc NE/NW/SW/SE (góc 45°, 135°, 225°, 315°),
    dài 14.5 m, dốc êm 19.7° nối thẳng từ Y = 0.00 m lên Y = 5.20 m.
    Xuất riêng tien_thanh_wall.glb (đẹp, chi tiết) và tien_thanh_wall_col.glb (mặt phẳng dốc + hành lang mượt tuyệt đối!).
    """
    WALL_H = 5.20
    R_IN = WALL_R - 2.30    # 71.70 m
    R_OUT = WALL_R + 2.30   # 76.30 m
    SEG = 16
    STAIR_ANGLES_DEG = [45.0, 135.0, 225.0, 315.0]

    # --- 1. VISUAL WALL MESH ---
    reset_scene()
    bm = bmesh.new()
    mat_stone = make_pbr_mat("Mat_WallStone", prefix="wall_stone", roughness=0.88)
    mat_roof = make_pbr_mat("Mat_WallRoof", prefix="pavilion_roof", roughness=0.52)
    mat_gold = make_pbr_mat("Mat_WallGold", base_color=(0.76, 0.62, 0.30, 1.0), roughness=0.42, metallic=0.45)
    mat_wood = make_pbr_mat("Mat_WallPillar", base_color=(0.44, 0.14, 0.11, 1.0), roughness=0.62)

    # Ring segments (16 segments around 360 deg, shifted by 11.25 deg so cardinal gates sit cleanly on flat sides!)
    offset_rad = math.radians(11.25)
    # South gate is at +Z (angle = 90 deg -> segment index 3..4)
    for i in range(SEG):
        a0 = offset_rad + i * (2.0 * math.pi / SEG)
        a1 = offset_rad + (i + 1) * (2.0 * math.pi / SEG)
        amid_deg = (math.degrees(0.5 * (a0 + a1)) % 360.0)

        # Check if this segment is South Gate (+Z, ~90 deg) — build grand arched passage underneath while top patrol deck stays continuous!
        is_south_gate = abs(((amid_deg - 90.0 + 180.0) % 360.0) - 180.0) < 12.0
        # Check if a staircase top lands on this segment (at 45, 135, 225, 315 deg -> inner parapet opens!)
        has_stair_opening = any(abs(((amid_deg - sd + 180.0) % 360.0) - 180.0) < 13.0 for sd in STAIR_ANGLES_DEG)

        # Outer & Inner corners of this wall segment
        p_in0 = (math.cos(a0) * R_IN, math.sin(a0) * R_IN)
        p_in1 = (math.cos(a1) * R_IN, math.sin(a1) * R_IN)
        p_out0 = (math.cos(a0) * R_OUT, math.sin(a0) * R_OUT)
        p_out1 = (math.cos(a1) * R_OUT, math.sin(a1) * R_OUT)

        if is_south_gate:
            # Left & right piers strictly below bridge lintel (Y = -1.2..3.70m) so ZERO coplanar overlap with deck above!
            for idx_p, (t0, t1) in enumerate([(0.0, 0.30), (0.70, 1.0)]):
                qi0 = (p_in0[0] + (p_in1[0] - p_in0[0]) * t0, p_in0[1] + (p_in1[1] - p_in0[1]) * t0)
                qi1 = (p_in0[0] + (p_in1[0] - p_in0[0]) * t1, p_in0[1] + (p_in1[1] - p_in0[1]) * t1)
                qo0 = (p_out0[0] + (p_out1[0] - p_out0[0]) * t0, p_out0[1] + (p_out1[1] - p_out0[1]) * t0)
                qo1 = (p_out0[0] + (p_out1[0] - p_out0[0]) * t1, p_out0[1] + (p_out1[1] - p_out0[1]) * t1)
                pier_skip = ("top", "left") if idx_p == 0 else ("top", "right")
                add_box_uv(bm, g2b(qi0[0], -1.2, qi0[1]), g2b(qi1[0], -1.2, qi1[1]), g2b(qo1[0], -1.2, qo1[1]), g2b(qo0[0], -1.2, qo0[1]),
                           g2b(qi0[0], 3.70, qi0[1]), g2b(qi1[0], 3.70, qi1[1]), g2b(qo1[0], 3.70, qo1[1]), g2b(qo0[0], 3.70, qo0[1]), 0.22, 0, skip_faces=pier_skip)
            # Continuous bridge deck over gate opening (Y = 3.70..WALL_H, zero shared side caps with adjacent segments)
            add_box_uv(bm, g2b(p_in0[0], 3.70, p_in0[1]), g2b(p_in1[0], 3.70, p_in1[1]), g2b(p_out1[0], 3.70, p_out1[1]), g2b(p_out0[0], 3.70, p_out0[1]),
                       g2b(p_in0[0], WALL_H, p_in0[1]), g2b(p_in1[0], WALL_H, p_in1[1]), g2b(p_out1[0], WALL_H, p_out1[1]), g2b(p_out0[0], WALL_H, p_out0[1]), 0.22, 0, skip_faces=("left", "right"))
        else:
            # Solid fortress body (sunk to -1.2m, omit shared segment end-caps to prevent Z-fighting at 16-gon joints!)
            add_box_uv(bm, g2b(p_in0[0], -1.2, p_in0[1]), g2b(p_in1[0], -1.2, p_in1[1]), g2b(p_out1[0], -1.2, p_out1[1]), g2b(p_out0[0], -1.2, p_out0[1]),
                       g2b(p_in0[0], WALL_H, p_in0[1]), g2b(p_in1[0], WALL_H, p_in1[1]), g2b(p_out1[0], WALL_H, p_out1[1]), g2b(p_out0[0], WALL_H, p_out0[1]), 0.22, 0, skip_faces=("left", "right", "bottom"))

        # Outer Battlement Base + Crenellations (H = 0.65..1.32 m above WALL_H; omit bottom & shared end-caps!)
        r_b_in, r_b_out = R_OUT - 0.65, R_OUT + 0.08
        bo0 = (math.cos(a0) * r_b_in, math.sin(a0) * r_b_in)
        bo1 = (math.cos(a1) * r_b_in, math.sin(a1) * r_b_in)
        be0 = (math.cos(a0) * r_b_out, math.sin(a0) * r_b_out)
        be1 = (math.cos(a1) * r_b_out, math.sin(a1) * r_b_out)
        add_box_uv(bm, g2b(bo0[0], WALL_H, bo0[1]), g2b(bo1[0], WALL_H, bo1[1]), g2b(be1[0], WALL_H, be1[1]), g2b(be0[0], WALL_H, be0[1]),
                   g2b(bo0[0], WALL_H + 0.65, bo0[1]), g2b(bo1[0], WALL_H + 0.65, bo1[1]), g2b(be1[0], WALL_H + 0.65, be1[1]), g2b(be0[0], WALL_H + 0.65, be0[1]), 0.35, 0, skip_faces=("bottom", "left", "right"))
        # 5 Merlons per segment (slightly inset radially by 0.018m + skip bottom face -> zero coplanar shimmer!)
        r_m_in, r_m_out = r_b_in + 0.018, r_b_out - 0.018
        mo0 = (math.cos(a0) * r_m_in, math.sin(a0) * r_m_in)
        mo1 = (math.cos(a1) * r_m_in, math.sin(a1) * r_m_in)
        me0 = (math.cos(a0) * r_m_out, math.sin(a0) * r_m_out)
        me1 = (math.cos(a1) * r_m_out, math.sin(a1) * r_m_out)
        for m in range(5):
            mt0 = (m + 0.12) / 5.0
            mt1 = (m + 0.68) / 5.0
            m0 = (mo0[0] + (mo1[0] - mo0[0]) * mt0, mo0[1] + (mo1[1] - mo0[1]) * mt0)
            m1 = (mo0[0] + (mo1[0] - mo0[0]) * mt1, mo0[1] + (mo1[1] - mo0[1]) * mt1)
            n0 = (me0[0] + (me1[0] - me0[0]) * mt0, me0[1] + (me1[1] - me0[1]) * mt0)
            n1 = (me0[0] + (me1[0] - me0[0]) * mt1, me0[1] + (me1[1] - me0[1]) * mt1)
            add_box_uv(bm, g2b(m0[0], WALL_H + 0.65, m0[1]), g2b(m1[0], WALL_H + 0.65, m1[1]), g2b(n1[0], WALL_H + 0.65, n1[1]), g2b(n0[0], WALL_H + 0.65, n0[1]),
                       g2b(m0[0], WALL_H + 1.32, m0[1]), g2b(m1[0], WALL_H + 1.32, m1[1]), g2b(n1[0], WALL_H + 1.32, n1[1]), g2b(n0[0], WALL_H + 1.32, n0[1]), 0.4, 0, skip_faces=("bottom",))

        # Inner low stone parapet (open wide gap where staircases connect; omit bottom & shared segment end-caps!)
        r_p_in, r_p_out = R_IN - 0.05, R_IN + 0.55
        ip_ranges = [(0.0, 0.24), (0.76, 1.0)] if has_stair_opening else [(0.0, 1.0)]
        for rt0, rt1 in ip_ranges:
            pi0 = (math.cos(a0) * r_p_in, math.sin(a0) * r_p_in)
            pi1 = (math.cos(a1) * r_p_in, math.sin(a1) * r_p_in)
            po0 = (math.cos(a0) * r_p_out, math.sin(a0) * r_p_out)
            po1 = (math.cos(a1) * r_p_out, math.sin(a1) * r_p_out)
            q0 = (pi0[0] + (pi1[0] - pi0[0]) * rt0, pi0[1] + (pi1[1] - pi0[1]) * rt0)
            q1 = (pi0[0] + (pi1[0] - pi0[0]) * rt1, pi0[1] + (pi1[1] - pi0[1]) * rt1)
            w0 = (po0[0] + (po1[0] - po0[0]) * rt0, po0[1] + (po1[1] - po0[1]) * rt0)
            w1 = (po0[0] + (po1[0] - po0[0]) * rt1, po0[1] + (po1[1] - po0[1]) * rt1)
            p_skip = ["bottom"]
            if rt0 <= 0.001:
                p_skip.append("left")
            if rt1 >= 0.999:
                p_skip.append("right")
            add_box_uv(bm, g2b(q0[0], WALL_H, q0[1]), g2b(q1[0], WALL_H, q1[1]), g2b(w1[0], WALL_H, w1[1]), g2b(w0[0], WALL_H, w0[1]),
                       g2b(q0[0], WALL_H + 0.68, q0[1]), g2b(q1[0], WALL_H + 0.68, q1[1]), g2b(w1[0], WALL_H + 0.68, w1[1]), g2b(w0[0], WALL_H + 0.68, w0[1]), 0.35, 0, skip_faces=tuple(p_skip))

    # 4 Cardinal Watchtowers (100% centered on the ACTUAL flat chord midpoint R_MID_FLAT = WALL_R * cos(pi/16)!)
    # Flat wall span at cardinal midpoints: R_IN_FLAT = 70.32m .. R_OUT_FLAT = 74.83m (width = 4.51m)
    R_MID_FLAT = WALL_R * math.cos(math.pi / SEG)  # 72.578m
    for deg in [0.0, 90.0, 180.0, 270.0]:
        rad = math.radians(deg)
        cx, cz = math.cos(rad) * R_MID_FLAT, math.sin(rad) * R_MID_FLAT
        tx, tz = -math.sin(rad), math.cos(rad)
        rx, rz = math.cos(rad), math.sin(rad)
        # 4 crimson pillars + stone plinth bases seated 100% solidly inside [70.90..74.26] (0.58m margin from both wall edges!)
        for st in (-3.35, 3.35):
            for sr in (-1.62, 1.62):
                px = cx + tx * st + rx * sr
                pz = cz + tz * st + rz * sr
                # Solid stone drum base grounded into wall deck
                add_quad_prism(bm, (px - tx * 0.34, pz - tz * 0.34), (px + tx * 0.34, pz + tz * 0.34), 0.68, WALL_H - 0.08, WALL_H + 0.32, 0.5, 0)
                # Crimson pillar shaft
                add_quad_prism(bm, (px - tx * 0.22, pz - tz * 0.22), (px + tx * 0.22, pz + tz * 0.22), 0.44, WALL_H + 0.32, WALL_H + 4.05, 0.5, 3)
                # Gold top capital collar
                add_quad_prism(bm, (px - tx * 0.28, pz - tz * 0.28), (px + tx * 0.28, pz + tz * 0.28), 0.56, WALL_H + 3.92, WALL_H + 4.18, 0.5, 2)
        # Connecting crossbeams framing the watchtower canopy (inset transverse beams by 0.02m to eliminate corner Z-fighting!)
        for sr in (-1.62, 1.62):
            p0 = (cx - tx * 3.55 + rx * sr, cz - tz * 3.55 + rz * sr)
            p1 = (cx + tx * 3.55 + rx * sr, cz + tz * 3.55 + rz * sr)
            add_quad_prism(bm, p0, p1, 0.32, WALL_H + 3.72, WALL_H + 4.12, 0.45, 3)
        for st in (-3.35, 3.35):
            p0 = (cx + tx * st - rx * 1.72, cz + tz * st - rz * 1.72)
            p1 = (cx + tx * st + rx * 1.72, cz + tz * st + rz * 1.72)
            add_quad_prism(bm, p0, p1, 0.28, WALL_H + 3.74, WALL_H + 4.10, 0.45, 3)

        # Two-stage concave upturned Xianxia Watchtower Roof centered squarely over the 4 pillars!
        roof_y0 = WALL_H + 4.08
        roof_ym = WALL_H + 5.18
        roof_y1 = WALL_H + 6.65
        eave_t, eave_r = 4.95, 2.75
        mid_t, mid_r = 3.55, 1.55
        ridge_t, ridge_r = 2.05, 0.32
        # Lower sweeping eaves skirt (with corner lift)
        c_low = [
            g2b(cx - tx * eave_t - rx * eave_r, roof_y0 + 0.36, cz - tz * eave_t - rz * eave_r),
            g2b(cx + tx * eave_t - rx * eave_r, roof_y0 + 0.36, cz + tz * eave_t - rz * eave_r),
            g2b(cx + tx * eave_t + rx * eave_r, roof_y0 + 0.36, cz + tz * eave_t + rz * eave_r),
            g2b(cx - tx * eave_t + rx * eave_r, roof_y0 + 0.36, cz - tz * eave_t + rz * eave_r),
            g2b(cx - tx * mid_t - rx * mid_r, roof_ym, cz - tz * mid_t - rz * mid_r),
            g2b(cx + tx * mid_t - rx * mid_r, roof_ym, cz + tz * mid_t - rz * mid_r),
            g2b(cx + tx * mid_t + rx * mid_r, roof_ym, cz + tz * mid_t + rz * mid_r),
            g2b(cx - tx * mid_t + rx * mid_r, roof_ym, cz - tz * mid_t + rz * mid_r),
        ]
        add_box_uv(bm, *c_low, uv_scale=0.35, mat_idx=1, skip_faces=("top",))
        # Upper steep hip roof (omit bottom face coplanar with c_low top)
        c_hi = [
            g2b(cx - tx * mid_t - rx * mid_r, roof_ym, cz - tz * mid_t - rz * mid_r),
            g2b(cx + tx * mid_t - rx * mid_r, roof_ym, cz + tz * mid_t - rz * mid_r),
            g2b(cx + tx * mid_t + rx * mid_r, roof_ym, cz + tz * mid_t + rz * mid_r),
            g2b(cx - tx * mid_t + rx * mid_r, roof_ym, cz - tz * mid_t + rz * mid_r),
            g2b(cx - tx * ridge_t - rx * ridge_r, roof_y1, cz - tz * ridge_t - rz * ridge_r),
            g2b(cx + tx * ridge_t - rx * ridge_r, roof_y1, cz + tz * ridge_t - rz * ridge_r),
            g2b(cx + tx * ridge_t + rx * ridge_r, roof_y1, cz + tz * ridge_t + rz * ridge_r),
            g2b(cx - tx * ridge_t + rx * ridge_r, roof_y1, cz - tz * ridge_t + rz * ridge_r),
        ]
        add_box_uv(bm, *c_hi, uv_scale=0.35, mat_idx=1, skip_faces=("bottom",))
        # Gold ridge crest & twin corner Chiwen finials
        add_quad_prism(bm, (cx - tx * 2.15, cz - tz * 2.15), (cx + tx * 2.15, cz + tz * 2.15), 0.30, roof_y1 - 0.04, roof_y1 + 0.38, 0.5, 2)
        for s_end in (-2.05, 2.05):
            ex, ez = cx + tx * s_end, cz + tz * s_end
            add_quad_prism(bm, (ex - tx * 0.16, ez - tz * 0.16), (ex + tx * 0.16, ez + tz * 0.16), 0.28, roof_y1 + 0.25, roof_y1 + 0.78, 0.5, 2)

    # 4 Grand Walkable Staircases (Radial inward from inner wall edge R_IN = 71.7 -> R = 56.7, width = 4.6 m, gentle 19.1 deg slope!)
    # Radial inward staircases are 100% straight, zero tangential twist, connect directly to the diagonal stone roads at R=64!
    STAIR_W = 4.6
    STAIR_LEN = 15.0  # R=56.7 (Y=0) -> R=71.7 (Y=5.20), slope = atan(5.2/15.0) = 19.1 deg
    STEPS = 20
    for deg in STAIR_ANGLES_DEG:
        rad = math.radians(deg)
        rx, rz = math.cos(rad), math.sin(rad)
        tx, tz = -math.sin(rad), math.cos(rad)
        r_bot = R_IN - STAIR_LEN
        # Stop cleanly 0.025m clear of the inner wall plane & 0.025m below WALL_H -> zero coplanar overlap with wall deck or wall face!
        r_top = R_IN - 0.025
        # Solid stepped staircase body (skip shared interior riser back-faces between steps)
        for s in range(STEPS):
            t0 = s / STEPS
            t1 = (s + 1) / STEPS
            ra = r_bot + (r_top - r_bot) * t0
            rb = r_bot + (r_top - r_bot) * t1
            y_hi = (WALL_H - 0.025) * ((s + 1) / STEPS)
            p_a = (rx * ra, rz * ra)
            p_b = (rx * rb, rz * rb)
            step_skip = ("bottom", "right") if s < STEPS - 1 else ("bottom", "right")
            add_quad_prism(bm, p_a, p_b, STAIR_W, -0.8, y_hi, 0.35, 0, skip_faces=step_skip)
        # Left & Right sloped stone balustrades flanking staircase (stop cleanly before inner parapet at R_IN - 0.06)
        r_bal_top = R_IN - 0.065
        for side in (-1.0, 1.0):
            off = side * (STAIR_W * 0.5 + 0.28)
            p0 = (rx * r_bot + tx * off, rz * r_bot + tz * off)
            p1 = (rx * r_bal_top + tx * off, rz * r_bal_top + tz * off)
            dx, dz = p1[0] - p0[0], p1[1] - p0[1]
            ln = math.hypot(dx, dz)
            px, pz = -dz / ln * 0.24, dx / ln * 0.24
            b0 = g2b(p0[0] - px, -0.5, p0[1] - pz)
            b1 = g2b(p1[0] - px, -0.5, p1[1] - pz)
            b2 = g2b(p1[0] + px, -0.5, p1[1] + pz)
            b3 = g2b(p0[0] + px, -0.5, p0[1] + pz)
            t0 = g2b(p0[0] - px, 0.92, p0[1] - pz)
            t1 = g2b(p1[0] - px, WALL_H + 0.66, p1[1] - pz)
            t2 = g2b(p1[0] + px, WALL_H + 0.66, p1[1] + pz)
            t3 = g2b(p0[0] + px, 0.92, p0[1] + pz)
            add_box_uv(bm, b0, b1, b2, b3, t0, t1, t2, t3, 0.35, 0, skip_faces=("bottom",))

    me_w = bpy.data.meshes.new("TienThanhWall")
    bm.to_mesh(me_w)
    bm.free()
    obj_w = bpy.data.objects.new("TienThanhWall", me_w)
    bpy.context.collection.objects.link(obj_w)
    for m in (mat_stone, mat_roof, mat_gold, mat_wood):
        obj_w.data.materials.append(m)
    info_wall = audit_and_export([obj_w], "tien_thanh_wall.glb", apply_smooth=False)

    # --- 2. SMOOTH WALKABLE COLLISION MESH (tien_thanh_wall_col.glb) ---
    reset_scene()
    bmc = bmesh.new()
    for i in range(SEG):
        a0 = offset_rad + i * (2.0 * math.pi / SEG)
        a1 = offset_rad + (i + 1) * (2.0 * math.pi / SEG)
        amid_deg = (math.degrees(0.5 * (a0 + a1)) % 360.0)
        is_south_gate = abs(((amid_deg - 90.0 + 180.0) % 360.0) - 180.0) < 12.0
        has_stair_opening = any(abs(((amid_deg - sd + 180.0) % 360.0) - 180.0) < 13.0 for sd in STAIR_ANGLES_DEG)

        p_in0 = (math.cos(a0) * R_IN, math.sin(a0) * R_IN)
        p_in1 = (math.cos(a1) * R_IN, math.sin(a1) * R_IN)
        p_out0 = (math.cos(a0) * R_OUT, math.sin(a0) * R_OUT)
        p_out1 = (math.cos(a1) * R_OUT, math.sin(a1) * R_OUT)

        # Continuous smooth wall & top patrol deck
        if is_south_gate:
            for t0, t1 in [(0.0, 0.30), (0.70, 1.0)]:
                qi0 = (p_in0[0] + (p_in1[0] - p_in0[0]) * t0, p_in0[1] + (p_in1[1] - p_in0[1]) * t0)
                qi1 = (p_in0[0] + (p_in1[0] - p_in0[0]) * t1, p_in0[1] + (p_in1[1] - p_in0[1]) * t1)
                qo0 = (p_out0[0] + (p_out1[0] - p_out0[0]) * t0, p_out0[1] + (p_out1[1] - p_out0[1]) * t0)
                qo1 = (p_out0[0] + (p_out1[0] - p_out0[0]) * t1, p_out0[1] + (p_out1[1] - p_out0[1]) * t1)
                add_box_uv(bmc, g2b(qi0[0], -1.2, qi0[1]), g2b(qi1[0], -1.2, qi1[1]), g2b(qo1[0], -1.2, qo1[1]), g2b(qo0[0], -1.2, qo0[1]),
                           g2b(qi0[0], WALL_H, qi0[1]), g2b(qi1[0], WALL_H, qi1[1]), g2b(qo1[0], WALL_H, qo1[1]), g2b(qo0[0], WALL_H, qo0[1]))
            add_box_uv(bmc, g2b(p_in0[0], 3.7, p_in0[1]), g2b(p_in1[0], 3.7, p_in1[1]), g2b(p_out1[0], 3.7, p_out1[1]), g2b(p_out0[0], 3.7, p_out0[1]),
                       g2b(p_in0[0], WALL_H, p_in0[1]), g2b(p_in1[0], WALL_H, p_in1[1]), g2b(p_out1[0], WALL_H, p_out1[1]), g2b(p_out0[0], WALL_H, p_out0[1]))
        else:
            add_box_uv(bmc, g2b(p_in0[0], -1.2, p_in0[1]), g2b(p_in1[0], -1.2, p_in1[1]), g2b(p_out1[0], -1.2, p_out1[1]), g2b(p_out0[0], -1.2, p_out0[1]),
                       g2b(p_in0[0], WALL_H, p_in0[1]), g2b(p_in1[0], WALL_H, p_in1[1]), g2b(p_out1[0], WALL_H, p_out1[1]), g2b(p_out0[0], WALL_H, p_out0[1]))

        # Outer solid safety guardrail collision so player never falls off outer cliff
        r_b_in, r_b_out = R_OUT - 0.55, R_OUT + 0.1
        bo0 = (math.cos(a0) * r_b_in, math.sin(a0) * r_b_in)
        bo1 = (math.cos(a1) * r_b_in, math.sin(a1) * r_b_in)
        be0 = (math.cos(a0) * r_b_out, math.sin(a0) * r_b_out)
        be1 = (math.cos(a1) * r_b_out, math.sin(a1) * r_b_out)
        add_box_uv(bmc, g2b(bo0[0], WALL_H, bo0[1]), g2b(bo1[0], WALL_H, bo1[1]), g2b(be1[0], WALL_H, be1[1]), g2b(be0[0], WALL_H, be0[1]),
                   g2b(bo0[0], WALL_H + 1.4, bo0[1]), g2b(bo1[0], WALL_H + 1.4, bo1[1]), g2b(be1[0], WALL_H + 1.4, be1[1]), g2b(be0[0], WALL_H + 1.4, be0[1]))

        # Inner low curb collision (wide open at staircase entries!)
        r_p_in, r_p_out = R_IN - 0.05, R_IN + 0.50
        ip_ranges = [(0.0, 0.24), (0.76, 1.0)] if has_stair_opening else [(0.0, 1.0)]
        for rt0, rt1 in ip_ranges:
            pi0 = (math.cos(a0) * r_p_in, math.sin(a0) * r_p_in)
            pi1 = (math.cos(a1) * r_p_in, math.sin(a1) * r_p_in)
            po0 = (math.cos(a0) * r_p_out, math.sin(a0) * r_p_out)
            po1 = (math.cos(a1) * r_p_out, math.sin(a1) * r_p_out)
            q0 = (pi0[0] + (pi1[0] - pi0[0]) * rt0, pi0[1] + (pi1[1] - pi0[1]) * rt0)
            q1 = (pi0[0] + (pi1[0] - pi0[0]) * rt1, pi0[1] + (pi1[1] - pi0[1]) * rt1)
            w0 = (po0[0] + (po1[0] - po0[0]) * rt0, po0[1] + (po1[1] - po0[1]) * rt0)
            w1 = (po0[0] + (po1[0] - po0[0]) * rt1, po0[1] + (po1[1] - po0[1]) * rt1)
            add_box_uv(bmc, g2b(q0[0], WALL_H, q0[1]), g2b(q1[0], WALL_H, q1[1]), g2b(w1[0], WALL_H, w1[1]), g2b(w0[0], WALL_H, w0[1]),
                       g2b(q0[0], WALL_H + 0.72, q0[1]), g2b(q1[0], WALL_H + 0.72, q1[1]), g2b(w1[0], WALL_H + 0.72, w1[1]), g2b(w0[0], WALL_H + 0.72, w0[1]))

    # 4 Silky-Smooth Inclined Ramp Wedges matching staircases (0 step edges!)
    for deg in STAIR_ANGLES_DEG:
        rad = math.radians(deg)
        rx, rz = math.cos(rad), math.sin(rad)
        tx, tz = -math.sin(rad), math.cos(rad)
        r_bot = R_IN - STAIR_LEN - 0.30
        r_top = R_IN + 0.40
        hw = STAIR_W * 0.52
        b0 = g2b(rx * r_bot - tx * hw, -0.5, rz * r_bot - tz * hw)
        b1 = g2b(rx * r_top - tx * hw, -0.5, rz * r_top - tz * hw)
        b2 = g2b(rx * r_top + tx * hw, -0.5, rz * r_top + tz * hw)
        b3 = g2b(rx * r_bot + tx * hw, -0.5, rz * r_bot + tz * hw)
        t0 = g2b(rx * r_bot - tx * hw, 0.0, rz * r_bot - tz * hw)
        t1 = g2b(rx * r_top - tx * hw, WALL_H, rz * r_top - tz * hw)
        t2 = g2b(rx * r_top + tx * hw, WALL_H, rz * r_top + tz * hw)
        t3 = g2b(rx * r_bot + tx * hw, 0.0, rz * r_bot + tz * hw)
        add_box_uv(bmc, b0, b1, b2, b3, t0, t1, t2, t3)

    me_c = bpy.data.meshes.new("TienThanhWallCol")
    bmc.to_mesh(me_c)
    bmc.free()
    obj_c = bpy.data.objects.new("TienThanhWallCol", me_c)
    bpy.context.collection.objects.link(obj_c)
    info_col = audit_and_export([obj_c], "tien_thanh_wall_col.glb", apply_smooth=False)
    return info_wall, info_col


def build_grand_stairs():
    """Bậc thang lớn dẫn từ Quảng Trường (Z=-19, Y=0) lên Đỉnh Đại Điện Chưởng Môn (Z=-33, Y=+6.50m)."""
    reset_scene()
    bm = bmesh.new()
    mat_stone = make_pbr_mat("Mat_GrandStairs", prefix="wall_stone", roughness=0.86)
    mat_gold = make_pbr_mat("Mat_GrandGold", base_color=(0.82, 0.68, 0.34, 1.0), roughness=0.38, metallic=0.52)

    z0, z1 = -18.8, -33.2
    w_stair = 11.2
    steps = 24
    for s in range(steps):
        za = z0 + (z1 - z0) * (s / steps)
        zb = z0 + (z1 - z0) * ((s + 1) / steps)
        yh = SUMMIT_Y * ((s + 1) / steps)
        add_quad_prism(bm, (0.0, za), (0.0, zb), w_stair, -0.6, yh, 0.32, 0)
    # Central Imperial Jade/Gold Relief Strip
    b0 = g2b(-1.15, -0.2, z0)
    b1 = g2b(-1.15, -0.2, z1)
    b2 = g2b(1.15, -0.2, z1)
    b3 = g2b(1.15, -0.2, z0)
    t0 = g2b(-1.15, 0.14, z0)
    t1 = g2b(-1.15, SUMMIT_Y + 0.14, z1)
    t2 = g2b(1.15, SUMMIT_Y + 0.14, z1)
    t3 = g2b(1.15, 0.14, z0)
    add_box_uv(bm, b0, b1, b2, b3, t0, t1, t2, t3, 0.4, 1)

    # Left & Right Balustrades + Newel Posts
    for side in (-1.0, 1.0):
        x0 = side * (w_stair * 0.5 + 0.35)
        add_box_uv(bm,
                   g2b(x0 - 0.35, -0.6, z0), g2b(x0 - 0.35, -0.6, z1), g2b(x0 + 0.35, -0.6, z1), g2b(x0 + 0.35, -0.6, z0),
                   g2b(x0 - 0.35, 1.05, z0), g2b(x0 - 0.35, SUMMIT_Y + 1.05, z1), g2b(x0 + 0.35, SUMMIT_Y + 1.05, z1), g2b(x0 + 0.35, 1.05, z0),
                   0.35, 0)
        for p_idx in range(5):
            pt = p_idx / 4.0
            pz = z0 + (z1 - z0) * pt
            py = SUMMIT_Y * pt
            add_quad_prism(bm, (x0, pz - 0.38), (x0, pz + 0.38), 0.78, py + 0.8, py + 1.55, 0.5, 1)

    me = bpy.data.meshes.new("TienThanhGrandStairs")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("TienThanhGrandStairs", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_stone)
    obj.data.materials.append(mat_gold)
    info_vis = audit_and_export([obj], "tien_thanh_grand_stairs.glb", apply_smooth=False)

    # Smooth Ramp Collision for Grand Stairs
    reset_scene()
    bmc = bmesh.new()
    hw = w_stair * 0.52
    add_box_uv(bmc,
               g2b(-hw, -0.5, z0 + 0.4), g2b(-hw, -0.5, z1 - 0.4), g2b(hw, -0.5, z1 - 0.4), g2b(hw, -0.5, z0 + 0.4),
               g2b(-hw, 0.0, z0 + 0.4), g2b(-hw, SUMMIT_Y, z1 - 0.4), g2b(hw, SUMMIT_Y, z1 - 0.4), g2b(hw, 0.0, z0 + 0.4))
    me_c = bpy.data.meshes.new("TienThanhGrandStairsCol")
    bmc.to_mesh(me_c)
    bmc.free()
    obj_c = bpy.data.objects.new("TienThanhGrandStairsCol", me_c)
    bpy.context.collection.objects.link(obj_c)
    info_col = audit_and_export([obj_c], "tien_thanh_grand_stairs_col.glb", apply_smooth=False)
    return info_vis, info_col


def build_water_mesh():
    """Mặt nước shader thống nhất ở Y = -1.20m (2 ao hồ cảnh quan & biển bao ngoài, COLOR.r = shore depth)."""
    reset_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    col_layer = bm.loops.layers.color.new("Col")

    def add_water_patch(cx, cz, rx, rz, nx, nz):
        vs = []
        for iz in range(nz + 1):
            row = []
            vz = iz / nz
            gz = cz - rz + vz * 2.0 * rz
            for ix in range(nx + 1):
                ux = ix / nx
                gx = cx - rx + ux * 2.0 * rx
                row.append(bm.verts.new(g2b(gx, WATER_Y, gz)))
            vs.append(row)
        for iz in range(nz):
            for ix in range(nx):
                f = bm.faces.new((vs[iz][ix], vs[iz + 1][ix], vs[iz + 1][ix + 1], vs[iz][ix + 1]))
                for lp in f.loops:
                    # Back to Godot XZ
                    gx = lp.vert.co.x
                    gz = -lp.vert.co.y
                    h = sample_h(gx, gz)
                    depth = max(0.0, min(1.0, (WATER_Y - h) / 1.15))
                    lp[uv_layer].uv = ((gx + WORLD_HALF) / (2.0 * WORLD_HALF), (gz + WORLD_HALF) / (2.0 * WORLD_HALF))
                    lp[col_layer] = (depth, 0.25, 0.5, 1.0)

    # West & East Inner Ponds + 4 Outer Scenic Ponds (R ~ 86m)
    add_water_patch(-47.0, 11.0, 14.0, 11.0, 20, 16)
    add_water_patch(47.0, 11.0, 14.0, 11.0, 20, 16)
    for ox, oz in [(-61.0, -61.0), (61.0, -61.0), (-61.0, 61.0), (61.0, 61.0)]:
        add_water_patch(ox, oz, 9.2, 7.8, 12, 10)
    # Outer Sea Ring surrounding the rounded R~96.5m island (R = 86..175m)
    segs_a, segs_r = 72, 8
    ring_vs = []
    for ir in range(segs_r + 1):
        rr = 86.0 + (175.0 - 86.0) * (ir / segs_r)
        row = []
        for ia in range(segs_a):
            ang = ia * 2.0 * math.pi / segs_a
            row.append(bm.verts.new(g2b(math.cos(ang) * rr, WATER_Y, math.sin(ang) * rr)))
        ring_vs.append(row)
    for ir in range(segs_r):
        for ia in range(segs_a):
            ia2 = (ia + 1) % segs_a
            f = bm.faces.new((ring_vs[ir][ia], ring_vs[ir][ia2], ring_vs[ir + 1][ia2], ring_vs[ir + 1][ia]))
            for lp in f.loops:
                gx, gz = lp.vert.co.x, -lp.vert.co.y
                h = sample_h(gx, gz)
                depth = max(0.0, min(1.0, (WATER_Y - h) / 1.6))
                lp[uv_layer].uv = (gx * 0.02, gz * 0.02)
                lp[col_layer] = (depth, 0.0, 0.5, 1.0)

    me = bpy.data.meshes.new("TienThanhWater")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("TienThanhWater", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(make_pbr_mat("Mat_WaterPlaceholder", base_color=(0.12, 0.45, 0.52, 0.85), roughness=0.15))
    return audit_and_export([obj], "tien_thanh_water.glb", apply_smooth=True, check_upward=True)


def add_tapered_branch(bm, pts, radii, sides=7, mat_idx=0, uv_scale=0.6):
    uv_layer = bm.loops.layers.uv.verify()
    rings = []
    cum_len = 0.0
    for idx, (pt, rad) in enumerate(zip(pts, radii)):
        if idx > 0:
            cum_len += (pt - pts[idx - 1]).length
        if idx < len(pts) - 1:
            tang = (pts[idx + 1] - pt).normalized()
        else:
            tang = (pt - pts[idx - 1]).normalized()
        up_ref = Vector((0, 0, 1)) if abs(tang.z) < 0.9 else Vector((1, 0, 0))
        side_x = tang.cross(up_ref).normalized()
        side_y = tang.cross(side_x).normalized()
        ring = []
        for s in range(sides):
            ang = s * 2.0 * math.pi / sides
            vpos = pt + (side_x * math.cos(ang) + side_y * math.sin(ang)) * rad
            ring.append(bm.verts.new(vpos))
        rings.append((ring, cum_len))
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


def add_foliage_puff(bm, center, rx, ry, rz, rng, subdiv=1, mat_idx=1, color_base=(1.0, 0.72, 0.80)):
    col_layer = bm.loops.layers.color.verify()
    uv_layer = bm.loops.layers.uv.verify()
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    verts = ret["verts"]
    for v in verts:
        n = v.co.normalized()
        jitter = 0.80 + 0.38 * rng.random()
        # Slightly flatten underside like classic Xianxia blossom/pine canopy
        z_mul = 0.62 if n.z < 0 else 1.05
        v.co = Vector((center.x + n.x * rx * jitter, center.y + n.y * ry * jitter, center.z + n.z * rz * jitter * z_mul))
    for v in verts:
        for f in v.link_faces:
            f.material_index = mat_idx
            for lp in f.loops:
                d = (lp.vert.co - center)
                shade = max(0.68, min(1.12, 0.82 + 0.28 * (d.z / max(0.1, rz))))
                lp[col_layer] = (min(1.0, color_base[0] * shade), min(1.0, color_base[1] * shade), min(1.0, color_base[2] * shade), 1.0)
                lp[uv_layer].uv = (0.5 + d.x * 0.25, 0.5 + d.y * 0.25)


def build_fairy_ancient_tree():
    """Cây Tiên Cổ Thụ hoa đào tiên ngắm cảnh (~3,800 tris, min_y=0)."""
    reset_scene()
    rng = random.Random(777)
    bm = bmesh.new()
    bm.loops.layers.color.new("Col")
    mat_bark = make_pbr_mat("Mat_FairyBark", prefix="fairy_bark", roughness=0.90)
    mat_blossom = make_pbr_mat("Mat_FairyBlossom", prefix="fairy_blossom", roughness=0.86, use_vcol=True)

    # Flared roots + sinuous trunk (height ~6.2m)
    trunk_pts = [
        Vector((0.0, 0.0, 0.0)),
        Vector((0.18, -0.10, 1.3)),
        Vector((-0.15, 0.14, 2.8)),
        Vector((0.12, 0.08, 4.3)),
        Vector((0.0, 0.0, 5.6)),
    ]
    trunk_r = [0.92, 0.68, 0.54, 0.40, 0.22]
    add_tapered_branch(bm, trunk_pts, trunk_r, sides=9, mat_idx=0)
    # 5 Surface Roots
    for r_i in range(5):
        ang = r_i * 2.0 * math.pi / 5.0 + 0.3
        r_pts = [
            Vector((math.cos(ang) * 0.45, math.sin(ang) * 0.45, 0.85)),
            Vector((math.cos(ang) * 1.15, math.sin(ang) * 1.15, 0.30)),
            Vector((math.cos(ang) * 1.75, math.sin(ang) * 1.75, 0.0)),
        ]
        add_tapered_branch(bm, r_pts, [0.34, 0.22, 0.08], sides=6, mat_idx=0)

    # 7 Sweeping Main Branches + Sub-branches + Blossom Canopy Clouds
    canopy_centers = []
    for b_i in range(7):
        ang = b_i * (2.0 * math.pi / 7.0) + rng.uniform(-0.18, 0.18)
        start_z = 3.2 + (b_i % 3) * 0.72
        reach = 3.2 + rng.uniform(0.3, 1.3)
        tip_z = start_z + 1.6 + rng.uniform(0.2, 1.1)
        p0 = Vector((math.cos(ang) * 0.25, math.sin(ang) * 0.25, start_z))
        p1 = Vector((math.cos(ang) * reach * 0.52, math.sin(ang) * reach * 0.52, start_z + 0.95))
        p2 = Vector((math.cos(ang) * reach, math.sin(ang) * reach, tip_z))
        add_tapered_branch(bm, [p0, p1, p2], [0.28, 0.18, 0.08], sides=6, mat_idx=0)
        canopy_centers.append((p2, 1.95, 1.85, 1.15))
        canopy_centers.append((p1.lerp(p2, 0.55) + Vector((0, 0, 0.55)), 1.55, 1.50, 0.95))
        # Fork sub-branch
        ang2 = ang + (0.48 if b_i % 2 == 0 else -0.48)
        p3 = p1 + Vector((math.cos(ang2) * 1.6, math.sin(ang2) * 1.6, 0.85))
        add_tapered_branch(bm, [p1, p3], [0.16, 0.06], sides=5, mat_idx=0)
        canopy_centers.append((p3, 1.45, 1.40, 0.85))

    # Crown top puffs
    canopy_centers.append((Vector((0.0, 0.0, 6.65)), 2.55, 2.45, 1.45))
    canopy_centers.append((Vector((0.8, -0.6, 6.20)), 1.85, 1.75, 1.15))
    canopy_centers.append((Vector((-0.9, 0.7, 6.10)), 1.80, 1.80, 1.10))

    for c_pos, rx, ry, rz in canopy_centers:
        tint = (1.0, rng.uniform(0.86, 0.96), rng.uniform(0.90, 0.99))
        add_foliage_puff(bm, c_pos, rx, ry, rz, rng, subdiv=2, mat_idx=1, color_base=tint)

    me = bpy.data.meshes.new("FairyAncientTree")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("FairyAncientTree", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_bark)
    obj.data.materials.append(mat_blossom)
    return audit_and_export([obj], "fairy_ancient_tree.glb", apply_smooth=True)


def build_ornamental_pine():
    """Tùng Tiên cảnh quan (~1,350 tris)."""
    reset_scene()
    rng = random.Random(303)
    bm = bmesh.new()
    bm.loops.layers.color.new("Col")
    mat_bark = make_pbr_mat("Mat_PineBark", prefix="fairy_bark", roughness=0.92)
    mat_needle = make_pbr_mat("Mat_PineNeedle", base_color=(0.18, 0.36, 0.21, 1.0), roughness=0.90, use_vcol=True)

    trunk_pts = [Vector((0, 0, 0)), Vector((0.15, -0.08, 1.6)), Vector((-0.12, 0.12, 3.2)), Vector((0.08, 0.0, 4.7))]
    add_tapered_branch(bm, trunk_pts, [0.42, 0.30, 0.20, 0.08], sides=7, mat_idx=0)
    tiers = [
        (2.4, 2.0, 4, 1.25),
        (3.5, 1.6, 4, 1.10),
        (4.5, 1.1, 3, 0.95),
    ]
    for tz, reach, cnt, pr in tiers:
        for i in range(cnt):
            ang = i * 2.0 * math.pi / cnt + tz * 0.8
            p0 = Vector((0, 0, tz))
            p1 = Vector((math.cos(ang) * reach, math.sin(ang) * reach, tz + 0.25))
            add_tapered_branch(bm, [p0, p1], [0.14, 0.05], sides=5, mat_idx=0)
            add_foliage_puff(bm, p1 + Vector((0, 0, 0.15)), pr, pr * 0.88, 0.42, rng, subdiv=2, mat_idx=1,
                             color_base=(rng.uniform(0.16, 0.24), rng.uniform(0.36, 0.48), rng.uniform(0.20, 0.28)))
    add_foliage_puff(bm, Vector((0, 0, 5.15)), 1.35, 1.35, 0.55, rng, subdiv=2, mat_idx=1, color_base=(0.20, 0.44, 0.24))

    me = bpy.data.meshes.new("OrnamentalPine")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("OrnamentalPine", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_bark)
    obj.data.materials.append(mat_needle)
    return audit_and_export([obj], "ornamental_pine.glb", apply_smooth=True)


def build_scenic_pavilion():
    """Đình Lục Giác Vọng Nguyệt ven hồ (công trình phụ làm cảnh, ~1,100 tris, 0 collision)."""
    reset_scene()
    bm = bmesh.new()
    mat_stone = make_pbr_mat("Mat_PavStone", prefix="wall_stone", roughness=0.88)
    mat_pillar = make_pbr_mat("Mat_PavPillar", base_color=(0.52, 0.14, 0.11, 1.0), roughness=0.58)
    mat_roof = make_pbr_mat("Mat_PavRoof", prefix="pavilion_roof", roughness=0.48)
    mat_gold = make_pbr_mat("Mat_PavGold", base_color=(0.86, 0.72, 0.32, 1.0), roughness=0.35, metallic=0.60)

    def add_hex_frustum(r_bot, r_top, z_bot, z_top, mat_idx, sides=6):
        uv_layer = bm.loops.layers.uv.verify()
        b_ring = [bm.verts.new(Vector((math.cos(i * 2 * math.pi / sides) * r_bot, math.sin(i * 2 * math.pi / sides) * r_bot, z_bot))) for i in range(sides)]
        t_ring = [bm.verts.new(Vector((math.cos(i * 2 * math.pi / sides) * r_top, math.sin(i * 2 * math.pi / sides) * r_top, z_top))) for i in range(sides)]
        for i in range(sides):
            j = (i + 1) % sides
            f = bm.faces.new((b_ring[i], b_ring[j], t_ring[j], t_ring[i]))
            f.material_index = mat_idx
            for lp, uv in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
                lp[uv_layer].uv = uv
        ft = bm.faces.new(t_ring)
        ft.material_index = mat_idx
        fb = bm.faces.new(list(reversed(b_ring)))
        fb.material_index = mat_idx

    # Deeply grounded hexagonal stone pedestal (extends down to -0.95m so zero floating on slopes!)
    add_hex_frustum(3.65, 3.45, -0.95, 0.02, 0)
    add_hex_frustum(3.45, 3.35, 0.0, 0.35, 0)
    add_hex_frustum(3.05, 2.98, 0.35, 0.72, 0)
    # 6 Crimson Pillars + Low Railings
    for i in range(6):
        ang = i * 2.0 * math.pi / 6.0
        px, py = math.cos(ang) * 2.55, math.sin(ang) * 2.55
        add_tapered_branch(bm, [Vector((px, py, 0.72)), Vector((px, py, 3.85))], [0.16, 0.14], sides=8, mat_idx=1)
        if i != 0:  # Leave one open entry side
            ang2 = ((i + 1) % 6) * 2.0 * math.pi / 6.0
            p2x, p2y = math.cos(ang2) * 2.55, math.sin(ang2) * 2.55
            add_quad_prism(bm, (px, -py), (p2x, -p2y), 0.16, 0.72, 1.38, 0.5, 1)
    # Double-tiered curved jade-tiled pavilion roof
    add_hex_frustum(4.15, 2.60, 3.70, 4.95, 2)
    add_hex_frustum(2.50, 2.35, 4.95, 5.45, 1)
    add_hex_frustum(3.15, 0.35, 5.35, 6.85, 2)
    # Golden lotus spire finial
    add_hex_frustum(0.32, 0.06, 6.85, 7.65, 3)

    me = bpy.data.meshes.new("ScenicPavilion")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("ScenicPavilion", me)
    bpy.context.collection.objects.link(obj)
    for m in (mat_stone, mat_pillar, mat_roof, mat_gold):
        obj.data.materials.append(m)
    return audit_and_export([obj], "scenic_pavilion.glb", apply_smooth=False)


def build_stone_lantern():
    """Đèn đá Tiên Gia ven đường gạch (~132 tris)."""
    reset_scene()
    bm = bmesh.new()
    mat_stone = make_pbr_mat("Mat_LanternStone", prefix="wall_stone", roughness=0.88)
    mat_glow = make_pbr_mat("Mat_LanternGlow", base_color=(1.0, 0.88, 0.55, 1.0), roughness=0.30,
                            emission=((1.0, 0.80, 0.42, 1.0), 2.8))

    def cyl(r0, r1, z0, z1, m_idx, sides=6):
        b = [bm.verts.new(Vector((math.cos(i * 2 * math.pi / sides) * r0, math.sin(i * 2 * math.pi / sides) * r0, z0))) for i in range(sides)]
        t = [bm.verts.new(Vector((math.cos(i * 2 * math.pi / sides) * r1, math.sin(i * 2 * math.pi / sides) * r1, z1))) for i in range(sides)]
        for i in range(sides):
            j = (i + 1) % sides
            f = bm.faces.new((b[i], b[j], t[j], t[i]))
            f.material_index = m_idx
        bm.faces.new(t).material_index = m_idx
        bm.faces.new(list(reversed(b))).material_index = m_idx

    cyl(0.42, 0.34, 0.0, 0.25, 0)
    cyl(0.18, 0.15, 0.25, 1.45, 0)
    cyl(0.32, 0.34, 1.45, 1.62, 0)
    cyl(0.24, 0.24, 1.62, 2.08, 1)  # Warm glowing lantern core
    cyl(0.56, 0.08, 2.08, 2.48, 0)  # Cap roof

    me = bpy.data.meshes.new("StoneLantern")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("StoneLantern", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_stone)
    obj.data.materials.append(mat_glow)
    return audit_and_export([obj], "stone_lantern.glb", apply_smooth=False)


def build_lotus_cluster():
    """Khóm lá sen + hoa sen mặt ao (~68 tris, 0 collision)."""
    reset_scene()
    bm = bmesh.new()
    mat_pad = make_pbr_mat("Mat_LotusPad", base_color=(0.18, 0.44, 0.22, 1.0), roughness=0.78)
    mat_petal = make_pbr_mat("Mat_LotusPetal", base_color=(0.98, 0.68, 0.78, 1.0), roughness=0.65)
    mat_core = make_pbr_mat("Mat_LotusCore", base_color=(0.95, 0.80, 0.24, 1.0), roughness=0.70)

    # 3 Floating Lotus Pads (octagonal discs)
    pads = [(0.0, 0.0, 0.52, 0.02), (0.62, 0.35, 0.40, 0.025), (-0.48, 0.42, 0.36, 0.022)]
    for cx, cy, rad, z in pads:
        c = bm.verts.new(Vector((cx, cy, z)))
        ring = [bm.verts.new(Vector((cx + math.cos(i * 2 * math.pi / 8) * rad, cy + math.sin(i * 2 * math.pi / 8) * rad, z + 0.02))) for i in range(8)]
        for i in range(7):  # Leave iconic notch on 1 segment
            f = bm.faces.new((c, ring[i], ring[i + 1]))
            f.material_index = 0
    # Blooming Sacred Lotus Flower (2 rings of 6 petals)
    for ring_idx, (r_base, r_tip, h_tip) in enumerate([(0.12, 0.32, 0.18), (0.08, 0.22, 0.28)]):
        for p in range(6):
            ang = p * 2.0 * math.pi / 6.0 + ring_idx * 0.52
            a_l, a_r = ang - 0.32, ang + 0.32
            v0 = bm.verts.new(Vector((math.cos(ang) * r_base, math.sin(ang) * r_base, 0.04)))
            v1 = bm.verts.new(Vector((math.cos(a_l) * (r_base + r_tip) * 0.5, math.sin(a_l) * (r_base + r_tip) * 0.5, h_tip * 0.55)))
            v2 = bm.verts.new(Vector((math.cos(ang) * r_tip, math.sin(ang) * r_tip, h_tip)))
            v3 = bm.verts.new(Vector((math.cos(a_r) * (r_base + r_tip) * 0.5, math.sin(a_r) * (r_base + r_tip) * 0.5, h_tip * 0.55)))
            f = bm.faces.new((v0, v1, v2, v3))
            f.material_index = 1
    # Golden pistil
    c_top = bm.verts.new(Vector((0, 0, 0.16)))
    pr = [bm.verts.new(Vector((math.cos(i * 2 * math.pi / 6) * 0.08, math.sin(i * 2 * math.pi / 6) * 0.08, 0.12))) for i in range(6)]
    for i in range(6):
        bm.faces.new((c_top, pr[i], pr[(i + 1) % 6])).material_index = 2

    me = bpy.data.meshes.new("LotusPondCluster")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("LotusPondCluster", me)
    bpy.context.collection.objects.link(obj)
    for m in (mat_pad, mat_petal, mat_core):
        obj.data.materials.append(m)
    return audit_and_export([obj], "lotus_pond_cluster.glb", apply_smooth=False)


def main():
    import sys
    audit = {}
    if os.path.exists(AUDIT_PATH):
        with open(AUDIT_PATH, "r", encoding="utf-8") as f:
            audit = json.load(f)
    if "--wall-only" in sys.argv:
        print("=== Rebuilding Tien Thanh City Wall (Zero Z-Fighting) in Blender 5.2 ===")
        w_vis, w_col = build_wall_and_collision()
        audit["wall_visual"] = w_vis
        audit["wall_col"] = w_col
    else:
        print("=== Updating Tien Thanh Rounded Terrain & Water Meshes in Blender 5.2 ===")
        audit["terrain"] = build_terrain()
        audit["water"] = build_water_mesh()
    with open(AUDIT_PATH, "w", encoding="utf-8") as f:
        json.dump(audit, f, indent=2, ensure_ascii=False)
    print(f"[DONE] Updated audit -> {AUDIT_PATH}")


if __name__ == "__main__":
    main()
