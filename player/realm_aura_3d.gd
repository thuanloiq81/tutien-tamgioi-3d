class_name RealmAura3D
extends Node3D

# ==============================================================================
# HỆ THỐNG NGOẠI HÌNH TIẾN HÓA 14 BẬC CẢNH GIỚI (LUYỆN KHÍ -> THÁNH NHÂN)
# - 4 lớp trực quan siêu nhẹ GPU (~0.2ms/người chơi), tự áp dụng cho cả 8 môn phái:
#   1. Thần Hoàn / Quang Luân sau lưng + Đạo Châu / Tinh Thạch xoay quanh thân
#   2. Viền linh khí Fresnel trên Y Phục (material_overlay, không ảnh hưởng texture gốc)
#   3. Hào Quang Vũ Khí (material_overlay rực sáng trên EquippedWeapon)
#   4. Đài Sen / Đạo Vận dưới chân & Vệt bước chân Khinh Công khi di chuyển
# ==============================================================================

const REALM_STYLES: Array[Dictionary] = [
	# 0: Luyện Khí — Phàm nhân sơ nhập đạo (gọn sạch, chưa có hào quang)
	{"name": "Luyện Khí", "primary": Color(0.88, 0.92, 0.96), "secondary": Color(0.65, 0.75, 0.85), "halo_tiers": 0, "halo_radius": 0.0, "rune_disk": false, "orbs": 0, "ground_ring": 0, "body_rim": 0.0, "weapon_glow": 0.0, "particles": 0, "light": 0.0, "cloud": Color(0.95, 0.97, 1.0)},
	# 1: Trúc Cơ — Hạt linh khí lục ngọc nhẹ quanh thân + vũ khí ánh nhẹ
	{"name": "Trúc Cơ", "primary": Color(0.40, 0.95, 0.65), "secondary": Color(0.20, 0.72, 0.55), "halo_tiers": 0, "halo_radius": 0.0, "rune_disk": false, "orbs": 0, "ground_ring": 0, "body_rim": 0.0, "weapon_glow": 0.45, "particles": 8, "light": 0.0, "cloud": Color(0.85, 1.0, 0.92)},
	# 2: Kim Đan — 1 vòng Linh Hoàn vàng mỏng + 1 viên Kim Đan xoay quanh
	{"name": "Kim Đan", "primary": Color(1.0, 0.84, 0.30), "secondary": Color(0.95, 0.58, 0.15), "halo_tiers": 1, "halo_radius": 0.48, "rune_disk": false, "orbs": 1, "ground_ring": 0, "body_rim": 0.0, "weapon_glow": 0.65, "particles": 10, "light": 0.35, "cloud": Color(1.0, 0.95, 0.78)},
	# 3: Nguyên Anh — Linh Hoàn lam-tím + 2 Đạo Châu + vòng khí mảnh dưới chân
	{"name": "Nguyên Anh", "primary": Color(0.42, 0.85, 1.0), "secondary": Color(0.62, 0.38, 1.0), "halo_tiers": 1, "halo_radius": 0.54, "rune_disk": false, "orbs": 2, "ground_ring": 1, "body_rim": 0.0, "weapon_glow": 0.85, "particles": 12, "light": 0.50, "cloud": Color(0.75, 0.92, 1.0)},
	# 4: Hóa Thần — Thần Hoàn Bát Quái chàm-vàng + 3 Tinh Thạch xoay quanh
	{"name": "Hóa Thần", "primary": Color(0.68, 0.48, 1.0), "secondary": Color(1.0, 0.82, 0.32), "halo_tiers": 1, "halo_radius": 0.60, "rune_disk": true, "orbs": 3, "ground_ring": 1, "body_rim": 0.32, "weapon_glow": 1.00, "particles": 14, "light": 0.65, "cloud": Color(0.82, 0.76, 1.0)},
	# 5: Luyện Hư — Hư Không Thần Hoàn ngân-lam + viền y phục Fresnel rõ nét
	{"name": "Luyện Hư", "primary": Color(0.55, 0.92, 1.0), "secondary": Color(0.82, 0.88, 1.0), "halo_tiers": 2, "halo_radius": 0.64, "rune_disk": true, "orbs": 3, "ground_ring": 1, "body_rim": 0.50, "weapon_glow": 1.15, "particles": 16, "light": 0.80, "cloud": Color(0.70, 0.94, 1.0)},
	# 6: Hợp Thể — Song Hoàn Âm Dương (Lam + Vàng) xoay ngược chiều + 4 Đạo Châu
	{"name": "Hợp Thể", "primary": Color(0.28, 0.96, 0.88), "secondary": Color(1.0, 0.78, 0.25), "halo_tiers": 2, "halo_radius": 0.68, "rune_disk": true, "orbs": 4, "ground_ring": 1, "body_rim": 0.62, "weapon_glow": 1.25, "particles": 18, "light": 0.95, "cloud": Color(0.65, 1.0, 0.92)},
	# 7: Đại Thừa — Thần Hoàn Xích Kim rực cháy + 4 Tinh Thạch + Cổ Trận dưới chân
	{"name": "Đại Thừa", "primary": Color(1.0, 0.48, 0.20), "secondary": Color(1.0, 0.86, 0.28), "halo_tiers": 2, "halo_radius": 0.72, "rune_disk": true, "orbs": 4, "ground_ring": 2, "body_rim": 0.78, "weapon_glow": 1.40, "particles": 20, "light": 1.10, "cloud": Color(1.0, 0.78, 0.58)},
	# 8: Độ Kiếp — Lôi Kiếp Thần Hoàn Tử Lôi + 6 tia lôi/châu hộ thể quanh vai
	{"name": "Độ Kiếp", "primary": Color(0.68, 0.42, 1.0), "secondary": Color(0.32, 0.92, 1.0), "halo_tiers": 2, "halo_radius": 0.76, "rune_disk": true, "orbs": 6, "ground_ring": 2, "body_rim": 0.92, "weapon_glow": 1.55, "particles": 22, "light": 1.25, "cloud": Color(0.74, 0.64, 1.0)},
	# 9: Tán Tiên — Tiên Quang Lục Ngọc-Kim + 5 Tiên Châu + Đài Sen sơ cấp
	{"name": "Tán Tiên", "primary": Color(0.35, 1.0, 0.78), "secondary": Color(1.0, 0.90, 0.42), "halo_tiers": 2, "halo_radius": 0.80, "rune_disk": true, "orbs": 5, "ground_ring": 2, "body_rim": 1.02, "weapon_glow": 1.65, "particles": 24, "light": 1.35, "cloud": Color(0.88, 1.0, 0.82)},
	# 10: Chân Tiên — Chân Tiên Quang Luân Bạch-Kim 3 tầng + 6 Tiên Tinh + Đài Sen rực rỡ
	{"name": "Chân Tiên", "primary": Color(1.0, 0.96, 0.76), "secondary": Color(0.45, 0.95, 1.0), "halo_tiers": 3, "halo_radius": 0.84, "rune_disk": true, "orbs": 6, "ground_ring": 2, "body_rim": 1.12, "weapon_glow": 1.75, "particles": 26, "light": 1.50, "cloud": Color(1.0, 0.98, 0.82)},
	# 11: Kim Tiên — Đại Nhật Kim Tiên 3 tầng Vàng Ròng + 6 Kim Châu + Sen Vàng
	{"name": "Kim Tiên", "primary": Color(1.0, 0.84, 0.22), "secondary": Color(1.0, 0.98, 0.70), "halo_tiers": 3, "halo_radius": 0.90, "rune_disk": true, "orbs": 6, "ground_ring": 3, "body_rim": 1.25, "weapon_glow": 1.90, "particles": 28, "light": 1.65, "cloud": Color(1.0, 0.90, 0.48)},
	# 12: Đại La Kim Tiên — Đại La Tiên Hoàn 3 tầng Hoàng Kim-Tử Lam + 8 Đạo Châu + Song Trận
	{"name": "Đại La Kim Tiên", "primary": Color(1.0, 0.80, 0.28), "secondary": Color(0.65, 0.42, 1.0), "halo_tiers": 3, "halo_radius": 0.96, "rune_disk": true, "orbs": 8, "ground_ring": 3, "body_rim": 1.38, "weapon_glow": 2.05, "particles": 32, "light": 1.85, "cloud": Color(1.0, 0.82, 0.56)},
	# 13: Thánh Nhân — Hồng Mông Cửu Trọng Thánh Hoàn Vàng-Tử Kim + 9 Đạo Tinh + Hồng Mông Liên Hoa
	{"name": "Thánh Nhân", "primary": Color(1.0, 0.88, 0.35), "secondary": Color(0.88, 0.35, 1.0), "halo_tiers": 3, "halo_radius": 1.04, "rune_disk": true, "orbs": 9, "ground_ring": 3, "body_rim": 1.55, "weapon_glow": 2.25, "particles": 36, "light": 2.10, "cloud": Color(1.0, 0.82, 0.95)},
]

