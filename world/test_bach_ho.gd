extends Node3D

# ==============================================================================
# SCENE XEM TRƯỚC HOẠT ẢNH 12 LOÀI QUÁI THÚ 3D (test_bach_ho.tscn)
# - Phím ← / → hoặc Q / E (hoặc chọn trên thanh menu) để đổi qua lại 12 loài thú
# - Phím 1..7 hoặc bấm nút UI để xem 7 hoạt ảnh: idle, walk, run/fly, attack, skill, hit, dead
# - Kéo chuột trái/phải: Xoay camera 360° | Cuộn chuột: Zoom | Space: Phát lại
# ==============================================================================

const BEAST_MODELS := [
	{"file": "bach_ho.glb",   "name": "1. Bạch Hổ",                "dist": 4.8},
	{"file": "soi.glb",       "name": "2. Thanh Phong Lang",       "dist": 4.8},
	{"file": "cu_hung.glb",   "name": "3. Hoàng Thổ Cự Hùng",      "dist": 5.0},
	{"file": "man_nguu.glb",  "name": "4. Thanh Mộc Man Ngưu",     "dist": 4.6},
	{"file": "hac_bao.glb",   "name": "5. U Minh Hắc Báo",         "dist": 5.2},
	{"file": "su_tu.glb",     "name": "6. Xích Diễm Sư Tử",        "dist": 4.8},
	{"file": "nham_tich.glb", "name": "7. Hoàng Sa Nham Tích",     "dist": 5.6},
	{"file": "thiet_tru.glb", "name": "8. Độc Giác Thiết Trư",     "dist": 4.8},
	{"file": "ky_lan.glb",    "name": "9. Mặc Ngọc Kỳ Lân (Bay)",  "dist": 4.8},
	{"file": "cung_ky.glb",   "name": "10. Cùng Kỳ (Bay)",         "dist": 5.8},
	{"file": "chu_tuoc.glb",  "name": "11. Chu Tước (Bay)",        "dist": 5.8},
	{"file": "ung_long.glb",  "name": "12. Ứng Long (Bay)",        "dist": 6.8},
]

const ANIM_LIST := [
	{"id": "idle",   "label": "[1] Idle",   "key": KEY_1},
	{"id": "walk",   "label": "[2] Walk",   "key": KEY_2},
	{"id": "run",    "label": "[3] Run",    "key": KEY_3},
	{"id": "fly",    "label": "[4] Fly",    "key": KEY_4},
	{"id": "jump",   "label": "[5] Jump",   "key": KEY_5},
	{"id": "attack", "label": "[6] Attack", "key": KEY_6},
	{"id": "skill",  "label": "[7] Skill",  "key": KEY_7},
	{"id": "hit",    "label": "[8] Hit",    "key": KEY_8},
	{"id": "dead",   "label": "[9] Dead",   "key": KEY_9},
]

@onready var _camera: Camera3D = $Camera3D

var _current_beast_idx := 0
var _model: Node3D = null
var _skel: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _rig_info: Dictionary = {}
var _hoof_clouds: Array[Node3D] = []
var _show_rider: bool = true
var _show_mount_aura: bool = true
var _mount_aura: Node3D = null
var _rider_model: Node3D = null
var _rider_ap: AnimationPlayer = null
var _rider_hips_y: float = 1.03
var _saddle_base_pos: Vector3 = Vector3.ZERO
var _spine_track_idx: int = -1
var _spine_rest_pos: Vector3 = Vector3.ZERO
var _current_mount_cfg: Dictionary = {}

# Orbit camera state
var _cam_target := Vector3(0.0, 0.90, 0.0)
var _cam_yaw := 0.62
var _cam_pitch := -0.24
var _cam_dist := 4.8
var _dragging := false
var _auto_rotate := false
var _force_loop_oneshot := false
var _speed_scale := 1.0
var _current_anim := "idle"

# UI references
var _title_label: Label = null
var _status_label: Label = null
var _rig_label: Label = null
var _beast_selector: OptionButton = null
var _anim_buttons: Dictionary = {}
var _speed_buttons: Dictionary = {}

func _ready() -> void:
	_build_ground_grid()
	_build_ui()
	_load_beast(0)

