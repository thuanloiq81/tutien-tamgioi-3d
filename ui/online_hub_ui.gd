extends CanvasLayer
# ==============================================================================
# ONLINE HUB UI — Minimap + Bản Đồ Lớn [N] + Chế Độ PK + Dock 7 Tính Năng Online
# (Đạo Hữu/Chat Riêng, Thế Lực/Bang Phái, Hòm Thư, Giao Dịch 1-1, Xem Thông Tin,
#  Bảng Xếp Hạng, Phúc Lợi/Điểm Danh, Danh Hiệu & Thành Tựu, Cài Đặt [ESC])
# ==============================================================================

class MinimapCanvas extends Control:
	var is_full_map: bool = false
	var current_island_id: String = "tien_thanh"
	var world_range: float = 75.0
	var full_map_ortho_h: float = 220.0
	var default_ortho_h: float = 220.0
	var min_zoom_ortho: float = 45.0
	var max_zoom_ortho: float = 260.0
	var cam_height_y: float = 160.0
	var cam_far_dist: float = 380.0
	var island_barrier_r: float = 101.0
	var _sub_vp: SubViewport = null
	var _top_cam: Camera3D = null
	var _cam_right_xz: Vector3 = Vector3(-1.0, 0.0, 0.0)
	var _cam_fwd_xz: Vector3 = Vector3(0.0, 0.0, 1.0)
	var _render_accum: float = 1.0
	var _pulse_t: float = 0.0
	var _cached_sc_id: int = 0
	var _cached_portal: Node3D = null
	var _cached_trib: Node3D = null
	var _cached_gather_grps: Array[Node] = []
	var _last_vp_ortho: float = -1.0
	var _last_vp_center: Vector3 = Vector3(99999.0, 0.0, 99999.0)

	func _ready() -> void:
		clip_contents = true
		if is_full_map:
			mouse_filter = Control.MOUSE_FILTER_STOP
		if is_full_map and DisplayServer.get_name() != "headless":
			_setup_fullmap_viewport()

	func configure_for_island(island_id: String) -> void:
		current_island_id = island_id if not island_id.is_empty() else "tien_thanh"
		var info := BiCanhConfig.get_map_bounds_info(current_island_id)
		default_ortho_h = float(info.get("fullmap_ortho_h", 220.0))
		min_zoom_ortho = float(info.get("min_zoom", 45.0))
		max_zoom_ortho = float(info.get("max_zoom", 300.0))
		cam_height_y = float(info.get("cam_y", 160.0))
		cam_far_dist = float(info.get("cam_far", 380.0))
		island_barrier_r = float(info.get("island_radius", 101.0))
		world_range = float(info.get("radar_range", 68.0))
		full_map_ortho_h = default_ortho_h
		if is_instance_valid(_top_cam):
			_top_cam.far = cam_far_dist
		_render_accum = 1.0

	func adjust_zoom(factor: float) -> void:
		full_map_ortho_h = clampf(full_map_ortho_h * factor, min_zoom_ortho, max_zoom_ortho)
		_render_accum = 1.0

	func reset_zoom() -> void:
		full_map_ortho_h = default_ortho_h
		_render_accum = 1.0

	func _gui_input(event: InputEvent) -> void:
		if not is_full_map:
			return
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				adjust_zoom(0.84)
				accept_event()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				adjust_zoom(1.18)
				accept_event()

	func _setup_fullmap_viewport() -> void:
		_sub_vp = SubViewport.new()
		_sub_vp.name = "FullMapTerrainVP"
		_sub_vp.size = Vector2i(512, 320)
		_sub_vp.transparent_bg = true
		_sub_vp.handle_input_locally = false
		_sub_vp.gui_disable_input = true
		_sub_vp.positional_shadow_atlas_size = 0
		_sub_vp.msaa_3d = Viewport.MSAA_DISABLED
		_sub_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		_sub_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(_sub_vp)

		_top_cam = Camera3D.new()
		_top_cam.name = "FullMapTopCamera3D"
		_top_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_top_cam.keep_aspect = Camera3D.KEEP_HEIGHT
		_top_cam.size = full_map_ortho_h
		_top_cam.cull_mask = 1 # Ẩn vòm kết giới layer 2 để nhìn rõ toàn bộ địa hình 1.000m / Tiên Thành
		_top_cam.near = 0.5
		_top_cam.far = cam_far_dist
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.98, 0.98, 1.0)
		env.ambient_light_energy = 1.18
		env.fog_enabled = false
		env.glow_enabled = false
		_top_cam.environment = env
		_sub_vp.add_child(_top_cam)
		_top_cam.current = true

	func _sync_camera_and_basis() -> void:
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
			_cam_fwd_xz = Vector3(0.0, 0.0, 1.0)
			_cam_right_xz = Vector3(-1.0, 0.0, 0.0)

		if is_instance_valid(_sub_vp):
			if _sub_vp.world_3d != vp.world_3d:
				_sub_vp.world_3d = vp.world_3d
			if size.x > 64.0 and size.y > 64.0:
				var scale_cap: float = minf(1.0, minf(960.0 / size.x, 640.0 / size.y))
				var want_w: int = maxi(256, int(round(size.x * scale_cap)))
				var want_h: int = maxi(180, int(round(size.y * scale_cap)))
				if _sub_vp.size != Vector2i(want_w, want_h):
					_sub_vp.size = Vector2i(want_w, want_h)
		if is_instance_valid(_top_cam):
			_top_cam.size = full_map_ortho_h
			_top_cam.far = cam_far_dist
			var cam_center := Vector3(0.0, cam_height_y, 0.0)
			if full_map_ortho_h < default_ortho_h * 0.88:
				var players := get_tree().get_nodes_in_group("player")
				if players.size() > 0 and players[0] is Node3D:
					var pp: Vector3 = (players[0] as Node3D).global_position
					cam_center = Vector3(pp.x, cam_height_y, pp.z)
			var b := Basis(_cam_right_xz, _cam_fwd_xz, Vector3.UP)
			_top_cam.global_transform = Transform3D(b, cam_center)

	func _world_to_canvas_ex(wpos: Vector3, p_pos: Vector3, center: Vector2, radius: float, clamp_edge: bool) -> Dictionary:
		if is_full_map and size.y > 10.0:
			var aspect: float = maxf(0.5, size.x / size.y)
			var half_h: float = full_map_ortho_h * 0.5
			var half_w: float = half_h * aspect
			var ref_pos: Vector3 = Vector3.ZERO
			if full_map_ortho_h < default_ortho_h * 0.88:
				ref_pos = Vector3(p_pos.x, 0.0, p_pos.z)
			var diff_m: Vector3 = wpos - ref_pos
			var raw_x: float = diff_m.dot(_cam_right_xz) / maxf(1.0, half_w)
			var raw_y: float = -diff_m.dot(_cam_fwd_xz) / maxf(1.0, half_h)
			var inside: bool = (absf(raw_x) <= 0.98 and absf(raw_y) <= 0.98)
			var nx: float = clampf(raw_x, -0.96, 0.96) if clamp_edge else raw_x
			var ny: float = clampf(raw_y, -0.96, 0.96) if clamp_edge else raw_y
			return {"pt": Vector2(size.x * (0.5 + nx * 0.5), size.y * (0.5 + ny * 0.5)), "inside": inside}
		var diff: Vector3 = wpos - p_pos
		var rel := Vector2(diff.dot(_cam_right_xz), -diff.dot(_cam_fwd_xz)) * ((radius * 0.88) / maxf(1.0, world_range))
		var inside2: bool = rel.length() <= radius - 6.0
		if clamp_edge and not inside2:
			rel = rel.normalized() * (radius - 6.0)
		return {"pt": center + rel, "inside": inside2}

	func _world_to_canvas(wpos: Vector3, p_pos: Vector3, center: Vector2, radius: float) -> Vector2:
		return _world_to_canvas_ex(wpos, p_pos, center, radius, true)["pt"]

	func _sync_scene_caches(sc: Node) -> void:
		if not is_instance_valid(sc):
			return
		var sid: int = sc.get_instance_id()
		if sid == _cached_sc_id:
			return
		_cached_sc_id = sid
		_cached_portal = sc.find_child("CongDichChuyen3D", true, false) as Node3D
		_cached_trib = sc.find_child("LoiKiepDai3D", true, false) as Node3D
		_cached_gather_grps.clear()
		for grp_name in ["=== MO_KHAI_THAC_TAI_NGUYEN_3D ===", "=== MO_KHAI_THAC_5_VUNG ==="]:
			var gg := sc.find_child(grp_name, true, false)
			if gg:
				_cached_gather_grps.append(gg)
		_last_vp_ortho = -1.0

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_pulse_t += delta * 4.0
		_render_accum += delta
		var iv: float = 0.28 if UITheme.is_mobile() else 0.16
		if _render_accum < iv:
			return
		_render_accum = 0.0
		_sync_camera_and_basis()
		if is_instance_valid(_sub_vp) and is_instance_valid(_top_cam):
			var cam_pos_now := _top_cam.global_position
			if absf(full_map_ortho_h - _last_vp_ortho) > 0.5 or cam_pos_now.distance_squared_to(_last_vp_center) > 4.0:
				_last_vp_ortho = full_map_ortho_h
				_last_vp_center = cam_pos_now
				_sub_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.5 - 4.0
		if is_full_map:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.08, 0.15, 0.96), true)
			if is_instance_valid(_sub_vp):
				var tex := _sub_vp.get_texture()
				if tex:
					draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
			# Lưới tọa độ mờ
			for i in range(1, 6):
				var gx := size.x * float(i) / 6.0
				var gy := size.y * float(i) / 6.0
				draw_line(Vector2(gx, 0), Vector2(gx, size.y), Color(0.92, 0.84, 0.52, 0.14), 1.0)
				draw_line(Vector2(0, gy), Vector2(size.x, gy), Color(0.92, 0.84, 0.52, 0.14), 1.0)
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.95, 0.80, 0.38, 0.95), false, 2.0)
		else:
			draw_circle(center, radius, Color(0.06, 0.10, 0.17, 0.88))
			draw_arc(center, radius, 0.0, TAU, 48, Color(0.95, 0.78, 0.35, 0.95), 2.2, true)
			draw_arc(center, radius * 0.55, 0.0, TAU, 36, Color(0.5, 0.7, 0.9, 0.18), 1.0, true)

		var tree := get_tree()
		if not tree or not tree.current_scene:
			return
		var sc := tree.current_scene
		var players := tree.get_nodes_in_group("player")
		if players.is_empty() or not (players[0] is Node3D):
			return
		var p := players[0] as Node3D
		var p_pos := p.global_position

		var draw_marker := func(wpos: Vector3, col: Color, dot_r: float, is_diamond: bool = false, clamp_edge: bool = false):
			var proj := _world_to_canvas_ex(wpos, p_pos, center, radius, clamp_edge)
			if not clamp_edge and not bool(proj["inside"]):
				return
			var pt: Vector2 = proj["pt"]
			if is_diamond:
				var pts := PackedVector2Array([
					pt + Vector2(0, -dot_r), pt + Vector2(dot_r, 0),
					pt + Vector2(0, dot_r), pt + Vector2(-dot_r, 0)
				])
				draw_colored_polygon(pts, col)
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color.WHITE, 1.2)
			else:
				draw_circle(pt, dot_r + 1.0, Color(0.02, 0.03, 0.06, 0.84))
				draw_circle(pt, dot_r, col)

		# 0. Vòng Kết Giới & Địa Danh phân vùng chuẩn tỉ lệ thật trên Bản Đồ Lớn
		if is_full_map and size.y > 10.0:
			var px_per_m: float = size.y / maxf(1.0, full_map_ortho_h)
			var o_pt: Vector2 = _world_to_canvas_ex(Vector3.ZERO, p_pos, center, radius, false)["pt"]
			var barrier_px: float = island_barrier_r * px_per_m
			draw_arc(o_pt, barrier_px, 0.0, TAU, 72, Color(0.55, 0.90, 1.0, 0.42), 2.0, true)
			var fnt := ThemeDB.fallback_font
			if current_island_id == "great_island":
				# Vòng Sân Boss Thế Giới R=32m đúng tỉ lệ thực tế tại tâm (0,0)
				var boss_px: float = maxf(8.0, 32.0 * px_per_m)
				draw_circle(o_pt, boss_px, Color(0.52, 0.14, 0.16, 0.28))
				draw_arc(o_pt, boss_px, 0.0, TAU, 32, Color(1.0, 0.45, 0.30, 0.85), 1.8, true)
				if fnt:
					var loc_m := get_node_or_null("/root/Loc")
					var zones: Array[Array] = [
						[Vector3(-220.0, 0.0, 220.0), loc_m.call("t", "OH_MAP_PLAINS") if (loc_m and loc_m.has_method("t")) else "ĐỒNG BẰNG", Color(0.56, 0.98, 0.56)],
						[Vector3(-220.0, 0.0, -220.0), loc_m.call("t", "OH_MAP_FOREST") if (loc_m and loc_m.has_method("t")) else "RỪNG RẬM", Color(0.35, 0.94, 0.64)],
						[Vector3(220.0, 0.0, -220.0), loc_m.call("t", "OH_MAP_SWAMP") if (loc_m and loc_m.has_method("t")) else "ĐẦM LẦY", Color(0.76, 0.92, 0.45)],
						[Vector3(220.0, 0.0, 220.0), loc_m.call("t", "OH_MAP_DESERT") if (loc_m and loc_m.has_method("t")) else "SA MẠC", Color(1.0, 0.84, 0.44)],
						[Vector3(0.0, 3.65, 0.0), loc_m.call("t", "OH_MAP_WB") if (loc_m and loc_m.has_method("t")) else "BOSS THẾ GIỚI", Color(1.0, 0.42, 0.34)],
					]
					for zinfo in zones:
						var zp := _world_to_canvas_ex(zinfo[0], p_pos, center, radius, false)
						if bool(zp["inside"]):
							var zpt: Vector2 = zp["pt"] + Vector2(-42.0, -10.0)
							draw_string_outline(fnt, zpt, String(zinfo[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0.02, 0.04, 0.08, 0.92))
							draw_string(fnt, zpt, String(zinfo[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, zinfo[2])
			elif current_island_id == "tien_thanh":
				var wall_px: float = 74.0 * px_per_m
				draw_arc(o_pt, wall_px, 0.0, TAU, 48, Color(0.92, 0.84, 0.62, 0.45), 1.5, true)
				if fnt:
					var loc_t := get_node_or_null("/root/Loc")
					var marks: Array[Array] = [
						[Vector3(0.0, 6.5, -49.0), loc_t.call("t", "OH_MAP_HALL") if (loc_t and loc_t.has_method("t")) else "ĐẠI ĐIỆN", Color(1.0, 0.90, 0.45)],
						[Vector3(0.0, 0.0, 0.0), loc_t.call("t", "OH_MAP_PLAZA") if (loc_t and loc_t.has_method("t")) else "QUẢNG TRƯỜNG", Color(0.90, 0.96, 1.0)],
						[Vector3(-42.0, 0.25, 30.0), loc_t.call("t", "OH_MAP_CULT") if (loc_t and loc_t.has_method("t")) else "TU LUYỆN", Color(0.50, 1.0, 0.85)],
						[Vector3(42.0, 1.8, 30.0), loc_t.call("t", "OH_MAP_TRIB") if (loc_t and loc_t.has_method("t")) else "ĐỘ KIẾP", Color(0.78, 0.56, 1.0)],
						[Vector3(22.0, 2.4, 40.0), loc_t.call("t", "OH_MAP_ARENA") if (loc_t and loc_t.has_method("t")) else "LÔI ĐÀI", Color(1.0, 0.68, 0.38)],
					]
					for mk in marks:
						var mp := _world_to_canvas_ex(mk[0], p_pos, center, radius, false)
						if bool(mp["inside"]):
							var mpt: Vector2 = mp["pt"] + Vector2(-34.0, -8.0)
							draw_string_outline(fnt, mpt, String(mk[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0.02, 0.04, 0.08, 0.92))
							draw_string(fnt, mpt, String(mk[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, mk[2])

		# 1. Mỏ tài nguyên (Xanh lá — dùng cache scene thay vì find_child mỗi lần vẽ!)
		_sync_scene_caches(sc)
		var g_seen: Dictionary = {}
		var g_dot: float = 2.4 if (is_full_map and current_island_id == "great_island") else (3.4 if is_full_map else 2.5)
		for g in tree.get_nodes_in_group("gather_nodes"):
			if is_instance_valid(g) and g is Node3D and not bool(g.get("is_depleted")):
				g_seen[g.get_instance_id()] = true
				draw_marker.call((g as Node3D).global_position, Color(0.30, 0.96, 0.50, 0.85), g_dot, false, false)
		for gather_grp in _cached_gather_grps:
			if is_instance_valid(gather_grp):
				for g in gather_grp.get_children():
					if g is Node3D and not g_seen.has(g.get_instance_id()) and not bool(g.get("is_depleted")):
						draw_marker.call((g as Node3D).global_position, Color(0.30, 0.96, 0.50, 0.85), g_dot, false, false)

		# 2. Cổng Truyền Tống (Thoi Xanh Ngọc — luôn giữ trên viền khi zoom) & Lôi Kiếp Đài
		if is_instance_valid(_cached_portal):
			draw_marker.call(_cached_portal.global_position, Color(0.22, 0.95, 1.0), 7.2 if is_full_map else 4.2, true, true)
		if is_instance_valid(_cached_trib):
			var tp := _world_to_canvas_ex(_cached_trib.global_position, p_pos, center, radius, false)
			if bool(tp["inside"]):
				var t_pt: Vector2 = tp["pt"]
				draw_circle(t_pt, 6.2, Color(0.76, 0.38, 1.0, 0.96))
				draw_arc(t_pt, 7.2, 0.0, TAU, 20, Color(1.0, 0.90, 0.45, 0.95), 1.5, true)

		# 3. NPC (Xanh ngọc-vàng nổi bật)
		for npc in tree.get_nodes_in_group("npc"):
			if npc is Node3D and (npc as Node3D).visible:
				draw_marker.call((npc as Node3D).global_position, Color(1.0, 0.90, 0.28), 4.8 if is_full_map else 3.0, false, false)

		# 4. Đạo Hữu Online (Lam ngọc)
		for rp in tree.get_nodes_in_group("remote_player"):
			if is_instance_valid(rp) and rp is Node3D and (rp as Node3D).visible:
				draw_marker.call((rp as Node3D).global_position, Color(0.35, 0.78, 1.0), 4.6 if is_full_map else 3.4, false, false)

		# 5. Quái vật / Vương Thú / Boss Thế Giới (trên Bản Đồ Lớn hiển thị cả Boss & quái đang sleep xa >48m!)
		var pulse_r: float = 6.8 + sin(_pulse_t) * 1.4
		var wb_drawn := false
		var mob_dot: float = 2.2 if (is_full_map and current_island_id == "great_island") else (3.6 if is_full_map else 2.6)
		for m in tree.get_nodes_in_group("monster"):
			if not is_instance_valid(m) or not (m is Node3D):
				continue
			if m.get("current_state") == 6:
				continue
			var is_wb: bool = (m.get("is_world_boss") == true)
			var is_king: bool = (m.get("is_corner_king") == true)
			if not is_full_map and not is_wb and not (m as Node3D).visible:
				continue
			var mp := _world_to_canvas_ex((m as Node3D).global_position, p_pos, center, radius, is_wb)
			if not is_wb and not bool(mp["inside"]):
				continue
			var m_pt: Vector2 = mp["pt"]
			if is_wb:
				wb_drawn = true
				draw_circle(m_pt, pulse_r + 2.4, Color(1.0, 0.20, 0.16, 0.52))
				draw_circle(m_pt, 6.2, Color(1.0, 0.88, 0.22, 1.0))
				draw_arc(m_pt, 7.0, 0.0, TAU, 18, Color(0.95, 0.16, 0.14, 1.0), 1.8, true)
			elif is_king:
				draw_circle(m_pt, pulse_r * 0.78, Color(1.0, 0.50, 0.12, 0.42))
				draw_circle(m_pt, 4.4, Color(1.0, 0.78, 0.20, 1.0))
			else:
				draw_circle(m_pt, mob_dot, Color(0.98, 0.26, 0.24, 0.82))

		if not wb_drawn and current_island_id == "great_island":
			var b_pt: Vector2 = _world_to_canvas_ex(Vector3(0.0, 3.65, 0.0), p_pos, center, radius, true)["pt"]
			draw_circle(b_pt, 5.4, Color(0.90, 0.22, 0.20, 0.82))
			draw_arc(b_pt, 6.5, 0.0, TAU, 16, Color(1.0, 0.82, 0.28, 0.90), 1.5, true)

		# 6. Người chơi (Mũi tên vàng kim xoay đúng hướng màn hình)
		var p_pt := _world_to_canvas(p_pos, p_pos, center, radius)
		var p_fwd_3d := Vector3(sin(p.rotation.y), 0.0, cos(p.rotation.y))
		var fwd := Vector2(p_fwd_3d.dot(_cam_right_xz), -p_fwd_3d.dot(_cam_fwd_xz))
		if fwd.length_squared() < 0.001:
			fwd = Vector2(0.0, -1.0)
		else:
			fwd = fwd.normalized()
		var right := Vector2(-fwd.y, fwd.x)
		var arrow_shadow := PackedVector2Array([
			p_pt + fwd * 9.5, p_pt - fwd * 6.0 + right * 6.0,
			p_pt - fwd * 2.5, p_pt - fwd * 6.0 - right * 6.0
		])
		draw_colored_polygon(arrow_shadow, Color(0.02, 0.03, 0.06, 0.92))
		var arrow := PackedVector2Array([
			p_pt + fwd * 8.2, p_pt - fwd * 4.8 + right * 4.8,
			p_pt - fwd * 2.0, p_pt - fwd * 4.8 - right * 4.8
		])
		draw_colored_polygon(arrow, Color(1.0, 0.96, 0.42))

var root_ctrl: Control
var duel_banner: PanelContainer
var duel_banner_lbl: Label

var dock_btns: Dictionary = {} # key -> Button
var dock_badges: Dictionary = {} # key -> Label
var _drawer_grid: GridContainer = null
var _drawer_toggle_btn: Button = null
var _drawer_total_badge: Label = null
var _drawer_expanded: bool = true
var modal_overlay: ColorRect
var modal_panel: PanelContainer
var modal_title: Label
var modal_body: VBoxContainer
var modal_feedback: Label
var modal_close_btn: Button = null
var active_modal: String = ""
var active_subtab: String = ""
var current_inspect_profile: Dictionary = {}
var online_icon_dock: PanelContainer = null

const DOCK_LOC_MAP: Dictionary = {
	"bag": ["OH_DOCK_BAG", "OH_DOCK_BAG_TIP"],
	"quest": ["OH_DOCK_QUEST", "OH_DOCK_QUEST_TIP"],
	"mount": ["OH_DOCK_MOUNT", "OH_DOCK_MOUNT_TIP"],
	"friends": ["OH_DOCK_FRIENDS", "OH_DOCK_FRIENDS_TIP"],
	"guild": ["OH_DOCK_GUILD", "OH_DOCK_GUILD_TIP"],
	"mail": ["OH_DOCK_MAIL", "OH_DOCK_MAIL_TIP"],
	"leaderboard": ["OH_DOCK_RANK", "OH_DOCK_RANK_TIP"],
	"welfare": ["OH_DOCK_WELFARE", "OH_DOCK_WELFARE_TIP"],
	"titles": ["OH_DOCK_TITLES", "OH_DOCK_TITLES_TIP"],
	"craft_dan": ["OH_DOCK_DAN", "OH_DOCK_DAN_TIP"],
	"craft_khi": ["OH_DOCK_KHI", "OH_DOCK_KHI_TIP"],
	"craft_tran": ["OH_DOCK_TRAN", "OH_DOCK_TRAN_TIP"],
	"guide": ["OH_DOCK_GUIDE", "OH_DOCK_GUIDE_TIP"],
	"settings": ["OH_DOCK_SET", "OH_DOCK_SET_TIP"],
}

func _lt(key: String, fallback: String = "", args: Array = []) -> String:
	var loc = get_node_or_null("/root/Loc")
	if loc and loc.has_method("t"):
		var r: String = str(loc.call("t", key, args))
		if not r.is_empty() and r != key:
			return r
	var out: String = fallback if not fallback.is_empty() else key
	for i in range(args.size()):
		out = out.replace("{%d}" % i, str(args[i]))
	return out

func _ltx(text: String) -> String:
	var loc = get_node_or_null("/root/Loc")
	if loc and loc.has_method("tx"):
		return str(loc.call("tx", text))
	return text

func _refresh_hud_chrome_localization() -> void:
	if is_instance_valid(_drawer_toggle_btn):
		_drawer_toggle_btn.text = _lt("OH_DRAWER_COLLAPSE", "✕ Thu Gọn") if _drawer_expanded else _lt("OH_DRAWER_EXPAND", "☰ Tính Năng")
		_drawer_toggle_btn.tooltip_text = _lt("OH_DRAWER_TIP", "Mở rộng / Thu gọn Bảng Tính Năng, Bách Nghệ & Hướng Dẫn")
	for k in dock_btns.keys():
		var b := dock_btns[k] as Button
		if is_instance_valid(b) and DOCK_LOC_MAP.has(k):
			var pair: Array = DOCK_LOC_MAP[k]
			b.text = _lt(str(pair[0]), b.text)
			b.tooltip_text = _lt(str(pair[1]), b.tooltip_text)
	if is_instance_valid(modal_close_btn):
		modal_close_btn.tooltip_text = _lt("OH_CLOSE_TIP", "Đóng")

func _on_language_changed(_lang: String) -> void:
	_refresh_hud_chrome_localization()
	_apply_drawer_state()
	if modal_overlay and modal_overlay.visible and not active_modal.is_empty():
		_render_modal()

func _ready() -> void:
	layer = 50
	_build_hud_chrome()
	_build_modal_shell()
	Global.register_focusable_ui(self, modal_panel)

	var sm := get_node_or_null("/root/SocialManager")
	if sm:
		sm.social_updated.connect(_on_data_changed)
		sm.guild_updated.connect(_on_data_changed)
		sm.mail_updated.connect(_on_data_changed)
		sm.inspect_requested.connect(_on_inspect_requested)

	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if osm:
		osm.welfare_updated.connect(_on_data_changed)
		osm.title_changed.connect(func(_t): _on_data_changed())
		osm.duel_state_changed.connect(_on_duel_state_changed)

	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_signal("language_changed") and not loc.language_changed.is_connected(_on_language_changed):
		loc.language_changed.connect(_on_language_changed)

	_refresh_dock_badges()
	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(_relayout_modal_shell):
		vp.size_changed.connect(_relayout_modal_shell)

func _close_other_open_autoload_window() -> bool:
	var qm := get_node_or_null("/root/QuestManager")
	if qm:
		var q_panel = qm.get("ui_panel")
		if is_instance_valid(q_panel) and (q_panel as Control).visible:
			if qm.has_method("close_quest_ui"):
				qm.call("close_quest_ui")
			else:
				(q_panel as Control).visible = false
			return true
	var sm := get_node_or_null("/root/SectManager")
	if sm:
		var s_win = sm.get("window")
		if is_instance_valid(s_win) and (s_win as Control).visible:
			if sm.has_method("close_ui"):
				sm.call("close_ui")
			else:
				(s_win as Control).visible = false
			return true
	var ph := get_node_or_null("/root/PartyHUB")
	if ph:
		var p_panel = ph.get("panel")
		if is_instance_valid(p_panel) and (p_panel as Control).visible:
			(p_panel as Control).visible = false
			return true
	return false

func _input(event: InputEvent) -> void:
	if Global.is_hotkey_blocked():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if modal_overlay and modal_overlay.visible:
				close_modal()
				get_viewport().set_input_as_handled()
			elif _close_other_open_autoload_window():
				get_viewport().set_input_as_handled()
			else:
				open_modal("settings")
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_N:
			_toggle_modal("fullmap")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_O:
			_toggle_modal("friends")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_B:
			_toggle_modal("guild")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_I:
			_toggle_modal("mail")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_L:
			_toggle_modal("leaderboard")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_K:
			_toggle_modal("welfare")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_U:
			_toggle_modal("titles")
			get_viewport().set_input_as_handled()

# ==============================================================================
# HUD CHROME (MINIMAP + PK MODE + COMPACT 7-ICON DOCK)
# ==============================================================================
func _create_corner_badge(btn: Button) -> Label:
	var badge := Label.new()
	badge.name = "UnreadBadge"
	badge.visible = false
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.anchor_top = 0.0
	badge.anchor_bottom = 0.0
	badge.offset_left = -18.0
	badge.offset_right = 3.0
	badge.offset_top = -4.0
	badge.offset_bottom = 14.0
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_font_size_override("font_size", 10)
	badge.add_theme_color_override("font_color", Color.WHITE)
	badge.add_theme_stylebox_override("normal", UITheme.make_bar_style(Color(0.88, 0.16, 0.16, 0.98), Color(1.0, 0.90, 0.55, 0.95), 8, 1, 3, 1))
	btn.add_child(badge)
	return badge

func _open_scene_ui_by_name(node_name: String, scene_path: String) -> void:
	var sc := get_tree().current_scene
	if not sc:
		return
	var ui := sc.get_node_or_null(node_name)
	if not ui:
		ui = sc.find_child(node_name, true, false)
	if not ui and ResourceLoader.exists(scene_path):
		var packed := load(scene_path) as PackedScene
		if packed:
			ui = packed.instantiate()
			ui.name = node_name
			sc.add_child(ui)
	if not ui:
		return
	if ui.has_method("toggle_ui"):
		ui.call("toggle_ui")
	else:
		var p = ui.get("panel")
		if is_instance_valid(p) and p is Control:
			(p as Control).visible = not (p as Control).visible
			if (p as Control).visible:
				if ui is CanvasLayer:
					Global.bring_ui_to_front(ui as CanvasLayer)
				if get_node_or_null("/root/GameSFX"):
					GameSFX.play("equip", -7.0)
				if ui.has_method("refresh_recipe_ui"):
					ui.call("refresh_recipe_ui")

func _toggle_menu_drawer() -> void:
	_drawer_expanded = not _drawer_expanded
	_apply_drawer_state()

func _apply_drawer_state() -> void:
	if is_instance_valid(_drawer_grid):
		_drawer_grid.visible = _drawer_expanded
	if is_instance_valid(_drawer_toggle_btn):
		_drawer_toggle_btn.text = _lt("OH_DRAWER_COLLAPSE", "✕ Thu Gọn") if _drawer_expanded else _lt("OH_DRAWER_EXPAND", "☰ Tính Năng")
	if is_instance_valid(online_icon_dock):
		online_icon_dock.reset_size()
		var w: float = maxf(online_icon_dock.get_combined_minimum_size().x, 126.0)
		# Giữ khoảng cách an toàn 10px bên trái Minimap (Minimap bắt đầu tại -196.0)
		online_icon_dock.offset_right = -206.0
		online_icon_dock.offset_left = -206.0 - w

func _build_hud_chrome() -> void:
	root_ctrl = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	var is_mob_dock: bool = UITheme.is_mobile()
	_drawer_expanded = not is_mob_dock

	# 1. Ngăn Kéo Menu Tính Năng Mở/Gọn (Góc trên-phải, căn sát mép phải thanh Tiền Tệ & cách Minimap 10px)
	var dock_panel := PanelContainer.new()
	dock_panel.name = "OnlineIconDock"
	online_icon_dock = dock_panel
	dock_panel.anchor_left = 1.0
	dock_panel.anchor_right = 1.0
	dock_panel.anchor_top = 0.0
	dock_panel.anchor_bottom = 0.0
	dock_panel.offset_right = -206.0
	dock_panel.offset_top = 48.0
	dock_panel.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(UITheme.GOLD_BRIGHT, UITheme.BG_GLASS_INK, 2, 9, 8))
	UITheme.decorate_xianxia_panel(dock_panel, UITheme.GOLD_BRIGHT, 10.0, false)
	root_ctrl.add_child(dock_panel)

	var dock_vb := VBoxContainer.new()
	dock_vb.add_theme_constant_override("separation", 6)
	dock_panel.add_child(dock_vb)

	var top_hb := HBoxContainer.new()
	top_hb.alignment = BoxContainer.ALIGNMENT_END
	top_hb.add_theme_constant_override("separation", 6)
	dock_vb.add_child(top_hb)

	_drawer_toggle_btn = Button.new()
	_drawer_toggle_btn.name = "BtnDrawerToggle"
	_drawer_toggle_btn.text = _lt("OH_DRAWER_COLLAPSE", "✕ Thu Gọn") if _drawer_expanded else _lt("OH_DRAWER_EXPAND", "☰ Tính Năng")
	_drawer_toggle_btn.tooltip_text = _lt("OH_DRAWER_TIP", "Mở rộng / Thu gọn Bảng Tính Năng, Bách Nghệ & Hướng Dẫn")
	_drawer_toggle_btn.custom_minimum_size = Vector2(114, 44 if is_mob_dock else 34)
	_drawer_toggle_btn.focus_mode = Control.FOCUS_NONE
	_drawer_toggle_btn.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	_drawer_toggle_btn.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	UITheme.apply_gold_button(_drawer_toggle_btn, true, UITheme.GOLD_BRIGHT)
	_drawer_toggle_btn.pressed.connect(_toggle_menu_drawer)
	top_hb.add_child(_drawer_toggle_btn)
	_drawer_total_badge = _create_corner_badge(_drawer_toggle_btn)

	_drawer_grid = GridContainer.new()
	_drawer_grid.columns = 5 if is_mob_dock else 7
	_drawer_grid.add_theme_constant_override("h_separation", 5)
	_drawer_grid.add_theme_constant_override("v_separation", 5)
	dock_vb.add_child(_drawer_grid)

	var btn_sz := Vector2(46, 44) if is_mob_dock else Vector2(44, 40)
	var defs := [
		["bag", "OH_DOCK_BAG", "OH_DOCK_BAG_TIP"],
		["quest", "OH_DOCK_QUEST", "OH_DOCK_QUEST_TIP"],
		["mount", "OH_DOCK_MOUNT", "OH_DOCK_MOUNT_TIP"],
		["friends", "OH_DOCK_FRIENDS", "OH_DOCK_FRIENDS_TIP"],
		["guild", "OH_DOCK_GUILD", "OH_DOCK_GUILD_TIP"],
		["mail", "OH_DOCK_MAIL", "OH_DOCK_MAIL_TIP"],
		["leaderboard", "OH_DOCK_RANK", "OH_DOCK_RANK_TIP"],
		["welfare", "OH_DOCK_WELFARE", "OH_DOCK_WELFARE_TIP"],
		["titles", "OH_DOCK_TITLES", "OH_DOCK_TITLES_TIP"],
		["craft_dan", "OH_DOCK_DAN", "OH_DOCK_DAN_TIP"],
		["craft_khi", "OH_DOCK_KHI", "OH_DOCK_KHI_TIP"],
		["craft_tran", "OH_DOCK_TRAN", "OH_DOCK_TRAN_TIP"],
		["guide", "OH_DOCK_GUIDE", "OH_DOCK_GUIDE_TIP"],
		["settings", "OH_DOCK_SET", "OH_DOCK_SET_TIP"],
	]
	for d in defs:
		var b := Button.new()
		b.text = _lt(str(d[1]))
		b.tooltip_text = _lt(str(d[2]))
		b.custom_minimum_size = btn_sz
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 11 if is_mob_dock else 10)
		b.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		UITheme.apply_gold_button(b, false)
		var key_id: String = d[0]
		b.pressed.connect(func(): _on_drawer_button_pressed(key_id))
		_drawer_grid.add_child(b)
		dock_btns[key_id] = b
		if key_id in ["friends", "mail", "welfare"]:
			dock_badges[key_id] = _create_corner_badge(b)

	_apply_drawer_state.call_deferred()

	# 2. Banner Tỷ Thí 1-1 (căn giữa đỉnh, xếp dưới Marquee để không bao giờ đè nhau)
	duel_banner = PanelContainer.new()
	duel_banner.visible = false
	duel_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	duel_banner.offset_left = -195.0
	duel_banner.offset_right = 195.0
	duel_banner.offset_top = 44.0
	duel_banner.offset_bottom = 78.0
	duel_banner.add_theme_stylebox_override("panel", UITheme.make_xianxia_panel_style(Color(1.0, 0.78, 0.25), Color(0.42, 0.07, 0.08, 0.94), 2, 7, 6))
	UITheme.decorate_xianxia_panel(duel_banner, Color(1.0, 0.85, 0.35), 9.0, false)
	root_ctrl.add_child(duel_banner)

	duel_banner_lbl = Label.new()
	duel_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	duel_banner_lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	duel_banner_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.65))
	duel_banner.add_child(duel_banner_lbl)

func _find_combat_hud() -> Node:
	var sc := get_tree().current_scene
	if not sc:
		return null
	var hud := sc.get_node_or_null("CombatHUD_3D")
	if not hud:
		hud = sc.find_child("CombatHUD_3D", true, false)
	if not hud:
		hud = sc.find_child("CombatHUD3D", true, false)
	return hud

func _on_drawer_button_pressed(key_id: String) -> void:
	match key_id:
		"bag":
			_open_scene_ui_by_name("CharacterUI", "res://ui/character_ui.tscn")
		"quest":
			var qm := get_node_or_null("/root/QuestManager")
			if qm and qm.has_method("toggle_quest_ui"):
				qm.call("toggle_quest_ui")
		"mount":
			var hud := _find_combat_hud()
			if hud and hud.has_method("_toggle_mount_panel"):
				hud.call("_toggle_mount_panel")
		"craft_dan":
			_open_scene_ui_by_name("LuyenDanUI", "res://ui/luyen_dan_ui.tscn")
		"craft_khi":
			_open_scene_ui_by_name("LuyenKhiUI", "res://ui/luyen_khi_ui.tscn")
		"craft_tran":
			_open_scene_ui_by_name("LuyenTranUI", "res://ui/luyen_tran_ui.tscn")
		"guide":
			var hud := _find_combat_hud()
			if hud and hud.has_method("toggle_newbie_guide"):
				hud.call("toggle_newbie_guide")
		_:
			_toggle_modal(key_id)

func _relayout_modal_shell() -> void:
	if not is_instance_valid(modal_panel):
		return
	var vp := get_viewport()
	if not vp:
		return
	var sz: Vector2 = vp.get_visible_rect().size
	if sz.x < 320.0 or sz.y < 240.0:
		return
	var max_w: float = 920.0 if active_modal == "fullmap" else 720.0
	var max_h: float = 590.0 if active_modal == "fullmap" else 510.0
	var wr: float = 0.94 if active_modal == "fullmap" else 0.92
	var hr: float = 0.92 if active_modal == "fullmap" else 0.88
	var mw: float = minf(max_w, floorf(sz.x * wr))
	var mh: float = minf(max_h, floorf(sz.y * hr))
	modal_panel.custom_minimum_size = Vector2(mw, mh)
	modal_panel.size = Vector2(mw, mh)

func _build_modal_shell() -> void:
	modal_overlay = ColorRect.new()
	modal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_overlay.color = Color(0.02, 0.04, 0.08, 0.64)
	modal_overlay.visible = false
	modal_overlay.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close_modal()
	)
	root_ctrl.add_child(modal_overlay)

	var center_c := CenterContainer.new()
	center_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_overlay.add_child(center_c)

	modal_panel = PanelContainer.new()
	modal_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_panel.clip_contents = true
	modal_panel.custom_minimum_size = Vector2(720, 500)
	modal_panel.add_theme_stylebox_override("panel", UITheme.make_ornate_dark_panel_style(18, 16))
	if UITheme.load_ui_tex(UITheme.TEX_FRAME_DARK_GOLD) == null:
		UITheme.decorate_xianxia_panel(modal_panel, UITheme.GOLD_BRIGHT, 14.0, true)
	center_c.add_child(modal_panel)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 8)
	modal_panel.add_child(main_vb)

	var hdr := HBoxContainer.new()
	main_vb.add_child(hdr)

	modal_title = Label.new()
	modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_title.clip_text = true
	modal_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	modal_title.add_theme_font_size_override("font_size", 17)
	modal_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	hdr.add_child(modal_title)

	var btn_close := Button.new()
	UITheme.apply_close_button(btn_close)
	btn_close.tooltip_text = _lt("OH_CLOSE_TIP", "Đóng")
	btn_close.pressed.connect(close_modal)
	modal_close_btn = btn_close
	hdr.add_child(btn_close)
	main_vb.add_child(UITheme.make_header_divider())
	_relayout_modal_shell.call_deferred()

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll_container(scroll)
	main_vb.add_child(scroll)

	modal_body = VBoxContainer.new()
	modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_body.add_theme_constant_override("separation", 8)
	scroll.add_child(modal_body)

	modal_feedback = Label.new()
	modal_feedback.text = ""
	modal_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_feedback.custom_minimum_size = Vector2(0, 18)
	modal_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_feedback.add_theme_font_size_override("font_size", 12)
	modal_feedback.add_theme_color_override("font_color", Color(0.45, 1.0, 0.60))
	main_vb.add_child(modal_feedback)

