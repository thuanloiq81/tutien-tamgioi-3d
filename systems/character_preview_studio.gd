class_name CharacterPreviewStudio
extends CanvasLayer

# ==============================================================================
# PHÒNG XEM TRƯỚC & TRẢI NGHIỆM NHÂN VẬT 3D + BẢNG TINH CHỈNH HIỆU ỨNG (DEV)
# - Mở ngay sau Đăng nhập / Chọn nhân vật (trước khi vào thế giới chính), có nút
#   "⚔ VÀO GAME NGAY" vào chơi bất cứ lúc nào mà KHÔNG làm sai lệch dữ liệu save thật.
# - Trải nghiệm: 14 Cảnh giới & Pháp Tướng, 9 Màu nhuộm, Cường hóa +5/+9/+12/+15
#   Vũ khí & Y Phục, 12 Thú Cưỡi (đi/bay), Đòn đánh & 4 Chiêu x 3 bậc tiến hóa.
# - Bảng Dev (ẩn/hiện qua phím [F9] hoặc cờ VFXTuningConfig.DEV_TUNER_ALLOWED):
#   Chỉnh thông số thời gian thực, bật/tắt gỡ thử từng lớp hiệu ứng, reset từng
#   mục / toàn bộ, và lưu ra JSON (user:// + res://).
# ==============================================================================

signal enter_game_requested

const CLASS_DEFAULT_WEAPONS: Dictionary = {
	"Kiếm Tu": "Thanh Vân Kiếm",
	"Pháp Tu": "Phất Trần",
	"Thể Tu": "Thần Côn",
	"Luyện Đan": "Thanh Vân Kiếm",
	"Luyện Khí": "Thần Búa",
	"Trận Pháp": "Thanh Vân Kiếm"
}

const WEAPON_SCENES: Dictionary = {
	"Thanh Vân Kiếm": "res://player/thanh_van_kiem_weapon.tscn",
	"Phất Trần": "res://player/phat_tran_weapon.tscn",
	"Thần Côn": "res://player/than_con_weapon.tscn",
	"Thần Búa": "res://player/than_bua_weapon.tscn"
}

const CLASS_WEAPON_OFFSETS: Dictionary = {
	"Kiếm Tu (Nam)":  {"pos": Vector3(-0.072, -0.025, 0.008), "rot": Vector3(0.0, 90.0, 90.0), "scale": Vector3(1.10, 1.10, 1.10)},
	"Kiếm Tu (Nữ)":   {"pos": Vector3(-0.021, -0.064, 0.036), "rot": Vector3(0.0, 90.0, 90.0), "scale": Vector3(1.05, 1.05, 1.05)},
	"Thể Tu (Nam)":   {"pos": Vector3(-0.04, 0.10, 0.02), "rot": Vector3(0.0, 0.0, 90.0), "scale": Vector3(1.25, 1.25, 1.25)},
	"Pháp Tu (Nữ)":   {"pos": Vector3(-0.03, 0.10, 0.02), "rot": Vector3(0.0, 0.0, 90.0), "scale": Vector3(1.08, 1.08, 1.08)},
	"Đan Tu (Nam)":   {"pos": Vector3(-0.072, -0.025, 0.008), "rot": Vector3(0.0, 90.0, 90.0), "scale": Vector3(1.08, 1.08, 1.08)},
	"Đan Tu (Nữ)":    {"pos": Vector3(-0.021, -0.064, 0.036), "rot": Vector3(0.0, 90.0, 90.0), "scale": Vector3(1.05, 1.05, 1.05)},
	"Khí Tu (Nam)":   {"pos": Vector3(-0.05, 0.12, 0.02), "rot": Vector3(0.0, 0.0, 90.0), "scale": Vector3(1.18, 1.18, 1.18)},
	"Trận Tu (Nam)":  {"pos": Vector3(-0.072, -0.025, 0.008), "rot": Vector3(0.0, 90.0, 90.0), "scale": Vector3(1.08, 1.08, 1.08)}
}

const SKILL_DESCS: Dictionary = {
	"Kiếm Tu": [
		"Đánh Thường: Vung Phi Kiếm chém định hướng phía trước, tốc độ cao.",
		"Chiêu 1 [Phi Kiếm]: Phóng kiếm khí xuyên thẳng về mục tiêu, tầm xa 10m.",
		"Chiêu 2 [Đa Trọng Phi Kiếm]: Rải quạt phi kiếm đồng loạt gây sát thương diện rộng.",
		"Chiêu 3 [Kiếm Trận]: Triệu hồi Vạn Kiếm Trận bao phủ quanh mục tiêu, gây sát thương liên tục.",
		"Chiêu 4 [Cự Kiếm Phá Thiên]: Giáng Cự Kiếm khổng lồ từ thiên không, sát thương bùng nổ."
	],
	"Pháp Tu": [
		"Đánh Thường: Phóng linh đạn truy đuổi mục tiêu từ xa.",
		"Chiêu 1 [Cửu Tiêu Thần Lôi]: Gọi lôi đình giáng thẳng xuống mục tiêu.",
		"Chiêu 2 [Hàn Băng Bạo]: Kích nổ băng tinh gây sát thương và đóng băng diện rộng.",
		"Chiêu 3 [Phong Hỏa Liên Thành]: Tạo vòng hỏa diễm hộ thân đốt cháy kẻ địch xung quanh.",
		"Chiêu 4 [Thái Cổ Thần Lôi]: Thiên lôi hủy diệt giáng liên hoàn trên vùng rộng."
	],
	"Thể Tu": [
		"Đánh Thường: Hoành Tảo Thiên Quân quét 360° quanh thân.",
		"Chiêu 1 [Phách Sơn Côn]: Đập chấn địa gây sóng xung kích phía trước.",
		"Chiêu 2 [Kim Cang Thần Thể]: Kích hoạt Kim Thân hộ thể tăng phòng ngự và phản chấn.",
		"Chiêu 3 [Man Hoang Xung Kích]: Xung phong húc mạnh hất tung đối thủ.",
		"Chiêu 4 [Định Hải Thần Châm]: Triệu hồi Như Ý Thần Côn khổng lồ đập xuống đất."
	],
	"Luyện Đan": [
		"Đánh Thường: Bắn tia Đan Hỏa tự động khóa mục tiêu.",
		"Chiêu 1 [Tam Muội Chân Hỏa]: Phóng cầu hỏa linh bùng cháy mạnh.",
		"Chiêu 2 [Liệt Hỏa Báo Đỉnh]: Ném Đan Lô bạo phá gây sát thương lửa diện rộng.",
		"Chiêu 3 [Cuồng Báo Đan Ấn]: Buff đan khí tăng cường hồi phục & sức chiến đấu.",
		"Chiêu 4 [Dược Hương Vạn Linh]: Triệu hồi Kim Liên hồi sinh lực & gây sát thương linh khí."
	],
	"Luyện Khí": [
		"Đánh Thường: Vung Thần Búa nện nặng phía trước.",
		"Chiêu 1 [Phi Chùy Trấn Kích]: Phóng Thần Búa xoay tròn đâm thẳng mục tiêu.",
		"Chiêu 2 [Lôi Đình Thần Búa]: Đập đe sấm sét chấn động diện rộng.",
		"Chiêu 3 [Giáp Hộ Thân]: Kích hoạt Linh Giáp hấp thụ sát thương cực mạnh.",
		"Chiêu 4 [Vạn Binh Triều Tông]: Triệu hồi vạn thần binh trút xuống như mưa."
	],
	"Trận Pháp": [
		"Đánh Thường: Phóng Trận Ấn linh lực truy đuổi mục tiêu.",
		"Chiêu 1 [Linh Lực Trận Ấn]: Phóng đĩa trận xoay cắt xuyên địch.",
		"Chiêu 2 [Định Thân Trận]: Khóa chặt mục tiêu trong lồng trận pháp.",
		"Chiêu 3 [Tụ Linh Trận]: Dựng đại trận tụ linh hỗ trợ bản thân & đồng đội.",
		"Chiêu 4 [Cửu Cung Sát Trận]: Dựng 9 cột trận trụ nổ hủy diệt diện rộng."
	]
}

# Trạng thái xem trước (KHÔNG ảnh hưởng dữ liệu thật)
var _preview_class: String = "Kiếm Tu"
var _preview_gender: String = "Nam"
var _preview_realm_idx: int = 0
var _preview_sub_layer: int = 1
var _preview_dye_idx: int = -1
var _preview_weapon_enh: int = 0
var _preview_outfit_enh: int = 0
var _preview_mount_id: String = ""
var _preview_mount_fly: bool = false
var _preview_skill_evo: int = 0
var _preview_meditating: bool = false
var _preview_cloud_fly: bool = false

