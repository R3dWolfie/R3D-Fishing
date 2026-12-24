// The great one, all of it, one part at a time. Head, whiskers and eyes hang on the head's
// node. Body, crest and mane are laid along a line of points in the world (GreatBody.lay), so
// one mesh takes any pose. Lengths are in units of half a head, `unit` says how many metres.
uniform int part = 0;             // 0 head, 1 body, 2 crest and tail, 3 mane, 4 whiskers, 5 eyes
uniform float unit = 10.5;
const int BONES = 44;
uniform vec4 bone_at[44];         // w is how big it is there, for one that's coming out of the deep
uniform vec4 bone_up[44];
uniform float gap = 40.0;         // metres from one to the next
uniform mat4 head = mat4(1.0);    // where the head is
uniform float fold = 0.0;         // the mane: 0 wide open, 1 lying back along the neck
uniform float now = 0.0;
uniform float lit = 0.3;          // how much the stripes shine
uniform vec2 window = vec2(-100.0, 1000.0);        // only the stripes between these two
uniform float purr = 0.0;         // slow waves of light run down the body
uniform float dim = 1.0;          // 0 is a black shape
uniform float back = 0.9;         // light through the fins
uniform float fins = 1.0;         // how much they glow themselves
uniform float lids[12];           // 0 open, 1 shut
uniform vec3 look = vec3(0.0, 0.0, -10.0);         // what the eyes are on, seen from the head
uniform float pupil = 0.17;
uniform float gleam = 0.0;        // how much brighter than the rest they shine
uniform vec3 push = vec3(0.0);    // the whiskers give way to this
#ifdef MIRROR
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
#endif
// The haze and the sky behind it, so that something this far off stands in the air and isn't cut out of paper.
uniform float haze = 0.001;
uniform vec3 haze_low = vec3(0.1, 0.2, 0.4);
uniform vec3 haze_high = vec3(0.05, 0.1, 0.2);
varying vec3 w;
varying vec3 at;

const vec4 EYES[6] = {vec4(1.205, 1.080, -3.519, 0.160), vec4(1.280, 0.980, -2.484, 0.245), vec4(2.085, 0.920, -1.352, 0.305), vec4(2.543, 0.980, -0.221, 0.240), vec4(2.791, 1.120, 0.582, 0.175), vec4(2.626, 1.320, 1.210, 0.125)};
const vec3 ORANGE = vec3(0.88, 0.27, 0.035);
const vec3 STRIPE = vec3(0.17, 0.045, 0.022);
const vec3 CREAM = vec3(0.96, 0.80, 0.58);
const vec3 GOLD = vec3(1.0, 0.56, 0.17);
const vec3 MOSS = vec3(0.20, 0.29, 0.085);
const float NECK = 2.69;          // the body starts this far behind the middle of the head

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float drift(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.3 + 5.0) * 0.28 + noise(p * 5.7 + 9.0) * 0.17;
}

// Overlapping scales: light in the middle, dark where the next one begins. y is one for each scale.
vec2 scales(vec2 s) {
	s.x += 0.5 * mod(floor(s.y), 2.0);
	vec2 f = fract(s);
	f.x -= 0.5;
	float d = length(vec2(f.x * 1.02, max(f.y - 0.42, 0.0) * 1.05));
	float own = hash(floor(s));
	return vec2(smoothstep(0.54, 0.42, d) * (0.55 + 0.45 * f.y) * (0.86 + 0.24 * own), own);
}

float mouth_line(float z) {
	return -0.70 - 0.10 * smoothstep(4.6, 3.0, z) + 0.84 * pow(smoothstep(3.6, 0.3, z), 1.6);
}

// ------------------------------------------------------------------ along the line of points

