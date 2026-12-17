shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_disabled;
// Characters: vertex colour like lowpoly, lit softly and a little brighter at the
// edges, as if they were made of felt. Alpha below 1 glows.
uniform float glow_strength = 2.5;
#include "answer.gdshaderinc"
varying vec3 where;

void vertex() {
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float lit = 1.0 - COLOR.a > 0.01 ? answer(where) : 0.0;
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = mix(c, sqrt(c), edge * 0.35);
	ROUGHNESS = 0.8;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength * (1.0 + 3.0 * lit) + answer_light(where, c);
}
