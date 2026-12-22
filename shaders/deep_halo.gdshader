shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// The glow round each lantern. It reaches further through the haze than the lantern
// itself, so from the rim the Well is full of small warm lights.
global uniform float wave_time;
#include "deep_lantern.gdshaderinc"
varying float mine;
varying float away;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(lantern_at(INSTANCE_CUSTOM, wave_time) + vec3(0.0, 0.25, 0.0), 1.0)).xyz;
	vec3 seen = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	away = length(seen);
	// Never smaller than a speck on screen.
	float wide = 3.6 + away * 0.018;
	// A little toward the eye along its own line, so far ones are bright in the middle.
	seen *= max(0.2, (away - 0.9) / max(away, 0.01));
	seen.xy += VERTEX.xy * wide;
	VERTEX = seen;
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
	mine = 0.35 + 0.65 * INSTANCE_CUSTOM.w;
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float soft = pow(max(0.0, 1.0 - d), 2.6);
	float core = pow(max(0.0, 1.0 - d * 3.4), 2.0) * smoothstep(18.0, 60.0, away);
	ALBEDO = vec3(1.0, 0.68, 0.42);
	ALPHA = (soft * mix(0.1, 0.24, smoothstep(2.0, 12.0, away)) + core * 0.5) * mine * (1.0 - smoothstep(75.0, 150.0, away));
}
