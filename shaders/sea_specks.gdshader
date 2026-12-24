shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Fine specks that hang in the water in clouds and drift with it, so you see which way it moves
// and feel yourself swim. Each has its place in a box that repeats in every direction; the
// camera only passes by. At night a few of them light up where the water stirs.
global uniform float wave_time;
#include "hull_dry.gdshaderinc"
uniform vec3 tone : source_color = vec3(0.7, 0.95, 0.92);
uniform float much = 0.5;
uniform float night = 0.0;
uniform float stir = 0.0;               // how fast you swim, 0 to 1
const float BOX = 15.0;
const vec2 DRIFT = vec2(0.21, -0.147);  // metres a second, downwind like the waves
varying float seen;
varying float own;
varying float soft;
varying vec3 where;

vec3 pick(float n) {
	return fract(sin(vec3(n * 12.9898, n * 78.233, n * 37.719) + 4.1) * 43758.5453);
}

void vertex() {
	vec3 seed = pick(float(INSTANCE_ID) + 1.0);
	own = seed.x;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 at = seed * BOX;
	at.y -= wave_time * (0.02 + 0.05 * seed.x);
	// The swell carries them back and forth, less the deeper they are.
	float swell = sin(wave_time * 0.72) * 0.34 * exp(eye.y * 0.06);
	at.xz += DRIFT * wave_time + normalize(DRIFT) * swell;
	at += 0.22 * sin(wave_time * (0.14 + 0.2 * seed.y) + seed.zxy * 6.283);
	vec3 off = mod(at - eye, BOX) - BOX * 0.5;
	float far = length(off);
	where = eye + off;
	// They come in clouds, with clear water between, and the clouds drift too.
	vec3 q = where * 0.42;
	q.xz -= DRIFT * wave_time * 0.42;
	float cloud = smoothstep(-0.15, 0.75, sin(q.x + 1.4 * sin(q.z * 0.8)) * sin(q.z * 0.9 + 1.1 * sin(q.y)) + 0.35 * sin(q.y * 1.7 + q.x));
	seen = mix(0.10, 1.0, cloud) * smoothstep(0.30, 1.1, far) * (1.0 - smoothstep(BOX * 0.30, BOX * 0.49, far)) * smoothstep(-0.15, -0.6, where.y);
	// A few big ones out of focus right in front of you, the rest never smaller than a dot of
	// the picture, or they would come and go.
	float big = step(0.965, seed.y);
	soft = big;
	float size = mix(max(0.008 + 0.012 * seed.z * seed.z, far * 0.0034), 0.05 + 0.05 * seed.z, big);
	seen *= mix(1.0, 0.42 * (1.0 - smoothstep(1.5, 4.0, far)), big);
	vec3 place = where + INV_VIEW_MATRIX[0].xyz * VERTEX.x * size + INV_VIEW_MATRIX[1].xyz * VERTEX.y * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
}

void fragment() {
	if (in_hull(where)) { discard; }
	float disc = 1.0 - smoothstep(mix(0.30, 0.18, soft), 0.5, length(UV - 0.5));
	float lamp = step(0.80, own) * night * (0.25 + 0.75 * stir) * pow(clamp(0.5 + 0.5 * sin(wave_time * (0.8 + own) + own * 90.0), 0.0, 1.0), 3.0);
	ALBEDO = mix(tone, vec3(0.30, 1.0, 0.86), clamp(lamp * 4.0, 0.0, 1.0));
	ALPHA = clamp(seen * disc * (much * (0.35 + 0.65 * own) + lamp * 0.9), 0.0, 1.0);
}
