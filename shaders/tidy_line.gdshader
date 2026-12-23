shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// The rope of a basket line. It sags like the shells expect (tidy_shell.gdshader has the
// same sum) and breathes a little with the water or the breeze.
global uniform float wave_time;
varying float along;

void vertex() {
	along = VERTEX.x;
	float span = length(MODEL_MATRIX[0].xyz);
	float bow = 4.0 * along * (1.0 - along);
	VERTEX.y -= min(0.6, span * 0.05) * bow;
	VERTEX.z += sin(wave_time * 0.9 + MODEL_MATRIX[3].x + along * 3.0) * 0.03 * bow;
}

void fragment() {
	float twist = smoothstep(0.35, 0.65, fract(along * 60.0));
	ALBEDO = mix(vec3(0.48, 0.33, 0.17), vec3(0.72, 0.54, 0.30), twist);
	ROUGHNESS = 1.0;
}