func _build_ground_grid() -> void:
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 7.5
	floor_mesh.bottom_radius = 7.8
	floor_mesh.height = 0.25
	floor_mesh.radial_segments = 48

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.26, 0.30)
	mat.roughness = 0.85
	mat.metallic = 0.05

	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "ArenaFloor"
	floor_mi.mesh = floor_mesh
	floor_mi.material_override = mat
	floor_mi.position = Vector3(0.0, -0.125, 0.0)
	add_child(floor_mi)

	for r in [1.5, 3.0, 5.0]:
		var ring := TorusMesh.new()
		ring.inner_radius = r - 0.025
		ring.outer_radius = r + 0.025
		ring.rings = 48
		ring.ring_segments = 8
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.55, 0.68, 0.82, 0.45)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var rmi := MeshInstance3D.new()
		rmi.mesh = ring
		rmi.material_override = rmat
		rmi.position = Vector3(0.0, 0.01, 0.0)
		add_child(rmi)

func _load_beast(idx: int) -> void:
	_current_beast_idx = posmod(idx, BEAST_MODELS.size())
	var entry: Dictionary = BEAST_MODELS[_current_beast_idx]
	var fname: String = entry["file"]
	var path: String = "res://assets_3d/" + fname

	if is_instance_valid(_model):
		_model.queue_free()
		_model = null
	_skel = null
	_anim_player = null
	_rig_info = {}

	var packed := load(path) as PackedScene
	if not packed:
		push_error("test_bach_ho: Không tìm thấy model tại " + path)
		return

	_model = packed.instantiate()
	_model.name = "BeastModel"
	add_child(_model)

	_skel = _find_skeleton(_model)
	if not _skel:
		push_error("test_bach_ho: Không tìm thấy Skeleton3D trong " + path)
		return

	_anim_player = _find_animation_player(_model)
	if not _anim_player:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "BeastAnimPlayer"
		_model.add_child(_anim_player)
	_anim_player.root_node = NodePath("..")
	if not _anim_player.animation_finished.is_connected(_on_anim_finished):
		_anim_player.animation_finished.connect(_on_anim_finished)

	_rig_info = BeastAnimations3D.install_beast_animations(_anim_player, _skel, fname)
	_hoof_clouds.clear()
	if _rig_info.get("hoof_clouds", false):
		_hoof_clouds = BeastAnimations3D.attach_hoof_clouds(_skel, _rig_info)
	var beast_id := fname.get_basename()
	_current_mount_cfg = BiCanhConfig.get_mount_info(beast_id)
	var sc_val: float = float(_current_mount_cfg.get("mount_scale", 1.10))
	_model.scale = Vector3.ONE * sc_val

	# Gắn hiệu ứng ánh sáng linh khí bao quanh Thú Cưỡi để kiểm tra trực quan
	var aura_script: Script = load("res://player/mount_aura_3d.gd")
	_mount_aura = aura_script.call("attach_to_mount", _model, beast_id, _current_mount_cfg) if aura_script else null
	if is_instance_valid(_mount_aura):
		_mount_aura.visible = _show_mount_aura

	_setup_rider_preview()
	_cam_dist = float(entry["dist"])
	_update_camera_transform()

	if _beast_selector and _beast_selector.selected != _current_beast_idx:
		_beast_selector.select(_current_beast_idx)

	_update_info_labels(entry["name"])
	_play_anim("idle")

	print("test_bach_ho: Loaded %s | type=%s style=%s | bones=%d | spine=%d head=%d jaw=%d tail=%d FL=%d FR=%d BL=%d BR=%d WL=%d WR=%d" % [
		fname,
		str(_rig_info.get("body_type", "?")),
		str(_rig_info.get("style", "?")),
		_skel.get_bone_count(),
		(_rig_info.get("spine", []) as Array).size(),
		(_rig_info.get("neck_head", []) as Array).size(),
		(_rig_info.get("jaw", []) as Array).size(),
		(_rig_info.get("tail", []) as Array).size(),
		(_rig_info.get("fl", []) as Array).size(),
		(_rig_info.get("fr", []) as Array).size(),
		(_rig_info.get("bl", []) as Array).size(),
		(_rig_info.get("br", []) as Array).size(),
		(_rig_info.get("wing_l", []) as Array).size(),
		(_rig_info.get("wing_r", []) as Array).size(),
	])

