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

const MESHY_ANIM_NAMES: Dictionary = {
	"idle": "idle",
	"run": "run",
	"walk": "walk",
	"slash": "slash",
	"spell_cast": "palm_push",
	"meditate": "meditate",
	"death": "death",
	"hit": "hit",
	"mine": "mine",
	"gather": "gather",
	"jump": "jump",
	"palm_push": "palm_push",
	"sword_point": "sword_point",
	"overhead_slam": "overhead_slam",
	"spin_sweep": "spin_sweep",
	"power_up_buff": "power_up_buff",
	"savage_charge": "savage_charge",
	"sky_summon_ult": "sky_summon_ult",
	"fly_cloud": "fly_cloud",
	"ride_beast": "ride_beast",
	"ride_beast_wide": "ride_beast_wide",
	"ride_attack": "ride_attack",
	"ride_attack_wide": "ride_attack_wide",
	"ride_cast": "ride_cast",
	"ride_cast_wide": "ride_cast_wide",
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
var _preview_locomotion: String = "idle"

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
var _stage_pose_mod: Node = null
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
var _stage_mount_hoof_clouds: Array[Node3D] = []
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
var _dev_pose_anim: String = "idle"
var _dev_pose_paused: bool = false
var _dev_pose_loop_active: bool = false
var _active_dev_tab: String = "vfx" # "vfx" | "equip"
var _dev_tab_btns: Dictionary = {}
var _preview_gear: Dictionary = {}
var _equip_tuner_live_world: bool = true

func _ready() -> void:
	layer = 135
	process_mode = Node.PROCESS_MODE_ALWAYS
	VFXTuningConfig.ensure_loaded()
	EquipmentTuningConfig.ensure_loaded()
	_build_ui()
	_build_3d_stage()
	visible = false

func open_preview() -> void:
	VFXTuningConfig.ensure_loaded()
	EquipmentTuningConfig.ensure_loaded()
	_preview_class = Global.selected_class if not Global.selected_class.is_empty() else "Kiếm Tu"
	_preview_gender = Global.gender if not Global.gender.is_empty() else "Nam"
	_preview_realm_idx = clampi(Global.realm_index, 0, Global.REALM_NAMES.size() - 1)
	_preview_sub_layer = clampi(Global.sub_layer, 1, 9)
	_preview_dye_idx = Global.outfit_dye_index if Global.outfit_dye_index > 0 else OutfitDye3D.get_class_default_dye(_preview_class)
	_preview_weapon_enh = VatPham.get_enhance_level(Global.equipped_phap_bao)
	_preview_outfit_enh = VatPham.get_enhance_level(Global.equipped_y_phuc)
	_preview_mount_id = ""
	_preview_mount_fly = false
	_preview_meditating = false
	_preview_cloud_fly = false
	_preview_locomotion = "idle"
	_preview_skill_evo = clampi(int(floor(float(maxi(0, _preview_realm_idx - 3)) / 8.0 * 3.0)), 0, 2) if _preview_realm_idx >= 4 else 0
	_preview_gear = {
		"Pháp Bảo": Global.equipped_phap_bao.duplicate(true) if Global.equipped_phap_bao is Dictionary else {},
		"Nón Mão": Global.equipped_non_mao.duplicate(true) if Global.equipped_non_mao is Dictionary else {},
		"Y Phục": Global.equipped_y_phuc.duplicate(true) if Global.equipped_y_phuc is Dictionary else {},
		"Phụ Kiện": Global.equipped_phu_kien.duplicate(true) if Global.equipped_phu_kien is Dictionary else {},
		"Giày": Global.equipped_giay.duplicate(true) if Global.equipped_giay is Dictionary else {},
	}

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

func open_equipment_tuner() -> void:
	_active_dev_tab = "equip"
	if VFXTuningConfig.DEV_TUNER_ALLOWED:
		VFXTuningConfig.set_val("dev_tuner_visible", true)
	open_preview()
	_refresh_dev_tab_buttons()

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
		var mt_live: Dictionary = VFXTuningConfig.get_mount_tuning(_preview_mount_id)
		var m_sc_mult: float = clampf(float(mt_live.get("mount_scale_mult", 1.0)), 0.5, 2.2)
		var sc_val: float = float(_stage_mount_cfg.get("mount_scale", 1.10)) * m_sc_mult
		_stage_mount_root.scale = Vector3.ONE * sc_val
		var bone_delta := Vector3.ZERO
		if is_instance_valid(_stage_mount_skel) and _stage_mount_spine_idx >= 0:
			var cur_p := _stage_mount_skel.get_bone_global_pose(_stage_mount_spine_idx).origin
			bone_delta = (cur_p - _stage_mount_spine_rest) * sc_val
		var tune_off := Vector3(
			float(mt_live.get("seat_x", 0.0)),
			VFXTuningConfig.get_float("mount_height_offset") + float(mt_live.get("seat_y", 0.0)),
			VFXTuningConfig.get_float("mount_z_offset") + float(mt_live.get("seat_z", 0.0))
		)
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
		EquipmentTuningConfig.apply_to_live_world(get_tree())
		close_preview()
		enter_game_requested.emit()
	)
	top_hb.add_child(btn_enter)

	# === BẢNG TRÁI: TRẢI NGHIỆM CẢNH GIỚI / TRANG BỊ / THÚ CƯỠI / KỸ NĂNG ===
	var is_mob := UITheme.is_mobile()
	var left_w: float = 310.0 if is_mob else 348.0
	_left_panel = PanelContainer.new()
	_left_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_left_panel.offset_left = 10.0
	_left_panel.offset_right = 10.0 + left_w
	_left_panel.offset_top = 68.0
	_left_panel.offset_bottom = -12.0
	_left_panel.clip_contents = true
	_left_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_DIM, Color(0.05, 0.08, 0.14, 0.88), 2, 10, 10))
	_root.add_child(_left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 6)
	_left_panel.add_child(left_vb)

	var tab_grid := GridContainer.new()
	tab_grid.columns = 2
	tab_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
		tb.clip_text = true
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
		tb.pressed.connect(func():
			_active_left_tab = tid
			_refresh_left_tab_ui()
		)
		tab_grid.add_child(tb)
		_left_tab_btns[tid] = tb

	var left_sc := ScrollContainer.new()
	left_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.add_child(left_sc)

	_left_tab_body = VBoxContainer.new()
	_left_tab_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_tab_body.add_theme_constant_override("separation", 6)
	left_sc.add_child(_left_tab_body)

	# === BẢNG PHẢI: DEV TINH CHỈNH & GỠ THỬ TOÀN BỘ HIỆU ỨNG ===
	var right_w: float = 345.0 if is_mob else 408.0
	_dev_panel = PanelContainer.new()
	_dev_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_dev_panel.offset_left = -(10.0 + right_w)
	_dev_panel.offset_right = -10.0
	_dev_panel.offset_top = 68.0
	_dev_panel.offset_bottom = -12.0
	_dev_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_dev_panel.clip_contents = true
	_dev_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(Color(0.38, 0.88, 1.0, 0.85), Color(0.05, 0.07, 0.13, 0.90), 2, 10, 10))
	_dev_panel.visible = VFXTuningConfig.is_dev_tuner_shown()
	_root.add_child(_dev_panel)

	var dev_outer := VBoxContainer.new()
	dev_outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dev_outer.add_theme_constant_override("separation", 6)
	_dev_panel.add_child(dev_outer)

	var dev_head := HBoxContainer.new()
	dev_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_head.add_theme_constant_override("separation", 6)
	dev_outer.add_child(dev_head)

	var dev_title := Label.new()
	dev_title.text = "🛠 DEV: TINH CHỈNH HIỆU ỨNG"
	dev_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_title.clip_text = true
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

	# Thanh chuyển tab nhanh trong bảng Dev F9 (Hiệu Ứng & Dáng | Trang Bị 5 Slot)
	var dev_tab_hb := HBoxContainer.new()
	dev_tab_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_tab_hb.add_theme_constant_override("separation", 6)
	dev_outer.add_child(dev_tab_hb)
	_dev_tab_btns.clear()
	for dt in [["vfx", "✨ Hiệu Ứng & Dáng"], ["equip", "🛡 Trang Bị 5 Slot"]]:
		var cap_dt: String = dt[0]
		var tb := _make_small_btn(dt[1], _active_dev_tab == cap_dt)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 30)
		tb.pressed.connect(func():
			_active_dev_tab = cap_dt
			_refresh_dev_tab_buttons()
			_rebuild_dev_tuner_ui()
		)
		dev_tab_hb.add_child(tb)
		_dev_tab_btns[cap_dt] = tb

	var dev_sc := ScrollContainer.new()
	dev_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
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
	dev_foot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_foot.add_theme_constant_override("h_separation", 6)
	dev_foot.add_theme_constant_override("v_separation", 6)
	dev_outer.add_child(dev_foot)

	var btn_save_user := Button.new()
	btn_save_user.text = "💾 Lưu Cấu Hình"
	btn_save_user.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_save_user.clip_text = true
	btn_save_user.custom_minimum_size = Vector2(0, 34)
	btn_save_user.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_save_user, true, Color(0.32, 0.92, 0.65))
	btn_save_user.pressed.connect(func():
		var ok1 := VFXTuningConfig.save_to_user()
		var ok2 := EquipmentTuningConfig.save_to_user()
		VFXTuningConfig.apply_to_live_world(get_tree())
		EquipmentTuningConfig.apply_to_live_world(get_tree())
		_dev_status_lbl.text = "✓ Đã lưu vfx_tuning & equipment_tuning (user://) & áp dụng vào game!" if (ok1 and ok2) else "❌ Lưu thất bại!"
	)
	dev_foot.add_child(btn_save_user)

	var btn_save_res := Button.new()
	btn_save_res.text = "📦 Xuất Mặc Định"
	btn_save_res.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_save_res.clip_text = true
	btn_save_res.custom_minimum_size = Vector2(0, 34)
	btn_save_res.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_save_res, false, Color(0.45, 0.85, 1.0))
	btn_save_res.pressed.connect(func():
		VFXTuningConfig.save_to_user()
		EquipmentTuningConfig.save_to_user()
		var ok1 := VFXTuningConfig.save_to_project_defaults()
		var ok2 := EquipmentTuningConfig.save_to_project_defaults()
		_dev_status_lbl.text = "✓ Đã xuất vfx_tuning_defaults & equipment_tuning_defaults (res://core/)!" if (ok1 and ok2) else "⚠ Chỉ lưu được ở bản Editor (đã lưu user://)."
	)
	dev_foot.add_child(btn_save_res)

	var btn_reset_all := Button.new()
	btn_reset_all.text = "↺ Reset Toàn Bộ"
	btn_reset_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_reset_all.clip_text = true
	btn_reset_all.custom_minimum_size = Vector2(0, 32)
	btn_reset_all.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(btn_reset_all, false, Color(1.0, 0.48, 0.35))
	btn_reset_all.pressed.connect(func():
		VFXTuningConfig.reset_all()
		EquipmentTuningConfig.reset_all()
		_rebuild_dev_tuner_ui()
		_apply_live_tuning_to_stage()
		EquipmentTuningConfig.apply_to_live_world(get_tree())
		_dev_status_lbl.text = "↺ Đã đặt lại toàn bộ thông số Hiệu Ứng & Trang Bị về mặc định."
	)
	dev_foot.add_child(btn_reset_all)

	var btn_clear_vfx := Button.new()
	btn_clear_vfx.text = "🧹 Dọn VFX"
	btn_clear_vfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_clear_vfx.clip_text = true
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
	env.background_color = Color(0.075, 0.105, 0.17)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.82, 0.94)
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	env.tonemap_white = 1.25
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.12
	we.environment = env
	_stage_root.add_child(we)

	# Hệ thống đèn 3 điểm cân bằng (da mặt tự nhiên không cháy sáng, giáp tách khối rõ)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-40.0, 42.0, 0.0)
	key_light.light_color = Color(1.0, 0.95, 0.88)
	key_light.light_energy = 1.05
	key_light.shadow_enabled = false
	_stage_root.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-22.0, -142.0, 0.0)
	rim_light.light_color = Color(0.66, 0.86, 1.0)
	rim_light.light_energy = 0.52
	_stage_root.add_child(rim_light)

	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(-2.6, 2.2, 2.6)
	fill_light.light_color = Color(1.0, 0.93, 0.84)
	fill_light.light_energy = 0.36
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
		return "res://assets_3d/nu.glb"
	return "res://assets_3d/nam.glb"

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
	_stage_pose_mod = null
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
	_setup_stage_animations()
	if is_instance_valid(_stage_skel):
		_stage_pose_mod = _stage_skel.get_node_or_null("AnimPoseModifier3D")
		if is_instance_valid(_stage_pose_mod):
			_stage_pose_mod.set("instant_mode", true)

	# Gắn vũ khí vào tay phải (dùng đúng tọa độ chuẩn từ weapon_offsets.cfg + VFXTuningConfig)
	var full_c := _get_full_class_label()
	var w_name: String = CLASS_DEFAULT_WEAPONS.get(_preview_class, "Thanh Vân Kiếm")
	var w_path: String = WEAPON_SCENES.get(w_name, "")
	var active_pb: Dictionary = _preview_gear.get("Pháp Bảo", Global.equipped_phap_bao)
	if active_pb is Dictionary and not active_pb.is_empty():
		var pb_vis := VatPham.resolve_equipment_visual(active_pb)
		var pb_scene: String = str(pb_vis.get("weapon_scene", ""))
		if not pb_scene.is_empty() and ResourceLoader.exists(pb_scene):
			w_path = pb_scene
	if is_instance_valid(_stage_skel) and not w_path.is_empty() and ResourceLoader.exists(w_path):
		var hand_bone := "mixamorig_RightHand"
		if _stage_skel.find_bone(hand_bone) < 0:
			if _stage_skel.find_bone("mixamorig:RightHand") >= 0:
				hand_bone = "mixamorig:RightHand"
			elif _stage_skel.find_bone("RightHand") >= 0:
				hand_bone = "RightHand"
			else:
				hand_bone = _stage_skel.get_bone_name(0)
		var ba := BoneAttachment3D.new()
		ba.name = "PreviewWeaponAttach"
		ba.bone_name = hand_bone
		_stage_skel.add_child(ba)
		var wp := load(w_path) as PackedScene
		if wp:
			_stage_weapon = wp.instantiate() as Node3D
			var wt: Dictionary = VFXTuningConfig.get_weapon_tuning(full_c)
			var w_sc: float = clampf(float(wt.get("scale", 1.0)), 0.2, 4.0)
			_stage_weapon.position = Vector3(float(wt.get("pos_x", 0.0)), float(wt.get("pos_y", 0.0)), float(wt.get("pos_z", 0.0)))
			_stage_weapon.rotation_degrees = Vector3(float(wt.get("rot_x", 0.0)), float(wt.get("rot_y", 0.0)), float(wt.get("rot_z", 0.0)))
			_stage_weapon.scale = Vector3(w_sc, w_sc, w_sc)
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
		_apply_preview_mount(_preview_mount_id, _preview_mount_fly, false)
	elif _preview_meditating:
		_play_stage_anim("meditate", 0.0)
		SkillVFX3D.spawn_meditation_aura(_stage_actor, true)
	elif _preview_cloud_fly:
		_play_stage_anim("fly_cloud", 0.0)
	else:
		_play_stage_anim(_preview_locomotion, 0.0)

	_apply_live_tuning_to_stage()
	_update_header_text()
	_update_stats_preview_label()

