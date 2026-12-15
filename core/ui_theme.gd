class_name UITheme
extends RefCounted

# ==============================================================================
# HỆ THỐNG MỸ THUẬT GIAO DIỆN CỔ PHONG TU TIÊN — UITheme v2 (XIANXIA AAA)
# - Họa tiết góc ôm sát mép viền (không bao giờ đè/cắt chữ nội dung).
# - Cache StyleBoxFlat dùng lại (giảm rác bộ nhớ & tránh cấp phát theo frame).
# - Chuẩn kích thước chạm Mobile (>= 44px) & PC (>= 40px) cho nút chính & nút đóng.
# ==============================================================================

const BG_INK_DARK := Color(0.045, 0.075, 0.125, 0.94)
const BG_JADE_DEEP := Color(0.065, 0.115, 0.175, 0.95)
const BG_GLASS_INK := Color(0.055, 0.088, 0.145, 0.88)
const GOLD_BRIGHT := Color(0.97, 0.83, 0.42, 1.0)
const GOLD_ANTIQUE := Color(0.84, 0.65, 0.26, 0.96)
const GOLD_DIM := Color(0.68, 0.52, 0.22, 0.55)
const JADE_ACCENT := Color(0.32, 0.90, 0.78, 0.92)
const CRIMSON_PK := Color(0.96, 0.28, 0.26, 1.0)
const CRIMSON_CLOSE := Color(0.68, 0.15, 0.16, 0.96)
const HP_RED := Color(0.90, 0.20, 0.22, 0.98)
const MP_BLUE := Color(0.20, 0.62, 0.98, 0.98)
const EXP_GOLD := Color(0.95, 0.78, 0.20, 0.98)
const TEXT_PRIMARY := Color(0.95, 0.96, 0.99, 1.0)
const TEXT_SUBTLE := Color(0.74, 0.82, 0.92, 1.0)

static var _panel_style_cache: Dictionary = {}
static var _button_style_cache: Dictionary = {}
static var _round_style_cache: Dictionary = {}
static var _bar_style_cache: Dictionary = {}
static var _input_style_cache: Dictionary = {}
static var _empty_focus_style: StyleBoxEmpty = null

static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

static func min_touch_px() -> float:
	return 44.0 if is_mobile() else 40.0

static func close_button_size() -> Vector2:
	var s := min_touch_px()
	return Vector2(s, s)

static func fs(pc_sz: int, mob_sz: int = -1) -> int:
	if mob_sz <= 0:
		mob_sz = pc_sz + 2
	return mob_sz if is_mobile() else pc_sz

static func _get_empty_focus() -> StyleBoxEmpty:
	if _empty_focus_style == null:
		_empty_focus_style = StyleBoxEmpty.new()
	return _empty_focus_style

static func _col_key(c: Color) -> String:
	return "%d_%d_%d_%d" % [int(round(c.r * 255.0)), int(round(c.g * 255.0)), int(round(c.b * 255.0)), int(round(c.a * 255.0))]

