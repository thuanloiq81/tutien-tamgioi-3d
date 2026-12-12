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

// Bộ texture thảm cỏ liền mạch (Seamless PBR: Albedo, Normal, Roughness) + Anti-Tiling 3 tỉ lệ xoay (0° / 37° / 71°)
uniform sampler2D grass_albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_seamless_grass = false;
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
	float n1 = vnoise(wp * 0.55);
	float n2 = vnoise(wp * 1.90);
	float n3 = vnoise(wp * 5.20);
	float micro = (n1 * 0.45 + n2 * 0.35 + n3 * 0.20) - 0.5;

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

	// Thảm cỏ PBR liền mạch chống lặp ô vuông 3 tỉ lệ xoay (0° / 37° / 71°) — chuyển tiếp mượt với lối mòn đất, vách dốc, bờ nước, Sa Mạc & Sân Boss!
	if (use_seamless_grass) {
		float slope_flat = smoothstep(0.72, 0.90, normalize(v_world_normal).y);
		float shore_dry = smoothstep(water_level_y + 0.14, water_level_y + 0.88, v_world_pos.y);
		float is_green_ground = smoothstep(0.88, 1.08, alb.g / max(alb.r, 0.06));
		float biome_grass = w_plains * is_green_ground
			+ w_forest * 0.88 * mix(0.42, 1.0, is_green_ground)
			+ w_swamp * 0.46 * smoothstep(0.34, 0.68, n1);
		float grass_mask = clamp(biome_grass * slope_flat * shore_dry * (1.0 - in_boss) * (1.0 - w_desert), 0.0, 1.0);

		if (grass_mask > 0.01) {
			// Anti-tiling 3 tầng xoay 0° / 37° / 71° + domain warp hữu cơ triệt tiêu hoàn toàn lưới ô vuông ở cả góc thấp lẫn góc cao!
			float wn1 = vnoise(wp * 0.038);
			float wn2 = vnoise(wp * 0.038 + vec2(23.7, 11.4));
			vec2 warp = (vec2(wn1, wn2) - 0.5) * 0.36;
			vec2 uv_near  = wp * 0.36 + warp;
			vec2 uv_mid   = rot2d(wp * 0.148, 0.7986, 0.6018) - warp * 0.55;
			vec2 uv_macro = rot2d(wp * 0.058, 0.3256, 0.9455) + warp * 0.78;

			vec3 g_alb_near  = texture(grass_albedo_tex, uv_near).rgb;
			vec3 g_alb_mid   = texture(grass_albedo_tex, uv_mid).rgb;
			vec3 g_alb_macro = texture(grass_albedo_tex, uv_macro).rgb;
			vec3 g_nrm_near  = texture(grass_normal_tex, uv_near).rgb;
			vec3 g_nrm_mid   = texture(grass_normal_tex, uv_mid).rgb;
			float g_rgh_near = texture(grass_rough_tex, uv_near).r;
			float g_rgh_mid  = texture(grass_rough_tex, uv_mid).r;

			float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
			float d_mid = smoothstep(8.0, 26.0, cam_dist);
			float d_far = smoothstep(22.0, 56.0, cam_dist);

			vec3 g_alb = mix(g_alb_near, g_alb_mid, mix(0.38, 0.64, d_mid));
			g_alb = mix(g_alb, g_alb_macro, mix(0.20, 0.55, d_far));

			// Phân sắc thái tự nhiên theo 3 hệ sinh thái cỏ (hòa quyện ánh sáng bầu trời/mặt trời từng giới, không rực neon/không xỉn tối)
			vec3 biome_tint = vec3(1.03, 1.06, 0.96) * w_plains
				+ vec3(0.76, 0.90, 0.78) * w_forest
				+ vec3(0.84, 0.85, 0.67) * w_swamp;
			float b_sum = max(w_plains + w_forest + w_swamp, 0.001);
			biome_tint /= b_sum;

			// Biến thiên mảng cỏ đồng bằng thuần world-space (2 tầng dải nắng ấm / râm mát dịu)
			float patch_broad = vnoise(wp * 0.024);
			float patch_mid   = vnoise(wp * 0.068 + vec2(17.9, 8.3));
			float sun_patch   = patch_broad * 0.64 + patch_mid * 0.36;
			vec3 meadow_var   = mix(vec3(0.91, 0.98, 0.92), vec3(1.10, 1.05, 0.89), sun_patch);
			g_alb *= biome_tint * meadow_var;

			// Chuyển tiếp mượt với địa hình/đường mòn gốc
			alb = mix(alb, g_alb, grass_mask * grass_detail_strength);

			vec3 g_nrm = mix(g_nrm_near, g_nrm_mid, mix(0.34, 0.68, d_mid));
			final_nrm = blend_detail_normal(final_nrm, g_nrm, grass_mask * grass_normal_strength * mix(1.0, 0.38, d_far));

			float g_rgh = mix(g_rgh_near, g_rgh_mid, 0.45);
			rough = mix(rough, clamp(g_rgh, 0.82, 0.96), grass_mask * 0.76);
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