func _apply_live_tuning_to_stage() -> void:
	if not is_instance_valid(_stage_model):
		return
	var m_path := _get_model_path()
	OutfitDye3D.apply_outfit_dye(_stage_model, m_path, _preview_dye_idx, _stage_weapon)

	# Cập nhật vị trí cầm, góc xoay & độ lớn Vũ khí thời gian thực theo Môn Phái (trước khi EquipmentVisual3D áp thêm scale bổ sung & phối màu)
	if is_instance_valid(_stage_weapon):
		var wt: Dictionary = VFXTuningConfig.get_weapon_tuning(_get_full_class_label())
		var w_sc: float = clampf(float(wt.get("scale", 1.0)), 0.2, 4.0)
		_stage_weapon.position = Vector3(float(wt.get("pos_x", 0.0)), float(wt.get("pos_y", 0.0)), float(wt.get("pos_z", 0.0)))
		_stage_weapon.rotation_degrees = Vector3(float(wt.get("rot_x", 0.0)), float(wt.get("rot_y", 0.0)), float(wt.get("rot_z", 0.0)))
		_stage_weapon.scale = Vector3(w_sc, w_sc, w_sc)
		_stage_weapon.set_meta("base_weapon_scale_ref", Vector3(w_sc, w_sc, w_sc))

	# Đồng bộ 5 slot trang bị đang thử (_preview_gear) lên sân khấu 3D
	var g_tag: String = "nu" if ("nu.glb" in m_path) else "nam"
	var stage_eq_map: Dictionary = {
		"Pháp Bảo": _preview_gear.get("Pháp Bảo", {}),
		"Nón Mão": _preview_gear.get("Nón Mão", {}),
		"Y Phục": _preview_gear.get("Y Phục", {}),
		"Phụ Kiện": _preview_gear.get("Phụ Kiện", {}),
		"Giày": _preview_gear.get("Giày", {}),
	}
	EquipmentVisual3D.sync_all_equipment(_stage_model, g_tag, stage_eq_map, _stage_weapon)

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

	# Hào quang & tỷ lệ thú cưỡi (theo từng mount_id)
	if is_instance_valid(_stage_mount_root):
		var mt_live: Dictionary = VFXTuningConfig.get_mount_tuning(_preview_mount_id)
		var m_sc_mult: float = clampf(float(mt_live.get("mount_scale_mult", 1.0)), 0.5, 2.2)
		var sc_val: float = float(_stage_mount_cfg.get("mount_scale", 1.10)) * m_sc_mult
		_stage_mount_root.scale = Vector3.ONE * sc_val
		var show_hc: bool = VFXTuningConfig.get_bool("enable_mount_aura") and bool(mt_live.get("aura_enabled", true)) and bool(mt_live.get("show_hoof_clouds", true))
		for hc in _stage_mount_hoof_clouds:
			if is_instance_valid(hc):
				hc.visible = show_hc
		var ma := _stage_mount_root.get_node_or_null("MountAura3D")
		if is_instance_valid(ma) and ma.has_method("setup"):
			ma.call("setup", _preview_mount_id, _stage_mount_cfg)
			if ma.has_method("set_flight_boost"):
				ma.call("set_flight_boost", _preview_mount_fly and bool(_stage_mount_cfg.get("can_fly", false)))

	# Áp dụng ngay dáng tay chân (F9 Anim Pose) lên skeleton sân khấu
	if is_instance_valid(_stage_pose_mod) and _stage_pose_mod.has_method("apply_now"):
		_stage_pose_mod.call("apply_now", 0.0)

func _apply_preview_mount(mount_id: String, flying: bool, play_sfx: bool = false) -> void:
	if is_instance_valid(_stage_mount_root):
		_stage_mount_root.queue_free()
		_stage_mount_root = null
	_stage_mount_skel = null
	_stage_mount_anim = null
	_stage_mount_rig = {}
	_stage_mount_cfg = {}
	_stage_mount_spine_idx = -1
	_stage_mount_hoof_clouds.clear()
	var had_mount := not _preview_mount_id.is_empty()
	_preview_mount_id = mount_id
	_preview_mount_fly = flying

	if mount_id.is_empty():
		if is_instance_valid(_stage_model):
			_stage_model.position = Vector3.ZERO
			_stage_model.rotation = Vector3.ZERO
		if _preview_meditating:
			_play_stage_anim("meditate")
		elif _preview_cloud_fly:
			_play_stage_anim("fly_cloud")
		else:
			_play_stage_anim(_preview_locomotion)
		_cam_dist = 4.2
		_update_camera_transform()
		if is_instance_valid(_stage_realm_aura):
			_stage_realm_aura.call("_sync_phap_tuong_transform", 0.0)
		if play_sfx and had_mount:
			GameSFX.play("equip", -6.0)
		return

	var cfg := BiCanhConfig.get_mount_info(mount_id)
	if cfg.is_empty():
		_preview_mount_id = ""
		return
	var m_path := str(cfg.get("model_path", ""))
	if not ResourceLoader.exists(m_path):
		return
	var packed := load(m_path) as PackedScene
	if not packed:
		return

	if _preview_meditating:
		_preview_meditating = false
		if is_instance_valid(_stage_actor):
			SkillVFX3D.stop_meditation_aura(_stage_actor)
	_preview_cloud_fly = false
	if is_instance_valid(_stage_cloud):
		_stage_cloud.set("is_flying", false)

	_stage_mount_cfg = cfg
	_stage_mount_root = packed.instantiate() as Node3D
	_stage_mount_root.name = "PreviewBeastMount3D"
	var mt_init: Dictionary = VFXTuningConfig.get_mount_tuning(mount_id)
	var sc_val: float = float(cfg.get("mount_scale", 1.10)) * clampf(float(mt_init.get("mount_scale_mult", 1.0)), 0.5, 2.2)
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
			_stage_mount_hoof_clouds = BeastAnimations3D.attach_hoof_clouds(_stage_mount_skel, _stage_mount_rig)
			var show_hc: bool = VFXTuningConfig.get_bool("enable_mount_aura") and bool(mt_init.get("aura_enabled", true)) and bool(mt_init.get("show_hoof_clouds", true))
			for hc in _stage_mount_hoof_clouds:
				if is_instance_valid(hc):
					hc.visible = show_hc
	if not _stage_mount_anim.animation_finished.is_connected(_on_stage_mount_anim_finished):
		_stage_mount_anim.animation_finished.connect(_on_stage_mount_anim_finished)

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

	_sync_stage_mount_base_anim()
	_play_stage_anim("ride_beast_wide" if bool(cfg.get("wide_legs", false)) else "ride_beast", 0.12, false, 1.0)
	_cam_dist = 5.8
	_update_camera_transform()
	if is_instance_valid(_stage_realm_aura):
		_stage_realm_aura.call("_sync_phap_tuong_transform", 0.0)
	if play_sfx:
		GameSFX.play("rune", -3.0)

func _setup_stage_animations() -> void:
	if not is_instance_valid(_stage_anim):
		return
	_stage_anim.speed_scale = 1.0
	for action in ["idle", "run", "walk", "meditate"]:
		var raw: String = str(MESHY_ANIM_NAMES.get(action, ""))
		if _stage_anim.has_animation(raw):
			_stage_anim.get_animation(raw).loop_mode = Animation.LOOP_LINEAR
	for action in ["slash", "spell_cast", "mine", "gather", "death"]:
		var raw: String = str(MESHY_ANIM_NAMES.get(action, ""))
		if _stage_anim.has_animation(raw):
			_stage_anim.get_animation(raw).loop_mode = Animation.LOOP_NONE

	if is_instance_valid(_stage_skel):
		CustomAnimations3D.install_custom_animations(_stage_anim, _stage_skel, MESHY_ANIM_NAMES["idle"])

	for loop_act in ["meditate", "fly_cloud", "ride_beast", "ride_beast_wide"]:
		var raw_l: String = str(MESHY_ANIM_NAMES.get(loop_act, ""))
		if _stage_anim.has_animation(raw_l):
			_stage_anim.get_animation(raw_l).loop_mode = Animation.LOOP_LINEAR
	for once_act in ["palm_push", "sword_point", "overhead_slam", "spin_sweep", "power_up_buff", "savage_charge", "sky_summon_ult", "ride_attack", "ride_attack_wide", "ride_cast", "ride_cast_wide"]:
		var raw_o: String = str(MESHY_ANIM_NAMES.get(once_act, ""))
		if _stage_anim.has_animation(raw_o):
			_stage_anim.get_animation(raw_o).loop_mode = Animation.LOOP_NONE

	if not _stage_anim.animation_finished.is_connected(_on_stage_anim_finished):
		_stage_anim.animation_finished.connect(_on_stage_anim_finished)

