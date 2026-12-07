extends CharacterBody3D
class_name Monster3D

signal arena_opponent_defeated(opponent: Node3D)

@export_enum("Quái Đồng Bằng", "Quái Rừng Rậm", "Quái Sa Mạc", "Quái Đầm Lầy", "Boss Thế Giới 1", "Boss Thế Giới 2") var monster_type: String = "Quái Đồng Bằng":
	set(val):
		monster_type = val
		if is_node_ready():
			_setup_monster_model()
			_apply_stats_by_type_and_realm()

@export_enum("Hạ Giới", "Thượng Giới", "Tiên Giới") var realm_tier: String = "Hạ Giới":
	set(val):
		realm_tier = val
		if is_node_ready():
			_apply_stats_by_type_and_realm()

@export var max_hp: int = 120
@export var attack_damage: int = 15
@export var exp_reward: int = 45
@export var move_speed: float = 3.5
@export var rotation_speed: float = 8.0
@export var aggro_range: float = 14.0
@export var attack_range: float = 2.0
@export var attack_cooldown: float = 1.6
@export var skill_cooldown: float = 6.0
@export var respawn_time: float = 15.0
@export var is_world_boss: bool = false
@export var is_corner_king: bool = false
@export var is_arena_opponent: bool = false
var arena_realm_index: int = 0
var arena_skill_step: int = 0
var arena_weapon_node: Node3D = null
var _lod_cull_timer: float = 0.0
var _lod_sleeping: bool = false
@export var is_summoned_minion: bool = false
@export var custom_title: String = ""

const WORLD_BOSS_MINION_TEMPLATES: Array[Dictionary] = [
	{"title": "Yêu Lang Hộ Vệ (Người Sói)", "model": "res://assets_3d/quai_dong_bang.glb", "mtype": "Quái Đồng Bằng"},
	{"title": "Ngưu Ma Chiến Sĩ (Người Bò)", "model": "res://assets_3d/quai_sa_mac.glb", "mtype": "Quái Sa Mạc"},
	{"title": "Yêu Hồ Sát Thủ (Người Cáo)", "model": "res://assets_3d/quai_rung_ram.glb", "mtype": "Quái Rừng Rậm"}
]

var _wb_summon_triggered_below_50: bool = false
var _wb_summoned_minions: Array[Node] = []
var _wb_regen_accum: float = 0.0
var _wb_last_hit_elapsed: float = 0.0

var arena_class_name: String = "Kiếm Tu"
var arena_model_path: String = ""
var arena_dye_index: int = 0
var defense_value: int = 0
# Trạng thái 12 Bí Cảnh: Quái Thú / Vương Thú 20x / Tà Tu
var is_beast_model: bool = false
var is_ta_tu: bool = false
var active_beast_id: String = ""
var active_model_override: String = ""
var ta_tu_dye_index: int = 0
var can_fly_monster: bool = false
var is_airborne_combat: bool = false
var _fly_callout_cd: float = 0.0
var demonic_cloud_node: Node3D = null
var ta_tu_weapon_node: Node3D = null
var pack_aggro_timer: float = 0.0
var _pack_call_cd: float = 0.0
var _was_in_combat: bool = false
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_wait_timer: float = 1.5
var _has_patrol_target: bool = false
var _loaded_model_path: String = ""
var _hoof_clouds: Array[Node3D] = []

# Cấu hình vũ khí chuẩn hóa theo Hệ Phái & Khung 66 Bone (khi_tu_nam.glb / kiem_tu_nu.glb)
# Dùng chung cho cả Quái Tà Tu và Đối thủ / NPC Lôi Đài
const TA_TU_WEAPON_CONFIGS: Dictionary = {
	"Kiếm Tu|nam":   {"scene": "res://player/thanh_van_kiem_weapon.tscn", "pos": Vector3(0.024, 0.010, -0.014),  "rot": Vector3(10.0, -7.2, 48.2), "scale": Vector3(1.00, 1.00, 1.00)},
	"Kiếm Tu|nu":    {"scene": "res://player/thanh_van_kiem_weapon.tscn", "pos": Vector3(0.046, -0.053, -0.096), "rot": Vector3(10.0, 50.0, 45.0), "scale": Vector3(0.95, 0.95, 0.95)},
	"Pháp Tu|nu":    {"scene": "res://player/phat_tran_weapon.tscn",      "pos": Vector3(0.046, -0.053, -0.096), "rot": Vector3(10.0, 50.0, 45.0), "scale": Vector3(0.95, 0.95, 0.95)},
	"Thể Tu|nam":    {"scene": "res://player/than_con_weapon.tscn",       "pos": Vector3(0.446, -0.357, -0.026), "rot": Vector3(10.0, -7.2, 48.2), "scale": Vector3(2.00, 2.00, 2.00)},
	"Luyện Đan|nam": {"scene": "res://player/thanh_van_kiem_weapon.tscn", "pos": Vector3(0.024, 0.010, -0.014),  "rot": Vector3(10.0, -7.2, 48.2), "scale": Vector3(1.00, 1.00, 1.00)},
	"Luyện Đan|nu":  {"scene": "res://player/thanh_van_kiem_weapon.tscn", "pos": Vector3(0.046, -0.053, -0.096), "rot": Vector3(10.0, 50.0, 45.0), "scale": Vector3(0.95, 0.95, 0.95)},
	"Luyện Khí|nam": {"scene": "res://player/than_bua_weapon.tscn",       "pos": Vector3(0.024, 0.010, -0.014),  "rot": Vector3(10.0, -7.2, 48.2), "scale": Vector3(1.05, 1.05, 1.05)},
	"Trận Pháp|nam": {"scene": "res://player/thanh_van_kiem_weapon.tscn", "pos": Vector3(0.024, 0.010, -0.014),  "rot": Vector3(10.0, -7.2, 48.2), "scale": Vector3(1.00, 1.00, 1.00)},
}

const CULTIVATOR_MODELS: Dictionary = {
	"Kiếm Tu": "res://assets_3d/khi_tu_nam.glb",
	"Kiếm Tu (Nam)": "res://assets_3d/khi_tu_nam.glb",
	"Kiếm Tu (Nữ)": "res://assets_3d/kiem_tu_nu.glb",
	"Pháp Tu": "res://assets_3d/kiem_tu_nu.glb",
	"Pháp Tu (Nữ)": "res://assets_3d/kiem_tu_nu.glb",
	"Thể Tu": "res://assets_3d/khi_tu_nam.glb",
	"Thể Tu (Nam)": "res://assets_3d/khi_tu_nam.glb",
	"Luyện Đan": "res://assets_3d/khi_tu_nam.glb",
	"Đan Tu (Nam)": "res://assets_3d/khi_tu_nam.glb",
	"Đan Tu (Nữ)": "res://assets_3d/kiem_tu_nu.glb",
	"Luyện Khí": "res://assets_3d/khi_tu_nam.glb",
	"Khí Tu (Nam)": "res://assets_3d/khi_tu_nam.glb",
	"Trận Pháp": "res://assets_3d/khi_tu_nam.glb",
	"Trận Tu (Nam)": "res://assets_3d/khi_tu_nam.glb"
}

const MONSTER_MODELS: Dictionary = {
	"Quái Đồng Bằng": "res://assets_3d/quai_dong_bang.glb",
	"Quái Rừng Rậm": "res://assets_3d/quai_rung_ram.glb",
	"Quái Sa Mạc": "res://assets_3d/quai_sa_mac.glb",
	"Quái Đầm Lầy": "res://assets_3d/quai_dong_bang.glb",
	"Boss Thế Giới 1": "res://assets_3d/boss_the_gioi_1.glb",
	"Boss Thế Giới 2": "res://assets_3d/boss_the_gioi_2.glb"
}

const MONSTER_BASE_STATS: Dictionary = {
	"Quái Đồng Bằng": {"hp": 380, "atk": 18, "exp": 45, "is_boss": false, "title": "Thanh Nguyên Yêu Lang"},
	"Quái Rừng Rậm": {"hp": 620, "atk": 28, "exp": 75, "is_boss": false, "title": "Mộc Tinh Yêu Vệ"},
	"Quái Sa Mạc": {"hp": 950, "atk": 40, "exp": 110, "is_boss": false, "title": "Hoang Sa Thạch Nhân"},
	"Quái Đầm Lầy": {"hp": 1400, "atk": 56, "exp": 160, "is_boss": false, "title": "Hắc Đầm Độc Yêu"},
	"Boss Thế Giới 1": {"hp": 2800, "atk": 95, "exp": 950, "is_boss": true, "title": "★ Cửu U Ma Quân ★"},
	"Boss Thế Giới 2": {"hp": 4200, "atk": 135, "exp": 1500, "is_boss": true, "title": "★ Thái Cổ Huyết Ma Vương ★"}
}

const REALM_TIER_MULTIPLIERS: Dictionary = {
	"Hạ Giới": {"hp_mult": 1.0, "atk_mult": 1.0, "exp_mult": 1.6, "stone": 12, "realm_label": "Hạ Giới"},
	"Thượng Giới": {"hp_mult": 18.0, "atk_mult": 14.0, "exp_mult": 8.5, "stone": 55, "realm_label": "Thượng Giới"},
	"Tiên Giới": {"hp_mult": 95.0, "atk_mult": 68.0, "exp_mult": 34.0, "stone": 240, "realm_label": "Tiên Giới"}
}

# 8 Hoạt ảnh đồng bộ chuẩn từ Meshy
const ANIM_NAMES: Dictionary = {
	"idle": "Short_Breathe_and_Look_Around",
	"run": "Running",
	"walk": "Walking",
	"attack_left": "Left_Hook_from_Guard",
	"attack_right": "Right_Hand_Sword_Slash",
	"skill": "Skill_01",
	"hit": "Hit_Reaction_1",
	"dead": "Dead"
}

enum State {
	IDLE,
	WALK,
	CHASE,
	ATTACK,
	SKILL,
	HURT,
	DEAD
}

var current_state: State = State.IDLE
var current_hp: int = 120
var is_busy: bool = false
var next_attack_is_left: bool = false
var attack_timer: float = 0.0
var skill_timer: float = 3.0
var stun_timer: float = 0.0
var slow_timer: float = 0.0
var slow_mult: float = 1.0
var burn_timer: float = 0.0
var burn_tick_accum: float = 0.0
var burn_dmg_per_sec: int = 0
var leash_distance: float = 32.0
var no_damage_timer: float = 0.0
var is_evading: bool = false
const EVADE_NO_DAMAGE_SEC: float = 8.0
var target_player: Node3D = null
var spawn_pos: Vector3 = Vector3.ZERO
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

var anim_player: AnimationPlayer = null
var model_node: Node3D = null
var label_nameplate: Label3D = null
var label_hp_bar: Label3D = null
var king_aura_ring: MeshInstance3D = null

func _ready() -> void:
	add_to_group("monster")
	add_to_group("enemy")
	spawn_pos = global_position
	# Tự động đồng bộ theo Kênh Giới Vực của 12 Bí Cảnh (Hạ / Thượng / Tiên Giới)
	if not is_arena_opponent and not is_world_boss and not is_summoned_minion:
		var island_id := _detect_island_id()
		if BiCanhConfig.is_bi_canh_island(island_id):
			realm_tier = Global.current_bi_canh_realm
			_configure_bi_canh_identity(island_id, realm_tier)
	if is_world_boss:
		aggro_range = 32.0
		attack_range = 3.6
		leash_distance = 58.0
	_setup_monster_model()
	_setup_overhead_hud()
	_setup_king_aura()
	SkillVFX3D.attach_blob_shadow(self, 1.35 if is_world_boss else 0.85)
	_apply_stats_by_type_and_realm()

func _detect_island_id() -> String:
	var sc := get_tree().current_scene if is_inside_tree() else null
	if sc and not sc.scene_file_path.is_empty():
		var sid := BiCanhConfig.scene_path_to_island_id(sc.scene_file_path)
		if not sid.is_empty():
			return sid
	return BiCanhConfig.monster_type_to_island_id(monster_type)

