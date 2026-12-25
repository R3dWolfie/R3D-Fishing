shader_type spatial;
render_mode cull_disabled, diffuse_lambert, depth_draw_opaque, shadows_disabled;
// Wave maths must match Ocean.height() in src/world/ocean.gd.
global uniform float wave_time;
global uniform float daylight;
#include "wind.gdshaderinc"
#include "season.gdshaderinc"
#include "hull_dry.gdshaderinc"
#include "lantern_glints.gdshaderinc"
#include "sea_level.gdshaderinc"
#include "sea_light.gdshaderinc"
#include "sea_rain.gdshaderinc"
varying float breeze;
varying float chop;                 // the small waves alone
varying float raised;               // how far the water stands above the calm sea, small waves left out
varying flat float under;           // our eyes are below the surface, wherever it is just now
varying vec2 steep;                 // how it slopes there, along x and along z
varying float square;               // how wide the squares of the mesh are about here
varying float still;                // 1 where the water lies like glass (CalmPatch)
varying vec2 white_;                // x: breaking just now, y: foam that was left behind
uniform float rain_amount = 0.0;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 shallow : source_color = vec4(0.36, 0.78, 0.76, 1.0);
uniform vec4 deep : source_color = vec4(0.04, 0.22, 0.38, 1.0);
uniform vec4 foam : source_color = vec4(0.93, 1.0, 0.98, 1.0);
varying vec3 world;
uniform vec2 squares = vec2(1.0, 32.0);     // how wide the smallest are, and how far they reach
// Rings, wakes and splashes round the camera (SeaRipples), two pictures in turn: its middle, how wide it is, and which one is the new one.
uniform sampler2D ripple_a : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D ripple_b : hint_default_black, filter_linear, repeat_disable;
uniform vec4 ripple_box = vec4(0.0);
uniform bool plain = false;                 // for slow graphics cards: the same waves and colours, without the finest detail
// Rooms that cross the surface: no sea is drawn inside them. One spot per 3 m cell.
uniform sampler2D dry : filter_nearest, repeat_disable;
// A lake inside a rock has water of its own: its middle, how far from there the sea begins, and over how many metres.
uniform vec4 inland = vec4(0.0);

vec3 rain_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// Rings where drops fall: each its own size and age, most of them hardly to be seen.
float rain_ring(vec2 at, float dot_) {
	vec2 tile = floor(at);
	float rings = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = tile + vec2(float(x), float(y));
			vec3 seed = rain_hash(cell);
			float turns = wave_time * (0.80 + seed.y * 0.95) + seed.z * 7.0;
			float age = fract(turns);
			vec3 own = rain_hash(cell + floor(turns) * 3.7);          // another drop each time
			vec2 away = at - (cell + own.xy);
			float d = length(away);
			float radius = sqrt(age) * (0.10 + 0.62 * own.z * own.z);
			float line = 0.016 + 0.030 * age;
			float stroke = 1.0 - smoothstep(line * 0.4, line + dot_ * 0.9, abs(d - radius));
			stroke = max(stroke, 0.45 * (1.0 - smoothstep(line * 0.4, line + dot_ * 0.9, abs(d - radius * 0.55))) * step(0.5, own.z));
			float loud = mix(0.16, 1.0, own.y * own.y * own.y);
			rings += stroke * loud * (1.0 - age) * (1.0 - age) * smoothstep(0.0, 0.08, age) * smoothstep(0.0, 0.26, rain_amount - seed.z * 0.76);
		}
	}
	return min(rings, 1.0);
}

float calm_far(vec2 at, vec2 eye) {
	vec2 away = abs(at - eye);
	return 1.0 - smoothstep(170.0, 230.0, max(away.x, away.y));
}

