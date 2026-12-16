class_name RealmAura3D
extends Node3D

# ==============================================================================
# HỆ THỐNG NGOẠI HÌNH TIẾN HÓA 14 BẬC CẢNH GIỚI (LUYỆN KHÍ -> THÁNH NHÂN)
# - Thay thế hoàn toàn vòng sáng 2D/torus cũ sau lưng bằng:
#   1. PHÁP TƯỚNG NỬA NGƯỜI TRÊN DẠNG ÁNH SÁNG GẮN XƯƠNG LƯNG (BoneAttachment3D):
#      • Mô phỏng đúng dáng & chuyển động nửa thân trên nhân vật (tái sử dụng
#        Skeleton3D sẵn có trên GPU — cực nhẹ cho Mobile GL Compatibility).
#      • Gắn trực tiếp vào xương lưng (mixamorig_Spine1 / Spine2 / Chest / Spine,
#        có fallback theo Model nếu rig không có xương) nên khi cưỡi thú, bay
#        hoặc chạy nhảy vẫn bám chặt sau lưng, KHÔNG bao giờ tụt dưới thân thú.
#      • Tan biến mềm ở phần eo thành linh khí bay lên, chỉ giữ nửa thân trên
#        uy nghiêm lùi sau & cao hơn đầu nhân vật, không che khuất nhân vật.
#   2. Đạo Châu / Kim Đan / Tinh Thạch xoay quanh thân (đồng bộ độ cao yên thú)
#   3. Đài Sen / Đạo Vận dưới chân & Vệt bước chân Khinh Công khi di chuyển
#   4. Viền linh khí nhẹ (tôn trọng & không ghi đè hào quang cường hóa +5..+15)
# ==============================================================================

const SPINE_BONE_CANDIDATES: Array[String] = [
	"mixamorig_Spine1", "Spine1", "mixamorig_Spine2", "Spine2",
	"UpperChest", "Chest", "upper_chest", "chest",
	"mixamorig_Spine", "Spine", "spine_02", "spine_01", "spine"
]

const HIPS_BONE_CANDIDATES: Array[String] = [
	"mixamorig_Hips", "Hips", "hips", "Pelvis", "pelvis", "root"
]