# 3D Studio Stage
var _sub_vp_container: SubViewportContainer = null
var _sub_vp: SubViewport = null
var _stage_root: Node3D = null
var _stage_vfx_layer: Node3D = null
var _stage_camera: Camera3D = null
var _stage_actor: Node3D = null
var _stage_model: Node3D = null
var _stage_skel: Skeleton3D = null
var _stage_anim: AnimationPlayer = null
var _stage_weapon: Node3D = null
var _stage_realm_aura: RealmAura3D = null
var _stage_weapon_glow_fx: Node3D = null
var _stage_outfit_glow_fx: Node3D = null
var _stage_mount_root: Node3D = null
var _stage_mount_skel: Skeleton3D = null
var _stage_mount_anim: AnimationPlayer = null
var _stage_mount_rig: Dictionary = {}
var _stage_mount_cfg: Dictionary = {}
var _stage_mount_saddle_pos: Vector3 = Vector3.ZERO
var _stage_mount_spine_idx: int = -1
var _stage_mount_spine_rest: Vector3 = Vector3.ZERO
var _stage_cloud: Node3D = null

var _cam_yaw: float = 0.35
var _cam_pitch: float = 0.16
var _cam_dist: float = 4.2
var _cam_target_y: float = 1.35
var _cam_dragging: bool = false
var _auto_rotate: bool = false

# UI Refs
var _root: Control = null
var _header_lbl: Label = null
var _left_panel: PanelContainer = null
var _left_tab_body: VBoxContainer = null
var _left_tab_btns: Dictionary = {}
var _active_left_tab: String = "realm"
var _stats_lbl: Label = null
var _skill_desc_lbl: Label = null

var _dev_panel: PanelContainer = null
var _dev_body: VBoxContainer = null
var _dev_status_lbl: Label = null
var _btn_dev_toggle: Button = null
var _dev_controls: Dictionary = {}

func _ready() -> void:
	layer = 135
	process_mode = Node.PROCESS_MODE_ALWAYS
	VFXTuningConfig.ensure_loaded()
	_build_ui()
	_build_3d_stage()
	visible = false

func open_preview() -> void:
	VFXTuningConfig.ensure_loaded()
	_preview_class = Global.selected_class if not Global.selected_class.is_empty() else "Kiếm Tu"
	_preview_gender = Global.gender if not Global.gender.is_empty() else "Nam"
	_preview_realm_idx = clampi(Global.realm_index, 0, Global.REALM_NAMES.size() - 1)
	_preview_sub_layer = clampi(Global.sub_layer, 1, 9)
	_preview_dye_idx = Global.outfit_dye_index if Global.outfit_dye_index >= 0 else OutfitDye3D.get_class_default_dye(_preview_class)
	_preview_weapon_enh = VatPham.get_enhance_level(Global.equipped_phap_bao)
	_preview_outfit_enh = VatPham.get_enhance_level(Global.equipped_y_phuc)
	_preview_mount_id = ""
	_preview_mount_fly = false
	_preview_meditating = false
	_preview_cloud_fly = false
	_preview_skill_evo = clampi(int(floor(float(maxi(0, _preview_realm_idx - 3)) / 8.0 * 3.0)), 0, 2) if _preview_realm_idx >= 4 else 0

	visible = true
	if is_instance_valid(_root):
		_root.visible = true
	Global.bring_ui_to_front(self)
	_update_header_text()
	_rebuild_preview_actor()
	_refresh_left_tab_ui()
	_refresh_dev_panel_visibility()
	_rebuild_dev_tuner_ui()
	_update_camera_transform()

func close_preview() -> void:
	_clear_stage_vfx()
	visible = false
	if is_instance_valid(_root):
		_root.visible = false

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		var is_dev_shortcut: bool = (kc == KEY_F9) or (kc == KEY_D and event.ctrl_pressed and event.shift_pressed)
		if is_dev_shortcut and VFXTuningConfig.DEV_TUNER_ALLOWED:
			var next_v: bool = not VFXTuningConfig.get_bool("dev_tuner_visible")
			VFXTuningConfig.set_val("dev_tuner_visible", next_v)
			VFXTuningConfig.save_to_user()
			_refresh_dev_panel_visibility()
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible:
		return
	if _auto_rotate and not _cam_dragging:
		_cam_yaw += delta * 0.45
		_update_camera_transform()
	if is_instance_valid(_stage_mount_root) and is_instance_valid(_stage_model):
		var bone_delta := Vector3.ZERO
		if is_instance_valid(_stage_mount_skel) and _stage_mount_spine_idx >= 0:
			var cur_p := _stage_mount_skel.get_bone_global_pose(_stage_mount_spine_idx).origin
			var sc_val: float = float(_stage_mount_cfg.get("mount_scale", 1.10))
			bone_delta = (cur_p - _stage_mount_spine_rest) * sc_val
		var tune_off := Vector3(0.0, VFXTuningConfig.get_float("mount_height_offset"), VFXTuningConfig.get_float("mount_z_offset"))
		_stage_model.position = _stage_mount_saddle_pos + bone_delta + tune_off

