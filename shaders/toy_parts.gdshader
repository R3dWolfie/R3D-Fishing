shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// The wind-up toys: crab, snail and mole. What they do all the time (breathe, blink, look about,
// turn their key, sleep) runs here on the shared clock. What they do now and then comes from
// ToyView as a few numbers for each toy. CUSTOM0.xyz is where a part turns, CUSTOM0.w which part
// it is, and half a number more when it sits on the head. Paint like lowpoly: alpha below 1 glows.
#include "answer.gdshaderinc"
const int BODY = 1;
const int KEY = 2;
const int LEG = 3;
const int LID = 4;
const int PUPIL = 5;
const int BULB = 6;
const int STICK = 7;
const int CLAW_UP = 8;
const int CLAW_LOW = 9;
const int HEAD = 10;
const int CAP = 11;
const int TOOL = 13;
const int STALK = 14;
const float CELLS = 6.0;                    // of the scissor arm, as in ToyLooks
const float STICK_LONG = 0.24;
const float FOLDED = 0.13;
uniform vec3 shoulder = vec3(0.355, 0.37, 0.22);
uniform vec3 neck = vec3(0.0);
uniform vec3 tuck_to = vec3(0.0);           // where the head goes for the night
uniform vec3 key_axis = vec3(0.0, 1.0, 0.0);
uniform float sway = 0.0;
uniform bool digs = false;
uniform float glow_strength = 2.2;
instance uniform float pace = 4.0;          // Tidy.Pace: 0 full, 2 wound, 3 sparks, 4 waiting, 5 asleep
instance uniform vec4 act = vec4(0.0, 0.6, 0.0, 0.0);       // reach, how high the arm points, claw open, walking
instance uniform vec4 pose = vec4(0.0, 0.0, 0.0, -1000.0);  // key's angle, asleep 0 to 1, how far it turns its head, ground it comes out of
instance uniform vec4 gaze = vec4(0.0);     // where it looks, in the world, and how much
instance uniform vec4 paint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
varying vec3 where;
varying float bright;

vec3 turn_x(vec3 v, float a) {
	return vec3(v.x, v.y * cos(a) - v.z * sin(a), v.y * sin(a) + v.z * cos(a));
}

vec3 turn_y(vec3 v, float a) {
	return vec3(v.x * cos(a) + v.z * sin(a), v.y, -v.x * sin(a) + v.z * cos(a));
}