func _toggle_modal(which: String) -> void:
	if modal_overlay.visible and active_modal == which:
		close_modal()
	else:
		open_modal(which)

func open_modal(which: String, subtab: String = "") -> void:
	var norm_which: String = "fullmap" if which == "map" else which
	active_modal = norm_which
	if not subtab.is_empty():
		active_subtab = subtab
	else:
		match norm_which:
			"friends": active_subtab = "list"
			"guild": active_subtab = "overview"
			"mail": active_subtab = "inbox"
			"leaderboard": active_subtab = "power"
			"welfare": active_subtab = "checkin"
			_: active_subtab = ""
	modal_feedback.text = ""
	_relayout_modal_shell()
	modal_overlay.visible = true
	Global.bring_ui_to_front(self)
	GameSFX.play("equip", -7.0)
	_render_modal()

func close_modal() -> void:
	modal_overlay.visible = false
	active_modal = ""
	layer = 50

func _set_feedback(msg: String, is_err: bool = false) -> void:
	if not is_instance_valid(modal_feedback): return
	modal_feedback.text = msg
	modal_feedback.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42) if is_err else Color(0.45, 1.0, 0.62))

func _on_data_changed() -> void:
	_refresh_dock_badges()
	if modal_overlay and modal_overlay.visible and not active_modal.is_empty():
		_render_modal()

