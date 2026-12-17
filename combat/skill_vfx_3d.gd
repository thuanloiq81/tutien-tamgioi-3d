extends Node
class_name SkillVFX3D

const PATH_THANH_VAN_KIEM: String = "res://assets_3d/thanh_van_kiem.glb"
const PATH_THAN_CON: String = "res://assets_3d/than_con.glb"
const PATH_THAN_BUA: String = "res://assets_3d/than_bua.glb"
static var _vfx_weapon_cache: Dictionary = {}
static var _vfx_prop_mesh_cache: Dictionary = {}

static func _vfx_lt(key: String, args: Array = []) -> String:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var loc := (ml as SceneTree).root.get_node_or_null("/root/Loc")
		if loc and loc.has_method("t"):
			return str(loc.call("t", key, args))
	return key

static func _load_vfx_prop_mesh(prop_name: String) -> Mesh:
	if _vfx_prop_mesh_cache.has(prop_name):
		return _vfx_prop_mesh_cache[prop_name] as Mesh
	var path: String = "res://assets_3d/vfx_props/%s.glb" % prop_name
	if not ResourceLoader.exists(path):
		return null
	var ps := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_REUSE) as PackedScene
	if not ps:
		return null
	var inst := ps.instantiate()
	var found_mesh: Mesh = null
	if inst:
		for ch in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := ch as MeshInstance3D
			if mi and mi.mesh != null:
				found_mesh = mi.mesh
				break
		inst.free()
	if found_mesh != null:
		_vfx_prop_mesh_cache[prop_name] = found_mesh
	return found_mesh

static func _get_vfx_weapon_scene(path: String) -> PackedScene:
	if _vfx_weapon_cache.has(path):
		return _vfx_weapon_cache[path] as PackedScene
	var ps: PackedScene = null
	if ResourceLoader.exists(path):
		ps = load(path) as PackedScene
	_vfx_weapon_cache[path] = ps
	return ps

# ==============================================================================
# HỆ THỐNG HIỆU ỨNG KỸ NĂNG 3D TIÊN HIỆP (Procedural Xianxia 3D Skill VFX)
# - Dịu mắt, không lóa (emission 1.3 - 1.8), tốc độ đạn vừa vặn (11 - 13 m/s).
# - Sử dụng Projectile3D và VFXArea3D chuẩn Godot: Bay mượt mà 100%, tự hủy sạch sẽ,
#   không bị đóng băng đứng yên, đầy đủ 24 chiêu thức độc bản chuẩn 2D sang 3D.
# ==============================================================================

static var _shader_energy: Shader = null
static var _shader_rune: Shader = null
static var _shader_crescent: Shader = null
static var _shader_shockwave: Shader = null
static var _shader_aura_dome: Shader = null
static var _shader_range_ring: Shader = null
static var _shader_soft_spark: Shader = null
static var _shader_claw_marks: Shader = null
static var _shader_plasma_beam: Shader = null
static var _shader_fissure_wave: Shader = null
static var _shader_telegraph: Shader = null
static var _shader_demonic_cloud: Shader = null
static var _shader_hex_shield: Shader = null
static var _shader_realistic_smoke: Shader = null
static var _shader_ground_scorch: Shader = null
static var _shader_realistic_fire: Shader = null
static var _shader_realistic_slash: Shader = null
static var _shader_realistic_ice: Shader = null
static var _shader_golden_bell: Shader = null
static var _shader_hit_impact: Shader = null

static var _noise_tex: ImageTexture = null
static var _tex_rune_formation: Texture2D = null
static var _tex_rune_by_lang: Dictionary = {}
static var _tex_impact_flare: Texture2D = null
static var _mesh_curved_slash: ArrayMesh = null
static var _mesh_temple_bell: ArrayMesh = null
static var _mesh_rock_chunk: ArrayMesh = null

# === NÂNG CẤP HIỆU NĂNG & CẢM GIÁC ĐÁNH (Theo chuẩn tối ưu Godot 4 Mobile & Chống tụt FPS khi đông người) ===
static var vfx_quality_level: int = 2 # 0 = Thấp (Mobile yếu), 1 = Trung bình, 2 = Cao
static var other_player_vfx_mode: int = 1 # 0 = Ẩn VFX người khác, 1 = Rút gọn khi đông, 2 = Đầy đủ
static var _platform_defaults_applied: bool = false
static var _active_vfx_count: int = 0
static var _active_light_count: int = 0
const MAX_ACTIVE_LIGHTS: int = 3
const CROWDED_VFX_THRESHOLD: int = 12
const HARD_VFX_CAP: int = 28

static func _is_mobile_perf() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

static func ensure_platform_defaults() -> void:
	if _platform_defaults_applied:
		return
	_platform_defaults_applied = true
	if _is_mobile_perf():
		vfx_quality_level = 0
		other_player_vfx_mode = 1
static var _shaders_prewarmed: bool = false
static var _hitstop_active: bool = false
static var _last_hitstop_ms: int = 0
static var _shared_quad_mesh: QuadMesh = null
static var _blob_shadow_mat: StandardMaterial3D = null
static var _blob_shadow_quad: QuadMesh = null
static var _shader_overhead_bars: Shader = null
static var _shader_overhead_hp_single: Shader = null

static func _get_shared_unit_quad() -> QuadMesh:
	if _shared_quad_mesh == null:
		_shared_quad_mesh = QuadMesh.new()
		_shared_quad_mesh.size = Vector2(0.22, 0.22)
	return _shared_quad_mesh

## Bóng tròn giả dưới chân kiểu MU Online (siêu nhẹ, không tốn pass bóng đổ thật của GPU)
static func attach_blob_shadow(target_node: Node3D, radius: float = 0.75) -> MeshInstance3D:
	if not is_instance_valid(target_node):
		return null
	var old := target_node.get_node_or_null("BlobShadow3D") as MeshInstance3D
	if old:
		old.scale = Vector3(radius, radius, 1.0)
		return old
	if _blob_shadow_quad == null:
		_blob_shadow_quad = QuadMesh.new()
		_blob_shadow_quad.size = Vector2(2.0, 2.0)
	if _blob_shadow_mat == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in range(64):
			var dy: float = (float(y) + 0.5) / 32.0 - 1.0
			for x in range(64):
				var dx: float = (float(x) + 0.5) / 32.0 - 1.0
				var r: float = sqrt(dx * dx + dy * dy)
				var a: float = clampf(1.0 - smoothstep(0.15, 0.98, r), 0.0, 1.0)
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a * a * 0.52))
		var tex := ImageTexture.create_from_image(img)
		_blob_shadow_mat = StandardMaterial3D.new()
		_blob_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_shadow_mat.albedo_texture = tex
		_blob_shadow_mat.no_depth_test = false
		_blob_shadow_mat.disable_receive_shadows = true
	var sh := MeshInstance3D.new()
	sh.name = "BlobShadow3D"
	sh.mesh = _blob_shadow_quad
	sh.material_override = _blob_shadow_mat
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh.rotation.x = -PI * 0.5
	sh.position = Vector3(0.0, 0.04, 0.0)
	sh.scale = Vector3(radius, radius, 1.0)
	target_node.add_child(sh)
	return sh

## Thanh HP (đỏ) + MP (xanh dương) billboard 3D sắc nét trên đầu nhân vật
static func attach_overhead_bars_3d(target_node: Node3D, base_y: float = 2.18, width: float = 1.54, height: float = 0.30) -> MeshInstance3D:
	if not is_instance_valid(target_node):
		return null
	var existing := target_node.get_node_or_null("OverheadBars3D") as MeshInstance3D
	if existing:
		existing.position = Vector3(0.0, base_y, 0.0)
		return existing
	if _shader_overhead_bars == null:
		_shader_overhead_bars = Shader.new()
		_shader_overhead_bars.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float hp_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float mp_ratio : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	float border_x = 0.016;
	float border_y = 0.065;
	bool is_rim = (UV.x < border_x || UV.x > 1.0 - border_x || UV.y < border_y || UV.y > 1.0 - border_y);
	float margin_x = 0.032;
	float u = clamp((UV.x - margin_x) / (1.0 - 2.0 * margin_x), 0.0, 1.0);
	bool inside_x = (UV.x >= margin_x && UV.x <= 1.0 - margin_x);
	vec3 col = is_rim ? vec3(0.02, 0.02, 0.04) : vec3(0.04, 0.05, 0.09);
	if (UV.x >= border_x && UV.x <= 1.0 - border_x && (abs(UV.y - border_y) < 0.028 || abs(UV.y - (1.0 - border_y)) < 0.028)) {
		col = vec3(0.88, 0.72, 0.32);
	}
	if (inside_x && UV.y >= 0.14 && UV.y <= 0.50) {
		float inner_y = (UV.y - 0.14) / 0.36;
		if (u <= hp_ratio) {
			col = mix(vec3(0.84, 0.08, 0.10), vec3(1.0, 0.30, 0.24), 1.0 - inner_y * 0.65);
		} else {
			col = vec3(0.16, 0.03, 0.04);
		}
	} else if (inside_x && UV.y >= 0.58 && UV.y <= 0.86) {
		float inner_y = (UV.y - 0.58) / 0.28;
		if (u <= mp_ratio) {
			col = mix(vec3(0.07, 0.42, 0.96), vec3(0.32, 0.78, 1.0), 1.0 - inner_y * 0.65);
		} else {
			col = vec3(0.03, 0.08, 0.20);
		}
	}
	ALBEDO = col;
}
"""
	var qm := QuadMesh.new()
	qm.size = Vector2(width, height)
	var mat := ShaderMaterial.new()
	mat.shader = _shader_overhead_bars
	mat.set_shader_parameter("hp_ratio", 1.0)
	mat.set_shader_parameter("mp_ratio", 1.0)
	var bar_mi := MeshInstance3D.new()
	bar_mi.name = "OverheadBars3D"
	bar_mi.mesh = qm
	bar_mi.material_override = mat
	bar_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar_mi.position = Vector3(0.0, base_y, 0.0)
	target_node.add_child(bar_mi)
	return bar_mi

static func update_overhead_bars_3d(target_node: Node3D, hp_cur: int, hp_max: int, mp_cur: int, mp_max: int, visible_flag: bool = true) -> void:
	if not is_instance_valid(target_node):
		return
	var bar_mi := target_node.get_node_or_null("OverheadBars3D") as MeshInstance3D
	if not bar_mi:
		return
	bar_mi.visible = visible_flag
	var mat := bar_mi.material_override as ShaderMaterial
	if mat:
		mat.set_shader_parameter("hp_ratio", clampf(float(hp_cur) / float(maxi(1, hp_max)), 0.0, 1.0))
		mat.set_shader_parameter("mp_ratio", clampf(float(mp_cur) / float(maxi(1, mp_max)), 0.0, 1.0))

## Thanh HP đơn sắc nét có viền đen & ánh kim cho Quái vật / Boss trên nền sáng
static func attach_overhead_hp_bar_3d(target_node: Node3D, base_y: float = 2.25, width: float = 1.42, height: float = 0.17) -> MeshInstance3D:
	if not is_instance_valid(target_node):
		return null
	var existing := target_node.get_node_or_null("OverheadHPBar3D") as MeshInstance3D
	if existing:
		existing.position = Vector3(0.0, base_y, 0.0)
		return existing
	if _shader_overhead_hp_single == null:
		_shader_overhead_hp_single = Shader.new()
		_shader_overhead_hp_single.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float hp_ratio : hint_range(0.0, 1.0) = 1.0;
uniform vec3 fill_col = vec3(0.92, 0.20, 0.18);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	float bx = 0.022;
	float by = 0.14;
	vec3 col = vec3(0.02, 0.02, 0.04);
	if (UV.x >= bx && UV.x <= 1.0 - bx && UV.y >= by && UV.y <= 1.0 - by) {
		float u = (UV.x - bx) / (1.0 - 2.0 * bx);
		float vy = (UV.y - by) / (1.0 - 2.0 * by);
		if (u <= hp_ratio) {
			col = mix(fill_col * 0.72, fill_col * 1.18, 1.0 - vy * 0.7);
		} else {
			col = vec3(0.12, 0.04, 0.05);
		}
	}
	ALBEDO = col;
}
"""
	var qm := QuadMesh.new()
	qm.size = Vector2(width, height)
	var mat := ShaderMaterial.new()
	mat.shader = _shader_overhead_hp_single
	mat.set_shader_parameter("hp_ratio", 1.0)
	mat.set_shader_parameter("fill_col", Vector3(0.92, 0.20, 0.18))
	var bar_mi := MeshInstance3D.new()
	bar_mi.name = "OverheadHPBar3D"
	bar_mi.mesh = qm
	bar_mi.material_override = mat
	bar_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar_mi.position = Vector3(0.0, base_y, 0.0)
	target_node.add_child(bar_mi)
	return bar_mi

static func update_overhead_hp_bar_3d(target_node: Node3D, hp_cur: int, hp_max: int, visible_flag: bool = true, fill_color: Color = Color(0.92, 0.20, 0.18)) -> void:
	if not is_instance_valid(target_node):
		return
	var bar_mi := target_node.get_node_or_null("OverheadHPBar3D") as MeshInstance3D
	if not bar_mi:
		return
	bar_mi.visible = visible_flag
	var mat := bar_mi.material_override as ShaderMaterial
	if mat:
		mat.set_shader_parameter("hp_ratio", clampf(float(hp_cur) / float(maxi(1, hp_max)), 0.0, 1.0))
		mat.set_shader_parameter("fill_col", Vector3(fill_color.r, fill_color.g, fill_color.b))

## Tạo texture Noise 3 kênh liền mạch (R: Khói/Lửa FBM, G: Voronoi Vết Nứt/Băng, B: Hòa Tan Viền Tự Nhiên)
static func _ensure_noise_texture() -> ImageTexture:
	if _noise_tex != null:
		return _noise_tex
	var size: int = 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var fn_fbm := FastNoiseLite.new()
	fn_fbm.seed = 104729
	fn_fbm.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn_fbm.frequency = 0.055
	fn_fbm.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn_fbm.fractal_octaves = 4

	var fn_cell := FastNoiseLite.new()
	fn_cell.seed = 33911
	fn_cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn_cell.frequency = 0.085
	fn_cell.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB

	var fn_detail := FastNoiseLite.new()
	fn_detail.seed = 77213
	fn_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn_detail.frequency = 0.14
	fn_detail.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn_detail.fractal_octaves = 3

	for y in range(size):
		var v: float = float(y) / float(size)
		for x in range(size):
			var u: float = float(x) / float(size)
			# Seamless torus-mapped sampling coordinates (không bao giờ lộ viền UV khi cuộn!)
			var nx: float = cos(u * TAU) * 28.0
			var ny: float = sin(u * TAU) * 28.0
			var nz: float = cos(v * TAU) * 28.0
			var nw: float = sin(v * TAU) * 28.0
			var r_val: float = clampf(0.5 + 0.5 * fn_fbm.get_noise_3d(nx + nw * 0.45, ny + nz * 0.45, nz - nw * 0.45), 0.0, 1.0)
			var g_val: float = clampf(0.5 + 0.5 * fn_cell.get_noise_3d(nx + nw * 0.35, ny, nz), 0.0, 1.0)
			var b_val: float = clampf(0.5 + 0.5 * fn_detail.get_noise_3d(nx - nw * 0.4, ny + nz * 0.4, nw), 0.0, 1.0)
			img.set_pixel(x, y, Color(r_val, g_val, b_val, 1.0))
	_noise_tex = ImageTexture.create_from_image(img)
	return _noise_tex

## Lưới dải chém cong 3D thực thụ (thay thế Quad 2D phẳng cho Kiếm Trảm)
static func _get_curved_slash_mesh() -> ArrayMesh:
	if _mesh_curved_slash != null:
		return _mesh_curved_slash
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 20
	var arc_span: float = deg_to_rad(136.0)
	var prev_in: Vector3
	var prev_out: Vector3
	var prev_u: float = 0.0
	for i in range(segs + 1):
		var u: float = float(i) / float(segs)
		var ang: float = lerpf(-arc_span * 0.5, arc_span * 0.5, u)
		var taper: float = sin(u * PI)
		var r_out: float = 1.0 + 0.08 * taper
		var r_in: float = lerpf(0.96, 0.38, taper)
		var dir_xz := Vector3(sin(ang), 0.0, cos(ang))
		var p_out := dir_xz * r_out
		var p_in := dir_xz * r_in + Vector3(0.0, -0.06 * taper, 0.0)
		if i > 0:
			st.set_uv(Vector2(prev_u, 0.0)); st.set_normal(Vector3.UP); st.add_vertex(prev_in)
			st.set_uv(Vector2(prev_u, 1.0)); st.set_normal(Vector3.UP); st.add_vertex(prev_out)
			st.set_uv(Vector2(u, 1.0)); st.set_normal(Vector3.UP); st.add_vertex(p_out)

			st.set_uv(Vector2(prev_u, 0.0)); st.set_normal(Vector3.UP); st.add_vertex(prev_in)
			st.set_uv(Vector2(u, 1.0)); st.set_normal(Vector3.UP); st.add_vertex(p_out)
			st.set_uv(Vector2(u, 0.0)); st.set_normal(Vector3.UP); st.add_vertex(p_in)
		prev_in = p_in
		prev_out = p_out
		prev_u = u
	st.generate_normals()
	_mesh_curved_slash = st.commit()
	return _mesh_curved_slash

## Lưới Chuông Chùa 3D đúc liền khối (Kim Chung Tráo liền mạch, không ghép hình trụ/cầu thô)
static func _get_temple_bell_mesh() -> ArrayMesh:
	if _mesh_temple_bell != null:
		return _mesh_temple_bell
	var profile: Array[Vector2] = [
		Vector2(1.50, 0.06),
		Vector2(1.42, 0.18),
		Vector2(1.24, 0.36),
		Vector2(1.13, 0.65),
		Vector2(1.06, 1.05),
		Vector2(0.98, 1.48),
		Vector2(0.90, 1.82),
		Vector2(0.74, 2.08),
		Vector2(0.48, 2.26),
		Vector2(0.20, 2.36),
		Vector2(0.02, 2.40)
	]
	var rad_segs: int = 28
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r_idx in range(profile.size() - 1):
		var a: Vector2 = profile[r_idx]
		var b: Vector2 = profile[r_idx + 1]
		var v0: float = float(r_idx) / float(profile.size() - 1)
		var v1: float = float(r_idx + 1) / float(profile.size() - 1)
		for s in range(rad_segs):
			var u0: float = float(s) / float(rad_segs)
			var u1: float = float(s + 1) / float(rad_segs)
			var th0: float = u0 * TAU
			var th1: float = u1 * TAU
			var p00 := Vector3(cos(th0) * a.x, a.y, sin(th0) * a.x)
			var p10 := Vector3(cos(th1) * a.x, a.y, sin(th1) * a.x)
			var p01 := Vector3(cos(th0) * b.x, b.y, sin(th0) * b.x)
			var p11 := Vector3(cos(th1) * b.x, b.y, sin(th1) * b.x)

			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)

			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	st.generate_normals()
	_mesh_temple_bell = st.commit()
	return _mesh_temple_bell

## Khối đá/mảnh vỡ 3D đa giác bất đối xứng cho hiệu ứng đất đá / băng tinh văng tung tóe
static func _get_rock_chunk_mesh() -> ArrayMesh:
	if _mesh_rock_chunk != null:
		return _mesh_rock_chunk
	var pts: Array[Vector3] = [
		Vector3(0.0, 0.14, 0.02),
		Vector3(0.13, 0.02, 0.04),
		Vector3(-0.02, -0.01, 0.12),
		Vector3(-0.11, 0.03, -0.03),
		Vector3(0.03, 0.01, -0.11),
		Vector3(0.01, -0.12, 0.0)
	]
	var tris: Array[int] = [
		0, 1, 2,  0, 2, 3,  0, 3, 4,  0, 4, 1,
		5, 2, 1,  5, 3, 2,  5, 4, 3,  5, 1, 4
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx in tris:
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(pts[idx])
	st.generate_normals()
	_mesh_rock_chunk = st.commit()
	return _mesh_rock_chunk

static func is_crowded_vfx() -> bool:
	var th: int = 6 if _is_mobile_perf() else CROWDED_VFX_THRESHOLD
	return _active_vfx_count >= th

static func _track_vfx_node(node: Node) -> void:
	if not is_instance_valid(node):
		return
	_active_vfx_count += 1
	node.tree_exiting.connect(func():
		_active_vfx_count = maxi(0, _active_vfx_count - 1)
	, CONNECT_ONE_SHOT)

static func _try_acquire_vfx_light(parent: Node3D, col: Color, energy: float, omni_range: float, pos: Vector3 = Vector3.ZERO) -> OmniLight3D:
	if not is_instance_valid(parent):
		return null
	if _is_mobile_perf() or vfx_quality_level <= 0 or is_crowded_vfx() or _active_light_count >= MAX_ACTIVE_LIGHTS:
		return null
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = energy
	light.omni_range = omni_range
	light.position = pos
	_active_light_count += 1
	light.tree_exiting.connect(func():
		_active_light_count = maxi(0, _active_light_count - 1)
	, CONNECT_ONE_SHOT)
	parent.add_child(light)
	return light

static func should_spawn_remote_vfx(is_ultimate: bool = false) -> bool:
	ensure_platform_defaults()
	var hard_cap: int = 14 if _is_mobile_perf() else HARD_VFX_CAP
	var crowd_th: int = 6 if _is_mobile_perf() else CROWDED_VFX_THRESHOLD
	if other_player_vfx_mode <= 0 or _active_vfx_count >= hard_cap:
		return false
	if other_player_vfx_mode == 1 and _active_vfx_count >= crowd_th:
		return is_ultimate
	return true

static func is_low_lod_at(tree_root: Node, pos: Vector3) -> bool:
	if vfx_quality_level <= 0 or is_crowded_vfx():
		return true
	if tree_root == null or not tree_root.is_inside_tree():
		return false
	var vp := tree_root.get_viewport()
	if vp:
		var cam := vp.get_camera_3d()
		if cam and cam.global_position.distance_squared_to(pos) > 26.0 * 26.0:
			return true
	return false

static func get_lod_particle_count(base_amount: int, tree_root: Node = null, pos: Vector3 = Vector3.ZERO) -> int:
	if is_crowded_vfx():
		return maxi(3, int(round(float(base_amount) * 0.35)))
	if vfx_quality_level <= 0:
		return maxi(4, int(round(float(base_amount) * 0.45)))
	if vfx_quality_level == 1 or (tree_root != null and is_low_lod_at(tree_root, pos)):
		return maxi(6, int(round(float(base_amount) * 0.65)))
	return maxi(4, base_amount)

## Làm ấm (prewarm) toàn bộ 13 Spatial Shader 1 lần lúc vào màn -> chống khựng FPS khi tung chiêu đầu tiên!
static func prewarm_shaders(tree_root: Node) -> void:
	ensure_platform_defaults()
	if _shaders_prewarmed or tree_root == null or not tree_root.is_inside_tree():
		return
	_shaders_prewarmed = true
	_ensure_shaders()
	var holder := Node3D.new()
	holder.name = "VFXShaderPrewarm"
	holder.position = Vector3(0.0, 1.0, 0.0)
	holder.scale = Vector3(0.001, 0.001, 0.001)
	var all_shaders: Array[Shader] = [
		_shader_energy, _shader_rune, _shader_crescent, _shader_shockwave,
		_shader_aura_dome, _shader_range_ring, _shader_soft_spark, _shader_claw_marks,
		_shader_plasma_beam, _shader_fissure_wave, _shader_telegraph, _shader_demonic_cloud,
		_shader_hex_shield, _shader_realistic_smoke, _shader_ground_scorch,
		_shader_realistic_fire, _shader_realistic_slash, _shader_realistic_ice,
		_shader_golden_bell, _shader_hit_impact
	]
	var n_tex := _ensure_noise_texture()
	_ensure_vfx_textures()
	var q := _get_shared_unit_quad()
	for sh in all_shaders:
		if sh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.extra_cull_margin = 100.0
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("noise_tex", n_tex)
		if _tex_rune_formation != null:
			sm.set_shader_parameter("rune_tex", _tex_rune_formation)
			sm.set_shader_parameter("has_rune_tex", true)
		if _tex_impact_flare != null:
			sm.set_shader_parameter("impact_tex", _tex_impact_flare)
			sm.set_shader_parameter("has_impact_tex", true)
		mi.material_override = sm
		holder.add_child(mi)
	# Làm ấm trước cả 5 mô hình 3D kỹ năng PBR (Băng, Đỉnh Đồng, Hoa Sen, Trụ Ngọc, Chuông Kim Cang) -> triệt tiêu khựng lần đầu tung chiêu!
	for prop_name in ["vfx_ice_crystal", "vfx_bronze_cauldron", "vfx_sacred_lotus", "vfx_jade_pillar", "vfx_golden_bell"]:
		var pm := _load_vfx_prop_mesh(prop_name)
		if pm != null:
			var pmi := MeshInstance3D.new()
			pmi.mesh = pm
			pmi.extra_cull_margin = 100.0
			holder.add_child(pmi)
	# Làm ấm trước pipeline GPUParticles3D (Quad + Sphere) & StandardMaterial3D unshaded trên GLES3 Mobile!
	var warm_gpu := GPUParticles3D.new()
	warm_gpu.amount = 2
	warm_gpu.lifetime = 0.15
	warm_gpu.one_shot = true
	warm_gpu.emitting = true
	warm_gpu.extra_cull_margin = 100.0
	var wp_mat := ParticleProcessMaterial.new()
	warm_gpu.process_material = wp_mat
	var wp_quad := QuadMesh.new()
	wp_quad.size = Vector2(0.05, 0.05)
	var wp_sm := StandardMaterial3D.new()
	wp_sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wp_sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wp_sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	wp_sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	wp_quad.material = wp_sm
	warm_gpu.draw_pass_1 = wp_quad
	holder.add_child(warm_gpu)
	# Làm ấm trước cả 2 SystemFont chiến đấu + bộ ký tự tiếng Việt / icon để lần giết quái đầu KHÔNG bị đứng hình nạp font Windows!
	var lbl_dmg := Label3D.new()
	lbl_dmg.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl_dmg.font = _get_combat_font(true)
	lbl_dmg.font_size = 66
	lbl_dmg.outline_size = 16
	lbl_dmg.text = "-0123456789, 💥🗡🛡 BẠO KÍCH XUYÊN GIÁP!"
	lbl_dmg.extra_cull_margin = 100.0
	holder.add_child(lbl_dmg)
	var lbl_call := Label3D.new()
	lbl_call.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl_call.font = _get_combat_font(false)
	lbl_call.font_size = 58
	lbl_call.outline_size = 15
	lbl_call.text = "+EXP | Rơi Hạ Trung Thượng Cực Tiên phẩm Linh Thạch Thảo Khoáng ★ 💨 HỤT NÉ!"
	lbl_call.extra_cull_margin = 100.0
	holder.add_child(lbl_call)
	tree_root.add_child(holder)
	var holder_ref: WeakRef = weakref(holder)
	tree_root.get_tree().create_timer(0.15).timeout.connect(func():
		var h_node: Node = holder_ref.get_ref() as Node
		if is_instance_valid(h_node):
			h_node.queue_free()
	, CONNECT_ONE_SHOT)

## Hitstop nhẹ (0.03–0.05s) khi trúng chí mạng / nổ chiêu cuối -> tạo trọng lượng "đã tay"!
static func trigger_hitstop(tree_root: Node, duration: float = 0.035, time_scale: float = 0.22) -> void:
	if _hitstop_active or tree_root == null or not tree_root.is_inside_tree():
		return
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_hitstop_ms < 280:
		return
	_hitstop_active = true
	_last_hitstop_ms = now_ms
	var prev_scale: float = Engine.time_scale
	Engine.time_scale = clampf(time_scale, 0.10, 0.50)
	tree_root.get_tree().create_timer(clampf(duration, 0.02, 0.06), true, false, true).timeout.connect(func():
		Engine.time_scale = prev_scale if prev_scale > 0.1 else 1.0
		_hitstop_active = false
	, CONNECT_ONE_SHOT)

## Hàm tạo đuôi hạt GPUParticles3D dùng chung (thay thế hoàn toàn CPUParticles3D nặng CPU!)
static func _create_gpu_trail_particles(color: Color, amount: int, lifetime: float, dir: Vector3, spread: float, v_min: float, v_max: float, p_size: float = 0.20, sphere_rad: float = 0.0) -> GPUParticles3D:
	_ensure_shaders()
	var gpu := GPUParticles3D.new()
	gpu.emitting = true
	gpu.amount = get_lod_particle_count(amount)
	gpu.lifetime = lifetime
	gpu.local_coords = false
	var pm := ParticleProcessMaterial.new()
	if sphere_rad > 0.0:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = sphere_rad
	pm.direction = dir
	pm.spread = spread
	pm.gravity = Vector3(0.0, 0.25 if sphere_rad > 0.0 else 0.0, 0.0)
	pm.initial_velocity_min = v_min
	pm.initial_velocity_max = v_max
	pm.scale_min = 0.65
	pm.scale_max = 1.15
	pm.color = color
	gpu.process_material = pm

	var q := QuadMesh.new()
	q.size = Vector2(p_size, p_size)
	var sm := ShaderMaterial.new()
	sm.shader = _shader_soft_spark
	sm.set_shader_parameter("tint_color", color)
	sm.set_shader_parameter("intensity", 2.0)
	q.material = sm
	gpu.draw_pass_1 = q
	return gpu

static func _get_palette(base_col: Color) -> Dictionary:
	var core := base_col.lerp(Color(1.0, 0.99, 0.96, base_col.a), 0.72)
	var edge := Color.from_hsv(fmod(base_col.h + 0.085, 1.0), clampf(base_col.s * 1.15, 0.45, 1.0), clampf(base_col.v * 0.72, 0.25, 1.0), base_col.a)
	return {"core": core, "mid": base_col, "edge": edge}

static func _get_localized_rune_texture() -> Texture2D:
	var lang: String = "vi"
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var loc := (ml as SceneTree).root.get_node_or_null("Loc")
		if loc and loc.has_method("get_language"):
			lang = str(loc.call("get_language"))
	if _tex_rune_by_lang.has(lang) and _tex_rune_by_lang[lang] != null:
		return _tex_rune_by_lang[lang] as Texture2D
	var path: String = "res://Assets/vfx/rune_formation_1024.png"
	if lang == "en" and ResourceLoader.exists("res://Assets/vfx/rune_formation_en_1024.png"):
		path = "res://Assets/vfx/rune_formation_en_1024.png"
	elif lang == "zh_TW" and ResourceLoader.exists("res://Assets/vfx/rune_formation_zh_tw_1024.png"):
		path = "res://Assets/vfx/rune_formation_zh_tw_1024.png"
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			_tex_rune_by_lang[lang] = tex
			return tex
	return _tex_rune_formation

static func _ensure_vfx_textures() -> void:
	if _tex_rune_formation == null and ResourceLoader.exists("res://Assets/vfx/rune_formation_1024.png"):
		_tex_rune_formation = load("res://Assets/vfx/rune_formation_1024.png") as Texture2D
		if _tex_rune_formation != null:
			_tex_rune_by_lang["vi"] = _tex_rune_formation
	if _tex_impact_flare == null and ResourceLoader.exists("res://Assets/vfx/impact_flare_512.png"):
		_tex_impact_flare = load("res://Assets/vfx/impact_flare_512.png") as Texture2D

static func _ensure_shaders() -> void:
	_ensure_vfx_textures()
	if _shader_energy == null:
		_shader_energy = Shader.new()
		_shader_energy.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 mid_color : source_color = vec4(0.3, 0.85, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.15, 0.3, 0.95, 1.0);
uniform float intensity = 1.8;
uniform float speed = 2.6;
uniform float alpha_mult = 1.0;

void fragment() {
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.85);
	float wave = 0.5 + 0.5 * sin(UV.y * 14.0 - TIME * speed + sin(UV.x * 9.0 + TIME * 1.7));
	vec3 col = mix(core_color.rgb, mid_color.rgb, clamp(fresnel * 1.3 + wave * 0.25, 0.0, 1.0));
	col = mix(col, edge_color.rgb, smoothstep(0.45, 0.95, fresnel));
	ALBEDO = col * intensity;
	ALPHA = clamp((0.42 + fresnel * 0.58) * alpha_mult * mid_color.a, 0.0, 1.0);
}
"""
	if _shader_rune == null:
		_shader_rune = Shader.new()
		_shader_rune.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D rune_tex : filter_linear_mipmap, repeat_disable;
uniform bool has_rune_tex = false;
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.9, 1.0);
uniform vec4 mid_color : source_color = vec4(0.25, 0.9, 0.85, 1.0);
uniform vec4 edge_color : source_color = vec4(0.15, 0.35, 0.95, 1.0);
uniform float intensity = 1.85;
uniform float alpha_mult = 1.0;
uniform float spin_speed = 0.38;

vec2 rot2d(vec2 uv, float ang) {
	vec2 c = uv - vec2(0.5);
	float s = sin(ang);
	float co = cos(ang);
	return vec2(c.x * co - c.y * s, c.x * s + c.y * co) + vec2(0.5);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float mask = smoothstep(1.0, 0.95, r);
	if (has_rune_tex) {
		// 2 lớp Cổ Ngữ Bát Quái (R) & Bát Giác Liên Hoa Thái Cực (G) xoay ngược chiều mượt mà trong 1 draw call!
		vec2 uv_outer = rot2d(UV, TIME * spin_speed);
		vec2 uv_inner = rot2d(UV, -TIME * spin_speed * 1.38);
		float outer_seal = texture(rune_tex, uv_outer).r;
		float inner_star = texture(rune_tex, uv_inner).g;
		float qi_glow = texture(rune_tex, uv_outer).b;
		float qi_wave = 0.72 + 0.28 * sin(r * 16.0 - TIME * 4.2);
		float crisp = clamp(outer_seal * 1.15 + inner_star * 1.10, 0.0, 1.0);
		float halo = qi_glow * qi_wave * 0.62;
		float pat = clamp(crisp + halo, 0.0, 1.0);
		vec3 col = mix(edge_color.rgb, mid_color.rgb, smoothstep(0.96, 0.28, r));
		col = mix(col, core_color.rgb, clamp(pow(crisp, 1.35) * 0.82 + smoothstep(0.20, 0.0, r) * 0.35, 0.0, 1.0));
		ALBEDO = col * intensity * (0.86 + 0.14 * qi_wave);
		ALPHA = clamp(pat * mask * alpha_mult, 0.0, 0.96);
	} else {
		float a = atan(p.y, p.x);
		float ring1 = smoothstep(0.032, 0.0, abs(r - 0.92));
		float ring2 = smoothstep(0.024, 0.0, abs(r - 0.72));
		float ring3 = smoothstep(0.022, 0.0, abs(r - 0.38));
		float octagram = smoothstep(0.03, 0.0, abs(r - (0.56 + 0.14 * cos(a * 8.0 + TIME * 1.6))));
		float pattern = clamp(ring1 + ring2 * 0.85 + ring3 * 0.8 + octagram * 0.9, 0.0, 1.0);
		vec3 col = mix(edge_color.rgb, mid_color.rgb, smoothstep(0.95, 0.35, r));
		col = mix(col, core_color.rgb, clamp(ring1 + octagram * 0.65, 0.0, 1.0));
		ALBEDO = col * intensity;
		ALPHA = pattern * mask * alpha_mult;
	}
}
"""
	if _shader_crescent == null:
		_shader_crescent = Shader.new()
		_shader_crescent.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 mid_color : source_color = vec4(0.3, 0.85, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.2, 0.35, 1.0, 1.0);
