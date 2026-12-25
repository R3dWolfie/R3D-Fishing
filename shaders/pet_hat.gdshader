shader_type spatial;
render_mode diffuse_lambert;

global uniform vec3 homely_sky;

void vertex() {
	float now = homely_sky.x;
	if (CUSTOM0.w > 0.7) {
		VERTEX.z += sin(now * 4.1) * clamp((-VERTEX.x - 0.2) * 0.30, 0.0, 0.30);
	} else if (CUSTOM0.w > 0.3) {
		float spin = now * 7.0;
		VERTEX.xz = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * VERTEX.xz;
	}
	VERTEX.x += sin(now * 3.0) * VERTEX.y * 0.045;
	VERTEX.z += cos(now * 2.3) * VERTEX.y * 0.036;
}

void fragment() {
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ROUGHNESS = 0.88;
}
