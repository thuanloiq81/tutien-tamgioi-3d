class_name EquipmentColorSystem
extends RefCounted

# ==============================================================================
# HỆ THỐNG PHỐI MÀU & PHÂN VÙNG TÔ MÀU CHUẨN THỐNG NHẤT (SINGLE SOURCE OF TRUTH)
# - Áp dụng đồng nhất cho cả 5 slot trang bị hiển thị trên người:
#     1. Pháp Bảo (4 vũ khí nền: thanh_van_kiem, phat_tran, than_con, than_bua)
#     2. Nón Mão  (4 GLB: non_mao_giap_{nang,nhe}_{nam,nu})
#     3. Y Phục   (4 GLB: y_phuc_giap_{nang,nhe}_{nam,nu})
#     4. Phụ Kiện (2 GLB đa chất liệu: ngoc_boi, vong_tay)
#     5. Giày     (4 GLB: giay_giap_{nang,nhe}_{nam,nu})
# - Quy ước 3 kênh phân vùng chuẩn không lem nhem:
#     R (Đỏ)   = Vùng Chính (Thân giáp / phiến giáp chính / thân ngọc / lưỡi-đầu vũ khí)
#     G (Lục)  = Vùng Phụ   (Lớp lót vải / dây đai da / khe giáp / cán cầm / tua dây) -> KHÔNG nhận hào quang cường hóa
#     B (Lam)  = Vùng Viền  (Viền kim loại / hoa văn chạm khắc / khóa / hộ thủ / bảo châu) -> ƯU TIÊN phát sáng cường hóa
# - Kết hợp 3 tầng thống nhất:
#     Tầng 1: Biến thể chỉ số / nhánh (VatPham.VARIANT_PALETTES -> R / G / B)
#     Tầng 2: Phẩm chất (Hạ phẩm -> Thánh Khí -> tinh chỉnh độ sắc kim loại & tương phản viền, KHÔNG làm sai màu biến thể)
#     Tầng 3: Cấp cường hóa (+5 / +9 / +12 / +15 -> nhấn ánh sáng đúng vùng viền B & mép Fresnel R, 0% lem vùng da/vải G)
# ==============================================================================

const EQUIP_MASK_DIR: String = "res://assets_3d/masks/equip"

# Ánh xạ 100% xác định cho 2 model Phụ Kiện đa material (không cần texture mask, 0% lem)
const NAMED_MATERIAL_CHANNELS: Dictionary = {
	# ngoc_boi.glb
	"ImperialJade": Vector3(1.0, 0.0, 0.0), # R = Thân Ngọc Bội
	"TasselRed":    Vector3(0.0, 1.0, 0.0), # G = Dây treo & Tua rua
	"RimGold":      Vector3(0.0, 0.0, 1.0), # B = Khung viền kim loại
	# vong_tay.glb
	"BangleJade":   Vector3(1.0, 0.0, 0.0), # R = Thân Vòng Ngọc
	"BangleGem":    Vector3(0.0, 1.0, 0.0), # G = 4 viên Linh Châu (nhận màu nhấn thứ cấp)
	"BangleGold":   Vector3(0.0, 0.0, 1.0), # B = Khung viền vàng
}

# Tầng 2: Tinh chỉnh chất liệu theo Phẩm Chất (chỉ nâng độ sắc nét rèn kim loại, KHÔNG làm lệch màu biến thể)
const QUALITY_REFINEMENT: Dictionary = {
	"Hạ phẩm":             {"metal_boost": 0.00, "rough_scale": 1.06, "trim_luma": 0.94, "rim_add": 0.00},
	"Trung phẩm":          {"metal_boost": 0.02, "rough_scale": 1.02, "trim_luma": 0.98, "rim_add": 0.01},
	"Thượng phẩm":         {"metal_boost": 0.04, "rough_scale": 0.98, "trim_luma": 1.02, "rim_add": 0.015},
	"Cực phẩm":            {"metal_boost": 0.06, "rough_scale": 0.94, "trim_luma": 1.05, "rim_add": 0.02},
	"Tiên phẩm":           {"metal_boost": 0.08, "rough_scale": 0.90, "trim_luma": 1.08, "rim_add": 0.03},
	"Hậu Thiên Linh Bảo":  {"metal_boost": 0.10, "rough_scale": 0.86, "trim_luma": 1.11, "rim_add": 0.04},
	"Tiên Thiên Linh Bảo": {"metal_boost": 0.12, "rough_scale": 0.84, "trim_luma": 1.14, "rim_add": 0.05},
	"Thánh Khí":           {"metal_boost": 0.14, "rough_scale": 0.82, "trim_luma": 1.18, "rim_add": 0.06},
}