uniform float intensity = 2.2;
uniform float alpha_mult = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r_out = length(p);
	float r_in = length(p - vec2(0.0, -0.28));
	float crescent = smoothstep(0.98, 0.76, r_out) * smoothstep(0.62, 0.86, r_in) * smoothstep(-0.15, 0.25, p.y);
	float streak = 0.75 + 0.25 * sin(atan(p.y, p.x) * 18.0 + TIME * 12.0);
	float hot_edge = smoothstep(0.80, 0.94, r_out) * crescent;
	vec3 col = mix(edge_color.rgb, mid_color.rgb, crescent);
	col = mix(col, core_color.rgb, clamp(hot_edge * 1.4, 0.0, 1.0));
	ALBEDO = col * intensity;
	ALPHA = clamp(crescent * streak * alpha_mult, 0.0, 1.0);
}
"""
	if _shader_shockwave == null:
		_shader_shockwave = Shader.new()
		_shader_shockwave.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D impact_tex : filter_linear_mipmap, repeat_disable;
uniform bool has_impact_tex = false;
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.9, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.55, 0.15, 1.0);
uniform vec4 edge_color : source_color = vec4(0.85, 0.15, 0.25, 1.0);
uniform float intensity = 2.1;
uniform float alpha_mult = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float mask = smoothstep(1.0, 0.90, r);
	if (has_impact_tex) {
		float ca = cos(TIME * 2.4);
		float sa = sin(TIME * 2.4);
		vec2 c = UV - vec2(0.5);
		vec2 ruv = vec2(c.x * ca - c.y * sa, c.x * sa + c.y * ca) + vec2(0.5);
		float splash = texture(impact_tex, ruv).g;
		float hot = pow(splash, 1.8);
		vec3 col = mix(edge_color.rgb, mid_color.rgb, smoothstep(0.08, 0.65, splash));
		col = mix(col, core_color.rgb, clamp(hot * 1.15, 0.0, 1.0));
		ALBEDO = col * intensity;
		ALPHA = clamp(splash * mask * alpha_mult, 0.0, 1.0);
	} else {
		float a = atan(p.y, p.x);
		float wobble = 0.035 * sin(a * 10.0 + TIME * 9.0);
		float ring = smoothstep(0.18, 0.0, abs(r - (0.76 + wobble)));
		float inner = smoothstep(0.10, 0.0, abs(r - (0.50 - wobble)));
		vec3 col = mix(edge_color.rgb, mid_color.rgb, ring);
		col = mix(col, core_color.rgb, clamp(ring * 0.65 + inner * 0.5, 0.0, 1.0));
		ALBEDO = col * intensity;
		ALPHA = clamp((ring + inner * 0.55) * mask * alpha_mult, 0.0, 1.0);
	}
}
"""
	if _shader_aura_dome == null:
		_shader_aura_dome = Shader.new()
		_shader_aura_dome.code = """
shader_type spatial;
render_mode unshaded, cull_back, blend_add, depth_draw_never;
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.88, 1.0);
uniform vec4 mid_color : source_color = vec4(0.30, 0.92, 0.85, 1.0);
uniform vec4 edge_color : source_color = vec4(0.15, 0.45, 1.0, 1.0);
uniform float intensity = 1.55;
uniform float alpha_mult = 1.0;

void fragment() {
	float ndotv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.35);
	float flow1 = 0.5 + 0.5 * sin(UV.y * 22.0 - TIME * 2.8 + sin(UV.x * 12.0 + TIME * 1.4));
	float flow2 = 0.5 + 0.5 * sin((UV.x * 18.0 + UV.y * 12.0) - TIME * 2.0);
	float veil = 0.08 + fresnel * 0.72 + flow1 * flow2 * 0.14;
	vec3 col = mix(mid_color.rgb, edge_color.rgb, smoothstep(0.25, 0.85, fresnel));
	col = mix(col, core_color.rgb, clamp(pow(fresnel, 3.0) * 1.2 + flow1 * 0.18, 0.0, 1.0));
	ALBEDO = col * intensity;
	ALPHA = clamp(veil * alpha_mult, 0.0, 0.88);
}
"""
	if _shader_range_ring == null:
		_shader_range_ring = Shader.new()
		_shader_range_ring.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.85, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.45, 0.12, 1.0);
uniform vec4 edge_color : source_color = vec4(0.85, 0.18, 0.25, 1.0);
uniform float intensity = 1.35;
uniform float alpha_mult = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float outer_rim = smoothstep(0.032, 0.0, abs(r - 0.975));
	float soft_band = smoothstep(0.14, 0.0, abs(r - 0.93)) * 0.32;
	float dashes = (0.55 + 0.45 * sin(a * 24.0 + TIME * 2.2)) * smoothstep(0.045, 0.0, abs(r - 0.94));
	float inner_mist = smoothstep(0.98, 0.35, r) * 0.07;
	float mask = smoothstep(1.0, 0.985, r);
	vec3 col = mix(edge_color.rgb, mid_color.rgb, clamp(outer_rim + dashes, 0.0, 1.0));
	col = mix(col, core_color.rgb, clamp(outer_rim * 0.75, 0.0, 1.0));
	ALBEDO = col * intensity;
	ALPHA = clamp((outer_rim * 0.82 + soft_band + dashes * 0.40 + inner_mist) * mask * alpha_mult, 0.0, 0.85);
}
"""
	if _shader_soft_spark == null:
		_shader_soft_spark = Shader.new()
		_shader_soft_spark.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 tint_color : source_color = vec4(1.0, 0.85, 0.45, 1.0);
uniform float intensity = 2.4;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float core = exp(-r * r * 9.5);
	float flare = exp(-abs(p.x) * 14.0) * exp(-abs(p.y) * 3.5) + exp(-abs(p.y) * 14.0) * exp(-abs(p.x) * 3.5);
	float glow = clamp(core + flare * 0.42, 0.0, 1.0) * smoothstep(1.0, 0.2, r);
	vec3 col = mix(tint_color.rgb, vec3(1.0, 0.99, 0.95), core * 0.75) * COLOR.rgb;
	ALBEDO = col * intensity;
	ALPHA = clamp(glow * COLOR.a, 0.0, 1.0);
}
"""
	if _shader_claw_marks == null:
		_shader_claw_marks = Shader.new()
		_shader_claw_marks.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.38, 0.18, 1.0);
uniform vec4 edge_color : source_color = vec4(0.85, 0.10, 0.25, 1.0);
uniform float intensity = 2.6;
uniform float alpha_mult = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// 3 vệt móng vuốt cong sắc bén xé toạc không khí
	float bend = -0.24 * p.x * p.x;
	float taper = smoothstep(1.0, 0.12, abs(p.x));
	float w = 0.055 * taper + 0.008;
	float j1 = 0.014 * sin(p.x * 22.0 + TIME * 18.0);
	float c1 = smoothstep(w, 0.0, abs((p.y - bend) - 0.36 + j1)) * taper;
	float c2 = smoothstep(w * 1.25, 0.0, abs((p.y - bend * 1.1) + j1 * 0.8)) * smoothstep(1.0, 0.04, abs(p.x));
	float c3 = smoothstep(w, 0.0, abs((p.y - bend) + 0.36 - j1)) * taper;
	float slash = clamp(c1 + c2 * 1.18 + c3, 0.0, 1.0);
	float mist = smoothstep(0.65, 0.0, abs(p.y - bend)) * taper * 0.18;
	vec3 col = mix(edge_color.rgb, mid_color.rgb, slash);
	col = mix(col, core_color.rgb, pow(slash, 2.2));
	ALBEDO = col * intensity;
	ALPHA = clamp((slash + mist) * alpha_mult, 0.0, 1.0);
}
"""
	if _shader_plasma_beam == null:
		_shader_plasma_beam = Shader.new()
		_shader_plasma_beam.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 core_color : source_color = vec4(1.0, 0.99, 0.96, 1.0);
uniform vec4 mid_color : source_color = vec4(0.35, 0.88, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.18, 0.35, 1.0, 1.0);
uniform float intensity = 2.5;
uniform float alpha_mult = 1.0;

void fragment() {
	float dx = abs(UV.x - 0.5) * 2.0;
	float wave = 0.08 * sin(UV.y * 28.0 - TIME * 16.0) + 0.05 * cos(UV.y * 43.0 + TIME * 11.0);
	float d = clamp(dx + wave * dx, 0.0, 1.0);
	float core = smoothstep(0.28, 0.0, d);
	float aura = smoothstep(1.0, 0.12, d) * 0.72;
	float end_fade = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.90, UV.y);
	vec3 col = mix(edge_color.rgb, mid_color.rgb, aura);
	col = mix(col, core_color.rgb, core);
	ALBEDO = col * intensity;
	ALPHA = clamp((core + aura) * end_fade * alpha_mult, 0.0, 1.0);
}
"""
	if _shader_fissure_wave == null:
		_shader_fissure_wave = Shader.new()
		_shader_fissure_wave.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D impact_tex : filter_linear_mipmap, repeat_disable;
uniform bool has_impact_tex = false;
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.78, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.48, 0.12, 1.0);
uniform vec4 edge_color : source_color = vec4(0.75, 0.16, 0.06, 1.0);
uniform float intensity = 2.4;
uniform float alpha_mult = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float mask = smoothstep(1.0, 0.92, r);
	if (has_impact_tex) {
		float cracks = texture(impact_tex, UV).b;
		float shock = texture(impact_tex, UV).g * 0.55;
		float pulse = 0.82 + 0.18 * sin(r * 12.0 - TIME * 7.5);
		float pat = clamp(cracks * 1.18 + shock, 0.0, 1.0);
		vec3 col = mix(edge_color.rgb, mid_color.rgb, smoothstep(0.10, 0.65, pat));
		col = mix(col, core_color.rgb, clamp(pow(cracks, 1.45) * 1.15, 0.0, 1.0));
		ALBEDO = col * intensity * pulse;
		ALPHA = clamp(pat * mask * alpha_mult, 0.0, 1.0);
	} else {
		float a = atan(p.y, p.x);
		float crack_ang = abs(sin(a * 7.0 + sin(r * 14.0 - TIME * 4.0) * 1.4));
		float cracks = smoothstep(0.92, 1.0, crack_ang) * smoothstep(0.96, 0.08, r);
		float shock = smoothstep(0.14, 0.0, abs(r - 0.82)) * 0.85;
		float center_heat = exp(-r * r * 6.5) * 0.75;
		float pat = clamp(cracks + shock + center_heat, 0.0, 1.0);
		vec3 col = mix(edge_color.rgb, mid_color.rgb, pat);
		col = mix(col, core_color.rgb, clamp(cracks * 0.85 + center_heat, 0.0, 1.0));
		ALBEDO = col * intensity;
		ALPHA = pat * mask * alpha_mult;
	}
}
"""
	if _shader_telegraph == null:
		_shader_telegraph = Shader.new()
		_shader_telegraph.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 warn_color : source_color = vec4(1.0, 0.22, 0.16, 1.0);
uniform float progress = 0.0;
uniform float alpha_mult = 0.9;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float rim = smoothstep(0.04, 0.0, abs(r - 0.95));
	float dashes = (0.55 + 0.45 * sin(a * 20.0 - TIME * 8.0)) * smoothstep(0.05, 0.0, abs(r - 0.88));
	float fill_r = clamp(progress, 0.02, 1.0) * 0.95;
	float fill_edge = smoothstep(0.06, 0.0, abs(r - fill_r)) * 0.85;
	float fill_body = step(r, fill_r) * (0.14 + 0.14 * r);
	float mask = smoothstep(1.0, 0.95, r);
	vec3 col = mix(warn_color.rgb, vec3(1.0, 0.92, 0.65), clamp(rim * 0.5 + fill_edge * 0.7, 0.0, 1.0));
	ALBEDO = col * 1.85;
	ALPHA = clamp((rim * 0.95 + dashes * 0.55 + fill_edge + fill_body) * mask * alpha_mult, 0.0, 0.88);
}
"""
	if _shader_demonic_cloud == null:
		_shader_demonic_cloud = Shader.new()
		_shader_demonic_cloud.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform vec4 dark_core : source_color = vec4(0.07, 0.02, 0.11, 0.92);
uniform vec4 glow_vein : source_color = vec4(0.92, 0.16, 0.42, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float swirl1 = sin(a * 3.0 + r * 6.5 - TIME * 3.2);
	float swirl2 = cos(a * 5.0 - r * 8.0 + TIME * 2.4);
	float fbm = 0.5 + 0.28 * swirl1 + 0.22 * swirl2;
	float cloud_mask = smoothstep(0.98, 0.26, r + (fbm - 0.5) * 0.34);
	float lightning = smoothstep(0.86, 0.99, abs(swirl1 * swirl2)) * smoothstep(0.9, 0.15, r);
	vec3 col = mix(dark_core.rgb, glow_vein.rgb * 1.9, clamp(lightning * 1.35 + (1.0 - r) * 0.22, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(cloud_mask * dark_core.a, 0.0, 0.92);
}
"""
	if _shader_hex_shield == null:
		_shader_hex_shield = Shader.new()
		_shader_hex_shield.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.75, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.78, 0.25, 1.0);
uniform float alpha_mult = 1.0;

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float hex = max(p.x * 0.866 + p.y * 0.5, p.y);
	float border = smoothstep(0.08, 0.0, abs(hex - 0.86));
	float inner_rune = smoothstep(0.05, 0.0, abs(hex - 0.56)) * (0.6 + 0.4 * sin(TIME * 5.0));
	float body = step(hex, 0.86) * 0.22;
	float mask = smoothstep(0.94, 0.84, hex);
	vec3 col = mix(mid_color.rgb, core_color.rgb, clamp(border + inner_rune, 0.0, 1.0));
	ALBEDO = col * 2.1;
	ALPHA = clamp((border + inner_rune + body) * mask * alpha_mult, 0.0, 0.92);
}
"""
	if _shader_realistic_smoke == null:
		_shader_realistic_smoke = Shader.new()
		_shader_realistic_smoke.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec4 smoke_color : source_color = vec4(0.18, 0.16, 0.14, 0.85);
uniform vec4 highlight_color : source_color = vec4(0.45, 0.40, 0.36, 0.85);
uniform float dissolve = 0.0;
uniform float alpha_mult = 0.82;
uniform float seed_off = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n1 = texture(noise_tex, UV * 1.15 + vec2(seed_off, -TIME * 0.16)).r;
	float n2 = texture(noise_tex, UV * 2.10 + vec2(TIME * 0.11, seed_off)).b;
	float density = clamp(smoothstep(0.98, 0.22, r) * (0.45 + 0.75 * n1), 0.0, 1.0);
	float eroded = smoothstep(dissolve, dissolve + 0.26, density * (0.65 + 0.55 * n2));
	vec3 col = mix(smoke_color.rgb, highlight_color.rgb, clamp(n1 * 0.8 + (1.0 - r) * 0.35, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(eroded * smoke_color.a * alpha_mult, 0.0, 0.92);
}
"""
	if _shader_ground_scorch == null:
		_shader_ground_scorch = Shader.new()
		_shader_ground_scorch.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform sampler2D impact_tex : filter_linear_mipmap, repeat_disable;
uniform bool has_impact_tex = false;
uniform vec4 glow_color : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform vec4 char_color : source_color = vec4(0.05, 0.04, 0.04, 0.88);
uniform float heat = 1.0;
uniform float alpha_mult = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float fbm = texture(noise_tex, UV * 1.6).r;
	float voronoi = texture(noise_tex, UV * 2.2).g;
	float char_mask = smoothstep(0.96, 0.18, r + (fbm - 0.5) * 0.34);
	float cracks = has_impact_tex ? texture(impact_tex, UV).b : (smoothstep(0.32, 0.06, voronoi) * smoothstep(0.92, 0.10, r));
	float center_ember = exp(-r * r * 5.0) * (0.55 + 0.45 * fbm);
	float ember = clamp(cracks * 1.25 + center_ember * 0.75, 0.0, 1.0) * heat;
	vec3 col = mix(char_color.rgb, glow_color.rgb * 2.8, clamp(ember, 0.0, 1.0));
	col = mix(col, vec3(1.0, 0.96, 0.78) * 3.2, clamp(pow(ember, 2.0), 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp((char_mask * char_color.a + ember * 0.65) * alpha_mult, 0.0, 0.96);
}
"""
	if _shader_realistic_fire == null:
		_shader_realistic_fire = Shader.new()
		_shader_realistic_fire.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.68, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.36, 0.06, 1.0);
uniform vec4 soot_color : source_color = vec4(0.14, 0.05, 0.03, 0.85);
uniform float intensity = 2.4;
uniform float alpha_mult = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n1 = texture(noise_tex, UV * 1.4 + vec2(0.0, TIME * 1.55)).r;
	float n2 = texture(noise_tex, UV * 2.3 + vec2(TIME * 0.35, TIME * 2.25)).b;
	float flame = smoothstep(0.96, 0.14, r + (n1 - 0.5) * 0.44 + (n2 - 0.5) * 0.24);
	float core_w = smoothstep(0.55, 0.92, flame * (0.7 + 0.6 * n2));
	vec3 col = mix(soot_color.rgb, mid_color.rgb * intensity, smoothstep(0.12, 0.55, flame));
	col = mix(col, core_color.rgb * (intensity * 1.25), core_w);
	ALBEDO = col;
	ALPHA = clamp(flame * alpha_mult, 0.0, 0.96);
}
"""
	if _shader_realistic_slash == null:
		_shader_realistic_slash = Shader.new()
		_shader_realistic_slash.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec4 core_color : source_color = vec4(1.0, 0.99, 0.94, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.82, 0.22, 1.0);
uniform vec4 edge_color : source_color = vec4(0.95, 0.38, 0.08, 1.0);
uniform float intensity = 2.75;
uniform float alpha_mult = 1.0;

void fragment() {
	float arc_fade = pow(sin(clamp(UV.x, 0.0, 1.0) * 3.14159), 0.72);
	float blade_v = clamp(UV.y, 0.0, 1.0);
	float n = texture(noise_tex, vec2(UV.x * 2.6 - TIME * 3.2, UV.y * 1.6)).b;
	float streak = texture(noise_tex, vec2(UV.x * 4.4 - TIME * 5.2, UV.y * 2.4)).r;
	// Mép lưỡi kiếm trắng rực sắc bén + dải khí xé rách như bút mực Tiên Hiệp
	float razor_edge = smoothstep(0.76, 0.93, blade_v) * smoothstep(1.0, 0.955, blade_v);
	float tail_erode = smoothstep(0.06, 0.78, blade_v - (1.0 - n) * 0.26);
	float rib = smoothstep(0.32, 0.88, streak) * smoothstep(0.18, 0.88, blade_v);
	float body = clamp(tail_erode * (0.48 + 0.72 * streak) + rib * 0.35, 0.0, 1.0);
	vec3 col = mix(edge_color.rgb, mid_color.rgb, smoothstep(0.12, 0.72, body));
	col = mix(col, core_color.rgb, clamp(razor_edge * 1.65 + pow(body, 2.4) * 0.55, 0.0, 1.0));
	ALBEDO = col * intensity;
	ALPHA = clamp((body * 0.88 + razor_edge * 1.15) * arc_fade * alpha_mult, 0.0, 1.0);
}
"""
	if _shader_hit_impact == null:
		_shader_hit_impact = Shader.new()
		_shader_hit_impact.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D impact_tex : filter_linear_mipmap, repeat_disable;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 0.96, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.80, 0.22, 1.0);
uniform vec4 edge_color : source_color = vec4(0.95, 0.32, 0.08, 1.0);
uniform float intensity = 2.8;
uniform float alpha_mult = 1.0;
uniform bool is_crit_mode = false;

void vertex() {
	if (is_crit_mode) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0)
		);
	}
}

void fragment() {
	vec3 smp = texture(impact_tex, UV).rgb;
	float val = is_crit_mode ? clamp(smp.r * 1.25 + smp.g * 0.32, 0.0, 1.0) : smp.g;
	float mask = smoothstep(0.06, 0.95, val) * alpha_mult;
	vec3 col = mix(edge_color.rgb, mid_color.rgb, smoothstep(0.08, 0.58, val));
	col = mix(col, core_color.rgb, clamp(pow(val, 1.65) * 1.25, 0.0, 1.0));
	ALBEDO = col * intensity * mask;
	ALPHA = clamp(mask, 0.0, 1.0);
}
"""
	if _shader_realistic_ice == null:
		_shader_realistic_ice = Shader.new()
		_shader_realistic_ice.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec4 rim_color : source_color = vec4(0.88, 0.98, 1.0, 1.0);
uniform vec4 body_color : source_color = vec4(0.18, 0.68, 0.96, 0.82);
uniform vec4 deep_color : source_color = vec4(0.06, 0.25, 0.55, 0.85);
uniform float intensity = 1.9;
uniform float alpha_mult = 1.0;

void fragment() {
	float ndotv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.1);
	float facet = texture(noise_tex, UV * 2.4).g;
	float frost = texture(noise_tex, UV * 3.2 + vec2(0.0, TIME * 0.12)).b;
	float crystal_vein = smoothstep(0.24, 0.05, facet);
	vec3 col = mix(deep_color.rgb, body_color.rgb, 0.45 + 0.55 * frost);
	col = mix(col, rim_color.rgb * intensity, clamp(fresnel * 0.85 + crystal_vein * 0.75, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp((0.52 + fresnel * 0.42 + crystal_vein * 0.22) * alpha_mult, 0.0, 0.92);
}
"""
	if _shader_golden_bell == null:
		_shader_golden_bell = Shader.new()
		_shader_golden_bell.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.76, 1.0);
uniform vec4 mid_color : source_color = vec4(0.96, 0.72, 0.16, 1.0);
uniform vec4 edge_color : source_color = vec4(0.62, 0.34, 0.05, 1.0);
uniform float intensity = 1.85;
uniform float alpha_mult = 0.85;

void fragment() {
	float ndotv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.0);
	float rune_band = smoothstep(0.75, 0.96, abs(sin(UV.y * 26.0))) * step(0.45, sin(UV.x * 48.0 + TIME * 1.4));
	float shimmer = texture(noise_tex, vec2(UV.x * 2.0 + TIME * 0.18, UV.y * 1.5)).r;
	float rim_lip = smoothstep(0.12, 0.0, UV.y) * 0.85;
	vec3 col = mix(edge_color.rgb, mid_color.rgb, clamp(0.35 + fresnel * 0.75 + shimmer * 0.35, 0.0, 1.0));
	col = mix(col, core_color.rgb * intensity, clamp(fresnel * 0.8 + rune_band * 0.75 + rim_lip, 0.0, 1.0));
	float veil = 0.12 + fresnel * 0.62 + rune_band * 0.25 + rim_lip * 0.35;
	ALBEDO = col;
	ALPHA = clamp(veil * alpha_mult, 0.0, 0.88);
}
"""

static func create_range_indicator_ring(aoe_radius: float, color: Color) -> MeshInstance3D:
	_ensure_shaders()
	var pal := _get_palette(color)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(aoe_radius * 2.0, aoe_radius * 2.0)
	mi.mesh = q
	mi.rotation_degrees.x = -90.0
	var mat := ShaderMaterial.new()
	mat.shader = _shader_range_ring
	mat.set_shader_parameter("core_color", pal["core"])
	mat.set_shader_parameter("mid_color", pal["mid"])
	mat.set_shader_parameter("edge_color", pal["edge"])
	mat.set_shader_parameter("intensity", 1.35)
	mat.set_shader_parameter("alpha_mult", 1.0)
	mi.material_override = mat
	return mi

# Hàm dùng chung tạo Hình Cầu Màn Sáng Mờ Bao Quanh Nhân Vật (gắn trực tiếp vào player_node -> 60fps siêu mượt)
static func spawn_buff_aura_dome(tree_root: Node, player_node: Node3D, color: Color, duration: float = 4.5, dome_radius: float = 1.38, tick_dmg: int = 0, aoe_radius: float = 3.2, with_ground_rune: bool = true, is_crit: bool = false, def_share: float = 0.15) -> VFXArea3D:
	if not is_instance_valid(player_node):
		return null
	_ensure_shaders()
	var pal := _get_palette(color)

	# Xóa aura buff cũ cùng loại nếu đang có để tránh chồng lấn lóa mắt
	var old_aura := player_node.get_node_or_null("ActiveBuffAuraDome3D")
	if is_instance_valid(old_aura):
		old_aura.queue_free()

	var aura := VFXArea3D.new()
	aura.name = "ActiveBuffAuraDome3D"
	aura.duration = duration
	aura.tick_interval = 0.5

	# 1. Hình cầu màn sáng mờ đa sắc bao quanh nhân vật
	var dome := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = dome_radius
	sph.height = dome_radius * 2.0
	sph.radial_segments = 32
	sph.rings = 20
	dome.mesh = sph
	dome.position = Vector3(0, 1.05, 0)
	var d_mat := ShaderMaterial.new()
	d_mat.shader = _shader_aura_dome
	d_mat.set_shader_parameter("core_color", pal["core"])
	d_mat.set_shader_parameter("mid_color", pal["mid"])
	d_mat.set_shader_parameter("edge_color", pal["edge"])
	d_mat.set_shader_parameter("intensity", 1.55)
	d_mat.set_shader_parameter("alpha_mult", 0.0)
	dome.material_override = d_mat
	aura.add_child(dome)

	# 2. Ánh sáng dịu bên trong màn sáng (qua bộ đếm giới hạn đèn toàn màn hình)
	var light: OmniLight3D = _try_acquire_vfx_light(aura, pal["mid"], 1.8, dome_radius * 3.0, Vector3(0, 1.1, 0))

	# 3. Pháp trận chân mượt mà gắn liền dưới chân nhân vật
	var rune_disk: MeshInstance3D = null
	if with_ground_rune:
		rune_disk = create_rune_disk(dome_radius * 1.42, color, 1.45)
		rune_disk.position = Vector3(0, 0.06, 0)
		aura.add_child(rune_disk)
		aura.rot_node = rune_disk
		aura.rot_speed = 1.35

	# 3b. Vòng sáng mờ thể hiện đúng PHẠM VI TỐI ĐA (aoe_radius) cho các kỹ năng gây sát thương/hiệu ứng quanh thân
	var range_ring: MeshInstance3D = null
	if tick_dmg > 0 and aoe_radius > dome_radius:
		range_ring = create_range_indicator_ring(aoe_radius, color)
		range_ring.position = Vector3(0, 0.08, 0)
		aura.add_child(range_ring)

	# 4. Hạt linh khí bay lơ lửng nhẹ lên quanh cầu
	var gpu := GPUParticles3D.new()
	gpu.emitting = true
	gpu.amount = 18
	gpu.lifetime = 1.15
	gpu.position = Vector3(0, 0.25, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_radius = dome_radius * 0.92
	pm.emission_ring_inner_radius = dome_radius * 0.65
	pm.emission_ring_height = 0.2
	pm.emission_ring_axis = Vector3(0, 1, 0)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 15.0
	pm.initial_velocity_min = 0.9
	pm.initial_velocity_max = 1.9
	pm.gravity = Vector3(0, 0.2, 0)
	pm.scale_min = 0.05
	pm.scale_max = 0.11
	var grad := Gradient.new()
	grad.set_color(0, Color(pal["core"].r, pal["core"].g, pal["core"].b, 0.0))
	grad.add_point(0.25, pal["core"])
	grad.add_point(0.70, pal["mid"])
	grad.set_color(grad.get_point_count() - 1, Color(pal["edge"].r, pal["edge"].g, pal["edge"].b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	gpu.process_material = pm
	var pmesh := PrismMesh.new()
	pmesh.size = Vector3(0.4, 0.85, 0.4)
	var pmat := StandardMaterial3D.new()
	pmat.vertex_color_use_as_albedo = true
	pmat.emission_enabled = true
	pmat.emission = pal["mid"]
	pmat.emission_energy_multiplier = 2.0
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmesh.material = pmat
	gpu.draw_pass_1 = pmesh
	aura.add_child(gpu)

	# Gắn TRỰC TIẾP vào player_node để di chuyển mượt 100% theo nhân vật (không giật!)
	player_node.add_child(aura)
	aura.position = Vector3.ZERO

	# Hiệu ứng mở màn sáng mượt & duy trì trọn thời gian duration rồi tan biến mượt ở 0.35s cuối
	dome.scale = Vector3(0.35, 0.35, 0.35)
	var tw := aura.create_tween()
	tw.set_parallel(true)
	tw.tween_property(dome, "scale", Vector3.ONE, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_method(func(a: float): d_mat.set_shader_parameter("alpha_mult", a), 0.0, 1.0, 0.25)
	var hold_time := maxf(0.1, duration - 0.60)
	tw.chain().tween_interval(hold_time)
	tw.chain().set_parallel(true)
	tw.tween_method(func(a: float): d_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.35)
	if is_instance_valid(light):
		tw.tween_property(light, "light_energy", 0.0, 0.35)
	if is_instance_valid(rune_disk) and rune_disk.material_override is ShaderMaterial:
		var rmat := rune_disk.material_override as ShaderMaterial
		tw.tween_method(func(a: float): rmat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.35)
	if is_instance_valid(range_ring) and range_ring.material_override is ShaderMaterial:
		var rgmat := range_ring.material_override as ShaderMaterial
		tw.tween_method(func(a: float): rgmat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.35)

	if tick_dmg > 0 and tree_root:
		var p_ref: WeakRef = weakref(player_node) if is_instance_valid(player_node) else null
		aura.on_tick = func():
			var pn: Node3D = (p_ref.get_ref() as Node3D) if p_ref else null
			if not is_instance_valid(pn): return
			for m in _get_targets_for_caster(tree_root, pn):
				if is_instance_valid(m) and m is Node3D and m != pn and m.get("current_state") != 6 and m.global_position.distance_to(pn.global_position) <= aoe_radius:
					if m.has_method("take_damage"):
						_deal_damage_and_text(tree_root, m, tick_dmg, m.global_position + Vector3(0, 1.1, 0), is_crit, pn, def_share)
	return aura

static func _get_combat_targets(tree_root: Node) -> Array:
	if not is_instance_valid(tree_root) or not tree_root.is_inside_tree():
		return []
	var tree := tree_root.get_tree()
	var res: Array = tree.get_nodes_in_group("monster").duplicate()
	var g := tree.root.get_node_or_null("/root/Global")
	var safe_zone: bool = (g.get("is_in_safe_zone") == true) if g else false
	var osm := tree.root.get_node_or_null("/root/OnlineSystemsManager")
	var duel_on: bool = (osm != null and osm.get("duel_active") == true)
	if not safe_zone:
		for rp in tree.get_nodes_in_group("remote_player"):
			if is_instance_valid(rp):
				res.append(rp)
	elif duel_on:
		for rp in tree.get_nodes_in_group("remote_player"):
			if is_instance_valid(rp) and osm.has_method("is_dueling_node") and bool(osm.call("is_dueling_node", rp)):
				res.append(rp)
	return res

static func create_glow_mat(color: Color, emission_mult: float = 1.6, _transparent: bool = true) -> ShaderMaterial:
	_ensure_shaders()
	var pal := _get_palette(color)
	var mat := ShaderMaterial.new()
	mat.shader = _shader_energy
	mat.set_shader_parameter("core_color", pal["core"])
	mat.set_shader_parameter("mid_color", pal["mid"])
	mat.set_shader_parameter("edge_color", pal["edge"])
	var b_mult: float = VFXTuningConfig.get_float("skill_brightness_mult")
	mat.set_shader_parameter("intensity", clampf(emission_mult * 1.15 * b_mult, 0.3, 4.0))
	mat.set_shader_parameter("alpha_mult", 1.0 if VFXTuningConfig.get_bool("enable_skill_vfx") else 0.0)
	return mat

# ==============================================================================
# HÀO QUANG CƯỜNG HÓA TINH TẾ CHO VŨ KHÍ & Y PHỤC (+5 / +9 / +12 / +15)
# - Dùng material_overlay Fresnel + vệt ánh kim chạy mượt bám sát bề mặt (KHÔNG phồng vỏ, KHÔNG che nhân vật)
# - Hạt linh quang tròn mềm (soft radial mote) nhỏ gọn, tinh tế ở cấp cao (+12 / +15)
# - Y Phục dùng đúng Mask RGB của OutfitDye3D (100% không lem da mặt, mắt, tóc)
# ==============================================================================
static var _shader_weapon_enhance: Shader = null
static var _shader_outfit_enhance: Shader = null
static var _shader_soft_mote: Shader = null

static func _get_weapon_enhance_shader() -> Shader:
	if _shader_weapon_enhance == null:
		_shader_weapon_enhance = Shader.new()
		_shader_weapon_enhance.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform sampler2D mask_tex : hint_default_white, filter_linear, repeat_disable;
uniform bool has_mask = false;
uniform vec4 glow_color : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float intensity = 0.85;
uniform float stripe_speed = 2.6;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// Phân vùng cường hóa chuẩn không lem: B (Hộ thủ/viền vàng) = 1.65x | R (Lưỡi/đầu vũ khí) = 0.85x | G (Cán cầm tối) = 0.08x
	float zone_w = 1.0;
	if (has_mask) {
		vec3 m = texture(mask_tex, UV).rgb;
		float m_sum = max(m.r + m.g + m.b, 0.0001);
		vec3 w = m / m_sum;
		zone_w = clamp(w.r * 0.85 + w.g * 0.08 + w.b * 1.65, 0.0, 1.75);
	}
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);
	float pulse = 0.86 + 0.14 * sin(TIME * 2.4);
	float wave = sin((wpos.y * 5.2 + wpos.x * 2.4 + wpos.z * 2.4) - TIME * stripe_speed);
	float glint = pow(clamp(wave * 0.5 + 0.5, 0.0, 1.0), 4.5);
	float strength = (0.040 + fres * 0.86 + glint * (0.18 + fres * 0.44)) * pulse * zone_w;
	vec3 col = mix(glow_color.rgb, vec3(1.0), clamp(fres * 0.30 + glint * 0.34, 0.0, 0.62));
	ALBEDO = col * intensity * strength;
	ALPHA = clamp(strength * 0.70, 0.0, 0.78);
}
"""
	return _shader_weapon_enhance

