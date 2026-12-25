shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The stars once more, where still water mirrors them (src/world/calm_patch.gd). The same mesh as in
// star_glow.gdshader: each star is put on the water where our look bounces off towards it, so boats and
// beaches cover it like anything else that lies there.
global uniform float wave_time;
#include "calm_patch.gdshaderinc"
#include "calm_mirror.gdshaderinc"
uniform float glow_strength = 2.0;       // 0 by day
uniform float rows = 300.0;              // of real pixels in the picture, before it's blown up
uniform float level = 0.0;               // how high the water stands
uniform vec4 shiver = vec4(0.0);         // x, z and how much: rings that run over the mirror
varying float bright;
varying vec2 at;

void vertex() {
	vec3 d = normalize(mat3(MODEL_MATRIX) * VERTEX);
	float pixel = 2.0 / (PROJECTION_MATRIX[1][1] * rows);
	float wide = mix(0.0016, 0.0052, COLOR.a);
	float drawn = max(wide, pixel * 0.54);
	bright = mix(0.45, 1.25, COLOR.a) * min(1.0, 0.35 + 0.65 * wide / drawn);
	bright *= smoothstep(0.015, 0.16, d.y);
	float beat = fract(sin(dot(VERTEX.xz, vec2(12.9898, 78.233))) * 43758.5453);
	bright *= 1.0 + 0.16 * sin(TIME * (1.6 + 2.2 * beat) + beat * 40.0) * (0.4 + 0.6 * COLOR.a);
	vec2 spot;
	float far;
	vec3 way = calm_bounce(d, CAMERA_POSITION_WORLD, level, shiver, spot, far);
	at = UV;
	bright *= 0.82 * calm_shows(spot, CAMERA_POSITION_WORLD, level);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = CAMERA_POSITION_WORLD + way * far + (right * UV.x + up * UV.y) * drawn * far;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	if (bright * glow_strength < 0.01 || d.y < 0.01) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
}

void fragment() {
	float core = 1.0 - smoothstep(0.55, 1.0, length(at));
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * core * bright * glow_strength * 0.62;
}
