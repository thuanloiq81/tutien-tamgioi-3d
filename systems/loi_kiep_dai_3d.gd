extends Node3D
class_name LoiKiepDai3D
# Lôi Kiếp Đài 3D — Pháp đàn dẫn Cửu Thiên Thần Lôi đột phá Đại Cảnh Giới & Phi Thăng Tam Giới

@export_range(0.0, 0.8) var altar_damage_reduction: float = 0.15

const ASCENSION_REALMS: Array[int] = [4, 9]

var player_near: bool = false
var target_player: Node3D = null
var is_tribulation_active: bool = false
var current_strike: int = 0
var current_cfg: Dictionary = {}

var label_title: Label3D = null
var label_prompt: Label3D = null
var outer_ring: MeshInstance3D = null
var inner_ring: MeshInstance3D = null
var pillar_nodes: Array[MeshInstance3D] = []

var hud_layer: CanvasLayer = null
var banner_label: Label = null
var sub_banner_label: Label = null
var flash_rect: ColorRect = null
var strike_timer: Timer = null
var saved_bg_color: Color = Color(0.42, 0.63, 0.86)

func _ready() -> void:
	_build_3d_altar_visuals()
	_setup_hud_and_timer()

func _build_3d_altar_visuals() -> void:
	# Tích hợp trực tiếp vào Quảng Trường Trung Tâm (bỏ mô hình tạm Lôi Kiếp Đài)
	label_title = Label3D.new()
	label_title.text = "⚡ QUẢNG TRƯỜNG ĐỘ KIẾP & TỤ LINH ⚡\n[Đột Phá Đại Cảnh Giới & Phi Thăng]"
	label_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label_title.position = Vector3(0, 3.6, 0)
	label_title.font_size = 24
	label_title.outline_size = 7
	label_title.modulate = Color(1.0, 0.88, 0.35)
	label_title.outline_modulate = Color.BLACK
	add_child(label_title)

	label_prompt = Label3D.new()
	label_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label_prompt.position = Vector3(0, 2.85, 0)
	label_prompt.font_size = 21
	label_prompt.outline_size = 6
	label_prompt.modulate = Color(0.45, 0.95, 1.0)
	label_prompt.outline_modulate = Color.BLACK
	label_prompt.visible = false
	add_child(label_prompt)

