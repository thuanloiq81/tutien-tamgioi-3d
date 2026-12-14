class_name OutfitCape3D
extends RefCounted

# ==============================================================================
# HỆ THỐNG PHI PHONG (ÁO CHOÀNG 3D) GẮN TRỰC TIẾP VÀO XƯƠNG VAI & LƯNG TRÊN
# - Tự đọc Rest Pose của Skeleton3D (nam.glb / nu.glb) để bù trừ
#   góc nghiêng xương Spine2 / LeftShoulder / RightShoulder bằng ma trận nghịch đảo:
#       local_xform = bone_rest^-1 * anchor_world_rest
#   -> Luôn đứng thẳng, ôm gọn vai Nam lẫn vai Nữ, không lệch, không xuyên lưng.
# - Gắn 2 Hộ Kiên Khóa Vai (Pauldron + Linh Ngọc) trực tiếp vào mixamorig_LeftShoulder
#   & mixamorig_RightShoulder, còn Thân Phi Phong + Cổ Áo Đứng gắn vào mixamorig_Spine2
#   nên nhún theo nhịp thở, chạy nhảy, tung chiêu, tọa thiền và cưỡi thú mượt mà.
# - 6 dáng vạt Phi Phong Tiên Hiệp (imperial, swallowtail, tattered_demon,
#   phoenix_plume, battle_split, celestial_star) + shader lụa bay theo gió,
#   2 mặt khác màu (mặt ngoài gấm hoa văn / mặt trong lót lụa tương phản),
#   viền kim tuyến phát sáng & hiệu ứng ngân hà lấp lánh nhẹ cho Mobile GL Compatibility.
# ==============================================================================

const CAPE_SPINE_ATTACH_NAME: String = "OutfitCapeSpineAttach"
const CAPE_LEFT_ATTACH_NAME: String = "OutfitCapeLeftShoulderAttach"
const CAPE_RIGHT_ATTACH_NAME: String = "OutfitCapeRightShoulderAttach"

const SPINE_CANDIDATES: Array[String] = [
	"mixamorig_Spine2", "mixamorig:Spine2", "Spine2", "UpperChest", "Chest",
	"mixamorig_Spine1", "mixamorig:Spine1", "Spine1"
]
const LEFT_SHOULDER_CANDIDATES: Array[String] = [
	"mixamorig_LeftShoulder", "mixamorig:LeftShoulder", "LeftShoulder"
]
const RIGHT_SHOULDER_CANDIDATES: Array[String] = [
	"mixamorig_RightShoulder", "mixamorig:RightShoulder", "RightShoulder"
]
const LEFT_ARM_CANDIDATES: Array[String] = [
	"mixamorig_LeftArm", "mixamorig:LeftArm", "LeftArm"
]
const RIGHT_ARM_CANDIDATES: Array[String] = [
	"mixamorig_RightArm", "mixamorig:RightArm", "RightArm"
]
const NECK_CANDIDATES: Array[String] = [
	"mixamorig_Neck", "mixamorig:Neck", "Neck"
]

static var _cape_shader: Shader = null
static var _mote_shader: Shader = null
static var _mesh_cache: Dictionary = {}

static func _ensure_shaders() -> void:
	if _cape_shader == null:
		_cape_shader = Shader.new()
		_cape_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 outer_color : source_color = vec4(0.08, 0.09, 0.13, 1.0);
uniform vec4 inner_color : source_color = vec4(0.45, 0.07, 0.12, 1.0);
uniform vec4 trim_color : source_color = vec4(1.0, 0.82, 0.28, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);

uniform float metallic_val : hint_range(0.0, 1.0) = 0.22;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.48;
uniform float wind_strength : hint_range(0.0, 3.0) = 1.0;
uniform float glow_intensity : hint_range(0.0, 3.0) = 0.95;
uniform float starfield_amount : hint_range(0.0, 1.0) = 0.0;
uniform float pattern_mode = 0.0;

