// The sea answers a lamp: a ring of light runs out from where somebody flicked theirs.
// xyz is where, w is when (in wave_time).
global uniform vec4 lamp_call;
global uniform float wave_time;

float answer(vec3 at) {
	float since = wave_time - lamp_call.w;
	if (since < 0.0 || since > 7.0) {
		return 0.0;
	}
	float off = distance(at, lamp_call.xyz) - since * 13.0;
	// Sharp in front, a longer glow behind it.
	float ring = off > 0.0 ? exp(-off * off * 0.6) : exp(off * 0.22);
	return ring * (1.0 - since / 7.0);
}

// What that light does to anything it passes: gold near the lamp, then sea green,
// then violet far out. Only under water.
vec3 answer_light(vec3 at, vec3 paint) {
	float lit = answer(at);
	if (lit < 0.004 || at.y > -0.3) {
		return vec3(0.0);
	}
	float far = clamp(distance(at, lamp_call.xyz) / 60.0, 0.0, 1.0);
	vec3 hue = mix(vec3(1.0, 0.72, 0.32), vec3(0.2, 0.95, 0.8), smoothstep(0.0, 0.35, far));
	hue = mix(hue, vec3(0.55, 0.35, 1.0), smoothstep(0.4, 1.0, far));
	return hue * lit * (paint * 1.8 + 0.1);
}
