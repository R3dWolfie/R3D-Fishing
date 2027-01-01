shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Grass and flowers. They sway, and they don't grow up through floors.
uniform sampler2D floors : filter_nearest, repeat_disable;
uniform vec4 clearings[8];                      // round things that stand on the ground: x, y, z, how wide
uniform int clearings_many = 0;
uniform sampler2D fields : filter_nearest, repeat_disable;      // ploughed earth, see src/field/field_row.gd
uniform vec3 fields_from = vec3(0.0);                           // its corner, and how wide the picture is. 0: none
#include "wind.gdshaderinc"
#include "grass_steps.gdshaderinc"
#include "season.gdshaderinc"
instance uniform bool wind_shelter = false;
varying float season_tip;
varying flat float season_spot;
varying flat float season_low;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	season_tip = smoothstep(0.12, 0.5, VERTEX.y);
	season_spot = 0.55 + 0.45 * season_hash(root.xz);
	season_low = 1.0 - smoothstep(1.4, 3.0, root.y);
	ivec2 cell = ivec2(floor(root.xz / 3.0 + 0.5)) + 168;
	float f = texelFetch(floors, clamp(cell, ivec2(0), ivec2(335)), 0).r;
	bool under = abs(f - 0.05 - root.y) < 1.35;
	for (int i = 0; i < clearings_many; i++) {
		under = under || distance(root.xz, clearings[i].xz) < clearings[i].w && abs(root.y - clearings[i].y) < 1.4;
	}
	if (fields_from.z > 0.0) {
		vec2 on_field = (root.xz - fields_from.xy) / fields_from.z;
		under = under || all(greaterThan(on_field, vec2(0.0))) && all(lessThan(on_field, vec2(1.0))) && textureLod(fields, on_field, 0.0).r > 0.5;
	}
	if (under) {
		VERTEX = vec3(0.0);
	} else if (!wind_shelter) {
		float phase = wind.w * 2.35 - dot(root.xz, vec2(0.133, -0.09));
		vec2 windward = wind.xy * wind_strength(root, wind.w) * (0.75 + 0.28 * sin(phase));
		float height = max(VERTEX.y, 0.0);
		vec2 push = windward * height * min(1.0, height * 1.8);
		vec3 near = root - MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		if (dot(near, near) < 610.0) {
			push += grass_step(root) * min(1.0, height * 2.0);
		}
		VERTEX += wind_horizontal(MODEL_MATRIX, push * length(MODEL_MATRIX[1].xyz));
		VERTEX.y -= min(height * 0.32, dot(push, push) / max(2.0 * height, 0.1));
	}
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.65));
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	c = season_leaf(c, season_spot, 0.6, season_tip);
	c = season_dry_tip(c, season_tip, season_low);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * 2.0;
}
