@tool
extends CharacterBody3D

# Bảng tọa độ & góc xoay chuẩn hóa tự động cho từng môn phái (Dạng Biến Tĩnh Mutable để có thể ghi đè)
static var CLASS_WEAPON_OFFSETS: Dictionary = {
	"Kiếm Tu (Nam)": { "pos": Vector3(0.0855, 0.0474, 0.0513), "rot": Vector3(3.43, 130.70, -55.13), "scale": Vector3(1.15, 1.15, 1.15) },
	"Kiếm Tu (Nữ)": { "pos": Vector3(0.0690, 0.0374, 0.0592), "rot": Vector3(-3.61, 122.87, -52.97), "scale": Vector3(1.08, 1.08, 1.08) },
	"Thể Tu (Nam)": { "pos": Vector3(0.3887, -0.1285, 0.4087), "rot": Vector3(3.43, 130.70, -63.94), "scale": Vector3(1.85, 1.85, 1.85) },
	"Pháp Tu (Nữ)": { "pos": Vector3(0.0951, 0.1541, 0.1131), "rot": Vector3(-3.61, 122.87, -59.64), "scale": Vector3(1.05, 1.05, 1.05) },
	"Đan Tu (Nam)": { "pos": Vector3(0.0855, 0.0474, 0.0513), "rot": Vector3(3.43, 130.70, -55.13), "scale": Vector3(1.12, 1.12, 1.12) },
	"Đan Tu (Nữ)": { "pos": Vector3(0.0690, 0.0374, 0.0592), "rot": Vector3(-3.61, 122.87, -52.97), "scale": Vector3(1.05, 1.05, 1.05) },
	"Khí Tu (Nam)": { "pos": Vector3(0.0828, 0.0643, 0.0467), "rot": Vector3(3.43, 130.70, -60.39), "scale": Vector3(1.25, 1.25, 1.25) },
	"Trận Tu (Nam)": { "pos": Vector3(0.0855, 0.0474, 0.0513), "rot": Vector3(3.43, 130.70, -55.13), "scale": Vector3(1.12, 1.12, 1.12) },
}

@export var move_speed: float = 4.8
@export var rotation_speed: float = 14.0
@export var anim_blend_time: float = 0.2

@export_enum("Kiếm Tu (Nam)", "Kiếm Tu (Nữ)", "Thể Tu (Nam)", "Pháp Tu (Nữ)", "Đan Tu (Nam)", "Đan Tu (Nữ)", "Khí Tu (Nam)", "Trận Tu (Nam)") var character_class: String = "Kiếm Tu (Nam)":
	set(val):
		character_class = val
		selected_class = get_base_class()
		if CLASS_WEAPON_OFFSETS.has(character_class):
			var cfg = CLASS_WEAPON_OFFSETS[character_class]
			sword_position = cfg["pos"]
			sword_rotation_degrees = cfg["rot"]
			sword_scale = cfg.get("scale", Vector3.ONE)
			notify_property_list_changed()
		if is_node_ready():
			_apply_character_and_weapon()
			if not Engine.is_editor_hint():
				recalculate_stats()
				save_data_to_global()

@export_enum("Tự Động Theo Hệ", "Thanh Vân Kiếm", "Phất Trần", "Thần Côn", "Thần Búa", "Cuốc Chim") var weapon_override: String = "Tự Động Theo Hệ":
	set(val):
		weapon_override = val
		if is_node_ready():
			_setup_weapon()

@export_group("Vũ Khí Cầm Tay (Vị Trí & Góc Quay)")
@export var sword_position: Vector3 = Vector3(0.0855, 0.0474, 0.0513):
	set(val):
		sword_position = val
		if CLASS_WEAPON_OFFSETS.has(character_class):
			CLASS_WEAPON_OFFSETS[character_class]["pos"] = val
		_update_weapon_transforms()
@export var sword_rotation_degrees: Vector3 = Vector3(3.43, 130.70, -55.13):
	set(val):
		sword_rotation_degrees = val
		if CLASS_WEAPON_OFFSETS.has(character_class):
			CLASS_WEAPON_OFFSETS[character_class]["rot"] = val
		_update_weapon_transforms()
@export var sword_scale: Vector3 = Vector3(1.0, 1.0, 1.0):
	set(val):
		sword_scale = val
		if CLASS_WEAPON_OFFSETS.has(character_class):
			CLASS_WEAPON_OFFSETS[character_class]["scale"] = val
		_update_weapon_transforms()
@export var attack_speed_scale: float = 1.6

@export_group("Lưu Tọa Độ (Click Vào Checkbox Này Để Lưu)")
@export var LUU_TOA_DO_CHO_PHAI_NAY: bool = false:
	set(val):
		if val:
			save_current_class_offset_to_script()
			LUU_TOA_DO_CHO_PHAI_NAY = false
			notify_property_list_changed()

@export_group("Chỉnh Dáng Ngồi Tu Luyện (Live Editor)")
@export var XEM_TRUOC_NGOI_TU_LUYEN: bool = false:
	set(val):
		XEM_TRUOC_NGOI_TU_LUYEN = val
		if is_node_ready():
			_refresh_meditate_preview()
@export_range(-60.0, 60.0, 1.0) var meditate_hips_pitch: float = 0.0:
	set(val):
		meditate_hips_pitch = val
		if is_node_ready() and XEM_TRUOC_NGOI_TU_LUYEN: _refresh_meditate_preview()
@export_range(-60.0, 60.0, 1.0) var meditate_spine_pitch: float = 14.0:
	set(val):
		meditate_spine_pitch = val
		if is_node_ready() and XEM_TRUOC_NGOI_TU_LUYEN: _refresh_meditate_preview()
@export_range(-60.0, 60.0, 1.0) var meditate_spine1_pitch: float = 24.0:
	set(val):
		meditate_spine1_pitch = val
		if is_node_ready() and XEM_TRUOC_NGOI_TU_LUYEN: _refresh_meditate_preview()
@export_range(-60.0, 60.0, 1.0) var meditate_spine2_pitch: float = -12.0:
	set(val):
		meditate_spine2_pitch = val
		if is_node_ready() and XEM_TRUOC_NGOI_TU_LUYEN: _refresh_meditate_preview()
@export_range(-60.0, 60.0, 1.0) var meditate_neck_pitch: float = -12.0:
	set(val):
		meditate_neck_pitch = val
		if is_node_ready() and XEM_TRUOC_NGOI_TU_LUYEN: _refresh_meditate_preview()
@export_range(-60.0, 60.0, 1.0) var meditate_head_pitch: float = 2.0:
	set(val):
		meditate_head_pitch = val
		if is_node_ready() and XEM_TRUOC_NGOI_TU_LUYEN: _refresh_meditate_preview()
@export_range(-60.0, 60.0, 1.0) var meditate_arm_pitch: float = 6.0:
	set(val):
		meditate_arm_pitch = val
		if is_node_ready() and XEM_TRUOC_NGOI_TU_LUYEN: _refresh_meditate_preview()
@export_range(-45.0, 45.0, 1.0) var meditate_arm_out: float = 0.0:
	set(val):
		meditate_arm_out = val
		if is_node_ready() and XEM_TRUOC_NGOI_TU_LUYEN: _refresh_meditate_preview()
@export var LUU_DANG_NGOI_TU_LUYEN: bool = false:
	set(val):
		if val:
			const CustomAnims = preload("res://player/custom_animations_3d.gd")
			CustomAnims.save_meditate_pose_cfg(_get_editor_meditate_cfg())
			_refresh_meditate_preview()
			print("✓ [INSPECTOR] ĐÃ LƯU DÁNG NGỒI TU LUYỆN VÀO res://player/data/meditate_pose.cfg")
			LUU_DANG_NGOI_TU_LUYEN = false
			notify_property_list_changed()

func _get_editor_meditate_cfg() -> Dictionary:
	return {
		"hips": meditate_hips_pitch,
		"spine": meditate_spine_pitch,
		"spine1": meditate_spine1_pitch,
		"spine2": meditate_spine2_pitch,
		"neck": meditate_neck_pitch,
		"head": meditate_head_pitch,
		"arm_pitch": meditate_arm_pitch,
		"arm_out": meditate_arm_out,
	}

func _refresh_meditate_preview() -> void:
	if not anim_player:
		anim_player = _find_animation_player(self)
	var skel := _find_character_skeleton()
	if not anim_player or not skel:
		return
	const CustomAnims = preload("res://player/custom_animations_3d.gd")
	CustomAnims.install_custom_animations(anim_player, skel, MESHY_ANIM_NAMES["idle"], _get_editor_meditate_cfg())
	if XEM_TRUOC_NGOI_TU_LUYEN:
		var med_anim: String = MESHY_ANIM_NAMES.get("meditate", "meditate")
		if anim_player.has_animation(med_anim):
			anim_player.play(med_anim, 0.0)
		anim_player.seek(0.0, true)
	else:
		anim_player.play(MESHY_ANIM_NAMES["idle"], 0.1)

func save_current_class_offset_to_script() -> void:
	CLASS_WEAPON_OFFSETS[character_class] = {
		"pos": sword_position,
		"rot": sword_rotation_degrees,
		"scale": sword_scale
	}
	var cfg = ConfigFile.new()
	cfg.load("res://player/data/weapon_offsets.cfg")
	cfg.set_value(character_class, "pos", sword_position)
	cfg.set_value(character_class, "rot", sword_rotation_degrees)
	cfg.set_value(character_class, "scale", sword_scale)
	cfg.save("res://player/data/weapon_offsets.cfg")

	var script_path = "res://player/player_3d.gd"
	if FileAccess.file_exists(script_path):
		var file_r = FileAccess.open(script_path, FileAccess.READ)
		var content = file_r.get_as_text()
		file_r.close()

		var lines = content.split("\n")
		var new_lines: Array[String] = []
		var target_prefix = '"' + character_class + '":'
		var updated: bool = false
		var in_offsets_block: bool = false

		for line in lines:
			if line.strip_edges().begins_with("static var CLASS_WEAPON_OFFSETS"):
				in_offsets_block = true
			if in_offsets_block and not updated and line.strip_edges().begins_with(target_prefix):
				var rep = '\t"%s": { "pos": Vector3(%.3f, %.3f, %.3f), "rot": Vector3(%.1f, %.1f, %.1f), "scale": Vector3(%.2f, %.2f, %.2f) },' % [
					character_class, sword_position.x, sword_position.y, sword_position.z,
					sword_rotation_degrees.x, sword_rotation_degrees.y, sword_rotation_degrees.z,
					sword_scale.x, sword_scale.y, sword_scale.z
				]
				new_lines.append(rep)
				updated = true
			else:
				new_lines.append(line)
			if in_offsets_block and line.strip_edges() == "}":
				in_offsets_block = false

		if updated:
			var file_w = FileAccess.open(script_path, FileAccess.WRITE)
			file_w.store_string("\n".join(new_lines))
			file_w.close()
			print("✓ [INSPECTOR] ĐÃ LƯU THÀNH CÔNG TỌA ĐỘ CHO: ", character_class)

# ==============================================================================
# HỆ THỐNG CHỈ SỐ RPG TU TIÊN (ĐỒNG BỘ 100% VỚI PLAYER_STATS & GLOBAL)
# ==============================================================================
const ALL_CLASSES: Array[String] = ["Kiếm Tu", "Pháp Tu", "Thể Tu", "Luyện Đan", "Luyện Khí", "Trận Pháp"]

const REALMS: Array[String] = [
	"Luyện Khí", "Trúc Cơ", "Kim Đan", "Nguyên Anh", "Hóa Thần",
	"Luyện Hư", "Hợp Thể", "Đại Thừa", "Độ Kiếp", "Tán Tiên",
	"Chân Tiên", "Kim Tiên", "Đại La Kim Tiên", "Thánh Nhân"
]

const REALM_BASE_EXP: Array[int] = [
	350, 850, 1_900, 4_000, 8_000,
	18_000, 35_000, 65_000, 115_000, 220_000,
	380_000, 650_000, 1_100_000, 1_850_000
]

const MAX_REALM_CRIT_CHANCE: float = 0.14
const MAX_PERMANENT_CRIT_CHANCE: float = 0.35
const MAX_TEMP_BUFF_CRIT_CHANCE: float = 0.45
const MAX_CRIT_DAMAGE_MULT: float = 3.0
const WEAKENED_NO_MP_DURATION: float = 120.0

const CLASS_BALANCE: Dictionary = {
	"Kiếm Tu":   {"atk_mult": 1.15, "hp_mult": 1.00, "mp_mult": 1.00, "def_mult": 1.00, "atk_spd_bonus": 0.00, "range_mult": 1.00, "fly_mult": 1.20},
	"Pháp Tu":   {"atk_mult": 1.00, "hp_mult": 1.00, "mp_mult": 1.25, "def_mult": 1.00, "atk_spd_bonus": 0.00, "range_mult": 1.15, "fly_mult": 1.00},
	"Thể Tu":    {"atk_mult": 1.00, "hp_mult": 1.25, "mp_mult": 1.00, "def_mult": 1.35, "atk_spd_bonus": 0.00, "range_mult": 1.00, "fly_mult": 1.00},
	"Luyện Đan": {"atk_mult": 1.00, "hp_mult": 1.10, "mp_mult": 1.15, "def_mult": 1.00, "atk_spd_bonus": 0.00, "range_mult": 1.05, "fly_mult": 1.00, "pill_effect_mult": 1.30},
	"Luyện Khí": {"atk_mult": 1.05, "hp_mult": 1.00, "mp_mult": 1.00, "def_mult": 1.10, "atk_spd_bonus": 0.00, "range_mult": 1.00, "fly_mult": 1.00, "gear_bonus_mult": 1.18},
	"Trận Pháp": {"atk_mult": 1.00, "hp_mult": 1.00, "mp_mult": 1.10, "def_mult": 1.00, "atk_spd_bonus": 0.15, "range_mult": 1.10, "fly_mult": 1.00, "tran_ban_mult": 1.30}
}

const EVOLVED_SKILL_NAMES: Dictionary = {
	"Kiếm Tu": {
		"skill1": ["Phi Kiếm", "Hồi Phong Kiếm", "Vạn Đạo Kiếm Mang"],
		"skill2": ["Đa Trọng Phi Kiếm", "Thất Tinh Long Uyên", "Thiên Cương Kiếm Vũ"],
		"skill3": ["Kiếm Trận", "Lưỡng Nghi Kiếm Trận", "Cửu Cung Tru Vô Trận"],
		"skill4": ["Khai Thiên Môn", "Phá Toái Hư Không", "Kiếm Khai Thương Khung"]
	},
	"Pháp Tu": {
		"skill1": ["Phất Trần Dẫn Lôi", "Tử Tiêu Thần Lôi", "Cửu Tiêu Lôi Đình"],
		"skill2": ["Băng Sương Cực Địa", "Vạn Dặm Băng Phong", "Cực Hàn Băng Phách"],
		"skill3": ["Bát Quái Hỏa Quang", "Tam Muội Hỏa Trận", "Hồng Mông Chân Hỏa"],
		"skill4": ["Thái Cổ Thần Lôi", "Diệt Thế Thần Lôi", "Hạo Kiếp Thiên Lôi"]
	},
	"Thể Tu": {
		"skill1": ["Phách Sơn Côn", "Khai Sơn Kích", "Long Xà Phá Trấn"],
		"skill2": ["Kim Cang Thần Thể", "Bất Hủ Kim Thân", "Hồng Mông Bá Thể"],
		"skill3": ["Man Hoang Xung Kích", "Bá Vương Kích", "Cuồng Long Phá Trận"],
		"skill4": ["Định Hải Thần Châm", "Như Ý Bổng Pháp", "Khuấy Động Càn Khôn"]
	},
	"Luyện Đan": {
		"skill1": ["Tam Muội Chân Hỏa", "Lục Dực Hỏa Linh", "Thần Hỏa Phần Thiên"],
		"skill2": ["Liệt Hỏa Báo Đỉnh", "Huyền Minh Đan Lô", "Càn Khôn Luyện Đỉnh"],
		"skill3": ["Cuồng Báo Đan Ấn", "Thiên Cương Đan Khí", "Thần Đan Hộ Thể"],
		"skill4": ["Dược Hương Vạn Linh", "Hồi Xuân Vạn Vật", "Khô Mộc Phùng Xuân"]
	},
	"Luyện Khí": {
		"skill1": ["Phi Chùy Trấn Kích", "Phá Giáp Chùy", "Chấn Thiên Búa"],
		"skill2": ["Lôi Đình Thần Búa", "Phong Lôi Trấn Đỉnh", "Càn Khôn Lôi Chùy"],
		"skill3": ["Giáp Hộ Thân", "Kim Cương Hộ Giáp", "Huyền Thiết Linh Giáp"],
		"skill4": ["Vạn Binh Triều Tông", "Bách Luyện Thần Binh", "Thần Khí Tụ Hội"]
	},
	"Trận Pháp": {
		"skill1": ["Linh Lực Trận Ấn", "Lưỡng Nghi Trận Ấn", "Tứ Tượng Phù Trận"],
		"skill2": ["Định Thân Trận", "Hư Không Tỏa Trận", "Càn Khôn Cố Định Trận"],
		"skill3": ["Tụ Linh Trận", "Hội Linh Đại Trận", "Thần Tụ Linh Khư"],
		"skill4": ["Cửu Cung Sát Trận", "Thập Phương Diệt Thế", "Chu Tước Hủy Diệt Trận"]
	}
}

const SKILL_MP_COSTS: Array[int] = [1, 12, 22, 36, 65]
const SKILL_MP_PCT: Array[float] = [0.005, 0.035, 0.06, 0.09, 0.16]
const FLY_MP_COST_PER_SEC: int = 5
var fly_mp_drain_timer: float = 0.0
const FALL_DAMAGE_SAFE_HEIGHT: float = 7.0
const FALL_DAMAGE_LETHAL_HEIGHT: float = 28.0
var _is_falling_airborne: bool = false
var _fall_peak_y: float = 0.0
var _fall_immune_grace: float = 0.8
const SKILL_BASE_DMG: Array[int] = [4, 14, 34, 48, 165]
const SKILL_ATK_RATIOS: Array[float] = [1.0, 1.35, 1.85, 2.2, 3.4]
const SKILL_MIN_FLOORS: Array[int] = [8, 22, 42, 60, 140]
var _last_roll_was_crit: bool = false

var BASE_MAX_HP: int = 100
var BASE_MAX_MP: int = 100
var BASE_ATK: int = 10
var BASE_DEF: int = 2
var BASE_ATK_SPEED: float = 1.0
var BASE_NORMAL_SPEED: float = 300.0
var FLY_SPEED: float = 700.0
var MEDITATE_HP_PCT: float = 0.06
var MEDITATE_MP_PCT: float = 0.08

var selected_class: String = "Kiếm Tu"
var CANH_GIOI: String = "Luyện Khí Tầng 1"
var MAX_HP: int = 100
var MAX_MP: int = 100
var current_hp: int = 100
var current_mp: int = 100

var realm_index: int = 0
var sub_layer: int = 1
var current_exp: int = 0
var max_exp: int = 500
var is_ready_for_tribulation: bool = false
var is_undergoing_tribulation: bool = false

# Chế độ Test Mở Full Chiêu (false = mở theo cảnh giới Trúc Cơ/Kim Đan/Nguyên Anh, true = mở toàn bộ 4 chiêu)
var test_unlock_all_skills: bool = false

var bonus_atk: int = 0
var bonus_max_hp: int = 0
var bonus_def: int = 0
var bonus_max_mp: int = 0
var bonus_atk_speed: float = 0.0
var bonus_speed: float = 0.0

var perm_bonus_hp: int = 0
var perm_bonus_mp: int = 0
var perm_bonus_atk: int = 0
var perm_bonus_def: int = 0
var perm_bonus_atk_speed: float = 0.0
var perm_bonus_speed: float = 0.0
var perm_pills_used_by_realm: Dictionary = {}

var temp_pill_crit_chance: float = 0.0
var temp_pill_crit_dmg_bonus: float = 0.0
var temp_pill_crit_timer: float = 0.0
var crit_weakened_timer: float = 0.0

var equipped_phap_bao: Dictionary = {}
var equipped_y_phuc: Dictionary = {}
var equipped_non_mao: Dictionary = {}
var equipped_phu_kien: Dictionary = {}
var equipped_giay: Dictionary = {}
var equipped_tran_ban: Dictionary = {}
var active_cong_phap: Dictionary = {}
var _has_loaded_authenticated_data: bool = false
var _last_local_cache_save_ms: int = 0

var buff_def_mult: float = 1.0
var buff_def_timer: float = 0.0
var buff_atk_mult: float = 1.0
var buff_atk_timer: float = 0.0
var buff_atk_spd_bonus: float = 0.0
var buff_atk_spd_timer: float = 0.0
var shield_hp: int = 0
var shield_timer: float = 0.0
var shield_orbit_node: Node = null

# Trạng thái hiệu ứng khống chế & thiêu đốt 2 chiều (từ Quái, Boss, NPC Lôi Đài & PvP Online)
var stun_timer: float = 0.0
var _cc_immune_timer: float = 0.0
var slow_timer: float = 0.0
var slow_mult: float = 1.0
var burn_timer: float = 0.0
var burn_tick_accum: float = 0.0
var burn_dmg_per_sec: int = 0
var _burn_attacker_ref: WeakRef = null
var _burn_force_duel: bool = false

var cong_phap_timer: float = 0.0
var is_meditating: bool = false
var is_riding_sword: bool = false
var is_in_arena: bool = false
var party_id: String = ""
var member_id: int = 1
var mobile_move_input: Vector2 = Vector2.ZERO
var mobile_fly_vertical: float = 0.0

# Hệ thống Treo Máy (Auto-Battle), Tự Uống Đan, Dẫn Đường Nhiệm Vụ 3D & Linh Sủng Trợ Chiến
var auto_battle_enabled: bool = false
var auto_hp_threshold: float = 0.55
var auto_mp_threshold: float = 0.35
var _auto_pill_cd: float = 0.0
var _auto_no_pill_warn_cd: float = 0.0
var _auto_cast_cd: float = 0.0
var _auto_meditate_recovering: bool = false
var _auto_meditate_hit_cd: float = 0.0

var auto_path_active: bool = false
var auto_path_target: Vector3 = Vector3.ZERO
var auto_path_label: String = ""
var _nav_arrow_3d: Node3D = null

var companion_pet_id: String = ""
var companion_pet_hp: int = 0
var companion_pet_max_hp: int = 0
var companion_pet_revive_cd: float = 0.0
var _companion_pet_node: Node3D = null
var _companion_pet_anim: AnimationPlayer = null
var _companion_pet_hp_lbl: Label3D = null
var _companion_pet_atk_cd: float = 0.0
var _companion_pet_skill_cd: float = 0.0
var _companion_pet_anim_lock: float = 0.0
var _weapon_enhance_glow_node: Node3D = null
var _outfit_enhance_glow_node: Node3D = null

var stats_node: PlayerStats = null
var overhead_label_3d: Label3D = null
var overhead_title_3d: Label3D = null
var overhead_vitals_3d: Label3D = null
var _overhead_extra_y: float = 0.0
var _title_glow_time: float = 0.0
var target_ring_3d: MeshInstance3D = null
var hp_bar: ProgressBar = null
var mp_bar: ProgressBar = null

var anim_player: AnimationPlayer = null
var equipped_weapon_node: Node3D = null
var mining_pickaxe_node: Node3D = null
var realm_aura_3d: RealmAura3D = null
@onready var cloud_mount: CelestialCloudMount = get_node_or_null("CelestialCloudMount")

# Hệ thống Thú Cưỡi 3D (8 thú chạy+nhảy Hạ/Thượng + 4 Thần Thú Bay Tiên Giới)
var is_mounted_beast: bool = false
var active_mount_id: String = ""
var beast_mount_root: Node3D = null
var beast_mount_skel: Skeleton3D = null
var beast_mount_anim: AnimationPlayer = null
var beast_mount_rig: Dictionary = {}
var beast_mount_cfg: Dictionary = {}
var _mount_spine_bone_idx: int = -1
var _mount_spine_rest_pos: Vector3 = Vector3.ZERO
var _mount_base_saddle_pos: Vector3 = Vector3.ZERO
var _mount_hoof_clouds: Array[Node3D] = []
var _beast_cur_anim: String = ""
var _net_sync_timer: float = 0.0
var _last_net_pos: Vector3 = Vector3.ZERO
var _last_net_rot_y: float = 0.0
var _last_net_anim: String = ""
var _current_anim_name: String = "idle"
var _last_net_hp: int = -1
var _last_net_max_hp: int = -1
var _last_net_mp: int = -1
var _last_net_max_mp: int = -1

@export var fly_speed: float = 9.0
@export var is_flying: bool = false:
	set(val):
		var was_flying: bool = is_flying
		is_flying = val
		if val:
			_dodge_active_timer = 0.0
			if Input.is_physical_key_pressed(KEY_SHIFT):
				_shift_consumed_in_flight = true
		else:
			mobile_fly_vertical = 0.0
			if was_flying and (Input.is_physical_key_pressed(KEY_SHIFT) or _shift_consumed_in_flight):
				_flight_dodge_guard_timer = 0.25
		is_riding_sword = val
		if cloud_mount:
			cloud_mount.is_flying = val and not is_mounted_beast
		if is_node_ready():
			_sync_network_showcase()

@export_group("Nhảy & Nhảy Đúp Khinh Công (Space)")
@export var jump_velocity: float = 9.4
@export var double_jump_velocity: float = 10.0
@export var jump_gravity: float = 22.0
@export var max_jumps: int = 2
@export_range(0, 18) var outfit_dye_index: int = 0:
	set(val):
		outfit_dye_index = clampi(val, 0, OutfitDye3D.OUTFIT_PRESETS.size() - 1)
		if is_node_ready():
			_apply_outfit_dye()

enum State {
	IDLE,
	RUN,
	JUMP,
	ATTACK,
	SPELL,
	MINE,
	GATHER,
	MEDITATE,
	HURT,
	DEAD,
	FLY
}

var current_state: State = State.IDLE
var is_busy: bool = false
var _death_seq_token: int = 0
var action_lock_timer: float = 0.0
var _busy_watchdog_timer: float = 0.0
var cd_dodge_timer: float = 0.0
var dodge_iframe_timer: float = 0.0
var _dodge_active_timer: float = 0.0
var _dodge_dir: Vector3 = Vector3.ZERO
var _flight_dodge_guard_timer: float = 0.0
var _shift_consumed_in_flight: bool = false
var _buffered_action_slot: int = -1
var _buffered_action_timer: float = 0.0
const CD_DODGE: float = 2.4
const DODGE_IFRAME_SEC: float = 0.34
const DODGE_DURATION: float = 0.22
const DODGE_SPEED_MULT: float = 2.65
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _last_safe_ground_pos: Vector3 = Vector3.ZERO
var _void_rescue_cd: float = 0.0
var jumps_used: int = 0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var _jump_retrigger_timer: float = 0.0

# Hồi chiêu cho bộ kỹ năng chiến đấu 3D
var cd_attack_timer: float = 0.0
var cd_skill1_timer: float = 0.0
var cd_skill2_timer: float = 0.0
var cd_skill3_timer: float = 0.0
var cd_skill4_timer: float = 0.0
var global_cast_cd: float = 0.0

const CD_ATTACK: float = 0.75
const CD_SKILL1: float = 3.5
const CD_SKILL2: float = 6.5
const CD_SKILL3: float = 11.0
const CD_SKILL4: float = 20.0
const GLOBAL_CAST_CD: float = 0.45

const CHARACTER_MODELS: Dictionary = {
	"Kiếm Tu (Nam)": "res://assets_3d/nam.glb",
	"Kiếm Tu (Nữ)": "res://assets_3d/nu.glb",
	"Thể Tu (Nam)": "res://assets_3d/nam.glb",
	"Pháp Tu (Nữ)": "res://assets_3d/nu.glb",
	"Đan Tu (Nam)": "res://assets_3d/nam.glb",
	"Đan Tu (Nữ)": "res://assets_3d/nu.glb",
	"Khí Tu (Nam)": "res://assets_3d/nam.glb",
	"Trận Tu (Nam)": "res://assets_3d/nam.glb"
}

const WEAPON_SCENES: Dictionary = {
	"Thanh Vân Kiếm": "res://player/thanh_van_kiem_weapon.tscn",
	"Phất Trần": "res://player/phat_tran_weapon.tscn",
	"Thần Côn": "res://player/than_con_weapon.tscn",
	"Thần Búa": "res://player/than_bua_weapon.tscn",
	"Cuốc Chim": "res://player/cuoc_chim_weapon.tscn"
}

const CLASS_DEFAULT_WEAPONS: Dictionary = {
	"Kiếm Tu (Nam)": "Thanh Vân Kiếm",
	"Kiếm Tu (Nữ)": "Thanh Vân Kiếm",
	"Đan Tu (Nam)": "Thanh Vân Kiếm",
	"Đan Tu (Nữ)": "Thanh Vân Kiếm",
	"Trận Tu (Nam)": "Thanh Vân Kiếm",
	"Pháp Tu (Nữ)": "Phất Trần",
	"Thể Tu (Nam)": "Thần Côn",
	"Khí Tu (Nam)": "Thần Búa"
}

const MESHY_ANIM_NAMES: Dictionary = {
	"idle": "idle",
	"run": "run",
	"walk": "walk",
	"slash": "slash",
	"spell_cast": "palm_push",
	"meditate": "meditate",
	"mine": "mine",
	"gather": "gather",
	"hit": "hit",
	"death": "death",
	"palm_push": "palm_push",
	"sword_point": "sword_point",
	"overhead_slam": "overhead_slam",
	"spin_sweep": "spin_sweep",
	"power_up_buff": "power_up_buff",
	"savage_charge": "savage_charge",
	"sky_summon_ult": "sky_summon_ult",
	"fly_cloud": "fly_cloud",
	"jump": "jump",
	"ride_beast": "ride_beast",
	"ride_beast_wide": "ride_beast_wide",
	"ride_attack": "ride_attack",
	"ride_attack_wide": "ride_attack_wide",
	"ride_cast": "ride_cast",
	"ride_cast_wide": "ride_cast_wide"
}

func _ready():
	if not Engine.is_editor_hint():
		floor_max_angle = deg_to_rad(52.0)
		floor_snap_length = 0.25
		add_to_group("player")
		SkillVFX3D.prewarm_shaders(self)
		LootDrop3D.prewarm_common(self)
		GameSFX.prewarm_combat_sfx(self)
		stats_node = PlayerStats.new()
		stats_node.name = "PlayerStats"
		add_child(stats_node)
		stats_node.setup(self)
		_setup_overhead_label_3d()
		SkillVFX3D.attach_blob_shadow(self, 0.72)
		load_data_from_global()
		_sync_character_model_from_class(selected_class)
		recalculate_stats()
		_notify_network_join_map()
	_apply_character_and_weapon()
	if not Engine.is_editor_hint():
		if not Global.active_outfit_id.is_empty() and Global.active_outfit_id != "default" and (OUTFIT_MODELS.has(Global.active_outfit_id) or OutfitDye3D.get_preset_index_by_shop_id(Global.active_outfit_id) >= 0):
			equip_outfit_3d(Global.active_outfit_id)
		_sync_network_appearance(true)

var _last_net_appearance_sig: String = ""
var _last_net_showcase_sig: String = ""

