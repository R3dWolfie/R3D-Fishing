shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_disabled;
// Crumpet: soft like the animals, and what grows on it goes with the seasons. Everything is
// worked out from its own space, or the colours would crawl over it while it swims.
global uniform float daylight;
#include "wind.gdshaderinc"
#include "season.gdshaderinc"
uniform float leafy = 0.0;             // greens turn with the seasons
uniform float blossom = 0.0;           // and flower in spring
uniform float snowy = 0.0;             // how much snow stays on it in winter
uniform float swaying = 0.0;           // a tree bends from here up
uniform float nightly = 0.0;           // what glows does so in the dark only
uniform float glow_strength = 2.2;
varying vec3 rest;

void vertex() {
	rest = VERTEX;
	if (swaying > 0.0) {
		vec3 root = MODEL_MATRIX[3].xyz;
		float high = max(VERTEX.y - 0.6, 0.0);
		float beat = wind.w * 1.7 + dot(VERTEX, vec3(0.31, 0.17, 0.27));
		vec2 lean = wind.xy * wind_strength(root + vec3(0.0, 4.0, 0.0), wind.w) * (0.65 + 0.35 * sin(beat));
		VERTEX += wind_horizontal(MODEL_MATRIX, lean * high * high * swaying);
	}
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	if (leafy > 0.0) {
		c = mix(c, season_leaf(c, 0.75, 0.62, 0.0), leafy);
		if (blossom > 0.0) {
			c = season_blossom(c, rest, 0.9, 0.45, length(VERTEX));
		}
	}
	if (snowy > 0.0 && season_snow > 0.01) {
		// In soft patches, not a sheet.
		float patchy = 0.5 + 0.5 * sin(rest.x * 1.9 + 1.3 * sin(rest.z * 1.1)) * sin(rest.z * 1.6 + 0.7 * sin(rest.x * 1.7));
		c = season_snow_on(c, up - 0.12 + 0.25 * patchy, season_snow * snowy * (0.65 + 0.5 * patchy));
	}
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = mix(c, sqrt(c), edge * 0.28);
	ROUGHNESS = 0.9;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength * mix(1.0, smoothstep(0.75, 0.15, daylight), nightly);
}
