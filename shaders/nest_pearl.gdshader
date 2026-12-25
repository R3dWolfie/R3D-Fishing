shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// A warm pearl: it has lain under her for a hundred years, and still breathes with her.
#include "nest_light.gdshaderinc"
varying vec3 w;

void vertex() {
	w = VERTEX;
}

void fragment() {
	float at = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float beat = 0.82 + 0.18 * sin(wave_time * 0.62);
	vec3 p = normalize(w) * 2.2;
	float cloud = n3(p * 1.6 + vec3(wave_time * 0.05, 0.0, 0.0)) * 0.6 + n3(p * 4.0 - vec3(0.0, wave_time * 0.04, 0.0)) * 0.4;
	vec3 core = mix(vec3(1.0, 0.36, 0.09), vec3(1.0, 0.80, 0.50), smoothstep(0.30, 0.95, at) * (0.60 + 0.5 * cloud));
	vec3 c = core * mix(0.42, 1.15, pow(at, 1.3)) * beat;
	// The thin cool skin of mother of pearl, and a small glint.
	c += vec3(0.42, 0.26, 0.40) * pow(1.0 - at, 3.0) * 0.8;
	c += vec3(1.0, 0.92, 0.80) * smoothstep(0.965, 0.995, dot(normalize(NORMAL), normalize(vec3(-0.35, 0.62, 0.70)))) * 0.6;
	ALBEDO = c;
	FOG = vec4(0.0);
}