static var _shader_rim: Shader = null
static var _shader_halo_disk: Shader = null
static var _shader_ground_lotus: Shader = null

var current_realm_index: int = -1
var _time: float = 0.0
var _step_trail_timer: float = 0.0

var _halo_root: Node3D = null
var _halo_rings: Array[Node3D] = []
var _orb_pivot: Node3D = null
var _orbs: Array[Node3D] = []
var _ground_pivot: Node3D = null
var _particles: GPUParticles3D = null
var _aura_light: OmniLight3D = null

var _body_rim_mat: ShaderMaterial = null
var _weapon_rim_mat: ShaderMaterial = null

static func get_realm_style(r_idx: int) -> Dictionary:
	return REALM_STYLES[clampi(r_idx, 0, REALM_STYLES.size() - 1)]

static func get_realm_name_color(r_idx: int) -> Color:
	var idx := clampi(r_idx, 0, REALM_STYLES.size() - 1)
	if idx == 0:
		return Color(0.95, 0.95, 0.95)
	return REALM_STYLES[idx]["primary"]

static func _ensure_shaders() -> void:
	if _shader_rim == null:
		_shader_rim = Shader.new()
		_shader_rim.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform vec4 rim_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform vec4 rim_secondary : source_color = vec4(0.55, 0.35, 1.0, 1.0);