# Lớp vẽ hoa văn cổ phong tinh gọn ôm sát đường viền ngoài — tuyệt đối không chèn vào vùng chữ
class XianxiaOrnamentOverlay extends Control:
	var line_color: Color = Color(0.98, 0.84, 0.44, 0.82)
	var sub_color: Color = Color(0.38, 0.88, 0.78, 0.34)
	var corner_len: float = 12.0
	var inset: float = 3.0
	var show_center_crest: bool = true

	func _init(p_col: Color = Color(0.98, 0.84, 0.44, 0.82), p_corner: float = 12.0, p_crest: bool = true) -> void:
		name = "XianxiaOrnamentOverlay"
		line_color = p_col
		corner_len = p_corner
		show_center_crest = p_crest
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		if size.x < 44.0 or size.y < 28.0:
			return
		var w: float = size.x
		var h: float = size.y
		var m: float = inset
		# Giữ chiều dài móc góc tinh gọn, không bao giờ lấn sâu vào vùng nội dung
		var cl: float = minf(minf(corner_len, 14.0), minf(w, h) * 0.18)

		# 1. Đường chỉ kim tuyến mảnh sát mép trong viền chính
		var inner_rect := Rect2(Vector2(m, m), Vector2(w - m * 2.0, h - m * 2.0))
		draw_rect(inner_rect, Color(line_color.r, line_color.g, line_color.b, 0.22), false, 1.0)

		# 2. Góc triện chữ L thanh thoát ôm sát 4 góc (không vẽ móc xoắn thụt vào trong đè chữ)
		var corners := [
			[Vector2(m, m), Vector2(1, 1)],
			[Vector2(w - m, m), Vector2(-1, 1)],
			[Vector2(m, h - m), Vector2(1, -1)],
			[Vector2(w - m, h - m), Vector2(-1, -1)]
		]
		for cd in corners:
			var o: Vector2 = cd[0]
			var d: Vector2 = cd[1]
			draw_line(o, o + Vector2(d.x * cl, 0.0), line_color, 1.8, true)
			draw_line(o, o + Vector2(0.0, d.y * cl), line_color, 1.8, true)
			draw_line(o + Vector2(d.x * 2.5, d.y * 2.5), o + Vector2(d.x * (cl * 0.55), d.y * 2.5), sub_color, 1.0, true)
			draw_line(o + Vector2(d.x * 2.5, d.y * 2.5), o + Vector2(d.x * 2.5, d.y * (cl * 0.55)), sub_color, 1.0, true)

		# 3. Ấn ngọc nhỏ đặt ngay trên trục viền đỉnh (chỉ hiện trên khung đủ rộng/cao)
		if show_center_crest and w >= 180.0 and h >= 56.0:
			var cx: float = w * 0.5
			var top_y: float = m
			var top_gem := PackedVector2Array([
				Vector2(cx, top_y - 2.4), Vector2(cx + 4.4, top_y),
				Vector2(cx, top_y + 2.4), Vector2(cx - 4.4, top_y)
			])
			draw_colored_polygon(top_gem, line_color)
			draw_line(Vector2(cx - 24.0, top_y), Vector2(cx - 6.5, top_y), Color(line_color.r, line_color.g, line_color.b, 0.78), 1.4)
			draw_line(Vector2(cx + 6.5, top_y), Vector2(cx + 24.0, top_y), Color(line_color.r, line_color.g, line_color.b, 0.78), 1.4)

static func make_xianxia_panel_style(border_col: Color = GOLD_BRIGHT, bg_col: Color = BG_INK_DARK, border_w: int = 3, corner_rad: int = 8, margin: int = 14) -> StyleBoxFlat:
	var pad_x: int = maxi(margin, 12) if margin >= 6 else margin
	var pad_y: int = maxi(margin, 10) if margin >= 8 else margin
	var key := "%s|%s|%d|%d|%d|%d" % [_col_key(border_col), _col_key(bg_col), border_w, corner_rad, pad_x, pad_y]
	if _panel_style_cache.has(key):
		return _panel_style_cache[key]
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(border_w)
	st.border_width_top = border_w + 1
	st.border_width_bottom = border_w + 1
	st.set_corner_radius_all(corner_rad)
	st.content_margin_left = pad_x
	st.content_margin_right = pad_x
	st.content_margin_top = pad_y
	st.content_margin_bottom = pad_y
	st.shadow_color = Color(border_col.r * 0.75, border_col.g * 0.65, border_col.b * 0.30, 0.22)
	st.shadow_size = 5
	st.anti_aliasing = true
	_panel_style_cache[key] = st
	return st

static func make_bar_style(bg_col: Color, border_col: Color, corner: int = 7, border_w: int = 2, pad_x: int = 8, pad_y: int = 4) -> StyleBoxFlat:
	var key := "%s|%s|%d|%d|%d|%d" % [_col_key(bg_col), _col_key(border_col), corner, border_w, pad_x, pad_y]
	if _bar_style_cache.has(key):
		return _bar_style_cache[key]
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(corner)
	st.content_margin_left = pad_x
	st.content_margin_right = pad_x
	st.content_margin_top = pad_y
	st.content_margin_bottom = pad_y
	st.shadow_color = Color(border_col.r * 0.75, border_col.g * 0.65, border_col.b * 0.30, 0.18)
	st.shadow_size = 3
	st.anti_aliasing = true
	_bar_style_cache[key] = st
	return st

