#!/usr/bin/env python3
"""
Blender 5.2 CLI Pipeline — Chuẩn hóa 2 model Meshy áo dài (raw_meshy/nam.glb & nu.glb):
1. Giữ nguyên file gốc trong raw_meshy/, xuất sạch ra raw_meshy/processed/nam_processed.glb & nu_processed.glb.
2. Hàn đỉnh trùng hình học (weld split vertices, giữ nguyên UV seams) giúp lưới sạch, nhẹ & chia weight liên tục.
3. Chuẩn hóa chiều cao theo chuẩn dự án (1.700m), đặt gót chân chạm mặt đất (Z=0 trong Blender / Y=0 trong Godot),
   căn tâm X=0, hướng mặt chuẩn (+Z trong glTF/Godot) và Apply Transform sạch (Location=0, Rotation=0, Scale=1).
4. Chuẩn hóa tên & cấu trúc bộ xương về hệ Mixamo chuẩn của dự án (`mixamorig:Hips`, `mixamorig:Spine/1/2`,
   `mixamorig:Neck/Head`, `mixamorig:Left/RightShoulder/Arm/ForeArm/Hand + 5 ngón`, `mixamorig:Left/RightUpLeg/Leg/Foot/ToeBase`),
   gộp 10 xương mặt vào Head và loại bỏ 15 xương tà áo cứng (`Bone_004..018`) sau khi trích xuất bản đồ đỉnh tà áo dài.
5. Chia lại trọng số xương (Skin Weights) mượt cho toàn bộ vùng eo/đai lưng + tà áo dài từ đùi xuống gấu áo:
   - Đai lưng / eo bám chắc theo `mixamorig:Hips` (không xoắn méo thắt lưng).
   - Tà áo dài trái/phải chia mượt theo trục X + đường cong dọc Hips -> UpLeg -> Leg + làm mượt Laplacian 6 lượt
     trên topology lưới, giới hạn tối đa 4 xương/đỉnh & chuẩn hóa tổng weight = 1.0000.
"""

import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix

RAW_DIR = r"d:\Games\game-3d\assets_3d\raw_meshy"
OUT_DIR = os.path.join(RAW_DIR, "processed")
os.makedirs(OUT_DIR, exist_ok=True)

TARGET_HEIGHT = 1.700  # Chuẩn chiều cao dự án (khi_tu_nam.glb = 1.7008m, kiem_tu_nu.glb = 1.7012m)


def smoothstep(e0: float, e1: float, x: float) -> float:
    if abs(e1 - e0) < 1e-8:
        return 1.0 if x >= e1 else 0.0
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def get_armature_and_mesh():
    arm = None
    meshes = []
    for obj in bpy.context.scene.objects:
        if obj.type == "ARMATURE":
            arm = obj
        elif obj.type == "MESH":
            meshes.append(obj)
    assert arm is not None and len(meshes) >= 1, f"Expected Armature + Mesh, got arm={arm}, meshes={meshes}"
    return arm, meshes[0]


def weld_mesh_vertices(mesh_obj):
    """Hàn các đỉnh trùng 3D (Meshy xuất 57k-62k đỉnh rời cho 20k tam giác) mà vẫn bảo toàn 100% UV & Vertex Groups."""
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    before = len(mesh_obj.data.vertices)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=1e-5, use_unselected=False, use_sharp_edge_from_normals=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    after = len(mesh_obj.data.vertices)
    print(f"  [WELD] Vertices: {before} -> {after} (polys={len(mesh_obj.data.polygons)})")


