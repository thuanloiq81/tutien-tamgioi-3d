class_name EquipmentTuningConfig
extends RefCounted

# ==============================================================================
# CẤU HÌNH TỰ CHỈNH TRANG BỊ 5 SLOT (F9 EQUIPMENT TUNER)
# - Tách biệt hoàn toàn lớp offset chỉnh tay với Apply Transform gốc của 12 file .glb!
# - Tự nạp ưu tiên: user://equipment_tuning_config.json
#                -> res://core/equipment_tuning_defaults.json
#                -> DEFAULTS
# - Áp dụng đồng nhất tức thì cho cả Player3D (ngoài map), CharacterPreviewViewport3D
#   (Thông Tin Đạo Tử [C]) và CharacterPreviewStudio (Phòng Xem Trước Đăng Nhập).
# ==============================================================================

const USER_CONFIG_PATH: String = "user://equipment_tuning_config.json"
const PROJECT_DEFAULTS_PATH: String = "res://core/equipment_tuning_defaults.json"

const Y_PHUC_DEFAULTS: Dictionary = {
	"scale": 1.00,
	"arm_length": 0.00,      # Điều chỉnh chiều dài ống tay giáp dọc trục UpperArm -> ForeArm
	"arm_radius": 1.00,      # Độ ôm / rộng ống tay giáp quanh trục xương tay
	"leg_length": 0.00,      # Điều chỉnh chiều dài phần chân / vạt giáp
	"leg_flare": 1.00,       # Độ xòe / ôm phần chân / vạt giáp
	"torso_inflate": 0.000,  # Nở / ôm thân giáp theo bán kính (không làm nứt đường may UV)
	"offset_y": 0.00,        # Dịch Lên (+) / Xuống (-) Y Phục
	"offset_z": 0.00,        # Dịch Trước (+) / Sau (-) Y Phục
}

const GIAY_DEFAULTS: Dictionary = {
	"scale": 1.00,
	"height_scale": 1.00,
	"pos_x": 0.00,
	"pos_y": 0.00,
	"pos_z": 0.00,
	"rot_x": 0.0,
}

const NON_MAO_DEFAULTS: Dictionary = {
	"scale": 1.00,
	"pos_y": 0.00,
	"pos_z": 0.00,
	"rot_x": 0.0,
	"rot_y": 0.0,
}

const DEFAULTS: Dictionary = {
	# Tỉ lệ tổng thể & Pháp Bảo (4 bộ phận 3D chuẩn MU Online: Pháp Bảo, Nón Mão, Y Phục, Giày)
	"global_scale": 1.00,
	"phap_bao_scale": 1.00,

	# Luồng ẩn vùng lưới gốc DUY NHẤT theo nam_mask.png / nu_mask.png (KHÔNG bóp/ép lưới hay làm dẹp chân!)
	"hide_under_y_phuc": true,
	"hide_hair_under_heavy_helm": true,
	"hide_under_giay": true,

	# Phối màu phân tầng PBR (thân giáp / viền kim loại / dây da tối)
	"color_strength": 0.78,
	"trim_contrast": 1.00,
	"strap_darken": 0.62,
	"fresnel_rim": 0.06,

	# Lưu offset riêng theo khóa: "<slot>_<branch>_<gender>" (VD: "y_phuc_giap_nang_nam")
	"per_piece": {},
}

static var _data: Dictionary = {}
static var _loaded: bool = false

static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_data = DEFAULTS.duplicate(true)
	if FileAccess.file_exists(PROJECT_DEFAULTS_PATH):
		_merge_from_file(PROJECT_DEFAULTS_PATH)
	if FileAccess.file_exists(USER_CONFIG_PATH):
		_merge_from_file(USER_CONFIG_PATH)