func _configure_bi_canh_identity(island_id: String, tier: String) -> void:
	is_beast_model = false
	is_ta_tu = false
	active_beast_id = ""
	active_model_override = ""
	ta_tu_dye_index = 0
	can_fly_monster = false
	is_airborne_combat = false

	var beast_cfg := BiCanhConfig.get_beast_for_bi_canh(tier, island_id)
	if beast_cfg.is_empty():
		return

	var rule := BiCanhConfig.get_realm_rule(tier)
	# Thượng Giới & Tiên Giới: ~30% quái thường là các bãi Tà Tu mặc giáp/bào riêng (Boss Góc luôn là Vương Thú 20x!)
	if not is_corner_king and bool(rule.get("has_ta_tu", false)):
		var h: int = absi(name.hash()) % 10
		if h < 3:
			is_ta_tu = true
			var tpl_idx: int = absi(int(floor(float(name.hash()) / 10.0))) % BiCanhConfig.TA_TU_TEMPLATES.size()
			var tpl: Dictionary = BiCanhConfig.TA_TU_TEMPLATES[tpl_idx]
			active_model_override = str(tpl.get("model", "res://assets_3d/khi_tu_nam.glb"))
			arena_class_name = str(tpl.get("class", "Kiếm Tu"))
			ta_tu_dye_index = int(tpl.get("dye", OutfitDye3D.get_class_default_dye(arena_class_name)))
			var tier_prefix := "Tiên Ma " if tier == "Tiên Giới" else "Thượng Giới "
			custom_title = "☠ %s%s" % [tier_prefix, str(tpl.get("title", "Tà Tu"))]
			# Tà Tu Thượng Giới & Tiên Giới đều có thể Ngự Ma Vân bay lên không chiến đuổi theo người chơi!
			can_fly_monster = true
			return

	# Quái Thú & Vương Thú của Bí Cảnh
	is_beast_model = true
	active_beast_id = str(beast_cfg.get("id", ""))
	active_model_override = str(beast_cfg.get("model_path", ""))
	can_fly_monster = bool(beast_cfg.get("can_fly", false))
	if is_corner_king:
		custom_title = "%s [Vương Thú 20x]" % str(beast_cfg.get("king_name", beast_cfg.get("name", "Vương Thú")))
	else:
		custom_title = str(beast_cfg.get("name", monster_type))

func is_boss_monster() -> bool:
	var cfg: Dictionary = MONSTER_BASE_STATS.get(monster_type, {})
	return bool(cfg.get("is_boss", false)) or is_world_boss or is_corner_king or is_arena_opponent or ("Boss" in monster_type)

func is_bgm_boss_target() -> bool:
	return is_boss_monster() and not is_arena_opponent

func _exit_tree() -> void:
	if is_bgm_boss_target():
		GameSFX.end_boss_combat(self)
	if is_world_boss:
		_clear_world_boss_minions()

func setup_as_arena_opponent(stage_dict: Dictionary) -> void:
	is_arena_opponent = true
	arena_class_name = str(stage_dict.get("class", "Kiếm Tu"))
	var char_cls_key: String = str(stage_dict.get("character_class", arena_class_name))
	var explicit_model: String = str(stage_dict.get("model_path", ""))
	var is_std_model: bool = (explicit_model == "res://assets_3d/khi_tu_nam.glb" or explicit_model == "res://assets_3d/kiem_tu_nu.glb")
	if arena_class_name == "Pháp Tu":
		arena_model_path = "res://assets_3d/kiem_tu_nu.glb"
	elif arena_class_name == "Thể Tu" or arena_class_name == "Luyện Khí":
		arena_model_path = "res://assets_3d/khi_tu_nam.glb"
	elif is_std_model and ResourceLoader.exists(explicit_model):
		arena_model_path = explicit_model
	else:
		arena_model_path = CULTIVATOR_MODELS.get(char_cls_key, CULTIVATOR_MODELS.get(arena_class_name, "res://assets_3d/khi_tu_nam.glb"))
	var snap_dye: int = int(stage_dict.get("outfit_dye_index", -1))
	arena_dye_index = clampi(snap_dye, 0, OutfitDye3D.OUTFIT_PRESETS.size() - 1) if snap_dye >= 0 else OutfitDye3D.get_class_default_dye(arena_class_name)

	var r_idx: int = clampi(int(stage_dict.get("realm_index", 0)), 0, 13)
	arena_realm_index = r_idx
	arena_skill_step = 0
	var sub_l: int = clampi(int(stage_dict.get("sub_layer", 3)), 1, 9)
	var diff_m: float = float(stage_dict.get("diff_mult", 1.0))

	realm_tier = "Hạ Giới" if r_idx <= 4 else ("Thượng Giới" if r_idx <= 8 else "Tiên Giới")

	# Nếu Hạng này đã bị Người Chơi đánh thắng và chiếm giữ, sử dụng chính xác chỉ số sức mạnh được lưu lúc chiến thắng!
	if bool(stage_dict.get("is_player_snapshot", false)) and int(stage_dict.get("snapshot_max_hp", 0)) > 0:
		max_hp = maxi(160, int(stage_dict.get("snapshot_max_hp", 260)))
		attack_damage = maxi(14, int(stage_dict.get("snapshot_atk", 30)))
		defense_value = maxi(0, int(stage_dict.get("snapshot_def", 12)))
		var snap_spd: float = maxf(0.6, float(stage_dict.get("snapshot_atk_speed", 1.1)))
		attack_cooldown = maxf(0.55, 1.20 / snap_spd)
		var rank_tag: int = int(stage_dict.get("top_rank", 50))
		custom_title = "👑 [Đài Chủ #%d] %s (%s) [ATK:%d · DEF:%d] 👑" % [
			rank_tag, str(stage_dict.get("name", "Đạo Hữu")), str(stage_dict.get("realm_text", "Luyện Khí")),
			attack_damage, defense_value
		]
	else:
		custom_title = "⚔ %s (%s) ⚔" % [str(stage_dict.get("name", "Thủ Đài Tu Sĩ")), str(stage_dict.get("realm_text", "Luyện Khí"))]
		# Ch\u1ec9 s\u1ed1 NPC L\u00f4i \u0110\u00e0i b\u00e1m S\u00c1T c\u00f4ng th\u1ee9c ch\u1ec9 s\u1ed1 ng\u01b0\u1eddi ch\u01a1i (player_stats) c\u00f9ng c\u1ea3nh gi\u1edbi/t\u1ea7ng,
		# nh\u00e2n h\u1ec7 s\u1ed1 trang b\u1ecb \"chu\u1ea9n\" c\u1ee7a c\u1ea3nh gi\u1edbi \u0111\u00f3 \u00d7 \u0111\u1ed9 kh\u00f3 t\u1ea7ng (0.85 / 1.0 / 1.22).
		# => Ng\u01b0\u1eddi ch\u01a1i c\u00f9ng c\u1ea3nh gi\u1edbi + trang b\u1ecb t\u01b0\u01a1ng \u0111\u01b0\u01a1ng ch\u1ec9 v\u01b0\u1ee3t \u0111\u01b0\u1ee3c nhi\u1ec1u nh\u1ea5t 1 t\u1ea7ng cao h\u01a1n m\u00ecnh.
		var steps_n: int = r_idx * 9 + (sub_l - 1)
		var r_f: float = float(r_idx)
		var gear_t: float = r_f / 13.0
		var base_hp_p: float = 100.0 + float(steps_n) * 35.0 + pow(r_f, 1.65) * 140.0
		var base_atk_p: float = 10.0 + float(steps_n) * 5.0 + pow(r_f, 1.6) * 22.0
		var base_def_p: float = 2.0 + float(steps_n) * 3.0 + pow(r_f, 1.55) * 14.0
		max_hp = maxi(220, int(round(base_hp_p * (1.15 + 1.45 * gear_t) * 2.6 * diff_m)))
		attack_damage = maxi(18, int(round(base_atk_p * (1.10 + 1.40 * gear_t) * 0.24 * diff_m)))
		defense_value = int(round(base_def_p * (1.00 + 1.20 * gear_t) * 0.60 * diff_m))
		attack_cooldown = 1.05

	exp_reward = int(stage_dict.get("exp_reward", 60))
	aggro_range = 42.0
	attack_range = 2.6
	move_speed = 5.0
	skill_cooldown = 3.2
	current_hp = max_hp
	if is_node_ready():
		_setup_monster_model()
		_attach_arena_weapon()
		_setup_king_aura()
		_update_overhead_hud()

func _get_cultivator_weapon_config(cls_name: String, model_path: String) -> Dictionary:
	var is_female: bool = ("kiem_tu_nu" in model_path)
	var base_cls: String = "Kiếm Tu"
	var gender_tag: String = "nu" if is_female else "nam"
	if "Trận" in cls_name:
		base_cls = "Trận Pháp"
		gender_tag = "nam"
	elif "Pháp" in cls_name:
		base_cls = "Pháp Tu"
		gender_tag = "nu"
	elif "Thể" in cls_name:
		base_cls = "Thể Tu"
		gender_tag = "nam"
	elif "Khí" in cls_name:
		base_cls = "Luyện Khí"
		gender_tag = "nam"
	elif "Đan" in cls_name:
		base_cls = "Luyện Đan"
	return TA_TU_WEAPON_CONFIGS.get("%s|%s" % [base_cls, gender_tag], TA_TU_WEAPON_CONFIGS["Kiếm Tu|nam"])

func _attach_arena_weapon() -> void:
	if not is_arena_opponent:
		return
	if is_instance_valid(arena_weapon_node):
		arena_weapon_node.queue_free()
		arena_weapon_node = null
	var w_cfg: Dictionary = _get_cultivator_weapon_config(arena_class_name, _loaded_model_path)
	var weapon_path: String = str(w_cfg.get("scene", "res://player/thanh_van_kiem_weapon.tscn"))
	if not ResourceLoader.exists(weapon_path):
		return
	var packed := load(weapon_path) as PackedScene
	if not packed:
		return
	var w_inst := packed.instantiate() as Node3D
	if not w_inst:
		return
	var skel: Skeleton3D = _find_skeleton(model_node) if is_instance_valid(model_node) else (find_child("Skeleton3D", true, false) as Skeleton3D)
	var attach_parent: Node3D = self
	if skel:
		var old_ba := skel.get_node_or_null("ArenaWeaponAttachment")
		if old_ba:
			skel.remove_child(old_ba)
			old_ba.queue_free()
		var bone_idx: int = -1
		for cand in ["mixamorig_RightHand", "mixamorig:RightHand", "RightHand", "hand_r", "Hand.R"]:
			bone_idx = skel.find_bone(cand)
			if bone_idx >= 0:
				break
		if bone_idx >= 0:
			var ba := BoneAttachment3D.new()
			ba.name = "ArenaWeaponAttachment"
			ba.bone_name = skel.get_bone_name(bone_idx)
			ba.bone_idx = bone_idx
			skel.add_child(ba)
			attach_parent = ba
	attach_parent.add_child(w_inst)
	if attach_parent == self:
		w_inst.position = Vector3(0.45, 1.05, 0.35)
	else:
		w_inst.position = w_cfg.get("pos", Vector3.ZERO)
		w_inst.rotation_degrees = w_cfg.get("rot", Vector3.ZERO)
		w_inst.scale = w_cfg.get("scale", Vector3.ONE)
	arena_weapon_node = w_inst

func _setup_king_aura() -> void:
	if is_instance_valid(king_aura_ring):
		king_aura_ring.queue_free()
		king_aura_ring = null
	if not is_boss_monster():
		return
	var r_rad: float = 2.15 if is_beast_model else 1.45
	king_aura_ring = SkillVFX3D.create_rune_disk(r_rad, Color(1.0, 0.28, 0.16), 1.95)
	king_aura_ring.name = "KingAuraRing"
	king_aura_ring.position = Vector3(0, 0.07, 0)
	add_child(king_aura_ring)

func apply_realm_tier(new_tier: String) -> void:
	if not REALM_TIER_MULTIPLIERS.has(new_tier):
		return
	realm_tier = new_tier
	if not is_arena_opponent and not is_world_boss:
		var island_id := _detect_island_id()
		if BiCanhConfig.is_bi_canh_island(island_id):
			_configure_bi_canh_identity(island_id, new_tier)
			_setup_monster_model()
			_setup_overhead_hud()
			_setup_king_aura()
	_apply_stats_by_type_and_realm()

func _apply_stats_by_type_and_realm() -> void:
	if is_arena_opponent or is_summoned_minion:
		if is_summoned_minion:
			exp_reward = 0
		_update_overhead_hud()
		return
	var base: Dictionary = MONSTER_BASE_STATS.get(monster_type, MONSTER_BASE_STATS["Quái Đồng Bằng"])
	var mult: Dictionary = REALM_TIER_MULTIPLIERS.get(realm_tier, REALM_TIER_MULTIPLIERS["Hạ Giới"])
	# Vương Thú (Boss Góc Bí Cảnh): HP gấp 20x (đánh kịch tính), EXP gấp 22x (xứng công săn Boss), ATK x2.6
	var king_hp_mult: float = 20.0 if is_corner_king else (1.25 if is_ta_tu else 1.0)
	var king_atk_mult: float = 2.6 if is_corner_king else (1.30 if is_ta_tu else 1.0)
	var king_exp_mult: float = 22.0 if is_corner_king else (1.40 if is_ta_tu else 1.0)

	if not is_world_boss:
		# Độ khó thử thách: Quái thường HP x1.45 / ATK x1.35, Boss Vương Thú HP x1.55 / ATK x1.40 + Giáp phòng thủ thực!
		var diff_hp_scale: float = 1.55 if is_corner_king else 1.45
		var diff_atk_scale: float = 1.40 if is_corner_king else 1.35
		max_hp = int(round(float(base["hp"]) * float(mult["hp_mult"]) * king_hp_mult * diff_hp_scale))
		attack_damage = int(round(float(base["atk"]) * float(mult["atk_mult"]) * king_atk_mult * diff_atk_scale))
		exp_reward = int(round(float(base["exp"]) * float(mult["exp_mult"]) * king_exp_mult))
		defense_value = int(round((float(base["atk"]) * 0.42) * float(mult["atk_mult"]) * (6.5 if is_corner_king else (1.8 if is_ta_tu else 1.25))))
		if is_ta_tu and arena_class_name in ["Pháp Tu", "Luyện Đan", "Trận Pháp"]:
			attack_range = 8.6
		else:
			attack_range = 3.2 if (is_corner_king and is_beast_model) else (2.6 if (is_beast_model or is_ta_tu) else 2.1)
		skill_cooldown = 4.6 if is_corner_king else (5.2 if is_ta_tu else 5.8)
		respawn_time = 45.0 if is_boss_monster() else 14.0
	else:
		exp_reward = 5000
		respawn_time = 60.0

	current_hp = max_hp
	_update_overhead_hud()

