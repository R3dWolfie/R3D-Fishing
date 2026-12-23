shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

#include "answer.gdshaderinc"
#include "wind.gdshaderinc"
#include "hull_dry.gdshaderinc"
uniform int motion = 0;
varying vec3 wash;
varying float deep;
varying vec3 where;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float phase = root.x * 0.51 + root.z * 0.31;
	deep = smoothstep(13.0, 49.0, -root.y);
	wash = INSTANCE_CUSTOM.rgb;
	if (motion == 1 || motion == 2) {
		float bend = VERTEX.y * VERTEX.y * (motion == 2 ? 0.028 : 0.15);
		VERTEX += wind_horizontal(MODEL_MATRIX, wind_swell(root) * bend);
	} else if (motion == 3 && VERTEX.y > 0.4) {
		float angle = 0.08 + 0.54 * (0.5 + 0.5 * sin(wave_time * 0.52 + phase));
		mat2 turn = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
		VERTEX.yz = turn * (VERTEX.yz - vec2(0.4, -0.57)) + vec2(0.4, -0.57);
		NORMAL.yz = turn * NORMAL.yz;
	} else if (motion == 4) {
		float slot = round(VERTEX.y);
		float height = mod(slot + wave_time * 0.84 + phase, 6.0);
		float size = smoothstep(0.0, 0.6, height) * (1.0 - smoothstep(4.8, 6.0, height));
		VERTEX.y = height + (VERTEX.y - slot) * size;
		VERTEX.xz = VERTEX.xz * size + wind_horizontal(MODEL_MATRIX, wind_swell(root - vec3(0.0, height, 0.0)) * height * 0.11).xz;
	}
	if (INSTANCE_CUSTOM.a > 0.5) {
		VERTEX = vec3(0.0);
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (in_hull(where)) { discard; }
	vec3 c = pow(COLOR.rgb * wash, vec3(2.2));
	float glow = 1.0 - COLOR.a;
	if (motion == 2) {
		glow *= deep;
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float lit = answer(where);
	EMISSION = c * ((1.0 - COLOR.a) * lit * 6.0 + glow * 2.3 + (motion == 4 ? 0.0 : 0.11 * (1.0 - deep))) + answer_light(where, c);
}
