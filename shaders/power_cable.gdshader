shader_type spatial;

varying float flow;
varying float along;

void vertex() {
	along = VERTEX.x;
	float span = length(MODEL_MATRIX[0].xyz);
	VERTEX.y -= min(0.74, span * 0.07) * 4.0 * along * (1.0 - along);
	flow = INSTANCE_CUSTOM.r;
}

void fragment() {
	float wrap = smoothstep(0.55, 0.88, sin(along * 51.0));
	ALBEDO = mix(vec3(0.18, 0.084, 0.05), vec3(0.4, 0.20, 0.11), wrap);
	ROUGHNESS = 0.83;
	EMISSION = vec3(0.95, 0.48, 0.16) * flow * (0.35 + 0.24 * wrap);
}
