class_name UITheme
extends RefCounted

# ==============================================================================
# HỆ THỐNG MỸ THUẬT GIAO DIỆN CỔ PHONG TU TIÊN — UITheme v3 (XIANXIA AAA)
# - Tông chủ đạo: Huyền Mặc Đêm – Viền Lưu Kim – Nhấn Bích Ngọc.
# - Chiều sâu đa lớp: bóng đổ mềm tách nền 3D, ánh sáng hội tụ nội vi, viền kép.
# - Hoa văn cổ phong vector thuần 2D (Hồi Văn góc, Kim Liên Ấn đỉnh/đáy,
#   chốt ngọc 4 cạnh) — 0 texture VRAM thừa, 0 tụt FPS trên Mobile.
# - Động cơ căn khung chống tràn (deferred label stabilization + viewport clamp).
# ==============================================================================

const BG_INK_DARK := Color(0.038, 0.062, 0.108, 0.96)
const BG_JADE_DEEP := Color(0.055, 0.102, 0.162, 0.96)
const BG_GLASS_INK := Color(0.045, 0.075, 0.128, 0.90)
const BG_CARD_DEEP := Color(0.062, 0.104, 0.178, 0.95)
const GOLD_BRIGHT := Color(0.98, 0.84, 0.44, 1.0)
const GOLD_ANTIQUE := Color(0.84, 0.65, 0.27, 0.96)
const GOLD_DIM := Color(0.68, 0.52, 0.22, 0.55)
const JADE_ACCENT := Color(0.30, 0.90, 0.78, 0.94)
const JADE_SOFT := Color(0.24, 0.74, 0.66, 0.45)
const CRIMSON_PK := Color(0.96, 0.28, 0.26, 1.0)
const CRIMSON_CLOSE := Color(0.62, 0.12, 0.14, 0.97)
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
static var _scroll_theme_cache: Theme = null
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

