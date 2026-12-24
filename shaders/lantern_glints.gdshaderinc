// The lanterns of a restaurant at sea shine back from the water at night: src/cafe/afloat_view.gd.
// Every wave is a little mirror, so a lantern becomes a long broken streak towards whoever looks.
uniform vec3 lanterns[8];
uniform float lantern_glow = 0.0;           // 0 by day, and when no such ship is near

vec3 lantern_glints(vec3 at, vec3 eye, vec3 wave_normal, float time) {
	if (lantern_glow <= 0.0) { return vec3(0.0); }
	vec3 look = normalize(at - eye);
	// Small ripples on top of the big waves, finer than the mesh.
	vec2 q = at.xz * 3.1;
	vec2 tilt = vec2(sin(q.x * 1.3 + time * 2.3 + sin(q.y * 1.9 - time)), sin(q.y * 1.7 - time * 2.0 + sin(q.x * 2.3 + time * 1.3)));
	tilt += 0.6 * vec2(sin(q.y * 4.1 + time * 3.1), sin(q.x * 3.7 - time * 2.7));
	vec3 n = normalize(wave_normal * vec3(1.0, 1.0, 1.0) + vec3(tilt.x, 0.0, tilt.y) * 0.055);
	vec3 back = reflect(look, n);
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 to = lanterns[i] - at;
		float far = length(to);
		float near = 1.0 - smoothstep(6.0, 26.0, far);
		if (near <= 0.0) { continue; }
		vec3 dir = to / far;
		// Wide in height, narrow to the side: that's what makes a streak.
		float along = 1.0 - abs(back.y - dir.y) * 2.3;
		vec2 a = normalize(back.xz + 0.0001);
		vec2 b = normalize(dir.xz + 0.0001);
		float aside = length(a - b) * length(dir.xz) * far;
		sum += near * smoothstep(0.0, 0.8, along) * exp(-aside * aside * 9.0) * (0.55 + 0.45 * sin(time * 3.0 + float(i) * 2.0 + at.x * 2.0));
	}
	return vec3(1.0, 0.58, 0.25) * min(sum, 1.25) * lantern_glow * 0.46;
}
