shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The hum of the echo shell, a thin film growing outwards.
uniform float fade = 1.0;

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 3.0);
	ALBEDO = vec3(0.55, 0.95, 0.86);
	ALPHA = (0.035 + rim * 0.38) * fade * fade;
}
