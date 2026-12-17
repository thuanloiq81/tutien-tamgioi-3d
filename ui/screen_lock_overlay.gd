extends CanvasLayer
## Chế Độ Khóa Màn Hình Treo Máy (AFK Screen Lock):
## - Giảm độ sáng màn hình tối đa (mặc định tối 93%, có thể chuyển sang tối đen 98% siêu tiết kiệm pin OLED)
## - Chặn 100% di chuyển, joystick, chuột, cảm ứng và mọi phím tắt (vẫn giữ nguyên Auto Đánh & Tọa Thiền chạy nền!)
## - Thanh trượt "Trượt sang phải để mở khóa ➔" nhạy trên cả chuột PC và cảm ứng Android, tự đàn hồi nếu trượt chưa đủ 92%

var is_locked: bool = false
var _ultra_dim: bool = false
var _saved_max_fps: int = 60
var _lock_start_unix: float = 0.0
var _refresh_accum: float = 0.0

var _root: Control = null
var _dim_rect: ColorRect = null
var _title_lbl: Label = null
var _info_lbl: Label = null
var _status_lbl: Label = null
var _time_lbl: Label = null
var _dim_toggle_btn: Button = null

var _track_panel: Panel = null
var _fill_bar: Panel = null
var _hint_lbl: Label = null
var _knob_panel: Panel = null
var _knob_icon: Label = null

var _dragging: bool = false
var _drag_touch_idx: int = -1
var _drag_start_x: float = 0.0
var _drag_start_progress: float = 0.0
var _progress: float = 0.0
var _snap_tween: Tween = null

const UNLOCK_THRESHOLD: float = 0.82
const KNOB_PAD: float = 4.0

