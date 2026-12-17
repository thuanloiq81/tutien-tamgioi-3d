class_name MinimapRadar3D
extends Control

# ==============================================================================
# LA BÀN BẢN ĐỒ TU TIÊN (XIANXIA TOP-DOWN TERRAIN MINIMAP & RADAR)
# - Hiển thị trực tiếp nền địa hình đảo 3D từ trên cao qua SubViewport cắt tròn.
# - Đồng bộ 100% hệ trục di chuyển thực tế trên màn hình (W=Lên, S=Xuống, A=Trái, D=Phải).
# - Khung la bàn viền kép rộng mạ kim + hoa văn Bát Quái 8 hướng + chạm mở Bản Đồ Lớn.
# ==============================================================================

var player_ref: Node3D = null
var radar_range: float = 68.0
var _current_island_id: String = ""
var _cam_height: float = 95.0
var _pulse_t: float = 0.0
const MINIMAP_UPDATE_INTERVAL: float = 0.10 # PC: 10Hz 2D radar dots
const MINIMAP_UPDATE_INTERVAL_MOBILE: float = 0.20 # Mobile: 5Hz 2D radar dots
const TERRAIN_SNAP_INTERVAL_PC: float = 0.22
const TERRAIN_SNAP_INTERVAL_MOBILE: float = 0.45
var _update_accum: float = 1.0 # Render ngay frame đầu tiên
var _terrain_snap_accum: float = 1.0
var _last_snap_pos: Vector3 = Vector3(99999.0, 0.0, 99999.0)
var _last_snap_fwd: Vector3 = Vector3.ZERO
var _cached_scene_id: int = 0
var _cached_portal: Node3D = null
var _cached_trib: Node3D = null
var _cached_gather_grps: Array[Node] = []

var _sub_vp: SubViewport = null
var _mini_cam: Camera3D = null
var _tex_rect: TextureRect = null
var _overlay_canvas: _RadarOverlayCanvas = null

var _cam_right_xz: Vector3 = Vector3(-1.0, 0.0, 0.0)
var _cam_fwd_xz: Vector3 = Vector3(0.0, 0.0, 1.0)

class _RadarOverlayCanvas extends Control:
	var owner_radar: MinimapRadar3D = null
	func _draw() -> void:
		if owner_radar:
			owner_radar._draw_radar_overlay(self)

func _ready() -> void:
	custom_minimum_size = Vector2(148, 148)
	size = Vector2(148, 148)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var loc_mm := get_node_or_null("/root/Loc")
	if loc_mm and loc_mm.has_method("set_tooltip"):
		loc_mm.call("set_tooltip", self, "HUD_MINIMAP_TIP")
	else:
		tooltip_text = "La Bàn Linh Cảnh — Chạm để mở Bản Đồ Lớn"
	_setup_terrain_subviewport()

	_overlay_canvas = _RadarOverlayCanvas.new()
	_overlay_canvas.name = "RadarOverlayCanvas"
	_overlay_canvas.owner_radar = self
	_overlay_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay_canvas)

	# Vòng La Bàn Cổ Phong Lưu Kim (UITheme v4) ôm sát viền bản đồ radar 3D
	var bezel_tex := UITheme.load_ui_tex(UITheme.TEX_HUD_COMPASS_RING)
	if bezel_tex != null:
		var bezel := TextureRect.new()
		bezel.name = "BaguaCompassBezel"
		bezel.texture = bezel_tex
		bezel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bezel.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bezel.set_anchors_preset(Control.PRESET_FULL_RECT)
		bezel.offset_left = -5.0
		bezel.offset_top = -5.0
		bezel.offset_right = 5.0
		bezel.offset_bottom = 5.0
		bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bezel)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hub := get_node_or_null("/root/OnlineHubUI")
		if hub and hub.has_method("_toggle_modal"):
			hub.call("_toggle_modal", "fullmap")
			accept_event()

func _is_mobile_perf() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

