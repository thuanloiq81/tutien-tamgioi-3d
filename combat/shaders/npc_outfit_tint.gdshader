shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform sampler2D metallic_roughness_texture : hint_default_white, filter_linear_mipmap;
uniform vec4 target_tint_color : source_color = vec4(0.1, 0.95, 0.4, 1.0);
uniform float tint_intensity : hint_range(0.0, 1.0) = 0.95;

// Chuyển đổi RGB sang HSV
vec3 rgb2hsv(vec3 c) {
    vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
    vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));

    float d = q.x - min(q.w, q.y);
    float e = 1.0e-10;
    return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

void fragment() {
    vec4 tex_color = texture(albedo_texture, UV);
    vec3 hsv = rgb2hsv(tex_color.rgb);
    
    // Vùng da người thật: Hue [0.03 .. 0.11] (màu be hồng, cam đào), Saturation vừa phải [0.22 .. 0.58], độ sáng vừa [0.45 .. 0.88]
    // Tóc đen tuyền / mắt: Value rất thấp <= 0.12
    bool is_skin = (hsv.x >= 0.03 && hsv.x <= 0.11) && (hsv.y >= 0.22 && hsv.y <= 0.58) && (hsv.z >= 0.45 && hsv.z <= 0.88);
    bool is_pure_black = (hsv.z <= 0.12);

    vec3 final_rgb = tex_color.rgb;
    
    // Nếu không phải da mặt / da tay: nhuộm màu rực rỡ và rõ nét cho toàn bộ quần áo
    if (!is_skin && !is_pure_black) {
        // Lấy sắc độ sáng (Luminance) của nếp vải gốc
        float lum = dot(tex_color.rgb, vec3(0.299, 0.587, 0.114));
        // Hòa trộn màu áo mới với độ sáng của nếp vải
        vec3 cloth_color = target_tint_color.rgb * (lum * 1.5);
        final_rgb = mix(tex_color.rgb, cloth_color, tint_intensity);
    }

    ALBEDO = final_rgb;

    vec4 mr = texture(metallic_roughness_texture, UV);
    ROUGHNESS = mr.g;
    METALLIC = mr.b;
}