const REALM_STYLES: Array[Dictionary] = [
	# 0: Luyện Khí — Phàm nhân sơ nhập đạo (gọn sạch, chưa ngưng tụ Pháp Tướng)
	{"name": "Luyện Khí", "primary": Color(0.88, 0.92, 0.96), "secondary": Color(0.65, 0.75, 0.85), "avatar_tier": 0, "avatar_scale": 1.0, "avatar_back": 0.0, "avatar_lift": 0.0, "avatar_energy": 0.0, "orbs": 0, "ground_ring": 0, "body_rim": 0.0, "weapon_glow": 0.0, "particles": 0, "light": 0.0, "cloud": Color(0.95, 0.97, 1.0)},
	# 1: Trúc Cơ — Hạt linh khí lục ngọc nhẹ quanh thân
	{"name": "Trúc Cơ", "primary": Color(0.40, 0.95, 0.65), "secondary": Color(0.20, 0.72, 0.55), "avatar_tier": 0, "avatar_scale": 1.0, "avatar_back": 0.0, "avatar_lift": 0.0, "avatar_energy": 0.0, "orbs": 0, "ground_ring": 0, "body_rim": 0.0, "weapon_glow": 0.35, "particles": 8, "light": 0.0, "cloud": Color(0.85, 1.0, 0.92)},
	# 2: Kim Đan — Kim Đan xoay quanh thân (CHƯA mở Pháp Tướng — Pháp Tướng chỉ mở từ Hóa Thần!)
	{"name": "Kim Đan", "primary": Color(1.0, 0.84, 0.30), "secondary": Color(0.95, 0.58, 0.15), "avatar_tier": 0, "avatar_scale": 1.0, "avatar_back": 0.0, "avatar_lift": 0.0, "avatar_energy": 0.0, "orbs": 1, "ground_ring": 0, "body_rim": 0.0, "weapon_glow": 0.45, "particles": 10, "light": 0.32, "cloud": Color(1.0, 0.95, 0.78)},
	# 3: Nguyên Anh — 2 Đạo Châu + Đài Sen sơ khai (CHƯA mở Pháp Tướng — Pháp Tướng chỉ mở từ Hóa Thần!)
	{"name": "Nguyên Anh", "primary": Color(0.42, 0.85, 1.0), "secondary": Color(0.62, 0.38, 1.0), "avatar_tier": 0, "avatar_scale": 1.0, "avatar_back": 0.0, "avatar_lift": 0.0, "avatar_energy": 0.0, "orbs": 2, "ground_ring": 1, "body_rim": 0.0, "weapon_glow": 0.55, "particles": 12, "light": 0.45, "cloud": Color(0.75, 0.92, 1.0)},
	# 4: Hóa Thần — Pháp Tướng Hóa Thần chàm-vàng rõ nét + làn linh vụ eo
	{"name": "Hóa Thần", "primary": Color(0.68, 0.48, 1.0), "secondary": Color(1.0, 0.82, 0.32), "avatar_tier": 2, "avatar_scale": 1.36, "avatar_back": 0.60, "avatar_lift": 0.08, "avatar_energy": 1.02, "orbs": 3, "ground_ring": 1, "body_rim": 0.24, "weapon_glow": 0.65, "particles": 14, "light": 0.58, "cloud": Color(0.82, 0.76, 1.0)},
	# 5: Luyện Hư — Pháp Tướng Hư Không ngân-lam sắc bén
	{"name": "Luyện Hư", "primary": Color(0.55, 0.92, 1.0), "secondary": Color(0.82, 0.88, 1.0), "avatar_tier": 2, "avatar_scale": 1.40, "avatar_back": 0.62, "avatar_lift": 0.09, "avatar_energy": 1.10, "orbs": 3, "ground_ring": 1, "body_rim": 0.32, "weapon_glow": 0.72, "particles": 16, "light": 0.68, "cloud": Color(0.70, 0.94, 1.0)},
	# 6: Hợp Thể — Pháp Tướng Âm Dương (Lam Ngọc + Vàng Kim)
	{"name": "Hợp Thể", "primary": Color(0.28, 0.96, 0.88), "secondary": Color(1.0, 0.78, 0.25), "avatar_tier": 2, "avatar_scale": 1.44, "avatar_back": 0.64, "avatar_lift": 0.10, "avatar_energy": 1.18, "orbs": 4, "ground_ring": 1, "body_rim": 0.40, "weapon_glow": 0.78, "particles": 18, "light": 0.78, "cloud": Color(0.65, 1.0, 0.92)},
	# 7: Đại Thừa — Pháp Tướng Xích Kim uy nghiêm
	{"name": "Đại Thừa", "primary": Color(1.0, 0.48, 0.20), "secondary": Color(1.0, 0.86, 0.28), "avatar_tier": 3, "avatar_scale": 1.48, "avatar_back": 0.66, "avatar_lift": 0.12, "avatar_energy": 1.28, "orbs": 4, "ground_ring": 2, "body_rim": 0.48, "weapon_glow": 0.85, "particles": 18, "light": 0.88, "cloud": Color(1.0, 0.78, 0.58)},
	# 8: Độ Kiếp — Pháp Tướng Tử Lôi uy chấn
	{"name": "Độ Kiếp", "primary": Color(0.68, 0.42, 1.0), "secondary": Color(0.32, 0.92, 1.0), "avatar_tier": 3, "avatar_scale": 1.52, "avatar_back": 0.68, "avatar_lift": 0.13, "avatar_energy": 1.35, "orbs": 5, "ground_ring": 2, "body_rim": 0.54, "weapon_glow": 0.92, "particles": 20, "light": 0.96, "cloud": Color(0.74, 0.64, 1.0)},
	# 9: Tán Tiên — Pháp Tướng Tiên Quang Lục Ngọc-Kim
	{"name": "Tán Tiên", "primary": Color(0.35, 1.0, 0.78), "secondary": Color(1.0, 0.90, 0.42), "avatar_tier": 3, "avatar_scale": 1.56, "avatar_back": 0.70, "avatar_lift": 0.14, "avatar_energy": 1.42, "orbs": 5, "ground_ring": 2, "body_rim": 0.60, "weapon_glow": 0.98, "particles": 20, "light": 1.04, "cloud": Color(0.88, 1.0, 0.82)},
	# 10: Chân Tiên — Pháp Tướng Chân Tiên Bạch-Kim rực rỡ
	{"name": "Chân Tiên", "primary": Color(1.0, 0.96, 0.76), "secondary": Color(0.45, 0.95, 1.0), "avatar_tier": 4, "avatar_scale": 1.60, "avatar_back": 0.72, "avatar_lift": 0.15, "avatar_energy": 1.50, "orbs": 6, "ground_ring": 2, "body_rim": 0.66, "weapon_glow": 1.04, "particles": 22, "light": 1.12, "cloud": Color(1.0, 0.98, 0.82)},
	# 11: Kim Tiên — Pháp Tướng Đại Nhật Kim Tiên Vàng Ròng
	{"name": "Kim Tiên", "primary": Color(1.0, 0.84, 0.22), "secondary": Color(1.0, 0.98, 0.70), "avatar_tier": 4, "avatar_scale": 1.64, "avatar_back": 0.74, "avatar_lift": 0.16, "avatar_energy": 1.58, "orbs": 6, "ground_ring": 3, "body_rim": 0.72, "weapon_glow": 1.10, "particles": 24, "light": 1.20, "cloud": Color(1.0, 0.90, 0.48)},
	# 12: Đại La Kim Tiên — Pháp Tướng Đại La Hoàng Kim-Tử Lam
	{"name": "Đại La Kim Tiên", "primary": Color(1.0, 0.80, 0.28), "secondary": Color(0.65, 0.42, 1.0), "avatar_tier": 4, "avatar_scale": 1.68, "avatar_back": 0.76, "avatar_lift": 0.17, "avatar_energy": 1.66, "orbs": 7, "ground_ring": 3, "body_rim": 0.78, "weapon_glow": 1.15, "particles": 24, "light": 1.28, "cloud": Color(1.0, 0.82, 0.56)},
	# 13: Thánh Nhân — Hồng Mông Thánh Nhân Pháp Tướng Vàng-Tử Kim tối thượng
	{"name": "Thánh Nhân", "primary": Color(1.0, 0.88, 0.35), "secondary": Color(0.88, 0.35, 1.0), "avatar_tier": 4, "avatar_scale": 1.72, "avatar_back": 0.78, "avatar_lift": 0.18, "avatar_energy": 1.74, "orbs": 8, "ground_ring": 3, "body_rim": 0.85, "weapon_glow": 1.20, "particles": 26, "light": 1.38, "cloud": Color(1.0, 0.82, 0.95)},
]

static var _shader_rim: Shader = null
static var _shader_phap_tuong: Shader = null
static var _shader_ground_lotus: Shader = null
static var _shader_mist_mote: Shader = null

var current_realm_index: int = -1
var remote_lite_mode: bool = false
var _showcase_lod_visible: bool = true
var _time: float = 0.0
var _step_trail_timer: float = 0.0
var _outfit_accent_color: Color = Color(1.0, 0.92, 0.65)
var _outfit_accent_strength: float = 0.0

var _bound_model_root: Node3D = null
var _bound_weapon_root: Node = null
var _bound_model_id: int = 0
var _bound_skeleton: Skeleton3D = null
var _hips_bone_idx: int = -1
var _spine_attachment: BoneAttachment3D = null
var _avatar_pivot: Node3D = null
var _avatar_mesh_holder: Node3D = null
var _avatar_mat: ShaderMaterial = null
var _avatar_waist_particles: CPUParticles3D = null
var _avatar_scale: float = 1.35
var _avatar_back_dist: float = 0.60
var _avatar_lift_y: float = 0.08
var _avatar_rest_waist_y: float = 0.95
var _attached_bone_name: String = ""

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
uniform float intensity = 0.5;
uniform float power = 3.4;