static var _mask_tex_cache: Dictionary = {}
static var _equip_shader: Shader = null

static func get_asset_key_from_glb(glb_path: String) -> String:
	if glb_path.is_empty():
		return ""
	return glb_path.get_file().get_basename()

static func resolve_mask_path_for_glb(glb_path: String) -> String:
	var key := get_asset_key_from_glb(glb_path)
	if key.is_empty() or key == "ngoc_boi" or key == "vong_tay":
		return ""
	var p := "%s/%s_mask.png" % [EQUIP_MASK_DIR, key]
	return p if ResourceLoader.exists(p) else ""

static func get_mask_texture(mask_path: String) -> Texture2D:
	if mask_path.is_empty():
		return null
	if _mask_tex_cache.has(mask_path):
		return _mask_tex_cache[mask_path] as Texture2D
	if not ResourceLoader.exists(mask_path):
		return null
	var tex := load(mask_path) as Texture2D
	if tex:
		_mask_tex_cache[mask_path] = tex
	return tex

static func resolve_named_material_channel(mat_name: String) -> Vector3:
	for k in NAMED_MATERIAL_CHANNELS.keys():
		if k in mat_name:
			return NAMED_MATERIAL_CHANNELS[k]
	return Vector3.ZERO

## Giải mã đầy đủ hồ sơ phối màu 3 tầng (Biến thể + Phẩm chất + Cường hóa) từ 1 nguồn chuẩn duy nhất
static func resolve_color_profile(item_dict: Dictionary, gender: String = "") -> Dictionary:
	var vis := VatPham.resolve_equipment_visual(item_dict, gender)
	if vis.is_empty():
		return {}
	var norm_q: String = VatPham.normalize_quality(str(item_dict.get("quality", "Hạ phẩm")))
	var q_ref: Dictionary = QUALITY_REFINEMENT.get(norm_q, QUALITY_REFINEMENT["Hạ phẩm"])
	var enh_info: Dictionary = VatPham.get_enhance_glow_info(item_dict)
	var enh_tier: int = int(enh_info.get("tier", 0))
	var enh_col: Color = enh_info.get("color", Color(0.35, 0.92, 1.0))
	var enh_trim_energy: float = [0.0, 0.22, 0.36, 0.52, 0.68][clampi(enh_tier, 0, 4)]
	var glb_path: String = str(vis.get("glb_path", ""))
	var mask_path: String = resolve_mask_path_for_glb(glb_path)

	var out := vis.duplicate(true)
	out["primary_color"] = vis.get("tint", Color.WHITE)
	out["secondary_color"] = vis.get("sub", Color(0.15, 0.16, 0.20))
	out["trim_color"] = vis.get("accent", Color(0.96, 0.78, 0.34))
	out["mask_path"] = mask_path
	out["segmentation_mode"] = "rgb_mask" if not mask_path.is_empty() else ("material_name" if str(vis.get("slot", "")) == "Phụ Kiện" else "pbr_fallback")
	out["quality"] = norm_q
	out["quality_metal_boost"] = float(q_ref.get("metal_boost", 0.0))
	out["quality_rough_scale"] = float(q_ref.get("rough_scale", 1.0))
	out["quality_trim_luma"] = float(q_ref.get("trim_luma", 1.0))
	out["quality_rim_add"] = float(q_ref.get("rim_add", 0.0))
	out["enhance_tier"] = enh_tier
	out["enhance_color"] = enh_col
	out["enhance_trim_energy"] = enh_trim_energy
	return out

static func get_equipment_shader() -> Shader:
	if _equip_shader != null:
		return _equip_shader
	_equip_shader = Shader.new()
	_equip_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : hint_default_black, filter_linear, repeat_disable;

