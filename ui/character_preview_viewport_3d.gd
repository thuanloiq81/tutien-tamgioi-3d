class_name CharacterPreviewViewport3D
extends SubViewportContainer

# ==============================================================================
# KHUNG XEM TRƯỚC NHÂN VẬT 3D DÁNG ĐỨNG CƠ BẢN TRONG "THÔNG TIN ĐẠO TỬ" [C]
# - Hiển thị trực tiếp nhân vật (nam.glb / nu.glb) ở tư thế đứng cơ bản (idle),
#   kéo chuột / chạm tay để xoay 360°.
# - Tự đồng bộ tức thì 5 slot trang bị hiển thị (Pháp Bảo, Nón Mão, Y Phục,
#   Phụ Kiện, Giày), màu nhuộm / Ngoại Trang / Phi Phong và hào quang cường hóa.
# - Chỉ render khi bảng đang mở (0% tải GPU khi đóng túi đồ).
# ==============================================================================

const CLASS_DEFAULT_WEAPONS: Dictionary = {
	"Kiếm Tu": "Thanh Vân Kiếm",
	"Pháp Tu": "Phất Trần",
	"Thể Tu": "Thần Côn",
	"Luyện Đan": "Thanh Vân Kiếm",
	"Luyện Khí": "Thần Búa",
	"Trận Pháp": "Thanh Vân Kiếm",
}

const WEAPON_SCENES: Dictionary = {
	"Thanh Vân Kiếm": "res://player/thanh_van_kiem_weapon.tscn",
	"Phất Trần": "res://player/phat_tran_weapon.tscn",
	"Thần Côn": "res://player/than_con_weapon.tscn",
	"Thần Búa": "res://player/than_bua_weapon.tscn",
}

var _sub_vp: SubViewport = null
var _stage_root: Node3D = null
var _char_pivot: Node3D = null
var _model_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _weapon_node: Node3D = null
var _weapon_glow: Node3D = null
var _outfit_glow: Node3D = null
var _camera: Camera3D = null
var _hint_label: Label = null
var _set_badge_label: Label = null

var _loaded_gender: String = ""
var _loaded_model_path: String = ""
var _loaded_weapon_name: String = ""
var _yaw_deg: float = 12.0
var _dragging: bool = false
var _last_drag_x: float = 0.0

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(188, 252)
	clip_contents = true
	_setup_stage()
	_setup_overlay_hint()

func _setup_stage() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_sub_vp = SubViewport.new()
	_sub_vp.name = "CharPreviewSubVP"
	_sub_vp.own_world_3d = true
	_sub_vp.transparent_bg = false
	_sub_vp.msaa_3d = Viewport.MSAA_2X
	_sub_vp.handle_input_locally = false
	_sub_vp.gui_disable_input = true
	_sub_vp.positional_shadow_atlas_size = 0
	_sub_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_sub_vp)

	_stage_root = Node3D.new()
	_stage_root.name = "PreviewStageRoot"
	_sub_vp.add_child(_stage_root)

	# Môi trường chân dung cân bằng (tránh cháy sáng bợt trắng da mặt, giữ rõ khối kim loại & vải giáp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.082, 0.138, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.82, 0.92)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.tonemap_white = 1.25
	we.environment = env
	_stage_root.add_child(we)

	# Đèn chính đặt lệch góc 3/4 trên cao (tạo khối tự nhiên cho khuôn mặt & giáp vai, không rọi thẳng cháy mặt)
	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.95, 0.88)
	key_light.light_energy = 0.95
	key_light.rotation_degrees = Vector3(-38.0, 42.0, 0.0)
	_stage_root.add_child(key_light)

	# Đèn bù nhẹ phía đối diện giữ chi tiết vùng tối mà không làm phẳng da mặt
	var fill_light := DirectionalLight3D.new()
	fill_light.light_color = Color(0.68, 0.82, 0.98)
	fill_light.light_energy = 0.32
	fill_light.rotation_degrees = Vector3(-18.0, -128.0, 0.0)
	_stage_root.add_child(fill_light)

	# Đèn viền đặt xa sau lưng tạo ánh viền tóc/vai giáp, không rọi vào mặt
	var rim_light := OmniLight3D.new()
	rim_light.light_color = Color(1.0, 0.86, 0.56)
	rim_light.light_energy = 0.65
	rim_light.omni_range = 5.0
	rim_light.position = Vector3(-0.35, 1.85, -2.15)
	_stage_root.add_child(rim_light)

	# Bệ đứng tròn cổ phong nhẹ nhàng dưới chân nhân vật
	var ped := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.62
	cyl.bottom_radius = 0.70
	cyl.height = 0.08
	cyl.radial_segments = 28
	ped.mesh = cyl
	ped.position = Vector3(0.0, -0.04, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.11, 0.16, 0.25)
	pmat.metallic = 0.35
	pmat.roughness = 0.42
	ped.material_override = pmat
	_stage_root.add_child(ped)

	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.58
	tor.outer_radius = 0.62
	ring.mesh = tor
	ring.position = Vector3(0.0, 0.005, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.84, 0.36)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.82, 0.32)
	rmat.emission_energy_multiplier = 1.35
	ring.material_override = rmat
	_stage_root.add_child(ring)

	_char_pivot = Node3D.new()
	_char_pivot.name = "CharPreviewPivot"
	_char_pivot.rotation_degrees.y = _yaw_deg
	_stage_root.add_child(_char_pivot)

	_camera = Camera3D.new()
	_camera.name = "CharPreviewCamera"
	_camera.fov = 33.0
	_camera.near = 0.1
	_camera.far = 25.0
	_camera.position = Vector3(0.0, 1.02, 3.22)
	_stage_root.add_child(_camera)
	_camera.look_at(Vector3(0.0, 0.92, 0.0), Vector3.UP)
	_camera.current = true