func _notify_network_join_map() -> void:
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.has_method("is_online_connected") and nm.call("is_online_connected") == true and not bool(nm.get("is_server")):
		var p_name: String = str(Global.player_name) if not Global.player_name.is_empty() else "Đạo Hữu"
		var sc := get_tree().current_scene
		var ch_id: String = str(nm.get("current_map_channel"))
		if sc and not sc.scene_file_path.is_empty():
			var island_id: String = BiCanhConfig.scene_path_to_island_id(sc.scene_file_path)
			ch_id = BiCanhConfig.get_server_channel_id(island_id, Global.current_bi_canh_realm)
			nm.set("current_map_channel", ch_id)
		nm.rpc_id(1, "rpc_request_join_map", p_name, selected_class, CANH_GIOI, Vector2(global_position.x, global_position.z), ch_id)
		_sync_network_transform(0.0, true)
		_sync_network_vitals(true)
		_sync_network_appearance(true)
		_sync_network_showcase(true)

func _sync_network_appearance(force_send: bool = false) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	var nm := get_node_or_null("/root/NetworkManager")
	if not nm or not nm.has_method("is_online_connected") or nm.call("is_online_connected") != true or bool(nm.get("is_server")):
		return
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var cur_title_id: String = str(osm.get("equipped_title_id")) if osm else ""
	var packed_cls: String = EquipmentVisual3D.encode_network_appearance(
		selected_class, _active_full_set_id, equipped_phap_bao, get_equipped_gear_map(), cur_title_id
	)
	var sig: String = "%s|%d|%s|%s" % [Global.gender, outfit_dye_index, packed_cls, Global.active_outfit_id]
	if not force_send and sig == _last_net_appearance_sig:
		return
	_last_net_appearance_sig = sig
	if nm.has_method("send_avatar_appearance"):
		nm.call("send_avatar_appearance", Global.gender, outfit_dye_index, packed_cls)

func _sync_network_showcase(force_send: bool = false) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	var nm := get_node_or_null("/root/NetworkManager")
	if not nm or not nm.has_method("is_online_connected") or nm.call("is_online_connected") != true or bool(nm.get("is_server")):
		return
	var eff_r: int = get_effective_realm_index()
	var m_id: String = active_mount_id if is_mounted_beast else ""
	var pet_id: String = companion_pet_id if is_instance_valid(_companion_pet_node) else ""
	var sig: String = "%d|%s|%d|%s" % [eff_r, m_id, 1 if is_flying else 0, pet_id]
	if not force_send and sig == _last_net_showcase_sig:
		return
	_last_net_showcase_sig = sig
	if nm.has_method("send_avatar_showcase"):
		nm.call("send_avatar_showcase", eff_r, m_id, is_flying, pet_id)

func _sync_network_transform(delta: float, force_send: bool = false) -> void:
	var nm := get_node_or_null("/root/NetworkManager")
	if not nm or not nm.has_method("is_online_connected") or nm.call("is_online_connected") != true or bool(nm.get("is_server")):
		return
	_net_sync_timer += delta
	var sync_interval: float = 0.066 if (OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")) else 0.033
	if not force_send and _net_sync_timer < sync_interval:
		return
	_net_sync_timer = 0.0
	if force_send or global_position.distance_squared_to(_last_net_pos) > 0.0025 or absf(angle_difference(rotation.y, _last_net_rot_y)) > 0.04 or _current_anim_name != _last_net_anim:
		_last_net_pos = global_position
		_last_net_rot_y = rotation.y
		_last_net_anim = _current_anim_name
		nm.call("send_transform_update", global_position, rotation.y, _current_anim_name)

func _sync_network_vitals(force_send: bool = false) -> void:
	var nm := get_node_or_null("/root/NetworkManager")
	if not nm or not nm.has_method("is_online_connected") or nm.call("is_online_connected") != true or bool(nm.get("is_server")):
		return
	var max_h: int = maxi(1, MAX_HP)
	var max_m: int = maxi(1, MAX_MP)
	if not force_send and current_hp == _last_net_hp and max_h == _last_net_max_hp and current_mp == _last_net_mp and max_m == _last_net_max_mp:
		return
	_last_net_hp = current_hp
	_last_net_max_hp = max_h
	_last_net_mp = current_mp
	_last_net_max_mp = max_m
	if nm.has_method("send_vitals_update"):
		nm.call("send_vitals_update", current_hp, max_h, current_mp, max_m)

func _broadcast_skill_vfx(slot: int, b_class: String, origin: Vector3, forward: Vector3, target_pos: Vector3) -> void:
	var nm := get_node_or_null("/root/NetworkManager")
	if not nm or not nm.has_method("is_online_connected") or nm.call("is_online_connected") != true or bool(nm.get("is_server")):
		return
	var prefix_map: Dictionary = {
		"Kiếm Tu": "kiem", "Pháp Tu": "phap", "Thể Tu": "the",
		"Luyện Đan": "dan", "Luyện Khí": "khi", "Trận Pháp": "tran"
	}
	var tag: String = "%s_%d" % [str(prefix_map.get(b_class, "kiem")), slot]
	nm.call("send_skill_vfx", tag, origin, forward, target_pos)

func _setup_overhead_label_3d() -> void:
	if not overhead_title_3d:
		overhead_title_3d = Label3D.new()
		overhead_title_3d.name = "OverheadTitle3D"
		overhead_title_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		overhead_title_3d.position = Vector3(0, 3.00, 0)
		overhead_title_3d.font_size = 22
		overhead_title_3d.outline_size = 11
		overhead_title_3d.shaded = false
		overhead_title_3d.modulate = Color(1.0, 0.92, 0.36)
		overhead_title_3d.outline_modulate = Color(0.02, 0.01, 0.01, 1.0)
		add_child(overhead_title_3d)
	if not overhead_label_3d:
		overhead_label_3d = Label3D.new()
		overhead_label_3d.name = "OverheadLabel3D"
		overhead_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		overhead_label_3d.position = Vector3(0, 2.54, 0)
		overhead_label_3d.font_size = 28
		overhead_label_3d.outline_size = 12
		overhead_label_3d.shaded = false
		overhead_label_3d.modulate = Color(1.0, 0.94, 0.56)
		overhead_label_3d.outline_modulate = Color(0.01, 0.01, 0.02, 1.0)
		add_child(overhead_label_3d)
	SkillVFX3D.attach_overhead_bars_3d(self, 2.08, 1.56, 0.28)
	if not overhead_vitals_3d:
		overhead_vitals_3d = Label3D.new()
		overhead_vitals_3d.name = "OverheadVitals3D"
		overhead_vitals_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		overhead_vitals_3d.position = Vector3(0, 1.84, 0)
		overhead_vitals_3d.font_size = 14
		overhead_vitals_3d.outline_size = 7
		overhead_vitals_3d.shaded = false
		overhead_vitals_3d.modulate = Color(0.96, 0.97, 1.0)
		overhead_vitals_3d.outline_modulate = Color(0.01, 0.01, 0.02, 1.0)
		add_child(overhead_vitals_3d)
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if osm:
		if not osm.title_changed.is_connected(_on_online_visual_updated):
			osm.title_changed.connect(_on_online_visual_updated)
		if not osm.settings_changed.is_connected(update_player_overhead_ui):
			osm.settings_changed.connect(update_player_overhead_ui)
	var sm := get_node_or_null("/root/SocialManager")
	if sm and not sm.guild_updated.is_connected(update_player_overhead_ui):
		sm.guild_updated.connect(update_player_overhead_ui)
	_setup_target_ring_3d()
	_sync_overhead_vertical_positions()
	update_player_overhead_ui()

func _sync_overhead_vertical_positions() -> void:
	if is_instance_valid(overhead_title_3d):
		overhead_title_3d.position.y = 3.00 + _overhead_extra_y
	if is_instance_valid(overhead_label_3d):
		overhead_label_3d.position.y = 2.54 + _overhead_extra_y
	var bar_mi := get_node_or_null("OverheadBars3D") as Node3D
	if is_instance_valid(bar_mi):
		bar_mi.position.y = 2.08 + _overhead_extra_y
	if is_instance_valid(overhead_vitals_3d):
		overhead_vitals_3d.position.y = 1.84 + _overhead_extra_y

func _on_online_visual_updated(_tid: String = "") -> void:
	update_player_overhead_ui()
	_sync_network_appearance()

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if is_instance_valid(overhead_title_3d) and overhead_title_3d.visible:
		_title_glow_time += delta * 3.2
		var pulse := 0.5 + 0.5 * sin(_title_glow_time)
		var osm := get_node_or_null("/root/OnlineSystemsManager")
		if osm and osm.has_method("get_equipped_title_info"):
			var info: Dictionary = osm.get_equipped_title_info()
			if not info.is_empty():
				var base_c: Color = info.get("color", Color(1.0, 0.90, 0.35))
				# Giữ viền đen đậm tuyệt đối để không bao giờ bị chìm trên nền nước/cỏ sáng
				overhead_title_3d.modulate = base_c.lerp(Color(1.0, 0.98, 0.84), pulse * 0.22)
				overhead_title_3d.outline_modulate = Color(0.02, 0.01, 0.01, 1.0)
				overhead_title_3d.position.y = 3.00 + _overhead_extra_y + sin(_title_glow_time * 0.8) * 0.035

func _setup_target_ring_3d() -> void:
	if is_instance_valid(target_ring_3d):
		return
	target_ring_3d = MeshInstance3D.new()
	target_ring_3d.name = "TargetSelectionRing3D"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 0.96
	torus.rings = 32
	torus.ring_segments = 12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.95, 1.0, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.20, 0.90, 1.0)
	mat.emission_energy_multiplier = 2.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	torus.material = mat
	target_ring_3d.mesh = torus
	target_ring_3d.top_level = true
	target_ring_3d.visible = false
	add_child(target_ring_3d)

func _update_target_ring_3d(delta: float) -> void:
	if not is_instance_valid(target_ring_3d):
		return
	if not is_instance_valid(current_target):
		current_target = null
		target_ring_3d.visible = false
		return
	if is_valid_combat_target(current_target, false):
		target_ring_3d.visible = true
		target_ring_3d.global_position = current_target.global_position + Vector3(0.0, 0.08, 0.0)
		target_ring_3d.rotate_y(delta * 2.2)

		var ring_col := Color(1.0, 0.32, 0.22, 0.90) # Quái thường: Đỏ cam
		var ring_scale: float = 1.05
		if _is_target_player(current_target):
			var can_hit_p: bool = is_valid_combat_target(current_target, true)
			ring_col = Color(1.0, 0.22, 0.58, 0.92) if can_hit_p else Color(0.28, 0.95, 0.78, 0.88)
			ring_scale = 0.95
		elif (current_target.get("is_corner_king") == true) or (current_target.get("is_world_boss") == true):
			ring_col = Color(1.0, 0.84, 0.22, 0.95) # Boss Vương / Boss Thế Giới: Vàng kim
			ring_scale = 1.65
		target_ring_3d.scale = Vector3.ONE * ring_scale
		if target_ring_3d.mesh is TorusMesh:
			var t_mat := (target_ring_3d.mesh as TorusMesh).material as StandardMaterial3D
			if t_mat:
				t_mat.albedo_color = ring_col
				t_mat.emission = Color(ring_col.r, ring_col.g, ring_col.b)
	else:
		current_target = null
		target_ring_3d.visible = false

func _sync_character_model_from_class(cls_name: String) -> void:
	var g: String = Global.gender if "gender" in Global else "Nam"
	var target_model := character_class
	match cls_name:
		"Kiếm Tu":
			target_model = "Kiếm Tu (Nữ)" if g == "Nữ" else "Kiếm Tu (Nam)"
		"Pháp Tu":
			g = "Nữ"
			Global.gender = "Nữ"
			target_model = "Pháp Tu (Nữ)"
		"Thể Tu":
			g = "Nam"
			Global.gender = "Nam"
			target_model = "Thể Tu (Nam)"
		"Luyện Đan":
			target_model = "Đan Tu (Nữ)" if g == "Nữ" else "Đan Tu (Nam)"
		"Luyện Khí":
			g = "Nam"
			Global.gender = "Nam"
			target_model = "Khí Tu (Nam)"
		"Trận Pháp":
			target_model = "Trận Tu (Nam)"
	if character_class != target_model:
		character_class = target_model
	elif is_node_ready():
		var expected_path: String = CHARACTER_MODELS.get(target_model, "res://assets_3d/nam.glb")
		var cur_m := get_node_or_null("Model")
		if not is_instance_valid(cur_m) or cur_m.scene_file_path != expected_path:
			_apply_character_and_weapon()

func _apply_character_and_weapon():
	is_busy = false
	current_state = State.IDLE
	velocity = Vector3.ZERO
	jumps_used = 0
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	selected_class = get_base_class()

	var wt: Dictionary = VFXTuningConfig.get_weapon_tuning(character_class)
	if not wt.is_empty():
		var w_sc: float = clampf(float(wt.get("scale", 1.0)), 0.2, 4.0)
		sword_position = Vector3(float(wt.get("pos_x", sword_position.x)), float(wt.get("pos_y", sword_position.y)), float(wt.get("pos_z", sword_position.z)))
		sword_rotation_degrees = Vector3(float(wt.get("rot_x", sword_rotation_degrees.x)), float(wt.get("rot_y", sword_rotation_degrees.y)), float(wt.get("rot_z", sword_rotation_degrees.z)))
		sword_scale = Vector3(w_sc, w_sc, w_sc)
	else:
		var cfg_file = ConfigFile.new()
		if cfg_file.load("res://player/data/weapon_offsets.cfg") == OK and cfg_file.has_section(character_class):
			sword_position = cfg_file.get_value(character_class, "pos", sword_position)
			sword_rotation_degrees = cfg_file.get_value(character_class, "rot", sword_rotation_degrees)
			sword_scale = cfg_file.get_value(character_class, "scale", sword_scale)
		elif CLASS_WEAPON_OFFSETS.has(character_class):
			var cfg = CLASS_WEAPON_OFFSETS[character_class]
			sword_position = cfg["pos"]
			sword_rotation_degrees = cfg["rot"]
			sword_scale = cfg.get("scale", Vector3.ONE)

	_setup_character_model()
	_setup_animations()
	_setup_weapon()
	_apply_outfit_dye()
	_update_realm_visuals()
	if _xray_player_active:
		_refresh_player_xray_overlay()
	_play_anim("idle", 0.0)

var _active_full_set_id: String = ""

func _resolve_active_character_model_path() -> String:
	var base_path: String = CHARACTER_MODELS.get(character_class, "res://assets_3d/nam.glb")
	var fs: Dictionary = EquipmentVisual3D.resolve_full_set_state(get_equipped_gear_map(), _get_gender_tag())
	if bool(fs.get("active", false)):
		return str(fs.get("model_path", base_path))
	return base_path

func _setup_character_model():
	var model_path: String = _resolve_active_character_model_path()
	if not ResourceLoader.exists(model_path):
		model_path = CHARACTER_MODELS.get(character_class, "res://assets_3d/nam.glb")
	if not ResourceLoader.exists(model_path): return

	var current_model = get_node_or_null("Model")
	if current_model and (current_model.scene_file_path == model_path or str(current_model.get_meta("_active_model_path", "")) == model_path):
		anim_player = _find_animation_player(current_model)
		return

	if current_model:
		remove_child(current_model)
		current_model.queue_free()

	var new_scene = load(model_path)
	if new_scene:
		var inst = new_scene.instantiate()
		inst.name = "Model"
		inst.set_meta("_active_model_path", model_path)
		add_child(inst)
		move_child(inst, 0)
		anim_player = _find_animation_player(inst)

func _setup_animations():
	if not anim_player:
		anim_player = _find_animation_player(self)
	if not anim_player: return

	anim_player.speed_scale = 1.0
	if not anim_player.animation_finished.is_connected(_on_animation_finished):
		anim_player.animation_finished.connect(_on_animation_finished)

	for action in ["idle", "run", "walk", "meditate", "fly_cloud", "ride_beast", "ride_beast_wide"]:
		var raw = MESHY_ANIM_NAMES.get(action, "")
		if anim_player.has_animation(raw):
			anim_player.get_animation(raw).loop_mode = Animation.LOOP_LINEAR

	for action in ["slash", "spell_cast", "mine", "gather", "hit", "death", "jump", "palm_push", "sword_point", "overhead_slam", "spin_sweep", "power_up_buff", "savage_charge", "sky_summon_ult", "ride_attack", "ride_attack_wide", "ride_cast", "ride_cast_wide"]:
		var raw = MESHY_ANIM_NAMES.get(action, "")
		if anim_player.has_animation(raw):
			anim_player.get_animation(raw).loop_mode = Animation.LOOP_NONE

	# Nạp 8 hoạt ảnh 3D Tiên Hiệp mới (đẩy chưởng, chỉ kiếm quyết, bổ hai tay, quét ngang, gồng buff, xung kích, triệu hồi đại chiêu, ngự vân)
	var skel := _find_character_skeleton()
	if skel:
		const CustomAnims = preload("res://player/custom_animations_3d.gd")
		CustomAnims.install_custom_animations(anim_player, skel, MESHY_ANIM_NAMES["idle"])

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var found = _find_animation_player(c)
		if found:
			return found
	return null

func _setup_weapon():
	var skel: Skeleton3D = _find_character_skeleton()
	if not skel: return

	var bone_idx = skel.find_bone("mixamorig_RightHand")
	if bone_idx == -1:
		bone_idx = skel.find_bone("mixamorig:RightHand")
	if bone_idx == -1:
		bone_idx = skel.find_bone("RightHand")
	if bone_idx == -1: return

	var bone_name = skel.get_bone_name(bone_idx)
	var attach = skel.get_node_or_null("BoneAttachment3D")
	if not attach:
		attach = BoneAttachment3D.new()
		attach.name = "BoneAttachment3D"
		skel.add_child(attach)
		if Engine.is_editor_hint():
			var ed_root = get_tree().edited_scene_root if get_tree() else self
			if ed_root:
				attach.owner = ed_root

	attach.bone_name = bone_name
	attach.bone_idx = bone_idx

	var target_weapon_name = weapon_override
	if target_weapon_name == "Tự Động Theo Hệ":
		if not equipped_phap_bao.is_empty():
			var chk_wp := VatPham.can_class_equip(equipped_phap_bao, selected_class)
			if bool(chk_wp.get("ok", false)):
				target_weapon_name = VatPham.resolve_phap_bao_weapon_base(equipped_phap_bao)
			else:
				target_weapon_name = CLASS_DEFAULT_WEAPONS.get(character_class, "Thanh Vân Kiếm")
		else:
			target_weapon_name = CLASS_DEFAULT_WEAPONS.get(character_class, "Thanh Vân Kiếm")

	var weapon_scene_path = WEAPON_SCENES.get(target_weapon_name, "res://player/thanh_van_kiem_weapon.tscn")

	for child in attach.get_children():
		attach.remove_child(child)
		child.queue_free()
	equipped_weapon_node = null
	mining_pickaxe_node = null

	var model_root := get_node_or_null("Model")
	var active_model_path: String = str(model_root.get_meta("_active_model_path", model_root.scene_file_path)) if is_instance_valid(model_root) else ""

	if ResourceLoader.exists(weapon_scene_path):
		var w_scene = load(weapon_scene_path)
		if w_scene:
			var w_inst = w_scene.instantiate()
			w_inst.name = "EquippedWeapon"
			attach.add_child(w_inst)
			EquipmentVisual3D.apply_weapon_grip_transform(w_inst, active_model_path, sword_position, sword_rotation_degrees, sword_scale)
			equipped_weapon_node = w_inst
			if Engine.is_editor_hint():
				var ed_root = get_tree().edited_scene_root if get_tree() else self
				if ed_root:
					w_inst.owner = ed_root

	var pickaxe_path = "res://player/cuoc_chim_weapon.tscn"
	if ResourceLoader.exists(pickaxe_path):
		var p_scene = load(pickaxe_path)
		if p_scene:
			var p_inst = p_scene.instantiate()
			p_inst.name = "MiningPickaxe"
			p_inst.visible = (current_state == State.MINE)
			attach.add_child(p_inst)
			EquipmentVisual3D.apply_weapon_grip_transform(p_inst, active_model_path, sword_position, sword_rotation_degrees, sword_scale)
			mining_pickaxe_node = p_inst
			if equipped_weapon_node:
				equipped_weapon_node.visible = not p_inst.visible

func _update_weapon_transforms():
	var model_root := get_node_or_null("Model")
	var active_model_path: String = str(model_root.get_meta("_active_model_path", model_root.scene_file_path)) if is_instance_valid(model_root) else ""
	if is_instance_valid(equipped_weapon_node):
		EquipmentVisual3D.apply_weapon_grip_transform(equipped_weapon_node, active_model_path, sword_position, sword_rotation_degrees, sword_scale)
		_update_weapon_enhance_glow.call_deferred()
	_update_outfit_enhance_glow.call_deferred()
	if is_instance_valid(mining_pickaxe_node):
		EquipmentVisual3D.apply_weapon_grip_transform(mining_pickaxe_node, active_model_path, sword_position, sword_rotation_degrees, sword_scale)
	_sync_worn_equipment_visuals.call_deferred()

func get_equipped_gear_map() -> Dictionary:
	return {
		"Pháp Bảo": equipped_phap_bao,
		"Nón Mão": equipped_non_mao,
		"Y Phục": equipped_y_phuc,
		"Phụ Kiện": equipped_phu_kien,
		"Giày": equipped_giay,
	}

func _get_gender_tag() -> String:
	if "Nữ" in character_class:
		return "nu"
	if not Engine.is_editor_hint():
		var g_val := str(Global.gender) if ("gender" in Global) else "Nam"
		if "Nữ" in g_val or g_val.to_lower() == "nu" or g_val.to_lower() == "female":
			return "nu"
	return "nam"

func _sync_worn_equipment_visuals() -> void:
	var g_tag := _get_gender_tag()
	var gear_map := get_equipped_gear_map()
	var full_set: Dictionary = EquipmentVisual3D.resolve_full_set_state(gear_map, g_tag)
	var new_set_id: String = str(full_set.get("set_id", ""))
	var want_path: String = _resolve_active_character_model_path()

	var model_root := get_node_or_null("Model")
	var cur_path: String = ""
	if is_instance_valid(model_root):
		cur_path = str(model_root.get_meta("_active_model_path", model_root.scene_file_path))

	# Tự động Hóa Thân Bộ Giáp (đổi sang 1 model 3D nguyên khối khi mặc đủ 3/3 món cùng bộ & file .glb có sẵn)
	if is_instance_valid(model_root) and cur_path != want_path and ResourceLoader.exists(want_path):
		var prev_set_id: String = _active_full_set_id
		_active_full_set_id = new_set_id
		var prev_anim: String = str(anim_player.current_animation) if (is_instance_valid(anim_player) and not str(anim_player.current_animation).is_empty()) else "idle"
		var prev_pos: Vector3 = (model_root as Node3D).position if (model_root is Node3D) else Vector3.ZERO
		_setup_character_model()
		_setup_animations()
		_setup_weapon()
		_apply_outfit_dye()
		model_root = get_node_or_null("Model")
		if is_instance_valid(model_root) and model_root is Node3D:
			(model_root as Node3D).position = prev_pos
		if is_instance_valid(realm_aura_3d) and realm_aura_3d.has_method("refresh_avatar_rig"):
			realm_aura_3d.refresh_avatar_rig(model_root, equipped_weapon_node)
		if _xray_player_active:
			_refresh_player_xray_overlay()
		_play_anim(prev_anim, 0.0)
		if not new_set_id.is_empty() and new_set_id != prev_set_id:
			show_floating_text(global_position, "✨ Hóa Thân Bộ Giáp: %s (3/3)!" % str(full_set.get("set_title", new_set_id)), Color(1.0, 0.86, 0.35))
	else:
		_active_full_set_id = new_set_id

	if not is_instance_valid(model_root):
		return
	if not is_instance_valid(equipped_weapon_node):
		_setup_weapon()
	EquipmentVisual3D.sync_all_equipment(model_root, g_tag, gear_map, equipped_weapon_node)
	_update_weapon_enhance_glow()
	_update_outfit_enhance_glow()
	_sync_network_appearance()

func _find_character_skeleton() -> Skeleton3D:
	var model_root := get_node_or_null("Model")
	if is_instance_valid(model_root):
		return _find_skeleton(model_root)
	return null

func _set_mining_tool_active(is_mining: bool):
	if is_instance_valid(mining_pickaxe_node) and is_instance_valid(equipped_weapon_node):
		mining_pickaxe_node.visible = is_mining
		equipped_weapon_node.visible = not is_mining

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var found = _find_skeleton(c)
		if found:
			return found
	return null

func _is_chat_typing() -> bool:
	return Global.is_hotkey_blocked()

func _is_text_input_focused() -> bool:
	return Global.is_hotkey_blocked()

# ==============================================================================
# CAMERA OCCLUSION X-RAY SILHOUETTE (Hiện bóng nhân vật & quái khi bị mái nhà / núi / cây che khuất)
# Tối ưu tuyệt đối cho Mobile: khi đi ngoài trời quang đãng -> tắt sạch material_overlay (0.00ms GPU)!
# ==============================================================================
const XRAY_SHADER_PATH := "res://world/shaders/occlusion_xray_silhouette.gdshader"
var _xray_poll_timer: float = 0.0
var _xray_player_active: bool = false
var _xray_player_mat: ShaderMaterial = null
var _xray_monster_mat: ShaderMaterial = null
var _xray_occluded_mobs: Dictionary = {} # instance_id -> Monster3D ref

func _ensure_xray_materials() -> void:
	if _xray_player_mat != null:
		return
	var sh: Shader = load(XRAY_SHADER_PATH) as Shader
	if sh == null:
		return
	_xray_player_mat = ShaderMaterial.new()
	_xray_player_mat.shader = sh
	_xray_player_mat.set_shader_parameter("silhouette_color", Color(0.20, 0.88, 1.0, 0.56))
	_xray_player_mat.set_shader_parameter("rim_color", Color(1.0, 0.92, 0.52, 0.92))
	_xray_monster_mat = ShaderMaterial.new()
	_xray_monster_mat.shader = sh
	_xray_monster_mat.set_shader_parameter("silhouette_color", Color(1.0, 0.22, 0.18, 0.54))
	_xray_monster_mat.set_shader_parameter("rim_color", Color(1.0, 0.62, 0.24, 0.90))

func _set_player_xray_active(active: bool) -> void:
	if _xray_player_active == active:
		return
	_xray_player_active = active
	_refresh_player_xray_overlay()

func _refresh_player_xray_overlay() -> void:
	var ov: Material = _xray_player_mat if _xray_player_active else null
	var model_root := get_node_or_null("Model")
	if is_instance_valid(model_root):
		_apply_xray_overlay_recursive(model_root, ov, true)
	if is_instance_valid(beast_mount_root):
		_apply_xray_overlay_recursive(beast_mount_root, ov, false)

func _is_xray_excluded_node(node: Node, skip_bone_attachments: bool) -> bool:
	if not is_instance_valid(node):
		return true
	if node == realm_aura_3d or node == equipped_weapon_node or node == cloud_mount:
		return true
	if node.has_meta("phap_tuong_root") or node.has_meta("phap_tuong_mesh") or node.has_meta("enhance_glow_shell"):
		return true
	if node.is_in_group("aura") or node is GPUParticles3D or node is CPUParticles3D:
		return true
	if skip_bone_attachments and node is BoneAttachment3D:
		return true
	var nm := node.name
	if nm.begins_with("PhapTuong") or nm.begins_with("MountAura") or nm.begins_with("Aura") or nm.begins_with("Weapon") or nm.begins_with("HoofCloud") or nm.begins_with("RealmAura"):
		return true
	return false

func _apply_xray_overlay_recursive(node: Node, ov: Material, skip_bone_attachments: bool = true) -> void:
	if _is_xray_excluded_node(node, skip_bone_attachments):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh is QuadMesh or mi.mesh is PlaneMesh:
			return
		if ov != null:
			if not mi.has_meta("_xray_applied"):
				mi.set_meta("_xray_prev_overlay", mi.material_overlay)
				mi.set_meta("_xray_applied", true)
			mi.material_overlay = ov
		elif mi.has_meta("_xray_applied"):
			var prev_ov = mi.get_meta("_xray_prev_overlay", null)
			mi.material_overlay = prev_ov if (prev_ov is Material) else null
			mi.remove_meta("_xray_applied")
			mi.remove_meta("_xray_prev_overlay")
	for c in node.get_children():
		_apply_xray_overlay_recursive(c, ov, skip_bone_attachments)

