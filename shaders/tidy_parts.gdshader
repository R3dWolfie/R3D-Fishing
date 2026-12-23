shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// The wind-up crab, the driftwood cradle, the wheels a basket line hangs on and the fish
// in the barrel. All of it runs on the shared clock, so no script moves anything and every
// player sees the same crab swing at the same time. CUSTOM0.xyz is where a part turns and
// CUSTOM0.w which part it is. The paint rules are lowpoly's: alpha below 1 glows.
#include "answer.gdshaderinc"
const int CRAB = 1;
const int CRADLE = 2;
const int WHEEL = 3;
const int SINKING = 4;
const int ORBIT = 5;
uniform int mode = 0;
uniform float glow_strength = 2.2;
instance uniform float pace = 1.0;          // Tidy.Pace: 0 full, 1 slow, 2 wound, 3 sparks, 4 waiting
instance uniform vec4 paint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform vec4 orbit = vec4(0.3, 0.7, 0.0, 0.5);     // radius, height, start, speed
varying vec3 where;
varying float bright;

vec3 turn_x(vec3 v, float a) {
	return vec3(v.x, v.y * cos(a) - v.z * sin(a), v.y * sin(a) + v.z * cos(a));
}

vec3 turn_y(vec3 v, float a) {
	return vec3(v.x * cos(a) + v.z * sin(a), v.y, -v.x * sin(a) + v.z * cos(a));
}

vec3 turn_z(vec3 v, float a) {
	return vec3(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a), v.z);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float seed = fract(dot(root.xz, vec2(0.37, 0.71))) * 6.283;
	bright = 1.0;
	if (mode == CRAB) {
		bool works = pace > 0.5 && pace < 3.5;
		float beat = pace > 2.5 ? 1.05 : (pace > 1.5 ? 1.5 : 2.3);
		float t = fract((wave_time + seed) / beat);
		// Up slowly, down in a blink, and a small shudder through the shell when it lands.
		float raise = smoothstep(0.0, 0.62, t) * (1.0 - smoothstep(0.72, 0.8, t));
		float blow = (t - 0.82) * 14.0;
		float hit = exp(-blow * blow);
		float breath = sin(wave_time * 1.7 + seed);
		float shut = min(step(0.965, fract(wave_time * 0.21 + seed)) + step(pace, 0.5), 1.0);
		int part = int(CUSTOM0.w + 0.01);
		if (part == 3) {
			// With a full basket and somebody near, it waves.
			float near = 1.0 - smoothstep(3.0, 5.0, distance(CAMERA_POSITION_WORLD, root));
			float wave = -0.75 + 0.3 * sin(wave_time * 7.0);
			float a = works ? mix(0.42, -0.62, raise) : mix(-0.1 + 0.05 * breath, wave, pace < 0.5 ? near : 0.0);
			VERTEX = CUSTOM0.xyz + turn_x(VERTEX - CUSTOM0.xyz, a);
			NORMAL = turn_x(NORMAL, a);
		} else if (part == 4) {
			// The key on its back turns while it is wound up or has sparks.
			float a = pace > 1.5 && pace < 3.5 ? wave_time * (pace > 2.5 ? 3.4 : 1.6) : 0.3;
			VERTEX = CUSTOM0.xyz + turn_y(VERTEX - CUSTOM0.xyz, a);
			NORMAL = turn_y(NORMAL, a);
		} else if (part == 2) {
			float own = fract(CUSTOM0.w) * 6.283 * 2.0;
			VERTEX.y += works ? max(0.0, sin(wave_time * 5.0 / beat + own + seed)) * 0.028 : 0.0;
		} else if (part == 6) {
			// Eyelids: shut for a nap when the basket is full, and a blink now and then.
			VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * shut;
		} else if (part == 7) {
			// It looks at whoever comes close; otherwise at its work, or around when it waits.
			vec3 you = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - CUSTOM0.xyz;
			float close = 1.0 - smoothstep(3.0, 5.0, length(you));
			vec3 at = pace > 3.5 ? vec3(sin(wave_time * 0.6 + seed) * 0.9, 0.1, 0.6) : vec3(0.35, -0.5, 0.8);
			at = normalize(mix(at, you, close));
			VERTEX += vec3(at.x * 0.04, at.y * 0.035, 0.0) * smoothstep(-0.2, 0.3, at.z + 0.3);
			VERTEX = mix(VERTEX, CUSTOM0.xyz, shut);
		} else if (part == 5) {
			bright = pace > 2.5 && pace < 3.5 ? 1.0 : 0.05;
		}
		if (part != 2) {
			VERTEX.y += works ? -0.03 * hit + 0.012 * breath : -0.03 + 0.012 * breath;
			VERTEX.x += works ? 0.012 * sin(wave_time * 3.1 / beat + seed) : 0.0;
		}
	} else if (mode == CRADLE) {
		// The net hangs in the water: more play the lower it hangs. The corks bob.
		if (CUSTOM0.w > 1.5) {
			VERTEX.y += 0.035 * sin(wave_time * 1.6 + seed + CUSTOM0.x * 3.0);
		} else if (CUSTOM0.w > 0.5) {
			float low = clamp((1.3 - VERTEX.y) / 0.8, 0.0, 1.0);
			VERTEX.x += low * 0.075 * sin(wave_time * 0.9 + seed);
			VERTEX.z += low * 0.06 * sin(wave_time * 0.71 + seed * 1.7);
			VERTEX.y += low * 0.02 * sin(wave_time * 1.3 + seed);
		}
	} else if (mode == WHEEL) {
		if (CUSTOM0.w > 1.5) {
			VERTEX.y -= INSTANCE_CUSTOM.g;              // the foot of a mast, down to the floor
		} else if (CUSTOM0.w > 0.5) {
			float a = wave_time < INSTANCE_CUSTOM.r ? wave_time * 5.0 : 0.0;
			VERTEX = turn_z(VERTEX, a);
			NORMAL = turn_z(NORMAL, a);
		}
	} else if (mode == SINKING) {
		// Now and then something sinks down out of the blue, turning over, into the net.
		float t = fract((wave_time + seed * 9.0) / 21.0) * 2.6;
		float a = t * 5.0 + seed;
		VERTEX = turn_y(turn_z(VERTEX, 0.6 * sin(a)), a * 0.6);
		NORMAL = turn_y(turn_z(NORMAL, 0.6 * sin(a)), a * 0.6);
		float down = clamp(t, 0.0, 1.0);
		VERTEX *= step(t, 1.0) * step(0.5, pace) * smoothstep(0.0, 0.12, t);
		VERTEX += vec3(0.35 * sin(a * 0.8) * (1.0 - down), mix(5.2, 0.95, down), 0.35 * cos(a * 0.7) * (1.0 - down));
	} else if (mode == ORBIT) {
		float a = orbit.z + wave_time * orbit.w;
		VERTEX.x += sin(wave_time * 7.0 + orbit.z * 5.0 - VERTEX.z * 9.0) * 0.012 * clamp(VERTEX.z * 6.0 + 0.6, 0.0, 1.6);
		VERTEX = turn_y(VERTEX + vec3(orbit.x, 0.0, 0.0), a);
		VERTEX.y += orbit.y + 0.05 * sin(wave_time * 0.8 + orbit.z * 3.0);
		NORMAL = turn_y(NORMAL, a);
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float grain = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, paint.rgb * clamp(0.45 + grain * 1.35, 0.0, 1.15), paint.a * step(0.99, COLOR.a));
	float lit = 1.0 - COLOR.a > 0.01 ? answer(where) : 0.0;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength * bright * (1.0 + 3.0 * lit) + answer_light(where, c);
}