def normalize_scale_origin_and_apply(arm_obj, mesh_obj, target_h=TARGET_HEIGHT):
    """Căn chiều cao = target_h, gót chân chạm Z=0, tâm X=0, và Apply Transform sạch."""
    bpy.context.view_layer.update()
    # Tính bounding box thực tế theo tọa độ thế giới
    mw = mesh_obj.matrix_world
    xs, ys, zs = [], [], []
    for v in mesh_obj.data.vertices:
        p = mw @ v.co
        xs.append(p.x)
        ys.append(p.y)
        zs.append(p.z)
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    min_z, max_z = min(zs), max(zs)
    cur_h = max_z - min_z
    cx = 0.5 * (min_x + max_x)
    sc = target_h / max(1e-5, cur_h)

    print(f"  [NORM] Before: H={cur_h:.4f}m, min_Z={min_z:.4f}, cx={cx:.4f}, scale_factor={sc:.5f}")

    # Áp dịch chuyển & tỷ lệ lên Armature (Mesh là con của Armature)
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.scale = (arm_obj.scale.x * sc, arm_obj.scale.y * sc, arm_obj.scale.z * sc)
    bpy.context.view_layer.update()

    # Tính lại sau scale để đặt gót chân chuẩn Z=0.0000 và tâm X=0.0000
    mw2 = mesh_obj.matrix_world
    zs2 = [(mw2 @ v.co).z for v in mesh_obj.data.vertices]
    xs2 = [(mw2 @ v.co).x for v in mesh_obj.data.vertices]
    dz = -min(zs2)
    dx = -0.5 * (min(xs2) + max(xs2))
    arm_obj.location = (arm_obj.location.x + dx, arm_obj.location.y, arm_obj.location.z + dz)
    bpy.context.view_layer.update()

    # Apply Location, Rotation & Scale sạch cho cả Armature và Mesh
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.context.view_layer.update()

    zs3 = [(mesh_obj.matrix_world @ v.co).z for v in mesh_obj.data.vertices]
    xs3 = [(mesh_obj.matrix_world @ v.co).x for v in mesh_obj.data.vertices]
    print(f"  [NORM] After Apply Transform: H={max(zs3)-min(zs3):.4f}m, min_Z={min(zs3):.5f}, cx={0.5*(min(xs3)+max(xs3)):.5f}")
    print(f"         Armature loc={tuple(round(c,5) for c in arm_obj.location)}, scale={tuple(round(c,5) for c in arm_obj.scale)}")
    print(f"         Mesh     loc={tuple(round(c,5) for c in mesh_obj.location)}, scale={tuple(round(c,5) for c in mesh_obj.scale)}")


def merge_vertex_group_into(mesh_obj, src_name: str, dst_name: str):
    """Cộng toàn bộ weight từ vertex group src_name vào dst_name rồi xóa src_name."""
    if src_name == dst_name:
        return
    vg_src = mesh_obj.vertex_groups.get(src_name)
    if vg_src is None:
        return
    vg_dst = mesh_obj.vertex_groups.get(dst_name)
    if vg_dst is None:
        vg_dst = mesh_obj.vertex_groups.new(name=dst_name)

    src_idx = vg_src.index
    dst_idx = vg_dst.index
    for v in mesh_obj.data.vertices:
        w_src = 0.0
        w_dst = 0.0
        for g in v.groups:
            if g.group == src_idx:
                w_src = g.weight
            elif g.group == dst_idx:
                w_dst = g.weight
        if w_src > 0.0:
            vg_dst.add([v.index], w_dst + w_src, "REPLACE")
    mesh_obj.vertex_groups.remove(vg_src)


def extract_bone_weights_sum(mesh_obj, bone_names):
    """Trả về mảng float độ dài N_verts = tổng weight của các bone trong bone_names."""
    n = len(mesh_obj.data.vertices)
    out = [0.0] * n
    idx_set = set()
    for bn in bone_names:
        vg = mesh_obj.vertex_groups.get(bn)
        if vg is not None:
            idx_set.add(vg.index)
    if not idx_set:
        return out
    for v in mesh_obj.data.vertices:
        s = 0.0
        for g in v.groups:
            if g.group in idx_set:
                s += g.weight
        out[v.index] = s
    return out