# ==============================================================================
# XÂY DỰNG GIAO DIỆN 3 CỘT (HEADER + TRẢI NGHIỆM TRÁI + 3D GIỮA + DEV PHẢI)
# ==============================================================================
func _build_ui() -> void:
	_root = Control.new()
	_root.name = "PreviewStudioRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	# Nền 3D SubViewport phủ toàn màn hình (kéo xoay / zoom mượt ở vùng trống giữa)
	_sub_vp_container = SubViewportContainer.new()
	_sub_vp_container.name = "Preview3DViewportContainer"
	_sub_vp_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sub_vp_container.stretch = true
	_sub_vp_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_sub_vp_container.gui_input.connect(_on_viewport_gui_input)
	_root.add_child(_sub_vp_container)

	_sub_vp = SubViewport.new()
	_sub_vp.name = "PreviewSubViewport"
	_sub_vp.own_world_3d = true
	_sub_vp.world_3d = World3D.new()
	_sub_vp.msaa_3d = Viewport.MSAA_2X
	_sub_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub_vp_container.add_child(_sub_vp)

	# === THANH TIÊU ĐỀ TRÊN CÙNG ===
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 10.0
	top_bar.offset_right = -10.0
	top_bar.offset_top = 8.0
	top_bar.offset_bottom = 60.0
	top_bar.add_theme_stylebox_override("panel", UITheme.make_bar_style(Color(0.05, 0.08, 0.14, 0.90), UITheme.GOLD_BRIGHT, 10, 2, 12, 6))
	_root.add_child(top_bar)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	top_bar.add_child(top_hb)

	_header_lbl = Label.new()
	_header_lbl.text = "✦ PHÒNG XEM TRƯỚC & TRẢI NGHIỆM 3D ✦"
	_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_lbl.add_theme_font_size_override("font_size", UITheme.fs(15, 16))
	_header_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56))
	top_hb.add_child(_header_lbl)

	var btn_zoom_in := _make_small_btn("🔍+", false)
	btn_zoom_in.pressed.connect(func(): _cam_dist = clampf(_cam_dist - 0.55, 2.2, 9.5); _update_camera_transform())
	top_hb.add_child(btn_zoom_in)

	var btn_zoom_out := _make_small_btn("🔍−", false)
	btn_zoom_out.pressed.connect(func(): _cam_dist = clampf(_cam_dist + 0.55, 2.2, 9.5); _update_camera_transform())
	top_hb.add_child(btn_zoom_out)

	var btn_auto_rot := _make_small_btn("🔄 Xoay", false)
	btn_auto_rot.pressed.connect(func():
		_auto_rotate = not _auto_rotate
		UITheme.apply_gold_button(btn_auto_rot, _auto_rotate)
	)
	top_hb.add_child(btn_auto_rot)

	var btn_cam_rst := _make_small_btn("↻ Góc Nhìn", false)
	btn_cam_rst.pressed.connect(func():
		_cam_yaw = 0.35
		_cam_pitch = 0.16
		_cam_dist = 4.2 if _preview_mount_id.is_empty() else 5.8
		_update_camera_transform()
	)
	top_hb.add_child(btn_cam_rst)

	_btn_dev_toggle = _make_small_btn("🛠 Bảng Dev [F9]", false)
	_btn_dev_toggle.visible = VFXTuningConfig.DEV_TUNER_ALLOWED
	_btn_dev_toggle.pressed.connect(func():
		var next_v: bool = not VFXTuningConfig.get_bool("dev_tuner_visible")
		VFXTuningConfig.set_val("dev_tuner_visible", next_v)
		VFXTuningConfig.save_to_user()
		_refresh_dev_panel_visibility()
	)
	top_hb.add_child(_btn_dev_toggle)

	var btn_enter := Button.new()
	btn_enter.text = "⚔ VÀO GAME NGAY"
	btn_enter.custom_minimum_size = Vector2(170, 40)
	btn_enter.focus_mode = Control.FOCUS_NONE
	btn_enter.add_theme_font_size_override("font_size", UITheme.fs(14, 15))
	UITheme.apply_gold_button(btn_enter, true, Color(0.28, 0.92, 0.58))
	btn_enter.add_theme_color_override("font_color", Color(1.0, 0.98, 0.85))
	btn_enter.pressed.connect(func():
		VFXTuningConfig.apply_to_live_world(get_tree())
		close_preview()
		enter_game_requested.emit()
	)
	top_hb.add_child(btn_enter)

	# === BẢNG TRÁI: TRẢI NGHIỆM CẢNH GIỚI / TRANG BỊ / THÚ CƯỠI / KỸ NĂNG ===
	var is_mob := UITheme.is_mobile()
	var left_w: float = 320.0 if is_mob else 356.0
	_left_panel = PanelContainer.new()
	_left_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_left_panel.offset_left = 10.0
	_left_panel.offset_right = 10.0 + left_w
	_left_panel.offset_top = 68.0
	_left_panel.offset_bottom = -12.0
	_left_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_DIM, Color(0.05, 0.08, 0.14, 0.88), 2, 10, 10))
	_root.add_child(_left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 6)
	_left_panel.add_child(left_vb)

	var tab_grid := GridContainer.new()
	tab_grid.columns = 2
	tab_grid.add_theme_constant_override("h_separation", 6)
	tab_grid.add_theme_constant_override("v_separation", 6)
	left_vb.add_child(tab_grid)

	var tabs := [
		["realm", "✨ Cảnh Giới"],
		["gear", "👘 Trang Bị/+15"],
		["mount", "🐉 Thú Cưỡi"],
		["skill", "⚡ Kỹ Năng"]
	]
	for t in tabs:
		var tid: String = t[0]
		var tb := Button.new()
		tb.text = t[1]
		tb.custom_minimum_size = Vector2(0, 34)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
		tb.pressed.connect(func():
			_active_left_tab = tid
			_refresh_left_tab_ui()
		)
		tab_grid.add_child(tb)
		_left_tab_btns[tid] = tb

	var left_sc := ScrollContainer.new()
	left_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.add_child(left_sc)

	_left_tab_body = VBoxContainer.new()
	_left_tab_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_tab_body.add_theme_constant_override("separation", 6)
	left_sc.add_child(_left_tab_body)

	# === BẢNG PHẢI: DEV TINH CHỈNH & GỠ THỬ TOÀN BỘ HIỆU ỨNG ===
	var right_w: float = 330.0 if is_mob else 372.0
	_dev_panel = PanelContainer.new()
	_dev_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_dev_panel.offset_left = -(10.0 + right_w)
	_dev_panel.offset_right = -10.0
	_dev_panel.offset_top = 68.0
	_dev_panel.offset_bottom = -12.0
	_dev_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(Color(0.38, 0.88, 1.0, 0.85), Color(0.05, 0.07, 0.13, 0.90), 2, 10, 10))
	_root.add_child(_dev_panel)

	var dev_outer := VBoxContainer.new()
	dev_outer.add_theme_constant_override("separation", 6)
	_dev_panel.add_child(dev_outer)

	var dev_head := HBoxContainer.new()
	dev_head.add_theme_constant_override("separation", 6)
	dev_outer.add_child(dev_head)

	var dev_title := Label.new()
	dev_title.text = "🛠 DEV: TINH CHỈNH & GỠ HIỆU ỨNG"
	dev_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_title.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	dev_title.add_theme_color_override("font_color", Color(0.45, 0.95, 1.0))
	dev_head.add_child(dev_title)

	var btn_hide_dev := _make_small_btn("👁 Ẩn", false)
	btn_hide_dev.tooltip_text = "Ẩn bảng tinh chỉnh (bấm F9 để mở lại)"
	btn_hide_dev.pressed.connect(func():
		VFXTuningConfig.set_val("dev_tuner_visible", false)
		VFXTuningConfig.save_to_user()
		_refresh_dev_panel_visibility()
	)
	dev_head.add_child(btn_hide_dev)

	var dev_sc := ScrollContainer.new()
	dev_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dev_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_outer.add_child(dev_sc)

	_dev_body = VBoxContainer.new()
	_dev_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dev_body.add_theme_constant_override("separation", 8)
	dev_sc.add_child(_dev_body)

	_dev_status_lbl = Label.new()
	_dev_status_lbl.text = "Chỉnh trực tiếp và xem ngay trên nhân vật 3D."
	_dev_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dev_status_lbl.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	_dev_status_lbl.add_theme_color_override("font_color", Color(0.76, 0.94, 0.82))
	dev_outer.add_child(_dev_status_lbl)

	var dev_foot := GridContainer.new()
	dev_foot.columns = 2
	dev_foot.add_theme_constant_override("h_separation", 6)
	dev_foot.add_theme_constant_override("v_separation", 6)
	dev_outer.add_child(dev_foot)

	var btn_save_user := Button.new()
	btn_save_user.text = "💾 Lưu Cấu Hình"
	btn_save_user.custom_minimum_size = Vector2(0, 34)
	btn_save_user.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_save_user, true, Color(0.32, 0.92, 0.65))
	btn_save_user.pressed.connect(func():
		var ok := VFXTuningConfig.save_to_user()
		VFXTuningConfig.apply_to_live_world(get_tree())
		_dev_status_lbl.text = "✓ Đã lưu user://vfx_tuning_config.json & áp dụng vào game!" if ok else "❌ Lưu thất bại!"
	)
	dev_foot.add_child(btn_save_user)

	var btn_save_res := Button.new()
	btn_save_res.text = "📦 Xuất Mặc Định"
	btn_save_res.custom_minimum_size = Vector2(0, 34)
	btn_save_res.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_save_res, false, Color(0.45, 0.85, 1.0))
	btn_save_res.pressed.connect(func():
		VFXTuningConfig.save_to_user()
		var ok := VFXTuningConfig.save_to_project_defaults()
		_dev_status_lbl.text = "✓ Đã xuất res://core/vfx_tuning_defaults.json!" if ok else "⚠ Chỉ lưu được ở bản Editor (đã lưu user://)."
	)
	dev_foot.add_child(btn_save_res)

	var btn_reset_all := Button.new()
	btn_reset_all.text = "↺ Reset Toàn Bộ"
	btn_reset_all.custom_minimum_size = Vector2(0, 32)
	btn_reset_all.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_reset_all, false, Color(1.0, 0.48, 0.35))
	btn_reset_all.pressed.connect(func():
		VFXTuningConfig.reset_all()
		_rebuild_dev_tuner_ui()
		_apply_live_tuning_to_stage()
		_dev_status_lbl.text = "↺ Đã đặt lại toàn bộ thông số về mặc định."
	)
	dev_foot.add_child(btn_reset_all)

	var btn_clear_vfx := Button.new()
	btn_clear_vfx.text = "🧹 Dọn VFX Sân Khấu"
	btn_clear_vfx.custom_minimum_size = Vector2(0, 32)
	btn_clear_vfx.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_clear_vfx, false)
	btn_clear_vfx.pressed.connect(func():
		_clear_stage_vfx()
		_dev_status_lbl.text = "✓ Đã dọn sạch hiệu ứng chiêu thức trên sân khấu."
	)
	dev_foot.add_child(btn_clear_vfx)

	# Gợi ý xoay camera dưới đáy giữa
	var hint_lbl := Label.new()
	hint_lbl.text = "💡 Kéo chuột/ngón tay ở giữa để xoay 360° · Lăn chuột để Zoom · Mọi thử nghiệm ở đây KHÔNG ảnh hưởng dữ liệu nhân vật thật"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_lbl.offset_left = -360.0
	hint_lbl.offset_right = 360.0
	hint_lbl.offset_top = -34.0
	hint_lbl.offset_bottom = -8.0
	hint_lbl.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	hint_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0, 0.92))
	hint_lbl.add_theme_constant_override("outline_size", 4)
	hint_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.95))
	_root.add_child(hint_lbl)

func _make_small_btn(txt: String, active: bool) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 34)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	UITheme.apply_gold_button(b, active)
	return b

func _refresh_dev_panel_visibility() -> void:
	var show_dev: bool = VFXTuningConfig.is_dev_tuner_shown()
	if is_instance_valid(_dev_panel):
		_dev_panel.visible = show_dev
	if is_instance_valid(_btn_dev_toggle):
		_btn_dev_toggle.visible = VFXTuningConfig.DEV_TUNER_ALLOWED
		UITheme.apply_gold_button(_btn_dev_toggle, show_dev, Color(0.38, 0.88, 1.0))

func _update_header_text() -> void:
	if not is_instance_valid(_header_lbl):
		return
	var r_name: String = Global.REALM_NAMES[clampi(_preview_realm_idx, 0, Global.REALM_NAMES.size() - 1)]
	_header_lbl.text = "✦ XEM TRƯỚC 3D: %s  |  %s (%s)  |  %s Tầng %d ✦" % [
		Global.player_name, _preview_class, _preview_gender, r_name, _preview_sub_layer
	]

