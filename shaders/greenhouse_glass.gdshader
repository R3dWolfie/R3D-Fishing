shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, unshaded;

// Greenhouse glass: pale green, brighter at a slant, with soft bands of light that slide
// slowly across the panes from the shared clock (wind.w), and frost on top in winter.
#include "wind.gdshaderinc"
#include "season.gdshaderinc"
global uniform float daylight;

varying vec3 world_at;
varying vec3 world_normal;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.6);
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	// Light drifting over the glass: wide soft bands, slow, the same for everyone.
	float across = world_at.x * 0.61 + world_at.y * 0.9 + world_at.z * 0.47;
	float shimmer = smoothstep(0.78, 0.98, sin(across * 2.3 - wind.w * 0.55)) * 0.55
		+ smoothstep(0.9, 1.0, sin(across * 5.1 + wind.w * 0.32 + 1.7)) * 0.3;
	float lit = mix(0.35, 1.0, clamp(daylight, 0.0, 1.0));
	vec3 glass = mix(tint * vec3(0.46, 0.8, 0.62), vec3(0.82, 0.98, 0.9), 0.38 * edge + shimmer * 0.6);
	// Frost and a little snow where the glass faces the sky in winter.
	float up = smoothstep(0.35, 0.9, abs(world_normal.y));
	float frost = clamp(season.w * 0.35 + season_snow * 0.9, 0.0, 1.0) * up;
	frost *= 0.55 + 0.45 * smoothstep(0.3, 0.7, season_hash(floor(world_at.xz * 7.0)));
	ALBEDO = mix(glass * lit, SEASON_SNOW * lit, frost);
	ALPHA = clamp(0.21 + 0.27 * edge + shimmer * 0.2 * lit + frost * 0.6, 0.0, 0.9);
}