func _on_inspect_requested(profile: Dictionary) -> void:
	current_inspect_profile = profile
	open_modal("inspect")

func _on_duel_state_changed(active: bool, text: String) -> void:
	if is_instance_valid(duel_banner):
		duel_banner.visible = active
		if is_instance_valid(duel_banner_lbl):
			duel_banner_lbl.text = text

func _set_corner_badge(badge: Label, count: int) -> void:
	if not is_instance_valid(badge):
		return
	badge.visible = count > 0
	if count > 0:
		badge.text = "99+" if count > 99 else str(count)

func _refresh_dock_badges() -> void:
	var sm := get_node_or_null("/root/SocialManager")
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var req_c: int = (sm.get("friend_requests") as Array).size() if sm else 0
	var unread: int = sm.get_unread_mail_count() if sm else 0
	var wc: int = osm.get_claimable_welfare_count() if osm else 0
	if dock_badges.has("friends"):
		_set_corner_badge(dock_badges["friends"], req_c)
	if dock_badges.has("mail"):
		_set_corner_badge(dock_badges["mail"], unread)
	if dock_badges.has("welfare"):
		_set_corner_badge(dock_badges["welfare"], wc)
	_set_corner_badge(_drawer_total_badge, req_c + unread + wc)

# ==============================================================================
# RENDER TỪNG MODAL CHỨC NĂNG
# ==============================================================================
func _clear_body() -> void:
	for c in modal_body.get_children():
		c.queue_free()

