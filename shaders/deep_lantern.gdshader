shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// A paper-lantern jelly on its slow way up or down the Well.
#include "answer.gdshaderinc"
#include "deep_lantern.gdshaderinc"
varying vec3 where;
varying float mine;

void vertex() {
	float own = INSTANCE_CUSTOM.z * 6.283 + INSTANCE_CUSTOM.x * 40.0;
	float beat = sin(wave_time * 1.25 + own);
	if (VERTEX.y > -0.02) {
		float rim = 1.0 - clamp(VERTEX.y / 0.7, 0.0, 1.0);
		VERTEX.xz *= 1.0 - 0.13 * rim * (0.5 + 0.5 * beat);
		VERTEX.y *= 1.0 + 0.07 * beat;
	} else {
		float down = -VERTEX.y;
		VERTEX.x += sin(wave_time * 0.9 + own + down * 2.4) * 0.13 * down;
		VERTEX.z += cos(wave_time * 0.7 + own + down * 2.1) * 0.13 * down;
	}
	// Each one dozes looking its own way, turning slowly.
	float a = own + 0.5 * sin(wave_time * 0.13 + own);
	mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	VERTEX.xz = turn * VERTEX.xz;
	NORMAL.xz = turn * NORMAL.xz;
	VERTEX += lantern_at(INSTANCE_CUSTOM, wave_time) + vec3(0.0, beat * 0.09, 0.0);
	mine = 0.45 + 0.55 * INSTANCE_CUSTOM.w;
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	// Paper lit from inside: brightest where you look straight through.
	float through = 0.55 + 0.45 * abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = c * 0.6;
	ROUGHNESS = 1.0;
	EMISSION = c * (0.22 + (1.0 - COLOR.a) * 1.9 * through) * mine * (1.0 + 4.0 * answer(where));
}
