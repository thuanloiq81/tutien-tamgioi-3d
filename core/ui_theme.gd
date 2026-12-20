class_name UITheme
extends RefCounted

# ==============================================================================
# HỆ THỐNG MỸ THUẬT GIAO DIỆN CỔ PHONG TU TIÊN — UITheme v4 (THỦY MẶC LƯU KIM AAA)
# - Tông chủ đạo: Thủy Mặc Đêm Xanh (#141F26) – Viền Mây Lưu Kim – Giấy Cổ – Bích Ngọc.
# - Khung 9-Slice viền mây vàng, cuộn giấy cổ, nút mạ vàng mây, thanh HP/MP vát đầu,
#   Biểu đồ Radar 6 chỉ số & Sơ đồ Nhân Thể Cảnh Giới / 12 Mảnh Thiên Đạo.
# - Tối ưu Mobile 60 FPS: bộ asset nén ~1.2 MB tổng, cache 100% StyleBoxTexture.
# ==============================================================================

const BG_INK_DARK := Color(0.055, 0.088, 0.118, 0.96)
const BG_JADE_DEEP := Color(0.072, 0.122, 0.158, 0.96)
const BG_GLASS_INK := Color(0.058, 0.092, 0.124, 0.88)
const BG_CARD_DEEP := Color(0.082, 0.126, 0.165, 0.95)
const PARCHMENT_BG := Color(0.93, 0.89, 0.79, 0.98)
const INK_ON_PARCHMENT := Color(0.18, 0.13, 0.08, 1.0)
const INK_SUB_PARCHMENT := Color(0.36, 0.28, 0.18, 1.0)
const GOLD_BRIGHT := Color(0.98, 0.85, 0.48, 1.0)
const GOLD_ANTIQUE := Color(0.84, 0.66, 0.30, 0.96)
const GOLD_DIM := Color(0.68, 0.52, 0.24, 0.58)
const JADE_ACCENT := Color(0.34, 0.90, 0.78, 0.94)
const JADE_SOFT := Color(0.24, 0.74, 0.66, 0.45)
const CRIMSON_PK := Color(0.96, 0.28, 0.26, 1.0)
const CRIMSON_CLOSE := Color(0.58, 0.13, 0.14, 0.97)
const HP_RED := Color(0.86, 0.20, 0.18, 0.98)
const MP_BLUE := Color(0.22, 0.64, 0.92, 0.98)
const EXP_GOLD := Color(0.96, 0.80, 0.28, 0.98)
const TEXT_PRIMARY := Color(0.95, 0.95, 0.92, 1.0)
const TEXT_SUBTLE := Color(0.76, 0.82, 0.86, 1.0)

const TEX_FRAME_DARK_GOLD := "res://Assets/ui_v4/frame_panel_dark_gold.png"
const TEX_FRAME_PARCHMENT := "res://Assets/ui_v4/frame_scroll_parchment.png"
const TEX_BTN_GOLD_CLOUD := "res://Assets/ui_v4/btn_gold_cloud.png"
const TEX_HUD_COMPASS_RING := "res://Assets/ui_v4/hud_compass_ring.png"
const TEX_HUD_YINYANG_KNOB := "res://Assets/ui_v4/hud_yinyang_knob.png"
const TEX_HUD_DRAGON_SWORD := "res://Assets/ui_v4/hud_dragon_sword.png"
const TEX_BG_CHAR_SANCTUARY := "res://Assets/ui_v4/bg_character_sanctuary.jpg"
const TEX_BG_ALCHEMY_HALL := "res://Assets/ui_v4/bg_alchemy_cauldron_hall.jpg"
const TEX_BG_FORGE_HALL := "res://Assets/ui_v4/bg_forge_hall.jpg"
const TEX_BG_FORMATION_ALTAR := "res://Assets/ui_v4/bg_formation_altar.jpg"
const TEX_BG_WORLD_MAP := "res://Assets/ui_v4/bg_world_map_xianxia.jpg"
const TEX_BG_LOGIN_SPLASH := "res://Assets/ui_v4/bg_login_splash.jpg"

static var _panel_style_cache: Dictionary = {}
static var _button_style_cache: Dictionary = {}
static var _round_style_cache: Dictionary = {}
static var _bar_style_cache: Dictionary = {}
static var _input_style_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _scroll_theme_cache: Theme = null
static var _empty_focus_style: StyleBoxEmpty = null

