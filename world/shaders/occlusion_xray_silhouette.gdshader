shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, blend_mix, cull_back;

// Bóng X-Ray Tiên Khí hiện xuyên công trình / đồi núi / tán cây khi nhân vật hoặc quái bị che tầm nhìn camera cố định
// Chỉ vẽ ĐÚNG phần bị che khuất (frag_dist > scene_dist + 0.18m), 0 ảnh hưởng khi đang đứng lộ thiên!
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 silhouette_color : source_color = vec4(0.22, 0.86, 1.0, 0.56);
uniform vec4 rim_color : source_color = vec4(1.0, 0.92, 0.55, 0.92);

void fragment() {
	float raw_depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth * 2.0 - 1.0);
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
#endif
	vec4 view_scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_scene.xyz /= max(0.0001, abs(view_scene.w)) * sign(view_scene.w == 0.0 ? 1.0 : view_scene.w);
	float scene_dist = -view_scene.z;
	float frag_dist = -VERTEX.z;

	// Nếu mảnh thân thể này đang đứng TRƯỚC hoặc ngang mặt phẳng hiển thị -> bỏ qua, giữ nguyên màu gốc
	if (frag_dist <= scene_dist + 0.18) {
		discard;
	}

	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.85);
	ALBEDO = mix(silhouette_color.rgb, rim_color.rgb, fresnel);
	ALPHA = clamp(mix(silhouette_color.a, rim_color.a, fresnel), 0.18, 0.92);
}
