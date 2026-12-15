class_name EquipmentVisual3D
extends RefCounted

# ==============================================================================
# HỆ THỐNG HÓA THÂN BỘ GIÁP (FULL-SET AVATAR TRANSFORMATION — 3/3 MÓN CÙNG BỘ)
# & ĐỒNG BỘ PHỐI MÀU PHÁP BẢO / VẬT PHẨM RƠI ĐẤT
# - Bảo toàn 100% nam.glb / nu.glb, bộ 24 animation, AnimPoseModifier3D,
#   vị trí/hướng cầm vũ khí (weapon_offsets.cfg), tư thế tay & RGB Mask 1024x1024.
# - Khi nhân vật mặc đủ 3 món cùng bộ (Nón Mão + Y Phục + Giày) và có model nguyên
#   khối tại res://assets_3d/armor_sets/<nam|nu>_<set_id>.glb -> tự động Hóa Thân!
# - KHÔNG ghép từng mảnh rời (tránh hở cổ tay/cổ/chân & tối ưu tối đa FPS Mobile).
# ==============================================================================

static var ENABLE_FULL_SET_TRANSFORMATION: bool = true
const ARMOR_SET_MODEL_DIR: String = "res://assets_3d/armor_sets/"
const FULL_SET_SLOTS: Array[String] = ["Nón Mão", "Y Phục", "Giày"]
const SET_BRANCH_TITLES: Dictionary = {
	"giap_nang": "Huyền Kim Trọng Giáp",
	"giap_nhe": "Thanh Vân Khinh Giáp",
}

## Áp dụng hệ phối màu & phân vùng chuẩn từ EquipmentColorSystem (Pháp Bảo & LootDrop3D)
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

## Phân tích trạng thái Hóa Thân Bộ Giáp (3/3 món cùng bộ: Nón Mão + Y Phục + Giày).
## Hỗ trợ cả 2 nhánh chuẩn ("giap_nang", "giap_nhe") lẫn các bộ đặt tên riêng qua item["armor_set_id"].
static func resolve_full_set_state(gear_map: Dictionary, gender: String) -> Dictionary:
	var g_tag: String = "nu" if (gender.to_lower() == "nu" or "Nữ" in gender) else "nam"
	var base_path: String = "res://assets_3d/nu.glb" if g_tag == "nu" else "res://assets_3d/nam.glb"
	var counts: Dictionary = {}
	var custom_counts: Dictionary = {}
	var y_phuc_item: Dictionary = gear_map.get("Y Phục", {})

	for slot_name in FULL_SET_SLOTS:
		var it: Dictionary = gear_map.get(slot_name, {})
		if it.is_empty():
			continue
		var custom_id: String = str(it.get("armor_set_id", "")).strip_edges().to_lower()
		if not custom_id.is_empty():
			custom_counts[custom_id] = int(custom_counts.get(custom_id, 0)) + 1
		var vis: Dictionary = VatPham.resolve_equipment_visual(it, g_tag)
		var br: String = str(vis.get("branch", "")).strip_edges()
		if not br.is_empty():
			counts[br] = int(counts.get(br, 0)) + 1

	var best_key: String = ""
	var best_count: int = 0
	var is_custom: bool = false
	for cid in custom_counts.keys():
		var c: int = int(custom_counts[cid])
		if c > best_count:
			best_count = c
			best_key = str(cid)
			is_custom = true
	if best_count < 3:
		for br in counts.keys():
			var c: int = int(counts[br])
			if c > best_count:
				best_count = c
				best_key = str(br)
				is_custom = false

	var is_complete: bool = (best_count >= 3 and not best_key.is_empty())
	var set_id: String = ("%s_%s" % [g_tag, best_key]) if is_complete else ""
	var candidate_glb: String = (ARMOR_SET_MODEL_DIR + set_id + ".glb") if is_complete else ""
	var has_model_file: bool = ENABLE_FULL_SET_TRANSFORMATION and is_complete and ResourceLoader.exists(candidate_glb)
	var set_title: String = ""
	if not best_key.is_empty():
		if is_custom:
			set_title = str(y_phuc_item.get("armor_set_title", best_key.capitalize()))
		else:
			set_title = str(SET_BRANCH_TITLES.get(best_key, best_key))

	return {
		"active": has_model_file,
		"is_complete": is_complete,
		"pending_model": is_complete and not has_model_file,
		"branch": best_key,
		"set_id": set_id if has_model_file else "",
		"expected_set_id": set_id,
		"set_title": set_title,
		"piece_count": best_count,
		"model_path": candidate_glb if has_model_file else base_path,
		"candidate_path": candidate_glb,
		"base_path": base_path,
		"dominant_item": y_phuc_item,
	}

