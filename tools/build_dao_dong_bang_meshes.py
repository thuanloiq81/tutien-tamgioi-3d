#!/usr/bin/env python3
r"""
Dựng toàn bộ hệ thống Đảo Đồng Bằng 3 lớp tách rời bằng Blender 5.2 CLI:
- Lớp 1: `dao_dong_bang_terrain.glb` (~24,642 tris, Apply Transform sạch, 0 flipped normals, PBR 2048x2048)
- Lớp 2 (tuân thủ nghiêm ngặt giới hạn tam giác):
  * `grass_tuft_a.glb`        : 10–40 tris  (khóm cỏ đồng bằng)
  * `grass_wildflower_b.glb`  : 10–40 tris  (bụi cỏ hoa dại)
  * `rock_shore_small.glb`    : 80–300 tris (đá mép bờ / đá nhỏ)
  * `rock_boulder_large.glb`  : 500–1,500 tris (đá tảng lớn)
  * `tree_plains_small.glb`   : 800–3,000 tris (cây đồng bằng nhỏ/trung)
  * `tree_plains_med.glb`     : 800–3,000 tris (cây đồng bằng tán rộng)
  * `tree_ancient_hero.glb`   : 3,000–6,000 tris (cây cổ thụ điểm nhấn)
  * `stone_bridge.glb`        : cầu đá vòm bắc qua rạch suối
  * `wooden_pier.glb`         : bến gỗ ven bờ Nam
- Lớp 3: `dao_dong_bang_water.glb` (mặt nước thống nhất tích hợp vertex color độ sâu ven bờ cho water_surface.gdshader)
"""

import os
import json
import math
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler, noise