func _setup_overhead_hud() -> void:
	var y_top: float = 3.55 if (is_boss_monster() and is_beast_model) else (2.85 if is_boss_monster() else 2.25)
	if not label_nameplate:
		label_nameplate = Label3D.new()
		label_nameplate.name = "LabelNameplate"
		label_nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label_nameplate.font_size = 24 if is_boss_monster() else 20
		label_nameplate.outline_size = 11
		label_nameplate.shaded = false
		label_nameplate.outline_modulate = Color(0.01, 0.01, 0.02, 1.0)
		add_child(label_nameplate)
	label_nameplate.position = Vector3(0, y_top + 0.36, 0)

	SkillVFX3D.attach_overhead_hp_bar_3d(self, y_top + 0.06, 1.85 if is_boss_monster() else 1.40, 0.20 if is_boss_monster() else 0.16)

	if not label_hp_bar:
		label_hp_bar = Label3D.new()
		label_hp_bar.name = "LabelHPBar"
		label_hp_bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label_hp_bar.font_size = 17 if is_boss_monster() else 14
		label_hp_bar.outline_size = 8
		label_hp_bar.shaded = false
		label_hp_bar.outline_modulate = Color(0.01, 0.01, 0.02, 1.0)
		add_child(label_hp_bar)
	label_hp_bar.position = Vector3(0, y_top - 0.14, 0)

func _update_overhead_hud() -> void:
	if not label_nameplate or not label_hp_bar:
		return
	var base: Dictionary = MONSTER_BASE_STATS.get(monster_type, MONSTER_BASE_STATS["Quái Đồng Bằng"])
	var display_title: String = custom_title if not custom_title.is_empty() else ("★ Thượng Cổ Ma Long ★" if is_world_boss else str(base.get("title", monster_type)))
	label_nameplate.text = "%s [%s]" % [display_title, realm_tier]
	if is_boss_monster():
		label_nameplate.modulate = Color(1.0, 0.42, 0.30)
	elif realm_tier == "Tiên Giới":
		label_nameplate.modulate = Color(1.0, 0.88, 0.32)
	elif realm_tier == "Thượng Giới":
		label_nameplate.modulate = Color(0.76, 0.56, 1.0)
	else:
		label_nameplate.modulate = Color(0.98, 0.92, 0.78)

	var ratio: float = clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	var bar_col := Color(0.32, 0.95, 0.45) if ratio > 0.5 else (Color(1.0, 0.82, 0.24) if ratio > 0.25 else Color(1.0, 0.26, 0.24))
	SkillVFX3D.update_overhead_hp_bar_3d(self, current_hp, max_hp, current_hp > 0, bar_col)
	label_hp_bar.text = "%d / %d" % [current_hp, max_hp]
	label_hp_bar.modulate = Color(0.96, 0.97, 1.0)

func _setup_monster_model() -> void:
	var path: String = ""
	if is_arena_opponent and not arena_model_path.is_empty():
		path = arena_model_path
	elif not active_model_override.is_empty() and ResourceLoader.exists(active_model_override):
		path = active_model_override
	else:
		path = MONSTER_MODELS.get(monster_type, "res://assets_3d/quai_dong_bang.glb")

	if not ResourceLoader.exists(path):
		# Model bị xóa/thiếu -> dùng tạm model Quái Đồng Bằng để quái không bị tàng hình
		path = "res://assets_3d/quai_dong_bang.glb"
		if not ResourceLoader.exists(path):
			return
	# Tránh nạp lại model nếu đã đúng file và đúng chế độ
	if path == _loaded_model_path and is_instance_valid(model_node):
		return
	_loaded_model_path = path
	_hoof_clouds.clear()
	ta_tu_weapon_node = null
	if is_instance_valid(demonic_cloud_node):
		demonic_cloud_node.queue_free()
		demonic_cloud_node = null

	var cur = get_node_or_null("Model")
	if cur:
		remove_child(cur)
		cur.queue_free()

	var scene = load(path)
	if scene:
		var inst = scene.instantiate() as Node3D
		inst.name = "Model"
		add_child(inst)
		model_node = inst

		if is_beast_model:
			var b_cfg := BiCanhConfig.get_mount_info(active_beast_id)
			var sc_val: float = float(b_cfg.get("king_scale", 1.70)) if is_corner_king else float(b_cfg.get("mob_scale", 1.08))
			inst.scale = Vector3.ONE * sc_val
			var skel := _find_skeleton(inst)
			anim_player = _find_animation_player(inst)
			if not anim_player:
				anim_player = AnimationPlayer.new()
				anim_player.name = "BeastAnimPlayer"
				inst.add_child(anim_player)
			anim_player.root_node = NodePath("..")
			if skel:
				var rig := BeastAnimations3D.install_beast_animations(anim_player, skel, active_beast_id)
				if bool(b_cfg.get("hoof_clouds", false)):
					_hoof_clouds = BeastAnimations3D.attach_hoof_clouds(skel, rig)
		else:
			inst.scale = Vector3.ONE * (1.28 if is_corner_king else 1.0)
			anim_player = _find_animation_player(inst)
			if is_ta_tu or is_arena_opponent or is_world_boss:
				var skel_t := _find_skeleton(inst)
				if anim_player and skel_t:
					CustomAnimations3D.install_custom_animations(anim_player, skel_t)
			if is_ta_tu:
				var skel_w := _find_skeleton(inst)
				if skel_w:
					ta_tu_weapon_node = _attach_ta_tu_weapon(skel_w, path, arena_class_name)
				OutfitDye3D.apply_outfit_dye(inst, path, ta_tu_dye_index, ta_tu_weapon_node)
				demonic_cloud_node = SkillVFX3D.create_demonic_cloud_mount(realm_tier)
				add_child(demonic_cloud_node)
			elif is_arena_opponent:
				OutfitDye3D.apply_outfit_dye(inst, path, arena_dye_index, arena_weapon_node)

		_setup_animations()
		_play_anim("idle")

func _attach_ta_tu_weapon(skel_t: Skeleton3D, model_path: String, cls_name: String = "") -> Node3D:
	var old_ba := skel_t.get_node_or_null("TaTuWeaponAttachment")
	if old_ba:
		skel_t.remove_child(old_ba)
		old_ba.queue_free()
	var bone_idx := skel_t.find_bone("mixamorig_RightHand")
	if bone_idx == -1:
		bone_idx = skel_t.find_bone("mixamorig:RightHand")
	if bone_idx == -1:
		bone_idx = skel_t.find_bone("RightHand")
	if bone_idx == -1:
		return null
	var attach := BoneAttachment3D.new()
	attach.name = "TaTuWeaponAttachment"
	attach.bone_name = skel_t.get_bone_name(bone_idx)
	attach.bone_idx = bone_idx
	skel_t.add_child(attach)

	var eff_cls: String = cls_name if not cls_name.is_empty() else arena_class_name
	var w_cfg: Dictionary = _get_cultivator_weapon_config(eff_cls, model_path)
	var w_path: String = str(w_cfg.get("scene", "res://player/thanh_van_kiem_weapon.tscn"))
	if not ResourceLoader.exists(w_path):
		return null
	var w_packed := load(w_path) as PackedScene
	if not w_packed:
		return null
	var w_inst := w_packed.instantiate() as Node3D
	w_inst.name = "TaTuWeapon3D"
	w_inst.position = w_cfg.get("pos", Vector3.ZERO)
	w_inst.rotation_degrees = w_cfg.get("rot", Vector3.ZERO)
	w_inst.scale = w_cfg.get("scale", Vector3.ONE)
	attach.add_child(w_inst)
	return w_inst

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found:
			return found
	return null

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var found = _find_animation_player(c)
		if found:
			return found
	return null

func _setup_animations() -> void:
	if not anim_player:
		return
	if not anim_player.animation_finished.is_connected(_on_animation_finished):
		anim_player.animation_finished.connect(_on_animation_finished)

	if not is_beast_model:
		for a in ["idle", "run", "walk"]:
			var raw: String = ANIM_NAMES.get(a, "")
			if anim_player.has_animation(raw):
				anim_player.get_animation(raw).loop_mode = Animation.LOOP_LINEAR

		for a in ["attack_left", "attack_right", "skill", "hit", "dead"]:
			var raw: String = ANIM_NAMES.get(a, "")
			if anim_player.has_animation(raw):
				anim_player.get_animation(raw).loop_mode = Animation.LOOP_NONE