func _make_card() -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.GOLD_DIM, 1))
	return p

func _add_subtabs(tabs: Array) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	modal_body.add_child(hb)
	var th: float = 42.0 if UITheme.is_mobile() else 34.0
	for t in tabs:
		var b := Button.new()
		b.text = t[1]
		b.custom_minimum_size = Vector2(0, th)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
		UITheme.apply_gold_button(b, active_subtab == t[0])
		var tid: String = t[0]
		b.pressed.connect(func():
			active_subtab = tid
			_render_modal()
		)
		hb.add_child(b)

func _add_social_quick_hub_bar() -> void:
	var social_tabs := [
		["friends", "👥 " + _ltx("Bạn")],
		["guild", "🏯 " + _ltx("Bang")],
		["mail", "✉ " + _ltx("Thư")],
		["leaderboard", "🏆 " + _ltx("BXH")],
		["welfare", "🎁 " + _ltx("Quà")],
		["titles", "👑 " + _ltx("Danh")],
		["settings", "⚙ " + _ltx("Cài Đặt")]
	]
	var sc_bar := ScrollContainer.new()
	sc_bar.custom_minimum_size = Vector2(0, 40 if UITheme.is_mobile() else 34)
	sc_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_bar.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal_body.add_child(sc_bar)
	var hb := HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 5)
	sc_bar.add_child(hb)
	for st in social_tabs:
		var mid: String = st[0]
		var btn := Button.new()
		btn.text = st[1]
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(78, 34 if UITheme.is_mobile() else 28)
		btn.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
		var is_cur: bool = (mid == active_modal)
		UITheme.apply_gold_button(btn, is_cur, UITheme.JADE_ACCENT if is_cur else UITheme.GOLD_DIM)
		btn.pressed.connect(func():
			if mid != active_modal:
				open_modal(mid)
		)
		hb.add_child(btn)

func _render_modal() -> void:
	_clear_body()
	var is_social_tab: bool = active_modal in ["friends", "guild", "mail", "leaderboard", "welfare", "titles", "settings"]
	if is_social_tab:
		_add_social_quick_hub_bar()
	match active_modal:
		"friends": _render_friends()
		"guild": _render_guild()
		"mail": _render_mail()
		"inspect": _render_inspect()
		"leaderboard": _render_leaderboard()
		"welfare": _render_welfare()
		"titles": _render_titles()
		"fullmap", "map": _render_fullmap()
		"settings": _render_settings()
	if is_social_tab:
		var bnav_s := UITheme.build_unified_bottom_nav("hub", func(tid: String):
			if tid != "hub":
				UITheme.navigate_unified_hub(self, tid)
		)
		modal_body.add_child(bnav_s)

# --- 1. ĐẠO HỮU & CHAT RIÊNG ---
func _render_friends() -> void:
	modal_title.text = _lt("OH_FR_TITLE", "👥 ĐẠO HỮU & MẬT NGỮ")
	var sm := get_node_or_null("/root/SocialManager")
	if not sm: return
	_add_subtabs([
		["list", _lt("OH_FR_TAB_LIST", "Đạo Hữu ({0})", [sm.friends.size()])],
		["requests", _lt("OH_FR_TAB_REQ", "Lời Mời ({0})", [sm.friend_requests.size()])],
		["blacklist", _lt("OH_FR_TAB_BLK", "Chặn ({0})", [sm.blacklist.size()])]
	])

	# Thanh thêm bạn nhanh
	var add_hb := HBoxContainer.new()
	add_hb.add_theme_constant_override("separation", 6)
	modal_body.add_child(add_hb)
	var le := LineEdit.new()
	le.placeholder_text = _lt("OH_FR_ADD_PH", "Nhập tên Đạo Hữu để kết bạn (vd: Mộ Dung Tuyết)...")
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_hb.add_child(le)
	var btn_add := Button.new()
	btn_add.text = _lt("OH_FR_BTN_ADD", "+ Kết Bạn")
	UITheme.apply_gold_button(btn_add, true)
	btn_add.pressed.connect(func():
		_set_feedback(_ltx(sm.send_friend_request(le.text)))
		le.clear()
	)
	add_hb.add_child(btn_add)

	if active_subtab == "list":
		if sm.friends.is_empty():
			var l := Label.new(); l.text = _lt("OH_FR_EMPTY", "Chưa có Đạo Hữu nào."); modal_body.add_child(l)
		for f in sm.friends:
			var card := _make_card()
			modal_body.add_child(card)
			var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 6); card.add_child(hb)
			var online_dot := "🟢" if bool(f.get("online", true)) else "⚫"
			var info := Label.new()
			info.text = "%s %s  |  %s · %s" % [online_dot, _ltx(str(f["name"])), _ltx(str(f.get("realm", ""))), _ltx(str(f.get("class", "")))]
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(info)

			var fname: String = str(f["name"])
			var b_w := Button.new(); b_w.text = _lt("OH_FR_BTN_WHISPER", "💬 Mật Ngữ"); UITheme.apply_gold_button(b_w, true)
			b_w.pressed.connect(func():
				close_modal()
				var cs := get_node_or_null("/root/ChatSystem")
				if cs and cs.has_method("start_whisper"): cs.start_whisper(fname)
			)
			hb.add_child(b_w)

			var b_i := Button.new(); b_i.text = _lt("OH_FR_BTN_INSPECT", "👁 Xem"); UITheme.apply_gold_button(b_i, false)
			b_i.pressed.connect(func(): sm.request_inspect(fname))
			hb.add_child(b_i)

			var b_del := Button.new(); b_del.text = "✕"; UITheme.apply_gold_button(b_del, false)
			b_del.tooltip_text = _lt("OH_FR_TIP_REMOVE", "Xóa bạn")
			b_del.pressed.connect(func(): sm.remove_friend(fname))
			hb.add_child(b_del)

	elif active_subtab == "requests":
		if sm.friend_requests.is_empty():
			var l := Label.new(); l.text = _lt("OH_FR_NO_REQ", "Không có lời mời kết bạn nào."); modal_body.add_child(l)
		for r in sm.friend_requests:
			var card := _make_card(); modal_body.add_child(card)
			var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 6); card.add_child(hb)
			var rname: String = str(r["name"])
			var info := Label.new()
			info.text = _lt("OH_FR_REQ_LINE", "✨ {0} ({1} · {2}) muốn kết giao Đạo Hữu", [_ltx(rname), _ltx(str(r.get("realm", ""))), _ltx(str(r.get("class", "")))])
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(info)
			var b_ok := Button.new(); b_ok.text = _lt("OH_FR_ACCEPT", "Đồng Ý"); UITheme.apply_gold_button(b_ok, true)
			b_ok.pressed.connect(func(): sm.accept_friend_request(rname))
			hb.add_child(b_ok)
			var b_no := Button.new(); b_no.text = _lt("OH_FR_DECLINE", "Từ Chối"); UITheme.apply_gold_button(b_no, false)
			b_no.pressed.connect(func(): sm.decline_friend_request(rname))
			hb.add_child(b_no)

	elif active_subtab == "blacklist":
		if sm.blacklist.is_empty():
			var l := Label.new(); l.text = _lt("OH_FR_NO_BLK", "Danh sách chặn đang trống."); modal_body.add_child(l)
		for bn in sm.blacklist:
			var card := _make_card(); modal_body.add_child(card)
			var hb := HBoxContainer.new(); card.add_child(hb)
			var l := Label.new(); l.text = "🚫 " + bn; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(l)
			var b_un := Button.new(); b_un.text = _lt("OH_FR_UNBLOCK", "Bỏ Chặn"); UITheme.apply_gold_button(b_un, false)
			b_un.pressed.connect(func(): sm.unblock_player(bn))
			hb.add_child(b_un)

