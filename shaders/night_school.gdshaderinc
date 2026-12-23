// Where each small squid of the Night School is. The squid and the light it trails behind it
// do the same sum, so a line is always where somebody swam.
// `who` runs from 0 to 1 through the class. The teacher is 0.
uniform vec2 front = vec2(0.0, 1.0); // from the middle to the stone people sit on
const float CLASS = 14.0;

// The big round they draw together: a flower from above, a crown from the side.
vec3 drawn(float a) {
	float wide = 3.15 + 1.15 * cos(a * 5.0);
	return vec3(cos(a) * wide, 4.5 + 1.15 * sin(a * 5.0 + 0.7), sin(a) * wide);
}

// In class: three rows that look at the teacher, and the teacher in front.
vec3 seated(float i) {
	vec2 side = vec2(-front.y, front.x);
	if (i < 0.5) {
		return vec3(front.x * 1.7 + side.x * 0.9, 2.55, front.y * 1.7 + side.y * 0.9);
	}
	float n = i - 1.0;
	float row = n < 4.0 ? 0.0 : (n < 8.0 ? 1.0 : 2.0);
	float many = row < 1.5 ? 4.0 : 5.0;
	float at = n - row * 4.0;
	float a = (at - (many - 1.0) * 0.5) * (0.46 - 0.04 * row);
	float r = 1.35 + row * 0.95;
	vec2 p = -front * (cos(a) * r - 0.9) + side * sin(a) * (r + 0.7);
	return vec3(p.x, 1.55 + row * 0.80, p.y);
}

vec3 bed_of(float i) {
	float a = i * 2.39996 + 0.6;
	float r = 0.7 + 3.3 * sqrt((i + 0.5) / CLASS);
	return vec3(cos(a) * r, 0.0, sin(a) * r);
}

// `sand` is how high the sand is where this one sleeps.
vec3 swimmer(float i, float now, float since, float sand) {
	float late = 0.022 * chance(i + 3.0);
	float up = smoothstep(0.045 + late, 0.15 + late, now);
	float draws = smoothstep(0.50, 0.585, now) * (1.0 - smoothstep(0.80, 0.865, now));
	float home = smoothstep(0.885 + late, 0.965, now);
	vec3 bed = bed_of(i) + vec3(0.0, sand + 0.02, 0.0);
	vec3 desk = seated(i) + vec3(0.07 * sin(since * 0.9 + i * 2.1), 0.10 * sin(since * 1.15 + i * 1.7), 0.07 * cos(since * 0.8 + i * 2.7));
	vec3 at = mix(bed, desk, up);
	at = mix(at, drawn(i / CLASS * 6.2831853 + since * 0.44), draws);
	return mix(at, bed, home);
}