# ==============================================================================
# LỚP VẼ HOA VĂN CỔ PHONG TU TIÊN v3 (Hồi Văn góc · Khung Kép · Kim Liên Ấn)
# Vẽ hoàn toàn bằng vector 2D sắc nét, ôm sát viền ngoài — tuyệt đối không che chữ
# ==============================================================================
class XianxiaOrnamentOverlay extends Control:
	var line_color: Color = Color(0.98, 0.84, 0.44, 0.88)
	var sub_color: Color = Color(0.30, 0.90, 0.78, 0.42)
	var corner_len: float = 14.0
	var inset: float = 3.0
	var show_center_crest: bool = true

	func _init(p_col: Color = Color(0.98, 0.84, 0.44, 0.88), p_corner: float = 14.0, p_crest: bool = true) -> void:
		name = "XianxiaOrnamentOverlay"
		line_color = p_col
		corner_len = p_corner
		show_center_crest = p_crest
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 2
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		if size.x < 42.0 or size.y < 26.0:
			return
		# Mở rộng vùng vẽ khớp đúng khung ngoài của PanelContainer (bù trừ content_margin)
		# để hoa văn Hồi Văn & Kim Liên Ấn ôm sát viền ngoài, tuyệt đối không chạm chữ/nút [X]
		var ox: float = 0.0
		var oy: float = 0.0
		var w: float = size.x
		var h: float = size.y
		var parent_ctrl := get_parent() as Control
		if parent_ctrl is PanelContainer:
			var sb := parent_ctrl.get_theme_stylebox("panel")
			if sb != null:
				var ml: float = maxf(0.0, sb.content_margin_left)
				var mr: float = maxf(0.0, sb.content_margin_right)
				var mt: float = maxf(0.0, sb.content_margin_top)
				var mb: float = maxf(0.0, sb.content_margin_bottom)
				ox = -ml
				oy = -mt
				w = size.x + ml + mr
				h = size.y + mt + mb

		var m: float = inset + 2.0
		var x0: float = ox + m
		var y0: float = oy + m
		var x1: float = ox + w - m
		var y1: float = oy + h - m
		var rw: float = x1 - x0
		var rh: float = y1 - y0
		if rw < 36.0 or rh < 22.0:
			return
		var cl: float = minf(minf(corner_len, 18.0), minf(rw, rh) * 0.16)

		# 1. Ánh sáng nội vi đa lớp (hội tụ nhẹ phía trên + viền chìm phía dưới tạo chiều sâu sơn mài)
		if rh >= 64.0 and rw >= 120.0:
			var glow_h: float = minf(34.0, rh * 0.18)
			draw_rect(Rect2(Vector2(x0 + 1.0, y0 + 1.0), Vector2(rw - 2.0, glow_h)),
				Color(line_color.r, line_color.g, line_color.b, 0.055), true)
			draw_line(Vector2(x0 + 12.0, y0 + 1.5), Vector2(x1 - 12.0, y0 + 1.5),
				Color(1.0, 0.96, 0.80, 0.28), 1.0, true)
			var bot_h: float = minf(22.0, rh * 0.12)
			draw_rect(Rect2(Vector2(x0 + 1.0, y1 - bot_h - 1.0), Vector2(rw - 2.0, bot_h)),
				Color(0.0, 0.01, 0.03, 0.16), true)

		# 2. Khung viền kép Cổ Phong (đường chỉ Lưu Kim ngoài + chỉ Bích Ngọc mảnh bên trong)
		draw_rect(Rect2(Vector2(x0, y0), Vector2(rw, rh)), Color(line_color.r, line_color.g, line_color.b, 0.38), false, 1.1)
		if rw >= 140.0 and rh >= 72.0:
			draw_rect(Rect2(Vector2(x0 + 3.5, y0 + 3.5), Vector2(rw - 7.0, rh - 7.0)), Color(sub_color.r, sub_color.g, sub_color.b, 0.20), false, 1.0)

		# 3. Hoa văn Hồi Văn / Vân Văn chạm khắc ở 4 góc + hạt ngọc bội
		var corners := [
			[Vector2(x0, y0), Vector2(1.0, 1.0)],
			[Vector2(x1, y0), Vector2(-1.0, 1.0)],
			[Vector2(x0, y1), Vector2(1.0, -1.0)],
			[Vector2(x1, y1), Vector2(-1.0, -1.0)]
		]
		var step: float = clampf(cl * 0.34, 3.0, 5.5)
		for cd in corners:
			var o: Vector2 = cd[0]
			var d: Vector2 = cd[1]
			draw_line(o, o + Vector2(d.x * cl, 0.0), line_color, 2.0, true)
			draw_line(o, o + Vector2(0.0, d.y * cl), line_color, 2.0, true)
			if cl >= 10.0:
				var p_h1 := o + Vector2(d.x * cl, 0.0)
				var p_h2 := p_h1 + Vector2(0.0, d.y * step)
				var p_h3 := p_h2 - Vector2(d.x * (step * 0.72), 0.0)
				draw_polyline(PackedVector2Array([p_h1, p_h2, p_h3]), Color(line_color.r, line_color.g, line_color.b, 0.80), 1.3, true)

				var p_v1 := o + Vector2(0.0, d.y * cl)
				var p_v2 := p_v1 + Vector2(d.x * step, 0.0)
				var p_v3 := p_v2 - Vector2(0.0, d.y * (step * 0.72))
				draw_polyline(PackedVector2Array([p_v1, p_v2, p_v3]), Color(line_color.r, line_color.g, line_color.b, 0.80), 1.3, true)

				var in_o := o + Vector2(d.x * 3.5, d.y * 3.5)
				draw_line(in_o, in_o + Vector2(d.x * (cl * 0.50), 0.0), sub_color, 1.1, true)
				draw_line(in_o, in_o + Vector2(0.0, d.y * (cl * 0.50)), sub_color, 1.1, true)
				var dot_poly := PackedVector2Array([
					in_o + Vector2(0.0, -2.0), in_o + Vector2(2.0, 0.0),
					in_o + Vector2(0.0, 2.0), in_o + Vector2(-2.0, 0.0)
				])
				draw_colored_polygon(dot_poly, Color(sub_color.r, sub_color.g, sub_color.b, 0.88))
			else:
				var in_o2 := o + Vector2(d.x * 2.5, d.y * 2.5)
				draw_line(in_o2, in_o2 + Vector2(d.x * (cl * 0.55), 0.0), sub_color, 1.0, true)
				draw_line(in_o2, in_o2 + Vector2(0.0, d.y * (cl * 0.55)), sub_color, 1.0, true)

		# 4. Kim Liên Ấn đỉnh & đáy + chốt ngọc hai bên
		if show_center_crest and rw >= 200.0 and rh >= 64.0:
			var cx: float = ox + w * 0.5
			var wing: float = minf(56.0, rw * 0.14)
			var top_y: float = y0
			draw_line(Vector2(cx - wing, top_y), Vector2(cx - 9.0, top_y), Color(line_color.r, line_color.g, line_color.b, 0.86), 1.6, true)
			draw_line(Vector2(cx + 9.0, top_y), Vector2(cx + wing, top_y), Color(line_color.r, line_color.g, line_color.b, 0.86), 1.6, true)
			draw_line(Vector2(cx - wing * 0.72, top_y + 3.2), Vector2(cx - 11.0, top_y + 3.2), Color(sub_color.r, sub_color.g, sub_color.b, 0.58), 1.0, true)
			draw_line(Vector2(cx + 11.0, top_y + 3.2), Vector2(cx + wing * 0.72, top_y + 3.2), Color(sub_color.r, sub_color.g, sub_color.b, 0.58), 1.0, true)
			var outer_gem := PackedVector2Array([
				Vector2(cx, top_y - 3.2), Vector2(cx + 6.5, top_y),
				Vector2(cx, top_y + 3.8), Vector2(cx - 6.5, top_y)
			])
			draw_colored_polygon(outer_gem, line_color)
			var inner_gem := PackedVector2Array([
				Vector2(cx, top_y - 1.5), Vector2(cx + 3.0, top_y),
				Vector2(cx, top_y + 1.8), Vector2(cx - 3.0, top_y)
			])
			draw_colored_polygon(inner_gem, Color(0.50, 0.98, 0.90, 0.96))
			draw_circle(Vector2(cx - wing - 4.0, top_y), 1.8, line_color)
			draw_circle(Vector2(cx + wing + 4.0, top_y), 1.8, line_color)

			if rh >= 140.0:
				var bot_y: float = y1
				var bwing: float = minf(38.0, rw * 0.10)
				draw_line(Vector2(cx - bwing, bot_y), Vector2(cx - 6.0, bot_y), Color(line_color.r, line_color.g, line_color.b, 0.68), 1.3, true)
				draw_line(Vector2(cx + 6.0, bot_y), Vector2(cx + bwing, bot_y), Color(line_color.r, line_color.g, line_color.b, 0.68), 1.3, true)
				var bot_gem := PackedVector2Array([
					Vector2(cx, bot_y - 2.6), Vector2(cx + 4.8, bot_y),
					Vector2(cx, bot_y + 2.6), Vector2(cx - 4.8, bot_y)
				])
				draw_colored_polygon(bot_gem, Color(line_color.r, line_color.g, line_color.b, 0.88))

			if rh >= 220.0:
				var cy: float = oy + h * 0.5
				for sx in [x0, x1]:
					var side_gem := PackedVector2Array([
						Vector2(sx, cy - 5.0), Vector2(sx + 2.4, cy),
						Vector2(sx, cy + 5.0), Vector2(sx - 2.4, cy)
					])
					draw_colored_polygon(side_gem, Color(line_color.r, line_color.g, line_color.b, 0.80))
					draw_line(Vector2(sx, cy - 18.0), Vector2(sx, cy - 7.0), Color(sub_color.r, sub_color.g, sub_color.b, 0.50), 1.1, true)
					draw_line(Vector2(sx, cy + 7.0), Vector2(sx, cy + 18.0), Color(sub_color.r, sub_color.g, sub_color.b, 0.50), 1.1, true)