func _update_info_labels(display_name: String) -> void:
	if _title_label:
		_title_label.text = "XEM TRƯỚC 12 QUÁI THÚ 3D — " + display_name.to_upper()
	if _rig_label:
		var bone_cnt := _skel.get_bone_count() if _skel else 0
		var btype := str(_rig_info.get("body_type", "?"))
		var style := str(_rig_info.get("style", "?"))
		var wl_n := (_rig_info.get("wing_l", []) as Array).size()
		var wr_n := (_rig_info.get("wing_r", []) as Array).size()
		var wing_txt := " | Cánh: %d/%d" % [wl_n, wr_n] if (wl_n > 0 or wr_n > 0) else ""
		_rig_label.text = "Kiểu: %s (%s) | %d xương | Sống: %d | Đầu: %d | Hàm: %d | Đuôi: %d | Chân: %d/%d/%d/%d%s" % [
			btype, style, bone_cnt,
			(_rig_info.get("spine", []) as Array).size(),
			(_rig_info.get("neck_head", []) as Array).size(),
			(_rig_info.get("jaw", []) as Array).size(),
			(_rig_info.get("tail", []) as Array).size(),
			(_rig_info.get("fl", []) as Array).size(),
			(_rig_info.get("fr", []) as Array).size(),
			(_rig_info.get("bl", []) as Array).size(),
			(_rig_info.get("br", []) as Array).size(),
			wing_txt,
		]
	if _anim_buttons.has("run"):
		var run_btn: Button = _anim_buttons["run"]
		run_btn.text = "[3] Dash (Lướt)" if _rig_info.get("body_type", "") == "bird" else "[3] Run (Chạy)"
	if _anim_buttons.has("fly"):
		var fly_btn: Button = _anim_buttons["fly"]
		var can_fly: bool = _rig_info.get("can_fly", false)
		fly_btn.disabled = not can_fly
		fly_btn.visible = true
		if _rig_info.get("hoof_clouds", false):
			fly_btn.text = "[4] Fly (Đạp Vân)"
		else:
			fly_btn.text = "[4] Fly (Bay lượn)"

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
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_animation_player(c)
		if found:
			return found
	return null

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "PreviewHUD"
	add_child(layer)

	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.06, 0.08, 0.12, 0.84)
	panel_sb.corner_radius_top_left = 10
	panel_sb.corner_radius_top_right = 10
	panel_sb.corner_radius_bottom_left = 10
	panel_sb.corner_radius_bottom_right = 10
	panel_sb.content_margin_left = 14
	panel_sb.content_margin_right = 14
	panel_sb.content_margin_top = 10
	panel_sb.content_margin_bottom = 10

	# --- Khung thông tin + chọn 12 loài thú góc trên trái ---
	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(16, 16)
	top_panel.add_theme_stylebox_override("panel", panel_sb)
	layer.add_child(top_panel)

	var top_vb := VBoxContainer.new()
	top_vb.add_theme_constant_override("separation", 6)
	top_panel.add_child(top_vb)

	_title_label = Label.new()
	_title_label.text = "XEM TRƯỚC 12 QUÁI THÚ 3D"
	_title_label.add_theme_font_size_override("font_size", 18)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
	top_vb.add_child(_title_label)

	# Thanh chuyển đổi nhanh 12 loài thú
	var sw_row := HBoxContainer.new()
	sw_row.add_theme_constant_override("separation", 6)
	top_vb.add_child(sw_row)

	var prev_btn := Button.new()
	prev_btn.text = "◀ Trước (Q)"
	prev_btn.custom_minimum_size = Vector2(104, 30)
	prev_btn.pressed.connect(func() -> void: _load_beast(_current_beast_idx - 1))
	sw_row.add_child(prev_btn)

	_beast_selector = OptionButton.new()
	_beast_selector.custom_minimum_size = Vector2(240, 30)
	for entry in BEAST_MODELS:
		_beast_selector.add_item(entry["name"])
	_beast_selector.item_selected.connect(func(i: int) -> void: _load_beast(i))
	sw_row.add_child(_beast_selector)

	var next_btn := Button.new()
	next_btn.text = "Sau (E) ▶"
	next_btn.custom_minimum_size = Vector2(104, 30)
	next_btn.pressed.connect(func() -> void: _load_beast(_current_beast_idx + 1))
	sw_row.add_child(next_btn)

	_status_label = Label.new()
	_status_label.text = "Đang phát: IDLE (1x)"
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	top_vb.add_child(_status_label)

	_rig_label = Label.new()
	_rig_label.text = ""
	_rig_label.add_theme_font_size_override("font_size", 12)
	_rig_label.add_theme_color_override("font_color", Color(0.68, 0.78, 0.88))
	top_vb.add_child(_rig_label)

	var hint := Label.new()
	hint.text = "Q/E hoặc ←/→: Đổi thú | 1–9: Đổi hoạt ảnh | Chuột kéo: Xoay 360° | Cuộn: Zoom | Space: Phát lại"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.60, 0.70, 0.78))
	top_vb.add_child(hint)

	# --- Thanh điều khiển hoạt ảnh dưới cùng ---
	var bot_panel := PanelContainer.new()
	bot_panel.anchor_left = 0.5
	bot_panel.anchor_right = 0.5
	bot_panel.anchor_top = 1.0
	bot_panel.anchor_bottom = 1.0
	bot_panel.offset_left = -565
	bot_panel.offset_right = 565
	bot_panel.offset_top = -104
	bot_panel.offset_bottom = -16
	bot_panel.add_theme_stylebox_override("panel", panel_sb)
	layer.add_child(bot_panel)

	var bot_vb := VBoxContainer.new()
	bot_vb.add_theme_constant_override("separation", 8)
	bot_panel.add_child(bot_vb)

	var anim_row := HBoxContainer.new()
	anim_row.alignment = BoxContainer.ALIGNMENT_CENTER
	anim_row.add_theme_constant_override("separation", 6)
	bot_vb.add_child(anim_row)

	for item in ANIM_LIST:
		var btn := Button.new()
		btn.text = item["label"]
		btn.custom_minimum_size = Vector2(114, 34)
		btn.pressed.connect(_play_anim.bind(item["id"]))
		anim_row.add_child(btn)
		_anim_buttons[item["id"]] = btn

	var opt_row := HBoxContainer.new()
	opt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	opt_row.add_theme_constant_override("separation", 12)
	bot_vb.add_child(opt_row)

	var spd_lbl := Label.new()
	spd_lbl.text = "Tốc độ:"
	opt_row.add_child(spd_lbl)

	for spd in [0.25, 0.5, 1.0, 1.25]:
		var sbtn := Button.new()
		sbtn.text = "%sx" % str(spd)
		sbtn.custom_minimum_size = Vector2(58, 28)
		sbtn.pressed.connect(_set_speed.bind(spd))
		opt_row.add_child(sbtn)
		_speed_buttons[spd] = sbtn

	var loop_chk := CheckButton.new()
	loop_chk.text = "Lặp chiêu (Attack/Skill/Hit)"
	loop_chk.button_pressed = _force_loop_oneshot
	loop_chk.toggled.connect(func(v: bool) -> void:
		_force_loop_oneshot = v
	)
	opt_row.add_child(loop_chk)

	var rot_chk := CheckButton.new()
	rot_chk.text = "Tự xoay Camera"
	rot_chk.button_pressed = _auto_rotate
	rot_chk.toggled.connect(func(v: bool) -> void:
		_auto_rotate = v
	)
	opt_row.add_child(rot_chk)

	var rider_chk := CheckButton.new()
	rider_chk.text = "👤 Nhân Vật Ngồi Cưỡi"
	rider_chk.button_pressed = _show_rider
	rider_chk.toggled.connect(func(v: bool) -> void:
		_show_rider = v
		if is_instance_valid(_rider_model):
			_rider_model.visible = _show_rider
	)
	opt_row.add_child(rider_chk)

	var aura_chk := CheckButton.new()
	aura_chk.text = "✨ Ánh Sáng Linh Khí"
	aura_chk.button_pressed = _show_mount_aura
	aura_chk.toggled.connect(func(v: bool) -> void:
		_show_mount_aura = v
		if is_instance_valid(_mount_aura):
			_mount_aura.visible = _show_mount_aura
	)
	opt_row.add_child(aura_chk)

	_refresh_button_highlights()

