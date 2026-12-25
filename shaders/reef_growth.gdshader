shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Soft things on the sea floor round a home: they lean with the swell, more at the top.
global uniform float wave_time;
global uniform float daylight;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float own = root.x * 1.3 + root.z * 0.9;
	float high = VERTEX.y * VERTEX.y;
	VERTEX.x += (sin(wave_time * 0.9 + own + VERTEX.x * 1.4) * 0.16 + sin(wave_time * 1.7 + VERTEX.z * 6.0 + own) * 0.05) * high;
	VERTEX.z += cos(wave_time * 0.75 + own * 1.2 + VERTEX.x) * 0.11 * high;
	// Things that grew by themselves bring their colour along. What you put there has its own.
	COLOR.rgb *= INSTANCE_CUSTOM.r + INSTANCE_CUSTOM.g > 0.001 ? INSTANCE_CUSTOM.rgb : vec3(1.0);
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	EMISSION = c * (0.10 + 0.05 * daylight);
}
