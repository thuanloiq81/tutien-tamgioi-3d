extends Node
## Hệ thống Gió Động Toàn Cục (Global Wind) + Chu Kỳ Ngày – Đêm đồng bộ 30 phút (Ngày 20 phút / Đêm 10 phút)
## - Cập nhật duy nhất 3 Global Shader Uniform mỗi frame (< 0.05ms CPU, 0 Draw Call tăng thêm)
## - Đồng bộ 1 chiều gió thống nhất đổi hướng ngẫu nhiên mượt mà cho Cỏ 3D, Tán Cây và Sóng Nước
## - Tận dụng duy nhất 1 SunLight (DirectionalLight3D) + WorldEnvironment sẵn có trên bản đồ (0 tụt FPS)

const CYCLE_TOTAL_SEC: float = 1800.0 # 30 phút = 1 chu kỳ Ngày – Đêm
const DAY_DURATION_SEC: float = 1200.0 # 20 phút Ban Ngày (Bình Minh -> Trưa -> Hoàng Hôn)
const NIGHT_DURATION_SEC: float = 600.0 # 10 phút Ban Đêm (Đêm Trăng Thanh -> Rạng Đông)

const FOLIAGE_WIND_SHADER_PATH: String = "res://world/shaders/foliage_wind_pbr.gdshader"
const FOLIAGE_CUTOUT_WIND_SHADER_PATH: String = "res://world/shaders/foliage_leaf_cutout_wind.gdshader"

# --- Trạng thái Gió Toàn Cục ---
var wind_angle: float = 0.52 # rad (~30° ban đầu)
var _target_wind_angle: float = 0.52
var wind_strength: float = 0.45 # [0.22 .. 0.95]
var _target_wind_strength: float = 0.48
var _wind_change_timer: float = 14.0
var _gust_timer: float = 9.0
var _gust_active_left: float = 0.0
var _gust_bonus: float = 0.0
var _gust_phase: float = 0.0
var _wind_flow_offset: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()

# --- Trạng thái Chu Kỳ Ngày – Đêm ---
var debug_time_offset_sec: float = 0.0
var current_cycle_sec: float = 420.0
var night_factor: float = 0.0 # 0.0 = ban ngày rực rỡ, 1.0 = đêm trăng thanh
var is_night_now: bool = false
var current_phase_name: String = "☀ Ban Ngày"
var _last_env_scene: Node = null
var _cached_sun: DirectionalLight3D = null
var _cached_env_node: WorldEnvironment = null
var _cached_sky: ProceduralSkyMaterial = null
var _cached_realm_tier: String = "Hạ Giới"
var _env_update_accum: float = 0.0
var _mobile_perf: bool = false

static var _foliage_shader_cache: Shader = null
static var _foliage_cutout_shader_cache: Shader = null

func _exit_tree() -> void:
	_foliage_shader_cache = null
	_foliage_cutout_shader_cache = null

static func is_mobile_perf_mode() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mobile_perf = is_mobile_perf_mode()
	RenderingServer.global_shader_parameter_set("mobile_perf_mode", 1.0 if _mobile_perf else 0.0)
	_rng.randomize()
	wind_angle = _rng.randf_range(0.0, TAU)
	_target_wind_angle = wind_angle + _rng.randf_range(-0.9, 0.9)
	wind_strength = 0.0 if _mobile_perf else _rng.randf_range(0.36, 0.58)
	_target_wind_strength = wind_strength
	_push_wind_globals()
	_refresh_cycle_time()

func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.1)
	if not _mobile_perf:
		_update_global_wind(dt)
	_refresh_cycle_time()
	_env_update_accum += dt
	# PC: ~12Hz mượt mà; Mobile: 2Hz để tiết kiệm tối đa CPU/GPU
	var env_step: float = 0.50 if _mobile_perf else 0.08
	if _env_update_accum >= env_step:
		_env_update_accum = 0.0
		_apply_day_night_to_active_world()
		if _mobile_perf:
			RenderingServer.global_shader_parameter_set("world_night_factor", night_factor)

