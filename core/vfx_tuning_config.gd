class_name VFXTuningConfig
extends RefCounted

# ==============================================================================
# CẤU HÌNH TINH CHỈNH TOÀN BỘ HIỆU ỨNG THỜI GIAN THỰC (DEV TUNER + PRODUCTION)
# - Tự nạp ưu tiên: user://vfx_tuning_config.json -> res://core/vfx_tuning_defaults.json -> DEFAULTS
# - Lưu ra file JSON để giữ thông số đã chỉnh vừa ý (có nút lưu cả sang res:// khi chạy Editor)
# - Cờ DEV_TUNER_ENABLED / phím tắt [F9] để ẩn hoàn toàn bảng Dev khi phát hành!
# ==============================================================================

const USER_CONFIG_PATH: String = "user://vfx_tuning_config.json"
const PROJECT_DEFAULTS_PATH: String = "res://core/vfx_tuning_defaults.json"

# Đặt false nếu muốn khóa ẩn bảng Dev Tuner ngay từ bản build phát hành
const DEV_TUNER_ALLOWED: bool = true

const DEFAULTS: Dictionary = {
	"dev_tuner_visible": true,

	# 1. Ngoại trang & Nhuộm màu
	"dye_strength": 0.97,
	"dye_brightness": 1.00,
	"dye_tint_r": 1.00,
	"dye_tint_g": 1.00,
	"dye_tint_b": 1.00,

	# 2. Pháp Tướng & Hiệu ứng Cảnh giới
	"enable_phap_tuong": true,
	"enable_phap_tuong_mist": true,
	"enable_realm_orbs": true,
	"enable_ground_lotus": true,
	"enable_realm_particles": true,
	"enable_realm_light": true,
	"enable_realm_body_rim": true,
	"avatar_scale_mult": 1.00,
	"avatar_lift_offset": 0.00,
	"avatar_back_offset": 0.00,
	"avatar_intensity_mult": 1.00,
	"avatar_alpha_mult": 1.00,
	"avatar_fade_band": 0.28,

	# 3. Hào quang Cường hóa (+5/+9/+12/+15)
	"enable_weapon_enhance": true,
	"enable_weapon_sparks": true,
	"weapon_glow_mult": 1.00,
	"weapon_light_mult": 1.00,
	"weapon_mote_mult": 1.00,
	"enable_outfit_enhance": true,
	"enable_outfit_sparks": true,
	"outfit_glow_mult": 1.00,
	"outfit_mote_mult": 1.00,

	# 4. Hiệu ứng Kỹ năng & Ánh sáng
	"enable_skill_vfx": true,
	"skill_brightness_mult": 1.00,
	"skill_particle_mult": 1.00,
	"skill_scale_mult": 1.00,

	# 5. Thú Cưỡi
	"enable_mount_aura": true,
	"mount_height_offset": 0.00,
	"mount_z_offset": 0.00,
	"mount_aura_mult": 1.00
}

const SECTION_KEYS: Dictionary = {
	"outfit_dye": ["dye_strength", "dye_brightness", "dye_tint_r", "dye_tint_g", "dye_tint_b"],
	"realm_avatar": [
		"enable_phap_tuong", "enable_phap_tuong_mist", "enable_realm_orbs",
		"enable_ground_lotus", "enable_realm_particles", "enable_realm_light",
		"enable_realm_body_rim", "avatar_scale_mult", "avatar_lift_offset",
		"avatar_back_offset", "avatar_intensity_mult", "avatar_alpha_mult", "avatar_fade_band"
	],
	"enhance_glow": [
		"enable_weapon_enhance", "enable_weapon_sparks", "weapon_glow_mult",
		"weapon_light_mult", "weapon_mote_mult", "enable_outfit_enhance",
		"enable_outfit_sparks", "outfit_glow_mult", "outfit_mote_mult"
	],
	"skill_vfx": ["enable_skill_vfx", "skill_brightness_mult", "skill_particle_mult", "skill_scale_mult"],
	"mount": ["enable_mount_aura", "mount_height_offset", "mount_z_offset", "mount_aura_mult"]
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
				_data[k] = parsed[k]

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

static func get_all() -> Dictionary:
	ensure_loaded()
	return _data.duplicate(true)

static func reset_section(section_name: String) -> void:
	ensure_loaded()
	var keys: Array = SECTION_KEYS.get(section_name, [])
	for k in keys:
		if DEFAULTS.has(k):
			_data[k] = DEFAULTS[k]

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

static func is_dev_tuner_shown() -> bool:
	if not DEV_TUNER_ALLOWED:
		return false
	return get_bool("dev_tuner_visible")

static func apply_to_live_world(tree: SceneTree) -> void:
	if not tree:
		return
	for p in tree.get_nodes_in_group("player"):
		if is_instance_valid(p) and p.has_method("apply_vfx_tuning_live"):
			p.call("apply_vfx_tuning_live")