# Đường phân cách chạm khắc Lưu Kim – Bích Ngọc dưới thanh tiêu đề
class XianxiaDivider extends Control:
	var accent_color: Color = Color(0.98, 0.84, 0.44, 0.86)
	var jade_color: Color = Color(0.30, 0.90, 0.78, 0.85)

	func _init(p_col: Color = Color(0.98, 0.84, 0.44, 0.86)) -> void:
		name = "XianxiaHeaderDivider"
		accent_color = p_col
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 10)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var cy: float = size.y * 0.5
		if w < 40.0:
			return
		var cx: float = w * 0.5
		# Vẽ 3 đoạn nhạt dần sang hai mép tạo hiệu ứng tia kim tuyến cổ phong
		draw_line(Vector2(4.0, cy), Vector2(w * 0.22, cy), Color(accent_color.r, accent_color.g, accent_color.b, 0.22), 1.0, true)
		draw_line(Vector2(w * 0.22, cy), Vector2(cx - 10.0, cy), Color(accent_color.r, accent_color.g, accent_color.b, 0.72), 1.4, true)
		draw_line(Vector2(cx + 10.0, cy), Vector2(w * 0.78, cy), Color(accent_color.r, accent_color.g, accent_color.b, 0.72), 1.4, true)
		draw_line(Vector2(w * 0.78, cy), Vector2(w - 4.0, cy), Color(accent_color.r, accent_color.g, accent_color.b, 0.22), 1.0, true)
		# Thoi Kim Ngọc trung tâm
		var gem := PackedVector2Array([
			Vector2(cx, cy - 3.6), Vector2(cx + 5.8, cy),
			Vector2(cx, cy + 3.6), Vector2(cx - 5.8, cy)
		])
		draw_colored_polygon(gem, accent_color)
		var core := PackedVector2Array([
			Vector2(cx, cy - 1.6), Vector2(cx + 2.6, cy),
			Vector2(cx, cy + 1.6), Vector2(cx - 2.6, cy)
		])
		draw_colored_polygon(core, jade_color)