float _hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void vertex() {
	// Khóa cứng phần cổ/vai (UV.y = 0) vào xương vai, chỉ cho thân & vạt dưới bay mượt
	float pin = smoothstep(0.03, 0.28, UV.y);
	float hem = pow(clamp(UV.y, 0.0, 1.0), 1.45);
	float t = TIME * (1.85 + wind_strength * 0.65);

	float wave1 = sin(t - UV.y * 5.2 + (UV.x - 0.5) * 3.4);
	float wave2 = cos(t * 1.45 - UV.y * 8.4 - (UV.x - 0.5) * 5.0) * 0.45;
	float edge_flutter = sin(t * 2.1 - UV.y * 6.5) * abs(UV.x - 0.5) * 1.4;

	float w_amp = 0.042 * wind_strength * pin;
	// Đẩy lùi nhẹ ra sau (-Z) theo gió để không bao giờ cắt vào lưng/chân hay thú cưỡi
	VERTEX.z -= (0.025 + 0.045 * wind_strength) * hem + (wave1 + wave2) * w_amp;
	VERTEX.x += (wave1 * 0.55 + edge_flutter * 0.5) * w_amp * 0.72;
	VERTEX.y += (wave2 * 0.28 + 0.018 * wind_strength) * hem;
}

void fragment() {
	vec2 uv = UV;
	float edge_x = min(uv.x, 1.0 - uv.x);
	float dist_hem = 1.0 - uv.y;

	// Hoa văn gấm Tiên Hiệp chạy dọc theo viền & vạt dưới
	float outer_border = 1.0 - smoothstep(0.032, 0.068, edge_x);
	float inner_line = smoothstep(0.022, 0.0, abs(edge_x - 0.095)) * 0.75;
	float hem_border = 1.0 - smoothstep(0.045, 0.115, dist_hem);
	float hem_filigree = smoothstep(0.018, 0.0, abs(dist_hem - 0.145 + sin(uv.x * 31.4159) * 0.018)) * 0.82;
	float collar_trim = 1.0 - smoothstep(0.025, 0.065, uv.y);

	// Hoa văn đạo văn ở tâm lưng phi phong
	vec2 c_uv = vec2((uv.x - 0.5) * 2.0, (uv.y - 0.42) * 2.4);
	float c_r = length(c_uv);
	float c_ang = atan(c_uv.y, c_uv.x);
	float crest_ring = smoothstep(0.035, 0.0, abs(c_r - 0.34)) * 0.65;
	float crest_petal = smoothstep(0.04, 0.0, abs(c_r - (0.21 + 0.08 * cos(c_ang * 6.0)))) * 0.72;
	float crest_mask = clamp(crest_ring + crest_petal, 0.0, 1.0) * smoothstep(0.15, 0.25, uv.y) * smoothstep(0.82, 0.65, uv.y);

	// Nếp dệt gấm chìm tinh tế
	float damask = sin(uv.x * 48.0 + sin(uv.y * 22.0) * 1.4) * sin(uv.y * 36.0) * 0.045;

	float trim_mask = clamp(outer_border + inner_line + hem_border + hem_filigree + collar_trim * 0.85, 0.0, 1.0);
	vec3 base_fabric = FRONT_FACING ? outer_color.rgb : inner_color.rgb;
	base_fabric = clamp(base_fabric + vec3(damask), vec3(0.0), vec3(1.5));

	// Mặt ngoài có hoa văn đạo ấn & viền kim tuyến nổi bật hơn mặt lót trong
	float crest_w = FRONT_FACING ? crest_mask * 0.78 : crest_mask * 0.22;
	vec3 col = mix(base_fabric, trim_color.rgb, clamp(trim_mask * (FRONT_FACING ? 0.92 : 0.55) + crest_w, 0.0, 1.0));

	// Hiệu ứng Ngân Hà / Sao Lấp Lánh cho các bộ Tinh Hà & Hỗn Độn
	float star_glow = 0.0;
	if (starfield_amount > 0.01 && FRONT_FACING) {
		vec2 grid = floor(uv * vec2(26.0, 42.0));
		vec2 fuv = fract(uv * vec2(26.0, 42.0)) - 0.5;
		float rnd = _hash21(grid);
		if (rnd > 0.84) {
			float twinkle = 0.45 + 0.55 * sin(TIME * (2.5 + rnd * 5.0) + rnd * 40.0);
			float dot_s = smoothstep(0.24, 0.03, length(fuv));
			star_glow = dot_s * twinkle * starfield_amount;
			col = mix(col, vec3(0.88, 0.96, 1.0), star_glow * 0.85);
		}
		float nebula = (0.5 + 0.5 * sin(uv.x * 7.0 + uv.y * 5.0 - TIME * 0.45)) * smoothstep(0.2, 0.85, uv.y);
		col += glow_color.rgb * nebula * 0.14 * starfield_amount;
	}

	// Luồng linh khí chạy dọc viền phi phong
	float flow = 0.65 + 0.35 * sin(uv.y * 10.0 - TIME * 2.6 + uv.x * 4.0);
	float fresnel = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);

	ALBEDO = col;
	METALLIC = mix(metallic_val, 0.82, trim_mask * 0.85 + crest_w * 0.5);
	ROUGHNESS = mix(roughness_val, 0.24, trim_mask * 0.85 + crest_w * 0.5);

	vec3 em = glow_color.rgb * (
		(trim_mask * 0.42 + crest_w * 0.52) * flow
		+ fresnel * 0.26
		+ star_glow * 1.45
	) * glow_intensity;
	EMISSION = em;
}
"""
	if _mote_shader == null:
		_mote_shader = Shader.new()
		_mote_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 glow_color : source_color = vec4(1.0, 0.88, 0.45, 1.0);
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
	float core = exp(-d * d * 7.5);
	float soft = pow(clamp(1.0 - d, 0.0, 1.0), 2.4) * 0.45;
	ALBEDO = mix(glow_color.rgb, vec3(1.0), core * 0.5) * intensity;
	ALPHA = clamp((core + soft) * COLOR.a, 0.0, 1.0);
}
"""