func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	if get_viewport() and not get_viewport().size_changed.is_connected(_relayout):
		get_viewport().size_changed.connect(_relayout)
	_relayout()

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "ScreenLockRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)

	# Lớp phủ tối sâu giảm độ sáng tối đa (tiết kiệm pin & chống chói ban đêm)
	_dim_rect = ColorRect.new()
	_dim_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_rect.color = Color(0.008, 0.010, 0.016, 0.93)
	_dim_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_dim_rect)

	# Khối thông tin treo máy tối giản ở giữa-trên màn hình (màu chữ trầm dịu không gây chói / burn-in)
	var center_vb := VBoxContainer.new()
	center_vb.name = "LockInfoStack"
	center_vb.anchor_left = 0.5
	center_vb.anchor_right = 0.5
	center_vb.anchor_top = 0.5
	center_vb.anchor_bottom = 0.5
	center_vb.offset_left = -240.0
	center_vb.offset_right = 240.0
	center_vb.offset_top = -155.0
	center_vb.offset_bottom = 140.0
	center_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vb.add_theme_constant_override("separation", 10)
	center_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center_vb)

	_title_lbl = Label.new()
	_title_lbl.text = "🔒  CHẾ ĐỘ TREO MÁY — ĐÃ KHÓA MÀN HÌNH"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", Color(0.68, 0.60, 0.38, 0.85))
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vb.add_child(_title_lbl)

	_info_lbl = Label.new()
	_info_lbl.text = "Đạo Hữu · Luyện Khí · HP 100% · MP 100%"
	_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_lbl.add_theme_font_size_override("font_size", 14)
	_info_lbl.add_theme_color_override("font_color", Color(0.55, 0.62, 0.68, 0.82))
	_info_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vb.add_child(_info_lbl)

	_status_lbl = Label.new()
	_status_lbl.text = "⚔ Auto Chiến Đấu đang hoạt động"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", Color(0.42, 0.68, 0.52, 0.82))
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vb.add_child(_status_lbl)

	_time_lbl = Label.new()
	_time_lbl.text = "Đã treo: 00:00:00  ·  ☀ Ban Ngày"
	_time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_lbl.add_theme_font_size_override("font_size", 12)
	_time_lbl.add_theme_color_override("font_color", Color(0.46, 0.50, 0.58, 0.78))
	_time_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vb.add_child(_time_lbl)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 22)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vb.add_child(spacer)

	# Thanh trượt Mở Khóa (Slide to Unlock)
	var slider_wrap := CenterContainer.new()
	slider_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vb.add_child(slider_wrap)

	_track_panel = Panel.new()
	_track_panel.name = "UnlockSliderTrack"
	_track_panel.custom_minimum_size = Vector2(340, 58)
	_track_panel.size = Vector2(340, 58)
	_track_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track_st := StyleBoxFlat.new()
	track_st.bg_color = Color(0.05, 0.06, 0.09, 0.94)
	track_st.border_color = Color(0.56, 0.46, 0.24, 0.65)
	track_st.set_border_width_all(2)
	track_st.set_corner_radius_all(29)
	_track_panel.add_theme_stylebox_override("panel", track_st)
	slider_wrap.add_child(_track_panel)

	_fill_bar = Panel.new()
	_fill_bar.position = Vector2(2, 2)
	_fill_bar.size = Vector2(54, 54)
	_fill_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill_st := StyleBoxFlat.new()
	fill_st.bg_color = Color(0.45, 0.36, 0.16, 0.42)
	fill_st.set_corner_radius_all(27)
	_fill_bar.add_theme_stylebox_override("panel", fill_st)
	_track_panel.add_child(_fill_bar)

	_hint_lbl = Label.new()
	_hint_lbl.text = "Trượt sang phải để mở khóa   ➔"
	_hint_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hint_lbl.offset_left = 46.0
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_lbl.add_theme_font_size_override("font_size", 14)
	_hint_lbl.add_theme_color_override("font_color", Color(0.68, 0.62, 0.44, 0.78))
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track_panel.add_child(_hint_lbl)

	_knob_panel = Panel.new()
	_knob_panel.name = "UnlockKnob"
	_knob_panel.size = Vector2(50, 50)
	_knob_panel.position = Vector2(KNOB_PAD, KNOB_PAD)
	_knob_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob_st := StyleBoxFlat.new()
	knob_st.bg_color = Color(0.16, 0.14, 0.10, 0.96)
	knob_st.border_color = Color(0.84, 0.68, 0.30, 0.92)
	knob_st.set_border_width_all(2)
	knob_st.set_corner_radius_all(25)
	_knob_panel.add_theme_stylebox_override("panel", knob_st)
	_track_panel.add_child(_knob_panel)

	_knob_icon = Label.new()
	_knob_icon.text = "🔒"
	_knob_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_knob_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_knob_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_knob_icon.add_theme_font_size_override("font_size", 20)
	_knob_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_knob_panel.add_child(_knob_icon)

	# Khoảng cách an toàn giữa thanh trượt mở khóa và nút đổi độ tối để ngón tay không bao giờ bấm nhầm
	var dim_spacer := Control.new()
	dim_spacer.custom_minimum_size = Vector2(0, 14)
	dim_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vb.add_child(dim_spacer)

	# Nút nhỏ chuyển đổi độ tối (Tối 93% <-> Tối Đen OLED 98%)
	var dim_wrap := CenterContainer.new()
	dim_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vb.add_child(dim_wrap)

	_dim_toggle_btn = Button.new()
	_dim_toggle_btn.text = "🌑 Độ tối: 93% (Chạm để tối đen 98%)"
	_dim_toggle_btn.custom_minimum_size = Vector2(260, 30)
	_dim_toggle_btn.focus_mode = Control.FOCUS_NONE
	_dim_toggle_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim_toggle_btn.add_theme_font_size_override("font_size", 11)
	_dim_toggle_btn.add_theme_color_override("font_color", Color(0.45, 0.48, 0.54, 0.78))
	var d_st := StyleBoxFlat.new()
	d_st.bg_color = Color(0.06, 0.07, 0.10, 0.65)
	d_st.border_color = Color(0.28, 0.30, 0.36, 0.45)
	d_st.set_border_width_all(1)
	d_st.set_corner_radius_all(12)
	_dim_toggle_btn.add_theme_stylebox_override("normal", d_st)
	_dim_toggle_btn.add_theme_stylebox_override("hover", d_st)
	_dim_toggle_btn.add_theme_stylebox_override("pressed", d_st)
	dim_wrap.add_child(_dim_toggle_btn)

