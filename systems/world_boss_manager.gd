class_name WorldBossManagerNode
extends CanvasLayer

signal world_boss_spawned(boss_name: String)
signal world_boss_damaged(player_name: String, damage: int)
signal world_boss_defeated(top_player: String)

const BOSS_SPAWN_INTERVAL: float = 7200.0 # 2 tiếng một lần (7200 giây)
const BOSS_ISLAND_SPAWN_POS: Vector3 = Vector3(0.0, 26.45, 0.0)
const GREAT_ISLAND_BOSS_SPAWN_POS: Vector3 = Vector3(0.0, 3.65, 0.0)

const WORLD_BOSS_TIER_CONFIG: Dictionary = {
	"Hạ Giới": {
		"title": "★ Ma Tôn Cửu U ★",
		"monster_type": "Boss Thế Giới 1",
		"hp": 220000, "atk": 520, "def": 450, "ap": 0.18, "scale": 1.65,
		"top1_exp": 12000, "top1_stone": 180, "top1_qual": "Cực phẩm",
		"top2_exp": 7500, "top2_stone": 110, "top2_qual": "Thượng phẩm",
		"part_exp": 4000, "part_stone": 50, "part_qual": "Trung phẩm"
	},
	"Thượng Giới": {
		"title": "★ Huyết Ma Chí Tôn ★",
		"monster_type": "Boss Thế Giới 2",
		"hp": 3900000, "atk": 1950, "def": 2800, "ap": 0.25, "scale": 1.85,
		"top1_exp": 85000, "top1_stone": 480, "top1_qual": "Hậu Thiên Linh Bảo",
		"top2_exp": 52000, "top2_stone": 280, "top2_qual": "Tiên phẩm",
		"part_exp": 26000, "part_stone": 120, "part_qual": "Cực phẩm"
	},
	"Tiên Giới": {
		"title": "★ Hỗn Độn Thiên Ma Hoàng ★",
		"monster_type": "Boss Thế Giới 2",
		"hp": 20600000, "atk": 4800, "def": 11500, "ap": 0.35, "scale": 2.05,
		"top1_exp": 450000, "top1_stone": 1000, "top1_qual": "Thánh Khí",
		"top2_exp": 280000, "top2_stone": 600, "top2_qual": "Tiên Thiên Linh Bảo",
		"part_exp": 140000, "part_stone": 260, "part_qual": "Hậu Thiên Linh Bảo"
	}
}

var spawn_countdown: float = 0.0
var is_world_boss_available: bool = true
var active_boss_tier: String = "Hạ Giới"
var _announced_current_spawn: bool = false

var _marquee_panel: Panel = null
var _marquee_label: Label = null
var _marquee_active: bool = false
var _marquee_repeats_left: int = 0
var _marquee_speed: float = 185.0

var active_world_boss: Node = null
var damage_records: Dictionary = {} # player_name -> int

# UI References (từ world_boss_manager.tscn)
@onready var leaderboard_panel: PanelContainer = $LeaderboardPanel
@onready var boss_title_label: Label = $LeaderboardPanel/MainVBox/BossTitleLabel
@onready var boss_name_label: Label = $LeaderboardPanel/MainVBox/BossNameLabel
@onready var boss_hp_bar: ProgressBar = $LeaderboardPanel/MainVBox/BossHpBar
@onready var dps_list_label: Label = $LeaderboardPanel/MainVBox/DPSListLabel
@onready var my_rank_label: Label = $LeaderboardPanel/MainVBox/MyRankLabel

func _lt(key: String, args: Array = []) -> String:
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_method("t"):
		return str(loc.call("t", key, args))
	return key

func _ltx(text: String) -> String:
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_method("tx"):
		return str(loc.call("tx", text))
	return text

func _on_language_changed(_lang: String = "") -> void:
	if is_instance_valid(boss_title_label):
		boss_title_label.text = _ltx("🔥 BOSS THẾ GIỚI")
	if is_instance_valid(active_world_boss):
		_update_boss_hp_display()
		_refresh_leaderboard_display()
	else:
		_update_cooldown_display()
		if is_instance_valid(my_rank_label):
			my_rank_label.text = _lt("WBM_RANK_PLACEHOLDER")

