shader_type spatial;
#include "lamps.gdshaderinc"

global uniform vec4 spark_sky;
instance uniform vec4 spark_motion; // angle, speed, start time, shape
instance uniform vec4 spark_look; // brightness or fill, world yaw, spare, spare

varying float effect;

void vertex() {
	float mode = spark_motion.w;
	effect = spark_look.x;
	if (mode == 1.0 || mode == 4.0) {
		float angle = spark_motion.x + spark_motion.y * (spark_sky.x - spark_motion.z);
		mat2 spin = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		if (mode == 1.0) {
			VERTEX.xy = spin * VERTEX.xy;
			NORMAL.xy = spin * NORMAL.xy;
		} else {
			VERTEX.xz = spin * VERTEX.xz;
			NORMAL.xz = spin * NORMAL.xz;
		}
	} else if (mode == 2.0) {
		float open = smoothstep(-0.10, 0.14, spark_sky.y);
		float radius = length(VERTEX.xz);
		VERTEX.y += radius * (1.0 - open) * 0.74;
		float bud = 0.17 + 0.25 * sin(clamp(radius / 0.93, 0.0, 1.0) * PI);
		VERTEX.xz *= mix(bud, 1.0, open);
		float tilt = radians(90.0 - mix(12.0, 62.0, max(0.0, spark_sky.y))) * open;
		float yaw = spark_sky.z - spark_look.y;
		mat2 lean = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt)));
		mat2 turn = mat2(vec2(cos(yaw), -sin(yaw)), vec2(sin(yaw), cos(yaw)));
		VERTEX.yz = lean * VERTEX.yz;
		NORMAL.yz = lean * NORMAL.yz;
		VERTEX.xz = turn * VERTEX.xz;
		NORMAL.xz = turn * NORMAL.xz;
	} else if (mode == 3.0) {
		VERTEX.y *= max(0.003, effect);
	} else if (mode == 5.0) {
		effect = mix(0.1, 0.65, effect * (1.0 - smoothstep(-0.04, 0.04, spark_sky.y)));
	} else if (mode == 6.0) {
		// A station's bulb breathes softly while sparks run the machine.
		effect *= 0.8 + 0.2 * sin(spark_sky.x * 2.4 + MODEL_MATRIX[3].x * 1.7);
	}
}

void fragment() {
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.0));
	ALBEDO = tint * mix(0.24, 1.0, max(COLOR.a, effect));
	ROUGHNESS = mix(0.28, 0.7, COLOR.a);
	METALLIC = (1.0 - COLOR.a) * 0.18;
	EMISSION = tint * (1.0 - COLOR.a) * effect * (spark_motion.w == 2.0 ? 0.15 : 2.25) * awake((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
