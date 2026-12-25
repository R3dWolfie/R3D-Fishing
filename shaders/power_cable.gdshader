shader_type spatial;

global uniform vec4 spark_sky;

varying float flow;
varying float along;
varying float hung;

void vertex() {
	along = VERTEX.x;
	float span = length(MODEL_MATRIX[0].xyz);
	VERTEX.y -= min(0.74, span * 0.07) * 4.0 * along * (1.0 - along);
	flow = INSTANCE_CUSTOM.r;
	hung = spark_sky.x - INSTANCE_CUSTOM.g;
}

void fragment() {
	float wrap = smoothstep(0.55, 0.88, sin(along * 51.0));
	ALBEDO = mix(vec3(0.18, 0.084, 0.05), vec3(0.4, 0.20, 0.11), wrap);
	ROUGHNESS = 0.83;
	// A new cable: one bright spark runs from end to end, twice.
	float head = fract(hung / 0.7) * 1.3 - 0.15;
	float spark = hung < 1.4 ? exp(-pow(abs((along - head) * 9.0), 2.0)) : 0.0;
	EMISSION = vec3(0.95, 0.48, 0.16) * flow * (0.35 + 0.24 * wrap) + vec3(1.0, 0.78, 0.4) * spark * 3.0;
}
