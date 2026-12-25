shader_type spatial;
// Leaves are one sheet, seen from both sides. They cast shadows on the sand but take none:
// a leaf on edge to the sun would be covered in dots by its own.
render_mode cull_disabled, diffuse_lambert, specular_disabled, shadows_disabled;
uniform float sway = 0.012;
uniform bool in_garden = false;           // planted by the reef, which says what's built over
#include "answer.gdshaderinc"
#include "wind.gdshaderinc"
#include "hull_dry.gdshaderinc"
#include "undersea.gdshaderinc"
global uniform float daylight;
uniform bool simple = false;          // no net of light, for slow computers
varying float tall;
varying vec3 where;

void vertex() {
	float height = max(VERTEX.y, 0.0);
	tall = height;
	VERTEX += wind_horizontal(MODEL_MATRIX, wind_swell(MODEL_MATRIX[3].xyz) * (height * height * sway));
	if (in_garden && INSTANCE_CUSTOM.a > 0.5) {
		VERTEX = vec3(0.0);
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (in_hull(where)) { discard; }
	vec3 n = cross(dFdx(VERTEX), dFdy(VERTEX));
	if (dot(n, n) > 0.000001) {
		n = normalize(dot(n, VERTEX) > 0.0 ? -n : n);
		// Half of the light comes from everywhere above: soft leaves, not folded paper.
		NORMAL = normalize(mix(n, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.5));
	}
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	c *= mix(0.55, 1.12, smoothstep(0.0, 5.0, tall));          // the crowns get the light
	ALBEDO = c;
	BACKLIGHT = c * 0.7;                    // the sun shines through a leaf
	ROUGHNESS = 1.0;
	EMISSION = answer_light(where, c);
	float reach = sea_net_reach(-where.y, daylight) * (1.0 - smoothstep(18.0, 28.0, length(VERTEX)));
	if (reach > 0.01 && !simple) {
		EMISSION += c * vec3(1.0, 1.0, 0.7) * sea_net(where.xz * 1.12 + where.y * 0.35, wave_time) * reach * 0.8;
	}
}
