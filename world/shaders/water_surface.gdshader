shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

// Mặt nước xanh ngọc lam trong trẻo đồng bộ Đồng Bằng — vệt sóng dài uyển chuyển (0 texture, nhẹ Mobile)
uniform vec4 shallow_color : source_color = vec4(0.28, 0.78, 0.75, 0.58);
uniform vec4 deep_color : source_color = vec4(0.11, 0.62, 0.66, 0.80);
uniform vec4 streak_color : source_color = vec4(0.86, 0.99, 1.0, 1.0);
uniform vec4 foam_color : source_color = vec4(0.92, 0.99, 1.0, 1.0);
uniform float wave_speed : hint_range(0.0, 4.0) = 1.05;
uniform float wave_height : hint_range(0.0, 0.002) = 0.00045;
uniform float wave_scale : hint_range(1.0, 60.0) = 22.0;
uniform float streak_strength : hint_range(0.0, 1.0) = 0.52;
uniform float foam_width : hint_range(0.01, 0.45) = 0.16;
uniform float roughness_val : hint_range(0.02, 0.6) = 0.08;
uniform float fresnel_strength : hint_range(0.0, 1.0) = 0.30;
uniform float ripple_normal_strength : hint_range(0.0, 0.35) = 0.10;

varying float v_depth_mask;
varying vec2 v_world_xz;

// Tạo dải sóng dài uyển chuyển (tỉ lệ dài:rộng ~ 15:1, không tạo chấm tròn sin*cos)
vec2 elongated_wave(vec2 p, vec2 dir, float across_f, float along_f, float warp_amp, float t) {
	vec2 perp = vec2(-dir.y, dir.x);
	float u = dot(p, dir);
	float v = dot(p, perp);
	// Uốn nhẹ theo chiều dài để vệt sóng mềm tự nhiên thay vì kẻ thẳng cứng
	float warp = sin(v * 0.38 + t * 0.45) * warp_amp + sin(v * 0.17 - t * 0.28) * (warp_amp * 0.55);
	float phase = u * across_f + warp - t;
	float s = sin(phase);
	float ribbon = 0.5 + 0.5 * s;
	// Đường bao siêu dài theo trục dọc crest -> tách thành các vệt dài tự nhiên
	float len_env = smoothstep(0.15, 0.85, 0.5 + 0.5 * sin(v * along_f + sin(u * 0.22) * 1.6 - t * 0.22));
	// Sống sóng mảnh dài trên đỉnh mỗi đợt sóng
	float streak = pow(ribbon, 8.0) * len_env;
	return vec2(s, streak);
}

void vertex() {
	v_depth_mask = clamp(COLOR.r, 0.0, 1.0);
	float t = TIME * wave_speed;
	// Sóng đỉnh lưới trải dài theo cùng hướng gió (không tạo ô bàn cờ)
	float u1 = VERTEX.x * 0.86 + VERTEX.z * 0.51;
	float v1 = -VERTEX.x * 0.51 + VERTEX.z * 0.86;
	float w1 = sin(u1 * wave_scale * 2.2 + sin(v1 * wave_scale * 0.6) * 0.8 - t * 1.45);
	float w2 = sin((VERTEX.x * 0.65 + VERTEX.z * 0.76) * wave_scale * 2.8 - t * 1.15) * 0.45;
	// Biên độ ±4.5cm nhỏ hơn nhiều so với độ nâng +44cm trên đáy hồ -> luôn nổi kín mặt hồ
	VERTEX.y += (w1 + w2) * 0.55 * wave_height * smoothstep(0.08, 0.40, v_depth_mask);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_xz = wp.xz;
}

void fragment() {
	float t = TIME * wave_speed;

	// Hai lớp vệt sóng dài lệch góc ~16° trôi êm theo mặt hồ
	vec2 dir1 = normalize(vec2(0.86, 0.51));
	vec2 dir2 = normalize(vec2(0.68, 0.73));
	vec2 w1 = elongated_wave(v_world_xz, dir1, 1.15, 0.16, 0.95, t * 1.35);
	vec2 w2 = elongated_wave(v_world_xz + vec2(4.7, -2.3), dir2, 1.65, 0.22, 0.75, t * 0.95);

	float wave_undulation = w1.x * 0.62 + w2.x * 0.38;
	float long_streaks = clamp(w1.y * 0.85 + w2.y * 0.55, 0.0, 1.0);

	// Pháp tuyến dao động dọc theo dải sóng dài để phản chiếu nắng mượt
	vec2 n_shift = (dir1 * w1.x * 0.65 + dir2 * w2.x * 0.35) * ripple_normal_strength;
	vec3 wave_n = normalize(NORMAL + vec3(n_shift.x, 0.0, n_shift.y));
	NORMAL = wave_n;

	// Màu nước xanh ngọc lam trong trẻo (sáng dần ở ven bờ, sâu mát ở giữa hồ)
	float depth_t = smoothstep(0.06, 0.78, v_depth_mask);
	vec3 base_col = mix(shallow_color.rgb, deep_color.rgb, depth_t);
	base_col += vec3(0.025, 0.055, 0.06) * wave_undulation;

	// Phản chiếu ánh trời dịu theo góc nhìn (Fresnel vừa phải, không bị trắng lóa)
	float fresnel = pow(1.0 - clamp(dot(wave_n, normalize(VIEW)), 0.0, 1.0), 3.4);
	vec3 sky_tint = vec3(0.74, 0.94, 0.98);
	vec3 col = mix(base_col, sky_tint, clamp(fresnel * fresnel_strength, 0.0, 0.36));

	// Viền sóng mảnh sát bờ hồ (chuyển động kéo dài dọc theo bờ, không chấm tròn)
	float shore_ripple = sin(dot(v_world_xz, dir1) * 1.4 - t * 1.8) * 0.022;
	float edge_foam = (1.0 - smoothstep(0.0, foam_width, v_depth_mask + shore_ripple)) * smoothstep(0.0, 0.05, v_depth_mask);

	// Phủ các vệt sóng sáng mảnh kéo dài tự nhiên lên mặt nước
	col = mix(col, streak_color.rgb, clamp(long_streaks * streak_strength, 0.0, 0.62));
	col = mix(col, foam_color.rgb, clamp(edge_foam * 0.45, 0.0, 0.55));

	float edge_fade = smoothstep(0.0, 0.07, v_depth_mask);
	ALBEDO = col;
	ALPHA = clamp((mix(shallow_color.a, deep_color.a, depth_t) + long_streaks * 0.14 + edge_foam * 0.12) * edge_fade, 0.0, 0.88);
	ROUGHNESS = mix(roughness_val, 0.24, edge_foam * 0.5);
	SPECULAR = 0.68;
	EMISSION = streak_color.rgb * (long_streaks * 0.12 + edge_foam * 0.04);
}