void frame_at(float s, out vec3 middle, out mat3 turn, out float big) {
	float most = gap * float(BONES - 4);
	float over = max(s - most, 0.0);
	float f = clamp(s, 0.0, most) / gap;
	int i = min(int(f), BONES - 5);
	float t = f - float(i);
	vec4 q = vec4((1.0 - t) * (1.0 - t) * (1.0 - t), 3.0 * t * t * t - 6.0 * t * t + 4.0, -3.0 * t * t * t + 3.0 * t * t + 3.0 * t + 1.0, t * t * t) / 6.0;
	vec3 d = vec3(-0.5 * (1.0 - t) * (1.0 - t), 1.5 * t * t - 2.0 * t, -1.5 * t * t + t + 0.5);
	vec4 a = bone_at[i];
	vec4 b = bone_at[i + 1];
	vec4 c = bone_at[i + 2];
	vec4 e = bone_at[i + 3];
	vec4 here = a * q.x + b * q.y + c * q.z + e * q.w;
	vec3 way = normalize(a.xyz * d.x + b.xyz * d.y + c.xyz * d.z + e.xyz * 0.5 * t * t);
	vec3 up = bone_up[i].xyz * q.x + bone_up[i + 1].xyz * q.y + bone_up[i + 2].xyz * q.z + bone_up[i + 3].xyz * q.w;
	up = normalize(up - way * dot(up, way));
	turn = mat3(cross(up, way), up, way);
	middle = here.xyz + way * over;
	big = here.w;
}

// ------------------------------------------------------------------ the mane

const float TURN_A[8] = {90.0, 66.0, 42.0, 18.0, -6.0, -31.0, -58.0, -86.0};
const float LONG_A[8] = {11.8, 13.4, 13.6, 13.2, 12.6, 11.2, 9.2, 7.4};
const float BACK_A[8] = {7.6, 8.0, 8.4, 8.8, 9.0, 8.6, 7.8, 6.8};
const float TURN_B[8] = {90.0, 63.0, 36.0, 9.0, -19.0, -46.0, -73.0, -73.0};
const float LONG_B[8] = {7.1, 7.9, 8.3, 8.1, 7.4, 6.3, 5.0, 5.0};
const float BACK_B[8] = {3.4, 3.7, 4.1, 4.4, 4.5, 4.3, 3.8, 3.8};

// One ray, from its foot on the head to its tip.
vec3 ray(int layer, int i, float t, float side, float shut) {
	float a = radians(layer == 0 ? TURN_A[i] : TURN_B[i]);
	float foot = layer == 0 ? 2.15 : 2.2;
	float root = layer == 0 ? 1.9 : 1.1;
	float out_ = (layer == 0 ? LONG_A[i] : LONG_B[i]) - foot;
	float behind = ((layer == 0 ? BACK_A[i] : BACK_B[i]) - root) * 1.12;
	float len = length(vec2(out_, behind));
	vec3 way = vec3(cos(a) * side, sin(a), 0.0);
	vec3 b = vec3(foot * way.x, foot * 0.86 * way.y + 0.35, root * 1.12);
	float stir = 0.022 * sin(now * 0.55 + float(i) * 0.9 + float(layer) * 1.7 + side);
	float open_ = atan(behind, out_);
	float lie = mix(open_, layer == 0 ? 1.40 : 1.34, shut) + stir;
	float bend = mix(open_ * 0.52, 1.16, shut) + stir * 0.4;
	vec3 tip = b + len * (cos(lie) * way + vec3(0.0, 0.0, sin(lie)));
	vec3 mid = b + len * 0.56 * (cos(bend) * way + vec3(0.0, 0.0, sin(bend)));
	return (1.0 - t) * (1.0 - t) * b + 2.0 * t * (1.0 - t) * mid + t * t * tip;
}

vec3 mane(float along, float v, int layer, float side) {
	int last = layer == 0 ? 7 : 6;
	int i = min(int(along), last - 1);
	float u = along - float(i);
	// It opens from the crown down.
	float shut = clamp(fold * 1.7 - 0.7 * (1.0 - along / float(last)), 0.0, 1.0);
	shut = shut * shut * (3.0 - 2.0 * shut);
	float peak = pow(abs(cos(3.14159 * u * 6.0)), 1.4);
	float t = v * (0.87 + 0.13 * peak) * (1.0 - 0.09 * sin(3.14159 * u));
	vec3 p = mix(ray(layer, i, t, side, shut), ray(layer, i + 1, t, side, shut), u);
	float bow = (layer == 0 ? 0.75 : 0.45) * (1.0 + 0.16 * sin(now * 0.8 + along * 1.3));
	p.z += (bow * sin(3.14159 * u) + mix(0.12, 0.26, shut) * cos(6.28318 * u * 6.0)) * pow(v, 1.2);
	// The rays stand out a little from the skin between them.
	p.z -= 0.20 * (1.0 - v * 0.7) * exp(-pow(min(u, 1.0 - u) * 34.0 / (1.0 + v * 2.0), 2.0)) * (1.0 - shut);
	return p;
}