void fragment() {
	float ndotv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndotv, power);
	float pulse = 0.84 + 0.16 * sin(TIME * 2.6 + VERTEX.y * 3.5);
	vec3 col = mix(rim_color.rgb, rim_secondary.rgb, 0.35 + 0.35 * sin(TIME * 2.0 + VERTEX.y * 2.2));
	ALBEDO = col * intensity * pulse;
	ALPHA = clamp(fres * 0.55 * intensity, 0.0, 0.65);
}
"""
	if _shader_phap_tuong == null:
		_shader_phap_tuong = Shader.new()
		_shader_phap_tuong.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 primary_col : source_color = vec4(1.0, 0.84, 0.30, 1.0);
uniform vec4 secondary_col : source_color = vec4(0.62, 0.38, 1.0, 1.0);
uniform vec4 accent_col : source_color = vec4(1.0, 0.92, 0.65, 1.0);
uniform float accent_mix = 0.0;
uniform float intensity = 1.1;
uniform float alpha_mult = 1.0;
uniform float waist_cut_y = 0.95;
uniform float fade_band = 0.28;
uniform float energy_speed = 2.6;

varying float body_y;
varying vec3 local_p;

void vertex() {
	body_y = VERTEX.y;
	local_p = VERTEX;
	VERTEX += NORMAL * (0.004 * sin(TIME * 2.4 + VERTEX.y * 5.0));
}

void fragment() {
	float angle = atan(local_p.z, local_p.x);
	float wisp = 0.052 * sin(angle * 5.0 + TIME * 2.1) + 0.030 * cos(angle * 8.0 - TIME * 2.8 + body_y * 7.5);
	float h = body_y + wisp;
	if (h < waist_cut_y - 0.04) {
		discard;
	}
	float waist_fade = smoothstep(waist_cut_y - 0.02, waist_cut_y + fade_band, h);
	float waist_mist = (1.0 - waist_fade) * smoothstep(waist_cut_y - 0.03, waist_cut_y + 0.08, h);

	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fres = pow(1.0 - ndotv, 2.25);
	float qi_wave = pow(0.5 + 0.5 * sin(body_y * 13.5 - TIME * energy_speed + angle * 2.0), 4.0);
	float pulse = 0.88 + 0.12 * sin(TIME * 2.2 + body_y * 2.8);

	float body_glow = 0.11 + fres * 0.86 + qi_wave * (0.14 + fres * 0.28) + waist_mist * 0.52;
	vec3 realm_col = mix(secondary_col.rgb, primary_col.rgb, clamp(0.45 + fres * 0.55 + qi_wave * 0.30, 0.0, 1.0));
	realm_col = mix(realm_col, accent_col.rgb, clamp(accent_mix, 0.0, 0.24));
	vec3 final_col = mix(realm_col, vec3(1.0, 0.99, 0.96), clamp(fres * 0.36 + qi_wave * 0.24 + waist_mist * 0.32, 0.0, 0.62));

	ALBEDO = final_col * intensity * pulse;
	ALPHA = clamp(body_glow * waist_fade * clamp(0.54 + intensity * 0.18, 0.52, 0.82) * alpha_mult, 0.0, 0.94);
}
"""
	if _shader_ground_lotus == null:
		_shader_ground_lotus = Shader.new()
		_shader_ground_lotus.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D rune_tex : filter_linear_mipmap, repeat_disable;
uniform bool has_rune_tex = false;
uniform vec4 primary_col : source_color = vec4(1.0, 0.85, 0.3, 1.0);
uniform vec4 secondary_col : source_color = vec4(0.55, 0.9, 1.0, 1.0);
uniform float intensity = 1.45;
uniform float petals = 8.0;

vec2 rot2d(vec2 uv, float ang) {
	vec2 c = uv - vec2(0.5);
	float s = sin(ang);
	float co = cos(ang);
	return vec2(c.x * co - c.y * s, c.x * s + c.y * co) + vec2(0.5);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float mask = smoothstep(1.0, 0.94, r);
	if (has_rune_tex) {
		vec2 uv_a = rot2d(UV, TIME * 0.24);
		vec2 uv_b = rot2d(UV, -TIME * 0.36);
		float outer_r = texture(rune_tex, uv_a).r;
		float inner_g = texture(rune_tex, uv_b).g;
		float qi_b = texture(rune_tex, uv_a).b;
		float wave = 0.76 + 0.24 * sin(r * 14.0 - TIME * 2.8);
		float crisp = clamp(outer_r * 0.95 + inner_g * 1.12, 0.0, 1.0);
		float pat = clamp(crisp + qi_b * wave * 0.50, 0.0, 1.0);
		vec3 col = mix(secondary_col.rgb, primary_col.rgb, smoothstep(0.92, 0.22, r));
		col = mix(col, vec3(1.0, 0.98, 0.90), clamp(pow(crisp, 1.6) * 0.55, 0.0, 1.0));
		ALBEDO = col * intensity * (0.88 + 0.12 * wave);
		ALPHA = clamp(pat * mask * 0.72, 0.0, 0.88);
	} else {
		float a = atan(p.y, p.x);
		float ring1 = smoothstep(0.035, 0.0, abs(r - 0.90));
		float ring2 = smoothstep(0.025, 0.0, abs(r - 0.62));
		float petal_curve = 0.56 + 0.28 * abs(cos(a * petals * 0.5 + TIME * 0.7));
		float lotus = smoothstep(0.045, 0.0, abs(r - petal_curve)) * smoothstep(0.20, 0.35, r);
		float pat = clamp(ring1 + ring2 * 0.7 + lotus * 0.95, 0.0, 1.0);
		vec3 col = mix(secondary_col.rgb, primary_col.rgb, clamp(ring1 + lotus * 0.8, 0.0, 1.0));
		ALBEDO = col * intensity;
		ALPHA = pat * mask * 0.68;
	}
}
"""
	if _shader_mist_mote == null:
		_shader_mist_mote = Shader.new()
		_shader_mist_mote.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 glow_color : source_color = vec4(1.0, 0.9, 0.5, 1.0);
uniform float intensity = 1.25;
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
	float core = exp(-d * d * 7.2);
	float soft = pow(clamp(1.0 - d, 0.0, 1.0), 2.5) * 0.48;
	vec3 col = mix(glow_color.rgb, vec3(1.0), core * 0.55);
	ALBEDO = col * intensity;
	ALPHA = clamp((core + soft) * COLOR.a, 0.0, 1.0);
}
"""

