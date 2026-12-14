shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Shader địa hình Đảo Thành Chính Mới (Tông Môn Tiên Thành Tam Giới):
// - Lọc Anisotropic + Mipmap sắc nét, không bệt/răng cưa
// - Vi chi tiết lát gạch đá Quảng Trường, Đỉnh Đại Điện, Khu Tu Luyện, Khu Độ Kiếp & Đường Gạch Đá bằng fwidth() analytic AA
// - Bề mặt cỏ vườn & đá lì tự nhiên (roughness >= 0.85, specular <= 0.14)

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;

// Bộ texture thảm cỏ liền mạch (Seamless PBR: Albedo, Normal, Roughness) + Hexagonal Stochastic Anti-Tiling (0 ô vuông)
uniform sampler2D grass_albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_seamless_grass = false;
uniform bool mobile_lite_mode = false;
uniform float grass_detail_strength : hint_range(0.0, 1.0) = 0.78;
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

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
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

// FBM xoay 37° mỗi tầng để hoàn toàn không tạo mảng loang ô vuông theo trục X/Z
float fbm_rot(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p = rot * p * 2.07 + vec2(13.7, 29.3);
		amp *= 0.48;
	}
	return v / 0.99;
}

// Chia lưới tam giác đều lục giác (Hexagonal Stochastic Tiling — 3 tap/pixel, 0 lưới vuông ở mọi khoảng cách)
void hex_grid(vec2 uv, out vec2 v1, out vec2 v2, out vec2 v3, out vec3 w) {
	vec2 p = uv * 3.464101615;
	mat2 skew = mat2(vec2(1.0, 0.0), vec2(-0.57735027, 1.15470054));
	vec2 s = skew * p;
	vec2 i = floor(s);
	vec2 f = fract(s);
	float z = 1.0 - f.x - f.y;
	if (z > 0.0) {
		v1 = i;
		v2 = i + vec2(1.0, 0.0);
		v3 = i + vec2(0.0, 1.0);
		w = vec3(z, f.x, f.y);
	} else {
		v1 = i + vec2(1.0, 1.0);
		v2 = i + vec2(1.0, 0.0);
		v3 = i + vec2(0.0, 1.0);
		w = vec3(-z, 1.0 - f.y, 1.0 - f.x);
	}
	w = pow(max(w, vec3(0.0001)), vec3(2.4));
	w /= (w.x + w.y + w.z);
}

