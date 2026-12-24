shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, depth_draw_never;
// Water thrown up all round a place, in three sheets one inside the other, each on its way up and
// down as it was thrown. Round holes open in a sheet and grow, until there are only strings, and
// the strings end in drops (great_drops). Or, `steady`, the collar of white water that stands
// round something as long as it's going through the surface.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
#include "great_water.gdshaderinc"
uniform vec4 place = vec4(0.0);       // x, z, how far it's turned, how much of it there is
uniform vec2 size = vec2(50.0);       // half its length and half its width
uniform float power = 60.0;           // metres a second
uniform float since = 0.0;
uniform float steady = 0.0;
uniform float pull = 26.0;
uniform float drag = 0.0;
uniform float sheet = 0.0;            // 1: broad sheets of something flat that falls
uniform float fingers = 30.0;
uniform float base = 0.0;             // above the sea, when it's thrown off her
uniform float warm = 0.0;             // the light of her on it
varying vec2 bit;                     // stays on the water as it flies
varying float torn;
varying float high;
varying float up_;                    // 0 at the foot, 1 at the rim
varying vec3 looks;
varying float inner;

void vertex() {
	float a = UV.x * 6.2831853;
	float v = UV.y;
	float shell = UV2.x;
	bool stays = steady > 0.5;
	float lasts = stays ? 1.15 + 0.35 * shell : 0.42;
	// The rim has gone first, the foot of the sheet follows.
	float age = stays ? v * lasts : max(since - (1.0 - v) * lasts - shell * 0.10, 0.0);
	float when = stays ? floor(since * 0.0) : 0.0;
	float side;
	float turn_ = stays ? a + 0.10 * sin(since * 0.9 + shell * 2.0) : a;
	float full = crown_high(turn_, shell + when, fingers, side);
	// Something flat throws up a ragged wall, not a cup.
	full *= mix(1.0, 0.50 + 0.85 * sea_noise(vec2(a * fingers * 0.42, shell * 5.0 + 1.0)), sheet);
	if (stays) {
		full = 0.45 + 0.75 * sea_noise(vec2(a * 4.0 + shell * 7.0, since * 1.1 - age)) ;
		side = sin(a * fingers + since * 1.3 + shell);
	}
	bit = vec2(UV.x * 3.14159 * (size.x + size.y) * 0.36 + shell * 13.0, stays ? (since - age) * 2.4 + shell * 5.0 : v * 6.0 + shell * 11.0);
	float up = power * full * (stays ? 1.0 : 0.30 + 0.70 * v) * (1.0 - 0.15 * shell);
	float out_ = (0.09 + 0.10 * shell) * power * (stays ? 1.9 : 0.55 + 0.45 * v) * (drag > 0.0 ? 0.62 : 1.0) * mix(1.0, 0.75 + 0.5 * full, 0.6);
	float b = rim_turn(a, size);
	vec2 way = vec2(cos(b), sin(b));
	vec2 at = way * size * (1.0 - 0.05 * shell) + way * (drag > 0.01 ? out_ / drag * (1.0 - exp(-drag * age)) : out_ * age);
	float c = cos(place.z);
	float s = sin(place.z);
	at = vec2(at.x * c - at.y * s, at.x * s + at.y * c) + place.xy;
	way = normalize(way / size);
	way = vec2(way.x * c - way.y * s, way.x * s + way.y * c);
	high = base + thrown(up, age, drag, pull);
	inner = 1.0 - shell * 0.25;
	up_ = v;
	torn = stays ? smoothstep(0.05, 1.0, v) * 0.92 : smoothstep(0.10, 2.1, (since + 0.55 * sheet) * (0.75 + 0.5 * v)) * 1.12;
	// Broad sheets have no smooth tongues: their upper half is strings from the start.
	torn = max(torn, sheet * smoothstep(0.08, 0.72, v) * (0.86 + 0.16 * smoothstep(0.0, 0.5, since)));
	// Each finger is round.
	float bulge = mix(0.55, 1.25, v);
	looks = normalize(vec3(way.x, 0.30, way.y) + vec3(-way.y, 0.0, way.x) * side * bulge);
	VERTEX = vec3(at.x, max(high, -3.0) + (base > 1.0 ? 0.0 : sea_swell(at)), at.y);
	NORMAL = looks;
}

void fragment() {
	if (high < -2.5 || place.w < 0.02) { discard; }
	vec2 bent = bit + 0.55 * vec2(sea_noise(bit * 1.3) - 0.5, sea_noise(bit * 1.1 + 7.0) - 0.5);
	// Long holes, small ones first: it's drawn out as it flies.
	float hole = min(sea_holes(bent * vec2(1.05, 0.50)), 0.12 + sea_holes(bent * vec2(2.1, 0.9) + 9.0));
	float fine = sea_holes(bent * vec2(3.3, 1.2) + 4.0);
	float open_ = mix(-0.25, 1.20, torn);
	float much = smoothstep(open_ - 0.07, open_ + 0.09, hole) * mix(1.0, smoothstep(0.18, 0.40, fine), 0.75 * smoothstep(0.1, 0.8, torn));
	much *= smoothstep(-2.5, 1.0, high);
	if (much < 0.05) { discard; }
	// The rim of a hole and the rim of the sheet gather water: there it's thick.
	float thick = max(0.85 * smoothstep(0.42, 0.0, up_), smoothstep(0.72, 0.98, up_));
	thick = max(thick, smoothstep(0.35, 0.0, hole - open_) * 0.75);
	// It streams: lines along the way it goes.
	float lines = sea_noise(bent * vec2(3.6, 0.45)) * 0.6 + sea_noise(bent * vec2(8.5, 0.9) + 3.0) * 0.4;
	thick = clamp(thick * (0.55 + 0.75 * lines) + 0.5 * (lines - 0.38), 0.05, 1.0);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	vec2 lump = bent * vec2(1.9, 1.3);
	vec3 n = normalize(looks + 1.1 * (vec3(sea_noise(lump), sea_noise(lump + 31.0), sea_noise(lump + 57.0)) - 0.5));
	ALBEDO = water_light(n, eye, thick, warm * inner * exp(-max(high, 0.0) * 0.032) * (0.55 - 0.35 * sheet));
	ALPHA = much * mix(0.50, 0.97, thick) * smoothstep(0.0, 0.25, place.w);
}