func _update_camera_occlusion_xray(delta: float) -> void:
	_xray_poll_timer -= delta
	if _xray_poll_timer > 0.0:
		return
	_xray_poll_timer = 0.12 if (OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")) else 0.08
	var vp := get_viewport()
	if vp == null:
		return
	var cam := vp.get_camera_3d()
	var w3d := get_world_3d()
	if not is_instance_valid(cam) or w3d == null:
		_set_player_xray_active(false)
		return
	var space := w3d.direct_space_state
	if space == null:
		return
	_ensure_xray_materials()
	if _xray_player_mat == null:
		return

	var cam_pos: Vector3 = cam.global_position
	var my_target: Vector3 = global_position + Vector3(0.0, 1.05, 0.0)
	var exclude_rids: Array[RID] = [get_rid()]
	var q := PhysicsRayQueryParameters3D.create(cam_pos, my_target, 1, exclude_rids)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	var self_occluded: bool = not hit.is_empty() and (hit["position"] as Vector3).distance_squared_to(my_target) > 0.45
	_set_player_xray_active(self_occluded)

	# Kiểm tra nhanh các quái gần người chơi (< 18m, tối đa 10 con gần nhất) xem có bị mái nhà / đồi núi che không
	var still_occluded: Dictionary = {}
	var tree := get_tree()
	if tree:
		var checked: int = 0
		var max_chk: int = 6 if (OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")) else 12
		for m in tree.get_nodes_in_group("monster"):
			if checked >= max_chk:
				break
			if not is_instance_valid(m) or not (m is Node3D):
				continue
			if not m.visible or int(m.get("current_hp")) <= 0:
				continue
			var m3 := m as Node3D
			if m3.global_position.distance_squared_to(global_position) > 324.0: # 18m
				continue
			checked += 1
			var mt: Vector3 = m3.global_position + Vector3(0.0, 0.95, 0.0)
			var m_excl: Array[RID] = [get_rid()]
			if m is CollisionObject3D:
				m_excl.append((m as CollisionObject3D).get_rid())
			var mq := PhysicsRayQueryParameters3D.create(cam_pos, mt, 1, m_excl)
			mq.collide_with_areas = false
			var mhit := space.intersect_ray(mq)
			if not mhit.is_empty() and (mhit["position"] as Vector3).distance_squared_to(mt) > 0.55:
				var mid: int = m.get_instance_id()
				still_occluded[mid] = m
				if not _xray_occluded_mobs.has(mid) and m.has_method("set_xray_occluded"):
					m.call("set_xray_occluded", true, _xray_monster_mat)
	for old_id in _xray_occluded_mobs.keys():
		if not still_occluded.has(old_id):
			var old_m = _xray_occluded_mobs[old_id]
			if is_instance_valid(old_m) and old_m.has_method("set_xray_occluded"):
				old_m.call("set_xray_occluded", false, null)
	_xray_occluded_mobs = still_occluded

func _physics_process(delta: float):
	if Engine.is_editor_hint():
		return
	if bool(Global.get_meta("network_disconnected_lock", false)):
		velocity = Vector3.ZERO
		return

	_tick_crit_pill_and_weakness(delta)
	_process_active_buffs(delta)
	_update_target_ring_3d(delta)
	if current_state != State.DEAD:
		_tick_auto_potion(delta)
	_update_nav_arrow_3d(delta)
	_tick_companion_pet(delta)
	_update_camera_occlusion_xray(delta)

	if cd_attack_timer > 0.0: cd_attack_timer = max(0.0, cd_attack_timer - delta)
	if cd_skill1_timer > 0.0: cd_skill1_timer = max(0.0, cd_skill1_timer - delta)
	if cd_skill2_timer > 0.0: cd_skill2_timer = max(0.0, cd_skill2_timer - delta)
	if cd_skill3_timer > 0.0: cd_skill3_timer = max(0.0, cd_skill3_timer - delta)
	if cd_skill4_timer > 0.0: cd_skill4_timer = max(0.0, cd_skill4_timer - delta)
	if cd_dodge_timer > 0.0: cd_dodge_timer = maxf(0.0, cd_dodge_timer - delta)
	if dodge_iframe_timer > 0.0: dodge_iframe_timer = maxf(0.0, dodge_iframe_timer - delta)
	if global_cast_cd > 0.0: global_cast_cd = maxf(0.0, global_cast_cd - delta)
	if action_lock_timer > 0.0: action_lock_timer = max(0.0, action_lock_timer - delta)
	if _jump_retrigger_timer > 0.0: _jump_retrigger_timer = maxf(0.0, _jump_retrigger_timer - delta)
	if _buffered_action_timer > 0.0:
		_buffered_action_timer = maxf(0.0, _buffered_action_timer - delta)
		if _buffered_action_timer <= 0.0:
			_buffered_action_slot = -1
	if is_busy and current_state in [State.ATTACK, State.SPELL, State.HURT, State.MINE, State.GATHER]:
		_busy_watchdog_timer -= delta
		if _busy_watchdog_timer <= 0.0:
			is_busy = false
			action_lock_timer = 0.0
			_set_mining_tool_active(false)
			if anim_player:
				anim_player.speed_scale = 1.0
			if not is_flying and not is_meditating and current_state != State.DEAD:
				current_state = State.IDLE
				if is_mounted_beast:
					_play_beast_mount_anim("idle")
					_play_rider_seat_anim()
				else:
					_play_anim("idle", 0.1)

	var eff_move_spd: float = move_speed * (get_total_move_speed() / maxf(1.0, BASE_NORMAL_SPEED))
	var eff_fly_spd: float = fly_speed * (get_total_fly_speed() / maxf(1.0, FLY_SPEED))
	if slow_timer > 0.0:
		var eff_slow: float = clampf(slow_mult, 0.40, 1.0)
		eff_move_spd *= eff_slow
		eff_fly_spd *= eff_slow
	if is_mounted_beast and not beast_mount_cfg.is_empty():
		var lv_bonus: float = Global.get_mount_speed_bonus(active_mount_id)
		eff_move_spd *= float(beast_mount_cfg.get("ground_speed_mult", 1.45)) * lv_bonus
		eff_fly_spd *= float(beast_mount_cfg.get("fly_speed_mult", 1.35)) * lv_bonus
		_update_beast_mount_rider_pose()

	if is_flying:
		# Nếu đang bật Auto-Battle mà nhân vật đang bay -> tự hạ cánh để chiến đấu ngay thay vì đứng yên trên không!
		if auto_battle_enabled:
			toggle_flight()
			return
		jumps_used = 0
		coyote_timer = 0.0
		jump_buffer_timer = 0.0
		_is_falling_airborne = false
		_fall_peak_y = global_position.y
		# Chỉ tiêu hao Linh Lực (5 MP/s) khi bay bằng Khí Linh; bay bằng Thần Thú Cưỡi MIỄN PHÍ 0 MP!
		if not is_mounted_beast:
			fly_mp_drain_timer += delta
			if fly_mp_drain_timer >= 1.0:
				fly_mp_drain_timer -= 1.0
				var fly_cost: int = FLY_MP_COST_PER_SEC
				var sect = get_node_or_null("/root/SectManager")
				if sect and sect.has_method("get_passive_value"):
					fly_cost = maxi(1, int(round(float(fly_cost) * (1.0 - float(sect.get_passive_value("mp_save"))))))
				current_mp = maxi(0, current_mp - fly_cost)
				update_player_overhead_ui()
				save_data_to_global()
				if current_mp <= 0:
					_fall_peak_y = global_position.y
					_is_falling_airborne = true
					_fall_immune_grace = 0.0
					show_floating_text(global_position, "⚡ Cạn linh lực — rơi tự do khỏi Khí Linh!", Color(1.0, 0.45, 0.25))
					toggle_flight()
					return
		else:
			fly_mp_drain_timer = 0.0

		var vert_speed: float = 0.0
		if not _is_text_input_focused():
			if Input.is_physical_key_pressed(KEY_SPACE):
				vert_speed += 7.0
			var shift_down: bool = Input.is_physical_key_pressed(KEY_SHIFT)
			if shift_down:
				_shift_consumed_in_flight = true
			else:
				_shift_consumed_in_flight = false
			if shift_down or Input.is_physical_key_pressed(KEY_CTRL):
				vert_speed -= 7.0
		if absf(mobile_fly_vertical) > 0.01:
			vert_speed += mobile_fly_vertical * 7.5
		velocity.y = vert_speed

		var fly_vec = _get_input_move_vector()
		if fly_vec != Vector3.ZERO:
			fly_vec = fly_vec.normalized()
			velocity.x = fly_vec.x * eff_fly_spd
			velocity.z = fly_vec.z * eff_fly_spd
			var target_angle = atan2(fly_vec.x, fly_vec.z)
			var angle_diff = wrapf(target_angle - rotation.y, -PI, PI)
			rotation.y = lerp_angle(rotation.y, target_angle, rotation_speed * delta)
			if is_mounted_beast and is_instance_valid(beast_mount_root):
				beast_mount_root.rotation.z = lerp_angle(beast_mount_root.rotation.z, clampf(-angle_diff * 0.35, -0.26, 0.26), delta * 6.0)
			elif cloud_mount:
				cloud_mount.set_motion_tilt(angle_diff)
		else:
			velocity.x = move_toward(velocity.x, 0, eff_fly_spd * delta * 5.0)
			velocity.z = move_toward(velocity.z, 0, eff_fly_spd * delta * 5.0)
			if is_mounted_beast and is_instance_valid(beast_mount_root):
				beast_mount_root.rotation.z = lerp_angle(beast_mount_root.rotation.z, 0.0, delta * 6.0)
			elif cloud_mount:
				cloud_mount.set_motion_tilt(0.0)

		if is_mounted_beast:
			_play_beast_mount_anim("fly")
		move_and_slide()
		_sync_network_transform(delta)
		return

	var on_floor_now: bool = is_on_floor()
	if _flight_dodge_guard_timer > 0.0:
		_flight_dodge_guard_timer = maxf(0.0, _flight_dodge_guard_timer - delta)
	if _shift_consumed_in_flight and not Input.is_physical_key_pressed(KEY_SHIFT):
		_shift_consumed_in_flight = false
	if _void_rescue_cd > 0.0:
		_void_rescue_cd = maxf(0.0, _void_rescue_cd - delta)
	if _fall_immune_grace > 0.0:
		_fall_immune_grace = maxf(0.0, _fall_immune_grace - delta)
	if on_floor_now:
		if _is_falling_airborne:
			_is_falling_airborne = false
			var riding_flying_beast: bool = is_mounted_beast and bool(beast_mount_cfg.get("can_fly", false))
			if _fall_immune_grace <= 0.0 and current_state != State.DEAD and not riding_flying_beast:
				var fall_h: float = _fall_peak_y - global_position.y
				if fall_h > FALL_DAMAGE_SAFE_HEIGHT:
					apply_fall_damage(fall_h)
		_fall_peak_y = global_position.y
		if global_position.y > -8.0:
			_last_safe_ground_pos = global_position
		coyote_timer = 0.14
		jumps_used = 0
		if velocity.y < 0.0:
			velocity.y = 0.0
		if current_state == State.JUMP and not is_busy:
			if anim_player:
				anim_player.speed_scale = 1.0
			var mv_land := _get_input_move_vector()
			if is_mounted_beast:
				current_state = State.RUN if mv_land != Vector3.ZERO else State.IDLE
				_play_beast_mount_anim("run" if mv_land != Vector3.ZERO else "idle")
				_play_rider_seat_anim()
			elif mv_land != Vector3.ZERO:
				_change_state(State.RUN, "run")
			else:
				_change_state(State.IDLE, "idle")
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)
		velocity.y = maxf(velocity.y - jump_gravity * delta, -28.0)
		if current_state != State.DEAD:
			if not _is_falling_airborne:
				_is_falling_airborne = true
				_fall_peak_y = global_position.y
			elif global_position.y > _fall_peak_y:
				_fall_peak_y = global_position.y
		# Cứu hộ rơi khỏi mép đảo / xuyên bản đồ: tự đưa người chơi về vị trí đứng an toàn gần nhất
		if not is_flying and global_position.y < -16.0 and _void_rescue_cd <= 0.0:
			_void_rescue_cd = 1.0
			_is_falling_airborne = false
			_fall_immune_grace = 0.8
			var safe_p: Vector3 = _last_safe_ground_pos if _last_safe_ground_pos.length_squared() > 0.01 else Vector3(0.0, 2.0, 0.0)
			global_position = safe_p + Vector3(0.0, 0.85, 0.0)
			velocity = Vector3.ZERO
			jumps_used = 0
			show_floating_text(global_position + Vector3(0.0, 2.2, 0.0), "⚠ Rơi khỏi rìa đảo — đã đưa về bờ an toàn!", Color(1.0, 0.82, 0.30))
			return
		# Nếu bước hụt khỏi mỏm đá/vách cao khi đang đi/đứng -> giữ dáng trên không & vẫn cho phép nhảy thêm 1 nhịp
		if coyote_timer <= 0.0 and velocity.y < -2.2 and not is_busy and current_state in [State.IDLE, State.RUN]:
			jumps_used = maxi(jumps_used, 1)
			current_state = State.JUMP
			if anim_player:
				anim_player.speed_scale = 1.0
			_play_anim("jump", 0.12)
			if anim_player and anim_player.is_playing():
				anim_player.seek(0.45, true)

	if jump_buffer_timer > 0.0:
		jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
		if on_floor_now or coyote_timer > 0.0:
			if perform_jump():
				jump_buffer_timer = 0.0
				on_floor_now = false

	if _auto_meditate_hit_cd > 0.0:
		_auto_meditate_hit_cd = maxf(0.0, _auto_meditate_hit_cd - delta)

	if current_state == State.MEDITATE:
		is_meditating = true
		velocity.x = move_toward(velocity.x, 0, eff_move_spd * delta * 5.0)
		velocity.z = move_toward(velocity.z, 0, eff_move_spd * delta * 5.0)
		cong_phap_timer += delta
		if cong_phap_timer >= 1.0:
			cong_phap_timer = 0.0
			_apply_meditation_tick()
			if auto_battle_enabled and _auto_meditate_recovering:
				var hp_r: float = float(current_hp) / maxf(1.0, float(MAX_HP))
				var mp_r: float = float(current_mp) / maxf(1.0, float(MAX_MP))
				if hp_r >= 0.85 and (mp_r >= 0.85 or is_mp_recovery_blocked()):
					_auto_meditate_recovering = false
					stop_meditation(true)
					show_floating_text(global_position, "⚔ Hồi phục ổn định — Tiếp tục Auto đánh!", Color(0.35, 1.0, 0.65))
		floor_snap_length = 0.25
		move_and_slide()
		_handle_interrupt_input()
		_sync_network_transform(delta)
		return
	elif current_state == State.DEAD:
		velocity.x = move_toward(velocity.x, 0, eff_move_spd * delta * 5.0)
		velocity.z = move_toward(velocity.z, 0, eff_move_spd * delta * 5.0)
		floor_snap_length = 0.25
		move_and_slide()
		_sync_network_transform(delta)
		return
	elif stun_timer > 0.0:
		velocity.x = move_toward(velocity.x, 0, eff_move_spd * delta * 10.0)
		velocity.z = move_toward(velocity.z, 0, eff_move_spd * delta * 10.0)
		floor_snap_length = 0.25
		move_and_slide()
		_sync_network_transform(delta)
		return

	if _dodge_active_timer > 0.0:
		_dodge_active_timer = maxf(0.0, _dodge_active_timer - delta)
		var d_ratio: float = clampf(_dodge_active_timer / maxf(0.01, DODGE_DURATION), 0.0, 1.0)
		var d_spd: float = eff_move_spd * DODGE_SPEED_MULT * lerpf(0.55, 1.15, d_ratio)
		velocity.x = _dodge_dir.x * d_spd
		velocity.z = _dodge_dir.z * d_spd
		floor_snap_length = 0.0 if velocity.y > 0.1 else 0.25
		move_and_slide()
		_sync_network_transform(delta)
		return

	if _buffered_action_slot >= 0 and _buffered_action_timer > 0.0 and not is_meditating and current_state != State.DEAD:
		var b_slot: int = _buffered_action_slot
		var slot_ready: bool = false
		if b_slot == 0:
			slot_ready = (cd_attack_timer <= 0.0 and global_cast_cd <= 0.15)
		elif global_cast_cd <= 0.0:
			var cd_arr: Array[float] = [cd_attack_timer, cd_skill1_timer, cd_skill2_timer, cd_skill3_timer, cd_skill4_timer]
			slot_ready = (b_slot <= 4 and cd_arr[b_slot] <= 0.0)
		if slot_ready:
			_buffered_action_slot = -1
			_buffered_action_timer = 0.0
			cast_skill(b_slot)

	var move_vec = _get_input_move_vector()
	if move_vec != Vector3.ZERO:
		if auto_path_active:
			stop_auto_path()
	else:
		if auto_path_active:
			move_vec = _compute_auto_path_move()
		elif auto_battle_enabled:
			move_vec = _compute_auto_battle_move_and_cast(delta)
	# Cho phép ngắt phần đuôi hoạt ảnh đánh/kỹ năng để di chuyển mượt sau 0.25s vung chiêu
	if move_vec != Vector3.ZERO and is_busy and action_lock_timer <= 0.0 and current_state in [State.ATTACK, State.SPELL, State.HURT]:
		is_busy = false
		if anim_player:
			anim_player.speed_scale = 1.0

	if move_vec != Vector3.ZERO and not is_busy:
		move_vec = move_vec.normalized()
		velocity.x = move_vec.x * eff_move_spd
		velocity.z = move_vec.z * eff_move_spd

		var target_angle = atan2(move_vec.x, move_vec.z)
		rotation.y = lerp_angle(rotation.y, target_angle, rotation_speed * delta)

		if on_floor_now and current_state != State.JUMP:
			if is_mounted_beast:
				current_state = State.RUN
				if not (_beast_cur_anim in ["attack", "skill"]):
					_play_beast_mount_anim("run")
				_play_rider_seat_anim()
			else:
				_change_state(State.RUN, "run")
	else:
		var decel_mult: float = 8.0 if on_floor_now else 4.0
		velocity.x = move_toward(velocity.x, 0, eff_move_spd * delta * decel_mult)
		velocity.z = move_toward(velocity.z, 0, eff_move_spd * delta * decel_mult)
		if not is_busy and current_state != State.MEDITATE and on_floor_now and current_state != State.JUMP:
			if is_mounted_beast:
				current_state = State.IDLE
				if not (_beast_cur_anim in ["attack", "skill"]):
					_play_beast_mount_anim("idle")
				_play_rider_seat_anim()
			else:
				_change_state(State.IDLE, "idle")

	floor_snap_length = 0.0 if velocity.y > 0.1 else 0.25
	move_and_slide()
	_sync_network_transform(delta)

func _get_input_move_vector() -> Vector3:
	if _is_chat_typing():
		return Vector3.ZERO
	var cam_fwd := Vector3(0.0, 0.0, 1.0)
	var cam_right := Vector3(-1.0, 0.0, 0.0)
	var vp := get_viewport()
	if vp:
		var cam := vp.get_camera_3d()
		if is_instance_valid(cam):
			var f := Vector3(-cam.global_basis.z.x, 0.0, -cam.global_basis.z.z)
			var r := Vector3(cam.global_basis.x.x, 0.0, cam.global_basis.x.z)
			if f.length_squared() > 0.0001 and r.length_squared() > 0.0001:
				cam_fwd = f.normalized()
				cam_right = r.normalized()
	if mobile_move_input.length() > 0.1:
		return cam_right * mobile_move_input.x - cam_fwd * mobile_move_input.y
	var move_vec := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		move_vec += cam_fwd
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		move_vec -= cam_fwd
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		move_vec += cam_right
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		move_vec -= cam_right
	return move_vec

func _process_active_buffs(delta: float) -> void:
	if buff_def_timer > 0.0:
		buff_def_timer -= delta
		if buff_def_timer <= 0.0: buff_def_mult = 1.0
	if buff_atk_timer > 0.0:
		buff_atk_timer -= delta
		if buff_atk_timer <= 0.0: buff_atk_mult = 1.0
	if buff_atk_spd_timer > 0.0:
		buff_atk_spd_timer -= delta
		if buff_atk_spd_timer <= 0.0: buff_atk_spd_bonus = 0.0
	if shield_timer > 0.0:
		shield_timer -= delta
		if shield_timer <= 0.0:
			shield_hp = 0
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
	if _cc_immune_timer > 0.0:
		_cc_immune_timer = maxf(0.0, _cc_immune_timer - delta)
	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - delta)
		if slow_timer <= 0.0:
			slow_mult = 1.0
	if burn_timer > 0.0:
		burn_timer = maxf(0.0, burn_timer - delta)
		burn_tick_accum += delta
		if burn_tick_accum >= 1.0:
			burn_tick_accum -= 1.0
			if current_state != State.DEAD and burn_dmg_per_sec > 0:
				var b_atk: Node = (_burn_attacker_ref.get_ref() as Node) if _burn_attacker_ref else null
				take_damage(burn_dmg_per_sec, b_atk, _burn_force_duel, 0.25)
		if burn_timer <= 0.0:
			burn_dmg_per_sec = 0
			burn_tick_accum = 0.0
			_burn_attacker_ref = null
			_burn_force_duel = false

func _apply_meditation_tick() -> void:
	var cp_hp: int = maxi(int(_get_suppressed_gear_stat(active_cong_phap, "hp_regen", 0)), int(_get_suppressed_gear_stat(active_cong_phap, "hp_reg", 0)))
	var cp_mp: int = maxi(int(_get_suppressed_gear_stat(active_cong_phap, "mp_regen", 0)), int(_get_suppressed_gear_stat(active_cong_phap, "mp_reg", 0)))
	var cp_exp: int = maxi(int(_get_suppressed_gear_stat(active_cong_phap, "exp_regen", 0)), int(_get_suppressed_gear_stat(active_cong_phap, "exp_reg", 0)))

	var hp_gain: int = max(1, int(round(MAX_HP * MEDITATE_HP_PCT))) + cp_hp
	var mp_gain: int = max(1, int(round(MAX_MP * MEDITATE_MP_PCT))) + cp_mp
	# Tu Vi tọa thiền kết hợp nền cảnh giới (~0.055%/s) + Công Pháp đang trang bị nhân theo cảnh giới
	# để Tọa Thiền vẫn có ý nghĩa từ Luyện Khí đến Thánh Nhân nhưng đánh quái/Boss luôn nhanh hơn 3-5 lần!
	var realm_med_base: int = maxi(1, int(round(float(max_exp) * 0.00055)))
	var cp_scaled_exp: int = int(round(float(maxi(1, cp_exp)) * (1.0 + float(realm_index) * 0.65)))
	var exp_gain: int = (realm_med_base + cp_scaled_exp) if cp_exp > 0 else maxi(1, int(round(float(realm_med_base) * 0.45)))

	# Tụ Linh Tiên Trận Cộng Đồng: CHỈ kích hoạt tại Quảng Trường Tiên Thành (map_tien_thanh.tscn)
	var cur_sc := get_tree().current_scene
	var in_central_city: bool = cur_sc != null and cur_sc.scene_file_path.ends_with("map_tien_thanh.tscn") and Vector2(global_position.x, global_position.z).length() <= 28.0
	var city_tag: String = ""
	if in_central_city:
		hp_gain *= 2
		mp_gain *= 2
		exp_gain *= 2
		city_tag = " [Tụ Linh Tiên Thành x2]"

	heal_hp(hp_gain, true)
	add_exp(exp_gain)
	if is_mp_recovery_blocked():
		show_floating_text(global_position, "+%d HP, +%d Tu Vi%s (Cấm hồi MP)" % [hp_gain, exp_gain, city_tag], Color(0.95, 0.75, 0.35))
	else:
		heal_mp(mp_gain)
		show_floating_text(global_position, "+%d HP, +%d MP, +%d Tu Vi%s" % [hp_gain, mp_gain, exp_gain, city_tag], Color(0.35, 1.0, 0.65) if not in_central_city else Color(1.0, 0.90, 0.35))

const CLASS_LIST: Array[String] = [
	"Kiếm Tu (Nam)", "Kiếm Tu (Nữ)", "Thể Tu (Nam)", "Pháp Tu (Nữ)",
	"Đan Tu (Nam)", "Đan Tu (Nữ)", "Khí Tu (Nam)", "Trận Tu (Nam)"
]

func cycle_character_class():
	var idx = CLASS_LIST.find(character_class)
	idx = (idx + 1) % CLASS_LIST.size()
	character_class = CLASS_LIST[idx]
	show_floating_text(global_position, "Đổi Môn Phái: " + character_class, Color(1.0, 0.88, 0.35))

func cycle_outfit_dye() -> void:
	outfit_dye_index = (outfit_dye_index + 1) % OutfitDye3D.OUTFIT_PRESETS.size()
	Global.outfit_dye_index = outfit_dye_index
	_sync_network_appearance()
	var preset := OutfitDye3D.get_preset(outfit_dye_index)
	GameSFX.play("equip", -5.0)
	show_floating_text(global_position, "🎨 Y Phục: %s" % str(preset["name"]), preset["main"] if bool(preset["enabled"]) else Color(0.95, 0.95, 0.95))

func _apply_outfit_dye() -> void:
	var model_root := get_node_or_null("Model")
	if not is_instance_valid(model_root):
		return
	var fallback_path: String = CHARACTER_MODELS.get(character_class, "res://assets_3d/nam.glb")
	var active_path: String = str(model_root.get_meta("_active_model_path", model_root.scene_file_path))
	if active_path.is_empty():
		active_path = fallback_path
	# Áp dụng Gói Đa Sắc (Chroma) chuẩn RGB Mask 1024x1024 lên MỌI bộ trang phục (cả nam/nu.glb lẫn 4 bộ Hóa Thân Giáp 3/3!)
	OutfitDye3D.apply_outfit_dye(model_root, active_path, outfit_dye_index, equipped_weapon_node)
	_update_outfit_enhance_glow()
	if is_instance_valid(realm_aura_3d) and realm_aura_3d.has_method("sync_outfit_accent"):
		var preset := OutfitDye3D.get_preset(outfit_dye_index)
		realm_aura_3d.sync_outfit_accent(preset["main"], bool(preset.get("enabled", false)))
	# Đồng bộ ngay màu nhuộm & ngoại trang (gồm cả 10 bộ Thời Trang + Phi Phong 3D) cho các người chơi khác!
	_sync_network_appearance()

func set_class(new_class: String) -> void:
	if new_class in ALL_CLASSES:
		selected_class = new_class
		if Global.outfit_dye_index < 0:
			outfit_dye_index = OutfitDye3D.get_class_default_dye(new_class)
		_sync_character_model_from_class(new_class)
		recalculate_stats()
		save_data_to_global()
		_sync_network_appearance()
		show_floating_text(global_position, "Chuyển hệ: " + selected_class, Color(1.0, 0.88, 0.35))

func toggle_test_unlock_skills() -> void:
	test_unlock_all_skills = not test_unlock_all_skills
	GameSFX.play("rune", -4.0)
	if test_unlock_all_skills:
		show_floating_text(global_position, "🔓 Chế Độ Test: ĐÃ MỞ KHÓA FULL 4 CHIÊU!", Color(0.35, 1.0, 0.65))
	else:
		show_floating_text(global_position, "🔒 Chế Độ Tu Luyện: Mở khóa kỹ năng chuẩn theo Cảnh Giới!", Color(1.0, 0.85, 0.3))

func debug_cycle_realm(step: int = 1) -> void:
	var n: int = REALMS.size()
	realm_index = (realm_index + step + n) % n
	sub_layer = 1
	current_exp = 0
	is_ready_for_tribulation = false
	max_exp = get_required_exp_for_level(realm_index, sub_layer)
	update_canh_gioi_name()
	recalculate_stats()
	current_hp = MAX_HP
	current_mp = MAX_MP
	save_data_to_global()
	var style := RealmAura3D.get_realm_style(get_effective_realm_index())
	if get_parent():
		SkillVFX3D.spawn_explosion(get_parent(), global_position, style["primary"], 3.0)
	GameSFX.play("rune", -3.5)
	show_floating_text(global_position, "✦ Cảnh Giới: %s [%d/%d]" % [CANH_GIOI, realm_index + 1, n], style["primary"])

func _update_realm_visuals() -> void:
	if Engine.is_editor_hint():
		return
	if not is_instance_valid(realm_aura_3d):
		realm_aura_3d = get_node_or_null("RealmAura3D") as RealmAura3D
	if not is_instance_valid(realm_aura_3d):
		realm_aura_3d = RealmAura3D.new()
		realm_aura_3d.name = "RealmAura3D"
		add_child(realm_aura_3d)
	var eff_idx: int = get_effective_realm_index()
	var model_root := get_node_or_null("Model")
	var preset := OutfitDye3D.get_preset(outfit_dye_index)
	realm_aura_3d.sync_outfit_accent(preset["main"], bool(preset.get("enabled", false)))
	realm_aura_3d.apply_realm(eff_idx, model_root, equipped_weapon_node)
	if is_instance_valid(cloud_mount) and cloud_mount.has_method("set_realm_color"):
		var style := RealmAura3D.get_realm_style(eff_idx)
		cloud_mount.set_realm_color(style["cloud"])
	_sync_network_showcase()

func toggle_ride_sword() -> void:
	toggle_flight()

func toggle_pk_mode() -> void:
	if Global.is_in_safe_zone:
		Global.pk_mode_enabled = false
		show_floating_text(global_position, "🛡 Tiên Thành Hòa Bình — Cấm bật PK đánh nhau!", Color(0.45, 0.95, 0.72))
		return
	var new_state := Global.set_pk_mode(not Global.pk_mode_enabled)
	GameSFX.play("rune", -4.0)
	if new_state:
		show_floating_text(global_position, "⚔ ĐÃ BẬT CHẾ ĐỘ PK TỰ DO TRONG BÍ CẢNH!", Color(1.0, 0.35, 0.25))
	else:
		show_floating_text(global_position, "🛡 Đã tắt chế độ PK (Hòa Bình)", Color(0.55, 0.92, 1.0))

# ==============================================================================
# HỆ THỐNG THÚ CƯỠI 3D (VỊ TRÍ NGỒI TÍNH CHUẨN TỪ LƯNG 3D + BÁM XƯƠNG SỐNG)
# ==============================================================================
func mount_beast(mount_id: String, start_flying: bool = false) -> bool:
	var cfg := BiCanhConfig.get_mount_info(mount_id)
	if cfg.is_empty():
		return false
	if not (mount_id in Global.unlocked_mounts) and not test_unlock_all_skills:
		show_floating_text(global_position, "🔒 Chưa thu phục %s! Hãy săn Boss Vương Thú tại Bí Cảnh %s." % [str(cfg["name"]), str(cfg["tier"])], Color(1.0, 0.55, 0.28))
		return false

	if is_meditating:
		stop_meditation()
	if companion_pet_id == mount_id:
		dismiss_companion_pet()
	if is_mounted_beast:
		dismount_beast(true)

	var path: String = str(cfg.get("model_path", ""))
	if not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if not packed:
		return false

	beast_mount_root = packed.instantiate() as Node3D
	beast_mount_root.name = "BeastMount3D"
	var mt_m: Dictionary = VFXTuningConfig.get_mount_tuning(mount_id)
	var sc_val: float = float(cfg.get("mount_scale", 1.10)) * clampf(float(mt_m.get("mount_scale_mult", 1.0)), 0.5, 2.2)
	beast_mount_root.scale = Vector3.ONE * sc_val
	add_child(beast_mount_root)

	beast_mount_skel = _find_skeleton(beast_mount_root)
	beast_mount_anim = _find_animation_player(beast_mount_root)
	if not beast_mount_anim:
		beast_mount_anim = AnimationPlayer.new()
		beast_mount_anim.name = "BeastMountAnimPlayer"
		beast_mount_root.add_child(beast_mount_anim)
	beast_mount_anim.root_node = NodePath("..")
	if not beast_mount_anim.animation_finished.is_connected(_on_beast_mount_anim_finished):
		beast_mount_anim.animation_finished.connect(_on_beast_mount_anim_finished)

	_mount_hoof_clouds.clear()
	if beast_mount_skel:
		beast_mount_rig = BeastAnimations3D.install_beast_animations(beast_mount_anim, beast_mount_skel, mount_id)
		if bool(cfg.get("hoof_clouds", false)):
			_mount_hoof_clouds = BeastAnimations3D.attach_hoof_clouds(beast_mount_skel, beast_mount_rig)
			var show_hc: bool = VFXTuningConfig.get_bool("enable_mount_aura") and bool(mt_m.get("aura_enabled", true)) and bool(mt_m.get("show_hoof_clouds", true))
			for hc in _mount_hoof_clouds:
				if is_instance_valid(hc):
					hc.visible = show_hc

	# Gắn hiệu ứng ánh sáng linh khí & vòng pháp trận đặc trưng bao quanh Thú Cưỡi!
	var mount_aura_script: Script = load("res://player/mount_aura_3d.gd")
	var mount_aura: Node3D = mount_aura_script.call("attach_to_mount", beast_mount_root, mount_id, cfg) if mount_aura_script else null

	# Tính toán vị trí ngồi cưỡi chuẩn thực tế từ chiều cao Hips nhân vật & đỉnh lưng thú!
	var char_hips_y: float = 0.99
	var char_model := get_node_or_null("Model") as Node3D
	if is_instance_valid(char_model):
		var p_skel := _find_skeleton(char_model)
		if p_skel:
			var h_idx := p_skel.find_bone("mixamorig_Hips")
			if h_idx >= 0:
				char_hips_y = p_skel.get_bone_global_rest(h_idx).origin.y

	var back_top_y: float = float(cfg.get("back_top_y", 1.48)) * sc_val
	var seat_z: float = float(cfg.get("seat_z", 0.35)) * sc_val
	_mount_base_saddle_pos = Vector3(0.0, back_top_y - char_hips_y * 0.89, seat_z)

	# Chọn xương cột sống gần điểm yên nhất để nhân vật nhấp nhô tự nhiên theo từng bước chạy/nhảy/bay!
	_mount_spine_bone_idx = -1
	_mount_spine_rest_pos = Vector3.ZERO
	if beast_mount_skel:
		var best_dz: float = 999.0
		var raw_seat_z: float = float(cfg.get("seat_z", 0.35))
		var cand_bones: Array = []
		cand_bones.append_array(beast_mount_rig.get("spine", []))
		if beast_mount_rig.has("pelvis"):
			cand_bones.append(beast_mount_rig["pelvis"])
		for bn in cand_bones:
			var bi := beast_mount_skel.find_bone(str(bn))
			if bi >= 0:
				var gp := beast_mount_skel.get_bone_global_rest(bi).origin
				var dz := absf(gp.z - raw_seat_z)
				if dz < best_dz:
					best_dz = dz
					_mount_spine_bone_idx = bi
					_mount_spine_rest_pos = gp

	var prev_max_hp: int = MAX_HP
	var prev_max_mp: int = MAX_MP
	is_mounted_beast = true
	active_mount_id = mount_id
	beast_mount_cfg = cfg
	Global.active_mount_id = mount_id
	_beast_cur_anim = ""
	if cloud_mount:
		cloud_mount.is_flying = false

	# Cập nhật ngay chỉ số cơ bản cộng thêm từ Thú Cưỡi!
	recalculate_stats()
	current_hp = mini(MAX_HP, current_hp + maxi(0, MAX_HP - prev_max_hp))
	current_mp = mini(MAX_MP, current_mp + maxi(0, MAX_MP - prev_max_mp))
	update_player_overhead_ui()
	var m_lv: int = int(Global.mount_upgrade_levels.get(mount_id, 1))
	var m_bonus := BiCanhConfig.get_mount_stat_bonuses(mount_id, m_lv, Global.active_realm_suppression)
	var stat_tag := "(+%d HP · +%d MP · +%d ATK · +%d DEF)" % [
		int(m_bonus.get("hp", 0)), int(m_bonus.get("mp", 0)),
		int(m_bonus.get("atk", 0)), int(m_bonus.get("def", 0))
	]

	_set_overhead_mount_offset(0.75)
	_update_beast_mount_rider_pose()
	if is_instance_valid(realm_aura_3d):
		realm_aura_3d.call("_sync_phap_tuong_transform", 0.0)
	_play_rider_seat_anim(true)

	var can_fly_mount: bool = bool(cfg.get("can_fly", false))
	if start_flying and can_fly_mount:
		is_flying = true
		current_state = State.FLY
		_play_beast_mount_anim("fly")
		_set_mount_hoof_clouds_scale(1.35)
		if is_instance_valid(mount_aura):
			mount_aura.set_flight_boost(true)
		show_floating_text(global_position, "🐉 Ngự %s %s" % [str(cfg["name"]), stat_tag], Color(1.0, 0.88, 0.32))
	else:
		is_flying = false
		current_state = State.IDLE
		_play_beast_mount_anim("idle")
		_set_mount_hoof_clouds_scale(0.82)
		if is_instance_valid(mount_aura):
			mount_aura.set_flight_boost(false)
		show_floating_text(global_position, "🐎 Cưỡi %s %s" % [str(cfg["name"]), stat_tag], Color(0.45, 0.96, 1.0))

	GameSFX.play("rune", -3.0)
	if _xray_player_active:
		_refresh_player_xray_overlay()
	_sync_network_showcase()
	return true

