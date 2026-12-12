class_name EquipmentVisual3D
extends RefCounted

# ==============================================================================
# HỆ THỐNG HIỂN THỊ 5 SLOT TRANG BỊ 3D ĐỒNG BỘ (RƠI ĐẤT <-> KHO ĐỒ <-> MẶC NGƯỜI)
# - Bảo toàn 100% model nam.glb / nu.glb, bộ 24 animation, AnimPoseModifier3D,
#   vị trí/hướng cầm vũ khí, tư thế tay và RGB Mask 1024x1024.
# - Shader PBR phân tầng 3 lớp (Thân giáp / Viền kim loại / Dây da & khe tối)
#   giúp tách khối rõ ràng, không bệt 1 màu, không bóng nhựa gắt.
# - Hỗ trợ EquipmentTuningConfig (F9) chỉnh thời gian thực: độ lớn, chiều dài
#   tay giáp, phần chân giáp, giày, nón mão, phụ kiện & thu gọn lưới gốc chống lòi.
# ==============================================================================

const META_TAG: String = "is_worn_equip_slot"
## Công tắc tạm tắt/bật hiển thị mô hình 3D trang phục trên người (Nón Mão / Y Phục / Giày).
## - false: Hiển thị nhân vật gốc nam.glb/nu.glb + vũ khí chuẩn gọn gàng; GIỮ NGUYÊN 100% slot trang bị, chỉ số, cường hóa, rèn, giao dịch, icon, Trận Bàn & Công Pháp.
## - true: Bật lại toàn bộ hệ thống gắn mesh 3D trang phục + UV hide mask + F9 tuner mà không cần viết lại.
static var ENABLE_WORN_OUTFIT_3D: bool = false
const SLOT_NODES: Array[String] = [
	"EquipNonMaoAttach",
	"EquipYPhucSkinnedMesh",
	"EquipPhuKienAttach",
	"EquipGiayLeftAttach",
	"EquipGiayRightAttach",
]

const HEAD_BONES: Array[String] = ["mixamorig_Head", "mixamorig:Head", "Head"]
const HIPS_BONES: Array[String] = ["mixamorig_Hips", "mixamorig:Hips", "Hips"]
const L_ARM_BONES: Array[String] = ["mixamorig_LeftArm", "mixamorig:LeftArm", "LeftArm"]
const R_ARM_BONES: Array[String] = ["mixamorig_RightArm", "mixamorig:RightArm", "RightArm"]
const L_FOREARM_BONES: Array[String] = ["mixamorig_LeftForeArm", "mixamorig:LeftForeArm", "LeftForeArm"]
const R_FOREARM_BONES: Array[String] = ["mixamorig_RightForeArm", "mixamorig:RightForeArm", "RightForeArm"]
const L_HAND_BONES: Array[String] = ["mixamorig_LeftHand", "mixamorig:LeftHand", "LeftHand"]
const R_HAND_BONES: Array[String] = ["mixamorig_RightHand", "mixamorig:RightHand", "RightHand"]
const L_FOOT_BONES: Array[String] = ["mixamorig_LeftFoot", "mixamorig:LeftFoot", "LeftFoot"]
const R_FOOT_BONES: Array[String] = ["mixamorig_RightFoot", "mixamorig:RightFoot", "RightFoot"]

static var _scene_cache: Dictionary = {}
static var _y_phuc_rig_cache: Dictionary = {}

static func _load_packed(path: String) -> PackedScene:
	if path.is_empty():
		return null
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps:
		_scene_cache[path] = ps
	return ps

static func _find_skeleton(node: Node) -> Skeleton3D:
	if not is_instance_valid(node):
		return null
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		if c is BoneAttachment3D:
			continue
		var found := _find_skeleton(c)
		if found:
			return found
	return null

static func _find_bone(skel: Skeleton3D, candidates: Array[String]) -> int:
	if not is_instance_valid(skel):
		return -1
	for bn in candidates:
		var idx := skel.find_bone(bn)
		if idx >= 0:
			return idx
	return -1

