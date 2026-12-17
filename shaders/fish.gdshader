shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Same paint rules as lowpoly, with a swimming wiggle that grows to the tail,
// wings that beat and petals that turn.
instance uniform float swim_phase = 0.0;
instance uniform float swim_amount = 0.12;
instance uniform float body_length = 1.0;
instance uniform float flap = 0.0;
instance uniform float spin = 0.0;
instance uniform float wave = 0.0;          // up and down, for things with flat tails
uniform float glow_strength = 3.0;

void vertex() {
	float along = clamp(VERTEX.z / body_length + 0.5, 0.0, 1.0);
	if (spin > 0.0 && length(VERTEX.xy) > 0.215) {
		float a = swim_phase * spin;
		VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
		NORMAL.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * NORMAL.xy;
	}
	float out_ = max(0.0, abs(VERTEX.x) / body_length - 0.08);
	VERTEX.y += sin(swim_phase * 0.6 - out_ * 3.0) * flap * out_ * body_length;
	VERTEX.y += sin(swim_phase * 0.6 - along * 4.0) * wave * along * along * body_length;
	VERTEX.x += sin(swim_phase - along * 5.0) * swim_amount * body_length * along * along;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 0.8;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength;
}
