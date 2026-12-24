shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// The light of a lantern: a glow that looks at us, and a warm patch on the water or the sand under it, broken
// by the ripples. From far up both are one small star, and never smaller than a dot of the picture.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
#include "great_lantern.gdshaderinc"
uniform float in_the_air = 0.0;        // 1: on a string over a boat, no patch of light below
varying float on_;
varying float own;
varying float flat_;
varying float bright;
varying float floats;
varying vec3 at;

void vertex() {
	own = INSTANCE_CUSTOM.x;
	on_ = lantern_on(INSTANCE_CUSTOM);
	flat_ = UV2.x;
	floats = INSTANCE_CUSTOM.z;
	vec3 base = MODEL_MATRIX[3].xyz;
	if (floats > 0.5) { base.y = sea_high(base.xz); }
	float size = INSTANCE_CUSTOM.w * mix(1.0, length(MODEL_MATRIX[0].xyz) * 0.20, in_the_air);
	float far = distance(base, CAMERA_POSITION_WORLD);
	float dot_ = far * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	vec3 p;
	if (flat_ > 0.5) {
		float wide = 7.5 * size;
		bright = 0.34;
		p = base + vec3(UV.x * wide, 0.16, UV.y * wide);
	} else {
		// Close by one sees the lantern itself, and only a little light round it.
		float close = smoothstep(26.0 * size, 5.0 * size, far);
		float wide = max(mix(1.9, 1.15, close) * size, 2.3 * dot_);
		// Spread over more dots than it has it would be too bright from far off, but a star still.
		bright = mix(1.0, 0.62, smoothstep(1.0, 4.0, wide / (1.9 * size))) * mix(1.0, 0.30, close);
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 up = INV_VIEW_MATRIX[1].xyz;
		p = base + vec3(0.0, 0.75 * size * (1.0 - in_the_air), 0.0) + (right * UV.x + up * UV.y) * wide;
	}
	at = p;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	if (on_ < 0.01 || flat_ * in_the_air > 0.5) { VERTEX = vec3(0.0); }
}

void fragment() {
	float r = length(UV);
	if (r > 1.0 || on_ < 0.01) { discard; }
	float glow;
	if (flat_ > 0.5) {
		float net = mix(1.0, 0.45 + 1.1 * smoothstep(0.35, 0.75, sea_noise(at.xz * 1.1 + vec2(wave_time * 0.8, -wave_time * 0.6))), floats);
		glow = pow(1.0 - r, 2.2) * net;
	} else {
		glow = 0.50 * pow(1.0 - r, 2.0) + 1.6 * smoothstep(0.42, 0.0, r);
	}
	glow *= bright * on_ * lantern_flicker(own, wave_time);
	ALBEDO = mix(vec3(1.0, 0.46, 0.13), vec3(1.0, 0.74, 0.38), clamp(glow, 0.0, 1.0)) * glow;
	FOG = vec4(0.0);
}