static func resolve_armor_set_model_path(set_id: String, fallback_path: String) -> String:
	var clean_id := set_id.strip_edges()
	if ENABLE_FULL_SET_TRANSFORMATION and not clean_id.is_empty():
		var p := ARMOR_SET_MODEL_DIR + clean_id + ".glb"
		if ResourceLoader.exists(p):
			return p
	return fallback_path

static func clear_worn_equipment(model_root: Node) -> void:
	if not is_instance_valid(model_root):
		return
	model_root.set_meta("full_set_active", false)
	model_root.set_meta("full_set_id", "")
	model_root.set_meta("full_set_branch", "")
	model_root.set_meta("full_set_count", 0)

## Đồng bộ metadata Hóa Thân Bộ Giáp + phối màu Pháp Bảo (Vũ Khí) lên model nhân vật 3D
static func sync_all_equipment(model_root: Node, gender: String, gear_map: Dictionary, equipped_weapon_node: Node3D = null) -> void:
	if not is_instance_valid(model_root):
		return
	var g_tag: String = "nu" if (gender.to_lower() == "nu" or "Nữ" in gender) else "nam"
	var full_set: Dictionary = resolve_full_set_state(gear_map, g_tag)
	model_root.set_meta("full_set_active", bool(full_set.get("active", false)))
	model_root.set_meta("full_set_id", str(full_set.get("set_id", "")))
	model_root.set_meta("full_set_branch", str(full_set.get("branch", "")))
	model_root.set_meta("full_set_count", int(full_set.get("piece_count", 0)))

	# Đồng bộ phối màu Pháp Bảo (4 vũ khí nền) giữ nguyên vị trí/tỉ lệ trong weapon_offsets.cfg
	var phap_bao: Dictionary = gear_map.get("Pháp Bảo", {})
	if is_instance_valid(equipped_weapon_node):
		if not equipped_weapon_node.has_meta("base_weapon_scale_ref"):
			equipped_weapon_node.set_meta("base_weapon_scale_ref", equipped_weapon_node.scale)
		equipped_weapon_node.scale = equipped_weapon_node.get_meta("base_weapon_scale_ref", Vector3.ONE)
		if not phap_bao.is_empty():
			var wp_prof := EquipmentColorSystem.resolve_color_profile(phap_bao, g_tag)
			apply_variant_material(equipped_weapon_node, wp_prof)
		else:
			clear_variant_material(equipped_weapon_node)

const ARMOR_SET_NET_CODES: Dictionary = {
	"nam_giap_nang": "MN",
	"nam_giap_nhe": "ML",
	"nu_giap_nang": "FN",
	"nu_giap_nhe": "FL",
}

# Góc xương mixamorig_RightHand (độ, tư thế idle frame 0) đo thực tế từ Godot
# để tự bù chênh lệch góc cổ tay khi hóa thân 4 bộ giáp -> điểm cầm vũ khí chuẩn 100% như nam/nu.glb!
const _BASE_RH_IDLE_DEG: Dictionary = {
	"nam": Vector3(-0.4, -136.8, -163.7),
	"nu": Vector3(13.2, -145.1, -167.5),
}
const _ARMOR_RH_IDLE_DEG: Dictionary = {
	"nam_giap_nhe": Vector3(16.0, -132.0, -163.5),
	"nam_giap_nang": Vector3(21.4, -127.5, -156.1),
	"nu_giap_nhe": Vector3(4.0, -146.4, -172.1),
	"nu_giap_nang": Vector3(-4.3, -143.5, 174.6),
}

