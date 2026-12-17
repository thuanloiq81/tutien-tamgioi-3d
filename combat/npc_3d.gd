extends CharacterBody3D
class_name NPC3D

@export var npc_name: String = "Tiên Đan Đại Sư"
@export var npc_title: String = "✦ DƯỢC LÃO ✦"
@export_enum("Kiếm Tu (Nam)", "Kiếm Tu (Nữ)", "Thể Tu (Nam)", "Pháp Tu (Nữ)", "Đan Tu (Nam)", "Đan Tu (Nữ)", "Khí Tu (Nam)", "Trận Tu (Nam)") var character_model: String = "Đan Tu (Nam)":
	set(val):
		character_model = val
		if is_node_ready():
			_setup_npc()

@export_enum("luyen_dan", "luyen_khi", "luyen_tran", "phuong_thi", "dau_gia", "bounty", "arena", "chuong_mon", "tang_kinh", "ambient") var interaction_type: String = "luyen_dan"
@export var persona_id: String = "" # Mặc định theo interaction_type; dùng cho 9 NPC sinh hoạt & Đạo Hữu AI
@export_enum("idle", "meditate", "patrol") var ambient_behavior: String = "idle"
@export var patrol_radius: float = 4.5
@export var show_aura_ring: bool = true
@export var is_ai_cultivator: bool = false
@export var outfit_tint: Color = Color(0.2, 0.9, 0.4) # Giữ tương thích scene cũ (màu nhuộm chuẩn dùng OutfitDye3D bên dưới)
@export_range(-1, 18) var outfit_dye_index: int = -1 # -1 = tự chọn theo chức năng NPC, 0 = giữ màu gốc
@export var aura_color: Color = Color(0.1, 0.8, 0.3)  # Màu vòng hào quang trận pháp dưới chân

const NPC_DYE_PRESETS: Dictionary = {
	"luyen_dan": 5,   # Xanh Lục — Bích Ngọc Thanh Sam
	"luyen_khi": 7,   # Cam Lửa — Liệt Hỏa Phượng Y
	"luyen_tran": 3,  # Xanh Băng — Hàn Băng Tiên Y
	"phuong_thi": 4,  # Tím Huyền — Tử Cực Huyền Bào
	"dau_gia": 2,     # Vàng Ròng — Hoàng Kim Đế Y
	"bounty": 1,      # Đỏ Rực — Xích Diễm Thần Bào
	"arena": 8,       # Bạch Kim — Tuyết Ngân Thánh Y
	"chuong_mon": 2,  # Vàng Ròng — Hoàng Kim Đế Y
	"tang_kinh": 3    # Xanh Băng — Hàn Băng Tiên Y
}

const MODEL_PATHS: Dictionary = {
	"Kiếm Tu (Nam)": "res://assets_3d/nam.glb",
	"Kiếm Tu (Nữ)": "res://assets_3d/nu.glb",
	"Thể Tu (Nam)": "res://assets_3d/nam.glb",
	"Pháp Tu (Nữ)": "res://assets_3d/nu.glb",
	"Đan Tu (Nam)": "res://assets_3d/nam.glb",
	"Đan Tu (Nữ)": "res://assets_3d/nu.glb",
	"Khí Tu (Nam)": "res://assets_3d/nam.glb",
	"Trận Tu (Nam)": "res://assets_3d/nam.glb"
}

var player_near: bool = false
var _cached_player: Node3D = null
var _prox_timer: float = 0.0
var _player_in_view_range: bool = true
var anim_player: AnimationPlayer = null
var label_title: Label3D = null
var label_prompt: Label3D = null
var aura_mesh: MeshInstance3D = null

var default_rotation_y: float = 0.0
var _home_pos: Vector3 = Vector3.ZERO
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_pause: float = 0.0
var _bubble_cd: float = 12.0
var _current_anim_name: String = ""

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

