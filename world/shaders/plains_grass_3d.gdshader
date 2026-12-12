shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Shader cỏ đồng bằng tự nhiên cho MultiMeshInstance3D (MM_GrassTufts & MM_Wildflowers)
// Tương thích 100% GL Compatibility: xanh lá đồng bộ thảm cỏ PBR, lì ánh sáng (0 lóa bạc) + gió thổi dịu + hạ mượt ở rìa xa
uniform vec3 root_color : source_color = vec3(0.12, 0.23, 0.08);
uniform vec3 mid_color : source_color = vec3(0.20, 0.35, 0.12);
uniform vec3 tip_color : source_color = vec3(0.31, 0.46, 0.16);
uniform vec3 warm_tip_color : source_color = vec3(0.38, 0.48, 0.18);
uniform vec3 flower_cream : source_color = vec3(0.92, 0.89, 0.74);
uniform vec3 flower_gold : source_color = vec3(0.93, 0.76, 0.28);
uniform bool enable_flowers = false;
uniform float wind_strength : hint_range(0.0, 0.25) = 0.042;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.55;
uniform float roughness_val : hint_range(0.5, 1.0) = 0.93;
uniform float fade_start : hint_range(12.0, 60.0) = 26.0;
uniform float fade_end : hint_range(18.0, 80.0) = 40.0;

varying float v_height_t;
varying float v_instance_var;
varying float v_is_flower;
varying vec3 v_vcol;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void vertex() {
	// UV.y = 0 tại gốc cỏ, 1 tại ngọn cỏ; COLOR lưu gradient + nhận diện cánh hoa dại (r > 0.35)
	v_height_t = clamp(UV.y, 0.0, 1.0);
	v_vcol = COLOR.rgb;
	v_is_flower = enable_flowers ? smoothstep(0.32, 0.58, COLOR.r) : 0.0;

	vec3 inst_pos = MODEL_MATRIX[3].xyz;
	v_instance_var = hash21(floor(inst_pos.xz * 2.5));

	// Hạ mượt cụm cỏ ở rìa xa sương mù (không bật/tắt đột ngột, giữ FPS mượt & 0 alpha overdraw!)
	float cam_d = length(CAMERA_POSITION_WORLD - inst_pos);
	float dist_scale = 1.0 - smoothstep(fade_start, fade_end, cam_d);
	VERTEX *= mix(0.01, 1.0, dist_scale);

	// Đung đưa nhẹ theo gió đồng bằng (gốc cố định bám đất, ngọn lay tự nhiên)
	float sway_w = v_height_t * v_height_t * dist_scale;
	float phase = TIME * wind_speed + inst_pos.x * 0.37 + inst_pos.z * 0.29;
	float gust = sin(phase) * 0.72 + sin(phase * 1.85 + 1.3) * 0.28;
	VERTEX.x += gust * wind_strength * sway_w;
	VERTEX.z += cos(phase * 0.83) * wind_strength * 0.55 * sway_w;

	// Hướng pháp tuyến lên trên nhẹ để lá cỏ bắt sáng mềm đều, tuyệt đối không lóe bạc ở góc xiên
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.68));
}

void fragment() {
	// Chuyển sắc xanh tự nhiên từ gốc râm -> thân xanh lục -> ngọn nắng ấm
	vec3 tip_c = mix(tip_color, warm_tip_color, v_instance_var);
	vec3 grass_c = mix(root_color, mid_color, smoothstep(0.0, 0.55, v_height_t));
	grass_c = mix(grass_c, tip_c, smoothstep(0.45, 1.0, v_height_t));
	// Tạo độ sâu dịu ở chân cỏ (không quá đen để gốc cỏ 3D hòa liền vào thảm cỏ PBR!)
	grass_c *= mix(0.90, 1.05, v_height_t) * mix(0.93, 1.07, v_instance_var);

	// Cánh hoa dại dịu mắt (kem vàng / cúc vàng), không chói trắng bạc
	vec3 flower_c = mix(flower_cream, flower_gold, smoothstep(0.35, 0.75, fract(v_instance_var * 3.7)));
	flower_c *= mix(0.88, 1.02, clamp(v_vcol.g, 0.0, 1.0));

	ALBEDO = mix(grass_c, flower_c, v_is_flower);
	ROUGHNESS = mix(roughness_val, 0.84, v_is_flower);
	METALLIC = 0.0;
	SPECULAR = 0.05;
}