static func load_ui_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		_tex_cache[path] = t
		return t
	_tex_cache[path] = null
	return null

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

static func make_ornate_dark_panel_style(pad_x: int = 18, pad_y: int = 16, mod_col: Color = Color(1.0, 1.0, 1.0, 0.97)) -> StyleBox:
	var key := "v4_dark9|%d|%d|%s" % [pad_x, pad_y, _col_key(mod_col)]
	if _panel_style_cache.has(key):
		return _panel_style_cache[key]
	var tex := load_ui_tex(TEX_FRAME_DARK_GOLD)
	if tex != null:
		var st := StyleBoxTexture.new()
		st.texture = tex
		st.texture_margin_left = 54.0
		st.texture_margin_right = 54.0
		st.texture_margin_top = 54.0
		st.texture_margin_bottom = 54.0
		st.content_margin_left = pad_x
		st.content_margin_right = pad_x
		st.content_margin_top = pad_y
		st.content_margin_bottom = pad_y
		st.modulate_color = mod_col
		_panel_style_cache[key] = st
		return st
	return make_xianxia_panel_style(GOLD_BRIGHT, BG_INK_DARK, 3, 10, pad_x)

static func make_parchment_panel_style(pad_x: int = 14, pad_y: int = 10) -> StyleBox:
	var key := "v4_parch9|%d|%d" % [pad_x, pad_y]
	if _panel_style_cache.has(key):
		return _panel_style_cache[key]
	var tex := load_ui_tex(TEX_FRAME_PARCHMENT)
	if tex != null:
		var st := StyleBoxTexture.new()
		st.texture = tex
		st.texture_margin_left = 28.0
		st.texture_margin_right = 28.0
		st.texture_margin_top = 28.0
		st.texture_margin_bottom = 28.0
		st.content_margin_left = pad_x
		st.content_margin_right = pad_x
		st.content_margin_top = pad_y
		st.content_margin_bottom = pad_y
		_panel_style_cache[key] = st
		return st
	return make_xianxia_panel_style(GOLD_ANTIQUE, PARCHMENT_BG, 2, 8, pad_x)