static func get_weapon_grip_compensation_basis(active_model_path: String) -> Basis:
	if active_model_path.is_empty():
		return Basis.IDENTITY
	var fname: String = active_model_path.get_file().get_basename().to_lower()
	if not _ARMOR_RH_IDLE_DEG.has(fname):
		return Basis.IDENTITY
	var g_key: String = "nu" if fname.begins_with("nu_") else "nam"
	var b_base := Basis.from_euler(_BASE_RH_IDLE_DEG[g_key] * (PI / 180.0))
	var b_armor := Basis.from_euler(_ARMOR_RH_IDLE_DEG[fname] * (PI / 180.0))
	return (b_armor.inverse() * b_base).orthonormalized()

static func apply_weapon_grip_transform(weapon_node: Node3D, active_model_path: String, base_pos: Vector3, base_rot_deg: Vector3, base_scale: Vector3) -> void:
	if not is_instance_valid(weapon_node):
		return
	var comp: Basis = get_weapon_grip_compensation_basis(active_model_path)
	if comp == Basis.IDENTITY:
		weapon_node.position = base_pos
		weapon_node.rotation_degrees = base_rot_deg
		weapon_node.scale = base_scale
	else:
		var local_b := Basis.from_euler(base_rot_deg * (PI / 180.0))
		weapon_node.transform = Transform3D((comp * local_b).scaled(base_scale), comp * base_pos)
	weapon_node.set_meta("base_weapon_scale_ref", base_scale)

const ARMOR_SET_NET_DECODE: Dictionary = {
	"MN": "nam_giap_nang",
	"ML": "nam_giap_nhe",
	"FN": "nu_giap_nang",
	"FL": "nu_giap_nhe",
}

const KNOWN_TITLE_IDS: Array[String] = [
	"tien_dao_so_thanh",
	"vuot_thien_kiep",
	"sat_than_loi_dai",
	"de_nhat_luyen_dan_su",
	"tho_san_yeu_vuong",
	"phu_gia_tien_gioi",
	"van_kiem_quy_tong",
]

## Mã hóa gọn <= 22 ký tự cho đồng bộ Online đa màn hình (giữ 100% RPC checksum & vừa khít cả giới hạn 24 ký tự của Server cũ!)
## Định dạng: "<class>|<set_code>|<wp_sub_idx>|<wp_enh_hex><arm_enh_hex>|<title_idx>"
static func encode_network_appearance(base_class: String, armor_set_id: String, phap_bao: Dictionary, gear_map: Dictionary = {}, title_id: String = "") -> String:
	var clean_cls: String = base_class.split("|")[0].strip_edges()
	if clean_cls.is_empty():
		clean_cls = "Kiếm Tu"
	var set_code: String = str(ARMOR_SET_NET_CODES.get(armor_set_id.strip_edges(), ""))
	var wp_idx_str: String = ""
	var wp_enh: int = 0
	if not phap_bao.is_empty():
		var chk := VatPham.can_class_equip(phap_bao, clean_cls)
		if bool(chk.get("ok", true)):
			wp_enh = clampi(VatPham.get_enhance_level(phap_bao), 0, 15)
			var st_key: String = VatPham.infer_item_stat_key(phap_bao)
			var subs: Array = VatPham.EQUIP_SUBTYPES_DB.get("Pháp Bảo", [])
			for i in range(subs.size()):
				if str(subs[i].get("stat", "")) == st_key:
					wp_idx_str = str(i)
					break
	var arm_enh: int = 0
	for sl in FULL_SET_SLOTS:
		var g_it: Dictionary = gear_map.get(sl, {}) if gear_map.get(sl) is Dictionary else {}
		if not g_it.is_empty():
			arm_enh = maxi(arm_enh, clampi(VatPham.get_enhance_level(g_it), 0, 15))
	var t_idx: int = KNOWN_TITLE_IDS.find(title_id.strip_edges())
	var enh_hex: String = "%X%X" % [wp_enh, arm_enh]
	var t_str: String = str(t_idx) if t_idx >= 0 else ""
	if set_code.is_empty() and wp_idx_str.is_empty() and wp_enh == 0 and arm_enh == 0 and t_str.is_empty():
		return clean_cls
	return "%s|%s|%s|%s|%s" % [clean_cls, set_code, wp_idx_str, enh_hex, t_str]

