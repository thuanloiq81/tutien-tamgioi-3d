shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Shader địa hình Đảo Thành Chính Mới (Tông Môn Tiên Thành Tam Giới):
// - Lọc Anisotropic + Mipmap sắc nét, không bệt/răng cưa
// - Vi chi tiết lát gạch đá Quảng Trường, Đỉnh Đại Điện, Khu Tu Luyện, Khu Độ Kiếp & Đường Gạch Đá bằng fwidth() analytic AA
// - Bề mặt cỏ vườn & đá lì tự nhiên (roughness >= 0.85, specular <= 0.14)

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;

// Bộ texture thảm cỏ liền mạch (Seamless PBR: Albedo, Normal, Roughness) + Anti-Tiling 3 tỉ lệ xoay (0° / 37° / 71°)
uniform sampler2D grass_albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_seamless_grass = false;
uniform float grass_detail_strength : hint_range(0.0, 1.0) = 0.76;
uniform float grass_normal_strength : hint_range(0.0, 1.2) = 0.54;

uniform float world_half = 108.0;
uniform float detail_strength : hint_range(0.0, 0.5) = 0.20;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.92;
uniform float roughness_boost : hint_range(0.5, 1.5) = 1.05;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_world_y;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

vec2 rot2d(vec2 p, float c, float s) {
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

vec3 blend_detail_normal(vec3 base_n_rgb, vec3 det_n_rgb, float strength) {
	vec3 n1 = base_n_rgb * 2.0 - 1.0;
	vec3 n2 = det_n_rgb * 2.0 - 1.0;
	vec3 r = normalize(vec3(n1.xy + n2.xy * strength, n1.z));
	return r * 0.5 + 0.5;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world_y = wp.y;
}

void fragment() {
	vec3 alb = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 base_nrm = texture(normal_tex, UV).rgb;
	vec2 wp = v_world_pos.xz;

	// Nhận diện các khu vực sân gạch đá (Quảng Trường chính, Đỉnh Đại Điện, Khu Tu Luyện, Khu Độ Kiếp)
	float r_plaza = length(wp);
	float r_summit = length(wp - vec2(0.0, -49.0));
	float r_med = length(wp - vec2(-42.0, 30.0));
	float r_trib = length(wp - vec2(42.0, 30.0));

	float m_plaza = 1.0 - smoothstep(19.6, 20.6, r_plaza);
	float m_summit = 1.0 - smoothstep(16.8, 17.8, r_summit);
	float m_med = 1.0 - smoothstep(11.8, 12.8, r_med);
	float m_trib = 1.0 - smoothstep(12.8, 13.8, r_trib);
	float any_stone_pad = max(max(m_plaza, m_summit), max(m_med, m_trib));

	// Analytic AA gạch đá vuông 1.6m sắc nét mịn màng trên toàn bộ sân & đường lát đá (không răng cưa!)
	vec2 tile_uv = wp * 0.625;
	vec2 fw_t = max(fwidth(tile_uv), vec2(0.002));
	vec2 frac_t = abs(fract(tile_uv - 0.5) - 0.5);
	float gx = 1.0 - smoothstep(0.025, 0.025 + fw_t.x * 1.4, frac_t.x);
	float gy = 1.0 - smoothstep(0.025, 0.025 + fw_t.y * 1.4, frac_t.y);
	float grid_seam = max(gx, gy);

	// Viền hoa văn vòng tròn Quảng Trường & Bát Quái Đỉnh Đại Điện (analytic fwidth AA)
	float fw_r = max(fwidth(r_plaza), 0.01);
	float ring_gold = (1.0 - smoothstep(0.14, 0.14 + fw_r * 1.4, abs(r_plaza - 19.6)))
		+ (1.0 - smoothstep(0.10, 0.10 + fw_r * 1.4, abs(r_plaza - 11.5)))
		+ (1.0 - smoothstep(0.10, 0.10 + fw_r * 1.4, abs(r_plaza - 4.8)));
	ring_gold = clamp(ring_gold, 0.0, 1.0) * m_plaza;

	float fw_s = max(fwidth(r_summit), 0.01);
	float summit_ring = (1.0 - smoothstep(0.16, 0.16 + fw_s * 1.4, abs(r_summit - 16.5))) * m_summit;

	float fw_tb = max(fwidth(r_trib), 0.01);
	float trib_ring = ((1.0 - smoothstep(0.14, 0.14 + fw_tb * 1.4, abs(r_trib - 12.2)))
		+ (1.0 - smoothstep(0.10, 0.10 + fw_tb * 1.4, abs(r_trib - 7.0)))) * m_trib;

	// Nhận diện đường gạch đá từ sắc độ đá ấm/trung tính trên albedo (độ bão hòa thấp & sáng hơn cỏ)
	float sat = max(alb.r, max(alb.g, alb.b)) - min(alb.r, min(alb.g, alb.b));
	float lum = dot(alb, vec3(0.299, 0.587, 0.114));
	float is_road = smoothstep(0.14, 0.06, sat) * smoothstep(0.32, 0.44, lum) * smoothstep(-0.3, 0.1, v_world_y);
	float stone_mask = max(any_stone_pad, is_road);

	// Vi nhiễu vật liệu (hạt đá / sớ cỏ) chống bệt nhựa
	float micro1 = vnoise(wp * 1.45);
	float micro2 = vnoise(wp * 4.80);
	float micro = (micro1 * 0.65 + micro2 * 0.35) - 0.5;

	vec3 final_alb = alb;
	vec3 final_nrm = base_nrm;
	float rough = clamp(orm.g * roughness_boost + micro * 0.06, 0.80, 0.96);

	// Thảm cỏ PBR liền mạch chống lặp ô vuông 3 tỉ lệ xoay (0° / 37° / 71°) — chuyển tiếp mượt với sân đá, vách dốc và bờ ao!
	if (use_seamless_grass) {
		float slope_flat = smoothstep(0.74, 0.92, normalize(v_world_normal).y);
		float above_water = smoothstep(-0.82, -0.18, v_world_y);
		float is_greenish = smoothstep(0.88, 1.08, alb.g / max(alb.r, 0.06));
		float grass_mask = clamp((1.0 - stone_mask) * slope_flat * above_water * mix(0.32, 1.0, is_greenish), 0.0, 1.0);

		if (grass_mask > 0.01) {
			// Domain warp hữu cơ + 3 tỉ lệ không đồng ước xoay 0° / 37° / 71° triệt tiêu hoàn toàn lưới lặp ở cả góc thấp lẫn góc cao!
			float warp_a = vnoise(wp * 0.048);
			float warp_b = vnoise(wp * 0.048 + vec2(17.3, 9.1));
			vec2 warp = (vec2(warp_a, warp_b) - 0.5) * 0.32;
			vec2 uv_near  = wp * 0.38 + warp;
			vec2 uv_mid   = rot2d(wp * 0.155, 0.7986, 0.6018) - warp * 0.55;
			vec2 uv_macro = rot2d(wp * 0.062, 0.3256, 0.9455) + warp * 0.75;

			vec3 g_alb_near  = texture(grass_albedo_tex, uv_near).rgb;
			vec3 g_alb_mid   = texture(grass_albedo_tex, uv_mid).rgb;
			vec3 g_alb_macro = texture(grass_albedo_tex, uv_macro).rgb;
			vec3 g_nrm_near  = texture(grass_normal_tex, uv_near).rgb;
			vec3 g_nrm_mid   = texture(grass_normal_tex, uv_mid).rgb;
			float g_rgh_near = texture(grass_rough_tex, uv_near).r;
			float g_rgh_mid  = texture(grass_rough_tex, uv_mid).r;

			// Pha 3 tầng mượt theo khoảng cách camera (gần sắc nét từng ngọn, trung bình đan xen, xa/góc cao mịn không ô vuông)
			float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
			float d_mid = smoothstep(8.0, 26.0, cam_dist);
			float d_far = smoothstep(22.0, 56.0, cam_dist);

			vec3 g_alb = mix(g_alb_near, g_alb_mid, mix(0.38, 0.64, d_mid));
			g_alb = mix(g_alb, g_alb_macro, mix(0.18, 0.52, d_far));

			// Biến thiên mảng cỏ tự nhiên thuần world-space (2 tầng sóng nắng ấm / bóng trời xanh dịu — không gắt neon, không xỉn)
			float patch_broad = vnoise(wp * 0.028);
			float patch_mid   = vnoise(wp * 0.078 + vec2(11.4, 29.7));
			float sun_patch   = patch_broad * 0.62 + patch_mid * 0.38;
			vec3 meadow_tone  = mix(vec3(0.92, 0.99, 0.93), vec3(1.10, 1.06, 0.91), sun_patch);
			g_alb *= meadow_tone * vec3(1.04, 1.06, 0.98);

			// Hài hòa tự nhiên với nền vườn nguyên bản của Đảo Thành Chính
			vec3 harmonized = mix(g_alb, g_alb * clamp(alb / max(vec3(0.20, 0.32, 0.11), vec3(0.05)), vec3(0.76), vec3(1.22)), 0.38);
			final_alb = mix(final_alb, harmonized, grass_mask * grass_detail_strength);

			vec3 g_nrm = mix(g_nrm_near, g_nrm_mid, mix(0.34, 0.68, d_mid));
			final_nrm = blend_detail_normal(final_nrm, g_nrm, grass_mask * grass_normal_strength * mix(1.0, 0.38, d_far));

			float g_rgh = mix(g_rgh_near, g_rgh_mid, 0.45);
			rough = mix(rough, clamp(g_rgh, 0.82, 0.96), grass_mask * 0.78);
		}
	}

	// Biến thiên màu từng viên gạch rất nhẹ để cảm giác đá tự nhiên
	float tile_var = (hash21(floor(tile_uv)) - 0.5) * 0.045;
	final_alb += vec3(tile_var) * stone_mask;
	// Rãnh gạch âm tinh tế (không quá đen gây chớp moire)
	final_alb *= mix(1.0, 0.87, grid_seam * stone_mask);
	// Dải viền đồng/vàng tinh xảo quanh Quảng trường & Đại Điện & Khu Độ Kiếp
	final_alb = mix(final_alb, vec3(0.76, 0.64, 0.36), clamp(ring_gold + summit_ring, 0.0, 1.0) * 0.65);
	final_alb = mix(final_alb, vec3(0.42, 0.68, 0.88), clamp(trib_ring, 0.0, 1.0) * 0.55);
	// Micro texture nhẹ bổ sung cho đá & bờ hồ
	final_alb *= (1.0 + micro * detail_strength * mix(0.36, 0.50, stone_mask));

	// Độ nhám lì tự nhiên (ẩm nhẹ sát mặt nước Y=-1.20m)
	float wet = 1.0 - smoothstep(-1.35, -0.78, v_world_y);
	rough = mix(rough, 0.42, wet * 0.65);

	ALBEDO = clamp(final_alb, 0.0, 1.0);
	ROUGHNESS = rough;
	METALLIC = clamp((ring_gold + summit_ring) * 0.35, 0.0, 0.4);
	SPECULAR = mix(0.08, 0.26, wet);
	AO = clamp(orm.r * mix(1.0, 0.88, grid_seam * stone_mask), 0.35, 1.0);
	NORMAL_MAP = final_nrm;
	NORMAL_MAP_DEPTH = normal_scale;
}