def standardize_skeleton_to_mixamo(arm_obj, mesh_obj):
    """
    Phân tích tự động cây xương Meshy (`Bone_000..084`) theo cấu trúc phân cấp & tọa độ 3D,
    trả về:
      - robe_weights: danh sách tổng weight gốc của 15 xương tà áo (`Bone_004..018`) cho từng đỉnh
      - Chuẩn hóa toàn bộ khung xương sang chuẩn Mixamo của dự án (`mixamorig:*`).
    """
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    ebones = arm_obj.data.edit_bones

    # Lưu thông tin hình học & cây phân cấp
    def b_pos(eb):
        return arm_obj.matrix_world @ eb.head

    # Tìm root bone (Bone_000 -> Bone_001 -> ...)
    roots = [b for b in ebones if b.parent is None]
    root0 = roots[0]
    pelvis = root0.children[0] if root0.children else root0

    # Phân biệt 3 chuỗi xương tà áo (con trực tiếp của pelvis, có 1 nhánh dài 5 đốt đi xuống Z ~ 0.95 -> 0.27)
    # với xương thân chính (Bone_003: có nhánh cột sống đi lên + 2 nhánh chân đi xuống!)
    skirt_bones = []
    main_hips_raw = None
    for ch in pelvis.children:
        # Đếm số nhánh phân rẽ trong cây con: main torso/hips có nhiều nhánh (Spine + 2 Legs)
        desc = []
        stack = [ch]
        while stack:
            cur = stack.pop()
            desc.append(cur)
            stack.extend(cur.children)
        if len(desc) > 15:
            main_hips_raw = ch
        else:
            skirt_bones.extend([b.name for b in desc])

    assert main_hips_raw is not None, "Could not identify main Hips bone!"
    root0_name = root0.name
    pelvis_name = pelvis.name
    main_hips_raw_name = main_hips_raw.name
    print(f"  [RIG] Found main_hips='{main_hips_raw_name}', extra root/pelvis=['{root0_name}','{pelvis_name}'], skirt_chain_bones={len(skirt_bones)}")

    # Rời Edit Mode tạm thời để trích xuất robe_weights trước khi xóa 15 xương tà áo
    bpy.ops.object.mode_set(mode="OBJECT")
    robe_weights = extract_bone_weights_sum(mesh_obj, skirt_bones)

    # Trở lại Edit Mode để nhận diện toàn bộ bộ xương humanoid
    bpy.ops.object.mode_set(mode="EDIT")
    ebones = arm_obj.data.edit_bones
    root0 = ebones[root0_name]
    pelvis = ebones[pelvis_name]
    main_hips_raw = ebones[main_hips_raw_name]

    # Tìm nhánh cột sống + 2 chân từ main_hips_raw (hoặc con của main_hips_raw)
    # Trong nam.glb: Bone_003 -> Bone_002 (chứa 2 chân + Spine Bone_022!)
    # Trong nu.glb : Bone_003 -> Bone_002 (chứa 2 chân + Spine Bone_021!)
    hips_hub = main_hips_raw
    while len(hips_hub.children) == 1:
        hips_hub = hips_hub.children[0]

    # Trong hips_hub.children: 2 chân đi xuống (head Z ~ 0.84, |X| ~ 0.10), 1 cột sống đi lên (head Z > 1.05, |X| < 0.03)
    leg_roots = []
    spine_start = None
    for ch in hips_hub.children:
        p = b_pos(ch)
        if abs(p.x) > 0.05 and p.z < 0.95:
            leg_roots.append(ch)
        else:
            spine_start = ch
    assert len(leg_roots) == 2 and spine_start is not None, f"Unexpected hip children: {[c.name for c in hips_hub.children]}"

    # Sắp xếp chân Trái (+X) và chân Phải (-X)
    left_leg_root = max(leg_roots, key=lambda b: b_pos(b).x)
    right_leg_root = min(leg_roots, key=lambda b: b_pos(b).x)

    # Đi dọc chuỗi cột sống cho tới nút phân nhánh vai + cổ/đầu (nơi có 3 con: Head + 2 Shoulders)
    spine_chain = []
    cur = spine_start
    while cur is not None:
        spine_chain.append(cur)
        if len(cur.children) >= 3:
            break
        if len(cur.children) == 1:
            cur = cur.children[0]
        else:
            break
    chest_hub = spine_chain[-1]
    # Kiểm tra chest_hub: trong cả nam & nu, Bone_020 -> Bone_019 (chứa Head + 2 Shoulders!)
    # Tách chuỗi spine thành: Spine, Spine1, Spine2, Neck!
    # Lưu ý tọa độ Z:
    #   nam: Bone_003(0.93) -> Bone_002(1.01) -> Bone_022(1.07) -> Bone_021(1.20) -> Bone_020(1.38) -> Bone_019(1.41 hub!)
    #   nu : Bone_003(0.97) -> Bone_002(1.11) -> Bone_021(1.21) -> Bone_020(1.38) -> Bone_019(1.41 hub!)
    # Nút có Head + 2 Shoulders là `chest_hub` (Bone_019, Z=1.41); trên nó là Head (Z=1.44) & 2 Shoulders (Z=1.31)!
    shoulder_roots = []
    head_root = None
    for ch in chest_hub.children:
        p = b_pos(ch)
        if abs(p.x) > 0.02 and p.z < 1.38:
            shoulder_roots.append(ch)
        else:
            head_root = ch
    assert len(shoulder_roots) == 2 and head_root is not None, f"Unexpected chest_hub children: {[c.name for c in chest_hub.children]}"

    left_sh_root = max(shoulder_roots, key=lambda b: b_pos(b).x)
    right_sh_root = min(shoulder_roots, key=lambda b: b_pos(b).x)

    # Gom toàn bộ xương mặt/mắt/hàm dưới HeadTop thành facial_bones để gộp về mixamorig:Head
    head_top = head_root.children[0] if head_root.children else None
    facial_bones = []
    if head_top is not None:
        for ch in head_top.children:
            stack = [ch]
            while stack:
                c = stack.pop()
                facial_bones.append(c.name)
                stack.extend(c.children)

    # Nhận diện chuỗi tay & 5 ngón tay
    def trace_arm(sh_bone, side: str):
        # Shoulder -> Arm -> ForeArm -> Wrist(Hand) -> Palm -> 5 Fingers
        b_sh = sh_bone
        b_arm = b_sh.children[0]
        b_fore = b_arm.children[0]
        b_hand = b_fore.children[0]
        b_palm = b_hand.children[0] if (len(b_hand.children) == 1 and len(b_hand.children[0].children) >= 4) else None
        finger_parent = b_palm if b_palm is not None else b_hand
        fingers = list(finger_parent.children)
        # Sắp xếp 5 ngón theo vị trí:
        # Ngón cái (Thumb) gần thân hơn (|X| nhỏ nhất, ở nam/nu |X| ~ 0.44 vs 0.49 của 4 ngón kia)
        thumb = min(fingers, key=lambda b: abs(b_pos(b).x))
        other4 = [f for f in fingers if f != thumb]
        # Trong Blender sau import glTF: mặt hướng -Y (glTF +Z = Blender -Y), nên ngón trỏ (Index) ở phía trước nhất (-Y nhỏ nhất / glTF +Z lớn nhất),
        # ngón út (Pinky) ở phía sau nhất (+Y lớn nhất / glTF +Z nhỏ nhất)!
        # Kiểm tra hướng mặt từ mũi/ngón chân:
        other4.sort(key=lambda b: b_pos(b).y)  # Blender -Y là phía trước (+Z glTF) -> tăng dần Y = Index, Middle, Ring, Pinky!
        ordered_fingers = [
            ("Thumb", thumb),
            ("Index", other4[0]),
            ("Middle", other4[1]),
            ("Ring", other4[2]),
            ("Pinky", other4[3]),
        ]
        f_map = {}
        for fname, froot in ordered_fingers:
            cur_f = froot
            seg = 1
            while cur_f is not None and seg <= 4:
                f_map[cur_f.name] = f"mixamorig:{side}Hand{fname}{seg}"
                cur_f = cur_f.children[0] if cur_f.children else None
                seg += 1
        return b_sh.name, b_arm.name, b_fore.name, b_hand.name, (b_palm.name if b_palm else None), f_map

    def trace_leg(up_bone, side: str):
        names = [f"mixamorig:{side}UpLeg", f"mixamorig:{side}Leg", f"mixamorig:{side}Foot", f"mixamorig:{side}ToeBase", f"mixamorig:{side}Toe_End"]
        l_map = {}
        cur_l = up_bone
        idx = 0
        while cur_l is not None and idx < len(names):
            l_map[cur_l.name] = names[idx]
            cur_l = cur_l.children[0] if cur_l.children else None
            idx += 1
        return l_map

    l_sh, l_arm, l_fore, l_hand, l_palm, l_fmap = trace_arm(left_sh_root, "Left")
    r_sh, r_arm, r_fore, r_hand, r_palm, r_fmap = trace_arm(right_sh_root, "Right")
    l_leg_map = trace_leg(left_leg_root, "Left")
    r_leg_map = trace_leg(right_leg_root, "Right")

    # Chuẩn hóa chuỗi Spine (đảm bảo CẢ NAM & NỮ có đúng Spine, Spine1, Spine2, Neck!)
    # nam: hips_hub=Bone_002, spine_chain=[Bone_022(1.07), Bone_021(1.20), Bone_020(1.38), Bone_019(1.41)] -> 4 xương
    # nu : hips_hub=Bone_002, spine_chain=[Bone_021(1.21), Bone_020(1.38), Bone_019(1.41)] -> 3 xương -> chèn thêm Spine1 giữa Hips và Bone_021!
    spine_names_raw = [b.name for b in spine_chain]
    extra_merge_to_hips = [root0.name, pelvis.name]
    if main_hips_raw.name != hips_hub.name:
        extra_merge_to_hips.append(main_hips_raw.name)
    hips_keep_name = hips_hub.name

    # Xây dựng bảng đổi tên tạm (tránh trùng tên) và bảng gộp trọng số
    merge_pairs = []  # (src_bone, dst_target_mixamo_name)
    for b_ex in extra_merge_to_hips:
        merge_pairs.append((b_ex, "mixamorig:Hips"))
    for b_fac in facial_bones:
        merge_pairs.append((b_fac, "mixamorig:Head"))
    if l_palm:
        merge_pairs.append((l_palm, "mixamorig:LeftHand"))
    if r_palm:
        merge_pairs.append((r_palm, "mixamorig:RightHand"))

    # Nếu chỉ có 3 xương trong spine_chain (như nu.glb), tách xương đầu spine_chain[0] thành 2 đốt để có đủ Spine -> Spine1 -> Spine2 -> Neck!
    inserted_spine_name = None
    if len(spine_names_raw) == 3:
        b_hub = ebones[hips_keep_name]
        b_mid = ebones[spine_names_raw[0]]
        p_mid = (b_hub.head + b_mid.head) * 0.5
        b_new = ebones.new("__Inserted_Spine")
        b_new.head = b_hub.head.lerp(b_mid.head, 0.35)
        b_new.tail = b_mid.head.copy()
        b_new.parent = b_hub
        b_mid.parent = b_new
        inserted_spine_name = b_new.name
        spine_names_raw = [inserted_spine_name] + spine_names_raw
        print(f"  [RIG] Inserted missing Spine segment so Nam & Nu share identical 4-segment spine chain!")

    # Ánh xạ 4 xương cột sống -> Spine, Spine1, Spine2, Neck
    rename_map = {
        hips_keep_name: "mixamorig:Hips",
        spine_names_raw[0]: "mixamorig:Spine",
        spine_names_raw[1]: "mixamorig:Spine1",
        spine_names_raw[2]: "mixamorig:Spine2",
        spine_names_raw[3]: "mixamorig:Neck",
        head_root.name: "mixamorig:Head",
        l_sh: "mixamorig:LeftShoulder",
        l_arm: "mixamorig:LeftArm",
        l_fore: "mixamorig:LeftForeArm",
        l_hand: "mixamorig:LeftHand",
        r_sh: "mixamorig:RightShoulder",
        r_arm: "mixamorig:RightArm",
        r_fore: "mixamorig:RightForeArm",
        r_hand: "mixamorig:RightHand",
    }
    if head_top is not None:
        rename_map[head_top.name] = "mixamorig:HeadTop_End"
    rename_map.update(l_fmap)
    rename_map.update(r_fmap)
    rename_map.update(l_leg_map)
    rename_map.update(r_leg_map)

    # Tái gắn cha cho 2 vai (về Spine2 chuẩn Mixamo thay vì Neck!) và 5 ngón tay (về Hand nếu xóa Palm!)
    ebones[l_sh].parent = ebones[spine_names_raw[2]]
    ebones[r_sh].parent = ebones[spine_names_raw[2]]
    if l_palm:
        for ch in list(ebones[l_palm].children):
            ch.parent = ebones[l_hand]
    if r_palm:
        for ch in list(ebones[r_palm].children):
            ch.parent = ebones[r_hand]
    # Tách Hips làm xương gốc (parent = None)
    ebones[hips_keep_name].parent = None

    # Xóa các xương phụ (root0, pelvis, main_hips_raw nếu khác hub, 15 xương tà áo, 10 xương mặt, 2 xương palm thừa)
    bones_to_delete = set(extra_merge_to_hips) | set(skirt_bones) | set(facial_bones)
    if l_palm:
        bones_to_delete.add(l_palm)
    if r_palm:
        bones_to_delete.add(r_palm)

    # Chuyển về Object Mode để gộp vertex groups của xương thừa vào xương chuẩn trước khi xóa xương
    bpy.ops.object.mode_set(mode="OBJECT")
    # Đổi tên xương giữ lại sang chuẩn mixamorig:* (Blender tự động đổi tên vertex group tương ứng!)
    # Bước 1: đổi sang tên tạm tránh đụng tên
    for old_n in list(rename_map.keys()):
        if old_n in arm_obj.data.bones:
            arm_obj.data.bones[old_n].name = "__TMP__" + old_n
    for old_n, new_n in rename_map.items():
        tmp_n = "__TMP__" + old_n
        if tmp_n in arm_obj.data.bones:
            arm_obj.data.bones[tmp_n].name = new_n

    # Gộp trọng số xương phụ vào xương Mixamo chuẩn
    for src_n, dst_n in merge_pairs:
        merge_vertex_group_into(mesh_obj, src_n, dst_n)

    # Xóa vertex groups của 15 xương tà áo cũ (sẽ chia lại weight mượt ở bước tiếp theo)
    for sk_n in skirt_bones:
        vg = mesh_obj.vertex_groups.get(sk_n)
        if vg is not None:
            mesh_obj.vertex_groups.remove(vg)

    # Xóa các xương thừa trong Edit Mode
    bpy.ops.object.mode_set(mode="EDIT")
    ebones = arm_obj.data.edit_bones
    for dn in bones_to_delete:
        if dn in ebones:
            ebones.remove(ebones[dn])
    bpy.ops.object.mode_set(mode="OBJECT")

    # Đảm bảo tên Armature & Mesh đồng nhất với chuẩn dự án
    arm_obj.name = "SmartRigArmature"
    mesh_obj.name = "Mesh_0"
    print(f"  [RIG] Standardized skeleton count: {len(arm_obj.data.bones)} Mixamo bones")
    return robe_weights


