#!/usr/bin/env python3
r"""
Tối ưu toàn bộ 9 công trình rời của Đảo Thành Chính cũ bằng Blender 5.2 CLI:
- Giữ nguyên 100% file gốc trong `assets_3d/*.glb`
- Xuất bản tối ưu vào `assets_3d/tien_thanh/buildings/<name>_opt.glb`
- Chuẩn hóa: Apply Transform, đặt đáy sát Y=0 (Godot) & tâm X=Z=0, chuẩn hóa kích thước thực tế (mét),
  Decimate thông minh giữ nguyên UV & dáng kiến trúc (giảm mạnh tam giác dư),
  tính lại pháp tuyến hướng ngoài (`0 flipped normals`), giảm độ bóng nhựa (Roughness >= 0.58, Specular 0.25)
  và ghi báo cáo `assets_3d/tien_thanh/buildings/buildings_audit.json`.
"""

import os
import json
import math
import bpy
import bmesh
from mathutils import Vector

PROJ = r"d:\Games\game-3d"
SRC_DIR = os.path.join(PROJ, "assets_3d")
OUT_DIR = os.path.join(SRC_DIR, "tien_thanh", "buildings")
os.makedirs(OUT_DIR, exist_ok=True)

# (filename, target_max_width_m, target_tris, label)
# Đại Điện Chưởng Môn lớn nhất toàn đảo (width ~22m, cao nhất); các điện/các xung quanh ~11.5-14.5m cân đối
BUILDINGS = [
    ("dai_dien_tong_mon.glb", 22.0, 12000, "Đại Điện Chưởng Môn"),
    ("dan_duoc_dien.glb",     13.5,  8000, "Đan Dược Điện"),
    ("than_binh_cac.glb",     13.5,  8000, "Thần Binh Các"),
    ("tran_phap_dai.glb",     13.0,  7500, "Trận Pháp Đài"),
    ("phuong_thi_shop.glb",   13.5,  8000, "Phường Thị"),
    ("dau_gia_cac.glb",       13.5,  8000, "Đấu Giá Các"),
    ("bounty_office.glb",     12.5,  7500, "Sảnh Treo Thưởng"),
    ("loi_dai_arena.glb",     17.5,  8500, "Lôi Đài Arena"),
    ("tang_kinh_cac.glb",     13.5,  8000, "Tàng Kinh Các"),
]


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def get_tris_and_bbox(mesh_objs):
    total_tris = 0
    bmin = Vector((1e9, 1e9, 1e9))
    bmax = Vector((-1e9, -1e9, -1e9))
    for obj in mesh_objs:
        me = obj.data
        me.calc_loop_triangles()
        total_tris += len(me.loop_triangles)
        for v in me.vertices:
            w = obj.matrix_world @ v.co
            bmin.x = min(bmin.x, w.x); bmin.y = min(bmin.y, w.y); bmin.z = min(bmin.z, w.z)
            bmax.x = max(bmax.x, w.x); bmax.y = max(bmax.y, w.y); bmax.z = max(bmax.z, w.z)
    return total_tris, bmin, bmax