static func make_round_style(diameter: int, bg_col: Color, border_col: Color, border_w: int = 2) -> StyleBoxFlat:
	var key := "%d|%s|%s|%d" % [diameter, _col_key(bg_col), _col_key(border_col), border_w]
	if _round_style_cache.has(key):
		return _round_style_cache[key]
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(maxi(1, border_w))
	st.set_corner_radius_all(int(float(diameter) * 0.5))
	st.shadow_color = Color(border_col.r * 0.80, border_col.g * 0.70, border_col.b * 0.32, 0.24)
	st.shadow_size = 4
	st.anti_aliasing = true
	_round_style_cache[key] = st
	return st

static func decorate_xianxia_panel(panel: Control, accent_col: Color = GOLD_BRIGHT, corner_len: float = 12.0, show_crest: bool = true) -> void:
	if not is_instance_valid(panel):
		return
	var existing := panel.get_node_or_null("XianxiaOrnamentOverlay") as XianxiaOrnamentOverlay
	if existing:
		existing.line_color = accent_col
		existing.corner_len = corner_len
		existing.show_center_crest = show_crest
		existing.queue_redraw()
		return
	var ov := XianxiaOrnamentOverlay.new(accent_col, corner_len, show_crest)
	panel.add_child(ov)

static func apply_gold_button(btn: Button, is_primary: bool = false, accent_col: Color = GOLD_BRIGHT) -> void:
	if not btn:
		return
	var key := "%s|%d" % [_col_key(accent_col), 1 if is_primary else 0]
	var styles: Dictionary
	if _button_style_cache.has(key):
		styles = _button_style_cache[key]
	else:
		var b_col := accent_col if is_primary else Color(accent_col.r * 0.92, accent_col.g * 0.86, accent_col.b * 0.68, 0.92)
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.12, 0.20, 0.31, 0.96) if is_primary else Color(0.075, 0.125, 0.205, 0.94)
		normal.border_color = b_col
		normal.border_width_left = 3 if is_primary else 2
		normal.border_width_right = 3 if is_primary else 2
		normal.border_width_top = 2
		normal.border_width_bottom = 2
		normal.set_corner_radius_all(7)
		normal.content_margin_left = 11
		normal.content_margin_right = 11
		normal.content_margin_top = 6
		normal.content_margin_bottom = 6
		normal.shadow_color = Color(b_col.r, b_col.g, b_col.b, 0.18)
		normal.shadow_size = 3
		normal.anti_aliasing = true

		var hover := normal.duplicate()
		hover.bg_color = Color(0.17, 0.28, 0.42, 1.0)
		hover.border_color = Color(1.0, 0.92, 0.54, 1.0)
		hover.set_border_width_all(2)
		hover.border_width_left = 3
		hover.border_width_right = 3

		var pressed := normal.duplicate()
		pressed.bg_color = Color(0.05, 0.085, 0.15, 1.0)

		var disabled_sb := normal.duplicate()
		disabled_sb.bg_color = Color(0.06, 0.08, 0.12, 0.65)
		disabled_sb.border_color = Color(0.35, 0.40, 0.48, 0.45)

		styles = {"normal": normal, "hover": hover, "pressed": pressed, "disabled": disabled_sb}
		_button_style_cache[key] = styles

	btn.add_theme_stylebox_override("normal", styles["normal"])
	btn.add_theme_stylebox_override("hover", styles["hover"])
	btn.add_theme_stylebox_override("pressed", styles["pressed"])
	btn.add_theme_stylebox_override("disabled", styles["disabled"])
	btn.add_theme_stylebox_override("focus", _get_empty_focus())

