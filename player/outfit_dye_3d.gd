class_name OutfitDye3D
extends RefCounted

# ==============================================================================
# HỆ THỐNG NHUỘM TRANG PHỤC CHUẨN RGB MASK (100% KHÔNG LEM DA MẶT / TÓC / GIÀY)
# - Đọc ảnh Mask RGB (res://assets_3d/masks/<ten_nhan_vat>_mask.png):
#     R = Áo chính | G = Quần / Áo lót | B = Viền / Hộ uyển / Đai lưng | Đen = Da & Tóc
# - Bộ cân bằng sáng thích ứng (Adaptive Luminance) giúp cả áo gốc tối màu lẫn sáng màu
#   đều lên chuẩn 100% tông màu rực rỡ mà vẫn giữ nguyên nếp gấp vải & Normal/ORM Map.
# ==============================================================================

const OUTFIT_PRESETS: Array[Dictionary] = [
	{"name": "Nguyên Bản (Mặc Định)", "main": Color(1.00, 1.00, 1.00), "sub": Color(1.00, 1.00, 1.00), "trim": Color(1.00, 0.85, 0.35), "enabled": false},
	# 1. ĐỎ RỰC — Xích Diễm Thần Bào
	{"name": "1. Xích Diễm Thần Bào (Đỏ Rực)",     "main": Color(0.96, 0.09, 0.13), "sub": Color(0.13, 0.12, 0.15), "trim": Color(1.00, 0.82, 0.20), "enabled": true},
	# 2. VÀNG RÒNG — Hoàng Kim Đế Y
	{"name": "2. Hoàng Kim Đế Y (Vàng Ròng)",      "main": Color(1.00, 0.76, 0.06), "sub": Color(0.96, 0.93, 0.84), "trim": Color(0.82, 0.24, 0.10), "enabled": true},
	# 3. XANH BĂNG — Hàn Băng Tiên Y
	{"name": "3. Hàn Băng Tiên Y (Xanh Băng)",     "main": Color(0.05, 0.76, 1.00), "sub": Color(0.94, 0.98, 1.00), "trim": Color(0.76, 0.92, 1.00), "enabled": true},
	# 4. TÍM HUYỀN — Tử Cực Huyền Bào
	{"name": "4. Tử Cực Huyền Bào (Tím Huyền)",    "main": Color(0.62, 0.12, 0.98), "sub": Color(0.15, 0.11, 0.28), "trim": Color(1.00, 0.86, 0.38), "enabled": true},
	# 5. XANH LỤC BẢO — Bích Ngọc Thanh Sam
	{"name": "5. Bích Ngọc Thanh Sam (Xanh Lục)",  "main": Color(0.06, 0.82, 0.42), "sub": Color(0.92, 0.96, 0.88), "trim": Color(0.98, 0.80, 0.22), "enabled": true},
	# 6. HỒNG ĐÀO — Đào Hoa Tiên Y
	{"name": "6. Đào Hoa Tiên Y (Hồng Đào)",       "main": Color(0.98, 0.22, 0.64), "sub": Color(0.98, 0.93, 0.96), "trim": Color(1.00, 0.78, 0.48), "enabled": true},
	# 7. CAM LỬA — Liệt Hỏa Phượng Y
	{"name": "7. Liệt Hỏa Phượng Y (Cam Lửa)",     "main": Color(1.00, 0.38, 0.04), "sub": Color(0.17, 0.13, 0.12), "trim": Color(1.00, 0.90, 0.22), "enabled": true},
	# 8. TRẮNG BẠCH KIM — Tuyết Ngân Thánh Y
	{"name": "8. Tuyết Ngân Thánh Y (Bạch Kim)",   "main": Color(0.96, 0.98, 1.00), "sub": Color(0.15, 0.24, 0.44), "trim": Color(0.35, 0.90, 1.00), "enabled": true},
]

# Màu nhuộm mặc định đặc trưng theo từng Hệ Phái (tách biệt rõ 6 hệ trên 2 model chuẩn 66 bone)
const CLASS_DEFAULT_DYE: Dictionary = {
	"Kiếm Tu": 8,    # 8. Tuyết Ngân Thánh Y (Bạch Kim)
	"Pháp Tu": 3,    # 3. Hàn Băng Tiên Y (Xanh Băng)
	"Thể Tu": 1,     # 1. Xích Diễm Thần Bào (Đỏ Rực)
	"Luyện Khí": 2,  # 2. Hoàng Kim Đế Y (Vàng Ròng)
	"Luyện Đan": 5,  # 5. Bích Ngọc Thanh Sam (Xanh Lục)
	"Trận Pháp": 4,  # 4. Tử Cực Huyền Bào (Tím Huyền)
}