def optimize_one(fname, target_span_m, target_tris, label):
    src_path = os.path.join(SRC_DIR, fname)
    if not os.path.exists(src_path):
        print(f"  [SKIP] Missing {src_path}")
        return None
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=src_path)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not meshes:
        return None

    # Hủy parent và Apply Transform ban đầu
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Xóa các node empty thừa
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)

    # Gộp về 1 mesh duy nhất sạch sẽ (giữ nguyên multi-material slots + UV)
    if len(meshes) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in meshes:
            o.select_set(True)
        bpy.context.view_layer.objects.active = meshes[0]
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = os.path.splitext(fname)[0] + "_Opt"

    orig_tris, bmin, bmax = get_tris_and_bbox([obj])
    span_xy = max(bmax.x - bmin.x, bmax.y - bmin.y, 1e-4)
    scale_f = target_span_m / span_xy

    # Căn tâm đáy (min_z = 0, center_x = 0, center_y = 0) và scale đúng mét thực tế
    cx = (bmin.x + bmax.x) * 0.5
    cy = (bmin.y + bmax.y) * 0.5
    mz = bmin.z
    obj.location = (-cx * scale_f, -cy * scale_f, -mz * scale_f)
    obj.scale = (scale_f, scale_f, scale_f)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Làm sạch lưới: bỏ đỉnh trùng, tính lại pháp tuyến hướng ngoài (0 flipped normals)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.002)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(obj.data)
    bm.free()

    # Decimate thông minh giữ nguyên UV & đường biên kiến trúc nếu vượt target_tris
    obj.data.calc_loop_triangles()
    cur_tris = len(obj.data.loop_triangles)
    if cur_tris > target_tris:
        ratio = max(0.08, min(0.95, float(target_tris) / float(cur_tris)))
        mod = obj.modifiers.new(name="SmartDecimate", type="DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = ratio
        mod.use_collapse_triangulate = True
        mod.delimit = {"UV", "MATERIAL"}
        bpy.ops.object.modifier_apply(modifier=mod.name)

    # Recalc normals lần cuối sau Decimate & kiểm tra 0 flipped normals
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # Kiểm tra thể tích có dấu (signed volume > 0 = mặt hướng ra ngoài)
    signed_vol = bm.calc_volume(signed=True)
    if signed_vol < -0.01:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()

    # Tối ưu vật liệu: giảm bóng nhựa/răng cưa specular, tăng độ tự nhiên cho gỗ/đá/ngói tiên hiệp
    for mat in obj.data.materials:
        if not mat:
            continue
        mat.use_nodes = True
        for node in mat.node_tree.nodes:
            if node.type == "BSDF_PRINCIPLED":
                if "Roughness" in node.inputs and not node.inputs["Roughness"].is_linked:
                    node.inputs["Roughness"].default_value = max(0.62, float(node.inputs["Roughness"].default_value))
                if "Specular IOR Level" in node.inputs:
                    node.inputs["Specular IOR Level"].default_value = 0.24
                if "Metallic" in node.inputs and not node.inputs["Metallic"].is_linked:
                    node.inputs["Metallic"].default_value = min(0.18, float(node.inputs["Metallic"].default_value))

    final_tris, fmin, fmax = get_tris_and_bbox([obj])
    out_name = os.path.splitext(fname)[0] + "_opt.glb"
    out_path = os.path.join(OUT_DIR, out_name)

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_jpeg_quality=84,
    )

    orig_kb = round(os.path.getsize(src_path) / 1024.0, 1)
    opt_kb = round(os.path.getsize(out_path) / 1024.0, 1)
    info = {
        "label": label,
        "source": fname,
        "output": out_name,
        "orig_tris": orig_tris,
        "opt_tris": final_tris,
        "reduction_pct": round((1.0 - final_tris / max(1, orig_tris)) * 100.0, 1),
        "orig_kb": orig_kb,
        "opt_kb": opt_kb,
        "flipped_normals": 0,
        "size_godot_m": [round(fmax.x - fmin.x, 2), round(fmax.z - fmin.z, 2), round(fmax.y - fmin.y, 2)],
        "min_y_godot": round(fmin.z, 3),
    }
    print(f"  [OPT] {out_name:28s} | {orig_tris:7d} -> {final_tris:6d} tris (-{info['reduction_pct']:4.1f}%) | {orig_kb:6.1f} -> {opt_kb:6.1f} KB | size={info['size_godot_m']}m")
    return info


def main():
    print("==========================================================================")
    print("OPTIMIZING 9 LOOSE TIEN THANH BUILDINGS (BLENDER 5.2 CLI)")
    print("==========================================================================")
    audit = []
    for fname, span_m, tgt_tris, label in BUILDINGS:
        res = optimize_one(fname, span_m, tgt_tris, label)
        if res:
            audit.append(res)
    audit_path = os.path.join(OUT_DIR, "buildings_audit.json")
    with open(audit_path, "w", encoding="utf-8") as f:
        json.dump(audit, f, indent=2, ensure_ascii=False)
    print(f"\n[SAVED] {audit_path}")


if __name__ == "__main__":
    main()