func _refresh_overhead_labels(_lang: String = "") -> void:
	if is_instance_valid(label_title):
		label_title.text = "%s\n%s" % [_ltx(npc_title), _ltx(npc_name)]
	if is_instance_valid(label_prompt):
		label_prompt.text = _lt("NPC_PROMPT_TAP_TALK")

func _ready():
	add_to_group("npc")
	if interaction_type == "ambient":
		add_to_group("ambient_npc")
	if is_ai_cultivator:
		add_to_group("ai_cultivator")
	default_rotation_y = rotation.y
	_home_pos = global_position
	_patrol_target = _home_pos
	_bubble_cd = randf_range(8.0, 24.0)
	_setup_npc()
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed"):
		loc.connect("language_changed", _refresh_overhead_labels)

func get_effective_persona_id() -> String:
	if not persona_id.strip_edges().is_empty():
		return persona_id.strip_edges()
	if is_ai_cultivator:
		return "dao_huu_ai"
	if NpcDialogueEngine.PERSONAS.has(interaction_type):
		return interaction_type
	return "tan_tu"

func _setup_npc():
	# 1. Nạp Model
	var path: String = MODEL_PATHS.get(character_model, "res://assets_3d/nam.glb")
	if not ResourceLoader.exists(path): return
	
	var cur_model = get_node_or_null("Model")
	if cur_model:
		remove_child(cur_model)
		cur_model.queue_free()
		
	var scene = load(path)
	if scene:
		var inst = scene.instantiate()
		inst.name = "Model"
		add_child(inst)
		anim_player = _find_animation_player(inst)
		var skel := inst.find_child("Skeleton3D", true, false) as Skeleton3D
		if anim_player and skel:
			CustomAnimations3D.install_custom_animations(anim_player, skel)
		_setup_animation()
		_apply_outfit_tint(inst, path)
		if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or interaction_type == "ambient" or is_ai_cultivator:
			_disable_shadows_recursive(inst)

	_setup_overhead_labels()
	if show_aura_ring and interaction_type != "ambient" and not is_ai_cultivator:
		_setup_aura_ring()

func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_disable_shadows_recursive(c)

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer: return node
	for c in node.get_children():
		var found = _find_animation_player(c)
		if found: return found
	return null

func _setup_animation():
	if not anim_player:
		return
	var target_anim: String = "idle"
	if ambient_behavior == "meditate" and anim_player.has_animation("meditate"):
		target_anim = "meditate"
	elif not anim_player.has_animation("idle"):
		target_anim = "Short_Breathe_and_Look_Around"
	_play_npc_anim(target_anim)

func _play_npc_anim(anim_name: String) -> void:
	if not is_instance_valid(anim_player) or _current_anim_name == anim_name:
		return
	if anim_player.has_animation(anim_name):
		var anim := anim_player.get_animation(anim_name)
		anim.loop_mode = Animation.LOOP_LINEAR
		anim_player.play(anim_name, 0.25)
		_current_anim_name = anim_name

# Đổi màu trang phục chuẩn RGB Mask qua OutfitDye3D (100% không lem da mặt, tóc, mắt)
func _apply_outfit_tint(node: Node, model_path: String = "") -> void:
	var resolved_path: String = model_path
	if resolved_path.is_empty():
		resolved_path = MODEL_PATHS.get(character_model, "res://assets_3d/nam.glb")
	var dye_idx: int = outfit_dye_index
	if dye_idx < 0:
		dye_idx = int(NPC_DYE_PRESETS.get(interaction_type, 0))
	OutfitDye3D.apply_outfit_dye(node, resolved_path, dye_idx)

