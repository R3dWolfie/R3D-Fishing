shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// What sleeps in the first places by day and wakes at night: buds on the snow coral, the
// singers of the Little Choir, the sea stars under the fireworks, and the pebbles round them all.
// Alpha below 1 glows, like everywhere. CUSTOM0 says which part of the body it is.
#include "night.gdshaderinc"
#include "night_choir.gdshaderinc"
const int PEBBLE = 1;
const int CORAL = 2;
const int EEL = 3;
const int FLOWER = 4;
const int MOUND = 5;
const int MANY = 16;
uniform int mode = 0;
uniform vec3 middle;
uniform vec4 bursts[MANY];
uniform float glow_strength = 1.25;
uniform vec3 sand = vec3(0.6);       // the colour of the ground there
varying vec3 where;
varying float lift;                  // how much the glowing parts shine
varying float body;                  // a little light of its own, so it's seen in the dark

vec3 lean_z(vec3 v, float a) {
	return vec3(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a), v.z);
}

vec3 lean_x(vec3 v, float a) {
	return vec3(v.x, v.y * cos(a) - v.z * sin(a), v.y * sin(a) + v.z * cos(a));
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float open = 1.0 - 0.9 * shy;
	lift = 0.0;
	body = 0.0;
	if (mode == PEBBLE) {
		// Round the ring runs a slow soft light, so you see from afar where to stop.
		vec2 off = root.xz - middle.xz;
		float a = atan(off.y, off.x);
		float night = between(0.0, 0.05, 0.94, 1.0);
		lift = max(night * (0.09 + 0.15 * pow(0.5 + 0.5 * sin(a * 2.0 - wave_time * 0.5), 3.0)) * open, 0.045 * dim);
	} else if (mode == CORAL) {
		// Buds open one after another from the middle out, each with a pearl in it.
		float far = distance(root.xz, middle.xz) / 5.0;
		float own = chance(CUSTOM0.x * 3.7 + CUSTOM0.z * 9.1 + root.x);
		float wake = upto(0.02 + 0.10 * far + 0.10 * own, 0.09 + 0.10 * far + 0.10 * own) * (1.0 - upto(0.84 + 0.08 * own, 0.96)) * open;
		if (CUSTOM0.w > 0.5) {
			float puff = 1.0 + 0.06 * sin(wave_time * 1.4 + own * 6.3);
			VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * mix(0.55, 1.18 * puff, wake);
			lift = wake * (0.26 + 0.20 * sin(wave_time * 1.1 + own * 6.3 - far * 3.0)) + wake * between(0.50, 0.57, 0.66, 0.84) * 0.35;
		} else {
			body = wake * 0.10;
		}
	} else if (mode == EEL) {
		// Custom data: row, which way it looks, when it comes up, and one of its own.
		vec4 own = INSTANCE_CUSTOM;
		float row = floor(own.x * 4.0 + 0.5);
		float since = max(phase, 0.0) * seconds;
		float first = 0.035 + row * 0.105 + own.z * 0.075;
		float up = upto(first, first + 0.045) * (1.0 - upto(0.862 + 0.085 * own.w, 0.905 + 0.085 * own.w)) * (1.0 - 0.82 * shy);
		float loud = phase < 0.0 ? 0.0 : singing(row, own.w, since, seconds) * open;
		float all = between(0.55, 0.60, 0.78, 0.82);
		vec3 v = VERTEX;
		float high = clamp(v.y, 0.0, 1.0);
		if (CUSTOM0.w > 2.5) {
			v = CUSTOM0.xyz + (v - CUSTOM0.xyz) * mix(1.0, 0.02, smoothstep(0.45, 0.85, up));       // lids
		} else if (CUSTOM0.w > 1.5) {
			v = CUSTOM0.xyz + (v - CUSTOM0.xyz) * vec3(mix(0.55, 1.15, loud), mix(0.16, 1.25, loud), 1.0);       // the mouth
		}
		// Together to one side and the other, the head a little behind. A bow at the end.
		float beat = since / BEAT * 3.14159 * 0.5;
		float swing = sin(beat - high * 0.9 - row * 0.35) * (0.16 + 0.20 * all) * up;
		float bow = between(0.825, 0.845, 0.86, 0.88) * 0.95;
		float nod = 0.05 * sin(beat * 2.0 - high) * up - 0.10 * all * up - 0.10 * loud + bow;
		v = lean_z(v - vec3(0.0, 0.0, 0.0), swing * high);
		v = lean_x(v, -nod * high);
		vec3 n = lean_x(lean_z(NORMAL, swing * high * 1.6), -nod * high * 1.6);
		// By day only the tops of their heads look out of the sand.
		v.y -= mix(0.80, 0.0, up);
		float look = own.y * 6.2831853;
		VERTEX = turned(v, look);
		NORMAL = turned(n, look);
		lift = 0.22 * up + 0.85 * loud;
		body = up * (0.17 + 0.15 * loud) + 0.05 * dim * (1.0 - up);
	} else if (mode == FLOWER) {
		// Custom data: how far out it lies, and three of its own.
		vec4 own = INSTANCE_CUSTOM;
		float first = 0.03 + own.x * 0.17;
		float wake = upto(first, first + 0.09) * (1.0 - upto(0.86 + 0.06 * own.x, 0.96)) * open;
		if (CUSTOM0.w > 0.5) {
			// A petal, from its foot: closed it stands up in a bud, open it lies back.
			float far = CUSTOM0.z;
			float wave = 0.10 * sin(wave_time * 0.9 + far * 2.0 + own.y * 6.3 + CUSTOM0.x * 3.0);
			float foot = mix(0.75, 0.24 + wave, wake);
			float curl = mix(2.10, -0.5, wake) * far;
			float a = foot + curl;
			float m = foot + curl * 0.5;
			vec2 way = CUSTOM0.xy;
			float along = dot(VERTEX.xz, way);
			float over = VERTEX.y;
			vec2 side = VERTEX.xz - way * along;
			float reach = along - 0.10;
			vec3 v = vec3(way.x, 0.0, way.y) * (0.10 + reach * cos(m) - over * sin(a)) + vec3(side.x, 0.0, side.y) * mix(1.0 - 0.45 * far * far, 1.0, wake);
			v.y = 0.07 + reach * sin(m) + over * cos(a);
			VERTEX = v;
			float n_out = dot(NORMAL.xz, way);
			vec2 n_side = NORMAL.xz - way * n_out;
			NORMAL = normalize(vec3(way.x, 0.0, way.y) * (n_out * cos(a) - NORMAL.y * sin(a)) + vec3(n_side.x, n_out * sin(a) + NORMAL.y * cos(a), n_side.y));
		}
		float flash = 0.0;
		for (int i = 0; i < MANY; i++) {
			float since = (phase - bursts[i].w) * seconds - own.x * 2.2;
			flash += since > 0.0 ? smoothstep(0.0, 0.6, since) * exp(-since * 0.42) : 0.0;
		}
		lift = wake * (0.20 + 0.10 * sin(wave_time * 0.8 - own.x * 7.0) + 0.62 * min(flash, 1.4)) + 0.05 * dim * (1.0 - wake);
		body = wake * (0.07 + 0.06 * min(flash, 1.4)) + 0.075 * dim * (1.0 - wake);
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float warm = 1.0 - COLOR.a;
	if (mode == MOUND) {
		c = sand * mix(0.80, 1.06, COLOR.r);
	}
	ALBEDO = c;
	ROUGHNESS = 0.95;
	EMISSION = c * warm * glow_strength * lift + c * body + answer_light(where, c);
	if (mode == PEBBLE) {
		EMISSION += c * lift * vec3(0.80, 0.95, 1.0);
	}
	EMISSION *= 1.0 + 1.5 * answer(where) * step(0.01, lift);
}
