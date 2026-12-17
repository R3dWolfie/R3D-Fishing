shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
global uniform float wave_time;
instance uniform float turning_until = 0.0;

void vertex() {
	float turn = clamp(1.0 - (turning_until - wave_time) / 0.82, 0.0, 1.0);
	float a = sin(wave_time * 1.6) * 0.10 + turn * TAU;
	VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
}

void fragment() {
	vec3 brass = pow(vec3(0.91, 0.65, 0.37), vec3(2.2));
	ALBEDO = brass;
	EMISSION = brass * (0.30 + 0.22 * sin(wave_time * 1.6));
	ROUGHNESS = 0.86;
}