vec3 lay_mane(vec3 p, float shut) {
	vec3 stiff = (head * vec4(p, 1.0)).xyz;
	float s = (p.z - NECK) * unit;
	if (s <= 0.0 || shut < 0.01) {
		return stiff;
	}
	vec3 middle;
	mat3 turn;
	float big;
	frame_at(s, middle, turn, big);
	return mix(stiff, middle + turn * vec3(p.xy * unit * big, 0.0), shut * smoothstep(0.0, 3.0 * unit, s));
}

// ------------------------------------------------------------------

void vertex() {
	at = VERTEX;
	if (part == 1 || part == 2) {
		vec3 middle;
		mat3 turn;
		float big;
		frame_at(VERTEX.z * unit, middle, turn, big);
		vec2 out_ = VERTEX.xy;
		if (part == 2) {
			out_.x += 0.22 * sin(now * 0.9 - UV.x * 0.7) * UV.y;
		} else {
			// It breathes: a slow swell from the head back.
			out_ *= 1.0 + 0.018 * sin(now * 0.9 - UV.x * 0.10);
		}
		VERTEX = middle + turn * vec3(out_ * unit * big, 0.0);
		NORMAL = turn * NORMAL;
	} else if (part == 3) {
		int layer = int(UV2.x + 0.5);
		float shut = smoothstep(0.0, 1.0, clamp(fold * 1.7 - 0.7 * (1.0 - VERTEX.x / 7.0), 0.0, 1.0));
		vec3 p = lay_mane(mane(VERTEX.x, VERTEX.y, layer, UV2.y), shut);
		float du = VERTEX.x + 0.02 > float(7 - layer) ? -0.02 : 0.02;
		vec3 a = lay_mane(mane(VERTEX.x + du, VERTEX.y, layer, UV2.y), shut) - p;
		vec3 b = lay_mane(mane(VERTEX.x, VERTEX.y + 0.03, layer, UV2.y), shut) - p;
		NORMAL = normalize(cross(a, b)) * sign(du) * UV2.y;
		VERTEX = p;
	} else if (part == 4) {
		// Never thinner than most of a pixel, or it breaks into dashes far off.
		float off = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
		VERTEX += NORMAL * max(0.0, 0.8 * off / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) / unit - UV2.y);
		float t = UV.x;
		float wag = UV2.x;
		VERTEX += t * t * (vec3(0.9 * sin(now * 0.47 + wag + t * 2.6), 1.1 * sin(now * 0.61 + wag * 1.7 + t * 2.1), 0.9 * cos(now * 0.39 + wag * 2.3 + t * 1.7)) + push);
	} else if (part == 5) {
		int k = int(UV2.x + 0.5);
		vec4 e = EYES[k % 6];
		if (k > 5) { e.x = -e.x; }
		float side = k > 5 ? -1.0 : 1.0;
		vec3 d = VERTEX;
		float r = e.w;
		if (UV2.y > 0.5) {
			bool upper = UV2.y < 1.5;
			float shut = lids[k];
			vec3 axis = normalize(upper ? vec3(0.24 * side, 1.0, 0.10) : vec3(-0.05 * side, -1.0, 0.0));
			vec3 a = normalize(cross(axis, vec3(0.0, 0.0, 1.0)));
			vec3 b = cross(axis, a);
			float th = VERTEX.x * radians(upper ? 70.0 + shut * 37.0 : 56.0 + shut * 40.0);
			d = axis * cos(th) + (a * cos(VERTEX.y) + b * sin(VERTEX.y)) * sin(th);
			r *= upper ? 1.13 : 1.10;
		}
		at = d;
		VERTEX = e.xyz + d * r;
		NORMAL = d;
	}
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float rest = 0.28 * unit;
	if (part == 4 && w.y < rest) {
		// A whisker lies down on the water, it doesn't dip in.
		w.y = rest - 0.23 * unit * (1.0 - exp((w.y - rest) * 0.63 / unit));
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	}
#ifdef MIRROR
	w.y = -w.y;
	w.xz += vec2(sin(w.y * 0.21 + now * 1.1), sin(w.y * 0.17 + now * 0.8)) * 0.035 * min(-w.y, 90.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
#endif
}

// How much stripe number l / 6.2 shines right now.
float stripe_light(float l) {
	float in_ = smoothstep(window.x - 3.0, window.x + 3.0, l) * smoothstep(window.y + 3.0, window.y - 3.0, l);
	return in_ * mix(1.0, 0.62 + 0.55 * sin(l * 0.13 - now * 1.25), purr);
}