static func get_class_default_dye(cls_name: String) -> int:
	if "Trận" in cls_name:
		return CLASS_DEFAULT_DYE["Trận Pháp"]
	if "Pháp" in cls_name:
		return CLASS_DEFAULT_DYE["Pháp Tu"]
	if "Thể" in cls_name:
		return CLASS_DEFAULT_DYE["Thể Tu"]
	if "Khí" in cls_name:
		return CLASS_DEFAULT_DYE["Luyện Khí"]
	if "Đan" in cls_name:
		return CLASS_DEFAULT_DYE["Luyện Đan"]
	return CLASS_DEFAULT_DYE["Kiếm Tu"]

static var _dye_shader: Shader = null

static func _ensure_shader() -> void:
	if _dye_shader != null:
		return
	_dye_shader = Shader.new()
	_dye_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : hint_default_black, filter_linear, repeat_disable;

uniform bool has_normal = false;
uniform bool has_orm = false;
uniform bool protect_skin = true;
uniform float dye_strength : hint_range(0.0, 1.0) = 0.0;
uniform float dye_brightness : hint_range(0.4, 2.0) = 1.0;
uniform vec3 dye_tint = vec3(1.0, 1.0, 1.0);
uniform vec4 main_color : source_color = vec4(1.0);
uniform vec4 sub_color : source_color = vec4(1.0);
uniform vec4 trim_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform float base_roughness = 0.85;
uniform float base_metallic = 0.0;

vec3 _rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

