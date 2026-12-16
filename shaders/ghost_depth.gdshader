shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled, depth_draw_always;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += 0.0003 * POSITION.w;
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
