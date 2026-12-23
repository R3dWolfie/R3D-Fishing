shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// What rises from warm springs, spring caps and bubble fish: soft warm puffs, golden
// specks, and round bubbles. Custom data: start, lean, size, and the kind.
// The picture's width is the size of each, its height how far they rise.
// They fade more slowly than the haze would have it, and specks never get smaller than a
// few pixels: a spring has to be something you see from across the bay.
global uniform float wave_time;
global uniform float daylight;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
#include "hull_dry.gdshaderinc"
instance uniform float flow = 1.0;        // 0 none, 1 all of them
instance uniform float hurry = 1.0;       // how fast they climb
varying float life;
varying float kind;
varying float own;
varying float haze;
varying vec3 spot;

void vertex() {
	own = INSTANCE_CUSTOM.x;
	kind = INSTANCE_CUSTOM.w;
	vec3 root = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float high = length(MODEL_MATRIX[1].xyz);
	float pace = (kind < 0.25 ? 0.9 : (kind < 0.75 ? 1.1 : 1.9)) * hurry * (0.8 + 0.5 * INSTANCE_CUSTOM.z) / high;
	life = fract(wave_time * pace + own);
	float up = life * high;
	float lean = INSTANCE_CUSTOM.y * 6.2832;
	vec3 at = root + vec3(0.0, up, 0.0);
	float sway = (kind > 0.75 ? 0.10 : 0.22) * min(1.0, size * 1.6);
	at.xz += vec2(cos(lean), sin(lean)) * size * (0.28 * INSTANCE_CUSTOM.z + life * 0.55) + sway * vec2(sin(wave_time * 1.9 + own * 40.0), cos(wave_time * 1.5 + own * 31.0)) * min(1.0, life * 4.0);
	float dist = distance(at, CAMERA_POSITION_WORLD);
	haze = exp(-dist * 0.017);
	float wide;
	if (kind > 1.5) {
		at = root + vec3(0.0, 0.35, 0.0);                      // the glow over the mouth
		wide = 1.5 + dist * 0.03;
		life = 0.3;
	} else if (kind < 0.25) {
		wide = mix(0.7, 2.1, sqrt(life)) * (0.7 + 0.5 * INSTANCE_CUSTOM.z);
	} else if (kind < 0.75) {
		wide = (0.022 + 0.022 * INSTANCE_CUSTOM.z) * max(1.0, dist * 0.10);
	} else {
		wide = (0.05 + 0.12 * INSTANCE_CUSTOM.z * INSTANCE_CUSTOM.z) * (0.75 + 0.5 * life);
		wide *= (1.0 - smoothstep(0.96, 1.0, life)) * max(1.0, dist * 0.045);
	}
	wide *= size * step(own, flow + 0.001);
	vec2 corner = VERTEX.xy * wide;
	vec3 place = at + INV_VIEW_MATRIX[0].xyz * corner.x + INV_VIEW_MATRIX[1].xyz * corner.y;
	spot = place;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
}

// 0 where a puff meets the ground or a wall, 1 once it's clear of it. Without this the
// flat picture ends in a straight line across the sand.
float clear_of(vec2 screen, float mine, mat4 unproject) {
	vec4 there = unproject * vec4(screen * 2.0 - 1.0, texture(depth_tex, screen).r, 1.0);
	return smoothstep(0.0, 1.1, -there.z / there.w - mine);
}

void fragment() {
	if (in_hull(spot)) {
		discard;                     // not through the room of a Coconut parked on it
	}
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float ends = smoothstep(0.0, 0.05, life) * (1.0 - smoothstep(0.7, 1.0, life));
	if (kind > 1.5) {
		ALBEDO = vec3(1.0, 0.66, 0.36);
		ALPHA = pow(max(0.0, 1.0 - d), 2.0) * (0.26 + 0.05 * sin(wave_time * 1.3 + own * 9.0));
	} else if (kind < 0.25) {
		// The shimmer: long soft streaks that bend, warm at the mouth and cool above.
		float streak = 0.5 + 0.5 * sin(p.x * 7.0 + own * 30.0 + sin(p.y * 3.0 + wave_time * 2.2) * 1.1);
		vec3 warm = vec3(1.0, 0.72, 0.46);
		vec3 cool = vec3(0.52, 0.74, 0.76);
		ALBEDO = mix(warm, cool, smoothstep(0.15, 0.95, life)) * mix(0.62, 1.0, clamp(daylight * 2.0, 0.0, 1.0));
		// Thin away long before the rim, or each one shows as a disc.
		float soft = max(0.0, 1.0 - d);
		ALPHA = soft * soft * (1.0 + soft) * ends * (0.05 + 0.10 * streak);
	} else if (kind < 0.75) {
		ALBEDO = vec3(1.0, 0.80, 0.46) * 1.5;
		ALPHA = smoothstep(1.0, 0.2, d) * ends * (0.55 + 0.45 * sin(wave_time * 3.0 + own * 40.0));
	} else {
		// A bubble: a bright rim, a shine at the top left, clear in the middle.
		float rim = smoothstep(0.62, 0.90, d) * (1.0 - smoothstep(0.93, 1.0, d));
		float shine = 1.0 - smoothstep(0.10, 0.24, distance(p, vec2(-0.36, -0.38)));
		float glow = mix(0.5, 1.1, clamp(daylight * 1.6, 0.0, 1.0));
		ALBEDO = vec3(0.86, 0.98, 1.0) * glow;
		ALPHA = max(max(rim * 0.78, shine), (1.0 - smoothstep(0.9, 1.0, d)) * 0.10) * smoothstep(0.0, 0.03, life);
	}
	if (kind < 0.25 || kind > 1.5) {
		ALPHA *= clear_of(SCREEN_UV, -VERTEX.z, INV_PROJECTION_MATRIX);
	}
	ALPHA *= haze;
}