# --- 2. THẾ LỰC / BANG PHÁI ---
func _render_guild() -> void:
	modal_title.text = _lt("OH_GLD_TITLE", "🏯 THẾ LỰC / BANG PHÁI")
	var sm := get_node_or_null("/root/SocialManager")
	if not sm: return

	if not sm.has_guild():
		var create_card := _make_card(); modal_body.add_child(create_card)
		var cvb := VBoxContainer.new(); cvb.add_theme_constant_override("separation", 6); create_card.add_child(cvb)
		var lbl := Label.new()
		lbl.text = _lt("OH_GLD_CREATE_HDR", "✦ KHAI SƠN LẬP PHÁI (Phí: {0} Linh Thạch · Hiện có: {1} LT)", [sm.GUILD_CREATE_COST, Global.count_all_linh_thach()])
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.custom_minimum_size = Vector2(240, 0)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
		cvb.add_child(lbl)

		var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 6); cvb.add_child(hb)
		var le_name := LineEdit.new(); le_name.placeholder_text = _lt("OH_GLD_NAME_PH", "Tên Thế Lực (vd: Thanh Vân Minh)..."); le_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL; UITheme.apply_input_style(le_name); hb.add_child(le_name)
		var le_tag := LineEdit.new(); le_tag.placeholder_text = _lt("OH_GLD_TAG_PH", "Ký hiệu"); le_tag.custom_minimum_size = Vector2(95, 0); UITheme.apply_input_style(le_tag); hb.add_child(le_tag)
		var btn_c := Button.new(); btn_c.text = _lt("OH_GLD_BTN_CREATE", "Lập Thế Lực"); UITheme.apply_gold_button(btn_c, true)
		btn_c.pressed.connect(func(): _set_feedback(_ltx(sm.create_guild(le_name.text, le_tag.text))))
		hb.add_child(btn_c)

		var lbl2 := Label.new(); lbl2.text = _lt("OH_GLD_JOIN_HDR", "Hoặc gia nhập Thế Lực hiện có:"); lbl2.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0)); modal_body.add_child(lbl2)
		for i in range(sm.rival_guilds.size()):
			var rg: Dictionary = sm.rival_guilds[i]
			var card := _make_card(); modal_body.add_child(card)
			var rhb := HBoxContainer.new(); card.add_child(rhb)
			var rl := Label.new()
			rl.text = _lt("OH_GLD_RIVAL_ROW", "🏯 [{0}] {1}  |  Cấp {2} · {3} TV · Lãnh địa: {4}", [_ltx(str(rg["tag"])), _ltx(str(rg["name"])), int(rg["level"]), int(rg["members"]), _ltx(str(rg["territory"]))])
			rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rl.clip_text = true
			rl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rhb.add_child(rl)
			var idx := i
			var bj := Button.new(); bj.text = _lt("OH_GLD_BTN_JOIN", "Gia Nhập"); UITheme.apply_gold_button(bj, false)
			bj.pressed.connect(func(): _set_feedback(_ltx(sm.join_rival_guild(idx))))
			rhb.add_child(bj)
		return

	var gd: Dictionary = sm.guild_data
	_add_subtabs([
		["overview", _lt("OH_GLD_TAB_OV", "Tổng Quan")],
		["members", _lt("OH_GLD_TAB_MEM", "Thành Viên")],
		["vault", _lt("OH_GLD_TAB_VAULT", "Kho Bang")],
		["war", _lt("OH_GLD_TAB_WAR", "Phúc Lợi & Bang Chiến")]
	])

	if active_subtab == "overview":
		var card := _make_card(); modal_body.add_child(card)
		var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 6); card.add_child(vb)
		var head := Label.new()
		head.text = _lt("OH_GLD_OV_HDR", "🏯 [{0}] {1}  —  Cấp {2}  |  Kinh nghiệm: {3}/{4}  |  Quỹ Bang: {5} LT", [_ltx(str(gd["tag"])), _ltx(str(gd["name"])), int(gd["level"]), int(gd["exp"]), int(gd["max_exp"]), int(gd["fund"])])
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.custom_minimum_size = Vector2(240, 0)
		head.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
		vb.add_child(head)
		var sub := Label.new()
		var guild_buff_on: bool = bool(sm.call("is_guild_daily_buff_active")) if sm.has_method("is_guild_daily_buff_active") else bool(gd.get("buff_active", false))
		var terr_txt: String = _ltx(str(gd.get("territory", "")))
		if terr_txt.is_empty():
			terr_txt = _lt("OH_GLD_NONE", "Chưa có")
		sub.text = _lt("OH_GLD_OV_SUB", "Lãnh địa chiếm giữ: {0}  |  Cống hiến cá nhân: {1}  |  Buff Bang: {2}", [terr_txt, int(gd.get("my_contribution", 0)), (_lt("OH_GLD_BUFF_ON", "Đang kích hoạt (+10% ATK)") if guild_buff_on else _lt("OH_GLD_BUFF_OFF", "Chưa nhận hôm nay"))])
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.custom_minimum_size = Vector2(240, 0)
		vb.add_child(sub)

		var nhb := HBoxContainer.new(); nhb.add_theme_constant_override("separation", 6); vb.add_child(nhb)
		var le_not := LineEdit.new(); le_not.text = _ltx(str(gd.get("notice", ""))); le_not.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nhb.add_child(le_not)
		var b_save := Button.new(); b_save.text = _lt("OH_GLD_SAVE_NOTICE", "Lưu Thông Báo"); UITheme.apply_gold_button(b_save, false)
		b_save.pressed.connect(func(): sm.update_guild_notice(le_not.text); _set_feedback(_lt("OH_GLD_NOTICE_OK", "Đã cập nhật thông báo Thế Lực!")))
		nhb.add_child(b_save)

		var ahb := HBoxContainer.new(); ahb.add_theme_constant_override("separation", 8); vb.add_child(ahb)
		var b_chat := Button.new(); b_chat.text = _lt("OH_GLD_OPEN_CHAT", "💬 Mở Kênh Chat Bang (/bp)"); UITheme.apply_gold_button(b_chat, true)
		b_chat.pressed.connect(func():
			close_modal()
			var cs := get_node_or_null("/root/ChatSystem")
			if cs:
				if cs.is_chat_hidden: cs._toggle_chat_visibility()
				cs._set_channel(cs.Channel.GUILD)
		)
		ahb.add_child(b_chat)
		var b_leave := Button.new(); b_leave.text = _lt("OH_GLD_LEAVE", "Rời Thế Lực"); UITheme.apply_gold_button(b_leave, false)
		b_leave.pressed.connect(func(): sm.leave_guild())
		ahb.add_child(b_leave)

	elif active_subtab == "members":
		for m in gd.get("members", []):
			var card := _make_card(); modal_body.add_child(card)
			var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 6); card.add_child(hb)
			var mname: String = str(m["name"])
			var dot := "🟢" if bool(m.get("online", true)) else "⚫"
			var ml := Label.new()
			ml.text = _lt("OH_GLD_MEM_ROW", "{0} [{1}] {2}  |  {3}  |  Cống hiến: {4}", [dot, _ltx(str(m["role"])), _ltx(mname), _ltx(str(m["realm"])), int(m.get("contrib", 0))])
			ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(ml)
			if mname != Global.player_name:
				var b_up := Button.new(); b_up.text = _lt("OH_GLD_PROMOTE", "Thăng Chức"); UITheme.apply_gold_button(b_up, false)
				b_up.pressed.connect(func():
					var next_r := "Trưởng Lão" if str(m["role"]) == "Đệ Tử" else "Phó Bang"
					_set_feedback(_ltx(sm.set_member_role(mname, next_r)))
				)
				hb.add_child(b_up)
				var b_k := Button.new(); b_k.text = _lt("OH_GLD_KICK", "Trục Xuất"); UITheme.apply_gold_button(b_k, false)
				b_k.pressed.connect(func(): _set_feedback(_ltx(sm.kick_guild_member(mname))))
				hb.add_child(b_k)

	elif active_subtab == "vault":
		var v_lbl := Label.new(); v_lbl.text = _lt("OH_GLD_VAULT_HDR", "📦 KHO BANG (Rút vật phẩm dùng chung):"); v_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38)); modal_body.add_child(v_lbl)
		var vault: Array = gd.get("vault", [])
		if vault.is_empty():
			var el := Label.new(); el.text = _lt("OH_GLD_VAULT_EMPTY", "Kho Bang đang trống."); modal_body.add_child(el)
		for i in range(vault.size()):
			var it: Dictionary = vault[i]
			var card := _make_card(); modal_body.add_child(card)
			var hb := HBoxContainer.new(); card.add_child(hb)
			var l := Label.new(); l.text = "%s x%d (%s)" % [_ltx(str(it.get("name", ""))), int(it.get("count", 1)), _ltx(str(it.get("quality", "")))]; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(l)
			var idx := i
			var bw := Button.new(); bw.text = _lt("OH_GLD_WITHDRAW", "Rút về Túi"); UITheme.apply_gold_button(bw, true)
			bw.pressed.connect(func(): _set_feedback(_ltx(sm.withdraw_from_vault(idx))))
			hb.add_child(bw)

		var d_lbl := Label.new(); d_lbl.text = _lt("OH_GLD_DEPOSIT_HDR", "🎒 CẤT ĐỒ TỪ TÚI VÀO KHO BANG (+25 Cống Hiến):"); d_lbl.add_theme_color_override("font_color", Color(0.65, 0.90, 1.0)); modal_body.add_child(d_lbl)
		var shown := 0
		for i in range(Global.inventory_slots.size()):
			var it = Global.inventory_slots[i]
			if it != null and it is Dictionary and not bool(it.get("is_bound", false)) and str(it.get("type", "")) != "Linh Thạch":
				shown += 1
				if shown > 8: break
				var card := _make_card(); modal_body.add_child(card)
				var hb := HBoxContainer.new(); card.add_child(hb)
				var l := Label.new(); l.text = "%s x%d" % [_ltx(str(it.get("name", ""))), int(it.get("count", 1))]; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(l)
				var slot_i := i
				var bd := Button.new(); bd.text = _lt("OH_GLD_DEPOSIT", "Gửi Kho Bang"); UITheme.apply_gold_button(bd, false)
				bd.pressed.connect(func(): _set_feedback(_ltx(sm.deposit_to_vault(slot_i))))
				hb.add_child(bd)

	elif active_subtab == "war":
		var p_card := _make_card(); modal_body.add_child(p_card)
		var phb := HBoxContainer.new(); phb.add_theme_constant_override("separation", 8); p_card.add_child(phb)
		var b_perk := Button.new(); b_perk.text = _lt("OH_GLD_BTN_PERK", "🎁 Nhận Phúc Lợi & Buff Bang (+10% ATK)"); UITheme.apply_gold_button(b_perk, true)
		b_perk.pressed.connect(func(): _set_feedback(_ltx(sm.claim_guild_daily_perk())))
		phb.add_child(b_perk)
		var b_don := Button.new(); b_don.text = _lt("OH_GLD_BTN_DONATE", "💎 Cống Hiến 200 LT"); UITheme.apply_gold_button(b_don, false)
		b_don.pressed.connect(func(): _set_feedback(_ltx(sm.donate_guild(200))))
		phb.add_child(b_don)

		var w_lbl := Label.new(); w_lbl.text = _lt("OH_GLD_WAR_HDR", "⚔ TRANH ĐOẠT TÀI NGUYÊN / BANG CHIẾN:"); w_lbl.add_theme_color_override("font_color", Color(1.0, 0.55, 0.35)); modal_body.add_child(w_lbl)
		for i in range(sm.rival_guilds.size()):
			var rg: Dictionary = sm.rival_guilds[i]
			var card := _make_card(); modal_body.add_child(card)
			var hb := HBoxContainer.new(); card.add_child(hb)
			var l := Label.new()
			l.text = _lt("OH_GLD_WAR_ROW", "⚔ {0} (Chiếm giữ: {1} · Lực chiến: {2})", [_ltx(str(rg["name"])), _ltx(str(rg["territory"])), int(rg["power"])])
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(l)
			var idx := i
			var b_war := Button.new(); b_war.text = _lt("OH_GLD_DECLARE_WAR", "Tuyên Chiến"); UITheme.apply_gold_button(b_war, true)
			b_war.pressed.connect(func(): _set_feedback(_ltx(sm.challenge_territory(idx))))
			hb.add_child(b_war)

# --- 3. HÒM THƯ (MAIL) ---
func _render_mail() -> void:
	modal_title.text = _lt("OH_MAIL_TITLE", "✉ HÒM THƯ TIÊN GIỚI")
	var sm := get_node_or_null("/root/SocialManager")
	if not sm: return
	_add_subtabs([["inbox", _lt("OH_MAIL_TAB_IN", "Hộp Thư Đến ({0})", [sm.mails.size()])], ["compose", _lt("OH_MAIL_TAB_NEW", "Soạn Thư Mới")]])

	if active_subtab == "inbox":
		var thb := HBoxContainer.new(); thb.add_theme_constant_override("separation", 8); modal_body.add_child(thb)
		var b_all := Button.new(); b_all.text = _lt("OH_MAIL_CLAIM_ALL", "🎁 Nhận Tất Cả"); UITheme.apply_gold_button(b_all, true)
		b_all.pressed.connect(func(): _set_feedback(_lt("OH_MAIL_CLAIMED_CNT", "Đã nhận {0} thư đính kèm!", [sm.claim_all_mails()])))
		thb.add_child(b_all)
		var b_del := Button.new(); b_del.text = _lt("OH_MAIL_DEL_READ", "🗑 Xóa Thư Đã Đọc"); UITheme.apply_gold_button(b_del, false)
		b_del.pressed.connect(func(): sm.delete_read_mails(); _set_feedback(_lt("OH_MAIL_DEL_OK", "Đã dọn sạch thư đã đọc.")))
		thb.add_child(b_del)

		if sm.mails.is_empty():
			var l := Label.new(); l.text = _lt("OH_MAIL_EMPTY", "Hòm thư trống."); modal_body.add_child(l)
		for m in sm.mails:
			var card := _make_card(); modal_body.add_child(card)
			var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 4); card.add_child(vb)
			var mid: int = int(m["id"])
			var claimed: bool = bool(m.get("claimed", true))
			var hdr := Label.new()
			hdr.text = _lt("OH_MAIL_ROW_HDR", "{0} {1}  —  Từ: {2} ({3})", [("📩" if not claimed else "📧"), _ltx(str(m["subject"])), _ltx(str(m["sender"])), str(m.get("date", ""))])
			hdr.add_theme_color_override("font_color", Color(1.0, 0.90, 0.40) if not claimed else Color(0.75, 0.80, 0.88))
			vb.add_child(hdr)
			var body_l := Label.new(); body_l.text = _ltx(str(m["body"])); body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; vb.add_child(body_l)
			var lt: int = int(m.get("linh_thach", 0))
			var items: Array = m.get("items", [])
			if lt > 0 or not items.is_empty():
				var ahb := HBoxContainer.new(); vb.add_child(ahb)
				var al := Label.new(); al.text = _lt("OH_MAIL_ATTACH", "Đính kèm: {0} Linh Thạch, {1} Vật phẩm", [lt, items.size()]); al.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ahb.add_child(al)
				if not claimed:
					var bc := Button.new(); bc.text = _lt("OH_MAIL_CLAIM_ONE", "Nhận Đính Kèm"); UITheme.apply_gold_button(bc, true)
					bc.pressed.connect(func(): _set_feedback(_ltx(sm.claim_mail(mid))))
					ahb.add_child(bc)
				else:
					var dl := Label.new(); dl.text = _lt("OH_MAIL_CLAIMED", "✓ Đã nhận"); dl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55)); ahb.add_child(dl)

	elif active_subtab == "compose":
		var card := _make_card(); modal_body.add_child(card)
		var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); card.add_child(vb)
		var le_to := LineEdit.new(); le_to.placeholder_text = _lt("OH_MAIL_TO_PH", "Tên người nhận (vd: Lâm Thanh Nhi)..."); UITheme.apply_input_style(le_to); vb.add_child(le_to)
		var le_sub := LineEdit.new(); le_sub.placeholder_text = _lt("OH_MAIL_SUB_PH", "Tiêu đề thư..."); UITheme.apply_input_style(le_sub); vb.add_child(le_sub)
		var te_body := TextEdit.new(); te_body.placeholder_text = _lt("OH_MAIL_BODY_PH", "Nội dung thư..."); te_body.custom_minimum_size = Vector2(0, 120); vb.add_child(te_body)
		var b_send := Button.new(); b_send.text = _lt("OH_MAIL_SEND", "✉ Gửi Thư"); b_send.custom_minimum_size = Vector2(0, 42 if UITheme.is_mobile() else 36); UITheme.apply_gold_button(b_send, true)
		b_send.pressed.connect(func():
			_set_feedback(_ltx(sm.send_player_mail(le_to.text, le_sub.text, te_body.text, 0)))
		)
		vb.add_child(b_send)

