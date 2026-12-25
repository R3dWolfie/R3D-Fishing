shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, shadows_disabled;
// What flies over Crumpet: gulls by day, fireflies by night. One mesh each, many times over,
// and all of the flying is done here from the shared time.
global uniform float wave_time;
global uniform float daylight;
uniform bool gulls = true;

void vertex() {
	vec4 n = INSTANCE_CUSTOM;                  // phase, how wide, how high, how fast
	if (gulls) {
		float beat = sin(wave_time * (5.0 + n.w) + n.x * 40.0) * smoothstep(-0.2, 0.7, sin(wave_time * 0.43 + n.x * 17.0));
		VERTEX.y += abs(VERTEX.x) * abs(VERTEX.x) * (0.22 + 0.42 * beat);
		float way = n.w > 0.5 ? 1.0 : -1.0;
		float a = (wave_time * (0.16 + 0.05 * n.w) + n.x * 6.283) * way;
		float r = 7.0 + n.y * 7.0 + 1.5 * sin(wave_time * 0.21 + n.x * 9.0);
		// Nose along the circle, leaning into it.
		vec3 ahead = vec3(-sin(a), 0.0, cos(a)) * way;
		vec3 side = vec3(cos(a), -0.36, sin(a)) * way;
		vec3 up = normalize(cross(ahead, side));
		up = up.y < 0.0 ? -up : up;
		side = cross(up, ahead);
		mat3 turn = mat3(side, up, -ahead);
		VERTEX = turn * VERTEX;
		NORMAL = turn * NORMAL;
		float rest = smoothstep(0.02, 0.16, daylight);       // they go home at night
		VERTEX = VERTEX * rest + vec3(cos(a) * r, 11.0 + n.z * 6.0 + 1.2 * sin(wave_time * 0.3 + n.x * 5.0) + (1.0 - rest) * 40.0, sin(a) * r);
	} else {
		vec3 drift = vec3(sin(wave_time * 0.31 + n.x * 40.0), 0.5 * sin(wave_time * 0.47 + n.y * 30.0), cos(wave_time * 0.27 + n.z * 50.0));
		float lit = smoothstep(0.0, 0.7, sin(wave_time * (0.8 + n.w * 0.7) + n.x * 60.0)) * smoothstep(0.35, 0.05, daylight);
		VERTEX = VERTEX * lit + drift * (0.6 + n.w * 0.7);
	}
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * 3.0;
}