func _relayout() -> void:
	if not is_instance_valid(_track_panel) or not get_viewport():
		return
	var vp_w: float = get_viewport().get_visible_rect().size.x
	var tw: float = clampf(vp_w * 0.42, 270.0, 360.0)
	_track_panel.custom_minimum_size = Vector2(tw, 58.0)
	_track_panel.size = Vector2(tw, 58.0)
	_apply_slider_progress(_progress)

func lock_screen() -> void:
	if is_locked:
		return
	if Global.is_auth_screen_active():
		return
	is_locked = true
	Global.is_screen_locked = true
	_dragging = false
	_drag_touch_idx = -1
	_lock_start_unix = Time.get_unix_time_from_system()
	_refresh_accum = 0.0

	# Ngắt ngay mọi input di chuyển / joystick đang giữ dở trước khi khóa (không làm tắt Auto Đánh hay Tọa Thiền!)
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty() and is_instance_valid(players[0]):
		players[0].set("mobile_move_input", Vector2.ZERO)
		players[0].set("mobile_fly_vertical", 0.0)
	var sc := get_tree().current_scene
	if sc:
		var hud := sc.get_node_or_null("CombatHUD_3D")
		if hud == null:
			hud = sc.find_child("CombatHUD_3D", true, false)
		if hud and hud.has_method("_reset_joystick"):
			hud.call("_reset_joystick")

	# Hạ nhẹ FPS xuống 30 để tiết kiệm pin & giảm nhiệt máy khi treo lâu
	_saved_max_fps = Engine.max_fps
	if _saved_max_fps == 0 or _saved_max_fps > 30:
		Engine.max_fps = 30

	_apply_dim_level()
	_update_status_labels()
	_root.visible = true
	_relayout()
	_apply_slider_progress(0.0)
	GameSFX.play("equip", -9.0)

func unlock_screen() -> void:
	if not is_locked:
		return
	is_locked = false
	Global.is_screen_locked = false
	_dragging = false
	_drag_touch_idx = -1
	_root.visible = false
	Engine.max_fps = _saved_max_fps
	_apply_slider_progress(0.0)
	GameSFX.play("equip", -6.0)

func _toggle_dim_level() -> void:
	_ultra_dim = not _ultra_dim
	_apply_dim_level()

func _apply_dim_level() -> void:
	if is_instance_valid(_dim_rect):
		_dim_rect.color = Color(0.004, 0.005, 0.008, 0.985 if _ultra_dim else 0.93)
	if is_instance_valid(_dim_toggle_btn):
		var loc_sl := get_node_or_null("/root/Loc")
		if loc_sl and loc_sl.has_method("set_text"):
			loc_sl.call("set_text", _dim_toggle_btn, "LOCK_DIM_98" if _ultra_dim else "LOCK_DIM_93")
		else:
			_dim_toggle_btn.text = "🌑 Độ tối: 98% Siêu Tối (Chạm về 93%)" if _ultra_dim else "🌑 Độ tối: 93% (Chạm để tối đen 98%)"
	var text_alpha: float = 0.42 if _ultra_dim else 0.82
	if is_instance_valid(_title_lbl):
		_title_lbl.modulate.a = text_alpha
	if is_instance_valid(_info_lbl):
		_info_lbl.modulate.a = text_alpha
	if is_instance_valid(_status_lbl):
		_status_lbl.modulate.a = text_alpha
	if is_instance_valid(_time_lbl):
		_time_lbl.modulate.a = text_alpha

func _max_knob_travel() -> float:
	if not is_instance_valid(_track_panel) or not is_instance_valid(_knob_panel):
		return 260.0
	return maxf(40.0, _track_panel.size.x - _knob_panel.size.x - KNOB_PAD * 2.0)