# ==============================================================================
# DỰNG SÂN KHẤU 3D ĐỘC LẬP (ÁNH SÁNG RÕ NÉT + ĐÀI ĐÁ + CAMERA XOAY/ZOOM)
# ==============================================================================
func _build_3d_stage() -> void:
	_stage_root = Node3D.new()
	_stage_root.name = "PreviewStage3D"
	_sub_vp.add_child(_stage_root)

	# Môi trường sáng trong, độ tương phản đẹp để nhìn rõ trang phục & hào quang
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.11, 0.18)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.74, 0.82, 0.96)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.15
	we.environment = env
	_stage_root.add_child(we)

	# Hệ thống đèn 3 điểm (Key + Rim + Fill)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-38.0, 32.0, 0.0)
	key_light.light_color = Color(1.0, 0.96, 0.90)
	key_light.light_energy = 1.45
	key_light.shadow_enabled = false
	_stage_root.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-22.0, -145.0, 0.0)
	rim_light.light_color = Color(0.62, 0.86, 1.0)
	rim_light.light_energy = 0.85
	_stage_root.add_child(rim_light)

	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(-2.4, 2.2, 2.8)
	fill_light.light_color = Color(1.0, 0.92, 0.80)
	fill_light.light_energy = 0.75
	fill_light.omni_range = 10.0
	_stage_root.add_child(fill_light)

	# Đài đá Tu Tiên dưới chân
	var pedestal := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.6
	cyl.bottom_radius = 2.95
	cyl.height = 0.24
	cyl.radial_segments = 40
	pedestal.mesh = cyl
	pedestal.position = Vector3(0.0, -0.12, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.11, 0.14, 0.20)
	pmat.metallic = 0.25
	pmat.roughness = 0.55
	pedestal.material_override = pmat
	_stage_root.add_child(pedestal)

	var rim_ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 2.48
	tor.outer_radius = 2.58
	tor.rings = 48
	tor.ring_segments = 10
	rim_ring.mesh = tor
	rim_ring.position = Vector3(0.0, 0.01, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.95, 0.78, 0.34)
	rmat.emission_enabled = true
	rmat.emission = Color(0.95, 0.76, 0.28)
	rmat.emission_energy_multiplier = 0.65
	rim_ring.material_override = rmat
	_stage_root.add_child(rim_ring)

	# Mục tiêu bia tập phía trước (+5.5m) để thử chiêu định hướng
	var dummy := MeshInstance3D.new()
	var dsph := SphereMesh.new()
	dsph.radius = 0.28
	dsph.height = 0.56
	dummy.mesh = dsph
	dummy.position = Vector3(0.0, 1.0, 5.5)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(1.0, 0.35, 0.28, 0.55)
	dmat.emission_enabled = true
	dmat.emission = Color(1.0, 0.35, 0.25)
	dmat.emission_energy_multiplier = 1.2
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dummy.material_override = dmat
	_stage_root.add_child(dummy)

	_stage_vfx_layer = Node3D.new()
	_stage_vfx_layer.name = "PreviewVFXLayer"
	_stage_root.add_child(_stage_vfx_layer)

	_stage_actor = Node3D.new()
	_stage_actor.name = "PreviewActorRoot"
	_stage_root.add_child(_stage_actor)

	_stage_camera = Camera3D.new()
	_stage_camera.fov = 44.0
	_stage_camera.near = 0.1
	_stage_camera.far = 120.0
	_stage_root.add_child(_stage_camera)
	_stage_camera.current = true
	_update_camera_transform()

func _update_camera_transform() -> void:
	if not is_instance_valid(_stage_camera):
		return
	var target_y: float = 1.32 if _preview_mount_id.is_empty() else 2.05
	_cam_target_y = target_y
	var target := Vector3(0.0, _cam_target_y, 0.0)
	var horiz: float = cos(_cam_pitch) * _cam_dist
	var cam_pos := Vector3(
		sin(_cam_yaw) * horiz,
		_cam_target_y + sin(_cam_pitch) * _cam_dist,
		cos(_cam_yaw) * horiz
	)
	_stage_camera.look_at_from_position(cam_pos, target, Vector3.UP)

func _on_viewport_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_cam_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist - 0.38, 2.2, 9.5)
			_update_camera_transform()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist + 0.38, 2.2, 9.5)
			_update_camera_transform()
	elif event is InputEventMouseMotion and _cam_dragging:
		var mm := event as InputEventMouseMotion
		_cam_yaw -= mm.relative.x * 0.010
		_cam_pitch = clampf(_cam_pitch + mm.relative.y * 0.008, -0.22, 0.72)
		_update_camera_transform()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_cam_yaw -= sd.relative.x * 0.011
		_cam_pitch = clampf(_cam_pitch + sd.relative.y * 0.008, -0.22, 0.72)
		_update_camera_transform()

# ==============================================================================
# DỰNG NHÂN VẬT 3D, VŨ KHÍ, PHÁP TƯỚNG, CƯỜNG HÓA, THÚ CƯỠI TRONG SÂN KHẤU
# ==============================================================================
func _get_full_class_label() -> String:
	match _preview_class:
		"Kiếm Tu": return "Kiếm Tu (Nữ)" if _preview_gender == "Nữ" else "Kiếm Tu (Nam)"
		"Pháp Tu": return "Pháp Tu (Nữ)"
		"Thể Tu": return "Thể Tu (Nam)"
		"Luyện Đan": return "Đan Tu (Nữ)" if _preview_gender == "Nữ" else "Đan Tu (Nam)"
		"Luyện Khí": return "Khí Tu (Nam)"
		"Trận Pháp": return "Trận Tu (Nam)"
	return "Kiếm Tu (Nam)"

func _get_model_path() -> String:
	var full_c := _get_full_class_label()
	if "(Nữ)" in full_c:
		return "res://assets_3d/kiem_tu_nu.glb"
	return "res://assets_3d/khi_tu_nam.glb"

func _clear_stage_vfx() -> void:
	if is_instance_valid(_stage_vfx_layer):
		for c in _stage_vfx_layer.get_children():
			c.queue_free()
	if is_instance_valid(_stage_actor):
		SkillVFX3D.stop_meditation_aura(_stage_actor)
	_preview_meditating = false

func _rebuild_preview_actor() -> void:
	if not is_instance_valid(_stage_actor):
		return
	_clear_stage_vfx()
	for c in _stage_actor.get_children():
		_stage_actor.remove_child(c)
		c.queue_free()
	_stage_model = null
	_stage_skel = null
	_stage_anim = null
	_stage_weapon = null
	_stage_realm_aura = null
	_stage_weapon_glow_fx = null
	_stage_outfit_glow_fx = null
	_stage_mount_root = null
	_stage_mount_skel = null
	_stage_mount_anim = null
	_stage_cloud = null

	var m_path := _get_model_path()
	var packed := load(m_path) as PackedScene
	if not packed:
		return
	_stage_model = packed.instantiate() as Node3D
	_stage_model.name = "Model"
	_stage_actor.add_child(_stage_model)

	_stage_skel = _find_skeleton(_stage_model)
	_stage_anim = _find_anim_player(_stage_model)
	if is_instance_valid(_stage_anim) and is_instance_valid(_stage_skel):
		CustomAnimations3D.install_custom_animations(_stage_anim, _stage_skel)

	# Gắn vũ khí vào tay phải
	var full_c := _get_full_class_label()
	var w_name: String = CLASS_DEFAULT_WEAPONS.get(_preview_class, "Thanh Vân Kiếm")
	var w_path: String = WEAPON_SCENES.get(w_name, "")
	if is_instance_valid(_stage_skel) and not w_path.is_empty() and ResourceLoader.exists(w_path):
		var hand_bone := "mixamorig_RightHand"
		if _stage_skel.find_bone(hand_bone) < 0:
			hand_bone = _stage_skel.get_bone_name(0)
		var ba := BoneAttachment3D.new()
		ba.name = "PreviewWeaponAttach"
		ba.bone_name = hand_bone
		_stage_skel.add_child(ba)
		var wp := load(w_path) as PackedScene
		if wp:
			_stage_weapon = wp.instantiate() as Node3D
			var off: Dictionary = CLASS_WEAPON_OFFSETS.get(full_c, {"pos": Vector3.ZERO, "rot": Vector3.ZERO, "scale": Vector3.ONE})
			_stage_weapon.position = off["pos"]
			_stage_weapon.rotation_degrees = off["rot"]
			_stage_weapon.scale = off["scale"]
			ba.add_child(_stage_weapon)

	# Gắn Mây Đằng Vân (ẩn mặc định)
	if ResourceLoader.exists("res://player/CelestialCloudMount.tscn"):
		var cp := load("res://player/CelestialCloudMount.tscn") as PackedScene
		if cp:
			_stage_cloud = cp.instantiate() as Node3D
			_stage_cloud.position = Vector3(0.0, -0.05, 0.0)
			_stage_actor.add_child(_stage_cloud)
			_stage_cloud.set("is_flying", _preview_cloud_fly)

	# Gắn RealmAura3D (Pháp Tướng xương lưng + Đạo Châu + Đài Sen + Hạt)
	_stage_realm_aura = RealmAura3D.new()
	_stage_realm_aura.name = "RealmAura3D"
	_stage_actor.add_child(_stage_realm_aura)

	if not _preview_mount_id.is_empty():
		_apply_preview_mount(_preview_mount_id, _preview_mount_fly)
	else:
		_play_stage_anim("idle")

	_apply_live_tuning_to_stage()
	_update_header_text()
	_update_stats_preview_label()

