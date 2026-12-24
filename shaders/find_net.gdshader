shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
global uniform float wave_time;
uniform float span = 1.0;
#include "sea_level.gdshaderinc"
instance uniform float lift_at = -100.0;

float wave(vec2 xz) {
	return sea_high(xz);
}

void vertex() {
	float u = clamp(VERTEX.x / span, 0.0, 1.0);
	float middle = sin(3.14159 * u);
	vec2 a = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	vec2 b = (MODEL_MATRIX * vec4(span, 0.0, 0.0, 1.0)).xz;
	float lift = 0.64 * sin(3.14159 * clamp((wave_time - lift_at) / 3.2, 0.0, 1.0));
	VERTEX.z += middle * (0.11 + 0.07 * sin(wave_time * 0.84 + u * 5.0)) * max(-VERTEX.y, 0.0);
	VERTEX.y += mix(wave(a), wave(b), u) - (0.16 - lift) * middle;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.94;
}