static func apply_cloud_cta_button(btn: Button) -> void:
	if not is_instance_valid(btn):
		return
	var tex := load_ui_tex(TEX_BTN_GOLD_CLOUD)
	if tex == null:
		apply_gold_button(btn, true, GOLD_BRIGHT)
		return
	var key := "v4_cloud_cta"
	var styles: Dictionary
	if _button_style_cache.has(key):
		styles = _button_style_cache[key]
	else:
		var normal := StyleBoxTexture.new()
		normal.texture = tex
		normal.texture_margin_left = 86.0
		normal.texture_margin_right = 86.0
		normal.texture_margin_top = 22.0
		normal.texture_margin_bottom = 22.0
		normal.content_margin_left = 26.0
		normal.content_margin_right = 26.0
		normal.content_margin_top = 8.0
		normal.content_margin_bottom = 8.0
		normal.modulate_color = Color(1.0, 0.98, 0.94, 1.0)

		var hover := normal.duplicate()
		hover.modulate_color = Color(1.12, 1.08, 1.0, 1.0)

		var pressed := normal.duplicate()
		pressed.modulate_color = Color(0.84, 0.78, 0.68, 1.0)

		var disabled_sb := normal.duplicate()
		disabled_sb.modulate_color = Color(0.55, 0.55, 0.55, 0.68)

		styles = {"normal": normal, "hover": hover, "pressed": pressed, "disabled": disabled_sb}
		_button_style_cache[key] = styles

	btn.add_theme_stylebox_override("normal", styles["normal"])
	btn.add_theme_stylebox_override("hover", styles["hover"])
	btn.add_theme_stylebox_override("pressed", styles["pressed"])
	btn.add_theme_stylebox_override("disabled", styles["disabled"])
	btn.add_theme_stylebox_override("focus", _get_empty_focus())
	btn.add_theme_color_override("font_color", Color(0.20, 0.11, 0.03, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(0.14, 0.07, 0.01, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.28, 0.16, 0.04, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.36, 0.28, 0.80))
	btn.add_theme_color_override("font_outline_color", Color(1.0, 0.93, 0.72, 0.65))
	btn.add_theme_constant_override("outline_size", 1)
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var ml_ui := Engine.get_main_loop()
	if ml_ui is SceneTree:
		var loc_n := (ml_ui as SceneTree).root.get_node_or_null("Loc")
		if loc_n and loc_n.has_method("get_multilingual_font"):
			var mf: Font = loc_n.call("get_multilingual_font") as Font
			if mf != null and not btn.has_theme_font_override("font"):
				btn.add_theme_font_override("font", mf)

# ==============================================================================
# CÁC WIDGET CỔ PHONG v4: THANH MÁU/MANA VÁT NHỌN · BIỂU ĐỒ RADAR 6 CHỈ SỐ ·
# SƠ ĐỒ NHÂN THỂ CẢNH GIỚI & 12 MẢNH THIÊN ĐẠO · THANH ĐIỀU HƯỚNG THỐNG NHẤT
# ==============================================================================
class TaperedVitalBar extends Control:
	var fill_ratio: float = 1.0:
		set(v):
			var nv: float = clampf(v, 0.0, 1.0)
			if absf(nv - fill_ratio) > 0.001:
				fill_ratio = nv
				queue_redraw()
	var bar_color_left: Color = Color(0.68, 0.14, 0.12, 0.98)
	var bar_color_right: Color = Color(0.96, 0.36, 0.20, 0.98)
	var border_color: Color = Color(0.88, 0.72, 0.36, 0.92)
	var label_text: String = "":
		set(v):
			if v != label_text:
				label_text = v
				queue_redraw()
	var font_sz: int = 11

	func _init(col_l: Color = Color(0.68, 0.14, 0.12, 0.98), col_r: Color = Color(0.96, 0.36, 0.20, 0.98)) -> void:
		bar_color_left = col_l
		bar_color_right = col_r
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(180, 18)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 8.0:
			return
		var slant: float = minf(12.0, h * 0.72)
		# Nền rãnh mực đầu vát nhọn cổ phong
		var bg_poly := PackedVector2Array([
			Vector2(0.0, 0.0), Vector2(w, 0.0),
			Vector2(w - slant, h), Vector2(0.0, h)
		])
		draw_colored_polygon(bg_poly, Color(0.04, 0.06, 0.09, 0.88))
		# Thanh năng lượng phát sáng vát đầu
		if fill_ratio > 0.004:
			var fw: float = maxf(slant + 2.0, w * fill_ratio)
			var f_poly := PackedVector2Array([
				Vector2(1.5, 1.5), Vector2(fw - 1.0, 1.5),
				Vector2(maxf(2.0, fw - slant), h - 1.5), Vector2(1.5, h - 1.5)
			])
			var f_cols := PackedColorArray([bar_color_left, bar_color_right, bar_color_right.darkened(0.18), bar_color_left.darkened(0.18)])
			draw_polygon(f_poly, f_cols)
			# Ánh bóng lụa sáng mảnh trên đỉnh thanh
			draw_line(Vector2(3.0, 2.6), Vector2(maxf(4.0, fw - 4.0), 2.6), Color(1.0, 0.96, 0.86, 0.42), 1.4, true)
		# Viền vàng cổ phong
		var border_pts := PackedVector2Array([
			Vector2(0.5, 0.5), Vector2(w - 0.5, 0.5),
			Vector2(w - slant, h - 0.5), Vector2(0.5, h - 0.5), Vector2(0.5, 0.5)
		])
		draw_polyline(border_pts, border_color, 1.4, true)
		if not label_text.is_empty():
			var fnt := ThemeDB.fallback_font
			var ml := Engine.get_main_loop()
			if ml is SceneTree:
				var loc_n := (ml as SceneTree).root.get_node_or_null("Loc")
				if loc_n and loc_n.has_method("get_multilingual_font"):
					var mf := loc_n.call("get_multilingual_font") as Font
					if mf:
						fnt = mf
			var ty: float = (h + float(font_sz) * 0.72) * 0.5 - 1.0
			draw_string_outline(fnt, Vector2(9.0, ty), label_text, HORIZONTAL_ALIGNMENT_LEFT, w - slant - 12.0, font_sz, 3, Color(0.02, 0.03, 0.05, 0.95))
			draw_string(fnt, Vector2(9.0, ty), label_text, HORIZONTAL_ALIGNMENT_LEFT, w - slant - 12.0, font_sz, Color(1.0, 0.97, 0.90, 1.0))

class XianxiaRadarHexChart extends Control:
	var labels: PackedStringArray = PackedStringArray(["ATK", "DEF", "HP", "MP", "CRIT", "SPD"])
	var values: PackedFloat32Array = PackedFloat32Array([0.65, 0.55, 0.72, 0.60, 0.45, 0.58])

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(168, 150)

	func set_stats(p_labels: PackedStringArray, p_vals: PackedFloat32Array) -> void:
		labels = p_labels
		values = p_vals
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r: float = minf(size.x, size.y) * 0.34
		if r < 18.0:
			return
		# 3 vòng lục giác lưới cổ phong
		for ring in [0.35, 0.68, 1.0]:
			var pts := PackedVector2Array()
			for i in range(7):
				var a: float = -PI * 0.5 + float(i % 6) * (TAU / 6.0)
				pts.append(c + Vector2(cos(a), sin(a)) * (r * ring))
			draw_polyline(pts, Color(0.84, 0.68, 0.34, 0.28 if ring < 0.99 else 0.55), 1.1, true)
		# 6 trục nan
		for i in range(6):
			var a: float = -PI * 0.5 + float(i) * (TAU / 6.0)
			draw_line(c, c + Vector2(cos(a), sin(a)) * r, Color(0.84, 0.68, 0.34, 0.25), 1.0, true)
		# Đa giác chỉ số phát sáng cam-vàng
		var val_pts := PackedVector2Array()
		for i in range(6):
			var a: float = -PI * 0.5 + float(i) * (TAU / 6.0)
			var v: float = clampf(values[i] if i < values.size() else 0.3, 0.14, 1.0)
			val_pts.append(c + Vector2(cos(a), sin(a)) * (r * v))
		draw_colored_polygon(val_pts, Color(0.95, 0.66, 0.22, 0.42))
		var closed_pts := val_pts.duplicate()
		closed_pts.append(val_pts[0])
		draw_polyline(closed_pts, Color(1.0, 0.86, 0.42, 0.95), 2.0, true)
		for pt in val_pts:
			draw_circle(pt, 3.0, Color(1.0, 0.95, 0.72, 1.0))
		# Nhãn 6 đỉnh
		var fnt := ThemeDB.fallback_font
		var ml := Engine.get_main_loop()
		if ml is SceneTree:
			var loc_n := (ml as SceneTree).root.get_node_or_null("Loc")
			if loc_n and loc_n.has_method("get_multilingual_font"):
				var mf := loc_n.call("get_multilingual_font") as Font
				if mf:
					fnt = mf
		for i in range(mini(6, labels.size())):
			var a: float = -PI * 0.5 + float(i) * (TAU / 6.0)
			var lp := c + Vector2(cos(a), sin(a)) * (r + 17.0)
			var txt: String = labels[i]
			var tw: float = fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string_outline(fnt, Vector2(lp.x - tw * 0.5, lp.y + 4.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 2, Color(0.02, 0.04, 0.07, 0.92))
			draw_string(fnt, Vector2(lp.x - tw * 0.5, lp.y + 4.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.96, 0.88, 0.64, 0.98))

class CultivationMeridianDiagram extends Control:
	var realm_idx: int = 0
	var layer_idx: int = 1
	var shards_count: int = 0
	var footer_text: String = ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(180, 195)

	func update_progress(p_realm: int, p_layer: int, p_shards: int, p_footer: String) -> void:
		realm_idx = p_realm
		layer_idx = p_layer
		shards_count = p_shards
		footer_text = p_footer
		queue_redraw()

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.46
		var sc: float = minf(size.x / 190.0, size.y / 210.0)
		if sc < 0.35:
			return
		# Vòng Thái Cực / Hào quang Đạo Vận phía sau nhân thể tọa thiền
		draw_arc(Vector2(cx, cy - 8.0 * sc), 62.0 * sc, 0.0, TAU, 48, Color(0.92, 0.76, 0.36, 0.22), 1.5, true)
		draw_arc(Vector2(cx, cy - 8.0 * sc), 50.0 * sc, 0.0, TAU, 36, Color(0.32, 0.88, 0.78, 0.16), 1.0, true)
		# Đường viền nhân thể tọa thiền thủy mặc phát sáng nhẹ
		var sil := Color(0.88, 0.76, 0.48, 0.44)
		draw_arc(Vector2(cx, cy - 52.0 * sc), 15.0 * sc, 0.0, TAU, 24, sil, 1.8, true)
		var body_pts := PackedVector2Array([
			Vector2(cx - 8.0 * sc, cy - 36.0 * sc),
			Vector2(cx - 32.0 * sc, cy - 18.0 * sc),
			Vector2(cx - 48.0 * sc, cy + 28.0 * sc),
			Vector2(cx - 64.0 * sc, cy + 48.0 * sc),
			Vector2(cx - 18.0 * sc, cy + 56.0 * sc),
			Vector2(cx + 18.0 * sc, cy + 56.0 * sc),
			Vector2(cx + 64.0 * sc, cy + 48.0 * sc),
			Vector2(cx + 48.0 * sc, cy + 28.0 * sc),
			Vector2(cx + 32.0 * sc, cy - 18.0 * sc),
			Vector2(cx + 8.0 * sc, cy - 36.0 * sc),
		])
		draw_polyline(body_pts, sil, 1.8, true)
		# 12 Điểm Huyệt Đạo / Mảnh Thiên Đạo nối mạch linh khí phát sáng vàng
		var nodes: Array[Vector2] = [
			Vector2(cx, cy - 56.0 * sc),              # 1. Bách Hội
			Vector2(cx, cy - 30.0 * sc),              # 2. Thiên Đột
			Vector2(cx, cy - 8.0 * sc),               # 3. Đản Trung
			Vector2(cx, cy + 16.0 * sc),              # 4. Khí Hải / Đan Điền
			Vector2(cx, cy + 42.0 * sc),              # 5. Mệnh Môn
			Vector2(cx - 24.0 * sc, cy - 12.0 * sc),  # 6. Tả Kiên
			Vector2(cx + 24.0 * sc, cy - 12.0 * sc),  # 7. Hữu Kiên
			Vector2(cx - 36.0 * sc, cy + 14.0 * sc),  # 8. Tả Thủ
			Vector2(cx + 36.0 * sc, cy + 14.0 * sc),  # 9. Hữu Thủ
			Vector2(cx - 28.0 * sc, cy + 40.0 * sc),  # 10. Tả Túc
			Vector2(cx + 28.0 * sc, cy + 40.0 * sc),  # 11. Hữu Túc
			Vector2(cx, cy - 72.0 * sc),              # 12. Thiên Đỉnh
		]
		var edges: Array[Vector2i] = [
			Vector2i(11, 0), Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4),
			Vector2i(1, 5), Vector2i(1, 6), Vector2i(5, 7), Vector2i(6, 8),
			Vector2i(3, 9), Vector2i(3, 10), Vector2i(9, 4), Vector2i(10, 4)
		]
		var lit_count: int = clampi(maxi(shards_count, mini(12, realm_idx + (1 if layer_idx >= 5 else 0))), 1, 12)
		for e in edges:
			var lit_e: bool = (e.x < lit_count and e.y < lit_count)
			draw_line(nodes[e.x], nodes[e.y], Color(1.0, 0.85, 0.42, 0.88) if lit_e else Color(0.55, 0.62, 0.68, 0.25), 2.0 if lit_e else 1.2, true)
		for idx in range(nodes.size()):
			var p: Vector2 = nodes[idx]
			var is_lit: bool = idx < lit_count
			if is_lit:
				draw_circle(p, 7.5 * sc, Color(1.0, 0.78, 0.28, 0.26))
				draw_circle(p, 4.0 * sc, Color(1.0, 0.94, 0.68, 1.0))
			else:
				draw_circle(p, 3.0 * sc, Color(0.45, 0.56, 0.62, 0.55))
		if not footer_text.is_empty():
			var fnt := ThemeDB.fallback_font
			var ml := Engine.get_main_loop()
			if ml is SceneTree:
				var loc_n := (ml as SceneTree).root.get_node_or_null("Loc")
				if loc_n and loc_n.has_method("get_multilingual_font"):
					var mf := loc_n.call("get_multilingual_font") as Font
					if mf:
						fnt = mf
			var tw: float = fnt.get_string_size(footer_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string_outline(fnt, Vector2(cx - tw * 0.5, size.y - 6.0), footer_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 2, Color(0.02, 0.03, 0.05, 0.95))
			draw_string(fnt, Vector2(cx - tw * 0.5, size.y - 6.0), footer_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.88, 0.52, 0.98))

# Lớp vẽ đường chỉ Lưu Kim nối 4 ô nguyên liệu tròn vào giữa Lò/Đỉnh/Đài + vòng linh khí xoay khi luyện chế
class CraftStageOverlay extends Control:
	var accent_color: Color = Color(0.98, 0.84, 0.44, 0.92)
	var is_active_craft: bool = false
	var craft_progress: float = 0.0
	var _pulse_t: float = 0.0

	func _init(p_accent: Color = Color(0.98, 0.84, 0.44, 0.92)) -> void:
		name = "CraftStageOverlay"
		accent_color = p_accent
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _process(delta: float) -> void:
		if is_active_craft:
			_pulse_t += delta * 4.2
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 120.0 or h < 120.0:
			return
		var cx: float = w * 0.5
		var cy: float = h * 0.45
		var line_col := Color(accent_color.r, accent_color.g, accent_color.b, 0.62 if not is_active_craft else 0.95)
		# 4 nhánh nối từ 4 ô nguyên liệu tròn (trên-trái, trên-phải, dưới-trái, dưới-phải) vào tâm Lò/Đỉnh/Trận
		var slots := [
			[Vector2(w * 0.21, h * 0.25), Vector2(w * 0.34, h * 0.25), Vector2(cx - w * 0.12, cy - h * 0.08)],
			[Vector2(w * 0.79, h * 0.25), Vector2(w * 0.66, h * 0.25), Vector2(cx + w * 0.12, cy - h * 0.08)],
			[Vector2(w * 0.21, h * 0.56), Vector2(w * 0.34, h * 0.56), Vector2(cx - w * 0.13, cy + h * 0.06)],
			[Vector2(w * 0.79, h * 0.56), Vector2(w * 0.66, h * 0.56), Vector2(cx + w * 0.13, cy + h * 0.06)],
		]
		for pts in slots:
			draw_polyline(PackedVector2Array(pts), line_col, 1.8 if not is_active_craft else 2.6, true)
			draw_circle(pts[2], 3.2, Color(1.0, 0.95, 0.74, 0.92))
		# Vòng hào quang tụ khí khi đang khai lò / rèn / khắc trận (thay thế hoàn toàn spritesheet cũ nặng nề!)
		if is_active_craft:
			var r_base: float = minf(w, h) * 0.21
			var pulse: float = 0.5 + 0.5 * sin(_pulse_t)
			draw_circle(Vector2(cx, cy), r_base * (0.95 + pulse * 0.14), Color(accent_color.r, accent_color.g, accent_color.b, 0.18 + pulse * 0.12))
			draw_arc(Vector2(cx, cy), r_base, _pulse_t, _pulse_t + TAU * clampf(craft_progress, 0.12, 1.0), 40, Color(1.0, 0.94, 0.62, 0.95), 4.0, true)
			draw_arc(Vector2(cx, cy), r_base * 0.76, -_pulse_t * 1.4, -_pulse_t * 1.4 + PI * 1.35, 32, accent_color, 2.5, true)

static func create_craft_medallion_slot(parent: Control, slot_name: String, anchor_pos: Vector2, on_click: Callable = Callable()) -> Dictionary:
	var wrap := VBoxContainer.new()
	wrap.name = slot_name
	wrap.anchor_left = anchor_pos.x
	wrap.anchor_top = anchor_pos.y
	wrap.anchor_right = anchor_pos.x
	wrap.anchor_bottom = anchor_pos.y
	wrap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	wrap.grow_vertical = Control.GROW_DIRECTION_BOTH
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_theme_constant_override("separation", 2)
	parent.add_child(wrap)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(62, 62)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", make_round_style(62, Color(0.055, 0.095, 0.135, 0.92), GOLD_BRIGHT, 2))
	btn.add_theme_stylebox_override("hover", make_round_style(62, Color(0.10, 0.16, 0.22, 0.96), JADE_ACCENT, 2))
	btn.add_theme_stylebox_override("pressed", make_round_style(62, Color(0.04, 0.07, 0.11, 0.96), GOLD_BRIGHT, 2))
	btn.add_theme_stylebox_override("focus", _get_empty_focus())
	if on_click.is_valid():
		btn.pressed.connect(on_click)
	wrap.add_child(btn)

	var ico := TextureRect.new()
	ico.set_anchors_preset(Control.PRESET_FULL_RECT)
	ico.offset_left = 7; ico.offset_top = 7; ico.offset_right = -7; ico.offset_bottom = -7
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(ico)

	var badge := Label.new()
	badge.anchor_left = 1.0; badge.anchor_top = 1.0; badge.anchor_right = 1.0; badge.anchor_bottom = 1.0
	badge.offset_left = -22; badge.offset_top = -22; badge.offset_right = 2; badge.offset_bottom = 2
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override("font_color", Color.WHITE)
	badge.add_theme_stylebox_override("normal", make_round_style(22, Color(0.14, 0.48, 0.30, 0.96), GOLD_BRIGHT, 1))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(badge)

	var lbl_name := Label.new()
	lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_name.custom_minimum_size = Vector2(108, 0)
	lbl_name.clip_text = true
	lbl_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl_name.add_theme_font_size_override("font_size", 10)
	lbl_name.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86))
	lbl_name.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.96))
	lbl_name.add_theme_constant_override("outline_size", 3)
	wrap.add_child(lbl_name)

	var lbl_qty := Label.new()
	lbl_qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_qty.add_theme_font_size_override("font_size", 10)
	lbl_qty.add_theme_color_override("font_color", Color(0.45, 0.96, 0.62))
	lbl_qty.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.96))
	lbl_qty.add_theme_constant_override("outline_size", 3)
	wrap.add_child(lbl_qty)

	return {"wrap": wrap, "btn": btn, "icon": ico, "badge": badge, "name": lbl_name, "qty": lbl_qty}