def repaint_smooth_robe_weights(arm_obj, mesh_obj, robe_weights):
    """
    Chia lại trọng số xương mượt cho vùng đai lưng + tà áo dài (từ eo/hông xuống gấu áo):
    - Đai lưng / eo bám chắc theo `mixamorig:Hips` (chống bóp méo thắt lưng).
    - Tà áo dài trái/phải chia mượt theo trục X (sigmoid) và dọc theo `Hips -> UpLeg -> Leg`,
      kết hợp làm mượt Laplacian 6 lượt theo cạnh nối topology lưới để khi chạy sải dài hoặc
      cưỡi thú không bị kéo căng hay đâm xuyên đùi/gối.
    """
    bpy.context.view_layer.update()
    mw = mesh_obj.matrix_world
    bones = arm_obj.data.bones

    def bone_z(bname: str, fallback: float) -> float:
        b = bones.get(bname)
        if b is None:
            return fallback
        return (arm_obj.matrix_world @ b.head_local).z

    z_hips = bone_z("mixamorig:Hips", 0.90)
    z_spine = bone_z("mixamorig:Spine", 1.04)
    z_thigh = bone_z("mixamorig:LeftUpLeg", 0.84)
    z_knee = bone_z("mixamorig:LeftLeg", 0.465)
    z_ankle = bone_z("mixamorig:LeftFoot", 0.11)

    z_belt_bot = z_thigh + 0.085  # ~0.925m (mép dưới đai lưng)
    z_belt_top = z_spine + 0.020  # ~1.060m (mép trên đai lưng)

    target_bones = [
        "mixamorig:Hips",
        "mixamorig:Spine",
        "mixamorig:LeftUpLeg",
        "mixamorig:RightUpLeg",
        "mixamorig:LeftLeg",
        "mixamorig:RightLeg",
    ]
    for tb in target_bones:
        if mesh_obj.vertex_groups.get(tb) is None:
            mesh_obj.vertex_groups.new(name=tb)

    vg_idx_to_name = {vg.index: vg.name for vg in mesh_obj.vertex_groups}
    n_verts = len(mesh_obj.data.vertices)

    # Đọc toàn bộ trọng số hiện tại thành dict[vert_idx] -> dict[bone_name, weight]
    vert_w = [{} for _ in range(n_verts)]
    coords = []
    for v in mesh_obj.data.vertices:
        p = mw @ v.co
        coords.append(p)
        d = {}
        for g in v.groups:
            if g.weight > 1e-5:
                d[vg_idx_to_name[g.group]] = g.weight
        vert_w[v.index] = d

    # Xây danh sách đỉnh cần xử lý (tà áo dài + vùng đai lưng) và bảng láng giềng cạnh
    adj = [[] for _ in range(n_verts)]
    for e in mesh_obj.data.edges:
        a, b = e.vertices[0], e.vertices[1]
        adj[a].append(b)
        adj[b].append(a)

    # Xác định vùng tà áo dài & vùng đai lưng
    robe_affected = [False] * n_verts
    belt_locked = [False] * n_verts
    robe_count = 0
    belt_count = 0

    for i in range(n_verts):
        p = coords[i]
        rw = robe_weights[i]

        # 1. Vùng đai lưng / eo (tránh cánh tay ở |X| > 0.23)
        if (z_belt_bot <= p.z <= z_belt_top) and (abs(p.x) < 0.23):
            # Giữ nguyên nếu thuộc cánh tay/bàn tay
            arm_w = sum(w for bn, w in vert_w[i].items() if ("Arm" in bn or "Hand" in bn or "Shoulder" in bn))
            if arm_w < 0.25:
                t_up = smoothstep(z_belt_bot + 0.04, z_belt_top, p.z)
                w_sp = 0.28 * t_up
                w_hp = 1.0 - w_sp
                # Pha mượt với trọng số gốc để không tạo gờ gắt ở mép đai lưng
                alpha_belt = 0.82 if rw > 0.05 else 0.55
                old_d = vert_w[i]
                new_d = {}
                for bn, w in old_d.items():
                    new_d[bn] = w * (1.0 - alpha_belt)
                new_d["mixamorig:Hips"] = new_d.get("mixamorig:Hips", 0.0) + w_hp * alpha_belt
                new_d["mixamorig:Spine"] = new_d.get("mixamorig:Spine", 0.0) + w_sp * alpha_belt
                vert_w[i] = new_d
                belt_locked[i] = True
                belt_count += 1
                continue

        # 2. Vùng tà áo dài (từ dưới đai lưng xuống gấu áo, dựa trên robe_weights gốc từ 15 xương tà áo!)
        if rw > 0.02 and p.z < (z_belt_bot + 0.04):
            robe_affected[i] = True
            robe_count += 1

            # Độ rộng vùng chuyển trái/phải: rộng hơn ở hông (0.055m), gọn hơn xuống gấu áo (0.026m)
            # để vạt trái đi theo chân trái, vạt phải đi theo chân phải, còn sống lưng giữa chuyển mượt!
            t_down = smoothstep(z_belt_bot, z_knee, p.z)
            blend_hw = 0.055 * (1.0 - t_down) + 0.026 * t_down
            # Sigmoid mượt theo trục X (+X = Trái, -X = Phải)
            z_sig = max(-18.0, min(18.0, p.x / max(0.01, blend_hw)))
            s_left = 1.0 / (1.0 + math.exp(-z_sig))
            s_right = 1.0 - s_left

            # Đường cong dọc: Hips giảm dần từ mép dưới đai lưng -> giữa đùi
            w_hips = 0.88 * (1.0 - smoothstep(z_belt_bot, z_thigh - 0.14, p.z))
            w_hips = max(0.0, min(0.92, w_hips))
            w_legs = 1.0 - w_hips

            # Chia mượt giữa UpLeg (đùi) và Leg (gối/cẳng chân) từ trên gối xuống gấu áo:
            # Giới hạn Leg tối đa 0.68 ở gấu áo (32% UpLeg + 68% Leg) để tà áo rũ mềm khi chạy & cưỡi thú!
            t_leg = smoothstep(z_knee + 0.08, z_ankle + 0.08, p.z)
            frac_leg = 0.68 * t_leg
            frac_up = 1.0 - frac_leg

            target_d = {
                "mixamorig:Hips": w_hips,
                "mixamorig:LeftUpLeg": w_legs * frac_up * s_left,
                "mixamorig:RightUpLeg": w_legs * frac_up * s_right,
                "mixamorig:LeftLeg": w_legs * frac_leg * s_left,
                "mixamorig:RightLeg": w_legs * frac_leg * s_right,
            }

            # Pha theo độ thuộc tà áo `robe_alpha` để đỉnh nằm hoàn toàn trên tà áo nhận 100% weight mượt mới,
            # còn vùng giao tiếp tà áo/quần chuyển tiếp êm ái không bị giật
            robe_alpha = smoothstep(0.03, 0.28, rw)
            old_d = vert_w[i]
            # Chuẩn hóa phần old_d (do 15 xương tà áo đã xóa nên tổng old_d hiện = 1 - rw)
            old_sum = sum(old_d.values())
            merged = {}
            if old_sum > 1e-4 and robe_alpha < 0.999:
                inv_os = (1.0 - robe_alpha) / old_sum
                for bn, w in old_d.items():
                    merged[bn] = w * inv_os
            else:
                robe_alpha = 1.0
            for bn, w in target_d.items():
                if w > 1e-5:
                    merged[bn] = merged.get(bn, 0.0) + w * robe_alpha
            vert_w[i] = merged

    # 3. Làm mượt Laplacian 6 lượt dọc theo cạnh nối của vùng tà áo (giữ đỉnh đai lưng bám vững)
    for _it in range(6):
        next_w = [None] * n_verts
        for i in range(n_verts):
            if not robe_affected[i] or belt_locked[i] or not adj[i]:
                continue
            acc = {}
            # Giữ 45% chính nó + 55% trung bình láng giềng cùng vùng tà áo/hông
            for bn, w in vert_w[i].items():
                acc[bn] = w * 0.45
            nb_valid = [nb for nb in adj[i] if (robe_affected[nb] or belt_locked[nb])]
            if not nb_valid:
                continue
            inv_nb = 0.55 / float(len(nb_valid))
            for nb in nb_valid:
                for bn, w in vert_w[nb].items():
                    acc[bn] = acc.get(bn, 0.0) + w * inv_nb
            next_w[i] = acc
        for i in range(n_verts):
            if next_w[i] is not None:
                vert_w[i] = next_w[i]

    # 4. Ghi ngược trọng số sạch (top 4 xương lớn nhất, tổng = 1.0000) vào Mesh
    # Xóa weight cũ trên các đỉnh đã chỉnh để tránh rác nhóm cũ
    all_vgs = {vg.name: vg for vg in mesh_obj.vertex_groups}
    for i in range(n_verts):
        if not (robe_affected[i] or belt_locked[i]):
            # Đảm bảo đỉnh ngoài vùng tà áo cũng chuẩn hóa tổng = 1.0
            s = sum(vert_w[i].values())
            if abs(s - 1.0) <= 0.005:
                continue
        items = sorted([(bn, w) for bn, w in vert_w[i].items() if w > 1e-4 and bn in all_vgs], key=lambda kv: -kv[1])[:4]
        tot = sum(w for _, w in items)
        if tot <= 1e-6:
            items = [("mixamorig:Hips", 1.0)]
            tot = 1.0
        # Gỡ hết nhóm cũ của đỉnh i
        for g in list(mesh_obj.data.vertices[i].groups):
            vg_old = mesh_obj.vertex_groups[g.group]
            vg_old.remove([i])
        for bn, w in items:
            all_vgs[bn].add([i], w / tot, "REPLACE")

    # Chuẩn hóa lần cuối toàn bộ mesh (limit 4 + normalize)
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)

    print(f"  [WEIGHTS] Repainted & smoothed: belt_verts={belt_count}, robe_verts={robe_count} (6x Laplacian, max 4 bones/vert)")


