shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

instance uniform float warmth = 0.0;
instance uniform float roast = 0.0;
instance uniform float turning = 0.0;
instance uniform vec2 cooling = vec2(0.0);
varying float batch_heat;

void vertex() {
	batch_heat = CUSTOM0.w;
	if (turning > 0.0) {
		float shoulder = cos(VERTEX.x * 16.0);
		float bead = sin(VERTEX.x * 34.0);
		float shape = 0.44 + 0.29 * shoulder * shoulder + 0.16 * bead * bead;
		VERTEX.yz *= mix(1.0, shape, turning);
	}
}

void fragment() {
	vec3 raw = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float grain = dot(raw, vec3(0.30, 0.59, 0.11));
	vec3 crust = mix(vec3(0.12, 0.047, 0.016), vec3(0.78, 0.38, 0.10), sqrt(grain));
	ALBEDO = mix(raw, crust, roast * smoothstep(0.006, 0.09, grain));
	float heat = max(warmth, batch_heat > 1.5 ? cooling.y : (batch_heat > 0.5 ? cooling.x : 0.0));
	vec3 hot = mix(vec3(1.0, 0.22, 0.052), vec3(0.44, 1.0, 0.79), smoothstep(-0.08, 0.18, raw.b - raw.r));
	ALBEDO = mix(ALBEDO, hot, heat * 0.40);
	EMISSION = hot * heat * (0.38 + heat * 0.75) + raw * (1.0 - COLOR.a) * 1.6 * (1.0 - roast * 0.9);
	ROUGHNESS = 0.78;
}
