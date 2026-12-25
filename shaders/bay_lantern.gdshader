shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// The lanterns along the pier: many in one mesh. Each hangs from its own hinge in the wind and
// comes on by itself at dusk, one after the other. Alpha below 1 in the paint is the glass.
global uniform vec3 homely_sky;                 // world time, part of the day, the sun
#include "wind.gdshaderinc"
#include "season.gdshaderinc"
varying float glass;
varying float lit;
varying flat float own;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 across = vec2(-wind.y, wind.x);
	float phase = wind.w * 2.05 - dot(root.xz, vec2(0.109, -0.075));
	vec2 bending = wind.xy * (0.72 + 0.32 * sin(phase)) + across * 0.42 * sin(phase * 0.82 + 0.8);
	vec3 tilt = wind_horizontal(MODEL_MATRIX, bending * wind_strength(root, wind.w) * 0.26);
	vec3 axis = normalize(vec3(-tilt.z, 0.00001, tilt.x));
	float angle = length(tilt);
	vec3 arm = VERTEX;
	VERTEX += arm * (cos(angle) - 1.0) + cross(axis, arm) * sin(angle) + axis * dot(axis, arm) * (1.0 - cos(angle));
	glass = 1.0 - COLOR.a;
	own = float(INSTANCE_ID);
	// x: its turn, 0 first and 1 last. y: how bright its glass is by day.
	lit = 1.0 - smoothstep(0.02, 0.07, homely_sky.z + INSTANCE_CUSTOM.x * 0.13);
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	if (glass > 0.01) {
		float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float flicker = 0.93 + 0.07 * sin(homely_sky.x * 5.1 + own * 2.7) * sin(homely_sky.x * 2.3 + own);
		ALBEDO = mix(mix(c, vec3(1.0, 0.94, 0.82), 0.45), c, lit);
		EMISSION = c * mix(0.10, 1.9 * flicker, lit) * (0.55 + 0.45 * edge);
	} else {
		ALBEDO = season_snow > 0.01 ? season_snow_on(c, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y + 0.35, season_snow * 1.4) : c;
	}
	ROUGHNESS = 0.8;
}