func _setup_terrain_subviewport() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var is_mob := _is_mobile_perf()
	_sub_vp = SubViewport.new()
	_sub_vp.name = "MinimapTerrainVP"
	_sub_vp.size = Vector2i(96, 96) if is_mob else Vector2i(140, 140)
	_sub_vp.transparent_bg = true
	_sub_vp.handle_input_locally = false
	_sub_vp.gui_disable_input = true
	_sub_vp.positional_shadow_atlas_size = 0
	_sub_vp.msaa_3d = Viewport.MSAA_DISABLED
	_sub_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_sub_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_sub_vp)

	_mini_cam = Camera3D.new()
	_mini_cam.name = "MinimapTopCamera3D"
	_mini_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_mini_cam.size = radar_range * 2.0
	_mini_cam.cull_mask = 1 # Ẩn vòm kết giới layer 2 để địa hình minimap luôn trong nét
	_mini_cam.near = 0.5
	_mini_cam.far = 360.0
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.96, 0.96, 1.0)
	env.ambient_light_energy = 1.15
	env.fog_enabled = false
	env.glow_enabled = false
	_mini_cam.environment = env
	_sub_vp.add_child(_mini_cam)
	_mini_cam.current = true

	_tex_rect = TextureRect.new()
	_tex_rect.name = "TerrainCircleTex"
	_tex_rect.position = Vector2(6, 6)
	_tex_rect.size = Vector2(136, 136)
	_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex_rect.texture = _sub_vp.get_texture()

	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV * 2.0 - vec2(1.0);
	float dist = length(uv);
	if (dist > 1.0) {
		discard;
	}
	vec4 tex = texture(TEXTURE, UV);
	// Nền biển mây huyền ảo phía ngoài rìa đảo lơ lửng
	vec3 sky_abyss = mix(vec3(0.06, 0.11, 0.19), vec3(0.03, 0.06, 0.11), dist);
	vec3 col = mix(sky_abyss, tex.rgb * 1.12, tex.a);
	float edge_fade = smoothstep(1.0, 0.93, dist);
	float vig = mix(1.0, 0.80, dist * dist);
	COLOR = vec4(col * vig, 0.96 * edge_fade);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_tex_rect.material = sm
	add_child(_tex_rect)

func _sync_map_metrics() -> void:
	var sc := get_tree().current_scene if is_inside_tree() else null
	if not sc or sc.scene_file_path.is_empty():
		return
	var sid := BiCanhConfig.scene_path_to_island_id(sc.scene_file_path)
	if sid == _current_island_id:
		return
	_current_island_id = sid
	var info := BiCanhConfig.get_map_bounds_info(sid)
	radar_range = float(info.get("radar_range", 68.0))
	_cam_height = 140.0 if sid == "great_island" else 95.0

func _update_basis_and_camera() -> void:
	_sync_map_metrics()
	var vp := get_viewport()
	if not vp:
		return
	var main_cam := vp.get_camera_3d()
	if is_instance_valid(main_cam):
		var f := -main_cam.global_transform.basis.z
		f.y = 0.0
		if f.length_squared() > 0.001:
			_cam_fwd_xz = f.normalized()
		var r := main_cam.global_transform.basis.x
		r.y = 0.0
		if r.length_squared() > 0.001:
			_cam_right_xz = r.normalized()
	else:
		# Mặc định khớp hệ điều khiển Player3D: W=+Z (Lên), S=-Z (Xuống), A=+X (Trái), D=-X (Phải)
		_cam_fwd_xz = Vector3(0.0, 0.0, 1.0)
		_cam_right_xz = Vector3(-1.0, 0.0, 0.0)

	if is_instance_valid(_sub_vp) and _sub_vp.world_3d != vp.world_3d:
		_sub_vp.world_3d = vp.world_3d

	if is_instance_valid(_mini_cam) and is_instance_valid(player_ref):
		_mini_cam.size = radar_range * 2.0
		var cam_pos := player_ref.global_position + Vector3(0.0, _cam_height, 0.0)
		var b := Basis(_cam_right_xz, _cam_fwd_xz, Vector3.UP)
		_mini_cam.global_transform = Transform3D(b, cam_pos)

func _sync_scene_caches(sc: Node) -> void:
	if not is_instance_valid(sc):
		return
	var sid: int = sc.get_instance_id()
	if sid == _cached_scene_id:
		return
	_cached_scene_id = sid
	_cached_portal = sc.find_child("CongDichChuyen3D", true, false) as Node3D
	_cached_trib = sc.find_child("LoiKiepDai3D", true, false) as Node3D
	_cached_gather_grps.clear()
	for grp_name in ["=== MO_KHAI_THAC_TAI_NGUYEN_3D ===", "=== MO_KHAI_THAC_5_VUNG ==="]:
		var gg := sc.find_child(grp_name, true, false)
		if gg:
			_cached_gather_grps.append(gg)
	_last_snap_pos = Vector3(99999.0, 0.0, 99999.0)
	_terrain_snap_accum = 1.0