func _apply_live_tuning_to_stage() -> void:
	if not is_instance_valid(_stage_model):
		return
	var m_path := _get_model_path()
	OutfitDye3D.apply_outfit_dye(_stage_model, m_path, _preview_dye_idx, _stage_weapon)

	# Cường hóa Vũ khí thử nghiệm
	if is_instance_valid(_stage_weapon_glow_fx):
		_stage_weapon_glow_fx.queue_free()
		_stage_weapon_glow_fx = null
	if is_instance_valid(_stage_weapon):
		SkillVFX3D.clear_weapon_enhance_glow(_stage_weapon)
		if _preview_weapon_enh >= 5:
			var w_info := VatPham.get_enhance_glow_info({"type": "Pháp Bảo", "enhance_level": _preview_weapon_enh})
			_stage_weapon_glow_fx = SkillVFX3D.apply_weapon_enhance_glow(
				_stage_weapon, w_info["color"], int(w_info["tier"]), float(w_info["energy"]), bool(w_info["particles"])
			)

	# Cường hóa Y Phục thử nghiệm
	if is_instance_valid(_stage_outfit_glow_fx):
		_stage_outfit_glow_fx.queue_free()
		_stage_outfit_glow_fx = null
	SkillVFX3D.clear_outfit_enhance_glow(_stage_model, _stage_weapon)
	if _preview_outfit_enh >= 5:
		var o_info := VatPham.get_enhance_glow_info({"type": "Y Phục", "enhance_level": _preview_outfit_enh})
		_stage_outfit_glow_fx = SkillVFX3D.apply_outfit_enhance_glow(
			_stage_model, m_path, _stage_weapon, o_info["color"], int(o_info["tier"]), bool(o_info["particles"])
		)

	# Pháp Tướng & Cảnh giới
	if is_instance_valid(_stage_realm_aura):
		var preset := OutfitDye3D.get_preset(_preview_dye_idx)
		_stage_realm_aura.sync_outfit_accent(preset["main"], bool(preset.get("enabled", false)))
		_stage_realm_aura.apply_realm(_preview_realm_idx, _stage_model, _stage_weapon)
		_stage_realm_aura.apply_tuning_live()

	if is_instance_valid(_stage_cloud) and _stage_cloud.has_method("set_realm_color"):
		var st := RealmAura3D.get_realm_style(_preview_realm_idx)
		_stage_cloud.call("set_realm_color", st["cloud"])

	# Hào quang thú cưỡi
	if is_instance_valid(_stage_mount_root):
		var ma := _stage_mount_root.get_node_or_null("MountAura3D")
		if is_instance_valid(ma):
			ma.visible = VFXTuningConfig.get_bool("enable_mount_aura")
			if ma.has_method("setup"):
				ma.call("setup", _preview_mount_id, _stage_mount_cfg)

func _apply_preview_mount(mount_id: String, flying: bool) -> void:
	if is_instance_valid(_stage_mount_root):
		_stage_mount_root.queue_free()
		_stage_mount_root = null
	_stage_mount_skel = null
	_stage_mount_anim = null
	_stage_mount_rig = {}
	_stage_mount_cfg = {}
	_stage_mount_spine_idx = -1
	_preview_mount_id = mount_id
	_preview_mount_fly = flying

	if mount_id.is_empty():
		if is_instance_valid(_stage_model):
			_stage_model.position = Vector3.ZERO
			_stage_model.rotation = Vector3.ZERO
		_play_stage_anim("idle")
		_cam_dist = 4.2
		_update_camera_transform()
		if is_instance_valid(_stage_realm_aura):
			_stage_realm_aura.call("_sync_phap_tuong_transform", 0.0)
		return

	var cfg := BiCanhConfig.get_mount_info(mount_id)
	if cfg.is_empty():
		return
	var m_path := str(cfg.get("model_path", ""))
	if not ResourceLoader.exists(m_path):
		return
	var packed := load(m_path) as PackedScene
	if not packed:
		return

	_preview_cloud_fly = false
	if is_instance_valid(_stage_cloud):
		_stage_cloud.set("is_flying", false)

	_stage_mount_cfg = cfg
	_stage_mount_root = packed.instantiate() as Node3D
	_stage_mount_root.name = "PreviewBeastMount3D"
	var sc_val: float = float(cfg.get("mount_scale", 1.10))
	_stage_mount_root.scale = Vector3.ONE * sc_val
	_stage_actor.add_child(_stage_mount_root)

	_stage_mount_skel = _find_skeleton(_stage_mount_root)
	_stage_mount_anim = _find_anim_player(_stage_mount_root)
	if not _stage_mount_anim:
		_stage_mount_anim = AnimationPlayer.new()
		_stage_mount_root.add_child(_stage_mount_anim)
	_stage_mount_anim.root_node = NodePath("..")
	if _stage_mount_skel:
		_stage_mount_rig = BeastAnimations3D.install_beast_animations(_stage_mount_anim, _stage_mount_skel, mount_id)
		if bool(cfg.get("hoof_clouds", false)):
			BeastAnimations3D.attach_hoof_clouds(_stage_mount_skel, _stage_mount_rig)

	var mount_aura_script: Script = load("res://player/mount_aura_3d.gd")
	var ma: Node3D = mount_aura_script.call("attach_to_mount", _stage_mount_root, mount_id, cfg) if mount_aura_script else null
	if is_instance_valid(ma) and ma.has_method("set_flight_boost"):
		ma.call("set_flight_boost", flying and bool(cfg.get("can_fly", false)))

	var char_hips_y: float = 0.96
	if is_instance_valid(_stage_skel):
		var h_idx := _stage_skel.find_bone("mixamorig_Hips")
		if h_idx >= 0:
			char_hips_y = _stage_skel.get_bone_global_rest(h_idx).origin.y
	var back_top_y: float = float(cfg.get("back_top_y", 1.48)) * sc_val
	var seat_z: float = float(cfg.get("seat_z", 0.35)) * sc_val
	_stage_mount_saddle_pos = Vector3(0.0, back_top_y - char_hips_y * 0.89, seat_z)

	if _stage_mount_skel:
		var best_dz: float = 999.0
		var raw_seat_z: float = float(cfg.get("seat_z", 0.35))
		var cand: Array = []
		cand.append_array(_stage_mount_rig.get("spine", []))
		if _stage_mount_rig.has("pelvis"):
			cand.append(_stage_mount_rig["pelvis"])
		for bn in cand:
			var bi := _stage_mount_skel.find_bone(str(bn))
			if bi >= 0:
				var gp := _stage_mount_skel.get_bone_global_rest(bi).origin
				var dz := absf(gp.z - raw_seat_z)
				if dz < best_dz:
					best_dz = dz
					_stage_mount_spine_idx = bi
					_stage_mount_spine_rest = gp

	var b_anim := "fly" if (flying and bool(cfg.get("can_fly", false)) and _stage_mount_anim.has_animation("fly")) else "idle"
	if _stage_mount_anim.has_animation(b_anim):
		_stage_mount_anim.play(b_anim, 0.12)
	_play_stage_anim("ride_beast_wide" if bool(cfg.get("wide_legs", false)) else "ride_beast")
	_cam_dist = 5.8
	_update_camera_transform()
	if is_instance_valid(_stage_realm_aura):
		_stage_realm_aura.call("_sync_phap_tuong_transform", 0.0)

func _play_stage_anim(key: String) -> void:
	if not is_instance_valid(_stage_anim):
		return
	var map_anim := {
		"idle": "Short_Breathe_and_Look_Around",
		"slash": "Right_Hand_Sword_Slash",
		"spell_cast": "mage_soell_cast_7",
		"palm_push": "spell_cast_hand_push",
		"ride_beast": "ride_beast",
		"ride_beast_wide": "ride_beast_wide",
		"meditate": "meditate",
		"fly_cloud": "fly_cloud"
	}
	var target: String = str(map_anim.get(key, key))
	if _stage_anim.has_animation(target):
		_stage_anim.play(target, 0.12)
	elif _stage_anim.has_animation("Short_Breathe_and_Look_Around"):
		_stage_anim.play("Short_Breathe_and_Look_Around", 0.12)

