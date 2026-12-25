shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// The sea farm: what sways, swims, opens and crawls there. It all runs on the shared
// clock, so everybody sees the same kelp lean the same way, and no script moves it.
// Paint is lowpoly's: alpha below 1 glows. CUSTOM0 is where a part hangs and which it is.
#include "answer.gdshaderinc"
const int KELP = 1;
const int BOB = 2;
const int GLOW = 3;
const int ROPE = 4;
const int NET = 5;
const int FISH = 6;
const int SNAIL = 7;
const int CLAM = 8;
const int LAMP = 9;
const int GUEST = 10;
uniform int mode = 0;
uniform float glow_strength = 1.15;
instance uniform vec4 sea = vec4(0.0);         // what each mode needs, said beside it
instance uniform float marked = -100.0;        // when the fish here were fed
varying vec3 where;
varying float lift;

vec2 turned(vec2 v, float a) {
	return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a));
}

// The slow swell that leans everything growing in the same water the same way.
vec2 swell(vec3 at) {
	float p = dot(at.xz, vec2(0.21, -0.17)) - wave_time * 0.8;
	return vec2(sin(p), 0.6 * cos(p * 1.23 + 1.1));
}

vec3 lean(mat4 model, vec2 push) {
	mat3 axes = mat3(model);
	vec3 size = vec3(dot(axes[0], axes[0]), dot(axes[1], axes[1]), dot(axes[2], axes[2]));
	return transpose(axes) * vec3(push.x, 0.0, push.y) / max(size, vec3(0.000001));
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = wave_time;
	lift = 0.0;
	if (mode == KELP) {
		// Waves run up each frond. The higher, the further it swings.
		float h = max(VERTEX.y, 0.0);
		float own = CUSTOM0.w * 6.283 + root.x * 1.7 + root.z * 2.3;
		vec2 push = swell(root) * h * h * 0.16;
		push += vec2(sin(t * 1.5 - h * 4.2 + own), cos(t * 1.27 - h * 3.6 + own * 1.4)) * h * (0.05 + 0.05 * h);
		VERTEX += lean(MODEL_MATRIX, push);
		VERTEX.y -= dot(push, push) * 0.45;
	} else if (mode == BOB || mode == GLOW) {
		float h = max(VERTEX.y, 0.0);
		vec2 push = swell(root) * h * 0.1 + vec2(sin(t * 1.9 + root.x * 5.0 + h * 3.0), cos(t * 1.6 + root.z * 4.0 + h * 2.0)) * h * 0.035;
		VERTEX += lean(MODEL_MATRIX, push);
		if (mode == GLOW) {
			// A little light climbs each stalk, one after another.
			lift = pow(max(0.0, sin(t * 1.1 - h * 5.0 + root.x * 3.0 + root.z * 4.0)), 3.0);
		}
	} else if (mode == ROPE) {
		// Hangs from CUSTOM0.xyz and swings below it.
		if (CUSTOM0.w > 0.0) {
			float h = max(CUSTOM0.y - VERTEX.y, 0.0);
			float own = CUSTOM0.w * 6.283 + root.x;
			vec2 push = (swell(root) * 0.10 + vec2(sin(t * 1.2 + own - h), cos(t * 1.05 + own * 1.7 - h)) * 0.045) * h;
			VERTEX += lean(MODEL_MATRIX, push);
			// Shells open a crack now and then to have a taste.
			lift = 0.35 * pow(max(0.0, sin(t * 0.6 + own * 3.0 + VERTEX.y * 7.0)), 12.0);
		}
	} else if (mode == NET) {
		float a = atan(VERTEX.z, VERTEX.x);
		float belly = smoothstep(0.0, 0.5, VERTEX.y) * (1.0 - smoothstep(0.9, 1.45, VERTEX.y));
		VERTEX.xz *= 1.0 + belly * (0.025 + 0.03 * sin(t * 0.9 + a * 2.0) + 0.015 * sin(t * 1.7 - a * 5.0));
	} else if (mode == FISH) {
		// sea: start, how far out, how fast round (its sign says which way), height. A fish is 1 long.
		float since = t - marked;
		float party = smoothstep(0.0, 1.5, since) * (1.0 - smoothstep(9.0, 14.0, since));
		// Everybody goes round at the same pace, spread out, so nobody swims into anybody.
		float a = sea.x + t * sea.z + 0.1 * sin(t * 0.37 + sea.x * 3.0);
		float r = sea.y * (0.95 + 0.05 * sin(t * 0.51 + sea.x * 2.0)) * mix(1.0, 0.97, party);
		float size = length(MODEL_MATRIX[0].xyz);
		float along = clamp(VERTEX.z + 0.5, 0.0, 1.0);
		vec3 v = VERTEX;
		v.x += sin(t * (5.5 + 5.0 * party) * sign(sea.z) - along * 5.0 + sea.x * 9.0) * 0.12 * along * along;
		float side = sign(sea.z);
		vec3 out_ = vec3(cos(a), 0.0, sin(a));
		vec3 ahead = vec3(-out_.z, 0.0, out_.x) * side;
		vec3 right = cross(ahead, vec3(0.0, 1.0, 0.0));
		float high = sea.w + 0.07 * sin(t * 0.8 + sea.x * 5.0) + party * (0.18 + 0.09 * sin(t * 4.0 + sea.x * 7.0));
		vec3 place = out_ * r + vec3(0.0, high, 0.0) + (right * v.x + vec3(0.0, v.y, 0.0) - ahead * v.z) * size;
		VERTEX = place / size;
		NORMAL = normalize(right * NORMAL.x + vec3(0.0, NORMAL.y, 0.0) - ahead * NORMAL.z);
	} else if (mode == SNAIL) {
		// Round the pane in an oval, a stretch at a time. X runs along the glass, Y up it
		// and Z into the room. sea.xy is how wide and high it goes, sea.z where it starts,
		// and sea.w is 1 for a floor, where it goes round its house instead.
		float beat = t * 0.11 + sea.z;
		float move = floor(beat) + smoothstep(0.1, 0.95, fract(beat));
		float a = move * 0.42;
		vec2 at = vec2(cos(a) * sea.x, sin(a) * sea.y);
		vec2 go = normalize(vec2(-sin(a) * sea.x, cos(a) * sea.y));
		float going = smoothstep(0.1, 0.3, fract(beat)) * (1.0 - smoothstep(0.75, 0.95, fract(beat)));
		vec3 v = VERTEX;
		v.z *= 1.0 + 0.07 * sin(t * 2.4 - v.z * 14.0) * going;
		if (CUSTOM0.w > 0.5) {
			// Horns stretch out to look around while it rests.
			v = CUSTOM0.xyz + (v - CUSTOM0.xyz) * (1.0 - 0.35 * going + 0.1 * sin(t * 1.3 + CUSTOM0.x * 40.0));
		}
		vec3 ahead = vec3(go, 0.0);
		vec3 up = vec3(0.0, 0.0, 1.0);
		vec3 right = cross(ahead, up);
		VERTEX = vec3(at, 0.0) + right * v.x + up * v.y - ahead * v.z;
		NORMAL = normalize(right * NORMAL.x + up * NORMAL.y - ahead * NORMAL.z);
	} else if (mode == CLAM) {
		if (CUSTOM0.w == 1.0) {
			vec3 v = VERTEX - CUSTOM0.xyz;
			float a = 0.10 * sin(t * 0.8 + root.x + root.z);
			v.yz = turned(v.yz, a);
			VERTEX = CUSTOM0.xyz + v;
		} else if (CUSTOM0.w == 2.0) {
			lift = 0.5 + 0.5 * sin(t * 0.8 + root.x + root.z);
		}
	} else if (mode == GUEST) {
		// Bobs from plant to plant over the bed: sea.xy is how far it goes, sea.z its start.
		float beat = t * 0.13 + sea.z;
		float stop_ = floor(beat);
		float glide = smoothstep(0.55, 1.0, fract(beat));
		// To and fro along the rim, never through the plants.
		float swing = (stop_ + glide) * 0.7 + sea.z;
		float round_ = 3.1416 + 2.2 * sin(swing);
		vec2 at = vec2(cos(round_), sin(round_)) * sea.xy;
		vec2 go = vec2(-sin(round_), cos(round_)) * sea.xy * (cos(swing) < 0.0 ? -1.0 : 1.0);
		float face_ = atan(-go.x, -go.y) + 0.35 * sin(t * 0.5);
		if (CUSTOM0.w > 0.5) {
			vec3 f = VERTEX - CUSTOM0.xyz;
			f.x += f.z * sin(t * 21.0) * 0.6;
			VERTEX = CUSTOM0.xyz + f;
		}
		vec3 v = VERTEX;
		v.xz = mat2(vec2(cos(face_), -sin(face_)), vec2(sin(face_), cos(face_))) * v.xz;
		NORMAL.xz = mat2(vec2(cos(face_), -sin(face_)), vec2(sin(face_), cos(face_))) * NORMAL.xz;
		VERTEX = v + vec3(at.x, 0.05 * sin(t * 1.5) + 0.09 * sin(glide * 3.1416), at.y);
	} else if (mode == LAMP) {
		lift = sea.x;                                    // sparks served, 0 to 1
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float lit = answer(where);
	float glow = 1.0 - COLOR.a;
	ALBEDO = c;
	ROUGHNESS = 0.85;
	if (mode == LAMP) {
		EMISSION = c * glow * glow_strength * 1.6 * lift;
	} else {
		EMISSION = c * (glow * glow_strength * (0.55 + 0.85 * lift + 3.0 * lit) + 0.2 * lift * step(0.001, glow)) + answer_light(where, c);
	}
}