func dismount_beast(silent: bool = false) -> void:
	if not is_mounted_beast:
		return
	is_mounted_beast = false
	_beast_cur_anim = ""
	_mount_hoof_clouds.clear()
	if is_instance_valid(beast_mount_root):
		beast_mount_root.queue_free()
	beast_mount_root = null
	beast_mount_skel = null
	beast_mount_anim = null
	beast_mount_rig = {}
	beast_mount_cfg = {}
	_mount_spine_bone_idx = -1

	var char_model := get_node_or_null("Model") as Node3D
	if is_instance_valid(char_model):
		char_model.position = Vector3.ZERO
		char_model.rotation = Vector3.ZERO
	if is_instance_valid(realm_aura_3d):
		realm_aura_3d.call("_sync_phap_tuong_transform", 0.0)
	_set_overhead_mount_offset(0.0)

	if is_flying:
		is_flying = false
		velocity.y = 0.0
	recalculate_stats()
	_sync_network_showcase()
	if current_state != State.DEAD and current_state != State.MEDITATE:
		current_state = State.IDLE
		_play_anim("idle", 0.15)
	if not silent:
		show_floating_text(global_position, "Đã thu hồi Thú Cưỡi!", Color(0.82, 0.90, 1.0))

func toggle_beast_mount() -> void:
	if current_state == State.DEAD:
		return
	if is_mounted_beast:
		dismount_beast(false)
		return
	var target_id: String = Global.active_mount_id
	if target_id.is_empty():
		if not Global.unlocked_mounts.is_empty():
			target_id = Global.unlocked_mounts[0]
		elif test_unlock_all_skills:
			target_id = "ky_lan"
		else:
			show_floating_text(global_position, "Chưa có Thú Cưỡi! Hãy săn Boss Vương Thú ở 12 Bí Cảnh rồi bấm [M] để chọn thú.", Color(1.0, 0.78, 0.32))
			return
	mount_beast(target_id, false)

func _set_overhead_mount_offset(extra_y: float) -> void:
	_overhead_extra_y = extra_y
	_sync_overhead_vertical_positions()

func _set_mount_hoof_clouds_scale(sc: float) -> void:
	for hc in _mount_hoof_clouds:
		if is_instance_valid(hc):
			hc.scale = Vector3.ONE * sc

func _update_beast_mount_rider_pose() -> void:
	if not is_mounted_beast:
		return
	var char_model := get_node_or_null("Model") as Node3D
	if not is_instance_valid(char_model):
		return
	var mt_live: Dictionary = VFXTuningConfig.get_mount_tuning(active_mount_id)
	var m_sc_mult: float = clampf(float(mt_live.get("mount_scale_mult", 1.0)), 0.5, 2.2)
	var sc_val: float = float(beast_mount_cfg.get("mount_scale", 1.10)) * m_sc_mult
	if is_instance_valid(beast_mount_root):
		beast_mount_root.scale = Vector3.ONE * sc_val
	var bone_delta := Vector3.ZERO
	if is_instance_valid(beast_mount_skel) and _mount_spine_bone_idx >= 0:
		var cur_p := beast_mount_skel.get_bone_global_pose(_mount_spine_bone_idx).origin
		bone_delta = (cur_p - _mount_spine_rest_pos) * sc_val
	var mount_tune_offset := Vector3(
		float(mt_live.get("seat_x", 0.0)),
		VFXTuningConfig.get_float("mount_height_offset") + float(mt_live.get("seat_y", 0.0)),
		VFXTuningConfig.get_float("mount_z_offset") + float(mt_live.get("seat_z", 0.0))
	)
	char_model.position = _mount_base_saddle_pos + bone_delta + mount_tune_offset
	if is_instance_valid(beast_mount_root):
		char_model.rotation.z = beast_mount_root.rotation.z * 0.6

func apply_vfx_tuning_live() -> void:
	var wt: Dictionary = VFXTuningConfig.get_weapon_tuning(character_class)
	if not wt.is_empty():
		var w_sc: float = clampf(float(wt.get("scale", 1.0)), 0.2, 4.0)
		sword_position = Vector3(float(wt.get("pos_x", 0.0)), float(wt.get("pos_y", 0.0)), float(wt.get("pos_z", 0.0)))
		sword_rotation_degrees = Vector3(float(wt.get("rot_x", 0.0)), float(wt.get("rot_y", 0.0)), float(wt.get("rot_z", 0.0)))
		sword_scale = Vector3(w_sc, w_sc, w_sc)
		_update_weapon_transforms()
	_apply_outfit_dye()
	_sync_worn_equipment_visuals()
	_update_weapon_enhance_glow()
	_update_outfit_enhance_glow()
	var pose_mod: Node = find_child("AnimPoseModifier3D", true, false)
	if is_instance_valid(pose_mod) and pose_mod.has_method("apply_now"):
		pose_mod.call("apply_now", 0.0)
	if is_instance_valid(realm_aura_3d) and realm_aura_3d.has_method("apply_tuning_live"):
		realm_aura_3d.call("apply_tuning_live")
	if is_mounted_beast:
		_update_beast_mount_rider_pose()
		var mt_hc: Dictionary = VFXTuningConfig.get_mount_tuning(active_mount_id)
		var show_hc: bool = VFXTuningConfig.get_bool("enable_mount_aura") and bool(mt_hc.get("aura_enabled", true)) and bool(mt_hc.get("show_hoof_clouds", true))
		for hc in _mount_hoof_clouds:
			if is_instance_valid(hc):
				hc.visible = show_hc
		if is_instance_valid(beast_mount_root):
			var ma := beast_mount_root.get_node_or_null("MountAura3D")
			if is_instance_valid(ma) and ma.has_method("setup"):
				ma.call("setup", active_mount_id, beast_mount_cfg)

func _play_beast_mount_anim(anim_name: String, force_restart: bool = false) -> void:
	if not is_instance_valid(beast_mount_anim):
		return
	if _beast_cur_anim == anim_name and not force_restart and beast_mount_anim.is_playing():
		return
	var target := anim_name
	if not beast_mount_anim.has_animation(target):
		target = "run" if target == "fly" else "idle"
	if beast_mount_anim.has_animation(target):
		_beast_cur_anim = target
		if force_restart:
			beast_mount_anim.stop()
		beast_mount_anim.play(target, 0.14)

func _play_rider_seat_anim(instant: bool = false) -> void:
	if not is_mounted_beast:
		return
	var seat_anim := "ride_beast_wide" if bool(beast_mount_cfg.get("wide_legs", false)) else "ride_beast"
	var real_name: String = MESHY_ANIM_NAMES.get(seat_anim, seat_anim)
	if anim_player and (instant or anim_player.current_animation != real_name):
		_play_anim(seat_anim, 0.0 if instant else 0.12, instant)

func _on_beast_mount_anim_finished(anim_name: StringName) -> void:
	if not is_mounted_beast:
		return
	var s := String(anim_name)
	if s in ["attack", "skill", "jump"]:
		_beast_cur_anim = ""
		if is_flying:
			_play_beast_mount_anim("fly")
		else:
			var mv := _get_input_move_vector()
			_play_beast_mount_anim("run" if mv != Vector3.ZERO else "idle")

func toggle_flight() -> void:
	if current_state == State.DEAD:
		return
	if is_busy and current_state != State.FLY:
		return
	if not is_flying and not test_unlock_all_skills and realm_index < 1:
		show_floating_text(global_position, "Cần đạt Trúc Cơ Kỳ để Ngự Khí Phi Hành!", Color(1.0, 0.55, 0.25))
		return
	if is_meditating:
		stop_meditation()

	# Nếu đang cưỡi 1 trong 4 Thần Thú Bay (Kỳ Lân, Ứng Long, Cùng Kỳ, Chu Tước) -> Cất cánh / Hạ cánh MIỄN PHÍ 0 MP!
	if is_mounted_beast and bool(beast_mount_cfg.get("can_fly", false)):
		is_flying = not is_flying
		fly_mp_drain_timer = 0.0
		var m_aura := beast_mount_root.get_node_or_null("MountAura3D") if is_instance_valid(beast_mount_root) else null
		if is_instance_valid(m_aura) and m_aura.has_method("set_flight_boost"):
			m_aura.call("set_flight_boost", is_flying)
		if is_flying:
			current_state = State.FLY
			is_busy = false
			_is_falling_airborne = false
			_play_beast_mount_anim("fly")
			_play_rider_seat_anim()
			_set_mount_hoof_clouds_scale(1.35)
			show_floating_text(global_position, "🐉 %s Đằng Không Phi Hành (0 MP)!" % str(beast_mount_cfg.get("name", "Thần Thú")), Color(1.0, 0.88, 0.32))
		else:
			current_state = State.IDLE
			velocity.y = 0.0
			_play_beast_mount_anim("idle")
			_play_rider_seat_anim()
			_set_mount_hoof_clouds_scale(0.82)
			show_floating_text(global_position, "Hạ cánh về mặt đất!", Color(0.55, 0.92, 1.0))
		_sync_network_showcase()
		return

	# Nếu đang đứng đất & đã chọn sẵn Thần Thú Bay làm thú mặc định -> triệu hồi bay miễn phí 0 MP ngay!
	if is_mounted_beast:
		dismount_beast(true)
	elif not is_flying and not Global.active_mount_id.is_empty():
		var m_cfg := BiCanhConfig.get_mount_info(Global.active_mount_id)
		if bool(m_cfg.get("can_fly", false)) and ((Global.active_mount_id in Global.unlocked_mounts) or test_unlock_all_skills):
			mount_beast(Global.active_mount_id, true)
			return

	# Bay bằng Khí Linh bản mệnh cần đủ Linh Lực tối thiểu 5 MP/s
	if not is_flying and current_mp < FLY_MP_COST_PER_SEC:
		show_floating_text(global_position, "Linh lực không đủ để Ngự Khí bay! (Cần %d MP/s)" % FLY_MP_COST_PER_SEC, Color(0.35, 0.78, 1.0))
		return

	is_flying = not is_flying
	fly_mp_drain_timer = 0.0
	if not cloud_mount:
		cloud_mount = get_node_or_null("CelestialCloudMount")
	if cloud_mount:
		if cloud_mount.has_method("set_weapon_spirit_for_class"):
			cloud_mount.call("set_weapon_spirit_for_class", get_base_class(), RealmAura3D.get_realm_style(realm_index).get("primary", Color(0.45, 0.95, 1.0)))
		cloud_mount.is_flying = is_flying

	if is_flying:
		current_state = State.FLY
		is_busy = false
		_is_falling_airborne = false
		_set_mining_tool_active(false)
		_play_anim("fly_cloud", 0.25)
		_set_overhead_mount_offset(0.32)
		var wb_fly: String = VatPham.get_default_weapon_base_for_class(get_base_class())
		show_floating_text(global_position, "⚔ Ngự %s Phi Hành (-%d MP/s)!" % [wb_fly, FLY_MP_COST_PER_SEC], Color(0.45, 0.95, 1.0))
	else:
		current_state = State.IDLE
		velocity.y = 0.0
		if not is_on_floor():
			_is_falling_airborne = true
			_fall_peak_y = maxf(_fall_peak_y, global_position.y)
			_fall_immune_grace = 0.0
		_play_anim("idle")
		_set_overhead_mount_offset(0.0)
	_sync_network_showcase()

func _input(event: InputEvent):
	if Engine.is_editor_hint() or current_state == State.DEAD or Global.is_screen_locked:
		return
	if event is InputEventKey and not event.pressed and event.keycode == KEY_SHIFT:
		_shift_consumed_in_flight = false
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if Global.is_hotkey_blocked():
			return
		if event.keycode == KEY_J:
			perform_attack()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_1:
			cast_skill_1()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_2:
			cast_skill_2()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_3:
			cast_skill_3()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_4:
			cast_skill_4()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_V:
			toggle_flight()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_G:
			toggle_beast_mount()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_Z:
			toggle_meditation()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F9:
			toggle_pk_mode()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_SPACE:
			if not is_flying:
				perform_jump()
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_SHIFT:
			# Phân tầng Shift: Đang bay -> chỉ hạ độ cao (giữ phím trong _physics_process), Dưới đất -> Lướt Né
			if is_flying:
				_shift_consumed_in_flight = true
				get_viewport().set_input_as_handled()
			elif _flight_dodge_guard_timer <= 0.0 and not _shift_consumed_in_flight:
				perform_dodge()
				get_viewport().set_input_as_handled()
			else:
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_TAB:
			cycle_combat_target()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			if is_instance_valid(current_target):
				clear_target()
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if Global.is_auth_screen_active():
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var hovered = get_viewport().gui_get_hovered_control()
			if hovered != null and hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				return
			var scene := get_tree().current_scene
			var hud = scene.find_child("CombatHUD3D", true, false) if scene else null
			if hud:
				if hud.get("joy_dragging") == true or (hud.has_method("is_point_in_joystick") and hud.call("is_point_in_joystick", event.position)):
					return
			var is_mobile_touch: bool = (event.device == InputEvent.DEVICE_ID_EMULATION) or OS.has_feature("mobile") or OS.has_feature("android")
			var clicked_target: Node3D = _try_select_target_under_mouse(event.position)
			if is_mobile_touch:
				return
			if is_instance_valid(clicked_target):
				# Trong Tiên Thành Hòa Bình: bấm vào người chơi khác chỉ khóa mục tiêu xem thông tin, trừ khi đang Tỷ Thí với họ
				if Global.is_in_safe_zone and not is_in_arena and _is_target_player(clicked_target) and not _is_active_duel_opponent(clicked_target):
					return
			perform_attack()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			var hovered_r = get_viewport().gui_get_hovered_control()
			if hovered_r != null and hovered_r.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				return
			_try_select_target_under_mouse(event.position)

func _handle_interrupt_input():
	if current_state == State.MEDITATE or current_state == State.DEAD:
		if _get_input_move_vector() != Vector3.ZERO:
			stop_meditation()

# ==============================================================================
# ỦY QUYỀN CHỈ SỐ & TRANG BỊ SANG PLAYER_STATS & GLOBAL
# ==============================================================================
func get_required_exp_for_level(r_idx: int, layer: int) -> int:
	var clamped_r := clampi(r_idx, 0, REALM_BASE_EXP.size() - 1)
	var base_e: int = REALM_BASE_EXP[clamped_r]
	var layer_factor: float = pow(1.32, float(clampi(layer, 1, 9) - 1))
	return int(round(base_e * layer_factor))

func get_effective_realm_index() -> int:
	return stats_node.get_effective_realm_index() if stats_node else Global.get_suppressed_realm_index(realm_index)

func get_effective_sub_layer() -> int:
	return stats_node.get_effective_sub_layer() if stats_node else sub_layer

func get_effective_total_realm_steps() -> int:
	return stats_node.get_effective_total_realm_steps() if stats_node else (realm_index * 9) + (sub_layer - 1)

func is_realm_suppressed() -> bool:
	return stats_node.is_realm_suppressed() if stats_node else false

func set_realm_suppression(tier_name: String) -> void:
	if stats_node: stats_node.set_realm_suppression(tier_name)

func apply_temp_crit_pill(crit_chance_add: float, crit_dmg_add: float, duration: float) -> void:
	if stats_node: stats_node.apply_temp_crit_pill(crit_chance_add, crit_dmg_add, duration)

func _tick_crit_pill_and_weakness(delta: float) -> void:
	if stats_node: stats_node.tick_crit_pill_and_weakness(delta)

func is_mp_recovery_blocked() -> bool:
	return stats_node.is_mp_recovery_blocked() if stats_node else false

func get_total_crit_chance() -> float:
	return stats_node.get_total_crit_chance() if stats_node else 0.05

func get_total_crit_multiplier() -> float:
	return stats_node.get_total_crit_multiplier() if stats_node else 1.5

func roll_crit_damage(raw_damage: int) -> Dictionary:
	return stats_node.roll_crit_damage(raw_damage) if stats_node else {"damage": raw_damage, "is_crit": false}

func get_skill_unlock_realm(slot: int) -> int:
	return stats_node.get_skill_unlock_realm(slot) if stats_node else slot - 1

func is_skill_unlocked(slot: int) -> bool:
	if test_unlock_all_skills:
		return true
	return stats_node.is_skill_unlocked(slot) if stats_node else (realm_index >= slot - 1)

func get_skill_evolution_level(slot: int) -> int:
	return stats_node.get_skill_evolution_level(slot) if stats_node else 0

func get_current_skill_name(slot: int) -> String:
	return stats_node.get_current_skill_name(slot) if stats_node else ("Kỹ Năng " + str(slot))

func get_max_perm_pills_for_realm(r_idx: int = -1) -> int:
	return stats_node.get_max_perm_pills_for_realm(r_idx) if stats_node else 3

func get_used_perm_pills_in_current_realm() -> int:
	return stats_node.get_used_perm_pills_in_current_realm() if stats_node else 0

func get_perm_pill_quota_text() -> String:
	return "%d / %d viên (Cảnh giới hiện tại)" % [get_used_perm_pills_in_current_realm(), get_max_perm_pills_for_realm()]

func consume_perm_stat_pill(item_data: Dictionary, pill_mult: float = 1.0) -> bool:
	return stats_node.consume_perm_stat_pill(item_data, pill_mult) if stats_node else false

func recalculate_stats() -> void:
	if stats_node: stats_node.recalculate_stats()
	_update_weapon_enhance_glow()
	_update_outfit_enhance_glow()
	_sync_network_appearance()

func get_total_atk() -> int:
	return stats_node.get_total_atk() if stats_node else BASE_ATK

func get_total_def() -> int:
	return stats_node.get_total_def() if stats_node else BASE_DEF

func get_total_armor_pierce() -> float:
	return stats_node.get_total_armor_pierce() if stats_node else 0.0

func get_total_atk_speed() -> float:
	return stats_node.get_total_atk_speed() if stats_node else BASE_ATK_SPEED

func get_total_move_speed() -> float:
	return stats_node.get_total_move_speed() if stats_node else BASE_NORMAL_SPEED

func get_combat_speed() -> float:
	return stats_node.get_combat_speed() if stats_node else VatPham.calc_realm_base_combat_speed(realm_index, sub_layer)

func get_total_fly_speed() -> float:
	return stats_node.get_total_fly_speed() if stats_node else FLY_SPEED

func _get_suppressed_gear_stat(gear: Dictionary, key: String, default_val: Variant) -> Variant:
	return stats_node._get_suppressed_gear_stat(gear, key, default_val) if stats_node else default_val

func equip_gear(item_data: Dictionary, skip_save: bool = false) -> Dictionary:
	var type = item_data.get("type", "")
	# Kiểm tra giới hạn hệ phái (chỉ áp dụng cho Pháp Bảo; Nón Mão / Y Phục / Phụ Kiện / Giày dùng chung mọi hệ!)
	var cls_chk := VatPham.can_class_equip(item_data, selected_class)
	if not bool(cls_chk.get("ok", true)):
		if has_method("show_floating_text"):
			show_floating_text(global_position + Vector3(0.0, 2.1, 0.0), str(cls_chk.get("reason", "Lệch hệ phái!")), Color(1.0, 0.35, 0.30))
		return item_data.duplicate(true)
	var old_item = {}
	match type:
		"Pháp Bảo":
			if not equipped_phap_bao.is_empty(): old_item = equipped_phap_bao.duplicate(true)
			equipped_phap_bao = item_data.duplicate(true)
		"Y Phục":
			if not equipped_y_phuc.is_empty(): old_item = equipped_y_phuc.duplicate(true)
			equipped_y_phuc = item_data.duplicate(true)
		"Nón Mão":
			if not equipped_non_mao.is_empty(): old_item = equipped_non_mao.duplicate(true)
			equipped_non_mao = item_data.duplicate(true)
		"Phụ Kiện":
			if not equipped_phu_kien.is_empty(): old_item = equipped_phu_kien.duplicate(true)
			equipped_phu_kien = item_data.duplicate(true)
		"Giày":
			if not equipped_giay.is_empty(): old_item = equipped_giay.duplicate(true)
			equipped_giay = item_data.duplicate(true)
		"Trận Bàn":
			if not equipped_tran_ban.is_empty(): old_item = equipped_tran_ban.duplicate(true)
			equipped_tran_ban = item_data.duplicate(true)
		"Công Pháp":
			if not active_cong_phap.is_empty(): old_item = active_cong_phap.duplicate(true)
			active_cong_phap = item_data.duplicate(true)
	recalculate_stats()
	if type == "Pháp Bảo":
		_setup_weapon()
	if type in VatPham.WORN_EQUIP_SLOTS:
		_sync_worn_equipment_visuals()
	_sync_network_appearance()
	if not skip_save:
		save_data_to_global(true)
	return old_item

func unequip_gear(type: String, skip_save: bool = false) -> Dictionary:
	var unequipped_item = {}
	match type:
		"Pháp Bảo":
			if not equipped_phap_bao.is_empty(): unequipped_item = equipped_phap_bao.duplicate(true); equipped_phap_bao.clear()
		"Y Phục":
			if not equipped_y_phuc.is_empty(): unequipped_item = equipped_y_phuc.duplicate(true); equipped_y_phuc.clear()
		"Nón Mão":
			if not equipped_non_mao.is_empty(): unequipped_item = equipped_non_mao.duplicate(true); equipped_non_mao.clear()
		"Phụ Kiện":
			if not equipped_phu_kien.is_empty(): unequipped_item = equipped_phu_kien.duplicate(true); equipped_phu_kien.clear()
		"Giày":
			if not equipped_giay.is_empty(): unequipped_item = equipped_giay.duplicate(true); equipped_giay.clear()
		"Trận Bàn":
			if not equipped_tran_ban.is_empty(): unequipped_item = equipped_tran_ban.duplicate(true); equipped_tran_ban.clear()
		"Công Pháp":
			if not active_cong_phap.is_empty(): unequipped_item = active_cong_phap.duplicate(true); active_cong_phap.clear()
	recalculate_stats()
	if type == "Pháp Bảo":
		_setup_weapon()
	if type in VatPham.WORN_EQUIP_SLOTS:
		_sync_worn_equipment_visuals()
	_sync_network_appearance()
	if not skip_save:
		save_data_to_global(true)
	return unequipped_item

var _cached_character_ui: Node = null

func collect_item(item_data: Dictionary) -> bool:
	if is_instance_valid(_cached_character_ui) and _cached_character_ui.has_method("add_item"):
		return _cached_character_ui.add_item(item_data)
	var scene := get_tree().current_scene
	if scene:
		var ui = scene.get_node_or_null("CharacterUI")
		if ui == null:
			ui = scene.find_child("CharacterUI", true, false)
		if ui and ui.has_method("add_item"):
			_cached_character_ui = ui
			return ui.add_item(item_data)
	return Global.add_item_to_inventory(item_data)

func load_data_from_global() -> void:
	current_hp = Global.player_hp
	current_mp = Global.player_mp
	current_exp = Global.player_exp
	realm_index = clampi(Global.realm_index, 0, REALMS.size() - 1)
	sub_layer = clampi(Global.sub_layer, 1, 9)
	max_exp = get_required_exp_for_level(realm_index, sub_layer)
	selected_class = Global.selected_class
	if Global.outfit_dye_index >= 0:
		outfit_dye_index = clampi(Global.outfit_dye_index, 0, OutfitDye3D.OUTFIT_PRESETS.size() - 1)
	else:
		outfit_dye_index = OutfitDye3D.get_class_default_dye(selected_class)
	is_ready_for_tribulation = Global.is_ready_for_tribulation or (sub_layer == 9 and current_exp >= max_exp and realm_index < REALMS.size() - 1)

	equipped_phap_bao = Global.equipped_phap_bao.duplicate(true)
	equipped_y_phuc = Global.equipped_y_phuc.duplicate(true)
	equipped_non_mao = Global.equipped_non_mao.duplicate(true)
	equipped_phu_kien = Global.equipped_phu_kien.duplicate(true)
	equipped_giay = Global.equipped_giay.duplicate(true)
	equipped_tran_ban = Global.equipped_tran_ban.duplicate(true)
	active_cong_phap = Global.active_cong_phap.duplicate(true)

	var saved_perm = Global.get("perm_pill_data")
	if saved_perm is Dictionary:
		perm_bonus_hp = saved_perm.get("hp", 0)
		perm_bonus_mp = saved_perm.get("mp", 0)
		perm_bonus_atk = saved_perm.get("atk", 0)
		perm_bonus_def = saved_perm.get("def", 0)
		perm_bonus_atk_speed = saved_perm.get("atk_speed", 0.0)
		perm_bonus_speed = saved_perm.get("speed", 0.0)
		perm_pills_used_by_realm = saved_perm.get("used_by_realm", {}).duplicate()

	update_canh_gioi_name()
	if Global.get_meta("has_authenticated", false):
		_has_loaded_authenticated_data = true
	if is_node_ready():
		_setup_weapon()
		_sync_worn_equipment_visuals()

func save_data_to_global(force_immediate_persist: bool = false) -> void:
	# LÁ CHẮN QUAN TRỌNG: Tuyệt đối không ghi đè dữ liệu Global từ một Player3D chưa nạp dữ liệu tài khoản đã đăng nhập!
	if not Global.get_meta("has_authenticated", false) or not _has_loaded_authenticated_data:
		return

	var realm_changed: bool = (Global.realm_index != realm_index) or (Global.sub_layer != sub_layer) or (Global.is_ready_for_tribulation != is_ready_for_tribulation)
	var gear_changed: bool = (
		Global.equipped_phap_bao != equipped_phap_bao
		or Global.equipped_y_phuc != equipped_y_phuc
		or Global.equipped_non_mao != equipped_non_mao
		or Global.equipped_phu_kien != equipped_phu_kien
		or Global.equipped_giay != equipped_giay
		or Global.equipped_tran_ban != equipped_tran_ban
		or Global.active_cong_phap != active_cong_phap
		or Global.selected_class != selected_class
	)
	var important_changed: bool = force_immediate_persist or realm_changed or gear_changed

	Global.player_hp = current_hp
	Global.player_mp = current_mp
	Global.player_exp = current_exp
	Global.max_exp = max_exp
	Global.realm_index = realm_index
	Global.sub_layer = sub_layer
	Global.is_ready_for_tribulation = is_ready_for_tribulation
	Global.selected_class = selected_class

	Global.equipped_phap_bao = equipped_phap_bao.duplicate(true)
	Global.equipped_y_phuc = equipped_y_phuc.duplicate(true)
	Global.equipped_non_mao = equipped_non_mao.duplicate(true)
	Global.equipped_phu_kien = equipped_phu_kien.duplicate(true)
	Global.equipped_giay = equipped_giay.duplicate(true)
	Global.equipped_tran_ban = equipped_tran_ban.duplicate(true)
	Global.active_cong_phap = active_cong_phap.duplicate(true)
	Global.outfit_dye_index = outfit_dye_index

	if "perm_pill_data" in Global:
		Global.perm_pill_data = {
			"hp": perm_bonus_hp,
			"mp": perm_bonus_mp,
			"atk": perm_bonus_atk,
			"def": perm_bonus_def,
			"atk_speed": perm_bonus_atk_speed,
			"speed": perm_bonus_speed,
			"used_by_realm": perm_pills_used_by_realm.duplicate(true)
		}

	var now_ms: int = Time.get_ticks_msec()
	if important_changed or (now_ms - _last_local_cache_save_ms) >= 3000:
		_last_local_cache_save_ms = now_ms
		Global.bump_save_revision()
		Global.save_online_cache()

	if not has_meta("_skip_net_sync"):
		var nm := get_node_or_null("/root/NetworkManager")
		if nm and nm.has_method("schedule_sync_player_snapshot"):
			nm.call("schedule_sync_player_snapshot", important_changed)

func update_canh_gioi_name() -> void:
	var eff_idx = get_effective_realm_index()
	var eff_layer = get_effective_sub_layer()
	CANH_GIOI = REALMS[eff_idx] + " Tầng " + str(eff_layer)
	if is_realm_suppressed():
		CANH_GIOI += " [Áp Chế: %s]" % Global.active_realm_suppression
	_update_realm_visuals()
	update_player_overhead_ui()