static func make_header_divider(accent_col: Color = GOLD_BRIGHT) -> Control:
	return XianxiaDivider.new(accent_col)

static func make_xianxia_panel_style(border_col: Color = GOLD_BRIGHT, bg_col: Color = BG_INK_DARK, border_w: int = 3, corner_rad: int = 8, margin: int = 14) -> StyleBoxFlat:
	var pad_x: int = maxi(margin, 12) if margin >= 6 else margin
	var pad_y: int = maxi(margin, 10) if margin >= 8 else margin
	var key := "v3|%s|%s|%d|%d|%d|%d" % [_col_key(border_col), _col_key(bg_col), border_w, corner_rad, pad_x, pad_y]
	if _panel_style_cache.has(key):
		return _panel_style_cache[key]
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(border_w)
	st.border_width_top = border_w + 1
	st.border_width_bottom = border_w + 1
	st.border_blend = true
	st.set_corner_radius_all(corner_rad)
	st.content_margin_left = pad_x
	st.content_margin_right = pad_x
	st.content_margin_top = pad_y
	st.content_margin_bottom = pad_y
	# Đổ bóng mực sâu tạo chiều sâu nổi khối tách khỏi cảnh 3D
	st.shadow_color = Color(0.0, 0.008, 0.025, 0.68 if border_w >= 3 else 0.48)
	st.shadow_size = 15 if border_w >= 3 else 7
	st.shadow_offset = Vector2(0, 5 if border_w >= 3 else 2)
	st.anti_aliasing = true
	_panel_style_cache[key] = st
	return st

static func make_bar_style(bg_col: Color, border_col: Color, corner: int = 7, border_w: int = 2, pad_x: int = 8, pad_y: int = 4) -> StyleBoxFlat:
	var key := "v3|%s|%s|%d|%d|%d|%d" % [_col_key(bg_col), _col_key(border_col), corner, border_w, pad_x, pad_y]
	if _bar_style_cache.has(key):
		return _bar_style_cache[key]
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(border_w)
	st.border_blend = true
	st.set_corner_radius_all(corner)
	st.content_margin_left = pad_x
	st.content_margin_right = pad_x
	st.content_margin_top = pad_y
	st.content_margin_bottom = pad_y
	st.shadow_color = Color(0.0, 0.01, 0.03, 0.42)
	st.shadow_size = 4
	st.shadow_offset = Vector2(0, 2)
	st.anti_aliasing = true
	_bar_style_cache[key] = st
	return st

