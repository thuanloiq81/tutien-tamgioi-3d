extends CharacterBody3D
class_name NPC3D

@export var npc_name: String = "Tiên Đan Đại Sư"
@export var npc_title: String = "✦ DƯỢC LÃO ✦"
@export_enum("Kiếm Tu (Nam)", "Kiếm Tu (Nữ)", "Thể Tu (Nam)", "Pháp Tu (Nữ)", "Đan Tu (Nam)", "Đan Tu (Nữ)", "Khí Tu (Nam)", "Trận Tu (Nam)") var character_model: String = "Đan Tu (Nam)":
	set(val):
		character_model = val
		if is_node_ready():
			_setup_npc()

@export_enum("luyen_dan", "luyen_khi", "luyen_tran", "phuong_thi", "dau_gia", "bounty", "arena", "chuong_mon", "tang_kinh") var interaction_type: String = "luyen_dan"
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

func _ready():
	default_rotation_y = rotation.y
	_setup_npc()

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

	_setup_overhead_labels()
	_setup_aura_ring()

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer: return node
	for c in node.get_children():
		var found = _find_animation_player(c)
		if found: return found
	return null

func _setup_animation():
	if anim_player:
		# Phát hoạt ảnh đứng yên ung dung của tiên nhân (ưu tiên bộ animation thống nhất `idle`)
		var idle_name := "idle" if anim_player.has_animation("idle") else "Short_Breathe_and_Look_Around"
		if anim_player.has_animation(idle_name):
			var anim = anim_player.get_animation(idle_name)
			anim.loop_mode = Animation.LOOP_LINEAR
			anim_player.play(idle_name)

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
	label_title.text = "%s\n%s" % [npc_title, npc_name]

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
	label_prompt.text = "[ Nhấn E hoặc Click để Trò Chuyện ]"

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
		return

	if aura_mesh:
		aura_mesh.rotate_y(delta * 0.8)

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

	_open_primary_npc_function(scene)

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
		_show_dialogue_popup("✦ THIẾT DIỆN BỔ ĐẦU ✦", "Mọi Nhiệm Vụ Tông Môn đều được phát tại đây. Hoàn thành để nhận Cống Hiến, Linh Thạch và Tu Vi!")
	elif interaction_type == "arena":
		var ui = _open_or_create_ui(scene, "res://ui/loi_dai_ui.tscn", "LoiDaiUI")
		if ui and ui.has_method("open_ui"):
			ui.open_ui()
	elif interaction_type == "chuong_mon":
		var sm = get_node_or_null("/root/SectManager")
		if sm and sm.has_method("open_ui"):
			sm.open_ui()
		_show_dialogue_popup("✦ THANH VÂN ĐẠO TỔ ✦", "Thiện tai! Ngươi đã đến bái kiến bản tọa. Hãy gia nhập Tông Môn và chuyên tâm tu luyện để sớm ngày phi thăng!")
	elif interaction_type == "tang_kinh":
		var sm = get_node_or_null("/root/SectManager")
		if sm and sm.has_method("open_ui"):
			sm.open_ui()
			if sm.has_method("_switch_tab"):
				sm._switch_tab("library")
		_show_dialogue_popup("✦ VÔ NHAI TRƯỞNG LÃO ✦", "Vạn quyển bí tịch Tiên gia của 6 đại môn phái đều tàng chứa tại đây. Hãy tích lũy điểm Cống Hiến Tông Môn để lĩnh ngộ Thần Thông!")

func _open_npc_with_apprentice_choice(scene: Node, hall_id: String) -> void:
	var sm = get_node_or_null("/root/SectManager")
	if not sm:
		_open_primary_npc_function(scene)
		return
	var hall_info: Dictionary = sm.SECTS.get(hall_id, {})
	var hall_name: String = str(hall_info.get("name", "Đường"))
	var cur_sect: String = sm.get_sect_id() if sm.has_method("get_sect_id") else ""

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
	UITheme.apply_ancient_window(panel, Vector2(500, 290))
	UITheme.ensure_modal_backdrop(layer, panel, layer.queue_free)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var lbl := Label.new()
	lbl.text = "✦ %s — %s ✦" % [npc_name, npc_title]
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	vb.add_child(lbl)
	vb.add_child(UITheme.make_header_divider())

	var btn_main := Button.new()
	btn_main.text = "✦ Mở Chức Năng Chính ✦"
	btn_main.custom_minimum_size = Vector2(0, 38)
	btn_main.clip_text = true
	UITheme.apply_gold_button(btn_main, true)
	btn_main.pressed.connect(func():
		layer.queue_free()
		_open_primary_npc_function(scene)
	)
	vb.add_child(btn_main)

	if cur_sect == "":
		var btn_join := Button.new()
		btn_join.text = "⛩ Bái Sư Gia Nhập %s (Miễn Phí)" % hall_name
		btn_join.custom_minimum_size = Vector2(0, 38)
		btn_join.clip_text = true
		UITheme.apply_gold_button(btn_join, false, UITheme.JADE_ACCENT)
		btn_join.pressed.connect(func():
			layer.queue_free()
			sm.join_sect(hall_id)
		)
		vb.add_child(btn_join)
	elif cur_sect != hall_id:
		var cost: int = sm.get_switch_hall_cost()
		var btn_safe := Button.new()
		btn_safe.text = "💎 Đổi Sang %s (-50%% CH, %d LT Hộ Pháp)" % [hall_name, cost]
		btn_safe.custom_minimum_size = Vector2(0, 38)
		btn_safe.clip_text = true
		UITheme.apply_gold_button(btn_safe, false, UITheme.JADE_ACCENT)
		btn_safe.pressed.connect(func():
			layer.queue_free()
			sm.switch_hall(hall_id, true)
		)
		vb.add_child(btn_safe)

		var btn_risk := Button.new()
		btn_risk.text = "⚠ Tự Phế Công Pháp Đổi Đường (-50%% CH, -1 Đại Cảnh Giới)"
		btn_risk.custom_minimum_size = Vector2(0, 38)
		btn_risk.clip_text = true
		UITheme.apply_gold_button(btn_risk, false, Color(1.0, 0.45, 0.35))
		btn_risk.pressed.connect(func():
			layer.queue_free()
			sm.switch_hall(hall_id, false)
		)
		vb.add_child(btn_risk)

	var btn_close := Button.new()
	btn_close.text = "Đóng"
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
