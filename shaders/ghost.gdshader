shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// The piece you're about to place. Drawn after ghost_depth has marked which
// faces are in front, so you never see its insides or fight with the floor.
uniform vec4 tone : source_color = vec4(0.45, 1.0, 0.85, 1.0);
uniform float strength = 0.6;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z += 0.00035 * POSITION.w;
}

void fragment() {
	float light = 0.72 + 0.28 * abs(NORMAL.y * 0.6 + NORMAL.x * 0.3 + 0.1);
	ALBEDO = mix(tone.rgb, pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)), 0.35) * light;
	ALPHA = strength;
}