func update_player_overhead_ui() -> void:
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var show_names: bool = true if not osm else (osm.get("show_overhead_names") != false)
	var sm := get_node_or_null("/root/SocialManager")
	var guild_prefix := ""
	if sm and sm.has_method("has_guild") and sm.has_guild():
		var gd: Dictionary = sm.get("guild_data")
		guild_prefix = "[%s] " % str(gd.get("tag", gd.get("name", "")))

	if is_instance_valid(overhead_title_3d):
		var t_info: Dictionary = osm.get_equipped_title_info() if (osm and osm.has_method("get_equipped_title_info")) else {}
		if show_names and not t_info.is_empty():
			overhead_title_3d.visible = true
			overhead_title_3d.text = str(t_info.get("name", ""))
			overhead_title_3d.modulate = t_info.get("color", Color(1.0, 0.90, 0.35))
			overhead_title_3d.outline_modulate = Color(0.02, 0.01, 0.01, 1.0)
		else:
			overhead_title_3d.visible = false

	if is_instance_valid(overhead_label_3d):
		overhead_label_3d.visible = show_names
		var p_name := str(Global.get("player_name")).strip_edges() if "player_name" in Global else "Đạo Hữu"
		if p_name.is_empty(): p_name = "Đạo Hữu"
		overhead_label_3d.text = "%s✦ %s ✦\n[%s · %s]" % [guild_prefix, p_name, selected_class, CANH_GIOI]
		overhead_label_3d.modulate = RealmAura3D.get_realm_name_color(get_effective_realm_index())
	var max_h: int = maxi(1, MAX_HP)
	var max_m: int = maxi(1, MAX_MP)
	SkillVFX3D.update_overhead_bars_3d(self, current_hp, max_h, current_mp, max_m, show_names)
	if is_instance_valid(overhead_vitals_3d):
		overhead_vitals_3d.visible = show_names
		overhead_vitals_3d.text = "HP %d/%d  ·  MP %d/%d" % [current_hp, max_h, current_mp, max_m]
		overhead_vitals_3d.modulate = Color(0.95, 0.96, 1.0)
	_sync_network_vitals(false)

func _apply_sect_lifesteal(dealt_dmg: int) -> void:
	if dealt_dmg <= 0 or current_hp <= 0:
		return
	var sect = get_node_or_null("/root/SectManager")
	if sect and sect.has_method("get_passive_value"):
		var ls_pct: float = float(sect.get_passive_value("lifesteal"))
		if ls_pct > 0.0:
			var heal_amt: int = maxi(1, int(round(float(dealt_dmg) * ls_pct)))
			heal_hp(heal_amt, true)

func get_skill_mp_cost(slot: int) -> int:
	var s: int = clampi(slot, 0, 4)
	var raw_cost: int = maxi(SKILL_MP_COSTS[s], int(round(float(MAX_MP) * SKILL_MP_PCT[s])))
	var sect = get_node_or_null("/root/SectManager")
	if sect and sect.has_method("get_passive_value"):
		raw_cost = maxi(1, int(round(float(raw_cost) * (1.0 - float(sect.get_passive_value("mp_save"))))))
	return raw_cost

func calc_fall_damage(fall_height: float) -> int:
	if fall_height <= FALL_DAMAGE_SAFE_HEIGHT:
		return 0
	if fall_height >= FALL_DAMAGE_LETHAL_HEIGHT:
		return MAX_HP + 999
	var t: float = clampf((fall_height - FALL_DAMAGE_SAFE_HEIGHT) / maxf(1.0, FALL_DAMAGE_LETHAL_HEIGHT - FALL_DAMAGE_SAFE_HEIGHT), 0.0, 1.0)
	var hp_pct: float = 0.08 + pow(t, 1.25) * 0.92
	return maxi(1, int(ceil(float(MAX_HP) * hp_pct)))

func apply_fall_damage(fall_height: float) -> int:
	if current_state == State.DEAD:
		return 0
	var dmg: int = calc_fall_damage(fall_height)
	if dmg <= 0:
		return 0
	current_hp = maxi(0, current_hp - dmg)
	_is_falling_airborne = false
	_fall_immune_grace = 0.35
	GameSFX.play("sfx_heavy_impact", -2.0)
	var parent_sc := get_parent()
	if parent_sc:
		SkillVFX3D.spawn_explosion(parent_sc, global_position + Vector3(0, 0.25, 0), Color(0.95, 0.42, 0.22), clampf(fall_height * 0.11, 1.2, 3.2))
	update_player_overhead_ui()
	save_data_to_global()
	if current_hp <= 0:
		show_floating_text(global_position + Vector3(0, 2.3, 0), "☠ Rơi từ độ cao %.1fm — Vỡ nát thân xác!" % fall_height, Color(1.0, 0.22, 0.18))
		die()
	else:
		show_floating_text(global_position + Vector3(0, 2.1, 0), "💢 Té ngã từ %.1fm! -%d HP" % [fall_height, dmg], Color(1.0, 0.52, 0.25))
	return dmg

func get_skill_cd(base_cd: float, slot: int = 0) -> float:
	if slot == 0:
		return maxf(0.40, base_cd / clampf(get_total_atk_speed(), 0.5, 1.85))
	var sect_cd_mult: float = 1.0
	var sect = get_node_or_null("/root/SectManager")
	if slot >= 1 and sect and sect.has_method("get_skill_cd_mult"):
		sect_cd_mult = float(sect.get_skill_cd_mult(slot))
	var spd_cdr: float = clampf((get_total_atk_speed() - 1.0) * 0.25, -0.15, 0.25)
	var total_mult: float = clampf(sect_cd_mult * (1.0 - spd_cdr), 0.65, 1.25)
	return maxf(0.40, base_cd * total_mult)

func complete_tribulation_success() -> void:
	is_undergoing_tribulation = false
	is_ready_for_tribulation = false
	if realm_index < REALMS.size() - 1:
		realm_index += 1
		sub_layer = 1
		current_exp = 0
		max_exp = get_required_exp_for_level(realm_index, sub_layer)
	update_canh_gioi_name()
	recalculate_stats()
	current_hp = MAX_HP
	current_mp = MAX_MP
	save_data_to_global()
	SkillVFX3D.spawn_explosion(get_parent(), global_position, Color(1.0, 0.88, 0.25), 4.2)
	show_floating_text(global_position, "⚡ ĐỘ KIẾP THÀNH CÔNG! Đột phá " + CANH_GIOI + "!", Color.GOLD)

func fail_tribulation() -> void:
	is_undergoing_tribulation = false
	current_exp = int(float(max_exp) * 0.65)
	current_hp = maxi(1, int(float(MAX_HP) * 0.25))
	update_player_overhead_ui()
	save_data_to_global()
	show_floating_text(global_position, "⚡ Độ kiếp thất bại! Tổn thất 35% Tu Vi!", Color(1.0, 0.35, 0.35))

func _is_in_active_duel() -> bool:
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	return osm != null and osm.get("duel_active") == true

func _is_active_duel_opponent(node: Node) -> bool:
	if not is_instance_valid(node):
		return false
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	return osm != null and osm.has_method("is_dueling_node") and bool(osm.call("is_dueling_node", node))

func _is_target_player(node: Variant) -> bool:
	if not is_instance_valid(node) or not (node is Node) or node == self:
		return false
	var n := node as Node
	return n.is_in_group("remote_player") or n.is_in_group("player")

func is_valid_combat_target(node: Variant, require_hostile: bool = false) -> bool:
	if not is_instance_valid(node) or not (node is Node3D) or node == self:
		return false
	var target_node := node as Node3D
	if not target_node.is_inside_tree() or not target_node.visible:
		return false
	if target_node.get("current_state") == 6:
		return false
	var t_hp = target_node.get("current_hp")
	if t_hp != null and int(t_hp) <= 0:
		return false
	if target_node.is_in_group("monster"):
		if target_node.get("is_evading") == true or target_node.get("_lod_sleeping") == true:
			return false
		return true
	if _is_target_player(target_node):
		if not require_hostile:
			return true
		# Chỉ khi đối phương đồng ý Tỷ Thí mới được đánh ở mọi bản đồ / khu vực (kể cả Tiên Thành & cùng Tổ Đội)
		if _is_active_duel_opponent(target_node):
			return true
		if Global.is_in_safe_zone or is_in_arena:
			return false
		var pm = get_node_or_null("/root/PartyManager")
		if pm and pm.has_method("are_allies") and pm.call("are_allies", self, target_node):
			return false
		return true
	return false

func get_target_display_name(t: Variant) -> String:
	if not is_instance_valid(t) or not (t is Node3D):
		return ""
	var t_node := t as Node3D
	if _is_target_player(t_node):
		var pn = t.get("player_name")
		return str(pn) if pn != null and not str(pn).is_empty() else str(t.name)
	var ct = t.get("custom_title")
	if ct != null and not str(ct).is_empty():
		return str(ct)
	var mn = t.get("monster_name")
	if mn != null and not str(mn).is_empty():
		return str(mn)
	return "Yêu Thú"

func set_manual_target(t: Node3D, announce: bool = true) -> void:
	if not is_valid_combat_target(t, false):
		return
	var changed: bool = (current_target != t)
	current_target = t
	if announce and changed:
		var t_name := get_target_display_name(t)
		var tag := "⚔ Chỉ định Đạo Hữu: " if _is_target_player(t) else "🎯 Chỉ định mục tiêu: "
		var col := Color(1.0, 0.45, 0.68) if _is_target_player(t) else Color(0.35, 0.95, 1.0)
		show_floating_text(global_position, tag + t_name, col)

func clear_target() -> void:
	if is_instance_valid(current_target):
		current_target = null
		if is_instance_valid(target_ring_3d):
			target_ring_3d.visible = false

func cycle_combat_target(max_dist: float = 28.0) -> void:
	var candidates: Array[Node3D] = []
	for grp in ["monster", "remote_player", "player"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n is Node3D and is_valid_combat_target(n as Node3D, true):
				var n3 := n as Node3D
				if n3.global_position.distance_to(global_position) <= max_dist and not (n3 in candidates):
					candidates.append(n3)
	if candidates.is_empty():
		return
	candidates.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_to(global_position) < b.global_position.distance_to(global_position)
	)
	var cur_idx: int = candidates.find(current_target)
	var next_t: Node3D = candidates[(cur_idx + 1) % candidates.size()]
	set_manual_target(next_t, true)

func _resolve_clickable_target_from_collider(col: Object) -> Node3D:
	var cur: Node = col as Node
	var depth: int = 0
	while is_instance_valid(cur) and depth < 6:
		if cur is Node3D and is_valid_combat_target(cur as Node3D, false):
			return cur as Node3D
		cur = cur.get_parent()
		depth += 1
	return null

func _try_select_monster_under_mouse(screen_pos: Vector2) -> void:
	_try_select_target_under_mouse(screen_pos)