func _apply_slider_progress(p: float) -> void:
	_progress = clampf(p, 0.0, 1.0)
	if not is_instance_valid(_knob_panel) or not is_instance_valid(_track_panel):
		return
	var travel: float = _max_knob_travel()
	var kx: float = KNOB_PAD + travel * _progress
	_knob_panel.position = Vector2(kx, KNOB_PAD)
	if is_instance_valid(_fill_bar):
		_fill_bar.size = Vector2(kx + _knob_panel.size.x - 2.0, _track_panel.size.y - 4.0)
	if is_instance_valid(_hint_lbl):
		_hint_lbl.modulate.a = clampf(1.0 - _progress * 1.35, 0.0, 1.0)
	if is_instance_valid(_knob_icon):
		_knob_icon.text = "🔓" if _progress >= 0.80 else "🔒"

func _snap_back_slider() -> void:
	if _snap_tween and _snap_tween.is_valid():
		_snap_tween.kill()
	_snap_tween = create_tween()
	_snap_tween.tween_method(_apply_slider_progress, _progress, 0.0, 0.20).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

func _to_canvas_pos(screen_pos: Vector2) -> Vector2:
	if is_instance_valid(_root):
		return _root.get_global_transform_with_canvas().affine_inverse() * screen_pos
	return screen_pos

func _is_point_in_knob_or_start(pos: Vector2) -> bool:
	if not is_instance_valid(_knob_panel) or not is_instance_valid(_track_panel):
		return false
	# Vùng chạm rộng thoáng quanh toàn bộ thanh trượt để ngón tay trên điện thoại vuốt cực kỳ nhạy
	var knob_rect: Rect2 = _knob_panel.get_global_rect().grow(44.0)
	if knob_rect.has_point(pos):
		return true
	var tr_rect: Rect2 = _track_panel.get_global_rect().grow_individual(76.0, 60.0, 76.0, 60.0)
	return tr_rect.has_point(pos)

func _begin_drag_at(canvas_x: float, touch_idx: int) -> void:
	if _snap_tween and _snap_tween.is_valid():
		_snap_tween.kill()
	_dragging = true
	_drag_touch_idx = touch_idx
	_drag_start_x = canvas_x
	_drag_start_progress = _progress

func _update_drag_at(canvas_x: float) -> void:
	if not is_instance_valid(_track_panel):
		return
	var travel: float = _max_knob_travel()
	var delta_p: float = (canvas_x - _drag_start_x) / travel
	_apply_slider_progress(_drag_start_progress + delta_p)
	if _progress >= UNLOCK_THRESHOLD:
		unlock_screen()

func _finish_drag() -> void:
	_dragging = false
	_drag_touch_idx = -1
	if is_locked:
		if _progress >= UNLOCK_THRESHOLD:
			unlock_screen()
		else:
			_snap_back_slider()

func _input(event: InputEvent) -> void:
	if not is_locked:
		return

	# 1. Chặn tuyệt đối toàn bộ bàn phím & tay cầm (WASD, kỹ năng, phím tắt mở UI, Esc...)
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		return

	# 2. Cảm ứng màn hình (Android / Mobile — chuyển chính xác về hệ tọa độ Canvas stretch!)
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var cpos: Vector2 = _to_canvas_pos(st.position)
		if st.pressed:
			if not _dragging:
				if _is_point_in_knob_or_start(cpos):
					_begin_drag_at(cpos.x, st.index)
				elif is_instance_valid(_dim_toggle_btn) and _dim_toggle_btn.get_global_rect().grow(10.0).has_point(cpos):
					_toggle_dim_level()
		elif _dragging and st.index == _drag_touch_idx:
			_finish_drag()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _dragging and sd.index == _drag_touch_idx:
			var cpos: Vector2 = _to_canvas_pos(sd.position)
			_update_drag_at(cpos.x)
		get_viewport().set_input_as_handled()
		return

	# 3. Chuột PC (bỏ qua sự kiện giả lập từ cảm ứng Android để không phá thao tác vuốt ngón tay!)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var cpos: Vector2 = _to_canvas_pos(mb.position)
			if mb.pressed:
				if _is_point_in_knob_or_start(cpos):
					_begin_drag_at(cpos.x, -1)
				elif is_instance_valid(_dim_toggle_btn) and _dim_toggle_btn.get_global_rect().grow(8.0).has_point(cpos):
					_toggle_dim_level()
			elif _dragging and _drag_touch_idx == -1:
				_finish_drag()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging and _drag_touch_idx == -1 and mm.device != InputEvent.DEVICE_ID_EMULATION:
			var cpos: Vector2 = _to_canvas_pos(mm.position)
			_update_drag_at(cpos.x)
		get_viewport().set_input_as_handled()
		return

	# Chặn mọi gesture khác (pinch zoom, pan...)
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not is_locked:
		return
	_refresh_accum += delta
	if _refresh_accum >= 0.5:
		_refresh_accum = 0.0
		_update_status_labels()

