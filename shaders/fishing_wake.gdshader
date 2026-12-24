shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

global uniform float wave_time;
instance uniform float churn = 0.3;
instance uniform float landing = 0.0;
instance uniform float open_sea = 1.0;
instance uniform float turn = 0.0;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = 0.16 * sin(at.x * 0.23 + wave_time * 0.9)
		+ 0.12 * sin(at.z * 0.31 - wave_time * 1.1 + at.x * 0.1)
		+ 0.06 * sin((at.x + at.z) * 0.6 + wave_time * 1.7);
	VERTEX.y = mix(VERTEX.y, wave + 0.037, open_sea);
}

// Bits of foam, each somewhere in its own patch, small and big, coming and going.
float flecks(vec2 q, float many) {
	vec2 cell = floor(q * many);
	float best = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = cell + vec2(float(x), float(y));
		vec2 own = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
		float big = mix(0.05, 0.17, own.y) * (0.6 + 0.4 * sin(wave_time * (2.0 + own.x * 2.0) + own.y * 20.0));
		vec2 off = q * many - c - 0.5 - 0.62 * (own - 0.5);
		best = max(best, 1.0 - smoothstep(big * 0.55, big, length(off * vec2(1.0, 1.5))));
	}
	return best;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float c = cos(turn);
	float s = sin(turn);
	vec2 q = mat2(vec2(c, s), vec2(-s, c)) * p;
	float r = length(q * vec2(1.0, 1.3));
	float angle = atan(q.y, q.x);
	float edge = 1.0 - smoothstep(0.29, 0.89, r);
	float crest = sin(r * 29.0 - wave_time * 6.3 + sin(angle * 4.0) * 0.75);
	float ring = smoothstep(0.39, 0.87, crest) * edge;
	float breaks = smoothstep(-0.63, 0.5, sin(angle * 8.0 + r * 7.0 + sin(wave_time * 2.0)));
	float flakes = flecks(q, 5.0) * edge;
	float rim = 1.0 - smoothstep(0.012, 0.048, abs(r - 0.63 - 0.045 * sin(wave_time * 3.6)));
	float foam = clamp(ring * (0.23 + 0.77 * breaks) + flakes * churn + landing * rim * 0.56, 0.0, 1.0);
	ALBEDO = mix(vec3(0.64, 0.92, 0.9), vec3(1.0, 0.93, 0.72), landing * 0.58);
	ALPHA = foam * churn;
}