func _physics_process(delta: float) -> void:
	if not visible:
		return

	# Mobile & World Distance Sleep/Culling: ngủ đông quái ở xa để giảm tải CPU/GPU trên điện thoại
	if not is_arena_opponent and not is_world_boss and current_state != State.DEAD:
		_lod_cull_timer -= delta
		if _lod_cull_timer <= 0.0:
			_lod_cull_timer = 0.40
			var is_mob: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
			var max_d: float = 42.0 if is_mob else 95.0
			var ref_p: Node3D = target_player as Node3D if is_instance_valid(target_player) else null
			if not ref_p:
				var pl_list := get_tree().get_nodes_in_group("player")
				if pl_list.size() > 0 and pl_list[0] is Node3D:
					ref_p = pl_list[0] as Node3D
			if ref_p:
				var should_sleep: bool = global_position.distance_squared_to(ref_p.global_position) > (max_d * max_d)
				if should_sleep != _lod_sleeping:
					_lod_sleeping = should_sleep
					for ch in get_children():
						if ch is Node3D and not (ch is CollisionShape3D):
							(ch as Node3D).visible = not _lod_sleeping
					if is_instance_valid(anim_player):
						anim_player.active = not _lod_sleeping
		if _lod_sleeping:
			return

	if current_state == State.DEAD:
		is_airborne_combat = false
		if is_instance_valid(demonic_cloud_node):
			demonic_cloud_node.visible = false
		if not is_on_floor():
			velocity.y -= gravity * delta
		else:
			velocity.y = 0.0
		move_and_slide()
		return

	if is_instance_valid(king_aura_ring):
		king_aura_ring.rotate_y(delta * 0.85)
	if pack_aggro_timer > 0.0:
		pack_aggro_timer = maxf(0.0, pack_aggro_timer - delta)
	if _pack_call_cd > 0.0:
		_pack_call_cd = maxf(0.0, _pack_call_cd - delta)

	if attack_timer > 0.0:
		attack_timer -= delta
	if skill_timer > 0.0:
		skill_timer -= delta
	if _fly_callout_cd > 0.0:
		_fly_callout_cd = maxf(0.0, _fly_callout_cd - delta)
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
				take_damage(burn_dmg_per_sec)

	# Tìm người chơi gần nhất sớm để đánh giá trạng thái không chiến
	if not is_instance_valid(target_player):
		var players = get_tree().get_nodes_in_group("player")
		if players.size() > 0 and players[0] is Node3D:
			target_player = players[0] as Node3D

	var eff_spd: float = move_speed * (slow_mult if slow_timer > 0.0 else 1.0)
	var player_airborne: bool = is_instance_valid(target_player) and (
		(target_player.get("is_flying") == true) or (target_player.global_position.y - spawn_pos.y) > 1.35
	)
	var horiz_dist_p: float = 9999.0
	if is_instance_valid(target_player):
		var hp_diff: Vector3 = target_player.global_position - global_position
		horiz_dist_p = Vector2(hp_diff.x, hp_diff.z).length()
	var eff_aggro_range: float = aggro_range * (1.35 if (can_fly_monster and player_airborne) else 1.0)
	var want_air_combat: bool = can_fly_monster and not is_evading and player_airborne and horiz_dist_p <= eff_aggro_range

	if want_air_combat:
		if not is_airborne_combat:
			is_airborne_combat = true
			if _fly_callout_cd <= 0.0:
				_fly_callout_cd = 7.0
				var fly_msg := "☠ Tà Tu Ngự Ma Vân Truy Sát!" if is_ta_tu else "🪽 Ngự Không Truy Kích!"
				var fly_col := Color(0.92, 0.35, 1.0) if is_ta_tu else Color(1.0, 0.88, 0.35)
				_spawn_floating_text_3d(fly_msg, fly_col)
		var desired_y: float = maxf(spawn_pos.y + 0.65, target_player.global_position.y + 0.15)
		var fly_v_spd: float = maxf(6.8, eff_spd * 1.45)
		velocity.y = clampf((desired_y - global_position.y) * 3.8, -fly_v_spd, fly_v_spd)
	elif is_airborne_combat:
		# Người chơi đã hạ cánh hoặc thoát tầm -> bay hạ cánh mượt về mặt đất
		if is_on_floor() or global_position.y <= spawn_pos.y + 0.25:
			is_airborne_combat = false
			velocity.y = 0.0
		else:
			velocity.y = clampf((spawn_pos.y - global_position.y) * 3.2, -7.5, -1.8)
	else:
		if not is_on_floor():
			velocity.y -= gravity * delta
		else:
			velocity.y = 0.0

	# An toàn địa hình: Nếu quái bị rơi xuyên map / lọt vực -> kéo ngay về vị trí spawn an toàn
	if global_position.y < minf(spawn_pos.y - 12.0, -18.0):
		global_position = spawn_pos + Vector3(0.0, 0.5, 0.0)
		velocity = Vector3.ZERO
		is_airborne_combat = false

	if is_instance_valid(demonic_cloud_node):
		demonic_cloud_node.visible = is_airborne_combat
		if is_airborne_combat:
			demonic_cloud_node.rotate_y(delta * 1.35)

	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		velocity.x = move_toward(velocity.x, 0, move_speed * delta * 10.0)
		velocity.z = move_toward(velocity.z, 0, move_speed * delta * 10.0)
		move_and_slide()
		return

	# Boss Thế Giới tự hồi máu khi người chơi mải đánh quái nhỏ (>= 4s không gây sát thương lên Boss).
	# Nếu Boss hồi vượt mốc 50% HP thì reset cờ để khi bị đánh tụt xuống 50% lại triệu hồi tiếp 30 quái nhỏ!
	if is_world_boss and current_state != State.DEAD and current_hp < max_hp:
		_wb_last_hit_elapsed += delta
		if _wb_last_hit_elapsed >= 4.0:
			_wb_regen_accum += delta
			if _wb_regen_accum >= 1.0:
				_wb_regen_accum -= 1.0
				var heal_amt: int = maxi(1, int(round(float(max_hp) * 0.025)))
				current_hp = mini(max_hp, current_hp + heal_amt)
				_update_overhead_hud()
				_spawn_floating_text_3d("💚 Ma Vương Hồi Huyết +%d" % heal_amt, Color(0.40, 1.0, 0.55))
				if _wb_summon_triggered_below_50 and float(current_hp) > float(max_hp) * 0.50:
					_wb_summon_triggered_below_50 = false
					_spawn_floating_text_3d("☠ Boss hồi trên 50% HP — Sẵn sàng Tái Triệu Hồi!", Color(1.0, 0.32, 0.25))
		else:
			_wb_regen_accum = 0.0

	# Cơ chế Evade & Leash 3D cho Boss/Quái (tương đương boss_khu_vuc.gd 2D)
	if not is_arena_opponent and not is_summoned_minion:
		if is_evading:
			if Vector2(global_position.x - spawn_pos.x, global_position.z - spawn_pos.z).length() <= 1.6 and not is_airborne_combat:
				is_evading = false
				no_damage_timer = 0.0
				current_hp = max_hp
				_update_overhead_hud()
			else:
				var dir_ev: Vector3 = (spawn_pos - global_position)
				dir_ev.y = 0.0
				if dir_ev.length_squared() > 0.01:
					dir_ev = dir_ev.normalized()
				velocity.x = dir_ev.x * (move_speed * 1.35)
				velocity.z = dir_ev.z * (move_speed * 1.35)
				_look_at_target(spawn_pos, delta)
				_change_state(State.WALK, "fly" if is_airborne_combat else "run")
				move_and_slide()
				return
		elif current_hp < max_hp or Vector2(global_position.x - spawn_pos.x, global_position.z - spawn_pos.z).length() > 3.5:
			no_damage_timer += delta
			var max_leash: float = 58.0 if is_world_boss else (42.0 if is_boss_monster() else leash_distance)
			var no_dmg_evade: bool = (is_boss_monster() and not is_world_boss and no_damage_timer >= EVADE_NO_DAMAGE_SEC)
			if Vector2(global_position.x - spawn_pos.x, global_position.z - spawn_pos.z).length() > max_leash or no_dmg_evade:
				_begin_evade_3d()
				return

	if not is_busy and is_instance_valid(target_player):
		var dist: float = global_position.distance_to(target_player.global_position)
		var eff_atk_range: float = attack_range + (0.8 if is_airborne_combat else 0.0)
		var has_ranged_skill: bool = is_ta_tu or (is_beast_model and active_beast_id in ["ky_lan", "ung_long", "cung_ky", "chu_tuoc"])
		var eff_skill_range: float = 12.5 if has_ranged_skill else (eff_atk_range + (2.6 if active_beast_id in ["soi", "bach_ho", "hac_bao"] else 0.8))
		var chase_spd: float = eff_spd * (1.35 if is_airborne_combat else 1.0)
		var in_aggro_now: bool = (dist <= eff_aggro_range) or want_air_combat or (pack_aggro_timer > 0.0 and dist <= eff_aggro_range * 1.65)

		if in_aggro_now and not _was_in_combat:
			_was_in_combat = true
			_has_patrol_target = false
			_play_monster_sfx("aggro")
			_alert_nearby_pack()
		elif not in_aggro_now:
			_was_in_combat = false

		if in_aggro_now and is_bgm_boss_target() and not is_evading:
			GameSFX.notify_boss_combat(self, 5.5)

		if in_aggro_now and skill_timer <= 0.0 and dist <= eff_skill_range:
			_look_at_target(target_player.global_position, 1.0)
			perform_skill()
		elif dist <= eff_atk_range:
			if attack_timer <= 0.0:
				_look_at_target(target_player.global_position, 1.0)
				perform_attack()
			else:
				velocity.x = move_toward(velocity.x, 0, move_speed * delta * 5.0)
				velocity.z = move_toward(velocity.z, 0, move_speed * delta * 5.0)
				_change_state(State.IDLE, "fly" if is_airborne_combat else "idle")
				_look_at_target(target_player.global_position, delta)
		elif in_aggro_now:
			var dir: Vector3 = (target_player.global_position - global_position)
			dir.y = 0.0
			if dir.length_squared() > 0.01:
				dir = dir.normalized()
			velocity.x = dir.x * chase_spd
			velocity.z = dir.z * chase_spd
			_look_at_target(target_player.global_position, delta)
			_change_state(State.CHASE, "fly" if is_airborne_combat else "run")
		else:
			_process_natural_patrol(delta, eff_spd)
	elif is_busy:
		velocity.x = move_toward(velocity.x, 0, move_speed * delta * 8.0)
		velocity.z = move_toward(velocity.z, 0, move_speed * delta * 8.0)

	move_and_slide()

func _process_natural_patrol(delta: float, eff_spd: float) -> void:
	if is_arena_opponent:
		velocity.x = move_toward(velocity.x, 0, move_speed * delta * 5.0)
		velocity.z = move_toward(velocity.z, 0, move_speed * delta * 5.0)
		_change_state(State.IDLE, "idle")
		return
	var dist_home: float = Vector2(global_position.x - spawn_pos.x, global_position.z - spawn_pos.z).length()
	if dist_home > 6.5:
		_has_patrol_target = false
		var dir_home: Vector3 = (spawn_pos - global_position)
		dir_home.y = 0.0
		if dir_home.length_squared() > 0.01:
			dir_home = dir_home.normalized()
		velocity.x = dir_home.x * (eff_spd * 0.55)
		velocity.z = dir_home.z * (eff_spd * 0.55)
		_look_at_target(spawn_pos, delta)
		_change_state(State.WALK, "fly" if is_airborne_combat else "walk")
		return

	if _has_patrol_target:
		var d_pt: float = Vector2(global_position.x - _patrol_target.x, global_position.z - _patrol_target.z).length()
		if d_pt <= 0.65:
			_has_patrol_target = false
			_patrol_wait_timer = randf_range(2.8, 5.6)
			velocity.x = 0.0
			velocity.z = 0.0
			_change_state(State.IDLE, "idle")
		else:
			var dir_p: Vector3 = (_patrol_target - global_position)
			dir_p.y = 0.0
			if dir_p.length_squared() > 0.01:
				dir_p = dir_p.normalized()
			velocity.x = dir_p.x * (eff_spd * 0.42)
			velocity.z = dir_p.z * (eff_spd * 0.42)
			_look_at_target(_patrol_target, delta)
			_change_state(State.WALK, "walk")
	else:
		velocity.x = move_toward(velocity.x, 0, move_speed * delta * 5.0)
		velocity.z = move_toward(velocity.z, 0, move_speed * delta * 5.0)
		_change_state(State.IDLE, "idle")
		_patrol_wait_timer -= delta
		if _patrol_wait_timer <= 0.0:
			var ang := randf() * TAU
			var rad := randf_range(1.8, 4.6)
			_patrol_target = spawn_pos + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
			_has_patrol_target = true

# Cơ chế Gọi Bầy (Pack Call): Khi phát hiện địch hoặc bị đánh, gọi tối đa 2 đồng bọn đứng gần (<= 6.5m) cùng vây công!
func _alert_nearby_pack() -> void:
	if is_arena_opponent or _pack_call_cd > 0.0 or not is_inside_tree():
		return
	_pack_call_cd = 10.0
	var called_count := 0
	for m in get_tree().get_nodes_in_group("monster"):
		if not is_instance_valid(m) or m == self or not (m is Node3D):
			continue
		if m.get("current_state") == State.DEAD or (m.get("is_corner_king") == true) or (m.get("is_world_boss") == true):
			continue
		var m3 := m as Node3D
		if m3.global_position.distance_to(global_position) <= 6.5:
			m3.set("pack_aggro_timer", 7.5)
			m3.set("_pack_call_cd", 10.0)
			if is_instance_valid(target_player):
				m3.set("target_player", target_player)
			called_count += 1
			if called_count >= 2:
				break
	if called_count > 0:
		var pack_msg := "☠ Tà Đạo Vây Công!" if is_ta_tu else "🐺 Hú Gọi Bầy!"
		_spawn_floating_text_3d(pack_msg, Color(1.0, 0.55, 0.25))

func _look_at_target(target_pos: Vector3, delta: float) -> void:
	var dir: Vector3 = (target_pos - global_position).normalized()
	dir.y = 0.0
	if dir != Vector3.ZERO:
		var target_angle: float = atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_angle, rotation_speed * delta)

func perform_attack() -> void:
	is_busy = true
	current_state = State.ATTACK
	attack_timer = attack_cooldown

	if next_attack_is_left:
		_play_anim("attack_left")
	else:
		_play_anim("attack_right")
	next_attack_is_left = not next_attack_is_left

	var sc := get_tree().current_scene
	var fwd: Vector3 = transform.basis.z.normalized()
	if is_instance_valid(target_player):
		var to_p := target_player.global_position - global_position
		to_p.y = 0.0
		if to_p.length_squared() > 0.01:
			fwd = to_p.normalized()

	# 1) Tà Tu đánh thường bằng vũ khí & chưởng ấn ma đạo
	if is_ta_tu and sc and is_instance_valid(target_player):
		var shoot_dir := ((target_player.global_position + Vector3(0, 0.9, 0)) - (global_position + Vector3(0, 1.0, 0))).normalized()
		if arena_class_name in ["Pháp Tu", "Luyện Đan", "Trận Pháp"]:
			var b_col := Color(0.82, 0.22, 1.0) if arena_class_name == "Pháp Tu" else (Color(0.95, 0.28, 0.14) if arena_class_name == "Luyện Đan" else Color(0.95, 0.18, 0.55))
			SkillVFX3D.spawn_magic_bullet(sc, global_position, shoot_dir, b_col, self, attack_damage, target_player)
			GameSFX.play_3d("sfx_palm_cast", global_position, -5.0, 0.08)
			return
		elif arena_class_name == "Thể Tu":
			SkillVFX3D.spawn_heavy_swing(sc, global_position, fwd)
			GameSFX.play_3d("sfx_staff_swing", global_position, -4.5, 0.08)
		else:
			SkillVFX3D.spawn_sword_slash(sc, global_position, fwd, Color(0.96, 0.16, 0.36), 2.4)
			GameSFX.play_3d("sfx_sword_slash", global_position, -4.5, 0.08)
	elif is_beast_model and sc:
		# Vệt móng vuốt / kình lực cận chiến riêng cho từng nhóm Quái Thú + âm thanh cào/cắn thực tế
		_play_monster_sfx("attack")
		SkillVFX3D.spawn_beast_claw_slash(sc, global_position, fwd, _get_beast_vfx_color(), 2.6 if is_corner_king else 1.85, false)

	# Gây sát thương thực tế cho người chơi (và Linh Sủng trợ chiến đứng gần) ở giữa đòn vung cận chiến
	get_tree().create_timer(0.32).timeout.connect(func():
		if current_state == State.DEAD or not is_instance_valid(target_player):
			return
		var hit_reach: float = attack_range + (1.8 if is_airborne_combat else 1.1)
		if global_position.distance_to(target_player.global_position) <= hit_reach:
			if target_player.has_method("take_damage"):
				target_player.call("take_damage", attack_damage, self)
		_damage_nearby_companion_pet(global_position, hit_reach + 1.2, int(round(float(attack_damage) * 0.85)))
	, CONNECT_ONE_SHOT)