static func apply_close_button(btn: Button) -> void:
	if not btn:
		return
	var sz := close_button_size()
	btn.text = "✕"
	btn.custom_minimum_size = sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", fs(16, 18))
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.78))
	var key := "close_btn"
	var styles: Dictionary
	if _button_style_cache.has(key):
		styles = _button_style_cache[key]
	else:
		var normal := StyleBoxFlat.new()
		normal.bg_color = CRIMSON_CLOSE
		normal.border_color = GOLD_BRIGHT
		normal.set_border_width_all(2)
		normal.set_corner_radius_all(8)
		normal.set_content_margin_all(4)
		normal.anti_aliasing = true

		var hover := normal.duplicate()
		hover.bg_color = Color(0.84, 0.22, 0.22, 1.0)

		var pressed := normal.duplicate()
		pressed.bg_color = Color(0.48, 0.09, 0.10, 1.0)

		styles = {"normal": normal, "hover": hover, "pressed": pressed}
		_button_style_cache[key] = styles

	btn.add_theme_stylebox_override("normal", styles["normal"])
	btn.add_theme_stylebox_override("hover", styles["hover"])
	btn.add_theme_stylebox_override("pressed", styles["pressed"])
	btn.add_theme_stylebox_override("focus", _get_empty_focus())

static func apply_input_style(line_edit: LineEdit, accent_col: Color = GOLD_BRIGHT) -> void:
	if not line_edit:
		return
	var key := _col_key(accent_col)
	var styles: Dictionary
	if _input_style_cache.has(key):
		styles = _input_style_cache[key]
	else:
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.055, 0.088, 0.15, 0.96)
		normal.border_color = Color(accent_col.r * 0.78, accent_col.g * 0.72, accent_col.b * 0.56, 0.75)
		normal.set_border_width_all(1)
		normal.set_corner_radius_all(7)
		normal.content_margin_left = 12
		normal.content_margin_right = 12
		normal.content_margin_top = 8
		normal.content_margin_bottom = 8
		normal.anti_aliasing = true

		var focus := normal.duplicate()
		focus.bg_color = Color(0.075, 0.12, 0.20, 0.98)
		focus.border_color = accent_col
		focus.set_border_width_all(2)

		styles = {"normal": normal, "focus": focus}
		_input_style_cache[key] = styles

	line_edit.add_theme_stylebox_override("normal", styles["normal"])
	line_edit.add_theme_stylebox_override("focus", styles["focus"])
	line_edit.add_theme_color_override("font_color", TEXT_PRIMARY)
	line_edit.add_theme_color_override("font_placeholder_color", Color(0.56, 0.66, 0.80, 0.90))
	line_edit.add_theme_color_override("caret_color", GOLD_BRIGHT)

static func make_card_style(border_col: Color, border_w: int = 2) -> StyleBoxFlat:
	return make_xianxia_panel_style(border_col, Color(0.08, 0.13, 0.22, 0.93), border_w, 7, 10)

static func make_ancient_panel_style(border_width: int = 3, corner_rad: int = 9, margin: int = 14) -> StyleBoxFlat:
	return make_xianxia_panel_style(GOLD_BRIGHT, BG_INK_DARK, border_width, corner_rad, margin)

static func _stabilize_wrapped_labels(root: Node, win_w: float, depth: int = 0) -> void:
	if not is_instance_valid(root) or depth > 6:
		return
	var safe_w: float = clampf(win_w * 0.42, 160.0, 320.0)
	for ch in root.get_children():
		if ch is ScrollContainer:
			continue
		if ch is Label:
			var lbl := ch as Label
			if lbl.autowrap_mode != TextServer.AUTOWRAP_OFF and lbl.custom_minimum_size.x < 120.0:
				lbl.custom_minimum_size.x = safe_w
		if ch is Control:
			_stabilize_wrapped_labels(ch, win_w, depth + 1)

