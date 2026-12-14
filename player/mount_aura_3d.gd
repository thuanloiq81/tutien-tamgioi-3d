extends Node3D
class_name MountAura3D

# Hiệu ứng ánh sáng linh khí bao quanh 12 Thú Cưỡi Tam Giới
# Tự động phân cấp theo giới vực (Hạ / Thượng / Tiên Giới) và màu sắc đặc trưng từng loài thú!

static var _rune_shader: Shader = null

var _ground_ring: MeshInstance3D = null
var _orbit_ring_1: MeshInstance3D = null
var _orbit_ring_2: MeshInstance3D = null
var _aura_light: OmniLight3D = null
var _motes: CPUParticles3D = null

var _time: float = 0.0
var _base_light_energy: float = 1.1
var _tier_level: int = 1 # 1=Hạ Giới, 2=Thượng Giới, 3=Tiên Giới
var _is_flying_boost: bool = false
var _ground_base_y: float = 0.06

const MOUNT_AURA_PALETTES: Dictionary = {
	# Hạ Giới
	"soi":       {"core": Color(0.75, 0.96, 1.0),  "edge": Color(0.28, 0.78, 1.0)},
	"cu_hung":   {"core": Color(1.0, 0.85, 0.45),  "edge": Color(0.92, 0.52, 0.16)},
	"thiet_tru": {"core": Color(1.0, 0.72, 0.40),  "edge": Color(0.88, 0.36, 0.14)},
	"man_nguu":  {"core": Color(1.0, 0.90, 0.48),  "edge": Color(0.85, 0.62, 0.18)},
	# Thượng Giới
	"su_tu":     {"core": Color(1.0, 0.76, 0.30),  "edge": Color(1.0, 0.28, 0.12)},
	"bach_ho":   {"core": Color(0.88, 0.98, 1.0),  "edge": Color(0.40, 0.88, 1.0)},
	"hac_bao":   {"core": Color(0.88, 0.58, 1.0),  "edge": Color(0.58, 0.18, 0.95)},
	"nham_tich": {"core": Color(1.0, 0.58, 0.22),  "edge": Color(0.95, 0.18, 0.08)},
	# Tiên Giới (Tứ Đại Thần Thú Bay)
	"ky_lan":    {"core": Color(0.55, 1.0, 0.78),  "edge": Color(1.0, 0.88, 0.35)},
	"ung_long":  {"core": Color(0.45, 0.90, 1.0),  "edge": Color(1.0, 0.84, 0.28)},
	"cung_ky":   {"core": Color(0.92, 0.42, 1.0),  "edge": Color(1.0, 0.22, 0.45)},
	"chu_tuoc":  {"core": Color(1.0, 0.90, 0.38),  "edge": Color(1.0, 0.32, 0.10)}
}

