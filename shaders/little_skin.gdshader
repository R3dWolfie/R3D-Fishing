shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap;
// A soft striped coat, worked out per pixel, so a stripe is as sharp from a pillow's distance as
// from the pier. UV is the place in two angles seen from the nose, UV2 how far from it and
// how far down the body.
#include "answer.gdshaderinc"
#include "little_bend.gdshaderinc"
#include "little_paint.gdshaderinc"
uniform float half_head = 0.13;
uniform float grown = 0.0;
uniform float breath = 0.0;
uniform vec3 eye_at[5];                      // x, y and how big, 0 for none
uniform float gape = 0.0;                    // how far the mouth is open
uniform float blush = 1.0;
uniform float fierce = 0.0;
uniform float wet = 0.0;                     // it shines when it comes out of the water
uniform float ember = 0.0;                   // a coat that shows its own colour in the deep
varying vec3 where;

void vertex() {
	float chest = (UV2.x - 2.0) / 0.9;
	chest = exp(-chest * chest);
	VERTEX.xy *= 1.0 + breath * chest;
	bend(VERTEX, NORMAL);
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// How the height of one scale runs: domed across, rising to its free edge.
vec2 slope_of(vec2 s) {
	s.x += 0.5 * mod(floor(s.y), 2.0);
	vec2 f = fract(s);
	f.x -= 0.5;
	vec2 o = vec2(f.x * 1.02, max(f.y - 0.42, 0.0) * 1.05);
	float d = length(o);
	return vec2(-f.x * 1.7, 0.42) - o / max(d, 0.001) * smoothstep(0.32, 0.52, d) * 1.5;
}

// Tilts `n` by a slope that's given along the two ways of `uv`.
vec3 tilted(vec3 n, vec3 px, vec3 py, vec2 ux, vec2 uy, vec2 slope) {
	vec3 a = cross(py, n);
	vec3 b = cross(n, px);
	vec3 t = a * ux.x + b * uy.x;
	vec3 r = a * ux.y + b * uy.y;
	float turn = dot(cross(px, py), n) < 0.0 ? 1.0 : -1.0;
	return normalize(n - turn * (t * slope.x + r * slope.y) * inversesqrt(max(max(dot(t, t), dot(r, r)), 1e-12)));
}

// Overlapping rows: light in the middle, dark where the next one begins.
float scales(vec2 s) {
	s.x += 0.5 * mod(floor(s.y), 2.0);
	vec2 f = fract(s);
	f.x -= 0.5;
	float d = length(vec2(f.x * 1.02, max(f.y - 0.42, 0.0) * 1.05));
	return smoothstep(0.54, 0.40, d) * (0.6 + 0.4 * f.y);
}

void fragment() {
	vec2 f = UV;
	float far = UV2.x;
	float down = UV2.y;
	vec2 round_ = f / max(length(f), 0.0001);
	float s = abs(f.x);
	vec2 p = vec2(s, f.y);
	float high = round_.y;
	float a = atan(round_.x, round_.y);
	float big = clamp(grown / 3.0, 0.0, 1.0);
	float fur = (cloud(vec2(a * 9.0, far * 7.0)) - 0.5) * 0.06;
	float slow = cloud(vec2(a * 1.6 + 3.0, far * 1.3)) - 0.5;
	vec3 c = mix(coat, light_, clamp(0.28 + 0.55 * slow - 0.25 * high * smoothstep(0.6, 1.4, far), 0.0, 1.0));
	float body = smoothstep(1.35, 1.75, far);

	// Stripes down the back, wide on top and thin at the sides, every other one short.
	float gap = mix(0.50, 0.46, big);
	float bend_ = (cloud(vec2(far * 1.7, round_.x * 1.8 + 7.0)) - 0.5) * 0.22 + 0.16 * (1.0 - high);
	float n = (far + bend_) / gap;
	float row = floor(n);
	float own = hash(vec2(row, 3.0));
	float off = 1.0 - abs(fract(n) - 0.5) * 2.0;
	float reach = mix(-0.40, 0.30, mod(row, 2.0)) + 0.22 * (own - 0.5);
	float wide = mix(0.12, 0.54, smoothstep(reach - 0.12, 1.0, high)) * smoothstep(reach - 0.14, reach + 0.12, high);
	float line = smoothstep(1.0 - wide - 0.09, 1.0 - wide + 0.09, off + fur) * step(0.02, wide) * body;
	float glow = smoothstep(0.90, 0.99, off) * smoothstep(reach - 0.02, reach + 0.2, high) * body;

	// The face: three stripes over the crown, two bars behind each eye.
	float crown = max(mark(s + fur * 0.5, 0.040, 0.018), mark(abs(s - 0.23 - 0.06 * (f.y - 0.6)) + fur * 0.5, 0.044, 0.018) * smoothstep(0.52, 0.62, f.y));
	crown *= smoothstep(0.44, 0.60, f.y) * (1.0 - smoothstep(1.36, 1.60, far));
	vec2 e = eye_at[0].xy;
	float er = eye_at[0].z;
	float bars = mark(seg(p, e + vec2(er * 1.35, 0.04), e + vec2(er * 1.35 + 0.42, 0.10)) + fur * 0.6, 0.046, 0.020);
	bars = max(bars, mark(seg(p, e + vec2(er * 1.15, -0.22), e + vec2(er * 1.15 + 0.40, -0.26)) + fur * 0.6, 0.040, 0.020));
	bars *= 1.0 - smoothstep(0.6, 1.6, grown) * 0.55;
	float face = max(crown, bars) * (1.0 - body);
	c = mix(c, stripe, max(line, face) * 0.88);

	// Pale from the lips down to the belly, and a soft muzzle.
	float edge = mix(-0.30, -0.44 * far, smoothstep(0.55, 1.7, far)) + fur * 0.8 + 0.05 * sin(far * 5.0) * body;
	float under = (1.0 - smoothstep(edge - 0.10, edge + 0.10, f.y)) * (1.0 - smoothstep(0.80, 0.94, down));
	float puff = length((p - vec2(0.0, -0.27)) / vec2(mix(0.50, 0.98, big), 0.20));
	under = max(under, mark(puff + fur, 0.92, 0.16));
	c = mix(c, pale, under);
	line *= 1.0 - under;
	glow *= 1.0 - under;

	// Light round the eyes, and a little dark right at their edge.
	for (int i = 0; i < 5; i++) {
		if (eye_at[i].z > 0.0) {
			float d = length((p - eye_at[i].xy) / vec2(1.0, 1.06)) - eye_at[i].z;
			c = mix(c, pale, 0.62 * mark(d + fur * 0.6, 0.085, 0.05));
			c = mix(c, stripe * 0.6, 0.55 * mark(d, 0.0, 0.020));
		}
	}

	// Cheeks, a small nose and a smile.
	c = mix(c, vec3(0.98, 0.36, 0.30), 0.42 * blush * (1.0 - fierce) * mark(length((p - vec2(e.x - 0.10, e.y - er - 0.17)) / vec2(0.17, 0.10)), 0.62, 0.42));
	float nose = length((p - vec2(0.0, 0.035)) / vec2(0.19, 0.105));
	c = mix(c, vec3(0.72, 0.24, 0.15), 0.60 * mark(nose, 0.75, 0.30));
	c = mix(c, vec3(0.20, 0.045, 0.04), 0.9 * mark(length((p - vec2(0.066 + 0.25 * (p.y - 0.045), 0.045)) / vec2(0.021, 0.031)), 0.85, 0.22));
	// Its mouth gets wider as the snout gets longer.
	float w = mix(0.37, 0.86, big);
	float smile = min(seg(p, vec2(0.0, -0.200), vec2(0.30 * w, -0.225)), min(seg(p, vec2(0.30 * w, -0.225), vec2(0.60 * w, -0.225)), min(seg(p, vec2(0.60 * w, -0.225), vec2(0.86 * w, -0.185 - 0.07 * fierce)), seg(p, vec2(0.86 * w, -0.185 - 0.07 * fierce), vec2(w, -0.120 - 0.22 * fierce)))));
	vec3 lip = vec3(0.26, 0.07, 0.06);
	c = mix(c, lip, 0.95 * mark(smile, 0.0125, 0.008));
	if (gape > 0.0) {
		vec2 size = vec2(mix(0.42, 0.62, big) * w * (0.75 + 0.25 * gape), 0.012 + mix(0.13, 0.17, big) * gape);
		vec2 q = p - vec2(0.0, -0.210 - size.y * 0.74);
		float hole = length(q / size);
		vec3 in_ = mix(vec3(0.17, 0.025, 0.035), vec3(0.86, 0.28, 0.26), mark(length((q + vec2(0.0, size.y * 0.75)) / (size * vec2(0.62, 0.62))), 0.9, 0.14));
		if (fierce > 0.0) {
			float tooth = 1.0 - abs(fract(p.x / 0.070 + 0.5) - 0.5) * 2.0;
			float rim_ = min(size.y * sqrt(max(1.0 - q.x * q.x / (size.x * size.x), 0.0)), size.y * 0.80);
			float bite = max(mark(rim_ - q.y - 0.085 * tooth * gape, 0.0, 0.006), mark(rim_ + q.y - 0.060 * tooth * gape, 0.0, 0.006));
			in_ = mix(in_, vec3(0.93, 0.86, 0.70), bite * fierce);
		}
		c = mix(c, in_, mark(hole, 0.96, 0.05));
	}
	// Dots where the whiskers grow.
	for (int i = 0; i < 3; i++) {
		c = mix(c, stripe, 0.5 * mark(distance(p, vec2(0.22 + 0.075 * float(i), -0.120 - 0.028 * float(i % 2))), 0.011, 0.006));
	}

	// A white tail tip that isn't cut off with a ruler.
	c = mix(c, pale, tail_white * smoothstep(0.66, 0.72, down + fur * 0.9 + 0.03 * sin(a * 5.0)));
	line *= 1.0 - tail_white * smoothstep(0.64, 0.70, down);

	// Scales come with size, and never on the soft face.
	float many = floor(mix(9.0, 17.0, big)) * 2.0;
	vec2 uv = vec2(a / 6.28319 * many, -far * many * 0.115);
	float sc = scales(uv);
	float scaly = mix(0.10, 0.34, big) * smoothstep(1.0, 1.7, far) * (1.0 - 0.45 * under);
	c *= 1.0 - scaly + scaly * 1.35 * sc;
	// They have a height, so the light catches them. Not where they're smaller than a pixel.
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	float seen = 1.0 - smoothstep(0.20, 0.60, max(length(ux), length(uy)));
	NORMAL = tilted(NORMAL, dFdx(VERTEX), dFdy(VERTEX), ux, uy, slope_of(uv) * scaly * 1.5 * seen);
	c *= 1.0 - 0.10 * smoothstep(0.2, -1.0, high) * body;

	// Wide awake it's darker, and what glows is red.
	c = mix(c, c * vec3(0.46, 0.38, 0.46), fierce);
	vec3 hot = mix(GOLD, vec3(1.0, 0.24, 0.07), fierce);
	float shine = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = mix(c, sqrt(max(c, vec3(0.0))), shine * 0.32);
	ROUGHNESS = mix(0.9, 0.30 + 0.25 * (1.0 - sc), wet * (1.0 - 0.6 * under));
	SPECULAR = 0.55 * wet;
	float wave = 0.72 + 0.28 * sin(drift * 1.6 - far * 1.1) + purr * 0.6 * max(sin(drift * 5.0 - far * 1.6), 0.0);
	EMISSION = c * (alight * 0.05 + ember) + hot * glow * alight * 2.3 * wave + mix(vec3(1.0, 0.85, 0.55), hot, fierce) * glow * alight * 0.5 * wave + answer_light(where, c);
}