uniform bool has_albedo = false;
uniform bool has_normal = false;
uniform bool has_orm = false;
uniform bool use_mask_tex = false;
uniform vec3 fixed_channel = vec3(1.0, 0.0, 0.0);

uniform vec4 base_albedo_col : source_color = vec4(1.0);
uniform float base_metallic = 0.20;
uniform float base_roughness = 0.55;

// Tầng 1: Biến thể chỉ số / nhánh (R = Chính | G = Phụ/Dây/Lót | B = Viền Kim Loại)
uniform vec4 primary_color : source_color = vec4(0.85, 0.85, 0.85, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.15, 0.16, 0.20, 1.0);
uniform vec4 trim_color : source_color = vec4(0.96, 0.78, 0.34, 1.0);
uniform float metal_add = 0.14;
uniform float rough_mult = 0.90;

// Tầng 2: Tinh chỉnh chất lượng (Phẩm chất) & F9 Tuning
uniform float color_strength : hint_range(0.0, 1.0) = 0.82;
uniform float trim_contrast : hint_range(0.0, 1.5) = 1.00;
uniform float strap_darken : hint_range(0.25, 1.0) = 0.68;
uniform float fresnel_rim : hint_range(0.0, 0.35) = 0.06;
uniform float quality_metal_boost : hint_range(0.0, 0.25) = 0.0;
uniform float quality_rough_scale : hint_range(0.70, 1.20) = 1.0;
uniform float quality_trim_luma : hint_range(0.80, 1.30) = 1.0;

// Tầng 3: Nhấn hoa văn cường hóa (+5/+9/+12/+15) CHỈ tập trung lên vùng viền B (0% lem vùng da/dây G)
uniform vec4 enhance_color : source_color = vec4(0.35, 0.92, 1.0, 1.0);
uniform float enhance_trim_energy : hint_range(0.0, 1.5) = 0.0;