## Áp dụng hệ phối màu & phân vùng chuẩn từ EquipmentColorSystem (RGB Mask 1024x1024 / Named Material, 0% lem)
static func apply_variant_material(root_node: Node, vis_info: Dictionary, skip_node: Node = null) -> void:
	if not is_instance_valid(root_node) or vis_info.is_empty():
		return
	var prof: Dictionary = vis_info
	if not prof.has("mask_path") and prof.has("glb_path"):
		prof = prof.duplicate(true)
		var mp := EquipmentColorSystem.resolve_mask_path_for_glb(str(prof.get("glb_path", "")))
		prof["mask_path"] = mp
		prof["segmentation_mode"] = "rgb_mask" if not mp.is_empty() else ("material_name" if str(prof.get("slot", "")) == "Phụ Kiện" else "pbr_fallback")
		prof["primary_color"] = prof.get("tint", Color.WHITE)
		prof["secondary_color"] = prof.get("sub", Color(0.15, 0.16, 0.20))
		prof["trim_color"] = prof.get("accent", Color(0.96, 0.78, 0.34))
	EquipmentColorSystem.apply_to_node(root_node, prof, skip_node)

static func clear_variant_material(root_node: Node) -> void:
	if not is_instance_valid(root_node):
		return
	if root_node is MeshInstance3D:
		var mi := root_node as MeshInstance3D
		if mi.mesh:
			for s_i in range(mi.mesh.get_surface_count()):
				var ov := mi.get_surface_override_material(s_i)
				if ov and ov.has_meta("is_equip_variant_mat"):
					mi.set_surface_override_material(s_i, null)
		if mi.has_meta("equip_mask_path"):
			mi.remove_meta("equip_mask_path")
	for c in root_node.get_children():
		clear_variant_material(c)

static func clear_worn_equipment(model_root: Node) -> void:
	if not is_instance_valid(model_root):
		return
	var skel := _find_skeleton(model_root)
	var parents: Array[Node] = [model_root]
	if is_instance_valid(skel):
		parents.append(skel)
	for p in parents:
		for c in p.get_children():
			if is_instance_valid(c) and (c.has_meta(META_TAG) or (c.name in SLOT_NODES)):
				p.remove_child(c)
				c.queue_free()
	OutfitDye3D.set_equipment_underlay_mask(model_root, false, false, "", null, false)