func _damage_nearby_companion_pet(origin: Vector3, radius: float, dmg: int) -> void:
	if not is_instance_valid(target_player) or dmg <= 0 or not target_player.has_method("damage_companion_pet"):
		return
	var pet_node = target_player.get("_companion_pet_node")
	if is_instance_valid(pet_node) and pet_node is Node3D:
		if (pet_node as Node3D).global_position.distance_to(origin) <= radius:
			target_player.call("damage_companion_pet", dmg)

func _begin_evade_3d() -> void:
	is_evading = true
	if is_bgm_boss_target():
		GameSFX.end_boss_combat(self)
	no_damage_timer = 0.0
	is_busy = false
	stun_timer = 0.0
	slow_timer = 0.0
	burn_timer = 0.0
	current_hp = max_hp
	_update_overhead_hud()
	_spawn_floating_text_3d("Hồi phục toàn bộ!", Color(0.35, 1.0, 0.55))

func _spawn_boss_warning_ring_3d(center_pos: Vector3, radius: float, duration: float, col: Color = Color(1.0, 0.22, 0.16)) -> void:
	var sc := get_tree().current_scene
	if sc:
		SkillVFX3D.spawn_telegraph_circle(sc, center_pos, radius, duration, col)

func _get_beast_vfx_color() -> Color:
	match active_beast_id:
		"soi": return Color(0.52, 0.92, 1.0)
		"bach_ho": return Color(0.85, 0.96, 1.0)
		"hac_bao": return Color(0.76, 0.28, 1.0)
		"cu_hung": return Color(1.0, 0.68, 0.24)
		"thiet_tru": return Color(0.95, 0.52, 0.22)
		"man_nguu": return Color(1.0, 0.78, 0.28)
		"nham_tich": return Color(1.0, 0.34, 0.08)
		"su_tu": return Color(1.0, 0.42, 0.12)
		"ky_lan": return Color(0.38, 1.0, 0.76)
		"ung_long": return Color(0.32, 0.86, 1.0)
		"cung_ky": return Color(0.92, 0.22, 0.58)
		"chu_tuoc": return Color(1.0, 0.48, 0.12)
		_: return Color(1.0, 0.35, 0.22)

func _play_monster_sfx(action: String) -> void:
	var vol_boost: float = 2.0 if is_corner_king else 0.0
	if is_ta_tu:
		if action == "hit":
			GameSFX.play_3d("sfx_palm_cast", global_position, -9.0, 0.15)
		return
	match action:
		"aggro":
			match active_beast_id:
				"soi": GameSFX.play_3d("sfx_wolf_growl", global_position, -4.5 + vol_boost, 0.10)
				"bach_ho", "hac_bao", "cung_ky": GameSFX.play_3d("sfx_tiger_roar", global_position, -5.0 + vol_boost, 0.10)
				"su_tu": GameSFX.play_3d("sfx_tiger_roar", global_position, -3.5 + vol_boost, 0.06)
				"cu_hung", "thiet_tru", "man_nguu": GameSFX.play_3d("sfx_heavy_beast_roar", global_position, -4.5 + vol_boost, 0.10)
				"nham_tich": GameSFX.play_3d("sfx_reptile_roar", global_position, -4.5 + vol_boost, 0.10)
				"ung_long": GameSFX.play_3d("sfx_dragon_roar", global_position, -3.5 + vol_boost, 0.08)
				"chu_tuoc": GameSFX.play_3d("sfx_bird_cry", global_position, -3.5 + vol_boost, 0.08)
				"ky_lan": GameSFX.play_3d("sfx_dragon_roar", global_position, -5.0 + vol_boost, 0.12)
		"attack":
			if active_beast_id in ["soi", "thiet_tru", "nham_tich", "ung_long"]:
				GameSFX.play_3d("sfx_beast_bite", global_position, -5.0 + vol_boost, 0.12)
			elif active_beast_id == "chu_tuoc":
				GameSFX.play_3d("sfx_bird_cry", global_position, -6.0 + vol_boost, 0.12)
			else:
				GameSFX.play_3d("sfx_beast_claw", global_position, -4.5 + vol_boost, 0.12)
		"skill":
			match active_beast_id:
				"soi": GameSFX.play_3d("sfx_wolf_growl", global_position, -2.5 + vol_boost, 0.08)
				"bach_ho", "hac_bao", "su_tu": GameSFX.play_3d("sfx_tiger_roar", global_position, -2.5 + vol_boost, 0.08)
				"cu_hung", "thiet_tru", "man_nguu":
					GameSFX.play_3d("sfx_heavy_beast_roar", global_position, -3.0 + vol_boost, 0.08)
					GameSFX.play_3d("sfx_phach_son_con", global_position, -4.5 + vol_boost, 0.08)
				"nham_tich":
					GameSFX.play_3d("sfx_reptile_roar", global_position, -3.0 + vol_boost, 0.08)
					GameSFX.play_3d("sfx_bao_dinh", global_position, -4.5 + vol_boost, 0.08)
				"ky_lan", "cung_ky":
					GameSFX.play_3d("sfx_dan_loi", global_position, -3.0 + vol_boost, 0.08)
				"ung_long":
					GameSFX.play_3d("sfx_dragon_roar", global_position, -2.5 + vol_boost, 0.06)
					GameSFX.play_3d("sfx_dragon_breath", global_position, -3.5 + vol_boost, 0.08)
				"chu_tuoc":
					GameSFX.play_3d("sfx_bird_cry", global_position, -2.5 + vol_boost, 0.08)
					GameSFX.play_3d("sfx_dragon_breath", global_position, -4.0 + vol_boost, 0.08)
		"hit":
			if active_beast_id == "chu_tuoc":
				GameSFX.play_3d("sfx_bird_cry", global_position, -8.5, 0.15)
			elif active_beast_id in ["ung_long", "nham_tich"]:
				GameSFX.play_3d("sfx_dragon_roar", global_position, -8.5, 0.15)
			else:
				GameSFX.play_3d("sfx_wolf_hit", global_position, -8.0, 0.15)
		"dead":
			match active_beast_id:
				"chu_tuoc": GameSFX.play_3d("sfx_bird_die", global_position, -3.5 + vol_boost, 0.08)
				"ung_long", "nham_tich", "ky_lan": GameSFX.play_3d("sfx_dragon_die", global_position, -3.5 + vol_boost, 0.08)
				"cu_hung", "thiet_tru", "man_nguu": GameSFX.play_3d("sfx_heavy_beast_die", global_position, -3.5 + vol_boost, 0.08)
				_: GameSFX.play_3d("sfx_wolf_die", global_position, -3.5 + vol_boost, 0.08)