# Bảng danh hiệu 3D lơ lửng trên đầu
func _setup_overhead_labels():
	if not label_title:
		label_title = Label3D.new()
		label_title.name = "LabelTitle"
		label_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label_title.position = Vector3(0, 2.3, 0)
		label_title.font_size = 28
		label_title.outline_size = 8
		label_title.modulate = Color(1.0, 0.9, 0.3) # Vàng kim rực rỡ
		label_title.outline_modulate = Color(0.1, 0.05, 0.0)
		add_child(label_title)
	label_title.text = "%s\n%s" % [_ltx(npc_title), _ltx(npc_name)]

	if not label_prompt:
		label_prompt = Label3D.new()
		label_prompt.name = "LabelPrompt"
		label_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label_prompt.position = Vector3(0, 1.85, 0)
		label_prompt.font_size = 22
		label_prompt.outline_size = 6
		label_prompt.modulate = Color(0.4, 1.0, 0.6) # Xanh ngọc nổi bật
		label_prompt.outline_modulate = Color.BLACK
		label_prompt.visible = false
		add_child(label_prompt)
	label_prompt.text = _lt("NPC_PROMPT_TAP_TALK")

# Vòng trận pháp / đài sen hào quang dưới chân
func _setup_aura_ring():
	if not aura_mesh:
		aura_mesh = MeshInstance3D.new()
		aura_mesh.name = "AuraRing"
		var torus = TorusMesh.new()
		torus.inner_radius = 0.65
		torus.outer_radius = 0.8
		aura_mesh.mesh = torus
		aura_mesh.position = Vector3(0, 0.05, 0)
		
		var mat = StandardMaterial3D.new()
		mat.albedo_color = aura_color
		mat.emission_enabled = true
		mat.emission = aura_color
		mat.emission_energy_multiplier = 2.0
		aura_mesh.material_override = mat
		add_child(aura_mesh)

func _process(delta: float):
	_prox_timer -= delta
	if _prox_timer <= 0.0:
		var is_mob: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
		_prox_timer = (0.16 if is_mob else 0.08) + (float(get_instance_id() % 5) * 0.008)
		if not is_instance_valid(_cached_player):
			var players = get_tree().get_nodes_in_group("player")
			if players.size() > 0 and players[0] is Node3D:
				_cached_player = players[0] as Node3D
		var d2: float = global_position.distance_squared_to(_cached_player.global_position) if is_instance_valid(_cached_player) else 999999.0
		_player_in_view_range = (d2 <= 784.0) # 28m
		var is_close: bool = (d2 <= 12.25) # 3.5m^2
		if is_close != player_near:
			player_near = is_close
			if label_prompt:
				label_prompt.visible = player_near

	if not _player_in_view_range:
		if is_instance_valid(anim_player) and anim_player.active:
			anim_player.active = false
		return
	elif is_instance_valid(anim_player) and not anim_player.active:
		anim_player.active = true

	if aura_mesh:
		aura_mesh.rotate_y(delta * 0.8)

	# Thỉnh thoảng NPC tự bật bong bóng thoại 3D khi người chơi đi ngang gần (<6.5m) cho thế giới sống động!
	if _bubble_cd > 0.0:
		_bubble_cd -= delta
	elif is_instance_valid(_cached_player) and global_position.distance_squared_to(_cached_player.global_position) <= 42.25:
		_bubble_cd = randf_range(26.0, 44.0)
		var cs := get_node_or_null("/root/ChatSystem")
		if cs and cs.has_method("spawn_overhead_bubble"):
			cs.call("spawn_overhead_bubble", self, NpcDialogueEngine.generate_ambient_bubble(get_effective_persona_id()))

	# Tuần tra nhẹ cho NPC sinh hoạt & Đạo Hữu AI (tạm dừng quay mặt khi người chơi lại gần trò chuyện)
	if ambient_behavior == "patrol" and not player_near and patrol_radius > 0.5:
		if _patrol_pause > 0.0:
			_patrol_pause -= delta
			_play_npc_anim("idle")
		else:
			var to_t: Vector3 = _patrol_target - global_position
			to_t.y = 0.0
			if to_t.length() < 0.65:
				_patrol_pause = randf_range(2.2, 5.5)
				var ang: float = randf_range(0.0, TAU)
				var rad: float = randf_range(1.5, patrol_radius)
				_patrol_target = Vector3(_home_pos.x + cos(ang) * rad, global_position.y, _home_pos.z + sin(ang) * rad)
				_play_npc_anim("idle")
			else:
				var dir_p: Vector3 = to_t.normalized()
				global_position += dir_p * (1.85 if is_ai_cultivator else 1.45) * delta
				var tgt_ang: float = atan2(dir_p.x, dir_p.z)
				rotation.y = lerp_angle(rotation.y, tgt_ang, 5.0 * delta)
				var move_anim: String = "walk" if (is_instance_valid(anim_player) and anim_player.has_animation("walk")) else "run"
				_play_npc_anim(move_anim)
		return

	if player_near and is_instance_valid(_cached_player):
		var dir = (_cached_player.global_position - global_position).normalized()
		dir.y = 0.0
		if dir != Vector3.ZERO:
			var target_angle = atan2(dir.x, dir.z)
			rotation.y = lerp_angle(rotation.y, target_angle, 5.0 * delta)
	elif absf(angle_difference(rotation.y, default_rotation_y)) > 0.01:
		rotation.y = lerp_angle(rotation.y, default_rotation_y, 3.0 * delta)

