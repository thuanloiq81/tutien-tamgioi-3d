shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D metallic_roughness_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;

// Màu sắc tùy biến theo từng Vùng Sinh Thái (Biome)
uniform vec4 ground_tint_color : source_color = vec4(0.35, 0.62, 0.35, 1.0);  // Nền mặt trên đảo (Cỏ / Cát / Bùn Đầm Lầy / Dung Nham)
uniform vec4 rock_tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);      // Vách đá và thân đảo bên dưới
uniform vec4 crystal_tint_color : source_color = vec4(0.2, 0.85, 0.95, 1.0); // Tinh thể mọc ở thân đảo
uniform float ground_blend_sharpness : hint_range(0.5, 10.0) = 3.0;
uniform float tint_intensity : hint_range(0.0, 1.0) = 0.95;
uniform float roughness_override : hint_range(0.0, 1.0) = 0.85;

varying vec3 v_local_pos;
varying vec3 v_normal;

vec3 rgb2hsv(vec3 c) {
    vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
    vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y);
    float e = 1.0e-10;
    return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void vertex() {
    v_local_pos = VERTEX;
    v_normal = NORMAL;
}

void fragment() {
    vec4 base_col = texture(albedo_texture, UV);
    vec4 mr = texture(metallic_roughness_texture, UV);
    
    // Tách phần mặt trên (mặt sàn đảo) dựa theo pháp tuyến hướng lên và độ cao
    // dao_noi_base có mặt sàn bằng phẳng ở Y > 0.0, Normal.y > 0.4
    float is_top_surface = clamp((v_normal.y - 0.25) * ground_blend_sharpness, 0.0, 1.0);
    if (v_local_pos.y < -0.05) {
        is_top_surface = 0.0;
    }
    
    // Phân tích màu gốc bằng HSV
    vec3 hsv = rgb2hsv(base_col.rgb);
    float lum = dot(base_col.rgb, vec3(0.299, 0.587, 0.114));
    
    // 1. Nhận diện phần cỏ xanh (Hue: 0.18 -> 0.48, Sat > 0.12)
    float is_green_grass = smoothstep(0.15, 0.22, hsv.x) * (1.0 - smoothstep(0.44, 0.52, hsv.x)) * smoothstep(0.10, 0.25, hsv.y);
    
    // Trọng số xác định điểm này là mặt nền đảo (vừa nằm ở mặt trên, vừa là lớp cỏ)
    float ground_weight = max(is_top_surface * 0.9, is_green_grass);
    ground_weight = clamp(ground_weight, 0.0, 1.0);
    
    // 2. Nhận diện các tinh thể phát sáng (Cyan/Lam ngọc: Hue 0.48 -> 0.58, Sat > 0.35)
    float is_crystal = smoothstep(0.47, 0.51, hsv.x) * (1.0 - smoothstep(0.57, 0.62, hsv.x)) * smoothstep(0.35, 0.55, hsv.y);
    if (is_top_surface > 0.5) {
        is_crystal = 0.0; // Tinh thể chỉ mọc ở vách đá thân đảo
    }
    
    // Áp dụng màu nền (Ground) với bảo toàn chi tiết sáng tối tự nhiên
    vec3 tinted_ground = ground_tint_color.rgb * (lum * 1.75 + 0.15);
    
    // Áp dụng màu đá vách núi (Rock)
    vec3 tinted_rock = base_col.rgb * rock_tint_color.rgb;
    
    // Áp dụng màu tinh thể (Crystal)
    vec3 tinted_crystal = crystal_tint_color.rgb * (lum * 1.5 + 0.2);
    
    // Kết hợp theo từng phân vùng
    vec3 final_color = mix(tinted_rock, tinted_crystal, is_crystal * 0.9);
    final_color = mix(final_color, tinted_ground, ground_weight * tint_intensity);
    
    ALBEDO = final_color;
    ROUGHNESS = mix(mr.g * roughness_override, 0.92, ground_weight);
    METALLIC = mix(mr.b, 0.0, ground_weight);
    
    // Hiệu ứng phát sáng nhẹ cho tinh thể
    if (is_crystal > 0.3) {
        EMISSION = crystal_tint_color.rgb * (is_crystal * 1.2);
    }
}
