shader_type spatial;
// Leaves are one sheet, seen from both sides. They cast shadows on the sand but take none:
// a leaf on edge to the sun would be covered in dots by its own.
render_mode cull_disabled, diffuse_lambert, specular_disabled, shadows_disabled;
uniform float sway = 0.012;
#include "answer.gdshaderinc"
#include "wind.gdshaderinc"
#include "hull_dry.gdshaderinc"
varying vec3 where;

void vertex() {
	float height = max(VERTEX.y, 0.0);
	VERTEX += wind_horizontal(MODEL_MATRIX, wind_swell(MODEL_MATRIX[3].xyz) * (height * height * sway));
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (in_hull(where)) { discard; }
	vec3 n = cross(dFdx(VERTEX), dFdy(VERTEX));
	if (dot(n, n) > 0.000001) {
		NORMAL = normalize(dot(n, VERTEX) > 0.0 ? -n : n);
	}
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	BACKLIGHT = c * 0.45;                    // the sun shines through a leaf
	ROUGHNESS = 1.0;
	EMISSION = answer_light(where, c);
}