static func _merge_from_file(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		for k in DEFAULTS.keys():
			if (parsed as Dictionary).has(k):
				var v = parsed[k]
				_data[k] = v.duplicate(true) if v is Dictionary else v

static func get_val(key: String, fallback: Variant = null) -> Variant:
	ensure_loaded()
	if _data.has(key):
		return _data[key]
	if DEFAULTS.has(key):
		return DEFAULTS[key]
	return fallback

static func get_bool(key: String) -> bool:
	return bool(get_val(key, true))

static func get_float(key: String) -> float:
	return float(get_val(key, 1.0))

static func set_val(key: String, value: Variant) -> void:
	ensure_loaded()
	_data[key] = value

static func make_piece_key(slot_name: String, branch: String, g_tag: String) -> String:
	var g: String = "nu" if (g_tag.to_lower() == "nu" or "Nữ" in g_tag) else "nam"
	match slot_name:
		"Y Phục":
			return "y_phuc_%s_%s" % [branch, g]
		"Giày":
			return "giay_%s_%s" % [branch, g]
		"Nón Mão":
			return "non_mao_%s_%s" % [branch, g]
		"Phụ Kiện":
			return "phu_kien_%s_%s" % [branch, g]
		_:
			return "phap_bao_%s" % g

static func get_slot_defaults(slot_name: String) -> Dictionary:
	match slot_name:
		"Y Phục": return Y_PHUC_DEFAULTS
		"Giày": return GIAY_DEFAULTS
		"Nón Mão": return NON_MAO_DEFAULTS
		_: return {"scale": 1.00}

static func get_piece_tuning(slot_name: String, branch: String, g_tag: String) -> Dictionary:
	ensure_loaded()
	var base_def: Dictionary = get_slot_defaults(slot_name)
	var out: Dictionary = base_def.duplicate(true)
	var pk := make_piece_key(slot_name, branch, g_tag)
	var pp: Dictionary = _data.get("per_piece", {}) if _data.get("per_piece") is Dictionary else {}
	if pp.has(pk) and pp[pk] is Dictionary:
		var ov: Dictionary = pp[pk]
		for k in base_def.keys():
			if ov.has(k):
				out[k] = float(ov[k])
	return out

static func set_piece_val(slot_name: String, branch: String, g_tag: String, key: String, val: float) -> void:
	ensure_loaded()
	var pk := make_piece_key(slot_name, branch, g_tag)
	if not (_data.get("per_piece") is Dictionary):
		_data["per_piece"] = {}
	var pp: Dictionary = _data["per_piece"]
	if not (pp.get(pk) is Dictionary):
		pp[pk] = get_slot_defaults(slot_name).duplicate(true)
	pp[pk][key] = val

static func reset_piece(slot_name: String, branch: String, g_tag: String) -> void:
	ensure_loaded()
	var pk := make_piece_key(slot_name, branch, g_tag)
	if _data.get("per_piece") is Dictionary:
		(_data["per_piece"] as Dictionary).erase(pk)

static func reset_all() -> void:
	_loaded = true
	_data = DEFAULTS.duplicate(true)

static func save_to_user() -> bool:
	ensure_loaded()
	var f := FileAccess.open(USER_CONFIG_PATH, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(_data, "\t"))
	f.close()
	return true

static func save_to_project_defaults() -> bool:
	ensure_loaded()
	var abs_p := ProjectSettings.globalize_path(PROJECT_DEFAULTS_PATH)
	var f := FileAccess.open(abs_p, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(_data, "\t"))
	f.close()
	return true

static func apply_to_live_world(tree: SceneTree) -> void:
	if not tree:
		return
	for p in tree.get_nodes_in_group("player"):
		if is_instance_valid(p):
			if p.has_method("_apply_outfit_dye"):
				p.call("_apply_outfit_dye")
			if p.has_method("_sync_worn_equipment_visuals"):
				p.call("_sync_worn_equipment_visuals")
			if p.has_method("apply_vfx_tuning_live"):
				p.call("apply_vfx_tuning_live")
	var sc := tree.current_scene
	if is_instance_valid(sc):
		var cui := sc.find_child("CharacterUI", true, false)
		if is_instance_valid(cui):
			if cui.has_method("refresh_equipment_ui"):
				cui.call("refresh_equipment_ui")
			if cui.has_method("_refresh_3d_preview"):
				cui.call("_refresh_3d_preview")
	# Đồng bộ trực tiếp mọi khung xem trước 3D CharacterPreviewViewport3D đang mở (kể cả khi nằm trong CanvasLayer khác)
	if tree.root:
		for vp in tree.root.find_children("*", "SubViewportContainer", true, false):
			if is_instance_valid(vp) and vp.has_method("refresh_character_preview"):
				vp.call("refresh_character_preview")