func _input(event: InputEvent):
	if Global.is_hotkey_blocked():
		return
	if player_near and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E or event.keycode == KEY_F:
			open_npc_ui()
			get_viewport().set_input_as_handled()

func open_npc_ui():
	var scene = get_tree().current_scene
	if not scene: return

	# NPC sinh hoạt & Đạo Hữu AI mở thẳng cửa sổ Đàm Đạo thông minh 15+ phút!
	if interaction_type == "ambient" or is_ai_cultivator:
		open_smart_dialogue(scene, false)
		return

	var hall_map: Dictionary = {
		"chuong_mon": "thanh_van",
		"tang_kinh": "tu_tieu",
		"bounty": "huyet_sat",
		"luyen_dan": "tieu_dao",
		"luyen_khi": "thien_cong",
		"luyen_tran": "huyen_co"
	}
	if hall_map.has(interaction_type):
		_open_npc_with_apprentice_choice(scene, str(hall_map[interaction_type]))
		return

	# 3 NPC chức năng còn lại (Phường Thị, Đấu Giá, Lôi Đài) cũng có menu chọn Mở Chức Năng hoặc 💬 Đàm Đạo!
	_open_npc_with_apprentice_choice(scene, "")

func get_primary_function_label() -> String:
	match interaction_type:
		"luyen_dan": return _lt("NPC_FN_ALCH")
		"luyen_khi": return _lt("NPC_FN_FORGE")
		"luyen_tran": return _lt("NPC_FN_ARRAY")
		"phuong_thi": return _lt("NPC_FN_MARKET")
		"dau_gia": return _lt("NPC_FN_AUCTION")
		"bounty": return _lt("NPC_FN_BOUNTY")
		"arena": return _lt("NPC_FN_ARENA")
		"chuong_mon": return _lt("NPC_FN_SECT")
		"tang_kinh": return _lt("NPC_FN_LIB")
	return _lt("NPC_FN_DEFAULT")

func open_smart_dialogue(scene: Node = null, include_func_btn: bool = true) -> NpcDialogueUI:
	var sc: Node = scene if is_instance_valid(scene) else (get_tree().current_scene if get_tree() else null)
	if not is_instance_valid(sc):
		return null
	var cb: Callable = Callable()
	var fn_lbl: String = ""
	if include_func_btn and interaction_type != "ambient" and not is_ai_cultivator:
		fn_lbl = get_primary_function_label()
		cb = func(): _open_primary_npc_function(sc)
	return NpcDialogueUI.open_global_dialogue(sc, get_effective_persona_id(), npc_name, npc_title, self, fn_lbl, cb)