func _ready() -> void:
	if not ("Remote" in name):
		name = "RealmAura3D"
	process_priority = 50
	_ensure_shaders()

func apply_realm(r_idx: int, model_root: Node = null, weapon_root: Node = null) -> void:
	var clamped := clampi(r_idx, 0, REALM_STYLES.size() - 1)
	var style := REALM_STYLES[clamped]
	var m_node: Node3D = model_root as Node3D if is_instance_valid(model_root) and model_root is Node3D else _bound_model_root
	var m_id: int = m_node.get_instance_id() if is_instance_valid(m_node) else 0
	var model_changed: bool = (m_id != _bound_model_id)
	var realm_changed: bool = (clamped != current_realm_index)

	current_realm_index = clamped
	_bound_model_root = m_node
	_bound_weapon_root = weapon_root
	_bound_model_id = m_id

	if realm_changed:
		_rebuild_visuals(style)
	elif model_changed or (int(style["avatar_tier"]) > 0 and not is_instance_valid(_avatar_pivot)):
		_rebuild_phap_tuong(style)
	_apply_overlay_materials(style, m_node, weapon_root)

func refresh_avatar_rig(model_root: Node = null, weapon_root: Node = null) -> void:
	if current_realm_index < 0:
		return
	if is_instance_valid(model_root) and model_root is Node3D:
		_bound_model_root = model_root as Node3D
		_bound_model_id = _bound_model_root.get_instance_id()
	if weapon_root != null:
		_bound_weapon_root = weapon_root
	var style := REALM_STYLES[current_realm_index]
	_rebuild_phap_tuong(style)
	_apply_overlay_materials(style, _bound_model_root, _bound_weapon_root)

func sync_outfit_accent(accent_color: Color, enabled: bool) -> void:
	_outfit_accent_color = accent_color
	_outfit_accent_strength = 0.20 if enabled else 0.0
	if is_instance_valid(_avatar_mat):
		_avatar_mat.set_shader_parameter("accent_col", _outfit_accent_color)
		_avatar_mat.set_shader_parameter("accent_mix", _outfit_accent_strength)

func refresh_overlays(model_root: Node = null, weapon_root: Node = null) -> void:
	if current_realm_index < 0:
		return
	_apply_overlay_materials(REALM_STYLES[current_realm_index], model_root, weapon_root)

func apply_tuning_live() -> void:
	if current_realm_index < 0:
		return
	var style := REALM_STYLES[current_realm_index]
	_avatar_scale = float(style["avatar_scale"]) * clampf(VFXTuningConfig.get_float("avatar_scale_mult"), 0.4, 2.5)
	_avatar_back_dist = maxf(0.05, float(style["avatar_back"]) + VFXTuningConfig.get_float("avatar_back_offset"))
	_avatar_lift_y = float(style["avatar_lift"]) + VFXTuningConfig.get_float("avatar_lift_offset")

	var pt_on: bool = VFXTuningConfig.get_bool("enable_phap_tuong")
	if is_instance_valid(_avatar_pivot):
		_avatar_pivot.visible = pt_on
	elif pt_on and int(style["avatar_tier"]) > 0 and is_instance_valid(_bound_model_root):
		_rebuild_phap_tuong(style)

	if is_instance_valid(_avatar_mesh_holder):
		_avatar_mesh_holder.scale = Vector3.ONE * _avatar_scale
	if is_instance_valid(_avatar_mat):
		_avatar_mat.set_shader_parameter("intensity", float(style["avatar_energy"]) * VFXTuningConfig.get_float("avatar_intensity_mult"))
		_avatar_mat.set_shader_parameter("alpha_mult", VFXTuningConfig.get_float("avatar_alpha_mult"))
		_avatar_mat.set_shader_parameter("fade_band", clampf(VFXTuningConfig.get_float("avatar_fade_band"), 0.06, 0.65))
	if is_instance_valid(_avatar_waist_particles):
		var mist_on: bool = pt_on and VFXTuningConfig.get_bool("enable_phap_tuong_mist")
		_avatar_waist_particles.visible = mist_on
		_avatar_waist_particles.emitting = mist_on

	if is_instance_valid(_orb_pivot):
		_orb_pivot.visible = VFXTuningConfig.get_bool("enable_realm_orbs")
	if is_instance_valid(_ground_pivot):
		_ground_pivot.visible = VFXTuningConfig.get_bool("enable_ground_lotus")
	if is_instance_valid(_particles):
		var rp_on: bool = VFXTuningConfig.get_bool("enable_realm_particles")
		_particles.visible = rp_on
		_particles.emitting = rp_on
	if is_instance_valid(_aura_light):
		_aura_light.visible = VFXTuningConfig.get_bool("enable_realm_light")
	if not _showcase_lod_visible:
		set_showcase_visible(false)

	_apply_overlay_materials(style, _bound_model_root, _bound_weapon_root)
	_sync_phap_tuong_transform(0.0)

