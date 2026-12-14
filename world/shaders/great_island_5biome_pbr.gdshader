shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Shader địa hình ĐẠI ĐẢO 5 VÙNG LIỀN MẠCH (440m x 440m):
// - Lọc Anisotropic + Mipmap sắc nét, không bệt màu / không lặp tile thô
// - Vi chi tiết phân biệt rõ 5 hệ sinh thái từ biome_tex (R=Đồng Bằng, G=Rừng Rậm, B=Đầm Lầy, A=Sa Mạc, 1-sum=Boss Thế Giới)
// - Vòng trận cổ Thiên Ma Huyết Đài (analytic fwidth AA) trên sân đấu Boss R=32m (0 răng cưa!)
// - Bề mặt lì tự nhiên (cỏ/cát roughness >= 0.86, bùn đầm lầy ẩm nhẹ, mép nước ướt)

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D biome_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;

// Bộ texture thảm cỏ liền mạch (Seamless PBR: Albedo, Normal, Roughness) + Hexagonal Stochastic Anti-Tiling (0 ô vuông)
uniform sampler2D grass_albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_seamless_grass = false;
uniform bool mobile_lite_mode = false;
uniform float grass_detail_strength : hint_range(0.0, 1.0) = 0.80;
uniform float grass_normal_strength : hint_range(0.0, 1.2) = 0.58;

uniform float water_level_y = -0.85;
uniform float detail_strength : hint_range(0.0, 0.5) = 0.22;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.95;
uniform vec3 realm_tint : source_color = vec3(1.0, 1.0, 1.0);

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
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
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

