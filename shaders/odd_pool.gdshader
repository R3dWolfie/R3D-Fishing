shader_type spatial;
render_mode depth_draw_never, specular_schlick_ggx;
// A puddle the sea has left behind: clear in the middle, a bright line at its edge, and the sky in it.

void fragment() {
	float edge = UV.x;
	vec3 n = normalize(vec3(0.05 * sin(UV.y * 3.0 + TIME * 1.1) + 0.04 * sin(edge * 9.0 - TIME * 1.7), 1.0, 0.05 * cos(UV.y * 4.0 - TIME * 0.9)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float look = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(vec3(0.20, 0.62, 0.66), vec3(0.72, 0.88, 0.96), look);
	ROUGHNESS = 0.06;
	SPECULAR = 0.8;
	float rim = smoothstep(0.86, 0.95, edge) * (1.0 - smoothstep(0.97, 1.0, edge));
	EMISSION = vec3(0.9, 1.0, 1.0) * rim * 0.25;
	ALPHA = (1.0 - smoothstep(0.95, 1.0, edge)) * mix(0.42, 0.86, look) + rim * 0.3;
}