func set_showcase_visible(flag: bool) -> void:
	_showcase_lod_visible = flag
	visible = flag
	if is_instance_valid(_avatar_pivot):
		_avatar_pivot.visible = flag and VFXTuningConfig.get_bool("enable_phap_tuong")
	if is_instance_valid(_avatar_waist_particles):
		var mist_on: bool = flag and VFXTuningConfig.get_bool("enable_phap_tuong") and VFXTuningConfig.get_bool("enable_phap_tuong_mist")
		_avatar_waist_particles.visible = mist_on
		_avatar_waist_particles.emitting = mist_on
	if is_instance_valid(_particles):
		_particles.visible = flag and VFXTuningConfig.get_bool("enable_realm_particles")
		_particles.emitting = _particles.visible
	set_process(flag)

func get_attached_spine_bone() -> String:
	return _attached_bone_name

func _clear_phap_tuong() -> void:
	if is_instance_valid(_avatar_pivot):
		if _avatar_pivot.get_parent():
			_avatar_pivot.get_parent().remove_child(_avatar_pivot)
		_avatar_pivot.queue_free()
	if is_instance_valid(_spine_attachment):
		if _spine_attachment.get_parent():
			_spine_attachment.get_parent().remove_child(_spine_attachment)
		_spine_attachment.queue_free()
	_spine_attachment = null
	_avatar_pivot = null
	_avatar_mesh_holder = null
	_avatar_mat = null
	_avatar_waist_particles = null
	_bound_skeleton = null
	_hips_bone_idx = -1
	_attached_bone_name = ""

func _clear_visuals() -> void:
	_clear_phap_tuong()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_orb_pivot = null
	_orbs.clear()
	_ground_pivot = null
	_particles = null
	_aura_light = null

func _find_skeleton(node: Node) -> Skeleton3D:
	if not is_instance_valid(node):
		return null
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found:
			return found
	return null

func _find_best_bone_name(skel: Skeleton3D, candidates: Array[String], fallback_substrings: Array[String]) -> String:
	if not is_instance_valid(skel):
		return ""
	for bn in candidates:
		if skel.find_bone(bn) >= 0:
			return bn
	for i in range(skel.get_bone_count()):
		var low := skel.get_bone_name(i).to_lower()
		for sub in fallback_substrings:
			if sub in low:
				return skel.get_bone_name(i)
	return ""

func _collect_character_body_meshes(node: Node, out_meshes: Array[MeshInstance3D]) -> void:
	if not is_instance_valid(node):
		return
	if node == _bound_weapon_root or node is BoneAttachment3D or node.is_in_group("aura"):
		return
	if node.has_meta("phap_tuong_root") or node.has_meta("phap_tuong_mesh") or node.has_meta("enhance_glow_shell"):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and (mi.skeleton != NodePath() or mi.skin != null or mi.has_meta("is_outfit_mesh")):
			out_meshes.append(mi)
	for c in node.get_children():
		_collect_character_body_meshes(c, out_meshes)