func _play_anim(anim_name: String) -> void:
	if not _anim_player or not _anim_player.has_animation(anim_name):
		return
	_current_anim = anim_name
	_anim_player.speed_scale = _speed_scale
	if _anim_player.current_animation == anim_name:
		_anim_player.stop()
	_anim_player.play(anim_name, 0.16)
	# Phóng lớn và phát sáng đám mây dưới 4 móng Kỳ Lân khi Đạp Vân Bay
	for hc in _hoof_clouds:
		if is_instance_valid(hc):
			hc.visible = (anim_name != "dead")
			hc.scale = Vector3.ONE * (1.35 if anim_name == "fly" else 0.78)
	if is_instance_valid(_mount_aura):
		_mount_aura.visible = _show_mount_aura and (anim_name != "dead")
		if _mount_aura.has_method("set_flight_boost"):
			_mount_aura.call("set_flight_boost", anim_name == "fly")
	_refresh_button_highlights()

func _set_speed(spd: float) -> void:
	_speed_scale = spd
	if _anim_player:
		_anim_player.speed_scale = _speed_scale
	_refresh_button_highlights()

func _on_anim_finished(anim_name: StringName) -> void:
	var s := String(anim_name)
	if s == "dead":
		return
	if _force_loop_oneshot and s in ["jump", "attack", "skill", "hit"]:
		_anim_player.play(s, 0.1)
		return
	if s in ["jump", "attack", "skill", "hit"]:
		_play_anim("idle")