static func _get_outfit_enhance_shader() -> Shader:
	if _shader_outfit_enhance == null:
		_shader_outfit_enhance = Shader.new()
		_shader_outfit_enhance.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform sampler2D mask_tex : hint_default_white, filter_linear, repeat_disable;
uniform bool has_mask = false;
uniform bool equip_mask_mode = false;
uniform vec4 glow_color : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float intensity = 0.62;
uniform float stripe_speed = 2.0;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float cloth_w = 1.0;
	float trim_boost = 1.0;
	if (has_mask) {
		vec3 m = texture(mask_tex, UV).rgb;
		if (equip_mask_mode) {
			// Chuẩn RGB Mask cho 12 GLB Giáp: B (Viền kim loại) = 1.75x | R (Phiến giáp chính) = 0.62x | G (Dây da/lót tối) = 0.06x (0% lem)
			float m_sum = max(m.r + m.g + m.b, 0.0001);
			vec3 w = m / m_sum;
			cloth_w = clamp(w.r * 0.62 + w.g * 0.06 + w.b * 1.75, 0.0, 1.80);
			trim_boost = 1.0 + w.b * 0.45;
		} else {
			// Chuẩn RGB Mask cho model gốc nam.glb / nu.glb (0 = da/tóc/mắt -> 0% lem)
			cloth_w = smoothstep(0.05, 0.62, m.r + m.g + m.b);
			trim_boost = 1.0 + smoothstep(0.18, 0.60, m.b) * 0.65;
		}
	}
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.4);
	float pulse = 0.88 + 0.12 * sin(TIME * 2.1);
	float wave = sin(wpos.y * 4.2 - TIME * stripe_speed);
	float sheen = pow(clamp(wave * 0.5 + 0.5, 0.0, 1.0), 5.2);
	float strength = (0.022 + fres * 0.76 + sheen * (0.15 + fres * 0.38)) * trim_boost * pulse * cloth_w;
	vec3 col = mix(glow_color.rgb, vec3(1.0), clamp(fres * 0.28 + sheen * 0.30, 0.0, 0.55));
	ALBEDO = col * intensity * strength;
	ALPHA = clamp(strength * 0.62, 0.0, 0.65);
}
"""
	return _shader_outfit_enhance

static func _get_soft_mote_shader() -> Shader:
	if _shader_soft_mote == null:
		_shader_soft_mote = Shader.new()
		_shader_soft_mote.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 glow_color : source_color = vec4(1.0, 0.9, 0.5, 1.0);
uniform float intensity = 1.35;
void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * s.x,
		INV_VIEW_MATRIX[1] * s.y,
		INV_VIEW_MATRIX[2] * s.z,
		MODEL_MATRIX[3]
	);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float core = exp(-d * d * 7.5);
	float halo = pow(clamp(1.0 - d, 0.0, 1.0), 2.8) * 0.50;
	float a = clamp((core + halo) * COLOR.a, 0.0, 1.0);
	vec3 col = mix(glow_color.rgb, vec3(1.0), core * 0.65);
	ALBEDO = col * intensity;
	ALPHA = a;
}
"""
	return _shader_soft_mote

static func _build_soft_mote_particles(color: Color, amount: int, extents: Vector3, pos: Vector3, scale_min: float, scale_max: float) -> CPUParticles3D:
	var sparks := CPUParticles3D.new()
	sparks.emitting = true
	sparks.amount = amount
	sparks.lifetime = 1.15
	sparks.preprocess = 0.2
	sparks.position = pos
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = extents
	sparks.direction = Vector3(0, 1, 0)
	sparks.spread = 35.0
	sparks.gravity = Vector3(0, 0.18, 0)
	sparks.initial_velocity_min = 0.08
	sparks.initial_velocity_max = 0.26
	sparks.scale_amount_min = scale_min
	sparks.scale_amount_max = scale_max
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 0.85),
		Color(1.0, 1.0, 1.0, 0.55),
		Color(1.0, 1.0, 1.0, 0.0)
	])
	sparks.color_ramp = grad
	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2(1.0, 1.0)
	var spark_mat := ShaderMaterial.new()
	spark_mat.shader = _get_soft_mote_shader()
	spark_mat.set_shader_parameter("glow_color", color.lightened(0.18))
	spark_mat.set_shader_parameter("intensity", 1.25)
	spark_mesh.material = spark_mat
	sparks.mesh = spark_mesh
	return sparks

static func clear_weapon_enhance_glow(weapon: Node) -> void:
	if not is_instance_valid(weapon):
		return
	for child in weapon.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		if mi.has_meta("enhance_glow_shell"):
			mi.queue_free()
		elif mi.has_meta("weapon_enhance_overlay"):
			mi.material_overlay = null
			mi.remove_meta("weapon_enhance_overlay")
	var old_fx := weapon.get_node_or_null("WeaponEnhanceGlow3D")
	if old_fx:
		old_fx.queue_free()

static func apply_weapon_enhance_glow(weapon: Node3D, color: Color, tier: int, energy: float = 1.2, with_sparks: bool = false) -> Node3D:
	if not is_instance_valid(weapon) or tier <= 0:
		return null
	clear_weapon_enhance_glow(weapon)
	if not VFXTuningConfig.get_bool("enable_weapon_enhance"):
		return null
	var shader := _get_weapon_enhance_shader()
	var combined: AABB = AABB()
	var has_aabb: bool = false
	var t_clamped: int = clampi(tier, 1, 4)
	var w_mult: float = VFXTuningConfig.get_float("weapon_glow_mult")
	var tier_intensity: float = [0.55, 0.78, 1.02, 1.24][t_clamped - 1] * w_mult
	var tier_speed: float = 2.1 + float(t_clamped) * 0.45

	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("glow_color", color)
	mat.set_shader_parameter("intensity", tier_intensity)
	mat.set_shader_parameter("stripe_speed", tier_speed)

	for n in weapon.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or mi.has_meta("enhance_glow_shell"):
			continue
		var use_mat := mat
		var w_mask_path: String = str(mi.get_meta("equip_mask_path", ""))
		if not w_mask_path.is_empty():
			var w_mtex := EquipmentColorSystem.get_mask_texture(w_mask_path)
			if w_mtex != null:
				var m_copy := mat.duplicate() as ShaderMaterial
				m_copy.set_shader_parameter("mask_tex", w_mtex)
				m_copy.set_shader_parameter("has_mask", true)
				use_mat = m_copy
		mi.material_overlay = use_mat
		mi.set_meta("weapon_enhance_overlay", true)
		var rel_xform: Transform3D = Transform3D.IDENTITY
		var cur_n: Node = mi
		while cur_n != null and cur_n != weapon:
			if cur_n is Node3D:
				rel_xform = (cur_n as Node3D).transform * rel_xform
			cur_n = cur_n.get_parent()
		var local_aabb: AABB = rel_xform * mi.get_aabb()
		combined = local_aabb if not has_aabb else combined.merge(local_aabb)
		has_aabb = true

	var fx := Node3D.new()
	fx.name = "WeaponEnhanceGlow3D"
	weapon.add_child(fx)
	var center: Vector3 = combined.get_center() if has_aabb else Vector3(0.0, 0.35, 0.0)

	# Ánh sáng nhẹ gọn ôm quanh vũ khí, không gây chói lóa / che nhân vật (tắt OmniLight trên Mobile/Thấp để giữ FPS!)
	var l_mult: float = VFXTuningConfig.get_float("weapon_light_mult")
	if l_mult > 0.02 and vfx_quality_level > 0:
		var light := OmniLight3D.new()
		light.light_color = color
		var base_e: float = clampf((0.20 + float(t_clamped) * 0.13 + energy * 0.05) * l_mult, 0.05, 2.2)
		light.light_energy = base_e
		light.omni_range = 0.72 + float(t_clamped) * 0.14
		light.position = center
		fx.add_child(light)
		var tw := light.create_tween().set_loops()
		tw.tween_property(light, "light_energy", base_e * 1.18, 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_property(light, "light_energy", base_e * 0.82, 0.9).set_trans(Tween.TRANS_SINE)

	if with_sparks and has_aabb and VFXTuningConfig.get_bool("enable_weapon_sparks"):
		var raw_ext: Vector3 = combined.size * 0.42
		var clamped_ext := Vector3(
			clampf(raw_ext.x, 0.03, 0.16),
			clampf(raw_ext.y, 0.06, 0.38),
			clampf(raw_ext.z, 0.03, 0.16)
		)
		var wm_mult: float = VFXTuningConfig.get_float("weapon_mote_mult")
		var mote_count: int = clampi(int(round((6.0 if t_clamped <= 3 else 10.0) * wm_mult)), 1, 28)
		var sparks := _build_soft_mote_particles(color, mote_count, clamped_ext, center, 0.015, 0.028)
		fx.add_child(sparks)
	return fx

static func clear_outfit_enhance_glow(model_root: Node, skip_branch: Node = null) -> void:
	if not is_instance_valid(model_root):
		return
	_clear_outfit_glow_recursive(model_root, skip_branch)
	var old_fx := model_root.get_node_or_null("OutfitEnhanceGlow3D")
	if old_fx:
		old_fx.queue_free()

static func _clear_outfit_glow_recursive(node: Node, skip_branch: Node) -> void:
	if node == skip_branch or node is BoneAttachment3D or node.is_in_group("aura") or node.has_meta("phap_tuong_root"):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.has_meta("outfit_enhance_overlay"):
			mi.material_overlay = null
			mi.remove_meta("outfit_enhance_overlay")
	for c in node.get_children():
		_clear_outfit_glow_recursive(c, skip_branch)

static func apply_outfit_enhance_glow(model_root: Node3D, model_path: String, skip_branch: Node, color: Color, tier: int, with_sparks: bool = false) -> Node3D:
	if not is_instance_valid(model_root) or tier <= 0:
		return null
	clear_outfit_enhance_glow(model_root, skip_branch)
	if not VFXTuningConfig.get_bool("enable_outfit_enhance"):
		return null
	var t_clamped: int = clampi(tier, 1, 4)
	var o_mult: float = VFXTuningConfig.get_float("outfit_glow_mult")
	var tier_intensity: float = [0.36, 0.54, 0.74, 0.94][t_clamped - 1] * o_mult
	var tier_speed: float = 1.6 + float(t_clamped) * 0.35

	var char_base := model_path.get_file().get_basename()
	var mask_path := "res://assets_3d/masks/%s_mask.png" % char_base
	var mask_tex: Texture2D = load(mask_path) if ResourceLoader.exists(mask_path) else null

	var mat := ShaderMaterial.new()
	mat.shader = _get_outfit_enhance_shader()
	mat.set_shader_parameter("glow_color", color)
	mat.set_shader_parameter("intensity", tier_intensity)
	mat.set_shader_parameter("stripe_speed", tier_speed)
	if mask_tex != null:
		mat.set_shader_parameter("mask_tex", mask_tex)
		mat.set_shader_parameter("has_mask", true)
	else:
		mat.set_shader_parameter("has_mask", false)

	var mat_nomask := ShaderMaterial.new()
	mat_nomask.shader = _get_outfit_enhance_shader()
	mat_nomask.set_shader_parameter("glow_color", color)
	mat_nomask.set_shader_parameter("intensity", tier_intensity)
	mat_nomask.set_shader_parameter("stripe_speed", tier_speed)
	mat_nomask.set_shader_parameter("has_mask", false)

	_apply_outfit_glow_recursive(model_root, skip_branch, mat, mat_nomask)

	var fx := Node3D.new()
	fx.name = "OutfitEnhanceGlow3D"
	model_root.add_child(fx)

	if with_sparks and VFXTuningConfig.get_bool("enable_outfit_sparks"):
		var om_mult: float = VFXTuningConfig.get_float("outfit_mote_mult")
		var mote_count: int = clampi(int(round((5.0 if t_clamped <= 3 else 8.0) * om_mult)), 1, 24)
		var sparks := _build_soft_mote_particles(color, mote_count, Vector3(0.24, 0.34, 0.18), Vector3(0.0, 0.92, 0.0), 0.014, 0.024)
		fx.add_child(sparks)
	return fx

static func _apply_outfit_glow_recursive(node: Node, skip_branch: Node, mat: ShaderMaterial, mat_nomask: ShaderMaterial = null) -> void:
	if node == skip_branch or node is BoneAttachment3D or node.is_in_group("aura") or node.has_meta("phap_tuong_root"):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and not mi.has_meta("weapon_enhance_overlay") and not mi.has_meta("enhance_glow_shell") and not mi.has_meta("phap_tuong_mesh"):
			if mi.has_meta("is_worn_equip_slot"):
				var eq_mp: String = str(mi.get_meta("equip_mask_path", ""))
				var eq_mtex: Texture2D = EquipmentColorSystem.get_mask_texture(eq_mp) if not eq_mp.is_empty() else null
				if eq_mtex != null and mat_nomask != null:
					var eq_mat := mat_nomask.duplicate() as ShaderMaterial
					eq_mat.set_shader_parameter("mask_tex", eq_mtex)
					eq_mat.set_shader_parameter("has_mask", true)
					eq_mat.set_shader_parameter("equip_mask_mode", true)
					mi.material_overlay = eq_mat
				else:
					mi.material_overlay = mat_nomask if mat_nomask != null else mat
			else:
				mi.material_overlay = mat
			mi.set_meta("outfit_enhance_overlay", true)
	for c in node.get_children():
		_apply_outfit_glow_recursive(c, skip_branch, mat, mat_nomask)

static func create_rune_disk(radius: float, color: Color, intensity: float = 1.85) -> MeshInstance3D:
	_ensure_shaders()
	var pal := _get_palette(color)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = q
	mi.rotation_degrees.x = -90.0
	var mat := ShaderMaterial.new()
	mat.shader = _shader_rune
	var active_rune_tex := _get_localized_rune_texture()
	if active_rune_tex != null:
		mat.set_shader_parameter("rune_tex", active_rune_tex)
		mat.set_shader_parameter("has_rune_tex", true)
	mat.set_shader_parameter("core_color", pal["core"])
	mat.set_shader_parameter("mid_color", pal["mid"])
	mat.set_shader_parameter("edge_color", pal["edge"])
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("alpha_mult", 1.0)
	mi.material_override = mat
	return mi

## Phản hồi va chạm & bạo kích siêu nhẹ cho Mobile (âm thanh va chạm 2 nhịp + tia bạo kích sạch, không vẽ ô vuông vàng!)
static func spawn_hit_impact(tree_root: Node, pos: Vector3, is_crit: bool = false, attacker_class: String = "", color_override: Color = Color(0, 0, 0, 0)) -> void:
	if not is_instance_valid(tree_root) or _active_vfx_count >= HARD_VFX_CAP or not VFXTuningConfig.get_bool("enable_skill_vfx"):
		return
	var col: Color = color_override
	var impact_sfx: String = "sfx_hit_sword"
	match attacker_class:
		"Pháp Tu":
			if col.a <= 0.01: col = Color(0.55, 0.78, 1.0)
			impact_sfx = "sfx_hit_lightning"
		"Thể Tu":
			if col.a <= 0.01: col = Color(1.0, 0.68, 0.20)
			impact_sfx = "sfx_hit_blunt"
		"Luyện Đan", "Đan Tu":
			if col.a <= 0.01: col = Color(1.0, 0.45, 0.14)
			impact_sfx = "sfx_hit_fire"
		"Luyện Khí", "Khí Tu":
			if col.a <= 0.01: col = Color(1.0, 0.80, 0.25)
			impact_sfx = "sfx_hit_blunt"
		"Trận Pháp", "Trận Tu":
			if col.a <= 0.01: col = Color(0.22, 0.96, 0.82)
			impact_sfx = "sfx_hit_rune"
		_:
			if col.a <= 0.01: col = Color(1.0, 0.90, 0.38)
			impact_sfx = "sfx_hit_sword"
	if is_crit:
		col = col.lerp(Color(1.0, 0.88, 0.28), 0.55)
		GameSFX.play("sfx_hit_crit", -2.5, 0.06)
		if not is_crowded_vfx():
			trigger_hitstop(tree_root, 0.025, 0.32)
			_shake_camera(tree_root, 0.12, 0.10)
			spawn_burst_particles(tree_root, pos, col, 8, 5.5, 0.085)
	else:
		GameSFX.play(impact_sfx, -5.0, 0.10)

static func spawn_burst_particles(parent: Node, pos: Vector3, color: Color, count: int = 28, speed: float = 6.0, part_scale: float = 0.14) -> void:
	if not parent or _active_vfx_count >= HARD_VFX_CAP or not VFXTuningConfig.get_bool("enable_skill_vfx"):
		return
	var pal := _get_palette(color)
	var gpu := GPUParticles3D.new()
	_track_vfx_node(gpu)
	gpu.emitting = true
	gpu.one_shot = true
	gpu.explosiveness = 0.94
	var p_mult: float = clampf(VFXTuningConfig.get_float("skill_particle_mult"), 0.15, 2.5)
	var s_mult: float = clampf(VFXTuningConfig.get_float("skill_scale_mult"), 0.4, 2.0)
	gpu.amount = maxi(2, int(round(float(get_lod_particle_count(count, parent, pos)) * p_mult)))
	gpu.lifetime = 1.45

	var p_mat := ParticleProcessMaterial.new()
	p_mat.direction = Vector3(0, 1, 0)
	p_mat.spread = 180.0
	p_mat.initial_velocity_min = speed * 0.4
	p_mat.initial_velocity_max = speed * 1.15
	p_mat.gravity = Vector3(0, -3.2, 0)
	p_mat.damping_min = 1.5
	p_mat.damping_max = 3.5
	p_mat.scale_min = part_scale * 0.45 * s_mult
	p_mat.scale_max = part_scale * 1.45 * s_mult

	var grad := Gradient.new()
	grad.set_color(0, pal["core"])
	grad.add_point(0.35, pal["mid"])
	grad.add_point(0.75, pal["edge"])
	grad.set_color(grad.get_point_count() - 1, Color(pal["edge"].r, pal["edge"].g, pal["edge"].b, 0.0))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	p_mat.color_ramp = grad_tex
	gpu.process_material = p_mat

	_ensure_shaders()
	var quad_spark := QuadMesh.new()
	quad_spark.size = Vector2(0.42, 0.42)
	var m_mat := ShaderMaterial.new()
	m_mat.shader = _shader_soft_spark
	m_mat.set_shader_parameter("tint_color", pal["mid"])
	m_mat.set_shader_parameter("intensity", 2.5 * VFXTuningConfig.get_float("skill_brightness_mult"))
	quad_spark.material = m_mat
	gpu.draw_pass_1 = quad_spark

	parent.add_child(gpu)
	gpu.global_position = pos
	var tw := gpu.create_tween()
	tw.tween_interval(2.8)
	tw.tween_callback(gpu.queue_free)

static func spawn_explosion(tree_root: Node, pos: Vector3, color: Color, radius: float = 2.2, with_env_fx: bool = true):
	if not tree_root or not VFXTuningConfig.get_bool("enable_skill_vfx"): return
	radius = maxf(0.4, radius * clampf(VFXTuningConfig.get_float("skill_scale_mult"), 0.4, 2.0))
	_ensure_shaders()
	var n_tex := _ensure_noise_texture()
	var pal := _get_palette(color)
	var low_lod: bool = is_low_lod_at(tree_root, pos)
	spawn_burst_particles(tree_root, pos, color, get_lod_particle_count(30, tree_root, pos), radius * 3.2, 0.14)
	if radius >= 3.0 and not is_crowded_vfx():
		_shake_camera(tree_root, 0.28, 0.24)
	var exp_node = Node3D.new()
	_track_vfx_node(exp_node)
	tree_root.add_child(exp_node)
	exp_node.global_position = pos

	# 1. Ánh sáng động chiếu xuống mặt đất & quái xung quanh (giới hạn tối đa 3 đèn toàn màn hình để không tụt FPS!)
	var flash: OmniLight3D = null
	if not low_lod:
		flash = _try_acquire_vfx_light(exp_node, pal["mid"], 4.2 * VFXTuningConfig.get_float("skill_brightness_mult"), radius * 3.0)

	# 2. Vòng sóng áp suất nhẹ (giảm mờ, thu gọn thời gian để không đè lên lớp cháy nổ thật)
	var ring := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	ring.mesh = q
	ring.rotation_degrees.x = -90.0
	ring.position.y = 0.09
	var r_mat := ShaderMaterial.new()
	r_mat.shader = _shader_shockwave
	if _tex_impact_flare != null:
		r_mat.set_shader_parameter("impact_tex", _tex_impact_flare)
		r_mat.set_shader_parameter("has_impact_tex", true)
	r_mat.set_shader_parameter("core_color", pal["core"])
	r_mat.set_shader_parameter("mid_color", pal["mid"])
	r_mat.set_shader_parameter("edge_color", pal["edge"])
	r_mat.set_shader_parameter("intensity", 1.65)
	r_mat.set_shader_parameter("alpha_mult", 0.45)
	ring.material_override = r_mat
	exp_node.add_child(ring)

	# 3. Cụm lửa / năng lượng cuộn xoáy có viền khói tương phản (thay thế khối cầu trơn!)
	var fireball := MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(1.45, 1.45)
	fireball.mesh = fq
	var f_mat := ShaderMaterial.new()
	f_mat.shader = _shader_realistic_fire
	f_mat.set_shader_parameter("noise_tex", n_tex)
	f_mat.set_shader_parameter("core_color", pal["core"])
	f_mat.set_shader_parameter("mid_color", pal["mid"])
	f_mat.set_shader_parameter("soot_color", Color(0.10, 0.06, 0.05, 0.88))
	f_mat.set_shader_parameter("intensity", 2.5)
	f_mat.set_shader_parameter("alpha_mult", 0.96)
	fireball.material_override = f_mat
	fireball.position = Vector3(0.0, 0.55, 0.0)
	fireball.rotation_degrees = Vector3(-24.0, randf_range(0.0, 360.0), 0.0)
	exp_node.add_child(fireball)

	# 4. Đám khói tối cuộn bốc lên tạo chiều sâu & độ tương phản (không bị bệt sáng)
	var smoke_mat: ShaderMaterial = null
	var smoke: MeshInstance3D = null
	if not low_lod:
		smoke = MeshInstance3D.new()
		var sq := QuadMesh.new()
		sq.size = Vector2(1.75, 1.75)
		smoke.mesh = sq
		smoke_mat = ShaderMaterial.new()
		smoke_mat.shader = _shader_realistic_smoke
		smoke_mat.set_shader_parameter("noise_tex", n_tex)
		smoke_mat.set_shader_parameter("smoke_color", Color(0.15, 0.13, 0.12, 0.82))
		smoke_mat.set_shader_parameter("highlight_color", pal["edge"].lerp(Color(0.35, 0.30, 0.28), 0.7))
		smoke_mat.set_shader_parameter("dissolve", 0.05)
		smoke_mat.set_shader_parameter("alpha_mult", 0.78)
		smoke_mat.set_shader_parameter("seed_off", randf())
		smoke.material_override = smoke_mat
		smoke.position = Vector3(0.0, 0.68, 0.0)
		smoke.rotation_degrees = Vector3(-35.0, randf_range(0.0, 360.0), 0.0)
		exp_node.add_child(smoke)

	# 5. Phản ứng môi trường thực tế cho các vụ nổ lớn: vệt cháy mặt đất, bụi đất & đá vỡ 3D (chỉ sinh 1 lần khi with_env_fx=true)
	if with_env_fx and not low_lod:
		if radius >= 2.3:
			spawn_ground_scorch(tree_root, pos, radius * 0.82, pal["mid"], 2.8)
			spawn_dust_ring(tree_root, pos, radius * 0.95, Color(0.30, 0.25, 0.20, 0.72), 6)
		if radius >= 2.7:
			spawn_debris_chunks(tree_root, pos, 9, Color(0.32, 0.28, 0.23), clampf(radius * 2.1, 6.0, 9.5), false)

	var tween = exp_node.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(radius * 1.15, radius * 1.15, 1.0), 0.45).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(a: float): r_mat.set_shader_parameter("alpha_mult", a), 0.45, 0.0, 0.45)
	tween.tween_property(fireball, "scale", Vector3.ONE * (radius * 0.92), 0.72).set_ease(Tween.EASE_OUT)
	tween.tween_property(fireball, "position:y", 0.55 + radius * 0.28, 0.72).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(a: float): f_mat.set_shader_parameter("alpha_mult", a), 0.96, 0.0, 0.72)
	if smoke and smoke_mat:
		tween.tween_property(smoke, "scale", Vector3.ONE * (radius * 1.22), 1.15).set_ease(Tween.EASE_OUT)
		tween.tween_property(smoke, "position:y", 0.95 + radius * 0.45, 1.15).set_ease(Tween.EASE_OUT)
		tween.tween_method(func(d: float): smoke_mat.set_shader_parameter("dissolve", d), 0.05, 0.95, 1.15)
		tween.tween_method(func(a: float): smoke_mat.set_shader_parameter("alpha_mult", a), 0.78, 0.0, 1.15)
	if flash:
		tween.tween_property(flash, "light_energy", 0.0, 0.95)
	tween.chain().tween_callback(func(): exp_node.queue_free())

static var _combat_font_dmg: SystemFont = null
static var _combat_font_callout: SystemFont = null
static var _combat_text_lane: int = 0

static func _get_combat_font(is_damage_num: bool = true) -> Font:
	if is_damage_num:
		if _combat_font_dmg == null:
			_combat_font_dmg = SystemFont.new()
			_combat_font_dmg.font_names = PackedStringArray(["Cambria", "Georgia", "Segoe UI", "Roboto", "Noto Serif", "DejaVu Serif"])
			_combat_font_dmg.font_weight = 900
			_combat_font_dmg.font_italic = true
			_combat_font_dmg.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		return _combat_font_dmg
	if _combat_font_callout == null:
		_combat_font_callout = SystemFont.new()
		_combat_font_callout.font_names = PackedStringArray(["Segoe UI", "Roboto", "Noto Sans", "DejaVu Sans"])
		_combat_font_callout.font_weight = 800
		_combat_font_callout.font_italic = false
		_combat_font_callout.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return _combat_font_callout

static func _format_combat_int(val: int) -> String:
	var s: String = str(absi(val))
	var out: String = ""
	var n: int = s.length()
	for i in range(n):
		if i > 0 and ((n - i) % 3) == 0:
			out += ","
		out += s.substr(i, 1)
	return out

static func _next_combat_lane_offset() -> Vector3:
	_combat_text_lane = (_combat_text_lane + 1) % 5
	var lanes: Array[float] = [0.0, -0.68, 0.68, -0.36, 0.36]
	var lx: float = lanes[_combat_text_lane] + randf_range(-0.12, 0.12)
	var lz: float = randf_range(-0.18, 0.18)
	var ly: float = float(_combat_text_lane % 3) * 0.12
	return Vector3(lx, ly, lz)

