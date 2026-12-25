shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Inside the Night globe: the six sights, small, one after another, turning slowly.
// CUSTOM0: which of the six, two numbers of its own, and 1 when it's a speck of light.
#include "answer.gdshaderinc"
const float EACH = 9.0;
varying float shine;
varying vec3 tint;
varying flat float speck;

vec3 place_of(float which, vec2 own, float t, float now) {
	float a = own.x * 6.2831853;
	if (which < 0.5) {                                   // up like snow
		float up = fract(own.y * 7.0 + now * (0.05 + 0.04 * own.x));
		float r = 0.020 + 0.085 * sqrt(own.y) * (0.5 + up);
		return vec3(cos(a) * r, -0.07 + 0.19 * up, sin(a) * r);
	}
	if (which < 1.5) {                                   // rings that rise
		float ring = floor(own.y * 4.0);
		float up = fract(ring * 0.25 + now * 0.11);
		float r = 0.014 + 0.085 * up;
		return vec3(cos(a) * r, 0.005 + 0.12 * up, sin(a) * r);
	}
	if (which < 2.5) {                                   // lamps on their way up a tree
		float up = fract(own.y + now * 0.035);
		float b = up * 5.0 * 6.2831853;
		float r = mix(0.082, 0.006, pow(up, 0.88));
		return vec3(cos(b) * r, -0.095 + 0.20 * up, sin(b) * r);
	}
	if (which < 3.5) {                                   // a burst, slowly
		float grown = 1.0 - exp(-fract(now / 4.5) * 4.0);
		float y = own.y * 2.0 - 1.0;
		vec3 way = vec3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y));
		return vec3(0.0, 0.03, 0.0) + way * 0.105 * grown - vec3(0.0, 0.03 * fract(now / 4.5), 0.0);
	}
	if (which < 4.5) {                                   // a flower somebody swims
		float b = a + now * 0.25;
		float r = 0.066 + 0.030 * cos(b * 5.0);
		return vec3(cos(b) * r, 0.022 + 0.028 * sin(b * 5.0 + 0.7), sin(b) * r);
	}
	float y = own.y * 1.5 - 0.5;                          // and a sky
	float r = sqrt(max(0.0, 1.0 - y * y)) * 0.125 * sqrt(fract(own.x * 13.7));
	return vec3(cos(a) * r, y * 0.125, sin(a) * r);
}

void vertex() {
	float now = wave_time + MODEL_MATRIX[3].x * 3.0;
	float turn = now / EACH;
	float which = mod(floor(turn), 6.0);
	float in_ = fract(turn);
	float on = abs(CUSTOM0.x - which) < 0.5 ? smoothstep(0.0, 0.12, in_) * (1.0 - smoothstep(0.88, 1.0, in_)) : 0.0;
	speck = CUSTOM0.w;
	vec3 v = VERTEX;
	if (speck > 0.5) {
		v = v * on * (0.7 + 0.6 * CUSTOM0.z) + place_of(CUSTOM0.x, CUSTOM0.yz, in_, now);
		shine = on * (0.75 + 0.25 * sin(now * 2.0 + CUSTOM0.y * 50.0));
		if (CUSTOM0.x > 2.5 && CUSTOM0.x < 3.5) {
			shine *= 1.0 - smoothstep(0.72, 1.0, fract(now / 4.5));
		}
	} else {
		v.x += 0.004 * sin(now * 0.9 + v.y * 20.0) * smoothstep(-0.1, 0.1, v.y);
		v = vec3(v.x, (v.y + 0.12) * on - 0.12, v.z) * vec3(mix(0.3, 1.0, on), 1.0, mix(0.3, 1.0, on));
		v *= step(0.001, on);
		shine = on;
	}
	float a = now * 0.22;
	VERTEX = vec3(v.x * cos(a) + v.z * sin(a), v.y, -v.x * sin(a) + v.z * cos(a));
	NORMAL = vec3(NORMAL.x * cos(a) + NORMAL.z * sin(a), NORMAL.y, -NORMAL.x * sin(a) + NORMAL.z * cos(a));
	VERTEX *= on > 0.0 ? 1.0 : 0.0;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 0.9;
	EMISSION = speck > 0.5 ? c * 2.2 * shine : c * (0.32 + (1.0 - COLOR.a) * 1.6) * shine;
}