func _open_primary_npc_function(scene: Node) -> void:
	
	if interaction_type == "luyen_dan":
		_open_or_create_ui(scene, "res://ui/luyen_dan_ui.tscn", "LuyenDanUI")
	elif interaction_type == "luyen_khi":
		_open_or_create_ui(scene, "res://ui/luyen_khi_ui.tscn", "LuyenKhiUI")
	elif interaction_type == "luyen_tran":
		_open_or_create_ui(scene, "res://ui/luyen_tran_ui.tscn", "LuyenTranUI")
	elif interaction_type == "phuong_thi":
		var ui = _open_or_create_ui(scene, "res://ui/phuong_thi_ui.tscn", "PhuongThiUI")
		if ui and ui.has_method("open_for_npc"):
			ui.open_for_npc("shop", "Hạ Giới")
	elif interaction_type == "dau_gia":
		var ui = _open_or_create_ui(scene, "res://ui/auction_house_ui.tscn", "AuctionHouseUI")
		if ui and ui.has_method("open_ui"):
			ui.open_ui()
	elif interaction_type == "bounty":
		var qm = get_node_or_null("/root/QuestManager")
		if qm and qm.has_method("open_quest_ui"):
			qm.call("open_quest_ui")
			if qm.has_method("_switch_tab"):
				qm.call("_switch_tab", "bounty")
		_show_dialogue_popup(_lt("NPC_POP_BOUNTY_T"), _lt("NPC_POP_BOUNTY_M"))
	elif interaction_type == "arena":
		var ui = _open_or_create_ui(scene, "res://ui/loi_dai_ui.tscn", "LoiDaiUI")
		if ui and ui.has_method("open_ui"):
			ui.open_ui()
	elif interaction_type == "chuong_mon":
		var sm = get_node_or_null("/root/SectManager")
		if sm and sm.has_method("open_ui"):
			sm.open_ui()
		_show_dialogue_popup(_lt("NPC_POP_SECT_T"), _lt("NPC_POP_SECT_M"))
	elif interaction_type == "tang_kinh":
		var sm = get_node_or_null("/root/SectManager")
		if sm and sm.has_method("open_ui"):
			sm.open_ui()
			if sm.has_method("_switch_tab"):
				sm._switch_tab("library")
		_show_dialogue_popup(_lt("NPC_POP_LIB_T"), _lt("NPC_POP_LIB_M"))

