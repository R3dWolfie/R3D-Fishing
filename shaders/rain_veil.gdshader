shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Rain further off. Round us three curtains of streaks (`wall` 0), each further out finer and
// paler. Or a wall of rain that stands over the sea (`wall` 1): there it's a grey veil with
// streaks in it and white where it hits the water.
uniform sampler2D rain_floor : filter_nearest, repeat_disable;
uniform vec2 rain_origin;
uniform float rain_time;
uniform float rain_amount;
uniform float wall = 0.0;
uniform float under_roof = 0.0;      // somebody in a house sees it only outside
global uniform vec4 wind;
global uniform float wave_time;
global uniform float daylight;
#include "hull_dry.gdshaderinc"
#include "sea_level.gdshaderinc"
#include "sea_rain.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 at;
varying float radius;
varying float much;
varying float high;
varying flat float seed;
varying vec2 flat_at;

void vertex() {
	seed = UV2.x;
	if (wall < 0.5) {
		radius = UV2.y;
		vec3 p = vec3(VERTEX.x * radius, VERTEX.y, VERTEX.z * radius) + CAMERA_POSITION_WORLD;
		at = p;
		much = rain_amount;
		high = VERTEX.y;
	} else {
		// One of many upright cloths, each turned towards us.
		vec4 own = INSTANCE_CUSTOM;
		vec2 spot = CAMERA_POSITION_WORLD.xz + mod(own.xy * 760.0 - CAMERA_POSITION_WORLD.xz, 760.0) - 380.0;
		vec2 to = normalize(CAMERA_POSITION_WORLD.xz - spot);
		vec2 side = vec2(-to.y, to.x);
		seed = own.z * 31.0;
		much = sea_rain_at(spot) * own.w;
		radius = distance(spot, CAMERA_POSITION_WORLD.xz);
		much *= smoothstep(30.0, 75.0, radius) * smoothstep(380.0, 290.0, radius);
		high = VERTEX.y + 0.5;
		vec2 p = spot + side * VERTEX.x * (80.0 + radius * 0.35);
		at = vec3(p.x, sea_swell(p) - 1.0 + high * (62.0 + radius * 0.10), p.y);
		at.xz += wind.xy * wind.z * 0.16 * (at.y - 40.0) * -1.0;
		flat_at = vec2(VERTEX.x * (80.0 + radius * 0.35), at.y);
		if (much < 0.01) { at = vec3(0.0, -900.0, 0.0); }
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

float streaks(vec2 p, float thin, float long, float fast) {
	float row = floor(p.x / thin);
	float own = sea_hash(vec2(row, seed + 3.0));
	float y = (p.y + rain_time * fast * (0.90 + 0.2 * own)) / long + own * 17.0;
	float there = step(sea_hash(vec2(row, floor(y) + seed)), 0.42);
	float v = fract(y);
	float u = abs(fract(p.x / thin) - 0.5) * 2.0;
	return there * smoothstep(0.0, 0.18, v) * smoothstep(1.0, 0.35, v) * (1.0 - smoothstep(0.55, 0.95, u));
}

void fragment() {
	if (much < 0.01 || in_hull(at)) { discard; }
	float a;
	vec3 c = mix(vec3(0.30, 0.41, 0.60), vec3(0.80, 0.88, 0.91), daylight);
	if (wall < 0.5) {
		vec2 uv = (at.xz - rain_origin + vec2(0.5)) / 49.0;
		if (at.y < max(textureLod(rain_floor, uv, 0.0).r, 0.0)) { discard; }
		float turn = atan(at.z - CAMERA_POSITION_WORLD.z, at.x - CAMERA_POSITION_WORLD.x);
		vec2 slant = vec2(0.045, -0.015) + wind.xy * wind.z * 0.16;
		float lean = dot(slant, vec2(-sin(turn), cos(turn)));
		// A whole number of rows all round, so there's no seam.
		float rows = floor(6.2831853 * radius / 0.12);
		vec2 p = vec2((turn / 6.2831853 * rows) * 0.12 + at.y * lean, at.y);
		a = streaks(p, 0.12, 1.5 + radius * 0.06, 25.0) * smoothstep(0.0, 1.0, much * 1.3 - 0.25 * sea_hash(vec2(floor(p.x / 0.12), 9.0))) * 0.135 * (0.45 + 0.75 * sea_noise(vec2(p.x * 0.35, at.y * 0.05 + rain_time * 0.9)));
		a *= 1.0 - smoothstep(0.35, 1.0, abs(high) / (radius * 2.4));
		a *= 1.0 - under_roof;
	} else {
		float far = max(radius * 0.0042, 0.10);
		float s = streaks(flat_at, far, 7.0 + radius * 0.03, 27.0) * 0.6 + streaks(flat_at + 31.0, far * 2.0, 14.0, 24.0) * 0.4;
		float veil = sea_noise(vec2(flat_at.x * 0.045 + seed, flat_at.y * 0.012 + rain_time * 0.22)) * 0.6 + sea_noise(vec2(flat_at.x * 0.16 - seed, flat_at.y * 0.03 + rain_time * 0.7)) * 0.4;
		float side = smoothstep(1.0, 0.45, abs(UV.x - 0.5) * 2.0);
		a = (0.05 + 0.11 * veil + 0.13 * s) * side * smoothstep(1.0, 0.45, high);
		// White dust over the water where it hits.
		float foot = exp(-max(at.y - sea_swell(at.xz), 0.0) / 2.2);
		a += foot * 0.12 * side * (0.6 + 0.8 * veil);
		c = mix(c, mix(vec3(0.42, 0.55, 0.78), vec3(0.95), daylight), clamp(0.7 * s + foot * 0.5, 0.0, 1.0));
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
		a *= clamp((length(behind.xyz / behind.w) - length(VERTEX)) / 10.0, 0.0, 1.0) * much;
	}
	if (a < 0.004) { discard; }
	ALBEDO = c;
	ALPHA = a;
}