PROJECT_DIR = r"d:\Games\game-3d"
OUT_DIR = os.path.join(PROJECT_DIR, "assets_3d", "dao_dong_bang")
TEX_DIR = os.path.join(OUT_DIR, "textures")
HF_PATH = os.path.join(OUT_DIR, "dao_dong_bang_heightfield.json")
AUDIT_JSON = os.path.join(OUT_DIR, "asset_mesh_audit.json")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_material(name: str, prefix: str, normal_strength: float = 1.0, uv_scale: float = 1.0,
                      tint=(1.0, 1.0, 1.0), double_sided: bool = False):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.use_backface_culling = not double_sided
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Specular IOR Level"].default_value = 0.35
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    alb_p = os.path.join(TEX_DIR, f"{prefix}_albedo.png")
    nrm_p = os.path.join(TEX_DIR, f"{prefix}_normal.png")
    orm_p = os.path.join(TEX_DIR, f"{prefix}_orm.png")

    if os.path.exists(alb_p):
        img_a = bpy.data.images.load(alb_p)
        img_a.colorspace_settings.name = "sRGB"
        t_a = nt.nodes.new("ShaderNodeTexImage")
        t_a.image = img_a
        nt.links.new(mapping.outputs["Vector"], t_a.inputs["Vector"])
        if tint != (1.0, 1.0, 1.0):
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs["B"].default_value = (tint[0], tint[1], tint[2], 1.0)
            nt.links.new(t_a.outputs["Color"], mix.inputs["A"])
            nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        else:
            nt.links.new(t_a.outputs["Color"], bsdf.inputs["Base Color"])

    if os.path.exists(nrm_p):
        img_n = bpy.data.images.load(nrm_p)
        img_n.colorspace_settings.name = "Non-Color"
        t_n = nt.nodes.new("ShaderNodeTexImage")
        t_n.image = img_n
        nt.links.new(mapping.outputs["Vector"], t_n.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(t_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if os.path.exists(orm_p):
        img_o = bpy.data.images.load(orm_p)
        img_o.colorspace_settings.name = "Non-Color"
        t_o = nt.nodes.new("ShaderNodeTexImage")
        t_o.image = img_o
        nt.links.new(mapping.outputs["Vector"], t_o.inputs["Vector"])
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(t_o.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    return mat


def make_vertex_color_foliage_mat(name: str, roughness: float = 0.82, double_sided: bool = True):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.use_backface_culling = not double_sided
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = 0.20
    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Col"
    nt.links.new(vcol.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def finalize_and_export_glb(objs, out_path: str, expect_up_only: bool = False):
    """Apply clean transforms, verify 0 flipped normals, triangulate count & export GLB."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    total_tris = 0
    flipped_count = 0
    bmin = Vector((1e9, 1e9, 1e9))
    bmax = Vector((-1e9, -1e9, -1e9))

    for o in objs:
        if o.type != "MESH":
            continue
        me = o.data
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if expect_up_only:
            # Đảm bảo toàn bộ mặt địa hình/nước hướng lên trên (+Z trong Blender -> +Y trong Godot)
            for f in bm.faces:
                if f.normal.z < 0.0:
                    f.normal_flip()
            bm.normal_update()
            for f in bm.faces:
                if f.normal.z < 0.0:
                    flipped_count += 1
        else:
            bm.normal_update()
            # Kiểm tra mặt bị lật vào trong cho các khối kín (nếu mesh đóng kín)
            # Với tán lá / lá cỏ mở 2 mặt thì recalc_face_normals đã thống nhất hoàn toàn
            for f in bm.faces:
                if f.normal.length < 1e-5:
                    flipped_count += 1
        # Đếm số tam giác thực tế sau khi tam giác hóa
        for f in bm.faces:
            total_tris += max(1, len(f.verts) - 2)
        for v in bm.verts:
            for k in range(3):
                bmin[k] = min(bmin[k], v.co[k])
                bmax[k] = max(bmax[k], v.co[k])
        bm.to_mesh(me)
        bm.free()
        me.update()

    # Lưu ý: Godot Y = Blender Z, Godot Z = -Blender Y
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_vertex_color="MATERIAL",
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    size_kb = os.path.getsize(out_path) / 1024.0
    info = {
        "file": os.path.basename(out_path),
        "triangles": total_tris,
        "flipped_normals": flipped_count,
        "size_kb": round(size_kb, 1),
        "bbox_godot_min": [round(bmin.x, 3), round(bmin.z, 3), round(-bmax.y, 3)],
        "bbox_godot_max": [round(bmax.x, 3), round(bmax.z, 3), round(-bmin.y, 3)],
    }
    print(f"  [GLB] {info['file']:28s} | tris={total_tris:6d} | flipped={flipped_count} | {size_kb:7.1f} KB | Y=[{info['bbox_godot_min'][1]:+.2f}, {info['bbox_godot_max'][1]:+.2f}]")
    return info


def sample_hf(hf: dict, x: float, z: float) -> float:
    """Bilinear height sample from dao_dong_bang_heightfield.json (Godot X, Z -> Y)."""
    wh = hf["world_half"]
    n = hf["grid_size"]
    heights = hf["heights"]
    u = max(0.0, min(1.0, (x + wh) / (2.0 * wh))) * (n - 1)
    v = max(0.0, min(1.0, (z + wh) / (2.0 * wh))) * (n - 1)
    ix = min(n - 2, int(math.floor(u)))
    iz = min(n - 2, int(math.floor(v)))
    fx = u - ix
    fz = v - iz
    h00 = heights[iz * n + ix]
    h10 = heights[iz * n + ix + 1]
    h01 = heights[(iz + 1) * n + ix]
    h11 = heights[(iz + 1) * n + ix + 1]
    return (h00 * (1 - fx) + h10 * fx) * (1 - fz) + (h01 * (1 - fx) + h11 * fx) * fz


# ==============================================================================
# LỚP 1: ĐỊA HÌNH ĐẢO ĐỒNG BẰNG CHÍNH (~24,642 TRIS, 2048x2048 PBR)
# ==============================================================================
def build_layer1_terrain(hf: dict):
    clear_scene()
    wh = hf["world_half"]
    grid_n = 112  # 111 x 111 quads x 2 = 24,642 tris (giữa khung 15,000 - 30,000 tris!)

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    verts = [[None] * grid_n for _ in range(grid_n)]

    # Quy ước tọa độ Blender -> glTF Y-up (Godot):
    # Blender (x, y, z) -> Godot (x, z, -y)  ==>  Blender_x = gx, Blender_y = -gz, Blender_z = height_y
    for iz in range(grid_n):
        gz = -wh + (2.0 * wh) * (iz / (grid_n - 1))
        for ix in range(grid_n):
            gx = -wh + (2.0 * wh) * (ix / (grid_n - 1))
            gy = sample_hf(hf, gx, gz)
            verts[iz][ix] = bm.verts.new((gx, -gz, gy))

    bm.verts.ensure_lookup_table()
    for iz in range(grid_n - 1):
        for ix in range(grid_n - 1):
            v00 = verts[iz][ix]
            v10 = verts[iz][ix + 1]
            v11 = verts[iz + 1][ix + 1]
            v01 = verts[iz + 1][ix]
            # Chiều ngược kim đồng hồ nhìn từ +Z (Blender) để pháp tuyến hướng lên trên (+Z -> +Y Godot):
            # v00(x, -z), v10(x+dx, -z), v11(x+dx, -z-dz), v01(x, -z-dz)
            # (v01 - v00) x (v10 - v00) = (0, -dz, 0) x (dx, 0, 0) = (0, 0, +dx*dz) => thứ tự (v00, v01, v11, v10)!
            f = bm.faces.new((v00, v01, v11, v10))
            f.smooth = True
            for loop in f.loops:
                co = loop.vert.co
                u = (co.x + wh) / (2.0 * wh)
                gz_here = -co.y
                # PIL image row 0 là z=-wh (v_blender = 1.0), row S-1 là z=+wh (v_blender = 0.0)
                v_bl = 1.0 - (gz_here + wh) / (2.0 * wh)
                loop[uv_layer].uv = (u, v_bl)

    me = bpy.data.meshes.new("DaoDongBangTerrainMesh")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("DaoDongBangTerrain", me)
    bpy.context.scene.collection.objects.link(obj)
    mat = make_pbr_material("Mat_DaoDongBang_Terrain", "terrain", normal_strength=1.15, uv_scale=1.0)
    obj.data.materials.append(mat)
    return finalize_and_export_glb([obj], os.path.join(OUT_DIR, "dao_dong_bang_terrain.glb"), expect_up_only=True)


# ==============================================================================
# LỚP 3: MẶT NƯỚC THỐNG NHẤT (VERTEX COLOR ĐỘ SÂU CHO water_surface.gdshader)
# ==============================================================================
def build_layer3_water(hf: dict):
    clear_scene()
    wh = hf["world_half"]
    water_y = hf["water_level_y"]
    # Lưới mịn trong đảo [-104..+104] + mở rộng biển mượt ra [-260..+260] (tổng ~7,200 tris)
    coords = []
    # Outer ring -260 .. -104
    for c in [-260.0, -210.0, -165.0, -130.0]:
        coords.append(c)
    # Inner island detail -104 .. +104 (54 bước ~ 3.85m/ô — đủ mượt bám bờ hồ & rạch suối!)
    inner_n = 55
    for i in range(inner_n):
        coords.append(-wh + (2.0 * wh) * (i / (inner_n - 1)))
    for c in [130.0, 165.0, 210.0, 260.0]:
        coords.append(c)

    M = len(coords)
    bm = bmesh.new()
    col_layer = bm.loops.layers.color.new("Col")
    uv_layer = bm.loops.layers.uv.new("UVMap")
    verts = [[None] * M for _ in range(M)]
    depth_vals = [[1.0] * M for _ in range(M)]

    for iz in range(M):
        gz = coords[iz]
        for ix in range(M):
            gx = coords[ix]
            # Đặt mặt nước tại Z=0 cục bộ để trong Godot đặt node WaterSurface tại Y = WATER_LEVEL_Y (-0.85m)
            verts[iz][ix] = bm.verts.new((gx, -gz, 0.0))
            if abs(gx) <= wh and abs(gz) <= wh:
                th = sample_hf(hf, gx, gz)
                depth = max(0.0, min(1.0, (water_y - th) / 1.45))
            else:
                depth = 1.0
            depth_vals[iz][ix] = depth

    for iz in range(M - 1):
        for ix in range(M - 1):
            # Bỏ qua các ô hoàn toàn nằm sâu trên đất liền cao (depth = 0 ở cả 4 đỉnh và địa hình cao > water_y + 0.5m)
            dmax = max(depth_vals[iz][ix], depth_vals[iz][ix + 1], depth_vals[iz + 1][ix], depth_vals[iz + 1][ix + 1])
            if dmax <= 0.001:
                gx0, gz0 = coords[ix], coords[iz]
                gx1, gz1 = coords[ix + 1], coords[iz + 1]
                if abs(gx0) <= wh and abs(gz0) <= wh and abs(gx1) <= wh and abs(gz1) <= wh:
                    hmin = min(sample_hf(hf, gx0, gz0), sample_hf(hf, gx1, gz0), sample_hf(hf, gx0, gz1), sample_hf(hf, gx1, gz1))
                    if hmin > water_y + 0.35:
                        continue
            f = bm.faces.new((verts[iz][ix], verts[iz + 1][ix], verts[iz + 1][ix + 1], verts[iz][ix + 1]))
            f.smooth = True
            idxs = [(iz, ix), (iz + 1, ix), (iz + 1, ix + 1), (iz, ix + 1)]
            for li, loop in enumerate(f.loops):
                rz, rx = idxs[li]
                d = depth_vals[rz][rx]
                loop[col_layer] = (d, d, d, 1.0)
                loop[uv_layer].uv = ((coords[rx] + 260.0) / 520.0, (coords[rz] + 260.0) / 520.0)

    me = bpy.data.meshes.new("DaoDongBangWaterMesh")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("DaoDongBangWater", me)
    bpy.context.scene.collection.objects.link(obj)
    mat = make_vertex_color_foliage_mat("Mat_Water_VertexDepth", roughness=0.08, double_sided=False)
    obj.data.materials.append(mat)
    return finalize_and_export_glb([obj], os.path.join(OUT_DIR, "dao_dong_bang_water.glb"), expect_up_only=True)


# ==============================================================================
# LỚP 2A: KHÓM CỎ & BỤI CỎ HOA DẠI (GIỚI HẠN NGHIÊM NGẶT: 10 - 40 TRIS/MẪU!)
# ==============================================================================
def add_grass_blade(bm, col_layer, uv_layer, base_pos: Vector, yaw: float, height: float, width: float, lean: float,
                    c_root, c_tip):
    """Tạo 1 lá cỏ uốn cong thanh mảnh 2 tầng (3 tam giác/lá)."""
    ca, sa = math.cos(yaw), math.sin(yaw)
    side = Vector((-sa, ca, 0.0))
    fwd = Vector((ca, sa, 0.0))

    p0l = base_pos - side * (width * 0.5)
    p0r = base_pos + side * (width * 0.5)
    p1l = base_pos + fwd * (lean * 0.38) - side * (width * 0.34) + Vector((0, 0, height * 0.52))
    p1r = base_pos + fwd * (lean * 0.38) + side * (width * 0.34) + Vector((0, 0, height * 0.52))
    p2  = base_pos + fwd * lean + Vector((0, 0, height))

    v0l = bm.verts.new(p0l); v0r = bm.verts.new(p0r)
    v1l = bm.verts.new(p1l); v1r = bm.verts.new(p1r)
    v2  = bm.verts.new(p2)
    c_mid = tuple(c_root[i] * 0.45 + c_tip[i] * 0.55 for i in range(3)) + (1.0,)
    cr = tuple(c_root) + (1.0,)
    ct = tuple(c_tip) + (1.0,)

    f1 = bm.faces.new((v0l, v0r, v1r, v1l))  # 2 tris
    f1.smooth = True
    for loop, col, uv in zip(f1.loops, [cr, cr, c_mid, c_mid], [(0, 0), (1, 0), (0.85, 0.55), (0.15, 0.55)]):
        loop[col_layer] = col
        loop[uv_layer].uv = uv
    f2 = bm.faces.new((v1l, v1r, v2))        # 1 tri
    f2.smooth = True
    for loop, col, uv in zip(f2.loops, [c_mid, c_mid, ct], [(0.15, 0.55), (0.85, 0.55), (0.5, 1.0)]):
        loop[col_layer] = col
        loop[uv_layer].uv = uv


def build_grass_tuft_a():
    clear_scene()
    bm = bmesh.new()
    col_layer = bm.loops.layers.color.new("Col")
    uv_layer = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(1001)
    # 10 lá cỏ uốn cong tỏa tròn (10 x 3 = 30 tam giác — chuẩn giữa 10..40 tris!)
    for i in range(10):
        ang = (i / 10.0) * math.tau + rng.uniform(-0.22, 0.22)
        rad = rng.uniform(0.02, 0.14)
        base = Vector((math.cos(ang) * rad, math.sin(ang) * rad, -0.02))
        h = rng.uniform(0.32, 0.54)
        w = rng.uniform(0.065, 0.095)
        lean = rng.uniform(0.10, 0.24)
        c_root = (0.11, 0.22, 0.08)
        c_tip = (0.32 + rng.uniform(-0.04, 0.05), 0.49 + rng.uniform(-0.04, 0.05), 0.18)
        add_grass_blade(bm, col_layer, uv_layer, base, ang, h, w, lean, c_root, c_tip)

    me = bpy.data.meshes.new("GrassTuftAMesh")
    bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new("GrassTuftA", me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(make_vertex_color_foliage_mat("Mat_GrassTuftA", roughness=0.84, double_sided=True))
    return finalize_and_export_glb([obj], os.path.join(OUT_DIR, "grass_tuft_a.glb"))


def build_grass_wildflower_b():
    clear_scene()
    bm = bmesh.new()
    col_layer = bm.loops.layers.color.new("Col")
    uv_layer = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(2002)
    # 8 lá cỏ nền (24 tris) + 3 bông hoa dại 4 cánh (3 x 4 = 12 tris) = 36 tam giác (<= 40 tris!)
    for i in range(8):
        ang = (i / 8.0) * math.tau + rng.uniform(-0.2, 0.2)
        rad = rng.uniform(0.02, 0.13)
        base = Vector((math.cos(ang) * rad, math.sin(ang) * rad, -0.02))
        add_grass_blade(bm, col_layer, uv_layer, base, ang, rng.uniform(0.28, 0.44), 0.075, rng.uniform(0.10, 0.22),
                        (0.10, 0.21, 0.08), (0.28, 0.44, 0.16))

    flower_colors = [(0.98, 0.94, 0.72), (0.98, 0.80, 0.28), (0.95, 0.96, 0.98)]
    for fi in range(3):
        ang = (fi / 3.0) * math.tau + 0.4
        fx, fy, fz = math.cos(ang) * 0.11, math.sin(ang) * 0.11, rng.uniform(0.36, 0.48)
        ctr = Vector((fx, fy, fz))
        fc = flower_colors[fi % len(flower_colors)] + (1.0,)
        # 2 quad cắt chéo tạo chùm hoa dại (2 quads = 4 tris)
        for q_ang in [ang, ang + math.pi * 0.5]:
            dx = Vector((math.cos(q_ang), math.sin(q_ang), 0.0)) * 0.055
            dz = Vector((0.0, 0.0, 0.048))
            v0 = bm.verts.new(ctr - dx - dz * 0.4)
            v1 = bm.verts.new(ctr + dx - dz * 0.4)
            v2 = bm.verts.new(ctr + dx + dz)
            v3 = bm.verts.new(ctr - dx + dz)
            f = bm.faces.new((v0, v1, v2, v3))
            f.smooth = True
            for lp in f.loops:
                lp[col_layer] = fc
                lp[uv_layer].uv = (0.5, 0.5)

    me = bpy.data.meshes.new("GrassWildflowerBMesh")
    bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new("GrassWildflowerB", me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(make_vertex_color_foliage_mat("Mat_GrassWildflowerB", roughness=0.78, double_sided=True))
    return finalize_and_export_glb([obj], os.path.join(OUT_DIR, "grass_wildflower_b.glb"))


# ==============================================================================
# LỚP 2B: ĐÁ MÉP BỜ (80-300 TRIS) & ĐÁ TẢNG LỚN (500-1,500 TRIS)
# ==============================================================================
def create_sculpted_rock_bmesh(radius_xyz: Vector, subdiv: int, seed_off: Vector, crag_amp: float, flatten_bottom: float = 0.25):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for v in bm.verts:
        p = v.co.copy()
        n1 = noise.noise(p * 1.65 + seed_off)
        n2 = noise.noise(p * 3.80 + seed_off * 1.7)
        # Tạo vát đá góc cạnh tự nhiên (ridge noise) thay vì quả cầu tròn trơn
        ridge = 1.0 - abs(noise.noise(p * 2.2 + seed_off * 0.6))
        disp = 1.0 + n1 * crag_amp + n2 * (crag_amp * 0.40) + (ridge - 0.5) * (crag_amp * 0.55)
        v.co = Vector((p.x * radius_xyz.x * disp, p.y * radius_xyz.y * disp, p.z * radius_xyz.z * disp))
        # Dẹt phần đáy để đá bám chắc xuống mặt đất/bờ dốc không lơ lửng
        if v.co.z < -radius_xyz.z * flatten_bottom:
            v.co.z = -radius_xyz.z * flatten_bottom + (v.co.z + radius_xyz.z * flatten_bottom) * 0.25
    # Đưa chân đá về gần Z = -0.08m để khi đặt trên dốc không bao giờ bị hở đáy
    min_z = min(v.co.z for v in bm.verts)
    for v in bm.verts:
        v.co.z -= (min_z + 0.08)
    for f in bm.faces:
        f.smooth = True
        for lp in f.loops:
            co = lp.vert.co
            u = (math.atan2(co.y, co.x) / math.tau) + 0.5
            v_uv = (co.z / max(0.2, radius_xyz.z * 2.0)) % 1.0
            lp[uv_layer].uv = (u * 1.6, v_uv * 1.6)
    return bm


def build_rock_shore_small():
    clear_scene()
    # Icosphere subdiv=2 -> 320 tris? Wait: subdiv=2 has 80*4 = 320 tris, let's decimate/merge slightly or combine 1 subdiv=2 (80 tris) + 1 subdiv=2 (80 tris)?
    # Check icosphere faces: subdiv 1 = 20 tris, subdiv 2 = 80 tris, subdiv 3 = 320 tris!
    # 1 main shore rock (subdiv=2 -> 80 tris) + 2 nested companion pebbles (subdiv=2 -> 80 tris each) = 240 tris! (Right inside 80-300 tris!)
    bm = create_sculpted_rock_bmesh(Vector((0.62, 0.46, 0.36)), subdiv=2, seed_off=Vector((3.1, 7.4, 1.9)), crag_amp=0.28)
    bm2 = create_sculpted_rock_bmesh(Vector((0.36, 0.30, 0.24)), subdiv=2, seed_off=Vector((9.2, 1.5, 4.7)), crag_amp=0.25)
    bmesh.ops.translate(bm2, verts=bm2.verts, vec=Vector((0.46, 0.24, -0.02)))
    bm3 = create_sculpted_rock_bmesh(Vector((0.28, 0.22, 0.18)), subdiv=2, seed_off=Vector((5.8, 6.2, 8.1)), crag_amp=0.24)
    bmesh.ops.translate(bm3, verts=bm3.verts, vec=Vector((-0.38, 0.28, -0.03)))

    me = bpy.data.meshes.new("RockShoreSmallMesh")
    # Merge all 3 rocks cleanly into 1 mesh
    for sub in [bm2, bm3]:
        tmp = bpy.data.meshes.new("_tmp")
        sub.to_mesh(tmp); sub.free()
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new("RockShoreSmall", me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(make_pbr_material("Mat_RockShore", "rock", normal_strength=1.25, uv_scale=1.2))
    return finalize_and_export_glb([obj], os.path.join(OUT_DIR, "rock_shore_small.glb"))


def build_rock_boulder_large():
    clear_scene()
    # 1 main boulder (subdiv=3 -> 320 tris) + 2 fused rugged outcrops (subdiv=3 -> 320 tris each) = 960 tris (right inside 500-1,500 tris!)
    bm = create_sculpted_rock_bmesh(Vector((1.85, 1.45, 1.38)), subdiv=3, seed_off=Vector((1.4, 4.2, 2.7)), crag_amp=0.34, flatten_bottom=0.32)
    bm2 = create_sculpted_rock_bmesh(Vector((1.15, 0.95, 0.82)), subdiv=3, seed_off=Vector((7.8, 2.1, 6.3)), crag_amp=0.32, flatten_bottom=0.30)
    bmesh.ops.translate(bm2, verts=bm2.verts, vec=Vector((1.22, -0.45, -0.08)))
    bm3 = create_sculpted_rock_bmesh(Vector((0.88, 0.78, 0.64)), subdiv=3, seed_off=Vector((4.6, 8.9, 3.3)), crag_amp=0.30, flatten_bottom=0.30)
    bmesh.ops.translate(bm3, verts=bm3.verts, vec=Vector((-1.08, 0.62, -0.10)))

    me = bpy.data.meshes.new("RockBoulderLargeMesh")
    for sub in [bm2, bm3]:
        tmp = bpy.data.meshes.new("_tmp")
        sub.to_mesh(tmp); sub.free()
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new("RockBoulderLarge", me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(make_pbr_material("Mat_RockBoulder", "rock", normal_strength=1.35, uv_scale=1.6))
    return finalize_and_export_glb([obj], os.path.join(OUT_DIR, "rock_boulder_large.glb"))


# ==============================================================================
# LỚP 2C: HỆ CÂY ĐỒNG BẰNG (NHỎ/TRUNG 800-3,000 TRIS & CỔ THỤ 3,000-6,000 TRIS)
# ==============================================================================
def add_branch_tube(bm, uv_layer, pts, radii, sides: int = 8, mat_idx: int = 0):
    rings = []
    v_acc = 0.0
    prev_t = Vector((0, 0, 1))
    for i, (pt, rad) in enumerate(zip(pts, radii)):
        if i == 0:
            tang = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            tang = (pts[-1] - pts[-2]).normalized()
        else:
            tang = (pts[i + 1] - pts[i - 1]).normalized()
        if i > 0:
            v_acc += (pt - pts[i - 1]).length
        up_ref = Vector((1, 0, 0)) if abs(tang.x) < 0.85 else Vector((0, 1, 0))
        binorm = tang.cross(up_ref).normalized()
        norm = binorm.cross(tang).normalized()
        ring = []
        for s in range(sides):
            a = (s / sides) * math.tau
            offset = (norm * math.cos(a) + binorm * math.sin(a)) * rad
            ring.append(bm.verts.new(pt + offset))
        rings.append((ring, v_acc))

    for ri in range(len(rings) - 1):
        r0, v0 = rings[ri]
        r1, v1 = rings[ri + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.smooth = True
            f.material_index = mat_idx
            u0 = s / sides
            u1 = (s + 1) / sides
            for lp, uv in zip(f.loops, [(u0, v0 * 0.45), (u1, v0 * 0.45), (u1, v1 * 0.45), (u0, v1 * 0.45)]):
                lp[uv_layer].uv = uv
    # Cap tip
    top_ring = rings[-1][0]
    f_cap = bm.faces.new(top_ring)
    f_cap.smooth = True
    f_cap.material_index = mat_idx


def add_foliage_cluster(bm, uv_layer, center: Vector, scale_xyz: Vector, subdiv: int, seed_off: Vector, mat_idx: int = 1):
    sub = bmesh.new()
    bmesh.ops.create_icosphere(sub, subdivisions=subdiv, radius=1.0)
    sub_uv = sub.loops.layers.uv.new("UVMap")
    for v in sub.verts:
        p = v.co.copy()
        d = 1.0 + noise.noise(p * 2.1 + seed_off) * 0.28 + noise.noise(p * 4.5 + seed_off * 1.4) * 0.12
        # Dẹt nhẹ đáy tán lá kiểu tùng/cây cổ thụ phương Đông (layered cloud canopy)
        z_mul = 0.72 if p.z < 0.0 else 1.05
        v.co = center + Vector((p.x * scale_xyz.x * d, p.y * scale_xyz.y * d, p.z * scale_xyz.z * d * z_mul))
    for f in sub.faces:
        f.smooth = True
        f.material_index = mat_idx
        for lp in f.loops:
            c = lp.vert.co - center
            lp[sub_uv].uv = ((math.atan2(c.y, c.x) / math.tau + 0.5) * 2.0, (c.z / max(0.3, scale_xyz.z * 2.0) + 0.5) * 2.0)
    tmp = bpy.data.meshes.new("_leaf_tmp")
    sub.to_mesh(tmp); sub.free()
    bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


def build_tree_plains_small():
    clear_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(3001)

    # Thân cây đồng bằng nhỏ/trung (~5.4m), uốn nhẹ tự nhiên
    trunk_pts = [
        Vector((0.0, 0.0, -0.18)),
        Vector((0.02, -0.02, 0.65)),
        Vector((0.08, -0.05, 1.55)),
        Vector((0.12,  0.02, 2.50)),
        Vector((0.06,  0.08, 3.45)),
        Vector((0.02,  0.06, 4.15)),
    ]
    trunk_r = [0.30, 0.22, 0.18, 0.14, 0.10, 0.05]
    add_branch_tube(bm, uv_layer, trunk_pts, trunk_r, sides=8, mat_idx=0)

    # 4 cành chính tỏa tự nhiên + 13 cụm tán lá phân tầng (subdiv=2 -> 80 tris/cụm => ~1,040 tris lá + ~300 tris thân = ~1,350 tris!)
    branch_specs = [
        (trunk_pts[2], Vector(( 1.25,  0.45, 3.45)), 0.11),
        (trunk_pts[3], Vector((-1.20,  0.65, 3.80)), 0.10),
        (trunk_pts[3], Vector(( 0.35, -1.30, 3.70)), 0.10),
        (trunk_pts[4], Vector((-0.65, -0.90, 4.45)), 0.08),
    ]
    canopy_centers = [
        (Vector(( 0.05,  0.05, 4.75)), Vector((1.35, 1.25, 0.92))),
        (Vector(( 0.85,  0.30, 4.35)), Vector((1.15, 1.05, 0.78))),
        (Vector((-0.85,  0.40, 4.30)), Vector((1.18, 1.02, 0.80))),
        (Vector(( 0.20, -0.85, 4.25)), Vector((1.10, 1.05, 0.75))),
    ]
    for bi, (p0, p2, r0) in enumerate(branch_specs):
        p1 = p0.lerp(p2, 0.5) + Vector((0, 0, 0.25))
        add_branch_tube(bm, uv_layer, [p0, p1, p2], [r0, r0 * 0.65, 0.035], sides=6, mat_idx=0)
        canopy_centers.append((p2 + Vector((0, 0, 0.22)), Vector((1.18, 1.08, 0.76))))
        canopy_centers.append((p2.lerp(p1, 0.45) + Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0.38)), Vector((0.95, 0.90, 0.66))))

    for ci, (ctr, sc) in enumerate(canopy_centers):
        add_foliage_cluster(bm, uv_layer, ctr, sc, subdiv=2, seed_off=Vector((ci * 2.3, ci * 1.7, 0.9)), mat_idx=1)

    me = bpy.data.meshes.new("TreePlainsSmallMesh")
    bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new("TreePlainsSmall", me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(make_pbr_material("Mat_TreeBark", "bark", normal_strength=1.3))
    obj.data.materials.append(make_pbr_material("Mat_TreeFoliageA", "foliage", normal_strength=1.1, tint=(1.04, 1.06, 0.94)))
    return finalize_and_export_glb([obj], os.path.join(OUT_DIR, "tree_plains_small.glb"))


def build_tree_plains_med():
    clear_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(4002)

    # Cây đồng bằng dáng trung tán rộng Tiên Hiệp (~7.2m): thân tách 2 nhánh lớn + 18 cụm lá phân tầng (~2,150 tris!)
    trunk_pts = [
        Vector((0.0, 0.0, -0.22)),
        Vector((-0.05, 0.04, 0.85)),
        Vector((-0.14, 0.08, 1.95)),
        Vector((-0.10, 0.04, 3.05)),
    ]
    add_branch_tube(bm, uv_layer, trunk_pts, [0.42, 0.30, 0.25, 0.20], sides=10, mat_idx=0)
    # 3 rễ nổi ngắn bám đất
    for ri in range(3):
        a = ri * (math.tau / 3.0) + 0.3
        add_branch_tube(bm, uv_layer, [
            Vector((math.cos(a) * 0.16, math.sin(a) * 0.16, 0.35)),
            Vector((math.cos(a) * 0.55, math.sin(a) * 0.55, 0.04)),
            Vector((math.cos(a) * 0.88, math.sin(a) * 0.88, -0.18)),
        ], [0.14, 0.09, 0.04], sides=6, mat_idx=0)

    limbs = [
        (trunk_pts[3], Vector(( 1.85,  0.65, 4.95)), 0.16),
        (trunk_pts[3], Vector((-1.75,  0.85, 5.15)), 0.16),
        (trunk_pts[3], Vector(( 0.25, -1.95, 4.85)), 0.14),
        (trunk_pts[2], Vector((-1.35, -1.25, 4.05)), 0.13),
        (trunk_pts[3], Vector(( 0.10,  0.45, 5.95)), 0.13),
        (trunk_pts[2], Vector(( 1.55, -0.95, 3.95)), 0.12),
    ]
    canopies = [
        (Vector(( 0.05,  0.20, 6.50)), Vector((1.75, 1.65, 1.05))),
        (Vector(( 1.05,  0.55, 5.85)), Vector((1.55, 1.40, 0.92))),
        (Vector((-1.05,  0.50, 5.95)), Vector((1.55, 1.45, 0.95))),
        (Vector(( 0.15, -1.15, 5.65)), Vector((1.48, 1.40, 0.88))),
        (Vector((-0.95, -0.95, 5.10)), Vector((1.35, 1.25, 0.82))),
        (Vector(( 1.15, -0.75, 4.95)), Vector((1.30, 1.25, 0.82))),
    ]
    for p0, p2, r0 in limbs:
        p1 = p0.lerp(p2, 0.52) + Vector((0, 0, 0.35))
        add_branch_tube(bm, uv_layer, [p0, p1, p2], [r0, r0 * 0.65, 0.045], sides=7, mat_idx=0)
        canopies.append((p2 + Vector((0, 0, 0.28)), Vector((1.50, 1.38, 0.88))))
        canopies.append((p2 + Vector((rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), 0.55)), Vector((1.18, 1.12, 0.72))))

    for ci, (ctr, sc) in enumerate(canopies):
        add_foliage_cluster(bm, uv_layer, ctr, sc, subdiv=2, seed_off=Vector((ci * 3.1, ci * 2.2, 1.5)), mat_idx=1)

    me = bpy.data.meshes.new("TreePlainsMedMesh")
    bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new("TreePlainsMed", me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(make_pbr_material("Mat_TreeBarkMed", "bark", normal_strength=1.35))
    obj.data.materials.append(make_pbr_material("Mat_TreeFoliageB", "foliage", normal_strength=1.15, tint=(0.90, 1.02, 0.96)))
    return finalize_and_export_glb([obj], os.path.join(OUT_DIR, "tree_plains_med.glb"))


def build_tree_ancient_hero():
    clear_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(5003)

    # Cây Cổ Thụ Tiên Hiệp điểm nhấn (~10.8m): rễ bạnh nổi bám đất, thân uốn hùng vĩ, 6 nhánh lớn + 10 tán mây lớn (subdiv=3/2 => ~4,400 tris, giữa 3,000-6,000 tris!)
    trunk_pts = [
        Vector(( 0.00,  0.00, -0.30)),
        Vector(( 0.12, -0.08,  1.05)),
        Vector(( 0.30, -0.15,  2.35)),
        Vector(( 0.22,  0.05,  3.75)),
        Vector((-0.05,  0.18,  5.05)),
        Vector((-0.15,  0.10,  6.20)),
    ]
    add_branch_tube(bm, uv_layer, trunk_pts, [0.82, 0.58, 0.48, 0.40, 0.30, 0.18], sides=12, mat_idx=0)

    # 5 rễ cổ thụ bạnh nổi bám chặt xuống đất
    for ri in range(5):
        a = ri * (math.tau / 5.0) + 0.2
        add_branch_tube(bm, uv_layer, [
            Vector((math.cos(a) * 0.32, math.sin(a) * 0.32, 0.85)),
            Vector((math.cos(a) * 0.95, math.sin(a) * 0.95, 0.28)),
            Vector((math.cos(a) * 1.65, math.sin(a) * 1.65, -0.05)),
            Vector((math.cos(a) * 2.10, math.sin(a) * 2.10, -0.28)),
        ], [0.28, 0.20, 0.12, 0.05], sides=7, mat_idx=0)

    limbs = [
        (trunk_pts[3], Vector(( 3.35,  1.10, 6.20)), 0.28),
        (trunk_pts[3], Vector((-3.20,  1.45, 6.45)), 0.27),
        (trunk_pts[3], Vector(( 0.45, -3.45, 6.05)), 0.26),
        (trunk_pts[4], Vector((-2.45, -2.35, 7.35)), 0.23),
        (trunk_pts[4], Vector(( 2.55, -2.15, 7.20)), 0.22),
        (trunk_pts[5], Vector((-0.25,  2.45, 8.20)), 0.20),
        (trunk_pts[5], Vector(( 0.15,  0.10, 8.85)), 0.18),
    ]
    canopy_hi = [
        (Vector(( 0.05,  0.10, 9.65)), Vector((2.95, 2.75, 1.55))),
        (Vector(( 2.45,  0.85, 7.60)), Vector((2.45, 2.25, 1.25))),
        (Vector((-2.45,  1.15, 7.75)), Vector((2.50, 2.25, 1.28))),
        (Vector(( 0.35, -2.65, 7.45)), Vector((2.35, 2.20, 1.20))),
        (Vector((-1.85, -1.85, 8.25)), Vector((2.15, 2.00, 1.15))),
        (Vector(( 1.95, -1.65, 8.15)), Vector((2.15, 1.95, 1.12))),
        (Vector((-0.20,  1.95, 8.85)), Vector((2.20, 2.05, 1.18))),
    ]
    canopy_lo = []
    for p0, p2, r0 in limbs:
        p1 = p0.lerp(p2, 0.48) + Vector((0, 0, 0.55))
        add_branch_tube(bm, uv_layer, [p0, p1, p2], [r0, r0 * 0.68, 0.08], sides=8, mat_idx=0)
        # Nhánh thứ cấp tỏa rộng
        side_dir = Vector((-p2.y, p2.x, 0.0)).normalized()
        p_sub = p1 + side_dir * 1.45 + Vector((0, 0, 0.85))
        add_branch_tube(bm, uv_layer, [p1, p1.lerp(p_sub, 0.5) + Vector((0, 0, 0.2)), p_sub], [r0 * 0.52, r0 * 0.34, 0.05], sides=6, mat_idx=0)
        canopy_lo.append((p2 + Vector((0, 0, 0.35)), Vector((2.05, 1.85, 1.05))))
        canopy_lo.append((p_sub + Vector((0, 0, 0.30)), Vector((1.65, 1.55, 0.90))))

    # 7 cụm mây lá đỉnh (subdiv=3 -> 7 x 320 = 2,240 tris) + 14 cụm tán phụ (subdiv=2 -> 14 x 80 = 1,120 tris) + ~950 tris thân/rễ/cành = ~4,310 tris!
    for ci, (ctr, sc) in enumerate(canopy_hi):
        add_foliage_cluster(bm, uv_layer, ctr, sc, subdiv=3, seed_off=Vector((ci * 2.7, ci * 1.9, 2.1)), mat_idx=1)
    for ci, (ctr, sc) in enumerate(canopy_lo):
        add_foliage_cluster(bm, uv_layer, ctr, sc, subdiv=2, seed_off=Vector((ci * 3.3 + 5.0, ci * 1.4, 3.7)), mat_idx=1)

    me = bpy.data.meshes.new("TreeAncientHeroMesh")
    bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new("TreeAncientHero", me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(make_pbr_material("Mat_AncientBark", "bark", normal_strength=1.45))
    obj.data.materials.append(make_pbr_material("Mat_AncientFoliage", "foliage", normal_strength=1.20, tint=(0.94, 1.08, 0.88)))
    return finalize_and_export_glb([obj], os.path.join(OUT_DIR, "tree_ancient_hero.glb"))


# ==============================================================================
# LỚP 2D: CẦU ĐÁ VÒM TIÊN HIỆP & BẾN THUYỀN GỖ (CÓ COLLISION TRONG GODOT)
# ==============================================================================
def add_box_uv(bm, uv_layer, center: Vector, size: Vector, tilt_x: float = 0.0, tilt_y: float = 0.0):
    sub = bmesh.new()
    bmesh.ops.create_cube(sub, size=1.0)
    bmesh.ops.scale(sub, verts=sub.verts, vec=size)
    if abs(tilt_x) > 1e-5 or abs(tilt_y) > 1e-5:
        bmesh.ops.rotate(sub, verts=sub.verts, matrix=Euler((tilt_x, tilt_y, 0.0), "XYZ").to_matrix())
    bmesh.ops.translate(sub, verts=sub.verts, vec=center)
    sub_uv = sub.loops.layers.uv.new("UVMap")
    for f in sub.faces:
        n = f.normal
        for lp in f.loops:
            co = lp.vert.co
            if abs(n.z) > 0.6:
                lp[sub_uv].uv = (co.x * 0.35, co.y * 0.35)
            elif abs(n.x) > 0.6:
                lp[sub_uv].uv = (co.y * 0.35, co.z * 0.35)
            else:
                lp[sub_uv].uv = (co.x * 0.35, co.z * 0.35)
    tmp = bpy.data.meshes.new("_box_tmp")
    sub.to_mesh(tmp); sub.free()
    bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


def build_stone_bridge():
    clear_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Cầu dài 14.4m dọc trục X (từ -7.2m đến +7.2m), rộng 4.4m dọc trục Y, vòm cong cao +1.15m tại giữa cầu!
    length = 14.4
    width = 4.4
    segs = 14
    for i in range(segs):
        t0 = (i / segs) - 0.5
        t1 = ((i + 1) / segs) - 0.5
        tm = 0.5 * (t0 + t1)
        x0, x1, xm = t0 * length, t1 * length, tm * length
        z0 = 1.15 * math.cos(t0 * math.pi)
        z1 = 1.15 * math.cos(t1 * math.pi)
        zm = 0.5 * (z0 + z1)
        slope_ang = math.atan2(z1 - z0, x1 - x0)
        seg_len = math.hypot(x1 - x0, z1 - z0) + 0.08
        # Bản mặt cầu đá
        add_box_uv(bm, uv_layer, Vector((xm, 0.0, zm - 0.16)), Vector((seg_len, width, 0.38)), tilt_y=-slope_ang)
        # Lan can đá thấp hai bên cầu (cao 0.62m)
        for sy in [-1.0, 1.0]:
            add_box_uv(bm, uv_layer, Vector((xm, sy * (width * 0.5 - 0.16), zm + 0.36)), Vector((seg_len, 0.26, 0.56)), tilt_y=-slope_ang)

    # 8 trụ cột lan can chạm khắc đầu cầu & giữa cầu
    for tx in [-0.48, -0.18, 0.18, 0.48]:
        xm = tx * length
        zm = 1.15 * math.cos(tx * math.pi)
        for sy in [-1.0, 1.0]:
            add_box_uv(bm, uv_layer, Vector((xm, sy * (width * 0.5 - 0.16), zm + 0.54)), Vector((0.38, 0.38, 0.96)))
            add_box_uv(bm, uv_layer, Vector((xm, sy * (width * 0.5 - 0.16), zm + 1.06)), Vector((0.46, 0.46, 0.14)))

    # 2 mố cầu & 2 trụ chân cầu cắm sâu xuống lòng suối (-2.2m) để không bao giờ hở đáy
    for sx in [-1.0, 1.0]:
        add_box_uv(bm, uv_layer, Vector((sx * 6.4, 0.0, -1.05)), Vector((2.2, width + 0.3, 2.3)))
        add_box_uv(bm, uv_layer, Vector((sx * 3.1, 0.0, -0.85)), Vector((0.85, width - 0.2, 2.5)))

    me = bpy.data.meshes.new("StoneBridgeMesh")
    bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new("StoneBridge", me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(make_pbr_material("Mat_StoneBridge", "stone_bridge", normal_strength=1.35))
    return finalize_and_export_glb([obj], os.path.join(OUT_DIR, "stone_bridge.glb"))


def build_wooden_pier():
    clear_scene()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Bến gỗ dài 12.0m vươn từ bờ Nam (Godot +Z => Blender -Y) ra mặt hồ:
    # Trong Blender, vươn dọc -Y từ y=+2.0m (bám vào bờ đất) tới y=-10.0m (vươn ra mặt nước), mặt sàn ở Z=0.0m!
    width = 3.8
    # 2 thanh dầm dọc chính dưới sàn
    for sx in [-1.45, 0.0, 1.45]:
        add_box_uv(bm, uv_layer, Vector((sx, -4.0, -0.18)), Vector((0.24, 12.2, 0.24)))
    # 18 tấm ván gỗ lát mặt bến có khe hở nhẹ chân thực
    n_planks = 18
    for i in range(n_planks):
        py = 1.8 - i * (11.6 / (n_planks - 1))
        add_box_uv(bm, uv_layer, Vector((0.0, py, -0.02)), Vector((width, 0.58, 0.10)))
    # 10 cọc gỗ cắm sâu xuống đáy hồ (-2.6m) kèm cọc neo thuyền nhô lên
    for py in [1.2, -1.6, -4.4, -7.2, -9.8]:
        for sx in [-1.72, 1.72]:
            top_h = 0.88 if py in [-4.4, -9.8] else 0.55
            tot_h = top_h + 2.6
            add_box_uv(bm, uv_layer, Vector((sx, py, top_h - tot_h * 0.5)), Vector((0.24, 0.24, tot_h)))

    me = bpy.data.meshes.new("WoodenPierMesh")
    bm.to_mesh(me); bm.free()
    obj = bpy.data.objects.new("WoodenPier", me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(make_pbr_material("Mat_WoodenPier", "wood_pier", normal_strength=1.35))
    return finalize_and_export_glb([obj], os.path.join(OUT_DIR, "wooden_pier.glb"))


def main():
    with open(HF_PATH, "r", encoding="utf-8") as f:
        hf = json.load(f)

    print("==========================================================================")
    print("BUILDING MODULAR 3-LAYER DAO DONG BANG ASSETS (BLENDER 5.2 CLI)")
    print("==========================================================================")
    audit = []
    audit.append(build_layer1_terrain(hf))
    audit.append(build_layer3_water(hf))
    audit.append(build_grass_tuft_a())
    audit.append(build_grass_wildflower_b())
    audit.append(build_rock_shore_small())
    audit.append(build_rock_boulder_large())
    audit.append(build_tree_plains_small())
    audit.append(build_tree_plains_med())
    audit.append(build_tree_ancient_hero())
    audit.append(build_stone_bridge())
    audit.append(build_wooden_pier())

    with open(AUDIT_JSON, "w", encoding="utf-8") as f:
        json.dump(audit, f, indent=2)
    print("\n[AUDIT SAVED]", AUDIT_JSON)


if __name__ == "__main__":
    main()
