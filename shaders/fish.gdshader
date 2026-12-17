shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Same paint rules as lowpoly, with a swimming wiggle that grows to the tail,
// wings that beat, petals that turn, and bodies that come apart: every point knows
// where its part goes (CUSTOM0.xyz) and which part it is (CUSTOM0.w).
#include "answer.gdshaderinc"
instance uniform float swim_phase = 0.0;
instance uniform float swim_amount = 0.12;
instance uniform float body_length = 1.0;
instance uniform float flap = 0.0;
instance uniform float spin = 0.0;
instance uniform float wave = 0.0;          // up and down, for things with flat tails
instance uniform float split = 0.0;         // 0 together, 1 apart
instance uniform bool pet_turtle = false;
instance uniform float pet_blink = 0.0;
uniform float glow_strength = 3.0;
varying vec3 where;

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
	if (CUSTOM0.w > 0.98 && pet_turtle) {
		VERTEX.y = mix(VERTEX.y, 0.069 + (VERTEX.y - 0.069) * 0.13, pet_blink);
	} else if (CUSTOM0.w > 0.0) {
		// Loose parts float a little on their own, and more when they're out.
		float own = CUSTOM0.w * 6.283;
		VERTEX += CUSTOM0.xyz * split;
		VERTEX += vec3(sin(swim_phase * 0.31 + own), cos(swim_phase * 0.37 + own * 2.0), sin(swim_phase * 0.29 + own * 3.0)) * (0.008 + 0.05 * split) * body_length;
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float lit = answer(where);
	ALBEDO = c;
	ROUGHNESS = 0.8;
	EMISSION = c * ((1.0 - COLOR.a) * glow_strength * (1.0 + 0.6 * split + 4.0 * lit) + 0.25 * lit);
}