func perform_skill() -> void:
	is_busy = true
	current_state = State.SKILL
	skill_timer = skill_cooldown
	_play_anim("skill")

	var sc := get_tree().current_scene
	var skill_dmg: int = int(round(float(attack_damage) * (1.65 if is_corner_king else 1.45)))
	if not sc or not is_instance_valid(target_player):
		return

	var to_p: Vector3 = target_player.global_position - global_position
	var fwd: Vector3 = Vector3(to_p.x, 0.0, to_p.z).normalized() if Vector2(to_p.x, to_p.z).length() > 0.05 else transform.basis.z.normalized()

	# === A. TÀ TU & ĐỐI THỦ LÔI ĐÀI DÙNG CHUNG BỘ KỸ NĂNG 6 HỆ PHÁI ===
	if is_ta_tu or is_arena_opponent:
		var unlocked_cnt: int = clampi((arena_realm_index if is_arena_opponent else int(Global.realm_index)) + 1, 1, 4)
		var chosen_slot: int = (arena_skill_step % unlocked_cnt) + 1
		arena_skill_step += 1
		var mult_tbl := [1.0, 1.35, 1.55, 1.80, 2.25]
		var arena_dmg: int = maxi(skill_dmg, int(round(float(attack_damage) * mult_tbl[chosen_slot])))
		var s_names := {
			"Kiếm Tu": ["", "Phi Kiếm Trảm", "Vạn Kiếm Quy Tông", "Thanh Vân Kiếm Trận", "Cự Kiếm Phá Thiên"],
			"Pháp Tu": ["", "Cửu Tiêu Thần Lôi", "Hàn Băng Bạo", "Phong Hỏa Liên Thành", "Thái Cổ Thần Lôi"],
			"Thể Tu": ["", "Bàn Cổ Chấn Địa", "Bá Vương Xung Kích", "Kim Cang Bất Hoại", "Thần Côn Trấn Thiên"],
			"Luyện Đan": ["", "Tam Muội Chân Hỏa", "Đan Lô Bạo Phá", "Vạn Độc Linh Vụ", "Dược Vương Kim Liên"],
			"Luyện Khí": ["", "Phi Chùy Trấn Kích", "Thiết Chùy Liệt Địa", "Huyền Thiết Hộ Giáp", "Vạn Binh Quy Tông"],
			"Trận Pháp": ["", "Linh Lực Trận Ấn", "Cửu Cung Khốn Trận", "Bát Quái Tụ Linh", "Cửu Trụ Tru Tiên Trận"]
		}
		var cls_list: Array = s_names.get(arena_class_name, s_names["Kiếm Tu"])
		var s_title: String = str(cls_list[chosen_slot])
		_spawn_floating_text_3d("⚡ %s! ⚡" % s_title, Color(1.0, 0.82, 0.25) if chosen_slot < 4 else Color(1.0, 0.30, 0.20))
		if chosen_slot >= 3:
			_spawn_boss_warning_ring_3d(target_player.global_position, 3.6 if chosen_slot == 4 else 2.8, 0.55)
		var captured_slot: int = chosen_slot
		var captured_dmg: int = arena_dmg
		var captured_tpos: Vector3 = target_player.global_position
		get_tree().create_timer(0.55).timeout.connect(func():
			if current_state == State.DEAD or not is_instance_valid(target_player):
				return
			var cur_sc = get_tree().current_scene
			if cur_sc:
				var hit_pos: Vector3 = target_player.global_position
				match arena_class_name:
					"Kiếm Tu":
						if captured_slot == 4: SkillVFX3D.spawn_colossal_greatsword(cur_sc, hit_pos, 4.0, 0, Color(1.0, 0.45, 0.15), 0)
						elif captured_slot == 3: SkillVFX3D.spawn_sword_array(cur_sc, hit_pos, 3.0, 3.0, 0, Color(0.2, 0.85, 0.7), 0, null)
						elif captured_slot == 2: SkillVFX3D.spawn_fan_swords(cur_sc, global_position + Vector3(0, 1.1, 0), fwd, Color(0.35, 0.85, 1.0), self, 0, target_player, 0)
						else: SkillVFX3D.spawn_sword_slash(cur_sc, global_position, fwd, Color(0.25, 0.85, 1.0), 2.8)
					"Pháp Tu":
						if captured_slot == 4: SkillVFX3D.spawn_ancient_thunder(cur_sc, hit_pos, 0, 0)
						elif captured_slot == 3: SkillVFX3D.spawn_fire_ring(cur_sc, self, 3.0, 0, 0)
						elif captured_slot == 2: SkillVFX3D.spawn_frost_burst(cur_sc, hit_pos, 0, 0)
						else: SkillVFX3D.spawn_lightning_strike(cur_sc, hit_pos, 0, null, 1.0, 0)
					"Thể Tu":
						if captured_slot == 4: SkillVFX3D.spawn_colossal_staff(cur_sc, hit_pos, 0, 0)
						elif captured_slot == 3: SkillVFX3D.spawn_golden_body_buff(cur_sc, self, 0, 3.5, 0)
						elif captured_slot == 2: SkillVFX3D.spawn_savage_dash(cur_sc, global_position, fwd, 0, 0)
						else: SkillVFX3D.spawn_ground_slam(cur_sc, global_position, fwd, 0, 0)
					"Luyện Đan":
						if captured_slot == 4: SkillVFX3D.spawn_medicine_lotus(cur_sc, hit_pos, 0, 0)
						elif captured_slot == 3: SkillVFX3D.spawn_alchemy_buff(cur_sc, self, 3.5, 0)
						elif captured_slot == 2: SkillVFX3D.spawn_exploding_cauldron(cur_sc, hit_pos, 0, 0)
						else: SkillVFX3D.spawn_fire_orb(cur_sc, global_position + Vector3(0, 1.2, 0), fwd, self, 0, target_player, 0)
					"Luyện Khí":
						if captured_slot == 4: SkillVFX3D.spawn_thousand_weapons(cur_sc, hit_pos, 0, 0)
						elif captured_slot == 3: SkillVFX3D.spawn_shield_barrier(cur_sc, self, 3.5, 0)
						elif captured_slot == 2: SkillVFX3D.spawn_lightning_anvil(cur_sc, global_position, fwd, 0, 0)
						else: SkillVFX3D.spawn_flying_hammer(cur_sc, global_position + Vector3(0, 1.2, 0), fwd, self, 0, target_player, 9.0, 13.5, 0)
					"Trận Pháp":
						if captured_slot == 4: SkillVFX3D.spawn_nine_pillars(cur_sc, hit_pos, 0, 0)
						elif captured_slot == 3: SkillVFX3D.spawn_spirit_gathering(cur_sc, self, 3.5, 0)
						elif captured_slot == 2: SkillVFX3D.spawn_binding_cage(cur_sc, hit_pos, 0, 0)
						else: SkillVFX3D.spawn_formation_disk(cur_sc, global_position + Vector3(0, 1.2, 0), fwd, self, 0, target_player, Color(0.2, 0.95, 0.75), 0)
					_:
						SkillVFX3D.spawn_explosion(cur_sc, captured_tpos + Vector3(0, 0.8, 0), Color(1.0, 0.78, 0.25), 2.4)
			var hit_range: float = attack_range + (5.0 if captured_slot >= 3 else 3.6)
			if global_position.distance_to(target_player.global_position) <= hit_range:
				if target_player.has_method("take_damage"):
					target_player.call("take_damage", captured_dmg, self)
			_damage_nearby_companion_pet(global_position, hit_range + 1.0, captured_dmg)
		, CONNECT_ONE_SHOT)
		return

	# === B. 4 NHÓM KỸ NĂNG ĐẶC TRƯNG CỦA 12 QUÁI THÚ & VƯƠNG THÚ 20X ===
	if is_beast_model:
		var v_col := _get_beast_vfx_color()
		var warn_dur: float = 0.72 if is_corner_king else 0.56
		_play_monster_sfx("skill")

		# Nhóm 1: Săn Mồi Tốc Độ (Sói Tuyết, Bạch Hổ, Hắc Báo) -> Liệt Phong Phốc Kích (Vồ tới xé gió)
		if active_beast_id in ["soi", "bach_ho", "hac_bao"]:
			var pounce_target: Vector3 = target_player.global_position
			var pounce_rad: float = 3.2 if is_corner_king else 2.4
			if is_corner_king:
				_spawn_floating_text_3d("⚡ Vương Thú Phốc Sát! ⚡", v_col)
			_spawn_boss_warning_ring_3d(pounce_target, pounce_rad, warn_dur, v_col)
			get_tree().create_timer(warn_dur).timeout.connect(func():
				if current_state == State.DEAD or not is_inside_tree() or not get_tree().current_scene:
					return
				var start_p := global_position
				var dash_vec := pounce_target - start_p
				var max_dash := 5.5
				if dash_vec.length() > max_dash:
					dash_vec = dash_vec.normalized() * max_dash
				if not is_airborne_combat:
					dash_vec.y = 0.0
				var end_p := _resolve_safe_dash_position(start_p, start_p + dash_vec)
				global_position = end_p
				SkillVFX3D.spawn_beast_pounce_vfx(get_tree().current_scene, start_p, end_p, v_col)
				GameSFX.play_3d("sfx_beast_claw", global_position, -2.5, 0.08)
				if is_instance_valid(target_player) and target_player.global_position.distance_to(end_p) <= (pounce_rad + 0.6) and target_player.has_method("take_damage"):
					target_player.call("take_damage", skill_dmg, self)
				_damage_nearby_companion_pet(end_p, pounce_rad + 1.0, skill_dmg)
			, CONNECT_ONE_SHOT)
			return

		# Nhóm 2: Giáp Nặng / Địa Chấn (Cự Hùng, Thiết Trư, Man Ngưu, Nham Tích) -> Chấn Địa Phá / Dung Nham Địa Liệt
		if active_beast_id in ["cu_hung", "thiet_tru", "man_nguu", "nham_tich"]:
			var slam_c: Vector3 = global_position + fwd * 1.4
			var slam_r: float = 4.8 if is_corner_king else 3.5
			var is_lava := (active_beast_id == "nham_tich")
			if is_corner_king:
				_spawn_floating_text_3d("🌋 Dung Nham Địa Liệt!" if is_lava else "💥 Vương Thú Chấn Địa!", v_col)
			_spawn_boss_warning_ring_3d(slam_c, slam_r, warn_dur + 0.10, v_col)
			get_tree().create_timer(warn_dur + 0.10).timeout.connect(func():
				if current_state == State.DEAD or not is_inside_tree() or not get_tree().current_scene:
					return
				SkillVFX3D.spawn_beast_earth_shatter(get_tree().current_scene, slam_c, slam_r, v_col, is_lava)
				if is_instance_valid(target_player):
					# Nhảy cao khinh công (> 1.45m trên mặt phẳng nổ) sẽ né được sóng chấn địa mặt đất!
					var p_pos := target_player.global_position
					var d_xz := Vector2(p_pos.x - slam_c.x, p_pos.z - slam_c.z).length()
					var d_y := p_pos.y - slam_c.y
					if d_xz <= slam_r and d_y <= 1.45 and target_player.has_method("take_damage"):
						target_player.call("take_damage", skill_dmg, self)
				_damage_nearby_companion_pet(slam_c, slam_r + 0.6, skill_dmg)
			, CONNECT_ONE_SHOT)
			return

		# Nhóm 3: Mãnh Thú Bá Vương (Sư Tử) -> Liệt Diễm Sư Hống 360°
		if active_beast_id == "su_tu":
			var roar_r: float = 5.2 if is_corner_king else 3.9
			if is_corner_king:
				_spawn_floating_text_3d("🔥 Liệt Diễm Sư Vương Hống! 🔥", v_col)
			_spawn_boss_warning_ring_3d(global_position, roar_r, warn_dur, v_col)
			get_tree().create_timer(warn_dur).timeout.connect(func():
				if current_state == State.DEAD or not is_inside_tree() or not get_tree().current_scene:
					return
				SkillVFX3D.spawn_beast_roar_wave(get_tree().current_scene, global_position, roar_r, v_col)
				if is_instance_valid(target_player) and target_player.global_position.distance_to(global_position) <= roar_r and target_player.has_method("take_damage"):
					target_player.call("take_damage", skill_dmg, self)
				_damage_nearby_companion_pet(global_position, roar_r + 0.6, skill_dmg)
			, CONNECT_ONE_SHOT)
			return

		# Nhóm 4: Tứ Đại Thần Thú Tiên Giới (Kỳ Lân, Ứng Long, Cùng Kỳ, Chu Tước) -> Tuyệt kỹ Nguyên Tố Tầm Xa & Không Chiến
		var elem_pos: Vector3 = target_player.global_position
		var elem_r: float = 4.5 if is_corner_king else 3.4
		if is_corner_king:
			_spawn_floating_text_3d("✦ Thần Thú Thiên Phạt! ✦", v_col)
		_spawn_boss_warning_ring_3d(elem_pos, elem_r, warn_dur, v_col)
		get_tree().create_timer(warn_dur).timeout.connect(func():
			if current_state == State.DEAD or not is_inside_tree() or not get_tree().current_scene:
				return
			SkillVFX3D.spawn_divine_beast_skill_vfx(get_tree().current_scene, active_beast_id, global_position, elem_pos, self)
			if is_instance_valid(target_player) and target_player.global_position.distance_to(elem_pos) <= elem_r and target_player.has_method("take_damage"):
				target_player.call("take_damage", skill_dmg, self)
			_damage_nearby_companion_pet(elem_pos, elem_r + 0.6, skill_dmg)
		, CONNECT_ONE_SHOT)
		return

	# === C. KỸ NĂNG ĐỘC QUYỀN CỰC MẠNH CỦA BOSS THẾ GIỚI ===
	if is_world_boss:
		var wb_phase: int = arena_skill_step % 3
		arena_skill_step += 1
		var wb_dmg: int = int(round(float(attack_damage) * (2.2 if wb_phase < 2 else 2.6)))
		var wb_target_pos: Vector3 = target_player.global_position
		var wb_rad: float = 5.5 if wb_phase == 2 else 4.6
		var wb_titles := [
			"⚔ Thiên Ma Diệt Thế Kiếm! ⚔",
			"⚡ Cửu Tiêu Hỗn Độn Lôi! ⚡",
			"🔥 Huyết Hải Ma Vương Nộ Hống! 🔥"
		]
		var wb_center: Vector3 = global_position if wb_phase == 2 else wb_target_pos
		_spawn_floating_text_3d(wb_titles[wb_phase], Color(1.0, 0.25, 0.18))
		_spawn_boss_warning_ring_3d(wb_center, wb_rad, 0.80, Color(1.0, 0.18, 0.18))
		get_tree().create_timer(0.80).timeout.connect(func():
			if current_state == State.DEAD or not is_inside_tree() or not get_tree().current_scene:
				return
			var cur_sc = get_tree().current_scene
			if wb_phase == 0:
				SkillVFX3D.spawn_colossal_greatsword(cur_sc, wb_center, wb_rad, 0, Color(1.0, 0.22, 0.18), 2)
				SkillVFX3D.spawn_beast_earth_shatter(cur_sc, wb_center, wb_rad, Color(1.0, 0.25, 0.12), true)
			elif wb_phase == 1:
				SkillVFX3D.spawn_ancient_thunder(cur_sc, wb_center, 0, 2)
				SkillVFX3D.spawn_nine_pillars(cur_sc, wb_center, 0, 2)
			else:
				SkillVFX3D.spawn_beast_roar_wave(cur_sc, wb_center, wb_rad + 0.8, Color(1.0, 0.18, 0.15))
				SkillVFX3D.spawn_explosion(cur_sc, wb_center + Vector3(0, 1.0, 0), Color(1.0, 0.25, 0.20), wb_rad)
			if is_instance_valid(target_player) and target_player.global_position.distance_to(wb_center) <= wb_rad and target_player.has_method("take_damage"):
				target_player.call("take_damage", wb_dmg, self)
			_damage_nearby_companion_pet(wb_center, wb_rad + 1.0, wb_dmg)
		, CONNECT_ONE_SHOT)
		return

	if is_boss_monster() and not is_arena_opponent:
		_spawn_floating_text_3d("⚡ Ma Vương Nộ Hống! ⚡", Color(1.0, 0.28, 0.22))
		_spawn_boss_warning_ring_3d(global_position, attack_range + 2.4, 0.62)

	get_tree().create_timer(0.55).timeout.connect(func():
		if current_state == State.DEAD or not is_instance_valid(target_player):
			return
		var cur_sc = get_tree().current_scene
		if cur_sc:
			SkillVFX3D.spawn_beast_roar_wave(cur_sc, global_position, attack_range + 2.2, Color(0.95, 0.25, 0.25))
		if global_position.distance_to(target_player.global_position) <= attack_range + 2.2:
			if target_player.has_method("take_damage"):
				target_player.call("take_damage", skill_dmg, self)
		_damage_nearby_companion_pet(global_position, attack_range + 3.5, skill_dmg)
	, CONNECT_ONE_SHOT)

func take_damage(amount: int) -> void:
	if current_state == State.DEAD:
		return
	if is_evading:
		_spawn_floating_text_3d("Miễn nhiễm!", Color(0.65, 0.92, 1.0))
		return
	no_damage_timer = 0.0
	pack_aggro_timer = maxf(pack_aggro_timer, 7.5)
	_alert_nearby_pack()

	var mitigated: int = amount
	if defense_value > 0:
		# Phòng thủ thực tế cho Quái / Vương Thú / Boss Thế Giới / Lôi Đài (luôn giữ tối thiểu 15% sát thương xuyên giáp)
		var min_chip: int = maxi(1, int(round(float(amount) * 0.15)))
		var def_reduce: int = int(round(float(defense_value) * (0.35 if is_arena_opponent else 0.45)))
		mitigated = maxi(min_chip, amount - def_reduce)
	var actual_dmg: int = maxi(1, mitigated)
	if name == "DuelOpponent3D":
		var duel_floor: int = maxi(1, int(ceil(float(max_hp) * 0.10)))
		if current_hp - actual_dmg <= duel_floor:
			var shown_d: int = maxi(0, current_hp - duel_floor)
			current_hp = duel_floor
			_update_overhead_hud()
			if shown_d > 0:
				_spawn_floating_text_3d("-%d" % shown_d, Color(1.0, 0.35, 0.25))
			var osm := get_node_or_null("/root/OnlineSystemsManager")
			if osm and osm.has_method("trigger_duel_10_percent_stop"):
				osm.call("trigger_duel_10_percent_stop", false)
			return
	current_hp = maxi(0, current_hp - actual_dmg)
	_update_overhead_hud()
	_spawn_floating_text_3d("-%d" % actual_dmg, Color(1.0, 0.35, 0.25))

	if is_instance_valid(target_player) and target_player.has_method("_apply_sect_lifesteal"):
		target_player.call("_apply_sect_lifesteal", actual_dmg)

	if is_world_boss:
		_wb_last_hit_elapsed = 0.0
		_wb_regen_accum = 0.0
		var wbm = get_node_or_null("/root/WorldBossManager")
		if wbm and wbm.has_method("record_damage"):
			wbm.call("record_damage", Global.player_name, actual_dmg)
		if current_hp > 0 and not _wb_summon_triggered_below_50 and float(current_hp) <= float(max_hp) * 0.50:
			_wb_summon_triggered_below_50 = true
			_summon_world_boss_minions(30)

	if current_hp <= 0:
		perform_death()
	else:
		if is_bgm_boss_target():
			GameSFX.notify_boss_combat(self, 6.0)
		_play_monster_sfx("hit")
		if not is_busy:
			is_busy = true
			current_state = State.HURT
			_play_anim("hit")

