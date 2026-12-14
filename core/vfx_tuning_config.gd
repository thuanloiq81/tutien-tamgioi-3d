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

# Đặt false nếu muốn khóa ẩn bảng Dev Tuner ngay từ bản build phát hành (đổi lại true để bật bảng F9)
const DEV_TUNER_ALLOWED: bool = false

const DEFAULTS: Dictionary = {
	"dev_tuner_visible": false,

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

	# 5. Thú Cưỡi (mặc định chung + tùy chỉnh riêng theo từng mount_id trong per_mount)
	"enable_mount_aura": true,
	"mount_height_offset": 0.00,
	"mount_z_offset": 0.00,
	"mount_aura_mult": 1.00,
	"per_mount": {},

	# 6. Vị trí cầm & kích thước vũ khí riêng theo từng Môn Phái/Giới tính (per_weapon)
	"per_weapon": {},

	# 7. Phi Phong (Áo Choàng 3D gắn xương vai cho 10 bộ trang phục cao cấp)
	"enable_cape": true,
	"show_cape_pauldrons": true,
	"show_cape_motes": true,
	"cape_scale": 1.00,
	"cape_length_mult": 1.00,
	"cape_width_mult": 1.00,
	"cape_y_offset": 0.00,
	"cape_z_offset": 0.00,
	"cape_wind_mult": 1.00,
	"cape_glow_mult": 1.00,

	# 8. Dáng tay chân theo từng Animation (chỉnh trực tiếp trong bảng F9, áp dụng realtime cả Preview & In-Game)
	"enable_anim_pose_tuner": true,
	"pose_schema_version": 2,
	"per_anim_pose": {}
}

const ANIM_POSE_SLIDER_DEFAULTS: Dictionary = {
	"leg_spread": 0.0,     # Khép(-) / Mở(+) háng (Đùi, độ)
	"leg_pitch": 0.0,      # Đưa đùi Trước(+) / Sau(-) (độ)
	"leg_twist": 0.0,      # Xoay đùi Ngoài(+) / Trong(-) (độ)
	"knee_spread": 0.0,    # Khép(-) / Mở(+) cẳng chân (độ)
	"knee_bend": 0.0,      # Gập(+) / Duỗi(-) gối (độ)
	"shoulder_lift": 0.0,  # Nâng(+) / Hạ(-) vai (độ)
	"arm_spread": 0.0,     # Dang(+) / Khép(-) cánh tay trên (độ)
	"arm_pitch": 0.0,      # Đưa tay Trước(+) / Sau(-) (độ)
	"arm_twist": 0.0,      # Xoay cánh tay Ngoài(+) / Trong(-) (độ)
	"elbow_bend": 0.0,     # Gập(+) / Duỗi(-) khuỷu tay (độ)
	"elbow_out": 0.0,      # Mở khuỷu Ra ngoài(+) / Ép vào trong(-) (độ)
	"spine_pitch": 0.0,    # Cúi thân Trước(+) / Ngả sau(-) (độ)
	"hips_y_offset": 0.0   # Nâng(+) / Hạ(-) trọng tâm hông (m)
}

# Mặc định chuẩn sinh học (walk & run Meshy mới đã thẳng chân tự nhiên, chỉ khép nhẹ idle)
const ANIM_POSE_BUILTIN_PRESETS: Dictionary = {
	"idle": {"leg_spread": -6.0},
	"walk": {"leg_spread": 0.0},
	"run":  {"leg_spread": 0.0},
}

