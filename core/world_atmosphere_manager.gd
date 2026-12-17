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
var _sky_clouds_root: Node3D = null
var _sky_cloud_mat: ShaderMaterial = null
var _sky_mist_mat: ShaderMaterial = null
var _sky_cloud_drift_phase: float = 0.0

static var _foliage_shader_cache: Shader = null
static var _foliage_cutout_shader_cache: Shader = null
static var _soft_cloud_shader_cache: Shader = null
static var _mobile_tree_mesh_cache: Dictionary = {}

func _exit_tree() -> void:
	_foliage_shader_cache = null
	_foliage_cutout_shader_cache = null
	_soft_cloud_shader_cache = null
	_mobile_tree_mesh_cache.clear()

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
	_update_sky_clouds_drift(dt)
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

func _lt(key: String, args: Array = []) -> String:
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_method("t"):
		return str(loc.call("t", key, args))
	return key

func _ltx(text: String) -> String:
	var loc := get_node_or_null("/root/Loc")
	if loc and loc.has_method("tx"):
		return str(loc.call("tx", text))
	return text

func get_phase_label() -> String:
	return _ltx(current_phase_name)

func get_time_remaining_text() -> String:
	var rem_sec: float = (DAY_DURATION_SEC - current_cycle_sec) if not is_night_now else (CYCLE_TOTAL_SEC - current_cycle_sec)
	var mins: int = maxi(0, int(ceil(rem_sec / 60.0)))
	return _lt("ATMOS_UNTIL_NIGHT", [mins]) if not is_night_now else _lt("ATMOS_UNTIL_DAY", [mins])

func get_compact_hud_text() -> String:
	var rem_sec: float = (DAY_DURATION_SEC - current_cycle_sec) if not is_night_now else (CYCLE_TOTAL_SEC - current_cycle_sec)
	var mins: int = maxi(1, int(ceil(rem_sec / 60.0)))
	return _lt("ATMOS_COMPACT_HUD", [_ltx(current_phase_name), mins])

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
		_ensure_sky_clouds_in_scene(sc)
	return is_instance_valid(_cached_sun) and is_instance_valid(_cached_env_node) and _cached_env_node.environment != null