func _ready() -> void:
	layer = 28
	if is_instance_valid(leaderboard_panel):
		leaderboard_panel.visible = false
		leaderboard_panel.clip_contents = true
		leaderboard_panel.anchor_left = 0.0
		leaderboard_panel.anchor_right = 0.0
		leaderboard_panel.offset_left = 12.0
		leaderboard_panel.offset_top = 236.0
		leaderboard_panel.offset_right = 304.0
		leaderboard_panel.offset_bottom = 426.0
		leaderboard_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(Color(0.96, 0.56, 0.24, 1.0), Color(0.048, 0.045, 0.098, 0.95), 3, 10, 12))
		UITheme.decorate_xianxia_panel(leaderboard_panel, Color(1.0, 0.72, 0.32, 0.92), 12.0, false)
		Global.register_focusable_ui(self, leaderboard_panel)
	_build_marquee_banner()
	if is_instance_valid(my_rank_label):
		my_rank_label.text = _lt("WBM_RANK_PLACEHOLDER")
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed"):
		loc.connect("language_changed", _on_language_changed)

func _build_marquee_banner() -> void:
	_marquee_panel = Panel.new()
	_marquee_panel.name = "WorldBossMarqueeBanner"
	_marquee_panel.anchor_left = 0.5
	_marquee_panel.anchor_right = 0.5
	_marquee_panel.offset_left = -310.0
	_marquee_panel.offset_right = 310.0
	_marquee_panel.offset_top = 8.0
	_marquee_panel.offset_bottom = 38.0
	_marquee_panel.clip_contents = true
	_marquee_panel.visible = false
	_marquee_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marquee_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(Color(1.0, 0.76, 0.24, 0.96), Color(0.14, 0.04, 0.05, 0.92), 2, 6, 4))
	add_child(_marquee_panel)

	_marquee_label = Label.new()
	_marquee_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marquee_label.add_theme_font_size_override("font_size", 14)
	_marquee_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	_marquee_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_marquee_label.add_theme_constant_override("outline_size", 4)
	_marquee_panel.add_child(_marquee_label)

func show_world_marquee(text: String, repeat_count: int = 3) -> void:
	if not is_instance_valid(_marquee_panel) or not is_instance_valid(_marquee_label):
		return
	_marquee_label.text = text
	_marquee_label.reset_size()
	var panel_w: float = maxf(660.0, _marquee_panel.size.x)
	_marquee_label.position = Vector2(panel_w + 16.0, 4.0)
	_marquee_repeats_left = maxi(1, repeat_count)
	_marquee_active = true
	_marquee_panel.visible = true

func _tick_marquee(delta: float) -> void:
	if not _marquee_active or not is_instance_valid(_marquee_panel) or not is_instance_valid(_marquee_label):
		return
	_marquee_label.position.x -= _marquee_speed * delta
	var text_w: float = maxf(240.0, _marquee_label.get_combined_minimum_size().x)
	if _marquee_label.position.x + text_w < -16.0:
		_marquee_repeats_left -= 1
		if _marquee_repeats_left > 0:
			var panel_w: float = maxf(660.0, _marquee_panel.size.x)
			_marquee_label.position.x = panel_w + 16.0
		else:
			_marquee_active = false
			_marquee_panel.visible = false

func is_on_boss_island() -> bool:
	var sc := get_tree().current_scene
	if not sc or sc.scene_file_path.is_empty():
		return false
	var sid := BiCanhConfig.scene_path_to_island_id(sc.scene_file_path)
	return sid == "boss" or sid == "great_island"

func _is_player_near_boss_arena() -> bool:
	var sc := get_tree().current_scene
	if not sc or sc.scene_file_path.is_empty():
		return false
	var sid := BiCanhConfig.scene_path_to_island_id(sc.scene_file_path)
	if sid == "boss":
		return true
	if sid != "great_island":
		return false
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node3D:
		var p := players[0] as Node3D
		return Vector2(p.global_position.x, p.global_position.z).length() <= 64.0
	return false

func get_current_boss_tier() -> String:
	# Boss lấy giới theo KÊNH đang đứng (đồng bộ 3 kênh Hạ/Thượng/Tiên của Đảo Boss)
	var t: String = str(Global.current_bi_canh_realm)
	if WORLD_BOSS_TIER_CONFIG.has(t):
		return t
	return "Hạ Giới"

func on_boss_island_entered() -> void:
	if is_world_boss_available and not is_instance_valid(active_world_boss):
		spawn_world_boss()
	elif not is_world_boss_available and is_instance_valid(leaderboard_panel):
		leaderboard_panel.visible = true
		_update_cooldown_display()

