shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Same paint rules as lowpoly, with a swimming wiggle that grows to the tail.
instance uniform float swim_phase = 0.0;
instance uniform float swim_amount = 0.12;
instance uniform float body_length = 1.0;
uniform float glow_strength = 3.0;

void vertex() {
	float along = clamp(VERTEX.z / body_length + 0.5, 0.0, 1.0);
	VERTEX.x += sin(swim_phase - along * 5.0) * swim_amount * body_length * along * along;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 0.8;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength;
}