uniform float intensity = 0.8;
uniform float power = 3.2;

void fragment() {
	float ndotv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndotv, power);
	float pulse = 0.82 + 0.18 * sin(TIME * 3.0 + VERTEX.y * 4.0);
	vec3 col = mix(rim_color.rgb, rim_secondary.rgb, 0.35 + 0.35 * sin(TIME * 2.1 + VERTEX.y * 2.5));
	ALBEDO = col * intensity * pulse;
	ALPHA = clamp(fres * 0.72 * intensity, 0.0, 0.85);
}
"""
	if _shader_halo_disk == null:
		_shader_halo_disk = Shader.new()
		_shader_halo_disk.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 primary_col : source_color = vec4(1.0, 0.85, 0.3, 1.0);
uniform vec4 secondary_col : source_color = vec4(0.7, 0.35, 1.0, 1.0);
uniform float intensity = 1.8;
uniform float rays = 12.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float outer = smoothstep(0.045, 0.0, abs(r - 0.88));
	float inner = smoothstep(0.032, 0.0, abs(r - 0.56));
	float star = smoothstep(0.04, 0.0, abs(r - (0.72 + 0.10 * cos(a * 8.0 + TIME * 1.4))));
	float sun_rays = pow(0.5 + 0.5 * sin(a * rays - TIME * 1.8), 4.0) * smoothstep(0.95, 0.25, r) * smoothstep(0.18, 0.45, r) * 0.65;
	float core_glow = smoothstep(0.55, 0.0, r) * 0.28;
	float pat = clamp(outer + inner * 0.85 + star * 0.9 + sun_rays + core_glow, 0.0, 1.0);
	float mask = smoothstep(1.0, 0.92, r);
	vec3 col = mix(secondary_col.rgb, primary_col.rgb, clamp(outer + star * 0.7 + core_glow, 0.0, 1.0));
	col = mix(col, vec3(1.0, 0.99, 0.94), clamp(outer * 0.55 + core_glow * 0.6, 0.0, 1.0));
	ALBEDO = col * intensity;
	ALPHA = pat * mask * 0.78;
}
"""
	if _shader_ground_lotus == null:
		_shader_ground_lotus = Shader.new()
		_shader_ground_lotus.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 primary_col : source_color = vec4(1.0, 0.85, 0.3, 1.0);