func _sync_stage_mount_base_anim() -> void:
	if not is_instance_valid(_stage_mount_anim):
		return
	var b_anim := "idle"
	if _preview_mount_fly and bool(_stage_mount_cfg.get("can_fly", false)) and _stage_mount_anim.has_animation("fly"):
		b_anim = "fly"
	elif _preview_locomotion == "run" and _stage_mount_anim.has_animation("run"):
		b_anim = "run"
	elif _preview_locomotion == "walk" and _stage_mount_anim.has_animation("walk"):
		b_anim = "walk"
	if _stage_mount_anim.has_animation(b_anim):
		_stage_mount_anim.play(b_anim, 0.12)

func _on_stage_mount_anim_finished(_anim_name: StringName) -> void:
	if visible and not _preview_mount_id.is_empty():
		_sync_stage_mount_base_anim()

func _on_stage_anim_finished(_anim_name: StringName) -> void:
	if not visible or not is_instance_valid(_stage_anim):
		return
	if _dev_pose_loop_active and not _dev_pose_paused:
		_play_stage_anim(_dev_pose_anim, 0.08, true, 1.0)
		return
	_stage_anim.speed_scale = 1.0
	if not _preview_mount_id.is_empty():
		var wide: bool = bool(_stage_mount_cfg.get("wide_legs", false))
		_play_stage_anim("ride_beast_wide" if wide else "ride_beast", 0.14, false, 1.0)
	elif _preview_meditating:
		_play_stage_anim("meditate", 0.15, false, 1.0)
	elif _preview_cloud_fly:
		_play_stage_anim("fly_cloud", 0.15, false, 1.0)
	else:
		_play_stage_anim(_preview_locomotion, 0.14, false, 1.0)

func _play_stage_anim(key: String, blend: float = 0.12, force_restart: bool = false, speed: float = 1.0) -> void:
	if not is_instance_valid(_stage_anim):
		return
	var eff_key := key
	if not _preview_mount_id.is_empty():
		var wide: bool = bool(_stage_mount_cfg.get("wide_legs", false))
		var mount_flying: bool = _preview_mount_fly and bool(_stage_mount_cfg.get("can_fly", false))
		if key in ["slash", "overhead_slam", "spin_sweep", "savage_charge"]:
			eff_key = "ride_attack_wide" if wide else "ride_attack"
			if not mount_flying and is_instance_valid(_stage_mount_anim) and _stage_mount_anim.has_animation("attack"):
				_stage_mount_anim.stop()
				_stage_mount_anim.play("attack", 0.06)
				_stage_mount_anim.seek(0.0, true)
		elif key in ["spell_cast", "palm_push", "sword_point", "power_up_buff", "sky_summon_ult"]:
			eff_key = "ride_cast_wide" if wide else "ride_cast"
			if not mount_flying and is_instance_valid(_stage_mount_anim) and _stage_mount_anim.has_animation("skill"):
				_stage_mount_anim.stop()
				_stage_mount_anim.play("skill", 0.06)
				_stage_mount_anim.seek(0.0, true)
		elif key in ["idle", "run", "walk", "jump", "fly_cloud"]:
			eff_key = "ride_beast_wide" if wide else "ride_beast"

	var target: String = str(MESHY_ANIM_NAMES.get(eff_key, eff_key))
	_stage_anim.speed_scale = speed
	if _stage_anim.has_animation(target):
		if force_restart:
			_stage_anim.stop()
			_stage_anim.play(target, blend)
			_stage_anim.seek(0.0, true)
		else:
			_stage_anim.play(target, blend)
	elif _stage_anim.has_animation(MESHY_ANIM_NAMES["idle"]):
		_stage_anim.play(MESHY_ANIM_NAMES["idle"], blend)