func _update_status_labels() -> void:
	var loc_sl := get_node_or_null("/root/Loc")
	var has_lt: bool = (loc_sl != null and loc_sl.has_method("t"))
	var p_name: String = str(Global.player_name) if not Global.player_name.is_empty() else (str(loc_sl.call("tx", "Đạo Hữu")) if (loc_sl and loc_sl.has_method("tx")) else "Đạo Hữu")
	var realm_str: String = str(loc_sl.call("t", "LOCK_REALM_FALLBACK")) if has_lt else "Tu Sĩ"
	var hp_pct: int = 100
	var mp_pct: int = 100
	var status_key: String = "LOCK_STATUS_IDLE"

	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty() and is_instance_valid(players[0]):
		var p = players[0]
		if "CANH_GIOI" in p:
			var raw_r: String = str(p.get("CANH_GIOI"))
			realm_str = str(loc_sl.call("tx", raw_r)) if (loc_sl and loc_sl.has_method("tx")) else raw_r
		var max_hp: float = maxf(1.0, float(p.get("MAX_HP")))
		var max_mp: float = maxf(1.0, float(p.get("MAX_MP")))
		hp_pct = clampi(int(round(float(p.get("current_hp")) / max_hp * 100.0)), 0, 100)
		mp_pct = clampi(int(round(float(p.get("current_mp")) / max_mp * 100.0)), 0, 100)
		var is_auto: bool = bool(p.get("auto_battle_enabled"))
		var is_med: bool = bool(p.get("is_meditating"))
		if is_med and is_auto:
			status_key = "LOCK_STATUS_AUTO_MED"
		elif is_med:
			status_key = "LOCK_STATUS_MED"
		elif is_auto:
			status_key = "LOCK_STATUS_AUTO"

	if is_instance_valid(_info_lbl):
		_info_lbl.text = "%s · %s  |  HP %d%% · MP %d%%" % [p_name, realm_str, hp_pct, mp_pct]
	if is_instance_valid(_status_lbl):
		if has_lt and loc_sl.has_method("set_text"):
			loc_sl.call("set_text", _status_lbl, status_key)
		else:
			_status_lbl.text = str(loc_sl.call("t", status_key)) if has_lt else "🛡 Đang đứng yên treo máy"

	var elapsed: int = maxi(0, int(Time.get_unix_time_from_system() - _lock_start_unix))
	var hh: int = int(floor(float(elapsed) / 3600.0))
	var mm: int = int(floor(float(elapsed % 3600) / 60.0))
	var ss: int = elapsed % 60
	var phase_txt: String = ""
	var wa := get_node_or_null("/root/WorldAtmosphere")
	if wa and wa.has_method("get_compact_hud_text"):
		var raw_ph: String = str(wa.call("get_compact_hud_text"))
		phase_txt = "  ·  " + (str(loc_sl.call("tx", raw_ph)) if (loc_sl and loc_sl.has_method("tx")) else raw_ph)
	if is_instance_valid(_time_lbl):
		var time_hms: String = "%02d:%02d:%02d" % [hh, mm, ss]
		if has_lt:
			_time_lbl.text = str(loc_sl.call("t", "LOCK_ELAPSED", [time_hms, phase_txt]))
		else:
			_time_lbl.text = "Đã treo: %s%s" % [time_hms, phase_txt]