def process_one(src_name: str, dst_name: str):
    src_path = os.path.join(RAW_DIR, src_name)
    dst_path = os.path.join(OUT_DIR, dst_name)
    print(f"\n==============================================================")
    print(f"PROCESSING: {src_name} -> processed/{dst_name}")
    print(f"==============================================================")
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=src_path)
    arm_obj, mesh_obj = get_armature_and_mesh()

    weld_mesh_vertices(mesh_obj)
    normalize_scale_origin_and_apply(arm_obj, mesh_obj, target_h=TARGET_HEIGHT)
    robe_weights = standardize_skeleton_to_mixamo(arm_obj, mesh_obj)
    repaint_smooth_robe_weights(arm_obj, mesh_obj, robe_weights)

    # Chọn Armature + Mesh và xuất GLB sạch
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    bpy.ops.export_scene.gltf(
        filepath=dst_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_skins=True,
        export_all_influences=False,
        export_animations=False,
    )
    print(f"  [EXPORTED] {dst_path} ({os.path.getsize(dst_path)/1024/1024:.2f} MB)")


def main():
    process_one("nam.glb", "nam_processed.glb")
    process_one("nu.glb", "nu_processed.glb")
    print("\n[ALL DONE] Blender 5.2 CLI processing finished cleanly.")


if __name__ == "__main__":
    main()