static func make_round_style(diameter: int, bg_col: Color, border_col: Color, border_w: int = 2) -> StyleBoxFlat:
	var key := "v3|%d|%s|%s|%d" % [diameter, _col_key(bg_col), _col_key(border_col), border_w]
	if _round_style_cache.has(key):
		return _round_style_cache[key]
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(maxi(1, border_w))
	st.border_blend = true
	st.set_corner_radius_all(int(float(diameter) * 0.5))
	st.shadow_color = Color(0.0, 0.01, 0.03, 0.52)
	st.shadow_size = 6
	st.shadow_offset = Vector2(0, 2)
	st.anti_aliasing = true
	_round_style_cache[key] = st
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
	var key := "v3|%s|%d" % [_col_key(accent_col), 1 if is_primary else 0]
	var styles: Dictionary
	if _button_style_cache.has(key):
		styles = _button_style_cache[key]
	else:
		var b_col := accent_col if is_primary else Color(accent_col.r * 0.88, accent_col.g * 0.80, accent_col.b * 0.58, 0.90)
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.115, 0.215, 0.345, 0.98) if is_primary else Color(0.068, 0.118, 0.195, 0.95)
		normal.border_color = b_col
		normal.border_width_left = 3 if is_primary else 2
		normal.border_width_right = 3 if is_primary else 2
		normal.border_width_top = 2
		normal.border_width_bottom = 3 if is_primary else 2
		normal.border_blend = true
		normal.set_corner_radius_all(8)
		normal.content_margin_left = 12
		normal.content_margin_right = 12
		normal.content_margin_top = 6
		normal.content_margin_bottom = 6
		normal.shadow_color = Color(0.0, 0.01, 0.03, 0.52 if is_primary else 0.36)
		normal.shadow_size = 5 if is_primary else 3
		normal.shadow_offset = Vector2(0, 2)
		normal.anti_aliasing = true

		var hover := normal.duplicate()
		hover.bg_color = Color(0.165, 0.295, 0.455, 1.0) if is_primary else Color(0.105, 0.185, 0.295, 0.99)
		hover.border_color = Color(1.0, 0.93, 0.58, 1.0)
		hover.shadow_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.30)
		hover.shadow_size = 6
		hover.shadow_offset = Vector2(0, 2)

		var pressed := normal.duplicate()
		pressed.bg_color = Color(0.045, 0.078, 0.138, 1.0)
		pressed.border_color = Color(accent_col.r * 0.85, accent_col.g * 0.78, accent_col.b * 0.55, 0.95)
		pressed.shadow_size = 1
		pressed.shadow_offset = Vector2(0, 1)

		var disabled_sb := normal.duplicate()
		disabled_sb.bg_color = Color(0.055, 0.075, 0.115, 0.65)
		disabled_sb.border_color = Color(0.35, 0.40, 0.48, 0.42)
		disabled_sb.shadow_size = 0

		styles = {"normal": normal, "hover": hover, "pressed": pressed, "disabled": disabled_sb}
		_button_style_cache[key] = styles

	btn.add_theme_stylebox_override("normal", styles["normal"])
	btn.add_theme_stylebox_override("hover", styles["hover"])
	btn.add_theme_stylebox_override("pressed", styles["pressed"])
	btn.add_theme_stylebox_override("disabled", styles["disabled"])
	btn.add_theme_stylebox_override("focus", _get_empty_focus())
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var ml_ui := Engine.get_main_loop()
	if ml_ui is SceneTree:
		var loc_n := (ml_ui as SceneTree).root.get_node_or_null("Loc")
		if loc_n and loc_n.has_method("get_multilingual_font"):
			var mf: Font = loc_n.call("get_multilingual_font") as Font
			if mf != null and not btn.has_theme_font_override("font"):
				btn.add_theme_font_override("font", mf)

static func apply_close_button(btn: Button) -> void:
	if not btn:
		return
	var sz := close_button_size()
	btn.text = "✕"
	btn.custom_minimum_size = sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", fs(16, 18))
	btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.72))
	var key := "v3_close_btn"
	var styles: Dictionary
	if _button_style_cache.has(key):
		styles = _button_style_cache[key]
	else:
		var normal := StyleBoxFlat.new()
		normal.bg_color = CRIMSON_CLOSE
		normal.border_color = GOLD_BRIGHT
		normal.set_border_width_all(2)
		normal.border_width_bottom = 3
		normal.border_blend = true
		normal.set_corner_radius_all(8)
		normal.set_content_margin_all(4)
		normal.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
		normal.shadow_size = 4
		normal.shadow_offset = Vector2(0, 2)
		normal.anti_aliasing = true

		var hover := normal.duplicate()
		hover.bg_color = Color(0.84, 0.20, 0.22, 1.0)
		hover.border_color = Color(1.0, 0.93, 0.62, 1.0)
		hover.shadow_color = Color(0.95, 0.30, 0.25, 0.35)
		hover.shadow_size = 6

		var pressed := normal.duplicate()
		pressed.bg_color = Color(0.42, 0.08, 0.10, 1.0)
		pressed.shadow_size = 1
		pressed.shadow_offset = Vector2(0, 1)

		styles = {"normal": normal, "hover": hover, "pressed": pressed}
		_button_style_cache[key] = styles

	btn.add_theme_stylebox_override("normal", styles["normal"])
	btn.add_theme_stylebox_override("hover", styles["hover"])
	btn.add_theme_stylebox_override("pressed", styles["pressed"])
	btn.add_theme_stylebox_override("focus", _get_empty_focus())

