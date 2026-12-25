shader_type spatial;
render_mode diffuse_lambert, specular_disabled, shadows_disabled;
// Soft little stars over a plate with today's fish. CUSTOM0 says where each one sits and when
// its turn is: it opens, turns a little, and closes again.
global uniform float wave_time;

void vertex() {
	vec3 at = CUSTOM0.xyz;
	float beat = fract(wave_time * 0.42 + CUSTOM0.w + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.61);
	float open = smoothstep(0.0, 0.16, beat) * (1.0 - smoothstep(0.30, 0.52, beat));
	float a = beat * 1.6;
	vec3 p = VERTEX - at;
	p.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p.xz;
	VERTEX = at + vec3(0.0, beat * 0.035, 0.0) + p * open;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c * 0.4;
	EMISSION = c * 1.15;
	ROUGHNESS = 1.0;
}