static func build_unified_bottom_nav(active_tab: String, on_select: Callable) -> PanelContainer:
	var bar := PanelContainer.new()
	bar.name = "UnifiedBottomNav"
	bar.custom_minimum_size = Vector2(0, 44 if is_mobile() else 38)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.068, 0.095, 0.96)
	sb.border_color = Color(0.84, 0.66, 0.30, 0.72)
	sb.border_width_top = 2
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	bar.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 5)
	bar.add_child(hb)

	var tabs := [
		["character", "NHÂN VẬT"],
		["bag", "TÚI ĐỒ"],
		["alchemy", "LUYỆN ĐAN"],
		["forge", "LUYỆN KHÍ"],
		["formation", "LUYỆN TRẬN"],
		["map", "BẢN ĐỒ"],
		["sect", "TÔNG MÔN"],
		["hub", "XÃ GIAO"]
	]
	var loc_n: Node = null
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		loc_n = (ml as SceneTree).root.get_node_or_null("Loc")
	for td in tabs:
		var tid: String = td[0]
		var lbl_raw: String = td[1]
		var btn := Button.new()
		btn.text = str(loc_n.call("tx", lbl_raw)) if (loc_n and loc_n.has_method("tx")) else lbl_raw
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(64, 34 if is_mobile() else 30)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_theme_font_size_override("font_size", fs(10, 11))
		var is_act: bool = (tid == active_tab)
		apply_gold_button(btn, is_act, GOLD_BRIGHT if is_act else GOLD_DIM)
		btn.add_theme_color_override("font_color", Color(1.0, 0.93, 0.56) if is_act else Color(0.82, 0.84, 0.86))
		btn.pressed.connect(func():
			if on_select.is_valid():
				on_select.call(tid)
		)
		hb.add_child(btn)
	return bar