func _process(delta: float) -> void:
	_tick_marquee(delta)
	var on_boss_map := is_on_boss_island()
	if is_instance_valid(active_world_boss):
		if not on_boss_map:
			active_world_boss = null
			_hide_leaderboard_ui()
			return
		# Đổi kênh giới ngay trên Đảo Boss -> đổi Boss đúng giới mới
		if active_boss_tier != get_current_boss_tier() and is_world_boss_available:
			active_world_boss.queue_free()
			active_world_boss = null
			return
		var show_hud := _is_player_near_boss_arena()
		if is_instance_valid(leaderboard_panel):
			leaderboard_panel.visible = show_hud
		if show_hud:
			_update_boss_hp_display()
		return

	if is_world_boss_available:
		if on_boss_map:
			spawn_world_boss()
		elif is_instance_valid(leaderboard_panel) and leaderboard_panel.visible:
			_hide_leaderboard_ui()
		return

	spawn_countdown = maxf(0.0, spawn_countdown - delta)
	if on_boss_map and is_instance_valid(leaderboard_panel):
		leaderboard_panel.visible = true
		_update_cooldown_display()
	elif not on_boss_map and is_instance_valid(leaderboard_panel) and leaderboard_panel.visible:
		_hide_leaderboard_ui()

	if spawn_countdown <= 0.0:
		is_world_boss_available = true
		_announce_boss_spawn(get_current_boss_tier())
		if on_boss_map:
			spawn_world_boss()

func _announce_boss_spawn(tier: String) -> void:
	if _announced_current_spawn:
		return
	_announced_current_spawn = true
	var cfg: Dictionary = WORLD_BOSS_TIER_CONFIG.get(tier, WORLD_BOSS_TIER_CONFIG["Hạ Giới"])
	var msg: String = _lt("WBM_ANNOUNCE_SPAWN", [_ltx(str(cfg["title"])), _ltx(tier)])
	show_world_marquee(msg, 3)
	_announce_chat(msg)

func force_spawn_world_boss() -> void:
	is_world_boss_available = true
	spawn_countdown = 0.0
	_announced_current_spawn = false
	if is_on_boss_island():
		spawn_world_boss()
	else:
		_announce_boss_spawn(get_current_boss_tier())

func spawn_world_boss() -> void:
	if is_instance_valid(active_world_boss):
		return
	if not is_on_boss_island():
		return

	var scene = get_tree().current_scene
	if not scene or not (scene is Node3D):
		return

	var boss_3d_path = "res://combat/Monster3D.tscn"
	if not ResourceLoader.exists(boss_3d_path):
		return
	var packed_3d = load(boss_3d_path) as PackedScene
	if not packed_3d:
		return

	# Xóa mọi Boss cũ còn sót lại trên Đảo Boss để đảm bảo CHỈ CÓ 1 CON BOSS THẾ GIỚI
	for m in get_tree().get_nodes_in_group("monster"):
		if is_instance_valid(m) and (m.get("is_world_boss") == true):
			m.queue_free()

	var prev_tier: String = active_boss_tier
	active_boss_tier = get_current_boss_tier()
	var cfg: Dictionary = WORLD_BOSS_TIER_CONFIG.get(active_boss_tier, WORLD_BOSS_TIER_CONFIG["Hạ Giới"])
	var boss_3d = packed_3d.instantiate() as CharacterBody3D
	boss_3d.name = "WorldBoss_Periodic3D"
	boss_3d.set("monster_type", str(cfg["monster_type"]))
	boss_3d.set("realm_tier", active_boss_tier)
	boss_3d.set("custom_title", str(cfg["title"]))
	boss_3d.set("max_hp", int(cfg["hp"]))
	boss_3d.set("current_hp", int(cfg["hp"]))
	boss_3d.set("attack_damage", int(cfg["atk"]))
	boss_3d.set("defense_value", int(cfg["def"]))
	boss_3d.set("armor_pierce_value", float(cfg.get("ap", 0.20)))
	boss_3d.set("is_world_boss", true)
	var sc_f: float = float(cfg["scale"])
	boss_3d.scale = Vector3(sc_f, sc_f, sc_f)

	var sid_now := BiCanhConfig.scene_path_to_island_id(scene.scene_file_path)
	var spawn_pos := GREAT_ISLAND_BOSS_SPAWN_POS if sid_now == "great_island" else BOSS_ISLAND_SPAWN_POS
	var w3d := (scene as Node3D).get_world_3d()
	if w3d and w3d.direct_space_state:
		var q := PhysicsRayQueryParameters3D.create(Vector3(spawn_pos.x, 60.0, spawn_pos.z), Vector3(spawn_pos.x, -20.0, spawn_pos.z))
		q.collision_mask = 1
		var hit := w3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			spawn_pos.y = (hit["position"] as Vector3).y + 0.08

	scene.add_child(boss_3d)
	boss_3d.global_position = spawn_pos
	boss_3d.set("spawn_pos", spawn_pos)
	active_world_boss = boss_3d
	if prev_tier != active_boss_tier:
		damage_records.clear()
	if is_instance_valid(boss_name_label):
		boss_name_label.text = "%s [%s]" % [_ltx(str(cfg["title"])), _ltx(active_boss_tier)]
	_announce_boss_spawn(active_boss_tier)
	world_boss_spawned.emit(str(cfg["title"]))
	_show_leaderboard_ui()

