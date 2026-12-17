shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
varying float height;
void vertex() { height = VERTEX.y; }
void fragment() {
	if (height < -0.58) { discard; }
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	ALBEDO = vec3(0.45, 0.84, 0.78);
	ROUGHNESS = 0.22;
	EMISSION = vec3(0.18, 0.48, 0.45) * (0.3 + edge * 0.48);
	ALPHA = 0.07 + edge * 0.36;
}