func _process(delta: float) -> void:
	var is_mob := _is_mobile_perf()
	_pulse_t += delta * 4.0
	_update_accum += delta
	_terrain_snap_accum += delta
	var ui_interval: float = MINIMAP_UPDATE_INTERVAL_MOBILE if is_mob else MINIMAP_UPDATE_INTERVAL
	if _update_accum < ui_interval:
		return
	_update_accum = 0.0
	_update_basis_and_camera()

	# Chỉ render lại SubViewport 3D địa hình khi nhân vật di chuyển đủ xa hoặc xoay camera (tránh double-render 3D world khi đứng yên!)
	var snap_interval: float = TERRAIN_SNAP_INTERVAL_MOBILE if is_mob else TERRAIN_SNAP_INTERVAL_PC
	var move_thresh_sq: float = 20.25 if is_mob else 9.0 # Mobile >= 4.5m, PC >= 3.0m
	var need_terrain_snap: bool = false
	if is_instance_valid(_sub_vp) and _terrain_snap_accum >= snap_interval:
		if is_instance_valid(player_ref):
			var moved_sq: float = player_ref.global_position.distance_squared_to(_last_snap_pos)
			var rot_changed: bool = _cam_fwd_xz.dot(_last_snap_fwd) < 0.994
			if moved_sq >= move_thresh_sq or rot_changed:
				need_terrain_snap = true
				_last_snap_pos = player_ref.global_position
				_last_snap_fwd = _cam_fwd_xz
		else:
			need_terrain_snap = true
	if need_terrain_snap and is_instance_valid(_sub_vp):
		_terrain_snap_accum = 0.0
		_sub_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()
	if is_instance_valid(_overlay_canvas):
		_overlay_canvas.queue_redraw()

func world_to_radar_norm(world_pos: Vector3) -> Vector2:
	if not is_instance_valid(player_ref):
		return Vector2.ZERO
	var diff: Vector3 = world_pos - player_ref.global_position
	var rx: float = diff.dot(_cam_right_xz) / maxf(1.0, radar_range)
	var ry: float = -diff.dot(_cam_fwd_xz) / maxf(1.0, radar_range)
	return Vector2(rx, ry)

func world_to_radar_offset(world_pos: Vector3, radius: float, clamp_rim: bool = true) -> Vector2:
	var rel := world_to_radar_norm(world_pos)
	if clamp_rim and rel.length() > 0.90:
		rel = rel.normalized() * 0.90
	return rel * radius

func get_player_radar_forward() -> Vector2:
	if not is_instance_valid(player_ref):
		return Vector2(0.0, -1.0)
	var p_fwd_3d := Vector3(sin(player_ref.rotation.y), 0.0, cos(player_ref.rotation.y))
	var v := Vector2(p_fwd_3d.dot(_cam_right_xz), -p_fwd_3d.dot(_cam_fwd_xz))
	if v.length_squared() < 0.001:
		return Vector2(0.0, -1.0)
	return v.normalized()

func _draw() -> void:
	# Lớp lót nền trong trường hợp headless hoặc frame đầu chưa có texture
	var c := size * 0.5
	var r: float = minf(size.x, size.y) * 0.5 - 6.0
	draw_circle(c, r + 3.0, Color(0.04, 0.07, 0.12, 0.95))