func _update_cooldown_display() -> void:
	var total_sec: int = maxi(0, int(ceil(spawn_countdown)))
	var hrs: int = int(floor(float(total_sec) / 3600.0))
	var mins: int = int(floor(float(total_sec % 3600) / 60.0))
	var secs: int = total_sec % 60
	if is_instance_valid(boss_name_label):
		boss_name_label.text = _lt("WBM_COOLDOWN_HDR", [_ltx(get_current_boss_tier()), "%02d" % hrs, "%02d" % mins, "%02d" % secs])
	if is_instance_valid(boss_hp_bar):
		boss_hp_bar.max_value = int(BOSS_SPAWN_INTERVAL)
		boss_hp_bar.value = int(BOSS_SPAWN_INTERVAL - spawn_countdown)
	if is_instance_valid(dps_list_label):
		dps_list_label.text = _lt("WBM_COOLDOWN_DESC")

func record_damage(player_name: String, dmg: int, from_network: bool = false) -> void:
	if player_name.is_empty():
		player_name = "Đạo Hữu"
	damage_records[player_name] = int(damage_records.get(player_name, 0)) + dmg
	world_boss_damaged.emit(player_name, dmg)
	_refresh_leaderboard_display()
	if not from_network:
		var nm := get_node_or_null("/root/NetworkManager")
		if nm and nm.has_method("send_world_boss_damage"):
			nm.call("send_world_boss_damage", player_name, dmg)

func apply_remote_boss_damage(player_name: String, dmg: int) -> void:
	record_damage(player_name, dmg, true)
	if is_instance_valid(active_world_boss) and int(active_world_boss.get("current_state")) != 6:
		var cur_hp: int = int(active_world_boss.get("current_hp"))
		var next_hp: int = maxi(0, cur_hp - maxi(1, dmg))
		active_world_boss.set("current_hp", next_hp)
		if next_hp > 0 and active_world_boss.has_method("check_world_boss_phase_thresholds"):
			active_world_boss.call("check_world_boss_phase_thresholds")
		if active_world_boss.has_method("_update_overhead_hud"):
			active_world_boss.call("_update_overhead_hud")
		_refresh_leaderboard_display()
		if next_hp <= 0 and active_world_boss.has_method("perform_death"):
			active_world_boss.set("_killed_by_remote_name", player_name)
			active_world_boss.call("perform_death")