## Đồng bộ toàn bộ 5 slot trang bị hiển thị lên model nhân vật 3D (Player3D hoặc CharacterUI Preview)
static func sync_all_equipment(model_root: Node, gender: String, gear_map: Dictionary, equipped_weapon_node: Node3D = null) -> void:
	if not is_instance_valid(model_root):
		return
	EquipmentTuningConfig.ensure_loaded()
	clear_worn_equipment(model_root)

	var g_tag: String = "nu" if (gender.to_lower() == "nu" or "Nữ" in gender) else "nam"
	if not ENABLE_WORN_OUTFIT_3D:
		if is_instance_valid(equipped_weapon_node):
			if not equipped_weapon_node.has_meta("base_weapon_scale_ref"):
				equipped_weapon_node.set_meta("base_weapon_scale_ref", equipped_weapon_node.scale)
			var orig_ws: Vector3 = equipped_weapon_node.get_meta("base_weapon_scale_ref", Vector3.ONE)
			equipped_weapon_node.scale = orig_ws
			clear_variant_material(equipped_weapon_node)
		return

	var skel := _find_skeleton(model_root)
	if not is_instance_valid(skel):
		return

	var global_sc: float = clampf(EquipmentTuningConfig.get_float("global_scale"), 0.70, 1.40)

	# 1. SLOT PHÁP BẢO: phối màu phân tầng + scale bổ sung (không làm hỏng weapon_offsets.cfg gốc)
	var phap_bao: Dictionary = gear_map.get("Pháp Bảo", {})
	if is_instance_valid(equipped_weapon_node):
		if not equipped_weapon_node.has_meta("base_weapon_scale_ref"):
			equipped_weapon_node.set_meta("base_weapon_scale_ref", equipped_weapon_node.scale)
		var base_ws: Vector3 = equipped_weapon_node.get_meta("base_weapon_scale_ref", Vector3.ONE)
		var pb_sc: float = clampf(EquipmentTuningConfig.get_float("phap_bao_scale"), 0.60, 1.60)
		equipped_weapon_node.scale = base_ws * (pb_sc * global_sc)
		if not phap_bao.is_empty():
			var wp_prof := EquipmentColorSystem.resolve_color_profile(phap_bao, g_tag)
			apply_variant_material(equipped_weapon_node, wp_prof)
		else:
			clear_variant_material(equipped_weapon_node)

	# 2. SLOT NÓN MÃO: gắn xương mixamorig:Head (+ offset F9 tách rời Apply Transform gốc)
	var non_mao: Dictionary = gear_map.get("Nón Mão", {})
	if not non_mao.is_empty():
		_attach_non_mao(skel, non_mao, g_tag, global_sc)

	# 3. SLOT Y PHỤC: gắn Mesh đã skin 57 bone (+ biến dạng thời gian thực tay giáp / chân giáp / độ lớn F9)
	var y_phuc: Dictionary = gear_map.get("Y Phục", {})
	if not y_phuc.is_empty():
		_attach_y_phuc(skel, y_phuc, g_tag, global_sc)

	# 4. SLOT PHỤ KIỆN: chuẩn MU Online — KHÔNG gắn mesh 3D lên nhân vật (chỉ giữ slot kho đồ, chỉ số, cường hóa & icon 2D như Trận Bàn / Công Pháp)

	# 5. SLOT GIÀY: tách BootLeft -> LeftFoot & BootRight -> RightFoot (+ chỉnh cỡ/độ cao/vị trí F9)
	var giay: Dictionary = gear_map.get("Giày", {})
	if not giay.is_empty():
		_attach_giay(skel, giay, g_tag, global_sc)

	# 6. Tự động ẩn sạch vùng lưới gốc tương ứng bằng UV Hide Mask 1024x1024 (R=Y Phục, G=Tóc dưới Nón Giáp Nặng, B=Bàn chân dưới Giày)
	var model_path := "res://assets_3d/nu.glb" if g_tag == "nu" else "res://assets_3d/nam.glb"
	var has_heavy_non_mao: bool = false
	if not non_mao.is_empty():
		var nm_vis := VatPham.resolve_equipment_visual(non_mao, g_tag)
		has_heavy_non_mao = (str(nm_vis.get("branch", "")) == "giap_nang")
	OutfitDye3D.set_equipment_underlay_mask(model_root, not y_phuc.is_empty(), not giay.is_empty(), model_path, equipped_weapon_node, has_heavy_non_mao)

static func _attach_non_mao(skel: Skeleton3D, item: Dictionary, g_tag: String, global_sc: float) -> void:
	var head_idx := _find_bone(skel, HEAD_BONES)
	if head_idx < 0:
		return
	var vis := EquipmentColorSystem.resolve_color_profile(item, g_tag)
	var ps := _load_packed(str(vis.get("glb_path", "")))
	if ps == null:
		return
	var inst := ps.instantiate() as Node3D
	if not is_instance_valid(inst):
		return

	var branch: String = str(vis.get("branch", "giap_nang"))
	var tune: Dictionary = EquipmentTuningConfig.get_piece_tuning("Nón Mão", branch, g_tag)

	var ba := BoneAttachment3D.new()
	ba.name = "EquipNonMaoAttach"
	ba.bone_name = skel.get_bone_name(head_idx)
	ba.override_pose = false
	ba.set_meta(META_TAG, true)
	skel.add_child(ba)

	var head_rest := skel.get_bone_global_rest(head_idx)
	var is_heavy: bool = (branch == "giap_nang")
	var target_y: float
	var target_z: float
	if is_heavy:
		target_y = (1.542 if g_tag == "nam" else 1.545) + float(tune.get("pos_y", 0.0))
		target_z = (0.080 if g_tag == "nam" else 0.036) + float(tune.get("pos_z", 0.0))
	else:
		target_y = (1.560 if g_tag == "nam" else 1.582) + float(tune.get("pos_y", 0.0))
		target_z = (0.082 if g_tag == "nam" else 0.046) + float(tune.get("pos_z", 0.0))
	var rot_basis := Basis.from_euler(Vector3(
		deg_to_rad(float(tune.get("rot_x", 0.0))),
		deg_to_rad(float(tune.get("rot_y", 0.0))),
		0.0
	))
	var target_rest := Transform3D(rot_basis, Vector3(head_rest.origin.x, target_y, target_z))

	var holder := Node3D.new()
	holder.name = "NonMaoHolder"
	holder.set_meta(META_TAG, true)
	holder.transform = head_rest.affine_inverse() * target_rest
	ba.add_child(holder)

	var piece_sc: float = clampf(float(tune.get("scale", 1.0)) * global_sc, 0.55, 1.65)
	inst.scale = Vector3.ONE * piece_sc
	inst.set_meta(META_TAG, true)
	_tag_meta_recursive(inst)
	apply_variant_material(inst, vis)
	holder.add_child(inst)

