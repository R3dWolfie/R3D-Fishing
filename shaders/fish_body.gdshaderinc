// How a fish moves, shared by its body (fish.gdshader) and its thin fins (fish_fins.gdshader).
// The mesh says what each corner is: src/fish/fish_kit.gd.
instance uniform float swim_phase : instance_index(0) = 0.0;
instance uniform float swim_amount : instance_index(1) = 0.12;
instance uniform float body_length : instance_index(2) = 1.0;
instance uniform float flap : instance_index(3) = 0.0;
instance uniform float spin : instance_index(4) = 0.0;
instance uniform float wave : instance_index(5) = 0.0;          // up and down, for things with flat tails
instance uniform float split : instance_index(6) = 0.0;         // 0 together, 1 apart
instance uniform bool pet_turtle : instance_index(7) = false;
instance uniform float pet_blink : instance_index(8) = 0.0;
instance uniform float bend : instance_index(9) = 0.0;          // which way it's turning, the whole body curves
instance uniform vec3 gaze : instance_index(10) = vec3(0.0);    // where it looks: forward, up, and to its right
instance uniform float coils : instance_index(11) = 4.6;        // how much of a wave fits in the body
instance uniform vec4 flush : source_color, instance_index(12) = vec4(0.0);      // a colour that comes over it, alpha how much
instance uniform float lamp : instance_index(13) = 1.0;          // its own light: 0 is out
instance uniform vec4 puff : instance_index(14) = vec4(0.0);     // blown up into a ball: half its width, height and length, and how far the skin goes out
varying vec3 where;
varying vec2 part;          // what it is, and how many scales or rays

const int PLAIN = 0;
const int SKIN = 1;
const int FIN = 2;
const int EYE = 3;
const int SIDE_FIN = 4;

bool is_fin(float what) {
	return what > 1.5 && what < 2.5 || what > 3.5;
}

void swim(inout vec3 at, inout vec3 normal, vec2 uv, vec2 what, vec4 loose) {
	if (puff.w > 0.0) {
		// The skin goes out to a ball. Eyes, mouth and fins sit on it and stay as they are.
		vec3 way = normalize(at + vec3(0.0, 0.0, 0.03));
		vec3 k = way / puff.xyz;
		float skin = 1.0 / sqrt(dot(k, k));
		at += way * max(0.0, puff.w - skin);
		if (what.x < 2.5 || what.x > 3.5) {
			normal = normalize(mix(normal, way, 0.85 * smoothstep(0.0, 0.25, puff.w - skin)));
		}
	}
	float along = clamp(at.z / body_length + 0.5, 0.0, 1.0);
	if (spin > 0.0 && length(at.xy) > 0.215) {
		float a = swim_phase * spin;
		mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		at.xy = turn * at.xy;
		normal.xy = turn * normal.xy;
	}
	float out_ = max(0.0, abs(at.x) / body_length - 0.08);
	at.y += sin(swim_phase * 0.6 - out_ * 3.0) * flap * out_ * body_length;
	at.y += sin(swim_phase * 0.6 - along * 4.0) * wave * along * along * body_length;
	// The wave runs from the nose to the tail: a little at the head, least at the shoulders.
	float beat = swim_phase - along * coils;
	float much = swim_amount * body_length * (0.12 - 0.667 * along + 1.547 * along * along);
	at.x += sin(beat) * much;
	normal.z += normal.x * cos(beat) * coils * much / body_length;
	// In a turn head and tail both swing to the inside.
	at.x += bend * body_length * (along - 0.42) * (along - 0.42);
	if (is_fin(what.x)) {
		// Thin edges come after the body, and never hang quite still.
		float free = uv.y * uv.y * body_length;
		if (what.x < 3.0) {
			at.x += free * (sin(beat - uv.y * 1.7) * swim_amount * 0.55 + 0.014 * sin(swim_phase * 0.43 + uv.x * 5.0) - bend * 0.14);
		} else {
			float side = sign(at.x);
			at.y += free * (0.055 * sin(swim_phase * 0.5 - uv.y * 1.3) + 0.012 * sin(swim_phase * 0.9 + uv.x * 6.0) + bend * side * 0.12);
			at.z += free * 0.04 * cos(swim_phase * 0.5 - uv.y);
		}
	}
	if (loose.w > 0.98 && pet_turtle) {
		at.y = mix(at.y, 0.069 + (at.y - 0.069) * 0.13, pet_blink);
	} else if (loose.w > 0.0) {
		// Loose parts float a little on their own, and more when they're out.
		float own = loose.w * 6.283;
		at += loose.xyz * split;
		at += vec3(sin(swim_phase * 0.31 + own), cos(swim_phase * 0.37 + own * 2.0), sin(swim_phase * 0.29 + own * 3.0)) * (0.008 + 0.05 * split) * body_length;
	}
}

// Rays in a fin, thin skin between them: 1 on a ray. Too fine to draw, it's the middle of both.
float fin_ray(vec2 uv, float rays) {
	float across = uv.x * rays;
	float line = smoothstep(0.45, 0.95, abs(fract(across) - 0.5) * 2.0);
	return mix(line, 0.35, smoothstep(0.22, 0.55, fwidth(across)));
}

vec3 fin_paint(vec3 paint, vec2 uv, float rays, out float ray) {
	ray = fin_ray(uv, rays);
	vec3 c = paint * mix(0.92, 1.0, uv.y);
	c = mix(c, c * 0.62, ray * (1.0 - 0.55 * uv.y));
	return mix(c, c * 1.25 + 0.03, smoothstep(0.86, 0.97, uv.y));          // a light hem
}
