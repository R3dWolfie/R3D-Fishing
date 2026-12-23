shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled, specular_schlick_ggx;
// Blown glass for jars: clear in the middle, a pale rim, a window of light on the shoulder.
uniform vec4 tint : source_color = vec4(0.74, 0.95, 0.90, 1.0);

varying vec3 up_;

void vertex() {
	up_ = NORMAL;
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.2);
	vec3 n = normalize(up_);
	float a = atan(n.x, n.z);
	// A tall curved shine on the front left, and a small one across from it.
	float shine = smoothstep(0.16, 0.10, abs(a + 0.62)) * smoothstep(0.10, 0.22, n.y) * smoothstep(0.86, 0.70, n.y);
	shine = max(shine, smoothstep(0.09, 0.05, abs(a - 0.95)) * smoothstep(0.30, 0.36, n.y) * smoothstep(0.66, 0.60, n.y) * 0.6);
	ALBEDO = mix(tint.rgb, vec3(1.0), max(edge * 0.6, shine));
	EMISSION = tint.rgb * edge * 0.10 + vec3(1.0) * shine * 0.18;
	ROUGHNESS = 0.15;
	ALPHA = clamp(0.10 + edge * 0.72 + shine * 0.62, 0.0, 0.92);
}
