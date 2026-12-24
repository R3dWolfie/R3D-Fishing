shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;
// Steam over the puddle, and the bubble's little puffs. CUSTOM: where it starts, its own number.
global uniform float wave_time;
global uniform float daylight;
global uniform vec4 wind;
varying float fade;

void vertex() {
	float n = INSTANCE_CUSTOM.x;
	float rise = fract(wave_time * (0.13 + 0.05 * n) + n * 7.31);
	VERTEX *= mix(0.35, 1.45, rise);
	VERTEX.y += rise * 0.85;
	VERTEX.xz += vec2(sin(n * 31.0 + rise * 3.0), cos(n * 24.0 + rise * 2.4)) * 0.16 * rise;
	fade = sin(rise * PI) * 0.24;
}

void fragment() {
	float cotton = pow(clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.7);
	ALBEDO = vec3(1.0, 0.97, 0.92) * mix(0.13, 1.0, daylight);
	ALPHA = fade * cotton * mix(0.45, 1.0, daylight);
}