func _rebuild_phap_tuong(style: Dictionary) -> void:
	_ensure_shaders()
	_clear_phap_tuong()

	var avatar_tier: int = int(style["avatar_tier"])
	if avatar_tier <= 0 or not is_instance_valid(_bound_model_root):
		return

	var p_col: Color = style["primary"]
	var s_col: Color = style["secondary"]
	_avatar_scale = float(style["avatar_scale"]) * clampf(VFXTuningConfig.get_float("avatar_scale_mult"), 0.4, 2.5)
	_avatar_back_dist = maxf(0.05, float(style["avatar_back"]) + VFXTuningConfig.get_float("avatar_back_offset"))
	_avatar_lift_y = float(style["avatar_lift"]) + VFXTuningConfig.get_float("avatar_lift_offset")
	var avatar_energy: float = float(style["avatar_energy"]) * VFXTuningConfig.get_float("avatar_intensity_mult")

	# 1. Tìm Skeleton3D & xương lưng (Spine1 / Spine2 / Chest / Spine) để gắn BoneAttachment3D
	_bound_skeleton = _find_skeleton(_bound_model_root)
	var attach_parent: Node3D = _bound_model_root
	_avatar_rest_waist_y = 0.95

	if is_instance_valid(_bound_skeleton):
		var spine_name := _find_best_bone_name(_bound_skeleton, SPINE_BONE_CANDIDATES, ["spine1", "spine2", "chest", "spine"])
		var hips_name := _find_best_bone_name(_bound_skeleton, HIPS_BONE_CANDIDATES, ["hips", "pelvis"])
		if not hips_name.is_empty():
			_hips_bone_idx = _bound_skeleton.find_bone(hips_name)
			if _hips_bone_idx >= 0:
				_avatar_rest_waist_y = clampf(_bound_skeleton.get_bone_global_rest(_hips_bone_idx).origin.y, 0.72, 1.15)
		if not spine_name.is_empty():
			_attached_bone_name = spine_name
			_spine_attachment = BoneAttachment3D.new()
			_spine_attachment.name = "PhapTuongSpineAttach"
			_spine_attachment.bone_name = spine_name
			_spine_attachment.override_pose = false
			_spine_attachment.set_meta("phap_tuong_root", true)
			_spine_attachment.add_to_group("aura")
			_bound_skeleton.add_child(_spine_attachment)
			attach_parent = _spine_attachment

	_avatar_pivot = Node3D.new()
	_avatar_pivot.name = "PhapTuongPivot"
	_avatar_pivot.set_meta("phap_tuong_root", true)
	_avatar_pivot.add_to_group("aura")
	attach_parent.add_child(_avatar_pivot)

	_avatar_mesh_holder = Node3D.new()
	_avatar_mesh_holder.name = "PhapTuongMeshHolder"
	_avatar_mesh_holder.position = Vector3(0.0, -_avatar_rest_waist_y * _avatar_scale, 0.0)
	_avatar_mesh_holder.scale = Vector3.ONE * _avatar_scale
	_avatar_mesh_holder.set_meta("phap_tuong_root", true)
	_avatar_mesh_holder.add_to_group("aura")
	_avatar_pivot.add_child(_avatar_mesh_holder)

	# 2. Tạo vật liệu Pháp Tướng ánh sáng linh khí (cắt mờ tự nhiên từ eo xuống, giữ nửa thân trên)
	_avatar_mat = ShaderMaterial.new()
	_avatar_mat.shader = _shader_phap_tuong
	_avatar_mat.set_shader_parameter("primary_col", p_col)
	_avatar_mat.set_shader_parameter("secondary_col", s_col)
	_avatar_mat.set_shader_parameter("accent_col", _outfit_accent_color)
	_avatar_mat.set_shader_parameter("accent_mix", _outfit_accent_strength)
	_avatar_mat.set_shader_parameter("intensity", avatar_energy)
	_avatar_mat.set_shader_parameter("alpha_mult", VFXTuningConfig.get_float("avatar_alpha_mult"))
	_avatar_mat.set_shader_parameter("waist_cut_y", _avatar_rest_waist_y)
	_avatar_mat.set_shader_parameter("fade_band", clampf(VFXTuningConfig.get_float("avatar_fade_band"), 0.06, 0.65))
	_avatar_mat.set_shader_parameter("energy_speed", 2.2 + float(avatar_tier) * 0.45)

	# 3. Nhân bản nhẹ Mesh nửa thân trên dùng chung Skeleton3D của nhân vật (đồng bộ dáng & trang phục 100%)
	var src_meshes: Array[MeshInstance3D] = []
	_collect_character_body_meshes(_bound_model_root, src_meshes)
	var built_any: bool = false

	for src_mi in src_meshes:
		var ghost := MeshInstance3D.new()
		ghost.name = "PhapTuongGhost_" + src_mi.name
		ghost.mesh = src_mi.mesh
		if src_mi.skin != null:
			ghost.skin = src_mi.skin
		ghost.material_override = _avatar_mat
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost.extra_cull_margin = 1.6
		ghost.set_meta("phap_tuong_mesh", true)
		ghost.add_to_group("aura")
		_avatar_mesh_holder.add_child(ghost)
		if is_instance_valid(_bound_skeleton):
			ghost.skeleton = ghost.get_path_to(_bound_skeleton)
		built_any = true

	# Fallback an toàn nếu model không có mesh skinned
	if not built_any:
		_build_fallback_upper_silhouette()

	# 4. Làn linh khí hạt tròn mềm dâng lên ở vùng eo tan biến của Pháp Tướng (từ Hóa Thần trở lên; bỏ hạt CPU cho người khác trên Mobile để giữ 60 FPS!)
	var is_mob_rm: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	if avatar_tier >= 2 and not (remote_lite_mode and is_mob_rm):
		_avatar_waist_particles = CPUParticles3D.new()
		_avatar_waist_particles.name = "PhapTuongWaistMist"
		_avatar_waist_particles.emitting = true
		_avatar_waist_particles.amount = 6 + avatar_tier * 3
		_avatar_waist_particles.lifetime = 1.15
		_avatar_waist_particles.position = Vector3(0.0, 0.06, 0.0)
		_avatar_waist_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_avatar_waist_particles.emission_box_extents = Vector3(0.28 * _avatar_scale * 0.65, 0.08, 0.16)
		_avatar_waist_particles.direction = Vector3(0.0, 1.0, 0.0)
		_avatar_waist_particles.spread = 28.0
		_avatar_waist_particles.gravity = Vector3(0.0, 0.25, 0.0)
		_avatar_waist_particles.initial_velocity_min = 0.18
		_avatar_waist_particles.initial_velocity_max = 0.45
		_avatar_waist_particles.scale_amount_min = 0.025
		_avatar_waist_particles.scale_amount_max = 0.055
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.28, 0.78, 1.0])
		grad.colors = PackedColorArray([
			Color(1.0, 1.0, 1.0, 0.0),
			Color(1.0, 1.0, 1.0, 0.78),
			Color(1.0, 1.0, 1.0, 0.42),
			Color(1.0, 1.0, 1.0, 0.0)
		])
		_avatar_waist_particles.color_ramp = grad
		var mq := QuadMesh.new()
		mq.size = Vector2(1.0, 1.0)
		var mmat := ShaderMaterial.new()
		mmat.shader = _shader_mist_mote
		mmat.set_shader_parameter("glow_color", p_col.lerp(s_col, 0.3))
		mmat.set_shader_parameter("intensity", 1.15)
		mq.material = mmat
		_avatar_waist_particles.mesh = mq
		_avatar_waist_particles.set_meta("phap_tuong_root", true)
		_avatar_waist_particles.add_to_group("aura")
		_avatar_pivot.add_child(_avatar_waist_particles)

	_avatar_pivot.visible = VFXTuningConfig.get_bool("enable_phap_tuong")
	if is_instance_valid(_avatar_waist_particles):
		var mist_on: bool = _avatar_pivot.visible and VFXTuningConfig.get_bool("enable_phap_tuong_mist")
		_avatar_waist_particles.visible = mist_on
		_avatar_waist_particles.emitting = mist_on
	_sync_phap_tuong_transform(0.0)

func _build_fallback_upper_silhouette() -> void:
	# Hình khối nửa thân trên tối giản (ngực + vai + đầu) dùng khi model không có Skeleton3D
	var torso := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.24
	cm.bottom_radius = 0.12
	cm.height = 0.48
	cm.radial_segments = 16
	torso.mesh = cm
	torso.position = Vector3(0.0, _avatar_rest_waist_y + 0.26, 0.0)
	torso.material_override = _avatar_mat
	torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	torso.set_meta("phap_tuong_mesh", true)
	torso.add_to_group("aura")
	_avatar_mesh_holder.add_child(torso)

	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.13
	sm.height = 0.27
	head.mesh = sm
	head.position = Vector3(0.0, _avatar_rest_waist_y + 0.62, 0.0)
	head.material_override = _avatar_mat
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.set_meta("phap_tuong_mesh", true)
	head.add_to_group("aura")
	_avatar_mesh_holder.add_child(head)