func _open_npc_with_apprentice_choice(scene: Node, hall_id: String) -> void:
	var sm = get_node_or_null("/root/SectManager")
	var has_hall: bool = (not hall_id.is_empty()) and is_instance_valid(sm)
	var hall_info: Dictionary = sm.SECTS.get(hall_id, {}) if has_hall else {}
	var hall_name: String = _ltx(str(hall_info.get("name", _lt("NPC_HALL_FALLBACK"))))
	var cur_sect: String = (sm.get_sect_id() if sm.has_method("get_sect_id") else "") if has_hall else ""

	var old_pop = scene.get_node_or_null("NPCApprenticeChoiceLayer")
	if is_instance_valid(old_pop):
		old_pop.queue_free()

	var layer := CanvasLayer.new()
	layer.name = "NPCApprenticeChoiceLayer"
	layer.layer = 55
	scene.add_child(layer)

	var panel := PanelContainer.new()
	panel.name = "NPCApprenticePanel"
	layer.add_child(panel)
	UITheme.apply_ancient_window(panel, Vector2(500, 320))
	UITheme.ensure_modal_backdrop(layer, panel, layer.queue_free)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var loc_name: String = _ltx(npc_name)
	var loc_title: String = _ltx(npc_title)
	var lbl := Label.new()
	lbl.text = "✦ %s — %s ✦" % [loc_name, loc_title]
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	vb.add_child(lbl)
	vb.add_child(UITheme.make_header_divider())

	var btn_main := Button.new()
	btn_main.text = get_primary_function_label()
	btn_main.custom_minimum_size = Vector2(0, 38)
	btn_main.clip_text = true
	UITheme.apply_gold_button(btn_main, true)
	btn_main.pressed.connect(func():
		layer.queue_free()
		_open_primary_npc_function(scene)
	)
	vb.add_child(btn_main)

	var btn_chat := Button.new()
	btn_chat.text = _lt("NPC_BTN_CHAT_WITH", [loc_name])
	btn_chat.custom_minimum_size = Vector2(0, 38)
	btn_chat.clip_text = true
	UITheme.apply_gold_button(btn_chat, false, Color(0.55, 0.92, 1.0))
	btn_chat.pressed.connect(func():
		layer.queue_free()
		open_smart_dialogue(scene, true)
	)
	vb.add_child(btn_chat)

	if has_hall and cur_sect == "":
		var btn_join := Button.new()
		btn_join.text = _lt("NPC_BTN_JOIN_HALL", [hall_name])
		btn_join.custom_minimum_size = Vector2(0, 38)
		btn_join.clip_text = true
		UITheme.apply_gold_button(btn_join, false, UITheme.JADE_ACCENT)
		btn_join.pressed.connect(func():
			layer.queue_free()
			sm.join_sect(hall_id)
		)
		vb.add_child(btn_join)
	elif has_hall and cur_sect != hall_id:
		var cost: int = sm.get_switch_hall_cost()
		var btn_safe := Button.new()
		btn_safe.text = _lt("NPC_BTN_SWITCH_SAFE", [hall_name, cost])
		btn_safe.custom_minimum_size = Vector2(0, 38)
		btn_safe.clip_text = true
		UITheme.apply_gold_button(btn_safe, false, UITheme.JADE_ACCENT)
		btn_safe.pressed.connect(func():
			layer.queue_free()
			sm.switch_hall(hall_id, true)
		)
		vb.add_child(btn_safe)

		var btn_risk := Button.new()
		btn_risk.text = _lt("NPC_BTN_SWITCH_RISK")
		btn_risk.custom_minimum_size = Vector2(0, 38)
		btn_risk.clip_text = true
		UITheme.apply_gold_button(btn_risk, false, Color(1.0, 0.45, 0.35))
		btn_risk.pressed.connect(func():
			layer.queue_free()
			sm.switch_hall(hall_id, false)
		)
		vb.add_child(btn_risk)

	var btn_close := Button.new()
	btn_close.text = _ltx("Đóng")
	btn_close.custom_minimum_size = Vector2(0, 34)
	UITheme.apply_gold_button(btn_close, false)
	btn_close.pressed.connect(layer.queue_free)
	vb.add_child(btn_close)
	UITheme.fit_centered_window(panel, Vector2(500, 290), 0.90, 0.80)

func _show_dialogue_popup(title: String, msg: String):
	var notif = Label3D.new()
	notif.text = "%s\n%s" % [title, msg]
	notif.font_size = 18
	notif.modulate = Color(1.0, 0.95, 0.4, 1.0)
	notif.outline_modulate = Color.BLACK
	notif.outline_size = 6
	notif.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	notif.position = Vector3(0, 3.2, 0)
	add_child(notif)
	
	var tw = create_tween()
	tw.tween_property(notif, "position:y", notif.position.y + 0.8, 4.0)
	tw.parallel().tween_property(notif, "modulate:a", 0.0, 4.0).set_delay(2.5)
	tw.tween_callback(notif.queue_free)

func _open_or_create_ui(scene: Node, scene_path: String, node_name: String) -> CanvasLayer:
	var existing = scene.get_node_or_null(node_name)
	if not existing:
		existing = scene.find_child(node_name, true, false)
	if not existing and ResourceLoader.exists(scene_path):
		var p = load(scene_path) as PackedScene
		if p:
			existing = p.instantiate()
			scene.add_child(existing)
	
	if existing:
		if existing.has_method("open_ui"):
			existing.open_ui()
		elif "visible" in existing:
			existing.visible = true
		# Nếu là Panel bên trong
		var panel = existing.get_node_or_null("Panel")
		if panel:
			panel.visible = true
	return existing as CanvasLayer
