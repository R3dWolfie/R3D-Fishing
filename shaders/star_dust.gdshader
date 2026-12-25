shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Thousands of small stars and the pale clouds between them (src/sky/star_dust.gd), in the sky or
// mirrored in still water. UV2.x is when each comes out, UV2.y is 1 for a cloud.
global uniform float wave_time;
#include "calm_patch.gdshaderinc"
#include "calm_mirror.gdshaderinc"
uniform float glow_strength = 2.0;       // 0 by day
uniform float rows = 300.0;              // of real pixels in the picture, before it's blown up
uniform float out_ = 0.0;                // how many have come out, 0 to 1
uniform bool mirrored = false;
uniform float level = 0.0;
uniform vec4 shiver = vec4(0.0);
varying float bright;
varying vec2 at;
varying float cloud;

void vertex() {
	vec3 d = normalize(mat3(MODEL_MATRIX) * VERTEX);
	cloud = UV2.y;
	float pixel = 2.0 / (PROJECTION_MATRIX[1][1] * rows);
	float wide = cloud > 0.5 ? mix(0.055, 0.125, fract(UV2.x * 7.0)) : mix(0.0009, 0.0046, COLOR.a);
	float drawn = max(wide, pixel * 0.52);
	bright = cloud > 0.5 ? 0.021 * COLOR.a : mix(0.30, 1.35, COLOR.a) * min(1.0, 0.30 + 0.70 * wide / drawn);
	bright *= smoothstep(0.010, cloud > 0.5 ? 0.22 : 0.10, d.y);
	// One after the other, each with a small flare as it comes.
	float come = clamp((out_ - UV2.x * 0.80) / 0.20, 0.0, 1.0);
	bright *= smoothstep(0.0, 0.7, come) * (1.0 + (cloud > 0.5 ? 0.0 : 0.55 * sin(3.1416 * come)));
	float beat = fract(sin(dot(VERTEX.xz, vec2(12.9898, 78.233))) * 43758.5453);
	bright *= 1.0 + (cloud > 0.5 ? 0.0 : 0.22) * sin(TIME * (1.4 + 2.4 * beat) + beat * 40.0);
	at = UV;
	vec3 way = d;
	float far = length(VERTEX);
	if (mirrored) {
		vec2 spot;
		way = calm_bounce(d, CAMERA_POSITION_WORLD, level, shiver, spot, far);
		bright *= 0.85 * calm_shows(spot, CAMERA_POSITION_WORLD, level);
	}
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = CAMERA_POSITION_WORLD + way * far + (right * UV.x + up * UV.y) * drawn * far;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	if (bright * glow_strength < (cloud > 0.5 ? 0.0005 : 0.006) || mirrored && d.y < 0.01) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
}

void fragment() {
	float r = length(at);
	float shape = cloud > 0.5 ? pow(max(1.0 - r, 0.0), 1.6) : 1.0 - smoothstep(0.55, 1.0, r);
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * shape * bright * glow_strength * 0.62;
}
