shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// A cloud of tiny fish going round together. Each one's place comes from its own
// numbers (start, distance, height, speed), so no script has to move them.
#include "answer.gdshaderinc"
#include "hull_dry.gdshaderinc"
instance uniform float scare = 0.0;
varying vec3 where;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	float a = INSTANCE_CUSTOM.x * 6.283 + wave_time * 0.55 * INSTANCE_CUSTOM.w;
	float r = INSTANCE_CUSTOM.y * (1.0 + 0.22 * sin(wave_time * 0.7 + INSTANCE_CUSTOM.x * 12.0)) * (1.0 + scare * 1.5);
	vec3 at = vec3(cos(a) * r, INSTANCE_CUSTOM.z + 0.4 * sin(a * 2.0 + INSTANCE_CUSTOM.x * 5.0), sin(a) * r * 0.75);
	vec3 way = normalize(vec3(-sin(a), 0.25 * cos(a * 2.0), cos(a) * 0.75));
	vec3 side = normalize(cross(way, vec3(0.0, 1.0, 0.0)));      // the other way round and they're inside out
	vec3 up = cross(side, way);
	float wiggle = sin(wave_time * 14.0 + INSTANCE_CUSTOM.x * 40.0) * 0.12 * (VERTEX.z + 0.5);
	vec3 v = side * (VERTEX.x + wiggle) + up * VERTEX.y - way * VERTEX.z;
	VERTEX = v + at / max(size, 0.001);
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(side * NORMAL.x + up * NORMAL.y - way * NORMAL.z);
}

void fragment() {
	if (in_hull(where)) { discard; }
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (0.4 + 3.0 * answer(where));
}
