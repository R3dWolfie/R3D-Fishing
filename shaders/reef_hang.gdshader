shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// A mobile of shells: it turns slowly and its strings swing a little, each in its own time.
global uniform float wave_time;

void vertex() {
	float own = INSTANCE_CUSTOM.x * 6.283;
	float low = max(0.0, -VERTEX.y);
	float a = atan(VERTEX.z, VERTEX.x);
	VERTEX.x += sin(wave_time * 1.1 + a * 3.0 + own) * low * 0.11;
	VERTEX.z += cos(wave_time * 0.9 + a * 2.0 + own) * low * 0.11;
	float turn = 0.7 * sin(wave_time * 0.23 + own);
	mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	VERTEX.xz = spin * VERTEX.xz;
	NORMAL.xz = spin * NORMAL.xz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (0.10 + 1.6 * (1.0 - COLOR.a) * step(0.02, 1.0 - COLOR.a));
}
