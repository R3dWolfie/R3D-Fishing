shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// The moving parts of a home's sparks under water: the snail's leaf, the cap on its
// spring, the pot, the lamps. Everything runs on the shared clock. The paint rules are
// lowpoly's: alpha below 1 glows, here as much as the piece is working.
#include "answer.gdshaderinc"
const int LEAF = 1;
const int CAP = 2;
const int POT = 3;
const int JELLY = 4;
const int FISH = 5;
const int EMBER = 6;
const int MINNOW = 7;
global uniform vec4 spark_sky;            // this computer's clock, the sun
#include "hull_dry.gdshaderinc"
uniform int mode = 0;
uniform float glow_strength = 2.3;
// How much it works 0 to 1; LEAF: 1 when it floats, POT: when it last burped; LEAF: how
// high the leaf hangs over the foot; its own number, so no two move in step.
instance uniform vec4 sea_state = vec4(0.0, 0.0, 1.6, 0.0);
instance uniform vec4 sea_spin;           // angle, speed, since when
varying vec3 where;
varying float lit;

// Keep in step with Ocean.height.
float wave(vec2 p) {
	return 0.16 * sin(p.x * 0.23 + wave_time * 0.9)
		+ 0.12 * sin(p.y * 0.31 - wave_time * 1.1 + p.x * 0.1)
		+ 0.06 * sin((p.x + p.y) * 0.6 + wave_time * 1.7);
}