func _setup_overlay_hint() -> void:
	_hint_label = Label.new()
	_hint_label.name = "RotateHintLabel"
	_hint_label.text = "⟳ Kéo xoay 360°"
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.offset_top = -22.0
	_hint_label.offset_bottom = -3.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 10)
	_hint_label.add_theme_color_override("font_color", Color(0.88, 0.92, 1.0, 0.82))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.92))
	_hint_label.add_theme_constant_override("outline_size", 3)
	add_child(_hint_label)

	_set_badge_label = Label.new()
	_set_badge_label.name = "ArmorSetBadgeLabel"
	_set_badge_label.text = ""
	_set_badge_label.visible = false
	_set_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_badge_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_set_badge_label.offset_top = 4.0
	_set_badge_label.offset_bottom = 24.0
	_set_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_set_badge_label.add_theme_font_size_override("font_size", 10)
	_set_badge_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42, 0.96))
	_set_badge_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.95))
	_set_badge_label.add_theme_constant_override("outline_size", 3)
	add_child(_set_badge_label)

func set_preview_active(active: bool) -> void:
	if is_instance_valid(_sub_vp):
		_sub_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_last_drag_x = event.position.x
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var dx: float = event.position.x - _last_drag_x
		_last_drag_x = event.position.x
		_yaw_deg = fmod(_yaw_deg + dx * 0.85, 360.0)
		if is_instance_valid(_char_pivot):
			_char_pivot.rotation_degrees.y = _yaw_deg
		accept_event()
	elif event is InputEventScreenDrag:
		_yaw_deg = fmod(_yaw_deg + event.relative.x * 0.85, 360.0)
		if is_instance_valid(_char_pivot):
			_char_pivot.rotation_degrees.y = _yaw_deg
		accept_event()

func _find_skeleton(node: Node) -> Skeleton3D:
	if not is_instance_valid(node):
		return null
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		if c is BoneAttachment3D:
			continue
		var f := _find_skeleton(c)
		if f:
			return f
	return null

func _find_anim_player(node: Node) -> AnimationPlayer:
	if not is_instance_valid(node):
		return null
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f := _find_anim_player(c)
		if f:
			return f
	return null

func _get_weapon_cfg_section(player_class: String, gender: String) -> String:
	var g_vn := "Nữ" if gender == "nu" else "Nam"
	match VatPham.normalize_class_key(player_class):
		"Pháp Tu": return "Pháp Tu (Nữ)"
		"Thể Tu": return "Thể Tu (Nam)"
		"Luyện Khí": return "Khí Tu (Nam)"
		"Trận Pháp": return "Trận Tu (Nam)"
		"Luyện Đan": return "Đan Tu (%s)" % g_vn
		_: return "Kiếm Tu (%s)" % g_vn

func _resolve_weapon_transform(player_class: String, gender: String) -> Dictionary:
	var sec := _get_weapon_cfg_section(player_class, gender)
	var cfg := ConfigFile.new()
	if cfg.load("res://player/data/weapon_offsets.cfg") == OK and cfg.has_section(sec):
		return {
			"pos": cfg.get_value(sec, "pos", Vector3(0.105, -0.035, 0.08)),
			"rot": cfg.get_value(sec, "rot", Vector3(3.43, 130.7, -55.13)),
			"scale": cfg.get_value(sec, "scale", Vector3(1.12, 1.12, 1.12)),
		}
	return {"pos": Vector3(0.105, -0.035, 0.08), "rot": Vector3(3.43, 130.7, -55.13), "scale": Vector3(1.12, 1.12, 1.12)}

