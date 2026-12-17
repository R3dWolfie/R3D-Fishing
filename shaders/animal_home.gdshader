shader_type spatial;
render_mode diffuse_lambert;

global uniform vec3 homely_sky;
instance uniform vec3 home_motion; // floats, flame, pool
varying vec3 local_at;

void vertex() {
	float t = homely_sky.x;
	local_at = VERTEX;
	if (home_motion.y > 0.5) {
		float wave = sin(t * 10.1 + CUSTOM0.x * 18.0);
		float tip = VERTEX.y - CUSTOM0.y;
		VERTEX.x += tip * (wave * 0.18 + 0.22 * sin(t * 3.4));
		VERTEX.y += tip * (0.10 * wave + 0.06 * sin(t * 17.7));
	}
	if (home_motion.x > 0.5) {
		vec3 at = MODEL_MATRIX[3].xyz;
		float water = 0.16 * sin(at.x * 0.23 + t * 0.9)
			+ 0.12 * sin(at.z * 0.31 - t * 1.1 + at.x * 0.1)
			+ 0.06 * sin((at.x + at.z) * 0.6 + t * 1.7);
		VERTEX.y += water + 0.032 * sin(t * 4.0 + at.x) * VERTEX.x * 3.0;
	}
	if (home_motion.z > 0.5) {
		VERTEX.y += 0.008 * sin(t * 4.1 + VERTEX.x * 9.0 + VERTEX.z * 7.0);
	}
}

void fragment() {
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = tint;
	ROUGHNESS = 0.85;
	EMISSION = tint * (1.0 - COLOR.a) * (1.7 + sin(homely_sky.x * 9.5) * 0.28);
	if (home_motion.z > 0.5) {
		float wave = pow(0.5 + 0.5 * sin(length(local_at.xz - vec2(0.27, 0.6)) * 34.0 - homely_sky.x * 3.25), 10.0);
		ALBEDO += vec3(0.12, 0.23, 0.19) * wave;
		ROUGHNESS = 0.26;
	}
}