static func _deal_damage_and_text(tree_root: Node, target: Node, damage: int, text_pos: Vector3, is_crit: bool = false, caster: Node = null, def_share: float = 1.0) -> bool:
	if damage <= 0 or not is_instance_valid(target) or not target.has_method("take_damage"):
		return false
	var res: Variant
	if target.is_in_group("monster"):
		res = target.call("take_damage", damage, caster, false, is_crit, def_share)
	elif is_instance_valid(caster):
		res = target.call("take_damage", damage, caster)
	else:
		res = target.call("take_damage", damage)
	if res == false:
		return false
	# Monster3D, Player3D và RemotePlayer3D đều tự hiển thị số sát thương thực tế sau giáp/xuyên giáp
	if not target.is_in_group("monster") and not target.is_in_group("player") and not target.is_in_group("remote_player"):
		spawn_damage_text(tree_root, text_pos, damage, is_crit)
	return true

static func spawn_damage_text(tree_root: Node, pos: Vector3, damage: int, is_crit: bool = false, kind: String = "normal"):
	if not tree_root: return
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.shaded = false
	label.double_sided = true
	label.render_priority = 24 if is_crit else 20
	label.outline_render_priority = 23 if is_crit else 19
	label.font = _get_combat_font(true)

	var dmg_str: String = _format_combat_int(maxi(0, damage))
	var eff_kind: String = kind
	if is_crit and eff_kind == "normal":
		eff_kind = "crit"
	elif damage <= 1 and eff_kind == "normal":
		eff_kind = "armored"

	var peak_scale: float = 1.28
	var settle_scale: float = 1.00
	var rise_h: float = 1.05
	var dur: float = 0.95
	var fade_delay: float = 0.36
	var extra_y: float = 0.45

	match eff_kind:
		"crit":
			label.text = "💥 -%s BẠO KÍCH!" % dmg_str
			label.font_size = 86
			label.pixel_size = 0.0062
			label.modulate = Color(1.0, 0.80, 0.14)
			label.outline_size = 20
			label.outline_modulate = Color(0.42, 0.02, 0.02, 1.0)
			peak_scale = 1.52
			settle_scale = 1.12
			rise_h = 1.30
			dur = 1.22
			fade_delay = 0.52
			extra_y = 0.60
		"pierce":
			label.text = _vfx_lt("VFX_PIERCE_HIT", [dmg_str])
			label.font_size = 74
			label.pixel_size = 0.0058
			label.modulate = Color(1.0, 0.46, 0.16)
			label.outline_size = 18
			label.outline_modulate = Color(0.18, 0.02, 0.02, 1.0)
			peak_scale = 1.38
			settle_scale = 1.06
			rise_h = 1.18
			dur = 1.10
			fade_delay = 0.45
			extra_y = 0.52
		"player_hit":
			label.text = "-%s" % dmg_str
			label.font_size = 66
			label.pixel_size = 0.0055
			label.modulate = Color(1.0, 0.22, 0.22)
			label.outline_size = 16
			label.outline_modulate = Color(0.08, 0.0, 0.0, 0.98)
			peak_scale = 1.30
			settle_scale = 1.00
			rise_h = 1.00
			dur = 0.92
			fade_delay = 0.34
			extra_y = 0.45
		"armored":
			label.text = "🛡 -%s" % dmg_str
			label.font_size = 54
			label.pixel_size = 0.0052
			label.modulate = Color(0.78, 0.85, 0.94)
			label.outline_size = 14
			label.outline_modulate = Color(0.05, 0.07, 0.12, 0.96)
			peak_scale = 1.16
			settle_scale = 0.95
			rise_h = 0.85
			dur = 0.80
			fade_delay = 0.25
			extra_y = 0.38
		_:
			label.text = "-%s" % dmg_str
			label.font_size = 66
			label.pixel_size = 0.0055
			label.modulate = Color(1.0, 0.95, 0.72)
			label.outline_size = 16
			label.outline_modulate = Color(0.10, 0.03, 0.01, 0.98)

	tree_root.add_child(label)
	var lane_off: Vector3 = _next_combat_lane_offset()
	label.global_position = pos + Vector3(lane_off.x, extra_y + lane_off.y, lane_off.z)
	label.scale = Vector3.ONE * 0.42

	var tw := label.create_tween()
	tw.tween_property(label, "scale", Vector3.ONE * peak_scale, 0.11).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(label, "scale", Vector3.ONE * settle_scale, 0.10).set_ease(Tween.EASE_IN_OUT)
	var mv_tw := label.create_tween().set_parallel(true)
	mv_tw.tween_property(label, "global_position:y", label.global_position.y + rise_h, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	mv_tw.tween_property(label, "modulate:a", 0.0, maxf(0.25, dur - fade_delay)).set_delay(fade_delay)
	mv_tw.chain().tween_callback(label.queue_free)

static func spawn_combat_callout(tree_root: Node, pos: Vector3, text_msg: String, kind: String = "info", custom_color: Color = Color(1.0, 0.95, 0.78)) -> void:
	if not tree_root or text_msg.is_empty():
		return
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.shaded = false
	label.double_sided = true
	label.render_priority = 22
	label.outline_render_priority = 21
	var final_msg: String = text_msg
	var loc_vfx: Node = null
	var ml_vfx := Engine.get_main_loop()
	if ml_vfx is SceneTree:
		loc_vfx = (ml_vfx as SceneTree).root.get_node_or_null("Loc")
	if loc_vfx and loc_vfx.has_method("tx"):
		final_msg = str(loc_vfx.call("tx", text_msg))
	if loc_vfx and loc_vfx.has_method("get_language") and str(loc_vfx.call("get_language")) == "zh_TW" and loc_vfx.has_method("get_multilingual_font"):
		label.font = loc_vfx.call("get_multilingual_font") as Font
	else:
		label.font = _get_combat_font(kind in ["miss", "dodge", "boss"])
	label.text = final_msg

	var col: Color = custom_color
	var out_col: Color = Color(0.03, 0.03, 0.06, 0.98)
	var extra_read: float = clampf(float(final_msg.length()) * 0.038, 0.0, 1.35)
	var f_sz: int = 64
	var p_sz: float = 0.0058
	var out_sz: int = 16
	var peak_sc: float = 1.22
	var rise_h: float = 1.15
	var drift_x: float = 0.0
	var dur: float = 2.15 + extra_read
	var fade_delay: float = 1.45 + extra_read
	var extra_y: float = 1.55

	match kind:
		"miss":
			col = Color(0.74, 0.96, 1.0)
			out_col = Color(0.03, 0.09, 0.20, 0.98)
			f_sz = 72
			p_sz = 0.0058
			out_sz = 17
			peak_sc = 1.36
			drift_x = 0.75 if (randi() % 2 == 0) else -0.75
			rise_h = 1.10
			dur = 1.35
			fade_delay = 0.72
			extra_y = 1.48
		"dodge":
			col = Color(0.28, 1.0, 0.88)
			out_col = Color(0.02, 0.16, 0.14, 0.98)
			f_sz = 76
			p_sz = 0.0060
			out_sz = 18
			peak_sc = 1.42
			drift_x = 0.85 if (randi() % 2 == 0) else -0.85
			rise_h = 1.18
			dur = 1.35
			fade_delay = 0.72
			extra_y = 1.52
		"shield":
			col = Color(0.38, 0.88, 1.0)
			out_col = Color(0.02, 0.10, 0.22, 0.98)
			f_sz = 62
			out_sz = 15
			dur = 1.70
			fade_delay = 1.00
			extra_y = 1.45
		"cc":
			f_sz = 64
			out_sz = 16
			peak_sc = 1.30
			dur = 1.75
			fade_delay = 1.05
			extra_y = 1.48
		"boss":
			col = Color(1.0, 0.36, 0.16) if custom_color == Color.WHITE else custom_color
			out_col = Color(0.24, 0.02, 0.02, 1.0)
			f_sz = 78
			p_sz = 0.0062
			out_sz = 19
			peak_sc = 1.42
			rise_h = 1.35
			dur = 2.65
			fade_delay = 1.85
			extra_y = 1.68
		"heal":
			col = Color(0.34, 1.0, 0.58)
			out_col = Color(0.02, 0.16, 0.06, 0.98)
			f_sz = 58
			out_sz = 15
			dur = 1.65
			fade_delay = 0.98
			extra_y = 1.38

	label.font_size = f_sz
	label.pixel_size = p_sz
	label.modulate = col
	label.outline_size = out_sz
	label.outline_modulate = out_col

	tree_root.add_child(label)
	var lane_off: Vector3 = _next_combat_lane_offset()
	label.global_position = pos + Vector3(lane_off.x, extra_y + lane_off.y, lane_off.z)
	label.scale = Vector3.ONE * 0.45

	var sc_tw := label.create_tween()
	sc_tw.tween_property(label, "scale", Vector3.ONE * peak_sc, 0.11).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	sc_tw.tween_property(label, "scale", Vector3.ONE, 0.10).set_ease(Tween.EASE_IN_OUT)
	var mv_tw := label.create_tween().set_parallel(true)
	mv_tw.tween_property(label, "global_position:y", label.global_position.y + rise_h, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if absf(drift_x) > 0.01:
		mv_tw.tween_property(label, "global_position:x", label.global_position.x + drift_x, dur * 0.65).set_ease(Tween.EASE_OUT)
	mv_tw.tween_property(label, "modulate:a", 0.0, maxf(0.28, dur - fade_delay)).set_delay(fade_delay)
	mv_tw.chain().tween_callback(label.queue_free)

# ==============================================================================
# HỖ TRỢ TIẾN HÓA KỸ NĂNG (BẬC I = 0 · BẬC II = 1 · BẬC III = 2)
# ==============================================================================
static func get_evolved_color(base_col: Color, evo_lvl: int) -> Color:
	var lv: int = clampi(evo_lvl, 0, 2)
	if lv <= 0:
		return base_col
	elif lv == 1:
		# Bậc II: Sắc năng lượng rực sáng pha ánh Kim Linh
		return base_col.lerp(Color(1.0, 0.86, 0.34, base_col.a), 0.34)
	else:
		# Bậc III: Tiên Quang Hoàng Kim - Đế Tôn chói lọi
		return base_col.lerp(Color(1.0, 0.94, 0.52, base_col.a), 0.56)

static func _attach_orbit_orbs(aura: VFXArea3D, count: int, radius: float, color: Color, speed: float = 2.6) -> void:
	if not is_instance_valid(aura) or count <= 0:
		return
	var ring := Node3D.new()
	ring.position = Vector3(0, 1.0, 0)
	aura.add_child(ring)
	var mat := create_glow_mat(color, 2.3)
	var orbs: Array[MeshInstance3D] = []
	for i in range(count):
		var ang := (float(i) / float(count)) * TAU
		var orb := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.16
		sph.height = 0.32
		orb.mesh = sph
		orb.material_override = mat
		orb.position = Vector3(cos(ang) * radius, 0.0, sin(ang) * radius)
		ring.add_child(orb)
		orbs.append(orb)
	var prev_cb: Callable = aura.on_frame
	aura.on_frame = func(elapsed_t: float, dt: float):
		if prev_cb.is_valid():
			prev_cb.call(elapsed_t, dt)
		if is_instance_valid(ring):
			ring.rotate_y(speed * dt)
		for idx in range(orbs.size()):
			if is_instance_valid(orbs[idx]):
				orbs[idx].position.y = sin(elapsed_t * 3.8 + float(idx) * 1.4) * 0.24

# ==============================================================================
# HỖ TRỢ ÂM THANH, RUNG CAMERA & PHI KIẾM HỒI QUY (BOOMERANG SWORD)
# ==============================================================================
static func _play_sfx(_tree_root: Node, sfx_name: String, vol_db: float = -2.0) -> void:
	GameSFX.play(sfx_name, vol_db, 0.08)

## Dấu cháy xém & nứt rạn trên mặt đất (nguội dần từ lõi nóng sang vệt than đen)
static func spawn_ground_scorch(tree_root: Node, pos: Vector3, radius: float, glow_col: Color, duration: float = 3.0) -> void:
	if not is_instance_valid(tree_root) or _active_vfx_count >= HARD_VFX_CAP:
		return
	_ensure_shaders()
	var sc := MeshInstance3D.new()
	_track_vfx_node(sc)
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.15, radius * 2.15)
	sc.mesh = q
	sc.rotation_degrees = Vector3(-90.0, randf_range(0.0, 360.0), 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = _shader_ground_scorch
	mat.set_shader_parameter("noise_tex", _ensure_noise_texture())
	if _tex_impact_flare != null:
		mat.set_shader_parameter("impact_tex", _tex_impact_flare)
		mat.set_shader_parameter("has_impact_tex", true)
	mat.set_shader_parameter("glow_color", glow_col)
	mat.set_shader_parameter("char_color", Color(0.05, 0.04, 0.04, 0.86))
	mat.set_shader_parameter("heat", 1.0)
	mat.set_shader_parameter("alpha_mult", 0.95)
	sc.material_override = mat
	tree_root.add_child(sc)
	sc.global_position = Vector3(pos.x, pos.y + 0.06, pos.z)
	var tw := sc.create_tween()
	tw.tween_method(func(h: float): mat.set_shader_parameter("heat", h), 1.0, 0.08, clampf(duration * 0.45, 0.4, 1.4))
	tw.tween_interval(clampf(duration * 0.35, 0.3, 1.2))
	tw.tween_method(func(a: float): mat.set_shader_parameter("alpha_mult", a), 0.95, 0.0, 0.75)
	tw.tween_callback(sc.queue_free)

## Vòng bụi đất / khói bốc cuộn tỏa ra khi va chạm xuống đất
static func spawn_dust_ring(tree_root: Node, pos: Vector3, radius: float, dust_col: Color = Color(0.32, 0.27, 0.22, 0.75), count: int = 7) -> void:
	if not is_instance_valid(tree_root) or _active_vfx_count >= HARD_VFX_CAP or is_crowded_vfx():
		return
	_ensure_shaders()
	var n_tex := _ensure_noise_texture()
	var actual_count: int = get_lod_particle_count(count, tree_root, pos)
	actual_count = mini(actual_count, 9)
	var holder := Node3D.new()
	_track_vfx_node(holder)
	tree_root.add_child(holder)
	holder.global_position = pos + Vector3(0.0, 0.25, 0.0)
	var hi_col := dust_col.lightened(0.28)
	for i in range(actual_count):
		var ang: float = (float(i) / float(actual_count)) * TAU + randf_range(-0.25, 0.25)
		var puff := MeshInstance3D.new()
		var pq := QuadMesh.new()
		var base_sz: float = randf_range(0.75, 1.25) * clampf(radius * 0.36, 0.7, 1.6)
		pq.size = Vector2(base_sz, base_sz)
		puff.mesh = pq
		var sm := ShaderMaterial.new()
		sm.shader = _shader_realistic_smoke
		sm.set_shader_parameter("noise_tex", n_tex)
		sm.set_shader_parameter("smoke_color", dust_col)
		sm.set_shader_parameter("highlight_color", hi_col)
		sm.set_shader_parameter("dissolve", 0.05)
		sm.set_shader_parameter("alpha_mult", 0.80)
		sm.set_shader_parameter("seed_off", randf())
		puff.material_override = sm
		puff.position = Vector3(cos(ang) * 0.35, 0.15, sin(ang) * 0.35)
		puff.rotation_degrees = Vector3(randf_range(-32.0, -12.0), -rad_to_deg(ang) + 90.0, 0.0)
		holder.add_child(puff)

		var out_dist: float = radius * randf_range(0.72, 1.08)
		var end_pos := Vector3(cos(ang) * out_dist, randf_range(0.55, 1.25), sin(ang) * out_dist)
		var dur: float = randf_range(0.65, 1.05)
		var ptw := puff.create_tween().set_parallel(true)
		ptw.tween_property(puff, "position", end_pos, dur).set_ease(Tween.EASE_OUT)
		ptw.tween_property(puff, "scale", Vector3.ONE * randf_range(1.55, 2.2), dur).set_ease(Tween.EASE_OUT)
		ptw.tween_method(func(d: float): sm.set_shader_parameter("dissolve", d), 0.05, 0.95, dur)
		ptw.tween_method(func(a: float): sm.set_shader_parameter("alpha_mult", a), 0.80, 0.0, dur)
	holder.create_tween().tween_interval(1.15).finished.connect(holder.queue_free, CONNECT_ONE_SHOT)

## Mảnh vỡ đất đá / tinh thể băng 3D văng theo trọng lực thực tế
static func spawn_debris_chunks(tree_root: Node, pos: Vector3, count: int = 10, color: Color = Color(0.35, 0.30, 0.25), speed: float = 7.5, is_ice: bool = false) -> void:
	if not is_instance_valid(tree_root) or _active_vfx_count >= HARD_VFX_CAP or is_crowded_vfx():
		return
	var gpu := GPUParticles3D.new()
	_track_vfx_node(gpu)
	gpu.emitting = true
	gpu.one_shot = true
	gpu.explosiveness = 0.96
	gpu.amount = mini(14, get_lod_particle_count(count, tree_root, pos))
	gpu.lifetime = 0.85

	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 62.0
	pm.initial_velocity_min = speed * 0.55
	pm.initial_velocity_max = speed * 1.15
	pm.gravity = Vector3(0.0, -18.0, 0.0)
	pm.angular_velocity_min = -420.0
	pm.angular_velocity_max = 420.0
	pm.scale_min = 0.75
	pm.scale_max = 1.65
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.add_point(0.7, color)
	grad.set_color(grad.get_point_count() - 1, Color(color.r, color.g, color.b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	gpu.process_material = pm

	var chunk_mesh := _get_rock_chunk_mesh().duplicate() as ArrayMesh
	var cmat := StandardMaterial3D.new()
	cmat.vertex_color_use_as_albedo = true
	cmat.albedo_color = color
	cmat.roughness = 0.18 if is_ice else 0.88
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if is_ice:
		cmat.emission_enabled = true
		cmat.emission = Color(0.28, 0.82, 1.0)
		cmat.emission_energy_multiplier = 0.75
	chunk_mesh.surface_set_material(0, cmat)
	gpu.draw_pass_1 = chunk_mesh

	tree_root.add_child(gpu)
	gpu.global_position = pos + Vector3(0.0, 0.18, 0.0)
	var tw := gpu.create_tween()
	tw.tween_interval(1.35)
	tw.tween_callback(gpu.queue_free)

static func _shake_camera(tree_root: Node, intensity: float = 0.22, duration: float = 0.20) -> void:
	if not is_instance_valid(tree_root) or not tree_root.is_inside_tree():
		return
	var vp := tree_root.get_tree().root.get_viewport()
	if vp:
		var cam := vp.get_camera_3d()
		if cam and cam.has_method("shake"):
			cam.call("shake", intensity, duration)

static func _get_targets_for_caster(tree_root: Node, caster: Node3D) -> Array:
	if not is_instance_valid(tree_root) or not tree_root.is_inside_tree():
		return []
	if is_instance_valid(caster) and caster.is_in_group("monster"):
		return tree_root.get_tree().get_nodes_in_group("player").duplicate()
	return _get_combat_targets(tree_root)

static func _spawn_boomerang_sword(tree_root: Node, spawn_pos: Vector3, launch_dir: Vector3, color: Color, speed: float = 14.0, max_dist: float = 10.0, damage: int = 75, caster: Node3D = null, target: Node3D = null, hover_dur: float = 0.22, arc_side: float = 1.0, is_crit: bool = false, def_share: float = 0.5) -> void:
	if not is_instance_valid(tree_root) or not tree_root.is_inside_tree():
		return
	_ensure_shaders()
	var dir_norm: Vector3 = launch_dir.normalized() if launch_dir.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	var flat_dir: Vector3 = Vector3(dir_norm.x, 0.0, dir_norm.z)
	if flat_dir.length_squared() < 0.001:
		flat_dir = Vector3(0.0, 0.0, 1.0)
	else:
		flat_dir = flat_dir.normalized()
	var right_vec: Vector3 = Vector3(-flat_dir.z, 0.0, flat_dir.x)

	var out_dur: float = clampf(max_dist / maxf(speed, 6.0), 0.32, 1.35)
	var ret_dur: float = clampf(out_dur * 0.95, 0.32, 1.15)
	var ctrl := VFXArea3D.new()
	_track_vfx_node(ctrl)
	ctrl.duration = hover_dur + out_dur + ret_dur + 0.15
	ctrl.tick_interval = 99.0

	var sword_holder := Node3D.new()
	var _m_tvk := _get_vfx_weapon_scene(PATH_THANH_VAN_KIEM)
	if _m_tvk:
		var glb_inst := _m_tvk.instantiate()
		glb_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		glb_inst.scale = Vector3(1.38, 1.38, 1.38)
		sword_holder.add_child(glb_inst)
	ctrl.add_child(sword_holder)

	var trail := _create_gpu_trail_particles(color, 16, 0.24, Vector3(0, 0, -1), 12.0, 0.6, 1.6, 0.18)
	ctrl.add_child(trail)

	tree_root.add_child(ctrl)
	ctrl.global_position = spawn_pos
	ctrl.rotation.y = atan2(dir_norm.x, dir_norm.z)
	ctrl.rotation.x = -asin(clampf(dir_norm.y, -0.98, 0.98))

	var state := {
		"phase": 0, # 0 = hover, 1 = outbound, 2 = return
		"cur_dir": dir_norm,
		"apex_pos": spawn_pos + dir_norm * max_dist,
		"ret_start": spawn_pos + dir_norm * max_dist,
		"ret_t": 0.0,
		"hit_out": {},
		"hit_back": {},
		"finished": false
	}

	var caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	var target_ref: WeakRef = weakref(target) if is_instance_valid(target) else null

	var check_pierce := func(is_return: bool, hit_dmg: int):
		var cur_caster: Node3D = (caster_ref.get_ref() as Node3D) if caster_ref else null
		var hit_dict: Dictionary = state["hit_back"] if is_return else state["hit_out"]
		for m in _get_targets_for_caster(tree_root, cur_caster):
			if not is_instance_valid(m) or not (m is Node3D) or m == cur_caster:
				continue
			if not m.visible or m.get("current_state") == 6:
				continue
			var mid: int = m.get_instance_id()
			if hit_dict.has(mid):
				continue
			var mp: Vector3 = (m as Node3D).global_position + Vector3(0.0, 0.95, 0.0)
			var dxz: float = Vector2(ctrl.global_position.x - mp.x, ctrl.global_position.z - mp.z).length()
			var dy: float = absf(ctrl.global_position.y - mp.y)
			if dxz <= 1.38 and dy <= 2.3:
				hit_dict[mid] = true
				if m.has_method("take_damage"):
					_deal_damage_and_text(tree_root, m, hit_dmg, mp + Vector3(0, 0.45, 0), is_crit, cur_caster, def_share)
				spawn_burst_particles(tree_root, mp, color, 8, 4.5, 0.10)

	ctrl.on_frame = func(elapsed_t: float, dt: float):
		if state["finished"]:
			return
		var ph: int = state["phase"]
		if ph == 0:
			# Nhịp tụ lực: lơ lửng rung nhẹ trước mặt
			var vib := Vector3(sin(elapsed_t * 58.0) * 0.045, cos(elapsed_t * 64.0) * 0.03, 0.0)
			ctrl.global_position = spawn_pos + vib
			if elapsed_t >= hover_dur:
				state["phase"] = 1
				ctrl.global_position = spawn_pos
			return
		elif ph == 1:
			var cur_d: Vector3 = state["cur_dir"]
			var cur_target: Node3D = (target_ref.get_ref() as Node3D) if target_ref else null
			if is_instance_valid(cur_target) and cur_target.visible and cur_target.get("current_state") != 6:
				var want_d: Vector3 = (cur_target.global_position + Vector3(0.0, 0.95, 0.0) - ctrl.global_position).normalized()
				if want_d.length_squared() > 0.001:
					cur_d = cur_d.slerp(want_d, clampf(8.5 * dt, 0.0, 1.0)).normalized()
					state["cur_dir"] = cur_d
			var prev_p: Vector3 = ctrl.global_position
			ctrl.global_position += cur_d * speed * dt
			var move_v: Vector3 = ctrl.global_position - prev_p
			if move_v.length_squared() > 0.0001:
				var mn: Vector3 = move_v.normalized()
				ctrl.rotation.y = atan2(mn.x, mn.z)
				ctrl.rotation.x = -asin(clampf(mn.y, -0.98, 0.98))
			if damage > 0:
				check_pierce.call(false, maxi(6, int(round(float(damage) * 0.60))))
			if elapsed_t >= hover_dur + out_dur:
				state["phase"] = 2
				state["ret_start"] = ctrl.global_position
				state["ret_t"] = 0.0
			return
		else:
			state["ret_t"] = minf(1.0, float(state["ret_t"]) + dt / ret_dur)
			var u: float = float(state["ret_t"])
			var p0: Vector3 = state["ret_start"]
			var cur_caster: Node3D = (caster_ref.get_ref() as Node3D) if caster_ref else null
			var p2: Vector3 = (cur_caster.global_position + Vector3(0.0, 1.0, 0.0)) if is_instance_valid(cur_caster) else spawn_pos
			var p1: Vector3 = p0.lerp(p2, 0.5) + right_vec * (arc_side * clampf(max_dist * 0.24, 1.4, 2.8)) + Vector3(0.0, 0.35, 0.0)
			var omt: float = 1.0 - u
			var next_pos: Vector3 = omt * omt * p0 + 2.0 * omt * u * p1 + u * u * p2
			var tan_v: Vector3 = next_pos - ctrl.global_position
			ctrl.global_position = next_pos
			if tan_v.length_squared() > 0.0001:
				var tn: Vector3 = tan_v.normalized()
				ctrl.rotation.y = atan2(tn.x, tn.z)
				ctrl.rotation.x = -asin(clampf(tn.y, -0.98, 0.98))
			if damage > 0:
				check_pierce.call(true, maxi(4, int(round(float(damage) * 0.40))))
			if u >= 1.0:
				state["finished"] = true
				ctrl.is_active = false
				ctrl.queue_free()

# ==============================================================================
# 1. HỆ KIẾM TU (SWORD) - Lam Quang Kiếm Khí & Hoàng Kim Cổ Kiếm
# ==============================================================================

# Đánh thường: Kiếm Trảm - Lưới cong 3D xé gió dựng dọc (lõi trắng viền vàng, bụi đất + sẹo cháy xém mặt đất)
static func spawn_sword_slash(tree_root: Node, origin: Vector3, forward: Vector3, color: Color = Color(1.0, 0.88, 0.25), radius: float = 2.1):
	if not tree_root: return
	_ensure_shaders()
	var n_tex := _ensure_noise_texture()
	var dir_n: Vector3 = Vector3(forward.x, 0.0, forward.z)
	dir_n = dir_n.normalized() if dir_n.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	var pal := _get_palette(color)
	var slash_node = Node3D.new()
	_track_vfx_node(slash_node)
	tree_root.add_child(slash_node)
	slash_node.global_position = origin + Vector3(0, 1.02, 0)
	slash_node.rotation.y = atan2(dir_n.x, dir_n.z)

	# Dải kiếm khí 3D cong thực thụ (2 cánh nghiêng tạo khối nổi bật ở cả góc nhìn ngang lẫn trên cao)
	var mat := ShaderMaterial.new()
	mat.shader = _shader_realistic_slash
	mat.set_shader_parameter("noise_tex", n_tex)
	mat.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0, 1.0))
	mat.set_shader_parameter("mid_color", color)
	mat.set_shader_parameter("edge_color", pal["edge"])
	mat.set_shader_parameter("intensity", 2.65)
	mat.set_shader_parameter("alpha_mult", 1.0)

	var arc_mesh := _get_curved_slash_mesh()
	var main_blade := MeshInstance3D.new()
	main_blade.mesh = arc_mesh
	main_blade.rotation_degrees = Vector3(0.0, 0.0, 72.0)
	main_blade.scale = Vector3.ONE * (radius * 0.76)
	main_blade.material_override = mat
	slash_node.add_child(main_blade)

	# Tia lửa ma sát xé gió bay theo mũi kiếm khí
	var spark_trail := _create_gpu_trail_particles(color, 12, 0.26, Vector3(0.0, 0.25, -1.0), 28.0, 2.2, 4.5, 0.16)
	slash_node.add_child(spark_trail)

	# Vệt rạch cháy xém mặt đất có lõi than & khe phát sáng (kéo dài dọc đường chém)
	var scar_node := Node3D.new()
	tree_root.add_child(scar_node)
	scar_node.global_position = origin + dir_n * 2.8 + Vector3(0.0, 0.06, 0.0)
	scar_node.rotation.y = atan2(dir_n.x, dir_n.z)
	var scar_mesh := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(0.85, 5.6)
	scar_mesh.mesh = sq
	scar_mesh.rotation_degrees.x = -90.0
	var s_mat := ShaderMaterial.new()
	s_mat.shader = _shader_ground_scorch
	s_mat.set_shader_parameter("noise_tex", n_tex)
	s_mat.set_shader_parameter("glow_color", color)
	s_mat.set_shader_parameter("char_color", Color(0.06, 0.04, 0.04, 0.82))
	s_mat.set_shader_parameter("heat", 1.0)
	s_mat.set_shader_parameter("alpha_mult", 0.92)
	scar_mesh.material_override = s_mat
	scar_mesh.scale = Vector3(1.0, 0.15, 1.0)
	scar_node.add_child(scar_mesh)

	if not is_low_lod_at(tree_root, origin):
		spawn_dust_ring(tree_root, origin + dir_n * 1.4, 1.4, Color(0.32, 0.28, 0.23, 0.62), 4)

	var tween = slash_node.create_tween()
	tween.set_parallel(true)
	tween.tween_property(slash_node, "global_position", slash_node.global_position + dir_n * 5.8, 0.42).set_ease(Tween.EASE_OUT)
	tween.tween_property(main_blade, "scale", Vector3.ONE * (radius * 0.98), 0.42)
	tween.tween_method(func(a: float): mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.42)
	tween.chain().tween_callback(func(): slash_node.queue_free())

	var s_tw = scar_node.create_tween()
	s_tw.tween_property(scar_mesh, "scale:y", 1.0, 0.18).set_ease(Tween.EASE_OUT)
	s_tw.tween_method(func(h: float): s_mat.set_shader_parameter("heat", h), 1.0, 0.10, 0.42)
	s_tw.tween_method(func(a: float): s_mat.set_shader_parameter("alpha_mult", a), 0.92, 0.0, 0.50)
	s_tw.tween_callback(func(): scar_node.queue_free())

# Chiêu 1: Phi Kiếm (Lơ lửng tụ lực -> phóng xuyên mục tiêu -> vòng boomerang hồi quy! Bậc I: 1 · II: 2 · III: 3 kiếm)
static func spawn_flying_sword(tree_root: Node, start_pos: Vector3, forward: Vector3, color: Color, speed: float = 14.0, max_dist: float = 10.0, damage: int = 75, caster: Node3D = null, target: Node3D = null, evo_lvl: int = 0, is_crit: bool = false):
	if not tree_root: return
	var lv: int = clampi(evo_lvl, 0, 2)
	var final_col: Color = get_evolved_color(color, lv)
	var dir_n: Vector3 = forward.normalized() if forward.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	var flat_f: Vector3 = Vector3(dir_n.x, 0.0, dir_n.z)
	flat_f = flat_f.normalized() if flat_f.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	var right_v: Vector3 = Vector3(-flat_f.z, 0.0, flat_f.x)

	var offsets: Array = [0.0]
	var sides: Array = [1.0]
	var dmg_mult: float = 1.0
	if lv == 1:
		offsets = [-0.55, 0.55]
		sides = [-1.0, 1.0]
		dmg_mult = 0.52
	elif lv >= 2:
		offsets = [-0.75, 0.0, 0.75]
		sides = [-1.2, 0.85, 1.2]
		dmg_mult = 0.35

	var per_dmg: int = maxi(10, int(round(float(damage) * dmg_mult))) if damage > 0 else 0
	var per_hit_def_share: float = 1.0 / float(offsets.size() * 2)
	for i in range(offsets.size()):
		var off_x: float = float(offsets[i])
		var sp_pos: Vector3 = start_pos + flat_f * 1.05 + right_v * off_x + Vector3(0.0, 1.08, 0.0)
		var s_dir: Vector3 = dir_n.rotated(Vector3.UP, deg_to_rad(off_x * 9.0)).normalized()
		_spawn_boomerang_sword(tree_root, sp_pos, s_dir, final_col, speed + float(lv) * 1.0, max_dist, per_dmg, caster, target, 0.22, float(sides[i]), is_crit, per_hit_def_share)

# Chiêu 2: Đa Trọng Phi Kiếm (Xếp thành vòng tròn trước mặt -> phóng liên hoàn nhiều góc -> hồi quy boomerang! Bậc I: 4 · II: 6 · III: 8 kiếm)
static func spawn_fan_swords(tree_root: Node, start_pos: Vector3, forward: Vector3, color: Color, caster: Node3D, damage: int = 90, target: Node3D = null, evo_lvl: int = 0, is_crit: bool = false):
	if not tree_root: return
	var lv: int = clampi(evo_lvl, 0, 2)
	var final_col: Color = get_evolved_color(color, lv)
	var count: int = 4 + lv * 2
	var per_sword_dmg: int = maxi(10, int(round(float(damage) / float(count)))) if damage > 0 else 0
	var per_hit_def_share: float = 1.0 / float(count * 2)

	var dir_n: Vector3 = forward.normalized() if forward.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	var flat_f: Vector3 = Vector3(dir_n.x, 0.0, dir_n.z)
	flat_f = flat_f.normalized() if flat_f.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	var right_v: Vector3 = Vector3(-flat_f.z, 0.0, flat_f.x)
	var ring_center: Vector3 = start_pos + flat_f * 1.25 + Vector3(0.0, 1.35, 0.0)
	var ring_rad: float = 0.95 + float(lv) * 0.12

	for i in range(count):
		var ang: float = (float(i) / float(count)) * TAU - PI * 0.5
		var ring_offset: Vector3 = right_v * (cos(ang) * ring_rad) + Vector3(0.0, sin(ang) * ring_rad * 0.72, 0.0)
		var sp_pos: Vector3 = ring_center + ring_offset
		var spread_yaw: float = cos(ang) * deg_to_rad(14.0 + float(lv) * 3.0)
		var s_dir: Vector3 = dir_n.rotated(Vector3.UP, spread_yaw).normalized()
		var hover_d: float = 0.24 + float(i) * 0.055
		var side_s: float = -1.0 if cos(ang) < 0.0 else 1.0
		_spawn_boomerang_sword(tree_root, sp_pos, s_dir, final_col, 14.0 + float(lv) * 0.9, 9.0, per_sword_dmg, caster, target, hover_d, side_s, is_crit, per_hit_def_share)

static func create_sword_model(_glow_color: Color = Color(0.25, 0.9, 0.95), scale_val: float = 1.6) -> Node3D:
	var root = Node3D.new()
	var _m_tvk := _get_vfx_weapon_scene(PATH_THANH_VAN_KIEM)
	if _m_tvk:
		var inst = _m_tvk.instantiate()
		# Xoay 180 độ trục X để mũi kiếm cắm thẳng xuống đất
		inst.rotation_degrees = Vector3(180, 0, 0)
		inst.scale = Vector3(scale_val, scale_val, scale_val)
		inst.position = Vector3(0, 0.9 * scale_val, 0)
		root.add_child(inst)
	return root

# Chiêu 3: Kiếm Trận Bát Quái (Bậc I: 3 kiếm · Bậc II: 5 kiếm · Bậc III: 7 kiếm quay quanh người, mũi chĩa ra ngoài & phóng kiếm khí)
static func spawn_sword_array(tree_root: Node, center: Vector3, radius: float = 3.2, duration: float = 4.5, tick_dmg: int = 22, color: Color = Color(0.2, 0.85, 0.7), evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	_ensure_shaders()
	var lv: int = clampi(evo_lvl, 0, 2)
	var eff_radius: float = clampf(radius + float(lv) * 0.4, 2.8, 4.4)
	var final_col: Color = get_evolved_color(color, lv)
	var sword_count: int = 3 + lv * 2

	var arr = VFXArea3D.new()
	arr.duration = duration + float(lv) * 0.45
	arr.tick_interval = 0.45

	var disk = create_rune_disk(eff_radius, final_col, 1.9 + float(lv) * 0.25)
	disk.position.y = 0.05
	arr.add_child(disk)

	var range_ring := create_range_indicator_ring(eff_radius, final_col)
	range_ring.position.y = 0.03
	arr.add_child(range_ring)

	var orbit_ring := Node3D.new()
	orbit_ring.position = Vector3(0.0, 1.05, 0.0)
	arr.add_child(orbit_ring)
	arr.rot_node = orbit_ring
	arr.rot_speed = 2.6 + float(lv) * 0.7

	var orbit_r: float = 1.95 + float(lv) * 0.22
	var orbit_swords: Array[Node3D] = []
	for i in range(sword_count):
		var ang: float = (float(i) / float(sword_count)) * TAU
		var sw_pivot := Node3D.new()
		var out_dir := Vector3(cos(ang), 0.0, sin(ang))
		sw_pivot.position = out_dir * orbit_r
		# Hướng mũi kiếm chĩa thẳng ra ngoài vòng tròn (+Z của node con hướng theo out_dir)
		sw_pivot.rotation.y = atan2(out_dir.x, out_dir.z)
		var _m_tvk := _get_vfx_weapon_scene(PATH_THANH_VAN_KIEM)
		if _m_tvk:
			var inst := _m_tvk.instantiate()
			inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			var sc_val: float = 1.32 + float(lv) * 0.14
			inst.scale = Vector3(sc_val, sc_val, sc_val)
			sw_pivot.add_child(inst)
		orbit_ring.add_child(sw_pivot)
		orbit_swords.append(sw_pivot)

	if is_instance_valid(caster):
		caster.add_child(arr)
		arr.position = Vector3(0.0, 0.05, 0.0)
	else:
		tree_root.add_child(arr)
		arr.global_position = Vector3(center.x, center.y + 0.05, center.z)

	arr.on_frame = func(elapsed_time: float, dt: float):
		if is_instance_valid(disk):
			disk.rotate_y(-(0.9 + float(lv) * 0.25) * dt)
		for i in range(orbit_swords.size()):
			var sw: Node3D = orbit_swords[i]
			if is_instance_valid(sw):
				sw.position.y = sin(elapsed_time * 4.2 + float(i) * 1.1) * 0.18

	# Gây sát thương xoay vòng quanh thân + định kỳ phóng tia kiếm khí hoàng kim vào mục tiêu trong 4.8m
	var arr_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	var arr_def_share: float = clampf(arr.tick_interval / maxf(1.0, arr.duration), 0.08, 0.25)
	arr.on_tick = func():
		var cur_caster: Node3D = (arr_caster_ref.get_ref() as Node3D) if arr_caster_ref else null
		var arr_pos: Vector3 = arr.global_position
		var targets := _get_targets_for_caster(tree_root, cur_caster)
		var shot_count: int = 0
		var max_shots: int = 1 + lv
		for m in targets:
			if not is_instance_valid(m) or not (m is Node3D) or m == cur_caster or m.get("current_state") == 6:
				continue
			var d: float = (m as Node3D).global_position.distance_to(arr_pos)
			if d <= eff_radius and m.has_method("take_damage"):
				_deal_damage_and_text(tree_root, m, tick_dmg, (m as Node3D).global_position + Vector3(0, 1.1, 0), is_crit, cur_caster, arr_def_share)
			elif d <= 4.8 and shot_count < max_shots and m.has_method("take_damage"):
				shot_count += 1
				var m_pos := (m as Node3D).global_position + Vector3(0, 0.95, 0)
				var s_dir := (m_pos - (arr_pos + Vector3(0, 1.0, 0))).normalized()
				spawn_sword_slash(tree_root, arr_pos, s_dir, Color(1.0, 0.88, 0.25), 1.55)
				_deal_damage_and_text(tree_root, m, tick_dmg, m_pos + Vector3(0, 0.35, 0), is_crit, cur_caster, arr_def_share)

# Chiêu 4: Khai Thiên Môn (Tụ lực rung trên không -> giáng cắm ngập nửa thanh kiếm vào đất + sóng nứt mặt đất + hitstop)
static func spawn_colossal_greatsword(tree_root: Node, target_pos: Vector3, radius: float = 4.0, damage: int = 300, color: Color = Color(1.0, 0.45, 0.15), evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	_ensure_shaders()
	var lv: int = clampi(evo_lvl, 0, 2)
	var eff_radius: float = clampf(radius + float(lv) * 0.5, 3.8, 5.2)
	var final_col: Color = get_evolved_color(color, lv)
	var ult = Node3D.new()

	var rune := create_rune_disk(eff_radius, final_col, 2.0 + float(lv) * 0.25)
	rune.position.y = 0.06
	ult.add_child(rune)

	var greatsword = Node3D.new()
	greatsword.position = Vector3(0, 9.5, 0)
	ult.add_child(greatsword)

	var _m_tvk := _get_vfx_weapon_scene(PATH_THANH_VAN_KIEM)
	if _m_tvk:
		var giant_sword = _m_tvk.instantiate()
		giant_sword.rotation_degrees = Vector3(180, 0, 0)
		var g_sc: float = 7.4 + float(lv) * 0.9
		giant_sword.scale = Vector3(g_sc, g_sc, g_sc)
		giant_sword.position = Vector3(0, 3.8 + float(lv) * 0.35, 0)
		greatsword.add_child(giant_sword)

	# Bậc II (+4 vệ kiếm) & Bậc III (+6 vệ kiếm giáng song hành quanh Cự Kiếm)
	var sat_count: int = 0 if lv == 0 else (4 if lv == 1 else 6)
	for i in range(sat_count):
		var ang: float = (float(i) / float(sat_count)) * TAU
		var sat := create_sword_model(final_col, 2.2 + float(lv) * 0.25)
		sat.position = Vector3(cos(ang) * eff_radius * 0.58, 0.8, sin(ang) * eff_radius * 0.58)
		sat.rotation.y = ang
		greatsword.add_child(sat)

	tree_root.add_child(ult)
	ult.global_position = target_pos

	var r_mat := rune.material_override as ShaderMaterial
	var tween = greatsword.create_tween()
	# Pha 1: Tụ lực lơ lửng rung nhẹ trên cao (0.42s)
	tween.tween_property(greatsword, "position:x", 0.14, 0.07)
	tween.tween_property(greatsword, "position:x", -0.14, 0.07)
	tween.tween_property(greatsword, "position:x", 0.12, 0.07)
	tween.tween_property(greatsword, "position:x", -0.12, 0.07)
	tween.tween_property(greatsword, "position:x", 0.0, 0.08)
	# Pha 2: Giáng thẳng cắm ngập nửa thanh kiếm vào đất (y = -2.2)
	tween.tween_property(greatsword, "position:y", -2.2, 0.22).set_ease(Tween.EASE_IN)
	var cg_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	tween.tween_callback(func():
		trigger_hitstop(tree_root, 0.045, 0.18)
		_shake_camera(tree_root, 0.35, 0.28)
		spawn_explosion(tree_root, target_pos, final_col, eff_radius, false)
		spawn_ground_scorch(tree_root, target_pos, eff_radius, final_col, 3.2)
		spawn_debris_chunks(tree_root, target_pos, 12, Color(0.36, 0.30, 0.24), 9.0, false)
		spawn_dust_ring(tree_root, target_pos, eff_radius * 1.15, Color(0.32, 0.27, 0.22, 0.78), 8)
		_play_sfx(tree_root, "sfx_thunder_strike", -2.5)

		var cur_cg: Node3D = (cg_caster_ref.get_ref() as Node3D) if cg_caster_ref else null
		for m in _get_targets_for_caster(tree_root, cur_cg):
			if is_instance_valid(m) and m is Node3D and m != cur_cg and m.get("current_state") != 6 and m.global_position.distance_to(target_pos) <= eff_radius:
				if m.has_method("take_damage"):
					_deal_damage_and_text(tree_root, m, damage, m.global_position + Vector3(0, 1.6, 0), is_crit, cur_cg, 1.0)
	)
	# Pha 3: Cự kiếm cắm lưu lại trên mặt đất 1.25s rồi tan biến
	tween.tween_interval(1.25)
	if r_mat:
		tween.tween_method(func(a: float): r_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.55)
	tween.chain().tween_callback(func(): ult.queue_free())

# ==============================================================================
# 2. HỆ PHÁP TU (MAGIC) - Lôi Điện & Băng Sương
# ==============================================================================

# Pháp Ấn Chưởng Khí Đa Tầng (Shader Pháp Luân + Sóng Khí Nguyệt Nha xé gió, thay thế hoàn toàn các khối ghép thô cứng)
static func create_palm_strike_model(color: Color) -> Node3D:
	_ensure_shaders()
	var pal := _get_palette(color)
	var palm_root := Node3D.new()

	# 1. Đĩa pháp ấn năng lượng chính diện hướng thẳng vào mục tiêu
	var seal_disk := create_rune_disk(0.56, color, 2.25)
	seal_disk.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	palm_root.add_child(seal_disk)

	# 2. Vòng khí xoáy nguyệt nha bọc đầu đạn tạo cảm giác kình lực xé không khí
	for i in range(2):
		var wake := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.15, 0.88)
		wake.mesh = q
		wake.rotation_degrees = Vector3(-90.0 if i == 0 else 0.0, 0.0, 0.0 if i == 0 else 90.0)
		wake.position = Vector3(0.0, 0.0, 0.14)
		var c_mat := ShaderMaterial.new()
		c_mat.shader = _shader_crescent
		c_mat.set_shader_parameter("core_color", pal["core"])
		c_mat.set_shader_parameter("mid_color", pal["mid"])
		c_mat.set_shader_parameter("edge_color", pal["edge"])
		c_mat.set_shader_parameter("intensity", 2.3)
		c_mat.set_shader_parameter("alpha_mult", 0.92)
		wake.material_override = c_mat
		palm_root.add_child(wake)

	# 3. Đốm sáng tâm pháp ấn (billboard soft flare, không lộ cạnh đa giác)
	var flare := MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(0.85, 0.85)
	flare.mesh = fq
	var f_mat := ShaderMaterial.new()
	f_mat.shader = _shader_soft_spark
	f_mat.set_shader_parameter("tint_color", pal["core"])
	f_mat.set_shader_parameter("intensity", 2.6)
	flare.material_override = f_mat
	palm_root.add_child(flare)

	return palm_root

# Đánh thường tầm xa: Chưởng Ấn Linh Lực (tầm 9.0m gọn trong khung hình điện thoại)
static func spawn_magic_bullet(tree_root: Node, start_pos: Vector3, forward: Vector3, color: Color = Color(0.75, 0.35, 1.0), caster: Node3D = null, damage: int = 35, target: Node3D = null, is_crit: bool = false, max_dist: float = 9.0):
	if not tree_root: return
	var proj = Projectile3D.new()
	proj.velocity = forward.normalized() * 14.0
	proj.max_dist = max_dist
	proj.damage = damage
	proj.caster = caster
	proj.homing_target = target
	proj.homing_turn_rate = 11.0

	var palm_visual := create_palm_strike_model(color)
	proj.add_child(palm_visual)

	var trail := _create_gpu_trail_particles(color, 12, 0.22, -forward, 20.0, 0.5, 1.2, 0.16)
	proj.add_child(trail)

	var col = CollisionShape3D.new()
	var sph_col = SphereShape3D.new()
	sph_col.radius = 0.45
	col.shape = sph_col
	proj.add_child(col)

	var mb_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	proj.on_hit_callback = func(hit_pos: Vector3, hit_target: Node3D):
		var cur_c: Node = mb_caster_ref.get_ref() as Node if mb_caster_ref else null
		_deal_damage_and_text(tree_root, hit_target, damage, hit_pos + Vector3(0, 1.1, 0), is_crit, cur_c, 1.0)
		spawn_explosion(tree_root, hit_pos, color, 1.45)

	tree_root.add_child(proj)
	proj.global_position = start_pos + Vector3(0, 1.0, 0)

static func _add_bolt_segment(parent: Node3D, p_from: Vector3, p_to: Vector3, radius: float, mat: Material) -> void:
	var seg_vec := p_to - p_from
	var seg_len := seg_vec.length()
	if seg_len < 0.05: return
	var seg_holder := Node3D.new()
	parent.add_child(seg_holder)
	seg_holder.position = (p_from + p_to) * 0.5
	var up := seg_vec.normalized()
	var axis := Vector3.UP.cross(up)
	if axis.length_squared() > 0.0001:
		seg_holder.rotate(axis.normalized(), acos(clampf(Vector3.UP.dot(up), -1.0, 1.0)))
	for r_y in [0.0, 90.0]:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(radius * 2.8, seg_len * 1.06)
		mi.mesh = q
		mi.rotation_degrees.y = r_y
		mi.material_override = mat
		seg_holder.add_child(mi)

# Chiêu 1: Phất Trần Dẫn Lôi (Lôi Điện Lõi Trắng Viền Xám Bạc! Bậc I: 1 tia · Bậc II: 2 tia · Bậc III: 3 tia thần lôi)
static func spawn_lightning_strike(tree_root: Node, target_pos: Vector3, damage_or_color: Variant = 85, color_or_scale: Variant = null, scale_mult: float = 1.0, evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false, def_share: float = 1.0):
	if not tree_root: return
	_ensure_shaders()
	var lv: int = clampi(evo_lvl, 0, 2)
	var damage: int = 85
	var bolt_color: Color = Color(0.86, 0.90, 0.96)
	var use_silver: bool = false
	var final_scale: float = scale_mult

	if damage_or_color is Color:
		bolt_color = damage_or_color
		if color_or_scale is float or color_or_scale is int:
			final_scale = float(color_or_scale)
		elif color_or_scale is Color:
			bolt_color = color_or_scale
	elif damage_or_color is int or damage_or_color is float:
		damage = int(damage_or_color)
		if color_or_scale is Color:
			bolt_color = color_or_scale
		else:
			use_silver = true
			if color_or_scale is float or color_or_scale is int:
				final_scale = float(color_or_scale)

	if not use_silver:
		bolt_color = get_evolved_color(bolt_color, lv)
	var main_def_share: float = def_share
	if lv > 0 and damage > 0:
		var extra_count: int = lv
		var main_ratio: float = 0.65 if lv == 1 else 0.50
		var sub_ratio: float = 0.38 if lv == 1 else 0.27
		var sub_dmg: int = maxi(10, int(round(float(damage) * sub_ratio)))
		damage = maxi(12, int(round(float(damage) * main_ratio)))
		main_def_share = 1.0 / float(1 + extra_count)
		var sub_rad: float = 1.25 if lv == 1 else 1.55
		var sub_col: Variant = null
		if not use_silver:
			sub_col = bolt_color
		for k in range(extra_count):
			var ang: float = (float(k) / float(extra_count)) * TAU + randf_range(-0.3, 0.3)
			var off: Vector3 = Vector3(cos(ang) * sub_rad, 0.0, sin(ang) * sub_rad)
			spawn_lightning_strike(tree_root, target_pos + off, sub_dmg, sub_col, final_scale * 0.85, 0, caster, is_crit, main_def_share)

	var eff_scale: float = clampf(final_scale * (1.0 + float(lv) * 0.10), 0.7, 1.35)
	var hit_radius: float = clampf(2.4 * eff_scale, 2.0, 3.4)
	var pal := _get_palette(bolt_color)
	var light_node = Node3D.new()
	_track_vfx_node(light_node)
	var core_mat := ShaderMaterial.new()
	core_mat.shader = _shader_plasma_beam
	if use_silver:
		core_mat.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0, 1.0))
		core_mat.set_shader_parameter("mid_color", Color(0.90, 0.93, 0.98, 1.0))
		core_mat.set_shader_parameter("edge_color", Color(0.55, 0.58, 0.65, 1.0))
	else:
		core_mat.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0, 1.0))
		core_mat.set_shader_parameter("mid_color", pal["core"])
		core_mat.set_shader_parameter("edge_color", pal["mid"])
	core_mat.set_shader_parameter("intensity", 3.1 if use_silver else 3.0)
	core_mat.set_shader_parameter("alpha_mult", 1.0)

	var aura_mat := ShaderMaterial.new()
	aura_mat.shader = _shader_plasma_beam
	if use_silver:
		aura_mat.set_shader_parameter("core_color", Color(0.92, 0.95, 1.0, 1.0))
		aura_mat.set_shader_parameter("mid_color", Color(0.72, 0.76, 0.84, 1.0))
		aura_mat.set_shader_parameter("edge_color", Color(0.38, 0.42, 0.50, 1.0))
	else:
		aura_mat.set_shader_parameter("core_color", pal["core"])
		aura_mat.set_shader_parameter("mid_color", pal["mid"])
		aura_mat.set_shader_parameter("edge_color", pal["edge"])
	aura_mat.set_shader_parameter("intensity", 2.2)
	aura_mat.set_shader_parameter("alpha_mult", 0.9)

	# Thân sét chính giáng từ độ cao 10.5m (vừa gọn chiều cao màn hình điện thoại)
	var pts: Array[Vector3] = []
	var steps := 6
	var h_total := 10.5 * eff_scale
	for i in range(steps + 1):
		var frac := float(i) / float(steps)
		var y := h_total * (1.0 - frac)
		var jitter := (0.0 if (i == 0 or i == steps) else 0.85 * eff_scale)
		pts.append(Vector3(randf_range(-jitter, jitter), y, randf_range(-jitter, jitter)))
	for i in range(steps):
		_add_bolt_segment(light_node, pts[i], pts[i + 1], 0.12 * eff_scale, core_mat)
		_add_bolt_segment(light_node, pts[i], pts[i + 1], 0.30 * eff_scale, aura_mat)
		if i >= 1 and i <= steps - 2 and randf() < 0.72:
			var b_end := pts[i] + Vector3(randf_range(-1.9, 1.9), randf_range(-2.2, -0.8), randf_range(-1.9, 1.9)) * eff_scale
			_add_bolt_segment(light_node, pts[i], b_end, 0.09 * eff_scale, aura_mat)

	tree_root.add_child(light_node)
	light_node.global_position = target_pos
	spawn_explosion(tree_root, target_pos, bolt_color, hit_radius, false)
	if not is_low_lod_at(tree_root, target_pos):
		spawn_ground_scorch(tree_root, target_pos, hit_radius * 0.85, bolt_color, 2.6)
		if eff_scale >= 1.05:
			spawn_dust_ring(tree_root, target_pos, hit_radius * 0.85, Color(0.26, 0.24, 0.26, 0.65), 5)

	if damage > 0:
		for m in _get_targets_for_caster(tree_root, caster):
			if is_instance_valid(m) and m is Node3D and m != caster and m.get("current_state") != 6 and m.global_position.distance_to(target_pos) <= hit_radius:
				_deal_damage_and_text(tree_root, m, damage, m.global_position + Vector3(0, 1.2, 0), is_crit, caster, main_def_share)

	var tween = light_node.create_tween().set_parallel(true)
	tween.tween_method(func(a: float): core_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.95)
	tween.tween_method(func(a: float): aura_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 1.12)
	tween.chain().tween_callback(func(): light_node.queue_free())