func _ensure_character_model(gender: String, target_model_path: String = "") -> void:
	if not is_instance_valid(_char_pivot):
		return
	var base_path := "res://assets_3d/nu.glb" if gender == "nu" else "res://assets_3d/nam.glb"
	var model_path := target_model_path if (not target_model_path.is_empty() and ResourceLoader.exists(target_model_path)) else base_path
	if _loaded_gender == gender and _loaded_model_path == model_path and is_instance_valid(_model_root):
		return
	if is_instance_valid(_model_root):
		_model_root.queue_free()
		_model_root = null
	_weapon_node = null
	_loaded_weapon_name = ""
	_loaded_gender = gender
	_loaded_model_path = model_path

	if not ResourceLoader.exists(model_path):
		return
	var packed := load(model_path) as PackedScene
	if not packed:
		return
	var inst := packed.instantiate() as Node3D
	if not is_instance_valid(inst):
		return
	inst.name = "Model"
	inst.set_meta("_active_model_path", model_path)
	_char_pivot.add_child(inst)
	_model_root = inst

	_anim_player = _find_anim_player(_model_root)
	if is_instance_valid(_anim_player):
		for anim_cand in ["idle", "Idle", "mixamo_com"]:
			if _anim_player.has_animation(anim_cand):
				var anim := _anim_player.get_animation(anim_cand)
				if anim:
					anim.loop_mode = Animation.LOOP_LINEAR
				_anim_player.play(anim_cand)
				break

func _sync_weapon_mesh(player_class: String, gender: String, phap_bao: Dictionary) -> void:
	if not is_instance_valid(_model_root):
		return
	var skel := _find_skeleton(_model_root)
	if not is_instance_valid(skel):
		return
	var bone_idx := skel.find_bone("mixamorig_RightHand")
	if bone_idx < 0:
		bone_idx = skel.find_bone("mixamorig:RightHand")
	if bone_idx < 0:
		bone_idx = skel.find_bone("RightHand")
	if bone_idx < 0:
		return

	var target_weapon: String = CLASS_DEFAULT_WEAPONS.get(VatPham.normalize_class_key(player_class), "Thanh Vân Kiếm")
	if not phap_bao.is_empty():
		var chk := VatPham.can_class_equip(phap_bao, player_class)
		if bool(chk.get("ok", false)):
			target_weapon = VatPham.resolve_phap_bao_weapon_base(phap_bao)

	var attach := skel.get_node_or_null("PreviewWeaponAttach") as BoneAttachment3D
	if not is_instance_valid(attach):
		attach = BoneAttachment3D.new()
		attach.name = "PreviewWeaponAttach"
		attach.bone_name = skel.get_bone_name(bone_idx)
		skel.add_child(attach)

	if _loaded_weapon_name != target_weapon or not is_instance_valid(_weapon_node):
		for c in attach.get_children():
			attach.remove_child(c)
			c.queue_free()
		_weapon_node = null
		_loaded_weapon_name = target_weapon
		var w_path: String = str(WEAPON_SCENES.get(target_weapon, WEAPON_SCENES["Thanh Vân Kiếm"]))
		if ResourceLoader.exists(w_path):
			var w_ps := load(w_path) as PackedScene
			if w_ps:
				var w_inst := w_ps.instantiate() as Node3D
				if w_inst:
					w_inst.name = "EquippedWeapon"
					var xf := _resolve_weapon_transform(player_class, gender)
					attach.add_child(w_inst)
					EquipmentVisual3D.apply_weapon_grip_transform(w_inst, _loaded_model_path, xf["pos"], xf["rot"], xf["scale"])
					_weapon_node = w_inst

