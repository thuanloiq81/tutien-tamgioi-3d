shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Mặt nước shader thống nhất cho Đại Đảo 5 Vùng (Y = -0.85m):
// - COLOR.r = độ sâu bờ (0 = bờ nông tạo bọt nhẹ, 1 = nước sâu)
// - COLOR.g = hệ sinh thái nước (0.0 = Đồng Bằng/Biển xanh ngọc, 0.45 = Ao Sen Rừng Rậm lục bảo, 0.95 = Đầm Lầy rêu sẫm)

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
	float t = TIME * 1.15;
	float wave = (sin(wp.x * 0.45 + t) * cos(wp.z * 0.38 - t * 0.8)) * 0.035;
	VERTEX.y += wave * clamp(COLOR.r, 0.0, 1.0);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_depth = clamp(COLOR.r, 0.0, 1.0);
	v_biome_g = clamp(COLOR.g, 0.0, 1.0);
}

void fragment() {
	float t = TIME * 0.55;
	vec2 uv1 = v_world_pos.xz * 0.28 + vec2(t * 0.35, -t * 0.24);
	vec2 uv2 = v_world_pos.xz * 0.52 + vec2(-t * 0.28, t * 0.31);
	float r1 = vnoise(uv1);
	float r2 = vnoise(uv2);
	float ripple = (r1 + r2) * 0.5;

	// Pha màu nước mượt mà theo hệ sinh thái (Plains/Sea -> Forest Lotus -> Swamp)
	float f_w = smoothstep(0.15, 0.45, v_biome_g) * (1.0 - smoothstep(0.60, 0.85, v_biome_g));
	float s_w = smoothstep(0.60, 0.90, v_biome_g);
	float p_w = clamp(1.0 - f_w - s_w, 0.0, 1.0);

	vec3 c_sh = plains_shallow * p_w + forest_shallow * f_w + swamp_shallow * s_w;
	vec3 c_dp = plains_deep * p_w + forest_deep * f_w + swamp_deep * s_w;
	vec3 water_col = mix(c_sh, c_dp, smoothstep(0.05, 0.85, v_depth));

	// Bọt mép nước nhẹ (giảm bọt ở đầm lầy để tự nhiên)
	float shore_foam = (1.0 - smoothstep(0.02, 0.22, v_depth)) * smoothstep(0.42, 0.72, ripple) * (1.0 - s_w * 0.65);
	water_col = mix(water_col, foam_color, shore_foam * 0.55);

	// Phản chiếu Fresnel nhẹ tạo chiều sâu mặt nước
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 sky_refl = mix(vec3(0.62, 0.80, 0.92), vec3(0.32, 0.40, 0.32), s_w);
	water_col = mix(water_col, sky_refl, fres * 0.32);

	ALBEDO = water_col;
	ROUGHNESS = mix(0.14, 0.34, s_w) + (ripple - 0.5) * 0.06;
	SPECULAR = mix(0.45, 0.22, s_w);
	ALPHA = mix(0.74, 0.96, smoothstep(0.0, 0.50, v_depth));
}