# --- 4. XEM THÔNG TIN NGƯỜI CHƠI (INSPECT) ---
func _render_inspect() -> void:
	var p := current_inspect_profile
	var pname: String = str(p.get("name", _ltx("Đạo Hữu")))
	var disp_pname: String = _ltx(pname)
	modal_title.text = _lt("OH_INSP_TITLE", "👁 THÔNG TIN TU SĨ: {0}", [disp_pname])

	var card := _make_card(); modal_body.add_child(card)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 6); card.add_child(vb)
	var t_lbl := Label.new(); t_lbl.text = _ltx(str(p.get("title", "✦ Tiên Đạo Sơ Thành ✦"))); t_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35)); vb.add_child(t_lbl)
	var info := Label.new()
	info.text = _lt("OH_INSP_INFO", "Tên: {0}\nCảnh Giới: {1}\nHệ Phái: {2}\nThế Lực: {3}\nChiến Lực: ⚔ {4}", [
		disp_pname, _ltx(str(p.get("realm", ""))), _ltx(str(p.get("class", ""))), _ltx(str(p.get("guild", "Tán Tu"))), int(p.get("power", 0))
	])
	vb.add_child(info)

	var eq: Dictionary = p.get("equip", {})
	var un_eq: String = _lt("OH_INSP_UNEQUIPPED", "Chưa trang bị")
	var eq_l := Label.new()
	eq_l.text = _lt("OH_INSP_GEAR", "Trang Bị (5 Slot + Trận Bàn):\n  • Pháp Bảo: {0}\n  • Nón Mão: {1}\n  • Y Phục: {2}\n  • Phụ Kiện: {3}\n  • Giày: {4}\n  • Trận Bàn: {5}", [
		_ltx(str(eq.get("phap_bao", un_eq))),
		_ltx(str(eq.get("non_mao", un_eq))),
		_ltx(str(eq.get("y_phuc", un_eq))),
		_ltx(str(eq.get("phu_kien", un_eq))),
		_ltx(str(eq.get("giay", un_eq))),
		_ltx(str(eq.get("tran_ban", un_eq)))
	])
	eq_l.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	vb.add_child(eq_l)

	var sm := get_node_or_null("/root/SocialManager")
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var ahb := HBoxContainer.new(); ahb.add_theme_constant_override("separation", 6); modal_body.add_child(ahb)

	var b_fr := Button.new(); b_fr.text = _lt("OH_INSP_ADD_FR", "👥 Kết Bạn"); UITheme.apply_gold_button(b_fr, true)
	b_fr.pressed.connect(func(): if sm: _set_feedback(_ltx(sm.send_friend_request(pname))))
	ahb.add_child(b_fr)

	var b_w := Button.new(); b_w.text = _lt("OH_FR_BTN_WHISPER", "💬 Mật Ngữ"); UITheme.apply_gold_button(b_w, false)
	b_w.pressed.connect(func():
		close_modal()
		var cs := get_node_or_null("/root/ChatSystem")
		if cs and cs.has_method("start_whisper"): cs.start_whisper(pname)
	)
	ahb.add_child(b_w)

	var b_duel := Button.new(); b_duel.text = _lt("OH_INSP_DUEL", "⚔ Tỷ Thí 1-1"); UITheme.apply_gold_button(b_duel, true, Color(1.0, 0.56, 0.24))
	b_duel.pressed.connect(func():
		if osm:
			var res: String = osm.request_duel(pname) if osm.has_method("request_duel") else osm.start_duel(pname)
			close_modal()
			var cs := get_node_or_null("/root/ChatSystem")
			if cs and cs.has_method("add_system_message"): cs.add_system_message(_ltx(res))
	)
	ahb.add_child(b_duel)

	var b_blk := Button.new(); b_blk.text = _lt("OH_INSP_BLK", "🚫 Chặn"); UITheme.apply_gold_button(b_blk, false)
	b_blk.pressed.connect(func(): if sm: sm.block_player(pname); _set_feedback(_lt("OH_INSP_BLK_OK", "Đã chặn {0}", [pname])))
	ahb.add_child(b_blk)

# --- 6. BẢNG XẾP HẠNG (LEADERBOARD) ---
func _render_leaderboard() -> void:
	modal_title.text = _lt("OH_LB_TITLE", "🏆 BẢNG XẾP HẠNG TIÊN GIỚI")
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	var sm := get_node_or_null("/root/SocialManager")
	if not osm: return
	_add_subtabs([
		["power", _lt("OH_LB_POWER", "Chiến Lực")],
		["realm", _lt("OH_LB_REALM", "Cảnh Giới")],
		["pvp", _lt("OH_LB_PVP", "Lôi Đài")],
		["guild", _lt("OH_LB_GUILD", "Thế Lực")],
		["wealth", _lt("OH_LB_WEALTH", "Phú Hào")]
	])
	var rows: Array = osm.get_leaderboard(active_subtab)
	for i in range(rows.size()):
		var r: Dictionary = rows[i]
		var card := _make_card(); modal_body.add_child(card)
		var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 8); card.add_child(hb)
		var medal := "🥇" if i == 0 else ("🥈" if i == 1 else ("🥉" if i == 2 else "#%d" % (i + 1)))
		var lbl := Label.new()
		lbl.text = "%s  %s%s  |  %s" % [medal, _ltx(str(r["name"])), (_lt("OH_LB_YOU", " (Bạn)") if bool(r["is_me"]) else ""), _ltx(str(r["sub"]))]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if bool(r["is_me"]):
			lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.38))
		hb.add_child(lbl)

		var vl := Label.new(); vl.text = _ltx(str(r["val_str"])); vl.add_theme_color_override("font_color", Color(0.50, 0.95, 1.0)); hb.add_child(vl)
		if not bool(r["is_me"]) and active_subtab != "guild" and sm:
			var rname: String = str(r["name"])
			var bi := Button.new(); bi.text = _lt("OH_FR_BTN_INSPECT", "👁 Xem"); UITheme.apply_gold_button(bi, false)
			bi.pressed.connect(func(): sm.request_inspect(rname))
			hb.add_child(bi)

# --- 7. PHÚC LỢI & ĐIỂM DANH ---
func _render_welfare() -> void:
	modal_title.text = _lt("OH_WF_TITLE", "🎁 PHÚC LỢI & ĐIỂM DANH HÀNG NGÀY")
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if not osm: return

	# Thẻ Xem Video Phúc Lợi (+5 Tiên Ngọc / lượt · 10 lượt / 12 tiếng · hồi 30 giây)
	var ad_card := _make_card()
	modal_body.add_child(ad_card)
	var ad_hb := HBoxContainer.new()
	ad_hb.add_theme_constant_override("separation", 10)
	ad_card.add_child(ad_hb)
	var ad_lbl := Label.new()
	ad_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ad_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ad_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	var used_cnt: int = int(osm.ad_claims_used)
	var rem_win: int = int(osm.get_ad_window_remaining())
	var win_hrs: int = int(float(rem_win) / 3600.0)
	var win_mins: int = int(float(rem_win % 3600) / 60.0)
	var win_txt: String = _lt("OH_WF_RESET_IN", "Làm mới sau {0}h {1}p", [win_hrs, win_mins]) if rem_win > 0 else _lt("OH_WF_RESET_12H", "Làm mới mỗi 12 tiếng")
	ad_lbl.text = _lt("OH_WF_AD_DESC", "🎬 Video Phúc Lợi: +5 Tiên Ngọc / lượt\nLượt: {0}/10 · {1}", [used_cnt, win_txt])
	ad_hb.add_child(ad_lbl)

	var btn_ad := Button.new()
	btn_ad.custom_minimum_size = Vector2(165, 38)
	btn_ad.focus_mode = Control.FOCUS_NONE
	var cd_rem: int = int(osm.get_ad_cooldown_remaining())
	if osm.can_claim_ad_reward():
		btn_ad.text = _lt("OH_WF_AD_CLAIM", "🎬 Nhận +5 Ngọc")
		UITheme.apply_gold_button(btn_ad, true, Color(0.45, 0.96, 1.0))
	elif cd_rem > 0:
		btn_ad.text = _lt("OH_WF_AD_WAIT", "⏳ Chờ {0}s", [cd_rem])
		btn_ad.disabled = true
		get_tree().create_timer(1.0).timeout.connect(func():
			if is_instance_valid(modal_panel) and modal_panel.visible and active_modal == "welfare":
				_on_data_changed()
		)
	else:
		btn_ad.text = _lt("OH_WF_AD_EMPTY", "Hết 10/10 lượt")
		btn_ad.disabled = true
	btn_ad.pressed.connect(func():
		_set_feedback(_ltx(osm.claim_ad_reward_tien_ngoc()))
		_on_data_changed()
	)
	ad_hb.add_child(btn_ad)

	_add_subtabs([
		["checkin", _lt("OH_WF_TAB_CI", "Điểm Danh 7 Ngày")],
		["online", _lt("OH_WF_TAB_ONL", "Quà Online")],
		["newbie", _lt("OH_WF_TAB_GOAL", "Mục Tiêu Tân Thủ")]
	])

	if active_subtab == "checkin":
		var disp_days: int = int(osm.call("get_display_checkin_days")) if osm.has_method("get_display_checkin_days") else int(osm.checkin_days_claimed)
		var b_ci := Button.new()
		b_ci.text = _lt("OH_WF_CI_BTN", "✨ ĐIỂM DANH HÔM NAY (Đã điểm danh {0}/7 ngày)", [disp_days])
		b_ci.disabled = not osm.can_claim_daily_checkin()
		UITheme.apply_gold_button(b_ci, osm.can_claim_daily_checkin())
		b_ci.pressed.connect(func(): _set_feedback(_ltx(osm.claim_daily_checkin())))
		modal_body.add_child(b_ci)

		for i in range(osm.CHECKIN_7_REWARDS.size()):
			var r: Dictionary = osm.CHECKIN_7_REWARDS[i]
			var card := _make_card(); modal_body.add_child(card)
			var hb := HBoxContainer.new(); card.add_child(hb)
			var l := Label.new(); l.text = _ltx(str(r["label"])); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(l)
			var st_l := Label.new()
			if i < disp_days:
				st_l.text = _lt("OH_MAIL_CLAIMED", "✓ Đã nhận"); st_l.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55))
			elif i == disp_days and osm.can_claim_daily_checkin():
				st_l.text = _lt("OH_WF_CAN_CLAIM", "★ Có thể nhận"); st_l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
			else:
				st_l.text = _lt("OH_WF_LOCKED", "Chưa mở")
			hb.add_child(st_l)

	elif active_subtab == "online":
		var mins_now := int(osm.online_seconds_today / 60.0)
		var info := Label.new(); info.text = _lt("OH_WF_ONL_TIME", "⏱ Thời gian Online hôm nay: {0} phút {1} giây", [mins_now, int(osm.online_seconds_today) % 60]); modal_body.add_child(info)
		for m in osm.ONLINE_MILESTONES:
			var card := _make_card(); modal_body.add_child(card)
			var hb := HBoxContainer.new(); card.add_child(hb)
			var l := Label.new(); l.text = _ltx(str(m["label"])); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(l)
			var mm: int = int(m["mins"])
			var b := Button.new()
			if osm.online_milestones_claimed.has(mm):
				b.text = _lt("OH_WF_CLAIMED_BTN", "✓ Đã Nhận"); b.disabled = true
			elif osm.can_claim_online_milestone(mm):
				b.text = _lt("OH_WF_CLAIM_GIFT", "Nhận Quà"); UITheme.apply_gold_button(b, true)
			else:
				b.text = _lt("OH_WF_NOT_YET_M", "Chưa đủ ({0}/{1}p)", [mins_now, mm]); b.disabled = true
			b.pressed.connect(func(): _set_feedback(_ltx(osm.claim_online_milestone(mm))))
			hb.add_child(b)

	elif active_subtab == "newbie":
		for g in osm.get_newbie_goals():
			var card := _make_card(); modal_body.add_child(card)
			var hb := HBoxContainer.new(); card.add_child(hb)
			var l := Label.new(); l.text = _lt("OH_WF_GOAL_ROW", "🎯 {0} — Thưởng: {1} Linh Thạch", [_ltx(str(g["title"])), int(g["lt"])]); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(220, 0); hb.add_child(l)
			var gid: String = str(g["id"])
			var b := Button.new()
			if bool(g["claimed"]):
				b.text = _lt("OH_WF_CLAIMED_BTN", "✓ Đã Nhận"); b.disabled = true
			elif bool(g["done"]):
				b.text = _lt("OH_WF_CLAIM_RWD", "Nhận Thưởng"); UITheme.apply_gold_button(b, true)
			else:
				b.text = _lt("OH_WF_INCOMPLETE", "Chưa xong"); b.disabled = true
			b.pressed.connect(func(): _set_feedback(_ltx(osm.claim_newbie_goal(gid))))
			hb.add_child(b)

# --- 8. DANH HIỆU & THÀNH TỰU ---
func _render_titles() -> void:
	modal_title.text = _lt("OH_TTL_TITLE", "👑 DANH HIỆU & THÀNH TỰU (HIỂN THỊ PHÁT SÁNG TRÊN ĐẦU)")
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if not osm: return

	var eq_info: Dictionary = osm.get_equipped_title_info()
	var cur_lbl := Label.new()
	var none_ttl: String = _lt("OH_TTL_NONE", "Chưa đeo")
	cur_lbl.text = _lt("OH_TTL_CURRENT", "Đang đeo trên đầu: {0}", [_ltx(str(eq_info.get("name", none_ttl))) if not eq_info.is_empty() else none_ttl])
	cur_lbl.add_theme_color_override("font_color", eq_info.get("color", Color.WHITE) if not eq_info.is_empty() else Color(0.8, 0.8, 0.8))
	modal_body.add_child(cur_lbl)

	for t in osm.TITLES_DB:
		var tid: String = str(t["id"])
		var unlocked: bool = osm.unlocked_titles.has(tid)
		var equipped: bool = (osm.equipped_title_id == tid)
		var card := _make_card(); modal_body.add_child(card)
		var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 8); card.add_child(hb)
		var vb := VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(vb)

		var t_disp_name: String = _ltx(str(t["name"]))
		var nl := Label.new(); nl.text = t_disp_name; nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nl.custom_minimum_size = Vector2(220, 0); nl.add_theme_color_override("font_color", t["color"]); nl.add_theme_font_size_override("font_size", 14); vb.add_child(nl)
		var dl := Label.new(); dl.text = _lt("OH_TTL_DETAIL", "{0}  |  Điều kiện: {1}\nThuộc tính: {2}", [_ltx(str(t["desc"])), _ltx(str(t["condition"])), _ltx(str(t["stat_text"]))]); dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dl.custom_minimum_size = Vector2(220, 0); dl.add_theme_font_size_override("font_size", 11); vb.add_child(dl)

		var b := Button.new()
		if equipped:
			b.text = _lt("OH_TTL_UNEQUIP", "Gỡ Bỏ"); UITheme.apply_gold_button(b, false)
			b.pressed.connect(func(): osm.equip_title(""); _set_feedback(_lt("OH_TTL_UNEQUIP_OK", "Đã gỡ danh hiệu.")))
		elif unlocked:
			b.text = _lt("OH_TTL_EQUIP", "✨ Đeo Danh Hiệu"); UITheme.apply_gold_button(b, true)
			b.pressed.connect(func(): osm.equip_title(tid); _set_feedback(_lt("OH_TTL_EQUIP_OK", "Đã đeo danh hiệu [{0}] phát sáng trên đầu!", [t_disp_name])))
		else:
			b.text = _lt("OH_TTL_LOCKED", "🔒 Chưa Mở"); b.disabled = true
		hb.add_child(b)

