shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Vertex colour paint; alpha below 1 glows. `sway` bends tall plants.
uniform float glow_strength = 2.5;
uniform float sway = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
#include "answer.gdshaderinc"
instance uniform vec4 paint : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // a is how much
instance uniform float cut = 1000.0;                                       // nothing above this: half-printed things
varying float tall;
varying vec3 where;

void vertex() {
	tall = VERTEX.y;
	if (sway > 0.0) {
		vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float k = VERTEX.y * VERTEX.y * sway;
		VERTEX.x += sin(wave_time * 0.9 + w.x * 0.7 + VERTEX.y * 0.6) * k;
		VERTEX.z += cos(wave_time * 0.7 + w.z * 0.7 + VERTEX.y * 0.5) * k;
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float lit = 1.0 - COLOR.a > 0.01 ? answer(where) : 0.0;
	if (tall > cut) { discard; }
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	// Paint keeps the light and dark of the boards underneath.
	float grain = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, paint.rgb * clamp(0.45 + grain * 1.35, 0.0, 1.15), paint.a * step(0.99, COLOR.a));
	ALBEDO = c * tint.rgb;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength * (1.0 + 3.0 * lit) + answer_light(where, c);
}