static func apply_input_style(line_edit: LineEdit, accent_col: Color = GOLD_BRIGHT) -> void:
	if not line_edit:
		return
	var key := "v3|" + _col_key(accent_col)
	var styles: Dictionary
	if _input_style_cache.has(key):
		styles = _input_style_cache[key]
	else:
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.032, 0.056, 0.102, 0.97)
		normal.border_color = Color(accent_col.r * 0.72, accent_col.g * 0.66, accent_col.b * 0.48, 0.78)
		normal.set_border_width_all(1)
		normal.border_width_top = 2
		normal.set_corner_radius_all(7)
		normal.content_margin_left = 12
		normal.content_margin_right = 12
		normal.content_margin_top = 8
		normal.content_margin_bottom = 8
		normal.anti_aliasing = true

		var focus := normal.duplicate()
		focus.bg_color = Color(0.055, 0.095, 0.168, 0.99)
		focus.border_color = accent_col
		focus.set_border_width_all(2)
		focus.shadow_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.25)
		focus.shadow_size = 4

		styles = {"normal": normal, "focus": focus}
		_input_style_cache[key] = styles

	line_edit.add_theme_stylebox_override("normal", styles["normal"])
	line_edit.add_theme_stylebox_override("focus", styles["focus"])
	line_edit.add_theme_color_override("font_color", TEXT_PRIMARY)
	line_edit.add_theme_color_override("font_placeholder_color", Color(0.56, 0.66, 0.80, 0.88))
	line_edit.add_theme_color_override("caret_color", GOLD_BRIGHT)

static func make_card_style(border_col: Color, border_w: int = 2) -> StyleBoxFlat:
	var key := "v3_card|%s|%d" % [_col_key(border_col), border_w]
	if _panel_style_cache.has(key):
		return _panel_style_cache[key]
	var st := StyleBoxFlat.new()
	st.bg_color = BG_CARD_DEEP
	st.border_color = border_col
	st.set_border_width_all(border_w)
	st.border_width_top = border_w + 1
	st.border_blend = true
	st.set_corner_radius_all(8)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 9
	st.content_margin_bottom = 9
	st.shadow_color = Color(0.0, 0.01, 0.03, 0.44)
	st.shadow_size = 5
	st.shadow_offset = Vector2(0, 2)
	st.anti_aliasing = true
	_panel_style_cache[key] = st
	return st

static func make_ancient_panel_style(border_width: int = 3, corner_rad: int = 10, margin: int = 16) -> StyleBoxFlat:
	return make_xianxia_panel_style(GOLD_BRIGHT, BG_INK_DARK, border_width, corner_rad, margin)

# Thanh cuộn Cổ Phong mảnh gọn, đồng bộ tông Lưu Kim – Bích Ngọc
static func _get_scroll_theme() -> Theme:
	if _scroll_theme_cache != null:
		return _scroll_theme_cache
	var t := Theme.new()
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.025, 0.045, 0.085, 0.72)
	track.border_color = Color(0.55, 0.44, 0.20, 0.35)
	track.set_border_width_all(1)
	track.set_corner_radius_all(4)
	track.content_margin_left = 3
	track.content_margin_right = 3
	track.content_margin_top = 3
	track.content_margin_bottom = 3

	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(0.76, 0.60, 0.28, 0.78)
	grabber.border_color = Color(0.98, 0.86, 0.48, 0.85)
	grabber.set_border_width_all(1)
	grabber.set_corner_radius_all(4)

	var grabber_hi := grabber.duplicate()
	grabber_hi.bg_color = Color(0.96, 0.80, 0.38, 0.95)
	grabber_hi.border_color = JADE_ACCENT

	for sb_type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb_type, track)
		t.set_stylebox("scroll_focus", sb_type, track)
		t.set_stylebox("grabber", sb_type, grabber)
		t.set_stylebox("grabber_highlight", sb_type, grabber_hi)
		t.set_stylebox("grabber_pressed", sb_type, grabber_hi)
	_scroll_theme_cache = t
	return t

