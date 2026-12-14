shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Kết Giới Hộ Tông Thất Sắc Hình Cầu (7 màu hào quang lưu chuyển mờ ảo)
// - Trong suốt nhẹ ở giữa để không che tầm nhìn Top-Down
// - Viền Fresnel + dải linh khí 7 màu xoắn ốc lưu chuyển mềm mại
// - Gợn sóng phát sáng cục bộ khi người chơi bay/tiến lại gần mặt kết giới!

global uniform float mobile_perf_mode;
uniform float dome_radius = 101.0;
uniform vec3 player_world_pos = vec3(0.0, 0.0, 8.0);
uniform float base_opacity : hint_range(0.0, 1.0) = 0.24;
uniform float flow_speed : hint_range(0.05, 2.0) = 0.28;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

// 7 sắc cầu vồng tiên gia êm dịu (Đỏ -> Cam -> Vàng -> Lục -> Lam -> Chàm -> Tím)
vec3 rainbow7(float t) {
	float x = fract(t) * 7.0;
	vec3 c0 = vec3(0.98, 0.34, 0.38); // Đỏ chu sa
	vec3 c1 = vec3(1.00, 0.62, 0.26); // Cam hổ phách
	vec3 c2 = vec3(0.98, 0.90, 0.36); // Vàng kim tiên
	vec3 c3 = vec3(0.32, 0.92, 0.56); // Lục ngọc bích
	vec3 c4 = vec3(0.24, 0.78, 0.98); // Lam thương hải
	vec3 c5 = vec3(0.40, 0.46, 0.98); // Chàm tử tiêu
	vec3 c6 = vec3(0.84, 0.42, 0.98); // Tím hồng mông

	if (x < 1.0) return mix(c0, c1, smoothstep(0.0, 1.0, x));
	if (x < 2.0) return mix(c1, c2, smoothstep(0.0, 1.0, x - 1.0));
	if (x < 3.0) return mix(c2, c3, smoothstep(0.0, 1.0, x - 2.0));
	if (x < 4.0) return mix(c3, c4, smoothstep(0.0, 1.0, x - 3.0));
	if (x < 5.0) return mix(c4, c5, smoothstep(0.0, 1.0, x - 4.0));
	if (x < 6.0) return mix(c5, c6, smoothstep(0.0, 1.0, x - 5.0));
	return mix(c6, c0, smoothstep(0.0, 1.0, x - 6.0));
}

// Lưới lục giác trận pháp mờ ảo
float hex_grid(vec2 p) {
	p *= 0.22;
	vec2 r = vec2(1.0, 1.73205);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	float edge = max(abs(gv.x), dot(abs(gv), normalize(r)));
	return smoothstep(0.44, 0.495, edge);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Cắt sạch phần dưới mực nước để vòm cầu úp êm xuống mặt biển
	if (v_world_pos.y < -1.8) {
		discard;
	}

	float h_norm = clamp((v_world_pos.y + 1.5) / dome_radius, 0.0, 1.0);
	vec3 N = normalize(NORMAL);
	vec3 V = normalize(VIEW);
	float fres = pow(1.0 - abs(dot(N, V)), 2.2);
	float d_player = length(v_world_pos - player_world_pos);
	float prox = (1.0 - smoothstep(1.5, 16.0, d_player));
	float base_ring = (1.0 - smoothstep(-1.2, 6.5, v_world_pos.y)) * smoothstep(-1.8, -0.4, v_world_pos.y);

	// Nhánh siêu nhẹ cho Mobile GPU (không atan, không hex_grid, giảm ~5x ALU trên toàn màn hình)
	if (mobile_perf_mode > 0.5) {
		float phase = fract(h_norm * 0.75 + (v_world_pos.x + v_world_pos.z) * 0.0035 - TIME * flow_speed * 0.25);
		vec3 col_m = mix(vec3(0.28, 0.82, 0.98), vec3(0.88, 0.50, 0.98), abs(phase * 2.0 - 1.0));
		col_m = mix(col_m, vec3(1.0, 0.86, 0.36), prox * 0.55 + base_ring * 0.35);
		float a_m = base_opacity * (0.10 + fres * 0.78) + base_ring * 0.24 + prox * 0.42;
		a_m *= (1.0 - smoothstep(0.72, 0.98, h_norm) * 0.50) * smoothstep(-1.8, -0.5, v_world_pos.y);
		ALBEDO = col_m * (1.0 + prox * 0.65);
		ALPHA = clamp(a_m, 0.0, 0.75);
	} else {
		float t = TIME * flow_speed;
		float az = atan(v_world_pos.z, v_world_pos.x); // -PI..PI

		// Dải hào quang 7 màu lưu chuyển xoắn ốc mượt mà
		float wave1 = sin(az * 3.0 + h_norm * 7.5 - t * 2.2) * 0.5 + 0.5;
		float wave2 = cos(az * 5.0 - h_norm * 5.0 + t * 1.6) * 0.5 + 0.5;
		float qi_flow = wave1 * 0.62 + wave2 * 0.38;

		float hue_phase = az / 6.2831853 + h_norm * 0.72 - t * 0.35 + (qi_flow - 0.5) * 0.14;
		vec3 col7 = rainbow7(hue_phase);

		// Lưới lục giác hộ tông tinh tế trên bề mặt cầu
		vec2 dome_uv = vec2(az * 16.0, h_norm * 42.0 - t * 1.8);
		float hex = hex_grid(dome_uv);

		// Gợn sóng phản ứng linh khí khi người chơi bay/chạy tới sát vòm kết giới
		float prox_ripple = (sin(d_player * 2.4 - TIME * 6.5) * 0.5 + 0.5) * prox;

		float alpha = base_opacity * (0.14 + fres * 0.86) * (0.68 + qi_flow * 0.52);
		alpha += hex * (0.04 + fres * 0.14 + prox * 0.32);
		alpha += base_ring * 0.28;
		alpha += prox * 0.38 + prox_ripple * 0.24;

		// Mờ dần thật êm ở đỉnh vòm để không che nắng/bầu trời
		float zenith_soft = 1.0 - smoothstep(0.72, 0.98, h_norm) * 0.45;
		alpha = clamp(alpha * zenith_soft, 0.0, 0.85);

		// Làm mềm ranh giới sát đáy nước
		alpha *= smoothstep(-1.8, -0.5, v_world_pos.y);

		vec3 final_col = col7 * (0.95 + qi_flow * 0.45 + hex * 0.35 + prox * 0.85);
		ALBEDO = final_col;
		ALPHA = alpha;
	}
}