func _trigger_preview_skill(slot: int) -> void:
	if not is_instance_valid(_stage_vfx_layer) or not is_instance_valid(_stage_actor):
		return
	var origin: Vector3 = _stage_actor.global_position + (Vector3(0.0, 0.75, 0.0) if not _preview_mount_id.is_empty() else Vector3.ZERO)
	var fwd := Vector3(0.0, 0.0, 1.0)
	var impact := Vector3(0.0, 0.1, 5.5)
	var evo: int = _preview_skill_evo

	if _preview_mount_id.is_empty():
		_play_stage_anim("slash" if slot == 0 else "spell_cast")
		get_tree().create_timer(0.75).timeout.connect(func():
			if visible and _preview_mount_id.is_empty() and not _preview_meditating:
				_play_stage_anim("fly_cloud" if _preview_cloud_fly else "idle")
		, CONNECT_ONE_SHOT)

	if not VFXTuningConfig.get_bool("enable_skill_vfx"):
		_dev_status_lbl.text = "⚠ Hiệu ứng Kỹ năng đang bị tắt trong Bảng Dev!"
		return

	match _preview_class:
		"Kiếm Tu":
			match slot:
				0: SkillVFX3D.spawn_sword_slash(_stage_vfx_layer, origin, fwd, Color(0.35, 0.90, 1.0), 3.0)
				1: SkillVFX3D.spawn_flying_sword(_stage_vfx_layer, origin + Vector3(0, 1.1, 0), fwd, Color(0.30, 0.90, 1.0), 14.0, 9.0, 0, null, null, evo)
				2: SkillVFX3D.spawn_fan_swords(_stage_vfx_layer, origin + Vector3(0, 1.1, 0), fwd, Color(0.38, 0.92, 1.0), null, 0, null, evo)
				3: SkillVFX3D.spawn_sword_array(_stage_vfx_layer, impact, 3.2, 3.5, 0, Color(0.25, 0.90, 0.85), evo, null)
				4: SkillVFX3D.spawn_colossal_greatsword(_stage_vfx_layer, impact, 3.8, 0, Color(1.0, 0.65, 0.22), evo)
		"Pháp Tu":
			match slot:
				0: SkillVFX3D.spawn_magic_bullet(_stage_vfx_layer, origin + Vector3(0, 1.1, 0), fwd, Color(0.42, 0.82, 1.0), null, 0, null)
				1: SkillVFX3D.spawn_lightning_strike(_stage_vfx_layer, impact, 0, null, 1.0, evo)
				2: SkillVFX3D.spawn_frost_burst(_stage_vfx_layer, impact, 0, evo)
				3: SkillVFX3D.spawn_fire_ring(_stage_vfx_layer, _stage_actor, 3.5, 0, evo)
				4: SkillVFX3D.spawn_ancient_thunder(_stage_vfx_layer, impact, 0, evo)
		"Thể Tu":
			match slot:
				0: SkillVFX3D.spawn_heavy_swing(_stage_vfx_layer, origin, fwd)
				1: SkillVFX3D.spawn_ground_slam(_stage_vfx_layer, origin, fwd, 0, evo)
				2: SkillVFX3D.spawn_golden_body_buff(_stage_vfx_layer, _stage_actor, 0, 3.8, evo)
				3: SkillVFX3D.spawn_savage_dash(_stage_vfx_layer, origin, fwd, 0, evo)
				4: SkillVFX3D.spawn_colossal_staff(_stage_vfx_layer, impact, 0, evo)
		"Luyện Đan":
			match slot:
				0: SkillVFX3D.spawn_fire_spark(_stage_vfx_layer, origin + Vector3(0, 1.1, 0), fwd, null, 0, null)
				1: SkillVFX3D.spawn_fire_orb(_stage_vfx_layer, origin + Vector3(0, 1.1, 0), fwd, null, 0, null, evo)
				2: SkillVFX3D.spawn_exploding_cauldron(_stage_vfx_layer, impact, 0, evo)
				3: SkillVFX3D.spawn_alchemy_buff(_stage_vfx_layer, _stage_actor, 4.0, evo)
				4: SkillVFX3D.spawn_medicine_lotus(_stage_vfx_layer, impact, 0, evo)
		"Luyện Khí":
			match slot:
				0: SkillVFX3D.spawn_hammer_strike(_stage_vfx_layer, origin, fwd)
				1: SkillVFX3D.spawn_flying_hammer(_stage_vfx_layer, origin + Vector3(0, 1.1, 0), fwd, null, 0, null, evo)
				2: SkillVFX3D.spawn_lightning_anvil(_stage_vfx_layer, origin, fwd, 0, evo)
				3: SkillVFX3D.spawn_shield_barrier(_stage_vfx_layer, _stage_actor, 4.0, evo)
				4: SkillVFX3D.spawn_thousand_weapons(_stage_vfx_layer, impact, 0, evo)
		"Trận Pháp":
			match slot:
				0: SkillVFX3D.spawn_formation_sigil(_stage_vfx_layer, origin + Vector3(0, 1.1, 0), fwd, null, 0, null)
				1: SkillVFX3D.spawn_formation_disk(_stage_vfx_layer, origin + Vector3(0, 1.1, 0), fwd, null, 0, null, evo)
				2: SkillVFX3D.spawn_binding_cage(_stage_vfx_layer, impact, 0, evo)
				3: SkillVFX3D.spawn_spirit_gathering(_stage_vfx_layer, _stage_actor, 4.0, evo)
				4: SkillVFX3D.spawn_nine_pillars(_stage_vfx_layer, impact, 0, evo)

	var descs: Array = SKILL_DESCS.get(_preview_class, SKILL_DESCS["Kiếm Tu"])
	if is_instance_valid(_skill_desc_lbl) and slot < descs.size():
		var evo_labels: Array[String] = ["Bậc I (Sơ cấp)", "Bậc II (+35% DMG)", "Bậc III (+70% DMG)"]
		var evo_tag: String = evo_labels[clampi(evo, 0, 2)]
		var mp_c: int = [0, 12, 22, 36, 65][clampi(slot, 0, 4)]
		_skill_desc_lbl.text = "%s\n• Tiến hóa đang thử: %s | Tiêu hao cơ bản: %d MP" % [str(descs[slot]), evo_tag, mp_c]

# ==============================================================================
# NỘI DUNG 4 TAB TRẢI NGHIỆM (CỘT TRÁI)
# ==============================================================================
func _refresh_left_tab_ui() -> void:
	for k in _left_tab_btns.keys():
		UITheme.apply_gold_button(_left_tab_btns[k], k == _active_left_tab)
	for c in _left_tab_body.get_children():
		c.queue_free()

	match _active_left_tab:
		"realm": _build_tab_realm()
		"gear": _build_tab_gear()
		"mount": _build_tab_mount()
		"skill": _build_tab_skill()