func _draw_radar_overlay(canvas: Control) -> void:
	var c := size * 0.5
	var outer_r: float = minf(size.x, size.y) * 0.5 - 3.0
	var inner_r: float = outer_r - 5.0
	var tex_r: float = minf(size.x, size.y) * 0.5 - 6.0 # Khớp 1:1 bán kính 68px của TerrainCircleTex & MinimapTopCamera3D

	# 1. Lưới Bát Quái mờ trên mặt gương linh cảnh
	canvas.draw_arc(c, inner_r * 0.55, 0.0, TAU, 36, Color(0.95, 0.84, 0.48, 0.18), 1.0, true)
	canvas.draw_line(c + Vector2(-inner_r + 4, 0), c + Vector2(inner_r - 4, 0), Color(0.95, 0.84, 0.48, 0.14), 1.0)
	canvas.draw_line(c + Vector2(0, -inner_r + 4), c + Vector2(0, inner_r - 4), Color(0.95, 0.84, 0.48, 0.14), 1.0)

	# 2. Vành La Bàn Tu Tiên viền rộng kép + 8 khắc hoa văn Bát Quái + 4 ấn ngọc Tứ Phương
	canvas.draw_arc(c, outer_r, 0.0, TAU, 64, Color(0.52, 0.38, 0.14, 0.95), 6.0, true)
	canvas.draw_arc(c, outer_r, 0.0, TAU, 64, Color(0.97, 0.83, 0.42, 1.0), 2.6, true)
	canvas.draw_arc(c, inner_r, 0.0, TAU, 64, Color(0.36, 0.92, 0.80, 0.65), 1.3, true)

	for i in range(8):
		var ang: float = float(i) * PI * 0.25
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x)
		if i % 2 == 0:
			# 4 Đỉnh Tứ Phương gắn ngọc thoi vàng kim
			var gem_c := c + dir * outer_r
			var gem := PackedVector2Array([
				gem_c + dir * 4.2,
				gem_c + perp * 3.4,
				gem_c - dir * 4.2,
				gem_c - perp * 3.4
			])
			canvas.draw_colored_polygon(gem, Color(1.0, 0.92, 0.52, 1.0))
		else:
			# 4 Góc phụ vẽ vạch khắc Bát Quái
			canvas.draw_line(c + dir * (inner_r - 2.0), c + dir * (outer_r + 1.5), Color(0.96, 0.82, 0.42, 0.85), 1.8)

	if not is_instance_valid(player_ref) or not is_inside_tree():
		return

	var tree := get_tree()
	var sc := tree.current_scene

	# 3. Mỏ tài nguyên trong tầm radar (chỉ vẽ các mỏ nằm trong radar_range, dùng cache thay vì find_child mỗi frame!)
	if sc:
		_sync_scene_caches(sc)
		var g_drawn: Dictionary = {}
		for g in tree.get_nodes_in_group("gather_nodes"):
			if is_instance_valid(g) and g is Node3D and (g as Node3D).visible and not bool(g.get("is_depleted")):
				g_drawn[g.get_instance_id()] = true
				var rel_g := world_to_radar_norm((g as Node3D).global_position)
				if rel_g.length() <= 0.92:
					canvas.draw_circle(c + rel_g * tex_r, 2.3, Color(0.28, 0.95, 0.52, 0.88))
		for gather_grp in _cached_gather_grps:
			if is_instance_valid(gather_grp):
				for g in gather_grp.get_children():
					if g is Node3D and (g as Node3D).visible and not g_drawn.has(g.get_instance_id()):
						var rel_g2 := world_to_radar_norm((g as Node3D).global_position)
						if rel_g2.length() <= 0.92:
							canvas.draw_circle(c + rel_g2 * tex_r, 2.3, Color(0.28, 0.95, 0.52, 0.88))

		# 4. Cổng Truyền Tống (luôn giữ trên viền chỉ hướng khi ở xa) & Lôi Kiếp Đài
		if is_instance_valid(_cached_portal):
			var p_pt := c + world_to_radar_offset(_cached_portal.global_position, tex_r, true)
			var pts := PackedVector2Array([
				p_pt + Vector2(0, -5.5), p_pt + Vector2(5.5, 0),
				p_pt + Vector2(0, 5.5), p_pt + Vector2(-5.5, 0)
			])
			canvas.draw_colored_polygon(pts, Color(0.22, 0.95, 1.0, 1.0))
			canvas.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color.WHITE, 1.0)

		if is_instance_valid(_cached_trib):
			var rel_t := world_to_radar_norm(_cached_trib.global_position)
			if rel_t.length() <= 0.95:
				var t_pt := c + rel_t * tex_r
				canvas.draw_circle(t_pt, 4.6, Color(0.78, 0.42, 1.0, 0.96))
				canvas.draw_arc(t_pt, 5.5, 0.0, TAU, 16, Color(1.0, 0.9, 0.5, 0.85), 1.0)

	# 5. NPC (chỉ vẽ trong tầm radar)
	for npc in tree.get_nodes_in_group("npc"):
		if is_instance_valid(npc) and npc is Node3D and (npc as Node3D).visible:
			var rel_n := world_to_radar_norm((npc as Node3D).global_position)
			if rel_n.length() <= 0.92:
				var n_pt := c + rel_n * tex_r
				canvas.draw_circle(n_pt, 3.4, Color(0.35, 1.0, 0.68, 0.98))
				canvas.draw_arc(n_pt, 3.8, 0.0, TAU, 12, Color(0.05, 0.12, 0.10, 0.9), 1.0)

	# 6. Đạo Hữu Online
	for rp in tree.get_nodes_in_group("remote_player"):
		if is_instance_valid(rp) and rp is Node3D and (rp as Node3D).visible:
			var rel_r := world_to_radar_norm((rp as Node3D).global_position)
			if rel_r.length() <= 0.94:
				canvas.draw_circle(c + rel_r * tex_r, 3.6, Color(0.35, 0.78, 1.0, 1.0))

	# 7. Quái Vật & Boss (Quái thường chỉ vẽ trong tầm radar; Boss Thế Giới luôn hiển thị chỉ hướng kể cả khi ngủ xa >48m!)
	var pulse_r: float = 5.0 + sin(_pulse_t) * 1.2
	var wb_drawn := false
	for mob in tree.get_nodes_in_group("monster"):
		if not is_instance_valid(mob) or not (mob is Node3D):
			continue
		var m3 := mob as Node3D
		if m3.get("current_state") == 6:
			continue
		var is_wb: bool = (m3.get("is_world_boss") == true)
		var is_king: bool = (m3.get("is_corner_king") == true)
		if is_wb:
			wb_drawn = true
			var m_pt := c + world_to_radar_offset(m3.global_position, tex_r, true)
			canvas.draw_circle(m_pt, pulse_r + 1.8, Color(1.0, 0.18, 0.14, 0.52))
			canvas.draw_circle(m_pt, 4.6, Color(1.0, 0.88, 0.22, 1.0))
			canvas.draw_arc(m_pt, 5.2, 0.0, TAU, 16, Color(0.95, 0.15, 0.12, 1.0), 1.4)
			continue
		var rel_m := world_to_radar_norm(m3.global_position)
		if rel_m.length() > 0.92:
			continue
		if not is_king and not m3.visible:
			continue
		var m_pt2 := c + rel_m * tex_r
		if is_king:
			canvas.draw_circle(m_pt2, pulse_r, Color(1.0, 0.48, 0.12, 0.45))
			canvas.draw_circle(m_pt2, 3.8, Color(1.0, 0.75, 0.18, 1.0))
		else:
			canvas.draw_circle(m_pt2, 2.3, Color(0.96, 0.24, 0.22, 0.90))

	# Dự phòng trên Đại Đảo: nếu Boss chưa spawn/đang hồi sinh, vẫn đánh dấu hướng Tâm Thiên Ma Huyết Đài (0, 3.65, 0)
	if not wb_drawn and _current_island_id == "great_island":
		var boss_pt := c + world_to_radar_offset(Vector3(0.0, 3.65, 0.0), tex_r, true)
		canvas.draw_circle(boss_pt, 4.2, Color(0.85, 0.22, 0.20, 0.78))
		canvas.draw_arc(boss_pt, 5.0, 0.0, TAU, 14, Color(1.0, 0.78, 0.28, 0.85), 1.2)

	# 8. Mũi tên Kim Kiếm của Nhân Vật ở chính tâm xoay chuẩn theo hướng di chuyển màn hình
	var fwd := get_player_radar_forward()
	var right := Vector2(-fwd.y, fwd.x)
	var arrow_shadow := PackedVector2Array([
		c + fwd * 8.2,
		c - fwd * 5.2 + right * 5.2,
		c - fwd * 2.2,
		c - fwd * 5.2 - right * 5.2
	])
	canvas.draw_colored_polygon(arrow_shadow, Color(0.03, 0.05, 0.08, 0.88))
	var arrow := PackedVector2Array([
		c + fwd * 7.0,
		c - fwd * 4.2 + right * 4.2,
		c - fwd * 1.8,
		c - fwd * 4.2 - right * 4.2
	])
	canvas.draw_colored_polygon(arrow, Color(1.0, 0.96, 0.52, 1.0))
