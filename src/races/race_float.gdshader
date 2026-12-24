shader_type spatial;
render_mode cull_disabled, diffuse_burley;

global uniform float wave_time;
global uniform float daylight;
#include "res://shaders/sea_level.gdshaderinc"
uniform float floating = 0.0;
uniform float flag = 0.0;
uniform float lamp = 0.0;

void vertex() {
	vec2 at = MODEL_MATRIX[3].xz;
	float phase = wave_time * 1.4 + dot(at, vec2(0.25, 0.29));
	float water = 0.16 * sin(at.x * 0.23 + wave_time * 0.9)
		+ 0.12 * sin(at.y * 0.31 - wave_time * 1.1 + at.x * 0.1)
		+ 0.06 * sin((at.x + at.y) * 0.6 + wave_time * 1.7);
	VERTEX.y += floating * (0.67 * water * sea_level.w + sea_swell(at) + VERTEX.x * sin(phase) * 0.06);
	VERTEX.x += floating * VERTEX.y * sin(phase) * 0.04;
	VERTEX.z += flag * max(VERTEX.x, 0.0) * sin(phase * 2.8 - VERTEX.x * 8.0) * 0.22;
}

void fragment() {
	ALBEDO = COLOR.rgb * 0.83;
	ROUGHNESS = 0.83;
	EMISSION = COLOR.rgb * lamp * (0.13 + 1.9 * (1.0 - smoothstep(0.2, 0.55, daylight)));
}