# Chiêu 2: Băng Sương Cực Địa (Tinh thể băng Voronoi trong suốt + sương lạnh + mảnh băng 3D vỡ văng tung tóe!)
static func spawn_frost_burst(tree_root: Node, target_pos: Vector3, damage: int = 65, evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	_ensure_shaders()
	var n_tex := _ensure_noise_texture()
	var lv: int = clampi(evo_lvl, 0, 2)
	var eff_radius: float = 3.0 + float(lv) * 0.4
	var slow_dur: float = 3.0 + float(lv) * 0.6
	var frost_col: Color = get_evolved_color(Color(0.28, 0.88, 1.0), lv)

	var frost_root := Node3D.new()
	_track_vfx_node(frost_root)
	tree_root.add_child(frost_root)
	frost_root.global_position = target_pos

	var rune := create_rune_disk(eff_radius, frost_col, 1.9 + float(lv) * 0.25)
	rune.position.y = 0.07
	frost_root.add_child(rune)

	var spike_mat := ShaderMaterial.new()
	spike_mat.shader = _shader_realistic_ice
	spike_mat.set_shader_parameter("noise_tex", n_tex)
	spike_mat.set_shader_parameter("rim_color", Color(0.90, 0.99, 1.0, 1.0))
	spike_mat.set_shader_parameter("body_color", Color(frost_col.r, frost_col.g, frost_col.b, 0.84))
	spike_mat.set_shader_parameter("deep_color", Color(0.06, 0.28, 0.56, 0.88))
	spike_mat.set_shader_parameter("intensity", 2.0 + float(lv) * 0.2)
	spike_mat.set_shader_parameter("alpha_mult", 1.0)

	var spikes_holder := Node3D.new()
	frost_root.add_child(spikes_holder)
	var ice_mesh := _load_vfx_prop_mesh("vfx_ice_crystal")
	var cluster_count: int = (5 + lv * 2) if vfx_quality_level == 0 else (6 + lv * 2)
	for i in range(cluster_count):
		var ang := (float(i) / float(cluster_count)) * TAU + randf_range(-0.18, 0.18)
		var dist := randf_range(0.65, eff_radius * 0.84)
		var sp := MeshInstance3D.new()
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if ice_mesh != null:
			sp.mesh = ice_mesh
			var sc_h := randf_range(0.75, 1.32 + float(lv) * 0.16)
			var sc_w := randf_range(0.78, 1.18)
			sp.scale = Vector3(sc_w, sc_h, sc_w)
			sp.position = Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		else:
			var pm := PrismMesh.new()
			var h := randf_range(1.4, 2.4 + float(lv) * 0.35)
			var w := randf_range(0.32, 0.52)
			pm.size = Vector3(w, h, w)
			sp.mesh = pm
			sp.position = Vector3(cos(ang) * dist, h * 0.38, sin(ang) * dist)
		sp.material_override = spike_mat
		sp.rotation.y = -ang + randf_range(-0.6, 0.6)
		sp.rotation.x = randf_range(0.08, 0.24)
		spikes_holder.add_child(sp)

	spikes_holder.scale = Vector3(1.0, 0.05, 1.0)
	spawn_burst_particles(tree_root, target_pos + Vector3(0, 0.4, 0), frost_col, 24 + lv * 4, eff_radius * 2.8, 0.14)
	var ice_flash := _try_acquire_vfx_light(frost_root, frost_col, 3.2, eff_radius * 2.6, Vector3(0, 0.8, 0))
	if is_instance_valid(ice_flash):
		frost_root.create_tween().tween_property(ice_flash, "light_energy", 0.0, 0.65)
	spawn_debris_chunks(tree_root, target_pos, 10 + lv * 2, Color(0.75, 0.95, 1.0, 0.92), 7.5, true)
	spawn_dust_ring(tree_root, target_pos, eff_radius, Color(0.68, 0.90, 0.98, 0.68), 7)
	_play_sfx(tree_root, "sfx_bang_suong", -3.0)

	for m in _get_targets_for_caster(tree_root, caster):
		if is_instance_valid(m) and m is Node3D and m != caster and m.get("current_state") != 6 and m.global_position.distance_to(target_pos) <= eff_radius:
			if _deal_damage_and_text(tree_root, m, damage, m.global_position + Vector3(0, 1.1, 0), is_crit, caster, 1.0) and m.has_method("apply_slow"):
				m.call("apply_slow", slow_dur, 0.45 - float(lv) * 0.06)

	var r_mat := rune.material_override as ShaderMaterial
	var tween = frost_root.create_tween()
	tween.tween_property(spikes_holder, "scale:y", 1.0, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_interval(2.65)
	tween.chain().set_parallel(true)
	tween.tween_property(spikes_holder, "scale:y", 0.02, 1.15)
	tween.tween_method(func(a: float): spike_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 1.15)
	if r_mat:
		tween.tween_method(func(a: float): r_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 1.15)
	tween.chain().tween_callback(func(): frost_root.queue_free())

static func _get_caster_forward(caster: Node3D) -> Vector3:
	if not is_instance_valid(caster):
		return Vector3(0.0, 0.0, 1.0)
	var f: Vector3
	if caster.has_method("get_player_forward"):
		f = caster.call("get_player_forward")
	else:
		# Toàn bộ model nhân vật, NPC & sân khấu xem trước trong dự án đều hướng mặt về trục +Z (basis.z)
		f = caster.global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)

# Chiêu 3: Bát Quái Hỏa Quang (Phun sóng lửa hình quạt ra phía trước! Lõi đỏ rực, viền vàng, 75/95/115 độ, tầm 6.5m)
static func spawn_fire_ring(tree_root: Node, player_node: Node3D, duration: float = 4.0, total_or_tick_dmg: int = 95, evo_lvl: int = 0, is_crit: bool = false):
	if not tree_root or not is_instance_valid(player_node): return
	_ensure_shaders()
	var lv: int = clampi(evo_lvl, 0, 2)
	var max_range: float = 6.5
	var cone_deg: float = 75.0 + float(lv) * 20.0
	var cos_half: float = cos(deg_to_rad(cone_deg * 0.5))
	var wave_count: int = 3 + lv
	var wave_dmg: int = maxi(10, int(round(float(total_or_tick_dmg) / float(wave_count)))) if total_or_tick_dmg > 0 else 0
	var wave_def_share: float = 1.0 / float(wave_count)

	var cast_fwd: Vector3 = _get_caster_forward(player_node)

	var ctrl := VFXArea3D.new()
	_track_vfx_node(ctrl)
	ctrl.duration = minf(maxf(duration, 1.6), 2.2)
	ctrl.tick_interval = 99.0
	tree_root.add_child(ctrl)
	ctrl.global_position = player_node.global_position

	# Tia lửa GPU phụt hình nón về phía trước mặt nhân vật
	var spark_cone := _create_gpu_trail_particles(Color(1.0, 0.55, 0.12), 28 + lv * 8, 0.65, cast_fwd, cone_deg * 0.45, 5.5, 9.5, 0.24)
	spark_cone.position = Vector3(0.0, 0.95, 0.0) + cast_fwd * 0.45
	ctrl.add_child(spark_cone)

	var fr_p_ref: WeakRef = weakref(player_node) if is_instance_valid(player_node) else null
	var spawn_flame_wave := func(w_idx: int):
		if not is_instance_valid(tree_root):
			return
		var pn: Node3D = (fr_p_ref.get_ref() as Node3D) if fr_p_ref else null
		var orig: Vector3 = pn.global_position if is_instance_valid(pn) else ctrl.global_position
		var fwd: Vector3 = _get_caster_forward(pn) if is_instance_valid(pn) else cast_fwd
		var n_tex := _ensure_noise_texture()
		var w_root := Node3D.new()
		_track_vfx_node(w_root)
		tree_root.add_child(w_root)
		w_root.global_position = orig + Vector3(0.0, 0.85, 0.0) + fwd * 0.55
		w_root.rotation.y = atan2(fwd.x, fwd.z)

		# Cụm lửa cuộn thực thụ (lõi đỏ rực, viền vàng cam, rìa khói than) phun hình quạt ra phía trước
		var plume_angles: Array[float] = [-24.0, 0.0, 24.0]
		if lv == 1:
			plume_angles = [-32.0, -11.0, 11.0, 32.0]
		elif lv >= 2:
			plume_angles = [-40.0, -20.0, 0.0, 20.0, 40.0]
		var plume_mats: Array[ShaderMaterial] = []
		var plume_nodes: Array[MeshInstance3D] = []
		for p_deg in plume_angles:
			var p_dir := Vector3(sin(deg_to_rad(p_deg)), 0.0, cos(deg_to_rad(p_deg)))
			var flame := MeshInstance3D.new()
			var fq := QuadMesh.new()
			fq.size = Vector2(1.45, 1.55)
			flame.mesh = fq
			flame.rotation_degrees = Vector3(-48.0, p_deg, randf_range(-25.0, 25.0))
			var f_mat := ShaderMaterial.new()
			f_mat.shader = _shader_realistic_fire
			f_mat.set_shader_parameter("noise_tex", n_tex)
			f_mat.set_shader_parameter("core_color", Color(1.0, 0.88, 0.18, 1.0))
			f_mat.set_shader_parameter("mid_color", Color(1.0, 0.22, 0.06, 1.0))
			f_mat.set_shader_parameter("soot_color", Color(0.12, 0.05, 0.03, 0.86))
			f_mat.set_shader_parameter("intensity", 2.75)
			f_mat.set_shader_parameter("alpha_mult", 1.0)
			flame.material_override = f_mat
			flame.scale = Vector3(0.45, 0.45, 1.0)
			flame.position = p_dir * 0.4
			w_root.add_child(flame)
			plume_mats.append(f_mat)
			plume_nodes.append(flame)

		var tw := w_root.create_tween().set_parallel(true)
		for idx in range(plume_nodes.size()):
			var p_deg: float = plume_angles[idx]
			var p_dir := Vector3(sin(deg_to_rad(p_deg)), 0.12, cos(deg_to_rad(p_deg)))
			var fm: ShaderMaterial = plume_mats[idx]
			tw.tween_property(plume_nodes[idx], "position", p_dir * (max_range - 0.9), 0.50).set_ease(Tween.EASE_OUT)
			tw.tween_property(plume_nodes[idx], "scale", Vector3.ONE * (1.45 + float(lv) * 0.18), 0.50).set_ease(Tween.EASE_OUT)
			tw.tween_method(func(a: float): fm.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.50)
		tw.chain().tween_callback(w_root.queue_free)

		if w_idx == 0 or w_idx == wave_count - 1:
			_play_sfx(tree_root, "sfx_fire_burst", -4.5)
			spawn_ground_scorch(tree_root, orig + fwd * 3.4, 2.2, Color(1.0, 0.42, 0.08), 2.2)
			spawn_dust_ring(tree_root, orig + fwd * 3.6, 2.1, Color(0.18, 0.15, 0.14, 0.72), 5)

		# Gây sát thương đợt phun lửa lên toàn bộ mục tiêu trong hình quạt 6.5m (khớp 100% tổng sát thương qua wave_count đợt)
		if wave_dmg > 0:
			for m in _get_targets_for_caster(tree_root, pn):
				if not is_instance_valid(m) or not (m is Node3D) or m == pn or m.get("current_state") == 6:
					continue
				var to_m: Vector3 = (m as Node3D).global_position - orig
				to_m.y = 0.0
				var dist: float = to_m.length()
				if dist <= max_range and (dist < 0.25 or fwd.dot(to_m.normalized()) >= cos_half):
					if m.has_method("take_damage"):
						_deal_damage_and_text(tree_root, m, wave_dmg, (m as Node3D).global_position + Vector3(0, 1.15, 0), is_crit, pn, wave_def_share)

	var wave_tw := ctrl.create_tween()
	for i in range(wave_count):
		var wi: int = i
		if i > 0:
			wave_tw.tween_interval(0.28)
		wave_tw.tween_callback(func(): spawn_flame_wave.call(wi))

# Chiêu 4: Thái Cổ Thần Lôi (Giáng Lôi Nhiều Đợt Liên Tiếp: 3 / 4 / 5 đợt, lõi trắng viền bạc + đại trụ lôi kết thúc)
static func spawn_ancient_thunder(tree_root: Node, center_pos: Vector3, damage: int = 340, evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	_ensure_shaders()
	var lv: int = clampi(evo_lvl, 0, 2)
	var wave_count: int = 3 + lv
	var bolts_per_wave: int = 3 + lv
	var spread_r: float = 2.4 + float(lv) * 0.45
	var eff_radius: float = spread_r + 1.5
	var silver_col: Color = Color(0.86, 0.90, 0.96)

	var ult := Node3D.new()
	_track_vfx_node(ult)
	tree_root.add_child(ult)
	ult.global_position = center_pos

	var rune := create_rune_disk(spread_r + 1.1, silver_col, 2.0 + float(lv) * 0.2)
	rune.position.y = 0.07
	ult.add_child(rune)

	# Chuẩn hóa tổng sát thương đúng 100% qua wave_count đợt (đợt cuối mạnh 1.35x, chống chia vụn bị DEF trừ 9..25 lần!)
	var total_weight: float = float(wave_count - 1) + 1.35
	var base_wave_dmg: float = float(damage) / maxf(1.0, total_weight)
	var wave_def_share: float = 1.0 / float(wave_count)
	var at_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null

	var tw := ult.create_tween()
	for w in range(wave_count):
		var wi: int = w
		if w > 0:
			tw.tween_interval(0.42)
		tw.tween_callback(func():
			if not is_instance_valid(tree_root): return
			var is_final: bool = (wi == wave_count - 1)
			for b in range(bolts_per_wave):
				var ang: float = (float(b) / float(bolts_per_wave)) * TAU + randf_range(-0.35, 0.35) + float(wi) * 0.55
				var dist: float = 0.0 if (is_final and b == 0) else randf_range(spread_r * 0.35, spread_r)
				var offset := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
				var b_scale: float = (1.28 if (is_final and b == 0) else 0.92) + float(lv) * 0.06
				# Hiệu ứng tia sét đẹp mắt (sát thương tính gọn 1 lần/đợt lên toàn vùng để không hụt hoặc bị DEF ăn mòn!)
				spawn_lightning_strike(tree_root, center_pos + offset, 0, null, b_scale, 0)
			var cur_at: Node3D = (at_caster_ref.get_ref() as Node3D) if at_caster_ref else null
			var w_dmg: int = maxi(15, int(round(base_wave_dmg * (1.35 if is_final else 1.0)))) if damage > 0 else 0
			if w_dmg > 0:
				for m in _get_targets_for_caster(tree_root, cur_at):
					if is_instance_valid(m) and m is Node3D and m != cur_at and m.get("current_state") != 6 and (m as Node3D).global_position.distance_to(center_pos) <= eff_radius:
						if m.has_method("take_damage"):
							_deal_damage_and_text(tree_root, m, w_dmg, (m as Node3D).global_position + Vector3(0, 1.35, 0), is_crit, cur_at, wave_def_share)
			_play_sfx(tree_root, "sfx_dan_loi", -2.0)
			if is_final:
				trigger_hitstop(tree_root, 0.045, 0.18)
				_shake_camera(tree_root, 0.34, 0.26)
			else:
				_shake_camera(tree_root, 0.18, 0.14)
		)

	tw.tween_interval(0.55)
	var r_mat := rune.material_override as ShaderMaterial
	if r_mat:
		tw.tween_method(func(a: float): r_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.65)
	tw.tween_callback(ult.queue_free)

# ==============================================================================
# 3. HỆ THỂ TU (BODY) - Hoàng Kim Cương Thể & Côn Pháp
# ==============================================================================

# Đánh thường: Hoành Tảo Thiên Quân (tầm quét gọn 4.8m khớp sát thương 3.0m)
static func spawn_heavy_swing(tree_root: Node, origin: Vector3, _forward: Vector3):
	if not tree_root: return
	_ensure_shaders()
	var col := Color(1.0, 0.72, 0.18)
	var pal := _get_palette(col)
	var ring_node = Node3D.new()
	tree_root.add_child(ring_node)
	ring_node.global_position = origin + Vector3(0, 0.92, 0)

	var wave_mat := ShaderMaterial.new()
	wave_mat.shader = _shader_shockwave
	if _tex_impact_flare != null:
		wave_mat.set_shader_parameter("impact_tex", _tex_impact_flare)
		wave_mat.set_shader_parameter("has_impact_tex", true)
	wave_mat.set_shader_parameter("core_color", pal["core"])
	wave_mat.set_shader_parameter("mid_color", pal["mid"])
	wave_mat.set_shader_parameter("edge_color", pal["edge"])
	wave_mat.set_shader_parameter("intensity", 2.35)
	wave_mat.set_shader_parameter("alpha_mult", 1.0)

	var disc := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(4.8, 4.8)
	disc.mesh = q
	disc.rotation_degrees.x = -90.0
	disc.material_override = wave_mat
	ring_node.add_child(disc)

	for i in range(2):
		var arc := MeshInstance3D.new()
		var aq := QuadMesh.new()
		aq.size = Vector2(4.5, 3.6)
		arc.mesh = aq
		arc.rotation_degrees = Vector3(-90.0, float(i) * 180.0, 0.0)
		arc.position.y = 0.05
		var c_mat := ShaderMaterial.new()
		c_mat.shader = _shader_crescent
		c_mat.set_shader_parameter("core_color", pal["core"])
		c_mat.set_shader_parameter("mid_color", pal["mid"])
		c_mat.set_shader_parameter("edge_color", pal["edge"])
		c_mat.set_shader_parameter("intensity", 2.2)
		c_mat.set_shader_parameter("alpha_mult", 0.9)
		arc.material_override = c_mat
		ring_node.add_child(arc)

	spawn_burst_particles(tree_root, origin + Vector3(0, 0.9, 0), col, 16, 4.2, 0.12)
	ring_node.scale = Vector3(0.35, 1.0, 0.35)
	var tween = ring_node.create_tween().set_parallel(true)
	tween.tween_property(ring_node, "scale", Vector3(1.04, 1.0, 1.04), 0.42).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring_node, "rotation_degrees:y", 260.0, 0.42)
	tween.tween_method(func(a: float): wave_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.42)
	tween.chain().tween_callback(func(): ring_node.queue_free())

# Chiêu 1: Phách Sơn Côn (Bậc I: 2.8m · Bậc II: 3.2m + sóng chấn phụ · Bậc III: 3.6m + song chấn hoàng kim)
static func spawn_ground_slam(tree_root: Node, origin: Vector3, forward: Vector3, damage: int = 78, evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	var lv: int = clampi(evo_lvl, 0, 2)
	var eff_radius: float = 2.8 + float(lv) * 0.4
	var stun_dur: float = 1.1 + float(lv) * 0.25
	var col: Color = get_evolved_color(Color(1.0, 0.65, 0.15), lv)
	var hit_pos = origin + forward * 2.4
	var pivot = Node3D.new()
	tree_root.add_child(pivot)
	pivot.global_position = origin + Vector3(0, 1.1, 0)
	pivot.rotation.y = atan2(forward.x, forward.z)
	pivot.rotation_degrees.x = -25.0

	var _m_tc := _get_vfx_weapon_scene(PATH_THAN_CON)
	if _m_tc:
		var con_inst = _m_tc.instantiate()
		var sc: float = 2.6 + float(lv) * 0.35
		con_inst.scale = Vector3(sc, sc * 1.15, sc)
		con_inst.position = Vector3(0, 1.25, 0)
		pivot.add_child(con_inst)

	var gs_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	var tw = pivot.create_tween()
	tw.tween_property(pivot, "rotation_degrees:x", 85.0, 0.18).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		spawn_explosion(tree_root, hit_pos, col, eff_radius)
		if lv >= 1:
			spawn_explosion(tree_root, hit_pos + forward * 1.3, col, eff_radius * 0.72, false)
		var cur_gs: Node3D = (gs_caster_ref.get_ref() as Node3D) if gs_caster_ref else null
		for m in _get_targets_for_caster(tree_root, cur_gs):
			if is_instance_valid(m) and m is Node3D and m != cur_gs and m.get("current_state") != 6 and m.global_position.distance_to(hit_pos) <= eff_radius:
				if _deal_damage_and_text(tree_root, m, damage, m.global_position + Vector3(0, 1.2, 0), is_crit, cur_gs, 1.0) and m.has_method("apply_stun"):
					m.call("apply_stun", stun_dur, _vfx_lt("CC_STUN"))
	)
	tw.tween_interval(0.28)
	tw.chain().tween_callback(func(): pivot.queue_free())

# Chiêu 2: Kim Cang Thần Thể (Chuông Vàng 3D Kim Chung Tráo Trong Suốt Úp Quanh Người! Bậc I/II/III)
static func spawn_golden_body_buff(tree_root: Node, player_node: Node3D, damage: int = 50, duration: float = 6.0, evo_lvl: int = 0, is_crit: bool = false):
	if not is_instance_valid(player_node): return
	_ensure_shaders()
	var lv: int = clampi(evo_lvl, 0, 2)
	var col: Color = get_evolved_color(Color(1.0, 0.84, 0.20), lv)
	var eff_rad: float = 2.4 + float(lv) * 0.4
	spawn_burst_particles(tree_root, player_node.global_position + Vector3(0, 0.6, 0), col, 20 + lv * 4, 5.2, 0.14)
	spawn_dust_ring(tree_root, player_node.global_position, eff_rad * 0.85, Color(0.95, 0.80, 0.35, 0.55), 5)
	if lv >= 1 and damage > 0:
		var pulse_dmg: int = maxi(15, int(round(float(damage) * (0.55 if lv == 1 else 0.75))))
		for m in _get_targets_for_caster(tree_root, player_node):
			if is_instance_valid(m) and m is Node3D and m != player_node and m.get("current_state") != 6 and m.global_position.distance_to(player_node.global_position) <= eff_rad:
				if m.has_method("take_damage"):
					_deal_damage_and_text(tree_root, m, pulse_dmg, m.global_position + Vector3(0, 1.2, 0), is_crit, player_node, 0.6)

	# Xóa aura cũ nếu có để tránh chồng lấn
	var old_aura := player_node.get_node_or_null("ActiveBuffAuraDome3D")
	if is_instance_valid(old_aura):
		old_aura.queue_free()

	var bell_aura := VFXArea3D.new()
	bell_aura.name = "ActiveBuffAuraDome3D"
	bell_aura.duration = duration
	bell_aura.tick_interval = 0.5

	var bell_mat := ShaderMaterial.new()
	bell_mat.shader = _shader_golden_bell
	bell_mat.set_shader_parameter("noise_tex", _ensure_noise_texture())
	bell_mat.set_shader_parameter("core_color", Color(1.0, 0.97, 0.76, 1.0))
	bell_mat.set_shader_parameter("mid_color", Color(0.96, 0.72, 0.16, 1.0))
	bell_mat.set_shader_parameter("edge_color", Color(0.62, 0.34, 0.05, 1.0))
	bell_mat.set_shader_parameter("intensity", 1.85 + float(lv) * 0.18)
	bell_mat.set_shader_parameter("alpha_mult", 0.0)

	var bell_holder := Node3D.new()
	bell_aura.add_child(bell_holder)

	# Chuông Kim Cang 3D điêu khắc 8 múi đài sen & quai rồng Bồ Lao (1 draw call siêu nhẹ!)
	var bell_body := MeshInstance3D.new()
	bell_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sculpted_bell := _load_vfx_prop_mesh("vfx_golden_bell")
	if sculpted_bell != null:
		bell_body.mesh = sculpted_bell
		bell_body.scale = Vector3(1.48, 1.38, 1.48)
	else:
		bell_body.mesh = _get_temple_bell_mesh()
	bell_body.material_override = bell_mat
	bell_holder.add_child(bell_body)

	var rim_mat := create_glow_mat(Color(1.0, 0.88, 0.28), 2.1)

	var rune_disk := create_rune_disk(eff_rad * 0.72, col, 1.65)
	rune_disk.position = Vector3(0.0, 0.06, 0.0)
	bell_aura.add_child(rune_disk)
	bell_aura.rot_node = rune_disk
	bell_aura.rot_speed = 1.25

	var light: OmniLight3D = _try_acquire_vfx_light(bell_aura, col, 1.9, eff_rad * 2.2, Vector3(0.0, 1.2, 0.0))

	player_node.add_child(bell_aura)
	bell_aura.position = Vector3.ZERO

	bell_holder.scale = Vector3(0.45, 0.45, 0.45)
	var tw := bell_aura.create_tween()
	tw.set_parallel(true)
	tw.tween_property(bell_holder, "scale", Vector3.ONE, 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_method(func(a: float): bell_mat.set_shader_parameter("alpha_mult", a), 0.0, 0.88, 0.24)
	var hold_t: float = maxf(0.2, duration - 0.60)
	tw.chain().tween_interval(hold_t)
	tw.chain().set_parallel(true)
	tw.tween_method(func(a: float): bell_mat.set_shader_parameter("alpha_mult", a), 0.88, 0.0, 0.35)
	tw.tween_method(func(a: float): rim_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.35)
	if is_instance_valid(light):
		tw.tween_property(light, "light_energy", 0.0, 0.35)
	if is_instance_valid(rune_disk) and rune_disk.material_override is ShaderMaterial:
		var rmat := rune_disk.material_override as ShaderMaterial
		tw.tween_method(func(a: float): rmat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.35)

	if lv > 0:
		_attach_orbit_orbs(bell_aura, 3 if lv == 1 else 5, 1.80, col, 2.2)

	var tick_d: int = maxi(12, int(round(float(damage) * 0.16))) if lv >= 2 else 0
	if tick_d > 0 and tree_root:
		var bell_p_ref: WeakRef = weakref(player_node) if is_instance_valid(player_node) else null
		bell_aura.on_tick = func():
			var pn: Node3D = (bell_p_ref.get_ref() as Node3D) if bell_p_ref else null
			if not is_instance_valid(pn): return
			for m in _get_targets_for_caster(tree_root, pn):
				if is_instance_valid(m) and m is Node3D and m != pn and m.get("current_state") != 6 and m.global_position.distance_to(pn.global_position) <= eff_rad:
					if m.has_method("take_damage"):
						_deal_damage_and_text(tree_root, m, tick_d, m.global_position + Vector3(0, 1.1, 0), is_crit, pn, 0.16)

# Chiêu 3: Man Hoang Xung Kích (Lướt tông húc tới trước 5.5m + hào quang vàng cam + ĐẨY LÙI kẻ địch 3.5m!)
static func spawn_savage_dash(tree_root: Node, origin: Vector3, forward: Vector3, damage: int = 95, evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	_ensure_shaders()
	var lv: int = clampi(evo_lvl, 0, 2)
	var col: Color = get_evolved_color(Color(1.0, 0.42, 0.12), lv)
	var eff_radius: float = 2.6 + float(lv) * 0.35
	var dash_dist: float = 5.5
	var flat_f: Vector3 = Vector3(forward.x, 0.0, forward.z)
	flat_f = flat_f.normalized() if flat_f.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)

	# Vòng hào quang khí thế lao tới bọc quanh người lướt
	var dash_fx := VFXArea3D.new()
	dash_fx.duration = 0.42
	dash_fx.tick_interval = 99.0
	tree_root.add_child(dash_fx)
	dash_fx.global_position = origin + Vector3(0.0, 1.0, 0.0)
	dash_fx.rotation.y = atan2(flat_f.x, flat_f.z)

	var aura_cone := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.6 + float(lv) * 0.4, 2.2)
	aura_cone.mesh = q
	aura_cone.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	var c_mat := ShaderMaterial.new()
	c_mat.shader = _shader_crescent
	c_mat.set_shader_parameter("core_color", Color(1.0, 0.96, 0.72, 1.0))
	c_mat.set_shader_parameter("mid_color", col)
	c_mat.set_shader_parameter("edge_color", Color(0.95, 0.25, 0.05, 1.0))
	c_mat.set_shader_parameter("intensity", 2.55)
	c_mat.set_shader_parameter("alpha_mult", 1.0)
	aura_cone.material_override = c_mat
	dash_fx.add_child(aura_cone)

	var trail := _create_gpu_trail_particles(col, 24, 0.38, Vector3(0, 0, -1), 22.0, 2.5, 5.5, 0.26, 0.35)
	dash_fx.add_child(trail)

	var hit_ids: Dictionary = {}
	var dash_dur: float = 0.28
	var sd_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	dash_fx.on_frame = func(el: float, _dt: float):
		var t: float = clampf(el / dash_dur, 0.0, 1.0)
		dash_fx.global_position = origin + Vector3(0.0, 1.0, 0.0) + flat_f * (dash_dist * t)
		c_mat.set_shader_parameter("alpha_mult", 1.0 - t * 0.85)
		var cur_sd: Node3D = (sd_caster_ref.get_ref() as Node3D) if sd_caster_ref else null
		for m in _get_targets_for_caster(tree_root, cur_sd):
			if not is_instance_valid(m) or not (m is Node3D) or m == cur_sd or m.get("current_state") == 6:
				continue
			var mid: int = m.get_instance_id()
			if hit_ids.has(mid):
				continue
			var m_node: Node3D = m as Node3D
			var dxz: float = Vector2(m_node.global_position.x - dash_fx.global_position.x, m_node.global_position.z - dash_fx.global_position.z).length()
			if dxz <= eff_radius:
				hit_ids[mid] = true
				if _deal_damage_and_text(tree_root, m, damage, m_node.global_position + Vector3(0, 1.2, 0), is_crit, cur_sd, 1.0):
					# Đẩy lùi kẻ địch 3.5m theo hướng húc (đồng bộ 2 chiều cả PvE & PvP Online!)
					if m.has_method("apply_knockback"):
						m.call("apply_knockback", flat_f, 3.5)
					elif m_node is CharacterBody3D:
						(m_node as CharacterBody3D).move_and_collide(flat_f * 3.5)
					else:
						m_node.global_position += flat_f * 3.5
					if lv >= 2 and m.has_method("apply_stun"):
						m.call("apply_stun", 1.0, "Choáng!")
					spawn_explosion(tree_root, m_node.global_position + Vector3(0, 0.7, 0), col, 1.8)
		if t >= 1.0:
			spawn_explosion(tree_root, origin + flat_f * dash_dist + Vector3(0, 0.5, 0), col, eff_radius)
			_shake_camera(tree_root, 0.22, 0.18)
			dash_fx.is_active = false
			dash_fx.queue_free()

# Chiêu 4: Định Hải Thần Châm (Bậc I: 4.0m · Bậc II: 4.5m + pháp trận & choáng 1.4s · Bậc III: 5.0m + song chấn & choáng 1.8s)
static func spawn_colossal_staff(tree_root: Node, target_pos: Vector3, damage: int = 310, evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	var lv: int = clampi(evo_lvl, 0, 2)
	var eff_radius: float = 4.0 + float(lv) * 0.5
	var col: Color = get_evolved_color(Color(1.0, 0.75, 0.15), lv)
	var staff_node = Node3D.new()

	var rune := create_rune_disk(eff_radius, col, 2.0 + float(lv) * 0.25)
	rune.position.y = 0.06
	staff_node.add_child(rune)

	var staff_holder = Node3D.new()
	staff_holder.position = Vector3(0, 11.5, 0)
	staff_node.add_child(staff_holder)

	var _m_tc := _get_vfx_weapon_scene(PATH_THAN_CON)
	if _m_tc:
		var giant_con = _m_tc.instantiate()
		var w_sc: float = 7.5 + float(lv) * 0.9
		var h_sc: float = 9.0 + float(lv) * 1.0
		giant_con.scale = Vector3(w_sc, h_sc, w_sc)
		giant_con.position = Vector3(0, 4.2 + float(lv) * 0.35, 0)
		staff_holder.add_child(giant_con)

	tree_root.add_child(staff_node)
	staff_node.global_position = target_pos

	var r_mat := rune.material_override as ShaderMaterial
	var cs_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	var tween = staff_holder.create_tween()
	tween.tween_property(staff_holder, "position:y", 0.0, 0.32).set_ease(Tween.EASE_IN)
	tween.tween_callback(func():
		spawn_explosion(tree_root, target_pos, col, eff_radius, false)
		spawn_ground_scorch(tree_root, target_pos, eff_radius, col, 3.0)
		spawn_debris_chunks(tree_root, target_pos, 12, Color(0.36, 0.30, 0.24), 9.0, false)
		spawn_dust_ring(tree_root, target_pos, eff_radius * 1.1, Color(0.32, 0.27, 0.22, 0.78), 8)
		trigger_hitstop(tree_root, 0.045, 0.18)
		_shake_camera(tree_root, 0.35, 0.28)
		_play_sfx(tree_root, "sfx_thunder_strike", -2.5)
		if lv >= 2:
			spawn_explosion(tree_root, target_pos + Vector3(0, 0.3, 0), Color(1.0, 0.96, 0.65), eff_radius * 0.72, false)
		var cur_cs: Node3D = (cs_caster_ref.get_ref() as Node3D) if cs_caster_ref else null
		for m in _get_targets_for_caster(tree_root, cur_cs):
			if is_instance_valid(m) and m is Node3D and m != cur_cs and m.get("current_state") != 6 and m.global_position.distance_to(target_pos) <= eff_radius:
				if _deal_damage_and_text(tree_root, m, damage, m.global_position + Vector3(0, 1.5, 0), is_crit, cur_cs, 1.0) and lv >= 1 and m.has_method("apply_stun"):
					m.call("apply_stun", 1.4 if lv == 1 else 1.8, _vfx_lt("CC_SUPPRESS"))
	)
	tween.tween_interval(1.75)
	if r_mat:
		tween.tween_method(func(a: float): r_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.6)
	tween.chain().tween_callback(func(): staff_node.queue_free())

# ==============================================================================
# 4. HỆ LUYỆN ĐAN (ALCHEMY) - Tam Muội Chân Hỏa & Linh Sen
# ==============================================================================

# Đánh thường: Hỏa Tinh
static func spawn_fire_spark(tree_root: Node, start_pos: Vector3, forward: Vector3, caster: Node3D = null, damage: int = 35, target: Node3D = null, is_crit: bool = false):
	spawn_magic_bullet(tree_root, start_pos, forward, Color(1.0, 0.5, 0.1), caster, damage, target, is_crit)

# Chiêu 1: Tam Muội Chân Hỏa (Bậc I: 1 cầu · Bậc II: 2 cầu · Bậc III: 3 cầu chân hỏa, tầm 9.0m gọn trong mobile)
static func spawn_fire_orb(tree_root: Node, start_pos: Vector3, forward: Vector3, caster: Node3D = null, damage: int = 80, target: Node3D = null, evo_lvl: int = 0, is_crit: bool = false, def_share: float = 1.0):
	if not tree_root: return
	var lv: int = clampi(evo_lvl, 0, 2)
	var col: Color = get_evolved_color(Color(1.0, 0.35, 0.08), lv)
	if lv > 0:
		var angles: Array = [-8.0, 8.0] if lv == 1 else [-13.0, 0.0, 13.0]
		var per_dmg: int = maxi(12, int(round(float(damage) * (0.52 if lv == 1 else 0.35)))) if damage > 0 else 0
		var sub_share: float = 1.0 / float(angles.size())
		for a in angles:
			var f_dir: Vector3 = forward.rotated(Vector3.UP, deg_to_rad(a)).normalized()
			spawn_fire_orb(tree_root, start_pos, f_dir, caster, per_dmg, target, 0, is_crit, sub_share)
		return

	var proj = Projectile3D.new()
	proj.velocity = forward.normalized() * 13.5
	proj.max_dist = 9.0
	proj.damage = damage
	proj.caster = caster
	proj.homing_target = target
	proj.homing_turn_rate = 11.0

	var ball = MeshInstance3D.new()
	var sph = SphereMesh.new()
	sph.radius = 0.36
	sph.height = 0.72
	ball.mesh = sph
	ball.material_override = create_glow_mat(col, 1.9)
	proj.add_child(ball)

	var trail := _create_gpu_trail_particles(col, 16, 0.28, -forward, 25.0, 1.0, 2.0, 0.22)
	proj.add_child(trail)

	var col_shape = CollisionShape3D.new()
	var sph_col = SphereShape3D.new()
	sph_col.radius = 0.55
	col_shape.shape = sph_col
	proj.add_child(col_shape)

	var fo_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	proj.on_hit_callback = func(hit_pos: Vector3, hit_target: Node3D):
		var cur_fo: Node = fo_caster_ref.get_ref() as Node if fo_caster_ref else null
		if _deal_damage_and_text(tree_root, hit_target, damage, hit_pos + Vector3(0, 1.2, 0), is_crit, cur_fo, def_share) and hit_target.has_method("apply_burn"):
			hit_target.call("apply_burn", 3.0, maxi(8, int(float(damage) * 0.15)))
		spawn_explosion(tree_root, hit_pos, col, 2.15)

	tree_root.add_child(proj)
	proj.global_position = start_pos + Vector3(0, 1.0, 0)

# Chiêu 2: Liệt Hỏa Báo Đỉnh (Bậc I: 3.0m · Bậc II: 3.4m + 3 vòng phù văn · Bậc III: 3.8m + 4 vòng & nổ phụ)
static func spawn_exploding_cauldron(tree_root: Node, target_pos: Vector3, damage: int = 110, evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	var lv: int = clampi(evo_lvl, 0, 2)
	var eff_radius: float = 3.0 + float(lv) * 0.4
	var burn_dur: float = 3.0 + float(lv) * 0.6
	var col: Color = get_evolved_color(Color(1.0, 0.35, 0.08), lv)

	var root := Node3D.new()
	tree_root.add_child(root)
	root.global_position = target_pos

	var g_rune := create_rune_disk(eff_radius, col, 1.85 + float(lv) * 0.25)
	g_rune.position.y = 0.07
	root.add_child(g_rune)

	var orb_pivot := Node3D.new()
	orb_pivot.position = Vector3(0, 6.2, 0)
	root.add_child(orb_pivot)

	# Đỉnh Đồng Luyện Đan 3 Chân chạm khắc cổ điển (thay thế khối cầu SphereMesh thô!)
	var cauldron_mi := MeshInstance3D.new()
	cauldron_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cauldron_mesh := _load_vfx_prop_mesh("vfx_bronze_cauldron")
	if cauldron_mesh != null:
		cauldron_mi.mesh = cauldron_mesh
		var c_sc: float = 1.28 + float(lv) * 0.18
		cauldron_mi.scale = Vector3.ONE * c_sc
		cauldron_mi.position.y = -0.85 * c_sc
	else:
		var sph := SphereMesh.new()
		sph.radius = 0.90 + float(lv) * 0.12
		sph.height = sph.radius * 2.0
		cauldron_mi.mesh = sph
		cauldron_mi.material_override = create_glow_mat(col, 2.3)
	orb_pivot.add_child(cauldron_mi)

	# Vòng phù văn hỏa diễm xoay quanh Đỉnh Đồng
	var aura_ring := create_rune_disk(1.55 + float(lv) * 0.22, Color(1.0, 0.72, 0.18), 2.0)
	aura_ring.position.y = 0.10
	orb_pivot.add_child(aura_ring)

	var ec_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	var tween = root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(orb_pivot, "position:y", 0.95, 0.34).set_ease(Tween.EASE_IN)
	tween.tween_property(orb_pivot, "rotation_degrees:y", 270.0, 0.34)
	tween.chain().tween_callback(func():
		orb_pivot.visible = false
		spawn_explosion(tree_root, target_pos, col, eff_radius)
		spawn_ground_scorch(tree_root, target_pos, eff_radius * 0.92, col, 2.4)
		if lv >= 2:
			spawn_explosion(tree_root, target_pos + Vector3(0, 0.35, 0), Color(1.0, 0.88, 0.32), eff_radius * 0.72)
		var cur_ec: Node3D = (ec_caster_ref.get_ref() as Node3D) if ec_caster_ref else null
		for m in _get_targets_for_caster(tree_root, cur_ec):
			if is_instance_valid(m) and m is Node3D and m != cur_ec and m.get("current_state") != 6 and m.global_position.distance_to(target_pos) <= eff_radius:
				if _deal_damage_and_text(tree_root, m, damage, m.global_position + Vector3(0, 1.3, 0), is_crit, cur_ec, 1.0) and m.has_method("apply_burn"):
					m.call("apply_burn", burn_dur, maxi(10, int(float(damage) * (0.15 + float(lv) * 0.04))))
	)
	var r_mat := g_rune.material_override as ShaderMaterial
	if r_mat:
		tween.chain().tween_method(func(a: float): r_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 1.45)
	tween.chain().tween_callback(func(): root.queue_free())

# Chiêu 3: Cuồng Bạo Đan Ấn (Bậc I: 2.8m · Bậc II: 3.2m + 3 đan châu · Bậc III: 3.6m + 5 đan châu hoàng kim)
static func spawn_alchemy_buff(tree_root: Node, player_node: Node3D, duration: float = 7.0, evo_lvl: int = 0, tick_dmg: int = 0, is_crit: bool = false):
	if not is_instance_valid(player_node): return
	var lv: int = clampi(evo_lvl, 0, 2)
	var col: Color = get_evolved_color(Color(0.25, 0.95, 0.52), lv)
	var eff_rad: float = 2.8 + float(lv) * 0.4
	var eff_tick: int = maxi(0, tick_dmg)
	var aura := spawn_buff_aura_dome(tree_root, player_node, col, duration, 1.36 + float(lv) * 0.08, eff_tick, eff_rad, true, is_crit, 0.10)
	if aura and lv > 0:
		_attach_orbit_orbs(aura, 3 if lv == 1 else 5, 1.75, col, 2.4)

# Chiêu 4: Dược Hương Vạn Linh (Bậc I: 4.0m · 12 cánh | Bậc II: 4.5m · 16 cánh | Bậc III: 5.0m · 24 cánh 3 tầng)
static func spawn_medicine_lotus(tree_root: Node, center_pos: Vector3, damage: int = 260, evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	var lv: int = clampi(evo_lvl, 0, 2)
	var eff_radius: float = 4.0 + float(lv) * 0.5
	var col: Color = get_evolved_color(Color(0.20, 0.96, 0.58), lv)

	var lotus_root := Node3D.new()
	tree_root.add_child(lotus_root)
	lotus_root.global_position = center_pos

	var rune := create_rune_disk(eff_radius, col, 1.95 + float(lv) * 0.25)
	rune.position.y = 0.07
	lotus_root.add_child(rune)

	# Hoa Sen 3D điêu khắc 3 tầng 22 cánh uốn cong & đài nhụy hạt sen vàng (giảm từ 25 draw call -> 1 draw call siêu mượt!)
	var lotus_mesh := _load_vfx_prop_mesh("vfx_sacred_lotus")
	var lotus_mi := MeshInstance3D.new()
	lotus_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l_mat_fade: StandardMaterial3D = null
	if lotus_mesh != null:
		lotus_mi.mesh = lotus_mesh
		var orig_m := lotus_mesh.surface_get_material(0)
		if orig_m is StandardMaterial3D:
			l_mat_fade = (orig_m as StandardMaterial3D).duplicate() as StandardMaterial3D
			l_mat_fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			l_mat_fade.emission_enabled = true
			l_mat_fade.emission = col
			l_mat_fade.emission_energy_multiplier = 0.45 + float(lv) * 0.18
			lotus_mi.material_override = l_mat_fade
		var target_sc: float = 1.65 + float(lv) * 0.28
		lotus_mi.position.y = 0.08
		lotus_mi.scale = Vector3(target_sc * 0.22, target_sc * 0.12, target_sc * 0.22)
		lotus_root.add_child(lotus_mi)
		spawn_explosion(tree_root, center_pos, col, eff_radius)
		for m in _get_targets_for_caster(tree_root, caster):
			if is_instance_valid(m) and m is Node3D and m != caster and m.get("current_state") != 6 and m.global_position.distance_to(center_pos) <= eff_radius:
				if m.has_method("take_damage"):
					_deal_damage_and_text(tree_root, m, damage, m.global_position + Vector3(0, 1.3, 0), is_crit, caster, 1.0)
		var lr_mat := rune.material_override as ShaderMaterial
		var l_tw := lotus_root.create_tween()
		l_tw.set_parallel(true)
		l_tw.tween_property(lotus_mi, "scale", Vector3(target_sc, target_sc * 1.15, target_sc), 0.48).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		l_tw.tween_property(lotus_root, "rotation_degrees:y", 145.0, 3.6)
		l_tw.chain().set_parallel(true)
		if l_mat_fade:
			l_tw.tween_method(func(a: float): l_mat_fade.albedo_color.a = a, 1.0, 0.0, 1.25)
		l_tw.tween_property(lotus_mi, "scale:y", 0.05, 1.25)
		if lr_mat:
			l_tw.tween_method(func(a: float): lr_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 1.25)
		l_tw.chain().tween_callback(func(): lotus_root.queue_free())
		return

	var stamen := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.65 + float(lv) * 0.1
	sph.height = 1.0 + float(lv) * 0.12
	stamen.mesh = sph
	var s_mat := create_glow_mat(Color(1.0, 0.90, 0.30), 2.4)
	stamen.material_override = s_mat
	stamen.position.y = 0.52
	lotus_root.add_child(stamen)

	var petal_mat := create_glow_mat(col, 2.0 + float(lv) * 0.2)
	var petals: Array[Node3D] = []
	var tier_count: int = 2 if lv < 2 else 3
	var petals_per_tier: int = 6 if lv == 0 else 8
	for tier in range(tier_count):
		var dist := 0.95 + float(tier) * 0.62
		var p_h := 1.75 + float(tier) * 0.55
		var p_w := 0.76 + float(tier) * 0.22
		for i in range(petals_per_tier):
			var ang := (float(i) / float(petals_per_tier)) * TAU + (0.39 * float(tier))
			var pivot := Node3D.new()
			pivot.position = Vector3(cos(ang) * dist, 0.15, sin(ang) * dist)
			pivot.rotation.y = -ang + PI * 0.5
			pivot.rotation_degrees.x = -12.0
			var pm := MeshInstance3D.new()
			var prism := PrismMesh.new()
			prism.size = Vector3(p_w, p_h, 0.16)
			pm.mesh = prism
			pm.position.y = p_h * 0.45
			pm.material_override = petal_mat
			pivot.add_child(pm)
			lotus_root.add_child(pivot)
			petals.append(pivot)

	spawn_explosion(tree_root, center_pos, col, eff_radius)

	for m in _get_targets_for_caster(tree_root, caster):
		if is_instance_valid(m) and m is Node3D and m != caster and m.get("current_state") != 6 and m.global_position.distance_to(center_pos) <= eff_radius:
			if m.has_method("take_damage"):
				_deal_damage_and_text(tree_root, m, damage, m.global_position + Vector3(0, 1.3, 0), is_crit, caster, 1.0)

	var r_mat := rune.material_override as ShaderMaterial
	var tween = lotus_root.create_tween()
	tween.set_parallel(true)
	for idx in range(petals.size()):
		var tier_idx: int = int(floor(float(idx) / float(petals_per_tier)))
		var target_tilt := 34.0 + float(tier_idx) * 24.0
		tween.tween_property(petals[idx], "rotation_degrees:x", target_tilt, 0.52).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(lotus_root, "rotation_degrees:y", 145.0, 3.6)
	tween.chain().set_parallel(true)
	tween.tween_method(func(a: float): petal_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 1.35)
	tween.tween_method(func(a: float): s_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 1.35)
	if r_mat:
		tween.tween_method(func(a: float): r_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 1.35)
	tween.chain().tween_callback(func(): lotus_root.queue_free())

# ==============================================================================
# 5. HỆ LUYỆN KHÍ (BLACKSMITH) - Phi Chùy & Vạn Binh Triều Tông
# ==============================================================================

# Đánh thường: Chùy Kích
static func spawn_hammer_strike(tree_root: Node, origin: Vector3, forward: Vector3):
	spawn_sword_slash(tree_root, origin, forward, Color(1.0, 0.75, 0.25), 2.2)

# Chiêu 1: Phi Chùy Trấn Kích (Bậc I: 1 chùy · Bậc II: 2 song chùy · Bậc III: 3 tam chùy, tầm 9.0m gọn trong mobile)
static func spawn_flying_hammer(tree_root: Node, start_pos: Vector3, forward: Vector3, caster: Node3D = null, damage: int = 75, target: Node3D = null, max_d: float = 9.0, spd: float = 13.5, evo_lvl: int = 0, is_crit: bool = false, def_share: float = 1.0):
	if not tree_root: return
	var lv: int = clampi(evo_lvl, 0, 2)
	var col: Color = get_evolved_color(Color(1.0, 0.75, 0.25), lv)
	if lv > 0:
		var angles: Array = [-9.0, 9.0] if lv == 1 else [-14.0, 0.0, 14.0]
		var per_dmg: int = maxi(12, int(round(float(damage) * (0.52 if lv == 1 else 0.35)))) if damage > 0 else 0
		var sub_share: float = 1.0 / float(angles.size())
		for a in angles:
			var h_dir: Vector3 = forward.rotated(Vector3.UP, deg_to_rad(a)).normalized()
			spawn_flying_hammer(tree_root, start_pos, h_dir, caster, per_dmg, target, max_d, spd + float(lv) * 0.8, 0, is_crit, sub_share)
		return

	var proj = Projectile3D.new()
	var dir_norm: Vector3 = forward.normalized() if forward.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	proj.velocity = dir_norm * spd
	proj.max_dist = max_d
	proj.damage = damage
	proj.caster = caster
	proj.homing_target = target
	proj.homing_turn_rate = 11.0

	var hammer = Node3D.new()
	var _m_tb := _get_vfx_weapon_scene(PATH_THAN_BUA)
	if _m_tb:
		var bua_inst = _m_tb.instantiate()
		bua_inst.scale = Vector3(1.65, 1.65, 1.65)
		bua_inst.rotation_degrees = Vector3(0, 90, 0)
		hammer.add_child(bua_inst)
	proj.add_child(hammer)

	var col_shape = CollisionShape3D.new()
	var b_col = BoxShape3D.new()
	b_col.size = Vector3(0.95, 0.95, 0.95)
	col_shape.shape = b_col
	proj.add_child(col_shape)

	proj.spin_node = hammer
	proj.spin_speed = 14.0
	proj.spin_axis = Vector3(1, 0, 0)

	var fh_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	proj.on_hit_callback = func(hit_pos: Vector3, hit_target: Node3D):
		var cur_caster: Node3D = (fh_caster_ref.get_ref() as Node3D) if fh_caster_ref else null
		if damage > 0:
			if is_instance_valid(hit_target) and hit_target.has_method("take_damage"):
				_deal_damage_and_text(tree_root, hit_target, damage, hit_pos + Vector3(0, 1.2, 0), is_crit, cur_caster, def_share)
			else:
				for m in _get_targets_for_caster(tree_root, cur_caster):
					if is_instance_valid(m) and m is Node3D and m != cur_caster and m.get("current_state") != 6:
						if m.global_position.distance_to(hit_pos) <= 2.1 and m.has_method("take_damage"):
							_deal_damage_and_text(tree_root, m, damage, m.global_position + Vector3(0, 1.2, 0), is_crit, cur_caster, def_share)
							break
		spawn_explosion(tree_root, hit_pos, col, 2.0)

	tree_root.add_child(proj)
	proj.global_position = start_pos + Vector3(0, 1.0, 0)

# Chiêu 2: Lôi Đình Thần Búa (Bậc I: 3.0m · Bậc II: 3.4m + 1 tia lôi · Bậc III: 3.8m + 2 tia thiên lôi)
static func spawn_lightning_anvil(tree_root: Node, origin: Vector3, forward: Vector3, damage: int = 90, evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	var lv: int = clampi(evo_lvl, 0, 2)
	var eff_radius: float = 3.0 + float(lv) * 0.4
	var stun_dur: float = 1.3 + float(lv) * 0.25
	var col: Color = get_evolved_color(Color(1.0, 0.8, 0.2), lv)
	var hit_pos = origin + forward * 2.8
	var pivot = Node3D.new()
	tree_root.add_child(pivot)
	pivot.global_position = origin + Vector3(0, 1.1, 0)
	pivot.rotation.y = atan2(forward.x, forward.z)
	pivot.rotation_degrees.x = -30.0

	var _m_tb := _get_vfx_weapon_scene(PATH_THAN_BUA)
	if _m_tb:
		var bua_inst = _m_tb.instantiate()
		var sc: float = 3.0 + float(lv) * 0.35
		bua_inst.scale = Vector3(sc, sc, sc)
		bua_inst.rotation_degrees = Vector3(0, 90, 0)
		bua_inst.position = Vector3(0, 1.3, 0)
		pivot.add_child(bua_inst)

	var la_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	var tw = pivot.create_tween()
	tw.tween_property(pivot, "rotation_degrees:x", 85.0, 0.20).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		var cur_la: Node3D = (la_caster_ref.get_ref() as Node3D) if la_caster_ref else null
		spawn_explosion(tree_root, hit_pos, col, eff_radius)
		var main_dmg: int = damage
		var main_share: float = 1.0
		if lv >= 1:
			spawn_lightning_strike(tree_root, hit_pos, 0, col, 0.85, 0)
		if lv >= 2:
			main_dmg = maxi(15, int(round(float(damage) * 0.76))) if damage > 0 else 0
			main_share = 0.75
			var sub_la_dmg: int = maxi(12, int(round(float(damage) * 0.28))) if damage > 0 else 0
			spawn_lightning_strike(tree_root, hit_pos + forward * 1.4, sub_la_dmg, col, 0.80, 0, cur_la, is_crit, 0.25)
		for m in _get_targets_for_caster(tree_root, cur_la):
			if is_instance_valid(m) and m is Node3D and m != cur_la and m.get("current_state") != 6 and m.global_position.distance_to(hit_pos) <= eff_radius:
				if _deal_damage_and_text(tree_root, m, main_dmg, m.global_position + Vector3(0, 1.2, 0), is_crit, cur_la, main_share) and m.has_method("apply_stun"):
					m.call("apply_stun", stun_dur, _vfx_lt("CC_PARALYZE"))
	)
	tw.tween_interval(0.28)
	tw.chain().tween_callback(func(): pivot.queue_free())

# Chiêu 3: Giáp Hộ Thân (Bậc I: 4 phù giáp 2.8m · Bậc II: 6 phù giáp 3.2m · Bậc III: 8 phù giáp hoàng kim 3.6m)
static func spawn_shield_barrier(tree_root: Node, player_node: Node3D, duration: float = 7.0, evo_lvl: int = 0, tick_dmg: int = 0, is_crit: bool = false):
	if not is_instance_valid(player_node): return
	_ensure_shaders()
	var lv: int = clampi(evo_lvl, 0, 2)
	var col: Color = get_evolved_color(Color(0.35, 0.78, 1.0), lv)
	var eff_rad: float = 2.8 + float(lv) * 0.4
	var plate_count: int = 4 + lv * 2
	var eff_tick: int = maxi(0, tick_dmg)
	var aura := spawn_buff_aura_dome(tree_root, player_node, col, duration, 1.40 + float(lv) * 0.08, eff_tick, eff_rad, true, is_crit, 0.10)
	if not aura: return
	var orbit := Node3D.new()
	orbit.position = Vector3(0, 1.05, 0)
	aura.add_child(orbit)
	var sh_mat := ShaderMaterial.new()
	sh_mat.shader = _shader_hex_shield
	sh_mat.set_shader_parameter("core_color", Color(1.0, 0.96, 0.78, 1.0))
	sh_mat.set_shader_parameter("mid_color", get_evolved_color(Color(1.0, 0.78, 0.25, 1.0), lv))
	sh_mat.set_shader_parameter("alpha_mult", 0.95)
	for i in range(plate_count):
		var ang := (float(i) / float(plate_count)) * TAU
		var plate := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.80, 1.05)
		plate.mesh = q
		plate.material_override = sh_mat
		plate.position = Vector3(cos(ang) * 1.65, 0.0, sin(ang) * 1.65)
		plate.rotation.y = -ang + PI * 0.5
		orbit.add_child(plate)
	aura.on_frame = func(_elapsed: float, dt: float):
		if is_instance_valid(orbit):
			orbit.rotate_y((2.4 + float(lv) * 0.4) * dt)

# Chiêu 4: Vạn Binh Triều Tông (Mưa Thần Binh Nhiều Đợt Liên Tiếp: 3 / 4 / 5 đợt, đợt cuối Cự Chùy giáng tâm + hitstop)
static func spawn_thousand_weapons(tree_root: Node, target_pos: Vector3, damage: int = 330, evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	_ensure_shaders()
	var lv: int = clampi(evo_lvl, 0, 2)
	var wave_count: int = 3 + lv
	var weapons_per_wave: int = 4 + lv
	var spread_r: float = 2.6 + float(lv) * 0.45
	var eff_radius: float = spread_r + 1.4
	var col: Color = get_evolved_color(Color(1.0, 0.75, 0.25), lv)

	var ult := Node3D.new()
	_track_vfx_node(ult)
	tree_root.add_child(ult)
	ult.global_position = target_pos

	var rune := create_rune_disk(spread_r + 1.0, col, 2.0 + float(lv) * 0.2)
	rune.position.y = 0.07
	ult.add_child(rune)

	# Chuẩn hóa tổng sát thương đúng 100% qua wave_count đợt chấn động (khắc phục lỗi chùy rơi hụt/chia 30 mảnh bị DEF ăn mòn còn 12%!)
	var total_weight: float = float(wave_count - 1) + 1.35
	var base_wave_dmg: float = float(damage) / maxf(1.0, total_weight)
	var wave_def_share: float = 1.0 / float(wave_count)
	var tw_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null

	var tw := ult.create_tween()
	for w in range(wave_count):
		var wi: int = w
		if w > 0:
			tw.tween_interval(0.45)
		tw.tween_callback(func():
			if not is_instance_valid(tree_root): return
			var is_final: bool = (wi == wave_count - 1)
			for i in range(weapons_per_wave):
				var ang: float = (float(i) / float(weapons_per_wave)) * TAU + randf_range(-0.3, 0.3) + float(wi) * 0.6
				var dist: float = 0.0 if (is_final and i == 0) else randf_range(0.45, spread_r)
				var offset := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
				var drop_start := target_pos + offset + Vector3(0.0, 7.2 + float(i) * 0.22, 0.0)
				# Mưa Thần Binh hiệu ứng 3D (damage = 0); sát thương đợt giáng chuẩn xác lên toàn vùng AoE
				spawn_flying_hammer(tree_root, drop_start, Vector3.DOWN, caster, 0, null, 9.5, 18.5, 0)
			var cur_tw: Node3D = (tw_caster_ref.get_ref() as Node3D) if tw_caster_ref else null
			var w_dmg: int = maxi(15, int(round(base_wave_dmg * (1.35 if is_final else 1.0)))) if damage > 0 else 0
			if w_dmg > 0:
				for m in _get_targets_for_caster(tree_root, cur_tw):
					if is_instance_valid(m) and m is Node3D and m != cur_tw and m.get("current_state") != 6 and (m as Node3D).global_position.distance_to(target_pos) <= eff_radius:
						if m.has_method("take_damage"):
							_deal_damage_and_text(tree_root, m, w_dmg, (m as Node3D).global_position + Vector3(0, 1.35, 0), is_crit, cur_tw, wave_def_share)
			_play_sfx(tree_root, "sfx_phi_chuy", -2.0)
			if is_final:
				spawn_explosion(tree_root, target_pos, col, spread_r + 1.2, false)
				spawn_ground_scorch(tree_root, target_pos, spread_r + 0.8, col, 3.0)
				spawn_debris_chunks(tree_root, target_pos, 12, Color(0.36, 0.30, 0.24), 8.5, false)
				spawn_dust_ring(tree_root, target_pos, spread_r + 1.0, Color(0.32, 0.27, 0.22, 0.78), 7)
				trigger_hitstop(tree_root, 0.045, 0.18)
				_shake_camera(tree_root, 0.35, 0.26)
				_play_sfx(tree_root, "sfx_van_binh", -1.0)
			else:
				_shake_camera(tree_root, 0.18, 0.15)
		)

	tw.tween_interval(0.6)
	var r_mat := rune.material_override as ShaderMaterial
	if r_mat:
		tw.tween_method(func(a: float): r_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.65)
	tw.tween_callback(ult.queue_free)

# ==============================================================================
# 6. HỆ TRẬN PHÁP (FORMATION) - Trận Bàn & Cửu Cung Sát Trận
# ==============================================================================

# Đánh thường: Phù Ấn Bát Quái
static func spawn_formation_sigil(tree_root: Node, start_pos: Vector3, forward: Vector3, caster: Node3D = null, damage: int = 35, target: Node3D = null, is_crit: bool = false):
	spawn_magic_bullet(tree_root, start_pos, forward, Color(0.25, 0.9, 0.8), caster, damage, target, is_crit)

# Chiêu 1: Linh Lực Trận Ấn (Bậc I: 1 trận bàn · Bậc II: 2 song trận · Bậc III: 3 tam tinh trận, tầm 9.0m gọn trong mobile)
static func spawn_formation_disk(tree_root: Node, start_pos: Vector3, forward: Vector3, caster: Node3D = null, damage: int = 75, target: Node3D = null, color_disk: Color = Color(0.2, 0.95, 0.75), evo_lvl: int = 0, is_crit: bool = false, def_share: float = 1.0):
	if not tree_root: return
	var lv: int = clampi(evo_lvl, 0, 2)
	var final_col: Color = get_evolved_color(color_disk, lv)
	if lv > 0:
		var angles: Array = [-8.0, 8.0] if lv == 1 else [-13.0, 0.0, 13.0]
		var per_dmg: int = maxi(12, int(round(float(damage) * (0.52 if lv == 1 else 0.35)))) if damage > 0 else 0
		var sub_share: float = 1.0 / float(angles.size())
		for a in angles:
			var f_dir: Vector3 = forward.rotated(Vector3.UP, deg_to_rad(a)).normalized()
			spawn_formation_disk(tree_root, start_pos, f_dir, caster, per_dmg, target, final_col, 0, is_crit, sub_share)
		return

	var proj = Projectile3D.new()
	proj.velocity = forward.normalized() * 13.5
	proj.max_dist = 9.0
	proj.damage = damage
	proj.caster = caster
	proj.homing_target = target
	proj.homing_turn_rate = 11.0

	var disk := Node3D.new()
	var rune_top := create_rune_disk(0.60, final_col, 2.25)
	disk.add_child(rune_top)
	var rune_cross := create_rune_disk(0.46, Color(1.0, 0.88, 0.35), 2.0)
	rune_cross.rotation_degrees = Vector3(-72.0, 45.0, 0.0)
	disk.add_child(rune_cross)
	proj.add_child(disk)

	var col = CollisionShape3D.new()
	var b_col = CylinderShape3D.new()
	b_col.radius = 0.65
	b_col.height = 0.4
	col.shape = b_col
	proj.add_child(col)

	proj.spin_node = disk
	proj.spin_speed = 15.0
	proj.spin_axis = Vector3(0, 1, 0)

	var fd_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	proj.on_hit_callback = func(hit_pos: Vector3, hit_target: Node3D):
		var cur_fd: Node = fd_caster_ref.get_ref() as Node if fd_caster_ref else null
		_deal_damage_and_text(tree_root, hit_target, damage, hit_pos + Vector3(0, 1.2, 0), is_crit, cur_fd, def_share)
		spawn_explosion(tree_root, hit_pos, final_col, 2.0)

	tree_root.add_child(proj)
	proj.global_position = start_pos + Vector3(0, 1.0, 0)

# Chiêu 2: Định Thân Trận (Bậc I: 2.8m · 6 trụ | Bậc II: 3.2m · 8 trụ | Bậc III: 3.6m · 10 trụ + 3 vòng xích hoàng kim)
static func spawn_binding_cage(tree_root: Node, target_pos: Vector3, damage: int = 65, evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	var lv: int = clampi(evo_lvl, 0, 2)
	var eff_radius: float = 2.8 + float(lv) * 0.4
	var stun_dur: float = 2.2 + float(lv) * 0.4
	var pillar_count: int = 6 + lv * 2
	var col: Color = get_evolved_color(Color(0.20, 0.92, 0.85), lv)

	var cage := VFXArea3D.new()
	cage.duration = stun_dur
	cage.tick_interval = 99.0
	tree_root.add_child(cage)
	cage.global_position = target_pos

	var rune := create_rune_disk(eff_radius, col, 1.95 + float(lv) * 0.2)
	rune.position.y = 0.07
	cage.add_child(rune)

	var pillar_mat := create_glow_mat(col, 2.0 + float(lv) * 0.2)
	var ring_mat := create_glow_mat(Color(1.0, 0.88, 0.34), 2.15)
	var p_rad: float = eff_radius * 0.88
	var jade_pillar_mesh := _load_vfx_prop_mesh("vfx_jade_pillar")
	for i in range(pillar_count):
		var ang := (float(i) / float(pillar_count)) * TAU
		var pil := MeshInstance3D.new()
		pil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if jade_pillar_mesh != null:
			pil.mesh = jade_pillar_mesh
			var sc_p: float = 0.96 + float(lv) * 0.14
			pil.scale = Vector3(sc_p, sc_p * 1.12, sc_p)
			pil.position = Vector3(cos(ang) * p_rad, 0.0, sin(ang) * p_rad)
			pil.rotation.y = -ang
		else:
			var pm := PrismMesh.new()
			pm.size = Vector3(0.26, 2.8 + float(lv) * 0.3, 0.26)
			pil.mesh = pm
			pil.material_override = pillar_mat
			pil.position = Vector3(cos(ang) * p_rad, (2.8 + float(lv) * 0.3) * 0.5, sin(ang) * p_rad)
		cage.add_child(pil)

	var chains: Array[MeshInstance3D] = []
	var chain_cnt: int = 2 if lv == 0 else 3
	for ci in range(chain_cnt):
		var ch := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = p_rad - 0.14
		t.outer_radius = p_rad + 0.06
		ch.mesh = t
		ch.material_override = ring_mat
		ch.position.y = 0.85 + float(ci) * 0.85
		cage.add_child(ch)
		chains.append(ch)

	cage.on_frame = func(_el: float, dt: float):
		if is_instance_valid(rune): rune.rotate_y(1.25 * dt)
		for ci in range(chains.size()):
			if is_instance_valid(chains[ci]):
				chains[ci].rotate_y((2.6 if ci % 2 == 0 else -2.6) * dt)

	spawn_explosion(tree_root, target_pos, col, eff_radius)
	for m in _get_targets_for_caster(tree_root, caster):
		if is_instance_valid(m) and m is Node3D and m != caster and m.get("current_state") != 6 and m.global_position.distance_to(target_pos) <= eff_radius:
			if _deal_damage_and_text(tree_root, m, damage, m.global_position + Vector3(0, 1.2, 0), is_crit, caster, 1.0) and m.has_method("apply_stun"):
				m.call("apply_stun", stun_dur, _vfx_lt("CC_ROOT"))

# Chiêu 3: Tụ Linh Trận (Bậc I: 3.0m · 4 tinh thạch | Bậc II: 3.4m · 6 tinh thạch | Bậc III: 3.8m · 8 tinh thạch hoàng kim)
static func spawn_spirit_gathering(tree_root: Node, player_node: Node3D, duration: float = 5.0, evo_lvl: int = 0, tick_dmg: int = 0, is_crit: bool = false):
	if not is_instance_valid(player_node): return
	var lv: int = clampi(evo_lvl, 0, 2)
	var col: Color = get_evolved_color(Color(0.18, 0.96, 0.82), lv)
	var eff_rad: float = 3.0 + float(lv) * 0.4
	var crys_count: int = 4 + lv * 2
	var eff_tick: int = maxi(0, tick_dmg)
	var aura := spawn_buff_aura_dome(tree_root, player_node, col, duration + float(lv) * 0.6, 1.42 + float(lv) * 0.08, eff_tick, eff_rad, true, is_crit, 0.12)
	if not aura: return

	var crystal_ring := Node3D.new()
	crystal_ring.position = Vector3(0, 0.65, 0)
	aura.add_child(crystal_ring)
	var crystals: Array[MeshInstance3D] = []
	var jade_crys_mesh := _load_vfx_prop_mesh("vfx_jade_pillar")
	for i in range(crys_count):
		var ang := (float(i) / float(crys_count)) * TAU
		var crys := MeshInstance3D.new()
		crys.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if jade_crys_mesh != null:
			crys.mesh = jade_crys_mesh
			crys.scale = Vector3.ONE * (0.42 + float(lv) * 0.06)
		else:
			var pm := PrismMesh.new()
			pm.size = Vector3(0.30, 0.88 + float(lv) * 0.12, 0.30)
			crys.mesh = pm
			var c_col := col if (i % 2 == 0) else Color(1.0, 0.88, 0.38)
			crys.material_override = create_glow_mat(c_col, 2.1)
		crys.position = Vector3(cos(ang) * (eff_rad * 0.68), 0.0, sin(ang) * (eff_rad * 0.68))
		crystal_ring.add_child(crys)
		crystals.append(crys)

	aura.on_frame = func(elapsed_t: float, dt: float):
		if is_instance_valid(crystal_ring):
			crystal_ring.rotate_y((1.65 + float(lv) * 0.35) * dt)
		for i in range(crystals.size()):
			var c := crystals[i]
			if is_instance_valid(c):
				c.position.y = sin(elapsed_t * 3.5 + float(i) * 1.05) * 0.25
				c.rotate_y(2.5 * dt)

# Chiêu 4: Cửu Cung Sát Trận (Giáng Trụ Trận Nhiều Đợt Liên Tiếp: 3 / 4 / 5 đợt bùng nổ trong trận 4.0m–5.0m + đại nổ trung tâm)
static func spawn_nine_pillars(tree_root: Node, center_pos: Vector3, damage: int = 350, evo_lvl: int = 0, caster: Node3D = null, is_crit: bool = false):
	if not tree_root: return
	_ensure_shaders()
	var lv: int = clampi(evo_lvl, 0, 2)
	var eff_radius: float = 4.0 + float(lv) * 0.5
	var wave_count: int = 3 + lv
	var p_count: int = 5 + lv * 2
	var p_height: float = 6.8 + float(lv) * 0.7
	var col: Color = get_evolved_color(Color(0.22, 0.95, 0.85), lv)

	var pillars_node = Node3D.new()
	_track_vfx_node(pillars_node)
	tree_root.add_child(pillars_node)
	pillars_node.global_position = center_pos

	var big_rune := create_rune_disk(eff_radius, col, 2.1 + float(lv) * 0.25)
	big_rune.position.y = 0.08
	pillars_node.add_child(big_rune)

	var pal := _get_palette(col)
	var p_mat := ShaderMaterial.new()
	p_mat.shader = _shader_plasma_beam
	p_mat.set_shader_parameter("core_color", pal["core"])
	p_mat.set_shader_parameter("mid_color", pal["mid"])
	p_mat.set_shader_parameter("edge_color", pal["edge"])
	p_mat.set_shader_parameter("intensity", 2.5)
	p_mat.set_shader_parameter("alpha_mult", 1.0)

	var halos: Array[MeshInstance3D] = []
	var rad: float = eff_radius * 0.88
	var pillar_offsets: Array[Vector3] = []
	for i in range(p_count):
		var angle: float = (float(i) / float(p_count)) * TAU
		var px: float = cos(angle) * rad
		var pz: float = sin(angle) * rad
		pillar_offsets.append(Vector3(px, 0.0, pz))
		_add_bolt_segment(pillars_node, Vector3(px, 0.0, pz), Vector3(px, p_height, pz), 0.26, p_mat)

		var halo := create_rune_disk(0.65, Color(1.0, 0.88, 0.35), 1.9)
		halo.position = Vector3(px, 0.12, pz)
		pillars_node.add_child(halo)
		halos.append(halo)

	var total_weight: float = float(wave_count - 1) + 1.35
	var base_wave_dmg: float = float(damage) / maxf(1.0, total_weight)
	var wave_def_share: float = 1.0 / float(wave_count)
	var np_caster_ref: WeakRef = weakref(caster) if is_instance_valid(caster) else null
	var rot_tw := pillars_node.create_tween()
	rot_tw.tween_property(pillars_node, "rotation_degrees:y", 135.0, float(wave_count) * 0.45 + 0.6)

	var wave_tw := pillars_node.create_tween()
	for w in range(wave_count):
		var wi: int = w
		if w > 0:
			wave_tw.tween_interval(0.45)
		wave_tw.tween_callback(func():
			if not is_instance_valid(tree_root): return
			var is_final: bool = (wi == wave_count - 1)
			var strike_p: Vector3 = center_pos
			if not is_final and pillar_offsets.size() > 0:
				var pick_off: Vector3 = pillar_offsets[wi % pillar_offsets.size()] * 0.45
				strike_p = center_pos + pick_off
			spawn_lightning_strike(tree_root, strike_p, 0, col, (1.22 if is_final else 0.95) + float(lv) * 0.08, 0)
			var cur_np: Node3D = (np_caster_ref.get_ref() as Node3D) if np_caster_ref else null
			var deal_d: int = maxi(15, int(round(base_wave_dmg * (1.35 if is_final else 1.0)))) if damage > 0 else 0
			if deal_d > 0:
				for m in _get_targets_for_caster(tree_root, cur_np):
					if is_instance_valid(m) and m is Node3D and m != cur_np and m.get("current_state") != 6 and (m as Node3D).global_position.distance_to(center_pos) <= eff_radius:
						if m.has_method("take_damage"):
							_deal_damage_and_text(tree_root, m, deal_d, (m as Node3D).global_position + Vector3(0, 1.35, 0), is_crit, cur_np, wave_def_share)
			_play_sfx(tree_root, "sfx_tran_an", -2.0)
			if is_final:
				spawn_explosion(tree_root, center_pos, col, eff_radius, false)
				spawn_ground_scorch(tree_root, center_pos, eff_radius * 0.9, col, 3.0)
				spawn_debris_chunks(tree_root, center_pos, 12, Color(0.34, 0.32, 0.30), 8.8, false)
				spawn_dust_ring(tree_root, center_pos, eff_radius, Color(0.28, 0.30, 0.32, 0.75), 7)
				trigger_hitstop(tree_root, 0.045, 0.18)
				_shake_camera(tree_root, 0.35, 0.28)
			else:
				_shake_camera(tree_root, 0.18, 0.15)
		)

	wave_tw.tween_interval(0.55)
	wave_tw.chain().set_parallel(true)
	wave_tw.tween_method(func(a: float): p_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.95)
	for h in halos:
		if is_instance_valid(h) and h.material_override is ShaderMaterial:
			var h_mat := h.material_override as ShaderMaterial
			wave_tw.tween_method(func(a: float): h_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.95)
	var r_mat := big_rune.material_override as ShaderMaterial
	if r_mat:
		wave_tw.tween_method(func(a: float): r_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.95)
	wave_tw.chain().tween_callback(func(): pillars_node.queue_free())

# ==============================================================================
# 7. HIỆU ỨNG TỤ LINH KHI NGỒI TỌA THIỀN TU LUYỆN (Meditation Tụ Linh Aura 3D)
# ==============================================================================
static func spawn_meditation_aura(player_node: Node3D, is_boosted_zone: bool = false) -> void:
	if not is_instance_valid(player_node):
		return
	stop_meditation_aura(player_node)
	_ensure_shaders()

	# Hoàng Kim khi ngồi trong Tụ Linh Tiên Thành x2, Ngọc Bích-Thanh Lam ở dã ngoại
	var base_col := Color(1.0, 0.84, 0.24) if is_boosted_zone else Color(0.22, 0.96, 0.82)
	var pal := _get_palette(base_col)

	var aura := VFXArea3D.new()
	aura.name = "MeditationTuLinhAura3D"
	aura.duration = 999999.0
	aura.tick_interval = 999999.0

	# 1. Pháp trận Tụ Linh Bát Quái xoay chậm dưới thân người ngồi
	var rune := create_rune_disk(2.45, base_col, 1.65)
	rune.position = Vector3(0, 0.05, 0)
	aura.add_child(rune)
	aura.rot_node = rune
	aura.rot_speed = 0.55

	# 2. Vòng sáng mờ tụ khí vòng ngoài
	var outer_ring := create_range_indicator_ring(2.75, base_col)
	outer_ring.position = Vector3(0, 0.04, 0)
	aura.add_child(outer_ring)

	# 3. Màn sáng linh khí dịu mờ bao quanh thân đang ngồi (nhịp thở nhẹ)
	var dome := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.08
	sph.height = 2.16
	sph.radial_segments = 28
	sph.rings = 16
	dome.mesh = sph
	dome.position = Vector3(0, 0.62, 0)
	var d_mat := ShaderMaterial.new()
	d_mat.shader = _shader_aura_dome
	d_mat.set_shader_parameter("core_color", pal["core"])
	d_mat.set_shader_parameter("mid_color", pal["mid"])
	d_mat.set_shader_parameter("edge_color", pal["edge"])
	d_mat.set_shader_parameter("intensity", 1.25)
	d_mat.set_shader_parameter("alpha_mult", 0.0)
	dome.material_override = d_mat
	aura.add_child(dome)

	# 4. 3 Linh Châu (Spirit Orbs) xoay dịu quanh người tọa thiền
	var orb_ring := Node3D.new()
	orb_ring.position = Vector3(0, 0.65, 0)
	aura.add_child(orb_ring)
	var orb_mat := create_glow_mat(pal["core"], 2.1)
	var orbs: Array[MeshInstance3D] = []
	for i in range(3):
		var ang := (float(i) / 3.0) * TAU
		var orb := MeshInstance3D.new()
		var osph := SphereMesh.new()
		osph.radius = 0.11
		osph.height = 0.22
		orb.mesh = osph
		orb.material_override = orb_mat
		orb.position = Vector3(cos(ang) * 1.28, 0.0, sin(ang) * 1.28)
		orb_ring.add_child(orb)
		orbs.append(orb)

	# 5. Hạt linh khí xoáy hút từ vòng ngoài vào tâm & bay lơ lửng lên trời
	var gpu := GPUParticles3D.new()
	gpu.emitting = true
	gpu.amount = 34
	gpu.lifetime = 1.85
	gpu.position = Vector3(0, 0.18, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_radius = 2.65
	pm.emission_ring_inner_radius = 1.45
	pm.emission_ring_height = 0.25
	pm.emission_ring_axis = Vector3(0, 1, 0)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 20.0
	pm.initial_velocity_min = 0.45
	pm.initial_velocity_max = 1.05
	pm.radial_accel_min = -3.8
	pm.radial_accel_max = -2.0
	pm.tangential_accel_min = 2.0
	pm.tangential_accel_max = 3.2
	pm.gravity = Vector3(0, 1.15, 0)
	pm.scale_min = 0.05
	pm.scale_max = 0.12
	var grad := Gradient.new()
	grad.set_color(0, Color(pal["edge"].r, pal["edge"].g, pal["edge"].b, 0.0))
	grad.add_point(0.25, pal["mid"])
	grad.add_point(0.70, pal["core"])
	grad.set_color(grad.get_point_count() - 1, Color(pal["core"].r, pal["core"].g, pal["core"].b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	gpu.process_material = pm
	var pmesh := PrismMesh.new()
	pmesh.size = Vector3(0.36, 0.80, 0.36)
	var pmat := StandardMaterial3D.new()
	pmat.vertex_color_use_as_albedo = true
	pmat.emission_enabled = true
	pmat.emission = pal["mid"]
	pmat.emission_energy_multiplier = 2.2
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmesh.material = pmat
	gpu.draw_pass_1 = pmesh
	aura.add_child(gpu)

	# 6. Ánh sáng dịu thở theo nhịp tọa thiền (chỉ bật khi chất lượng VFX > 0 để tiết kiệm đèn động trên Mobile!)
	var light: OmniLight3D = null
	if vfx_quality_level > 0:
		light = OmniLight3D.new()
		light.light_color = pal["mid"]
		light.light_energy = 1.5
		light.omni_range = 4.2
		light.position = Vector3(0, 0.85, 0)
		aura.add_child(light)

	player_node.add_child(aura)
	aura.position = Vector3.ZERO
	aura.set_meta("d_mat", d_mat)
	aura.set_meta("r_mat", rune.material_override)
	aura.set_meta("rg_mat", outer_ring.material_override)
	aura.set_meta("orb_mat", orb_mat)
	aura.set_meta("light", light)
	aura.set_meta("gpu", gpu)

	# Mở hiệu ứng mượt mà
	var tw := aura.create_tween()
	tw.tween_method(func(a: float): d_mat.set_shader_parameter("alpha_mult", a), 0.0, 0.52, 0.45)

	aura.on_frame = func(elapsed_t: float, dt: float):
		if is_instance_valid(orb_ring):
			orb_ring.rotate_y(1.15 * dt)
		for i in range(orbs.size()):
			if is_instance_valid(orbs[i]):
				orbs[i].position.y = sin(elapsed_t * 2.4 + float(i) * 2.09) * 0.22
		if elapsed_t > 0.48:
			var breath := 0.5 + 0.5 * sin(elapsed_t * 2.2)
			d_mat.set_shader_parameter("alpha_mult", 0.42 + breath * 0.18)
			if is_instance_valid(light):
				light.light_energy = 1.25 + breath * 0.85

static func stop_meditation_aura(player_node: Node3D) -> void:
	if not is_instance_valid(player_node):
		return
	var aura := player_node.get_node_or_null("MeditationTuLinhAura3D")
	if not is_instance_valid(aura):
		return
	aura.name = "MeditationTuLinhAura3D_Fading"
	if aura is VFXArea3D:
		(aura as VFXArea3D).on_frame = Callable()
	var gpu = aura.get_meta("gpu", null)
	if is_instance_valid(gpu) and gpu is GPUParticles3D:
		(gpu as GPUParticles3D).emitting = false
	var d_mat = aura.get_meta("d_mat", null)
	var r_mat = aura.get_meta("r_mat", null)
	var rg_mat = aura.get_meta("rg_mat", null)
	var orb_mat = aura.get_meta("orb_mat", null)
	var light = aura.get_meta("light", null)
	var tw := aura.create_tween().set_parallel(true)
	if d_mat is ShaderMaterial:
		tw.tween_method(func(a: float): (d_mat as ShaderMaterial).set_shader_parameter("alpha_mult", a), 0.5, 0.0, 0.35)
	if r_mat is ShaderMaterial:
		tw.tween_method(func(a: float): (r_mat as ShaderMaterial).set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.35)
	if rg_mat is ShaderMaterial:
		tw.tween_method(func(a: float): (rg_mat as ShaderMaterial).set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.35)
	if orb_mat is ShaderMaterial:
		tw.tween_method(func(a: float): (orb_mat as ShaderMaterial).set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.35)
	if is_instance_valid(light) and light is OmniLight3D:
		tw.tween_property(light, "light_energy", 0.0, 0.35)
	tw.chain().tween_callback(aura.queue_free)

# ==============================================================================
# HIỆU ỨNG KHINH CÔNG NHẢY / NHẢY ĐÚP TRÊN KHÔNG (JUMP & DOUBLE JUMP QI RING)
# ==============================================================================
static func spawn_jump_ring(parent: Node, pos: Vector3, is_double_jump: bool = false) -> void:
	if not is_instance_valid(parent):
		return
	_ensure_shaders()
	var fx := Node3D.new()
	fx.name = "JumpQiRing3D"
	parent.add_child(fx)
	fx.global_position = pos + Vector3(0.0, 0.08, 0.0)

	var col: Color = Color(0.45, 0.95, 1.0, 0.92) if is_double_jump else Color(0.82, 0.95, 1.0, 0.65)
	var pal := _get_palette(col)

	var ring := MeshInstance3D.new()
	var quad := QuadMesh.new()
	var base_sz: float = 2.1 if is_double_jump else 1.45
	quad.size = Vector2(base_sz, base_sz)
	ring.mesh = quad
	ring.rotation_degrees.x = -90.0
	var mat := ShaderMaterial.new()
	mat.shader = _shader_shockwave
	if _tex_impact_flare != null:
		mat.set_shader_parameter("impact_tex", _tex_impact_flare)
		mat.set_shader_parameter("has_impact_tex", true)
	mat.set_shader_parameter("core_color", Color(1.0, 0.96, 0.72, 1.0) if is_double_jump else pal["core"])
	mat.set_shader_parameter("mid_color", pal["mid"])
	mat.set_shader_parameter("edge_color", pal["edge"])
	mat.set_shader_parameter("intensity", 2.0 if is_double_jump else 1.35)
	mat.set_shader_parameter("alpha_mult", 0.95 if is_double_jump else 0.65)
	ring.material_override = mat
	ring.scale = Vector3(0.35, 0.35, 0.35)
	fx.add_child(ring)

	var dur: float = 0.50 if is_double_jump else 0.34
	var tw := fx.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(1.55, 1.55, 1.55) if is_double_jump else Vector3(1.25, 1.25, 1.25), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(a: float): mat.set_shader_parameter("alpha_mult", a), 0.95 if is_double_jump else 0.65, 0.0, dur)

	if is_double_jump:
		# Vòng khí thứ 2 dâng nhẹ lên trên tạo cảm giác Đạp Hư Không Nhị Đoạn Khiêu
		var inner := MeshInstance3D.new()
		var q2 := QuadMesh.new()
		q2.size = Vector2(1.4, 1.4)
		inner.mesh = q2
		inner.rotation_degrees.x = -90.0
		var mat2 := ShaderMaterial.new()
		mat2.shader = _shader_rune
		var active_rune_tex2 := _get_localized_rune_texture()
		if active_rune_tex2 != null:
			mat2.set_shader_parameter("rune_tex", active_rune_tex2)
			mat2.set_shader_parameter("has_rune_tex", true)
		mat2.set_shader_parameter("core_color", Color(1.0, 0.95, 0.65, 1.0))
		mat2.set_shader_parameter("mid_color", Color(0.35, 0.92, 1.0, 0.9))
		mat2.set_shader_parameter("edge_color", Color(0.15, 0.55, 1.0, 0.8))
		mat2.set_shader_parameter("intensity", 1.75)
		mat2.set_shader_parameter("alpha_mult", 0.85)
		inner.material_override = mat2
		inner.scale = Vector3(0.4, 0.4, 0.4)
		fx.add_child(inner)
		tw.tween_property(inner, "scale", Vector3(1.35, 1.35, 1.35), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(inner, "position:y", -0.25, dur)
		tw.tween_method(func(a: float): mat2.set_shader_parameter("alpha_mult", a), 0.85, 0.0, dur)

	tw.chain().tween_callback(fx.queue_free)

# ==============================================================================
# 8. HỆ THỐNG HIỆU ỨNG KỸ NĂNG QUÁI THÚ 4 NHÓM & TÀ TU MA VÂN (100% Shader mềm, không khối thô)
# ==============================================================================

# Ma Vân Hắc Huyết dưới chân Tà Tu Thượng & Tiên Giới khi Ngự Không Truy Kích
static func create_demonic_cloud_mount(tier_name: String = "Thượng Giới") -> Node3D:
	_ensure_shaders()
	var cloud_root := Node3D.new()
	cloud_root.name = "TaTuDemonicCloud3D"
	var is_immortal := (tier_name == "Tiên Giới")
	var vein_col := Color(1.0, 0.18, 0.38, 1.0) if is_immortal else Color(0.76, 0.22, 1.0, 1.0)
	var dark_col := Color(0.08, 0.01, 0.06, 0.92) if is_immortal else Color(0.06, 0.02, 0.12, 0.90)

	# 3 lớp mây ma khí xoáy chồng lên nhau (mềm mại, không ghép bằng cầu đặc!)
	for i in range(3):
		var layer := MeshInstance3D.new()
		var q := QuadMesh.new()
		var sz: float = 2.15 - float(i) * 0.28
		q.size = Vector2(sz, sz)
		layer.mesh = q
		layer.rotation_degrees = Vector3(-90.0, float(i) * 57.0, 0.0)
		layer.position = Vector3(0.0, -0.06 + float(i) * 0.07, 0.0)
		var c_mat := ShaderMaterial.new()
		c_mat.shader = _shader_demonic_cloud
		c_mat.set_shader_parameter("dark_core", dark_col)
		c_mat.set_shader_parameter("glow_vein", vein_col)
		layer.material_override = c_mat
		cloud_root.add_child(layer)

	# Vòng ma trận huyết sắc nhỏ bên dưới đám mây
	var rune := create_rune_disk(0.95, vein_col, 1.75)
	rune.position.y = -0.10
	cloud_root.add_child(rune)

	# Đuôi hạt hắc ma khí GPUParticles3D tỏa nhẹ khi bay
	var wisps := _create_gpu_trail_particles(vein_col, 18, 0.75, Vector3(0.0, -0.3, -1.0), 35.0, 0.5, 1.4, 0.24, 0.48)
	cloud_root.add_child(wisps)

	cloud_root.visible = false
	return cloud_root

# Vòng Cảnh Báo Telegraph mềm mại nạp dần từ tâm ra viền (giúp người chơi canh nhịp Nhảy / Lướt né chiêu!)
static func spawn_telegraph_circle(tree_root: Node, center_pos: Vector3, radius: float, duration: float, color: Color = Color(1.0, 0.22, 0.16)) -> void:
	if not is_instance_valid(tree_root): return
	_ensure_shaders()
	var mi := MeshInstance3D.new()
	_track_vfx_node(mi)
	mi.mesh = _get_shared_unit_quad()
	mi.scale = Vector3(radius * 2.0, radius * 2.0, 1.0)
	mi.rotation_degrees.x = -90.0
	var mat := ShaderMaterial.new()
	mat.shader = _shader_telegraph
	mat.set_shader_parameter("warn_color", color)
	mat.set_shader_parameter("progress", 0.05)
	mat.set_shader_parameter("alpha_mult", 0.92)
	mi.material_override = mat
	tree_root.add_child(mi)
	mi.global_position = center_pos + Vector3(0.0, 0.09, 0.0)

	var tw := mi.create_tween()
	tw.tween_method(func(p: float): mat.set_shader_parameter("progress", p), 0.05, 1.0, maxf(0.15, duration - 0.06))
	tw.tween_method(func(a: float): mat.set_shader_parameter("alpha_mult", a), 0.92, 0.0, 0.08)
	tw.tween_callback(mi.queue_free)

# [NHÓM 1 & 3] Vệt 3 Móng Vuốt Xé Toạc Không Khí (Shader Claw Marks + hạt tia sáng mềm, tối ưu Mobile)
static func spawn_beast_claw_slash(tree_root: Node, origin: Vector3, forward: Vector3, color: Color = Color(0.55, 0.92, 1.0), radius: float = 2.2, cross_slash: bool = false) -> void:
	if not is_instance_valid(tree_root) or _active_vfx_count >= HARD_VFX_CAP or not VFXTuningConfig.get_bool("enable_skill_vfx"):
		return
	_ensure_shaders()
	var pal := _get_palette(color)
	var holder := Node3D.new()
	_track_vfx_node(holder)
	tree_root.add_child(holder)
	var dir_n: Vector3 = forward.normalized() if forward.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	holder.global_position = origin + dir_n * 1.15 + Vector3(0.0, 1.0, 0.0)
	holder.rotation.y = atan2(dir_n.x, dir_n.z)

	var uq := _get_shared_unit_quad()
	var count := 2 if cross_slash else 1
	for i in range(count):
		var mi := MeshInstance3D.new()
		mi.mesh = uq
		var base_sx: float = radius * 1.65
		var base_sy: float = radius * 1.15
		mi.scale = Vector3(base_sx, base_sy, 1.0)
		var tilt_z: float = (-32.0 if i == 0 else 32.0) if cross_slash else randf_range(-28.0, 28.0)
		mi.rotation_degrees = Vector3(-18.0, 0.0, tilt_z)
		var mat := ShaderMaterial.new()
		mat.shader = _shader_claw_marks
		mat.set_shader_parameter("core_color", pal["core"])
		mat.set_shader_parameter("mid_color", pal["mid"])
		mat.set_shader_parameter("edge_color", pal["edge"])
		mat.set_shader_parameter("intensity", 2.75)
		mat.set_shader_parameter("alpha_mult", 1.0)
		mi.material_override = mat
		holder.add_child(mi)

		var tw_m := mi.create_tween().set_parallel(true)
		tw_m.tween_property(mi, "scale", Vector3(base_sx * 1.38, base_sy * 1.25, 1.0), 0.34).set_ease(Tween.EASE_OUT)
		tw_m.tween_method(func(a: float): mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.34)

	if not is_crowded_vfx():
		spawn_burst_particles(tree_root, holder.global_position, color, get_lod_particle_count(12 if cross_slash else 6, tree_root, origin), 4.5, 0.11)
	var tw := holder.create_tween()
	tw.tween_property(holder, "global_position", holder.global_position + dir_n * 1.2, 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_callback(holder.queue_free)

# [NHÓM 1 - Kỹ năng Vồ Tới] Vệt gió / sương băng / u ảnh xé gió khi Sói Tuyết, Bạch Hổ, Hắc Báo lao vồ
static func spawn_beast_pounce_vfx(tree_root: Node, start_pos: Vector3, end_pos: Vector3, color: Color) -> void:
	if not is_instance_valid(tree_root) or _active_vfx_count >= HARD_VFX_CAP or not VFXTuningConfig.get_bool("enable_skill_vfx"):
		return
	_ensure_shaders()
	var diff := end_pos - start_pos
	if diff.length() < 0.2:
		diff = Vector3(0.0, 0.0, 1.0)
	var pal := _get_palette(color)
	var wake := Node3D.new()
	_track_vfx_node(wake)
	tree_root.add_child(wake)
	var b_mat := ShaderMaterial.new()
	b_mat.shader = _shader_plasma_beam
	b_mat.set_shader_parameter("core_color", pal["core"])
	b_mat.set_shader_parameter("mid_color", pal["mid"])
	b_mat.set_shader_parameter("edge_color", pal["edge"])
	b_mat.set_shader_parameter("intensity", 2.3)
	b_mat.set_shader_parameter("alpha_mult", 0.88)
	_add_bolt_segment(wake, start_pos + Vector3(0, 0.85, 0), end_pos + Vector3(0, 0.85, 0), 0.42, b_mat)
	spawn_beast_claw_slash(tree_root, end_pos - diff.normalized() * 0.8, diff.normalized(), color, 2.5, true)
	var tw := wake.create_tween()
	tw.tween_method(func(a: float): b_mat.set_shader_parameter("alpha_mult", a), 0.88, 0.0, 0.40)
	tw.tween_callback(wake.queue_free)

# [NHÓM 2 - Kỹ năng Chấn Địa / Dung Nham Địa Liệt] Nứt mặt đất phân nhánh phát sáng + sóng xung kích (tối ưu Mobile)
static func spawn_beast_earth_shatter(tree_root: Node, center_pos: Vector3, radius: float = 3.8, color: Color = Color(1.0, 0.58, 0.18), is_lava: bool = false) -> void:
	if not is_instance_valid(tree_root) or _active_vfx_count >= HARD_VFX_CAP or not VFXTuningConfig.get_bool("enable_skill_vfx"):
		return
	_ensure_shaders()
	var pal := _get_palette(color)
	var root_fx := Node3D.new()
	_track_vfx_node(root_fx)
	tree_root.add_child(root_fx)
	root_fx.global_position = center_pos

	var fissure := MeshInstance3D.new()
	fissure.mesh = _get_shared_unit_quad()
	var f_sz: float = radius * 2.15
	fissure.rotation_degrees = Vector3(-90.0, randf_range(0.0, 360.0), 0.0)
	fissure.position.y = 0.08
	var f_mat := ShaderMaterial.new()
	f_mat.shader = _shader_fissure_wave
	if _tex_impact_flare != null:
		f_mat.set_shader_parameter("impact_tex", _tex_impact_flare)
		f_mat.set_shader_parameter("has_impact_tex", true)
	f_mat.set_shader_parameter("core_color", Color(1.0, 0.96, 0.72, 1.0) if is_lava else pal["core"])
	f_mat.set_shader_parameter("mid_color", Color(1.0, 0.32, 0.06, 1.0) if is_lava else pal["mid"])
	f_mat.set_shader_parameter("edge_color", Color(0.65, 0.08, 0.02, 1.0) if is_lava else pal["edge"])
	f_mat.set_shader_parameter("intensity", 2.85 if is_lava else 2.4)
	f_mat.set_shader_parameter("alpha_mult", 1.0)
	fissure.material_override = f_mat
	fissure.scale = Vector3(f_sz * 0.25, f_sz * 0.25, 1.0)
	root_fx.add_child(fissure)

	if is_lava:
		# Nham Tích / Boss phun 2-3 cột mạch dung nham plasma bốc cao rực lửa!
		var col_cnt: int = 2 if vfx_quality_level == 0 else 3
		var p_mat := ShaderMaterial.new()
		p_mat.shader = _shader_plasma_beam
		p_mat.set_shader_parameter("core_color", Color(1.0, 0.95, 0.65, 1.0))
		p_mat.set_shader_parameter("mid_color", Color(1.0, 0.36, 0.08, 1.0))
		p_mat.set_shader_parameter("edge_color", Color(0.75, 0.10, 0.02, 1.0))
		p_mat.set_shader_parameter("intensity", 2.8)
		p_mat.set_shader_parameter("alpha_mult", 0.95)
		for k in range(col_cnt):
			var ang := float(k) * TAU / float(col_cnt) + randf_range(-0.3, 0.3)
			var d := radius * 0.45
			var lp := Vector3(cos(ang) * d, 0.0, sin(ang) * d)
			_add_bolt_segment(root_fx, lp, lp + Vector3(0, 3.6, 0), 0.36, p_mat)
		root_fx.create_tween().tween_method(func(a: float): p_mat.set_shader_parameter("alpha_mult", a), 0.95, 0.0, 0.90)

	if vfx_quality_level > 0 and not is_crowded_vfx():
		spawn_ground_scorch(tree_root, center_pos, radius * 0.85, Color(1.0, 0.38, 0.08) if is_lava else color, 2.2)
	spawn_explosion(tree_root, center_pos, color, radius * 0.82)
	var tw := root_fx.create_tween()
	tw.tween_property(fissure, "scale", Vector3(f_sz * 1.05, f_sz * 1.05, 1.0), 0.24).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.45)
	tw.tween_method(func(a: float): f_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.82)
	tw.tween_callback(root_fx.queue_free)

# [NHÓM 3 - Kỹ năng Liệt Diễm Sư Hống] Sóng âm hỏa diễm biên mực đa tầng 360 độ (tối ưu overdraw Mobile!)
static func spawn_beast_roar_wave(tree_root: Node, origin: Vector3, radius: float = 4.2, color: Color = Color(1.0, 0.42, 0.12)) -> void:
	if not is_instance_valid(tree_root) or _active_vfx_count >= HARD_VFX_CAP or not VFXTuningConfig.get_bool("enable_skill_vfx"):
		return
	_ensure_shaders()
	var pal := _get_palette(color)
	var roar_root := Node3D.new()
	_track_vfx_node(roar_root)
	tree_root.add_child(roar_root)
	roar_root.global_position = origin + Vector3(0.0, 1.05, 0.0)

	var uq := _get_shared_unit_quad()
	var tilts: Array = [Vector3(-90.0, 0.0, 0.0), Vector3(-70.0, 32.0, 18.0)] if vfx_quality_level == 0 else [Vector3(-90.0, 0.0, 0.0), Vector3(-68.0, 30.0, 18.0), Vector3(-112.0, -35.0, -18.0)]
	for i in range(tilts.size()):
		var ring := MeshInstance3D.new()
		ring.mesh = uq
		ring.rotation_degrees = tilts[i]
		var r_mat := ShaderMaterial.new()
		r_mat.shader = _shader_shockwave
		if _tex_impact_flare != null:
			r_mat.set_shader_parameter("impact_tex", _tex_impact_flare)
			r_mat.set_shader_parameter("has_impact_tex", true)
		r_mat.set_shader_parameter("core_color", pal["core"])
		r_mat.set_shader_parameter("mid_color", pal["mid"])
		r_mat.set_shader_parameter("edge_color", pal["edge"])
		r_mat.set_shader_parameter("intensity", 2.55)
		r_mat.set_shader_parameter("alpha_mult", 0.95)
		ring.material_override = r_mat
		ring.scale = Vector3(0.55, 0.55, 1.0)
		roar_root.add_child(ring)

		var dur := 0.55 + float(i) * 0.10
		var end_s: float = radius * 2.25
		var tw_r := ring.create_tween().set_parallel(true)
		tw_r.tween_property(ring, "scale", Vector3(end_s, end_s, 1.0), dur).set_ease(Tween.EASE_OUT)
		tw_r.tween_method(func(a: float): r_mat.set_shader_parameter("alpha_mult", a), 0.95, 0.0, dur)

	if not is_crowded_vfx():
		spawn_burst_particles(tree_root, roar_root.global_position, color, get_lod_particle_count(22, tree_root, origin), radius * 2.5, 0.14)
	roar_root.create_tween().tween_interval(0.82).finished.connect(roar_root.queue_free, CONNECT_ONE_SHOT)

# [NHÓM 4 - Tứ Đại Thần Thú Tiên Giới] Tuyệt kỹ nguyên tố tầm xa dùng được cả mặt đất lẫn không chiến!
static func spawn_divine_beast_skill_vfx(tree_root: Node, beast_id: String, start_pos: Vector3, target_pos: Vector3, _caster: Node3D = null) -> void:
	if not is_instance_valid(tree_root) or _active_vfx_count >= HARD_VFX_CAP or not VFXTuningConfig.get_bool("enable_skill_vfx"):
		return
	_ensure_shaders()
	match beast_id:
		"ky_lan":
			# Ngọc Kỳ Thánh Lôi: Vòng Trận Cổ Ngữ Ngọc Bích + Thánh Lôi giáng thẳng vào mục tiêu!
			var kl_rune := create_rune_disk(3.2, Color(0.32, 1.0, 0.78), 1.95)
			_track_vfx_node(kl_rune)
			tree_root.add_child(kl_rune)
			kl_rune.global_position = target_pos + Vector3(0.0, 0.08, 0.0)
			var kr_mat := kl_rune.material_override as ShaderMaterial
			var ktw := kl_rune.create_tween()
			ktw.tween_interval(0.45)
			if kr_mat:
				ktw.tween_method(func(a: float): kr_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.55)
			ktw.tween_callback(kl_rune.queue_free)
			spawn_lightning_strike(tree_root, target_pos, 0, Color(0.35, 1.0, 0.75), 1.15)
		"ung_long":
			# Thái Cổ Long Tức: Luồng Thủy-Lôi Long Tức Plasma + sóng xung kích thủy lôi!
			var breath_node := Node3D.new()
			_track_vfx_node(breath_node)
			tree_root.add_child(breath_node)
			var b_mat := ShaderMaterial.new()
			b_mat.shader = _shader_plasma_beam
			b_mat.set_shader_parameter("core_color", Color(1.0, 0.98, 0.92, 1.0))
			b_mat.set_shader_parameter("mid_color", Color(0.28, 0.86, 1.0, 1.0))
			b_mat.set_shader_parameter("edge_color", Color(0.15, 0.42, 1.0, 1.0))
			b_mat.set_shader_parameter("intensity", 2.95)
			b_mat.set_shader_parameter("alpha_mult", 1.0)
			_add_bolt_segment(breath_node, start_pos + Vector3(0, 1.15, 0), target_pos + Vector3(0, 0.9, 0), 0.52, b_mat)
			spawn_explosion(tree_root, target_pos + Vector3(0, 0.6, 0), Color(0.28, 0.86, 1.0), 3.3)
			var tw := breath_node.create_tween()
			tw.tween_method(func(a: float): b_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.60)
			tw.tween_callback(breath_node.queue_free)
		"cung_ky":
			# Hung Uyên Huyết Lôi Bạo: Vòng Trận Ma Tím-Đỏ + Bão trảm phong chéo chữ X + sét ma giới!
			var dir_ck := (target_pos - start_pos).normalized()
			if dir_ck.length_squared() < 0.01: dir_ck = Vector3(0.0, 0.0, 1.0)
			var ck_rune := create_rune_disk(2.9, Color(0.92, 0.18, 0.52), 1.85)
			_track_vfx_node(ck_rune)
			tree_root.add_child(ck_rune)
			ck_rune.global_position = target_pos + Vector3(0.0, 0.08, 0.0)
			var ckr_mat := ck_rune.material_override as ShaderMaterial
			var ctw := ck_rune.create_tween()
			ctw.tween_interval(0.38)
			if ckr_mat:
				ctw.tween_method(func(a: float): ckr_mat.set_shader_parameter("alpha_mult", a), 1.0, 0.0, 0.48)
			ctw.tween_callback(ck_rune.queue_free)
			spawn_beast_claw_slash(tree_root, target_pos - dir_ck * 1.1, dir_ck, Color(0.92, 0.22, 0.58), 2.8, true)
			spawn_lightning_strike(tree_root, target_pos, 0, Color(0.85, 0.20, 0.65), 1.05)
		"chu_tuoc":
			# Phượng Hoàng Hỏa Vũ: 2-3 luồng cánh lửa nguyệt nha vút tới kích nổ Thái Dương Chân Hỏa!
			var dir_ct := (target_pos - start_pos).normalized()
			if dir_ct.length_squared() < 0.01: dir_ct = Vector3(0.0, 0.0, 1.0)
			var angles: Array = [-14.0, 14.0] if vfx_quality_level == 0 else [-16.0, 0.0, 16.0]
			for ang_deg in angles:
				var sub_dir := dir_ct.rotated(Vector3.UP, deg_to_rad(ang_deg))
				spawn_sword_slash(tree_root, start_pos + Vector3(0, 0.4, 0), sub_dir, Color(1.0, 0.48, 0.12), 2.4)
			spawn_explosion(tree_root, target_pos + Vector3(0, 0.6, 0), Color(1.0, 0.45, 0.10), 3.6)
		_:
			spawn_explosion(tree_root, target_pos, Color(1.0, 0.38, 0.20), 2.8)