func _setup_hud_and_timer() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "TribulationHUDLayer"
	hud_layer.layer = 30
	add_child(hud_layer)

	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(0.8, 0.95, 1.0, 0.0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(flash_rect)

	banner_label = Label.new()
	banner_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	banner_label.offset_top = 115
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.add_theme_font_size_override("font_size", 22)
	banner_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	banner_label.add_theme_color_override("font_outline_color", Color.BLACK)
	banner_label.add_theme_constant_override("outline_size", 4)
	banner_label.visible = false
	hud_layer.add_child(banner_label)

	sub_banner_label = Label.new()
	sub_banner_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sub_banner_label.offset_top = 148
	sub_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_banner_label.add_theme_font_size_override("font_size", 14)
	sub_banner_label.add_theme_color_override("font_color", Color(0.65, 0.95, 1.0))
	sub_banner_label.add_theme_color_override("font_outline_color", Color.BLACK)
	sub_banner_label.add_theme_constant_override("outline_size", 3)
	sub_banner_label.visible = false
	hud_layer.add_child(sub_banner_label)

	strike_timer = Timer.new()
	strike_timer.one_shot = true
	strike_timer.timeout.connect(_on_strike_timer_timeout)
	add_child(strike_timer)

var _prox_timer: float = 0.0
var _prompt_refresh_timer: float = 0.0

func _process(delta: float) -> void:
	if outer_ring:
		outer_ring.rotate_y(delta * 0.9)
	if inner_ring:
		inner_ring.rotate_y(-delta * 1.4)

	_prox_timer -= delta
	if _prox_timer <= 0.0:
		_prox_timer = 0.14
		if not is_instance_valid(target_player):
			var players := get_tree().get_nodes_in_group("player")
			if players.size() > 0 and players[0] is Node3D:
				target_player = players[0] as Node3D
		var is_close: bool = is_instance_valid(target_player) and global_position.distance_squared_to(target_player.global_position) <= 42.25 # 6.5^2
		if is_close != player_near:
			player_near = is_close
			if label_prompt:
				label_prompt.visible = player_near or is_tribulation_active
			if player_near or is_tribulation_active:
				_update_prompt_text()
				_prompt_refresh_timer = 0.25

	if player_near or is_tribulation_active:
		_prompt_refresh_timer -= delta
		if _prompt_refresh_timer <= 0.0:
			_prompt_refresh_timer = 0.25
			_update_prompt_text()

func _build_tribulation_config(r_idx: int) -> Dictionary:
	var is_ascension: bool = r_idx in ASCENSION_REALMS
	var strikes: int = 9 if is_ascension else 3
	var next_idx: int = clampi(r_idx + 1, 0, Global.REALM_NAMES.size() - 1)
	var next_name: String = Global.REALM_NAMES[next_idx]

	var steps9: int = r_idx * 9 + 8
	var expected_realm_hp: float = 100.0 + float(steps9) * 35.0 + pow(float(r_idx), 1.65) * 140.0
	# Thiên Lôi đủ mạnh để người chơi KHÔNG trang bị & KHÔNG đan hồi máu chắc chắn thất bại
	var total_raw_dmg: float = expected_realm_hp * (4.20 if is_ascension else 2.25)
	var base_strike_dmg: float = total_raw_dmg / float(strikes)
	var stone_cost: int = (120 if r_idx == 4 else 450) if is_ascension else (15 * (r_idx + 1))

	var trib_title: String = "Độ Kiếp Thông Thường (3 Đạo Lôi)"
	var bolt_col: Color = Color(0.45, 0.85, 1.0)
	if r_idx == 4:
		trib_title = "Cửu Tiêu Thần Lôi — Phi Thăng Thượng Giới (9 Đạo Lôi)"
		bolt_col = Color(0.75, 0.4, 1.0)
	elif r_idx == 9:
		trib_title = "Hỗn Độn Tiên Kiếp — Phi Thăng Tiên Giới (9 Đạo Lôi)"
		bolt_col = Color(1.0, 0.85, 0.25)

	return {
		"is_ascension": is_ascension,
		"name": trib_title,
		"next_realm_idx": next_idx,
		"next_realm_name": next_name,
		"strikes": strikes,
		"interval": 1.15 if is_ascension else 0.95,
		"base_damage": base_strike_dmg,
		"damage_scale": 1.16 if is_ascension else 1.22,
		"stone_cost": stone_cost,
		"lightning_color": bolt_col
	}

func _is_player_ready(p: Node) -> bool:
	if not is_instance_valid(p):
		return false
	var r_idx: int = int(p.get("realm_index"))
	if r_idx >= Global.REALM_NAMES.size() - 1:
		return false
	return (p.get("is_ready_for_tribulation") == true) or (int(p.get("sub_layer")) >= 9 and int(p.get("current_exp")) >= int(p.get("max_exp")))

func _update_prompt_text() -> void:
	if not label_prompt:
		return
	if is_tribulation_active:
		label_prompt.text = "⚡ Đang Độ Kiếp... Tuyệt đối không rời khỏi Lôi Kiếp Đài! ⚡"
		label_prompt.modulate = Color(1.0, 0.45, 0.35)
		return
	if not is_instance_valid(target_player):
		return
	var r_idx: int = int(target_player.get("realm_index"))
	if r_idx >= Global.REALM_NAMES.size() - 1:
		label_prompt.text = "✦ Đã chứng đạo Thánh Nhân Đỉnh Phong! ✦"
		label_prompt.modulate = Color(1.0, 0.88, 0.30)
		return
	var cfg: Dictionary = _build_tribulation_config(r_idx)
	if not _is_player_ready(target_player):
		label_prompt.text = "Tu luyện đạt Tầng 9 viên mãn để Độ Kiếp lên %s (%d Đạo Lôi)\n[Hoặc nhấn E để Độ Kiếp Thử Nghiệm]" % [cfg["next_realm_name"], cfg["strikes"]]
		label_prompt.modulate = Color(0.78, 0.88, 1.0)
	else:
		label_prompt.text = "[Nhấn E] Dẫn Lôi Độ Kiếp: %s (Cần %d Linh Thạch)" % [cfg["name"], cfg["stone_cost"]]
		label_prompt.modulate = Color(1.0, 0.92, 0.35)

func _input(event: InputEvent) -> void:
	if Global.is_hotkey_blocked():
		return
	if not player_near or is_tribulation_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			try_start_tribulation()
			get_viewport().set_input_as_handled()

func try_start_tribulation() -> void:
	if not is_instance_valid(target_player):
		return
	var r_idx: int = int(target_player.get("realm_index"))
	if r_idx >= Global.REALM_NAMES.size() - 1:
		return

	var is_test_mode: bool = (target_player.get("test_unlock_all_skills") == true)
	if not _is_player_ready(target_player) and not is_test_mode:
		_show_banner("Tu Vi Chưa Viên Mãn!", "Hãy tu luyện đạt Tầng 9 đầy Tu Vi để dẫn lôi Độ Kiếp đột phá cảnh giới.", 3.2)
		return

	var cfg: Dictionary = _build_tribulation_config(r_idx)
	var cost: int = int(cfg["stone_cost"])
	if not is_test_mode and not Global.spend_linh_thach(cost):
		_show_banner("Thiếu Linh Thạch Dẫn Lôi!", "Cần %d Linh Thạch trong túi để kích hoạt Lôi Kiếp Đài." % cost, 3.5)
		return

	if (target_player.get("is_flying") == true) and target_player.has_method("toggle_flight"):
		target_player.call("toggle_flight")

	is_tribulation_active = true
	target_player.set("is_undergoing_tribulation", true)
	current_cfg = cfg
	current_strike = 0
	_update_prompt_text()

	var total_red: int = int(round(_get_total_damage_reduction() * 100.0))
	_show_banner(
		"⚡ THIÊN KIẾP GIÁNG LÂM: %s ⚡" % str(cfg["name"]).to_upper(),
		"Lôi Kiếp Đài & Trận Bàn giảm %d%% uy lực Thiên Lôi!" % total_red,
		0.0
	)
	GameSFX.play("rune", -2.0)
	GameSFX.set_tribulation_bgm(true)
	_set_tribulation_sky(true)
	strike_timer.start(1.25)

func _set_tribulation_sky(dark_storm: bool) -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var we := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if not we or not we.environment:
		return
	if dark_storm:
		saved_bg_color = we.environment.background_color
		var tw := create_tween()
		tw.tween_property(we.environment, "background_color", Color(0.10, 0.08, 0.18), 0.7)
	else:
		var tw := create_tween()
		tw.tween_property(we.environment, "background_color", saved_bg_color, 1.2)

func _on_strike_timer_timeout() -> void:
	if not is_tribulation_active or not is_instance_valid(target_player):
		return

	current_strike += 1
	var total_strikes: int = int(current_cfg["strikes"])
	var raw_dmg: float = float(current_cfg["base_damage"]) * pow(float(current_cfg["damage_scale"]), current_strike - 1)
	var reduced_dmg: int = int(round(raw_dmg * (1.0 - _get_total_damage_reduction())))

	_spawn_3d_lightning_vfx(target_player.global_position, current_cfg["lightning_color"])
	GameSFX.play("thunder", -1.5)

	var actual_lost: int = _apply_lightning_damage_to_player(target_player, reduced_dmg)

	if int(target_player.get("current_hp")) <= 0:
		_finish_tribulation(false)
		return

	if current_strike >= total_strikes:
		_finish_tribulation(true)
	else:
		sub_banner_label.text = "Chống đỡ đạo %d/%d (-%d HP) — Đạo tiếp theo sắp giáng xuống!" % [
			current_strike, total_strikes, actual_lost
		]
		strike_timer.start(float(current_cfg["interval"]))

func _exit_tree() -> void:
	if is_tribulation_active:
		GameSFX.set_tribulation_bgm(false)
		if is_instance_valid(target_player):
			target_player.set("is_undergoing_tribulation", false)

func _finish_tribulation(success: bool) -> void:
	is_tribulation_active = false
	GameSFX.set_tribulation_bgm(false)
	if is_instance_valid(target_player):
		target_player.set("is_undergoing_tribulation", false)
	_set_tribulation_sky(false)

	if success and is_instance_valid(target_player):
		target_player.set("is_ready_for_tribulation", false)
		Global.is_ready_for_tribulation = false
		target_player.set("current_exp", 0)
		target_player.set("sub_layer", 1)
		target_player.set("realm_index", int(current_cfg["next_realm_idx"]))
		target_player.set("max_exp", int(float(target_player.get("max_exp")) * 1.65))
		if target_player.has_method("update_canh_gioi_name"):
			target_player.call("update_canh_gioi_name")
		if target_player.has_method("recalculate_stats"):
			target_player.call("recalculate_stats")
		target_player.set("current_hp", target_player.get("MAX_HP"))
		target_player.set("current_mp", target_player.get("MAX_MP"))
		if target_player.has_method("save_data_to_global"):
			target_player.call("save_data_to_global")

		var sc := get_tree().current_scene
		if sc:
			SkillVFX3D.spawn_explosion(sc, target_player.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.88, 0.32), 2.5)
		GameSFX.play("heal", -1.0)

		var qm = get_node_or_null("/root/QuestManager")
		if qm and qm.has_method("record_realm_breakthrough"):
			qm.call("record_realm_breakthrough", int(current_cfg["next_realm_idx"]))

		var next_r_name: String = str(current_cfg["next_realm_name"]).to_upper()
		var title_msg: String = ("✦ PHI THĂNG THÀNH CÔNG — %s! ✦" % next_r_name) if bool(current_cfg["is_ascension"]) else ("✦ ĐỘ KIẾP THÀNH CÔNG — TẤN THĂNG %s! ✦" % next_r_name)
		var sub_msg: String = "Chúc mừng đạo hữu vượt qua Thiên Lôi, thọ nguyên và linh lực đại tăng!"
		_show_banner(title_msg, sub_msg, 5.0)
	elif is_instance_valid(target_player):
		target_player.set("is_ready_for_tribulation", false)
		Global.is_ready_for_tribulation = false
		target_player.set("current_exp", int(float(target_player.get("max_exp")) * 0.7))
		target_player.set("current_hp", maxi(15, int(float(target_player.get("MAX_HP")) * 0.25)))
		if target_player.has_method("save_data_to_global"):
			target_player.call("save_data_to_global")
		_show_banner("ĐỘ KIẾP THẤT BẠI!", "Tổn hao 30% Tu Vi. Hãy luyện thêm Đan Hồi Máu & Trận Bàn trước khi thử lại!", 5.0)

	_update_prompt_text()

