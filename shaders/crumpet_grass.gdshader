shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Grass and flowers on Crumpet's back. They bend for the wind and for feet, and what each one
// looks like hangs on its own number, so nothing changes colour while it swims along.
#include "wind.gdshaderinc"
#include "grass_steps.gdshaderinc"
#include "season.gdshaderinc"
uniform bool flowers = false;
varying float tip;
varying flat float spot;

void vertex() {
	spot = INSTANCE_CUSTOM.x;
	tip = smoothstep(0.1, 0.42, VERTEX.y);
	float much = 1.0;
	if (flowers) {
		// Most of them in spring, fewer and fewer after, none in the snow.
		much = smoothstep(0.0, 0.2, dot(season, vec4(1.0, 0.72, 0.34, 0.0)) - spot * 0.95 + 0.05);
	} else {
		much = 1.0 - 0.35 * season.w;
	}
	VERTEX *= much;
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float high = max(VERTEX.y, 0.0);
	vec2 push = wind.xy * wind_strength(root, wind.w) * (0.75 + 0.3 * sin(wind.w * 2.3 + INSTANCE_CUSTOM.y * 6.28)) * high * min(1.0, high * 1.8);
	vec3 near = root - MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	if (dot(near, near) < 610.0) {
		push += grass_step(root) * min(1.0, high * 2.0);
	}
	VERTEX += wind_horizontal(MODEL_MATRIX, push * length(MODEL_MATRIX[1].xyz));
	VERTEX.y -= min(high * 0.32, dot(push, push) / max(2.0 * high, 0.1));
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.7));
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	c = season_leaf(c, 0.55 + 0.45 * spot, 0.6, tip);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * 2.0;
}