func _trigger_preview_skill(slot: int) -> void:
	if not is_instance_valid(_stage_vfx_layer) or not is_instance_valid(_stage_actor):
		return
	if _preview_meditating:
		_preview_meditating = false
		SkillVFX3D.stop_meditation_aura(_stage_actor)
		_refresh_left_tab_ui()

	_dev_pose_loop_active = false
	_dev_pose_paused = false
	var origin: Vector3 = _stage_actor.global_position + (Vector3(0.0, 0.75, 0.0) if not _preview_mount_id.is_empty() else Vector3.ZERO)
	var fwd: Vector3 = _stage_actor.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	var impact: Vector3 = Vector3(origin.x, 0.1, origin.z) + fwd * 5.5
	var evo: int = _preview_skill_evo

	# Đồng bộ đúng hoạt ảnh, tốc độ & âm thanh GameSFX của từng Hệ Phái giống hệt trong game (player_3d.gd)
	var anim_key: String = "spell_cast"
	var anim_speed: float = 1.12
	var anim_blend: float = 0.06
	var sfx_id: String = ""
	var sfx_vol: float = -2.0

	match slot:
		0:
			anim_speed = 1.6
			anim_blend = 0.05
			match _preview_class:
				"Kiếm Tu":
					anim_key = "slash"; sfx_id = "sfx_sword_slash"; sfx_vol = -4.0
				"Pháp Tu":
					anim_key = "palm_push"; sfx_id = "sfx_palm_cast"; sfx_vol = -4.0
				"Thể Tu":
					anim_key = "spin_sweep"; sfx_id = "sfx_staff_swing"; sfx_vol = -4.0
				"Luyện Đan":
					anim_key = "palm_push"; sfx_id = "sfx_palm_cast"; sfx_vol = -4.0
				"Luyện Khí":
					anim_key = "overhead_slam"; sfx_id = "sfx_sword_slash"; sfx_vol = -3.0
				"Trận Pháp":
					anim_key = "palm_push"; sfx_id = "sfx_palm_cast"; sfx_vol = -4.0
		1:
			anim_speed = 1.15
			match _preview_class:
				"Kiếm Tu":
					anim_key = "sword_point"; sfx_id = "sfx_phi_kiem"; sfx_vol = -2.5
				"Pháp Tu":
					anim_key = "sky_summon_ult"; sfx_id = "sfx_dan_loi"; sfx_vol = -1.5
				"Thể Tu":
					anim_key = "overhead_slam"; sfx_id = "sfx_phach_son_con"; sfx_vol = -1.5
				"Luyện Đan":
					anim_key = "sword_point"; sfx_id = "sfx_chan_hoa"; sfx_vol = -2.0
				"Luyện Khí":
					anim_key = "spin_sweep"; sfx_id = "sfx_phi_chuy"; sfx_vol = -2.0
				"Trận Pháp":
					anim_key = "sword_point"; sfx_id = "sfx_tran_an"; sfx_vol = -2.0
		2:
			anim_speed = 1.12
			match _preview_class:
				"Kiếm Tu":
					anim_key = "sword_point"; sfx_id = "sfx_da_trong_kiem"; sfx_vol = -1.5
				"Pháp Tu":
					anim_key = "sky_summon_ult"; sfx_id = "sfx_bang_suong"; sfx_vol = -1.5
				"Thể Tu":
					anim_key = "power_up_buff"; sfx_id = "sfx_kim_cang_the"; sfx_vol = -1.5
				"Luyện Đan":
					anim_key = "sky_summon_ult"; sfx_id = "sfx_bao_dinh"; sfx_vol = -1.0
				"Luyện Khí":
					anim_key = "overhead_slam"; sfx_id = "sfx_loi_bua"; sfx_vol = -1.5
				"Trận Pháp":
					anim_key = "sky_summon_ult"; sfx_id = "sfx_dinh_than_tran"; sfx_vol = -1.5
		3:
			anim_speed = 1.12
			match _preview_class:
				"Kiếm Tu":
					anim_key = "sky_summon_ult"; sfx_id = "sfx_kiem_tran"; sfx_vol = -1.5
				"Pháp Tu":
					anim_key = "power_up_buff"; sfx_id = "sfx_bat_quai_hoa"; sfx_vol = -1.5
				"Thể Tu":
					anim_key = "savage_charge"; sfx_id = "sfx_man_hoang_xung"; sfx_vol = -1.5
				"Luyện Đan":
					anim_key = "power_up_buff"; sfx_id = "sfx_cuong_bao_an"; sfx_vol = -1.5
				"Luyện Khí":
					anim_key = "power_up_buff"; sfx_id = "sfx_giap_ho_than"; sfx_vol = -1.0
				"Trận Pháp":
					anim_key = "power_up_buff"; sfx_id = "sfx_tu_linh_tran"; sfx_vol = -1.5
		4:
			anim_speed = 1.08
			anim_key = "sky_summon_ult"
			match _preview_class:
				"Kiếm Tu": sfx_id = "sfx_khai_thien_mon"; sfx_vol = -0.5
				"Pháp Tu": sfx_id = "sfx_thai_co_loi"; sfx_vol = -0.5
				"Thể Tu": sfx_id = "sfx_dinh_hai_cham"; sfx_vol = 0.0
				"Luyện Đan": sfx_id = "sfx_van_linh_sen"; sfx_vol = -1.0
				"Luyện Khí": sfx_id = "sfx_van_binh"; sfx_vol = -0.5
				"Trận Pháp": sfx_id = "sfx_cuu_cung_sat"; sfx_vol = -0.5

	_play_stage_anim(anim_key, anim_blend, true, anim_speed)
	if not sfx_id.is_empty():
		GameSFX.play(sfx_id, sfx_vol)

	var descs: Array = SKILL_DESCS.get(_preview_class, SKILL_DESCS["Kiếm Tu"])
	if is_instance_valid(_skill_desc_lbl) and slot < descs.size():
		var evo_labels: Array[String] = ["Bậc I (Sơ cấp)", "Bậc II (+35% DMG)", "Bậc III (+70% DMG)"]
		var evo_tag: String = evo_labels[clampi(evo, 0, 2)]
		var mp_c: int = [0, 12, 22, 36, 65][clampi(slot, 0, 4)]
		_skill_desc_lbl.text = "%s\n• Tiến hóa đang thử: %s | Tiêu hao cơ bản: %d MP" % [str(descs[slot]), evo_tag, mp_c]

	if not VFXTuningConfig.get_bool("enable_skill_vfx"):
		if is_instance_valid(_dev_status_lbl):
			_dev_status_lbl.text = "⚠ Hiệu ứng Kỹ năng đang bị tắt trong Bảng Dev!"
		return

	match _preview_class:
		"Kiếm Tu":
			match slot:
				0: SkillVFX3D.spawn_sword_slash(_stage_vfx_layer, origin, fwd, Color(0.35, 0.90, 1.0), 3.0)
				1: SkillVFX3D.spawn_flying_sword(_stage_vfx_layer, origin + Vector3(0, 1.1, 0), fwd, Color(0.30, 0.90, 1.0), 14.0, 9.0, 0, null, null, evo)
				2: SkillVFX3D.spawn_fan_swords(_stage_vfx_layer, origin + Vector3(0, 1.1, 0), fwd, Color(0.38, 0.92, 1.0), null, 0, null, evo)
				3: SkillVFX3D.spawn_sword_array(_stage_vfx_layer, impact, 3.2, 3.5, 0, Color(0.25, 0.90, 0.85), evo, null)
				4: SkillVFX3D.spawn_colossal_greatsword(_stage_vfx_layer, impact, 4.0, 0, Color(1.0, 0.45, 0.15), evo)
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
			GameSFX.play("rune", -3.5)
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
			_preview_dye_idx = OutfitDye3D.get_class_default_dye(cap_c)
			GameSFX.play("equip", -5.0)
			_rebuild_preview_actor()
			_refresh_left_tab_ui()
			_rebuild_dev_tuner_ui()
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
				_rebuild_dev_tuner_ui()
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
			GameSFX.play("equip", -5.0)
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
			GameSFX.play("equip", -5.0)
			_apply_live_tuning_to_stage()
			_refresh_left_tab_ui()
		)
		ohb.add_child(ob)

	# 4. 10 Bộ Trang Phục Cao Cấp (Shop Tiên Ngọc) + Phi Phong Vai 3D
	var p_lbl := Label.new()
	p_lbl.text = "👑 10 Bộ Trang Phục Cao Cấp + Phi Phong Vai (Shop):"
	p_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p_lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	p_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	_left_tab_body.add_child(p_lbl)

	for i in range(OutfitDye3D.BASE_DYE_COUNT, OutfitDye3D.OUTFIT_PRESETS.size()):
		var cap_i: int = i
		var pr := OutfitDye3D.OUTFIT_PRESETS[i]
		var price_val: int = int(pr.get("cost", 0))
		var tier_txt: String = str(pr.get("tier", ""))
		var btn_txt := "%s (%d Ngọc)" % [str(pr["name"]), price_val]
		var pb := _make_small_btn(btn_txt, _preview_dye_idx == i)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.tooltip_text = "%s — %s" % [tier_txt, str(pr.get("desc", ""))]
		UITheme.apply_gold_button(pb, _preview_dye_idx == i, pr.get("trim", pr["main"]))
		pb.pressed.connect(func():
			_preview_dye_idx = cap_i
			GameSFX.play("equip", -4.5)
			_apply_live_tuning_to_stage()
			_refresh_left_tab_ui()
		)
		_left_tab_body.add_child(pb)

	# 5. 9 Màu Nhuộm Cơ Bản (gồm 6 màu mặc định Hệ Phái)
	var d_lbl := Label.new()
	var def_dye: int = OutfitDye3D.get_class_default_dye(_preview_class)
	var def_pr: Dictionary = OutfitDye3D.get_preset(def_dye)
	d_lbl.text = "🎨 9 Màu Nhuộm Cơ Bản (Mặc định %s: %s):" % [_preview_class, str(def_pr["name"])]
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	d_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 1.0))
	_left_tab_body.add_child(d_lbl)

	var b_def_dye := _make_small_btn("✨ Về Màu Mặc Định Hệ Phái (%s)" % _preview_class, _preview_dye_idx == def_dye)
	b_def_dye.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_gold_button(b_def_dye, _preview_dye_idx == def_dye, def_pr["main"])
	b_def_dye.pressed.connect(func():
		_preview_dye_idx = def_dye
		GameSFX.play("equip", -5.0)
		_apply_live_tuning_to_stage()
		_refresh_left_tab_ui()
	)
	_left_tab_body.add_child(b_def_dye)

	var base_n: int = mini(OutfitDye3D.BASE_DYE_COUNT, OutfitDye3D.OUTFIT_PRESETS.size())
	for i in range(base_n):
		var cap_i: int = i
		var pr := OutfitDye3D.OUTFIT_PRESETS[i]
		var tag_def := " ★" if i == def_dye else ""
		var db := _make_small_btn(str(pr["name"]) + tag_def, _preview_dye_idx == i)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if bool(pr.get("enabled", false)):
			UITheme.apply_gold_button(db, _preview_dye_idx == i, pr["main"])
		db.pressed.connect(func():
			_preview_dye_idx = cap_i
			GameSFX.play("equip", -5.0)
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
		_apply_preview_mount("", false, true)
		_refresh_left_tab_ui()
		_rebuild_dev_tuner_ui()
	)
	top_hb.add_child(b_off)

	var b_fly := _make_small_btn("☁ Tư Thế Bay", _preview_mount_fly)
	b_fly.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_fly.pressed.connect(func():
		_preview_mount_fly = not _preview_mount_fly
		if not _preview_mount_id.is_empty():
			_apply_preview_mount(_preview_mount_id, _preview_mount_fly, true)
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
			_apply_preview_mount(cap_id, _preview_mount_fly, true)
			_refresh_left_tab_ui()
			_rebuild_dev_tuner_ui()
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
			_preview_cloud_fly = false
			if is_instance_valid(_stage_cloud):
				_stage_cloud.set("is_flying", false)
			_apply_preview_mount("", false, false)
			_play_stage_anim("meditate", 0.15, true, 1.0)
			SkillVFX3D.spawn_meditation_aura(_stage_actor, true)
			GameSFX.play("rune", -5.0)
		else:
			SkillVFX3D.stop_meditation_aura(_stage_actor)
			_play_stage_anim(_preview_locomotion, 0.14, false, 1.0)
			GameSFX.play("equip", -6.0)
		_refresh_left_tab_ui()
	)
	sg.add_child(b_med)

	var b_cloud := _make_small_btn("☁ Đằng Vân Bay", _preview_cloud_fly)
	b_cloud.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cloud.pressed.connect(func():
		_preview_cloud_fly = not _preview_cloud_fly
		if _preview_cloud_fly:
			if _preview_meditating:
				_preview_meditating = false
				SkillVFX3D.stop_meditation_aura(_stage_actor)
			_apply_preview_mount("", false, false)
			_play_stage_anim("fly_cloud", 0.15, true, 1.0)
			GameSFX.play("rune", -4.0)
		else:
			_play_stage_anim(_preview_locomotion, 0.14, false, 1.0)
			GameSFX.play("equip", -6.0)
		if is_instance_valid(_stage_cloud):
			_stage_cloud.set("is_flying", _preview_cloud_fly)
		_refresh_left_tab_ui()
	)
	sg.add_child(b_cloud)

	var pose_hb := HBoxContainer.new()
	pose_hb.add_theme_constant_override("separation", 6)
	_left_tab_body.add_child(pose_hb)
	for p_item in [["idle", "🧍 Đứng"], ["walk", "🚶 Đi Bộ"], ["run", "🏃 Chạy"]]:
		var cap_p: String = p_item[0]
		var is_cur: bool = (_preview_locomotion == cap_p) and not _preview_meditating and not _preview_cloud_fly
		var pb := _make_small_btn(p_item[1], is_cur)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.pressed.connect(func():
			_preview_locomotion = cap_p
			if _preview_meditating:
				_preview_meditating = false
				SkillVFX3D.stop_meditation_aura(_stage_actor)
			if _preview_cloud_fly:
				_preview_cloud_fly = false
				if is_instance_valid(_stage_cloud):
					_stage_cloud.set("is_flying", false)
			if not _preview_mount_id.is_empty():
				_sync_stage_mount_base_anim()
				_play_stage_anim("ride_beast_wide" if bool(_stage_mount_cfg.get("wide_legs", false)) else "ride_beast", 0.12, false, 1.0)
			else:
				_play_stage_anim(cap_p, 0.12, false, 1.0)
			_refresh_left_tab_ui()
		)
		pose_hb.add_child(pb)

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
func _refresh_dev_tab_buttons() -> void:
	for k in _dev_tab_btns.keys():
		var b: Button = _dev_tab_btns[k]
		if is_instance_valid(b):
			UITheme.apply_gold_button(b, str(k) == _active_dev_tab, Color(0.38, 0.88, 1.0))