static func _enforce_window_bounds(panel: Control, target: Vector2) -> void:
	if not is_instance_valid(panel):
		return
	panel.set_anchors_preset(Control.PRESET_CENTER, false)
	panel.custom_minimum_size = target
	panel.offset_left = -target.x * 0.5
	panel.offset_top = -target.y * 0.5
	panel.offset_right = target.x * 0.5
	panel.offset_bottom = target.y * 0.5
	panel.size = target

static func _enforce_window_bounds_by_id(panel_id: int, target: Vector2) -> void:
	var obj: Object = instance_from_id(panel_id)
	if is_instance_valid(obj) and obj is Control:
		_enforce_window_bounds(obj as Control, target)

static func fit_centered_window(panel: Control, desired_size: Vector2, max_w_ratio: float = 0.92, max_h_ratio: float = 0.88) -> Vector2:
	if not is_instance_valid(panel):
		return desired_size
	var target := desired_size
	var vp := panel.get_viewport()
	if vp:
		var vp_sz: Vector2 = vp.get_visible_rect().size
		if vp_sz.x >= 320.0 and vp_sz.y >= 240.0:
			target.x = minf(desired_size.x, floorf(vp_sz.x * max_w_ratio))
			target.y = minf(desired_size.y, floorf(vp_sz.y * max_h_ratio))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.clip_contents = true
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_stabilize_wrapped_labels(panel, target.x)
	_enforce_window_bounds(panel, target)
	_enforce_window_bounds_by_id.call_deferred(panel.get_instance_id(), target)
	return target

static func attach_responsive_window(panel: Control, desired_size: Vector2, max_w_ratio: float = 0.92, max_h_ratio: float = 0.88) -> void:
	if not is_instance_valid(panel):
		return
	panel.set_meta("_ui_desired_size", desired_size)
	panel.set_meta("_ui_max_w_ratio", max_w_ratio)
	panel.set_meta("_ui_max_h_ratio", max_h_ratio)
	fit_centered_window(panel, desired_size, max_w_ratio, max_h_ratio)
	if panel.has_meta("_ui_resp_bound"):
		return
	panel.set_meta("_ui_resp_bound", true)
	var refit := func():
		if not is_instance_valid(panel):
			return
		var ds: Vector2 = panel.get_meta("_ui_desired_size", desired_size)
		var wr: float = float(panel.get_meta("_ui_max_w_ratio", max_w_ratio))
		var hr: float = float(panel.get_meta("_ui_max_h_ratio", max_h_ratio))
		fit_centered_window(panel, ds, wr, hr)
	var vp := panel.get_viewport()
	if vp and not vp.size_changed.is_connected(refit):
		vp.size_changed.connect(refit)
	if not panel.visibility_changed.is_connected(refit):
		panel.visibility_changed.connect(refit)

static func ensure_modal_backdrop(layer_owner: Node, panel: Control, on_outside_click: Callable = Callable()) -> ColorRect:
	if not is_instance_valid(layer_owner) or not is_instance_valid(panel):
		return null
	var existing := layer_owner.get_node_or_null("ModalBackdropBlocker") as ColorRect
	if existing:
		existing.visible = panel.visible
		return existing
	var bg := ColorRect.new()
	bg.name = "ModalBackdropBlocker"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.015, 0.025, 0.055, 0.54)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.visible = panel.visible
	if on_outside_click.is_valid():
		bg.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				on_outside_click.call()
		)
	layer_owner.add_child(bg)
	var p_idx: int = panel.get_index()
	if p_idx >= 0:
		layer_owner.move_child(bg, p_idx)
	panel.visibility_changed.connect(func():
		if is_instance_valid(bg) and is_instance_valid(panel):
			bg.visible = panel.visible
	)
	return bg

static func apply_ancient_window(panel: Control, min_size: Vector2 = Vector2(720, 500)) -> void:
	if not is_instance_valid(panel):
		return
	panel.clip_contents = true
	attach_responsive_window(panel, min_size, 0.92, 0.88)
	panel.add_theme_stylebox_override("panel", make_ancient_panel_style(3, 10, 16))
	decorate_xianxia_panel(panel, GOLD_BRIGHT, 14.0, true)