static func _get_y_phuc_rig_cache(glb_path: String, orig_mesh: ArrayMesh, skel: Skeleton3D) -> Dictionary:
	if _y_phuc_rig_cache.has(glb_path):
		return _y_phuc_rig_cache[glb_path]

	# Chuỗi 2 đoạn xương tay chính xác (UpperArm -> Elbow -> Wrist) từ Rest Pose của Skeleton3D
	var l_sh_i := _find_bone(skel, L_ARM_BONES)
	var l_el_i := _find_bone(skel, L_FOREARM_BONES)
	var l_wr_i := _find_bone(skel, L_HAND_BONES)
	var r_sh_i := _find_bone(skel, R_ARM_BONES)
	var r_el_i := _find_bone(skel, R_FOREARM_BONES)
	var r_wr_i := _find_bone(skel, R_HAND_BONES)
	var hips_i := _find_bone(skel, HIPS_BONES)

	var l_sh_pos: Vector3 = skel.get_bone_global_rest(l_sh_i).origin if l_sh_i >= 0 else Vector3(0.16, 1.305, 0.02)
	var l_el_pos: Vector3 = skel.get_bone_global_rest(l_el_i).origin if l_el_i >= 0 else Vector3(0.296, 1.115, 0.02)
	var l_wr_pos: Vector3 = skel.get_bone_global_rest(l_wr_i).origin if l_wr_i >= 0 else Vector3(0.435, 0.950, 0.08)
	var r_sh_pos: Vector3 = skel.get_bone_global_rest(r_sh_i).origin if r_sh_i >= 0 else Vector3(-0.16, 1.305, 0.02)
	var r_el_pos: Vector3 = skel.get_bone_global_rest(r_el_i).origin if r_el_i >= 0 else Vector3(-0.296, 1.115, 0.02)
	var r_wr_pos: Vector3 = skel.get_bone_global_rest(r_wr_i).origin if r_wr_i >= 0 else Vector3(-0.435, 0.950, 0.08)
	var hips_pos: Vector3 = skel.get_bone_global_rest(hips_i).origin if hips_i >= 0 else Vector3(0.0, 1.01, 0.07)

	var l_up_vec: Vector3 = l_el_pos - l_sh_pos
	var l_up_len: float = maxf(0.10, l_up_vec.length())
	var l_up_dir: Vector3 = l_up_vec / l_up_len
	var l_fa_vec: Vector3 = l_wr_pos - l_el_pos
	var l_fa_len: float = maxf(0.10, l_fa_vec.length())
	var l_fa_dir: Vector3 = l_fa_vec / l_fa_len

	var r_up_vec: Vector3 = r_el_pos - r_sh_pos
	var r_up_len: float = maxf(0.10, r_up_vec.length())
	var r_up_dir: Vector3 = r_up_vec / r_up_len
	var r_fa_vec: Vector3 = r_wr_pos - r_el_pos
	var r_fa_len: float = maxf(0.10, r_fa_vec.length())
	var r_fa_dir: Vector3 = r_fa_vec / r_fa_len

	var l_up_set: Dictionary = {}
	var l_fa_set: Dictionary = {}
	var r_up_set: Dictionary = {}
	var r_fa_set: Dictionary = {}
	for b_idx in range(skel.get_bone_count()):
		var bn: String = skel.get_bone_name(b_idx)
		if ("LeftForeArm" in bn) or ("LeftHand" in bn):
			l_fa_set[b_idx] = true
		elif ("LeftArm" in bn):
			l_up_set[b_idx] = true
		elif ("RightForeArm" in bn) or ("RightHand" in bn):
			r_fa_set[b_idx] = true
		elif ("RightArm" in bn):
			r_up_set[b_idx] = true

	var surfaces: Array = []
	for s_i in range(orig_mesh.get_surface_count()):
		var arrs := orig_mesh.surface_get_arrays(s_i)
		var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrs[Mesh.ARRAY_BONES] if arrs[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var weights: PackedFloat32Array = arrs[Mesh.ARRAY_WEIGHTS] if arrs[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
		var v_cnt: int = verts.size()
		var stride: int = 0
		if v_cnt > 0 and bones.size() >= v_cnt * 4:
			stride = 8 if bones.size() >= v_cnt * 8 else 4

		var arm_w := PackedFloat32Array()
		var arm_seg := PackedFloat32Array() # 0.0 = UpperArm, 1.0 = ForeArm (mượt qua khuỷu tay!)
		var arm_t := PackedFloat32Array()
		var arm_rad := PackedVector3Array()
		var leg_w := PackedFloat32Array()
		arm_w.resize(v_cnt)
		arm_seg.resize(v_cnt)
		arm_t.resize(v_cnt)
		arm_rad.resize(v_cnt)
		leg_w.resize(v_cnt)

		for i in range(v_cnt):
			var v: Vector3 = verts[i]
			var luw: float = 0.0
			var lfw: float = 0.0
			var ruw: float = 0.0
			var rfw: float = 0.0
			if stride > 0:
				var base_o: int = i * stride
				for k in range(stride):
					var bi: int = bones[base_o + k]
					var bw: float = weights[base_o + k]
					if bw <= 0.001:
						continue
					if l_fa_set.has(bi): lfw += bw
					elif l_up_set.has(bi): luw += bw
					elif r_fa_set.has(bi): rfw += bw
					elif r_up_set.has(bi): ruw += bw

			var lw: float = luw + lfw
			var rw: float = ruw + rfw
			if lw > rw and lw > 0.12:
				var fa_ratio: float = clampf(lfw / maxf(lw, 0.001), 0.0, 1.0)
				var u_proj: float = clampf((v - l_sh_pos).dot(l_up_dir) / l_up_len, 0.0, 1.15)
				var f_proj: float = clampf((v - l_el_pos).dot(l_fa_dir) / l_fa_len, 0.0, 1.15)
				var rad_up: Vector3 = (v - l_sh_pos) - l_up_dir * (u_proj * l_up_len)
				var rad_fa: Vector3 = (v - l_el_pos) - l_fa_dir * (f_proj * l_fa_len)
				arm_w[i] = lw
				arm_seg[i] = fa_ratio
				arm_t[i] = lerpf(u_proj * 0.5, 0.5 + f_proj * 0.5, fa_ratio)
				arm_rad[i] = rad_up.lerp(rad_fa, fa_ratio)
			elif rw > 0.12:
				var fa_ratio_r: float = clampf(rfw / maxf(rw, 0.001), 0.0, 1.0)
				var u_proj_r: float = clampf((v - r_sh_pos).dot(r_up_dir) / r_up_len, 0.0, 1.15)
				var f_proj_r: float = clampf((v - r_el_pos).dot(r_fa_dir) / r_fa_len, 0.0, 1.15)
				var rad_up_r: Vector3 = (v - r_sh_pos) - r_up_dir * (u_proj_r * r_up_len)
				var rad_fa_r: Vector3 = (v - r_el_pos) - r_fa_dir * (f_proj_r * r_fa_len)
				arm_w[i] = -rw
				arm_seg[i] = fa_ratio_r
				arm_t[i] = lerpf(u_proj_r * 0.5, 0.5 + f_proj_r * 0.5, fa_ratio_r)
				arm_rad[i] = rad_up_r.lerp(rad_fa_r, fa_ratio_r)
			else:
				arm_w[i] = 0.0
				arm_seg[i] = 0.0
				arm_t[i] = 0.0
				arm_rad[i] = Vector3.ZERO

			# Trọng số vùng chân/tà giáp (chỉ phần thân dưới hips_pos.y, hoàn toàn độc lập với tay giáp)
			if v.y < hips_pos.y + 0.02 and lw < 0.12 and rw < 0.12:
				var depth: float = clampf((hips_pos.y + 0.02 - v.y) / 0.50, 0.0, 1.0)
				leg_w[i] = depth * depth * (3.0 - 2.0 * depth)
			else:
				leg_w[i] = 0.0

		surfaces.append({
			"primitive": orig_mesh.surface_get_primitive_type(s_i),
			"material": orig_mesh.surface_get_material(s_i),
			"arrays": arrs,
			"orig_verts": verts.duplicate(),
			"arm_w": arm_w,
			"arm_seg": arm_seg,
			"arm_t": arm_t,
			"arm_rad": arm_rad,
			"leg_w": leg_w,
		})

	var cache_entry := {
		"l_up_dir": l_up_dir,
		"l_fa_dir": l_fa_dir,
		"r_up_dir": r_up_dir,
		"r_fa_dir": r_fa_dir,
		"hips_pos": hips_pos,
		"surfaces": surfaces,
	}
	_y_phuc_rig_cache[glb_path] = cache_entry
	return cache_entry

static func _build_deformed_y_phuc_mesh(glb_path: String, orig_mesh: ArrayMesh, skel: Skeleton3D, tune: Dictionary, global_sc: float) -> ArrayMesh:
	var piece_sc: float = clampf(float(tune.get("scale", 1.0)) * global_sc, 0.65, 1.50)
	var arm_len_delta: float = float(tune.get("arm_length", 0.0))
	var arm_rad_mult: float = clampf(float(tune.get("arm_radius", 1.0)), 0.70, 1.45)
	var leg_len_delta: float = float(tune.get("leg_length", 0.0))
	var leg_flare_mult: float = clampf(float(tune.get("leg_flare", 1.0)), 0.70, 1.50)
	var torso_inflate: float = float(tune.get("torso_inflate", 0.0))
	var offset_y: float = float(tune.get("offset_y", 0.0))
	var offset_z: float = float(tune.get("offset_z", 0.0))

	var is_neutral: bool = (
		absf(piece_sc - 1.0) < 0.002 and
		absf(arm_len_delta) < 0.001 and
		absf(arm_rad_mult - 1.0) < 0.002 and
		absf(leg_len_delta) < 0.001 and
		absf(leg_flare_mult - 1.0) < 0.002 and
		absf(torso_inflate) < 0.0005 and
		absf(offset_y) < 0.001 and
		absf(offset_z) < 0.001
	)
	if is_neutral:
		return orig_mesh

	var cache: Dictionary = _get_y_phuc_rig_cache(glb_path, orig_mesh, skel)
	var l_up: Vector3 = cache["l_up_dir"]
	var l_fa: Vector3 = cache["l_fa_dir"]
	var r_up: Vector3 = cache["r_up_dir"]
	var r_fa: Vector3 = cache["r_fa_dir"]
	var hips_pos: Vector3 = cache["hips_pos"]
	var pivot := Vector3(0.0, hips_pos.y + 0.10, hips_pos.z)

	var out_mesh := ArrayMesh.new()
	for surf in cache["surfaces"]:
		var base_arrs: Array = surf["arrays"].duplicate(false)
		var orig_v: PackedVector3Array = surf["orig_verts"]
		var arm_w: PackedFloat32Array = surf["arm_w"]
		var arm_seg: PackedFloat32Array = surf["arm_seg"]
		var arm_t: PackedFloat32Array = surf["arm_t"]
		var arm_rad: PackedVector3Array = surf["arm_rad"]
		var leg_w: PackedFloat32Array = surf["leg_w"]

		var new_v := PackedVector3Array()
		new_v.resize(orig_v.size())
		for i in range(orig_v.size()):
			var v: Vector3 = orig_v[i]
			var aw: float = arm_w[i]

			# 1. Nở/ôm thân giáp theo bán kính quanh trục sống lưng (0% nứt hở đường may UV giữa các mảnh rời!)
			if absf(torso_inflate) > 0.0002:
				var rad_xz := Vector2(v.x, v.z - hips_pos.z)
				var r_len: float = rad_xz.length()
				if r_len > 0.025:
					var rad_dir := rad_xz / r_len
					var torso_only: float = clampf(1.0 - absf(aw) * 1.15, 0.0, 1.0)
					v.x += rad_dir.x * torso_inflate * torso_only
					v.z += rad_dir.y * torso_inflate * torso_only

			# 2. Chiều dài & độ ôm ống tay giáp bám mượt C1 dọc 2 đoạn xương UpperArm -> ForeArm (không giật vai / lệch cổ tay!)
			if absf(aw) > 0.08:
				var aw_sm: float = clampf((absf(aw) - 0.08) / 0.28, 0.0, 1.0)
				aw_sm = aw_sm * aw_sm * (3.0 - 2.0 * aw_sm)
				var t_a: float = arm_t[i]
				if t_a > 0.06 and aw_sm > 0.001:
					var smooth_t: float = clampf((t_a - 0.06) / 0.28, 0.0, 1.0)
					smooth_t = smooth_t * smooth_t * (3.0 - 2.0 * smooth_t)
					var w_abs: float = aw_sm * smooth_t
					if absf(arm_len_delta) > 0.0005:
						var seg_f: float = arm_seg[i]
						var up_d: Vector3 = l_up if aw > 0.0 else r_up
						var fa_d: Vector3 = l_fa if aw > 0.0 else r_fa
						# Đoạn trên vai trượt dọc UpperArm, đoạn cẳng tay trượt dọc ForeArm -> giữ thẳng cổ tay!
						var slide_dir: Vector3 = up_d.lerp(fa_d, seg_f).normalized()
						v += slide_dir * (arm_len_delta * t_a * w_abs)
					if absf(arm_rad_mult - 1.0) > 0.002:
						v += arm_rad[i] * ((arm_rad_mult - 1.0) * w_abs)

			# 3. Phần chân / tà giáp (chiều dài & độ xòe quanh đùi/hông)
			var lw_f: float = leg_w[i]
			if lw_f > 0.005:
				if absf(leg_len_delta) > 0.0005:
					v.y -= leg_len_delta * lw_f
				if absf(leg_flare_mult - 1.0) > 0.002:
					var f_sc: float = 1.0 + (leg_flare_mult - 1.0) * lw_f
					v.x *= f_sc
					v.z = hips_pos.z + (v.z - hips_pos.z) * f_sc

			# 4. Độ lớn tổng thể & dịch cao độ Y / trước-sau Z
			if absf(piece_sc - 1.0) > 0.002:
				v = pivot + (v - pivot) * piece_sc
			v.y += offset_y
			v.z += offset_z
			new_v[i] = v

		base_arrs[Mesh.ARRAY_VERTEX] = new_v
		out_mesh.add_surface_from_arrays(int(surf["primitive"]), base_arrs)
		var out_idx: int = out_mesh.get_surface_count() - 1
		if surf["material"] != null:
			out_mesh.surface_set_material(out_idx, surf["material"])
	return out_mesh

static func _attach_y_phuc(skel: Skeleton3D, item: Dictionary, g_tag: String, global_sc: float) -> void:
	var vis := EquipmentColorSystem.resolve_color_profile(item, g_tag)
	var glb_path: String = str(vis.get("glb_path", ""))
	var ps := _load_packed(glb_path)
	if ps == null:
		return
	var inst := ps.instantiate()
	if not is_instance_valid(inst):
		return

	var meshes: Array[MeshInstance3D] = []
	_collect_skinned_meshes(inst, meshes)
	if meshes.is_empty():
		inst.queue_free()
		return

	# Chọn đúng mesh giáp chính (nhiều đỉnh nhất / có skin, bỏ qua helper Icosphere nhỏ nếu có)
	var mi: MeshInstance3D = meshes[0]
	var best_score: int = -1
	for cand in meshes:
		var score: int = 0
		if cand.skin != null:
			score += 100000
		if "Icosphere" in cand.name:
			score -= 50000
		if cand.mesh and cand.mesh.get_surface_count() > 0:
			var a := cand.mesh.surface_get_arrays(0)
			if a.size() > Mesh.ARRAY_VERTEX and a[Mesh.ARRAY_VERTEX] is PackedVector3Array:
				score += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if score > best_score:
			best_score = score
			mi = cand

	if mi.get_parent():
		mi.get_parent().remove_child(mi)
	_clear_owner_recursive(mi)
	mi.name = "EquipYPhucSkinnedMesh"
	mi.transform = Transform3D.IDENTITY
	mi.set_meta(META_TAG, true)

	var branch: String = str(vis.get("branch", "giap_nang"))
	var tune: Dictionary = EquipmentTuningConfig.get_piece_tuning("Y Phục", branch, g_tag)
	if mi.mesh is ArrayMesh:
		mi.mesh = _build_deformed_y_phuc_mesh(glb_path, mi.mesh as ArrayMesh, skel, tune, global_sc)

	skel.add_child(mi)
	mi.skeleton = mi.get_path_to(skel)
	apply_variant_material(mi, vis)
	inst.queue_free()

static func _attach_giay(skel: Skeleton3D, item: Dictionary, g_tag: String, global_sc: float) -> void:
	var vis := EquipmentColorSystem.resolve_color_profile(item, g_tag)
	var ps := _load_packed(str(vis.get("glb_path", "")))
	if ps == null:
		return
	var inst := ps.instantiate() as Node3D
	if not is_instance_valid(inst):
		return

	var branch: String = str(vis.get("branch", "giap_nang"))
	var tune: Dictionary = EquipmentTuningConfig.get_piece_tuning("Giày", branch, g_tag)

	var left_boot := _find_node_by_substr(inst, "BootLeft") as Node3D
	var right_boot := _find_node_by_substr(inst, "BootRight") as Node3D

	var lf_idx := _find_bone(skel, L_FOOT_BONES)
	var rf_idx := _find_bone(skel, R_FOOT_BONES)

	if is_instance_valid(left_boot) and lf_idx >= 0:
		_mount_single_boot(skel, lf_idx, "EquipGiayLeftAttach", left_boot, vis, g_tag, tune, global_sc, 1.0)
	if is_instance_valid(right_boot) and rf_idx >= 0:
		_mount_single_boot(skel, rf_idx, "EquipGiayRightAttach", right_boot, vis, g_tag, tune, global_sc, -1.0)

	inst.queue_free()

static func _mount_single_boot(skel: Skeleton3D, foot_idx: int, attach_name: String, boot_node: Node3D, vis: Dictionary, g_tag: String, tune: Dictionary, global_sc: float, side_sign: float) -> void:
	if boot_node.get_parent():
		boot_node.get_parent().remove_child(boot_node)
	_clear_owner_recursive(boot_node)
	var ba := BoneAttachment3D.new()
	ba.name = attach_name
	ba.bone_name = skel.get_bone_name(foot_idx)
	ba.override_pose = false
	ba.set_meta(META_TAG, true)
	skel.add_child(ba)

	var foot_rest := skel.get_bone_global_rest(foot_idx)
	var z_nudge: float = (-0.010 if g_tag == "nam" else -0.012) + float(tune.get("pos_z", 0.0))
	var y_base: float = 0.002 + float(tune.get("pos_y", 0.0))
	var x_off: float = float(tune.get("pos_x", 0.0)) * side_sign
	var rot_b := Basis.from_euler(Vector3(deg_to_rad(float(tune.get("rot_x", 0.0))), 0.0, 0.0))
	var target_rest := Transform3D(rot_b, Vector3(foot_rest.origin.x + x_off, y_base, foot_rest.origin.z + z_nudge))

	var holder := Node3D.new()
	holder.name = attach_name + "_Holder"
	holder.set_meta(META_TAG, true)
	holder.transform = foot_rest.affine_inverse() * target_rest
	ba.add_child(holder)

	var sc_xz: float = clampf(float(tune.get("scale", 1.0)) * global_sc, 0.60, 1.60)
	var sc_y: float = clampf(sc_xz * float(tune.get("height_scale", 1.0)), 0.55, 1.75)
	boot_node.position = Vector3.ZERO
	boot_node.rotation = Vector3.ZERO
	boot_node.scale = Vector3(sc_xz, sc_y, sc_xz)
	_tag_meta_recursive(boot_node)
	apply_variant_material(boot_node, vis)
	holder.add_child(boot_node)

static func _collect_skinned_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			out.append(mi)
	for c in node.get_children():
		_collect_skinned_meshes(c, out)

static func _find_node_by_substr(node: Node, sub: String) -> Node:
	if sub in node.name:
		return node
	for c in node.get_children():
		var f := _find_node_by_substr(c, sub)
		if f:
			return f
	return null

static func _tag_meta_recursive(node: Node) -> void:
	node.set_meta(META_TAG, true)
	for c in node.get_children():
		_tag_meta_recursive(c)

static func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for c in node.get_children():
		_clear_owner_recursive(c)
