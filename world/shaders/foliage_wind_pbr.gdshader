shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Shader tán cây PBR đung đưa theo Gió Động Toàn Cục (Opaque — 0 alpha overdraw, 0 tụt FPS!)
// Giữ nguyên 100% texture / màu gốc của cây, khóa chặt phần gốc & thân dưới, chỉ uốn tán & rung lá theo đúng 1 chiều gió chung.

global uniform vec4 wind_dir_strength; // xy = hướng gió world XZ, z = cường độ [0.22..0.98], w = pha sóng liên tục
global uniform vec2 wind_flow_offset;
global uniform float mobile_perf_mode;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_albedo_tex = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_normal_tex = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.85;
uniform bool use_vertex_color = false;
uniform float roughness_val : hint_range(0.3, 1.0) = 0.86;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;

uniform float trunk_lock_y = 1.2;
uniform float canopy_top_y = 5.5;
uniform float sway_amplitude : hint_range(0.0, 0.8) = 0.22;
uniform float flutter_amplitude : hint_range(0.0, 0.25) = 0.045;
uniform bool hang_mode = false;

varying vec4 v_vcol;

void vertex() {
	v_vcol = COLOR;
	vec3 inst_pos = MODEL_MATRIX[3].xyz;

	// Tính hệ số đung đưa: thân/gốc khóa cứng = 0.0, càng lên cao/ra rìa tán càng mềm mượt
	float h_raw = (VERTEX.y - trunk_lock_y) / max(0.35, canopy_top_y - trunk_lock_y);
	float h_t = hang_mode ? clamp(1.0 - h_raw, 0.0, 1.0) : clamp(h_raw, 0.0, 1.0);
	float bend_w = h_t * h_t;

	if (mobile_perf_mode < 0.5 && bend_w > 0.001) {
		vec2 wdir = normalize(wind_dir_strength.xy + vec2(0.0001, 0.0));
		float wstr = wind_dir_strength.z;
		float wphase = wind_dir_strength.w;

		// Biến đổi vector hướng gió world XZ sang local XZ của từng cây (bù góc xoay ngẫu nhiên trên MultiMesh!)
		vec3 basis_x = normalize(MODEL_MATRIX[0].xyz);
		vec3 basis_z = normalize(MODEL_MATRIX[2].xyz);
		vec3 wdir3 = vec3(wdir.x, 0.0, wdir.y);
		vec2 local_wdir = vec2(dot(wdir3, basis_x), dot(wdir3, basis_z));
		float lw_len = length(local_wdir);
		if (lw_len > 0.001) {
			local_wdir /= lw_len;
		}
		vec2 local_perp = vec2(-local_wdir.y, local_wdir.x);

		// Làn sóng gió lùa xuyên qua cánh rừng theo đúng chiều gió + rung rìa cành lá
		float tree_wave = dot(inst_pos.xz, wdir) * 0.14 - wphase * 0.72;
		float primary_sway = (0.42 + 0.58 * sin(tree_wave)) * wstr;
		float secondary_gust = sin(tree_wave * 2.1 + inst_pos.x * 0.19) * 0.24 * wstr;
		float total_push = (primary_sway + secondary_gust) * sway_amplitude * bend_w;

		// Rung nhẹ các chùm lá rìa ngoài tán
		float r_out = clamp(length(VERTEX.xz) * 0.45, 0.0, 1.5);
		float leaf_flutter = sin(wphase * 2.8 + VERTEX.x * 2.4 + VERTEX.z * 2.1 + inst_pos.x * 0.37) * flutter_amplitude * wstr * h_t * r_out;

		VERTEX.xz += local_wdir * total_push + local_perp * (leaf_flutter * 0.75);
		VERTEX.y += leaf_flutter * 0.35 - abs(total_push) * 0.10;
	}
}

void fragment() {
	vec3 alb = albedo_color.rgb;
	if (has_albedo_tex) {
		alb *= texture(albedo_tex, UV).rgb;
	}
	if (use_vertex_color) {
		alb *= v_vcol.rgb;
	}
	ALBEDO = alb;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	SPECULAR = 0.08;
	if (has_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}
}