func _update_global_wind(dt: float) -> void:
	_wind_change_timer -= dt
	if _wind_change_timer <= 0.0:
		# Mỗi 18–34 giây xoay hướng gió ngẫu nhiên mượt mà (lệch 35°..155° cho tự nhiên)
		_wind_change_timer = _rng.randf_range(18.0, 34.0)
		var delta_ang: float = _rng.randf_range(0.62, 2.55) * (1.0 if _rng.randf() < 0.5 else -1.0)
		_target_wind_angle = wrapf(_target_wind_angle + delta_ang, -PI, PI)
		_target_wind_strength = _rng.randf_range(0.28, 0.72)

	# Đợt gió giật tự nhiên thoáng qua cánh đồng & mặt nước
	_gust_timer -= dt
	if _gust_timer <= 0.0:
		_gust_timer = _rng.randf_range(11.0, 22.0)
		_gust_active_left = _rng.randf_range(3.5, 6.5)
	if _gust_active_left > 0.0:
		_gust_active_left = maxf(0.0, _gust_active_left - dt)
		_gust_bonus = lerpf(_gust_bonus, 0.28, dt * 1.4)
	else:
		_gust_bonus = lerpf(_gust_bonus, 0.0, dt * 0.9)

	# Nội suy cực mượt góc quay và cường độ gió
	wind_angle = lerp_angle(wind_angle, _target_wind_angle, dt * 0.14)
	var desired_str: float = clampf(_target_wind_strength + _gust_bonus, 0.22, 0.98)
	wind_strength = lerpf(wind_strength, desired_str, dt * 0.65)

	var wdir := Vector2(cos(wind_angle), sin(wind_angle))
	# Tích phân liên tục pha gió & độ trôi -> đổi hướng / tốc độ gió KHÔNG BAO GIỜ bị giật hay tua ngược!
	_wind_flow_offset += wdir * (0.20 + wind_strength * 0.58) * dt
	_gust_phase += dt * (1.15 + wind_strength * 1.65)
	if _gust_phase > 100000.0:
		_gust_phase = fposmod(_gust_phase, TAU)

	_push_wind_globals()

func _push_wind_globals() -> void:
	var wdir := Vector2(cos(wind_angle), sin(wind_angle))
	RenderingServer.global_shader_parameter_set("wind_dir_strength", Vector4(wdir.x, wdir.y, wind_strength, _gust_phase))
	RenderingServer.global_shader_parameter_set("wind_flow_offset", _wind_flow_offset)
	RenderingServer.global_shader_parameter_set("world_night_factor", night_factor)

func _refresh_cycle_time() -> void:
	# Đồng bộ toàn server theo đồng hồ hệ thống chung (30 phút/chu kỳ: 20 phút Ngày + 10 phút Đêm)
	var unix_now: float = Time.get_unix_time_from_system() + debug_time_offset_sec
	current_cycle_sec = fposmod(unix_now, CYCLE_TOTAL_SEC)
	is_night_now = (current_cycle_sec >= DAY_DURATION_SEC)

	if current_cycle_sec < 120.0:
		current_phase_name = "🌅 Bình Minh"
	elif current_cycle_sec < 1020.0:
		current_phase_name = "☀ Ban Ngày"
	elif current_cycle_sec < 1200.0:
		current_phase_name = "🌇 Hoàng Hôn"
	elif current_cycle_sec < 1710.0:
		current_phase_name = "🌙 Đêm Trăng"
	else:
		current_phase_name = "✨ Rạng Đông"

func get_phase_label() -> String:
	return current_phase_name

func get_time_remaining_text() -> String:
	var rem_sec: float = (DAY_DURATION_SEC - current_cycle_sec) if not is_night_now else (CYCLE_TOTAL_SEC - current_cycle_sec)
	var mins: int = maxi(0, int(ceil(rem_sec / 60.0)))
	var next_lbl: String = "đêm" if not is_night_now else "ngày"
	return "%dp nữa %s" % [mins, next_lbl]