static func _ensure_shader() -> void:
	if _rune_shader != null:
		return
	_rune_shader = Shader.new()
	_rune_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 core_color : source_color = vec4(0.5, 0.95, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform float intensity = 1.6;
uniform float alpha_mult = 0.85;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float outer_ring = smoothstep(0.055, 0.0, abs(r - 0.90));
	float inner_ring = smoothstep(0.04, 0.0, abs(r - 0.62)) * 0.65;
	float runes = (0.5 + 0.5 * sin(a * 12.0 + TIME * 2.4)) * smoothstep(0.09, 0.0, abs(r - 0.76)) * 0.72;
	float soft_glow = smoothstep(0.96, 0.25, r) * 0.14;
	float mask = smoothstep(1.0, 0.95, r);
	vec3 col = mix(edge_color.rgb, core_color.rgb, clamp(outer_ring + runes * 0.6, 0.0, 1.0));
	ALBEDO = col * intensity;
	ALPHA = clamp((outer_ring * 0.88 + inner_ring + runes + soft_glow) * mask * alpha_mult, 0.0, 0.92);
}
"""

static func attach_to_mount(mount_root: Node3D, mount_id: String, cfg: Dictionary, remote_lite: bool = false) -> Node3D:
	if not is_instance_valid(mount_root):
		return null
	var existing := mount_root.get_node_or_null("MountAura3D")
	if is_instance_valid(existing):
		existing.queue_free()

	var aura := new()
	aura.name = "MountAura3D"
	mount_root.add_child(aura)
	aura.setup(mount_id, cfg, remote_lite)
	return aura

func setup(mount_id: String, cfg: Dictionary, remote_lite: bool = false) -> void:
	_ensure_shader()
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_ground_ring = null
	_orbit_ring_1 = null
	_orbit_ring_2 = null
	_aura_light = null
	_motes = null

	var mt: Dictionary = VFXTuningConfig.get_mount_tuning(mount_id)
	var tier: String = str(cfg.get("tier", "Hạ Giới"))
	_tier_level = 3 if tier == "Tiên Giới" else (2 if tier == "Thượng Giới" else 1)

	var pal: Dictionary = MOUNT_AURA_PALETTES.get(mount_id, {
		"core": Color(0.55, 0.95, 1.0),
		"edge": Color(0.30, 0.72, 1.0)
	})
	var c_core: Color = pal["core"]
	var c_edge: Color = pal["edge"]

	var r_mult: float = clampf(float(mt.get("aura_radius_mult", 1.0)), 0.35, 2.5)
	var aura_y: float = float(mt.get("aura_y_offset", 0.0))
	var m_mult: float = VFXTuningConfig.get_float("mount_aura_mult") * float(mt.get("aura_intensity", 1.0))
	var light_mult: float = VFXTuningConfig.get_float("mount_aura_mult") * float(mt.get("light_mult", 1.0))
	var motes_mult: float = float(mt.get("motes_mult", 1.0))

	var radius: float = (1.45 if _tier_level == 1 else (1.72 if _tier_level == 2 else 2.05)) * r_mult
	var body_center_y: float = float(cfg.get("back_top_y", 1.25)) * 0.58 + aura_y
	_ground_base_y = 0.06 + aura_y

	var is_mob_ma: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	var show_ground: bool = bool(mt.get("show_ground_ring", true))
	var show_orbits: bool = bool(mt.get("show_orbit_rings", true))
	var show_motes: bool = bool(mt.get("show_motes", true)) and not (remote_lite and is_mob_ma)
	var show_light: bool = bool(mt.get("show_light", true)) and (not remote_lite) and SkillVFX3D.vfx_quality_level > 0

	# 1. Vòng pháp trận linh khí dưới chân thú cưỡi
	if show_ground:
		_ground_ring = MeshInstance3D.new()
		_ground_ring.name = "GroundRuneRing"
		var q := QuadMesh.new()
		q.size = Vector2(radius * 2.0, radius * 2.0)
		_ground_ring.mesh = q
		_ground_ring.rotation_degrees.x = -90.0
		_ground_ring.position = Vector3(0.0, _ground_base_y, 0.0)
		var r_mat := ShaderMaterial.new()
		r_mat.shader = _rune_shader
		r_mat.set_shader_parameter("core_color", c_core)
		r_mat.set_shader_parameter("edge_color", c_edge)
		r_mat.set_shader_parameter("intensity", (1.35 + float(_tier_level) * 0.35) * m_mult)
		r_mat.set_shader_parameter("alpha_mult", clampf((0.58 + float(_tier_level) * 0.12) * m_mult, 0.05, 0.95))
		_ground_ring.material_override = r_mat
		add_child(_ground_ring)

	# 2. Ánh sáng linh khí (OmniLight3D) làm nổi bật lông/vảy/cánh thú cưỡi
	if show_light and light_mult > 0.02:
		_aura_light = OmniLight3D.new()
		_aura_light.name = "MountAuraLight"
		_aura_light.light_color = c_core.lerp(c_edge, 0.35)
		_base_light_energy = (0.85 if _tier_level == 1 else (1.25 if _tier_level == 2 else 1.75)) * light_mult
		_aura_light.light_energy = _base_light_energy
		_aura_light.omni_range = (3.8 + float(_tier_level) * 1.1) * clampf(r_mult, 0.6, 1.8)
		_aura_light.omni_attenuation = 1.6
		_aura_light.position = Vector3(0.0, body_center_y + 0.35, 0.15)
		add_child(_aura_light)
	visible = VFXTuningConfig.get_bool("enable_mount_aura") and bool(mt.get("aura_enabled", true))

	# 3. Vòng linh khí xoay nghiêng quanh thân (Thượng Giới: 1 vòng · Tiên Giới: 2 vòng đan chéo!)
	if show_orbits and _tier_level >= 2:
		_orbit_ring_1 = _create_orbit_ring(radius * 0.72, c_core, c_edge, clampf((0.52 if _tier_level == 2 else 0.68) * m_mult, 0.05, 0.95))
		_orbit_ring_1.position = Vector3(0.0, body_center_y, 0.05)
		_orbit_ring_1.rotation_degrees = Vector3(24.0, 0.0, 14.0)
		add_child(_orbit_ring_1)
	if show_orbits and _tier_level >= 3:
		_orbit_ring_2 = _create_orbit_ring(radius * 0.84, c_edge, c_core, clampf(0.60 * m_mult, 0.05, 0.95))
		_orbit_ring_2.position = Vector3(0.0, body_center_y + 0.12, 0.05)
		_orbit_ring_2.rotation_degrees = Vector3(-28.0, 45.0, -18.0)
		add_child(_orbit_ring_2)

	# 4. Hạt linh khí phát sáng bay quanh thân thú
	if show_motes and motes_mult > 0.05:
		_motes = CPUParticles3D.new()
		_motes.name = "MountSpiritMotes"
		var base_amt: float = 20.0 if _tier_level == 1 else (34.0 if _tier_level == 2 else 48.0)
		_motes.amount = clampi(int(round(base_amt * motes_mult)), 2, 96)
		_motes.lifetime = 1.45
		_motes.preprocess = 0.6
		_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_motes.emission_box_extents = Vector3(radius * 0.55, 0.55, radius * 0.75)
		_motes.position = Vector3(0.0, body_center_y, 0.0)
		_motes.direction = Vector3(0.0, 1.0, -0.25)
		_motes.spread = 38.0
		_motes.gravity = Vector3(0.0, 0.45, 0.0)
		_motes.initial_velocity_min = 0.45
		_motes.initial_velocity_max = 1.25
		_motes.scale_amount_min = 0.65
		_motes.scale_amount_max = 1.25

		var sph := SphereMesh.new()
		sph.radius = 0.048
		sph.height = 0.096
		var m_mat := StandardMaterial3D.new()
		m_mat.albedo_color = Color(c_core.r, c_core.g, c_core.b, 0.90)
		m_mat.emission_enabled = true
		m_mat.emission = c_edge.lerp(c_core, 0.45)
		m_mat.emission_energy_multiplier = (2.4 + float(_tier_level) * 0.55) * m_mult
		m_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sph.material = m_mat
		_motes.mesh = sph
		add_child(_motes)

func _create_orbit_ring(r: float, c_a: Color, c_b: Color, alpha_v: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = maxf(0.1, r - 0.035)
	t.outer_radius = r
	t.rings = 32
	t.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(c_a.r, c_a.g, c_a.b, alpha_v)
	mat.emission_enabled = true
	mat.emission = c_b.lerp(c_a, 0.5)
	mat.emission_energy_multiplier = 2.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	t.material = mat
	mi.mesh = t
	return mi

func set_flight_boost(flying: bool) -> void:
	_is_flying_boost = flying

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var spd_mult: float = 1.85 if _is_flying_boost else 1.0
	if is_instance_valid(_ground_ring):
		_ground_ring.rotate_y(delta * 0.75 * spd_mult)
		# Khi bay lên không, vòng pháp trận nâng nhẹ lên gần chân thú
		_ground_ring.position.y = lerpf(_ground_ring.position.y, (_ground_base_y + 0.16) if _is_flying_boost else _ground_base_y, delta * 5.0)
	if is_instance_valid(_orbit_ring_1):
		_orbit_ring_1.rotate_y(delta * 1.45 * spd_mult)
	if is_instance_valid(_orbit_ring_2):
		_orbit_ring_2.rotate_y(-delta * 1.25 * spd_mult)
	if is_instance_valid(_aura_light):
		var pulse: float = 0.88 + 0.16 * sin(_time * 3.4)
		var boost: float = 1.32 if _is_flying_boost else 1.0
		_aura_light.light_energy = _base_light_energy * pulse * boost