static func navigate_unified_hub(caller: Node, target_tab: String) -> void:
	if not is_instance_valid(caller) or not caller.is_inside_tree():
		return
	var tree := caller.get_tree()
	var sc := tree.current_scene
	if sc == null:
		return
	# Đóng gọn các cửa sổ Hub đang mở khác trước khi chuyển sang tab đích
	var char_ui := sc.find_child("CharacterUI", true, false)
	var ld_ui := sc.find_child("LuyenDanUI", true, false)
	var lk_ui := sc.find_child("LuyenKhiUI", true, false)
	var lt_ui := sc.find_child("LuyenTranUI", true, false)
	var sm := tree.root.get_node_or_null("SectManager")
	var oh := tree.root.get_node_or_null("OnlineHubUI")
	if is_instance_valid(char_ui) and target_tab not in ["character", "bag"]:
		if char_ui.get("is_open") == true and char_ui.has_method("toggle_ui"):
			char_ui.call("toggle_ui")
	if is_instance_valid(ld_ui) and target_tab != "alchemy":
		var lp := ld_ui.get("panel") as Control
		if is_instance_valid(lp): lp.visible = false
	if is_instance_valid(lk_ui) and target_tab != "forge":
		var kp := lk_ui.get("panel") as Control
		if is_instance_valid(kp): kp.visible = false
	if is_instance_valid(lt_ui) and target_tab != "formation":
		var tp := lt_ui.get("panel") as Control
		if is_instance_valid(tp): tp.visible = false
	if is_instance_valid(sm) and target_tab != "sect":
		var sp := sm.get("ui_panel") as Control
		if is_instance_valid(sp) and sp.visible and sm.has_method("toggle_ui"):
			sm.call("toggle_ui")
	if is_instance_valid(oh) and target_tab not in ["map", "hub"]:
		if oh.has_method("close_modal"):
			oh.call("close_modal")

	match target_tab:
		"character":
			if is_instance_valid(char_ui):
				if char_ui.has_method("open_sub_mode"):
					char_ui.call("open_sub_mode", "character")
				elif char_ui.has_method("toggle_ui") and char_ui.get("is_open") != true:
					char_ui.call("toggle_ui")
		"bag":
			if is_instance_valid(char_ui):
				if char_ui.has_method("open_sub_mode"):
					char_ui.call("open_sub_mode", "bag")
				elif char_ui.has_method("toggle_ui") and char_ui.get("is_open") != true:
					char_ui.call("toggle_ui")
		"alchemy":
			if is_instance_valid(ld_ui) and ld_ui.has_method("open_ui"):
				ld_ui.call("open_ui")
			elif is_instance_valid(ld_ui) and ld_ui.get("panel") is Control:
				(ld_ui.get("panel") as Control).visible = true
				Global.bring_ui_to_front(ld_ui as CanvasLayer)
				if ld_ui.has_method("refresh_recipe_ui"):
					ld_ui.call("refresh_recipe_ui")
		"forge":
			if is_instance_valid(lk_ui) and lk_ui.has_method("open_ui"):
				lk_ui.call("open_ui")
			elif is_instance_valid(lk_ui) and lk_ui.get("panel") is Control:
				(lk_ui.get("panel") as Control).visible = true
				Global.bring_ui_to_front(lk_ui as CanvasLayer)
				if lk_ui.has_method("refresh_recipe_ui"):
					lk_ui.call("refresh_recipe_ui")
		"formation":
			if is_instance_valid(lt_ui) and lt_ui.has_method("open_ui"):
				lt_ui.call("open_ui")
			elif is_instance_valid(lt_ui) and lt_ui.get("panel") is Control:
				(lt_ui.get("panel") as Control).visible = true
				Global.bring_ui_to_front(lt_ui as CanvasLayer)
				if lt_ui.has_method("refresh_recipe_ui"):
					lt_ui.call("refresh_recipe_ui")
		"map":
			if is_instance_valid(oh) and oh.has_method("open_modal"):
				oh.call("open_modal", "fullmap")
		"sect":
			if is_instance_valid(sm) and sm.has_method("toggle_ui"):
				var sp2 := sm.get("ui_panel") as Control
				if not is_instance_valid(sp2) or not sp2.visible:
					sm.call("toggle_ui")
		"hub":
			if is_instance_valid(oh) and oh.has_method("open_modal"):
				oh.call("open_modal", "friends")

static func make_ancient_panel_style(border_width: int = 3, corner_rad: int = 10, margin: int = 16) -> StyleBox:
	if border_width >= 3:
		return make_ornate_dark_panel_style(margin, maxi(12, margin - 2))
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
				var p_min_x: float = (p as Control).custom_minimum_size.x if p is Control else 0.0
				if p_min_x >= 32.0:
					lbl.custom_minimum_size.x = maxf(32.0, p_min_x - 8.0)
				elif p is HBoxContainer or p is GridContainer:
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
	attach_responsive_window(panel, min_size, 0.94, 0.90)
	panel.add_theme_stylebox_override("panel", make_ornate_dark_panel_style(18, 16))
	# Khung 9-slice v4 đã có sẵn hoa văn mây vàng cổ phong sắc nét -> chỉ giữ overlay nhẹ khi không có texture
	if load_ui_tex(TEX_FRAME_DARK_GOLD) == null:
		decorate_xianxia_panel(panel, GOLD_BRIGHT, 16.0, true)