func apply_stun(duration: float, label_text: String = "Choáng!") -> void:
	if current_state == State.DEAD:
		return
	var actual_dur: float = duration * 0.5 if is_boss_monster() else duration
	stun_timer = maxf(stun_timer, actual_dur)
	var txt: String = ("Kháng Choáng 50%% (%s)" % label_text) if is_boss_monster() else ("⚡ " + label_text)
	_spawn_floating_text_3d(txt, Color(0.35, 0.95, 0.9))

func apply_slow(duration: float, mult: float = 0.45) -> void:
	if current_state == State.DEAD:
		return
	var actual_dur: float = duration * 0.7 if is_boss_monster() else duration
	var actual_mult: float = lerpf(1.0, mult, 0.6) if is_boss_monster() else mult
	slow_timer = maxf(slow_timer, actual_dur)
	slow_mult = clampf(actual_mult, 0.2, 0.95)
	_spawn_floating_text_3d("❄ Làm Chậm!", Color(0.4, 0.88, 1.0))

func apply_burn(duration: float, tick_dmg: int = 12) -> void:
	if current_state == State.DEAD:
		return
	burn_timer = maxf(burn_timer, duration)
	burn_dmg_per_sec = maxi(1, tick_dmg)
	_spawn_floating_text_3d("🔥 Thiêu Đốt!", Color(1.0, 0.5, 0.15))

func perform_death() -> void:
	is_busy = true
	current_state = State.DEAD
	if is_bgm_boss_target():
		GameSFX.end_boss_combat(self)
	velocity = Vector3.ZERO
	_play_monster_sfx("dead")
	_play_anim("dead")

	SkillVFX3D.update_overhead_hp_bar_3d(self, 0, max_hp, false)
	if label_hp_bar:
		label_hp_bar.text = "[ ĐÃ CHIẾN THẮNG ]" if is_arena_opponent else "[ ĐÃ TRẢM SÁT ]"
		label_hp_bar.modulate = Color(0.35, 1.0, 0.65) if is_arena_opponent else Color(0.7, 0.7, 0.7)

	if is_summoned_minion:
		var col_m = get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col_m:
			col_m.set_deferred("disabled", true)
		if label_hp_bar:
			label_hp_bar.text = "[ ĐÃ TAN BIẾN ]"
		get_tree().create_timer(1.4).timeout.connect(queue_free, CONNECT_ONE_SHOT)
		return

	if is_arena_opponent:
		var col_a = get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col_a:
			col_a.set_deferred("disabled", true)
		arena_opponent_defeated.emit(self)
		get_tree().create_timer(1.8).timeout.connect(queue_free, CONNECT_ONE_SHOT)
		return

	_grant_kill_rewards()

	if is_world_boss:
		_clear_world_boss_minions()
		var wbm = get_node_or_null("/root/WorldBossManager")
		if wbm and wbm.has_method("on_world_boss_defeated"):
			wbm.call("on_world_boss_defeated", self)
		get_tree().create_timer(3.5).timeout.connect(queue_free, CONNECT_ONE_SHOT)
		return

	# Hồi sinh tự động sau respawn_time giây
	var col = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.set_deferred("disabled", true)

	get_tree().create_timer(2.4).timeout.connect(func():
		if is_inside_tree() and current_state == State.DEAD:
			visible = false
	, CONNECT_ONE_SHOT)

	get_tree().create_timer(respawn_time).timeout.connect(_respawn_monster, CONNECT_ONE_SHOT)

func _respawn_monster() -> void:
	if not is_inside_tree():
		return
	global_position = spawn_pos
	current_hp = max_hp
	current_state = State.IDLE
	is_busy = false
	is_airborne_combat = false
	visible = true
	var col = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.set_deferred("disabled", false)
	_update_overhead_hud()
	_play_anim("idle")

func _summon_world_boss_minions(count: int = 30) -> void:
	if not is_inside_tree():
		return
	var sc := get_tree().current_scene
	if not sc:
		return
	var packed := load("res://combat/Monster3D.tscn") as PackedScene
	if not packed:
		return

	# Dọn bớt tham chiếu quái đã chết trước đó
	var alive_list: Array[Node] = []
	for m in _wb_summoned_minions:
		if is_instance_valid(m) and m.is_inside_tree() and m.get("current_state") != State.DEAD:
			alive_list.append(m)
	_wb_summoned_minions = alive_list

	_spawn_floating_text_3d("🔥 MA VƯƠNG NỘ HỐNG: TRIỆU HỒI %d YÊU BINH TRỢ CHIẾN! 🔥" % count, Color(1.0, 0.22, 0.18))
	GameSFX.play_3d("sfx_dragon_roar", global_position, 0.0, 0.05)
	SkillVFX3D.spawn_explosion(sc, global_position + Vector3(0, 1.2, 0), Color(0.95, 0.14, 0.22), 5.5)

	var mult: Dictionary = REALM_TIER_MULTIPLIERS.get(realm_tier, REALM_TIER_MULTIPLIERS["Hạ Giới"])
	var m_hp: int = maxi(45, int(round(65.0 * float(mult["hp_mult"]))))
	var m_atk: int = maxi(8, int(round(14.0 * float(mult["atk_mult"]))))

	var space := get_world_3d().direct_space_state if get_world_3d() else null
	for i in range(count):
		var tpl: Dictionary = WORLD_BOSS_MINION_TEMPLATES[i % WORLD_BOSS_MINION_TEMPLATES.size()]
		var minion := packed.instantiate() as CharacterBody3D
		minion.name = "WB_Minion_%d_%d" % [Time.get_ticks_msec() % 10000, i]
		minion.set("is_summoned_minion", true)
		minion.set("is_world_boss", false)
		minion.set("is_corner_king", false)
		minion.set("is_arena_opponent", false)
		minion.set("monster_type", str(tpl["mtype"]))
		minion.set("realm_tier", realm_tier)
		minion.set("active_model_override", str(tpl["model"]))
		minion.set("custom_title", str(tpl["title"]))
		minion.set("max_hp", m_hp)
		minion.set("current_hp", m_hp)
		minion.set("attack_damage", m_atk)
		minion.set("exp_reward", 0)
		minion.set("aggro_range", 44.0)
		minion.set("move_speed", 4.1)
		minion.scale = Vector3.ONE * 0.85

		var ring_idx: int = 0 if i < 15 else 1
		var ang: float = (float(i % 15) / 15.0) * TAU + (0.21 if ring_idx == 1 else 0.0)
		var rad: float = 6.2 if ring_idx == 0 else 11.4
		var spawn_p := global_position + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		if space:
			var q := PhysicsRayQueryParameters3D.create(Vector3(spawn_p.x, global_position.y + 18.0, spawn_p.z), Vector3(spawn_p.x, global_position.y - 18.0, spawn_p.z))
			q.collision_mask = 1
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				spawn_p.y = (hit["position"] as Vector3).y + 0.08
		sc.add_child(minion)
		minion.global_position = spawn_p
		minion.set("spawn_pos", spawn_p)
		if is_instance_valid(target_player):
			minion.set("target_player", target_player)
		_wb_summoned_minions.append(minion)

func _clear_world_boss_minions() -> void:
	for m in _wb_summoned_minions:
		if is_instance_valid(m):
			m.queue_free()
	_wb_summoned_minions.clear()

func _grant_kill_rewards() -> void:
	if Global.has_method("record_monster_kill"):
		Global.record_monster_kill()

	if is_boss_monster():
		var qm = get_node_or_null("/root/QuestManager")
		if qm and qm.has_method("record_boss_kill"):
			qm.call("record_boss_kill")

	var p: Node = target_player
	if not is_instance_valid(p):
		var players = get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			p = players[0]

	if is_instance_valid(p) and p.has_method("add_exp"):
		p.call("add_exp", exp_reward)

	# Khống chế chặt Linh Thạch (tiền tệ nạp/cao cấp) chống lạm phát kinh tế game:
	# - Quái thường: 25% rơi 1..3 viên | Tà Tu: 35% rơi 2..5 viên
	# - Boss Vương Thú: 100% rơi 8..25 viên | Boss Thế Giới: 100% rơi 15..45 viên
	var island_id: String = BiCanhConfig.monster_type_to_island_id(monster_type)
	var drop_idx: int = 0
	var loot_lines: Array[String] = ["+%d EXP" % exp_reward]

	var stone_qty: int = 0
	var wb_stone_qual: String = ""
	if is_world_boss or ("Boss Thế Giới" in monster_type):
		# Siết chặt Linh Thạch Không Khóa từ Boss Thế Giới để giữ giá trị Tiên Ngọc nạp
		if realm_tier == "Hạ Giới":
			stone_qty = 10; wb_stone_qual = "Trung phẩm"
		elif realm_tier == "Thượng Giới":
			stone_qty = 5; wb_stone_qual = "Thượng phẩm"
		else:
			stone_qty = 3; wb_stone_qual = "Cực phẩm"
	elif is_boss_monster():
		stone_qty = 8 if realm_tier == "Hạ Giới" else (15 if realm_tier == "Thượng Giới" else 25)
	elif is_ta_tu:
		if randf() < 0.35:
			stone_qty = randi_range(2, 3) if realm_tier == "Thượng Giới" else randi_range(3, 5)
	else:
		if randf() < 0.25:
			stone_qty = 1 if realm_tier == "Hạ Giới" else (randi_range(1, 2) if realm_tier == "Thượng Giới" else randi_range(2, 3))

	if stone_qty > 0:
		var stone_qual: String = wb_stone_qual if not wb_stone_qual.is_empty() else _roll_spirit_stone_quality(is_boss_monster())
		# CHỈ Boss Thế Giới mới rơi Linh Thạch Không Khóa; Quái thường / Tà Tu / Boss Vương Thú rơi Linh Thạch Khóa
		var stone_is_bound: bool = wb_stone_qual.is_empty()
		var stone_item: Dictionary = VatPham.create_spirit_stone(stone_qual, stone_qty, "", stone_is_bound)
		_spawn_ground_loot(p, stone_item, drop_idx)
		drop_idx += 1
		loot_lines[0] += " | Rơi %d %s" % [stone_qty, stone_item["name"]]

	# CHỈ BOSS MỚI RƠI VẬT PHẨM (Trang Bị, Đan Dược, Công Pháp, Nguyên Liệu Boss)
	# QUÁI THƯỜNG CHỈ RƠI NGUYÊN LIỆU (Thảo Dược / Khoáng Thạch đặc sản khu vực)
	if is_world_boss or ("Boss Thế Giới" in monster_type):
		var boss_qual: String = _roll_tier_quality(true)
		var blood_mat: Dictionary = VatPham.create_boss_material(boss_qual, "%s Chân Long Tinh Huyết" % boss_qual, 1)
		_spawn_ground_loot(p, blood_mat, drop_idx)
		drop_idx += 1
		loot_lines.append("★ Rơi " + str(blood_mat["name"]))

		var core_mat: Dictionary = VatPham.create_boss_material(boss_qual, "%s Yêu Hoàng Nội Đan" % boss_qual, 1)
		_spawn_ground_loot(p, core_mat, drop_idx)
		drop_idx += 1
		loot_lines.append("★ Rơi " + str(core_mat["name"]))

		var boss_gear: Dictionary = VatPham.generate_synced_equipment(boss_qual, true, "Thế Giới")
		_spawn_ground_loot(p, boss_gear, drop_idx)
		drop_idx += 1
		loot_lines.append("★ Rơi " + str(boss_gear["name"]))

		if randf() < 0.50:
			var cp_item: Dictionary = VatPham.create_cong_phap(boss_qual, "", realm_tier)
			_spawn_ground_loot(p, cp_item, drop_idx)
			drop_idx += 1
			loot_lines.append("📖 Rơi " + str(cp_item["name"]))
	elif is_boss_monster():
		var boss_qual: String = _roll_tier_quality(true)
		var boss_mat: Dictionary = VatPham.create_boss_material(boss_qual, "%s Yêu Vương Nội Đan" % boss_qual, 1)
		_spawn_ground_loot(p, boss_mat, drop_idx)
		drop_idx += 1
		loot_lines.append("Rơi " + str(boss_mat["name"]))

		var boss_gear: Dictionary = _roll_region_equipment(island_id, boss_qual, true)
		_spawn_ground_loot(p, boss_gear, drop_idx)
		drop_idx += 1
		loot_lines.append("★ Rơi " + str(boss_gear["name"]))

		if randf() < 0.45:
			var boss_pill: Dictionary = VatPham.create_pill(boss_qual)
			_spawn_ground_loot(p, boss_pill, drop_idx)
			drop_idx += 1
			loot_lines.append("💊 Rơi " + str(boss_pill["name"]))
	else:
		# Quái thường & Tà Tu: CHỈ rơi nguyên liệu (Thảo Dược / Khoáng Thạch đặc sản theo 4 Khu Vực)
		var mat_drop_chance: float = 0.80 if is_ta_tu else 0.65
		if randf() < mat_drop_chance:
			var mat_q: String = _roll_tier_quality(false)
			if randf() < 0.52:
				var herb_name: String = _get_region_herb_name(island_id)
				var herb: Dictionary = VatPham.create_herb(mat_q, herb_name, 1, realm_tier)
				_spawn_ground_loot(p, herb, drop_idx)
				drop_idx += 1
				loot_lines.append("Rơi " + str(herb["name"]))
			else:
				var ore_name: String = _get_region_ore_name(island_id)
				var ore: Dictionary = VatPham.create_ore(mat_q, ore_name, 1, realm_tier)
				_spawn_ground_loot(p, ore, drop_idx)
				drop_idx += 1
				loot_lines.append("Rơi " + str(ore["name"]))

	# Cơ chế Thu Phục Thú Cưỡi: CHỈ rơi khi hạ gục Boss Vương Thú (is_corner_king) trong 12 Bí Cảnh!
	# Quái thường không rơi thú cưỡi. Tỷ lệ giữ nguyên: 10% (Hạ Giới) | 5% (Thượng Giới) | 1% (Tiên Giới)
	if is_corner_king and is_beast_model and not active_beast_id.is_empty():
		var tame_rate: float = BiCanhConfig.get_tame_rate(realm_tier)
		if randf() < tame_rate:
			var t_res := Global.unlock_or_upgrade_mount(active_beast_id)
			if bool(t_res.get("success", false)):
				GameSFX.play("rune", -1.5)
				var m_name: String = str(t_res.get("name", active_beast_id))
				var m_lv: int = int(t_res.get("level", 1))
				if bool(t_res.get("is_new", false)):
					loot_lines.append("🐉 THU PHỤC THÚ CƯỠI MỚI: %s! [M]" % m_name)
					if is_instance_valid(p) and p.has_method("show_floating_text"):
						p.call("show_floating_text", p.global_position + Vector3(0, 2.8, 0), "🐉 THU PHỤC THÀNH CÔNG: %s! (Nhấn [M] để cưỡi)" % m_name, Color(1.0, 0.88, 0.25))
				else:
					loot_lines.append("⬆ NÂNG CẤP THÚ CƯỠI: %s (Cấp %d)!" % [m_name, m_lv])
					if is_instance_valid(p) and p.has_method("show_floating_text"):
						p.call("show_floating_text", p.global_position + Vector3(0, 2.8, 0), "⬆ TINH HỒN THÚ CƯỠI: %s đạt Cấp %d!" % [m_name, m_lv], Color(0.45, 0.96, 1.0))

	_spawn_floating_text_3d("\n".join(loot_lines), Color(1.0, 0.90, 0.32))

