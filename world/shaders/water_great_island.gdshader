shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Mặt nước shader thống nhất cho Đảo Thành Chính & Đại Đảo 5 Vùng:
// - Đồng bộ sóng nước trôi theo đúng 1 chiều Gió Động Toàn Cục (wind_dir_strength / wind_flow_offset)
// - Phản chiếu bầu trời tự động dịu sang ánh trăng xanh bạc khi về đêm (world_night_factor)
// - COLOR.r = độ sâu bờ (0 = bờ nông tạo bọt nhẹ, 1 = nước sâu)
// - COLOR.g = hệ sinh thái nước (0.0 = Đồng Bằng/Biển xanh ngọc, 0.45 = Ao Sen Rừng Rậm lục bảo, 0.95 = Đầm Lầy rêu sẫm)

global uniform vec4 wind_dir_strength; // xy = hướng gió world XZ, z = cường độ [0.22..0.98], w = pha sóng liên tục
global uniform vec2 wind_flow_offset;
global uniform float world_night_factor;
global uniform float mobile_perf_mode;

uniform vec3 plains_shallow : source_color = vec3(0.16, 0.54, 0.58);
uniform vec3 plains_deep    : source_color = vec3(0.05, 0.22, 0.34);
uniform vec3 forest_shallow : source_color = vec3(0.13, 0.40, 0.32);
uniform vec3 forest_deep    : source_color = vec3(0.05, 0.20, 0.18);
uniform vec3 swamp_shallow  : source_color = vec3(0.19, 0.24, 0.15);
uniform vec3 swamp_deep     : source_color = vec3(0.09, 0.13, 0.09);
uniform vec3 foam_color     : source_color = vec3(0.84, 0.92, 0.93);

varying vec3 v_world_pos;
varying float v_depth;
varying float v_biome_g;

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

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	if (mobile_perf_mode < 0.5) {
		vec2 wdir = normalize(wind_dir_strength.xy + vec2(0.0001, 0.0));
		vec2 wperp = vec2(-wdir.y, wdir.x);
		float wstr = wind_dir_strength.z;
		float flow_proj = dot(wind_flow_offset, wdir);
		float along = dot(wp.xz, wdir);
		float across = dot(wp.xz, wperp);
		// Sóng chính chạy xuôi đúng chiều gió + gợn phụ giao thoa dịu mắt
		float wave1 = sin(along * 0.52 - flow_proj * 3.1) * cos(across * 0.24 + flow_proj * 0.7);
		float wave2 = sin(along * 0.95 + across * 0.35 - flow_proj * 4.6) * 0.40;
		float amp = mix(0.022, 0.052, clamp(wstr, 0.0, 1.0));
		VERTEX.y += (wave1 + wave2) * amp * clamp(COLOR.r, 0.0, 1.0);
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_depth = clamp(COLOR.r, 0.0, 1.0);
	v_biome_g = clamp(COLOR.g, 0.0, 1.0);
}

void fragment() {
	float ripple = 0.5;
	if (mobile_perf_mode < 0.5) {
		vec2 wdir = normalize(wind_dir_strength.xy + vec2(0.0001, 0.0));
		vec2 wperp = vec2(-wdir.y, wdir.x);
		// Gợn sóng bề mặt trôi mượt đúng 1 chiều gió nhờ wind_flow_offset tích phân liên tục (0 giật khi đổi hướng gió!)
		vec2 uv1 = v_world_pos.xz * 0.28 - wind_flow_offset * 0.95;
		vec2 uv2 = v_world_pos.xz * 0.54 - wind_flow_offset * 1.45 + wperp * (wind_dir_strength.w * 0.06);
		float r1 = vnoise(uv1);
		float r2 = vnoise(uv2);
		ripple = (r1 * 0.58 + r2 * 0.42);
	}

	// Pha màu nước mượt mà theo hệ sinh thái (Plains/Sea -> Forest Lotus -> Swamp)
	float f_w = smoothstep(0.15, 0.45, v_biome_g) * (1.0 - smoothstep(0.60, 0.85, v_biome_g));
	float s_w = smoothstep(0.60, 0.90, v_biome_g);
	float p_w = clamp(1.0 - f_w - s_w, 0.0, 1.0);

	vec3 c_sh = plains_shallow * p_w + forest_shallow * f_w + swamp_shallow * s_w;
	vec3 c_dp = plains_deep * p_w + forest_deep * f_w + swamp_deep * s_w;
	vec3 water_col = mix(c_sh, c_dp, smoothstep(0.05, 0.85, v_depth));
	// Sắc nước dịu sâu hơn về đêm trăng thanh
	water_col *= mix(vec3(1.0), vec3(0.64, 0.74, 0.92), world_night_factor * 0.75);

	// Bọt mép nước nhẹ (tăng nhẹ khi gió lớn, giảm bọt ở đầm lầy để tự nhiên)
	float wind_foam_boost = mix(0.90, 1.25, clamp(wind_dir_strength.z, 0.0, 1.0));
	float shore_foam = (1.0 - smoothstep(0.02, 0.22, v_depth)) * smoothstep(0.42, 0.72, ripple) * (1.0 - s_w * 0.65) * wind_foam_boost;
	vec3 eff_foam = mix(foam_color, vec3(0.62, 0.76, 0.94), world_night_factor * 0.65);
	water_col = mix(water_col, eff_foam, clamp(shore_foam * 0.55, 0.0, 0.72));

	// Phản chiếu Fresnel nhẹ (ban ngày ánh trời xanh, ban đêm ánh trăng bạc lấp lánh trên mặt sóng)
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 day_refl = mix(vec3(0.62, 0.80, 0.92), vec3(0.32, 0.40, 0.32), s_w);
	vec3 night_refl = mix(vec3(0.38, 0.56, 0.86), vec3(0.20, 0.28, 0.36), s_w);
	vec3 sky_refl = mix(day_refl, night_refl, world_night_factor);
	water_col = mix(water_col, sky_refl, fres * mix(0.32, 0.42, world_night_factor));

	ALBEDO = water_col;
	ROUGHNESS = mix(0.14, 0.34, s_w) + (ripple - 0.5) * 0.06;
	SPECULAR = mix(0.45, 0.22, s_w);
	ALPHA = mix(0.74, 0.96, smoothstep(0.0, 0.50, v_depth));
}