func _rebuild_dev_tuner_ui() -> void:
	if not is_instance_valid(_dev_body):
		return
	for c in _dev_body.get_children():
		c.queue_free()
	_dev_controls.clear()
	_refresh_dev_tab_buttons()

	if _active_dev_tab == "equip":
		_build_dev_equipment_tuner_ui()
		return

	# 1. Trang phục & Nhuộm màu
	var s1 := _add_dev_section("👘 1. Trang Phục & Nhuộm Màu", "outfit_dye")
	_add_dev_slider(s1, "dye_strength", "Độ đậm màu nhuộm", 0.0, 1.0, 0.02)
	_add_dev_slider(s1, "dye_brightness", "Độ sáng vải", 0.5, 1.8, 0.02)
	_add_dev_slider(s1, "dye_tint_r", "Sắc Đỏ (R)", 0.5, 1.5, 0.02)
	_add_dev_slider(s1, "dye_tint_g", "Sắc Lục (G)", 0.5, 1.5, 0.02)
	_add_dev_slider(s1, "dye_tint_b", "Sắc Lam (B)", 0.5, 1.5, 0.02)

	# 1B. Phi Phong (Áo Choàng 3D gắn xương vai)
	var s_cape := _add_dev_section("🧥 1B. Phi Phong Vai (Áo Choàng 3D)", "cape")
	_add_dev_toggle(s_cape, "enable_cape", "Bật Phi Phong 3D (10 bộ Cao Cấp)")
	_add_dev_toggle(s_cape, "show_cape_pauldrons", "Bật Hộ Kiên Khóa Vai & Linh Ngọc")
	_add_dev_toggle(s_cape, "show_cape_motes", "Bật Hạt Linh Quang Phi Phong")
	_add_dev_slider(s_cape, "cape_scale", "Độ lớn tổng thể Phi Phong", 0.65, 1.60, 0.02)
	_add_dev_slider(s_cape, "cape_length_mult", "Chiều dài vạt Phi Phong", 0.65, 1.50, 0.02)
	_add_dev_slider(s_cape, "cape_width_mult", "Độ rộng vạt Phi Phong", 0.70, 1.50, 0.02)
	_add_dev_slider(s_cape, "cape_y_offset", "Độ cao vai gắn Phi Phong (Y)", -0.15, 0.15, 0.005)
	_add_dev_slider(s_cape, "cape_z_offset", "Độ lùi sau lưng (Z)", -0.18, 0.12, 0.005)
	_add_dev_slider(s_cape, "cape_wind_mult", "Độ bay lượn theo gió", 0.0, 2.2, 0.05)
	_add_dev_slider(s_cape, "cape_glow_mult", "Độ sáng viền & hoa văn", 0.0, 2.2, 0.05)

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

	# 5. Thú Cưỡi — Chỉnh riêng vị trí ngồi & hào quang từng thú
	var s5 := _add_dev_section("🐉 5. Thú Cưỡi (Riêng Từng Thú)", "mount")
	_add_dev_toggle(s5, "enable_mount_aura", "Bật Hào Quang Chung Mọi Thú")

	var mount_ids: Array[String] = []
	for mid in BiCanhConfig.MOUNT_DB.keys():
		mount_ids.append(str(mid))
	var active_mid: String = _preview_mount_id if (not _preview_mount_id.is_empty() and mount_ids.has(_preview_mount_id)) else (mount_ids[0] if not mount_ids.is_empty() else "")

	var m_pick_hb := HBoxContainer.new()
	m_pick_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_pick_hb.add_theme_constant_override("separation", 6)
	s5.add_child(m_pick_hb)
	var m_opt := OptionButton.new()
	m_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_opt.custom_minimum_size = Vector2(0, 30)
	m_opt.clip_text = true
	m_opt.focus_mode = Control.FOCUS_NONE
	m_opt.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	var sel_m_idx: int = 0
	for i in range(mount_ids.size()):
		var mid := mount_ids[i]
		var m_cfg: Dictionary = BiCanhConfig.MOUNT_DB[mid]
		m_opt.add_item("%s (%s)" % [str(m_cfg.get("name", mid)), str(m_cfg.get("tier", ""))], i)
		if mid == active_mid:
			sel_m_idx = i
	if mount_ids.size() > 0:
		m_opt.select(sel_m_idx)
	m_opt.item_selected.connect(func(idx: int):
		if idx >= 0 and idx < mount_ids.size():
			_apply_preview_mount(mount_ids[idx], _preview_mount_fly)
			_refresh_left_tab_ui()
			_rebuild_dev_tuner_ui()
	)
	m_pick_hb.add_child(m_opt)

	var b_m_rst := _make_small_btn("↺ Thú", false)
	b_m_rst.custom_minimum_size = Vector2(58, 28)
	b_m_rst.pressed.connect(func():
		if not active_mid.is_empty():
			VFXTuningConfig.reset_mount_tuning(active_mid)
			_rebuild_dev_tuner_ui()
			_apply_live_tuning_to_stage()
			_dev_status_lbl.text = "↺ Đã reset riêng thú: " + active_mid
	)
	m_pick_hb.add_child(b_m_rst)

	if not active_mid.is_empty():
		var mt_cur: Dictionary = VFXTuningConfig.get_mount_tuning(active_mid)
		var mount_toggles := [
			["aura_enabled", "Bật toàn bộ hào quang thú này"],
			["show_ground_ring", "Bật Vòng pháp trận dưới chân thú"],
			["show_orbit_rings", "Bật Vòng linh khí xoay quanh thân"],
			["show_motes", "Bật Hạt linh khí bay quanh thú"],
			["show_light", "Bật Đèn chiếu sáng trên thân thú"],
			["show_hoof_clouds", "Bật Mây chân thú (nếu có)"]
		]
		for mt_item in mount_toggles:
			var t_key: String = str(mt_item[0])
			var cb_m := CheckBox.new()
			cb_m.text = str(mt_item[1])
			cb_m.button_pressed = bool(mt_cur.get(t_key, true))
			cb_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cb_m.clip_text = true
			cb_m.focus_mode = Control.FOCUS_NONE
			cb_m.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
			cb_m.toggled.connect(func(v: bool):
				if _preview_mount_id != active_mid:
					_apply_preview_mount(active_mid, _preview_mount_fly)
				VFXTuningConfig.set_mount_tuning_val(active_mid, t_key, v)
				_apply_live_tuning_to_stage()
			)
			s5.add_child(cb_m)

		_add_custom_slider(s5, "Ngồi Trái/Phải (X)", float(mt_cur.get("seat_x", 0.0)), -0.60, 0.60, 0.01, func(v: float):
			if _preview_mount_id != active_mid:
				_apply_preview_mount(active_mid, _preview_mount_fly)
			VFXTuningConfig.set_mount_tuning_val(active_mid, "seat_x", v)
			_apply_live_tuning_to_stage()
		)
		_add_custom_slider(s5, "Độ cao ngồi (Y)", float(mt_cur.get("seat_y", 0.0)), -0.80, 0.90, 0.01, func(v: float):
			if _preview_mount_id != active_mid:
				_apply_preview_mount(active_mid, _preview_mount_fly)
			VFXTuningConfig.set_mount_tuning_val(active_mid, "seat_y", v)
			_apply_live_tuning_to_stage()
		)
		_add_custom_slider(s5, "Ngồi Trước/Sau yên (Z)", float(mt_cur.get("seat_z", 0.0)), -0.90, 0.90, 0.01, func(v: float):
			if _preview_mount_id != active_mid:
				_apply_preview_mount(active_mid, _preview_mount_fly)
			VFXTuningConfig.set_mount_tuning_val(active_mid, "seat_z", v)
			_apply_live_tuning_to_stage()
		)
		_add_custom_slider(s5, "Độ lớn Thú (Scale)", float(mt_cur.get("mount_scale_mult", 1.0)), 0.55, 1.80, 0.02, func(v: float):
			if _preview_mount_id != active_mid:
				_apply_preview_mount(active_mid, _preview_mount_fly)
			VFXTuningConfig.set_mount_tuning_val(active_mid, "mount_scale_mult", v)
			_apply_live_tuning_to_stage()
		)
		_add_custom_slider(s5, "Độ sáng Hào quang thú", float(mt_cur.get("aura_intensity", 1.0)), 0.10, 2.50, 0.05, func(v: float):
			if _preview_mount_id != active_mid:
				_apply_preview_mount(active_mid, _preview_mount_fly)
			VFXTuningConfig.set_mount_tuning_val(active_mid, "aura_intensity", v)
			_apply_live_tuning_to_stage()
		)
		_add_custom_slider(s5, "Bán kính Vòng trận thú", float(mt_cur.get("aura_radius_mult", 1.0)), 0.40, 2.20, 0.05, func(v: float):
			if _preview_mount_id != active_mid:
				_apply_preview_mount(active_mid, _preview_mount_fly)
			VFXTuningConfig.set_mount_tuning_val(active_mid, "aura_radius_mult", v)
			_apply_live_tuning_to_stage()
		)
		_add_custom_slider(s5, "Độ cao Vòng/Ánh sáng (Y)", float(mt_cur.get("aura_y_offset", 0.0)), -0.60, 0.90, 0.02, func(v: float):
			if _preview_mount_id != active_mid:
				_apply_preview_mount(active_mid, _preview_mount_fly)
			VFXTuningConfig.set_mount_tuning_val(active_mid, "aura_y_offset", v)
			_apply_live_tuning_to_stage()
		)
		_add_custom_slider(s5, "Cường độ Đèn Omni thú", float(mt_cur.get("light_mult", 1.0)), 0.00, 2.50, 0.05, func(v: float):
			if _preview_mount_id != active_mid:
				_apply_preview_mount(active_mid, _preview_mount_fly)
			VFXTuningConfig.set_mount_tuning_val(active_mid, "light_mult", v)
			_apply_live_tuning_to_stage()
		)
		_add_custom_slider(s5, "Mật độ Hạt quanh thú", float(mt_cur.get("motes_mult", 1.0)), 0.00, 2.20, 0.10, func(v: float):
			if _preview_mount_id != active_mid:
				_apply_preview_mount(active_mid, _preview_mount_fly)
			VFXTuningConfig.set_mount_tuning_val(active_mid, "motes_mult", v)
			_apply_live_tuning_to_stage()
		)

	# 6. Vị trí cầm, góc xoay & độ lớn Vũ Khí (riêng theo từng Môn Phái / Giới tính)
	var cls_label: String = _get_full_class_label()
	var s6 := _add_dev_section("⚔ 6. Vị Trí Cầm & Cỡ Vũ Khí", "weapon")
	var w_head := HBoxContainer.new()
	w_head.add_theme_constant_override("separation", 6)
	s6.add_child(w_head)

	var w_cls_lbl := Label.new()
	w_cls_lbl.text = "Đang chỉnh: " + cls_label
	w_cls_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_cls_lbl.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	w_cls_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 1.0))
	w_head.add_child(w_cls_lbl)

	var b_w_rst := _make_small_btn("↺ Phái Này", false)
	b_w_rst.custom_minimum_size = Vector2(80, 26)
	b_w_rst.pressed.connect(func():
		VFXTuningConfig.reset_weapon_tuning(cls_label)
		_rebuild_dev_tuner_ui()
		_apply_live_tuning_to_stage()
		_dev_status_lbl.text = "↺ Đã đặt lại tọa độ vũ khí cho " + cls_label
	)
	w_head.add_child(b_w_rst)

	var wt_cur: Dictionary = VFXTuningConfig.get_weapon_tuning(cls_label)
	_add_custom_slider(s6, "Độ lớn Vũ Khí (Scale)", float(wt_cur.get("scale", 1.0)), 0.30, 3.50, 0.05, func(v: float):
		VFXTuningConfig.set_weapon_tuning_val(cls_label, "scale", v)
		_apply_live_tuning_to_stage()
	)
	_add_custom_slider(s6, "Vị trí cầm X (Trái/Phải)", float(wt_cur.get("pos_x", 0.0)), -0.60, 0.60, 0.005, func(v: float):
		VFXTuningConfig.set_weapon_tuning_val(cls_label, "pos_x", v)
		_apply_live_tuning_to_stage()
	)
	_add_custom_slider(s6, "Vị trí cầm Y (Lên/Xuống)", float(wt_cur.get("pos_y", 0.0)), -0.60, 0.60, 0.005, func(v: float):
		VFXTuningConfig.set_weapon_tuning_val(cls_label, "pos_y", v)
		_apply_live_tuning_to_stage()
	)
	_add_custom_slider(s6, "Vị trí cầm Z (Trước/Sau)", float(wt_cur.get("pos_z", 0.0)), -0.60, 0.60, 0.005, func(v: float):
		VFXTuningConfig.set_weapon_tuning_val(cls_label, "pos_z", v)
		_apply_live_tuning_to_stage()
	)
	_add_custom_slider(s6, "Góc xoay X (°)", float(wt_cur.get("rot_x", 0.0)), -180.0, 180.0, 1.0, func(v: float):
		VFXTuningConfig.set_weapon_tuning_val(cls_label, "rot_x", v)
		_apply_live_tuning_to_stage()
	)
	_add_custom_slider(s6, "Góc xoay Y (°)", float(wt_cur.get("rot_y", 0.0)), -180.0, 180.0, 1.0, func(v: float):
		VFXTuningConfig.set_weapon_tuning_val(cls_label, "rot_y", v)
		_apply_live_tuning_to_stage()
	)
	_add_custom_slider(s6, "Góc xoay Z (°)", float(wt_cur.get("rot_z", 0.0)), -180.0, 180.0, 1.0, func(v: float):
		VFXTuningConfig.set_weapon_tuning_val(cls_label, "rot_z", v)
		_apply_live_tuning_to_stage()
	)

	var b_w_cfg := _make_small_btn("💾 Lưu weapon_offsets.cfg", true)
	b_w_cfg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_w_cfg.clip_text = true
	b_w_cfg.pressed.connect(func():
		VFXTuningConfig.save_to_user()
		var ok := VFXTuningConfig.save_weapon_offsets_to_cfg()
		VFXTuningConfig.apply_to_live_world(get_tree())
		_dev_status_lbl.text = "✓ Đã lưu tọa độ vũ khí vào weapon_offsets.cfg & user://!" if ok else "✓ Đã lưu user://vfx_tuning_config.json!"
	)
	s6.add_child(b_w_cfg)

	# 7. Chỉnh Dáng Tay Chân Theo Từng Animation (khép/mở háng, gối, vai, cánh tay, khuỷu, thân)
	var s7 := _add_dev_section("🦴 7. Dáng Tay Chân Theo Animation", "anim_pose")
	_add_dev_toggle(s7, "enable_anim_pose_tuner", "Bật Tinh Chỉnh Dáng Tay Chân (Preview & Game)")

	var anim_catalog: Array = VFXTuningConfig.ANIM_POSE_CATALOG
	var p_pick_hb := HBoxContainer.new()
	p_pick_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_pick_hb.add_theme_constant_override("separation", 6)
	s7.add_child(p_pick_hb)

	var p_opt := OptionButton.new()
	p_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_opt.custom_minimum_size = Vector2(0, 30)
	p_opt.clip_text = true
	p_opt.focus_mode = Control.FOCUS_NONE
	p_opt.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	var sel_p_idx: int = 0
	for i in range(anim_catalog.size()):
		var pair: Array = anim_catalog[i]
		p_opt.add_item(str(pair[1]), i)
		if str(pair[0]) == _dev_pose_anim:
			sel_p_idx = i
	if anim_catalog.size() > 0:
		p_opt.select(sel_p_idx)
	p_opt.item_selected.connect(func(idx: int):
		if idx >= 0 and idx < anim_catalog.size():
			_dev_pose_anim = str(anim_catalog[idx][0])
			_dev_pose_paused = false
			_dev_pose_loop_active = true
			_play_pose_tuner_anim(_dev_pose_anim)
			_rebuild_dev_tuner_ui()
	)
	p_pick_hb.add_child(p_opt)

	var p_ctrl_hb := HBoxContainer.new()
	p_ctrl_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_ctrl_hb.add_theme_constant_override("separation", 5)
	s7.add_child(p_ctrl_hb)

	var b_p_play := _make_small_btn("▶ Phát Tiếp" if _dev_pose_paused else "⏸ Tạm Dừng", _dev_pose_paused)
	b_p_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_p_play.pressed.connect(func():
		if not is_instance_valid(_stage_anim):
			return
		_dev_pose_loop_active = true
		if _dev_pose_paused:
			_dev_pose_paused = false
			_stage_anim.play()
			if _stage_anim.current_animation != _dev_pose_anim:
				_play_pose_tuner_anim(_dev_pose_anim)
		else:
			if _stage_anim.current_animation != _dev_pose_anim:
				_play_pose_tuner_anim(_dev_pose_anim)
			_dev_pose_paused = true
			_stage_anim.pause()
		_rebuild_dev_tuner_ui()
	)
	p_ctrl_hb.add_child(b_p_play)

	var b_p_rst := _make_small_btn("↺ Mặc Định", false)
	b_p_rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_p_rst.pressed.connect(func():
		VFXTuningConfig.reset_anim_pose(_dev_pose_anim)
		_rebuild_dev_tuner_ui()
		_apply_live_tuning_to_stage()
		VFXTuningConfig.apply_to_live_world(get_tree())
		_dev_status_lbl.text = "↺ Đã đặt lại dáng mặc định cho: " + _dev_pose_anim
	)
	p_ctrl_hb.add_child(b_p_rst)

	var b_p_zero := _make_small_btn("0° Gốc GLB", false)
	b_p_zero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_p_zero.pressed.connect(func():
		VFXTuningConfig.zero_anim_pose(_dev_pose_anim)
		_rebuild_dev_tuner_ui()
		_apply_live_tuning_to_stage()
		VFXTuningConfig.apply_to_live_world(get_tree())
		_dev_status_lbl.text = "↺ Đã đưa về 0° gốc GLB cho: " + _dev_pose_anim
	)
	p_ctrl_hb.add_child(b_p_zero)

	var b_p_copy := _make_small_btn("📋 Áp Dụng Nhanh Cho Đứng / Đi / Chạy", false)
	b_p_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_p_copy.clip_text = true
	b_p_copy.pressed.connect(func():
		VFXTuningConfig.copy_anim_pose_to_targets(_dev_pose_anim, ["idle", "walk", "run"])
		_apply_live_tuning_to_stage()
		VFXTuningConfig.apply_to_live_world(get_tree())
		_dev_status_lbl.text = "✓ Đã chép dáng [%s] sang cả idle, walk, run!" % _dev_pose_anim
	)
	s7.add_child(b_p_copy)

	var pt_cur: Dictionary = VFXTuningConfig.get_anim_pose_tuning(_dev_pose_anim)
	var active_anim_k: String = _dev_pose_anim
	var on_pose_slider := func(p_key: String, p_val: float):
		VFXTuningConfig.set_anim_pose_val(active_anim_k, p_key, p_val)
		if is_instance_valid(_stage_anim) and VFXTuningConfig.normalize_anim_key(String(_stage_anim.current_animation)) != active_anim_k:
			_dev_pose_loop_active = true
			_play_pose_tuner_anim(active_anim_k)
			if _dev_pose_paused:
				_stage_anim.pause()
		_apply_live_tuning_to_stage()
		VFXTuningConfig.apply_to_live_world(get_tree())

	var _add_pose_sub := func(txt: String):
		var slbl := Label.new()
		slbl.text = txt
		slbl.add_theme_font_size_override("font_size", UITheme.fs(10, 11))
		slbl.add_theme_color_override("font_color", Color(0.65, 0.88, 1.0))
		s7.add_child(slbl)

	_add_pose_sub.call("— Chân & Háng —")
	_add_custom_slider(s7, "Khép(-) / Mở(+) háng — Đùi (°)", float(pt_cur.get("leg_spread", 0.0)), -25.0, 35.0, 0.5, func(v: float): on_pose_slider.call("leg_spread", v))
	_add_custom_slider(s7, "Đưa đùi Trước(+) / Sau(-) (°)", float(pt_cur.get("leg_pitch", 0.0)), -60.0, 60.0, 0.5, func(v: float): on_pose_slider.call("leg_pitch", v))
	_add_custom_slider(s7, "Xoay đùi Ngoài(+) / Trong(-) (°)", float(pt_cur.get("leg_twist", 0.0)), -45.0, 45.0, 0.5, func(v: float): on_pose_slider.call("leg_twist", v))
	_add_custom_slider(s7, "Khép(-) / Mở(+) cẳng chân (°)", float(pt_cur.get("knee_spread", 0.0)), -25.0, 25.0, 0.5, func(v: float): on_pose_slider.call("knee_spread", v))
	_add_custom_slider(s7, "Gập(+) / Duỗi(-) đầu gối (°)", float(pt_cur.get("knee_bend", 0.0)), -30.0, 90.0, 0.5, func(v: float): on_pose_slider.call("knee_bend", v))

	_add_pose_sub.call("— Vai & Cánh Tay —")
	_add_custom_slider(s7, "Nâng(+) / Hạ(-) vai (°)", float(pt_cur.get("shoulder_lift", 0.0)), -25.0, 35.0, 0.5, func(v: float): on_pose_slider.call("shoulder_lift", v))
	_add_custom_slider(s7, "Dang(+) / Khép(-) cánh tay (°)", float(pt_cur.get("arm_spread", 0.0)), -45.0, 65.0, 0.5, func(v: float): on_pose_slider.call("arm_spread", v))
	_add_custom_slider(s7, "Đưa tay Trước(+) / Sau(-) (°)", float(pt_cur.get("arm_pitch", 0.0)), -70.0, 70.0, 0.5, func(v: float): on_pose_slider.call("arm_pitch", v))
	_add_custom_slider(s7, "Xoay cánh tay Ngoài/Trong (°)", float(pt_cur.get("arm_twist", 0.0)), -60.0, 60.0, 0.5, func(v: float): on_pose_slider.call("arm_twist", v))
	_add_custom_slider(s7, "Gập(+) / Duỗi(-) khuỷu tay (°)", float(pt_cur.get("elbow_bend", 0.0)), -40.0, 95.0, 0.5, func(v: float): on_pose_slider.call("elbow_bend", v))
	_add_custom_slider(s7, "Mở khuỷu Ra ngoài / Ép vào (°)", float(pt_cur.get("elbow_out", 0.0)), -45.0, 45.0, 0.5, func(v: float): on_pose_slider.call("elbow_out", v))

	_add_pose_sub.call("— Thân Trên & Trọng Tâm —")
	_add_custom_slider(s7, "Cúi thân Trước(+) / Ngả sau(-) (°)", float(pt_cur.get("spine_pitch", 0.0)), -30.0, 35.0, 0.5, func(v: float): on_pose_slider.call("spine_pitch", v))
	_add_custom_slider(s7, "Độ cao trọng tâm hông Y (m)", float(pt_cur.get("hips_y_offset", 0.0)), -0.35, 0.35, 0.005, func(v: float): on_pose_slider.call("hips_y_offset", v))

	var b_p_save := _make_small_btn("💾 Lưu Dáng Tay Chân (res:// & user://)", true)
	b_p_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_p_save.clip_text = true
	b_p_save.pressed.connect(func():
		VFXTuningConfig.save_to_user()
		var ok := VFXTuningConfig.save_to_project_defaults()
		VFXTuningConfig.apply_to_live_world(get_tree())
		_dev_status_lbl.text = "✓ Đã lưu dáng tay chân vào vfx_tuning_defaults.json & user://!" if ok else "✓ Đã lưu user://vfx_tuning_config.json!"
	)
	s7.add_child(b_p_save)