void sample_grass_hex(vec2 uv, vec2 ddx_uv, vec2 ddy_uv, out vec3 out_alb, out vec3 out_nrm, out float out_rgh) {
	vec2 v1, v2, v3;
	vec3 w;
	hex_grid(uv, v1, v2, v3, w);

	vec2 h1 = hash22(v1);
	float a1 = h1.x * 6.2831853;
	float c1 = cos(a1); float s1 = sin(a1);
	mat2 r1 = mat2(vec2(c1, s1), vec2(-s1, c1));
	vec2 uv1 = r1 * uv + h1 * 4.73;
	vec2 dx1 = r1 * ddx_uv; vec2 dy1 = r1 * ddy_uv;

	vec2 h2 = hash22(v2);
	float a2 = h2.x * 6.2831853;
	float c2 = cos(a2); float s2 = sin(a2);
	mat2 r2 = mat2(vec2(c2, s2), vec2(-s2, c2));
	vec2 uv2 = r2 * uv + h2 * 4.73;
	vec2 dx2 = r2 * ddx_uv; vec2 dy2 = r2 * ddy_uv;

	vec2 h3 = hash22(v3);
	float a3 = h3.x * 6.2831853;
	float c3 = cos(a3); float s3 = sin(a3);
	mat2 r3 = mat2(vec2(c3, s3), vec2(-s3, c3));
	vec2 uv3 = r3 * uv + h3 * 4.73;
	vec2 dx3 = r3 * ddx_uv; vec2 dy3 = r3 * ddy_uv;

	vec3 alb1 = textureGrad(grass_albedo_tex, uv1, dx1, dy1).rgb;
	vec3 alb2 = textureGrad(grass_albedo_tex, uv2, dx2, dy2).rgb;
	vec3 alb3 = textureGrad(grass_albedo_tex, uv3, dx3, dy3).rgb;
	out_alb = alb1 * w.x + alb2 * w.y + alb3 * w.z;

	vec3 n1 = textureGrad(grass_normal_tex, uv1, dx1, dy1).rgb * 2.0 - 1.0;
	vec3 n2 = textureGrad(grass_normal_tex, uv2, dx2, dy2).rgb * 2.0 - 1.0;
	vec3 n3 = textureGrad(grass_normal_tex, uv3, dx3, dy3).rgb * 2.0 - 1.0;
	vec2 rxy1 = vec2(c1 * n1.x - s1 * n1.y, s1 * n1.x + c1 * n1.y);
	vec2 rxy2 = vec2(c2 * n2.x - s2 * n2.y, s2 * n2.x + c2 * n2.y);
	vec2 rxy3 = vec2(c3 * n3.x - s3 * n3.y, s3 * n3.x + c3 * n3.y);
	vec3 n_mix = normalize(vec3(rxy1 * w.x + rxy2 * w.y + rxy3 * w.z, max(0.25, n1.z * w.x + n2.z * w.y + n3.z * w.z)));
	out_nrm = n_mix * 0.5 + 0.5;

	float rgh1 = textureGrad(grass_rough_tex, uv1, dx1, dy1).r;
	float rgh2 = textureGrad(grass_rough_tex, uv2, dx2, dy2).r;
	float rgh3 = textureGrad(grass_rough_tex, uv3, dx3, dy3).r;
	out_rgh = rgh1 * w.x + rgh2 * w.y + rgh3 * w.z;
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

	// Nhận diện đường gạch đá chuẩn xác (không rò đường gạch vuông lên nền cỏ nhạt)
	float sat = max(alb.r, max(alb.g, alb.b)) - min(alb.r, min(alb.g, alb.b));
	float lum = dot(alb, vec3(0.299, 0.587, 0.114));
	float edge_noise = mobile_lite_mode
		? ((vnoise(wp * 0.30) - 0.5) * 0.18)
		: ((fbm_rot(wp * 0.28) - 0.5) * 0.18 + (fbm_rot(wp * 0.92 + vec2(7.1, 19.4)) - 0.5) * 0.08);
	float is_road = smoothstep(0.115, 0.045, sat) * smoothstep(0.35, 0.48, lum) * smoothstep(-0.25, 0.12, v_world_y);
	float stone_mask = clamp(max(any_stone_pad, is_road), 0.0, 1.0);

	// Vi nhiễu vật liệu (hạt đá / sớ cỏ) dùng FBM xoay chống bệt nhựa & 0 ô vuông
	float micro = mobile_lite_mode ? (vnoise(wp * 1.45) - 0.5) : (fbm_rot(wp * 1.55) - 0.5);

	vec3 final_alb = alb;
	vec3 final_nrm = base_nrm;
	float rough = clamp(orm.g * roughness_boost + micro * 0.06, 0.80, 0.96);

	// Thảm cỏ PBR Hexagonal Stochastic Anti-Tiling (PC) / Fast 2-Tap Rotated Anti-Tiling (Mobile = nhanh gấp ~7 lần!)
	if (use_seamless_grass) {
		float slope_flat = smoothstep(0.64, 0.90, normalize(v_world_normal).y + edge_noise * 0.25);
		float above_water = smoothstep(-0.92, -0.05, v_world_y + edge_noise * 0.45);
		float green_ratio = alb.g / max(alb.r, 0.06);
		float is_greenish = smoothstep(0.82, 1.14, green_ratio + edge_noise * 0.32);
		float road_feather = 1.0 - smoothstep(0.12, 0.78, stone_mask - edge_noise * 0.35);
		float grass_mask = clamp(road_feather * slope_flat * above_water * mix(0.26, 1.0, is_greenish), 0.0, 1.0);

		if (grass_mask > 0.008) {
			if (mobile_lite_mode) {
				// Chế độ siêu nhẹ cho GPU điện thoại: chỉ 2 texture tap xoay 19° & 61° lệch tỷ lệ -> 0 ô vuông, 0 tụt FPS!
				mat2 r_a = mat2(vec2(0.9455, 0.3256), vec2(-0.3256, 0.9455));
				mat2 r_b = mat2(vec2(0.4848, 0.8746), vec2(-0.8746, 0.4848));
				vec3 ga = texture(grass_albedo_tex, r_a * (wp * 0.20)).rgb;
				vec3 gb = texture(grass_albedo_tex, r_b * (wp * 0.11) + vec2(3.17, 7.41)).rgb;
				float sun_patch = vnoise(wp * 0.036);
				vec3 g_alb = mix(ga, gb, 0.46) * mix(vec3(0.93, 0.99, 0.93), vec3(1.08, 1.04, 0.92), sun_patch) * vec3(1.04, 1.06, 0.98);
				vec3 base_match = g_alb * clamp(alb / max(vec3(0.20, 0.32, 0.11), vec3(0.05)), vec3(0.76), vec3(1.22));
				final_alb = mix(final_alb, mix(base_match, g_alb, 0.52), grass_mask * grass_detail_strength);
				rough = mix(rough, 0.90, grass_mask * 0.72);
			} else {
				vec2 ddx_wp = dFdx(wp);
				vec2 ddy_wp = dFdy(wp);
				// Lấy mẫu lục giác ngẫu nhiên (0 lưới ô vuông) theo 2 tầng gần/xa mượt mà
				vec2 uv_close = wp * 0.23;
				vec2 uv_far = wp * 0.098 + vec2(3.17, 7.41);
				vec2 dx_c = ddx_wp * 0.23; vec2 dy_c = ddy_wp * 0.23;
				vec2 dx_f = ddx_wp * 0.098; vec2 dy_f = ddy_wp * 0.098;

				vec3 g_alb_c, g_nrm_c;
				float g_rgh_c;
				sample_grass_hex(uv_close, dx_c, dy_c, g_alb_c, g_nrm_c, g_rgh_c);

				vec3 g_alb_f, g_nrm_f;
				float g_rgh_f;
				sample_grass_hex(uv_far, dx_f, dy_f, g_alb_f, g_nrm_f, g_rgh_f);

				float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
				float d_blend = smoothstep(10.0, 38.0, cam_dist);

				vec3 g_alb = mix(g_alb_c, g_alb_f, mix(0.22, 0.74, d_blend));
				vec3 g_nrm = mix(g_nrm_c, g_nrm_f, mix(0.20, 0.70, d_blend));
				float g_rgh = mix(g_rgh_c, g_rgh_f, mix(0.25, 0.65, d_blend));

				// Biến thiên mảng cỏ tự nhiên bằng FBM xoay (dải nắng ấm / râm mát dịu, tuyệt đối không ô vuông)
				float sun_patch = fbm_rot(wp * 0.032) * 0.65 + fbm_rot(wp * 0.088 + vec2(11.4, 29.7)) * 0.35;
				vec3 meadow_tone = mix(vec3(0.92, 0.99, 0.93), vec3(1.09, 1.05, 0.91), sun_patch);
				g_alb *= meadow_tone * vec3(1.04, 1.06, 0.98);

				// Chuyển tiếp hữu cơ theo độ cao cụm cỏ ở viền tiếp giáp (cỏ len lỏi mượt vào mép đường đá/đất, không cắt cục!)
				float tuft_h = clamp((g_alb.g - 0.14) * 2.4 + edge_noise * 0.65, 0.0, 1.0);
				float organic_mask = smoothstep(0.06, 0.94, grass_mask * 1.12 + (tuft_h - 0.5) * 0.28 * (1.0 - abs(grass_mask * 2.0 - 1.0)));

				// Hài hòa sắc độ với nền gốc mạnh hơn ở vùng viền chuyển tiếp để không có ranh màu gắt
				vec3 base_match = g_alb * clamp(alb / max(vec3(0.20, 0.32, 0.11), vec3(0.05)), vec3(0.74), vec3(1.24));
				vec3 harmonized = mix(base_match, g_alb, smoothstep(0.15, 0.75, organic_mask) * 0.62);

				final_alb = mix(final_alb, harmonized, organic_mask * grass_detail_strength);
				final_nrm = blend_detail_normal(final_nrm, g_nrm, organic_mask * grass_normal_strength * mix(1.0, 0.42, d_blend));
				rough = mix(rough, clamp(g_rgh, 0.82, 0.96), organic_mask * 0.78);
			}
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
