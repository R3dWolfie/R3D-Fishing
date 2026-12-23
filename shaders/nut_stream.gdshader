shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// The little stream in a nutshell belt. UV: how far along (in metres) and how far across it is.
#include "answer.gdshaderinc"
uniform float pace = 0.17;
varying vec3 where;

void vertex() {
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += 0.004 * sin(UV.x * 9.0 - wave_time * 2.4) + 0.003 * sin(UV.x * 5.0 + UV.y * 7.0 - wave_time * 1.7);
}

void fragment() {
	float along = UV.x - wave_time * pace * 1.25;
	float across = UV.y;
	// Soft lines that bend a little and drift with the stream.
	float bend = 0.10 * sin(UV.x * 3.3 + wave_time * 0.4) + 0.05 * sin(UV.x * 7.1 - wave_time * 0.7);
	float line = 0.5 + 0.5 * sin((across + bend) * 15.0 + 0.8 * sin(along * 4.0));
	float gap = smoothstep(0.25, 0.75, 0.5 + 0.5 * sin(along * 6.5 + floor((across + bend) * 2.4) * 2.1));
	float foam = smoothstep(0.86, 0.97, line) * gap;
	float edge = smoothstep(0.80, 0.98, abs(across * 2.0 - 1.0) + 0.05 * sin(UV.x * 11.0 - wave_time * 1.5));
	vec3 deep = vec3(0.075, 0.42, 0.50);
	vec3 light = vec3(0.24, 0.68, 0.70);
	vec3 c = mix(deep, light, 0.35 + 0.35 * sin(along * 2.2 + across * 3.0));
	c = mix(c, vec3(0.80, 0.97, 0.94), max(foam * 0.65, edge * 0.75));
	ALBEDO = c;
	ROUGHNESS = 0.22;
	SPECULAR = 0.45;
	EMISSION = c * 0.10 + answer_light(where, c);
}