func _try_select_target_under_mouse(screen_pos: Vector2) -> Node3D:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return null
	var ray_origin := cam.project_ray_origin(screen_pos)
	var ray_dir := cam.project_ray_normal(screen_pos)
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 75.0)
	query.collision_mask = 3
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var resolved: Node3D = _resolve_clickable_target_from_collider(hit.get("collider"))
		if is_instance_valid(resolved):
			set_manual_target(resolved, true)
			return resolved

	# Fallback tìm Quái / Boss Vương / Người chơi khác gần tia chuột nhất
	var best_t: Node3D = null
	var best_dist: float = 2.4
	for grp in ["monster", "remote_player", "player"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n is Node3D and is_valid_combat_target(n as Node3D, false):
				var n3 := n as Node3D
				var m_pos: Vector3 = n3.global_position + Vector3(0.0, 1.0, 0.0)
				var t_proj: float = maxf(0.0, (m_pos - ray_origin).dot(ray_dir))
				if t_proj > 75.0:
					continue
				var closest_pt: Vector3 = ray_origin + ray_dir * t_proj
				var pick_radius: float = 2.8 if ((n3.get("is_corner_king") == true) or (n3.get("is_world_boss") == true)) else 2.0
				var d: float = m_pos.distance_to(closest_pt)
				if d <= pick_radius and d < best_dist:
					best_dist = d
					best_t = n3
	if is_instance_valid(best_t):
		set_manual_target(best_t, true)
		return best_t
	return null

func update_hud_exp_bar() -> void:
	pass

func heal_hp(amount: int, silent: bool = false) -> void:
	current_hp = min(MAX_HP, current_hp + amount)
	update_player_overhead_ui()
	var pm = get_node_or_null("/root/PartyManager")
	if pm and pm.has_method("sync_self_vitals"):
		pm.sync_self_vitals(current_hp, MAX_HP)
	if not silent:
		show_floating_text(global_position, "+%d HP" % amount, Color(0.3, 1.0, 0.5))

func heal_mp(amount: int) -> void:
	if is_mp_recovery_blocked():
		return
	current_mp = min(MAX_MP, current_mp + amount)
	update_player_overhead_ui()

func add_exp(amount: int, from_party_share: bool = false, share_with_party: bool = false) -> void:
	if share_with_party and not from_party_share and amount > 0:
		var pm := get_node_or_null("/root/PartyManager")
		var nm := get_node_or_null("/root/NetworkManager")
		var receiving_net: bool = bool(pm.get("_receiving_network_exp")) if pm else false
		if not receiving_net and pm and pm.has_method("is_in_party") and pm.call("is_in_party") == true and nm and nm.has_method("send_party_exp_share"):
			nm.call("send_party_exp_share", maxi(1, int(round(float(amount) * 0.5))))
	if realm_index == REALMS.size() - 1 and sub_layer == 9 and current_exp >= max_exp:
		return
	current_exp += amount
	while current_exp >= max_exp:
		if sub_layer < 9:
			current_exp -= max_exp
			sub_layer += 1
			max_exp = get_required_exp_for_level(realm_index, sub_layer)
			update_canh_gioi_name()
			recalculate_stats()
			current_hp = MAX_HP
			if not is_mp_recovery_blocked():
				current_mp = MAX_MP
			SkillVFX3D.spawn_explosion(get_parent(), global_position, Color(1.0, 0.85, 0.25), 3.2)
			show_floating_text(global_position, "✦ Đột phá " + CANH_GIOI + "!", Color.GOLD)
		else:
			current_exp = max_exp
			if realm_index < REALMS.size() - 1:
				if not is_ready_for_tribulation:
					is_ready_for_tribulation = true
					show_floating_text(global_position, "⚡ Cảnh giới viên mãn! Hãy tới Lôi Kiếp Đài độ kiếp!", Color(1.0, 0.55, 0.2))
			else:
				update_canh_gioi_name()
				show_floating_text(global_position, "✦ Chứng Đạo Thành Thánh!", Color.GOLD)
			break
	save_data_to_global()

var _last_player_hit_vfx_ms: int = 0

func take_damage(amount: int, attacker: Node = null, force_duel: bool = false, def_share: float = 1.0) -> bool:
	if current_state == State.DEAD or amount <= 0:
		return false
	var is_duel_hit: bool = force_duel or (is_instance_valid(attacker) and _is_active_duel_opponent(attacker))
	if not is_duel_hit and not is_in_arena and Global.is_in_safe_zone and is_instance_valid(attacker):
		return false
	if not is_duel_hit:
		var pm = get_node_or_null("/root/PartyManager")
		if is_instance_valid(attacker) and pm and pm.has_method("are_allies") and pm.call("are_allies", self, attacker):
			return false
	# Đang trong khung i-frame Né / Lướt [Shift]: né hoàn toàn đòn đánh!
	if amount > 0 and dodge_iframe_timer > 0.0 and not force_duel:
		SkillVFX3D.spawn_combat_callout(get_parent(), global_position, "⚡ NÉ TRÁNH!", "dodge")
		GameSFX.play("sfx_palm_cast", -10.0)
		return false
	# Kiểm tra chênh lệch Tốc Độ (Thân Pháp): cao hơn đối thủ 2x=25%, 3x=50%, 4x=75%, >=5x=100% hụt (không mất máu!)
	if amount > 0 and is_instance_valid(attacker):
		var eva: Dictionary = VatPham.roll_speed_evasion(attacker, self)
		if bool(eva.get("missed", false)):
			var ratio_v: float = float(eva.get("ratio", 2.0))
			var miss_lbl: String = "💨 HỤT! (ÁP ĐẢO TỐC %.1fx)" % ratio_v if ratio_v >= 5.0 else "💨 HỤT!"
			SkillVFX3D.spawn_combat_callout(get_parent(), global_position, miss_lbl, "miss")
			GameSFX.play("sfx_palm_cast", -12.0)
			return false
	# Bị đánh khi đang khai khoáng / hái dược: hủy sạch trạng thái thu thập để tránh kẹt
	if amount > 0 and current_state in [State.MINE, State.GATHER]:
		is_busy = false
		_busy_watchdog_timer = 0.0
		_set_mining_tool_active(false)
		current_state = State.IDLE
	# Bị đánh / nhận sát thương: lập tức dừng ngồi tu luyện!
	if amount > 0 and (is_meditating or current_state == State.MEDITATE):
		_auto_meditate_recovering = false
		_auto_meditate_hit_cd = 4.0
		stop_meditation(true)
		show_floating_text(global_position, "⚠ Bị tấn công — Dừng ngồi tu luyện!", Color(1.0, 0.45, 0.30))
	elif amount > 0 and is_instance_valid(attacker):
		# Tránh Auto ngồi xuống ngay giữa lúc quái đang vung đòn trực diện
		_auto_meditate_hit_cd = maxf(_auto_meditate_hit_cd, 2.2)
	var atk_pierce: float = VatPham.get_entity_armor_pierce(attacker) if is_instance_valid(attacker) else 0.0
	var eff_share: float = clampf(def_share, 0.05, 1.0)
	var def_mit: int = int(round(float(get_total_def()) * 0.5 * eff_share * (1.0 - atk_pierce)))
	var mitigated: int = max(1, amount - def_mit)
	if shield_hp > 0:
		if shield_hp >= mitigated:
			shield_hp -= mitigated
			SkillVFX3D.spawn_combat_callout(get_parent(), global_position, "🛡 HỘ GIÁP HẤP THỤ (-%d)" % mitigated, "shield")
			return true
		else:
			mitigated -= shield_hp
			shield_hp = 0
			SkillVFX3D.spawn_combat_callout(get_parent(), global_position, "💥 VỠ HỘ GIÁP!", "shield", Color(0.55, 0.92, 1.0))

	if is_duel_hit and _is_in_active_duel():
		var duel_floor_hp: int = maxi(1, int(ceil(float(MAX_HP) * 0.10)))
		if current_hp - mitigated <= duel_floor_hp:
			var applied_dmg: int = maxi(0, current_hp - duel_floor_hp)
			current_hp = duel_floor_hp
			_apply_defensive_gear_wear()
			if applied_dmg > 0:
				SkillVFX3D.spawn_damage_text(get_parent(), global_position + Vector3(0, 1.65, 0), applied_dmg, false, "player_hit")
			update_player_overhead_ui()
			save_data_to_global()
			var osm := get_node_or_null("/root/OnlineSystemsManager")
			if osm and osm.has_method("trigger_duel_10_percent_stop"):
				osm.call("trigger_duel_10_percent_stop", true)
			return true

	current_hp = max(0, current_hp - mitigated)
	_apply_defensive_gear_wear()
	SkillVFX3D.spawn_damage_text(get_parent(), global_position + Vector3(0, 1.65, 0), mitigated, false, "armored" if mitigated <= 1 else "player_hit")
	var now_ph_ms: int = Time.get_ticks_msec()
	if mitigated > 1 and (now_ph_ms - _last_player_hit_vfx_ms >= 130) and get_parent():
		_last_player_hit_vfx_ms = now_ph_ms
		var atk_cls: String = ""
		if is_instance_valid(attacker):
			if attacker.get("arena_class_name") != null and (bool(attacker.get("is_ta_tu")) or bool(attacker.get("is_arena_opponent"))):
				atk_cls = str(attacker.get("arena_class_name"))
			elif attacker.get("selected_class") != null:
				atk_cls = str(attacker.get("selected_class"))
			elif bool(attacker.get("is_beast_model")) or bool(attacker.get("is_world_boss")):
				atk_cls = "Thể Tu"
		SkillVFX3D.spawn_hit_impact(get_parent(), global_position + Vector3(0.0, 1.05, 0.0), false, atk_cls, Color(1.0, 0.32, 0.24))
	update_player_overhead_ui()
	save_data_to_global()

	if current_hp <= 0:
		die()
	return true

func _can_receive_status_effect(attacker: Node = null, force_duel: bool = false) -> bool:
	if current_state == State.DEAD:
		return false
	if dodge_iframe_timer > 0.0 and not force_duel:
		return false
	var is_duel_hit: bool = force_duel or (is_instance_valid(attacker) and _is_active_duel_opponent(attacker))
	if not is_duel_hit and not is_in_arena and Global.is_in_safe_zone:
		return false
	if not is_duel_hit and is_instance_valid(attacker):
		var pm = get_node_or_null("/root/PartyManager")
		if pm and pm.has_method("are_allies") and pm.call("are_allies", self, attacker):
			return false
	return true

func apply_stun(duration: float, label_text: String = "Choáng!", attacker: Node = null, force_duel: bool = false) -> bool:
	if not _can_receive_status_effect(attacker, force_duel):
		return false
	if _cc_immune_timer > 0.0:
		SkillVFX3D.spawn_combat_callout(get_parent(), global_position, "🛡 Kháng Khống Chế!", "shield")
		return false
	var actual_dur: float = clampf(duration, 0.25, 2.2)
	stun_timer = maxf(stun_timer, actual_dur)
	_cc_immune_timer = actual_dur + 4.5
	_dodge_active_timer = 0.0
	if is_meditating:
		stop_meditation(true)
	if auto_path_active:
		stop_auto_path()
	if current_state in [State.MINE, State.GATHER]:
		is_busy = false
		_set_mining_tool_active(false)
		current_state = State.IDLE
	SkillVFX3D.spawn_combat_callout(get_parent(), global_position, "⚡ %s (%.1fs)" % [label_text, actual_dur], "info", Color(0.35, 0.95, 0.95))
	return true

func apply_slow(duration: float, mult: float = 0.50, attacker: Node = null, force_duel: bool = false) -> bool:
	if not _can_receive_status_effect(attacker, force_duel):
		return false
	var actual_dur: float = clampf(duration, 0.5, 4.0)
	slow_timer = maxf(slow_timer, actual_dur)
	slow_mult = minf(slow_mult, clampf(mult, 0.40, 0.90))
	SkillVFX3D.spawn_combat_callout(get_parent(), global_position, "❄ Làm Chậm!", "info", Color(0.42, 0.88, 1.0))
	return true

func apply_burn(duration: float, tick_dmg: int = 12, attacker: Node = null, force_duel: bool = false) -> bool:
	if not _can_receive_status_effect(attacker, force_duel) or tick_dmg <= 0:
		return false
	var actual_dur: float = clampf(duration, 1.0, 5.0)
	burn_timer = maxf(burn_timer, actual_dur)
	burn_dmg_per_sec = maxi(burn_dmg_per_sec, tick_dmg)
	_burn_attacker_ref = weakref(attacker) if is_instance_valid(attacker) else null
	_burn_force_duel = force_duel or (is_instance_valid(attacker) and _is_active_duel_opponent(attacker))
	SkillVFX3D.spawn_combat_callout(get_parent(), global_position, "🔥 Thiêu Đốt!", "info", Color(1.0, 0.48, 0.16))
	return true

func apply_knockback(dir_vec: Vector3, distance: float = 2.5, attacker: Node = null, force_duel: bool = false) -> bool:
	if not _can_receive_status_effect(attacker, force_duel):
		return false
	var flat_dir: Vector3 = Vector3(dir_vec.x, 0.0, dir_vec.z)
	if flat_dir.length_squared() < 0.0001:
		return false
	flat_dir = flat_dir.normalized()
	var dist: float = clampf(distance, 0.5, 4.0)
	move_and_collide(flat_dir * dist)
	SkillVFX3D.spawn_combat_callout(get_parent(), global_position, "💨 Đẩy Lùi!", "info", Color(1.0, 0.72, 0.25))
	return true

func _get_death_anim_duration() -> float:
	if is_instance_valid(anim_player):
		var raw: String = MESHY_ANIM_NAMES.get("death", "death")
		if anim_player.has_animation(raw):
			var alen: float = anim_player.get_animation(raw).length
			if alen > 0.15:
				return alen
		elif anim_player.has_animation("death"):
			var dlen: float = anim_player.get_animation("death").length
			if dlen > 0.15:
				return dlen
	return 1.33

func die() -> void:
	if current_state == State.DEAD:
		return
	_death_seq_token += 1
	var my_token: int = _death_seq_token
	_dodge_active_timer = 0.0
	dodge_iframe_timer = 0.0
	stun_timer = 0.0
	_cc_immune_timer = 0.0
	slow_timer = 0.0
	slow_mult = 1.0
	burn_timer = 0.0
	burn_dmg_per_sec = 0
	burn_tick_accum = 0.0
	_burn_attacker_ref = null
	_burn_force_duel = false
	_buffered_action_slot = -1
	_buffered_action_timer = 0.0
	_busy_watchdog_timer = 0.0
	_is_falling_airborne = false
	_fall_immune_grace = 0.8
	auto_battle_enabled = false
	current_target = null
	_set_mining_tool_active(false)
	if is_mounted_beast:
		dismount_beast(true)
	if is_flying:
		is_flying = false
		if is_instance_valid(cloud_mount):
			cloud_mount.visible = false
	if is_meditating:
		stop_meditation(true)
	GameSFX.clear_boss_combat()

	# Chuyển sang trạng thái DEAD & phát trọn vẹn hoạt ảnh ngã chết ("death") trước khi về Tiên Thành / kết thúc Lôi Đài
	current_state = State.DEAD
	is_busy = true
	current_hp = 0
	velocity.x = 0.0
	velocity.z = 0.0
	if is_instance_valid(anim_player):
		anim_player.speed_scale = 1.0
		var raw_d: String = MESHY_ANIM_NAMES.get("death", "death")
		if anim_player.has_animation(raw_d):
			anim_player.get_animation(raw_d).loop_mode = Animation.LOOP_NONE
	_play_anim("death", 0.08, true)
	update_player_overhead_ui()
	_sync_network_transform(0.0, true)
	_sync_network_vitals(true)

	var tree := get_tree()
	var sc := tree.current_scene if tree else null
	var ldm: Node = tree.get_first_node_in_group("loi_dai_manager") if tree else null
	if not ldm and sc:
		ldm = sc.find_child("LoiDaiManager", true, false)
	var in_arena_match: bool = (ldm != null and ldm.get("is_match_running") == true and ldm.has_method("on_player_defeated"))

	if in_arena_match:
		show_floating_text(global_position, "⚔ Thất bại trên Lôi Đài!", Color(1.0, 0.35, 0.30))
	else:
		show_floating_text(global_position, "☠ Trọng thương ngã gục...", Color(1.0, 0.25, 0.25))

	var death_wait: float = _get_death_anim_duration() + 0.65
	if tree:
		tree.create_timer(death_wait).timeout.connect(_complete_death_sequence.bind(my_token, in_arena_match), CONNECT_ONE_SHOT)
	else:
		_complete_death_sequence(my_token, in_arena_match)

func _complete_death_sequence(token: int, in_arena_match: bool) -> void:
	if not is_inside_tree() or _death_seq_token != token or current_state != State.DEAD:
		return
	var tree := get_tree()
	var cur_sc := tree.current_scene if tree else null
	var ldm: Node = tree.get_first_node_in_group("loi_dai_manager") if tree else null
	if not ldm and cur_sc:
		ldm = cur_sc.find_child("LoiDaiManager", true, false)

	if in_arena_match and ldm and ldm.has_method("on_player_defeated"):
		ldm.call("on_player_defeated")
		current_target = null
		current_state = State.IDLE
		is_busy = false
		current_hp = MAX_HP
		current_mp = MAX_MP
		_play_anim("idle", 0.15)
		update_player_overhead_ui()
		_sync_network_transform(0.0, true)
		_sync_network_vitals(true)
		save_data_to_global()
		return

	_apply_death_durability_penalty()
	if ldm and ldm.has_method("on_player_defeated"):
		ldm.call("on_player_defeated")
	show_floating_text(global_position, "Trọng thương! Hồi phục tại Tiên Thành!", Color(1.0, 0.25, 0.25))
	var main_map := "res://world/maps/map_tien_thanh.tscn"
	Global.active_realm_suppression = ""
	Global.is_in_safe_zone = true
	Global.pk_mode_enabled = false
	recalculate_stats()
	current_state = State.IDLE
	is_busy = false
	current_hp = MAX_HP
	current_mp = MAX_MP
	global_position = Vector3(0, 0.5, 10.0)
	rotation.y = PI
	_play_anim("idle", 0.15)
	update_player_overhead_ui()
	_sync_network_transform(0.0, true)
	_sync_network_vitals(true)
	save_data_to_global()
	if cur_sc and cur_sc.scene_file_path != main_map and ResourceLoader.exists(main_map):
		tree.change_scene_to_file(main_map)

func show_floating_text(_pos: Variant, text_msg: String, color: Color = Color.WHITE) -> void:
	if not is_inside_tree():
		return
	var parent_node = get_parent() if get_parent() else get_tree().current_scene
	if not parent_node:
		return
	var kind: String = "info"
	if "HỤT" in text_msg.to_upper():
		kind = "miss"
	elif "NÉ TRÁNH" in text_msg.to_upper():
		kind = "dodge"
	elif "+%d HP" in text_msg or "HP," in text_msg or "Hồi phục" in text_msg:
		kind = "heal"
	SkillVFX3D.spawn_combat_callout(parent_node, global_position, text_msg, kind, color)

# ==============================================================================
# HỆ THỐNG KỸ NĂNG & CHIẾN ĐẤU 3D TIÊN HIỆP RỰC RỠ
# ==============================================================================
func get_base_class() -> String:
	if "Kiếm Tu" in character_class: return "Kiếm Tu"
	elif "Pháp Tu" in character_class: return "Pháp Tu"
	elif "Thể Tu" in character_class: return "Thể Tu"
	elif "Đan Tu" in character_class or "Luyện Đan" in character_class: return "Luyện Đan"
	elif "Khí Tu" in character_class or "Luyện Khí" in character_class: return "Luyện Khí"
	elif "Trận Tu" in character_class or "Trận Pháp" in character_class: return "Trận Pháp"
	return "Kiếm Tu"

func face_target_pos(target_pos: Vector3) -> void:
	var diff = target_pos - global_position
	diff.y = 0.0
	if diff.length_squared() > 0.01:
		rotation.y = atan2(diff.x, diff.z)

func get_player_forward() -> Vector3:
	return transform.basis.z.normalized()

var current_target: Node3D = null

func find_nearest_monster(max_dist: float = 28.0) -> Node3D:
	# Ưu tiên tuyệt đối mục tiêu đã bấm chỉ định (Quái / Boss Vương / Người chơi đối địch) nếu còn trong tầm!
	if is_valid_combat_target(current_target, true):
		if current_target.global_position.distance_to(global_position) <= max_dist:
			return current_target
	var tree = get_tree()
	if not tree: return null
	if _is_in_active_duel():
		for rp in tree.get_nodes_in_group("remote_player"):
			if is_instance_valid(rp) and rp is Node3D and _is_active_duel_opponent(rp):
				if (rp as Node3D).global_position.distance_to(global_position) <= max_dist:
					current_target = rp as Node3D
					return rp as Node3D
	var monsters = tree.get_nodes_in_group("monster")
	var nearest: Node3D = null
	var best_score: float = max_dist
	var fwd: Vector3 = get_player_forward()
	for m in monsters:
		if is_instance_valid(m) and m is Node3D and m != self and m.visible and m.get("current_state") != 6:
			if m.get("is_evading") == true or m.get("_lod_sleeping") == true:
				continue
			var m_hp = m.get("current_hp")
			if m_hp != null and int(m_hp) <= 0:
				continue
			var to_m: Vector3 = (m as Node3D).global_position - global_position
			var d: float = to_m.length()
			if d <= max_dist:
				# Ưu tiên nhẹ cho quái ở phía trước mặt khi khoảng cách tương đương
				var dot: float = fwd.dot(to_m.normalized()) if d > 0.05 else 1.0
				var score: float = d - (dot * 1.2)
				if score < best_score:
					best_score = score
					nearest = m as Node3D
	if is_instance_valid(nearest) and not is_valid_combat_target(current_target, false):
		current_target = nearest
	return nearest

# Tìm vị trí rơi kỹ năng định hướng: Ưu tiên mục tiêu đang bấm chỉ định (nếu trong tầm), ngược lại đánh theo hướng mặt
func _get_directional_impact_pos(default_dist: float, max_dist: float = 12.0) -> Vector3:
	if is_valid_combat_target(current_target, true):
		var to_cur: Vector3 = current_target.global_position - global_position
		to_cur.y = 0.0
		if to_cur.length() <= max_dist:
			face_target_pos(current_target.global_position)
			return current_target.global_position
	var forward: Vector3 = get_player_forward()
	var tree = get_tree()
	if tree:
		var best_d: float = max_dist
		var best_pos: Vector3 = Vector3.ZERO
		var found: bool = false
		for m in tree.get_nodes_in_group("monster"):
			if is_instance_valid(m) and m is Node3D and m != self and m.visible and m.get("current_state") != 6:
				if m.get("is_evading") == true or m.get("_lod_sleeping") == true:
					continue
				var to_m: Vector3 = (m as Node3D).global_position - global_position
				to_m.y = 0.0
				var d: float = to_m.length()
				if d <= max_dist and (d < 0.8 or forward.dot(to_m.normalized()) >= 0.72):
					if d < best_d:
						best_d = d
						best_pos = (m as Node3D).global_position
						found = true
		if found:
			return best_pos
	return global_position + forward * default_dist

func auto_acquire_nearest_target(max_range: float = 12.0) -> Node3D:
	return find_nearest_monster(max_range)

func perform_basic_attack() -> void:
	perform_attack()

func cast_skill(slot: int) -> void:
	match slot:
		1: cast_skill_1()
		2: cast_skill_2()
		3: cast_skill_3()
		4: cast_skill_4()
		_: perform_attack()

func _check_can_cast_slot(slot: int) -> bool:
	if stun_timer > 0.0:
		if not auto_battle_enabled:
			show_floating_text(global_position, "⚡ Đang bị khống chế (%.1fs)!" % stun_timer, Color(0.45, 0.92, 1.0))
		return false
	# Thành Chính Tam Giới: Khóa cứng Hòa Bình — cấm rút kiếm / xuất chiêu đánh nhau (trừ khi đấu trong Lôi Đài hoặc Tỷ Thí đã đồng ý!)
	if Global.is_in_safe_zone and not is_in_arena and not _is_in_active_duel():
		show_floating_text(global_position, "🛡 Tiên Thành Hòa Bình — Cấm động võ! (Hãy vào 12 Bí Cảnh hoặc mời Tỷ Thí)", Color(0.45, 0.95, 0.72))
		return false
	# Cho phép TẤN CÔNG & THI TRIỂN KỸ NĂNG ngay khi đang ngồi trên lưng Thú Cưỡi!
	if is_meditating:
		stop_meditation()
	if slot >= 1 and not is_skill_unlocked(slot):
		var req_realm_idx = get_skill_unlock_realm(slot)
		var req_name = REALMS[clampi(req_realm_idx, 0, REALMS.size() - 1)]
		show_floating_text(global_position, "🔒 Cần đạt [%s] để mở khóa Chiêu %d (Hoặc bật Test Full Chiêu)!" % [req_name, slot], Color(1.0, 0.45, 0.3))
		return false
	var mp_cost: int = get_skill_mp_cost(slot)
	if mp_cost > 0:
		if current_mp < mp_cost:
			show_floating_text(global_position, "Linh lực không đủ! (Cần %d MP)" % mp_cost, Color(0.35, 0.78, 1.0))
			return false
		current_mp -= mp_cost
	_apply_offensive_gear_wear(slot >= 1)
	update_player_overhead_ui()
	save_data_to_global()
	return true

var _weapon_wear_counter: int = 0
var _armor_wear_counter: int = 0

func damage_equipment_durability(gear: Dictionary, amount: int) -> bool:
	if gear.is_empty() or amount <= 0 or not VatPham.is_repairable_equipment(gear):
		return false
	VatPham.ensure_durability(gear)
	var cur_d: int = int(gear.get("durability", 0))
	if cur_d <= 0:
		return false
	var prev_ratio: float = VatPham.get_durability_ratio(gear)
	gear["durability"] = maxi(0, cur_d - amount)
	var new_ratio: float = VatPham.get_durability_ratio(gear)
	var g_name: String = str(gear.get("name", "Trang Bị"))
	if new_ratio <= 0.0 and prev_ratio > 0.0:
		recalculate_stats()
		GameSFX.play("slam", -6.0)
		show_floating_text(global_position, "❌ %s ĐÃ HỎNG! Hãy tới Tiệm Rèn [T] sửa chữa!" % g_name, Color(1.0, 0.25, 0.22))
	elif new_ratio <= 0.20 and prev_ratio > 0.20:
		recalculate_stats()
		show_floating_text(global_position, "⚠ %s sắp hỏng (≤20%%)! Tới Tiệm Rèn [T] sửa!" % g_name, Color(1.0, 0.80, 0.22))
	return true

func _apply_offensive_gear_wear(is_skill: bool) -> void:
	_weapon_wear_counter += 1
	if _weapon_wear_counter < 3:
		return
	_weapon_wear_counter = 0
	damage_equipment_durability(equipped_phap_bao, 1)
	if is_skill:
		damage_equipment_durability(equipped_tran_ban, 1)

func _apply_defensive_gear_wear() -> void:
	_armor_wear_counter += 1
	if _armor_wear_counter < 2:
		return
	_armor_wear_counter = 0
	var candidates: Array[Dictionary] = []
	for g in [equipped_y_phuc, equipped_non_mao, equipped_phu_kien, equipped_giay]:
		if not g.is_empty() and VatPham.is_repairable_equipment(g):
			candidates.append(g)
	if not candidates.is_empty():
		var chosen: Dictionary = candidates[randi() % candidates.size()]
		damage_equipment_durability(chosen, 1)

func _apply_death_durability_penalty() -> void:
	var any_damaged := false
	for g in [equipped_phap_bao, equipped_y_phuc, equipped_non_mao, equipped_phu_kien, equipped_giay, equipped_tran_ban]:
		if not g.is_empty() and VatPham.is_repairable_equipment(g):
			VatPham.ensure_durability(g)
			var pen: int = maxi(5, int(round(float(g.get("max_durability", 100)) * 0.10)))
			if damage_equipment_durability(g, pen):
				any_damaged = true
	if any_damaged:
		recalculate_stats()

func _calc_skill_dmg(slot: int) -> int:
	var s: int = clampi(slot, 0, 4)
	var base_d: int = SKILL_BASE_DMG[s]
	var ratio: float = SKILL_ATK_RATIOS[s]
	var evo_lvl: int = get_skill_evolution_level(s) if s >= 1 else 0
	var evo_mult: float = 1.0 + float(evo_lvl) * 0.35
	var sect_mult: float = 1.0
	var sect = get_node_or_null("/root/SectManager")
	if s >= 1 and sect and sect.has_method("get_skill_dmg_mult"):
		sect_mult = float(sect.get_skill_dmg_mult(s))
	var raw_dmg: int = maxi(SKILL_MIN_FLOORS[s], int(round((base_d + float(get_total_atk()) * ratio) * evo_mult * sect_mult)))
	var crit_res: Dictionary = roll_crit_damage(raw_dmg)
	_last_roll_was_crit = bool(crit_res.get("is_crit", false))
	return int(crit_res["damage"])

func get_skill_detail_info(slot: int) -> Dictionary:
	var s: int = clampi(slot, 0, 4)
	var b_class: String = get_base_class()
	var unlocked: bool = true if s == 0 else is_skill_unlocked(s)
	var evo_lvl: int = get_skill_evolution_level(s) if (s >= 1 and unlocked) else 0
	var req_realm_idx: int = get_skill_unlock_realm(s) if s >= 1 else 0
	var req_realm_name: String = REALMS[clampi(req_realm_idx, 0, REALMS.size() - 1)]

	# Tên kỹ năng (kể cả khi đang khóa vẫn hiện tên gốc để người chơi xem trước)
	var title: String = "Đánh Thường"
	if s == 0:
		match b_class:
			"Kiếm Tu": title = "Kiếm Trảm"
			"Pháp Tu": title = "Chưởng Ấn Linh Lực"
			"Thể Tu": title = "Hoành Tảo Thiên Quân"
			"Luyện Đan": title = "Hỏa Tinh Chiết Ấn"
			"Luyện Khí": title = "Chùy Kích"
			"Trận Pháp": title = "Phù Ấn Bát Quái"
	else:
		var cls_names: Dictionary = EVOLVED_SKILL_NAMES.get(b_class, {})
		var arr: Array = cls_names.get("skill" + str(s), [])
		if arr.size() > evo_lvl:
			title = str(arr[evo_lvl])
		else:
			title = "Kỹ Năng %d" % s

	# Tiêu hao MP thực tế (nền + % Linh Lực tối đa, đã trừ giảm tiêu hao Tông Môn)
	var mp_cost: int = get_skill_mp_cost(s)
	var sect = get_node_or_null("/root/SectManager")

	# Thời gian hồi chiêu thực tế
	var base_cds: Array[float] = [CD_ATTACK, CD_SKILL1, CD_SKILL2, CD_SKILL3, CD_SKILL4]
	var cd_sec: float = get_skill_cd(base_cds[s], s)

	# Sát thương ước tính trước bạo kích (khớp đúng công thức _calc_skill_dmg & mức sàn của từng slot)
	var base_d: int = SKILL_BASE_DMG[s]
	var ratio: float = SKILL_ATK_RATIOS[s]
	var evo_mult: float = 1.0 + float(evo_lvl) * 0.35
	var sect_mult: float = 1.0
	if s >= 1 and sect and sect.has_method("get_skill_dmg_mult"):
		sect_mult = float(sect.get_skill_dmg_mult(s))
	var est_dmg: int = maxi(SKILL_MIN_FLOORS[s], int(round((base_d + float(get_total_atk()) * ratio) * evo_mult * sect_mult)))

	# Phạm vi, mô tả hiệu ứng thực chiến & nâng cấp bậc tiếp theo theo đúng phái + bậc hiện tại
	var range_txt: String = ""
	var effect_txt: String = ""
	var next_evo_txt: String = ""

	if s == 0:
		match b_class:
			"Kiếm Tu":
				range_txt = "Cận chiến 3.6m (phía trước)"
				effect_txt = "Chém cung kiếm khí nguyệt nha theo hướng nhìn, tự quay mặt về mục tiêu đã chỉ định."
			"Pháp Tu":
				range_txt = "Tầm xa 8.5m · Tự khóa"
				effect_txt = "Phóng Chưởng Ấn Linh Lực tự dẫn đường truy đuổi mục tiêu trong tầm."
			"Thể Tu":
				range_txt = "Quét 360° bán kính 2.8m"
				effect_txt = "Vung côn quét kình lực hoàng kim xung quanh thân, gây sát thương toàn bộ kẻ địch gần."
			"Luyện Đan":
				range_txt = "Tầm xa 8.5m · Tự khóa"
				effect_txt = "Phóng Hỏa Tinh Đan Khí tự dẫn đường nổ nhẹ khi chạm mục tiêu."
			"Luyện Khí":
				range_txt = "Cận chiến 3.6m (phía trước)"
				effect_txt = "Vung thần búa đập thẳng phía trước, uy lực ổn định."
			"Trận Pháp":
				range_txt = "Tầm xa 8.5m · Tự khóa"
				effect_txt = "Phóng Phù Ấn Bát Quái tự dẫn đường đánh trúng mục tiêu từ xa."
		next_evo_txt = "Đánh thường tăng sát thương trực tiếp theo Công Kích, Pháp Bảo & Tốc Đánh."
	else:
		var next_hint: String = "Bậc II (Hợp Thể / Tông Môn): +35% ST" if evo_lvl == 0 else ("Bậc III (Kim Tiên / Tông Môn): +70% ST" if evo_lvl == 1 else "")
		match b_class:
			"Kiếm Tu":
				match s:
					1:
						var cnt: int = 1 + evo_lvl
						range_txt = "Tầm 10.0m · Tự khóa"
						effect_txt = "Phóng %d thanh Phi Kiếm tự dẫn đường truy sát mục tiêu và phát nổ." % cnt
						next_evo_txt = (next_hint + " · Phóng %d Phi Kiếm hội tụ." % (cnt + 1)) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (3 Tam Tài Phi Kiếm · +70% ST)!"
					2:
						var cnt: int = 3 + evo_lvl * 2
						range_txt = "Tầm 9.0m · Tự khóa hội tụ"
						effect_txt = "Tỏa quạt %d thanh Phi Kiếm rồi cùng bẻ góc hội tụ đâm vào mục tiêu." % cnt
						next_evo_txt = (next_hint + " · Tăng lên %d thanh Phi Kiếm." % (cnt + 2)) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (7 Thanh Kiếm Vũ · +70% ST)!"
					3:
						var rad: float = 3.2 + float(evo_lvl) * 0.4
						var sw_cnt: int = 6 + evo_lvl * 2
						var dur: float = 4.5 + float(evo_lvl) * 0.45
						range_txt = "Tầm 3.2–6.8m · AoE %.1fm" % rad
						effect_txt = "Triệu hồi Kiếm Trận gồm %d kiếm cắm & %d kiếm bay ngôi sao duy trì %.1fs (giật 2 đòn mỗi 0.5s)." % [sw_cnt, sw_cnt, dur]
						next_evo_txt = (next_hint + " · Mở rộng %.1fm, %d kiếm bay." % [rad + 0.4, sw_cnt + 2]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (10 Kiếm Ngôi Sao · +70% ST)!"
					4:
						var rad: float = 4.0 + float(evo_lvl) * 0.5
						var sat: int = 0 if evo_lvl == 0 else (4 if evo_lvl == 1 else 6)
						range_txt = "Tầm 4.0–7.5m · AoE %.1fm" % rad
						effect_txt = "Giáng Cự Kiếm Khai Thiên%s chấn nổ toàn bộ kẻ địch trong vùng." % ("" if sat == 0 else " kèm %d vệ kiếm" % sat)
						next_evo_txt = (next_hint + " · AoE %.1fm + %d vệ kiếm giáng song hành." % [rad + 0.5, 4 if evo_lvl == 0 else 6]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (Cự Kiếm + 6 Vệ Kiếm · +70% ST)!"
			"Pháp Tu":
				match s:
					1:
						var cnt: int = 1 + evo_lvl
						var rad: float = 2.4 + float(evo_lvl) * 0.3
						range_txt = "Tầm 4.2–8.0m · AoE %.1fm" % rad
						effect_txt = "Triệu hồi %d tia Thiên Lôi giáng thẳng xuống điểm định hướng." % cnt
						next_evo_txt = (next_hint + " · Giáng %d tia sét liên hoàn." % (cnt + 1)) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (3 Tia Cửu Tiêu Lôi · +70% ST)!"
					2:
						var rad: float = 3.0 + float(evo_lvl) * 0.4
						var slow_d: float = 3.0 + float(evo_lvl) * 0.6
						range_txt = "Tầm 4.0–7.8m · AoE %.1fm" % rad
						effect_txt = "Trồi %d gai băng tinh thể gây sát thương & làm chậm mục tiêu %.1fs." % [8 + evo_lvl * 4, slow_d]
						next_evo_txt = (next_hint + " · AoE %.1fm, làm chậm %.1fs." % [rad + 0.4, slow_d + 0.6]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (16 Gai Băng Cực Hàn · +70% ST)!"
					3:
						var rad: float = 2.8 + float(evo_lvl) * 0.4
						var dur: float = 4.0 + float(evo_lvl) * 0.6
						range_txt = "Quanh thân · AoE %.1fm" % rad
						effect_txt = "Bật vòng Hỏa Quang bám thân %.1fs%s, thiêu đốt liên tục kẻ địch lân cận." % [dur, "" if evo_lvl == 0 else " + %d hỏa châu xoay" % (3 if evo_lvl == 1 else 5)]
						next_evo_txt = (next_hint + " · AoE %.1fm + %d hỏa châu xoay." % [rad + 0.4, 3 if evo_lvl == 0 else 5]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (5 Tiên Hỏa Châu · +70% ST)!"
					4:
						var strikes: int = 3 + evo_lvl * 2
						var rad: float = 4.0 + float(evo_lvl) * 0.5
						range_txt = "Tầm 4.0–7.5m · AoE %.1fm" % rad
						effect_txt = "Giáng liên tiếp %d cột Thái Cổ Thần Lôi oanh tạc toàn khu vực." % strikes
						next_evo_txt = (next_hint + " · Tăng lên %d cột thần lôi." % (strikes + 2)) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (7 Cột Hạo Kiếp Lôi · +70% ST)!"
			"Thể Tu":
				match s:
					1:
						var rad: float = 2.8 + float(evo_lvl) * 0.4
						var stun_d: float = 1.1 + float(evo_lvl) * 0.25
						range_txt = "Phía trước 2.4m · AoE %.1fm" % rad
						effect_txt = "Nện Thần Côn chấn vỡ mặt đất, làm choáng mục tiêu %.2fs%s." % [stun_d, " + sóng chấn phụ" if evo_lvl >= 1 else ""]
						next_evo_txt = (next_hint + " · AoE %.1fm, choáng %.2fs." % [rad + 0.4, stun_d + 0.25]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (Song Chấn · Choáng 1.6s)!"
					2:
						var def_pct: int = 50 + evo_lvl * 15
						var dur: float = 6.0 + float(evo_lvl) * 1.0
						var rad: float = 2.4 + float(evo_lvl) * 0.4
						range_txt = "Bản thân · Phản chấn %.1fm" % rad
						effect_txt = "Tăng +%d%% Phòng Thủ trong %.0fs%s." % [def_pct, dur, (" & phản chấn gây sát thương quanh thân" if evo_lvl >= 1 else "")]
						next_evo_txt = (next_hint + " · +%d%% Thủ trong %.0fs + phản chấn." % [def_pct + 15, dur + 1.0]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (+80% Thủ · Hào Quang Phản Chấn)!"
					3:
						var rad: float = 2.8 + float(evo_lvl) * 0.4
						range_txt = "Lướt 3.0m · AoE %.1fm" % rad
						effect_txt = "Xung kích lao tới tông bay kẻ địch%s." % (" kèm song trảm & choáng 1.0s" if evo_lvl >= 2 else (" kèm song trảm" if evo_lvl == 1 else ""))
						next_evo_txt = (next_hint + " · AoE %.1fm%s." % [rad + 0.4, " + choáng 1.0s" if evo_lvl == 1 else " + song trảm"]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (Song Trảm Hoàng Kim · Choáng)!"
					4:
						var rad: float = 4.0 + float(evo_lvl) * 0.5
						range_txt = "Tầm 4.0–7.5m · AoE %.1fm" % rad
						effect_txt = "Triệu hồi Định Hải Thần Châm khổng lồ giáng xuống%s." % ("" if evo_lvl == 0 else " & trấn áp choáng %.1fs" % (1.4 if evo_lvl == 1 else 1.8))
						next_evo_txt = (next_hint + " · AoE %.1fm + choáng %.1fs." % [rad + 0.5, 1.4 if evo_lvl == 0 else 1.8]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (Song Chấn · Choáng 1.8s)!"
			"Luyện Đan":
				match s:
					1:
						var cnt: int = 1 + evo_lvl
						range_txt = "Tầm 9.0m · Tự khóa"
						effect_txt = "Phóng %d cầu Tam Muội Chân Hỏa nổ AoE & thiêu đốt kẻ địch 3.0s." % cnt
						next_evo_txt = (next_hint + " · Phóng %d cầu Chân Hỏa." % (cnt + 1)) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (3 Cầu Thần Hỏa · +70% ST)!"
					2:
						var rad: float = 3.0 + float(evo_lvl) * 0.4
						var burn_d: float = 3.0 + float(evo_lvl) * 0.6
						range_txt = "Tầm 4.0–7.8m · AoE %.1fm" % rad
						effect_txt = "Giáng Đan Đỉnh nổ lửa diện rộng & thiêu đốt mạnh trong %.1fs." % burn_d
						next_evo_txt = (next_hint + " · AoE %.1fm, thiêu đốt %.1fs." % [rad + 0.4, burn_d + 0.6]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (4 Vòng Phù Văn · Nổ Kép)!"
					3:
						var atk_pct: int = 40 + evo_lvl * 10
						var dur: float = 7.0 + float(evo_lvl) * 1.0
						var rad: float = 2.8 + float(evo_lvl) * 0.4
						range_txt = "Bản thân + Tổ Đội · AoE %.1fm" % rad
						effect_txt = "Tăng +%d%% Công Kích trong %.0fs (chia sẻ Tổ Đội) & đốt kẻ địch xung quanh." % [atk_pct, dur]
						next_evo_txt = (next_hint + " · +%d%% Công trong %.0fs." % [atk_pct + 10, dur + 1.0]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (+60% Công · 5 Đan Châu)!"
					4:
						var rad: float = 4.0 + float(evo_lvl) * 0.5
						var heal_pct: int = int(round((0.35 + float(evo_lvl) * 0.075) * 100.0))
						range_txt = "Tầm 4.0–7.5m · AoE %.1fm" % rad
						effect_txt = "Nở Sen Dược Thần gây đại sát thương & hồi ngay %d%% HP cho bản thân và Tổ Đội." % heal_pct
						next_evo_txt = (next_hint + " · AoE %.1fm, hồi %d%% HP." % [rad + 0.5, int(round((0.35 + float(evo_lvl + 1) * 0.075) * 100.0))]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (24 Cánh Sen · Hồi 50% HP)!"
			"Luyện Khí":
				match s:
					1:
						var cnt: int = 1 + evo_lvl
						range_txt = "Tầm 9.0m · Tự khóa"
						effect_txt = "Ném %d Phi Chùy xoay tự dẫn đường đập nổ mục tiêu." % cnt
						next_evo_txt = (next_hint + " · Ném %d Phi Chùy liên kích." % (cnt + 1)) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (3 Tam Chùy · +70% ST)!"
					2:
						var rad: float = 3.0 + float(evo_lvl) * 0.4
						var stun_d: float = 1.3 + float(evo_lvl) * 0.25
						range_txt = "Phía trước 2.8m · AoE %.1fm" % rad
						effect_txt = "Nện Lôi Thần Búa gây tê liệt %.2fs%s." % [stun_d, "" if evo_lvl == 0 else " + %d tia thiên lôi" % evo_lvl]
						next_evo_txt = (next_hint + " · AoE %.1fm, choáng %.2fs + thiên lôi." % [rad + 0.4, stun_d + 0.25]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (Choáng 1.8s · 2 Tia Lôi)!"
					3:
						var sh_pct: int = 30 + evo_lvl * 8
						var dur: float = 7.0 + float(evo_lvl) * 1.0
						var plates: int = 4 + evo_lvl * 2
						range_txt = "Bản thân + Tổ Đội · AoE %.1fm" % (2.8 + float(evo_lvl) * 0.4)
						effect_txt = "Tạo Khiên Hộ Giáp hấp thụ %d%% HP tối đa trong %.0fs (chia sẻ Tổ Đội) + %d phù giáp xoay." % [sh_pct, dur, plates]
						next_evo_txt = (next_hint + " · Giáp %d%% HP trong %.0fs, %d phù giáp." % [sh_pct + 8, dur + 1.0, plates + 2]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (Giáp 46% HP · 8 Phù Giáp)!"
					4:
						var cnt: int = 6 + evo_lvl * 3
						var rad: float = 3.8 + float(evo_lvl) * 0.5
						range_txt = "Tầm 4.0–7.5m · AoE %.1fm" % rad
						effect_txt = "Triệu hồi mưa %d Thần Binh giáng từ trời xuống oanh tạc mục tiêu." % cnt
						next_evo_txt = (next_hint + " · Tăng lên %d Thần Binh." % (cnt + 3)) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (12 Thần Binh + Nổ Tâm)!"
			"Trận Pháp":
				match s:
					1:
						var cnt: int = 1 + evo_lvl
						range_txt = "Tầm 9.0m · Tự khóa"
						effect_txt = "Phóng %d Trận Bàn Bát Quái xoay tự dẫn đường nổ linh lực." % cnt
						next_evo_txt = (next_hint + " · Phóng %d Trận Bàn." % (cnt + 1)) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (3 Tam Tinh Trận · +70% ST)!"
					2:
						var rad: float = 2.8 + float(evo_lvl) * 0.4
						var stun_d: float = 2.2 + float(evo_lvl) * 0.4
						range_txt = "Tầm 4.0–7.8m · AoE %.1fm" % rad
						effect_txt = "Khóa mục tiêu trong Lồng Trận %d trụ, định thân hoàn toàn %.1fs." % [6 + evo_lvl * 2, stun_d]
						next_evo_txt = (next_hint + " · AoE %.1fm, định thân %.1fs." % [rad + 0.4, stun_d + 0.4]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (10 Trụ · Định Thân 3.0s)!"
					3:
						var mp_pct: int = int(round((0.25 + float(evo_lvl) * 0.075) * 100.0))
						var rad: float = 3.0 + float(evo_lvl) * 0.4
						range_txt = "Bản thân + Tổ Đội · AoE %.1fm" % rad
						effect_txt = "Hồi ngay %d%% Linh Lực (chia sẻ Tổ Đội) & tạo %d tinh thạch gây sát thương quanh thân." % [mp_pct, 4 + evo_lvl * 2]
						next_evo_txt = (next_hint + " · Hồi %d%% MP, %d tinh thạch." % [int(round((0.25 + float(evo_lvl + 1) * 0.075) * 100.0)), 6 + evo_lvl * 2]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (Hồi 40% MP · 8 Tinh Thạch)!"
					4:
						var p_cnt: int = 5 + evo_lvl * 2
						var rad: float = 3.8 + float(evo_lvl) * 0.5
						range_txt = "Tầm 4.0–7.5m · AoE %.1fm" % rad
						effect_txt = "Triệu hồi Đại Pháp Trận %d cột quang trụ xoay & giáng Thiên Lôi tại trung tâm." % p_cnt
						next_evo_txt = (next_hint + " · AoE %.1fm, %d cột quang trụ." % [rad + 0.5, p_cnt + 2]) if evo_lvl < 2 else "✦ Đã đạt Đỉnh Phong Bậc III (Cửu Cung 9 Trụ Trọn Vẹn)!"

	return {
		"slot": s,
		"title": title,
		"class_name": b_class,
		"unlocked": unlocked,
		"unlock_req": req_realm_name,
		"evo_lvl": evo_lvl,
		"mp_cost": mp_cost,
		"cd_sec": cd_sec,
		"damage": est_dmg,
		"atk_ratio_pct": int(round(ratio * 100.0)),
		"evo_bonus_pct": evo_lvl * 35,
		"range_text": range_txt,
		"effect_text": effect_txt,
		"next_evo_text": next_evo_txt
	}

# 1. ĐÁNH THƯỜNG [Phím Space / Chuột Trái]: Khóa mục tiêu gọn cho 3 hệ tầm xa (8.5m vừa màn hình mobile).
# Kiếm Tu & Luyện Khí đánh phía trước 3.6m; Thể Tu quét 360 độ bán kính 2.8m.
func perform_attack():
	if current_state == State.DEAD:
		return
	if cd_attack_timer > 0.0 or global_cast_cd > 0.15:
		if cd_attack_timer <= 0.22 and global_cast_cd <= 0.32 and not auto_battle_enabled:
			_buffered_action_slot = 0
			_buffered_action_timer = 0.22
		return
	if not _check_can_cast_slot(0): return
	_set_mining_tool_active(false)
	cd_attack_timer = get_skill_cd(CD_ATTACK, 0)
	is_busy = true
	action_lock_timer = 0.22
	_busy_watchdog_timer = 0.85
	current_state = State.ATTACK

	var b_class = get_base_class()
	var has_auto_lock: bool = b_class in ["Pháp Tu", "Luyện Đan", "Trận Pháp"]
	var target: Node3D = null
	if has_auto_lock:
		target = find_nearest_monster(8.5)
	elif is_valid_combat_target(current_target, true) and current_target.global_position.distance_to(global_position) <= 7.0:
		# Cận chiến: nếu đã bấm chỉ định mục tiêu -> xoay mặt ngay về phía mục tiêu đó để chém/đánh chuẩn xác!
		target = current_target
	if target:
		face_target_pos(target.global_position)
	var forward = get_player_forward()
	var shoot_dir = (target.global_position + Vector3(0, 0.9, 0) - (global_position + Vector3(0, 1.0, 0))).normalized() if target else forward

	velocity.x = forward.x * (move_speed * 0.4)
	velocity.z = forward.z * (move_speed * 0.4)
	if anim_player:
		anim_player.speed_scale = attack_speed_scale * get_total_atk_speed()

	var dmg: int = _calc_skill_dmg(0)
	var is_crit: bool = _last_roll_was_crit
	match b_class:
		"Kiếm Tu":
			_play_anim("slash", 0.04, true)
			SkillVFX3D.spawn_sword_slash(get_parent(), global_position, forward, Color(1.0, 0.88, 0.25), 2.2)
			GameSFX.play("sfx_sword_slash", -4.0)
		"Pháp Tu":
			_play_anim("palm_push", 0.05, true)
			SkillVFX3D.spawn_magic_bullet(get_parent(), global_position, shoot_dir, Color(0.75, 0.35, 1.0), self, dmg, target, is_crit)
			GameSFX.play("sfx_palm_cast", -4.0)
		"Thể Tu":
			_play_anim("spin_sweep", 0.05, true)
			SkillVFX3D.spawn_heavy_swing(get_parent(), global_position, forward)
			GameSFX.play("sfx_staff_swing", -4.0)
		"Luyện Đan":
			_play_anim("palm_push", 0.05, true)
			SkillVFX3D.spawn_fire_spark(get_parent(), global_position, shoot_dir, self, dmg, target, is_crit)
			GameSFX.play("sfx_palm_cast", -4.0)
		"Luyện Khí":
			_play_anim("overhead_slam", 0.05, true)
			SkillVFX3D.spawn_hammer_strike(get_parent(), global_position, forward)
			GameSFX.play("sfx_sword_slash", -3.0)
		"Trận Pháp":
			_play_anim("palm_push", 0.05, true)
			SkillVFX3D.spawn_formation_sigil(get_parent(), global_position, shoot_dir, self, dmg, target, is_crit)
			GameSFX.play("sfx_palm_cast", -4.0)
	_broadcast_skill_vfx(0, b_class, global_position, shoot_dir, target.global_position if target else (global_position + forward * 3.5))

	if not has_auto_lock:
		var mount_reach_bonus: float = 1.0 if is_mounted_beast else 0.0
		var melee_candidates: Array[Node3D] = []
		for grp in ["monster", "remote_player"]:
			for n in get_tree().get_nodes_in_group(grp):
				if n is Node3D and is_valid_combat_target(n as Node3D, true) and n.has_method("take_damage"):
					melee_candidates.append(n as Node3D)
		for m in melee_candidates:
			var to_m = (m.global_position - global_position)
			var dist = to_m.length()
			var is_hit: bool = false
			if b_class == "Thể Tu":
				# [TT-0] Hoành Tảo Thiên Quân: Quét ngang 360 độ tầm 2.8m (+1.0m khi cưỡi thú)
				is_hit = dist <= (2.8 + mount_reach_bonus)
			else:
				# [KT-0] & [LK-0]: Đánh định hướng phía trước mặt tầm 3.6m (+1.0m khi cưỡi thú)
				if dist <= (3.6 + mount_reach_bonus):
					var dot = forward.dot(to_m.normalized()) if dist > 0.1 else 1.0
					is_hit = (dot >= 0.1) or (m == current_target)
			if is_hit:
				if _is_target_player(m):
					m.call("take_damage", dmg, self)
				else:
					m.call("take_damage", dmg, self, false, _last_roll_was_crit)

# 2. CHIÊU 1 [Phím 1 / U] - Tối ưu tầm cho màn hình mobile (Kiếm Tu 10m; Luyện Đan/Luyện Khí/Trận Pháp 9m; Pháp Tu 4.2m–8.0m) + Tiến hóa Bậc I/II/III
func cast_skill_1():
	if current_state == State.DEAD:
		return
	if cd_skill1_timer > 0.0 or global_cast_cd > 0.0:
		if cd_skill1_timer <= 0.22 and global_cast_cd <= 0.28 and not auto_battle_enabled:
			_buffered_action_slot = 1
			_buffered_action_timer = 0.22
		return
	if not _check_can_cast_slot(1): return
	_set_mining_tool_active(false)
	cd_skill1_timer = get_skill_cd(CD_SKILL1, 1)
	global_cast_cd = GLOBAL_CAST_CD
	is_busy = true
	action_lock_timer = 0.24
	_busy_watchdog_timer = 0.90
	current_state = State.SPELL
	if anim_player:
		anim_player.speed_scale = 1.15

	var b_class = get_base_class()
	var evo: int = get_skill_evolution_level(1)
	var has_auto_lock: bool = b_class in ["Kiếm Tu", "Luyện Đan", "Luyện Khí", "Trận Pháp"]
	var lock_range: float = 10.0 if b_class == "Kiếm Tu" else 9.0
	var target: Node3D = find_nearest_monster(lock_range) if has_auto_lock else null
	if not target and is_valid_combat_target(current_target, true) and current_target.global_position.distance_to(global_position) <= 7.5:
		target = current_target
	if target:
		face_target_pos(target.global_position)
	var forward = get_player_forward()
	var shoot_dir = (target.global_position + Vector3(0, 0.9, 0) - (global_position + Vector3(0, 1.0, 0))).normalized() if target else forward

	var dmg: int = _calc_skill_dmg(1)
	var is_crit: bool = _last_roll_was_crit
	match b_class:
		"Kiếm Tu":
			_play_anim("sword_point", 0.05, true)
			SkillVFX3D.spawn_flying_sword(get_parent(), global_position, shoot_dir, Color(0.2, 0.8, 1.0), 14.0, 10.0, dmg, self, target, evo, is_crit)
			GameSFX.play("sfx_phi_kiem", -2.5)
		"Pháp Tu":
			_play_anim("sky_summon_ult", 0.05, true)
			var t_pos = _get_directional_impact_pos(4.2, 8.0)
			SkillVFX3D.spawn_lightning_strike(get_parent(), t_pos, dmg, null, 1.0, evo, self, is_crit)
			GameSFX.play("sfx_dan_loi", -1.5)
		"Thể Tu":
			_play_anim("overhead_slam", 0.05, true)
			SkillVFX3D.spawn_ground_slam(get_parent(), global_position, forward, dmg, evo, self, is_crit)
			GameSFX.play("sfx_phach_son_con", -1.5)
		"Luyện Đan":
			_play_anim("sword_point", 0.05, true)
			SkillVFX3D.spawn_fire_orb(get_parent(), global_position, shoot_dir, self, dmg, target, evo, is_crit)
			GameSFX.play("sfx_chan_hoa", -2.0)
		"Luyện Khí":
			_play_anim("spin_sweep", 0.05, true)
			SkillVFX3D.spawn_flying_hammer(get_parent(), global_position, shoot_dir, self, dmg, target, 9.0, 13.5, evo, is_crit)
			GameSFX.play("sfx_phi_chuy", -2.0)
		"Trận Pháp":
			_play_anim("sword_point", 0.05, true)
			SkillVFX3D.spawn_formation_disk(get_parent(), global_position, shoot_dir, self, dmg, target, Color(0.2, 0.95, 0.75), evo, is_crit)
			GameSFX.play("sfx_tran_an", -2.0)
	_broadcast_skill_vfx(1, b_class, global_position, shoot_dir, target.global_position if target else (global_position + forward * 5.0))

# 3. CHIÊU 2 [Phím 2 / I] - Tầm gọn 9.0m (Kiếm Tu) & 4.0m–7.8m (định hướng) + Tiến hóa Bậc I/II/III
func cast_skill_2():
	if current_state == State.DEAD:
		return
	if cd_skill2_timer > 0.0 or global_cast_cd > 0.0:
		if cd_skill2_timer <= 0.22 and global_cast_cd <= 0.28 and not auto_battle_enabled:
			_buffered_action_slot = 2
			_buffered_action_timer = 0.22
		return
	if not _check_can_cast_slot(2): return
	_set_mining_tool_active(false)
	cd_skill2_timer = get_skill_cd(CD_SKILL2, 2)
	global_cast_cd = GLOBAL_CAST_CD
	is_busy = true
	action_lock_timer = 0.25
	_busy_watchdog_timer = 0.90
	current_state = State.SPELL
	if anim_player:
		anim_player.speed_scale = 1.12

	var b_class = get_base_class()
	var evo: int = get_skill_evolution_level(2)
	var has_auto_lock: bool = (b_class == "Kiếm Tu")
	var target: Node3D = find_nearest_monster(9.0) if has_auto_lock else null
	if not target and is_valid_combat_target(current_target, true) and current_target.global_position.distance_to(global_position) <= 7.5:
		target = current_target
	if target:
		face_target_pos(target.global_position)
	var forward = get_player_forward()
	var shoot_dir = (target.global_position + Vector3(0, 0.9, 0) - (global_position + Vector3(0, 1.0, 0))).normalized() if target else forward

	var dmg: int = _calc_skill_dmg(2)
	var is_crit: bool = _last_roll_was_crit
	match b_class:
		"Kiếm Tu":
			_play_anim("sword_point", 0.05, true)
			SkillVFX3D.spawn_fan_swords(get_parent(), global_position, shoot_dir, Color(1.0, 0.85, 0.25), self, dmg, target, evo, is_crit)
			GameSFX.play("sfx_da_trong_kiem", -1.5)
		"Pháp Tu":
			_play_anim("sky_summon_ult", 0.05, true)
			var t_pos = _get_directional_impact_pos(4.0, 7.8)
			SkillVFX3D.spawn_frost_burst(get_parent(), t_pos, dmg, evo, self, is_crit)
			GameSFX.play("sfx_bang_suong", -1.5)
		"Thể Tu":
			_play_anim("power_up_buff", 0.06, true)
			buff_def_mult = 1.50 + float(evo) * 0.15
			buff_def_timer = 6.0 + float(evo) * 1.0
			SkillVFX3D.spawn_golden_body_buff(get_parent(), self, dmg, buff_def_timer, evo, is_crit)
			_apply_party_buff("def", buff_def_mult, buff_def_timer, "Kim Cang Thể")
			GameSFX.play("sfx_kim_cang_the", -1.5)
		"Luyện Đan":
			_play_anim("sky_summon_ult", 0.05, true)
			var t_pos = _get_directional_impact_pos(4.0, 7.8)
			SkillVFX3D.spawn_exploding_cauldron(get_parent(), t_pos, dmg, evo, self, is_crit)
			GameSFX.play("sfx_bao_dinh", -1.0)
		"Luyện Khí":
			_play_anim("overhead_slam", 0.05, true)
			SkillVFX3D.spawn_lightning_anvil(get_parent(), global_position, forward, dmg, evo, self, is_crit)
			GameSFX.play("sfx_loi_bua", -1.5)
		"Trận Pháp":
			_play_anim("sky_summon_ult", 0.05, true)
			var t_pos = _get_directional_impact_pos(4.0, 7.8)
			SkillVFX3D.spawn_binding_cage(get_parent(), t_pos, dmg, evo, self, is_crit)
			GameSFX.play("sfx_dinh_than_tran", -1.5)
	_broadcast_skill_vfx(2, b_class, global_position, shoot_dir, target.global_position if target else (global_position + forward * 4.2))

# 4. CHIÊU 3 [Phím 3 / O] - Tầm gọn 3.2m–6.8m & AoE 2.8m–4.0m + Tiến hóa Bậc I/II/III
func cast_skill_3():
	if current_state == State.DEAD:
		return
	if cd_skill3_timer > 0.0 or global_cast_cd > 0.0:
		if cd_skill3_timer <= 0.22 and global_cast_cd <= 0.28 and not auto_battle_enabled:
			_buffered_action_slot = 3
			_buffered_action_timer = 0.22
		return
	if not _check_can_cast_slot(3): return
	_set_mining_tool_active(false)
	cd_skill3_timer = get_skill_cd(CD_SKILL3, 3)
	global_cast_cd = GLOBAL_CAST_CD
	is_busy = true
	action_lock_timer = 0.25
	_busy_watchdog_timer = 0.90
	current_state = State.SPELL
	if anim_player:
		anim_player.speed_scale = 1.12

	var b_class = get_base_class()
	if b_class in ["Pháp Tu", "Thể Tu"] and is_valid_combat_target(current_target, true) and current_target.global_position.distance_to(global_position) <= 8.0:
		face_target_pos(current_target.global_position)
	var forward = get_player_forward()
	var evo: int = get_skill_evolution_level(3)
	var dmg: int = _calc_skill_dmg(3)
	var is_crit: bool = _last_roll_was_crit
	var aura_tick_dmg: int = maxi(10, int(round(float(dmg) * 0.10)))
	match b_class:
		"Kiếm Tu":
			_play_anim("sky_summon_ult", 0.05, true)
			SkillVFX3D.spawn_sword_array(get_parent(), global_position, 3.2, 4.5, maxi(12, int(round(float(dmg) / 8.0))), Color(0.2, 0.85, 0.7), evo, self, is_crit)
			GameSFX.play("sfx_kiem_tran", -1.5)
		"Pháp Tu":
			_play_anim("power_up_buff", 0.06, true)
			SkillVFX3D.spawn_fire_ring(get_parent(), self, 2.2, dmg, evo, is_crit)
			GameSFX.play("sfx_bat_quai_hoa", -1.5)
		"Thể Tu":
			_play_anim("savage_charge", 0.05, true)
			SkillVFX3D.spawn_savage_dash(get_parent(), global_position, forward, dmg, evo, self, is_crit)
			velocity += forward * (move_speed * 1.35)
			GameSFX.play("sfx_man_hoang_xung", -1.5)
		"Luyện Đan":
			_play_anim("power_up_buff", 0.06, true)
			buff_atk_mult = 1.40 + float(evo) * 0.10
			buff_atk_timer = 7.0 + float(evo) * 1.0
			SkillVFX3D.spawn_alchemy_buff(get_parent(), self, buff_atk_timer, evo, aura_tick_dmg, is_crit)
			_apply_party_buff("atk", buff_atk_mult, buff_atk_timer, "Cuồng Bạo Ấn")
			GameSFX.play("sfx_cuong_bao_an", -1.5)
		"Luyện Khí":
			_play_anim("power_up_buff", 0.06, true)
			var sh_pct: float = 0.30 + float(evo) * 0.08
			shield_hp = int(MAX_HP * sh_pct)
			shield_timer = 7.0 + float(evo) * 1.0
			SkillVFX3D.spawn_shield_barrier(get_parent(), self, shield_timer, evo, aura_tick_dmg, is_crit)
			show_floating_text(global_position, "Giáp Hộ Thân (+%d Giáp)" % shield_hp, Color(0.35, 0.9, 1.0))
			_apply_party_buff("shield", sh_pct, shield_timer, "Giáp Hộ Thân")
			GameSFX.play("sfx_giap_ho_than", -1.0)
		"Trận Pháp":
			_play_anim("power_up_buff", 0.06, true)
			var mp_pct: float = 0.25 + float(evo) * 0.075
			heal_mp(int(MAX_MP * mp_pct))
			SkillVFX3D.spawn_spirit_gathering(get_parent(), self, 5.0, evo, maxi(12, int(round(float(dmg) * 0.12))), is_crit)
			_apply_party_buff("mp", mp_pct, 0.0, "Tụ Linh Trận")
			GameSFX.play("sfx_tu_linh_tran", -1.5)
	_broadcast_skill_vfx(3, b_class, global_position, forward, global_position + forward * 3.5)

# 5. CHIÊU 4 [Phím 4 / P] - Đại Chiêu Tuyệt Kỹ: Tầm 4.0m–7.5m, bán kính 4.0m–5.0m trọn vẹn trong khung hình mobile + Tiến hóa Bậc I/II/III
func cast_skill_4():
	if current_state == State.DEAD:
		return
	if cd_skill4_timer > 0.0 or global_cast_cd > 0.0:
		if cd_skill4_timer <= 0.22 and global_cast_cd <= 0.28 and not auto_battle_enabled:
			_buffered_action_slot = 4
			_buffered_action_timer = 0.22
		return
	if not _check_can_cast_slot(4): return
	_set_mining_tool_active(false)
	cd_skill4_timer = get_skill_cd(CD_SKILL4, 4)
	global_cast_cd = GLOBAL_CAST_CD
	is_busy = true
	action_lock_timer = 0.28
	_busy_watchdog_timer = 0.95
	current_state = State.SPELL
	if anim_player:
		anim_player.speed_scale = 1.08
	_play_anim("sky_summon_ult", 0.06, true)

	var evo: int = get_skill_evolution_level(4)
	var impact_pos = _get_directional_impact_pos(4.0, 7.5)
	var dmg: int = _calc_skill_dmg(4)
	var is_crit: bool = _last_roll_was_crit
	var b_class = get_base_class()
	match b_class:
		"Kiếm Tu":
			SkillVFX3D.spawn_colossal_greatsword(get_parent(), impact_pos, 4.0, dmg, Color(1.0, 0.45, 0.15), evo, self, is_crit)
			GameSFX.play("sfx_khai_thien_mon", -0.5)
		"Pháp Tu":
			SkillVFX3D.spawn_ancient_thunder(get_parent(), impact_pos, dmg, evo, self, is_crit)
			GameSFX.play("sfx_thai_co_loi", -0.5)
		"Thể Tu":
			SkillVFX3D.spawn_colossal_staff(get_parent(), impact_pos, dmg, evo, self, is_crit)
			GameSFX.play("sfx_dinh_hai_cham", 0.0)
		"Luyện Đan":
			var hp_pct: float = 0.35 + float(evo) * 0.075
			heal_hp(int(MAX_HP * hp_pct), false)
			_apply_party_buff("hp", hp_pct, 0.0, "Vạn Linh Sen")
			SkillVFX3D.spawn_medicine_lotus(get_parent(), impact_pos, dmg, evo, self, is_crit)
			GameSFX.play("sfx_van_linh_sen", -1.0)
		"Luyện Khí":
			SkillVFX3D.spawn_thousand_weapons(get_parent(), impact_pos, dmg, evo, self, is_crit)
			GameSFX.play("sfx_van_binh", -0.5)
		"Trận Pháp":
			SkillVFX3D.spawn_nine_pillars(get_parent(), impact_pos, dmg, evo, self, is_crit)
			GameSFX.play("sfx_cuu_cung_sat", -0.5)
	_broadcast_skill_vfx(4, b_class, global_position, get_player_forward(), impact_pos)

func _apply_party_buff(buff_type: String, value: float, duration: float, skill_name: String = "") -> void:
	var pm = get_node_or_null("/root/PartyManager")
	if not pm or not pm.has_method("is_party_member"):
		return
	# 1. Phát sóng Buff / Hồi phục cho đồng đội ONLINE trong Tổ Đội qua Server!
	if pm.has_method("is_in_party") and bool(pm.call("is_in_party")):
		var nm_b := get_node_or_null("/root/NetworkManager")
		if nm_b and nm_b.has_method("send_party_buff"):
			nm_b.call("send_party_buff", buff_type, value, duration, skill_name, global_position)
	# 2. Áp dụng trực tiếp cho đồng hành local (nếu có)
	for p in get_tree().get_nodes_in_group("player"):
		if not is_instance_valid(p) or p == self or not (p is Node3D):
			continue
		if not pm.call("is_party_member", p):
			continue
		if global_position.distance_to((p as Node3D).global_position) > 14.0:
			continue
		match buff_type:
			"atk":
				p.set("buff_atk_mult", value)
				p.set("buff_atk_timer", duration)
			"def":
				p.set("buff_def_mult", value)
				p.set("buff_def_timer", duration)
			"shield":
				var sh: int = int(float(p.get("MAX_HP")) * value)
				p.set("shield_hp", sh)
				p.set("shield_timer", duration)
			"mp":
				if p.has_method("heal_mp"):
					p.call("heal_mp", int(float(p.get("MAX_MP")) * value))
			"hp":
				if p.has_method("heal_hp"):
					p.call("heal_hp", int(float(p.get("MAX_HP")) * value), false)

## Nhận Buff kỹ năng / Hồi HP / MP / Giáp từ đồng đội ONLINE trong Tổ Đội
func receive_network_party_buff(_from_peer_id: int, from_name: String, buff_type: String, value: float, duration: float, skill_name: String = "") -> void:
	if current_state == State.DEAD:
		return
	var s_lbl: String = skill_name if not skill_name.is_empty() else "Tiên Pháp"
	match buff_type:
		"atk":
			buff_atk_mult = maxf(buff_atk_mult, value)
			buff_atk_timer = maxf(buff_atk_timer, duration)
			SkillVFX3D.spawn_alchemy_buff(get_parent(), self, duration, 0)
			show_floating_text(global_position, "⚔ +%d%% ATK (%s · %s)" % [int(round((value - 1.0) * 100.0)), s_lbl, from_name], Color(1.0, 0.72, 0.28))
		"def":
			buff_def_mult = maxf(buff_def_mult, value)
			buff_def_timer = maxf(buff_def_timer, duration)
			SkillVFX3D.spawn_golden_body_buff(get_parent(), self, 0, duration, 0)
			show_floating_text(global_position, "🛡 +%d%% DEF (%s · %s)" % [int(round((value - 1.0) * 100.0)), s_lbl, from_name], Color(1.0, 0.88, 0.36))
		"shield":
			var sh: int = maxi(1, int(float(MAX_HP) * value))
			shield_hp = maxi(shield_hp, sh)
			shield_timer = maxf(shield_timer, duration)
			SkillVFX3D.spawn_shield_barrier(get_parent(), self, duration, 0)
			show_floating_text(global_position, "🛡 +%d Giáp (%s · %s)" % [sh, s_lbl, from_name], Color(0.35, 0.92, 1.0))
		"mp":
			var mp_gain: int = maxi(1, int(float(MAX_MP) * value))
			heal_mp(mp_gain)
			SkillVFX3D.spawn_spirit_gathering(get_parent(), self, 3.5, 0)
			show_floating_text(global_position, "💧 +%d MP (%s · %s)" % [mp_gain, s_lbl, from_name], Color(0.40, 0.85, 1.0))
		"hp":
			var hp_gain: int = maxi(1, int(float(MAX_HP) * value))
			heal_hp(hp_gain, false)
			show_floating_text(global_position, "💚 +%d HP (%s · %s)" % [hp_gain, s_lbl, from_name], Color(0.35, 1.0, 0.58))
	_sync_network_vitals(true)

func perform_spell():
	cast_skill_1()

func perform_mine():
	if is_busy: return
	if is_mounted_beast: dismount_beast(true)
	if is_meditating: stop_meditation()
	is_busy = true
	_busy_watchdog_timer = 2.2
	current_state = State.MINE
	_set_mining_tool_active(true)
	_play_anim("mine")

func perform_gather():
	if is_busy: return
	if is_mounted_beast: dismount_beast(true)
	if is_meditating: stop_meditation()
	is_busy = true
	_busy_watchdog_timer = 2.2
	current_state = State.GATHER
	_set_mining_tool_active(false)
	_play_anim("gather")

func perform_hurt():
	if current_state in [State.DEAD, State.ATTACK, State.SPELL]:
		return
	is_busy = true
	action_lock_timer = 0.18
	_busy_watchdog_timer = 0.55
	current_state = State.HURT
	_set_mining_tool_active(false)
	_play_anim("hit", 0.04, true)

func perform_death():
	if current_state == State.DEAD:
		current_state = State.IDLE
		is_busy = false
		_set_mining_tool_active(false)
		_play_anim("idle")
		return
	is_busy = true
	current_state = State.DEAD
	_set_mining_tool_active(false)
	_play_anim("death")

func toggle_meditation():
	toggle_meditate()

func stop_meditation(silent: bool = false):
	_auto_meditate_recovering = false
	if current_state == State.MEDITATE or is_meditating:
		is_meditating = false
		current_state = State.IDLE
		is_busy = false
		SkillVFX3D.stop_meditation_aura(self)
		GameSFX.set_meditation_bgm(false)
		_play_anim("idle")
		if not silent:
			show_floating_text(global_position, "Thu công xuất quan!", Color(0.95, 0.85, 0.45))

func toggle_meditate():
	if current_state == State.DEAD:
		return
	_set_mining_tool_active(false)
	if is_mounted_beast:
		dismount_beast(true)
	if is_flying:
		toggle_flight()
	if current_state == State.MEDITATE:
		stop_meditation()
	else:
		is_meditating = true
		cong_phap_timer = 0.0
		current_state = State.MEDITATE
		is_busy = true
		_play_anim("meditate")
		var in_central_city: bool = Vector2(global_position.x, global_position.z).length() <= 28.0 and get_tree().current_scene and get_tree().current_scene.scene_file_path.ends_with("map_tien_thanh.tscn")
		SkillVFX3D.spawn_meditation_aura(self, in_central_city)
		GameSFX.play("sfx_tu_linh_tran", -7.0)
		GameSFX.set_meditation_bgm(true)
		show_floating_text(global_position, "✦ Bắt đầu Tọa Thiền Tu Luyện...", Color(0.35, 0.95, 1.0))

func perform_jump() -> bool:
	if Engine.is_editor_hint() or current_state == State.DEAD or is_flying:
		return false
	if _jump_retrigger_timer > 0.0:
		return false

	# Cho phép nhấn Space cắt Tọa Thiền / Khai Thác / Đuôi chiêu để bật nhảy ngay
	if current_state == State.MEDITATE or is_meditating:
		stop_meditation()
	elif is_busy:
		if current_state in [State.MINE, State.GATHER]:
			is_busy = false
			_set_mining_tool_active(false)
		elif action_lock_timer <= 0.0 and current_state in [State.ATTACK, State.SPELL, State.HURT]:
			is_busy = false
		else:
			return false

	if is_on_floor() and velocity.y <= 0.1:
		jumps_used = 0
	var can_ground_jump: bool = is_on_floor() or coyote_timer > 0.0
	var is_double_jump: bool = false

	if can_ground_jump and jumps_used == 0:
		jumps_used = 1
		coyote_timer = 0.0
		velocity.y = jump_velocity
	elif jumps_used < max_jumps:
		jumps_used = max_jumps
		is_double_jump = true
		velocity.y = double_jump_velocity
	else:
		jump_buffer_timer = 0.12
		return false

	_jump_retrigger_timer = 0.08
	jump_buffer_timer = 0.0
	floor_snap_length = 0.0
	_set_mining_tool_active(false)
	current_state = State.JUMP

	if is_mounted_beast:
		# Thú cưỡi chạy đất & thần thú đều có hoạt ảnh nhảy vọt khi nhấn Space!
		_play_beast_mount_anim("jump", true)
		_play_rider_seat_anim()
	else:
		if anim_player:
			anim_player.speed_scale = 1.18 if is_double_jump else 1.05
		_play_anim("jump", 0.05, true)

	if get_parent():
		SkillVFX3D.spawn_jump_ring(get_parent(), global_position, is_double_jump)
	var nm_j := get_node_or_null("/root/NetworkManager")
	if nm_j and nm_j.has_method("is_online_connected") and nm_j.call("is_online_connected") == true and not bool(nm_j.get("is_server")):
		nm_j.call("send_skill_vfx", "jump_ring_double" if is_double_jump else "jump_ring", global_position, get_player_forward(), global_position)
	var nm_jmp := get_node_or_null("/root/NetworkManager")
	if nm_jmp and nm_jmp.has_method("send_skill_vfx"):
		nm_jmp.call("send_skill_vfx", "jump_ring_double" if is_double_jump else "jump_ring", global_position, get_player_forward(), global_position)
	GameSFX.play("sfx_palm_cast", -8.0 if is_double_jump else -11.0, 0.14)
	return true

func get_shift_action_tier() -> String:
	return "fly_descend" if is_flying else "ground_dodge"

func perform_dodge() -> bool:
	if Engine.is_editor_hint() or current_state == State.DEAD or is_flying or _flight_dodge_guard_timer > 0.0:
		return false
	if cd_dodge_timer > 0.0 or _dodge_active_timer > 0.0:
		return false

	# Hủy sạch tọa thiền / khai thác / đuôi ra đòn để lướt né ngay lập tức
	if current_state == State.MEDITATE or is_meditating:
		stop_meditation(true)
	if auto_path_active:
		stop_auto_path()
	is_busy = false
	action_lock_timer = 0.0
	_busy_watchdog_timer = 0.0
	_buffered_action_slot = -1
	_buffered_action_timer = 0.0
	_set_mining_tool_active(false)
	if anim_player:
		anim_player.speed_scale = 1.0

	var mv := _get_input_move_vector()
	var dir := Vector3(mv.x, 0.0, mv.z)
	if dir.length_squared() < 0.01:
		dir = get_player_forward()
		dir.y = 0.0
	_dodge_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	rotation.y = atan2(_dodge_dir.x, _dodge_dir.z)

	cd_dodge_timer = CD_DODGE
	dodge_iframe_timer = DODGE_IFRAME_SEC
	_dodge_active_timer = DODGE_DURATION
	current_state = State.RUN
	if is_mounted_beast:
		_play_beast_mount_anim("run", true)
		_play_rider_seat_anim()
	else:
		_play_anim("savage_charge", 0.04, true)
	if get_parent():
		SkillVFX3D.spawn_jump_ring(get_parent(), global_position + Vector3(0.0, 0.15, 0.0), true)
	var nm_d := get_node_or_null("/root/NetworkManager")
	if nm_d and nm_d.has_method("send_skill_vfx"):
		nm_d.call("send_skill_vfx", "jump_ring_double", global_position + Vector3(0.0, 0.15, 0.0), _dodge_dir, global_position + _dodge_dir * 4.0)
	_sync_network_transform(0.0, true)
	GameSFX.play("sfx_palm_cast", -6.0, 0.12)
	return true

func _on_animation_finished(_anim_name: String):
	if anim_player:
		anim_player.speed_scale = 1.0
	_set_mining_tool_active(false)
	if current_state == State.DEAD:
		return
	if current_state == State.JUMP:
		if not is_on_floor():
			return
		var mv := _get_input_move_vector()
		if mv != Vector3.ZERO:
			current_state = State.RUN
			_play_anim("run", 0.1)
		else:
			current_state = State.IDLE
			_play_anim("idle", 0.1)
		return
	is_busy = false
	if is_mounted_beast:
		if is_flying:
			current_state = State.FLY
			_play_beast_mount_anim("fly")
		else:
			var mv_m := _get_input_move_vector()
			current_state = State.RUN if mv_m != Vector3.ZERO else State.IDLE
			if not (_beast_cur_anim in ["attack", "skill"]):
				_play_beast_mount_anim("run" if mv_m != Vector3.ZERO else "idle")
		_play_rider_seat_anim()
		return
	if is_flying:
		current_state = State.FLY
		_play_anim("fly_cloud", 0.2)
	elif not is_on_floor() and current_state != State.MEDITATE:
		current_state = State.JUMP
		_play_anim("jump", 0.1)
		if anim_player and anim_player.is_playing():
			anim_player.seek(0.45, true)
	elif current_state != State.MEDITATE:
		current_state = State.IDLE
		_play_anim("idle")

func _change_state(new_state: State, anim_name: String):
	if current_state != new_state:
		current_state = new_state
		_play_anim(anim_name)

func _play_anim(anim_name: String, blend: float = -1.0, force_restart: bool = false):
	if not anim_player: return
	var eff_anim_name := anim_name
	if is_mounted_beast:
		var wide: bool = bool(beast_mount_cfg.get("wide_legs", false))
		if anim_name in ["slash", "overhead_slam", "spin_sweep", "savage_charge"]:
			eff_anim_name = "ride_attack_wide" if wide else "ride_attack"
			if not is_flying:
				_play_beast_mount_anim("attack", true)
		elif anim_name in ["spell_cast", "palm_push", "sword_point", "power_up_buff", "sky_summon_ult"]:
			eff_anim_name = "ride_cast_wide" if wide else "ride_cast"
			if not is_flying:
				_play_beast_mount_anim("skill", true)
		elif anim_name in ["idle", "run", "walk", "jump", "fly_cloud"]:
			eff_anim_name = "ride_beast_wide" if wide else "ride_beast"
	var real_anim = MESHY_ANIM_NAMES.get(eff_anim_name, eff_anim_name)
	var anim_changed: bool = (_current_anim_name != eff_anim_name)
	_current_anim_name = eff_anim_name
	if anim_changed and is_inside_tree():
		_sync_network_transform(0.0, true)

	if anim_player.has_animation(real_anim):
		var b = anim_blend_time if blend < 0.0 else blend
		if force_restart:
			anim_player.stop()
			anim_player.play(real_anim, b)
			anim_player.seek(0.0, true)
		else:
			anim_player.play(real_anim, b)

# ==============================================================================
# HỆ THỐNG TREO MÁY (AUTO-BATTLE), TỰ UỐNG ĐAN, DẪN ĐƯỜNG 3D & LINH SỦNG TRỢ CHIẾN
# ==============================================================================
func toggle_auto_battle() -> void:
	auto_battle_enabled = not auto_battle_enabled
	_auto_meditate_recovering = false
	if auto_battle_enabled:
		if is_flying:
			toggle_flight()
		if is_meditating:
			stop_meditation()
		if auto_path_active:
			stop_auto_path()
		GameSFX.play("rune", -4.0)
		var scan_r: int = int(round(get_auto_battle_scan_radius()))
		show_floating_text(global_position, "⚔ Bật Auto (Tầm quét %dm < Sương Mù · <10%% HP/MP tự tọa thiền)" % scan_r, Color(0.35, 1.0, 0.65))
	else:
		GameSFX.play("equip", -6.0)
		show_floating_text(global_position, "⏹ Đã tắt Tự Động Chiến Đấu", Color(0.88, 0.88, 0.94))

func get_auto_battle_scan_radius() -> float:
	var default_radius: float = 18.0
	if not is_inside_tree():
		return default_radius
	var sc := get_tree().current_scene
	if not sc:
		return default_radius
	var we := sc.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if not is_instance_valid(we):
		for n in sc.get_children():
			if n is WorldEnvironment:
				we = n as WorldEnvironment
				break
	if is_instance_valid(we) and we.environment != null:
		var env: Environment = we.environment
		if env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH and env.fog_depth_begin > 0.0:
			# Luôn giữ bán kính quét Auto nhỏ hơn bán kính sương mù hiện hành
			var margin: float = maxf(4.0, env.fog_depth_begin * 0.22)
			var upper: float = maxf(6.0, minf(20.0, env.fog_depth_begin - 2.0))
			var lower: float = minf(10.0, upper)
			return clampf(env.fog_depth_begin - margin, lower, upper)
	return default_radius

func _start_auto_meditation(low_hp: bool, low_mp: bool) -> void:
	if current_state == State.MEDITATE or is_meditating:
		_auto_meditate_recovering = true
		return
	toggle_meditate()
	if current_state == State.MEDITATE or is_meditating:
		_auto_meditate_recovering = true
		var reason: String = "HP & MP" if (low_hp and low_mp) else ("HP" if low_hp else "Năng Lượng/MP")
		show_floating_text(global_position, "🧘 %s dưới 10%% — Tự ngồi tu luyện hồi phục!" % reason, Color(0.35, 0.95, 1.0))

func _get_char_ui_ref() -> Node:
	var sc := get_tree().current_scene if is_inside_tree() else null
	if not sc:
		return null
	var ui := sc.get_node_or_null("CharacterUI")
	if not ui:
		ui = sc.find_child("CharacterUI", true, false)
	return ui

func _tick_auto_potion(delta: float) -> void:
	if _auto_pill_cd > 0.0:
		_auto_pill_cd = maxf(0.0, _auto_pill_cd - delta)
	if _auto_no_pill_warn_cd > 0.0:
		_auto_no_pill_warn_cd = maxf(0.0, _auto_no_pill_warn_cd - delta)
	if not auto_battle_enabled or current_state == State.DEAD or _auto_pill_cd > 0.0:
		return
	var ui := _get_char_ui_ref()
	if not ui or not ui.has_method("quick_consume_pill"):
		return
	var hp_ratio: float = float(current_hp) / maxf(1.0, float(MAX_HP))
	var mp_ratio: float = float(current_mp) / maxf(1.0, float(MAX_MP))
	var missing_hp: bool = false
	if hp_ratio <= auto_hp_threshold:
		if ui.call("quick_consume_pill", "hp_restore", true) == true:
			_auto_pill_cd = 1.6
			return
		missing_hp = true
	var missing_mp: bool = false
	if mp_ratio <= auto_mp_threshold and not is_mp_recovery_blocked():
		if ui.call("quick_consume_pill", "mp_restore", true) == true:
			_auto_pill_cd = 1.6
			return
		missing_mp = true
	if missing_hp or missing_mp:
		_auto_pill_cd = 2.0
		if _auto_no_pill_warn_cd <= 0.0:
			_auto_no_pill_warn_cd = 20.0
			if missing_hp:
				show_floating_text(global_position, "Hết Đan Hồi HP trong túi!", Color(1.0, 0.55, 0.35))
			else:
				show_floating_text(global_position, "Hết Đan Hồi MP trong túi!", Color(0.55, 0.80, 1.0))

func _compute_auto_battle_move_and_cast(delta: float) -> Vector3:
	if _auto_cast_cd > 0.0:
		_auto_cast_cd = maxf(0.0, _auto_cast_cd - delta)
	# HP hoặc Năng Lượng/MP dưới 10%: tự chuyển sang ngồi tu luyện hồi phục (nếu không vừa bị đánh / không trong Lôi Đài)
	var hp_ratio: float = float(current_hp) / maxf(1.0, float(MAX_HP))
	var mp_ratio: float = float(current_mp) / maxf(1.0, float(MAX_MP))
	var need_hp_meditate: bool = hp_ratio < 0.10
	var need_mp_meditate: bool = (mp_ratio < 0.10) and not is_mp_recovery_blocked()
	if (need_hp_meditate or need_mp_meditate) and _auto_meditate_hit_cd <= 0.0 and not is_in_arena and not _is_in_active_duel():
		_start_auto_meditation(need_hp_meditate, need_mp_meditate)
		return Vector3.ZERO
	if Global.is_in_safe_zone and not is_in_arena and not _is_in_active_duel():
		return Vector3.ZERO
	var scan_r: float = get_auto_battle_scan_radius()
	var target: Node3D = null
	if is_valid_combat_target(current_target, true) and current_target.global_position.distance_to(global_position) <= scan_r:
		target = current_target
	else:
		if is_instance_valid(current_target):
			current_target = null
		target = find_nearest_monster(scan_r)
		if is_instance_valid(target):
			current_target = target
	if not is_instance_valid(target):
		return Vector3.ZERO

	var to_t: Vector3 = target.global_position - global_position
	to_t.y = 0.0
	var dist: float = to_t.length()
	var b_class: String = get_base_class()
	var is_ranged: bool = b_class in ["Pháp Tu", "Luyện Đan", "Trận Pháp"]
	var pref_range: float = 7.2 if is_ranged else 2.8
	if dist > pref_range:
		return to_t.normalized()

	# Đã trong tầm đánh: xoay mặt & tự xả chiêu ưu tiên 4 -> 3 -> 2 -> 1 -> Đánh thường
	face_target_pos(target.global_position)
	if not is_busy and _auto_cast_cd <= 0.0:
		var tried_cast: bool = false
		var slot_cds: Array[float] = [cd_attack_timer, cd_skill1_timer, cd_skill2_timer, cd_skill3_timer, cd_skill4_timer]
		if global_cast_cd <= 0.0:
			var pm_ab := get_node_or_null("/root/PartyManager")
			var in_party_ab: bool = pm_ab != null and pm_ab.has_method("is_in_party") and bool(pm_ab.call("is_in_party"))
			for slot in [4, 3, 2, 1]:
				# Tránh lãng phí chiêu hồi MP thuần (Trận Pháp Chiêu 3) khi MP còn >85% lúc đánh đơn
				if slot == 3 and b_class == "Trận Pháp" and mp_ratio > 0.85 and not in_party_ab:
					continue
				# Tránh xả đè Kim Cang Thần Thể (Thể Tu Chiêu 2) khi giáp buff vẫn còn hiệu lực
				if slot == 2 and b_class == "Thể Tu" and buff_def_timer > 1.0:
					continue
				if is_skill_unlocked(slot) and slot_cds[slot] <= 0.0 and current_mp >= get_skill_mp_cost(slot):
					cast_skill(slot)
					tried_cast = true
					break
		if not tried_cast and cd_attack_timer <= 0.0 and global_cast_cd <= 0.15 and current_mp >= get_skill_mp_cost(0):
			perform_attack()
			tried_cast = true
		if tried_cast:
			_auto_cast_cd = 0.30
	return Vector3.ZERO

# --- DẪN ĐƯỜNG NHIỆM VỤ TỰ ĐỘNG (AUTO-PATH + MŨI TÊN 3D HOÀNG KIM) ---
func start_auto_path_to(target_pos: Vector3, label: String = "") -> void:
	if is_meditating:
		stop_meditation()
	if auto_battle_enabled:
		auto_battle_enabled = false
	auto_path_active = true
	auto_path_target = target_pos
	auto_path_label = label
	_ensure_nav_arrow_3d()
	if is_instance_valid(_nav_arrow_3d):
		_nav_arrow_3d.visible = true
	GameSFX.play("rune", -5.0)
	var tag := label if not label.is_empty() else "Mục tiêu"
	show_floating_text(global_position, "🧭 Đang dẫn đường tới: %s" % tag, Color(1.0, 0.90, 0.40))

func stop_auto_path() -> void:
	auto_path_active = false
	auto_path_label = ""
	if is_instance_valid(_nav_arrow_3d):
		_nav_arrow_3d.visible = false

func start_quest_auto_path(quest_dict: Dictionary) -> bool:
	var sc := get_tree().current_scene if is_inside_tree() else null
	if not sc:
		return false
	var q_type: String = str(quest_dict.get("type", ""))
	var q_name: String = str(quest_dict.get("name", "Nhiệm Vụ"))
	var target_node: Node3D = null
	var target_label: String = q_name

	# 1. Tìm NPC / Đài phù hợp nếu đang ở Tiên Thành hoặc nhiệm vụ NPC/Luyện chế/Độ kiếp
	var keyword: String = ""
	if q_type in ["craft", "craft_pill", "luyen_dan"] or "Luyện Đan" in q_name or "Đan" in q_name or "Luyện Chế" in q_name:
		keyword = "đan"
	elif q_type in ["craft_gear", "luyen_khi", "enhance"] or "Luyện Khí" in q_name or "Rèn" in q_name:
		keyword = "rèn"
	elif q_type in ["craft_array", "luyen_tran"] or "Trận" in q_name:
		keyword = "trận"
	elif q_type in ["buy", "sell", "bounty"] or "Phường Thị" in q_name:
		keyword = "phường"
	elif q_type in ["arena", "pvp"] or "Lôi Đài" in q_name:
		keyword = "lôi đài"
	elif q_type in ["realm", "tribulation", "breakthrough"] or "Độ Kiếp" in q_name or "Lôi Kiếp" in q_name:
		var lkd := sc.find_child("LoiKiepDai3D", true, false)
		if lkd is Node3D:
			target_node = lkd as Node3D
			target_label = "Lôi Kiếp Đài"

	if target_node == null and not keyword.is_empty():
		for npc in get_tree().get_nodes_in_group("npc"):
			if is_instance_valid(npc) and npc is Node3D:
				var nm: String = (str(npc.name) + " " + str(npc.get("npc_name")) + " " + str(npc.get("npc_role"))).to_lower()
				if keyword in nm:
					target_node = npc as Node3D
					target_label = str(npc.get("npc_name")) if npc.get("npc_name") != null else str(npc.name)
					break

	# 2. Nhiệm vụ đánh quái / Boss / Khai thác (hỗ trợ cả group gather_nodes trên tất cả các đảo)
	if target_node == null and q_type in ["gather", "mine", "herb"]:
		var candidates: Array = []
		candidates.append_array(get_tree().get_nodes_in_group("gather_nodes"))
		var g_grp := sc.get_node_or_null("=== MO_KHAI_THAC_TAI_NGUYEN_3D ===")
		if g_grp:
			for c_node in g_grp.get_children():
				if not candidates.has(c_node):
					candidates.append(c_node)
		var best_d: float = 99999.0
		for g in candidates:
			if is_instance_valid(g) and g is Node3D and (g as Node3D).visible and not bool(g.get("is_depleted")):
				var d: float = (g as Node3D).global_position.distance_to(global_position)
				if d < best_d:
					best_d = d
					target_node = g as Node3D
					var r_t := str(g.get("resource_type"))
					target_label = "Mỏ " + r_t if not r_t.is_empty() else "Mỏ Tài Nguyên"

	if target_node == null and (q_type in ["kill", "kill_monster", "kill_boss", "combat"] or not Global.is_in_safe_zone):
		var m := find_nearest_monster(95.0)
		if is_instance_valid(m):
			target_node = m
			target_label = get_target_display_name(m)

	# 3. Nếu đang ở Tiên Thành và nhiệm vụ yêu cầu ra Bí Cảnh -> dẫn thẳng tới Đại Truyền Tống Trận!
	if target_node == null:
		var portal := sc.find_child("CongDichChuyen3D", true, false)
		if portal is Node3D:
			target_node = portal as Node3D
			target_label = "Đại Truyền Tống Trận (Vào Bí Cảnh)"

	if target_node == null:
		return false
	start_auto_path_to(target_node.global_position, target_label)
	return true

func _compute_auto_path_move() -> Vector3:
	var to_p: Vector3 = auto_path_target - global_position
	to_p.y = 0.0
	var dist: float = to_p.length()
	if dist <= 2.6:
		var arrived_lbl := auto_path_label
		stop_auto_path()
		show_floating_text(global_position, "✦ Đã tới: %s!" % arrived_lbl, Color(0.45, 1.0, 0.65))
		return Vector3.ZERO
	return to_p.normalized()

func _ensure_nav_arrow_3d() -> void:
	if is_instance_valid(_nav_arrow_3d):
		return
	var holder := Node3D.new()
	holder.name = "QuestNavArrow3D"
	holder.position = Vector3(0.0, 0.28, 0.0)
	holder.visible = false
	add_child(holder)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.88, 0.25, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.82, 0.18)
	mat.emission_energy_multiplier = 2.4
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var tip := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.55, 0.72, 0.14)
	tip.mesh = pm
	tip.material_override = mat
	tip.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	tip.position = Vector3(0.0, 0.0, 1.55)
	holder.add_child(tip)
	_nav_arrow_3d = holder

func _update_nav_arrow_3d(_delta: float) -> void:
	if not auto_path_active or not is_instance_valid(_nav_arrow_3d):
		return
	var diff: Vector3 = auto_path_target - global_position
	diff.y = 0.0
	if diff.length_squared() > 0.01:
		var world_yaw: float = atan2(diff.x, diff.z)
		_nav_arrow_3d.rotation.y = world_yaw - rotation.y
	_nav_arrow_3d.position.y = 0.28 + sin(Time.get_ticks_msec() * 0.006) * 0.08

# --- HIỆU ỨNG PHÁT SÁNG 3D TINH TẾ CHO VŨ KHÍ & Y PHỤC THEO CẤP CƯỜNG HÓA (+5 / +9 / +12 / +15) ---
func _update_weapon_enhance_glow() -> void:
	if is_instance_valid(_weapon_enhance_glow_node):
		_weapon_enhance_glow_node.queue_free()
		_weapon_enhance_glow_node = null
	if is_instance_valid(equipped_weapon_node):
		SkillVFX3D.clear_weapon_enhance_glow(equipped_weapon_node)
	var glow_info := VatPham.get_enhance_glow_info(equipped_phap_bao)
	var tier: int = int(glow_info.get("tier", 0))
	if tier <= 0 or not is_instance_valid(equipped_weapon_node):
		return
	var col: Color = glow_info["color"]
	_weapon_enhance_glow_node = SkillVFX3D.apply_weapon_enhance_glow(
		equipped_weapon_node, col, tier, float(glow_info.get("energy", 1.2)), bool(glow_info.get("particles", false))
	)

func _update_outfit_enhance_glow() -> void:
	if is_instance_valid(_outfit_enhance_glow_node):
		_outfit_enhance_glow_node.queue_free()
		_outfit_enhance_glow_node = null
	var model_root := get_node_or_null("Model") as Node3D
	if not is_instance_valid(model_root):
		return
	SkillVFX3D.clear_outfit_enhance_glow(model_root, equipped_weapon_node)
	var glow_info := VatPham.get_enhance_glow_info(equipped_y_phuc)
	var tier: int = int(glow_info.get("tier", 0))
	if tier <= 0:
		return
	var model_path: String = CHARACTER_MODELS.get(character_class, "res://assets_3d/nam.glb")
	var col: Color = glow_info["color"]
	_outfit_enhance_glow_node = SkillVFX3D.apply_outfit_enhance_glow(
		model_root, model_path, equipped_weapon_node, col, tier, bool(glow_info.get("particles", false))
	)

# --- LINH SỦNG TRỢ CHIẾN 3D (CÓ HP, HỒI SINH 30S & DÙNG ĐẦY ĐỦ KỸ NĂNG NHƯ QUÁI VẬT) ---
func summon_companion_pet(mount_id: String) -> bool:
	var cfg := BiCanhConfig.get_mount_info(mount_id)
	if cfg.is_empty():
		return false
	if not (mount_id in Global.unlocked_mounts) and not test_unlock_all_skills:
		show_floating_text(global_position, "🔒 Chưa thu phục Linh Thú này!", Color(1.0, 0.45, 0.35))
		return false
	if companion_pet_revive_cd > 0.0:
		show_floating_text(global_position, "⏳ Linh Sủng đang hồi phục trọng thương (còn %.0fs)!" % ceil(companion_pet_revive_cd), Color(1.0, 0.65, 0.32))
		return false
	if is_mounted_beast and Global.active_mount_id == mount_id:
		dismount_beast(true)
	dismiss_companion_pet()
	var parent_n := get_parent()
	if not parent_n:
		return false

	var pet_root := Node3D.new()
	pet_root.name = "CompanionPet3D_" + mount_id
	pet_root.set_meta("mount_id", mount_id)
	pet_root.set_meta("owner_player", self)
	var glb_path: String = str(cfg.get("model_path", cfg.get("model", "")))
	if not glb_path.is_empty() and ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed:
			var inst := packed.instantiate() as Node3D
			var pet_sc: float = clampf(float(cfg.get("mount_scale", 1.0)) * 0.50, 0.38, 0.72)
			inst.scale = Vector3.ONE * pet_sc
			pet_root.add_child(inst)
			var p_skel := _find_skeleton(inst)
			var p_anim := _find_animation_player(inst)
			if not p_anim:
				p_anim = AnimationPlayer.new()
				p_anim.name = "CompanionPetAnimPlayer"
				inst.add_child(p_anim)
			p_anim.root_node = NodePath("..")
			if p_skel:
				BeastAnimations3D.install_beast_animations(p_anim, p_skel, mount_id)
			_companion_pet_anim = p_anim

	var lv: int = clampi(int(Global.mount_upgrade_levels.get(mount_id, 1)), 1, Global.MAX_MOUNT_LEVEL)
	companion_pet_max_hp = maxi(160, int(round(float(MAX_HP) * (0.62 + float(lv - 1) * 0.022))))
	companion_pet_hp = companion_pet_max_hp

	var pet_lbl := Label3D.new()
	pet_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pet_lbl.position = Vector3(0.0, 1.55, 0.0)
	pet_lbl.font_size = 20
	pet_lbl.outline_size = 5
	pet_lbl.modulate = Color(0.55, 1.0, 0.78)
	pet_lbl.outline_modulate = Color.BLACK
	pet_root.add_child(pet_lbl)
	_companion_pet_hp_lbl = pet_lbl

	parent_n.add_child(pet_root)
	pet_root.global_position = global_position + Vector3(1.8, 0.0, -1.2)
	_companion_pet_node = pet_root
	companion_pet_id = mount_id
	_companion_pet_atk_cd = 0.6
	_companion_pet_skill_cd = 2.2
	Global.active_companion_pet_id = mount_id
	_update_companion_pet_label()
	GameSFX.play("rune", -3.0)
	SkillVFX3D.spawn_explosion(parent_n, pet_root.global_position, Color(0.45, 1.0, 0.75), 1.8)
	show_floating_text(global_position, "🐾 Triệu hồi Linh Sủng: %s (HP %d)!" % [str(cfg.get("name", "Linh Sủng")), companion_pet_max_hp], Color(0.45, 1.0, 0.75))
	_sync_network_showcase()
	return true

func dismiss_companion_pet() -> void:
	if is_instance_valid(_companion_pet_node):
		_companion_pet_node.queue_free()
	_companion_pet_node = null
	_companion_pet_anim = null
	_companion_pet_hp_lbl = null
	companion_pet_id = ""
	companion_pet_hp = 0
	Global.active_companion_pet_id = ""
	_sync_network_showcase()

func _update_companion_pet_label() -> void:
	if not is_instance_valid(_companion_pet_hp_lbl) or companion_pet_id.is_empty():
		return
	var cfg := BiCanhConfig.get_mount_info(companion_pet_id)
	var lv: int = int(Global.mount_upgrade_levels.get(companion_pet_id, 1))
	var max_h: int = maxi(1, companion_pet_max_hp)
	var blocks: int = clampi(int(round(float(companion_pet_hp) / float(max_h) * 6.0)), 0, 6)
	var bar_txt := "█".repeat(blocks) + "░".repeat(6 - blocks)
	_companion_pet_hp_lbl.text = "🐾 %s (Cấp %d)\n[%s] %d/%d" % [str(cfg.get("name", "Linh Sủng")), lv, bar_txt, companion_pet_hp, max_h]

func damage_companion_pet(amount: int) -> void:
	if not is_instance_valid(_companion_pet_node) or companion_pet_hp <= 0 or amount <= 0:
		return
	var dmg: int = maxi(1, amount)
	companion_pet_hp = maxi(0, companion_pet_hp - dmg)
	_update_companion_pet_label()
	if get_parent():
		SkillVFX3D.spawn_damage_text(get_parent(), _companion_pet_node.global_position + Vector3(0.0, 1.35, 0.0), dmg, false)
	if companion_pet_hp <= 0:
		var pet_pos: Vector3 = _companion_pet_node.global_position
		if get_parent():
			SkillVFX3D.spawn_explosion(get_parent(), pet_pos, Color(1.0, 0.35, 0.28), 2.0)
		GameSFX.play("slam", -4.0)
		show_floating_text(global_position, "💔 Linh Sủng trọng thương! Tự thu hồi (Hồi sinh sau 30s)!", Color(1.0, 0.42, 0.32))
		dismiss_companion_pet()
		companion_pet_revive_cd = 30.0

func _play_companion_pet_anim(anim_name: String, blend: float = 0.12) -> void:
	if not is_instance_valid(_companion_pet_anim):
		return
	var target_anim: String = anim_name
	if not _companion_pet_anim.has_animation(target_anim):
		if target_anim == "skill" and _companion_pet_anim.has_animation("attack"):
			target_anim = "attack"
		elif _companion_pet_anim.has_animation("beast/" + anim_name):
			target_anim = "beast/" + anim_name
	if _companion_pet_anim.has_animation(target_anim):
		if target_anim in ["attack", "skill"] or _companion_pet_anim.current_animation != target_anim:
			_companion_pet_anim.play(target_anim, blend)

func _cast_companion_pet_skill(enemy: Node3D) -> void:
	if not is_instance_valid(_companion_pet_node) or not is_instance_valid(enemy) or not get_parent():
		return
	var pet_pos: Vector3 = _companion_pet_node.global_position
	var fwd: Vector3 = (enemy.global_position - pet_pos)
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var pet_lv: int = clampi(int(Global.mount_upgrade_levels.get(companion_pet_id, 1)), 1, Global.MAX_MOUNT_LEVEL)
	var skill_dmg: int = maxi(40, int(round(float(get_total_atk()) * (0.45 + float(pet_lv - 1) * 0.015))))
	var bid: String = companion_pet_id
	var sc: Node = get_parent()

	# Tuyệt kỹ riêng của Linh Thú — đồng bộ 4 nhóm kỹ năng Quái Thú & Vương Thú
	match bid:
		"soi", "bach_ho", "hac_bao":
			GameSFX.play_3d("sfx_tiger_roar" if bid != "soi" else "sfx_wolf_growl", pet_pos, -3.0, 0.08)
			var pounce_end: Vector3 = pet_pos + fwd * minf(3.8, pet_pos.distance_to(enemy.global_position))
			SkillVFX3D.spawn_beast_pounce_vfx(sc, pet_pos, pounce_end, Color(0.45, 0.92, 1.0) if bid == "soi" else Color(1.0, 0.72, 0.24))
		"cu_hung", "thiet_tru", "man_nguu", "nham_tich":
			GameSFX.play_3d("sfx_reptile_roar" if bid == "nham_tich" else "sfx_heavy_beast_roar", pet_pos, -3.0, 0.08)
			var slam_col: Color = Color(1.0, 0.35, 0.12) if bid == "nham_tich" else Color(0.95, 0.52, 0.22)
			SkillVFX3D.spawn_beast_earth_shatter(sc, enemy.global_position, 3.2, slam_col, bid == "nham_tich")
		"su_tu":
			GameSFX.play_3d("sfx_tiger_roar", pet_pos, -3.0, 0.08)
			SkillVFX3D.spawn_beast_roar_wave(sc, pet_pos, 4.0, Color(1.0, 0.65, 0.18))
		"chu_tuoc", "ung_long", "ky_lan", "cung_ky":
			GameSFX.play_3d("sfx_bird_cry" if bid == "chu_tuoc" else "sfx_dragon_roar", pet_pos, -3.0, 0.08)
			SkillVFX3D.spawn_divine_beast_skill_vfx(sc, bid, pet_pos, enemy.global_position, self)
		_:
			SkillVFX3D.spawn_beast_roar_wave(sc, pet_pos, 3.4, Color(0.45, 1.0, 0.78))

	if enemy.has_method("take_damage"):
		enemy.call("take_damage", skill_dmg)
		SkillVFX3D.spawn_damage_text(sc, enemy.global_position + Vector3(0.0, 1.4, 0.0), skill_dmg, true)

	_companion_pet_anim_lock = 0.65
	_play_companion_pet_anim("skill", 0.06)

func _tick_companion_pet(delta: float) -> void:
	if companion_pet_revive_cd > 0.0:
		companion_pet_revive_cd = maxf(0.0, companion_pet_revive_cd - delta)
	if not is_instance_valid(_companion_pet_node):
		if not companion_pet_id.is_empty():
			companion_pet_id = ""
		return
	if _companion_pet_atk_cd > 0.0:
		_companion_pet_atk_cd = maxf(0.0, _companion_pet_atk_cd - delta)
	if _companion_pet_skill_cd > 0.0:
		_companion_pet_skill_cd = maxf(0.0, _companion_pet_skill_cd - delta)
	if _companion_pet_anim_lock > 0.0:
		_companion_pet_anim_lock = maxf(0.0, _companion_pet_anim_lock - delta)

	var follow_target: Vector3 = global_position - get_player_forward() * 1.9 + transform.basis.x.normalized() * 1.6
	var enemy: Node3D = null
	if not Global.is_in_safe_zone or is_in_arena:
		enemy = find_nearest_monster(10.0)
	var dest: Vector3 = enemy.global_position if is_instance_valid(enemy) else follow_target
	var diff: Vector3 = dest - _companion_pet_node.global_position
	diff.y = 0.0
	var dist: float = diff.length()

	var is_ranged_pet: bool = companion_pet_id in ["nham_tich", "chu_tuoc", "ung_long", "ky_lan"]
	var attack_stop_dist: float = 5.2 if is_ranged_pet else 1.85

	if dist > 18.0:
		_companion_pet_node.global_position = follow_target
	elif dist > (attack_stop_dist if is_instance_valid(enemy) else 0.65):
		var spd: float = 8.0 if is_instance_valid(enemy) else 7.2
		_companion_pet_node.global_position += diff.normalized() * minf(dist, spd * delta)
		_companion_pet_node.global_position.y = global_position.y
		_companion_pet_node.rotation.y = lerp_angle(_companion_pet_node.rotation.y, atan2(diff.x, diff.z), 10.0 * delta)
		if _companion_pet_anim_lock <= 0.0:
			_play_companion_pet_anim("run", 0.12)
	else:
		if is_instance_valid(enemy):
			_companion_pet_node.rotation.y = lerp_angle(_companion_pet_node.rotation.y, atan2(diff.x, diff.z), 12.0 * delta)
			if _companion_pet_skill_cd <= 0.0:
				_cast_companion_pet_skill(enemy)
				_companion_pet_skill_cd = 5.5
				_companion_pet_atk_cd = 1.4
			elif _companion_pet_atk_cd <= 0.0 and enemy.has_method("take_damage"):
				var pet_lv: int = clampi(int(Global.mount_upgrade_levels.get(companion_pet_id, 1)), 1, Global.MAX_MOUNT_LEVEL)
				var pet_dmg: int = maxi(22, int(round(float(get_total_atk()) * (0.25 + float(pet_lv - 1) * 0.010))))
				enemy.call("take_damage", pet_dmg, self)
				SkillVFX3D.spawn_explosion(get_parent(), enemy.global_position + Vector3(0.0, 0.8, 0.0), Color(0.45, 1.0, 0.78), 1.3)
				_companion_pet_anim_lock = 0.55
				_play_companion_pet_anim("attack", 0.06)
				_companion_pet_atk_cd = 2.2
			elif _companion_pet_anim_lock <= 0.0:
				_play_companion_pet_anim("idle", 0.15)
		elif _companion_pet_anim_lock <= 0.0:
			_play_companion_pet_anim("idle", 0.15)


const OUTFIT_MODELS: Dictionary = {
	# "tien_y_bach_hac": "res://assets_3d/outfits/tien_y_bach_hac.glb",
}

func equip_outfit_3d(outfit_id: String) -> bool:
	var model_root := get_node_or_null("Model")
	if not is_instance_valid(model_root):
		return false

	var skel: Skeleton3D = _find_skeleton(model_root)
	if not is_instance_valid(skel):
		return false

	# Hỗ trợ 10 bộ Thời Trang Cao Cấp kèm Phi Phong Vai (OutfitDye3D + OutfitCape3D)
	var prem_idx: int = OutfitDye3D.get_preset_index_by_shop_id(outfit_id)
	if prem_idx >= 0:
		outfit_dye_index = prem_idx
		Global.outfit_dye_index = prem_idx
		_apply_outfit_dye()
		if is_instance_valid(realm_aura_3d):
			realm_aura_3d.refresh_avatar_rig(model_root, equipped_weapon_node)
		return true

	var outfit_path: String = ""
	if outfit_id.is_empty() or outfit_id == "default":
		if OutfitDye3D.is_premium_outfit(outfit_dye_index):
			outfit_dye_index = OutfitDye3D.get_class_default_dye(selected_class)
			Global.outfit_dye_index = outfit_dye_index
		var has_custom_glb_mesh: bool = false
		var cur_meshes: Array[MeshInstance3D] = []
		_collect_removable_body_meshes_recursive(model_root, cur_meshes)
		for cm in cur_meshes:
			if is_instance_valid(cm) and cm.has_meta("is_custom_glb_outfit"):
				has_custom_glb_mesh = true
				break
		if not has_custom_glb_mesh:
			_apply_outfit_dye()
			if is_instance_valid(realm_aura_3d):
				realm_aura_3d.refresh_avatar_rig(model_root, equipped_weapon_node)
			return true
		outfit_path = _resolve_active_character_model_path()
	else:
		outfit_path = str(OUTFIT_MODELS.get(outfit_id, ""))

	if outfit_path.is_empty() or not ResourceLoader.exists(outfit_path):
		push_warning("[equip_outfit_3d] Không tìm thấy model ngoại trang: " + outfit_id)
		return false

	var packed := load(outfit_path) as PackedScene
	if not packed:
		return false

	var outfit_inst := packed.instantiate()
	if not is_instance_valid(outfit_inst):
		return false

	var new_meshes: Array[MeshInstance3D] = []
	_collect_outfit_meshes_recursive(outfit_inst, new_meshes)
	if new_meshes.is_empty():
		outfit_inst.queue_free()
		return false

	var old_meshes: Array[MeshInstance3D] = []
	_collect_removable_body_meshes_recursive(model_root, old_meshes)
	for old_m in old_meshes:
		if is_instance_valid(old_m):
			if old_m.get_parent():
				old_m.get_parent().remove_child(old_m)
			old_m.queue_free()

	var is_custom_glb: bool = not outfit_id.is_empty() and outfit_id != "default"
	for m_inst in new_meshes:
		if m_inst.get_parent():
			m_inst.get_parent().remove_child(m_inst)
		_clear_owner_recursive(m_inst)
		m_inst.set_meta("is_outfit_mesh", true)
		if is_custom_glb:
			m_inst.set_meta("is_custom_glb_outfit", true)
		m_inst.transform = Transform3D.IDENTITY
		skel.add_child(m_inst)
		m_inst.skeleton = m_inst.get_path_to(skel)

	outfit_inst.queue_free()

	if has_method("_apply_outfit_tint"):
		call("_apply_outfit_tint")
	else:
		_apply_outfit_dye()
	if is_instance_valid(realm_aura_3d):
		realm_aura_3d.refresh_avatar_rig(model_root, equipped_weapon_node)

	return true


func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_clear_owner_recursive(child)


func _collect_outfit_meshes_recursive(node: Node, out_meshes: Array[MeshInstance3D]) -> void:
	if node is BoneAttachment3D:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and (mi.skeleton != NodePath() or mi.skin != null):
			out_meshes.append(mi)
	for child in node.get_children():
		_collect_outfit_meshes_recursive(child, out_meshes)


func _collect_removable_body_meshes_recursive(node: Node, out_meshes: Array[MeshInstance3D]) -> void:
	if node is BoneAttachment3D or node.has_meta("is_worn_equip_slot") or node.has_meta("is_outfit_cape"):
		return
	if node == equipped_weapon_node or node == mining_pickaxe_node or node == realm_aura_3d:
		return
	if node is RealmAura3D or node.is_in_group("aura"):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.has_meta("is_outfit_mesh") or mi.skeleton != NodePath() or mi.skin != null:
			out_meshes.append(mi)
	for child in node.get_children():
		_collect_removable_body_meshes_recursive(child, out_meshes)