func on_world_boss_defeated(boss_node: Node) -> void:
	if active_world_boss != boss_node:
		return

	active_world_boss = null
	is_world_boss_available = false
	spawn_countdown = BOSS_SPAWN_INTERVAL
	_announced_current_spawn = false

	# Calculate Rankings
	var sorted_records: Array[Dictionary] = []
	for p_name in damage_records.keys():
		sorted_records.append({"name": p_name, "damage": damage_records[p_name]})
	sorted_records.sort_custom(func(a, b): return a["damage"] > b["damage"])

	var top1_name = sorted_records[0]["name"] if not sorted_records.is_empty() else _lt("WBM_UNKNOWN_PLAYER")
	var top1_dmg = sorted_records[0]["damage"] if not sorted_records.is_empty() else 0
	var cfg: Dictionary = WORLD_BOSS_TIER_CONFIG.get(active_boss_tier, WORLD_BOSS_TIER_CONFIG["Hạ Giới"])

	var defeat_msg: String = _lt("WBM_ANNOUNCE_DEFEAT", [
		_ltx(str(cfg["title"])), _ltx(active_boss_tier), top1_name, top1_dmg
	])
	show_world_marquee(defeat_msg, 1)
	_announce_chat(defeat_msg)

	# Reward local player
	var my_name = str(Global.get("player_name")).strip_edges()
	if my_name.is_empty(): my_name = "Đạo Hữu"

	var my_rank = -1
	for idx in range(sorted_records.size()):
		if sorted_records[idx]["name"] == my_name:
			my_rank = idx + 1
			break

	_distribute_player_rewards(my_rank)
	damage_records.clear()

	# Notify QuestManager
	var qm = get_node_or_null("/root/QuestManager")
	if qm and qm.has_method("record_world_boss_kill"):
		qm.record_world_boss_kill()

	world_boss_defeated.emit(top1_name)

	# Hide leaderboard after 15 seconds if player leaves
	get_tree().create_timer(15.0).timeout.connect(func():
		if not is_instance_valid(active_world_boss) and not is_on_boss_island():
			_hide_leaderboard_ui()
	)

func _distribute_player_rewards(rank: int) -> void:
	if rank <= 0:
		return # Không tham gia đánh không có thưởng

	var players = get_tree().get_nodes_in_group("player")
	var p: Node = players[0] if not players.is_empty() else null
	if not p:
		var scene = get_tree().current_scene
		p = scene.find_child("player", true, false) if scene else null

	var cfg: Dictionary = WORLD_BOSS_TIER_CONFIG.get(active_boss_tier, WORLD_BOSS_TIER_CONFIG["Hạ Giới"])
	var exp_reward: int = int(cfg["part_exp"])
	var stone_reward: int = int(cfg["part_stone"])
	var reward_tier: String = str(cfg["part_qual"])

	match rank:
		1:
			exp_reward = int(cfg["top1_exp"])
			stone_reward = int(cfg["top1_stone"])
			reward_tier = str(cfg["top1_qual"])
		2, 3:
			exp_reward = int(cfg["top2_exp"])
			stone_reward = int(cfg["top2_stone"])
			reward_tier = str(cfg["top2_qual"])

	if p and p.has_method("add_exp"):
		p.add_exp(exp_reward)

	# Phát chính xác giá trị Linh Thạch Không Khóa theo quy chuẩn Hạ phẩm LT (tự quy đổi nén bậc cao, không bao giờ tràn MAX_STACK!)
	var lt_ok: bool = Global.add_linh_thach_value(stone_reward, false)
	if not lt_ok:
		var am_lt := get_node_or_null("/root/AuctionManager")
		if am_lt and am_lt.has_method("_queue_pending_item") and not Global.player_name.is_empty():
			var rem_lt: int = stone_reward
			for tier_q in ["Tiên phẩm", "Cực phẩm", "Thượng phẩm", "Trung phẩm", "Hạ phẩm"]:
				var rate_q: int = maxi(1, int(Global.STONE_RATES.get(tier_q, 1)))
				var cnt_q: int = int(floori(float(rem_lt) / float(rate_q)))
				if cnt_q > 0:
					rem_lt -= cnt_q * rate_q
					while cnt_q > 0:
						var chunk: int = mini(cnt_q, Global.MAX_STACK)
						cnt_q -= chunk
						var mail_stone := VatPham.create_spirit_stone(tier_q, chunk, _lt("WBM_MAIL_STONE_DESC"), false)
						am_lt.call("_queue_pending_item", Global.player_name, mail_stone)
			am_lt.call("save_auction_data")

	var equip_reward: Dictionary = VatPham.normalize_equipment_item(Global.create_crafted_equipment("Pháp Bảo", reward_tier))
	var got_ok: bool = false
	if p and p.has_method("collect_item"):
		got_ok = bool(p.collect_item(equip_reward))
	elif Global.has_method("add_item_to_inventory"):
		got_ok = bool(Global.add_item_to_inventory(equip_reward))
	if not got_ok:
		var am := get_node_or_null("/root/AuctionManager")
		if am and am.has_method("_queue_pending_item") and not Global.player_name.is_empty():
			am.call("_queue_pending_item", Global.player_name, equip_reward)
			am.call("save_auction_data")

	if p and p.has_method("save_data_to_global"):
		p.call("save_data_to_global", true)

	GameSFX.play("tribulation", -1.0)
	if p and p.has_method("show_floating_text"):
		var eq_chk: Dictionary = VatPham.can_class_equip(equip_reward, Global.selected_class)
		var eq_note: String = " [%s]" % _ltx(str(equip_reward.get("name", "Pháp Bảo")))
		if not bool(eq_chk.get("ok", true)):
			eq_note += _lt("WBM_OFFCLASS_SHORT")
		var msg := _lt("WBM_REWARD_FLOAT", [max(1, rank), exp_reward, stone_reward, eq_note])
		if p is Node3D:
			p.show_floating_text((p as Node3D).global_position + Vector3(0, 2.5, 0), msg, Color(1.0, 0.85, 0.2))
		elif p is Node2D:
			p.show_floating_text((p as Node2D).global_position + Vector2(0, -180), msg, Color(1.0, 0.85, 0.2))
	CelebrationPopupUI.show_world_boss_victory({
		"boss_title": str(cfg.get("title", "Boss Thế Giới")),
		"realm_tier": active_boss_tier,
		"rank": maxi(1, rank),
		"exp_reward": exp_reward,
		"stone_reward": stone_reward,
		"equip_reward": equip_reward
	})

