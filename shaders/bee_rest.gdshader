shader_type spatial;
render_mode diffuse_lambert;
// A bee resting on a hat: it drifts in, folds its wings, fans them now and then, and goes.

global uniform vec3 homely_sky;
instance uniform vec2 visit = vec2(-100.0, -99.0);

mat2 spin(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

void vertex() {
	float t = homely_sky.x;
	float come = 1.0 - smoothstep(visit.x, visit.x + 0.9, t);
	float go = smoothstep(visit.y - 0.9, visit.y, t);
	float away = max(come, go);
	float fan = smoothstep(0.82, 1.0, sin(t * 0.8 + visit.x));
	if (CUSTOM0.w > 0.4) {
		float wing = (mix(0.18 + 0.5 * fan * sin(t * 55.0), 0.76 * sin(t * 94.0), away)) * sign(CUSTOM0.x);
		VERTEX.xy = CUSTOM0.xy + spin(wing) * (VERTEX.xy - CUSTOM0.xy);
	}
	VERTEX.xz = spin(sin(t * 0.37 + visit.x) * 0.5) * VERTEX.xz;
	VERTEX.y += abs(sin(t * 2.1)) * 0.003;
	// Out of sight before it comes and once it has gone, even if nobody hides it.
	VERTEX *= step(visit.x - 0.05, t) * (1.0 - smoothstep(visit.y - 0.15, visit.y, t));
	VERTEX += vec3(sin(t * 5.0) * 0.03 * away, away * 0.32, away * 0.22);
}

void fragment() {
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ROUGHNESS = 0.84;
}