## Đồng bộ toàn bộ trạng thái nhân vật vào khung xem trước 3D
func sync_from_player(player_node: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cls_str: String = str(player_node.get("selected_class")) if (is_instance_valid(player_node) and player_node.get("selected_class") != null) else str(Global.selected_class)
	var gender: String = VatPham.get_active_player_gender()
	if is_instance_valid(player_node) and player_node.has_method("_get_gender_tag"):
		gender = str(player_node.call("_get_gender_tag"))

	var gear_map: Dictionary = {}
	if is_instance_valid(player_node) and player_node.has_method("get_equipped_gear_map"):
		gear_map = player_node.call("get_equipped_gear_map")
	else:
		gear_map = {
			"Pháp Bảo": Global.equipped_phap_bao,
			"Nón Mão": Global.equipped_non_mao,
			"Y Phục": Global.equipped_y_phuc,
			"Phụ Kiện": Global.equipped_phu_kien,
			"Giày": Global.equipped_giay,
		}

	var full_set: Dictionary = EquipmentVisual3D.resolve_full_set_state(gear_map, gender)
	_ensure_character_model(gender, str(full_set.get("model_path", "")))
	if not is_instance_valid(_model_root):
		return

	# Cập nhật huy hiệu tiến độ Hóa Thân Bộ Giáp (3/3 món cùng bộ)
	if is_instance_valid(_set_badge_label):
		var loc_pv := get_node_or_null("/root/Loc")
		var p_cnt: int = int(full_set.get("piece_count", 0))
		var s_title: String = str(full_set.get("set_title", ""))
		if bool(full_set.get("active", false)):
			if loc_pv and loc_pv.has_method("set_text"):
				loc_pv.call("set_text", _set_badge_label, "PREV_TRANSFORM_33", [s_title])
			else:
				_set_badge_label.text = "✨ Hóa Thân: %s (3/3)" % s_title
			_set_badge_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36, 0.98))
			_set_badge_label.visible = true
		elif bool(full_set.get("pending_model", false)):
			if loc_pv and loc_pv.has_method("set_text"):
				loc_pv.call("set_text", _set_badge_label, "PREV_SET_FULL", [s_title])
			else:
				_set_badge_label.text = "★ Đủ Bộ %s (3/3)" % s_title
			_set_badge_label.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0, 0.95))
			_set_badge_label.visible = true
		elif p_cnt > 0:
			if loc_pv and loc_pv.has_method("set_text"):
				loc_pv.call("set_text", _set_badge_label, "PREV_SET_PROG", [s_title, p_cnt])
			else:
				_set_badge_label.text = "Bộ %s: %d/3 (Đủ 3 món → Hóa Thân)" % [s_title, p_cnt]
			_set_badge_label.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96, 0.88))
			_set_badge_label.visible = true
		else:
			_set_badge_label.visible = false

	var phap_bao: Dictionary = gear_map.get("Pháp Bảo", {})
	var y_phuc: Dictionary = gear_map.get("Y Phục", {})

	_sync_weapon_mesh(cls_str, gender, phap_bao)

	# 1. Gói Đa Sắc (Chroma) + Phi Phong Vai — áp dụng trên MỌI bộ trang phục đang hóa thân (nam/nu.glb & 4 bộ Giáp 3/3!)
	var dye_idx: int = int(player_node.get("outfit_dye_index")) if (is_instance_valid(player_node) and player_node.get("outfit_dye_index") != null) else int(Global.outfit_dye_index)
	if dye_idx < 0:
		dye_idx = OutfitDye3D.get_class_default_dye(cls_str)
	var model_path := "res://assets_3d/nu.glb" if gender == "nu" else "res://assets_3d/nam.glb"
	var active_model_path: String = str(full_set.get("model_path", model_path)) if bool(full_set.get("active", false)) else model_path
	OutfitDye3D.apply_outfit_dye(_model_root, active_model_path, dye_idx, _weapon_node)

	# 2. Đồng bộ cả 5 slot trang bị hiển thị 3D + phối màu biến thể!
	EquipmentVisual3D.sync_all_equipment(_model_root, gender, gear_map, _weapon_node)

	# 3. Hào quang cường hóa (+5/+9/+12/+15) cho Vũ Khí & Y Phục
	if is_instance_valid(_weapon_glow):
		_weapon_glow.queue_free()
		_weapon_glow = null
	if is_instance_valid(_weapon_node):
		SkillVFX3D.clear_weapon_enhance_glow(_weapon_node)
		var wg := VatPham.get_enhance_glow_info(phap_bao)
		var wt: int = int(wg.get("tier", 0))
		if wt > 0:
			_weapon_glow = SkillVFX3D.apply_weapon_enhance_glow(_weapon_node, wg["color"], wt, float(wg.get("energy", 1.2)), bool(wg.get("particles", false)))

	if is_instance_valid(_outfit_glow):
		_outfit_glow.queue_free()
		_outfit_glow = null
	SkillVFX3D.clear_outfit_enhance_glow(_model_root, _weapon_node)
	var og := VatPham.get_enhance_glow_info(y_phuc)
	var ot: int = int(og.get("tier", 0))
	if ot > 0:
		_outfit_glow = SkillVFX3D.apply_outfit_enhance_glow(_model_root, model_path, _weapon_node, og["color"], ot, bool(og.get("particles", false)))
