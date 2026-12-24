uniform vec3 coat : source_color = vec3(0.96, 0.57, 0.23);
uniform vec3 light_ : source_color = vec3(1.0, 0.72, 0.40);
uniform vec3 stripe : source_color = vec3(0.54, 0.23, 0.11);
uniform vec3 pale : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 fin : source_color = vec3(0.94, 0.45, 0.15);
uniform vec3 rim : source_color = vec3(1.0, 0.84, 0.60);
uniform vec3 tip : source_color = vec3(1.0, 0.72, 0.40);
uniform float tail_white = 0.0;
uniform float alight = 0.0;                     // how much the lines in the stripes shine
uniform float purr = 0.0;
const vec3 GOLD = vec3(1.0, 0.56, 0.17);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return distance(p, a + ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
}

float mark(float d, float wide, float soft) {
	return 1.0 - smoothstep(wide - soft, wide + soft, d);
}