vec3 stripes_of_head(vec3 q, out float g) {
	vec3 s = vec3(abs(q.x), q.yz);
	float n = noise(q.xz * 1.3 + 4.0) - 0.5;
	float line = mouth_line(q.z);
	float a = atan(s.x, q.y + 0.5);
	vec2 sc = mix(scales(vec2(a * 13.0, -q.z * 4.4)), scales(vec2(a * 6.6, -q.z * 2.15)), smoothstep(1.4, -0.4, q.z) * smoothstep(-0.9, 0.6, q.y));
	sc.x = mix(sc.x, 0.85, smoothstep(3.2, 4.6, q.z));
	vec3 c = mix(ORANGE, vec3(1.0, 0.42, 0.10), 0.35 * noise(q.xz * 2.0));
	float b = fract((q.z * 0.95 - s.x * 0.85 + n * 0.35) / 1.75 + 0.10);
	float up = smoothstep(0.7, 1.25, q.y);
	c = mix(c, STRIPE, smoothstep(0.0, 0.08, b) * smoothstep(0.46, 0.38, b) * smoothstep(0.2, -0.7, q.z) * smoothstep(-0.4, 0.5, q.y));
	g = smoothstep(0.42, 0.47, b) * smoothstep(0.58, 0.52, b) * smoothstep(0.5, -0.7, q.z) * smoothstep(-0.1, 0.7, q.y);
	// Three lines over the brow, two behind the cheek.
	float wide = 0.17 * smoothstep(3.9, 0.6, q.z);
	c = mix(c, STRIPE, smoothstep(wide, wide - 0.07, abs(s.x - 0.52 - 0.13 * (1.8 - q.z) + n * 0.12)) * up * smoothstep(3.3, 2.6, q.z) * smoothstep(-1.2, -0.5, q.z));
	c = mix(c, STRIPE, smoothstep(wide * 0.8, wide * 0.8 - 0.06, s.x) * up * smoothstep(2.5, 1.9, q.z) * smoothstep(-1.4, -0.6, q.z));
	for (int i = 0; i < 2; i++) {
		float high = 0.45 - 0.60 * float(i) - (q.z - 1.0) * 0.20;
		c = mix(c, STRIPE, smoothstep(0.14, 0.07, abs(q.y - high)) * smoothstep(0.9, 0.3, q.z) * smoothstep(-2.8, -1.6, q.z) * step(1.5, s.x));
	}
	// The pale chin comes in scale by scale.
	float chin = q.y - line - 0.46 * smoothstep(1.6, 3.8, q.z) + n * 0.10 + (sc.y - 0.5) * 0.22 * smoothstep(3.6, 2.4, q.z);
	c = mix(c, CREAM, smoothstep(0.17, -0.11, chin));
	float near = 1e3;
	for (int i = 0; i < 6; i++) {
		near = min(near, length(s - EYES[i].xyz * vec3(1.0, 1.0, EYES[i].z < 0.0 ? -1.0 / 1.38 : -1.0 / 1.12)) - EYES[i].w);
	}
	c = mix(c, mix(CREAM, ORANGE, 0.25), smoothstep(0.52, 0.12, near) * 0.62);
	c = mix(c, vec3(0.06, 0.02, 0.015), smoothstep(0.065, 0.015, near));
	// The nose.
	vec3 o = (q - vec3(0.0, 0.40, 5.20)) * vec3(1.0, 1.25, 0.8);
	c = mix(c, vec3(0.86, 0.27, 0.17), smoothstep(0.66, 0.36, length(o)) * 0.85);
	c = mix(c, vec3(0.10, 0.03, 0.025), smoothstep(0.12, 0.05, length((s - vec3(0.30, 0.34, q.z)) * vec3(1.0, 1.5, 1.0))) * step(4.9, q.z) * 0.9);
	c *= 0.50 + 0.72 * sc.x;
	c = mix(c, vec3(0.10, 0.03, 0.025), exp(-pow((q.y - line) / 0.050, 2.0)) * smoothstep(-0.7, 0.1, q.z) * 0.95);
	float moss = smoothstep(0.40, 0.72, drift(q.xz * vec2(0.9, 0.55) + 7.0) + 0.16 * (1.0 - sc.x)) * smoothstep(1.55, 2.35, q.y);
	return mix(c, MOSS * (0.65 + 0.7 * noise(q.xz * 17.0)), moss * 0.72);
}