func _sync_phap_tuong_transform(bob_y: float) -> void:
	if not is_instance_valid(_avatar_pivot) or not is_instance_valid(_bound_model_root):
		return
	if not _avatar_pivot.is_inside_tree() or not _bound_model_root.is_inside_tree():
		return

	# Cập nhật đúng độ cao eo thực tế của nhân vật (kể cả khi ngồi cưỡi thú hay tọa thiền)
	var live_waist_y: float = _avatar_rest_waist_y
	if is_instance_valid(_bound_skeleton) and _hips_bone_idx >= 0:
		live_waist_y = clampf(_bound_skeleton.get_bone_global_pose(_hips_bone_idx).origin.y, 0.42, 1.20)
	if is_instance_valid(_avatar_mesh_holder):
		_avatar_mesh_holder.position.y = -live_waist_y * _avatar_scale
	if is_instance_valid(_avatar_mat):
		_avatar_mat.set_shader_parameter("waist_cut_y", live_waist_y - 0.02)

	# Hướng mặt nhân vật theo mặt phẳng ngang (+Z là phía trước, -Z là phía sau lưng)
	var fwd: Vector3 = _bound_model_root.global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.BACK
	else:
		fwd = fwd.normalized()
	var up := Vector3.UP
	var right: Vector3 = up.cross(fwd).normalized()
	var upright_basis := Basis(right, up, fwd).orthonormalized()

	# Neo theo đúng tọa độ thế giới của xương lưng (BoneAttachment3D) hoặc fallback Model
	var anchor_pos: Vector3
	if is_instance_valid(_spine_attachment) and _spine_attachment.is_inside_tree():
		anchor_pos = _spine_attachment.global_position
	else:
		anchor_pos = _bound_model_root.global_position + Vector3(0.0, 1.18, 0.0)

	var desired_pos: Vector3 = anchor_pos - fwd * _avatar_back_dist + Vector3(0.0, _avatar_lift_y + bob_y, 0.0)
	_avatar_pivot.global_transform = Transform3D(upright_basis, desired_pos)

func _rebuild_visuals(style: Dictionary) -> void:
	_ensure_shaders()
	_clear_visuals()

	var p_col: Color = style["primary"]
	var s_col: Color = style["secondary"]
	var is_mob_v: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	var orb_count: int = int(style["orbs"])
	if remote_lite_mode and is_mob_v:
		orb_count = mini(orb_count, 3)
	var ground_tier: int = int(style["ground_ring"])
	var part_amt: int = 0 if (remote_lite_mode and is_mob_v) else (mini(int(style["particles"]), 8) if remote_lite_mode else int(style["particles"]))
	var light_e: float = 0.0 if (remote_lite_mode or SkillVFX3D.vfx_quality_level <= 0) else float(style["light"])

	# 1. PHÁP TƯỚNG NỬA NGƯỜI TRÊN DẠNG ÁNH SÁNG GẮN XƯƠNG LƯNG
	_rebuild_phap_tuong(style)

	# 2. ĐẠO CHÂU / KIM ĐAN / TINH THẠCH XOAY QUANH THÂN
	if orb_count > 0:
		_orb_pivot = Node3D.new()
		_orb_pivot.name = "OrbitRelicsPivot"
		_orb_pivot.position = Vector3(0.0, 1.12, 0.0)
		add_child(_orb_pivot)
		var orbit_r: float = 0.72 + minf(0.28, float(orb_count) * 0.03)
		for i in range(orb_count):
			var ang: float = (TAU / float(orb_count)) * float(i)
			var orb := MeshInstance3D.new()
			if orb_count >= 4 and (i % 2 == 1):
				var prism := PrismMesh.new()
				prism.size = Vector3(0.08, 0.19, 0.08)
				orb.mesh = prism
			else:
				var sph := SphereMesh.new()
				sph.radius = 0.062 if orb_count == 1 else 0.046
				sph.height = sph.radius * 2.0
				orb.mesh = sph
			var omat := StandardMaterial3D.new()
			var oc: Color = p_col if (i % 2 == 0) else s_col
			omat.albedo_color = Color(1.0, 0.99, 0.95, 0.92)
			omat.emission_enabled = true
			omat.emission = oc
			omat.emission_energy_multiplier = 2.4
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
		var g_sz: float = 1.55 + float(ground_tier) * 0.38
		gq.size = Vector2(g_sz, g_sz)
		g_mesh.mesh = gq
		g_mesh.rotation_degrees.x = -90.0
		var gmat := ShaderMaterial.new()
		gmat.shader = _shader_ground_lotus
		if ResourceLoader.exists("res://Assets/vfx/rune_formation_1024.png"):
			gmat.set_shader_parameter("rune_tex", load("res://Assets/vfx/rune_formation_1024.png"))
			gmat.set_shader_parameter("has_rune_tex", true)
		gmat.set_shader_parameter("primary_col", p_col)
		gmat.set_shader_parameter("secondary_col", s_col)
		gmat.set_shader_parameter("intensity", 1.15 + float(ground_tier) * 0.28)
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
		pm.initial_velocity_min = 0.60
		pm.initial_velocity_max = 1.25
		pm.gravity = Vector3(0.0, 0.15, 0.0)
		pm.scale_min = 0.03
		pm.scale_max = 0.065
		var grad := Gradient.new()
		grad.set_color(0, Color(p_col.r, p_col.g, p_col.b, 0.0))
		grad.add_point(0.25, Color(p_col.r, p_col.g, p_col.b, 0.80))
		grad.add_point(0.72, Color(s_col.r, s_col.g, s_col.b, 0.62))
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
		pmat.emission_energy_multiplier = 2.0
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
		_aura_light.omni_range = 2.2 + light_e * 1.1
		_aura_light.position = Vector3(0.0, 1.35, -0.35)
		add_child(_aura_light)

	if is_instance_valid(_orb_pivot):
		_orb_pivot.visible = VFXTuningConfig.get_bool("enable_realm_orbs")
	if is_instance_valid(_ground_pivot):
		_ground_pivot.visible = VFXTuningConfig.get_bool("enable_ground_lotus")
	if is_instance_valid(_particles):
		var rp_on: bool = VFXTuningConfig.get_bool("enable_realm_particles")
		_particles.visible = rp_on
		_particles.emitting = rp_on
	if is_instance_valid(_aura_light):
		_aura_light.visible = VFXTuningConfig.get_bool("enable_realm_light")
	if not _showcase_lod_visible:
		set_showcase_visible(false)

