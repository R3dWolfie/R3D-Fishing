shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Everything that moves in the room of a ship, in one mesh: see CabinMoves. Each corner knows the
// hinge of its own part and how that part moves, so a deck full of lamps is one draw and no node.
// CUSTOM0: the hinge in the ship's space, and how it moves
// CUSTOM1: which way its piece is turned, its own number, how much wind gets there, how far it leans
// CUSTOM2: for cloth where the free edge blows to, and its own beat
// What hangs keeps pointing straight down when the ship leans.

#include "wind.gdshaderinc"
global uniform vec3 homely_sky;            // world time, part of the day, the sun

const int FIRE = 1;
const int SWING = 2;                        // a bench on two frames: only to and fro
const int ROPE = 3;                         // the same on one rope or slung between two posts
const int HOUR = 4;
const int MINUTE = 5;
const int PENDULUM = 6;
const int BIRD = 7;
const int DISC = 8;
const int RUNNER = 9;                       // the cloth on a dinner table
const int HANG = 10;
const int CLOTH = 11;
const int STEM = 12;
const int FOLD = 13;
const int LANTERN = 14;                     // hangs, and wakes up at dusk
const int FISH_HOUR = 15;                   // an hour hand with a tail

varying flat float soft;
varying float shine;

mat2 spin(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

// Turns what hangs from 0 so that its foot goes `lean` to the side.
vec3 tip(vec3 v, vec2 lean) {
	float a = length(lean);
	if (a < 0.0001) { return v; }
	vec3 axis = vec3(-lean.y, 0.0, lean.x) / a;
	return v * cos(a) + cross(axis, v) * sin(a) + axis * dot(axis, v) * (1.0 - cos(a));
}

void vertex() {
	int mode = int(CUSTOM0.w + 0.5);
	float mine = CUSTOM1.y;
	float air = CUSTOM1.z;
	float t = homely_sky.x;
	vec3 root = (MODEL_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz;
	soft = mode == CLOTH || mode == STEM || mode == FOLD ? 1.0 : 0.0;
	shine = 1.0;
	// In the space of the piece, from its hinge.
	vec3 ex = vec3(cos(CUSTOM1.x), 0.0, -sin(CUSTOM1.x));
	vec3 ez = vec3(sin(CUSTOM1.x), 0.0, cos(CUSTOM1.x));
	vec3 ey = vec3(0.0, cos(CUSTOM1.w), 0.0) + ez * sin(CUSTOM1.w);
	ez = ez * cos(CUSTOM1.w) - vec3(0.0, sin(CUSTOM1.w), 0.0);
	vec3 d = VERTEX - CUSTOM0.xyz;
	vec3 v = vec3(dot(d, ex), dot(d, ey), dot(d, ez));
	vec3 n = vec3(dot(NORMAL, ex), dot(NORMAL, ey), dot(NORMAL, ez));
	vec3 up = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
	vec2 down = -vec2(dot(up, ex), dot(up, ez)) * 1.2;
	float blow = air > 0.01 ? air * wind_strength(root, wind.w) : 0.0;
	float phase = wind.w * 2.05 - dot(root.xz, vec2(0.109, -0.075)) + mine * 1.7;
	vec2 across = vec2(-wind.y, wind.x);
	vec3 push3 = wind_horizontal(MODEL_MATRIX, (wind.xy * (0.72 + 0.32 * sin(phase)) + across * 0.42 * sin(phase * 0.82 + 0.8)) * blow);
	vec2 push = vec2(dot(push3, ex), dot(push3, ez));
	vec3 slide = vec3(0.0);                    // added in the ship's space

	if (mode == FIRE) {
		float beat = t * 10.9 + mine * 1.13;
		v.y *= 0.83 + 0.14 * sin(beat) + 0.10 * sin(beat * 1.72);
		v.x += v.y * (0.1 * sin(beat * 0.54) + 0.037 * cos(beat * 2.7));
		shine = 0.82 + 0.13 * sin(beat * 0.71);
	} else if (mode == SWING || mode == ROPE) {
		bool rope = mode == ROPE;
		float angle = sin(t * (rope ? 1.66 : 1.91) + mine * 0.71) * ((rope ? 0.037 : 0.084) + min(1.5, blow) * 0.049);
		vec2 lean = vec2(rope ? down.x : 0.0, down.y - angle);
		v = tip(v, lean);
		n = tip(n, lean);
	} else if (mode == HOUR || mode == MINUTE || mode == PENDULUM || mode == FISH_HOUR) {
		if (mode == FISH_HOUR) {
			v.x += smoothstep(0.075, 0.0, v.y) * 0.016 * sin(t * 4.2);
		}
		float angle = -TAU * (homely_sky.y * (mode == MINUTE ? 24.0 : 2.0) + (mode == MINUTE ? 0.0 : 0.5));
		if (mode == PENDULUM) {
			angle = sin(t * PI + mine * 0.11) * 0.229 + down.x * 0.6;
		}
		v.xy = spin(angle) * v.xy;
		n.xy = spin(angle) * n.xy;
	} else if (mode == BIRD) {
		float part = mod(t + mine * 2.39, 32.0);
		float peek = smoothstep(0.0, 0.65, part) * (1.0 - smoothstep(4.0, 4.65, part));
		float perch = smoothstep(16.0, 16.36, part) * (1.0 - smoothstep(22.0, 22.37, part));
		float tilt = sin(part * 2.0) * 0.23;
		v.xz = spin(tilt) * v.xz;
		n.xz = spin(tilt) * n.xz;
		v *= max(peek * 0.86, perch);
		v += step(15.0, part) * vec3(-0.13, 0.574, 0.005);
		v.y += sin(part * 4.0) * 0.013 * max(peek, perch);
	} else if (mode == DISC) {
		float a = t * 3.5;
		v.xz = spin(a) * v.xz;
		n.xz = spin(a) * n.xz;
	} else if (mode == RUNNER) {
		float edge = smoothstep(0.23, 0.37, length(v.xz));
		v.y += edge * 0.011 * sin(t * 2.1 + v.x * 19.0 + v.z * 4.0 + mine);
	} else if (mode == HANG || mode == LANTERN) {
		vec2 lean = down + push * 0.26 + vec2(sin(t * 1.7 + mine * 2.3), sin(t * 1.3 + mine * 1.7)) * 0.012;
		v = tip(v, lean);
		n = tip(n, lean);
		shine = mode == LANTERN ? 1.0 - smoothstep(-0.08, 0.10, homely_sky.z) : 1.0;
	} else if (mode == CLOTH) {
		float flutter = sin(wind.w * 5.1 + CUSTOM2.w * 2.8 + mine);
		vec3 flap = mat3(MODEL_MATRIX) * CUSTOM2.xyz;
		float with_it = dot(flap.xz, wind.xy) / max(length(flap.xz), 0.001);
		slide = CUSTOM2.xyz * (blow * (0.65 * with_it + 0.42 * flutter) + 0.05 * sin(t * 1.4 + CUSTOM2.w * 5.0));
	} else if (mode == STEM) {
		float h = max(0.0, v.y);
		vec2 bend = push + vec2(sin(t * 1.3 + mine), cos(t * 1.1 + mine)) * 0.03;
		v.xz += bend * h * min(h * 0.8 + 0.1, 0.6);
	} else if (mode == FOLD) {
		float ripple = sin(wind.w * 3.6 + CUSTOM2.w * 13.0 + mine) * 0.5 + sin(wind.w * 2.1 + CUSTOM2.w * 6.0) * 0.5;
		v.y += ripple * length(CUSTOM2.xyz) * 0.032 * blow;
	}
	VERTEX = CUSTOM0.xyz + ex * v.x + ey * v.y + ez * v.z + slide;
	NORMAL = ex * n.x + ey * n.y + ez * n.z;
}

void fragment() {
	if (soft > 0.5) {
		vec3 flat_way = cross(dFdx(VERTEX), dFdy(VERTEX));
		if (dot(flat_way, flat_way) > 0.0000001) {
			NORMAL = normalize(dot(flat_way, NORMAL) < 0.0 ? -flat_way : flat_way);
		}
	}
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * 2.5 * shine;
}