static func _find_skeleton(node: Node) -> Skeleton3D:
	if not is_instance_valid(node):
		return null
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		if c is BoneAttachment3D:
			continue
		var found := _find_skeleton(c)
		if found:
			return found
	return null

static func _find_first_bone(skel: Skeleton3D, names: Array[String]) -> int:
	if not is_instance_valid(skel):
		return -1
	for bn in names:
		var idx := skel.find_bone(bn)
		if idx >= 0:
			return idx
	return -1

static func remove_cape(model_root: Node) -> void:
	if not is_instance_valid(model_root):
		return
	var skel := _find_skeleton(model_root)
	var containers: Array[Node] = [model_root]
	if is_instance_valid(skel):
		containers.append(skel)
	for parent in containers:
		for nm in [CAPE_SPINE_ATTACH_NAME, CAPE_LEFT_ATTACH_NAME, CAPE_RIGHT_ATTACH_NAME]:
			var existing := parent.get_node_or_null(nm)
			if is_instance_valid(existing):
				parent.remove_child(existing)
				existing.queue_free()

static func apply_cape(model_root: Node, preset: Dictionary) -> void:
	if not is_instance_valid(model_root):
		return
	remove_cape(model_root)

	if not VFXTuningConfig.get_bool("enable_cape"):
		return
	var cape_cfg: Dictionary = preset.get("cape", {})
	if cape_cfg.is_empty():
		return

	_ensure_shaders()
	var skel := _find_skeleton(model_root)
	if not is_instance_valid(skel):
		return

	var spine_idx := _find_first_bone(skel, SPINE_CANDIDATES)
	if spine_idx < 0:
		return
	var l_sh_idx := _find_first_bone(skel, LEFT_SHOULDER_CANDIDATES)
	var r_sh_idx := _find_first_bone(skel, RIGHT_SHOULDER_CANDIDATES)
	var l_arm_idx := _find_first_bone(skel, LEFT_ARM_CANDIDATES)
	var r_arm_idx := _find_first_bone(skel, RIGHT_ARM_CANDIDATES)
	var neck_idx := _find_first_bone(skel, NECK_CANDIDATES)

	var spine_rest := skel.get_bone_global_rest(spine_idx)
	var l_arm_pos: Vector3 = skel.get_bone_global_rest(l_arm_idx).origin if l_arm_idx >= 0 else (spine_rest.origin + Vector3(0.16, 0.0, -0.02))
	var r_arm_pos: Vector3 = skel.get_bone_global_rest(r_arm_idx).origin if r_arm_idx >= 0 else (spine_rest.origin + Vector3(-0.16, 0.0, -0.02))
	var neck_pos: Vector3 = skel.get_bone_global_rest(neck_idx).origin if neck_idx >= 0 else (spine_rest.origin + Vector3(0.0, 0.08, 0.0))

	# Tự động đo độ rộng vai thực tế (Nam ~0.18m, Nữ ~0.12m) để Phi Phong ôm vai hoàn hảo
	var shoulder_half_w: float = clampf(absf(l_arm_pos.x - r_arm_pos.x) * 0.5, 0.115, 0.215)
	var center_x: float = (l_arm_pos.x + r_arm_pos.x) * 0.5
	var shoulder_y: float = (l_arm_pos.y + r_arm_pos.y) * 0.5
	var collar_y: float = lerpf(shoulder_y, neck_pos.y, 0.58) + VFXTuningConfig.get_float("cape_y_offset")
	var collar_z: float = minf(l_arm_pos.z, r_arm_pos.z) - 0.068 + VFXTuningConfig.get_float("cape_z_offset")

	var cape_scale: float = clampf(VFXTuningConfig.get_float("cape_scale"), 0.55, 1.80)
	var len_mult: float = clampf(VFXTuningConfig.get_float("cape_length_mult"), 0.60, 1.65)
	var wid_mult: float = clampf(VFXTuningConfig.get_float("cape_width_mult"), 0.65, 1.65)
	var wind_mult: float = clampf(VFXTuningConfig.get_float("cape_wind_mult"), 0.0, 2.5)
	var glow_mult: float = clampf(VFXTuningConfig.get_float("cape_glow_mult"), 0.0, 2.5)

	var style_name: String = str(cape_cfg.get("style", "imperial"))
	var base_len: float = float(cape_cfg.get("length", 1.06)) * len_mult * cape_scale
	var top_half_w: float = shoulder_half_w * 1.18 * wid_mult * cape_scale
	var bot_half_w: float = shoulder_half_w * float(cape_cfg.get("flare", 2.30)) * wid_mult * cape_scale

	# 1. Gắn Thân Phi Phong + Cổ Áo Đứng vào xương lưng trên (mixamorig_Spine2) với bù trừ rest-basis
	var spine_ba := BoneAttachment3D.new()
	spine_ba.name = CAPE_SPINE_ATTACH_NAME
	spine_ba.bone_name = skel.get_bone_name(spine_idx)
	spine_ba.override_pose = false
	spine_ba.set_meta("is_outfit_cape", true)
	spine_ba.add_to_group("aura")
	skel.add_child(spine_ba)

	var anchor := Node3D.new()
	anchor.name = "CapeAnchor"
	anchor.set_meta("is_outfit_cape", true)
	var target_rest := Transform3D(Basis.IDENTITY, Vector3(center_x, collar_y, collar_z))
	anchor.transform = spine_rest.affine_inverse() * target_rest
	spine_ba.add_child(anchor)

	var cape_mesh := _get_or_build_cape_mesh(style_name, top_half_w, bot_half_w, base_len)
	var cape_mi := MeshInstance3D.new()
	cape_mi.name = "CapeClothMesh"
	cape_mi.mesh = cape_mesh
	cape_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cape_mi.set_meta("is_outfit_cape", true)

	var mat := ShaderMaterial.new()
	mat.shader = _cape_shader
	mat.set_shader_parameter("outer_color", cape_cfg.get("outer", Color(0.08, 0.09, 0.13)))
	mat.set_shader_parameter("inner_color", cape_cfg.get("inner", Color(0.45, 0.08, 0.14)))
	mat.set_shader_parameter("trim_color", cape_cfg.get("trim", preset.get("trim", Color(1.0, 0.82, 0.28))))
	mat.set_shader_parameter("glow_color", cape_cfg.get("glow", preset.get("trim", Color(1.0, 0.85, 0.35))))
	mat.set_shader_parameter("metallic_val", float(cape_cfg.get("metallic", 0.22)))
	mat.set_shader_parameter("roughness_val", float(cape_cfg.get("roughness", 0.46)))
	mat.set_shader_parameter("wind_strength", float(cape_cfg.get("wind", 1.0)) * wind_mult)
	mat.set_shader_parameter("glow_intensity", float(cape_cfg.get("glow_intensity", 0.95)) * glow_mult)
	mat.set_shader_parameter("starfield_amount", float(cape_cfg.get("starfield", 0.0)))
	cape_mi.material_override = mat
	anchor.add_child(cape_mi)

	# Cổ áo đứng vương giả ôm sau gáy (Upturned Xianxia Collar Arch)
	var collar_mi := MeshInstance3D.new()
	collar_mi.name = "CapeNobleCollar"
	collar_mi.mesh = _build_collar_mesh(top_half_w * 0.92, 0.075 * cape_scale)
	collar_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	collar_mi.set_meta("is_outfit_cape", true)
	var collar_mat := StandardMaterial3D.new()
	collar_mat.albedo_color = cape_cfg.get("outer", Color(0.10, 0.10, 0.14))
	collar_mat.metallic = 0.65
	collar_mat.roughness = 0.28
	collar_mat.emission_enabled = true
	collar_mat.emission = cape_cfg.get("trim", Color(1.0, 0.82, 0.30))
	collar_mat.emission_energy_multiplier = 0.32 * glow_mult
	collar_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	collar_mi.material_override = collar_mat
	anchor.add_child(collar_mi)

	# 2. Gắn 2 Hộ Kiên Khóa Vai (Pauldron + Linh Ngọc Phát Sáng) trực tiếp vào xương vai Trái & Phải
	if VFXTuningConfig.get_bool("show_cape_pauldrons"):
		var trim_c: Color = cape_cfg.get("trim", Color(1.0, 0.84, 0.32))
		var glow_c: Color = cape_cfg.get("glow", trim_c)
		var outer_c: Color = cape_cfg.get("outer", Color(0.12, 0.12, 0.16))
		var sh_span: float = shoulder_half_w * 0.88
		var sh_y: float = lerpf(shoulder_y, neck_pos.y, 0.56) + 0.012 + VFXTuningConfig.get_float("cape_y_offset")
		var sh_z: float = lerpf(l_arm_pos.z, collar_z, 0.38) + VFXTuningConfig.get_float("cape_z_offset") * 0.5

		if l_sh_idx >= 0:
			_attach_shoulder_pauldron(
				skel, l_sh_idx, CAPE_LEFT_ATTACH_NAME, 1.0,
				Vector3(center_x + sh_span, sh_y, sh_z),
				cape_scale * clampf(shoulder_half_w / 0.165, 0.72, 1.15),
				outer_c, trim_c, glow_c, glow_mult
			)
		if r_sh_idx >= 0:
			_attach_shoulder_pauldron(
				skel, r_sh_idx, CAPE_RIGHT_ATTACH_NAME, -1.0,
				Vector3(center_x - sh_span, sh_y, sh_z),
				cape_scale * clampf(shoulder_half_w / 0.165, 0.72, 1.15),
				outer_c, trim_c, glow_c, glow_mult
			)

	# 3. Hạt linh quang lơ lửng nhẹ sau Phi Phong (tắt trên Mobile / VFX thấp để bảo vệ FPS khi đông người!)
	var is_mob_cape: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	if not is_mob_cape and SkillVFX3D.vfx_quality_level > 0 and VFXTuningConfig.get_bool("show_cape_motes") and bool(cape_cfg.get("motes", false)) and glow_mult > 0.05:
		var pts := CPUParticles3D.new()
		pts.name = "CapeSpiritMotes"
		pts.set_meta("is_outfit_cape", true)
		pts.position = Vector3(0.0, -base_len * 0.52, -0.22)
		pts.amount = 10
		pts.lifetime = 1.65
		pts.preprocess = 0.8
		pts.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		pts.emission_box_extents = Vector3(bot_half_w * 0.65, base_len * 0.38, 0.08)
		pts.direction = Vector3(0.0, 0.45, -0.85)
		pts.spread = 28.0
		pts.gravity = Vector3(0.0, 0.25, -0.18)
		pts.initial_velocity_min = 0.18
		pts.initial_velocity_max = 0.48
		pts.scale_amount_min = 0.032
		pts.scale_amount_max = 0.072

		var grad := Gradient.new()
		grad.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
		grad.add_point(0.25, Color(1.0, 1.0, 1.0, 0.92))
		grad.add_point(0.75, Color(1.0, 1.0, 1.0, 0.65))
		grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		pts.color_ramp = grad

		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 1.0)
		var pm := ShaderMaterial.new()
		pm.shader = _mote_shader
		pm.set_shader_parameter("glow_color", cape_cfg.get("glow", Color(1.0, 0.86, 0.4)))
		pm.set_shader_parameter("intensity", 1.15 * glow_mult)
		qm.material = pm
		pts.mesh = qm
		anchor.add_child(pts)

