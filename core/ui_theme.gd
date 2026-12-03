class_name UITheme
extends RefCounted

# ==============================================================================
# HỆ THỐNG MỸ THUẬT GIAO DIỆN CỔ PHONG TU TIÊN (XIANXIA ORNATE UI THEME)
# Viền kép rộng ánh kim - ngọc bích, đổ bóng linh quang và hoa văn hồi văn 4 góc.
# ==============================================================================

const BG_INK_DARK := Color(0.045, 0.075, 0.125, 0.94)
const BG_JADE_DEEP := Color(0.065, 0.115, 0.175, 0.95)
const GOLD_BRIGHT := Color(0.97, 0.83, 0.42, 1.0)
const GOLD_ANTIQUE := Color(0.84, 0.65, 0.26, 0.96)
const GOLD_DIM := Color(0.68, 0.52, 0.22, 0.55)
const JADE_ACCENT := Color(0.32, 0.90, 0.78, 0.90)

# Lớp vẽ hoa văn hồi văn cổ phong 4 góc + đường chỉ kim tuyến nội khung + hoa thị trung tâm
class XianxiaOrnamentOverlay extends Control:
	var line_color: Color = Color(0.98, 0.84, 0.44, 0.85)
	var sub_color: Color = Color(0.38, 0.88, 0.78, 0.38)
	var corner_len: float = 15.0
	var inset: float = 5.0
	var show_center_crest: bool = true

	func _init(p_col: Color = Color(0.98, 0.84, 0.44, 0.85), p_corner: float = 15.0, p_crest: bool = true) -> void:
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
		if size.x < 36.0 or size.y < 24.0:
			return
		var w: float = size.x
		var h: float = size.y
		var m: float = inset
		var cl: float = minf(corner_len, minf(w, h) * 0.28)

		# 1. Đường chỉ kim tuyến mảnh chạy sát bên trong viền chính (tạo hiệu ứng viền kép cổ phong)
		var inner_rect := Rect2(Vector2(m, m), Vector2(w - m * 2.0, h - m * 2.0))
		draw_rect(inner_rect, Color(line_color.r, line_color.g, line_color.b, 0.28), false, 1.0)

		# 2. Hoa văn Hồi Văn (Chữ Vạn / Góc Triện Cổ) ở 4 góc
		var corners := [
			[Vector2(m, m), Vector2(1, 1)],
			[Vector2(w - m, m), Vector2(-1, 1)],
			[Vector2(m, h - m), Vector2(1, -1)],
			[Vector2(w - m, h - m), Vector2(-1, -1)]
		]
		var s_step: float = maxf(3.5, cl * 0.34)
		for cd in corners:
			var o: Vector2 = cd[0]
			var d: Vector2 = cd[1]
			# Cánh ngoài đậm
			draw_line(o, o + Vector2(d.x * cl, 0), line_color, 1.8)
			draw_line(o, o + Vector2(0, d.y * cl), line_color, 1.8)
			# Móc xoắn hồi văn bên trong (spiral motif)
			var p1 := o + Vector2(d.x * cl, d.y * s_step)
			var p2 := o + Vector2(d.x * s_step, d.y * cl)
			draw_line(o + Vector2(d.x * cl, 0), p1, line_color, 1.3)
			draw_line(p1, o + Vector2(d.x * s_step, d.y * s_step), sub_color, 1.2)
			draw_line(o + Vector2(0, d.y * cl), p2, line_color, 1.3)
			draw_line(p2, o + Vector2(d.x * s_step, d.y * s_step), sub_color, 1.2)
			# Chấm ngọc góc
			var gem := PackedVector2Array([
				o + Vector2(d.x * 3.2, d.y * 1.2),
				o + Vector2(d.x * 5.2, d.y * 3.2),
				o + Vector2(d.x * 3.2, d.y * 5.2),
				o + Vector2(d.x * 1.2, d.y * 3.2)
			])
			draw_colored_polygon(gem, line_color)

		# 3. Hoa thị / Ấn ký Tu Tiên chính giữa cạnh trên & cạnh dưới
		if show_center_crest and w >= 120.0:
			var cx: float = w * 0.5
			var top_y: float = m
			var bot_y: float = h - m
			var top_gem := PackedVector2Array([
				Vector2(cx, top_y - 3.2), Vector2(cx + 5.0, top_y),
				Vector2(cx, top_y + 3.2), Vector2(cx - 5.0, top_y)
			])
			draw_colored_polygon(top_gem, line_color)
			draw_line(Vector2(cx - 26.0, top_y), Vector2(cx - 7.0, top_y), line_color, 1.6)
			draw_line(Vector2(cx + 7.0, top_y), Vector2(cx + 26.0, top_y), line_color, 1.6)

			if h >= 54.0:
				var bot_gem := PackedVector2Array([
					Vector2(cx, bot_y - 2.6), Vector2(cx + 4.0, bot_y),
					Vector2(cx, bot_y + 2.6), Vector2(cx - 4.0, bot_y)
				])
				draw_colored_polygon(bot_gem, Color(line_color.r, line_color.g, line_color.b, 0.72))

