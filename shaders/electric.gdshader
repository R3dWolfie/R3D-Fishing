shader_type spatial;
render_mode diffuse_lambert;
// The electric kitchen: hot plates that glow, oil that ripples, food that browns.

global uniform float kitchen_time;
instance uniform vec4 spark_heat = vec4(0.0, -1.0, 0.0, 0.0); // glow, browned (0 raw, 1 golden, 2 dark, below 0 not at all), ripple, seed
varying vec3 at;

void vertex() {
	at = VERTEX;
	if (spark_heat.z > 0.0) {
		float t = kitchen_time;
		VERTEX.y += spark_heat.z * 0.006 * (sin(t * 7.0 + VERTEX.x * 31.0 + spark_heat.w) + sin(t * 5.3 + VERTEX.z * 27.0));
	}
}

void fragment() {
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float brown = spark_heat.y;
	if (brown >= 0.0) {
		float spot = 0.10 * sin(at.x * 61.0 + spark_heat.w) * sin(at.z * 53.0) + 0.06 * sin(at.y * 90.0);
		tint = mix(tint, tint * vec3(0.90, 0.44, 0.10) + vec3(0.12, 0.028, 0.0), smoothstep(0.12, 0.98, brown + spot * 0.6));
		tint = mix(tint, vec3(0.055, 0.022, 0.012), 0.86 * smoothstep(1.1, 1.95, brown + spot));
	}
	// A ring or a coil is dull while it's cold.
	tint *= mix(1.0, 0.30 + 0.70 * clamp(spark_heat.x, 0.0, 1.0), step(COLOR.a, 0.96));
	ALBEDO = tint;
	ROUGHNESS = spark_heat.z > 0.0 ? 0.22 : 0.62;
	EMISSION = tint * (1.0 - COLOR.a) * spark_heat.x * 1.7;
}