func get_compact_hud_text() -> String:
	var rem_sec: float = (DAY_DURATION_SEC - current_cycle_sec) if not is_night_now else (CYCLE_TOTAL_SEC - current_cycle_sec)
	var mins: int = maxi(1, int(ceil(rem_sec / 60.0)))
	return "%s · %dp" % [current_phase_name, mins]

func get_wind_dir() -> Vector2:
	return Vector2(cos(wind_angle), sin(wind_angle))

func _is_world_gameplay_scene(sc: Node) -> bool:
	if sc == null:
		return false
	var sp: String = sc.scene_file_path
	return ("map_tien_thanh" in sp) or ("map_dai_dao" in sp) or sc.find_child("SunLight", true, false) != null

func _resolve_world_lighting_refs() -> bool:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return false
	var sc := tree.current_scene
	if sc != _last_env_scene or not is_instance_valid(_cached_sun) or not is_instance_valid(_cached_env_node):
		_last_env_scene = sc
		_cached_sun = null
		_cached_env_node = null
		_cached_sky = null
		if not _is_world_gameplay_scene(sc):
			return false
		_cached_sun = sc.get_node_or_null("SunLight") as DirectionalLight3D
		if _cached_sun == null:
			_cached_sun = sc.find_child("SunLight", true, false) as DirectionalLight3D
		_cached_env_node = sc.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if _cached_env_node == null:
			_cached_env_node = sc.find_child("WorldEnvironment", true, false) as WorldEnvironment
		if _cached_env_node and _cached_env_node.environment and _cached_env_node.environment.sky:
			var sm := _cached_env_node.environment.sky.sky_material
			if sm is ProceduralSkyMaterial:
				_cached_sky = sm as ProceduralSkyMaterial
		var sp: String = sc.scene_file_path
		if "thuong_gioi" in sp:
			_cached_realm_tier = "Thượng Giới"
		elif "tien_gioi" in sp:
			_cached_realm_tier = "Tiên Giới"
		else:
			_cached_realm_tier = "Hạ Giới"
		if _mobile_perf:
			# Mobile FPS boost: tắt SSAO/Glow/SSIL/SDFGI/VolumetricFog, rút shadow 4-split -> 1-split Orthogonal 38m & far clip 128m!
			if is_instance_valid(_cached_env_node) and _cached_env_node.environment != null:
				_cached_env_node.environment.ssao_enabled = false
				_cached_env_node.environment.glow_enabled = false
				_cached_env_node.environment.ssil_enabled = false
				_cached_env_node.environment.sdfgi_enabled = false
				_cached_env_node.environment.volumetric_fog_enabled = false
			if is_instance_valid(_cached_sun):
				_cached_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				_cached_sun.directional_shadow_max_distance = 38.0
				_cached_sun.directional_shadow_fade_start = 0.80
			var vp := get_viewport()
			if vp:
				var cam := vp.get_camera_3d()
				if cam and cam.far > 140.0:
					cam.far = 128.0
	return is_instance_valid(_cached_sun) and is_instance_valid(_cached_env_node) and _cached_env_node.environment != null

func _smooth_keyframe(t: float, a: float, b: float) -> float:
	return clampf((t - a) / maxf(0.0001, b - a), 0.0, 1.0)