vec2 turn(vec2 v, float a) {
	return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a));
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float own = sea_state.w;
	float part = CUSTOM0.w;
	float time = wave_time;
	lit = mix(0.10, 1.0, clamp(sea_state.x, 0.0, 1.0));
	if (mode == LEAF) {
		vec2 drift = vec2(sin(time * 0.31 + own), cos(time * 0.27 + own * 1.7)) * min(0.5, sea_state.z * 0.045);
		float still = sea_state.z;
		if (part == 1.0) {
			// The line: its height is 0 to 1 along the way up.
			float t = VERTEX.y;
			float top = still + (sea_state.y > 0.5 ? wave(root.xz) : 0.09 * sin(time * 0.6 + own)) - 0.04;
			float bow = sin(t * 3.1416) * min(0.35, still * 0.03);
			VERTEX = vec3(VERTEX.x + drift.x * t * t + bow * sin(time * 0.5 + t * 3.0 + own), mix(0.88, top, t), VERTEX.z + drift.y * t * t + bow * cos(time * 0.43 + t * 2.0));
		} else if (part >= 2.0 && part < 4.0) {
			// Opens in the light and curls up for the night.
			float open = smoothstep(-0.10, 0.16, spark_sky.y);
			float r = length(VERTEX.xz);
			VERTEX.y += r * r * (1.0 - open) * 0.62;
			VERTEX.xz *= mix(1.0 - 0.30 * smoothstep(0.0, 1.2, r), 1.0, open);
			vec3 at = VERTEX;
			at.xz += drift;
			vec2 far = root.xz + (mat3(MODEL_MATRIX) * at).xz;
			at.y += still + (sea_state.y > 0.5 ? wave(far) : 0.09 * sin(time * 0.6 + own) + 0.05 * sin(time * 0.9 + at.x * 1.4 + own));
			VERTEX = at;
		} else if (part == 4.0) {
			// The snail looks about.
			VERTEX.x += (VERTEX.y - 0.36) * 0.12 * sin(time * 0.7 + own);
			VERTEX.z += (VERTEX.y - 0.36) * 0.10 * sin(time * 0.43 + own * 2.0);
		}
	} else if (mode == CAP) {
		if (part == 2.0) {
			float a = sea_spin.x + sea_spin.y * (spark_sky.x - sea_spin.z);
			VERTEX.xz = turn(VERTEX.xz, a);
			NORMAL.xz = turn(NORMAL.xz, a);
		}
		if (part >= 1.0) {
			// Breathes on the spring, and now and then a big bubble lifts it.
			float hop = pow(max(0.0, sin(time * 0.8 + own)), 14.0) * 0.085 * (0.6 + sea_state.x);
			float breath = 0.018 * sin(time * 2.1 + own);
			VERTEX.xz *= 1.0 - breath * 0.6 + hop * 0.2;
			VERTEX.y *= 1.0 + breath;
			VERTEX.y += hop;
			VERTEX.x += hop * 0.25 * (VERTEX.y - 0.2) * sin(own * 7.0 + floor(time * 0.8 / 6.2832 + own));
		}
		if (part == 3.0) {
			lit = 0.55 + 0.45 * sin(time * 1.7 + own);      // the ember window, always warm
		}
	} else if (mode == POT) {
		bool awake = sea_state.x > 0.01;
		float since = time - sea_state.y;
		float burp = since >= 0.0 && since < 0.8 ? sin(clamp(since / 0.8, 0.0, 1.0) * 3.1416) : 0.0;
		float breath = awake ? sin(time * 3.2 + own) : sin(time * 1.1 + own);
		vec2 wide = VERTEX.xz * (0.018 * breath + 0.07 * burp) * smoothstep(1.0, 0.45, abs(VERTEX.y - 0.52) * 1.6);
		if (part == 2.0) {
			float rattle = awake ? abs(sin(time * 8.5 + own)) * 0.018 : 0.0;
			VERTEX.y += rattle + burp * 0.13;
			VERTEX.x += (VERTEX.y - 0.95) * burp * 0.5;
			VERTEX.y += VERTEX.x * burp * 0.22;
		} else {
			VERTEX.xz += wide;
			VERTEX.y *= 1.0 - 0.012 * breath - 0.03 * burp;
		}
		if (part == 3.0) {
			// Eyes open: they blink. Shut while it naps.
			float blink = awake ? 1.0 - 0.92 * pow(max(0.0, sin(time * 0.9 + own)), 90.0) : 0.0;
			VERTEX.y = mix(CUSTOM0.y, VERTEX.y, blink);
			VERTEX.z -= (1.0 - step(0.05, blink)) * 0.14;
		} else if (part == 4.0) {
			VERTEX.z -= awake ? 0.14 : 0.0;
		} else if (part == 5.0) {
			lit = awake ? 0.75 + 0.25 * sin(time * 5.0 + own) : 0.05;
		}
	} else if (mode == JELLY) {
		float beat = time * 1.7 + own;
		float bob = 0.055 * sin(time * 0.8 + own);
		if (part == 1.0) {
			float edge = smoothstep(0.22, -0.06, VERTEX.y - CUSTOM0.y);
			VERTEX.xz *= 1.0 + 0.09 * sin(beat) * edge;
			VERTEX.y += bob - 0.03 * sin(beat) * edge;
		} else if (part == 2.0) {
			float t = CUSTOM0.x;
			VERTEX.xz += vec2(sin(beat - t * 3.4), cos(beat * 0.83 - t * 2.9)) * 0.075 * t;
			VERTEX.y += bob + 0.03 * sin(beat - 0.8) * t;
		} else if (part == 3.0) {
			VERTEX.y += bob * CUSTOM0.x;
		}
		lit *= (0.86 + 0.14 * sin(beat)) * 0.55;
	} else if (mode == FISH) {
		float puff = sea_state.x * (0.5 + 0.5 * sin(time * 2.6 + own));
		if (part == 1.0) {
			VERTEX.xz *= 1.0 + 0.06 * puff;
			VERTEX.y += 0.02 * puff;
		} else if (part == 2.0) {
			float side = sin(time * (1.2 + 2.6 * sea_state.x) + own) * 0.22;
			vec2 v = turn(vec2(VERTEX.x - CUSTOM0.x, VERTEX.z - CUSTOM0.z), side * sign(CUSTOM0.x + 0.001));
			VERTEX.xz = v + CUSTOM0.xz;
		}
	} else if (mode == EMBER) {
		lit *= 0.8 + 0.2 * sin(time * 1.3 + root.x * 3.0 + VERTEX.x * 7.0);
	} else if (mode == MINNOW) {
		// Little fish going round in the warmth. Custom: how wide, start, how high, pace.
		vec4 c = INSTANCE_CUSTOM;
		float a = c.y * 6.2832 + time * mix(0.35, 0.75, c.w) * (c.w > 0.5 ? 1.0 : -1.0);
		float r = c.x + 0.10 * sin(time * 0.6 + c.y * 20.0);
		float go = c.w > 0.5 ? 1.0 : -1.0;
		vec3 v = VERTEX;
		v.x += 0.05 * sin(time * 9.0 + c.y * 40.0 - v.z * 12.0) * smoothstep(-0.05, 0.25, v.z);
		// -Z is where it's going.
		vec3 ahead = vec3(-sin(a), 0.0, cos(a)) * go;
		vec3 side = vec3(cos(a), 0.0, sin(a));
		float size = length(MODEL_MATRIX[0].xyz);
		vec3 at = root + side * r + vec3(0.0, c.z + 0.06 * sin(time * 0.8 + c.y * 30.0), 0.0);
		size *= in_hull(at) ? 0.0 : 1.0;            // not through a Coconut parked on their spring
		vec3 place = at + (side * v.x * go + vec3(0.0, v.y, 0.0) - ahead * v.z) * size;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
		NORMAL = normalize(side * NORMAL.x * go + vec3(0.0, NORMAL.y, 0.0) - ahead * NORMAL.z);
		lit = 1.0;
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float warm = 1.0 - COLOR.a;
	float call = warm > 0.01 ? answer(where) : 0.0;
	ALBEDO = c;
	ROUGHNESS = 0.92;
	EMISSION = c * warm * glow_strength * lit * (1.0 + 3.0 * call) + answer_light(where, c);
}