# ==============================================================================
# TAB F9: MẶC NHANH BỘ GIÁP & CĂN CHỈNH 5 SLOT TRANG BỊ THỜI GIAN THỰC
# ==============================================================================
func _equip_quick_set(branch_mode: String) -> void:
	if branch_mode == "clear":
		_preview_gear = {"Pháp Bảo": {}, "Nón Mão": {}, "Y Phục": {}, "Phụ Kiện": {}, "Giày": {}}
	elif branch_mode == "heavy":
		_preview_gear = {
			"Pháp Bảo": VatPham.create_class_matched_phap_bao("Tiên phẩm", _preview_class, true),
			"Nón Mão": VatPham.create_equipment("Nón Mão", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Nón Mão"][0]), # Cổ Mão (def -> giap_nang)
			"Y Phục": VatPham.create_equipment("Y Phục", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Y Phục"][1]),     # Chiến Giáp (def -> giap_nang)
			"Phụ Kiện": VatPham.create_equipment("Phụ Kiện", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Phụ Kiện"][0]), # Ngọc Bội (mp -> ngoc_boi)
			"Giày": VatPham.create_equipment("Giày", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Giày"][2]),           # Chiến Ngoa (def -> giap_nang)
		}
	elif branch_mode == "light":
		_preview_gear = {
			"Pháp Bảo": VatPham.create_class_matched_phap_bao("Tiên phẩm", _preview_class, false),
			"Nón Mão": VatPham.create_equipment("Nón Mão", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Nón Mão"][2]), # Cuồng Mão (atk -> giap_nhe)
			"Y Phục": VatPham.create_equipment("Y Phục", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Y Phục"][4]),     # Phong Y (atk_spd -> giap_nhe)
			"Phụ Kiện": VatPham.create_equipment("Phụ Kiện", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Phụ Kiện"][3]), # Vòng Hộ Thể (def -> vong_tay)
			"Giày": VatPham.create_equipment("Giày", "Tiên phẩm", VatPham.EQUIP_SUBTYPES_DB["Giày"][0]),           # Thần Hành Ngoa (spd -> giap_nhe)
		}
	_rebuild_preview_actor()
	if _equip_tuner_live_world:
		_sync_preview_gear_to_world(false)
	_rebuild_dev_tuner_ui()

func _sync_preview_gear_to_world(force_copy_items: bool = true) -> void:
	if force_copy_items:
		Global.equipped_phap_bao = (_preview_gear.get("Pháp Bảo", {}) as Dictionary).duplicate(true)
		Global.equipped_non_mao = (_preview_gear.get("Nón Mão", {}) as Dictionary).duplicate(true)
		Global.equipped_y_phuc = (_preview_gear.get("Y Phục", {}) as Dictionary).duplicate(true)
		Global.equipped_phu_kien = (_preview_gear.get("Phụ Kiện", {}) as Dictionary).duplicate(true)
		Global.equipped_giay = (_preview_gear.get("Giày", {}) as Dictionary).duplicate(true)
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p):
				p.set("equipped_phap_bao", Global.equipped_phap_bao)
				p.set("equipped_non_mao", Global.equipped_non_mao)
				p.set("equipped_y_phuc", Global.equipped_y_phuc)
				p.set("equipped_phu_kien", Global.equipped_phu_kien)
				p.set("equipped_giay", Global.equipped_giay)
				if p.has_method("recalculate_stats"):
					p.call("recalculate_stats")
	EquipmentTuningConfig.apply_to_live_world(get_tree())

func _notify_equip_tuning_changed() -> void:
	_apply_live_tuning_to_stage()
	if _equip_tuner_live_world:
		EquipmentTuningConfig.apply_to_live_world(get_tree())

func _add_equip_card(title: String, on_reset: Callable = Callable()) -> VBoxContainer:
	var card := _make_card()
	_dev_body.add_child(card)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	var hb := HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 6)
	vb.add_child(hb)

	var lbl := Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48))
	hb.add_child(lbl)

	if on_reset.is_valid():
		var b_rst := Button.new()
		b_rst.text = "↺"
		b_rst.tooltip_text = "Đặt lại mặc định mục này"
		b_rst.custom_minimum_size = Vector2(30, 24)
		b_rst.focus_mode = Control.FOCUS_NONE
		UITheme.apply_gold_button(b_rst, false)
		b_rst.pressed.connect(on_reset)
		hb.add_child(b_rst)
	return vb

func _build_dev_equipment_tuner_ui() -> void:
	EquipmentTuningConfig.ensure_loaded()
	var g_tag: String = "nu" if ("nu.glb" in _get_model_path()) else "nam"
	var g_disp: String = "Nữ (_nu)" if g_tag == "nu" else "Nam (_nam)"

	# === A. MẶC NHANH TRỌN BỘ GIÁP & ĐỒNG BỘ ===
	var qa := _add_equip_card("⚡ Mặc Nhanh Bộ Giáp · Khung " + g_disp)
	var q_grid := GridContainer.new()
	q_grid.columns = 2
	q_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_grid.add_theme_constant_override("h_separation", 5)
	q_grid.add_theme_constant_override("v_separation", 5)
	qa.add_child(q_grid)

	var b_heavy := _make_small_btn("🛡 Full Giáp Nặng", false)
	b_heavy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_heavy.pressed.connect(func():
		_equip_quick_set("heavy")
		_dev_status_lbl.text = "✓ Đã mặc trọn bộ Giáp Nặng (%s)!" % g_disp
	)
	q_grid.add_child(b_heavy)

	var b_light := _make_small_btn("🪶 Full Giáp Nhẹ", false)
	b_light.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_light.pressed.connect(func():
		_equip_quick_set("light")
		_dev_status_lbl.text = "✓ Đã mặc trọn bộ Giáp Nhẹ (%s)!" % g_disp
	)
	q_grid.add_child(b_light)

	var b_gender := _make_small_btn("🔄 Đổi Nam / Nữ", false)
	b_gender.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_gender.pressed.connect(func():
		if _preview_gender == "Nữ":
			_preview_gender = "Nam"
			if _preview_class == "Pháp Tu":
				_preview_class = "Kiếm Tu"
		else:
			_preview_gender = "Nữ"
			if not (_preview_class in ["Kiếm Tu", "Luyện Đan", "Pháp Tu"]):
				_preview_class = "Kiếm Tu"
		_rebuild_preview_actor()
		_refresh_left_tab_ui()
		_rebuild_dev_tuner_ui()
	)
	q_grid.add_child(b_gender)

	var b_clear := _make_small_btn("🧹 Tháo 5 Slot", false)
	b_clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_clear.pressed.connect(func():
		_equip_quick_set("clear")
		_dev_status_lbl.text = "✓ Đã tháo toàn bộ 5 slot trang bị thử nghiệm."
	)
	q_grid.add_child(b_clear)

	var b_push_world := _make_small_btn("🌍 Mặc Bộ Này Lên Nhân Vật Ngoài Map + Khung [C]", true)
	b_push_world.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_push_world.clip_text = true
	b_push_world.pressed.connect(func():
		_sync_preview_gear_to_world(true)
		_dev_status_lbl.text = "✓ Đã đồng bộ bộ 5 slot & thông số lên nhân vật ngoài map + Thông Tin Đạo Tử!"
	)
	qa.add_child(b_push_world)

	var cb_live := CheckBox.new()
	cb_live.text = "Tự cập nhật thanh trượt tức thì ra nhân vật ngoài map & [C]"
	cb_live.button_pressed = _equip_tuner_live_world
	cb_live.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb_live.clip_text = true
	cb_live.focus_mode = Control.FOCUS_NONE
	cb_live.add_theme_font_size_override("font_size", UITheme.fs(10, 11))
	cb_live.toggled.connect(func(v: bool): _equip_tuner_live_world = v)
	qa.add_child(cb_live)

	# === B. CHỌN TỪNG MÓN LẺ & PHỐI MÀU CHO 4 BỘ PHẬN HIỂN THỊ 3D (CHUẨN MU ONLINE) ===
	var qb := _add_equip_card("🎒 Chọn Từng Món & Phối Màu (4 Bộ Phận 3D)")
	var mu_3d_slots: Array[String] = ["Pháp Bảo", "Nón Mão", "Y Phục", "Giày"]
	for slot_name in mu_3d_slots:
		var cap_slot: String = slot_name
		var cur_it: Dictionary = _preview_gear.get(cap_slot, {}) if (_preview_gear.get(cap_slot) is Dictionary) else {}
		var cur_stat: String = VatPham.infer_item_stat_key(cur_it) if not cur_it.is_empty() else ""

		var row_hb := HBoxContainer.new()
		row_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_hb.add_theme_constant_override("separation", 6)
		qb.add_child(row_hb)

		var sl_lbl := Label.new()
		sl_lbl.text = cap_slot + ":"
		sl_lbl.custom_minimum_size = Vector2(68, 0)
		sl_lbl.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
		sl_lbl.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
		row_hb.add_child(sl_lbl)

		var opt := OptionButton.new()
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt.custom_minimum_size = Vector2(0, 28)
		opt.clip_text = true
		opt.focus_mode = Control.FOCUS_NONE
		opt.add_theme_font_size_override("font_size", UITheme.fs(10, 11))
		opt.add_item("— (Tháo / Trống) —", 0)
		var subs: Array = VatPham.EQUIP_SUBTYPES_DB.get(cap_slot, [])
		var sel_idx: int = 0
		for si in range(subs.size()):
			var sub: Dictionary = subs[si]
			var sample := VatPham.create_equipment(cap_slot, "Tiên phẩm", sub)
			var vis := VatPham.resolve_equipment_visual(sample, g_tag)
			var tag_lbl := "%s · %s (%s)" % [str(sub["sub_name"]), str(vis.get("branch_label", "")), str(vis.get("palette_name", ""))]
			opt.add_item(tag_lbl, si + 1)
			if not cur_it.is_empty() and str(sub["stat"]) == cur_stat:
				sel_idx = si + 1
		opt.select(sel_idx)
		opt.item_selected.connect(func(idx: int):
			if idx <= 0:
				_preview_gear[cap_slot] = {}
			else:
				var chosen_sub: Dictionary = subs[idx - 1]
				_preview_gear[cap_slot] = VatPham.create_equipment(cap_slot, "Tiên phẩm", chosen_sub)
			if cap_slot == "Pháp Bảo":
				_rebuild_preview_actor()
			else:
				_apply_live_tuning_to_stage()
			_rebuild_dev_tuner_ui()
		)
		row_hb.add_child(opt)

	# Xác định nhánh đang mặc (để thanh trượt chỉnh đúng món/nhánh đang xem)
	var yp_item: Dictionary = _preview_gear.get("Y Phục", {}) if (_preview_gear.get("Y Phục") is Dictionary) else {}
	var yp_branch: String = str(VatPham.resolve_equipment_visual(yp_item, g_tag).get("branch", "giap_nang")) if not yp_item.is_empty() else "giap_nang"
	var gi_item: Dictionary = _preview_gear.get("Giày", {}) if (_preview_gear.get("Giày") is Dictionary) else {}
	var gi_branch: String = str(VatPham.resolve_equipment_visual(gi_item, g_tag).get("branch", "giap_nang")) if not gi_item.is_empty() else "giap_nang"
	var nm_item: Dictionary = _preview_gear.get("Nón Mão", {}) if (_preview_gear.get("Nón Mão") is Dictionary) else {}
	var nm_branch: String = str(VatPham.resolve_equipment_visual(nm_item, g_tag).get("branch", "giap_nang")) if not nm_item.is_empty() else "giap_nang"

	# === C1. ĐỘ LỚN TỔNG THỂ & PHÁP BẢO ===
	var sc_g := _add_equip_card("📏 1. Độ Lớn / Nhỏ Tổng Thể & Pháp Bảo", func():
		EquipmentTuningConfig.set_val("global_scale", 1.00)
		EquipmentTuningConfig.set_val("phap_bao_scale", 1.00)
		_notify_equip_tuning_changed()
		_rebuild_dev_tuner_ui()
	)
	_add_custom_slider(sc_g, "Độ lớn chung 4 Bộ Phận (Scale)", EquipmentTuningConfig.get_float("global_scale"), 0.75, 1.35, 0.01, func(v: float):
		EquipmentTuningConfig.set_val("global_scale", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_g, "Độ lớn Pháp Bảo bổ sung", EquipmentTuningConfig.get_float("phap_bao_scale"), 0.60, 1.60, 0.02, func(v: float):
		EquipmentTuningConfig.set_val("phap_bao_scale", v)
		_notify_equip_tuning_changed()
	)

	# === C2. Y PHỤC (ĐỘ LỚN, CHIỀU DÀI TAY GIÁP, PHẦN CHÂN GIÁP) ===
	var yp_label := "Giáp Nặng" if yp_branch == "giap_nang" else "Giáp Nhẹ"
	var sc_yp := _add_equip_card("🦺 2. Y Phục (%s · %s)" % [yp_label, g_tag], func():
		EquipmentTuningConfig.reset_piece("Y Phục", yp_branch, g_tag)
		_notify_equip_tuning_changed()
		_rebuild_dev_tuner_ui()
		_dev_status_lbl.text = "↺ Đã đặt lại mặc định Y Phục (%s_%s)" % [yp_branch, g_tag]
	)
	var yp_t := EquipmentTuningConfig.get_piece_tuning("Y Phục", yp_branch, g_tag)
	_add_custom_slider(sc_yp, "Độ lớn / nhỏ Y Phục (Scale)", float(yp_t.get("scale", 1.0)), 0.80, 1.25, 0.01, func(v: float):
		EquipmentTuningConfig.set_piece_val("Y Phục", yp_branch, g_tag, "scale", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_yp, "Chiều dài tay giáp (m)", float(yp_t.get("arm_length", 0.0)), -0.18, 0.18, 0.005, func(v: float):
		EquipmentTuningConfig.set_piece_val("Y Phục", yp_branch, g_tag, "arm_length", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_yp, "Độ ôm / rộng ống tay giáp", float(yp_t.get("arm_radius", 1.0)), 0.75, 1.35, 0.01, func(v: float):
		EquipmentTuningConfig.set_piece_val("Y Phục", yp_branch, g_tag, "arm_radius", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_yp, "Chiều dài phần chân giáp (m)", float(yp_t.get("leg_length", 0.0)), -0.22, 0.22, 0.005, func(v: float):
		EquipmentTuningConfig.set_piece_val("Y Phục", yp_branch, g_tag, "leg_length", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_yp, "Độ xòe / ôm phần chân giáp", float(yp_t.get("leg_flare", 1.0)), 0.75, 1.40, 0.01, func(v: float):
		EquipmentTuningConfig.set_piece_val("Y Phục", yp_branch, g_tag, "leg_flare", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_yp, "Độ phồng / ôm thân giáp (m)", float(yp_t.get("torso_inflate", 0.0)), -0.025, 0.035, 0.002, func(v: float):
		EquipmentTuningConfig.set_piece_val("Y Phục", yp_branch, g_tag, "torso_inflate", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_yp, "Dịch lên / xuống Y Phục (Y)", float(yp_t.get("offset_y", 0.0)), -0.08, 0.08, 0.005, func(v: float):
		EquipmentTuningConfig.set_piece_val("Y Phục", yp_branch, g_tag, "offset_y", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_yp, "Dịch Trước / Sau Y Phục (Z)", float(yp_t.get("offset_z", 0.0)), -0.10, 0.10, 0.002, func(v: float):
		EquipmentTuningConfig.set_piece_val("Y Phục", yp_branch, g_tag, "offset_z", v)
		_notify_equip_tuning_changed()
	)

	# === C3. GIÀY (BootLeft / BootRight) ===
	var gi_label := "Giáp Nặng" if gi_branch == "giap_nang" else "Giáp Nhẹ"
	var sc_gi := _add_equip_card("🥾 3. Giày (%s · %s)" % [gi_label, g_tag], func():
		EquipmentTuningConfig.reset_piece("Giày", gi_branch, g_tag)
		_notify_equip_tuning_changed()
		_rebuild_dev_tuner_ui()
		_dev_status_lbl.text = "↺ Đã đặt lại mặc định Giày (%s_%s)" % [gi_branch, g_tag]
	)
	var gi_t := EquipmentTuningConfig.get_piece_tuning("Giày", gi_branch, g_tag)
	_add_custom_slider(sc_gi, "Độ lớn / nhỏ Giày (Scale)", float(gi_t.get("scale", 1.0)), 0.70, 1.40, 0.01, func(v: float):
		EquipmentTuningConfig.set_piece_val("Giày", gi_branch, g_tag, "scale", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_gi, "Độ cao cổ Giày (Height)", float(gi_t.get("height_scale", 1.0)), 0.70, 1.35, 0.01, func(v: float):
		EquipmentTuningConfig.set_piece_val("Giày", gi_branch, g_tag, "height_scale", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_gi, "Độ cao sát mặt đất (Y)", float(gi_t.get("pos_y", 0.0)), -0.08, 0.10, 0.002, func(v: float):
		EquipmentTuningConfig.set_piece_val("Giày", gi_branch, g_tag, "pos_y", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_gi, "Dịch Trước / Sau mũi giày (Z)", float(gi_t.get("pos_z", 0.0)), -0.08, 0.08, 0.002, func(v: float):
		EquipmentTuningConfig.set_piece_val("Giày", gi_branch, g_tag, "pos_z", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_gi, "Khoảng cách Trái / Phải (X)", float(gi_t.get("pos_x", 0.0)), -0.06, 0.06, 0.002, func(v: float):
		EquipmentTuningConfig.set_piece_val("Giày", gi_branch, g_tag, "pos_x", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_gi, "Góc chúi / ngẩng mũi giày (°)", float(gi_t.get("rot_x", 0.0)), -20.0, 20.0, 0.5, func(v: float):
		EquipmentTuningConfig.set_piece_val("Giày", gi_branch, g_tag, "rot_x", v)
		_notify_equip_tuning_changed()
	)

	# === C4. NÓN MÃO ===
	var nm_label := "Giáp Nặng" if nm_branch == "giap_nang" else "Giáp Nhẹ"
	var sc_nm := _add_equip_card("👑 4. Nón Mão (%s · %s)" % [nm_label, g_tag], func():
		EquipmentTuningConfig.reset_piece("Nón Mão", nm_branch, g_tag)
		_notify_equip_tuning_changed()
		_rebuild_dev_tuner_ui()
		_dev_status_lbl.text = "↺ Đã đặt lại mặc định Nón Mão (%s_%s)" % [nm_branch, g_tag]
	)
	var nm_t := EquipmentTuningConfig.get_piece_tuning("Nón Mão", nm_branch, g_tag)
	_add_custom_slider(sc_nm, "Độ lớn / nhỏ Nón Mão (Scale)", float(nm_t.get("scale", 1.0)), 0.70, 1.40, 0.01, func(v: float):
		EquipmentTuningConfig.set_piece_val("Nón Mão", nm_branch, g_tag, "scale", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_nm, "Độ cao trên đỉnh đầu (Y)", float(nm_t.get("pos_y", 0.0)), -0.12, 0.12, 0.002, func(v: float):
		EquipmentTuningConfig.set_piece_val("Nón Mão", nm_branch, g_tag, "pos_y", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_nm, "Dịch Trước / Sau trán (Z)", float(nm_t.get("pos_z", 0.0)), -0.12, 0.12, 0.002, func(v: float):
		EquipmentTuningConfig.set_piece_val("Nón Mão", nm_branch, g_tag, "pos_z", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_nm, "Góc ngẩng / cúi mũ (X°)", float(nm_t.get("rot_x", 0.0)), -35.0, 35.0, 0.5, func(v: float):
		EquipmentTuningConfig.set_piece_val("Nón Mão", nm_branch, g_tag, "rot_x", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_nm, "Góc xoay trái / phải (Y°)", float(nm_t.get("rot_y", 0.0)), -30.0, 30.0, 0.5, func(v: float):
		EquipmentTuningConfig.set_piece_val("Nón Mão", nm_branch, g_tag, "rot_y", v)
		_notify_equip_tuning_changed()
	)

	# === C5. ẨN VÙNG LƯỚI GỐC (CHUẨN MU ONLINE) & CHẤT LIỆU PHÂN TẦNG PBR ===
	var sc_mat := _add_equip_card("🎨 5. Ẩn Lưới Gốc (Theo Mask Gốc) & Phối Màu PBR", func():
		for k in ["hide_under_y_phuc", "hide_hair_under_heavy_helm", "hide_under_giay", "color_strength", "trim_contrast", "strap_darken", "fresnel_rim"]:
			EquipmentTuningConfig.set_val(k, EquipmentTuningConfig.DEFAULTS[k])
		_notify_equip_tuning_changed()
		_rebuild_dev_tuner_ui()
	)
	var mu_note := Label.new()
	mu_note.text = "ℹ Chuẩn MU Online (4 bộ phận 3D): Mặc Y Phục ẩn vùng màu R/G/B (chừa đầu-cổ, tay, chân đen); mang Giày mới ẩn chân đen; Nón Giáp Nặng chỉ ẩn tóc."
	mu_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mu_note.add_theme_font_size_override("font_size", UITheme.fs(10, 11))
	mu_note.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0))
	sc_mat.add_child(mu_note)
	for tog_pair in [
		["hide_under_y_phuc", "Ẩn vùng màu R/G/B gốc dưới Y Phục"],
		["hide_hair_under_heavy_helm", "Ẩn tóc đen dưới Nón Mão Giáp Nặng"],
		["hide_under_giay", "Ẩn bàn chân đen gốc khi mang Giày"],
	]:
		var tk: String = tog_pair[0]
		var cb := CheckBox.new()
		cb.text = tog_pair[1]
		cb.button_pressed = EquipmentTuningConfig.get_bool(tk)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.clip_text = true
		cb.focus_mode = Control.FOCUS_NONE
		cb.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
		cb.toggled.connect(func(v: bool):
			EquipmentTuningConfig.set_val(tk, v)
			_notify_equip_tuning_changed()
		)
		sc_mat.add_child(cb)
	_add_custom_slider(sc_mat, "Độ đậm phối màu giáp", EquipmentTuningConfig.get_float("color_strength"), 0.00, 1.00, 0.02, func(v: float):
		EquipmentTuningConfig.set_val("color_strength", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_mat, "Tương phản viền kim loại", EquipmentTuningConfig.get_float("trim_contrast"), 0.00, 1.50, 0.05, func(v: float):
		EquipmentTuningConfig.set_val("trim_contrast", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_mat, "Độ tối dây da / khe giáp", EquipmentTuningConfig.get_float("strap_darken"), 0.25, 1.00, 0.02, func(v: float):
		EquipmentTuningConfig.set_val("strap_darken", v)
		_notify_equip_tuning_changed()
	)
	_add_custom_slider(sc_mat, "Ánh viền Fresnel nhẹ", EquipmentTuningConfig.get_float("fresnel_rim"), 0.00, 0.30, 0.01, func(v: float):
		EquipmentTuningConfig.set_val("fresnel_rim", v)
		_notify_equip_tuning_changed()
	)

	# === C7. LƯU & ĐẶT LẠI RIÊNG CẤU HÌNH TRANG BỊ ===
	var b_eq_save := _make_small_btn("💾 Lưu Cấu Hình Trang Bị (user:// & res://)", true)
	b_eq_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_eq_save.clip_text = true
	b_eq_save.pressed.connect(func():
		var ok_u := EquipmentTuningConfig.save_to_user()
		var ok_r := EquipmentTuningConfig.save_to_project_defaults()
		EquipmentTuningConfig.apply_to_live_world(get_tree())
		_dev_status_lbl.text = "✓ Đã lưu equipment_tuning_config.json (user://) & equipment_tuning_defaults.json (res://core/)!" if (ok_u and ok_r) else ("✓ Đã lưu user://equipment_tuning_config.json!" if ok_u else "❌ Lưu thất bại!")
	)
	sc_mat.add_child(b_eq_save)

	var b_eq_rst := _make_small_btn("↺ Đặt Lại Mặc Định Toàn Bộ Trang Bị", false)
	b_eq_rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_eq_rst.clip_text = true
	b_eq_rst.pressed.connect(func():
		EquipmentTuningConfig.reset_all()
		_notify_equip_tuning_changed()
		_rebuild_dev_tuner_ui()
		_dev_status_lbl.text = "↺ Đã đặt lại toàn bộ cấu hình trang bị 5 slot về mặc định!"
	)
	sc_mat.add_child(b_eq_rst)

func _play_pose_tuner_anim(anim_key: String) -> void:
	if not is_instance_valid(_stage_anim):
		return
	var raw_name: String = str(MESHY_ANIM_NAMES.get(anim_key, anim_key))
	if not _stage_anim.has_animation(raw_name):
		if _stage_anim.has_animation(anim_key):
			raw_name = anim_key
		else:
			return
	if anim_key in ["idle", "walk", "run"]:
		_preview_locomotion = anim_key
	if is_instance_valid(_stage_pose_mod) and _stage_pose_mod.has_method("reset_pose_cache"):
		_stage_pose_mod.call("reset_pose_cache")
	_stage_anim.speed_scale = 1.0
	_stage_anim.play(raw_name, 0.08)
	if is_instance_valid(_stage_pose_mod) and _stage_pose_mod.has_method("apply_now"):
		_stage_pose_mod.call("apply_now", 0.0)

func _make_card() -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.clip_contents = true
	p.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.GOLD_DIM, 1))
	return p

func _add_dev_section(title: String, sec_key: String) -> VBoxContainer:
	var card := _make_card()
	_dev_body.add_child(card)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	var hb := HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 6)
	vb.add_child(hb)

	var lbl := Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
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
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb.clip_text = true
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
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 1)
	parent_vb.add_child(row)

	var top_r := HBoxContainer.new()
	top_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(top_r)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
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
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.custom_minimum_size = Vector2(0, 20)
	sl.value_changed.connect(func(v: float):
		val_lbl.text = "%.2f" % v
		VFXTuningConfig.set_val(key, v)
		_apply_live_tuning_to_stage()
		_update_stats_preview_label()
	)
	row.add_child(sl)
	_dev_controls[key] = sl

func _add_custom_slider(parent_vb: VBoxContainer, label_txt: String, cur_v: float, min_v: float, max_v: float, step_v: float, on_change: Callable) -> void:
	var row := VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 1)
	parent_vb.add_child(row)

	var top_r := HBoxContainer.new()
	top_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(top_r)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	top_r.add_child(lbl)

	var val_lbl := Label.new()
	val_lbl.text = ("%.3f" % cur_v) if step_v < 0.01 else ("%.0f" % cur_v if step_v >= 1.0 else "%.2f" % cur_v)
	val_lbl.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	val_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0))
	top_r.add_child(val_lbl)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = clampf(cur_v, min_v, max_v)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.custom_minimum_size = Vector2(0, 20)
	sl.value_changed.connect(func(v: float):
		val_lbl.text = ("%.3f" % v) if step_v < 0.01 else ("%.0f" % v if step_v >= 1.0 else "%.2f" % v)
		on_change.call(v)
	)
	row.add_child(sl)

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