func _apply_day_night_to_active_world() -> void:
	if not _resolve_world_lighting_refs():
		return

	var t: float = current_cycle_sec

	# Bảng màu chuẩn Tiên Hiệp 4 thời khắc (Giữ ban đêm Trăng Thanh đủ sáng rõ quái & vòng cảnh báo Boss!)
	var dawn_sun_col := Color(1.00, 0.78, 0.56)
	var day_sun_col := Color(1.00, 0.96, 0.89)
	var sunset_sun_col := Color(1.00, 0.60, 0.34)
	var night_moon_col := Color(0.60, 0.75, 1.00)

	var dawn_sky_top := Color(0.24, 0.42, 0.72)
	var day_sky_top := Color(0.28, 0.56, 0.86)
	var sunset_sky_top := Color(0.22, 0.25, 0.48)
	var night_sky_top := Color(0.05, 0.09, 0.20)

	var dawn_sky_hor := Color(0.95, 0.74, 0.62)
	var day_sky_hor := Color(0.76, 0.86, 0.96)
	var sunset_sky_hor := Color(0.96, 0.56, 0.36)
	var night_sky_hor := Color(0.14, 0.21, 0.36)

	var dawn_fog := Color(0.84, 0.74, 0.70)
	var day_fog := Color(0.72, 0.84, 0.94)
	var sunset_fog := Color(0.82, 0.56, 0.45)
	var night_fog := Color(0.14, 0.20, 0.34)

	var dawn_amb := Color(0.55, 0.54, 0.62)
	var day_amb := Color(0.58, 0.66, 0.76)
	var sunset_amb := Color(0.56, 0.44, 0.48)
	var night_amb := Color(0.24, 0.33, 0.52)

	var sun_col: Color = day_sun_col
	var sun_energy: float = 1.28
	var sky_top: Color = day_sky_top
	var sky_hor: Color = day_sky_hor
	var fog_col: Color = day_fog
	var amb_col: Color = day_amb
	var amb_energy: float = 0.68
	var nf: float = 0.0

	if t < 120.0:
		# 0:00 – 2:00: Bình Minh -> Sáng (2 phút)
		var k: float = smoothstep(0.0, 1.0, _smooth_keyframe(t, 0.0, 120.0))
		sun_col = dawn_sun_col.lerp(day_sun_col, k)
		sun_energy = lerpf(0.95, 1.26, k)
		sky_top = dawn_sky_top.lerp(day_sky_top, k)
		sky_hor = dawn_sky_hor.lerp(day_sky_hor, k)
		fog_col = dawn_fog.lerp(day_fog, k)
		amb_col = dawn_amb.lerp(day_amb, k)
		amb_energy = lerpf(0.64, 0.68, k)
		nf = lerpf(0.25, 0.0, k)
	elif t < 1020.0:
		# 2:00 – 17:00: Ban Ngày (15 phút)
		var k: float = _smooth_keyframe(t, 120.0, 1020.0)
		var noon_arc: float = sin(k * PI)
		sun_col = day_sun_col
		sun_energy = lerpf(1.24, 1.38, noon_arc)
		sky_top = day_sky_top
		sky_hor = day_sky_hor
		fog_col = day_fog
		amb_col = day_amb
		amb_energy = lerpf(0.66, 0.72, noon_arc)
		nf = 0.0
	elif t < 1200.0:
		# 17:00 – 20:00: Chiều Tà -> Hoàng Hôn (3 phút)
		var k: float = smoothstep(0.0, 1.0, _smooth_keyframe(t, 1020.0, 1200.0))
		sun_col = day_sun_col.lerp(sunset_sun_col, k)
		sun_energy = lerpf(1.24, 0.92, k)
		sky_top = day_sky_top.lerp(sunset_sky_top, k)
		sky_hor = day_sky_hor.lerp(sunset_sky_hor, k)
		fog_col = day_fog.lerp(sunset_fog, k)
		amb_col = day_amb.lerp(sunset_amb, k)
		amb_energy = lerpf(0.66, 0.62, k)
		nf = lerpf(0.0, 0.35, k)
	elif t < 1290.0:
		# 20:00 – 21:30: Chạng Vạng -> Vào Đêm Trăng Thanh (1.5 phút)
		var k: float = smoothstep(0.0, 1.0, _smooth_keyframe(t, 1200.0, 1290.0))
		sun_col = sunset_sun_col.lerp(night_moon_col, k)
		sun_energy = lerpf(0.92, 0.72, k)
		sky_top = sunset_sky_top.lerp(night_sky_top, k)
		sky_hor = sunset_sky_hor.lerp(night_sky_hor, k)
		fog_col = sunset_fog.lerp(night_fog, k)
		amb_col = sunset_amb.lerp(night_amb, k)
		amb_energy = lerpf(0.62, 0.78, k)
		nf = lerpf(0.35, 1.0, k)
	elif t < 1710.0:
		# 21:30 – 28:30: Đêm Trăng Thanh Tiên Hiệp (7 phút — ánh trăng xanh bạc dễ nhìn địa hình & quái)
		var k: float = _smooth_keyframe(t, 1290.0, 1710.0)
		var mid_moon: float = sin(k * PI)
		sun_col = night_moon_col
		sun_energy = lerpf(0.70, 0.78, mid_moon)
		sky_top = night_sky_top
		sky_hor = night_sky_hor
		fog_col = night_fog
		amb_col = night_amb
		amb_energy = lerpf(0.76, 0.82, mid_moon)
		nf = 1.0
	else:
		# 28:30 – 30:00: Rạng Đông -> Bình Minh (1.5 phút)
		var k: float = smoothstep(0.0, 1.0, _smooth_keyframe(t, 1710.0, 1800.0))
		sun_col = night_moon_col.lerp(dawn_sun_col, k)
		sun_energy = lerpf(0.70, 0.95, k)
		sky_top = night_sky_top.lerp(dawn_sky_top, k)
		sky_hor = night_sky_hor.lerp(dawn_sky_hor, k)
		fog_col = night_fog.lerp(dawn_fog, k)
		amb_col = night_amb.lerp(dawn_amb, k)
		amb_energy = lerpf(0.76, 0.64, k)
		nf = lerpf(1.0, 0.25, k)

	# Giữ sắc thái riêng của Thượng Giới (tiên khí lam nhẹ) & Tiên Giới (ánh kim hoàng nhẹ)
	if _cached_realm_tier == "Thượng Giới":
		sky_top = sky_top.lerp(Color(sky_top.r * 0.90, sky_top.g * 0.96, minf(1.0, sky_top.b * 1.12)), 0.45)
		fog_col = fog_col.lerp(Color(fog_col.r * 0.92, fog_col.g * 0.96, minf(1.0, fog_col.b * 1.08)), 0.40)
	elif _cached_realm_tier == "Tiên Giới":
		sun_col = sun_col.lerp(Color(1.0, 0.92, 0.72), 0.18 * (1.0 - nf))
		sky_hor = sky_hor.lerp(Color(0.95, 0.86, 0.68), 0.22 * (1.0 - nf))

	# Cập nhật màu ánh sáng / bầu trời / sương mù mượt mà (GIỮ CỐ ĐỊNH góc chiếu bóng đổ của SunLight
	# để tuyệt đối KHÔNG gây nhiễu/nhúc nhích shadow texel trên tường thành, cầu thang và công trình!)
	night_factor = nf
	_cached_sun.light_color = sun_col
	_cached_sun.light_energy = sun_energy
	# Đẩy góc sáng & màu mượt; không xoay _cached_sun.rotation_degrees liên tục để bóng tường thành sắc nét 100%

	var env: Environment = _cached_env_node.environment
	env.ambient_light_color = amb_col
	env.ambient_light_energy = amb_energy
	env.fog_light_color = fog_col
	if _cached_sky:
		_cached_sky.sky_top_color = sky_top
		_cached_sky.sky_horizon_color = sky_hor
		_cached_sky.ground_horizon_color = fog_col.lerp(sky_hor, 0.45)
		_cached_sky.ground_bottom_color = night_sky_top.lerp(Color(0.14, 0.19, 0.22), 1.0 - nf * 0.65)