static func make_xianxia_panel_style(border_col: Color = GOLD_BRIGHT, bg_col: Color = BG_INK_DARK, border_w: int = 3, corner_rad: int = 8, margin: int = 10) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(border_w)
	st.border_width_top = border_w + 1
	st.border_width_bottom = border_w + 1
	st.set_corner_radius_all(corner_rad)
	st.set_content_margin_all(margin)
	st.shadow_color = Color(border_col.r * 0.85, border_col.g * 0.75, border_col.b * 0.35, 0.24)
	st.shadow_size = 5
	st.anti_aliasing = true
	return st

static func decorate_xianxia_panel(panel: Control, accent_col: Color = GOLD_BRIGHT, corner_len: float = 14.0, show_crest: bool = true) -> void:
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
	var b_col := accent_col if is_primary else Color(accent_col.r * 0.92, accent_col.g * 0.86, accent_col.b * 0.68, 0.92)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.11, 0.18, 0.28, 0.96) if is_primary else Color(0.07, 0.12, 0.20, 0.93)
	normal.border_color = b_col
	normal.border_width_left = 3 if is_primary else 2
	normal.border_width_right = 3 if is_primary else 2
	normal.border_width_top = 2
	normal.border_width_bottom = 2
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 9
	normal.content_margin_right = 9
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	normal.shadow_color = Color(b_col.r, b_col.g, b_col.b, 0.18)
	normal.shadow_size = 3

	var hover := normal.duplicate()
	hover.bg_color = Color(0.16, 0.26, 0.39, 1.0)
	hover.border_color = Color(1.0, 0.92, 0.52, 1.0)
	hover.set_border_width_all(2)
	hover.border_width_left = 3
	hover.border_width_right = 3

	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.05, 0.08, 0.14, 1.0)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", normal)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

static func make_card_style(border_col: Color, border_w: int = 2) -> StyleBoxFlat:
	return make_xianxia_panel_style(border_col, Color(0.08, 0.13, 0.22, 0.93), border_w, 6, 8)

static func make_ancient_panel_style(border_width: int = 3, corner_rad: int = 9, margin: int = 14) -> StyleBoxFlat:
	return make_xianxia_panel_style(GOLD_BRIGHT, BG_INK_DARK, border_width, corner_rad, margin)

static func apply_ancient_window(panel: Panel, min_size: Vector2 = Vector2(720, 500)) -> void:
	if not panel:
		return
	panel.custom_minimum_size = min_size
	panel.size = min_size
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -min_size.x * 0.5
	panel.offset_top = -min_size.y * 0.5
	panel.offset_right = min_size.x * 0.5
	panel.offset_bottom = min_size.y * 0.5
	panel.add_theme_stylebox_override("panel", make_ancient_panel_style(4, 10, 16))
	decorate_xianxia_panel(panel, GOLD_BRIGHT, 18.0, true)