uniform vec4 secondary_col : source_color = vec4(0.55, 0.9, 1.0, 1.0);
uniform float intensity = 1.65;
uniform float petals = 8.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float ring1 = smoothstep(0.035, 0.0, abs(r - 0.90));
	float ring2 = smoothstep(0.025, 0.0, abs(r - 0.62));
	float petal_curve = 0.56 + 0.28 * abs(cos(a * petals * 0.5 + TIME * 0.7));
	float lotus = smoothstep(0.045, 0.0, abs(r - petal_curve)) * smoothstep(0.20, 0.35, r);
	float fill = smoothstep(petal_curve, petal_curve - 0.22, r) * 0.16;
	float pat = clamp(ring1 + ring2 * 0.7 + lotus * 0.95 + fill, 0.0, 1.0);
	float mask = smoothstep(1.0, 0.93, r);
	vec3 col = mix(secondary_col.rgb, primary_col.rgb, clamp(ring1 + lotus * 0.8, 0.0, 1.0));
	ALBEDO = col * intensity;
	ALPHA = pat * mask * 0.72;
}
"""

func _ready() -> void:
	name = "RealmAura3D"
	_ensure_shaders()

func apply_realm(r_idx: int, model_root: Node = null, weapon_root: Node = null) -> void:
	var clamped := clampi(r_idx, 0, REALM_STYLES.size() - 1)
	var style := REALM_STYLES[clamped]
	var changed := (clamped != current_realm_index)
	current_realm_index = clamped

	if changed:
		_rebuild_visuals(style)
	_apply_overlay_materials(style, model_root, weapon_root)

func refresh_overlays(model_root: Node = null, weapon_root: Node = null) -> void:
	if current_realm_index < 0:
		return
	_apply_overlay_materials(REALM_STYLES[current_realm_index], model_root, weapon_root)

func _clear_visuals() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_halo_root = null
	_halo_rings.clear()
	_orb_pivot = null
	_orbs.clear()
	_ground_pivot = null
	_particles = null
	_aura_light = null

func _rebuild_visuals(style: Dictionary) -> void:
	_ensure_shaders()
	_clear_visuals()

	var p_col: Color = style["primary"]
	var s_col: Color = style["secondary"]
	var halo_tiers: int = int(style["halo_tiers"])
	var halo_rad: float = float(style["halo_radius"])
	var rune_disk: bool = bool(style["rune_disk"])
	var orb_count: int = int(style["orbs"])
	var ground_tier: int = int(style["ground_ring"])
	var part_amt: int = int(style["particles"])
	var light_e: float = float(style["light"])

	# 1. THẦN HOÀN / QUANG LUÂN SAU LƯNG (Back Halo)
	if halo_tiers > 0:
		_halo_root = Node3D.new()
		_halo_root.name = "BackHaloRoot"
		_halo_root.position = Vector3(0.0, 1.34, -0.34)
		add_child(_halo_root)

		for t_i in range(halo_tiers):
			var r_scale: float = halo_rad * (1.0 - float(t_i) * 0.24)
			var thick: float = 0.022 if t_i == 0 else 0.015
			var ring_m := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = maxf(0.08, r_scale - thick)
			torus.outer_radius = r_scale + thick
			torus.rings = 32
			torus.ring_segments = 10
			var rmat := StandardMaterial3D.new()
			var c_use: Color = p_col if (t_i % 2 == 0) else s_col
			rmat.albedo_color = Color(c_use.r, c_use.g, c_use.b, 0.90)
			rmat.emission_enabled = true
			rmat.emission = c_use
			rmat.emission_energy_multiplier = 2.0 + float(halo_tiers) * 0.35
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			torus.material = rmat
			ring_m.mesh = torus
			ring_m.rotation_degrees.x = 90.0
			ring_m.position.z = -float(t_i) * 0.04
			_halo_root.add_child(ring_m)
			_halo_rings.append(ring_m)

		if rune_disk:
			var disk := MeshInstance3D.new()
			var q := QuadMesh.new()
			var d_sz := halo_rad * 2.15
			q.size = Vector2(d_sz, d_sz)
			disk.mesh = q
			var dmat := ShaderMaterial.new()
			dmat.shader = _shader_halo_disk
			dmat.set_shader_parameter("primary_col", p_col)
			dmat.set_shader_parameter("secondary_col", s_col)
			dmat.set_shader_parameter("intensity", 1.55 + float(halo_tiers) * 0.3)
			dmat.set_shader_parameter("rays", 8.0 + float(halo_tiers) * 4.0)
			disk.material_override = dmat
			disk.position.z = -0.02
			_halo_root.add_child(disk)
			_halo_rings.append(disk)

	# 2. ĐẠO CHÂU / KIM ĐAN / TINH THẠCH XOAY QUANH THÂN
	if orb_count > 0:
		_orb_pivot = Node3D.new()
		_orb_pivot.name = "OrbitRelicsPivot"
		_orb_pivot.position = Vector3(0.0, 1.12, 0.0)
		add_child(_orb_pivot)
		var orbit_r: float = 0.68 + minf(0.28, float(orb_count) * 0.03)
		for i in range(orb_count):
			var ang: float = (TAU / float(orb_count)) * float(i)
			var orb := MeshInstance3D.new()
			if orb_count >= 4 and (i % 2 == 1):
				var prism := PrismMesh.new()
				prism.size = Vector3(0.09, 0.22, 0.09)
				orb.mesh = prism
			else:
				var sph := SphereMesh.new()
				sph.radius = 0.068 if orb_count == 1 else 0.052
				sph.height = sph.radius * 2.0
				orb.mesh = sph
			var omat := StandardMaterial3D.new()
			var oc: Color = p_col if (i % 2 == 0) else s_col
			omat.albedo_color = Color(1.0, 0.99, 0.95, 0.95)
			omat.emission_enabled = true
			omat.emission = oc
			omat.emission_energy_multiplier = 2.8
			omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			omat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			orb.material_override = omat
			orb.position = Vector3(cos(ang) * orbit_r, 0.0, sin(ang) * orbit_r)
			_orb_pivot.add_child(orb)
			_orbs.append(orb)

	# 3. ĐÀI SEN / VÒNG ĐẠO VẬN DƯỚI CHÂN
	if ground_tier > 0:
		_ground_pivot = Node3D.new()
		_ground_pivot.name = "GroundDaoRing"
		_ground_pivot.position = Vector3(0.0, 0.04, 0.0)
		add_child(_ground_pivot)

		var g_mesh := MeshInstance3D.new()
		var gq := QuadMesh.new()
		var g_sz: float = 1.55 + float(ground_tier) * 0.42
		gq.size = Vector2(g_sz, g_sz)
		g_mesh.mesh = gq
		g_mesh.rotation_degrees.x = -90.0
		var gmat := ShaderMaterial.new()
		gmat.shader = _shader_ground_lotus
		gmat.set_shader_parameter("primary_col", p_col)
		gmat.set_shader_parameter("secondary_col", s_col)
		gmat.set_shader_parameter("intensity", 1.25 + float(ground_tier) * 0.35)
		gmat.set_shader_parameter("petals", 6.0 + float(ground_tier) * 2.0)
		g_mesh.material_override = gmat
		_ground_pivot.add_child(g_mesh)

	# 4. HẠT LINH KHÍ DÂNG LÊN QUANH THÂN (GPUParticles3D siêu nhẹ)
	if part_amt > 0:
		_particles = GPUParticles3D.new()
		_particles.name = "RealmQiParticles"
		_particles.amount = part_amt
		_particles.lifetime = 1.65
		_particles.position = Vector3(0.0, 0.15, 0.0)
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_radius = 0.65
		pm.emission_ring_inner_radius = 0.25
		pm.emission_ring_height = 0.15
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 14.0
		pm.initial_velocity_min = 0.65
		pm.initial_velocity_max = 1.35
		pm.gravity = Vector3(0.0, 0.15, 0.0)
		pm.scale_min = 0.035
		pm.scale_max = 0.075
		var grad := Gradient.new()
		grad.set_color(0, Color(p_col.r, p_col.g, p_col.b, 0.0))
		grad.add_point(0.25, Color(p_col.r, p_col.g, p_col.b, 0.85))
		grad.add_point(0.72, Color(s_col.r, s_col.g, s_col.b, 0.70))
		grad.set_color(grad.get_point_count() - 1, Color(1.0, 1.0, 1.0, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = grad
		pm.color_ramp = gt
		_particles.process_material = pm

		var pmesh := SphereMesh.new()
		pmesh.radius = 0.5
		pmesh.height = 1.0
		var pmat := StandardMaterial3D.new()
		pmat.vertex_color_use_as_albedo = true
		pmat.emission_enabled = true
		pmat.emission = p_col
		pmat.emission_energy_multiplier = 2.4
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmesh.material = pmat
		_particles.draw_pass_1 = pmesh
		add_child(_particles)

	# 5. ÁNH SÁNG HÀO QUANG DỊU (từ Kim Đan trở lên)
	if light_e > 0.05:
		_aura_light = OmniLight3D.new()
		_aura_light.name = "RealmAuraLight"
		_aura_light.light_color = p_col
		_aura_light.light_energy = light_e
		_aura_light.omni_range = 2.4 + light_e * 1.4
		_aura_light.position = Vector3(0.0, 1.25, 0.0)
		add_child(_aura_light)

func _apply_overlay_materials(style: Dictionary, model_root: Node, weapon_root: Node) -> void:
	_ensure_shaders()
	var p_col: Color = style["primary"]
	var s_col: Color = style["secondary"]
	var body_rim: float = float(style["body_rim"])
	var weapon_glow: float = float(style["weapon_glow"])

	if body_rim > 0.01:
		if _body_rim_mat == null:
			_body_rim_mat = ShaderMaterial.new()
			_body_rim_mat.shader = _shader_rim
		_body_rim_mat.set_shader_parameter("rim_color", p_col)
		_body_rim_mat.set_shader_parameter("rim_secondary", s_col)
		_body_rim_mat.set_shader_parameter("intensity", body_rim)
		_body_rim_mat.set_shader_parameter("power", 3.4)
	if is_instance_valid(model_root):
		_set_mesh_overlay_recursive(model_root, _body_rim_mat if body_rim > 0.01 else null, weapon_root)

	if weapon_glow > 0.01:
		if _weapon_rim_mat == null:
			_weapon_rim_mat = ShaderMaterial.new()
			_weapon_rim_mat.shader = _shader_rim
		_weapon_rim_mat.set_shader_parameter("rim_color", p_col)
		_weapon_rim_mat.set_shader_parameter("rim_secondary", s_col)
		_weapon_rim_mat.set_shader_parameter("intensity", weapon_glow)
		_weapon_rim_mat.set_shader_parameter("power", 1.8)
	if is_instance_valid(weapon_root):
		_set_mesh_overlay_recursive(weapon_root, _weapon_rim_mat if weapon_glow > 0.01 else null, null)

func _set_mesh_overlay_recursive(node: Node, mat: Material, skip_branch: Node) -> void:
	if node == skip_branch:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_overlay = mat
	for c in node.get_children():
		_set_mesh_overlay_recursive(c, mat, skip_branch)

func _process(delta: float) -> void:
	if current_realm_index <= 0:
		return
	_time += delta

	# Xoay các vòng Thần Hoàn ngược chiều nhau đầy uy nghiêm
	for i in range(_halo_rings.size()):
		var r := _halo_rings[i]
		if is_instance_valid(r):
			var spd := (0.65 + float(i) * 0.25) * (1.0 if i % 2 == 0 else -1.0)
			r.rotate_z(spd * delta)
	if is_instance_valid(_halo_root):
		_halo_root.position.y = 1.34 + sin(_time * 2.2) * 0.035

	# Xoay Đạo Châu / Kim Đan / Tinh Thạch quanh thân
	if is_instance_valid(_orb_pivot):
		_orb_pivot.rotate_y(1.35 * delta)
		for i in range(_orbs.size()):
			if is_instance_valid(_orbs[i]):
				_orbs[i].position.y = sin(_time * 2.8 + float(i) * 1.45) * 0.16
				_orbs[i].rotate_y(2.0 * delta)

	# Xoay Đài Sen / Đạo Vận dưới chân
	if is_instance_valid(_ground_pivot):
		_ground_pivot.rotate_y(-0.55 * delta)

	# Dấu chân linh khí khi chạy (từ Nguyên Anh trở lên)
	if current_realm_index >= 3:
		var owner_body := get_parent() as CharacterBody3D
		if is_instance_valid(owner_body) and owner_body.is_on_floor():
			var h_spd := Vector2(owner_body.velocity.x, owner_body.velocity.z).length()
			if h_spd > 2.2:
				_step_trail_timer -= delta
				if _step_trail_timer <= 0.0:
					_step_trail_timer = 0.34 if current_realm_index >= 10 else 0.44
					_spawn_footstep_ripple(owner_body.get_parent(), owner_body.global_position)

func _spawn_footstep_ripple(world_parent: Node, pos: Vector3) -> void:
	if not is_instance_valid(world_parent):
		return
	var style := REALM_STYLES[current_realm_index]
	var fx := MeshInstance3D.new()
	var q := QuadMesh.new()
	var sz: float = 0.95 if current_realm_index >= 10 else 0.72
	q.size = Vector2(sz, sz)
	fx.mesh = q
	fx.rotation_degrees.x = -90.0
	var mat := ShaderMaterial.new()
	mat.shader = _shader_ground_lotus
	mat.set_shader_parameter("primary_col", style["primary"])
	mat.set_shader_parameter("secondary_col", style["secondary"])
	mat.set_shader_parameter("intensity", 1.55 if current_realm_index >= 10 else 1.15)
	mat.set_shader_parameter("petals", 8.0 if current_realm_index >= 10 else 6.0)
	fx.material_override = mat
	world_parent.add_child(fx)
	fx.global_position = pos + Vector3(0.0, 0.05, 0.0)
	fx.scale = Vector3(0.45, 0.45, 0.45)

	var tw := fx.create_tween().set_parallel(true)
	tw.tween_property(fx, "scale", Vector3(1.35, 1.35, 1.35), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(a: float): mat.set_shader_parameter("intensity", a), 1.55 if current_realm_index >= 10 else 1.15, 0.0, 0.55)
	tw.chain().tween_callback(fx.queue_free)