func _refresh_button_highlights() -> void:
	if _status_label:
		_status_label.text = "Đang phát: %s  (Tốc độ: %sx)" % [_current_anim.to_upper(), str(_speed_scale)]
	for k in _anim_buttons:
		var btn: Button = _anim_buttons[k]
		btn.modulate = Color(1.0, 0.90, 0.55) if k == _current_anim else Color(1.0, 1.0, 1.0)
	for spd in _speed_buttons:
		var sbtn: Button = _speed_buttons[spd]
		sbtn.modulate = Color(0.55, 0.95, 1.0) if is_equal_approx(spd, _speed_scale) else Color(1.0, 1.0, 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist - 0.35, 2.0, 12.0)
			_update_camera_transform()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist + 0.35, 2.0, 12.0)
			_update_camera_transform()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_cam_yaw -= mm.relative.x * 0.008
		_cam_pitch = clampf(_cam_pitch - mm.relative.y * 0.008, -1.25, 0.35)
		_update_camera_transform()
	elif event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_Q or ke.keycode == KEY_LEFT:
			_load_beast(_current_beast_idx - 1)
			return
		if ke.keycode == KEY_E or ke.keycode == KEY_RIGHT:
			_load_beast(_current_beast_idx + 1)
			return
		if ke.keycode == KEY_SPACE:
			_play_anim(_current_anim)
			return
		for item in ANIM_LIST:
			if ke.keycode == item["key"]:
				_play_anim(item["id"])
				return

func _setup_rider_preview() -> void:
	if not is_instance_valid(_rider_model):
		var r_pack := load("res://assets_3d/kiem_tu_nam.glb") as PackedScene
		if r_pack:
			_rider_model = r_pack.instantiate() as Node3D
			_rider_model.name = "RiderPreview3D"
			add_child(_rider_model)
			var r_skel := _find_skeleton(_rider_model)
			_rider_ap = _find_animation_player(_rider_model)
			if r_skel and _rider_ap:
				CustomAnimations3D.install_custom_animations(_rider_ap, r_skel)
				var hi := r_skel.find_bone("mixamorig_Hips")
				if hi >= 0:
					_rider_hips_y = r_skel.get_bone_global_rest(hi).origin.y
	if not is_instance_valid(_rider_model):
		return
	_rider_model.visible = _show_rider
	var sc_val: float = float(_current_mount_cfg.get("mount_scale", 1.10))
	var back_top_y: float = float(_current_mount_cfg.get("back_top_y", 1.48)) * sc_val
	var seat_z: float = float(_current_mount_cfg.get("seat_z", 0.35)) * sc_val
	_saddle_base_pos = Vector3(0.0, back_top_y - _rider_hips_y * 0.89, seat_z)

	_spine_track_idx = -1
	_spine_rest_pos = Vector3.ZERO
	if _skel:
		var best_dz := 999.0
		var raw_sz: float = float(_current_mount_cfg.get("seat_z", 0.35))
		var cands: Array = []
		cands.append_array(_rig_info.get("spine", []))
		if _rig_info.has("pelvis"):
			cands.append(_rig_info["pelvis"])
		for bn in cands:
			var bi := _skel.find_bone(str(bn))
			if bi >= 0:
				var gp := _skel.get_bone_global_rest(bi).origin
				if absf(gp.z - raw_sz) < best_dz:
					best_dz = absf(gp.z - raw_sz)
					_spine_track_idx = bi
					_spine_rest_pos = gp

	if _rider_ap:
		var r_anim := "custom/ride_beast_wide" if bool(_current_mount_cfg.get("wide_legs", false)) else "custom/ride_beast"
		if _rider_ap.has_animation(r_anim):
			_rider_ap.play(r_anim, 0.12)
	_rider_model.position = _saddle_base_pos

func _process(delta: float) -> void:
	if _auto_rotate and not _dragging:
		_cam_yaw += delta * 0.45
		_update_camera_transform()
	if is_instance_valid(_rider_model) and _rider_model.visible and is_instance_valid(_skel) and _spine_track_idx >= 0:
		var sc_val: float = float(_current_mount_cfg.get("mount_scale", 1.10))
		var cur_p := _skel.get_bone_global_pose(_spine_track_idx).origin
		_rider_model.position = _saddle_base_pos + (cur_p - _spine_rest_pos) * sc_val

func _update_camera_transform() -> void:
	if not _camera:
		return
	var offset := Vector3(
		sin(_cam_yaw) * cos(_cam_pitch),
		-sin(_cam_pitch),
		cos(_cam_yaw) * cos(_cam_pitch)
	) * _cam_dist
	_camera.position = _cam_target + offset
	_camera.look_at(_cam_target, Vector3.UP)