func _build_tab_realm() -> void:
	_stats_lbl = Label.new()
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	_stats_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	var stat_card := _make_card()
	stat_card.add_child(_stats_lbl)
	_left_tab_body.add_child(stat_card)
	_update_stats_preview_label()

	var lbl := Label.new()
	lbl.text = "Chọn nhanh 14 bậc Cảnh Giới để xem Pháp Tướng:"
	lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	_left_tab_body.add_child(lbl)

	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_left_tab_body.add_child(g)

	for i in range(Global.REALM_NAMES.size()):
		var cap_i: int = i
		var st := RealmAura3D.get_realm_style(i)
		var b := Button.new()
		b.text = "%d. %s" % [i + 1, Global.REALM_NAMES[i]]
		b.custom_minimum_size = Vector2(0, 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
		UITheme.apply_gold_button(b, i == _preview_realm_idx, st["primary"])
		b.pressed.connect(func():
			_preview_realm_idx = cap_i
			_apply_live_tuning_to_stage()
			_update_header_text()
			_refresh_left_tab_ui()
		)
		g.add_child(b)

func _update_stats_preview_label() -> void:
	if not is_instance_valid(_stats_lbl):
		return
	var r_idx: int = _preview_realm_idx
	var steps: int = r_idx * 9 + (_preview_sub_layer - 1)
	var est_hp: int = 100 + steps * 35 + int(pow(r_idx, 1.65) * 140)
	var est_mp: int = 100 + steps * 25 + int(pow(r_idx, 1.55) * 100)
	var est_atk: int = 10 + steps * 5 + int(pow(r_idx, 1.6) * 22)
	var est_def: int = 2 + steps * 3 + int(pow(r_idx, 1.55) * 14)
	var st := RealmAura3D.get_realm_style(r_idx)
	var bone_txt := _stage_realm_aura.get_attached_spine_bone() if is_instance_valid(_stage_realm_aura) else ""
	if bone_txt.is_empty(): bone_txt = "Chưa kích hoạt (từ Kim Đan)"
	_stats_lbl.text = "✦ %s Tầng %d (Bậc %d/14)\n• Chỉ số ước tính: HP %d | MP %d | ATK %d | DEF %d\n• Pháp Tướng: Tier %d · Scale %.2fx · Xương: %s" % [
		Global.REALM_NAMES[r_idx], _preview_sub_layer, r_idx + 1,
		est_hp, est_mp, est_atk, est_def,
		int(st["avatar_tier"]), float(st["avatar_scale"]) * VFXTuningConfig.get_float("avatar_scale_mult"), bone_txt
	]

func _build_tab_gear() -> void:
	# 1. Thử Môn phái / Giới tính
	var c_lbl := Label.new()
	c_lbl.text = "Xem thử Môn Phái & Vũ Khí:"
	c_lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	c_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	_left_tab_body.add_child(c_lbl)

	var cg := GridContainer.new()
	cg.columns = 3
	cg.add_theme_constant_override("h_separation", 5)
	cg.add_theme_constant_override("v_separation", 5)
	_left_tab_body.add_child(cg)
	for cls in ["Kiếm Tu", "Pháp Tu", "Thể Tu", "Luyện Đan", "Luyện Khí", "Trận Pháp"]:
		var cap_c: String = cls
		var b := _make_small_btn(cls, cls == _preview_class)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			_preview_class = cap_c
			if cap_c == "Pháp Tu": _preview_gender = "Nữ"
			elif cap_c in ["Thể Tu", "Luyện Khí", "Trận Pháp"]: _preview_gender = "Nam"
			_rebuild_preview_actor()
			_refresh_left_tab_ui()
		)
		cg.add_child(b)

	if _preview_class in ["Kiếm Tu", "Luyện Đan"]:
		var ghb := HBoxContainer.new()
		ghb.add_theme_constant_override("separation", 6)
		_left_tab_body.add_child(ghb)
		for g_str in ["Nam", "Nữ"]:
			var cap_g: String = g_str
			var gb := _make_small_btn("Giới tính: " + g_str, _preview_gender == g_str)
			gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gb.pressed.connect(func():
				_preview_gender = cap_g
				_rebuild_preview_actor()
				_refresh_left_tab_ui()
			)
			ghb.add_child(gb)

	# 2. Cường hóa Vũ khí (+0 / +5 / +9 / +12 / +15)
	var w_lbl := Label.new()
	w_lbl.text = "⚔ Thử cấp Cường Hóa Vũ Khí (Pháp Bảo):"
	w_lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	w_lbl.add_theme_color_override("font_color", Color(0.45, 0.94, 1.0))
	_left_tab_body.add_child(w_lbl)
	var whb := HBoxContainer.new()
	whb.add_theme_constant_override("separation", 5)
	_left_tab_body.add_child(whb)
	for lv in [0, 5, 9, 12, 15]:
		var cap_lv: int = lv
		var wb := _make_small_btn("+%d" % lv, _preview_weapon_enh == lv)
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wb.pressed.connect(func():
			_preview_weapon_enh = cap_lv
			_apply_live_tuning_to_stage()
			_refresh_left_tab_ui()
		)
		whb.add_child(wb)

	# 3. Cường hóa Y Phục (+0 / +5 / +9 / +12 / +15)
	var o_lbl := Label.new()
	o_lbl.text = "👘 Thử cấp Cường Hóa Y Phục:"
	o_lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	o_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.40))
	_left_tab_body.add_child(o_lbl)
	var ohb := HBoxContainer.new()
	ohb.add_theme_constant_override("separation", 5)
	_left_tab_body.add_child(ohb)
	for lv in [0, 5, 9, 12, 15]:
		var cap_lv: int = lv
		var ob := _make_small_btn("+%d" % lv, _preview_outfit_enh == lv)
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.pressed.connect(func():
			_preview_outfit_enh = cap_lv
			_apply_live_tuning_to_stage()
			_refresh_left_tab_ui()
		)
		ohb.add_child(ob)

	# 4. 9 Màu Nhuộm Ngoại Trang
	var d_lbl := Label.new()
	d_lbl.text = "🎨 Thử Màu Nhuộm Y Phục (Mask RGB):"
	d_lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	d_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 1.0))
	_left_tab_body.add_child(d_lbl)
	for i in range(OutfitDye3D.OUTFIT_PRESETS.size()):
		var cap_i: int = i
		var pr := OutfitDye3D.OUTFIT_PRESETS[i]
		var db := _make_small_btn(str(pr["name"]), _preview_dye_idx == i)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if bool(pr.get("enabled", false)):
			UITheme.apply_gold_button(db, _preview_dye_idx == i, pr["main"])
		db.pressed.connect(func():
			_preview_dye_idx = cap_i
			_apply_live_tuning_to_stage()
			_refresh_left_tab_ui()
		)
		_left_tab_body.add_child(db)

func _build_tab_mount() -> void:
	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 6)
	_left_tab_body.add_child(top_hb)

	var b_off := _make_small_btn("🚶 Xuống Thú (Đi Bộ)", _preview_mount_id.is_empty())
	b_off.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_off.pressed.connect(func():
		_apply_preview_mount("", false)
		_refresh_left_tab_ui()
	)
	top_hb.add_child(b_off)

	var b_fly := _make_small_btn("☁ Tư Thế Bay", _preview_mount_fly)
	b_fly.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_fly.pressed.connect(func():
		_preview_mount_fly = not _preview_mount_fly
		if not _preview_mount_id.is_empty():
			_apply_preview_mount(_preview_mount_id, _preview_mount_fly)
		_refresh_left_tab_ui()
	)
	top_hb.add_child(b_fly)

	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_left_tab_body.add_child(g)

	for m_id in BiCanhConfig.MOUNT_DB.keys():
		var cap_id: String = str(m_id)
		var cfg: Dictionary = BiCanhConfig.MOUNT_DB[m_id]
		var fly_tag := " ✈" if bool(cfg.get("can_fly", false)) else ""
		var mb := _make_small_btn("%s%s" % [str(cfg.get("name", cap_id)), fly_tag], _preview_mount_id == cap_id)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.pressed.connect(func():
			_apply_preview_mount(cap_id, _preview_mount_fly)
			_refresh_left_tab_ui()
		)
		g.add_child(mb)

func _build_tab_skill() -> void:
	var evo_hb := HBoxContainer.new()
	evo_hb.add_theme_constant_override("separation", 6)
	_left_tab_body.add_child(evo_hb)
	for ev in range(3):
		var cap_e: int = ev
		var eb := _make_small_btn("Tiến Hóa Bậc %s" % ["I", "II", "III"][ev], _preview_skill_evo == ev)
		eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eb.pressed.connect(func():
			_preview_skill_evo = cap_e
			_refresh_left_tab_ui()
		)
		evo_hb.add_child(eb)

	var sg := GridContainer.new()
	sg.columns = 2
	sg.add_theme_constant_override("h_separation", 6)
	sg.add_theme_constant_override("v_separation", 6)
	_left_tab_body.add_child(sg)

	var skill_btns := [
		[0, "⚔ Đánh Thường"],
		[1, "✦ Chiêu 1"],
		[2, "✦ Chiêu 2"],
		[3, "✦ Chiêu 3"],
		[4, "🔥 Chiêu 4 (Đại Chiêu)"]
	]
	for item in skill_btns:
		var cap_slot: int = int(item[0])
		var sb := _make_small_btn(str(item[1]), cap_slot == 4)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.pressed.connect(func(): _trigger_preview_skill(cap_slot))
		sg.add_child(sb)

	var b_med := _make_small_btn("🧘 Tọa Thiền", _preview_meditating)
	b_med.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_med.pressed.connect(func():
		_preview_meditating = not _preview_meditating
		if _preview_meditating:
			_apply_preview_mount("", false)
			_play_stage_anim("meditate")
			SkillVFX3D.spawn_meditation_aura(_stage_actor, true)
		else:
			SkillVFX3D.stop_meditation_aura(_stage_actor)
			_play_stage_anim("idle")
		_refresh_left_tab_ui()
	)
	sg.add_child(b_med)

	var b_cloud := _make_small_btn("☁ Đằng Vân Bay", _preview_cloud_fly)
	b_cloud.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cloud.pressed.connect(func():
		_preview_cloud_fly = not _preview_cloud_fly
		if _preview_cloud_fly:
			_apply_preview_mount("", false)
			_play_stage_anim("fly_cloud")
		else:
			_play_stage_anim("idle")
		if is_instance_valid(_stage_cloud):
			_stage_cloud.set("is_flying", _preview_cloud_fly)
		_refresh_left_tab_ui()
	)
	sg.add_child(b_cloud)

	var desc_card := _make_card()
	_left_tab_body.add_child(desc_card)
	_skill_desc_lbl = Label.new()
	_skill_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_skill_desc_lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	_skill_desc_lbl.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0))
	var descs: Array = SKILL_DESCS.get(_preview_class, SKILL_DESCS["Kiếm Tu"])
	_skill_desc_lbl.text = "Hệ phái: %s\nBấm các nút phía trên để phóng chiêu 3D trực tiếp!\n\n%s" % [_preview_class, "\n".join(descs)]
	desc_card.add_child(_skill_desc_lbl)

