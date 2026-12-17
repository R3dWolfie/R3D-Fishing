shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
global uniform float wave_time;
uniform float phase;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 q = abs(UV * 2.0 - 1.0);
	float point = max(0.0, 1.0 - min(q.x * 6.0 + q.y, q.x + q.y * 6.0));
	float pulse = pow(0.5 + 0.5 * sin(wave_time * 2.15 + phase), 6.0);
	ALBEDO = vec3(1.0, 0.92, 0.64);
	ALPHA = point * (0.13 + 0.75 * pulse);
}