static func style_scroll_container(sc: ScrollContainer) -> void:
	if not is_instance_valid(sc):
		return
	if sc.theme == null:
		sc.theme = _get_scroll_theme()

static func _stabilize_and_polish_tree(root: Node, win_w: float, depth: int = 0) -> void:
	if not is_instance_valid(root) or depth > 8:
		return
	var safe_vbox_w: float = clampf(win_w - 64.0, 140.0, 420.0)
	var safe_hbox_w: float = clampf(win_w * 0.24, 90.0, 220.0)
	for ch in root.get_children():
		if ch is ScrollContainer:
			style_scroll_container(ch as ScrollContainer)
			# Không ép min-width vào nội dung bên trong ScrollContainer để tránh tràn ngang
			continue
		if ch is Label:
			var lbl := ch as Label
			if lbl.autowrap_mode != TextServer.AUTOWRAP_OFF and lbl.custom_minimum_size.x < 12.0:
				var p := lbl.get_parent()
				if p is HBoxContainer or p is GridContainer:
					lbl.custom_minimum_size.x = safe_hbox_w
				else:
					lbl.custom_minimum_size.x = safe_vbox_w
		if ch is Control:
			_stabilize_and_polish_tree(ch, win_w, depth + 1)

static func _enforce_window_bounds(panel: Control, target: Vector2) -> void:
	if not is_instance_valid(panel):
		return
	panel.clip_contents = true
	panel.set_anchors_preset(Control.PRESET_CENTER, false)
	panel.custom_minimum_size = target
	panel.offset_left = -target.x * 0.5
	panel.offset_top = -target.y * 0.5
	panel.offset_right = target.x * 0.5
	panel.offset_bottom = target.y * 0.5
	panel.size = target

static func _enforce_window_bounds_by_id(panel_id: int, target: Vector2) -> void:
	var obj: Object = instance_from_id(panel_id)
	if not is_instance_valid(obj) or not (obj is Control):
		return
	var panel := obj as Control
	_stabilize_and_polish_tree(panel, target.x)
	_enforce_window_bounds(panel, target)
	# Bảo vệ cuối cùng: nếu PanelContainer vẫn nở vượt viewport, ép vị trí vào khung an toàn
	var vp := panel.get_viewport()
	if vp:
		var vp_sz: Vector2 = vp.get_visible_rect().size
		if vp_sz.x >= 320.0 and vp_sz.y >= 240.0:
			var max_w: float = floorf(vp_sz.x * 0.94)
			var max_h: float = floorf(vp_sz.y * 0.90)
			if panel.size.x > max_w or panel.size.y > max_h:
				var clamped := Vector2(minf(panel.size.x, max_w), minf(panel.size.y, max_h))
				_enforce_window_bounds(panel, clamped)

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
	_stabilize_and_polish_tree(panel, target.x)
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
	var panel_id: int = panel.get_instance_id()
	var refit := func():
		var obj: Object = instance_from_id(panel_id)
		if not is_instance_valid(obj) or not (obj is Control):
			return
		var p := obj as Control
		var ds: Vector2 = p.get_meta("_ui_desired_size", desired_size)
		var wr: float = float(p.get_meta("_ui_max_w_ratio", max_w_ratio))
		var hr: float = float(p.get_meta("_ui_max_h_ratio", max_h_ratio))
		fit_centered_window(p, ds, wr, hr)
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
	bg.color = Color(0.010, 0.018, 0.042, 0.62)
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
	var bg_id: int = bg.get_instance_id()
	var panel_id: int = panel.get_instance_id()
	panel.visibility_changed.connect(func():
		var bg_o: Object = instance_from_id(bg_id)
		var p_o: Object = instance_from_id(panel_id)
		if is_instance_valid(bg_o) and bg_o is Control and is_instance_valid(p_o) and p_o is Control:
			(bg_o as Control).visible = (p_o as Control).visible
	)
	return bg

static func apply_ancient_window(panel: Control, min_size: Vector2 = Vector2(720, 500)) -> void:
	if not is_instance_valid(panel):
		return
	panel.clip_contents = true
	attach_responsive_window(panel, min_size, 0.92, 0.88)
	panel.add_theme_stylebox_override("panel", make_ancient_panel_style(3, 10, 16))
	decorate_xianxia_panel(panel, GOLD_BRIGHT, 16.0, true)