static func _attach_shoulder_pauldron(
	skel: Skeleton3D,
	bone_idx: int,
	attach_name: String,
	side_sign: float,
	world_rest_pos: Vector3,
	sc: float,
	outer_col: Color,
	trim_col: Color,
	glow_col: Color,
	glow_mult: float
) -> void:
	var ba := BoneAttachment3D.new()
	ba.name = attach_name
	ba.bone_name = skel.get_bone_name(bone_idx)
	ba.override_pose = false
	ba.set_meta("is_outfit_cape", true)
	ba.add_to_group("aura")
	skel.add_child(ba)

	var bone_rest := skel.get_bone_global_rest(bone_idx)
	var holder := Node3D.new()
	holder.name = "ShoulderClaspHolder"
	holder.set_meta("is_outfit_cape", true)
	var target_basis := Basis.from_euler(Vector3(0.08, side_sign * -0.18, side_sign * -0.26))
	var target_rest := Transform3D(target_basis, world_rest_pos)
	holder.transform = bone_rest.affine_inverse() * target_rest
	holder.scale = Vector3.ONE * sc
	ba.add_child(holder)

	# Bản giáp vai cong 2 tầng (Metallic Xianxia Pauldron)
	var plate_mat := StandardMaterial3D.new()
	plate_mat.albedo_color = outer_col.lerp(trim_col, 0.35)
	plate_mat.metallic = 0.78
	plate_mat.roughness = 0.24
	plate_mat.emission_enabled = true
	plate_mat.emission = trim_col
	plate_mat.emission_energy_multiplier = 0.22 * glow_mult

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = trim_col
	trim_mat.metallic = 0.90
	trim_mat.roughness = 0.18
	trim_mat.emission_enabled = true
	trim_mat.emission = glow_col
	trim_mat.emission_energy_multiplier = 0.55 * glow_mult

	var gem_mat := StandardMaterial3D.new()
	gem_mat.albedo_color = glow_col.lightened(0.25)
	gem_mat.metallic = 0.15
	gem_mat.roughness = 0.08
	gem_mat.emission_enabled = true
	gem_mat.emission = glow_col
	gem_mat.emission_energy_multiplier = 1.65 * glow_mult

	var main_plate := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.068
	pm.height = 0.046
	pm.radial_segments = 14
	pm.rings = 6
	main_plate.mesh = pm
	main_plate.scale = Vector3(1.18, 0.58, 1.38)
	main_plate.material_override = plate_mat
	main_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(main_plate)

	# Khung viền kim loại nhọn hướng ra vai ngoài
	var crest := MeshInstance3D.new()
	var cm := PrismMesh.new()
	cm.size = Vector3(0.055, 0.030, 0.125)
	crest.mesh = cm
	crest.position = Vector3(side_sign * 0.042, 0.018, -0.01)
	crest.rotation_degrees = Vector3(0.0, 0.0, side_sign * -24.0)
	crest.material_override = trim_mat
	crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(crest)

	# Linh Ngọc phát sáng gắn mặt khóa trước vai
	var gem := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.022
	gm.height = 0.044
	gm.radial_segments = 10
	gm.rings = 5
	gem.mesh = gm
	gem.position = Vector3(side_sign * 0.012, 0.012, 0.045)
	gem.scale = Vector3(0.85, 1.12, 0.55)
	gem.material_override = gem_mat
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(gem)

