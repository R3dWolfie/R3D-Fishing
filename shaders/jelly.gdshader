shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// A bell that squeezes and drifts, arms trailing behind. Nothing here needs a script.
#include "answer.gdshaderinc"
#include "hull_dry.gdshaderinc"
global uniform float daylight;
varying vec3 tint;
varying vec3 where;
varying float bell;

void vertex() {
	float me = INSTANCE_CUSTOM.x * 6.283;
	float beat = sin(wave_time * 1.7 + me);
	bell = smoothstep(-0.05, 0.40, VERTEX.y);
	// Far off the thin outer arms are less than a dot of the picture and would only twinkle.
	float gone = smoothstep(16.0, 26.0, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD)) * step(0.2, length(VERTEX.xz));
	if (VERTEX.y > -0.01) {
		float rim = 1.0 - clamp(VERTEX.y / 0.45, 0.0, 1.0);
		VERTEX.xz *= 1.0 - 0.2 * rim * (0.5 + 0.5 * beat);
		VERTEX.y *= 1.0 + 0.1 * beat;
	} else {
		float down = -VERTEX.y;
		VERTEX.x += sin(wave_time * 1.1 + me + down * 3.0) * 0.12 * down;
		VERTEX.z += cos(wave_time * 0.9 + me + down * 2.6) * 0.12 * down;
		VERTEX.y *= 1.0 - gone;
	}
	VERTEX.y += beat * 0.12 + sin(wave_time * 0.21 + me * 2.0) * 1.6;
	VERTEX.x += sin(wave_time * 0.13 + me * 3.0) * 1.8;
	VERTEX.z += cos(wave_time * 0.11 + me) * 1.8;
	tint = COLOR.rgb;
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (in_hull(where)) { discard; }
	vec3 c = pow(tint, vec3(2.2));
	// Glass and jelly: brightest where you look along the skin, with a soft lamp in the middle.
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	ALBEDO = c * mix(0.42, 0.72, bell);
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 + 5.0 * answer(where)) * (0.12 + (1.0 - COLOR.a) * mix(0.75, 1.5, 1.0 - daylight) + rim * 0.55);
}
