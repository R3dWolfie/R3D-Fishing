shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Strings of bubbles that slip out under the eaves of a room and wobble up.
global uniform float wave_time;
// x: its own number, y: seconds between two strings, z: metres it rises, w: size
varying float life;

void vertex() {
	float own = INSTANCE_CUSTOM.x;
	float beat = wave_time / INSTANCE_CUSTOM.y + floor(own) * 0.377;
	life = fract(beat) * INSTANCE_CUSTOM.y / 3.6 - fract(own) * 0.55;
	float live = step(0.0, life) * step(life, 1.0);
	float wobble = life * 9.0 + fract(own) * 20.0;
	VERTEX *= INSTANCE_CUSTOM.w * (0.6 + life * 0.7) * live * vec3(1.0 + 0.12 * sin(wobble * 2.0), 1.0 - 0.12 * sin(wobble * 2.0), 1.0);
	VERTEX += vec3(sin(wobble) * 0.11, life * INSTANCE_CUSTOM.z, cos(wobble * 0.8) * 0.11);
}

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	ALBEDO = vec3(0.78, 0.96, 0.96);
	ALPHA = (0.10 + 0.62 * rim) * (1.0 - smoothstep(0.75, 1.0, life));
}
