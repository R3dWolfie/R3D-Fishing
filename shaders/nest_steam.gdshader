shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Warm mist: over the springs, and what she breathes out. Puffs that look at us, rise and thin out.
// Custom: its own number, how wide (in 40 m), how fast, how thick.
#include "nest_light.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 blows = vec3(0.0, 7.0, 0.0);              // how far it drifts while it lives
uniform float more = 1.0;                              // on foggy mornings it breathes out more
uniform float pale = 0.0;                              // out in the daylight it's as white as any mist
uniform float own = 0.0;                               // how much it shines by itself, out at sea before the way in
varying float fade;
varying vec2 seed;
varying vec3 at;
varying float over;

void vertex() {
	float n = INSTANCE_CUSTOM.x;
	float life = fract(wave_time * INSTANCE_CUSTOM.z * 0.1 + n * 7.31);
	seed = vec2(n * 40.0, n * 91.0);
	vec3 p = MODEL_MATRIX[3].xyz;
	p += blows * life + vec3(sin(n * 50.0 + life * 2.0), 0.0, cos(n * 37.0 + life * 1.7)) * (0.6 + 2.2 * life);
	at = p;
	float wide = INSTANCE_CUSTOM.y * 40.0 * mix(0.35, 1.25, sqrt(life));
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	fade = sin(life * 3.14159) * INSTANCE_CUSTOM.w;
	float far = distance(p, CAMERA_POSITION_WORLD);
	fade *= smoothstep(wide * 0.8, wide * 3.0, far);
	vec3 q = p + (right * VERTEX.x + up * VERTEX.y) * wide;
	over = q.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(q, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	vec2 p = q * 1.5 + seed;
	float lumps = n2(p * 1.5 + wave_time * 0.06) * 0.6 + n2(p * 3.6 - wave_time * 0.05) * 0.4;
	float thick = smoothstep(0.15, 1.0, (1.0 - r) * 1.1 + (lumps - 0.5) * 0.8) * smoothstep(1.0, 0.7, r) * fade;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	thick *= smoothstep(0.0, 4.0, VERTEX.z - behind.z / behind.w);
	thick *= smoothstep(0.4, 5.0, over);           // it grows out of the water without an edge
	if (thick < 0.004) { discard; }
	ALBEDO = vec3(0.115, 0.065, 0.115) + vec3(1.0, 0.56, 0.30) * min(hers(at, vec3(0, 1, 0), 0.9), 1.4) * (0.34 + 0.25 * lumps);
	ALBEDO += vec3(1.0, 0.50, 0.22) * own * (0.6 + 0.6 * lumps);
	ALBEDO = mix(ALBEDO, sea_haze.rgb * (1.02 + 0.30 * lumps) + vec3(0.05, 0.02, 0.0) * own, pale);
	ALPHA = clamp(thick * 0.55 * more, 0.0, 0.85);
	FOG = outside_air(at, CAMERA_POSITION_WORLD);
}