# ==============================================================================
# HELPER: ÁP DỤNG SHADER GIÓ ĐỒNG BỘ LÊN MESH TÁN CÂY (GIỮ NGUYÊN TEXTURE PBR GỐC!)
# ==============================================================================
func apply_tree_wind_to_mesh(base_mesh: Mesh, sway_amp: float = 0.22, trunk_lock_ratio: float = 0.28, flutter_amp: float = 0.045, is_hanging_vine: bool = false) -> Mesh:
	if base_mesh == null:
		return null
	# Mobile ưu tiên FPS tuyệt đối: giữ nguyên StandardMaterial3D tĩnh, bỏ toàn bộ hiệu ứng cây đung đưa theo gió!
	if _mobile_perf or is_mobile_perf_mode():
		return base_mesh
	if _foliage_shader_cache == null and ResourceLoader.exists(FOLIAGE_WIND_SHADER_PATH):
		_foliage_shader_cache = load(FOLIAGE_WIND_SHADER_PATH) as Shader
	if _foliage_cutout_shader_cache == null and ResourceLoader.exists(FOLIAGE_CUTOUT_WIND_SHADER_PATH):
		_foliage_cutout_shader_cache = load(FOLIAGE_CUTOUT_WIND_SHADER_PATH) as Shader
	if _foliage_shader_cache == null:
		return base_mesh

	var dup_mesh: Mesh = base_mesh.duplicate(false) as Mesh
	if dup_mesh == null:
		return base_mesh

	var aabb: AABB = dup_mesh.get_aabb()
	var min_y: float = aabb.position.y
	var max_y: float = aabb.position.y + maxf(0.5, aabb.size.y)
	var lock_y: float = lerpf(min_y, max_y, clampf(trunk_lock_ratio, 0.05, 0.65))

	var surf_cnt: int = dup_mesh.get_surface_count()
	for s in range(surf_cnt):
		var orig_mat: Material = dup_mesh.surface_get_material(s)
		if orig_mat is ShaderMaterial:
			continue
		var is_cutout: bool = false
		if orig_mat is BaseMaterial3D:
			var bm_chk := orig_mat as BaseMaterial3D
			var tex_path_l: String = bm_chk.albedo_texture.resource_path.to_lower() if bm_chk.albedo_texture != null else ""
			var mat_name_l: String = str(bm_chk.resource_name).to_lower()
			# Bắt trọn mọi kiểu lá trong suốt (ALPHA, ALPHA_SCISSOR, ALPHA_HASH, ALPHA_DEPTH_PRE_PASS) để PC không bao giờ bị ô vuông đặc!
			is_cutout = (
				bm_chk.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
				or ("_leaf_" in tex_path_l)
				or ("leaf" in mat_name_l)
				or ("foliage" in mat_name_l)
				or ("blossom" in mat_name_l)
			)
		var sm := ShaderMaterial.new()
		sm.shader = _foliage_cutout_shader_cache if (is_cutout and _foliage_cutout_shader_cache != null) else _foliage_shader_cache
		sm.set_shader_parameter("trunk_lock_y", lock_y)
		sm.set_shader_parameter("canopy_top_y", max_y)
		sm.set_shader_parameter("sway_amplitude", sway_amp)
		sm.set_shader_parameter("flutter_amplitude", flutter_amp)
		sm.set_shader_parameter("hang_mode", is_hanging_vine)

		if orig_mat is BaseMaterial3D:
			var bm := orig_mat as BaseMaterial3D
			sm.set_shader_parameter("albedo_color", bm.albedo_color)
			sm.set_shader_parameter("use_vertex_color", bm.vertex_color_use_as_albedo)
			sm.set_shader_parameter("roughness_val", clampf(bm.roughness, 0.45, 0.98))
			if not is_cutout:
				sm.set_shader_parameter("metallic_val", clampf(bm.metallic, 0.0, 0.35))
			else:
				sm.set_shader_parameter("alpha_scissor", clampf(bm.alpha_scissor_threshold, 0.25, 0.75))
			if bm.albedo_texture != null:
				sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
				sm.set_shader_parameter("has_albedo_tex", true)
			if not is_cutout and bm.normal_enabled and bm.normal_texture != null:
				sm.set_shader_parameter("normal_tex", bm.normal_texture)
				sm.set_shader_parameter("has_normal_tex", true)
				sm.set_shader_parameter("normal_scale", clampf(bm.normal_scale, 0.2, 1.5))
		dup_mesh.surface_set_material(s, sm)
	return dup_mesh
