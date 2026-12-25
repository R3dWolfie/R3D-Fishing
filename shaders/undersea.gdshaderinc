// Light under water, the same sums for the ground, the corals and the fish.
#ifndef SEA_LEVEL_IS_HERE
#define SEA_LEVEL_IS_HERE
global uniform vec4 sea_level;
#endif

// Two numbers from 0 to 1 for a square of the grid. In whole numbers, because every graphics
// card rounds a sine its own way, and then a stone would look different at each friend's.
vec2 under_hash(vec2 square) {
	uvec2 v = uvec2(ivec2(round(square))) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	return vec2(v >> 8u) / 16777216.0;
}

// The net of light that waves throw on whatever lies below them: thin bright lines that
// wander, join and part. 0 in the holes, 1 where lines meet.
float sea_net(vec2 p, float time) {
	vec2 q = p;
	p += 0.28 * vec2(sin(p.y * 1.3 + time * 0.55), sin(p.x * 1.1 - time * 0.47));
	p += 0.13 * vec2(sin(p.y * 3.7 - time * 0.8), sin(p.x * 3.3 + time * 0.7));          // no straight edges
	vec2 i = floor(p);
	vec2 f = fract(p);
	float near = 8.0;
	float next = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 c = o + 0.5 + 0.42 * sin(time * 0.9 + 6.283 * under_hash(i + o)) - f;
			float d = dot(c, c);
			if (d < near) {
				next = near;
				near = d;
			} else if (d < next) {
				next = d;
			}
		}
	}
	// It comes and goes along its lines, thick here and a thread there, or it would look like
	// a honeycomb.
	float lit = 0.5 + 0.5 * sin(q.x * 0.83 + 1.7 * sin(q.y * 0.61 + time * 0.23) + time * 0.41) * sin(q.y * 0.97 - time * 0.33 + 1.3 * sin(q.x * 0.47));
	lit = smoothstep(0.12, 0.95, lit);
	float line = 1.0 - clamp((sqrt(next) - sqrt(near)) * mix(3.4, 1.5, lit), 0.0, 1.0);
	line *= line;
	return line * line * (0.4 + 0.6 * line) * lit * 1.35;
}

// How much of that light gets down there: nothing right at the surface, most at 2 to 5 m,
// gone by 18 m. `day` is the light left at the eye; a low sun or the moon throw very little.
float sea_net_reach(float depth, float day) {
	depth += min(sea_level.x, 0.0);               // none on sand that has fallen dry
	return smoothstep(0.2, 1.6, depth) * (1.0 - smoothstep(4.0, 18.0, depth)) * day * smoothstep(0.02, 0.75, day);
}
