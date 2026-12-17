shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_always;
// Lies across an open boat and paints nothing. The sea behind it isn't drawn, so the inside stays dry.

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