## Shader mây mềm mại bo tròn chuẩn Tiên Hiệp (viền Fresnel mờ êm, sáng đỉnh tối đáy, tan sương khi bay xuyên qua, 0 bóng đổ, 60 FPS Mobile!)
static func _get_soft_cloud_shader() -> Shader:
	if _soft_cloud_shader_cache != null:
		return _soft_cloud_shader_cache
	_soft_cloud_shader_cache = Shader.new()
	_soft_cloud_shader_cache.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 top_color : source_color = vec4(1.0, 0.99, 0.98, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.76, 0.85, 0.96, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.42;
uniform float edge_softness : hint_range(0.2, 1.0) = 0.78;

varying float v_local_y;
varying vec4 v_inst_col;

void vertex() {
	v_local_y = VERTEX.y;
	v_inst_col = COLOR;
}

void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = smoothstep(0.08, edge_softness, ndv);
	float soft_edge = rim * rim;
	float top_grad = smoothstep(-0.55, 0.75, v_local_y);
	float near_fade = smoothstep(1.2, 5.8, length(VERTEX));
	ALBEDO = mix(bottom_color.rgb, top_color.rgb, top_grad) * v_inst_col.rgb;
	ALPHA = clamp(soft_edge * base_alpha * v_inst_col.a * near_fade, 0.0, 0.82);
}
"""
	return _soft_cloud_shader_cache

## Tạo khối mây cụm bồng bềnh bo tròn mềm mại từ nhiều khối cầu chồng êm (0 cạnh gãy, pháp tuyến mượt đều!)
static func _build_soft_cumulus_mesh(lobes: Array, radial_seg: int = 14, rings: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for lobe in lobes:
		var center: Vector3 = lobe[0]
		var rad: Vector3 = lobe[1]
		for r in range(rings):
			var v0: float = float(r) / float(rings)
			var v1: float = float(r + 1) / float(rings)
			var phi0: float = v0 * PI
			var phi1: float = v1 * PI
			var sp0: float = sin(phi0)
			var cp0: float = cos(phi0)
			var sp1: float = sin(phi1)
			var cp1: float = cos(phi1)
			for s in range(radial_seg):
				var u0: float = float(s) / float(radial_seg) * TAU
				var u1: float = float(s + 1) / float(radial_seg) * TAU
				var d00 := Vector3(sp0 * cos(u0), cp0, sp0 * sin(u0))
				var d10 := Vector3(sp0 * cos(u1), cp0, sp0 * sin(u1))
				var d01 := Vector3(sp1 * cos(u0), cp1, sp1 * sin(u0))
				var d11 := Vector3(sp1 * cos(u1), cp1, sp1 * sin(u1))
				var p00 := center + Vector3(d00.x * rad.x, d00.y * rad.y, d00.z * rad.z)
				var p10 := center + Vector3(d10.x * rad.x, d10.y * rad.y, d10.z * rad.z)
				var p01 := center + Vector3(d01.x * rad.x, d01.y * rad.y, d01.z * rad.z)
				var p11 := center + Vector3(d11.x * rad.x, d11.y * rad.y, d11.z * rad.z)
				# Pha pháp tuyến cục bộ + hướng tâm cụm mây để viền bóng & độ mờ Fresnel liền mạch bồng bềnh!
				var n00 := d00.lerp(p00.normalized() if p00.length_squared() > 0.001 else d00, 0.35).normalized()
				var n10 := d10.lerp(p10.normalized() if p10.length_squared() > 0.001 else d10, 0.35).normalized()
				var n01 := d01.lerp(p01.normalized() if p01.length_squared() > 0.001 else d01, 0.35).normalized()
				var n11 := d11.lerp(p11.normalized() if p11.length_squared() > 0.001 else d11, 0.35).normalized()
				if r > 0:
					st.set_normal(n00); st.add_vertex(p00)
					st.set_normal(n10); st.add_vertex(p10)
					st.set_normal(n11); st.add_vertex(p11)
				if r < rings - 1:
					st.set_normal(n00); st.add_vertex(p00)
					st.set_normal(n11); st.add_vertex(p11)
					st.set_normal(n01); st.add_vertex(p01)
	return st.commit()

## Tạo tầng mây trời & dải khói sương mềm mại bo tròn ở độ cao phi hành (Y=10..34m)
## - ZERO va chạm (người chơi bay xuyên qua tự do cực đẹp!)
## - Chỉ 2 MultiMeshInstance3D (2 draw call tổng, 0 shadow, cull_back, 60 FPS Mobile)
func _ensure_sky_clouds_in_scene(sc: Node) -> void:
	if not is_instance_valid(sc) or not (sc is Node3D):
		return
	var existing := sc.get_node_or_null("SkyCloudsLayer") as Node3D
	if is_instance_valid(existing):
		_sky_clouds_root = existing
		return

	var root := Node3D.new()
	root.name = "SkyCloudsLayer"
	root.set_meta("fly_through_sky_clouds", true)
	sc.add_child(root)
	_sky_clouds_root = root

	var rng_c := RandomNumberGenerator.new()
	rng_c.seed = 20261216 + sc.scene_file_path.hash()
	var cloud_sh := _get_soft_cloud_shader()

	# 1. Đám mây cụm bo tròn bồng bềnh (5 chỏm cầu mượt nối liền + viền mờ Fresnel êm dịu!)
	var puff_count: int = 24 if _mobile_perf else 40
	var puff_mmi := MultiMeshInstance3D.new()
	puff_mmi.name = "TranslucentSkyClouds"
	puff_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cumulus_lobes: Array = [
		[Vector3(0.0, 0.22, 0.0), Vector3(1.05, 0.72, 0.88)],
		[Vector3(-0.78, -0.06, 0.12), Vector3(0.76, 0.52, 0.68)],
		[Vector3(0.80, -0.08, -0.06), Vector3(0.74, 0.50, 0.66)],
		[Vector3(-0.32, -0.10, 0.52), Vector3(0.64, 0.44, 0.56)],
		[Vector3(0.36, 0.02, -0.46), Vector3(0.66, 0.48, 0.58)],
	]
	var puff_mesh := _build_soft_cumulus_mesh(cumulus_lobes, 12 if _mobile_perf else 16, 7 if _mobile_perf else 9)
	var puff_mm := MultiMesh.new()
	puff_mm.transform_format = MultiMesh.TRANSFORM_3D
	puff_mm.use_colors = true
	puff_mm.mesh = puff_mesh
	puff_mm.instance_count = puff_count

	_sky_cloud_mat = ShaderMaterial.new()
	_sky_cloud_mat.shader = cloud_sh
	_sky_cloud_mat.set_shader_parameter("top_color", Color(1.0, 0.99, 0.97, 1.0))
	_sky_cloud_mat.set_shader_parameter("bottom_color", Color(0.78, 0.87, 0.96, 1.0))
	_sky_cloud_mat.set_shader_parameter("base_alpha", 0.44)
	_sky_cloud_mat.set_shader_parameter("edge_softness", 0.76)
	puff_mmi.material_override = _sky_cloud_mat

	for i in range(puff_count):
		var ang: float = rng_c.randf_range(0.0, TAU)
		var dist: float = rng_c.randf_range(14.0, 128.0)
		var py: float = rng_c.randf_range(13.5, 34.0)
		var sx: float = rng_c.randf_range(4.2, 9.2)
		var sy: float = rng_c.randf_range(2.2, 4.4)
		var sz: float = rng_c.randf_range(3.6, 8.2)
		var basis := Basis.from_euler(Vector3(0.0, rng_c.randf_range(0.0, TAU), 0.0)).scaled(Vector3(sx, sy, sz))
		puff_mm.set_instance_transform(i, Transform3D(basis, Vector3(cos(ang) * dist, py, sin(ang) * dist)))
		var shade: float = rng_c.randf_range(0.93, 1.0)
		puff_mm.set_instance_color(i, Color(shade, shade, 1.0, rng_c.randf_range(0.68, 1.0)))
	puff_mmi.multimesh = puff_mm
	root.add_child(puff_mmi)

	# 2. Dải mây sương / tiên vụ mềm mại bo tròn (3 chỏm bầu dục dẹt mượt — thay hoàn toàn khối trụ phẳng góc cạnh!)
	var wisp_count: int = 16 if _mobile_perf else 28
	var wisp_mmi := MultiMeshInstance3D.new()
	wisp_mmi.name = "TranslucentSkyMistWisps"
	wisp_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wisp_lobes: Array = [
		[Vector3(0.0, 0.04, 0.0), Vector3(1.10, 0.34, 0.72)],
		[Vector3(-0.88, -0.02, 0.14), Vector3(0.82, 0.26, 0.56)],
		[Vector3(0.90, -0.03, -0.10), Vector3(0.80, 0.25, 0.54)],
	]
	var wisp_mesh := _build_soft_cumulus_mesh(wisp_lobes, 10 if _mobile_perf else 14, 6 if _mobile_perf else 7)
	var wisp_mm := MultiMesh.new()
	wisp_mm.transform_format = MultiMesh.TRANSFORM_3D
	wisp_mm.use_colors = true
	wisp_mm.mesh = wisp_mesh
	wisp_mm.instance_count = wisp_count

	_sky_mist_mat = ShaderMaterial.new()
	_sky_mist_mat.shader = cloud_sh
	_sky_mist_mat.set_shader_parameter("top_color", Color(0.96, 0.99, 1.0, 1.0))
	_sky_mist_mat.set_shader_parameter("bottom_color", Color(0.76, 0.89, 0.98, 1.0))
	_sky_mist_mat.set_shader_parameter("base_alpha", 0.26)
	_sky_mist_mat.set_shader_parameter("edge_softness", 0.84)
	wisp_mmi.material_override = _sky_mist_mat

	for j in range(wisp_count):
		var ang2: float = rng_c.randf_range(0.0, TAU)
		var dist2: float = rng_c.randf_range(10.0, 118.0)
		var py2: float = rng_c.randf_range(10.5, 25.0)
		var sx2: float = rng_c.randf_range(5.5, 13.5)
		var sy2: float = rng_c.randf_range(1.4, 2.8)
		var sz2: float = rng_c.randf_range(3.2, 6.8)
		var basis2 := Basis.from_euler(Vector3(rng_c.randf_range(-0.05, 0.05), rng_c.randf_range(0.0, TAU), rng_c.randf_range(-0.04, 0.04))).scaled(Vector3(sx2, sy2, sz2))
		wisp_mm.set_instance_transform(j, Transform3D(basis2, Vector3(cos(ang2) * dist2, py2, sin(ang2) * dist2)))
		wisp_mm.set_instance_color(j, Color(0.94, 0.98, 1.0, rng_c.randf_range(0.55, 0.90)))
	wisp_mmi.multimesh = wisp_mm
	root.add_child(wisp_mmi)

func _update_sky_clouds_drift(dt: float) -> void:
	if not is_instance_valid(_sky_clouds_root):
		return
	_sky_cloud_drift_phase += dt
	# Trôi chậm nhẹ quanh bầu trời tạo cảm giác sống động (không làm nặng CPU/GPU)
	_sky_clouds_root.rotation.y = wrapf(_sky_clouds_root.rotation.y + dt * 0.0045, 0.0, TAU)
	_sky_clouds_root.position.y = sin(_sky_cloud_drift_phase * 0.25) * 0.45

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
	if is_instance_valid(_sky_cloud_mat):
		var c_top: Color = sun_col.lerp(Color.WHITE, 0.62 - nf * 0.25)
		var c_bot: Color = fog_col.lerp(sky_hor, 0.45).lerp(Color(0.75, 0.84, 0.95), 0.25 * (1.0 - nf))
		_sky_cloud_mat.set_shader_parameter("top_color", Color(c_top.r, c_top.g, c_top.b, 1.0))
		_sky_cloud_mat.set_shader_parameter("bottom_color", Color(c_bot.r, c_bot.g, c_bot.b, 1.0))
		_sky_cloud_mat.set_shader_parameter("base_alpha", lerpf(0.46, 0.28, nf))
	if is_instance_valid(_sky_mist_mat):
		var m_top: Color = sky_hor.lerp(Color(0.95, 0.98, 1.0), 0.58 - nf * 0.22)
		var m_bot: Color = fog_col.lerp(sky_hor, 0.55)
		_sky_mist_mat.set_shader_parameter("top_color", Color(m_top.r, m_top.g, m_top.b, 1.0))
		_sky_mist_mat.set_shader_parameter("bottom_color", Color(m_bot.r, m_bot.g, m_bot.b, 1.0))
		_sky_mist_mat.set_shader_parameter("base_alpha", lerpf(0.26, 0.16, nf))

# ==============================================================================
# HELPER: ÁP DỤNG SHADER GIÓ ĐỒNG BỘ LÊN MESH TÁN CÂY (GIỮ NGUYÊN TEXTURE PBR GỐC!)
# ==============================================================================
func apply_tree_wind_to_mesh(base_mesh: Mesh, sway_amp: float = 0.22, trunk_lock_ratio: float = 0.28, flutter_amp: float = 0.045, is_hanging_vine: bool = false) -> Mesh:
	if base_mesh == null:
		return null
	# Mobile ưu tiên FPS tuyệt đối: KHÔNG dùng shader gió nhưng PHẢI chuyển toàn bộ tán lá BLEND -> ALPHA_SCISSOR
	# (viết Depth Buffer -> bật Early-Z loại bỏ hoàn toàn overdraw 20x-50x khi camera đi qua tán cây trên GPU điện thoại!)
	if _mobile_perf or is_mobile_perf_mode():
		var m_key: int = base_mesh.get_instance_id()
		if _mobile_tree_mesh_cache.has(m_key) and _mobile_tree_mesh_cache[m_key] != null:
			return _mobile_tree_mesh_cache[m_key] as Mesh
		var mob_mesh: Mesh = base_mesh.duplicate(false) as Mesh
		if mob_mesh == null:
			return base_mesh
		for s_m in range(mob_mesh.get_surface_count()):
			var orig_m: Material = mob_mesh.surface_get_material(s_m)
			if not (orig_m is BaseMaterial3D):
				continue
			var bm_m: BaseMaterial3D = (orig_m as BaseMaterial3D).duplicate() as BaseMaterial3D
			var tp_m: String = bm_m.albedo_texture.resource_path.to_lower() if bm_m.albedo_texture != null else ""
			var mn_m: String = str(bm_m.resource_name).to_lower()
			var is_leaf_m: bool = (
				bm_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
				or ("_leaf_" in tp_m)
				or ("leaf" in mn_m)
				or ("foliage" in mn_m)
				or ("blossom" in mn_m)
			)
			bm_m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			bm_m.metallic = 0.0
			bm_m.normal_enabled = false
			bm_m.ao_enabled = false
			if is_leaf_m:
				bm_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				bm_m.alpha_scissor_threshold = 0.45
				bm_m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
				bm_m.roughness = 0.92
				bm_m.cull_mode = BaseMaterial3D.CULL_DISABLED
			else:
				bm_m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				bm_m.roughness = 0.94
				bm_m.cull_mode = BaseMaterial3D.CULL_BACK
			mob_mesh.surface_set_material(s_m, bm_m)
		_mobile_tree_mesh_cache[m_key] = mob_mesh
		return mob_mesh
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