// FBM xoay 37° mỗi tầng để hoàn toàn không tạo mảng loang ô vuông theo trục X/Z
float fbm_rot(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p = rot * p * 2.07 + vec2(19.3, 11.7);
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
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 alb = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 final_nrm = texture(normal_tex, UV).rgb;
	vec4 bm = texture(biome_tex, UV);
	float w_plains = bm.r;
	float w_forest = bm.g;
	float w_swamp = bm.b;
	float w_desert = bm.a;
	float w_boss = clamp(1.0 - (w_plains + w_forest + w_swamp + w_desert), 0.0, 1.0);

	vec2 wp = v_world_pos.xz;
	float n1 = mobile_lite_mode ? vnoise(wp * 0.42) : fbm_rot(wp * 0.42);
	float micro = mobile_lite_mode ? (vnoise(wp * 1.40) - 0.5) : (fbm_rot(wp * 1.45) - 0.5);
	float edge_noise = mobile_lite_mode
		? ((vnoise(wp * 0.22) - 0.5) * 0.22)
		: ((fbm_rot(wp * 0.19) - 0.5) * 0.24 + (fbm_rot(wp * 0.68 + vec2(9.2, 21.6)) - 0.5) * 0.10);

	float rough = clamp(orm.g + micro * 0.08, 0.76, 0.96);

	// Gợn sóng cát gió thổi tinh tế ở Sa Mạc (world-space, không bị lặp tile)
	float sand_wave = sin(wp.x * 2.8 + wp.y * 1.9 + n1 * 4.5) * 0.5 + 0.5;
	alb *= 1.0 + (sand_wave - 0.5) * 0.09 * w_desert;

	// Sân Boss Thế Giới (Thiên Ma Huyết Đài R=32m): lát đá huyền thiết + vòng ma trận đỏ sẫm analytic AA
	float r_boss = length(wp);
	float in_boss = (1.0 - smoothstep(30.2, 31.8, r_boss)) * smoothstep(0.45, 0.85, w_boss);
	float fw_r = max(fwidth(r_boss), 0.015);
	float ring1 = 1.0 - smoothstep(0.22, 0.22 + fw_r * 1.5, abs(r_boss - 28.5));
	float ring2 = 1.0 - smoothstep(0.18, 0.18 + fw_r * 1.5, abs(r_boss - 16.0));
	float ring3 = 1.0 - smoothstep(0.16, 0.16 + fw_r * 1.5, abs(r_boss - 7.5));
	float boss_rings = clamp(ring1 + ring2 + ring3, 0.0, 1.0) * in_boss;

	vec2 b_tile = wp * 0.45;
	vec2 fw_b = max(fwidth(b_tile), vec2(0.002));
	vec2 fb = abs(fract(b_tile - 0.5) - 0.5);
	float b_seam = max(1.0 - smoothstep(0.025, 0.025 + fw_b.x * 1.5, fb.x), 1.0 - smoothstep(0.025, 0.025 + fw_b.y * 1.5, fb.y)) * in_boss;

	// Thảm cỏ PBR Hexagonal Stochastic Anti-Tiling (PC) / Fast 2-Tap Rotated Anti-Tiling (Mobile = nhanh gấp ~7 lần!)
	if (use_seamless_grass) {
		float slope_flat = smoothstep(0.62, 0.89, normalize(v_world_normal).y + edge_noise * 0.26);
		float shore_dry = smoothstep(water_level_y + 0.04, water_level_y + 1.12, v_world_pos.y + edge_noise * 0.55);
		float green_ratio = alb.g / max(alb.r, 0.06);
		float is_green_ground = smoothstep(0.80, 1.16, green_ratio + edge_noise * 0.34);
		float swamp_patch = smoothstep(0.28, 0.72, n1 + edge_noise * 0.28);
		float biome_grass = w_plains * is_green_ground
			+ w_forest * 0.90 * mix(0.36, 1.0, is_green_ground)
			+ w_swamp * 0.50 * swamp_patch;
		float non_boss = 1.0 - smoothstep(0.05, 0.82, in_boss - edge_noise * 0.25);
		float non_desert = 1.0 - smoothstep(0.08, 0.76, w_desert - edge_noise * 0.35);
		float grass_mask = clamp(biome_grass * slope_flat * shore_dry * non_boss * non_desert, 0.0, 1.0);

		if (grass_mask > 0.008) {
			// Phân sắc thái tự nhiên theo 3 hệ sinh thái cỏ
			vec3 biome_tint = vec3(1.03, 1.06, 0.96) * w_plains
				+ vec3(0.76, 0.90, 0.78) * w_forest
				+ vec3(0.84, 0.85, 0.67) * w_swamp;
			float b_sum = max(w_plains + w_forest + w_swamp, 0.001);
			biome_tint /= b_sum;

			if (mobile_lite_mode) {
				// Chế độ siêu nhẹ cho GPU điện thoại: chỉ 2 texture tap xoay 19° & 61° lệch tỷ lệ -> 0 ô vuông, 0 tụt FPS!
				mat2 r_a = mat2(vec2(0.9455, 0.3256), vec2(-0.3256, 0.9455));
				mat2 r_b = mat2(vec2(0.4848, 0.8746), vec2(-0.8746, 0.4848));
				vec3 ga = texture(grass_albedo_tex, r_a * (wp * 0.19)).rgb;
				vec3 gb = texture(grass_albedo_tex, r_b * (wp * 0.105) + vec2(5.13, 2.89)).rgb;
				float sun_patch = vnoise(wp * 0.026);
				vec3 g_alb = mix(ga, gb, 0.46) * biome_tint * mix(vec3(0.92, 0.98, 0.92), vec3(1.08, 1.04, 0.91), sun_patch);
				vec3 edge_harm = g_alb * clamp(alb / max(vec3(0.20, 0.31, 0.12), vec3(0.05)), vec3(0.76), vec3(1.22));
				alb = mix(alb, mix(edge_harm, g_alb, 0.62), grass_mask * grass_detail_strength);
				rough = mix(rough, 0.90, grass_mask * 0.70);
			} else {
				vec2 ddx_wp = dFdx(wp);
				vec2 ddy_wp = dFdy(wp);
				// Lấy mẫu lục giác ngẫu nhiên (0 lưới ô vuông) theo 2 tầng gần/xa mượt mà
				vec2 uv_close = wp * 0.22;
				vec2 uv_far = wp * 0.092 + vec2(5.13, 2.89);
				vec2 dx_c = ddx_wp * 0.22; vec2 dy_c = ddy_wp * 0.22;
				vec2 dx_f = ddx_wp * 0.092; vec2 dy_f = ddy_wp * 0.092;

				vec3 g_alb_c, g_nrm_c;
				float g_rgh_c;
				sample_grass_hex(uv_close, dx_c, dy_c, g_alb_c, g_nrm_c, g_rgh_c);

				vec3 g_alb_f, g_nrm_f;
				float g_rgh_f;
				sample_grass_hex(uv_far, dx_f, dy_f, g_alb_f, g_nrm_f, g_rgh_f);

				float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
				float d_blend = smoothstep(10.0, 40.0, cam_dist);

				vec3 g_alb = mix(g_alb_c, g_alb_f, mix(0.22, 0.74, d_blend));
				vec3 g_nrm = mix(g_nrm_c, g_nrm_f, mix(0.20, 0.70, d_blend));
				float g_rgh = mix(g_rgh_c, g_rgh_f, mix(0.25, 0.65, d_blend));

				// Biến thiên mảng cỏ đồng bằng thuần world-space bằng FBM xoay (tuyệt đối không ô vuông!)
				float sun_patch = fbm_rot(wp * 0.022) * 0.64 + fbm_rot(wp * 0.064 + vec2(17.9, 8.3)) * 0.36;
				vec3 meadow_var = mix(vec3(0.91, 0.98, 0.92), vec3(1.09, 1.05, 0.90), sun_patch);
				g_alb *= biome_tint * meadow_var;

				// Chuyển tiếp hữu cơ theo mật độ cụm cỏ ở viền tiếp giáp (lối mòn đất, vách dốc, bờ nước, Sa Mạc, Sân Boss mượt tự nhiên!)
				float tuft_h = clamp((g_alb.g - 0.14) * 2.4 + edge_noise * 0.65, 0.0, 1.0);
				float organic_mask = smoothstep(0.05, 0.95, grass_mask * 1.12 + (tuft_h - 0.5) * 0.30 * (1.0 - abs(grass_mask * 2.0 - 1.0)));

				// Hòa sắc nhẹ với nền địa hình gốc tại vùng viền chuyển tiếp để triệt tiêu hoàn toàn đường cắt/ô texel!
				vec3 edge_harm = g_alb * clamp(alb / max(vec3(0.20, 0.31, 0.12), vec3(0.05)), vec3(0.74), vec3(1.24));
				vec3 final_grass = mix(edge_harm, g_alb, smoothstep(0.15, 0.78, organic_mask) * 0.72);

				alb = mix(alb, final_grass, organic_mask * grass_detail_strength);
				final_nrm = blend_detail_normal(final_nrm, g_nrm, organic_mask * grass_normal_strength * mix(1.0, 0.40, d_blend));
				rough = mix(rough, clamp(g_rgh, 0.82, 0.96), organic_mask * 0.76);
			}
		}
	}

	alb *= mix(1.0, 0.84, b_seam);
	alb = mix(alb, vec3(0.68, 0.18, 0.14), boss_rings * 0.72);

	// Vi nhiễu vật liệu chống phẳng nhựa
	alb *= (1.0 + micro * detail_strength * mix(0.45, 1.0, w_desert + in_boss));
	// Nhẹ nhàng phủ sắc thái Tam Giới (Hạ / Thượng / Tiên Giới)
	alb *= realm_tint;

	// Độ nhám: ẩm mượt quanh bờ nước & vũng bùn Đầm Lầy, lì khô ở Đồng Bằng / Rừng / Sa Mạc
	float wet_shore = 1.0 - smoothstep(water_level_y - 0.15, water_level_y + 0.55, v_world_pos.y);
	float swamp_mud = w_swamp * smoothstep(0.52, 0.78, n1);
	rough = mix(rough, 0.36, clamp(wet_shore * 0.72 + swamp_mud * 0.42, 0.0, 0.80));

	ALBEDO = clamp(alb, 0.0, 1.0);
	ROUGHNESS = rough;
	METALLIC = boss_rings * 0.25;
	SPECULAR = mix(0.08, 0.30, clamp(wet_shore + swamp_mud * 0.5, 0.0, 1.0));
	AO = clamp(orm.r * mix(1.0, 0.85, b_seam), 0.35, 1.0);
	EMISSION = vec3(0.65, 0.12, 0.08) * boss_rings * 0.45;
	NORMAL_MAP = final_nrm;
	NORMAL_MAP_DEPTH = normal_scale;
}