vec3 about(vec3 v, vec3 axis, float a) {
	return v * cos(a) + cross(axis, v) * sin(a) + axis * dot(axis, v) * (1.0 - cos(a));
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float seed = fract(dot(floor(root.xz * 2.0), vec2(0.37, 0.71))) * 6.283;
	float asleep = pose.y;
	bool works = pace > 0.5 && pace < 3.5;
	float breath = sin(wave_time * mix(1.7, 0.9, asleep) + seed);
	float blink = step(0.965, fract(wave_time * 0.21 + seed));
	float shut = step(0.5, max(blink, asleep));       // a lid is there or it isn't, or the eye is blank for a moment
	int part = int(CUSTOM0.w + 0.01);
	bool on_head = part == HEAD || part == STALK || part != LEG && fract(CUSTOM0.w + 0.01) > 0.4 && part != STICK;
	vec3 pivot = CUSTOM0.xyz;
	bright = 1.0;
	if (part == KEY) {
		float a = (pace < 4.5 ? wave_time * 1.6 : 0.0) + pose.x;
		VERTEX = pivot + about(VERTEX - pivot, key_axis, a);
		NORMAL = about(NORMAL, key_axis, a);
	} else if (part == LEG) {
		float own = fract(CUSTOM0.w) * 12.566;
		float step_ = sin(wave_time * 13.0 + own);
		float low = smoothstep(0.34, 0.05, VERTEX.y);
		VERTEX.y += max(0.0, step_) * 0.07 * act.w * low;
		VERTEX.x += cos(wave_time * 13.0 + own) * 0.05 * act.w * low;
		VERTEX.y += asleep * -0.09 * (1.0 - low);
	} else if (part == LID) {
		VERTEX = pivot + (VERTEX - pivot) * shut;
	} else if (part == PUPIL) {
		// It looks at what it does, at whoever comes close, or about.
		vec3 you = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - pivot;
		vec3 there = (inverse(MODEL_MATRIX) * vec4(gaze.xyz, 1.0)).xyz - pivot;
		float close = 1.0 - smoothstep(3.0, 5.0, length(you));
		vec3 at = vec3(sin(wave_time * 0.6 + seed) * 0.9, -0.1, 0.7);
		at = normalize(mix(normalize(at), normalize(you), close));
		at = normalize(mix(at, normalize(there), gaze.w));
		VERTEX += vec3(at.x * 0.04, at.y * 0.035, 0.0) * smoothstep(-0.3, 0.2, at.z + 0.3);
		VERTEX = mix(VERTEX, pivot, shut);
	} else if (part == BULB) {
		bright = pace > 2.5 && pace < 3.5 ? 1.0 : 0.05;
	} else if (part == CAP) {
		// A nightcap, only for sleeping. Its end nods.
		float on = smoothstep(0.5, 1.0, asleep);
		vec3 v = VERTEX - pivot;
		v.x += sin(wave_time * 0.9 + seed) * 0.12 * max(0.0, v.y) * max(0.0, v.y) * 6.0;
		VERTEX = pivot + v * on;
	} else if (part == TOOL) {
		float t = fract((wave_time + seed) / 1.5);
		// Up slowly, down in a blink.
		float raise = smoothstep(0.0, 0.62, t) * (1.0 - smoothstep(0.72, 0.8, t));
		float near = 1.0 - smoothstep(3.0, 5.0, distance(CAMERA_POSITION_WORLD, root));
		float wave = -0.75 + 0.3 * sin(wave_time * 7.0);
		float a = works ? mix(0.42, -0.62, raise) : mix(-0.1 + 0.05 * breath, wave, pace < 0.5 ? near : 0.0);
		a = mix(a, 0.35, asleep);
		VERTEX = pivot + turn_x(VERTEX - pivot, a);
		NORMAL = turn_x(NORMAL, a);
	} else if (part == STICK || part == CLAW_UP || part == CLAW_LOW) {
		// A scissor arm: the further it reaches, the flatter its crosses.
		float step_ = (FOLDED + act.x) / CELLS;
		float high = sqrt(max(0.0001, STICK_LONG * STICK_LONG - step_ * step_)) * 0.5;
		vec3 v;
		vec3 n = NORMAL;
		if (part == STICK) {
			float way = fract(CUSTOM0.w + 0.01) > 0.4 ? -1.0 : 1.0;
			vec2 across = normalize(vec2(step_, way * 2.0 * high));       // y, z
			v = vec3(VERTEX.x + pivot.z, pivot.y * high + VERTEX.y * across.x, pivot.x * step_ + VERTEX.y * across.y);
			n = normalize(vec3(NORMAL.x, NORMAL.y * across.x, NORMAL.y * across.y) + vec3(0.0, 0.0001, 0.0));
		} else {
			float open = (part == CLAW_UP ? -1.0 : 1.0) * (0.08 + 0.55 * act.z);
			v = turn_x(VERTEX, open) + vec3(0.0, 0.0, CELLS * step_);
			n = turn_x(NORMAL, open);
		}
		float near = 1.0 - smoothstep(3.0, 5.0, distance(CAMERA_POSITION_WORLD, root));
		float up = act.y + (pace < 0.5 ? near * (0.35 + 0.25 * sin(wave_time * 7.0)) : 0.03 * breath) * (1.0 - asleep);
		VERTEX = shoulder + turn_x(v, -up);
		NORMAL = turn_x(n, -up);
	}
	if (on_head) {
		// The head has a life of its own, and goes in for the night.
		float a = pose.z + sway * sin(wave_time * 0.55 + seed) * (1.0 - asleep) * (1.0 - gaze.w * 0.7);
		vec3 v = VERTEX - neck;
		if (part == STALK || part == LID || part == PUPIL || part == CAP) {
			v.x += 0.025 * sin(wave_time * 1.3 + seed) * smoothstep(0.35, 0.6, v.y) * (1.0 - asleep);
			v.y -= 0.12 * asleep * step(0.2, neck.z);      // a snail's eyes come down
		}
		v = turn_y(turn_x(v, 0.05 * sway * sin(wave_time * 0.8 + seed * 2.0)), a);
		VERTEX = neck + v + tuck_to * asleep;
		NORMAL = turn_y(NORMAL, a);
	}
	if (part != LEG) {
		VERTEX.y += 0.012 * breath * (digs ? 0.0 : 1.0) - 0.09 * asleep * (length(shoulder) > 0.01 ? 1.0 : 0.0);
		VERTEX.x += act.w * 0.02 * sin(wave_time * 13.0) * (length(shoulder) > 0.01 ? 1.0 : 0.0);
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (digs && where.y < pose.w) {
		discard;
	}
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float grain = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, paint.rgb * clamp(0.45 + grain * 1.35, 0.0, 1.15), paint.a * step(0.99, COLOR.a));
	float lit = 1.0 - COLOR.a > 0.01 ? answer(where) : 0.0;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength * bright * (1.0 + 3.0 * lit) + answer_light(where, c);
}