const ANIM_POSE_CATALOG: Array = [
	["idle", "Đứng chờ (idle)"],
	["walk", "Đi bộ (walk)"],
	["run", "Chạy (run)"],
	["jump", "Nhảy (jump)"],
	["slash", "Chém kiếm (slash)"],
	["palm_push", "Đẩy chưởng / Pháp ấn (palm_push)"],
	["sword_point", "Chỉ kiếm / Bắn chiêu (sword_point)"],
	["spin_sweep", "Quét ngang (spin_sweep)"],
	["overhead_slam", "Bổ từ trên (overhead_slam)"],
	["savage_charge", "Lao xung kích (savage_charge)"],
	["power_up_buff", "Vận công / Phun lửa (power_up_buff)"],
	["sky_summon_ult", "Triệu hồi tuyệt kỹ (sky_summon_ult)"],
	["meditate", "Ngồi tu luyện (meditate)"],
	["fly_cloud", "Đạp mây phi hành (fly_cloud)"],
	["ride_beast", "Cưỡi thú thường (ride_beast)"],
	["ride_beast_wide", "Cưỡi thú thân rộng (ride_beast_wide)"],
	["ride_attack", "Đánh trên thú (ride_attack)"],
	["ride_attack_wide", "Đánh trên thú rộng (ride_attack_wide)"],
	["ride_cast", "Tung chiêu trên thú (ride_cast)"],
	["ride_cast_wide", "Tung chiêu thú rộng (ride_cast_wide)"],
	["gather", "Hái thảo dược (gather)"],
	["mine", "Đào khoáng thạch (mine)"],
	["hit", "Bị trúng đòn (hit)"],
	["death", "Gục ngã (death)"]
]

const MOUNT_OVERRIDE_DEFAULTS: Dictionary = {
	"seat_x": 0.00,
	"seat_y": 0.00,
	"seat_z": 0.00,
	"mount_scale_mult": 1.00,
	"aura_enabled": true,
	"show_ground_ring": true,
	"show_orbit_rings": true,
	"show_motes": true,
	"show_light": true,
	"show_hoof_clouds": true,
	"aura_intensity": 1.00,
	"aura_radius_mult": 1.00,
	"aura_y_offset": 0.00,
	"light_mult": 1.00,
	"motes_mult": 1.00
}

const WEAPON_CFG_PATH: String = "res://player/data/weapon_offsets.cfg"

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
	"mount": ["enable_mount_aura", "mount_height_offset", "mount_z_offset", "mount_aura_mult", "per_mount"],
	"weapon": ["per_weapon"],
	"cape": [
		"enable_cape", "show_cape_pauldrons", "show_cape_motes",
		"cape_scale", "cape_length_mult", "cape_width_mult",
		"cape_y_offset", "cape_z_offset", "cape_wind_mult", "cape_glow_mult"
	],
	"anim_pose": ["enable_anim_pose_tuner", "per_anim_pose"]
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
	var proj_poses: Dictionary = (_data.get("per_anim_pose", {}) as Dictionary).duplicate(true) if _data.get("per_anim_pose") is Dictionary else {}
	if FileAccess.file_exists(USER_CONFIG_PATH):
		var user_ver: int = _peek_pose_schema_version(USER_CONFIG_PATH)
		_merge_from_file(USER_CONFIG_PATH)
		if user_ver < 2 and _data.get("per_anim_pose") is Dictionary:
			var up: Dictionary = _data["per_anim_pose"]
			for k_mig in ["walk", "run", "meditate"]:
				if proj_poses.has(k_mig):
					up[k_mig] = (proj_poses[k_mig] as Dictionary).duplicate(true)
				else:
					up.erase(k_mig)
			_data["pose_schema_version"] = 2