# --- 9. BẢN ĐỒ THẾ GIỚI THỦY MẶC & RADAR ĐỊA HÌNH 3D (UITheme v4 — Ảnh 5) ---
var _world_map_view_mode: String = "painterly" # "painterly" (Ảnh 5) | "radar" (Radar 3D)
var _world_map_selected_tier: String = ""
var _world_map_selected_zone: String = "plains"

func _teleport_from_world_map(tier: String, zone_id: String) -> void:
	var rule := BiCanhConfig.get_realm_rule(tier)
	var req_r: int = int(rule.get("min_realm", 0))
	var p_realm: int = int(Global.realm_index)
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0].get("realm_index") != null:
		p_realm = int(players[0].get("realm_index"))
	if zone_id != "tien_thanh" and p_realm < req_r:
		var req_name := _ltx(Global.REALM_NAMES[clampi(req_r, 0, Global.REALM_NAMES.size() - 1)])
		_set_feedback(_lt("PRT_LOCKED_NEED", "Cần đạt {1} để tiến vào {0}!", [_ltx(tier), req_name]))
		return
	var target_scene: String = "res://world/maps/map_tien_thanh.tscn"
	var target_pos: Vector3 = Vector3(0.0, 0.2, 3.5)
	if zone_id != "tien_thanh":
		Global.current_bi_canh_realm = tier
		target_scene = str(BiCanhConfig.GREAT_ISLAND_SCENES.get(tier, "res://world/maps/map_dai_dao_ha_gioi.tscn"))
		target_pos = BiCanhConfig.GREAT_ISLAND_ZONE_SPAWNS.get(zone_id, Vector3(-195.0, 1.5, 190.0))
	close_modal()
	var sc := get_tree().current_scene
	if sc and sc.scene_file_path == target_scene:
		if players.size() > 0 and players[0] is Node3D:
			(players[0] as Node3D).global_position = target_pos
	else:
		if zone_id != "tien_thanh":
			Global.set_meta("pending_great_island_spawn", target_pos)
		if ResourceLoader.exists(target_scene):
			var sl := get_node_or_null("/root/SceneLoader")
			var d_lbl: String = "Tiên Thành" if zone_id == "tien_thanh" else ("Đại Đảo " + tier)
			if sl and sl.has_method("change_scene_async"):
				sl.call("change_scene_async", target_scene, d_lbl)
			else:
				get_tree().change_scene_to_file(target_scene)

func _render_fullmap() -> void:
	var sc := get_tree().current_scene
	var island_id := ""
	var map_lbl := _ltx("Tiên Thành")
	var players := get_tree().get_nodes_in_group("player")
	var p_pos := Vector3.ZERO
	var coord_txt := "(0, 0)"
	if players.size() > 0 and players[0] is Node3D:
		p_pos = (players[0] as Node3D).global_position
		coord_txt = "(%d, %d)" % [int(round(p_pos.x)), int(round(p_pos.z))]
	if sc and not sc.scene_file_path.is_empty():
		island_id = BiCanhConfig.scene_path_to_island_id(sc.scene_file_path)
		match island_id:
			"great_island":
				map_lbl = _lt("OH_FM_GREAT", "Đại Đảo 1.000m · {0}", [_ltx(BiCanhConfig.get_great_island_region_name(p_pos))])
			"plains": map_lbl = _ltx("Đồng Bằng")
			"forest": map_lbl = _ltx("Rừng Rậm")
			"swamp": map_lbl = _ltx("Đầm Lầy")
			"desert": map_lbl = _ltx("Sa Mạc")
			"boss": map_lbl = _ltx("Đảo Boss")
			_: map_lbl = _ltx("Tiên Thành")
	if _world_map_selected_tier.is_empty():
		_world_map_selected_tier = str(Global.current_bi_canh_realm) if not str(Global.current_bi_canh_realm).is_empty() else "Hạ Giới"
	var realm_txt: String = _lt("OH_FM_SAFE", "Khu Hòa Bình") if Global.is_in_safe_zone else _ltx(str(Global.current_bi_canh_realm))
	modal_title.text = _lt("OH_FM_TITLE", "🗺 BẢN ĐỒ: {0} · {1}", [map_lbl, realm_txt])

	# Thanh chuyển chế độ Tranh Thủy Mặc (Ảnh 5) / Radar 3D + 3 tab Giới Vực
	var mode_hb := HBoxContainer.new()
	mode_hb.add_theme_constant_override("separation", 6)
	modal_body.add_child(mode_hb)

	var btn_art := Button.new()
	btn_art.text = "🏔 " + _ltx("Bản Đồ Thế Giới")
	btn_art.focus_mode = Control.FOCUS_NONE
	btn_art.custom_minimum_size = Vector2(148, 32)
	UITheme.apply_gold_button(btn_art, _world_map_view_mode == "painterly", UITheme.GOLD_BRIGHT)
	btn_art.pressed.connect(func():
		_world_map_view_mode = "painterly"
		open_modal("fullmap")
	)
	mode_hb.add_child(btn_art)

	var btn_rad := Button.new()
	btn_rad.text = "🧭 " + _ltx("Radar 3D")
	btn_rad.focus_mode = Control.FOCUS_NONE
	btn_rad.custom_minimum_size = Vector2(110, 32)
	UITheme.apply_gold_button(btn_rad, _world_map_view_mode == "radar", UITheme.JADE_ACCENT)
	btn_rad.pressed.connect(func():
		_world_map_view_mode = "radar"
		open_modal("fullmap")
	)
	mode_hb.add_child(btn_rad)

	var spacer_m := Control.new()
	spacer_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_hb.add_child(spacer_m)

	if _world_map_view_mode == "painterly":
		for r_tier in BiCanhConfig.REALM_ORDER:
			var r_btn := Button.new()
			r_btn.text = _ltx(r_tier)
			r_btn.focus_mode = Control.FOCUS_NONE
			r_btn.custom_minimum_size = Vector2(88, 32)
			UITheme.apply_gold_button(r_btn, _world_map_selected_tier == r_tier, UITheme.GOLD_BRIGHT)
			var cap_t: String = r_tier
			r_btn.pressed.connect(func():
				_world_map_selected_tier = cap_t
				open_modal("fullmap")
			)
			mode_hb.add_child(r_btn)

		var map_h: float = clampf(modal_panel.size.y - 210.0, 260.0, 410.0) if is_instance_valid(modal_panel) else 360.0
		var canvas_wrap := Control.new()
		canvas_wrap.name = "PainterlyWorldMapWrap"
		canvas_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		canvas_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		canvas_wrap.custom_minimum_size = Vector2(0, map_h)
		canvas_wrap.clip_contents = true
		modal_body.add_child(canvas_wrap)

		var map_tex := UITheme.load_ui_tex(UITheme.TEX_BG_WORLD_MAP)
		if map_tex != null:
			var bg := TextureRect.new()
			bg.texture = map_tex
			bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			bg.set_anchors_preset(Control.PRESET_FULL_RECT)
			bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			canvas_wrap.add_child(bg)

		var zones: Array[Dictionary] = [
			{"id": "tien_thanh", "name": "Tiên Thành", "ax": 0.17, "ay": 0.22, "col": Color(0.98, 0.88, 0.48)},
			{"id": "forest",     "name": "Rừng Rậm",   "ax": 0.15, "ay": 0.52, "col": Color(0.42, 0.94, 0.66)},
			{"id": "plains",     "name": "Đồng Bằng",  "ax": 0.27, "ay": 0.78, "col": Color(0.62, 0.96, 0.54)},
			{"id": "swamp",      "name": "Đầm Lầy",    "ax": 0.79, "ay": 0.24, "col": Color(0.66, 0.88, 0.52)},
			{"id": "desert",     "name": "Sa Mạc",     "ax": 0.82, "ay": 0.62, "col": Color(1.0, 0.82, 0.42)},
			{"id": "boss",       "name": "Thiên Ma Huyết Đài", "ax": 0.49, "ay": 0.44, "col": Color(1.0, 0.44, 0.36)},
		]
		for z in zones:
			var zid: String = str(z["id"])
			var is_sel: bool = (zid == _world_map_selected_zone)
			var pin := Button.new()
			pin.text = ("✦ " if is_sel else "◆ ") + _ltx(str(z["name"]))
			pin.focus_mode = Control.FOCUS_NONE
			pin.anchor_left = float(z["ax"])
			pin.anchor_top = float(z["ay"])
			pin.anchor_right = float(z["ax"])
			pin.anchor_bottom = float(z["ay"])
			pin.grow_horizontal = Control.GROW_DIRECTION_BOTH
			pin.grow_vertical = Control.GROW_DIRECTION_BOTH
			pin.custom_minimum_size = Vector2(104, 34 if UITheme.is_mobile() else 30)
			pin.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
			UITheme.apply_gold_button(pin, is_sel, z["col"] as Color)
			pin.pressed.connect(func():
				_world_map_selected_zone = zid
				open_modal("map")
			)
			canvas_wrap.add_child(pin)

		# Thẻ Thông Tin Vùng góc dưới-phải + Nút Xuất Phát mạ vàng mây (Ảnh 5)
		var info_card := PanelContainer.new()
		info_card.anchor_left = 1.0
		info_card.anchor_top = 1.0
		info_card.anchor_right = 1.0
		info_card.anchor_bottom = 1.0
		info_card.offset_left = -318.0
		info_card.offset_top = -154.0
		info_card.offset_right = -10.0
		info_card.offset_bottom = -10.0
		info_card.add_theme_stylebox_override("panel", UITheme.make_ornate_dark_panel_style(14, 10))
		canvas_wrap.add_child(info_card)

		var ivb := VBoxContainer.new()
		ivb.add_theme_constant_override("separation", 5)
		info_card.add_child(ivb)

		var z_title := Label.new()
		var rule_sel := BiCanhConfig.get_realm_rule(_world_map_selected_tier)
		var req_r_idx: int = int(rule_sel.get("min_realm", 0))
		var req_r_lbl: String = _ltx(Global.REALM_NAMES[clampi(req_r_idx, 0, Global.REALM_NAMES.size() - 1)])
		var sel_name_vi: String = "Tiên Thành"
		var sel_desc: String = _lt("PRT_DEST_CITY_DESC", "Khu Hòa Bình trung tâm — Đủ 9 Đại Sư NPC, Lôi Kiếp Đài & Tụ Linh Đài x2 Tu Vi.")
		if _world_map_selected_zone != "tien_thanh":
			if _world_map_selected_zone == "boss":
				sel_name_vi = "Thiên Ma Huyết Đài"
				sel_desc = "%s · %s: %s" % [_ltx(_world_map_selected_tier), _ltx("Cảnh Giới"), req_r_lbl]
			else:
				var bc_info := BiCanhConfig.get_bi_canh_info(_world_map_selected_tier, _world_map_selected_zone)
				var bst := BiCanhConfig.get_beast_for_bi_canh(_world_map_selected_tier, _world_map_selected_zone)
				sel_name_vi = str(bc_info.get("name", _world_map_selected_zone))
				sel_desc = "%s | %s (%s+)" % [_ltx(str(bst.get("name", ""))), _ltx(str(bst.get("king_name", ""))), req_r_lbl]
		z_title.text = "✦ %s [%s]" % [_ltx(sel_name_vi), _ltx(_world_map_selected_tier) if _world_map_selected_zone != "tien_thanh" else _ltx("An Toàn")]
		z_title.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
		z_title.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
		ivb.add_child(z_title)

		var z_desc := Label.new()
		z_desc.text = sel_desc
		z_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		z_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		z_desc.add_theme_font_size_override("font_size", UITheme.fs(10, 11))
		z_desc.add_theme_color_override("font_color", Color(0.90, 0.94, 0.96))
		ivb.add_child(z_desc)

		var btn_go := Button.new()
		btn_go.text = "✦ " + _ltx("Dịch Chuyển")
		btn_go.custom_minimum_size = Vector2(180, 38)
		btn_go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn_go.focus_mode = Control.FOCUS_NONE
		btn_go.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
		UITheme.apply_cloud_cta_button(btn_go)
		var cap_tier2: String = _world_map_selected_tier
		var cap_zone2: String = _world_map_selected_zone
		btn_go.pressed.connect(func(): _teleport_from_world_map(cap_tier2, cap_zone2))
		ivb.add_child(btn_go)

		var bnav := UITheme.build_unified_bottom_nav("map", func(tid: String):
			if tid != "map":
				UITheme.navigate_unified_hub(self, tid)
		)
		modal_body.add_child(bnav)
		return

	var big := MinimapCanvas.new()
	big.is_full_map = true
	big.configure_for_island(island_id)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 6)
	modal_body.add_child(top_bar)

	var info_lbl := Label.new()
	info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_lbl.text = _lt("OH_FM_INFO", "📍 Tọa độ: {0}  |  Đạo hữu: {1}  |  Quái/Boss: {2}  |  Mỏ: {3}", [
		coord_txt,
		get_tree().get_nodes_in_group("remote_player").size(),
		get_tree().get_nodes_in_group("monster").size(),
		get_tree().get_nodes_in_group("gather_nodes").size()
	])
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_lbl.add_theme_font_size_override("font_size", UITheme.fs(12, 13))
	info_lbl.add_theme_color_override("font_color", UITheme.JADE_ACCENT)
	top_bar.add_child(info_lbl)

	var z_h: float = 36.0 if UITheme.is_mobile() else 30.0
	var b_zin := Button.new()
	b_zin.text = "🔍+"
	b_zin.tooltip_text = _lt("OH_FM_ZIN_TIP", "Phóng to bản đồ")
	b_zin.custom_minimum_size = Vector2(48, z_h)
	b_zin.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(b_zin, false)
	b_zin.pressed.connect(func(): big.adjust_zoom(0.80))
	top_bar.add_child(b_zin)

	var b_zout := Button.new()
	b_zout.text = "🔍−"
	b_zout.tooltip_text = _lt("OH_FM_ZOUT_TIP", "Thu nhỏ bản đồ")
	b_zout.custom_minimum_size = Vector2(48, z_h)
	b_zout.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(b_zout, false)
	b_zout.pressed.connect(func(): big.adjust_zoom(1.25))
	top_bar.add_child(b_zout)

	var b_zrst := Button.new()
	b_zrst.text = _lt("OH_FM_FIT_BTN", "⌖ Vừa Đảo")
	b_zrst.tooltip_text = _lt("OH_FM_FIT_TIP", "Căn vừa toàn bộ đảo")
	b_zrst.custom_minimum_size = Vector2(84, z_h)
	b_zrst.focus_mode = Control.FOCUS_NONE
	UITheme.apply_gold_button(b_zrst, false)
	b_zrst.pressed.connect(func(): big.reset_zoom())
	top_bar.add_child(b_zrst)

	var map_h2: float = clampf(modal_panel.size.y - 210.0, 240.0, 390.0) if is_instance_valid(modal_panel) else 340.0
	big.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	big.size_flags_vertical = Control.SIZE_EXPAND_FILL
	big.custom_minimum_size = Vector2(0, map_h2)
	modal_body.add_child(big)

	var leg := Label.new()
	leg.text = _lt("OH_FM_LEGEND", "Chú thích:  ▲ Vàng = Bạn   ◆ Xanh Ngọc = Cổng Truyền Tống   ● Tím = Lôi Kiếp Đài   ● Vàng = NPC   ● Lam = Đạo Hữu   ● Đỏ/Cam = Quái/Boss   ● Xanh Lá = Mỏ Tài Nguyên")
	leg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	leg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	leg.add_theme_font_size_override("font_size", UITheme.fs(11, 12))
	leg.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	modal_body.add_child(leg)

	var bnav2 := UITheme.build_unified_bottom_nav("map", func(tid: String):
		if tid != "map":
			UITheme.navigate_unified_hub(self, tid)
	)
	modal_body.add_child(bnav2)