// Small waves that are only light and shade: which way they tilt the water. They get lost with
// distance, the short ones first.
vec2 ripples(vec2 p, float far, float much) {
	vec2 sum = vec2(0.0);
	vec2 q = p + 0.9 * vec2(sin(p.y * 0.37 + wave_time * 0.43), sin(p.x * 0.31 - wave_time * 0.39));
	vec2 along = wind.xy;
	vec2 side = vec2(-along.y, along.x);
	const vec4 ROWS[8] = {vec4(0.90, 0.43, 0.83, 0.110), vec4(0.62, -0.78, 1.37, 0.105), vec4(0.99, 0.12, 2.31, 0.100), vec4(0.45, 0.89, 3.7, 0.095), vec4(0.87, -0.49, 6.1, 0.090), vec4(0.30, -0.95, 9.3, 0.080), vec4(0.97, 0.26, 14.7, 0.080), vec4(0.70, -0.71, 23.0, 0.070)};
	// For slow cards all rows share one bend, and the two finest are left out.
	float shared_ = plain ? 5.0 * sea_noise(q * 0.42) + 2.5 * sea_noise(q.yx * 1.3 + 9.0) : 0.0;
	int rows = plain ? 6 : 8;
	for (int i = 0; i < rows; i++) {
		vec4 row = ROWS[i];
		float seen = 1.0 - smoothstep(0.25, 1.0, far * row.z * 0.0045);
		if (seen <= 0.0) { break; }
		vec2 way = along * row.x + side * row.y;
		float a = dot(q, way) * row.z - wave_time * sqrt(9.8 * row.z) + float(i) * 1.7;
		a += plain ? shared_ * (i % 2 == 0 ? 1.0 : -1.3) : 5.5 * sea_noise(q * row.z * 0.17 + float(i) * 11.0) + 2.0 * sea_noise(q.yx * row.z * 0.43 - float(i) * 5.0);
		// Sharper on top than below.
		sum += way * cos(a + 0.45 * cos(a)) * row.w * seen;
	}
	return sum * much;
}

vec4 ripple_dot(vec2 uv) {
	return ripple_box.w < 1.5 ? textureLod(ripple_a, uv, 0.0) : textureLod(ripple_b, uv, 0.0);
}

// The slope of what somebody has stirred up here, and the foam of it.
vec3 stirred_up(vec2 p) {
	if (ripple_box.w < 0.5) { return vec3(0.0); }
	vec2 uv = (p - ripple_box.xy) / ripple_box.z + 0.5;
	vec2 in_ = smoothstep(vec2(0.5), vec2(0.44), abs(uv - 0.5));
	if (in_.x * in_.y <= 0.0) { return vec3(0.0); }
	float d = 1.0 / 256.0;
	float x = ripple_dot(uv + vec2(d, 0.0)).r - ripple_dot(uv - vec2(d, 0.0)).r;
	float z = ripple_dot(uv + vec2(0.0, d)).r - ripple_dot(uv - vec2(0.0, d)).r;
	return vec3(vec2(x, z) / (2.0 * d * ripple_box.z), ripple_dot(uv).b) * in_.x * in_.y;
}

