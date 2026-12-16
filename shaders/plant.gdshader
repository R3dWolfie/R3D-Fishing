shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Grass and flowers. They sway, and they don't grow up through floors.
uniform float sway = 0.12;
uniform sampler2D floors : filter_nearest, repeat_disable;
global uniform float wave_time;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float f = texelFetch(floors, ivec2(floor(root.xz / 3.0 + 0.5)) + 168, 0).r;
	if (abs(f - 0.05 - root.y) < 1.35) {
		VERTEX = vec3(0.0);
	} else {
		float k = VERTEX.y * VERTEX.y * sway;
		VERTEX.x += sin(wave_time * 1.6 + root.x * 0.5 + root.z * 0.2) * k;
		VERTEX.z += cos(wave_time * 1.3 + root.z * 0.6) * k * 0.7;
	}
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.65));
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * 2.0;
}