# --- 10. CÀI ĐẶT (SETTINGS) ---
func _render_settings() -> void:
	var loc := get_node_or_null("/root/Loc")
	modal_title.text = loc.call("t", "UI_SETTINGS_TITLE") if (loc and loc.has_method("t")) else "⚙ CÀI ĐẶT HỆ THỐNG"
	var osm := get_node_or_null("/root/OnlineSystemsManager")
	if not osm: return

	var card := _make_card(); modal_body.add_child(card)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); card.add_child(vb)

	# Chọn Ngôn Ngữ Đa Quốc Gia (Tiếng Việt / English / 繁體中文)
	var lang_hb := HBoxContainer.new()
	lang_hb.add_theme_constant_override("separation", 6)
	vb.add_child(lang_hb)
	var lang_lbl := Label.new()
	lang_lbl.text = loc.call("t", "UI_LANGUAGE") if (loc and loc.has_method("t")) else "🌐 Ngôn Ngữ"
	lang_lbl.custom_minimum_size = Vector2(215, 0)
	lang_lbl.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
	lang_hb.add_child(lang_lbl)

	var cur_lang: String = str(loc.call("get_language")) if (loc and loc.has_method("get_language")) else "vi"
	var lang_opts := [
		["vi", "Tiếng Việt"],
		["en", "English"],
		["zh_TW", "繁體中文"]
	]
	for lo in lang_opts:
		var l_code: String = str(lo[0])
		var l_name: String = str(lo[1])
		var b_lang := Button.new()
		b_lang.name = "BtnLang_" + l_code
		b_lang.text = l_name
		b_lang.set_meta("loc_skip", true)
		b_lang.custom_minimum_size = Vector2(96, 36)
		b_lang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_lang.clip_text = true
		b_lang.focus_mode = Control.FOCUS_NONE
		UITheme.apply_gold_button(b_lang, cur_lang == l_code, UITheme.JADE_ACCENT if cur_lang == l_code else UITheme.GOLD_BRIGHT)
		b_lang.pressed.connect(func():
			if loc and loc.has_method("set_language"):
				loc.call("set_language", l_code)
				open_modal("settings")
				_set_feedback(str(loc.call("t", "MSG_LANG_CHANGED", [l_name])))
		)
		lang_hb.add_child(b_lang)

	# BGM slider
	var bhb := HBoxContainer.new(); vb.add_child(bhb)
	var bl := Label.new()
	bl.text = loc.call("t", "UI_BGM_VOL", [int(osm.bgm_volume * 100)]) if (loc and loc.has_method("t")) else ("🎵 Âm lượng Nhạc Nền (BGM): %d%%" % int(osm.bgm_volume * 100))
	bl.custom_minimum_size = Vector2(235, 0); bhb.add_child(bl)
	var bsl := HSlider.new(); bsl.min_value = 0.0; bsl.max_value = 1.0; bsl.step = 0.05; bsl.value = osm.bgm_volume; bsl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bsl.value_changed.connect(func(v):
		osm.bgm_volume = v
		bl.text = loc.call("t", "UI_BGM_VOL", [int(v * 100)]) if (loc and loc.has_method("t")) else ("🎵 Âm lượng Nhạc Nền (BGM): %d%%" % int(v * 100))
		osm.apply_settings(); osm.save_data()
	)
	bhb.add_child(bsl)

	# SFX slider
	var shb := HBoxContainer.new(); vb.add_child(shb)
	var sl := Label.new()
	sl.text = loc.call("t", "UI_SFX_VOL", [int(osm.sfx_volume * 100)]) if (loc and loc.has_method("t")) else ("🔊 Âm lượng Hiệu Ứng (SFX): %d%%" % int(osm.sfx_volume * 100))
	sl.custom_minimum_size = Vector2(235, 0); shb.add_child(sl)
	var ssl := HSlider.new(); ssl.min_value = 0.0; ssl.max_value = 1.0; ssl.step = 0.05; ssl.value = osm.sfx_volume; ssl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ssl.value_changed.connect(func(v):
		osm.sfx_volume = v
		sl.text = loc.call("t", "UI_SFX_VOL", [int(v * 100)]) if (loc and loc.has_method("t")) else ("🔊 Âm lượng Hiệu Ứng (SFX): %d%%" % int(v * 100))
		osm.apply_settings(); osm.save_data()
	)
	shb.add_child(ssl)

	# Checkboxes
	var cb_sh := CheckBox.new()
	cb_sh.text = loc.call("t", "UI_SHADOWS_TOGGLE") if (loc and loc.has_method("t")) else "Bật đổ bóng 3D thời gian thực (tắt để tăng FPS)"
	cb_sh.button_pressed = osm.shadows_enabled
	cb_sh.toggled.connect(func(v): osm.shadows_enabled = v; osm.apply_settings(); osm.save_data())
	vb.add_child(cb_sh)

	var cb_nm := CheckBox.new()
	cb_nm.text = loc.call("t", "UI_OVERHEAD_NAMES") if (loc and loc.has_method("t")) else "Hiển thị Tên & Danh Hiệu phát sáng trên đầu nhân vật"
	cb_nm.button_pressed = osm.show_overhead_names
	cb_nm.toggled.connect(func(v): osm.show_overhead_names = v; osm.apply_settings(); osm.save_data())
	vb.add_child(cb_nm)

	# Giới hạn hiển thị người chơi khác (5 / 10 / Toàn bộ) — tối ưu FPS khi đông người
	var vis_hb := HBoxContainer.new()
	vis_hb.add_theme_constant_override("separation", 6)
	vb.add_child(vis_hb)
	var vis_lbl := Label.new()
	vis_lbl.text = loc.call("t", "UI_MAX_PLAYERS") if (loc and loc.has_method("t")) else "👥 Hiện số người chơi khác:"
	vis_lbl.custom_minimum_size = Vector2(215, 0)
	vis_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	vis_hb.add_child(vis_lbl)

	var vis_btns: Dictionary = {}
	var vis_options := [
		[5, _lt("UI_5_PLAYERS", "5 Người"), _lt("OH_SET_VIS5_TIP", "Chỉ hiển thị tối đa 5 người chơi gần nhất (siêu mượt trên Mobile)")],
		[10, _lt("UI_10_PLAYERS", "10 Người"), _lt("OH_SET_VIS10_TIP", "Chỉ hiển thị tối đa 10 người chơi gần nhất")],
		[0, _lt("UI_ALL_PLAYERS", "Toàn Bộ"), _lt("OH_SET_VISALL_TIP", "Hiển thị toàn bộ người chơi xung quanh trong tầm nhìn")]
	]
	for opt in vis_options:
		var lim: int = int(opt[0])
		var b_vis := Button.new()
		b_vis.text = str(opt[1])
		b_vis.tooltip_text = str(opt[2])
		b_vis.custom_minimum_size = Vector2(88, 34)
		b_vis.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_vis.focus_mode = Control.FOCUS_NONE
		UITheme.apply_gold_button(b_vis, int(osm.max_visible_players) == lim)
		vis_btns[lim] = b_vis
		b_vis.pressed.connect(func():
			osm.set_max_visible_players(lim)
			for k in vis_btns.keys():
				var tb := vis_btns[k] as Button
				if is_instance_valid(tb):
					UITheme.apply_gold_button(tb, int(k) == lim)
			var desc_txt: String = _lt("OH_SET_VIS_ALL_TXT", "Toàn bộ người chơi") if lim == 0 else _lt("OH_SET_VIS_CAP_TXT", "tối đa {0} thân 3D gần nhất (các đạo hữu khác ẩn thân nhưng vẫn hiện tên)", [lim])
			_set_feedback(_lt("OH_SET_VIS_OK", "👥 Đã chuyển chế độ hiển thị: {0}.", [desc_txt]))
		)
		vis_hb.add_child(b_vis)

	# Độ Phân Giải 3D (75% / 85% / 100%) — tối ưu nhiệt độ & FPS ổn định trên Mobile
	var res_hb := HBoxContainer.new()
	res_hb.add_theme_constant_override("separation", 6)
	vb.add_child(res_hb)
	var res_lbl := Label.new()
	res_lbl.text = _lt("SET_RES_SCALE", "📐 Độ Phân Giải 3D:")
	res_lbl.custom_minimum_size = Vector2(215, 0)
	res_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	res_hb.add_child(res_lbl)

	var res_btns: Dictionary = {}
	var res_options := [
		[75, _lt("SET_RES_75", "75% Mượt"), _lt("SET_RES_75_TIP", "Ưu tiên FPS tối đa & mát máy khi chơi lâu trên Mobile")],
		[85, _lt("SET_RES_85", "85% Chuẩn"), _lt("SET_RES_85_TIP", "Cân bằng giữa độ nét nhân vật và 60 FPS ổn định (Khuyên dùng)")],
		[100, _lt("SET_RES_100", "100% Nét"), _lt("SET_RES_100_TIP", "Độ phân giải gốc sắc nét tối đa cho máy cấu hình cao")]
	]
	for ropt in res_options:
		var pct: int = int(ropt[0])
		var b_res := Button.new()
		b_res.name = "BtnResScale_%d" % pct
		b_res.text = str(ropt[1])
		b_res.tooltip_text = str(ropt[2])
		b_res.custom_minimum_size = Vector2(88, 34)
		b_res.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_res.clip_text = true
		b_res.focus_mode = Control.FOCUS_NONE
		UITheme.apply_gold_button(b_res, int(osm.resolution_scale_pct) == pct)
		res_btns[pct] = b_res
		b_res.pressed.connect(func():
			osm.set_resolution_scale_pct(pct)
			for rk in res_btns.keys():
				var rb := res_btns[rk] as Button
				if is_instance_valid(rb):
					UITheme.apply_gold_button(rb, int(rk) == pct)
			_set_feedback(_lt("MSG_RES_SCALE_SET", "📐 Đã chỉnh độ phân giải 3D: {0}%.", [pct]))
		)
		res_hb.add_child(b_res)

	var ahb := HBoxContainer.new(); ahb.add_theme_constant_override("separation", 8); modal_body.add_child(ahb)
	var b_save := Button.new(); b_save.text = _lt("OH_SET_SAVE_QUIT", "💾 Lưu & Thoát"); b_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b_save.clip_text = true; b_save.custom_minimum_size = Vector2(0, 38); UITheme.apply_gold_button(b_save, true)
	b_save.pressed.connect(func():
		b_save.disabled = true
		_set_feedback(_lt("OH_SET_SAVING_QUIT", "⏳ Đang lưu & đồng bộ dữ liệu lên Cloud trước khi thoát..."))
		var nm := get_node_or_null("/root/NetworkManager")
		if nm and nm.has_method("save_and_quit_gracefully"):
			nm.call("save_and_quit_gracefully")
		else:
			Global.bump_save_revision()
			Global.save_online_cache()
			get_tree().quit()
	)
	ahb.add_child(b_save)

	var b_preview := Button.new(); b_preview.text = _lt("OH_SET_STUDIO", "✨ Phòng Thử 3D"); b_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b_preview.clip_text = true; b_preview.custom_minimum_size = Vector2(0, 38); UITheme.apply_gold_button(b_preview, false, Color(0.42, 0.90, 1.0))
	b_preview.pressed.connect(func():
		close_modal()
		var auth := get_node_or_null("/root/AuthCharacterCreation")
		if auth and auth.has_method("open_preview_studio_from_game"):
			auth.call("open_preview_studio_from_game")
	)
	ahb.add_child(b_preview)

	var b_char := Button.new(); b_char.text = _lt("OH_SET_SWITCH", "🔄 Đổi Nhân Vật"); b_char.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b_char.clip_text = true; b_char.custom_minimum_size = Vector2(0, 38); UITheme.apply_gold_button(b_char, false)
	b_char.pressed.connect(func():
		close_modal()
		var auth := get_node_or_null("/root/AuthCharacterCreation")
		if auth and auth.has_method("open_auth_screen"):
			auth.open_auth_screen()
		elif auth and "visible" in auth:
			auth.visible = true
	)
	ahb.add_child(b_char)