func _announce_chat(msg: String) -> void:
	var chat = get_node_or_null("/root/ChatSystem")
	if chat and chat.has_method("announce_world_event"):
		chat.announce_world_event(msg)
	else:
		print("[WORLD BOSS] ", msg)

func _show_leaderboard_ui() -> void:
	if is_instance_valid(leaderboard_panel):
		leaderboard_panel.visible = true
	_refresh_leaderboard_display()

func _hide_leaderboard_ui() -> void:
	if is_instance_valid(leaderboard_panel):
		leaderboard_panel.visible = false

func _update_boss_hp_display() -> void:
	if not is_instance_valid(active_world_boss) or not is_instance_valid(boss_hp_bar):
		return
	var cur_hp = int(active_world_boss.get("current_hp"))
	var max_h = int(active_world_boss.get("max_hp"))
	boss_hp_bar.max_value = max(1, max_h)
	boss_hp_bar.value = cur_hp
	if is_instance_valid(boss_name_label):
		var cfg: Dictionary = WORLD_BOSS_TIER_CONFIG.get(active_boss_tier, WORLD_BOSS_TIER_CONFIG["Hạ Giới"])
		var p_tier: int = int(active_world_boss.get("_wb_phase_tier")) if active_world_boss.get("_wb_phase_tier") != null else 1
		var p_tag: String = _lt("WBM_PHASE_1") if p_tier <= 1 else (_lt("WBM_PHASE_2") if p_tier == 2 else _lt("WBM_PHASE_3"))
		boss_name_label.text = "%s [%s · %s]" % [_ltx(str(cfg["title"])), _ltx(active_boss_tier), p_tag]

func _refresh_leaderboard_display() -> void:
	if not is_instance_valid(dps_list_label):
		return

	var sorted: Array[Dictionary] = []
	for p_name in damage_records.keys():
		sorted.append({"name": p_name, "damage": damage_records[p_name]})
	sorted.sort_custom(func(a, b): return a["damage"] > b["damage"])

	var lines: Array[String] = []
	for i in range(min(4, sorted.size())):
		var rank = i + 1
		var item = sorted[i]
		var color_tag = "🥇 " if rank == 1 else ("🥈 " if rank == 2 else ("🥉 " if rank == 3 else "  "))
		lines.append(_lt("WBM_DPS_ROW", [color_tag, rank, item["name"], _format_number(item["damage"])]))

	if lines.is_empty():
		dps_list_label.text = _lt("WBM_NO_DAMAGE")
	else:
		dps_list_label.text = "\n".join(lines)

	# My rank
	var my_name = str(Global.get("player_name")).strip_edges()
	if my_name.is_empty(): my_name = "Đạo Hữu"
	var my_dmg = int(damage_records.get(my_name, 0))
	var my_rank = "--"
	for idx in range(sorted.size()):
		if sorted[idx]["name"] == my_name:
			my_rank = str(idx + 1)
			break

	if is_instance_valid(my_rank_label):
		my_rank_label.text = _lt("WBM_MY_RANK_LINE", [_format_number(my_dmg), my_rank])

func _format_number(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (float(n) / 1000000.0)
	elif n >= 1000:
		return "%.1fk" % (float(n) / 1000.0)
	return str(n)
