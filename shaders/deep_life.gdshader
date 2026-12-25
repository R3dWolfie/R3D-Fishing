shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// What lives and moves in the deep places. Everything runs on the shared clock, so
// every player sees the same crab take the same step and no script moves anything.
// The paint rules are lowpoly's: alpha below 1 glows.
#include "answer.gdshaderinc"
const int SHELL = 1;
const int MITTENS = 2;
const int CRAB = 3;
const int COIN = 4;
const int KETTLE = 5;
const int MOTES = 6;
uniform int mode = 0;
uniform float glow_strength = 2.5;
uniform vec4 guests[8];                                  // who is near: place, and 1 when it counts
uniform sampler2D heights : filter_nearest, repeat_disable;
varying vec3 where;
varying float lift;

vec3 turn_x(vec3 v, float a) {
	return vec3(v.x, v.y * cos(a) - v.z * sin(a), v.y * sin(a) + v.z * cos(a));
}

vec3 turn_z(vec3 v, float a) {
	return vec3(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a), v.z);
}

// The ground, on the same triangles as Terrain.height.
float ground(vec2 xz) {
	vec2 f = clamp((xz + 500.0) / 2.5, vec2(0.0), vec2(399.99));
	ivec2 c = ivec2(floor(f));
	vec2 u = f - vec2(c);
	float b = texelFetch(heights, c + ivec2(1, 0), 0).r;
	float d = texelFetch(heights, c + ivec2(0, 1), 0).r;
	if (u.x + u.y < 1.0) {
		float a = texelFetch(heights, c, 0).r;
		return a + (b - a) * u.x + (d - a) * u.y;
	}
	float e = texelFetch(heights, c + ivec2(1, 1), 0).r;
	return e + (d - e) * (1.0 - u.x) + (b - e) * (1.0 - u.y);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	lift = 0.0;
	if (mode == SHELL) {
		// The same sum as DeepData.shell_open.
		float t = mod(wave_time + root.x * 1.7 + root.z * 2.3, 22.0);
		float open = smoothstep(0.0, 1.6, t) * (1.0 - smoothstep(9.0, 10.6, t));
		if (CUSTOM0.w == 1.0) {
			vec3 hinge = vec3(0.0, 0.24, 0.5);
			float a = (open * 0.95 + 0.012 * sin(wave_time * 1.3)) ;
			VERTEX = hinge + turn_x(VERTEX - hinge, a);
			NORMAL = turn_x(NORMAL, a);
		} else if (CUSTOM0.w == 2.0) {
			lift = open;                                     // the pearl lights up as the lid lifts
		}
	} else if (mode == MITTENS) {
		if (CUSTOM0.w > 0.0) {
			vec3 me = (MODEL_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz;
			float shy = 0.0;
			float hello = 0.0;
			for (int i = 0; i < 8; i++) {
				if (guests[i].w > 0.5) {
					float d = distance(guests[i].xyz, me);
					shy = max(shy, 1.0 - smoothstep(1.7, 3.0, d));
					hello = max(hello, (1.0 - smoothstep(6.0, 10.0, d)) * smoothstep(3.0, 4.2, d));
				}
			}
			float own = CUSTOM0.w * 6.283 + root.x;
			// Mittens up: they warm themselves, sway a little, and wave when somebody comes by.
			vec3 v = VERTEX - CUSTOM0.xyz;
			float wave = sin(wave_time * (0.9 + 5.2 * hello) + own) * (0.16 + 0.34 * hello);
			v = turn_z(v, wave);
			NORMAL = turn_z(NORMAL, wave);
			float in_ = smoothstep(0.0, 0.85, shy * (0.8 + 0.3 * fract(own * 0.37)));
			v *= mix(1.0, 0.28, in_);
			VERTEX = CUSTOM0.xyz + v - vec3(0.0, 0.26, 0.0) * in_;
			lift = 0.3 * hello;
		}
	} else if (mode == CRAB) {
		// Round a chimney, facing the warmth, a few steps sideways and then a rest.
		// Custom data: distance, start, pace, and which way round.
		float beat = wave_time * INSTANCE_CUSTOM.z * 0.16 + INSTANCE_CUSTOM.y * 13.0;
		float part = fract(beat);
		float walk = smoothstep(0.42, 1.0, part);
		float side = INSTANCE_CUSTOM.w > 0.5 ? 1.0 : -1.0;
		float a = INSTANCE_CUSTOM.y * 6.283 + side * (floor(beat) + walk) * 0.55;
		float going = smoothstep(0.42, 0.5, part) * (1.0 - smoothstep(0.94, 1.0, part));
		vec3 v = VERTEX;
		if (CUSTOM0.w >= 1.0 && CUSTOM0.w < 2.0) {
			v.y += max(0.0, sin(wave_time * 13.0 + CUSTOM0.w * 25.0)) * 0.07 * going;       // feet
		} else if (CUSTOM0.w >= 2.0) {
			v.y += (0.05 + 0.05 * sin(wave_time * 2.6 + CUSTOM0.w * 9.0)) * (1.0 - going);   // claws up to the warmth
			v.x -= CUSTOM0.x * (0.05 + 0.05 * sin(wave_time * 2.6)) * (1.0 - going);
		}
		v.y += abs(sin(wave_time * 6.5 + INSTANCE_CUSTOM.y * 30.0)) * 0.03 * going + 0.012 * sin(wave_time * 1.7 + INSTANCE_CUSTOM.y * 20.0);
		float size = length(MODEL_MATRIX[0].xyz);
		vec3 out_ = vec3(cos(a), 0.0, sin(a));
		vec3 across = vec3(-out_.z, 0.0, out_.x);
		vec3 at = root + out_ * INSTANCE_CUSTOM.x;
		at.y = ground(at.xz);
		// -Z looks at the chimney.
		vec3 place = at + (across * v.x + vec3(0.0, v.y, 0.0) + out_ * v.z) * size;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
		NORMAL = normalize(mat3(inverse(MODEL_MATRIX)) * (across * NORMAL.x + vec3(0.0, NORMAL.y, 0.0) + out_ * NORMAL.z));
	} else if (mode == COIN) {
		lift = pow(max(0.0, sin(wave_time * 0.8 + root.x * 3.1 + root.z * 5.3)), 24.0);
	} else if (mode == KETTLE) {
		if (CUSTOM0.w == 1.0) {
			float hop = max(0.0, sin(wave_time * 1.1)) * abs(sin(wave_time * 11.0));
			VERTEX.y += hop * 0.022;
			VERTEX = turn_z(VERTEX, sin(wave_time * 11.0) * 0.02 * max(0.0, sin(wave_time * 1.1)));
		} else if (CUSTOM0.w == 2.0) {
			float a = -wave_time * 3.2;
			VERTEX = CUSTOM0.xyz + turn_x(VERTEX - CUSTOM0.xyz, a);
			NORMAL = turn_x(NORMAL, a);
		}
	}
	if (mode == MOTES) {
		float a = wave_time * 0.45 + root.x;
		VERTEX.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xz;
		VERTEX.y += 0.03 * sin(wave_time * 0.9 + VERTEX.y * 40.0);
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float warm = 1.0 - COLOR.a;
	float breath = 0.82 + 0.18 * sin(wave_time * 1.2 + where.x * 0.7 + where.z * 0.9);
	float lit = warm > 0.01 ? answer(where) : 0.0;
	ALBEDO = c;
	ROUGHNESS = 0.9;
	EMISSION = c * warm * glow_strength * breath * (1.0 + 3.0 * lit + 1.5 * lift) + answer_light(where, c);
	if (mode == COIN) {
		EMISSION += c * lift * 5.0;
	}
}