void fragment() {
	vec4 tex_col = has_albedo ? texture(albedo_tex, UV) : vec4(1.0);
	vec3 src = tex_col.rgb * base_albedo_col.rgb;

	float ao = 1.0;
	float orm_rough = base_roughness;
	float orm_metal = base_metallic;
	if (has_orm) {
		vec3 orm = texture(orm_tex, UV).rgb;
		ao = mix(0.62, 1.0, orm.r);
		orm_rough = orm.g;
		orm_metal = orm.b;
	}

	// Giải mã trọng số 3 vùng chuẩn không lem (ưu tiên RGB Mask 1024x1024 hoặc Named Material 100% tách bạch)
	vec3 mw;
	if (use_mask_tex) {
		vec3 raw_m = texture(mask_tex, UV).rgb;
		float m_sum = raw_m.r + raw_m.g + raw_m.b;
		mw = (m_sum > 0.01) ? (raw_m / m_sum) : vec3(1.0, 0.0, 0.0);
		// Siết nhẹ đường biên để màu vùng R / G / B không bị đục/lem ở ranh giới
		mw = pow(max(mw, vec3(0.0001)), vec3(1.35));
		mw /= max(mw.r + mw.g + mw.b, 0.0001);
	} else {
		float f_sum = fixed_channel.r + fixed_channel.g + fixed_channel.b;
		mw = (f_sum > 0.01) ? (fixed_channel / f_sum) : vec3(1.0, 0.0, 0.0);
	}

	// Bảo toàn khối sáng tối & vân nổi của texture gốc nhưng nâng độ trong màu thích ứng (không bị đục/xỉn trên nền giáp tối!)
	float lum = dot(src, vec3(0.299, 0.587, 0.114));
	float lum_norm = clamp(lum, 0.0, 1.0);
	float lum_ad = mix(lum_norm, pow(max(lum_norm, 0.001), 0.54), 0.55);
	float shade_r = clamp(0.32 + lum_ad * 1.10, 0.22, 1.38) * ao;
	float shade_g = clamp(0.34 + pow(lum_norm, 0.78) * 1.00, 0.20, 1.16) * ao * strap_darken;
	float shade_b = clamp(0.40 + pow(lum_ad, 0.75) * 1.14, 0.30, 1.46) * ao * quality_trim_luma;
	float spec_highlight = pow(smoothstep(0.68, 0.99, lum_ad), 1.8) * 0.10;

	// Với model không có texture (Ngọc Bội / Vòng Tay), giữ khối nổi tự nhiên không phụ thuộc ảnh
	if (!has_albedo) {
		shade_r = 0.98;
		shade_g = 0.88;
		shade_b = 1.08 * quality_trim_luma;
		spec_highlight = 0.04;
	}

	vec3 col_r = primary_color.rgb * (shade_r + spec_highlight);
	vec3 col_g = secondary_color.rgb * shade_g;
	vec3 col_b = trim_color.rgb * shade_b * mix(0.88, 1.16, clamp(trim_contrast * 0.65, 0.0, 1.0)) + mix(trim_color.rgb, vec3(1.0), 0.35) * spec_highlight;

	vec3 zone_col = col_r * mw.r + col_g * mw.g + col_b * mw.b;
	float eff_strength = has_albedo ? color_strength : 0.94;
	vec3 out_albedo = mix(src, zone_col, eff_strength);

	// Phân tầng chất liệu PBR riêng từng vùng:
	// R = Giáp rèn satin/vải dày | G = Dây da/lót nhám lì | B = Viền kim loại đánh bóng sắc nét
	float metal_r = clamp(orm_metal + (metal_add + quality_metal_boost) * 0.55, 0.08, 0.65);
	float metal_g = 0.05;
	float metal_b = clamp(max(orm_metal, 0.62) + metal_add * 0.45 + quality_metal_boost, 0.58, 0.92);
	float out_metal = clamp(metal_r * mw.r + metal_g * mw.g + metal_b * mw.b, 0.0, 1.0);

	float rough_r = clamp(max(orm_rough * rough_mult * quality_rough_scale, 0.34), 0.32, 0.80);
	float rough_g = clamp(max(orm_rough, 0.78), 0.74, 0.94);
	float rough_b = clamp(0.24 * quality_rough_scale, 0.16, 0.38);
	float out_rough = clamp(rough_r * mw.r + rough_g * mw.g + rough_b * mw.b, 0.12, 0.96);

	// Mặt trong của vỏ giáp / nón / giày tối mịn như lớp lót (0% hở nhìn xuyên từ mọi góc camera!)
	if (!FRONT_FACING) {
		out_albedo *= 0.38;
		out_metal = 0.04;
		out_rough = 0.92;
	}
	ALBEDO = out_albedo;
	METALLIC = out_metal;
	ROUGHNESS = out_rough;

	// Phát sáng có kỷ luật: chỉ viền Fresnel nhẹ + nhấn hoa văn cường hóa đúng vùng B (0% lem vùng da/lót G!)
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.6);
	vec3 em = vec3(0.0);
	if (fresnel_rim > 0.002) {
		em += trim_color.rgb * fres * fresnel_rim * (0.28 * mw.r + 1.0 * mw.b);
	}
	if (enhance_trim_energy > 0.005) {
		float pulse = 0.82 + 0.18 * sin(TIME * 2.6);
		float trim_glow = mw.b * (0.35 + fres * 0.95) + mw.r * fres * 0.25;
		em += enhance_color.rgb * trim_glow * enhance_trim_energy * pulse;
	}
	EMISSION = em;

	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
}
"""
	return _equip_shader

## Áp dụng hệ phối màu & phân vùng chuẩn lên toàn bộ MeshInstance3D của một trang bị 3D
static func apply_to_node(root_node: Node, profile: Dictionary, skip_node: Node = null) -> void:
	if not is_instance_valid(root_node) or profile.is_empty():
		return
	var shader := get_equipment_shader()
	var mask_path: String = str(profile.get("mask_path", ""))
	var mask_tex: Texture2D = get_mask_texture(mask_path)
	var is_accessory_named: bool = (str(profile.get("segmentation_mode", "")) == "material_name")
	_apply_node_recursive(root_node, shader, profile, mask_path, mask_tex, is_accessory_named, skip_node)

static func _apply_node_recursive(node: Node, shader: Shader, profile: Dictionary, mask_path: String, mask_tex: Texture2D, is_accessory_named: bool, skip_node: Node) -> void:
	if not is_instance_valid(node) or node == skip_node:
		return
	if node.is_in_group("aura") or node.has_meta("is_outfit_cape") or node.has_meta("phap_tuong_root"):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			var c_str: float = 0.90
			var t_con: float = 1.06
			var s_drk: float = 0.88
			var f_rim: float = 0.20 + float(profile.get("quality_rim_add", 0.0))

			# Gắn metadata để SkillVFX3D dùng chung ĐÚNG bản đồ RGB Mask này cho hào quang cường hóa (+5..+15)!
			if not mask_path.is_empty():
				mi.set_meta("equip_mask_path", mask_path)
			elif mi.has_meta("equip_mask_path"):
				mi.remove_meta("equip_mask_path")

			for s_i in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s_i)
				var mat_name: String = orig.resource_name if orig else ""
				var fixed_ch := Vector3(1.0, 0.0, 0.0)
				var use_mask := (mask_tex != null)
				if is_accessory_named:
					var named_ch := resolve_named_material_channel(mat_name)
					if named_ch.length_squared() > 0.01:
						fixed_ch = named_ch
						use_mask = false
						mi.set_meta("equip_channel_override", named_ch)

				var smat := ShaderMaterial.new()
				smat.shader = shader
				if orig is BaseMaterial3D:
					var bm := orig as BaseMaterial3D
					smat.set_shader_parameter("base_albedo_col", bm.albedo_color)
					smat.set_shader_parameter("base_metallic", bm.metallic)
					smat.set_shader_parameter("base_roughness", bm.roughness)
					if bm.albedo_texture:
						smat.set_shader_parameter("albedo_tex", bm.albedo_texture)
						smat.set_shader_parameter("has_albedo", true)
					if bm.normal_enabled and bm.normal_texture:
						smat.set_shader_parameter("normal_tex", bm.normal_texture)
						smat.set_shader_parameter("has_normal", true)
					if bm.roughness_texture:
						smat.set_shader_parameter("orm_tex", bm.roughness_texture)
						smat.set_shader_parameter("has_orm", true)
				smat.set_shader_parameter("use_mask_tex", use_mask)
				if use_mask and mask_tex != null:
					smat.set_shader_parameter("mask_tex", mask_tex)
				smat.set_shader_parameter("fixed_channel", fixed_ch)
				smat.set_shader_parameter("primary_color", profile.get("primary_color", profile.get("tint", Color.WHITE)))
				smat.set_shader_parameter("secondary_color", profile.get("secondary_color", profile.get("sub", Color(0.15, 0.16, 0.20))))
				smat.set_shader_parameter("trim_color", profile.get("trim_color", profile.get("accent", Color(0.96, 0.78, 0.34))))
				smat.set_shader_parameter("metal_add", float(profile.get("metallic_add", 0.14)))
				smat.set_shader_parameter("rough_mult", float(profile.get("roughness_mult", 0.90)))
				smat.set_shader_parameter("color_strength", c_str)
				smat.set_shader_parameter("trim_contrast", t_con)
				smat.set_shader_parameter("strap_darken", s_drk)
				smat.set_shader_parameter("fresnel_rim", f_rim)
				smat.set_shader_parameter("quality_metal_boost", float(profile.get("quality_metal_boost", 0.0)))
				smat.set_shader_parameter("quality_rough_scale", float(profile.get("quality_rough_scale", 1.0)))
				smat.set_shader_parameter("quality_trim_luma", float(profile.get("quality_trim_luma", 1.0)))
				smat.set_shader_parameter("enhance_color", profile.get("enhance_color", Color(0.35, 0.92, 1.0)))
				smat.set_shader_parameter("enhance_trim_energy", float(profile.get("enhance_trim_energy", 0.0)))
				smat.set_meta("is_equip_variant_mat", true)
				mi.set_surface_override_material(s_i, smat)
	for c in node.get_children():
		_apply_node_recursive(c, shader, profile, mask_path, mask_tex, is_accessory_named, skip_node)