func _roll_spirit_stone_quality(is_boss: bool) -> String:
	# Khóa trần Linh Thạch tối đa ở Tiên phẩm và phân tầng chuẩn theo 3 Giới Vực:
	# Hạ Giới: Hạ / Trung | Thượng Giới: Thượng / Cực | Tiên Giới: Cực / Tiên
	match realm_tier:
		"Thượng Giới":
			return "Cực phẩm" if is_boss else ("Cực phẩm" if randf() < 0.20 else "Thượng phẩm")
		"Tiên Giới":
			return "Tiên phẩm" if is_boss else ("Tiên phẩm" if randf() < 0.20 else "Cực phẩm")
		_:
			return "Trung phẩm" if is_boss else ("Trung phẩm" if randf() < 0.20 else "Hạ phẩm")

func _roll_tier_quality(is_boss: bool) -> String:
	var chosen: String = "Hạ phẩm"
	var is_wb: bool = is_world_boss or ("Boss Thế Giới" in monster_type)
	match realm_tier:
		"Thượng Giới":
			if is_boss:
				var pool_b := ["Cực phẩm", "Tiên phẩm", "Hậu Thiên Linh Bảo"]
				chosen = pool_b[randi() % pool_b.size()]
			else:
				var pool := ["Thượng phẩm", "Cực phẩm", "Tiên phẩm"]
				chosen = pool[randi() % pool.size()]
		"Tiên Giới":
			if is_wb:
				var pool_wb := ["Hậu Thiên Linh Bảo", "Tiên Thiên Linh Bảo", "Thánh Khí"]
				chosen = pool_wb[randi() % pool_wb.size()]
			elif is_boss:
				var pool_b := ["Hậu Thiên Linh Bảo", "Tiên Thiên Linh Bảo"]
				chosen = pool_b[randi() % pool_b.size()]
			else:
				var pool := ["Tiên phẩm", "Hậu Thiên Linh Bảo"]
				chosen = pool[randi() % pool.size()]
		_:
			# Hạ Giới: Trần cứng tối đa Cực phẩm (TUYỆT ĐỐI không rơi Tiên phẩm!)
			if is_boss:
				var pool_b := ["Trung phẩm", "Thượng phẩm", "Cực phẩm"]
				chosen = pool_b[randi() % pool_b.size()]
			else:
				var pool := ["Hạ phẩm", "Trung phẩm", "Thượng phẩm"]
				chosen = pool[randi() % pool.size()]
	return VatPham.clamp_quality_to_realm(chosen, realm_tier)

func _get_region_herb_name(island_id: String) -> String:
	var high_realm: bool = (realm_tier != "Hạ Giới")
	match island_id:
		"plains": return "Nhân Sâm" if high_realm else "Linh Thảo"
		"forest": return "Nhân Sâm" if high_realm else "Linh Chi"
		"desert": return "Tuyết Liên" if high_realm else "Linh Chi"
		"swamp":  return "Tuyết Liên" if realm_tier == "Tiên Giới" else "U Lan Hoa"
		_:        return "Linh Thảo"

func _get_region_ore_name(island_id: String) -> String:
	var high_realm: bool = (realm_tier != "Hạ Giới")
	match island_id:
		"plains": return "Bạch Ngân" if high_realm else "Thanh Đồng"
		"forest": return "Tiên Thạch" if high_realm else "Huyền Thiết"
		"desert": return "Thiên Thạch" if high_realm else "Xích Thiết"
		"swamp":  return "Thiên Thạch" if high_realm else "Huyền Thiết"
		_:        return "Huyền Thiết"

func _roll_region_equipment(island_id: String, qual: String, is_boss_reward: bool) -> Dictionary:
	var cats: Array[String] = []
	match island_id:
		"plains": cats = ["Giày", "Pháp Bảo"]
		"forest": cats = ["Y Phục", "Nón Mão"]
		"desert": cats = ["Pháp Bảo", "Y Phục"]
		"swamp":  cats = ["Phụ Kiện", "Trận Bàn"]
		_:        cats = ["Pháp Bảo", "Y Phục", "Nón Mão", "Phụ Kiện", "Giày", "Trận Bàn"]
	var chosen_cat: String = cats[randi() % cats.size()]
	var suffix: String = "Yêu Vương" if is_boss_reward else ""
	return VatPham.create_equipment(chosen_cat, qual, {}, is_boss_reward, suffix)

func _resolve_safe_dash_position(start_p: Vector3, desired_p: Vector3) -> Vector3:
	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return desired_p
	var exclude_rids: Array[RID] = [get_rid()]
	if is_instance_valid(target_player) and target_player is CollisionObject3D:
		exclude_rids.append((target_player as CollisionObject3D).get_rid())

	# 1. Raycast ngang kiểm tra tường / núi chắn giữa đường tốc biến
	var ray_from := start_p + Vector3(0.0, 0.95, 0.0)
	var ray_to := desired_p + Vector3(0.0, 0.95, 0.0)
	var candidate := desired_p
	if ray_from.distance_squared_to(ray_to) > 0.01:
		var wall_q := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
		wall_q.exclude = exclude_rids
		var wall_hit := space_state.intersect_ray(wall_q)
		if not wall_hit.is_empty():
			var hit_pos: Vector3 = wall_hit.get("position", ray_from)
			var dir_back := (ray_from - hit_pos)
			dir_back.y = 0.0
			if dir_back.length() > 0.01:
				dir_back = dir_back.normalized() * 0.80
			candidate = Vector3(hit_pos.x + dir_back.x, start_p.y, hit_pos.z + dir_back.z)

	# 2. Raycast dọc xuống tìm mặt đất vững tại điểm đáp (tránh rơi xuyên map / lọt vực)
	if not is_airborne_combat:
		var ground_q := PhysicsRayQueryParameters3D.create(
			Vector3(candidate.x, candidate.y + 4.0, candidate.z),
			Vector3(candidate.x, candidate.y - 10.0, candidate.z)
		)
		ground_q.exclude = exclude_rids
		var g_hit := space_state.intersect_ray(ground_q)
		if g_hit.is_empty():
			return start_p
		var g_pos: Vector3 = g_hit.get("position", candidate)
		candidate.y = g_pos.y + 0.08
	return candidate

func _spawn_ground_loot(p: Node, item_data: Dictionary, drop_index: int = 0) -> void:
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene:
		var p3d: Node3D = p as Node3D
		LootDrop3D.spawn_drop(scene, global_position, item_data, p3d, drop_index)
		return
	_give_loot_to_player(p, item_data)

func _give_loot_to_player(p: Node, item_data: Dictionary) -> void:
	if is_instance_valid(p) and p.has_method("collect_item"):
		p.call("collect_item", item_data)
		return
	var scene := get_tree().current_scene
	if scene:
		var ui = scene.get_node_or_null("CharacterUI")
		if ui and ui.has_method("add_item"):
			ui.call("add_item", item_data)
			return
	Global.add_item_to_inventory(item_data)

func _spawn_floating_text_3d(msg: String, col: Color) -> void:
	if not is_inside_tree() or not get_tree().current_scene:
		return
	var lbl := Label3D.new()
	lbl.text = msg
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 24
	lbl.outline_size = 7
	lbl.modulate = col
	lbl.outline_modulate = Color.BLACK
	get_tree().current_scene.add_child(lbl)
	lbl.global_position = global_position + Vector3(randf_range(-0.35, 0.35), 2.1, randf_range(-0.35, 0.35))

	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.4, 1.05)
	tw.tween_property(lbl, "modulate:a", 0.0, 1.05)
	tw.chain().tween_callback(lbl.queue_free)

func _on_animation_finished(_anim_name: String) -> void:
	if current_state == State.DEAD:
		return
	is_busy = false
	current_state = State.IDLE
	_play_anim("fly" if is_airborne_combat else "idle")

func _change_state(new_state: State, anim_name: String) -> void:
	if current_state != new_state:
		current_state = new_state
		_play_anim(anim_name)
	elif is_airborne_combat and anim_name == "fly" and anim_player:
		var expected_fly := "custom/fly_cloud" if is_ta_tu else "fly"
		if anim_player.current_animation != expected_fly:
			_play_anim("fly")

func _play_anim(anim_name: String, blend: float = 0.2) -> void:
	if not anim_player:
		return
	if is_beast_model:
		var beast_anim := anim_name
		if anim_name == "attack_left" or anim_name == "attack_right":
			beast_anim = "attack"
		if anim_player.has_animation(beast_anim):
			anim_player.play(beast_anim, blend)
		elif anim_player.has_animation("idle"):
			anim_player.play("idle", blend)
		return
	if is_ta_tu or is_arena_opponent or is_world_boss:
		var ta_anim := ""
		if anim_name == "fly":
			ta_anim = "custom/fly_cloud"
		elif anim_name == "attack_left" or anim_name == "attack_right":
			if arena_class_name in ["Pháp Tu", "Luyện Đan", "Trận Pháp"]:
				ta_anim = "custom/palm_push"
			elif arena_class_name == "Thể Tu" or is_world_boss:
				ta_anim = "custom/spin_sweep"
			else:
				ta_anim = "Right_Hand_Sword_Slash"
		elif anim_name == "skill":
			if is_world_boss or arena_class_name == "Pháp Tu":
				ta_anim = "custom/sky_summon_ult"
			elif arena_class_name == "Thể Tu":
				ta_anim = "custom/overhead_slam"
			else:
				ta_anim = "custom/sword_point"
		if not ta_anim.is_empty() and anim_player.has_animation(ta_anim):
			anim_player.play(ta_anim, blend)
			return
	var real: String = ANIM_NAMES.get(anim_name, anim_name)
	if anim_player.has_animation(real):
		anim_player.play(real, blend)
	elif anim_name == "skill" and anim_player.has_animation("mage_soell_cast_7"):
		anim_player.play("mage_soell_cast_7", blend)
	elif anim_name == "attack_left" and anim_player.has_animation("Right_Hand_Sword_Slash"):
		anim_player.play("Right_Hand_Sword_Slash", blend)
