shader_type spatial;
render_mode cull_back, shadows_disabled, diffuse_burley;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	vec3 shine = normalize(vec3(-0.27, 0.64, 0.73));
	float glint = pow(max(0.0, dot(NORMAL, shine)), 34.0);
	ALBEDO = vec3(0.68, 0.90, 0.87);
	EMISSION = vec3(0.46, 0.70, 0.69) * (glint * 0.64 + edge * 0.24);
	ALPHA = 0.115 + edge * 0.44 + glint * 0.27;
	ROUGHNESS = 0.16;
	SPECULAR = 0.65;
}