static func encode_network_appearance_from_save_dict(save_data: Dictionary, fallback_class: String, gender_str: String) -> String:
	var eq: Dictionary = save_data.get("equipment", {}) if save_data.get("equipment") is Dictionary else {}
	var gear_map := {
		"Pháp Bảo": eq.get("phap_bao", {}) if eq.get("phap_bao") is Dictionary else {},
		"Nón Mão": eq.get("non_mao", {}) if eq.get("non_mao") is Dictionary else {},
		"Y Phục": eq.get("y_phuc", {}) if eq.get("y_phuc") is Dictionary else {},
		"Phụ Kiện": eq.get("phu_kien", {}) if eq.get("phu_kien") is Dictionary else {},
		"Giày": eq.get("giay", {}) if eq.get("giay") is Dictionary else {},
	}
	var fs := resolve_full_set_state(gear_map, gender_str)
	var os_dict: Dictionary = save_data.get("online_systems", {}) if save_data.get("online_systems") is Dictionary else {}
	var tid: String = str(os_dict.get("equipped_title_id", ""))
	return encode_network_appearance(fallback_class, str(fs.get("set_id", "")), gear_map["Pháp Bảo"], gear_map, tid)

static func decode_network_appearance(packed_class: String, explicit_armor_set_id: String = "") -> Dictionary:
	var parts: PackedStringArray = packed_class.strip_edges().split("|")
	var base_cls: String = parts[0].strip_edges() if parts.size() > 0 else "Kiếm Tu"
	if base_cls.is_empty():
		base_cls = "Kiếm Tu"
	var set_id: String = explicit_armor_set_id.strip_edges()
	if set_id.is_empty() and parts.size() >= 2:
		var raw_s: String = parts[1].strip_edges()
		set_id = str(ARMOR_SET_NET_DECODE.get(raw_s, raw_s))
	var wp_sub_idx: int = -1
	if parts.size() >= 3 and parts[2].strip_edges().is_valid_int():
		wp_sub_idx = int(parts[2].strip_edges())
	var wp_enh: int = 0
	var arm_enh: int = 0
	if parts.size() >= 4:
		var hx: String = parts[3].strip_edges()
		if hx.length() >= 1 and hx.substr(0, 1).is_valid_hex_number():
			wp_enh = clampi(hx.substr(0, 1).hex_to_int(), 0, 15)
		if hx.length() >= 2 and hx.substr(1, 1).is_valid_hex_number():
			arm_enh = clampi(hx.substr(1, 1).hex_to_int(), 0, 15)
	var title_id: String = ""
	if parts.size() >= 5 and parts[4].strip_edges().is_valid_int():
		var ti: int = int(parts[4].strip_edges())
		if ti >= 0 and ti < KNOWN_TITLE_IDS.size():
			title_id = KNOWN_TITLE_IDS[ti]
	var mock_pb: Dictionary = {}
	var subs: Array = VatPham.EQUIP_SUBTYPES_DB.get("Pháp Bảo", [])
	if wp_sub_idx >= 0 and wp_sub_idx < subs.size():
		mock_pb = VatPham.create_equipment("Pháp Bảo", "Tiên phẩm", subs[wp_sub_idx])
		mock_pb["enhance_level"] = wp_enh
	return {
		"base_class": base_cls,
		"armor_set_id": set_id,
		"weapon_sub_idx": wp_sub_idx,
		"weapon_enhance_lv": wp_enh,
		"armor_enhance_lv": arm_enh,
		"title_id": title_id,
		"mock_phap_bao": mock_pb,
	}
