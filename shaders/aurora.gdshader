shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
// Northern lights: soft curtains low over the sea that fold and sway with world time.
global uniform float wave_time;
uniform float strength = 0.0;
varying vec3 dir;

float folds(float x) {
	return sin(x) * 0.5 + sin(x * 2.3 + 1.7) * 0.3 + sin(x * 5.1 - 0.4) * 0.2;
}

void vertex() {
	dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(dir);
	if (d.y < 0.01) { discard; }
	float around = atan(d.x, d.z);
	float t = wave_time * 0.04;
	// The foot of the curtain wanders up and down; its folds slide along slowly.
	float foot = 0.13 + 0.06 * folds(around * 3.0 + t * 2.0);
	float above = d.y - foot;
	float body = smoothstep(-0.015, 0.025, above) * (1.0 - smoothstep(0.0, 0.3, above));
	float fold = 0.5 + 0.5 * sin(around * 34.0 + folds(around * 6.0 - t * 3.0) * 5.0 + t * 3.0);
	float rays = 0.7 + 0.3 * sin(around * 120.0 + folds(around * 11.0 + t) * 3.0);
	// Out over the sea, beyond the end of the pier.
	float side = smoothstep(-0.3, 0.75, dot(normalize(d.xz), normalize(vec2(-0.25, -1.0))));
	vec3 c = mix(vec3(0.2, 0.95, 0.55), vec3(0.5, 0.35, 1.0), smoothstep(0.04, 0.26, above));
	c = mix(c, vec3(1.0, 0.45, 0.7), smoothstep(0.2, 0.3, above) * 0.5);
	ALBEDO = c * body * mix(0.35, 1.0, fold) * rays * side * strength * 0.9;
}