func _apply_overlay_materials(style: Dictionary, model_root: Node, weapon_root: Node) -> void:
	_ensure_shaders()
	var p_col: Color = style["primary"]
	var s_col: Color = style["secondary"]
	var body_rim: float = float(style["body_rim"]) if VFXTuningConfig.get_bool("enable_realm_body_rim") else 0.0
	var weapon_glow: float = float(style["weapon_glow"]) if VFXTuningConfig.get_bool("enable_realm_body_rim") else 0.0

	if body_rim > 0.01:
		if _body_rim_mat == null:
			_body_rim_mat = ShaderMaterial.new()
			_body_rim_mat.shader = _shader_rim
		_body_rim_mat.set_shader_parameter("rim_color", p_col)
		_body_rim_mat.set_shader_parameter("rim_secondary", s_col)
		_body_rim_mat.set_shader_parameter("intensity", body_rim)
		_body_rim_mat.set_shader_parameter("power", 3.6)
	if is_instance_valid(model_root):
		_set_mesh_overlay_recursive(model_root, _body_rim_mat if body_rim > 0.01 else null, weapon_root)

	if weapon_glow > 0.01:
		if _weapon_rim_mat == null:
			_weapon_rim_mat = ShaderMaterial.new()
			_weapon_rim_mat.shader = _shader_rim
		_weapon_rim_mat.set_shader_parameter("rim_color", p_col)
		_weapon_rim_mat.set_shader_parameter("rim_secondary", s_col)
		_weapon_rim_mat.set_shader_parameter("intensity", weapon_glow)
		_weapon_rim_mat.set_shader_parameter("power", 2.4)
	if is_instance_valid(weapon_root):
		_set_mesh_overlay_recursive(weapon_root, _weapon_rim_mat if weapon_glow > 0.01 else null, null)

func _set_mesh_overlay_recursive(node: Node, mat: Material, skip_branch: Node) -> void:
	if not is_instance_valid(node) or node == skip_branch:
		return
	if node is BoneAttachment3D or node.is_in_group("aura") or node.has_meta("phap_tuong_root"):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		# Không ghi đè hiệu ứng phát sáng cường hóa cấp cao (+5/+9/+12/+15) hay bóng X-Ray đang bật
		if not mi.has_meta("weapon_enhance_overlay") and not mi.has_meta("outfit_enhance_overlay") and not mi.has_meta("phap_tuong_mesh"):
			if mi.has_meta("_xray_applied"):
				mi.set_meta("_xray_prev_overlay", mat)
			else:
				mi.material_overlay = mat
	for c in node.get_children():
		_set_mesh_overlay_recursive(c, mat, skip_branch)

func _process(delta: float) -> void:
	if current_realm_index <= 0 or not is_visible_in_tree():
		return
	_time += delta

	# 1. Đồng bộ Pháp Tướng bám chặt xương lưng (kể cả khi cưỡi thú, bay, nhảy, xoay người)
	if is_instance_valid(_avatar_pivot):
		var bob_y: float = sin(_time * 1.95) * 0.042
		_sync_phap_tuong_transform(bob_y)

	# Đồng bộ độ cao yên thú (model_root.position) cho Đạo Châu, Hạt Linh Khí & Đèn Hào Quang
	var rider_offset: Vector3 = _bound_model_root.position if is_instance_valid(_bound_model_root) else Vector3.ZERO

	# 2. Xoay Đạo Châu / Kim Đan / Tinh Thạch quanh thân
	if is_instance_valid(_orb_pivot):
		_orb_pivot.position = rider_offset + Vector3(0.0, 1.12, 0.0)
		_orb_pivot.rotate_y(1.35 * delta)
		for i in range(_orbs.size()):
			if is_instance_valid(_orbs[i]):
				_orbs[i].position.y = sin(_time * 2.8 + float(i) * 1.45) * 0.16
				_orbs[i].rotate_y(2.0 * delta)

	if is_instance_valid(_particles):
		_particles.position = rider_offset + Vector3(0.0, 0.15, 0.0)

	if is_instance_valid(_aura_light):
		_aura_light.position = rider_offset + Vector3(0.0, 1.38, -0.35)

	# 3. Xoay Đài Sen / Đạo Vận dưới chân
	if is_instance_valid(_ground_pivot):
		_ground_pivot.rotate_y(-0.55 * delta)

	# 4. Dấu chân linh khí khi chạy (chỉ tạo cho nhân vật chính, bỏ qua trên Remote để tiết kiệm draw call khi đông người)
	if not remote_lite_mode and current_realm_index >= 3:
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
	mat.set_shader_parameter("intensity", 1.45 if current_realm_index >= 10 else 1.10)
	mat.set_shader_parameter("petals", 8.0 if current_realm_index >= 10 else 6.0)
	fx.material_override = mat
	world_parent.add_child(fx)
	fx.global_position = pos + Vector3(0.0, 0.05, 0.0)
	fx.scale = Vector3(0.45, 0.45, 0.45)

	var tw := fx.create_tween().set_parallel(true)
	tw.tween_property(fx, "scale", Vector3(1.35, 1.35, 1.35), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(a: float): mat.set_shader_parameter("intensity", a), 1.45 if current_realm_index >= 10 else 1.10, 0.0, 0.55)
	tw.chain().tween_callback(fx.queue_free)