void fragment() {
	vec4 base = texture(albedo_tex, UV);
	vec3 m = texture(mask_tex, UV).rgb;
	vec3 final_col = base.rgb;

	if (dye_strength > 0.01) {
		float skin_guard = 1.0;
		if (protect_skin) {
			vec3 hsv = _rgb2hsv(base.rgb);
			// Bảo vệ lớp 2 cho vùng da người (tông đào/be sáng R > G > B) khỏi lem viền nén VRAM/UV
			float is_peach_hue = step(0.010, hsv.x) * (1.0 - step(0.108, hsv.x));
			float is_skin_sat  = smoothstep(0.08, 0.14, hsv.y) * (1.0 - smoothstep(0.46, 0.56, hsv.y));
			float is_skin_val  = smoothstep(0.42, 0.52, hsv.z);
			float is_rgb_skin  = step(base.g, base.r) * step(base.b, base.g + 0.02);
			float skin_factor  = clamp(is_peach_hue * is_skin_sat * is_skin_val * is_rgb_skin, 0.0, 1.0);
			skin_guard = 1.0 - skin_factor;
		}

		float lum = dot(base.rgb, vec3(0.299, 0.587, 0.114));
		// Cân bằng sáng thích ứng: dù vải gốc tối (0.15) hay trắng (0.85) vẫn lên màu rực rỡ & giữ trọn nếp gấp!
		float shade_main = clamp(mix(0.64, 1.24, smoothstep(0.05, 0.78, lum)) + (lum - 0.38) * 0.28, 0.22, 1.38);
		float shade_sub  = clamp(mix(0.60, 1.20, smoothstep(0.05, 0.80, lum)) + (lum - 0.38) * 0.25, 0.18, 1.32);
		float shade_trim = clamp(mix(0.68, 1.32, smoothstep(0.05, 0.78, lum)) + (lum - 0.35) * 0.30, 0.25, 1.45);

		vec3 dyed_main = main_color.rgb * shade_main;
		vec3 dyed_sub  = sub_color.rgb  * shade_sub;
		vec3 dyed_trim = trim_color.rgb * shade_trim;

		// Cắt viền mờ (< 0.18) do nội suy bilinear / nén texture để không lem sang biên da
		float w_main = smoothstep(0.18, 0.55, m.r) * skin_guard;
		float w_sub  = smoothstep(0.18, 0.55, m.g) * 0.90 * skin_guard;
		float w_trim = smoothstep(0.18, 0.55, m.b) * 0.94 * skin_guard;

		vec3 target_col = final_col;
		target_col = mix(target_col, dyed_main, w_main);
		target_col = mix(target_col, dyed_sub, w_sub * (1.0 - w_main * 0.90));
		target_col = mix(target_col, dyed_trim, w_trim * (1.0 - w_main * 0.75));

		final_col = mix(base.rgb, target_col, dye_strength);
	}

	// Áp dụng độ sáng & sắc màu tinh chỉnh riêng cho vùng vải (không lem da mặt/tóc)
	float cloth_area = clamp(smoothstep(0.18, 0.55, max(m.r, max(m.g, m.b))), 0.0, 1.0);
	if (protect_skin && cloth_area > 0.01) {
		vec3 hsv2 = _rgb2hsv(base.rgb);
		float is_p2 = step(0.010, hsv2.x) * (1.0 - step(0.108, hsv2.x));
		float is_s2 = smoothstep(0.08, 0.14, hsv2.y) * (1.0 - smoothstep(0.46, 0.56, hsv2.y));
		float is_v2 = smoothstep(0.42, 0.52, hsv2.z);
		float is_r2 = step(base.g, base.r) * step(base.b, base.g + 0.02);
		cloth_area *= (1.0 - clamp(is_p2 * is_s2 * is_v2 * is_r2, 0.0, 1.0));
	}
	vec3 tuned_cloth = clamp(final_col * dye_tint * dye_brightness, vec3(0.0), vec3(2.0));
	ALBEDO = mix(final_col, tuned_cloth, cloth_area);

	if (has_orm) {
		vec3 orm = texture(orm_tex, UV).rgb;
		ROUGHNESS = orm.g;
		METALLIC = orm.b;
	} else {
		ROUGHNESS = base_roughness;
		METALLIC = base_metallic;
	}

	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
}
"""

static func get_preset(idx: int) -> Dictionary:
	return OUTFIT_PRESETS[clampi(idx, 0, OUTFIT_PRESETS.size() - 1)]

static func apply_outfit_dye(model_root: Node, model_path: String, preset_idx: int, skip_branch: Node = null) -> void:
	if not is_instance_valid(model_root):
		return
	_ensure_shader()
	var preset := get_preset(preset_idx)
	var char_base := model_path.get_file().get_basename()
	var mask_path := "res://assets_3d/masks/%s_mask.png" % char_base
	var mask_tex: Texture2D = load(mask_path) if ResourceLoader.exists(mask_path) else null

	_apply_recursive(model_root, preset, mask_tex, skip_branch)

static func _apply_recursive(node: Node, preset: Dictionary, mask_tex: Texture2D, skip_branch: Node) -> void:
	if node == skip_branch or node is BoneAttachment3D or node.is_in_group("aura") or node.has_meta("phap_tuong_root") or node.has_meta("phap_tuong_mesh"):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			var dye_enabled: bool = bool(preset.get("enabled", false))
			var t_bright: float = VFXTuningConfig.get_float("dye_brightness")
			var t_r: float = VFXTuningConfig.get_float("dye_tint_r")
			var t_g: float = VFXTuningConfig.get_float("dye_tint_g")
			var t_b: float = VFXTuningConfig.get_float("dye_tint_b")
			var has_tuning: bool = absf(t_bright - 1.0) > 0.01 or absf(t_r - 1.0) > 0.01 or absf(t_g - 1.0) > 0.01 or absf(t_b - 1.0) > 0.01
			if (not dye_enabled and not has_tuning) or mask_tex == null:
				for s_i in range(mi.mesh.get_surface_count()):
					mi.set_surface_override_material(s_i, null)
			else:
				for s_i in range(mi.mesh.get_surface_count()):
					var smat := mi.get_surface_override_material(s_i)
					if not (smat is ShaderMaterial) or (smat as ShaderMaterial).shader != _dye_shader:
						var orig_mat := mi.mesh.surface_get_material(s_i)
						var new_mat := ShaderMaterial.new()
						new_mat.shader = _dye_shader
						if orig_mat is BaseMaterial3D:
							var bm := orig_mat as BaseMaterial3D
							if bm.albedo_texture:
								new_mat.set_shader_parameter("albedo_tex", bm.albedo_texture)
							if bm.normal_enabled and bm.normal_texture:
								new_mat.set_shader_parameter("normal_tex", bm.normal_texture)
								new_mat.set_shader_parameter("has_normal", true)
							if bm.roughness_texture:
								new_mat.set_shader_parameter("orm_tex", bm.roughness_texture)
								new_mat.set_shader_parameter("has_orm", true)
							new_mat.set_shader_parameter("base_roughness", bm.roughness)
							new_mat.set_shader_parameter("base_metallic", bm.metallic)
						new_mat.set_shader_parameter("mask_tex", mask_tex)
						mi.set_surface_override_material(s_i, new_mat)
						smat = new_mat
					var sh_mat := smat as ShaderMaterial
					sh_mat.set_shader_parameter("mask_tex", mask_tex)
					sh_mat.set_shader_parameter("dye_strength", VFXTuningConfig.get_float("dye_strength") if dye_enabled else 0.0)
					sh_mat.set_shader_parameter("dye_brightness", t_bright)
					sh_mat.set_shader_parameter("dye_tint", Vector3(t_r, t_g, t_b))
					sh_mat.set_shader_parameter("main_color", preset["main"])
					sh_mat.set_shader_parameter("sub_color", preset["sub"])
					sh_mat.set_shader_parameter("trim_color", preset["trim"])
	for c in node.get_children():
		_apply_recursive(c, preset, mask_tex, skip_branch)