void fragment() {
	vec3 c = ORANGE;
	float g = 0.0;                 // what shines gold
	vec3 e = vec3(0.0);
	float shine = lit;
	if (part == 0) {
		if (at.z > 5.0) {
			discard;                       // in there is the neck, and where it bends this would stick out
		}
		c = stripes_of_head(vec3(at.xy, at.z < 0.0 ? -at.z / 1.38 : -at.z / 1.12), g);
		// A little light of her own, warm, or the pale parts are grey at night.
		e = c * vec3(1.15, 0.92, 0.66) * lit * 0.18;
		shine *= fins;
		e *= fins;
	} else if (part == 1) {
		float l = UV.x;
		float v = UV.y;
		float run = (l + v * 7.5 + 0.5 * noise(vec2(l * 0.6, v * 9.0)) + 1.5 * (noise(vec2(l * 0.17, v * UV2.y * 2.6 + 3.0)) - 0.5)) / 6.2;
		float own = hash(vec2(floor(run), 3.0));
		float ph = fract(run);
		c = ORANGE * (0.82 + 0.36 * noise(vec2(l * 2.0, v * 30.0)));
		c = mix(c, STRIPE, smoothstep(0.0, 0.05, ph) * smoothstep(0.55, 0.50, ph));
		// Broad along the back, thin where it ends, and each one ends somewhere else.
		float ends = 0.46 + 0.24 * own;
		float half_ = (0.040 + 0.030 * own) * (1.0 - 0.75 * smoothstep(0.05, ends, v));
		g = smoothstep(half_ + 0.012, half_ - 0.012, abs(ph - 0.595)) * smoothstep(ends, ends - 0.10, v);
		g += 0.6 * step(0.55, own) * smoothstep(0.020, 0.008, abs(ph - 0.72 - 0.03 * v)) * smoothstep(ends - 0.16, ends - 0.26, v) * smoothstep(0.06, 0.12, v);
		shine *= stripe_light(l + v * 7.5);
		c = mix(c, GOLD, min(g, 1.0) * 0.8);
		vec2 sc = scales(vec2(v * 23.0, l * 1.05));
		// Pale underneath. One scale after the other turns, so there's no edge.
		float under = smoothstep(0.60, 0.80, v + (sc.y - 0.5) * 0.13 + 0.03 * sin(l * 0.8));
		c = mix(c, CREAM * 0.9, under);
		float plates = 0.74 + 0.28 * smoothstep(0.0, 0.25, fract(l * 0.62));
		c *= mix(0.45 + 0.80 * sc.x, plates, smoothstep(0.80, 0.90, v));
		float moss = smoothstep(0.42, 0.74, drift(vec2(l * 0.16, v * UV2.y * 5.0)) + 0.18 * (1.0 - sc.x)) * smoothstep(0.26, 0.02, v);
		c = mix(c, MOSS * (0.65 + 0.7 * noise(vec2(l * 9.0, v * 90.0))), moss * 0.68);
		e = c * shine * 0.05;
	} else if (part == 2 || part == 3) {
		float u = UV.x;
		float v = UV.y;
		float rib = smoothstep(0.80, 0.98, abs(cos(3.14159 * u)));
		float band = part == 3 || UV2.x < 1.5 ? smoothstep(0.55, 0.72, sin(v * 15.0 + UV2.x * 1.5)) : 0.0;
		c = mix(vec3(0.72, 0.15, 0.02), vec3(1.0, 0.50, 0.13), v * v);
		c = mix(c, STRIPE * 1.3, max(band * 0.72, rib * (1.0 - v * 0.55) * 0.75));
		if (part == 3) {
			// The rays: dark, thin out towards the tip.
			float off = min(fract(at.x), 1.0 - fract(at.x)) * mix(1.6, 5.4, v);
			c = mix(c, vec3(0.085, 0.032, 0.022), smoothstep(0.24, 0.13, off + v * 0.16) * smoothstep(1.0, 0.9, v));
			shine *= fins;
		} else {
			shine *= stripe_light(u * 2.2) * fins;
		}
		c = mix(c, vec3(1.0, 0.74, 0.36), smoothstep(0.93, 0.99, v) * 0.85);
		BACKLIGHT = c * back * dim;
		e = c * vec3(1.0, 0.72, 0.45) * shine * 0.42 * (0.3 + 0.7 * v) * (1.0 - band * 0.8);
		g = smoothstep(0.95, 1.0, v) * 0.35;
	} else if (part == 4) {
		c = mix(CREAM, vec3(1.0, 0.62, 0.25), UV.x);
		e = c * lit * 0.22 * fins;
		shine *= fins;
		g = smoothstep(0.955, 0.975, UV.x) * 1.3;
	} else if (UV2.y < 0.5) {
		int k = int(UV2.x + 0.5);
		vec4 eye = EYES[k % 6];
		if (k > 5) { eye.x = -eye.x; }
		// Straight out of its socket is the middle. It can't look further round than this.
		vec3 out_ = normalize(vec3(sign(eye.x) * 0.80, 0.10, -0.55));
		vec3 way = normalize(look - eye.xyz);
		way = normalize(way + out_ * 1.6 * max(0.0, 0.72 - dot(way, out_)));
		vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), way));
		vec3 d = normalize(at);
		vec2 q = vec2(dot(d, r), dot(d, cross(way, r)));
		float front = step(0.0, dot(d, way));
		float ra = length(q);
		float slit = smoothstep(0.03, -0.03, abs(q.x) - pupil * sqrt(max(0.0, 1.0 - pow(q.y / 0.74, 2.0))));
		vec3 iris = mix(vec3(1.0, 0.72, 0.14), vec3(0.95, 0.32, 0.02), smoothstep(0.1, 0.8, ra)) * (0.7 + 0.5 * noise(vec2(atan(q.y, q.x) * 9.0, ra * 3.0)));
		iris = mix(iris, vec3(0.02, 0.01, 0.01), slit);
		iris = mix(iris, vec3(0.04, 0.015, 0.01), max(smoothstep(0.80, 0.88, ra), 1.0 - front));
		c = iris * 0.6;
		e = iris * (0.35 + lit * 2.1 + gleam) + vec3(1.0) * smoothstep(0.13, 0.09, length(q - vec2(-0.26, 0.32))) * 0.8 * front;
	} else {
		c = mix(mix(CREAM, ORANGE, 0.55) * 0.72, STRIPE, smoothstep(0.90, 1.0, UV.x));
		c *= 0.75 + 0.4 * scales(vec2(UV.y * 3.0, UV.x * 5.0)).x;
		e = c * vec3(1.15, 0.92, 0.66) * lit * 0.18;
	}
	// Thin things are lit from whichever side one looks at them.
	if (part > 0 && part < 4 && dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
	vec3 glow = e + (GOLD * g * 2.3 + vec3(1.0, 0.85, 0.55) * g * 0.25) * shine;
	float far = length(VERTEX);
	vec3 way = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	float high = clamp(1.0 - pow(1.0 - clamp(asin(clamp(way.y, 0.0, 1.0)) / 1.5708, 0.0, 1.0), 5.56), 0.0, 1.0);
	float air = 1.0 - exp(-far * haze);
#ifdef MIRROR
	glow -= e * (part == 5 ? 0.0 : part == 0 ? 0.94 : 0.45);
	// Only the light of it, broken up by the ripples, and only where there's water in front.
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	vec3 seen = (INV_VIEW_MATRIX * vec4(behind.xyz / behind.w, 1.0)).xyz;
	if (w.y > 0.0 || seen.y > 0.1 && length(behind.xyz / behind.w) < far || CAMERA_POSITION_WORLD.y < 0.3) { discard; }
	float broken = smoothstep(-0.5, 0.8, sin(w.y * 0.9 + now * 1.4 + sin(w.x * 0.09 + now * 0.7) * 2.2) + 0.5 * sin(w.y * 2.3 - now * 1.1 + w.x * 0.05));
	ALBEDO = glow * (0.10 + 0.90 * broken) * (1.0 - air);
	ALPHA = 0.30 * exp(w.y * 0.017);
	FOG = vec4(0.0);
#else
	// White water round it where it comes out of the sea.
	float foam = part == 1 || part == 2 ? smoothstep(0.66, 0.05, w.y / unit + 0.5 * (noise(w.xz * 1.7 / unit + now * 0.25) - 0.5)) * smoothstep(0.25, 0.75, noise(w.xz * 3.7 / unit - now * 0.4) + 0.25) : 0.0;
	c = mix(c, vec3(0.75, 0.86, 0.92), foam * 0.8 * step(-1.0, w.y));
	ALBEDO = c * dim;
	ROUGHNESS = 1.0;
	EMISSION = glow * (1.0 - foam * 0.7);
	FOG = vec4(mix(haze_low, haze_high, high), air);
#endif
}
