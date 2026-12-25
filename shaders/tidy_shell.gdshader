shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// A nutshell on a basket line, or what lies in it. Each copy is one shell on one stretch of
// line: INSTANCE_CUSTOM says when it gets on, when it gets off (below zero: it stays at the
// end, the chest is full), how far that stretch goes across and how far up. The place comes
// from the shared clock alone, so nothing has to be sent or moved while it rides.
#include "answer.gdshaderinc"
uniform float glow_strength = 2.2;
varying vec3 where;

void vertex() {
	float on = INSTANCE_CUSTOM.r;
	float off = abs(INSTANCE_CUSTOM.g);
	bool stays = INSTANCE_CUSTOM.g < 0.0;
	float u = clamp((wave_time - on) / max(off - on, 0.01), 0.0, 1.0);
	bool here = wave_time >= on - 0.01 && (stays || wave_time < off);
	float span = length(INSTANCE_CUSTOM.ba);
	float sag = min(0.6, span * 0.05) * 4.0 * u * (1.0 - u);
	// It swings under its wheel, and settles when it stands still.
	float a = sin(wave_time * 2.6 + on) * (u < 1.0 || stays ? 0.16 : 0.05);      // at a full chest it goes on rocking
	VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	NORMAL.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * NORMAL.xy;
	VERTEX = here ? VERTEX + vec3(INSTANCE_CUSTOM.b * u, INSTANCE_CUSTOM.a * u - sag, 0.0) : vec3(0.0);
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength + answer_light(where, c);
}