// Without what she does: the small waves, and the long ones as far as the mesh can show them.
float everyday(vec2 p, float calm, float wide, out float fold) {
	return sea_small(p) * calm + sea_roll(p, wide, fold);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	breeze = wind_strength(world, wind.w);
	still = calm_at(world.xz);
	float calm = calm_far(world.xz, CAMERA_POSITION_WORLD.xz) * sea_level.w * (1.0 - still);
	vec2 from = abs(world.xz - MODEL_MATRIX[3].xz);
	square = 2.0 * squares.x * max(0.5, max(from.x, from.y) / squares.y);
	float step_ = max(0.6, UV2.x * 0.55);
	vec2 a = world.xz + vec2(step_, 0.0);
	vec2 b = world.xz + vec2(0.0, step_);
	float fold;
	float no;
	chop = everyday(world.xz, calm, square, fold);
	steep = vec2(everyday(a, calm, square, no), everyday(b, calm, square, no)) - chop;
	raised = 0.0;
	white_ = vec2(0.0);
	if (sea_waves[0].x > 0.02) {
		// Where the long ones meet they get too steep and break, and leave some of it behind.
		float before = plain ? 0.0 : max(0.90 * sea_folded(world.xz, 0.9), 0.62 * sea_folded(world.xz, 1.9));
		// A fresh wind breaks only the steepest ones.
		float from_ = mix(0.080, 0.225, clamp(sea_waves[1].x * 1.7, 0.0, 1.0));
		white_ = vec2(smoothstep(from_ * 1.10, from_ * 1.75, fold), 0.72 * smoothstep(from_ * 0.92, from_ * 1.6, max(before, fold)));
	}
	if (sea_stir[1].w > 0.5) {
		raised = sea_swell(world.xz) - sea_level.x;
		steep += vec2(sea_swell(a), sea_swell(b)) - raised - sea_level.x;
		vec4 breaks = sea_breaks(world.xz);
		white_ = max(white_, breaks.xy);
		world.xz += breaks.zw;
	}
	steep /= step_;
	world.y += chop + raised + sea_level.x;
	under = step(CAMERA_POSITION_WORLD.y, sea_high(CAMERA_POSITION_WORLD.xz));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	if (texelFetch(dry, clamp(ivec2(floor(world.xz / 3.0 + 0.5)) + 168, ivec2(0), ivec2(335)), 0).r > 0.5) { discard; }
	if (in_hull(world)) { discard; }
	float sea_begins = inland.z > 0.0 ? smoothstep(inland.z, inland.z + inland.w, distance(world.xz, inland.xy)) : 1.0;
	if (sea_begins <= 0.0) { discard; }
	float far = length(VERTEX);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world);
	float lively = (0.35 + 0.65 * min(breeze, 1.4)) * mix(0.35, 1.0, min(sea_level.w, 1.6)) * (1.0 - 0.985 * still);
	float dot_ = far * 0.0044 / pow(clamp(abs(to_eye.y), 0.02, 1.0), 0.55);
	vec3 stirred = stirred_up(world.xz);
	// By day the big shapes count and the small ones lie on them; by night every ripple has its glint.
	float night = sea_sky[1].w;
	vec2 big = steep;
	if (!plain) {
		big += sea_roll_fine(world.xz, square, dot_);
		// Close by the formula itself, not what the corners of the mesh know of it.
		if (far < 80.0 && sea_stir[1].w < 0.5) { big = mix(sea_slope(world.xz), big, smoothstep(45.0, 80.0, far)); }
	}
	// Fine ripples lie on it, in patches: the wind doesn't touch the water everywhere alike.
	vec2 small = ripples(world.xz, far * mix(0.7, 1.0, night), lively);
	if (night < 0.99 && !plain) { small *= mix(mix(0.55, 1.75, smoothstep(0.30, 0.72, sea_noise(world.xz * 0.045 - wind.xy * wave_time * 0.12))), 1.0, night); }
	// Faint ones are helped, and steep ones held back: a wake is shaded, it doesn't become a slide.
	vec2 rings = stirred.xy * mix(6.0, 3.4, smoothstep(8.0, 22.0, far)) / (1.0 + 8.0 * length(stirred.xy));
	vec2 tilt = big * mix(1.25, 1.0, night) + small + rings;
	vec3 n = normalize(vec3(-tilt.x, 1.0, -tilt.y));
	bool from_below = under > 0.5;
	if (from_below) { n = -n; }
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float z = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float thick = max(0.0, length(behind.xyz / behind.w) - far);
	if (z <= 0.0) { thick = 1000.0; }           // nothing behind it: where the picture ends there's no beach, and no foam
	float facing = clamp(dot(n, to_eye), 0.0, 1.0);
	if (from_below) {
		// One sees the sky only in a round window overhead. Beside it the surface is a mirror that shows
		// the blue below, and light runs over it where the waves bend it.
		float window = smoothstep(0.50, 0.76, facing + 0.10 * (small.x + small.y));
		float net = smoothstep(0.52, 0.95, sin((small.x - small.y) * 9.0 + (big.x + big.y) * 6.0) * 0.5 + 0.5) * smoothstep(60.0, 8.0, far);
		vec3 mirror = mix(vec3(0.022, 0.17, 0.23), vec3(0.06, 0.36, 0.42), smoothstep(-0.25, 0.35, dot(tilt, vec2(0.7, 0.7))));
		mirror += vec3(0.10, 0.24, 0.23) * net;
		vec3 above = mix(vec3(0.42, 0.84, 0.88), vec3(0.78, 0.98, 0.96), smoothstep(0.70, 0.98, facing) * 0.7 + 0.3 * net);
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;                                    // or every lamp of a home below hangs up here as a white blot
		EMISSION = mix(mirror, above, window) * (0.15 + 0.85 * daylight);
		ALPHA = mix(0.92, 0.50, window);
	} else {
		float churned = max(white_.x, white_.y);
		float murk = 1.0 - exp(-thick * 0.16);
		murk = max(murk, smoothstep(0.1, 0.9, churned));
		vec3 c = mix(shallow.rgb * mix(mix(vec3(0.75, 1.0, 1.0), vec3(0.34, 0.94, 1.02), smoothstep(0.10, 0.55, murk)), vec3(1.0), night), deep.rgb, smoothstep(mix(0.34, 0.1, night), mix(1.0, 0.95, night), murk));
		// Air in the water makes it paler.
		c = mix(c, mix(shallow.rgb, deep.rgb, mix(0.55, 0.35, night)) * 0.8, smoothstep(0.2, 1.0, churned) * mix(0.40, 0.55, night));
		float edge = 1.0 - smoothstep(0.0, 0.5 + 0.2 * sin(wave_time * 1.3 + world.x * 0.8 + world.z), thick);
		// Low lines of foam run up to the beach, one after the other, and thin out on it.
		float shoal = thick * clamp(to_eye.y, 0.05, 1.0);
		float surf = 0.0;
		if (shoal < 1.4 && far < 120.0) {
			float torn = sea_noise(world.xz * 0.33 + 3.0) * 0.6 + sea_noise(world.xz * 1.3 - wave_time * 0.2) * 0.4;
			float run = fract(shoal * 0.95 + wave_time * 0.16 + torn * 0.55);
			surf = smoothstep(0.62, 0.93, run) * smoothstep(1.0, 0.95, run) * smoothstep(1.25, 0.25, shoal) * smoothstep(0.30, 0.62, torn + 0.12);
		}
		float white = 0.0;
		if (night > 0.01) { white = sea_foam(world.xz, white_.x, white_.y, dot_) * night; }
		if (night < 0.99) {
			// The waves run with the wind, so foam that slides down them is drawn out that way.
			vec2 drawn = vec2(dot(world.xz, vec2(0.819, -0.574)) * 0.62, dot(world.xz, vec2(0.574, 0.819)));
			float wake = smoothstep(0.03, 0.60, stirred.z);
			white = max(white, sea_lace(drawn, max(white_.x, wake * 0.40), max(max(white_.y, surf * 0.55), wake * 0.85), dot_) * (1.0 - night));
		}
		float fresh = clamp(max(white_.x, smoothstep(0.30, 0.80, stirred.z)), 0.0, 1.0);
		float all_white = clamp(max(white, max(edge * 0.9, surf * 0.75)), 0.0, 1.0);
		float near_ = 1.0 - smoothstep(19.0, 67.0, far);
		float drops = 0.0;
		if (rain_amount > 0.005 && near_ > 0.0) {
			drops = rain_ring(world.xz * 2.3, dot_ * 2.3) * smoothstep(30.0, 9.0, far);
		}
		float pour = sea_rain_at(world.xz) * smoothstep(8.0, 40.0, far);
		if (pour > 0.01) {
			// Further off one sees no rings, only that the water is grey and full of pits.
			float grain = max(0.28, dot_ * 2.2);
			vec2 cell = floor(world.xz / vec2(grain, grain));
			float hits = step(1.0 - 0.16 * pour, sea_hash(cell + floor(wave_time * 11.0 + sea_hash(cell) * 7.0) * 3.1));
			all_white = max(all_white, max(0.14 * pour, hits * 0.42 * pour));
		}
		// By night the moon models the waves: what looks its way is light, the rest nearly black.
		float side = dot(n.xz / n.y, normalize(sea_sky[0].xz + vec2(0.0001)));
		c *= mix(1.0, clamp(0.55 + 1.5 * side, 0.08, 2.2), night);
		// By day a wave is deep blue at its foot and clear and green towards its top, and one side is in the sun.
		if (night < 0.99) {
			float tall = 0.22 + 0.80 * (sea_waves[0].x + sea_waves[1].x) + 0.45 * sea_waves[2].x;
			float rises = clamp(chop / tall + 0.22 * (sea_noise(world.xz * 0.16) - 0.5), -1.0, 1.2);
			// From high up that would be a pattern.
			rises *= smoothstep(1.1, 0.25, dot_);
			// Blue all the way up, darker in the trough. Only the very top is thin enough for the light
			// to come through: a narrow band that loses itself in the blue below it.
			vec3 day = c * mix(0.70, 1.10, smoothstep(-0.9, 0.7, rises));
			float band = smoothstep(0.45, 1.05, rises);
			float side_on = dot(-big, normalize(to_eye.xz + vec2(0.0001)));
			band *= band * smoothstep(0.015, 0.20, side_on) * smoothstep(0.55, 0.18, to_eye.y);
			vec2 to_sun = -normalize(sea_sky[0].xz + vec2(0.0001));
			day *= clamp(1.0 + 0.95 * dot(big, to_sun) + 0.95 * dot(small, to_sun) + 1.9 * dot(rings, to_sun), 0.45, 1.70);
			// Wide patches where the wind lies on it or a cloud goes over.
			float patch_ = plain ? 0.5 : sea_noise(world.xz * 0.0065 - wind_clouds * 0.0013) * 0.6 + sea_noise(world.xz * 0.021 + vec2(wave_time * 0.03, 0.0)) * 0.4;
			day *= mix(0.80, 1.14, smoothstep(0.25, 0.75, patch_));
			day = max(mix(vec3(dot(day, vec3(0.25, 0.60, 0.15))), day, 1.16), vec3(0.0));
			day = mix(day, mix(deep.rgb, shallow.rgb, 0.46), 0.70 * band * smoothstep(0.3, 0.9, murk));
			float grey = smoothstep(0.35, 0.95, rain_amount);
			day = mix(day, vec3(dot(day, vec3(0.25, 0.60, 0.15))) * vec3(0.62, 0.98, 1.16), 0.62 * grey) * (1.0 - 0.22 * grey);
			c = mix(day, c, night);
		}
		// The top of a ring catches the light.
		float lip = smoothstep(0.08, 0.42, length(rings)) * smoothstep(0.10, 0.6, thick);
		all_white = max(all_white, 0.24 * lip * night);
		// Broken a little, not one long slide.
		if (lip > 0.01 && night < 0.99) { lip *= 0.42 + 0.58 * smoothstep(0.30, 0.68, sea_noise(world.xz * vec2(1.5, 0.9) + wave_time * 0.4) * 0.6 + sea_noise(world.xz * 3.1 - wave_time * 0.7) * 0.4); }
		vec3 froth = foam.rgb * mix(mix(vec3(0.50, 0.62, 0.68), vec3(0.76, 0.81, 0.82), max(fresh, edge)), vec3(1.0), night);
		c = mix(c, froth, all_white);
		// The sky in it: hardly any straight down, nearly all of it flat along the water.
		float flat_ = pow(1.0 - facing, 5.0);
		float glass = (0.02 + mix(mix(0.30, 0.52, smoothstep(0.35, 0.95, rain_amount)), 0.80, night) * flat_) * (1.0 - all_white);
		vec3 back = reflect(-to_eye, n);
		// By day it takes the blue of the sky overhead, a little of the light along the horizon with it.
		vec3 sky = mix(mix(sea_sky[2].rgb, sea_sky[3].rgb, 0.30) * vec3(0.94, 1.03, 1.06), sea_sky_at(back), max(night, 0.15));
		ALBEDO = c * (1.0 - glass);
		ROUGHNESS = 0.4;
		SPECULAR = 0.12;
		vec3 glow = sky * glass * (1.0 + 0.7 * night);
		glow += mix(sea_sky[3].rgb, vec3(0.5, 0.6, 0.8) * 0.35, night) * drops * 0.34;
		glow += mix(sea_sky[2].rgb, sea_sky[3].rgb, 0.45) * lip * (0.5 + 0.5 * dot(rings / max(length(rings), 0.01), to_eye.xz)) * 0.27 * (1.0 - night) * (1.0 - all_white);
		glow += sea_sky[1].rgb * night * (1.0 - all_white) * (0.045 * smoothstep(0.05, 0.75, side) + 0.012 * smoothstep(-0.10, 0.25, side));
		// The sun or the moon in it.
		float open_ = (1.0 - all_white) * smoothstep(0.0, 0.4, thick);
		if (inland.z > 0.0) { open_ *= smoothstep(inland.z + 40.0, inland.z + 90.0, distance(world.xz, inland.xy)); }      // no sun under the rock
		if (night > 0.01) { glow += sea_glitter(world.xz, n, to_eye, far, lively, wave_time) * open_ * night * (1.0 - still); }
		if (night < 0.99) { glow += sea_sun_path(world.xz, big, tilt, to_eye, far, dot_, lively, wave_time) * open_ * (1.0 - night) * (1.0 - smoothstep(0.10, 0.60, rain_amount)) * (1.0 - still); }
		// A wave with the light behind it is thin at the top and lets it through.
		float thin = smoothstep(0.35, 1.0, raised * 0.16 + chop * 1.1) * (1.0 - 0.75 * smoothstep(3.0, 9.0, raised)) * pow(clamp(dot(-to_eye.xz, sea_sky[0].xz) * 0.8 + 0.35, 0.0, 1.0), 2.0) * (1.0 - n.y * 0.6);
		glow += shallow.rgb * sea_sky[1].rgb * thin * 0.55 * (1.0 - all_white);
		// Foam in the moon is brighter than the night round it.
		float lit = clamp(dot(n, sea_sky[0].xyz) * 0.85 + 0.20, 0.0, 1.0);
		if (white > 0.02) {
			// It has lumps with a light side and a dark one.
			vec2 p = world.xz * 0.85 / max(exp2(floor(log2(max(dot_ * 4.0, 1.0)))), 1.0) + vec2(wave_time * 0.15, 0.0);
			vec2 on = normalize(sea_sky[0].xz + vec2(0.0001)) * 0.38;
			float lump = sea_noise(p) - sea_noise(p + on) + 0.7 * (sea_noise(p * 2.7) - sea_noise(p * 2.7 + on)) + 0.5 * (sea_noise(p * 6.9) - sea_noise(p * 6.9 + on));
			lit = clamp(lit * (0.80 + 1.7 * lump), 0.04, 1.3);
			ALBEDO *= mix(1.0, clamp(0.88 + mix(0.9, 0.5, night) * lump, 0.52, 1.12), white);
		}
		glow += mix(sea_sky[1].rgb, vec3(0.75, 0.88, 1.0), 0.55) * all_white * lit * night * 0.50;
		glow += season_glitter(world.xz, wave_time, (1.0 - smoothstep(0.45, 0.92, murk)) * near_ * smoothstep(0.55, 1.0, daylight) * (1.0 - edge), far);
		glow += lantern_glints(world, CAMERA_POSITION_WORLD, n, wave_time);
		float mirror_ = 0.0;
		if (still > 0.0) {
			// It mirrors the sky: by night nearly all of it, by day what isn't right below us.
			mirror_ = still * (1.0 - all_white) * smoothstep(0.0, 0.6, thick) * mix(mix(0.10, 0.94, pow(1.0 - facing, 1.6)), mix(0.86, 1.0, 1.0 - facing), night);
			float dark = calm_dark(world.xz, to_eye) * night;
			ALBEDO *= 1.0 - mirror_;
			float sun = max(dot(back, sea_sky[0].xyz), 0.0) * (1.0 - night);
			glow = mix(glow, sea_sky_at(back) * (1.0 - 0.42 * dark), mirror_) + calm_glim(world.xz, to_eye, dot_) * still * night;
			glow += sea_sky[1].rgb * sea_sky[0].w * still * open_ * (0.85 * pow(sun, 700.0) + 0.16 * pow(sun, 24.0));
		}
		EMISSION = glow;
		ALPHA = clamp(mix(0.28, 0.97, murk) + max(edge, all_white) + glass + mirror_, 0.0, 1.0);
	}
	// The very last row of the sea is seen edge-on, and there a dot can run off to infinity. The glow
	// would make a white ball of it, for one frame.
	if (any(isnan(ALBEDO)) || any(isinf(ALBEDO)) || any(greaterThan(abs(ALBEDO), vec3(60.0)))) { ALBEDO = deep.rgb; }
	if (any(isnan(EMISSION)) || any(isinf(EMISSION)) || any(greaterThan(abs(EMISSION), vec3(60.0)))) { EMISSION = vec3(0.0); }
	if (any(isnan(NORMAL)) || any(isinf(NORMAL)) || any(greaterThan(abs(NORMAL), vec3(2.0)))) { NORMAL = vec3(0.0, 0.0, 1.0); }
	if (isnan(ALPHA) || isinf(ALPHA)) { ALPHA = 1.0; }
	ALPHA *= sea_begins;
}