func _get_total_damage_reduction() -> float:
	var reduction: float = altar_damage_reduction
	if is_instance_valid(target_player):
		var tb: Dictionary = target_player.get("equipped_tran_ban") if target_player.get("equipped_tran_ban") is Dictionary else {}
		if not tb.is_empty():
			reduction += 0.25
	return clampf(reduction, 0.0, 0.85)

func _apply_lightning_damage_to_player(p: Node3D, raw_bolt_dmg: int) -> int:
	var p_def: int = p.call("get_total_def") if p.has_method("get_total_def") else 10
	# Thiên Lôi xuyên một phần phòng thủ (tối thiểu vẫn gây 35% sát thương gốc)
	var min_pierce: int = maxi(18, int(round(float(raw_bolt_dmg) * 0.35)))
	var net_dmg: int = maxi(min_pierce, raw_bolt_dmg - int(p_def * 0.45))
	var cur_shield: int = int(p.get("shield_hp"))
	if cur_shield > 0:
		if cur_shield >= net_dmg:
			p.set("shield_hp", cur_shield - net_dmg)
			if p.has_method("show_floating_text"):
				p.call("show_floating_text", p.global_position + Vector3(0, 2.3, 0), "Kiếp Lôi %d: Giáp chặn -%d" % [current_strike, net_dmg], Color(0.5, 0.85, 1.0))
			return 0
		else:
			net_dmg -= cur_shield
			p.set("shield_hp", 0)

	var cur_hp: int = maxi(0, int(p.get("current_hp")) - net_dmg)
	p.set("current_hp", cur_hp)
	if p.has_method("show_floating_text"):
		p.call("show_floating_text", p.global_position + Vector3(0, 2.3, 0), "⚡ Kiếp Lôi %d/%d: -%d HP!" % [current_strike, current_cfg["strikes"], net_dmg], Color(1.0, 0.30, 0.25))
	return net_dmg

func _spawn_3d_lightning_vfx(hit_pos: Vector3, bolt_col: Color) -> void:
	var scene := get_tree().current_scene
	if scene:
		SkillVFX3D.spawn_lightning_strike(scene, hit_pos, bolt_col, 1.35)
		SkillVFX3D.spawn_explosion(scene, hit_pos + Vector3(0, 0.8, 0), bolt_col, 1.4)

	if flash_rect:
		flash_rect.color = Color(bolt_col.r, bolt_col.g, bolt_col.b, 0.32)
		var tw := create_tween()
		tw.tween_property(flash_rect, "color:a", 0.0, 0.32)

func _show_banner(title_txt: String, sub_txt: String, auto_hide_sec: float) -> void:
	banner_label.text = title_txt
	sub_banner_label.text = sub_txt
	banner_label.visible = true
	sub_banner_label.visible = true
	if auto_hide_sec > 0.0:
		get_tree().create_timer(auto_hide_sec).timeout.connect(func():
			if not is_tribulation_active:
				banner_label.visible = false
				sub_banner_label.visible = false
		)
