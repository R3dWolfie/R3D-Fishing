shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Vertex colour paint; alpha below 1 glows. `sway` bends tall plants.
uniform float glow_strength = 2.5;
uniform float sway = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
global uniform float wave_time;

void vertex() {
	if (sway > 0.0) {
		vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float k = VERTEX.y * VERTEX.y * sway;
		VERTEX.x += sin(wave_time * 0.9 + w.x * 0.7 + VERTEX.y * 0.6) * k;
		VERTEX.z += cos(wave_time * 0.7 + w.z * 0.7 + VERTEX.y * 0.5) * k;
	}
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c * tint.rgb;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength;
}
