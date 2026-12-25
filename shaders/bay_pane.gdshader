shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// A window of the lighthouse: dark until its piece of the lens is back.
global uniform vec3 homely_sky;                 // world time, part of the day, the sun
varying flat float on;

void vertex() {
	on = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	if (COLOR.a < 0.99) {
		float dusk = 1.0 - smoothstep(-0.05, 0.20, homely_sky.z);
		ALBEDO = mix(vec3(0.035, 0.05, 0.075), c, on);
		EMISSION = c * on * mix(0.9, 2.6, dusk);
	} else {
		ALBEDO = c;
	}
	ROUGHNESS = 0.7;
}
