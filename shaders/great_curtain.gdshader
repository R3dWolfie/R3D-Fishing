shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, depth_draw_never;
// The sea she has taken up with her runs off her sides again: sheets that hang from her flanks,
// tear into strings and fall straight down from where they let go, while she goes on.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
#include "great_line.gdshaderinc"
#include "great_water.gdshaderinc"
uniform float now = 0.0;
uniform float come = 0.0;              // how far she has come: the strings stay where they fell off
uniform float fast = 100.0;
uniform float pull = 26.0;
uniform float runs[64];                // how much runs off her at each of the points she's laid along
uniform float warm = 0.0;
varying vec2 bit;
varying float much;
varying float age;
varying vec3 looks;
varying float above;

const float LASTS = 2.7;

void vertex() {
	float s = UV.x * 1501.5;
	float f = clamp(s / gap + 1.0, 0.0, 62.0);
	int i = int(f);
	much = mix(runs[i], runs[i + 1], f - float(i));
	if (much < 0.01) {
		VERTEX = vec3(0.0, -900.0, 0.0);
		above = -10.0;
	} else {
		vec3 middle;
		mat3 turn;
		frame_at(s, middle, turn);
		age = UV.y * UV.y * LASTS;
		vec3 down = vec3(0.0, -1.0, 0.0) + turn[2] * turn[2].y;
		// Where she stands upright there's no below: then it's the side we see.
		vec3 us = normalize(CAMERA_POSITION_WORLD - middle);
		us = normalize(us - turn[2] * dot(us, turn[2]));
		down = normalize(mix(us, normalize(down + vec3(0.0001, 0.0, 0.0)), smoothstep(0.15, 0.5, length(down))));
		vec3 across = cross(turn[2], down);
		float a = UV2.x;
		looks = down * cos(a) + across * sin(a);
		float upright = abs(turn[2].y);
		float r = thick_at(UV.x) * unit * 1.012;
		float wavy = sea_noise(vec2((come - s) * 0.11 + UV2.y * 9.0, 3.0));
		vec3 at = middle + looks * r;
		// It goes on the way it had for a bit.
		vec3 go = -turn[2] * fast * 0.045 + looks * 0.5;
		at += vec3(go.x, 0.0, go.z) * age * exp(-age * 0.45);
		at.y -= 0.5 * pull * age * age * (0.80 + 0.35 * wavy);
		// Standing up, it runs down along her.
		at += looks * 0.8 * upright;
		above = at.y - sea_swell(at.xz);
		bit = vec2((come - s) * 0.27 + UV2.y * 17.0, (now - age) * 0.9 + UV2.y * 3.0);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at.x, max(at.y, at.y - above - 1.0), at.z, 1.0)).xyz;
	}
}

void fragment() {
	if (above < -0.6 || much < 0.02) { discard; }
	float v = age / LASTS;
	// Here a lot, there nothing. Strings side by side, that thin out and break into drops as they fall.
	float drift = smoothstep(0.30, 0.72, sea_noise(vec2(bit.x * 0.21, 2.0 + bit.y * 0.15)));
	vec2 bent = vec2(bit.x + 0.35 * (sea_noise(bit * vec2(0.7, 1.7)) - 0.5), bit.y);
	float rows = sea_noise(vec2(bent.x * 1.9, bit.y * 0.35)) * 0.55 + sea_noise(vec2(bent.x * 5.3 + 7.0, bit.y * 0.5)) * 0.45;
	float open_ = 0.33 + 0.24 * v + 0.34 * (1.0 - clamp(much, 0.0, 1.0)) + 0.26 * (1.0 - drift);
	float there = smoothstep(open_, open_ + 0.09, rows);
	float gaps = sea_noise(vec2(floor(bent.x * 5.3), bit.y * 7.5));
	there *= smoothstep(-0.10, 0.10, gaps - 1.05 * smoothstep(0.10, 0.95, v));
	there *= smoothstep(1.0, 0.85, v);
	if (there < 0.05) { discard; }
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	vec3 n = normalize(looks + 0.9 * (vec3(sea_noise(bent * 2.3), 0.5, sea_noise(bent * 2.3 + 57.0)) - 0.5));
	float thick = clamp(0.45 + 0.5 * sea_noise(bent * vec2(2.3, 0.8)), 0.0, 1.0);
	ALBEDO = water_light(n, eye, thick, warm * exp(-age * 1.1) * 0.75);
	ALPHA = there * mix(0.45, 0.92, thick) * smoothstep(2.0, 7.0, length(VERTEX));
}