static func _peek_pose_schema_version(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return 0
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		return int((parsed as Dictionary).get("pose_schema_version", 0))
	return 0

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

static func get_all() -> Dictionary:
	ensure_loaded()
	return _data.duplicate(true)

static func reset_section(section_name: String) -> void:
	ensure_loaded()
	var keys: Array = SECTION_KEYS.get(section_name, [])
	for k in keys:
		if DEFAULTS.has(k):
			var dv = DEFAULTS[k]
			_data[k] = dv.duplicate(true) if dv is Dictionary else dv

# ==============================================================================
# TÙY CHỈNH RIÊNG CHO TỪNG THÚ CƯỠI (VỊ TRÍ NGỒI + HÀO QUANG)
# ==============================================================================
static func get_mount_tuning(mount_id: String) -> Dictionary:
	ensure_loaded()
	var out: Dictionary = MOUNT_OVERRIDE_DEFAULTS.duplicate(true)
	if mount_id.is_empty():
		return out
	var pm: Dictionary = _data.get("per_mount", {}) if _data.get("per_mount") is Dictionary else {}
	if pm.has(mount_id) and pm[mount_id] is Dictionary:
		var ov: Dictionary = pm[mount_id]
		for k in MOUNT_OVERRIDE_DEFAULTS.keys():
			if ov.has(k):
				out[k] = ov[k]
	return out

static func set_mount_tuning_val(mount_id: String, key: String, val: Variant) -> void:
	ensure_loaded()
	if mount_id.is_empty():
		return
	if not (_data.get("per_mount") is Dictionary):
		_data["per_mount"] = {}
	var pm: Dictionary = _data["per_mount"]
	if not (pm.get(mount_id) is Dictionary):
		pm[mount_id] = MOUNT_OVERRIDE_DEFAULTS.duplicate(true)
	pm[mount_id][key] = val

static func reset_mount_tuning(mount_id: String) -> void:
	ensure_loaded()
	if _data.get("per_mount") is Dictionary:
		(_data["per_mount"] as Dictionary).erase(mount_id)

# ==============================================================================
# TÙY CHỈNH RIÊNG VỊ TRÍ CẦM, GÓC XOAY & ĐỘ LỚN VŨ KHÍ THEO TỪNG MÔN PHÁI
# ==============================================================================
static func get_base_weapon_transform(class_label: String) -> Dictionary:
	var fallback: Dictionary = {
		"pos": Vector3(0.0855, 0.0474, 0.0513),
		"rot": Vector3(3.43, 130.70, -55.13),
		"scale": Vector3(1.15, 1.15, 1.15)
	}
	var cfg := ConfigFile.new()
	if cfg.load(WEAPON_CFG_PATH) == OK and cfg.has_section(class_label):
		fallback["pos"] = cfg.get_value(class_label, "pos", fallback["pos"])
		fallback["rot"] = cfg.get_value(class_label, "rot", fallback["rot"])
		fallback["scale"] = cfg.get_value(class_label, "scale", fallback["scale"])
	return fallback

static func get_weapon_tuning(class_label: String) -> Dictionary:
	ensure_loaded()
	var base := get_base_weapon_transform(class_label)
	var b_pos: Vector3 = base["pos"]
	var b_rot: Vector3 = base["rot"]
	var b_sc: Vector3 = base["scale"]
	var out: Dictionary = {
		"pos_x": b_pos.x, "pos_y": b_pos.y, "pos_z": b_pos.z,
		"rot_x": b_rot.x, "rot_y": b_rot.y, "rot_z": b_rot.z,
		"scale": (b_sc.x + b_sc.y + b_sc.z) / 3.0
	}
	var pw: Dictionary = _data.get("per_weapon", {}) if _data.get("per_weapon") is Dictionary else {}
	if pw.has(class_label) and pw[class_label] is Dictionary:
		var ov: Dictionary = pw[class_label]
		for k in out.keys():
			if ov.has(k):
				out[k] = float(ov[k])
	return out

static func set_weapon_tuning_val(class_label: String, key: String, val: float) -> void:
	ensure_loaded()
	if class_label.is_empty():
		return
	if not (_data.get("per_weapon") is Dictionary):
		_data["per_weapon"] = {}
	var pw: Dictionary = _data["per_weapon"]
	if not (pw.get(class_label) is Dictionary):
		pw[class_label] = get_weapon_tuning(class_label)
	pw[class_label][key] = val

static func reset_weapon_tuning(class_label: String) -> void:
	ensure_loaded()
	if _data.get("per_weapon") is Dictionary:
		(_data["per_weapon"] as Dictionary).erase(class_label)

# ==============================================================================
# TÙY CHỈNH DÁNG TAY CHÂN THEO TỪNG ANIMATION (F9 POSE TUNER)
# ==============================================================================
static func normalize_anim_key(anim_name: String) -> String:
	var k := anim_name.strip_edges()
	var slash_idx := k.rfind("/")
	if slash_idx >= 0:
		k = k.substr(slash_idx + 1)
	return k

static func get_anim_pose_tuning(anim_name: String) -> Dictionary:
	ensure_loaded()
	var k := normalize_anim_key(anim_name)
	var out: Dictionary = ANIM_POSE_SLIDER_DEFAULTS.duplicate(true)
	if ANIM_POSE_BUILTIN_PRESETS.has(k) and ANIM_POSE_BUILTIN_PRESETS[k] is Dictionary:
		var preset: Dictionary = ANIM_POSE_BUILTIN_PRESETS[k]
		for pk in preset.keys():
			if out.has(pk):
				out[pk] = float(preset[pk])
	var pa: Dictionary = _data.get("per_anim_pose", {}) if _data.get("per_anim_pose") is Dictionary else {}
	if pa.has(k) and pa[k] is Dictionary:
		var ov: Dictionary = pa[k]
		for ok in ANIM_POSE_SLIDER_DEFAULTS.keys():
			if ov.has(ok):
				out[ok] = float(ov[ok])
	return out

static func set_anim_pose_val(anim_name: String, key: String, val: float) -> void:
	ensure_loaded()
	var k := normalize_anim_key(anim_name)
	if k.is_empty():
		return
	if not (_data.get("per_anim_pose") is Dictionary):
		_data["per_anim_pose"] = {}
	var pa: Dictionary = _data["per_anim_pose"]
	if not (pa.get(k) is Dictionary):
		pa[k] = get_anim_pose_tuning(k)
	pa[k][key] = val

static func reset_anim_pose(anim_name: String) -> void:
	ensure_loaded()
	var k := normalize_anim_key(anim_name)
	if _data.get("per_anim_pose") is Dictionary:
		(_data["per_anim_pose"] as Dictionary).erase(k)

static func zero_anim_pose(anim_name: String) -> void:
	ensure_loaded()
	var k := normalize_anim_key(anim_name)
	if k.is_empty():
		return
	if not (_data.get("per_anim_pose") is Dictionary):
		_data["per_anim_pose"] = {}
	(_data["per_anim_pose"] as Dictionary)[k] = ANIM_POSE_SLIDER_DEFAULTS.duplicate(true)

static func copy_anim_pose_to_targets(src_anim: String, target_anims: Array) -> void:
	ensure_loaded()
	var src_d: Dictionary = get_anim_pose_tuning(src_anim)
	if not (_data.get("per_anim_pose") is Dictionary):
		_data["per_anim_pose"] = {}
	var pa: Dictionary = _data["per_anim_pose"]
	for t in target_anims:
		var tk := normalize_anim_key(str(t))
		if not tk.is_empty():
			pa[tk] = src_d.duplicate(true)

static func save_weapon_offsets_to_cfg() -> bool:
	ensure_loaded()
	var pw: Dictionary = _data.get("per_weapon", {}) if _data.get("per_weapon") is Dictionary else {}
	if pw.is_empty():
		return true
	var cfg := ConfigFile.new()
	cfg.load(WEAPON_CFG_PATH)
	for cls_label in pw.keys():
		if not (pw[cls_label] is Dictionary):
			continue
		var d: Dictionary = pw[cls_label]
		var sc: float = clampf(float(d.get("scale", 1.0)), 0.2, 4.0)
		cfg.set_value(str(cls_label), "pos", Vector3(float(d.get("pos_x", 0.0)), float(d.get("pos_y", 0.0)), float(d.get("pos_z", 0.0))))
		cfg.set_value(str(cls_label), "rot", Vector3(float(d.get("rot_x", 0.0)), float(d.get("rot_y", 0.0)), float(d.get("rot_z", 0.0))))
		cfg.set_value(str(cls_label), "scale", Vector3(sc, sc, sc))
	var abs_cfg := ProjectSettings.globalize_path(WEAPON_CFG_PATH)
	return cfg.save(abs_cfg) == OK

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
	save_weapon_offsets_to_cfg()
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