# ==============================================================================
# BẢNG DEV TINH CHỈNH & BẬT/TẮT GỠ THỬ TOÀN BỘ HIỆU ỨNG (CỘT PHẢI)
# ==============================================================================
func _rebuild_dev_tuner_ui() -> void:
	if not is_instance_valid(_dev_body):
		return
	for c in _dev_body.get_children():
		c.queue_free()
	_dev_controls.clear()

	# 1. Trang phục & Nhuộm màu
	var s1 := _add_dev_section("👘 1. Trang Phục & Nhuộm Màu", "outfit_dye")
	_add_dev_slider(s1, "dye_strength", "Độ đậm màu nhuộm", 0.0, 1.0, 0.02)
	_add_dev_slider(s1, "dye_brightness", "Độ sáng vải", 0.5, 1.8, 0.02)
	_add_dev_slider(s1, "dye_tint_r", "Sắc Đỏ (R)", 0.5, 1.5, 0.02)
	_add_dev_slider(s1, "dye_tint_g", "Sắc Lục (G)", 0.5, 1.5, 0.02)
	_add_dev_slider(s1, "dye_tint_b", "Sắc Lam (B)", 0.5, 1.5, 0.02)

	# 2. Pháp Tướng & Hiệu ứng Cảnh giới
	var s2 := _add_dev_section("✨ 2. Pháp Tướng & Cảnh Giới", "realm_avatar")
	_add_dev_toggle(s2, "enable_phap_tuong", "Bật Pháp Tướng nửa người trên")
	_add_dev_toggle(s2, "enable_phap_tuong_mist", "Bật Làn linh vụ eo Pháp Tướng")
	_add_dev_toggle(s2, "enable_realm_orbs", "Bật Đạo Châu xoay quanh thân")
	_add_dev_toggle(s2, "enable_ground_lotus", "Bật Đài Sen dưới chân")
	_add_dev_toggle(s2, "enable_realm_particles", "Bật Hạt linh khí quanh thân")
	_add_dev_toggle(s2, "enable_realm_light", "Bật Đèn hào quang cảnh giới")
	_add_dev_toggle(s2, "enable_realm_body_rim", "Bật Viền sáng cảnh giới trên thân")
	_add_dev_slider(s2, "avatar_scale_mult", "Độ lớn Pháp Tướng (Scale)", 0.5, 2.2, 0.02)
	_add_dev_slider(s2, "avatar_lift_offset", "Độ cao Pháp Tướng (Lift Y)", -0.8, 1.2, 0.02)
	_add_dev_slider(s2, "avatar_back_offset", "Độ lùi sau lưng (Back Z)", -0.5, 1.2, 0.02)
	_add_dev_slider(s2, "avatar_intensity_mult", "Độ sáng Pháp Tướng", 0.2, 2.5, 0.05)
	_add_dev_slider(s2, "avatar_alpha_mult", "Độ rõ / trong suốt (Alpha)", 0.2, 1.6, 0.05)
	_add_dev_slider(s2, "avatar_fade_band", "Độ mềm vùng tan ở eo", 0.08, 0.60, 0.02)

	# 3. Hào quang Cường hóa (+5/+9/+12/+15)
	var s3 := _add_dev_section("💎 3. Hào Quang Đồ Cộng Cao", "enhance_glow")
	_add_dev_toggle(s3, "enable_weapon_enhance", "Bật Sáng Vũ Khí (+5..+15)")
	_add_dev_toggle(s3, "enable_weapon_sparks", "Bật Hạt Linh Quang Vũ Khí")
	_add_dev_slider(s3, "weapon_glow_mult", "Cường độ sáng Vũ Khí", 0.2, 2.5, 0.05)
	_add_dev_slider(s3, "weapon_light_mult", "Đèn Omni Vũ Khí", 0.0, 2.5, 0.05)
	_add_dev_slider(s3, "weapon_mote_mult", "Mật độ hạt Vũ Khí", 0.2, 2.5, 0.1)
	_add_dev_toggle(s3, "enable_outfit_enhance", "Bật Sáng Y Phục (+5..+15)")
	_add_dev_toggle(s3, "enable_outfit_sparks", "Bật Hạt Linh Quang Y Phục")
	_add_dev_slider(s3, "outfit_glow_mult", "Cường độ sáng Y Phục", 0.2, 2.5, 0.05)
	_add_dev_slider(s3, "outfit_mote_mult", "Mật độ hạt Y Phục", 0.2, 2.5, 0.1)

	# 4. Hiệu ứng Kỹ năng & Ánh sáng
	var s4 := _add_dev_section("⚡ 4. Hiệu Ứng Kỹ Năng & Ánh Sáng", "skill_vfx")
	_add_dev_toggle(s4, "enable_skill_vfx", "Bật Toàn Bộ VFX Kỹ Năng")
	_add_dev_slider(s4, "skill_brightness_mult", "Độ sáng / phát quang chiêu", 0.2, 2.2, 0.05)
	_add_dev_slider(s4, "skill_particle_mult", "Mật độ hạt hiệu ứng chiêu", 0.2, 2.0, 0.1)
	_add_dev_slider(s4, "skill_scale_mult", "Kích thước vụ nổ / hạt", 0.5, 1.8, 0.05)

	# 5. Thú Cưỡi
	var s5 := _add_dev_section("🐉 5. Thú Cưỡi & Vị Trí Ngồi", "mount")
	_add_dev_toggle(s5, "enable_mount_aura", "Bật Hào Quang Thú Cưỡi")
	_add_dev_slider(s5, "mount_height_offset", "Chỉnh độ cao ngồi (Y)", -0.5, 0.8, 0.02)
	_add_dev_slider(s5, "mount_z_offset", "Chỉnh trước/sau yên (Z)", -0.6, 0.6, 0.02)
	_add_dev_slider(s5, "mount_aura_mult", "Độ sáng hào quang thú", 0.2, 2.2, 0.05)

func _make_card() -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.GOLD_DIM, 1))
	return p

func _add_dev_section(title: String, sec_key: String) -> VBoxContainer:
	var card := _make_card()
	_dev_body.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	vb.add_child(hb)

	var lbl := Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48))
	hb.add_child(lbl)

	var b_rst := Button.new()
	b_rst.text = "↺"
	b_rst.tooltip_text = "Reset riêng mục này"
	b_rst.custom_minimum_size = Vector2(30, 24)
	b_rst.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(b_rst, false)
	b_rst.pressed.connect(func():
		VFXTuningConfig.reset_section(sec_key)
		_rebuild_dev_tuner_ui()
		_apply_live_tuning_to_stage()
		_dev_status_lbl.text = "↺ Đã reset mục: " + title
	)
	hb.add_child(b_rst)
	return vb

func _add_dev_toggle(parent_vb: VBoxContainer, key: String, label_txt: String) -> void:
	var cb := CheckBox.new()
	cb.text = label_txt
	cb.button_pressed = VFXTuningConfig.get_bool(key)
	cb.focus_mode = Control.FOCUS_NONE
	cb.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	cb.toggled.connect(func(v: bool):
		VFXTuningConfig.set_val(key, v)
		_apply_live_tuning_to_stage()
		_update_stats_preview_label()
	)
	parent_vb.add_child(cb)
	_dev_controls[key] = cb

func _add_dev_slider(parent_vb: VBoxContainer, key: String, label_txt: String, min_v: float, max_v: float, step_v: float) -> void:
	var cur_v: float = VFXTuningConfig.get_float(key)
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	parent_vb.add_child(row)

	var top_r := HBoxContainer.new()
	row.add_child(top_r)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	top_r.add_child(lbl)

	var val_lbl := Label.new()
	val_lbl.text = "%.2f" % cur_v
	val_lbl.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	val_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0))
	top_r.add_child(val_lbl)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = clampf(cur_v, min_v, max_v)
	sl.custom_minimum_size = Vector2(0, 20)
	sl.value_changed.connect(func(v: float):
		val_lbl.text = "%.2f" % v
		VFXTuningConfig.set_val(key, v)
		_apply_live_tuning_to_stage()
		_update_stats_preview_label()
	)
	row.add_child(sl)
	_dev_controls[key] = sl

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r:
			return r
	return null

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r:
			return r
	return null