static func _get_or_build_cape_mesh(style_name: String, top_half_w: float, bot_half_w: float, length: float) -> ArrayMesh:
	var key := "%s_%.3f_%.3f_%.3f" % [style_name, top_half_w, bot_half_w, length]
	if _mesh_cache.has(key):
		return _mesh_cache[key]

	const NX: int = 18
	const NY: int = 20
	var cols: int = NX + 1
	var rows: int = NY + 1

	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	verts.resize(cols * rows)
	uvs.resize(cols * rows)
	normals.resize(cols * rows)

	for iy in range(rows):
		var v: float = float(iy) / float(NY)
		var v_curve: float = pow(v, 0.85)
		var half_w: float = lerpf(top_half_w, bot_half_w, v_curve)

		for ix in range(cols):
			var u: float = float(ix) / float(NX)
			var s: float = (u - 0.5) * 2.0 # -1.0 (phải) -> +1.0 (trái)
			var abs_s: float = absf(s)

			# Tính độ dài vạt theo 6 dáng Tiên Hiệp riêng biệt
			var hem_len_factor: float = 1.0
			match style_name:
				"imperial":
					# Dáng Đế Vương: vạt rộng bề thế, chính giữa hơi dài vương giả
					hem_len_factor = 1.04 - 0.10 * pow(abs_s, 1.8)
				"swallowtail":
					# Dáng Đuôi Én Kiếm Tiên / Tiên Cơ: xẻ chữ V sâu thanh thoát ở giữa, 2 vạt nhọn bay dài
					hem_len_factor = 0.66 + 0.42 * pow(abs_s, 1.15) - 0.14 * pow(maxf(0.0, abs_s - 0.72) / 0.28, 2.0)
				"tattered_demon":
					# Dáng Ma Tôn / Minh Vương: 5 mũi vạt sắc nhọn răng cưa đậm chất ma đạo
					var spikes: float = absf(sin(u * PI * 4.0))
					hem_len_factor = 0.78 + 0.28 * spikes - 0.08 * abs_s
				"phoenix_plume":
					# Dáng Phượng Vũ / Thần Đế: 3 vạt lông phượng (vạt giữa uy phong + 2 cánh bên uốn dài)
					var center_plume: float = exp(-pow(s * 3.1, 2.0)) * 0.16
					var wing_plumes: float = exp(-pow((abs_s - 0.74) * 3.6, 2.0)) * 0.22
					hem_len_factor = 0.82 + center_plume + wing_plumes
				"battle_split":
					# Dáng Chiến Thần: xẻ đôi mạnh ở giữa, 2 vạt vát góc chiến giáp
					var cleft: float = exp(-pow(s * 6.5, 2.0)) * 0.28
					hem_len_factor = 1.02 - cleft - 0.12 * pow(abs_s, 2.0)
				"celestial_star":
					# Dáng Tinh Hà Đạo Tôn: dải cong bán nguyệt mềm mại, vạt giữa dài như dải ngân hà
					hem_len_factor = 1.08 - 0.22 * pow(abs_s, 1.4) + 0.05 * cos(u * PI * 6.0)

			var local_len: float = length * lerpf(1.0, hem_len_factor, pow(v, 1.3))
			var x: float = s * half_w
			var y: float = -v * local_len
			# Đỉnh vai hơi cong ôm ra trước ở 2 mép vai; thân phi phong vồng nhẹ ra sau (-Z) tránh cắt lưng/thú cưỡi
			var shoulder_wrap_z: float = (0.045 * pow(abs_s, 1.6)) * (1.0 - smoothstep(0.0, 0.35, v))
			var drape_back_z: float = -0.020 - v * 0.21 - pow(v, 1.85) * 0.14
			var pleat_z: float = sin(u * PI * 5.0) * 0.020 * v
			var arch_z: float = -0.032 * (1.0 - abs_s * abs_s) * smoothstep(0.05, 0.45, v)
			var z: float = shoulder_wrap_z + drape_back_z + pleat_z + arch_z

			var idx := iy * cols + ix
			verts[idx] = Vector3(x, y, z)
			uvs[idx] = Vector2(u, v)
			normals[idx] = Vector3(0.0, 0.0, -1.0)

	# Tạo tam giác (winding thuận chiều kim đồng hồ khi nhìn từ sau lưng -Z -> FRONT_FACING = mặt ngoài!)
	for iy in range(NY):
		for ix in range(NX):
			var i0 := iy * cols + ix
			var i1 := i0 + 1
			var i2 := (iy + 1) * cols + ix
			var i3 := i2 + 1
			indices.append(i0)
			indices.append(i2)
			indices.append(i1)
			indices.append(i1)
			indices.append(i2)
			indices.append(i3)

	# Tính Smooth Normals chính xác hướng ra mặt ngoài (-Z)
	var acc_n := PackedVector3Array()
	acc_n.resize(cols * rows)
	for i in range(acc_n.size()):
		acc_n[i] = Vector3.ZERO
	for ti in range(0, indices.size(), 3):
		var a := indices[ti]
		var b := indices[ti + 1]
		var c := indices[ti + 2]
		var fn := (verts[c] - verts[a]).cross(verts[b] - verts[a])
		acc_n[a] += fn
		acc_n[b] += fn
		acc_n[c] += fn
	for i in range(acc_n.size()):
		var n := acc_n[i]
		normals[i] = n.normalized() if n.length_squared() > 0.00001 else Vector3(0.0, 0.0, -1.0)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _mesh_cache.size() > 64:
		_mesh_cache.clear()
	_mesh_cache[key] = am
	return am

static func _build_collar_mesh(half_w: float, height: float) -> ArrayMesh:
	const SEG: int = 12
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for i in range(SEG + 1):
		var u: float = float(i) / float(SEG)
		var s: float = (u - 0.5) * 2.0
		var abs_s: float = absf(s)
		var x: float = s * half_w * 0.78
		var z_base: float = -0.025 + 0.055 * pow(abs_s, 1.6)
		var h_cur: float = height * (1.0 - 0.55 * pow(abs_s, 1.7))

		verts.append(Vector3(x, -0.010, z_base))
		normals.append(Vector3(s * 0.25, 0.2, -0.95).normalized())
		uvs.append(Vector2(u, 1.0))

		verts.append(Vector3(x * 1.08, h_cur, z_base - 0.024))
		normals.append(Vector3(s * 0.25, 0.3, -0.92).normalized())
		uvs.append(Vector2(u, 0.0))

	for i in range(SEG):
		var a := i * 2
		var b := a + 1
		var c := a + 2
		var d := a + 3
		indices.append(a); indices.append(c); indices.append(b)
		indices.append(b); indices.append(c); indices.append(d)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am
