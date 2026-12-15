shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_disabled;

uniform vec4 cloud_color : source_color = vec4(0.94, 0.98, 1.0, 0.60);
uniform vec4 rim_color : source_color = vec4(0.62, 0.88, 1.0, 1.0);
uniform float rim_power : hint_range(0.5, 5.0) = 2.2;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.65;
uniform float mist_drift : hint_range(0.0, 0.06) = 0.016;

void vertex() {
	float t = TIME * 2.0;
	float w = sin(t + VERTEX.x * 4.0 + VERTEX.z * 3.2) * mist_drift;
	VERTEX.y += w;
	VERTEX.x += cos(t * 0.8 + VERTEX.z * 3.6) * (mist_drift * 0.55);
}

void fragment() {
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, rim_power);
	float top_glow = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	ALBEDO = mix(cloud_color.rgb, vec3(1.0), top_glow * 0.18);
	ROUGHNESS = 0.92;
	EMISSION = mix(cloud_color.rgb * 0.22, rim_color.rgb, fresnel) * (0.45 + fresnel * rim_strength);
	// Trong suốt nhẹ kiểu tiên vân: tâm mỏng thanh thoát, viền sáng bồng bềnh
	ALPHA = clamp(cloud_color.a * (0.78 + fresnel * 0.42) * (0.88 + top_glow * 0.14), 0.28, 0.82);
}
