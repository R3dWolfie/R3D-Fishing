// The great one, all of it, one part at a time. Head and eyes hang on the head's node. Body,
// crest, mane and whiskers are laid along lines of points in the world (GreatBody.pose), so one
// mesh takes any pose. Lengths are in units of half a head, `unit` says how many metres.
//
// All of the light is worked out here: the moon, which stands where the game's own does, the
// night sky, and her own warm light. The scales have a height, so they catch it.
uniform int part = 0;             // 0 head, 1 body, 2 crest and tail, 3 mane, 4 whiskers, 5 eyes
uniform bool plain = false;       // for slow computers: fewer things looked up for each pixel
uniform float unit = 10.5;
const int BONES = 64;
uniform vec4 bone_at[64];
uniform vec4 bone_up[64];
uniform float gap = 40.0;         // metres from one to the next
uniform mat4 head = mat4(1.0);    // where the head is
uniform float rays[32];           // the mane: eight rays on her right, eight on her left, then their tips. 0 wide open, 1 lying back
uniform vec3 hair[48];            // six whiskers of eight points each, in the world
uniform float now = 0.0;
uniform float lit = 0.3;          // how much the stripes shine
uniform float lit_from = -1000.0; // the stripes in front of this are still dark, metres behind the head
uniform float pulse = -1000.0;    // a wave of light that runs from the head to the tail, metres from the head
uniform float travel = 0.0;       // how far the head has come out of the water
uniform float lies_flat = 0.10;   // how much of the fin on her back still shows when it lies flat
uniform float eye_wet = 0.0;      // 1 when we look from under water
uniform float lids[12];           // 0 open, 1 shut
uniform vec3 look = vec3(0.0, 0.0, -10.0);         // what the eyes are on, seen from the head
uniform float pupil = 0.17;
uniform float foam_high = 11.0;   // how far up white water reaches round her where she comes out of the sea
uniform float fan = 1.0;          // how far the fin at the end of her is spread
uniform float gleam = 0.0;        // how much brighter than the rest they shine
#if defined(MIRROR) && !defined(SOLID)
global uniform mat4 sea_stir;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
#endif
// The haze and the sky behind it, so that something this far off stands in the air and isn't cut out of paper.
uniform float haze = 0.001;
uniform vec3 haze_low = vec3(0.1, 0.2, 0.4);
uniform vec3 haze_high = vec3(0.05, 0.1, 0.2);
varying vec3 w;
varying vec3 at;
varying vec3 wn;                  // which way the skin faces, in the world
varying float bent;               // how much it's squeezed there, on the inside of a bend

// That night they are what they are here; by day, or under another moon, GreatCompany says it.
uniform vec3 MOON = vec3(0.557, 0.766, -0.321);
uniform vec3 MOONLIGHT = vec3(0.58, 0.76, 1.0);
uniform vec3 NIGHT = vec3(0.055, 0.082, 0.185);
uniform vec3 BOUNCE = vec3(0.085, 0.125, 0.205);        // what comes back up at her from below
uniform float cut = -5.0;         // below that height she isn't drawn when one looks from above
uniform float level = 0.0;        // and there's the water that mirrors her
uniform vec2 hall = vec2(0.0);    // stillest round here
const vec4 EYES[6] = {vec4(1.205, 1.080, -3.519, 0.160), vec4(1.280, 0.980, -2.484, 0.245), vec4(2.085, 0.920, -1.352, 0.305), vec4(2.543, 0.980, -0.221, 0.240), vec4(2.791, 1.120, 0.582, 0.175), vec4(2.626, 1.320, 1.210, 0.125)};
const vec3 ORANGE = vec3(0.86, 0.25, 0.030);
const vec3 STRIPE = vec3(0.115, 0.032, 0.018);
const vec3 CREAM = vec3(0.86, 0.68, 0.46);
const vec3 GOLD = vec3(1.0, 0.56, 0.17);
const vec3 MOSS = vec3(0.15, 0.23, 0.065);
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

// Overlapping scales, one row over the next like tiles on a roof. `slope` is how the height of one
// runs: domed across, rising to its free edge, turned down at the very rim. Gives how light it is
// there: dark in the cracks, and where one lies in the shadow of the row above it.
float scales(vec2 s, out vec2 slope, out float own, float near_) {
	float row = floor(s.y);
	vec2 f = vec2(fract(s.x + 0.5 * mod(row, 2.0)) - 0.5, s.y - row);
	vec2 o = vec2(f.x * 1.02, max(f.y - 0.42, 0.0) * 1.05);
	float d = length(o);
	if (d > 0.525) {
		// Beside its round end the next row looks out from underneath.
		row += 1.0;
		float x = s.x + 0.5 * mod(row, 2.0);
		own = hash(vec2(floor(x), row));
		slope = vec2(-(fract(x) - 0.5) * 1.7, 0.25);
		return mix(0.18, 0.80, smoothstep(0.525, 0.72, d));
	}
	own = hash(vec2(floor(s.x + 0.5 * mod(row, 2.0)), row));
	// Close by its upper half grows out of the skin, or there'd be a straight line between two that lie side by side.
	float free_ = mix(1.0, smoothstep(0.02, 0.50, f.y), near_);
	own = mix(0.5, own, free_);
	slope = vec2(-f.x * 1.7 * free_ + (own - 0.5) * 0.55, 0.42 + (fract(own * 7.3) - 0.5) * 0.45 * free_) - o / max(d, 0.001) * smoothstep(0.32, 0.52, d) * 1.5 * free_;
	return mix(1.0, 0.55, smoothstep(0.46, 0.525, d) * free_) * mix(0.72, 1.0, smoothstep(0.0, 0.35, f.y));
}

// Close by each scale has grown in rings, like a shell, and is grained like horn: the nearer one
// comes, the finer. `px` is how much of a scale one pixel covers. Gives a slope to add, and
// `tone` how light it is there.
vec2 horn(vec2 s, float own, float px, out float tone) {
	tone = 1.0;
	if (px > 0.07) { return vec2(0.0); }
	float row = floor(s.y);
	vec2 f = vec2(fract(s.x + 0.5 * mod(row, 2.0)) - 0.5, s.y - row);
	vec2 o = vec2(f.x * 1.02, max(f.y - 0.20, 0.0) * 0.80);
	float d = length(o);
	float seen = 1.0 - smoothstep(0.02, 0.07, px);
	float rough = noise(s * vec2(5.0, 4.0) + own * 9.0);
	// Steps, each a little lower than the one before.
	float ring = d * 11.0 + 0.9 * rough;
	float step_ = fract(ring);
	float edge = smoothstep(0.80, 0.97, step_);
	tone = 1.0 + seen * (0.05 * step_ - 0.085 * edge + 0.16 * (rough - 0.5));
	vec2 slope = seen * o / max(d, 0.02) * (0.07 - 0.26 * edge);
	// So close that one could lay a paw on it they part into many finer ones that don't run quite round, or it
	// would look like wood.
	float close_ = 1.0 - smoothstep(0.004, 0.016, px);
	if (close_ > 0.0) {
		float bend = noise(s * vec2(9.0, 7.0) + own * 17.0);
		float line = fract(d * 37.0 + 3.2 * bend + 1.3 * rough);
		float hair_ = smoothstep(0.62, 0.92, line) * smoothstep(1.0, 0.95, line) * smoothstep(0.28, 0.62, noise(s * vec2(3.1, 2.3) + own * 5.0));
		tone -= close_ * 0.10 * hair_;
		slope -= close_ * o / max(d, 0.02) * 0.24 * hair_;
	}
	// Grain, in three sizes.
	for (int i = 0; i < 3; i++) {
		float size = i == 0 ? 24.0 : i == 1 ? 67.0 : 178.0;
		float here = 1.0 - smoothstep(0.18, 0.50, px * size);
		if (here > 0.0) {
			vec2 g = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86)) * s * size + own * 31.0;
			float a = noise(g);
			tone += here * 0.17 * (a - 0.5);
			slope += here * 0.62 * vec2(a - noise(g + vec2(0.7, 0.0)), a - noise(g + vec2(0.0, 0.7)));
		}
	}
	return slope;
}

// Tilts `n` by a slope that's given along the two ways of `uv`.
vec3 tilted(vec3 n, vec3 px, vec3 py, vec2 ux, vec2 uy, vec2 slope) {
	vec3 a = cross(py, n);
	vec3 b = cross(n, px);
	vec3 t = a * ux.x + b * uy.x;
	vec3 r = a * ux.y + b * uy.y;
	float big = inversesqrt(max(max(dot(t, t), dot(r, r)), 1e-12));
	float turn = dot(cross(px, py), n) < 0.0 ? 1.0 : -1.0;
	return normalize(n - turn * (t * slope.x + r * slope.y) * big);
}

float mouth_line(float z) {
	return -0.70 - 0.10 * smoothstep(4.6, 3.0, z) + 0.84 * pow(smoothstep(3.6, 0.3, z), 1.6);
}

// ------------------------------------------------------------------ along the line of points

void frame_at(float s, out vec3 middle, out mat3 turn, out vec3 curl) {
	float most = gap * float(BONES - 4);
	float over = max(s - most, 0.0);
	float f = clamp(s, 0.0, most) / gap;
	int i = min(int(f), BONES - 5);
	float t = f - float(i);
	vec4 q = vec4((1.0 - t) * (1.0 - t) * (1.0 - t), 3.0 * t * t * t - 6.0 * t * t + 4.0, -3.0 * t * t * t + 3.0 * t * t + 3.0 * t + 1.0, t * t * t) / 6.0;
	vec3 d = vec3(-0.5 * (1.0 - t) * (1.0 - t), 1.5 * t * t - 2.0 * t, -1.5 * t * t + t + 0.5);
	vec3 a = bone_at[i].xyz;
	vec3 b = bone_at[i + 1].xyz;
	vec3 c = bone_at[i + 2].xyz;
	vec3 e = bone_at[i + 3].xyz;
	vec3 way = normalize(a * d.x + b * d.y + c * d.z + e * 0.5 * t * t);
	// Towards the inside of the bend, the longer the tighter it is.
	curl = (a * (1.0 - t) + b * (3.0 * t - 2.0) + c * (1.0 - 3.0 * t) + e * t) / (gap * gap);
	vec3 up = bone_up[i].xyz * q.x + bone_up[i + 1].xyz * q.y + bone_up[i + 2].xyz * q.z + bone_up[i + 3].xyz * q.w;
	up = normalize(up - way * dot(up, way));
	turn = mat3(cross(up, way), up, way);
	middle = a * q.x + b * q.y + c * q.z + e * q.w + way * over;
}

// The same as GreatMeshes.radius(), z in units.
const float THICK[12] = {2.4, 3.7, 4.7, 5.0, 5.0, 4.9, 4.7, 4.4, 3.9, 3.2, 2.1, 0.9};

float radius_at(float z) {
	float f = pow(clamp(z * unit / 1501.5, 0.0, 1.0), 0.9) * 11.0;
	int i = min(int(f), 10);
	return mix(THICK[i], THICK[i + 1], f - float(i));
}

// ------------------------------------------------------------------ the mane

const float TURN_A[8] = {90.0, 66.0, 42.0, 18.0, -6.0, -31.0, -58.0, -86.0};
const float LONG_A[8] = {11.8, 13.4, 13.6, 13.2, 12.6, 11.2, 9.2, 7.4};
const float BACK_A[8] = {7.6, 8.0, 8.4, 8.8, 9.0, 8.6, 7.8, 6.8};
const float TURN_B[8] = {90.0, 63.0, 36.0, 9.0, -19.0, -46.0, -73.0, -73.0};
const float LONG_B[8] = {7.1, 7.9, 8.3, 8.1, 7.4, 6.3, 5.0, 5.0};
const float BACK_B[8] = {3.4, 3.7, 4.1, 4.4, 4.5, 4.3, 3.8, 3.8};

// One ray, from its foot on the head to its tip.
vec3 ray(int layer, int i, float t, float side, float shut, float tip_shut) {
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
	float lie = mix(open_, layer == 0 ? 1.40 : 1.34, tip_shut) + stir;
	float bend = mix(open_ * 0.52, 1.16, shut) + stir * 0.4;
	vec3 tip = b + len * (cos(lie) * way + vec3(0.0, 0.0, sin(lie)));
	vec3 mid = b + len * 0.56 * (cos(bend) * way + vec3(0.0, 0.0, sin(bend)));
	return (1.0 - t) * (1.0 - t) * b + 2.0 * t * (1.0 - t) * mid + t * t * tip;
}

// How far a ray lies back, and its tip. `n` is 0 to 7 from the crown down.
vec2 shut_at(float n, float side) {
	int i = clamp(int(n), 0, 6);
	float t = n - float(i);
	int o = side > 0.0 ? 0 : 8;
	return vec2(mix(rays[o + i], rays[o + i + 1], t), mix(rays[16 + o + i], rays[17 + o + i], t));
}

vec3 mane(float along, float v, int layer, float side) {
	int last = layer == 0 ? 7 : 6;
	int i = min(int(along), last - 1);
	float u = along - float(i);
	vec2 a = shut_at(float(i) * 7.0 / float(last), side);
	vec2 b = shut_at(float(i + 1) * 7.0 / float(last), side);
	float shut = clamp(mix(a.x, b.x, u), 0.0, 1.0);
	float peak = pow(abs(cos(3.14159 * u * 6.0)), 1.4);
	float t = v * (0.87 + 0.13 * peak) * (1.0 - 0.09 * sin(3.14159 * u));
	vec3 p = mix(ray(layer, i, t, side, a.x, a.y), ray(layer, i + 1, t, side, b.x, b.y), u);
	float bow = (layer == 0 ? 0.75 : 0.45) * (1.0 + 0.16 * sin(now * 0.8 + along * 1.3));
	p.z += (bow * sin(3.14159 * u) + mix(0.12, 0.26, shut) * cos(6.28318 * u * 6.0)) * pow(v, 1.2);
	// The rays stand out a little from the skin between them.
	p.z -= 0.20 * (1.0 - v * 0.7) * exp(-pow(abs(min(u, 1.0 - u) * 34.0 / (1.0 + v * 2.0)), 2.0)) * (1.0 - shut);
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
	vec3 curl;
	frame_at(s, middle, turn, curl);
	return mix(stiff, middle + turn * vec3(p.xy * unit, 0.0), shut * smoothstep(0.0, 3.0 * unit, s));
}

// ------------------------------------------------------------------

void vertex() {
	at = VERTEX;
	bent = 0.0;
	if (part == 1 || part == 2) {
		vec3 middle;
		mat3 turn;
		vec3 curl;
		frame_at(VERTEX.z * unit, middle, turn, curl);
		vec2 out_ = VERTEX.xy;
		if (part == 2) {
			out_.x += 0.22 * sin(now * 0.9 - UV.x * 0.7) * UV.y;
			if (UV2.x < 1.5) {
				out_.y *= mix(0.10, 1.0, fan);
			}
			// The fin on her back lies flat while she swims and stands up in the air.
			if (UV2.x > 1.5) {
				float r = radius_at(VERTEX.z);
				out_.y = r * 0.93 + (out_.y - r * 0.93) * mix(lies_flat, 1.0, smoothstep(-12.0, 22.0, middle.y));
			}
		} else {
			// Thicker where it bends in, thinner outside, and it breathes: a slow swell from the head back.
			bent = clamp(dot(turn * vec3(out_, 0.0), curl) * unit, -1.0, 1.0);
			out_ *= 1.0 + 0.15 * max(bent, 0.0) + 0.04 * min(bent, 0.0) + 0.022 * sin(now * 1.3 - UV.x * 0.10);
		}
		VERTEX = middle + turn * vec3(out_ * unit, 0.0);
		NORMAL = turn * NORMAL;
	} else if (part == 3) {
		int layer = int(UV2.x + 0.5);
		float shut = clamp(shut_at(VERTEX.x * 7.0 / float(7 - layer), UV2.y).x, 0.0, 1.0);
		vec3 p = lay_mane(mane(VERTEX.x, VERTEX.y, layer, UV2.y), shut);
		float du = VERTEX.x + 0.02 > float(7 - layer) ? -0.02 : 0.02;
		vec3 a = lay_mane(mane(VERTEX.x + du, VERTEX.y, layer, UV2.y), shut) - p;
		vec3 b = lay_mane(mane(VERTEX.x, VERTEX.y + 0.03, layer, UV2.y), shut) - p;
		NORMAL = normalize(cross(a, b)) * sign(du) * UV2.y;
		VERTEX = p;
	} else if (part == 4) {
		// VERTEX.x says which whisker, UV.x how far along, UV.y which way out, UV2.y how thick.
		int n = int(VERTEX.x + 0.5) * 8;
		float f = UV.x * 6.999;
		int i = int(f);
		float t = f - float(i);
		vec3 q0 = i > 0 ? hair[n + i - 1] : hair[n] * 2.0 - hair[n + 1];
		vec3 q1 = hair[n + i];
		vec3 q2 = hair[n + i + 1];
		vec3 q3 = i < 6 ? hair[n + i + 2] : hair[n + 7] * 2.0 - hair[n + 6];
		// Not through the points but close by them: that way there are no corners.
		vec3 p = (q0 * pow(1.0 - t, 3.0) + q1 * (3.0 * t * t * t - 6.0 * t * t + 4.0) + q2 * (3.0 * t + 3.0 * t * t - 3.0 * t * t * t + 1.0) + q3 * t * t * t) / 6.0;
		vec3 along = normalize(mix(q2 - q0, q3 - q1, t));
		vec3 out_ = normalize(cross(along, vec3(0.21, 0.97, 0.13)));
		out_ = out_ * cos(UV.y * 6.28318) + cross(along, out_) * sin(UV.y * 6.28318);
		// Never thinner than most of a pixel, or it breaks into dashes far off.
		float thin = max(UV2.y * unit, 0.8 * distance(p, CAMERA_POSITION_WORLD) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y));
		VERTEX = p + out_ * thin;
		NORMAL = out_;
	} else if (part == 5) {
		int k = int(UV2.x + 0.5);
		vec4 e = EYES[k % 6];
		if (k > 5) { e.x = -e.x; }
		e.w *= 1.07;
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
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
#ifdef MIRROR
	w.y = 2.0 * level - w.y;
#ifdef SOLID
	float out_ = smoothstep(70.0, 170.0, distance(w.xz, hall));
	w.xz += vec2(sin(w.y * 0.40 + now * 0.7), sin(w.y * 0.33 + now * 0.55)) * (0.016 + 0.060 * out_) * min(-w.y, 70.0);
#else
	w.xz += vec2(sin(w.y * 0.21 + now * 1.1), sin(w.y * 0.17 + now * 0.8)) * 0.035 * min(-w.y, 90.0);
#endif
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
#endif
}

// ------------------------------------------------------------------ what she looks like

// How much one stripe shines right now, so many metres behind the head.
float stripe_light(float s) {
	float off = (s - pulse) / 95.0;
	return (0.78 + 1.1 * exp(-off * off)) * smoothstep(lit_from, lit_from + 60.0, s);
}

float mark(float d, float wide, float soft) {
	return smoothstep(wide + soft, wide - soft, d);
}

// The colour of the head. q is the place on it as it was before it was stretched, `own` and
// `cover` are the scale there. g is what shines gold, `pad` where the skin is bare and smooth.
vec3 face(vec3 q, float own, float cover, out float g, out float pad) {
	vec3 s = vec3(abs(q.x), q.yz);
	float n = noise(q.xz * 1.3 + 4.0) - 0.5;
	float ragged = (own - 0.5) * 0.16;                 // edges run along the scales
	float line = mouth_line(q.z);
	vec3 c = mix(ORANGE, vec3(0.98, 0.42, 0.10), 0.35 * noise(q.xz * 2.0));
	c = mix(c, ORANGE * 0.62, 0.5 * smoothstep(0.3, 1.0, own) * smoothstep(1.4, 2.2, q.y));
	float up = smoothstep(0.7, 1.25, q.y);
	// Bars over the back of the head.
	float b = fract((q.z * 0.95 - s.x * 0.85 + n * 0.35 + ragged * 0.5) / 1.75 + 0.10);
	float dark = smoothstep(0.0, 0.05, b) * smoothstep(0.46, 0.41, b) * smoothstep(0.2, -0.7, q.z) * smoothstep(-0.4, 0.5, q.y);
	g = smoothstep(0.42, 0.47, b) * smoothstep(0.58, 0.52, b) * smoothstep(0.5, -0.7, q.z) * smoothstep(-0.1, 0.7, q.y);
	// The lines of a tabby on her forehead, running together over the nose.
	float wide = 0.17 * smoothstep(3.9, 0.6, q.z);
	dark = max(dark, mark(abs(s.x - 0.52 - 0.13 * (1.8 - q.z) + n * 0.12 + ragged * 0.4), wide - 0.03, 0.03) * up * smoothstep(3.3, 2.6, q.z) * smoothstep(-1.2, -0.5, q.z));
	dark = max(dark, mark(s.x + ragged * 0.4, wide * 0.8 - 0.03, 0.03) * up * smoothstep(2.5, 1.9, q.z) * smoothstep(-1.4, -0.6, q.z));
	// Bars across the bridge of the nose, shorter and shorter.
	float r = (q.z - 2.35 + s.x * 0.55 + n * 0.1) / 0.62;
	float bar = abs(fract(r) - 0.5) * 2.0;
	dark = max(dark, mark(bar + ragged, 0.36, 0.08) * smoothstep(2.4, 2.6, q.z) * smoothstep(4.55, 4.3, q.z) * mark(s.x, 0.72 - 0.10 * floor(r), 0.07) * smoothstep(0.25, 0.55, q.y));
	// From the row of eyes down over the cheek, thin where they end.
	for (int i = 0; i < 4; i++) {
		float z0 = 1.75 - 0.88 * float(i);
		float down = clamp((0.86 - q.y) / 1.25, 0.0, 1.0);
		float off = abs(q.z - z0 + down * (0.75 + 0.12 * float(i)) + n * 0.16);
		dark = max(dark, mark(off + ragged * 0.4, 0.150 * (1.0 - down), 0.035) * step(q.y, 0.92) * smoothstep(1.0, 0.86, down) * step(0.9, s.x));
	}
	c = mix(c, STRIPE, dark);
	// The pale muzzle and chin: an edge along the scales, no fog.
	float chin = q.y - line - 0.50 * smoothstep(1.6, 3.8, q.z) + 0.10 * sin(q.z * 3.1) * smoothstep(3.6, 2.6, q.z) + ragged * 1.5;
	float pale = smoothstep(0.045, -0.045, chin);
	c = mix(c, CREAM * (0.86 + 0.20 * own), pale);
	c = mix(c, vec3(0.74, 0.30, 0.10), 0.55 * smoothstep(0.20, 0.03, abs(chin)) * (1.0 - pale));
	// Freckles where the whiskers grow.
	for (int i = 0; i < 9; i++) {
		vec2 p = vec2(4.45 - 0.33 * float(i % 3) - 0.10 * float(i / 3), -0.10 - 0.20 * float(i / 3) - 0.04 * float(i % 3));
		c = mix(c, STRIPE * 1.4, mark(length((s.zy - p) * vec2(1.0, 1.15)), 0.052, 0.018) * step(0.45, s.x) * 0.85);
	}
	// A light ring round each eye, dark right at its edge.
	float near = 1e3;
	for (int i = 0; i < 6; i++) {
		near = min(near, length(s - EYES[i].xyz * vec3(1.0, 1.0, EYES[i].z < 0.0 ? -1.0 / 1.38 : -1.0 / 1.12)) - EYES[i].w);
	}
	c = mix(c, mix(CREAM, ORANGE, 0.42), smoothstep(0.30, 0.12, near + ragged * 0.5) * 0.65);
	c = mix(c, vec3(0.035, 0.012, 0.010), smoothstep(0.050, 0.005, near));
	// The nose: bare skin, a little lighter on top.
	vec3 o = (q - vec3(0.0, 0.38, 5.12)) * vec3(0.92, 1.25, 0.95);
	pad = mark(length(o), 0.60, 0.05);
	c = mix(c, mix(vec3(0.50, 0.12, 0.085), vec3(0.78, 0.27, 0.18), smoothstep(0.25, 0.75, q.y)), pad);
	c = mix(c, vec3(0.030, 0.010, 0.010), smoothstep(0.15, 0.07, length((s - vec3(0.31, 0.33, q.z)) * vec3(1.0, 1.35, 1.0))) * step(4.95, q.z));
	// Green has settled on the old scales of the crown, in the cracks first.
	float moss = smoothstep(0.46, 0.74, drift(q.xz * vec2(0.9, 0.55) + 7.0) + 0.20 * (1.0 - cover)) * smoothstep(1.65, 2.4, q.y);
	return mix(c, MOSS * (0.65 + 0.7 * noise(q.xz * 17.0)), moss * 0.62);
}

void fragment() {
	float far = length(VERTEX);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);      // from us to there
	vec3 n = normalize(wn);
	vec3 px = dFdx(w);
	vec3 py = dFdy(w);
	vec3 c = ORANGE;
	float g = 0.0;                 // what shines gold
	float shine = lit;
	float sky = 1.0;               // how much of the sky it sees
	float moon = 1.0;              // whether the moon gets there
	float gloss = 0.6;
	float warm = 0.0;              // her own light on her skin
	float through = 0.0;           // moonlight that comes through from behind
	vec3 e = vec3(0.0);
	// How wet: it comes out streaming, and is dry a good while later.
	float out_ = travel - at.z * unit - (part == 1 || part == 2 ? 28.2 : 0.0);
	float wet = 0.35 + 0.65 * exp(-max(out_, 0.0) / 330.0);
	float streams = exp(-max(out_, 0.0) / 150.0) * step(0.0, out_);
#ifndef MIRROR
	// From above one sees her under water only as GreatSplash's band shows her.
	if (eye_wet < 0.5 && w.y < cut && part < 5) { discard; }
#endif
	if (part == 0) {
		if (at.z > 5.0) {
			discard;                       // in there is the neck, and where it bends this would stick out
		}
		vec3 q = vec3(at.xy, at.z < 0.0 ? -at.z / 1.38 : -at.z / 1.12);
		sky = UV.x;
		float a = atan(abs(q.x), q.y + 0.5);
		// Fine on the snout, right up to the nose, bigger ones further back, plates on the crown.
		vec2 mid = vec2(a * 13.0, -q.z * 4.4);
		vec2 mx = dFdx(mid);
		vec2 my = dFdy(mid);
		float crown = smoothstep(1.4, -0.4, q.z) * smoothstep(-0.9, 0.6, q.y);
		float snout = smoothstep(1.7, 2.7, q.z);
		vec2 size = crown > 0.5 ? vec2(0.505) : snout > 0.5 ? vec2(0.80, 1.75) : vec2(0.92, 1.0);
		vec2 slope;
		float own;
		float cover = scales(mid * size, slope, own, 1.0 - smoothstep(0.012, 0.045, max(length(mx * size), length(my * size))));
		float seen = 1.0 - smoothstep(0.25, 0.75, max(length(mx * size), length(my * size)));
		float pad;
		own = mix(0.5, own, seen);
		c = face(q, own, cover, g, pad);
		// Where two sizes meet they thin out.
		float meet = min(abs(crown - 0.5), abs(snout - 0.5)) * 2.0;
		seen *= (1.0 - pad) * smoothstep(0.0, 0.30, meet);
		if (pad > 0.0) {
			// The nose is grained like leather.
			vec2 k = vec2(abs(q.x), q.y) * 14.0;       // both halves the same, or there'd be a seam down the middle
			slope = pad * 1.2 * vec2(noise(k + vec2(0.4, 0.0)) - noise(k - vec2(0.4, 0.0)), noise(k + vec2(0.0, 0.4)) - noise(k - vec2(0.0, 0.4)));
			seen = 1.0 - smoothstep(0.10, 0.30, max(length(mx), length(my)));
			// Little bumps and creases when it's right before us.
			float near_ = 1.0 - smoothstep(0.012, 0.045, max(length(mx), length(my)));
			if (near_ > 0.0) {
				vec2 b = k * 3.4 + noise(k * 0.64) * 5.0;
				slope += pad * near_ * 0.85 * vec2(noise(b + vec2(0.5, 0.0)) - noise(b - vec2(0.5, 0.0)), noise(b + vec2(0.0, 0.5)) - noise(b - vec2(0.0, 0.5)));
			}
			slope.x *= smoothstep(0.0, 0.16, abs(q.x));
		}
		float tone;
		vec2 fine = horn(mid * size, own, plain || pad > 0.5 ? 1.0 : max(length(mx * size), length(my * size)), tone);
		fine *= smoothstep(0.0, 0.30, meet);
		tone = mix(1.0, tone, smoothstep(0.0, 0.30, meet));
		n = tilted(n, px, py, mx * size, my * size, slope * 0.75 * seen + fine);
		c *= mix(1.0, (0.40 + 0.60 * cover) * (0.80 + 0.40 * own), seen * (1.0 - pad)) * tone;
		gloss = mix(0.45 + 0.75 * own, 1.3, pad);
		float line = mouth_line(q.z);
		float lips = exp(-pow(abs((q.y - line) / 0.060), 2.0)) * smoothstep(-0.7, 0.1, q.z);
		c *= 1.0 - 0.93 * lips;
		sky *= 1.0 - 0.8 * lips;
		// The mane keeps the moon off the back of her head.
		sky *= mix(1.0, 0.45, smoothstep(1.6, 4.6, at.z) * smoothstep(-1.0, 0.6, q.y));
		// Each open eye lights the scales round it.
		for (int i = 0; i < 6; i++) {
			vec4 ey = EYES[i];
			float open_ = 1.0 - lids[at.x < 0.0 ? i + 6 : i];
			warm += open_ * exp(-max(distance(vec3(abs(at.x), at.yz), ey.xyz) - ey.w, 0.0) * 3.2) * (0.35 + 0.9 * gleam) * ey.w * 4.0;
		}
		warm += lit * 0.5 * g + min(lit, 1.0) * mix(0.040, 0.135, smoothstep(0.5, -0.6, q.y));
	} else if (part == 1) {
		float l = UV.x;
		float v = UV.y;
		float s = at.z * unit;
		vec2 uv = vec2(v * 29.0, l * 1.36);
		vec2 ux = dFdx(uv);
		vec2 uy = dFdy(uv);
		vec2 slope;
		float own;
		float cover = scales(uv, slope, own, 1.0 - smoothstep(0.012, 0.045, max(length(ux), length(uy))));
		float seen = 1.0 - smoothstep(0.25, 0.75, max(length(ux), length(uy)));
		own = mix(0.5, own, seen);
		float ragged = (own - 0.5) * 0.10;
		float run = (l + v * 7.5 + 0.5 * noise(vec2(l * 0.6, v * 9.0)) + 1.5 * (noise(vec2(l * 0.17, v * UV2.y * 2.6 + 3.0)) - 0.5)) / 6.2;
		float each = hash(vec2(floor(run), 3.0));
		float ph = fract(run);
		c = ORANGE * (0.80 + 0.40 * noise(vec2(l * 2.0, v * 30.0)));
		float dark = smoothstep(0.0, 0.04, ph + ragged) * smoothstep(0.55, 0.51, ph + ragged);
		// Broad along the back, thin where it ends, and each one ends somewhere else.
		float ends = 0.52 + 0.26 * each;
		float half_ = (0.040 + 0.030 * each) * (1.0 - 0.75 * smoothstep(0.05, ends, v));
		g = smoothstep(half_ + 0.012, half_ - 0.012, abs(ph - 0.595)) * smoothstep(ends, ends - 0.10, v);
		g += 0.6 * step(0.55, each) * smoothstep(0.020, 0.008, abs(ph - 0.72 - 0.03 * v)) * smoothstep(ends - 0.16, ends - 0.26, v) * smoothstep(0.06, 0.12, v);
		shine *= stripe_light(s);
		// Pale underneath, with the ends of the dark stripes reaching in. One scale after the other turns.
		float under = smoothstep(0.022, -0.022, 0.75 - v + (own - 0.5) * 0.13 + 0.03 * sin(l * 0.8));
		c = mix(c, STRIPE, dark * (1.0 - smoothstep(0.62, 0.90, v + ragged)));
		c = mix(c, CREAM * mix(0.95, 0.62, dark * smoothstep(0.95, 0.72, v)), under);
		c = mix(c, GOLD, min(g, 1.0) * 0.8);
		// Broad bands across the belly, each one overlapping the next.
		float curve = pow((1.0 - v) / 0.20, 2.0);
		float bands = uv.y * 0.62 - 0.55 * curve + 0.16 * noise(vec2(l * 0.7, v * 11.0 * UV2.y));
		float f = fract(bands);
		float strip = hash(vec2(floor(bands), 5.0));
		float belly = smoothstep(0.80, 0.86, v + ragged);
		cover = mix(cover, mix(0.62, 1.0, smoothstep(0.0, 0.35, f)) * mix(1.0, 0.50, smoothstep(0.90, 1.0, f)), belly);
		own = mix(own, 0.42 + 0.36 * strip, belly);
		c = mix(c, vec3(0.93, 0.78, 0.57) * (0.90 + 0.14 * noise(vec2(l * 3.1, v * 40.0))), belly * 0.85);
		// Each a little rounded, and it curls round towards the sides.
		vec2 round_ = vec2(4.2 * (1.0 - v), 1.0) * (0.55 - 1.05 * f - 0.9 * smoothstep(0.86, 1.0, f));
		slope = mix(slope * 0.85, round_, belly);
		// Wrinkles where it's squeezed together.
		slope.y += 0.9 * max(bent, 0.0) * sin(l * 8.5 + 2.0 * noise(vec2(l, v * 8.0)));
		c *= mix(1.0, (0.34 + 0.66 * cover) * (0.78 + 0.44 * own), seen);
		float moss = smoothstep(0.46, 0.76, drift(vec2(l * 0.16, v * UV2.y * 5.0)) + 0.20 * (1.0 - cover)) * smoothstep(0.24, 0.02, v);
		c = mix(c, MOSS * (0.65 + 0.7 * noise(vec2(l * 9.0, v * 90.0))), moss * 0.55);
		gloss = mix(0.40 + 0.85 * own, 1.25, belly);
		// Water that still runs down her, from the back to the belly.
		if (!plain && streams > 0.03) {
			float sway = 1.6 * noise(vec2(out_ * 0.05, v * 6.0));
			float st = noise(vec2(out_ * 0.31 + sway, v * 3.2 - now * 1.5)) * 0.55 + 0.45 * noise(vec2(out_ * 0.83 + sway * 1.7, v * 6.5 - now * 2.6));
			float run_ = smoothstep(0.54, 0.68, st + 0.20 * streams - 0.08) * streams;
			c = mix(c, vec3(0.50, 0.66, 0.78), run_ * 0.62);
			gloss += run_ * 1.6;
			slope *= 1.0 - 0.6 * run_;
		}
		float tone;
		vec2 fine = horn(mix(uv, vec2(uv.x * 0.45, bands), belly), own, plain ? 1.0 : max(length(ux), length(uy)), tone);
		c *= tone;
		n = tilted(n, px, py, ux, uy, slope * 0.62 * seen + fine * 0.8);
		// Under the mane it's dark, and mane and head throw their shadow on the neck.
		sky = mix(mix(0.16, 0.70, smoothstep(0.45, 0.85, v)), 1.0, smoothstep(1.0, 9.0, at.z)) * (1.0 - 0.25 * max(bent, 0.0));
		moon = smoothstep(7.0, 15.0, at.z + 2.4 * sin(v * 21.0));
		// The gold lights up the scales next to it.
		warm = lit * stripe_light(s) * 0.55 * exp(-abs(ph - 0.595) * 15.0) * smoothstep(ends + 0.10, ends - 0.16, v);
		// And spread over her belly like the light of a fire in a room.
		warm += min(lit, 1.0) * 0.195 * (0.75 + 0.25 * stripe_light(s)) * mix(0.55, 1.0, smoothstep(0.45, 0.85, v));
	} else if (part == 2 || part == 3) {
		float u = UV.x;
		float v = UV.y;
		if (dot(n, eye) > 0.0) { n = -n; }                     // thin, and seen from whichever side one looks
		float rib = smoothstep(0.80, 0.98, abs(cos(3.14159 * u)));
		float band = part == 3 || UV2.x < 1.5 ? smoothstep(0.58, 0.70, sin(v * 15.0 + UV2.x * 1.5)) : 0.0;
		c = mix(vec3(0.46, 0.070, 0.010), vec3(0.84, 0.32, 0.060), v * v) * (0.82 + 0.30 * noise(vec2(u * 3.0, v * 7.0)));
		c = mix(c, STRIPE * 1.2, max(band * 0.80, rib * (1.0 - v * 0.55) * 0.70));
		// Little folds from the root to the edge, that catch the light.
		vec2 uv = vec2(u, v);
		n = tilted(n, px, py, dFdx(uv), dFdy(uv), vec2(0.55 * sin(6.28318 * u) * (1.0 - smoothstep(0.15, 0.5, fwidth(u))), 0.0));
		float ray_ = 0.0;
		if (part == 3) {
			// The rays: dark, thin out towards the tip.
			float off = min(fract(at.x), 1.0 - fract(at.x)) * mix(1.6, 5.4, v);
			ray_ = smoothstep(0.24, 0.13, off + v * 0.16) * smoothstep(1.0, 0.9, v);
			c = mix(c, vec3(0.055, 0.020, 0.016), ray_);
			// Dark at the root, and the short row in front throws its shadow on the long one behind.
			sky = mix(0.22, 1.0, smoothstep(0.02, 0.45, v));
			moon = smoothstep(0.05, 0.30, v);
			if (UV2.x < 0.5) {
				float edge = 0.545 + 0.035 * pow(abs(cos(3.14159 * u)), 1.4);
				float shadow = smoothstep(edge + 0.13, edge + 0.01, v);
				moon *= 1.0 - 0.75 * shadow;
				sky *= 1.0 - 0.45 * shadow;
			}
			shine *= 0.8;
			warm = lit * (0.42 * exp(-v * 4.5) + 0.12);
		} else {
			shine *= stripe_light(at.z * unit);
			sky = mix(0.35, 1.0, smoothstep(0.0, 0.5, v));
			warm = lit * 0.30 * exp(-v * 3.0);
		}
		c = mix(c, vec3(0.92, 0.60, 0.25), smoothstep(0.945, 0.985, v) * 0.85);
		// The moon behind it shines through the skin, not through the rays.
		through = clamp(dot(eye, MOON) * 0.75 + 0.35, 0.0, 1.0) * clamp(dot(n, -MOON) + 0.25, 0.0, 1.0) * (1.0 - 0.9 * ray_) * (1.0 - 0.65 * band) * moon;
		g = smoothstep(0.955, 1.0, v) * 0.42;
		gloss = 0.16 + 0.34 * rib;
	} else if (part == 4) {
		c = mix(CREAM, vec3(1.0, 0.62, 0.25), UV.x);
		warm = lit * 0.25;
		g = smoothstep(0.972, 0.988, UV.x) * 1.3;
		gloss = 0.9;
	} else if (UV2.y < 0.5) {
		int k = int(UV2.x + 0.5);
		vec4 ey = EYES[k % 6];
		if (k > 5) { ey.x = -ey.x; }
		// Straight out of its socket is the middle. It can't look further round than this.
		vec3 middle = normalize(vec3(sign(ey.x) * 0.80, 0.10, -0.55));
		vec3 way = normalize(look - ey.xyz);
		way = normalize(way + middle * 1.6 * max(0.0, 0.72 - dot(way, middle)));
		vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), way));
		vec3 u = cross(way, r);
		vec3 d = normalize(at);
		// What lies behind the clear front of it: we look in at a slant, so it shifts.
		vec3 in_ = normalize((inverse(MODEL_MATRIX) * vec4(eye, 0.0)).xyz);
		vec3 deep = d + in_ * 0.30;
		vec2 q = vec2(dot(deep, r), dot(deep, u));
		float front = smoothstep(-0.05, 0.10, dot(d, way));
		float ra = length(q);
		float narrow = pupil * (0.85 + 0.15 * sin(now * 0.7 + float(k)));
		float slit = smoothstep(0.035, -0.035, abs(q.x) - narrow * sqrt(max(0.0, 1.0 - pow(q.y / 0.74, 2.0))));
		float fibre = noise(vec2(atan(q.y, q.x) * 11.0, ra * 2.6)) * 0.6 + noise(vec2(atan(q.y, q.x) * 27.0, ra * 5.0)) * 0.4;
		vec3 iris = mix(vec3(1.0, 0.60, 0.10), vec3(0.62, 0.15, 0.008), smoothstep(0.22, 0.72, ra)) * (0.55 + 0.80 * fibre);
		iris += vec3(1.0, 0.66, 0.20) * 0.65 * exp(-pow(abs((ra - 0.36) / 0.085), 2.0));                 // the bright ring
		iris *= mix(1.0, 0.28, smoothstep(0.10, 0.75, dot(d, vec3(0.0, 1.0, 0.0))));                // under the upper lid
		iris = mix(iris, vec3(0.010, 0.004, 0.006), slit);
		iris = mix(iris, vec3(0.030, 0.012, 0.010), max(smoothstep(0.66, 0.80, ra), 1.0 - front));
		c = iris * 0.75;
		e = iris * (0.16 + lit * 0.34 + gleam * 0.35);
		gloss = 4.5;
		wet = 1.0;
	} else {
		vec2 slope;
		float own;
		float cover = scales(vec2(UV.y * 2.2, UV.x * 3.4), slope, own, 0.0);
		// Skin, creased where it folds, and dark along its edge.
		c = mix(mix(CREAM, ORANGE, 0.72) * 0.80, STRIPE, smoothstep(0.80, 0.97, UV.x));
		c *= (0.80 + 0.20 * cover) * (0.80 + 0.20 * sin(UV.x * 21.0)) * (0.55 + 0.45 * smoothstep(0.0, 0.5, UV.x));
		warm = 0.18 * (1.0 - lids[int(UV2.x + 0.5)]) * (0.4 + gleam);
		gloss = 0.8;
	}
	// The night on it: sky from above, the sea from below, the moon from one side.
	vec3 smooth_ = normalize(wn);
	float faces = dot(n, MOON);
	float light = clamp(faces * 0.94 + 0.06, 0.0, 1.0) * moon;
	vec3 shade = c * NIGHT * (0.55 + 0.45 * n.y) * sky * 1.35;
	// The white water below throws some of the moon back up at her.
	shade += c * BOUNCE * clamp(-n.y, 0.0, 1.0) * mix(0.4, 1.0, sky) * exp(-max(w.y, 0.0) * 0.006);
	shade += c * MOONLIGHT * light * light * mix(0.45, 1.0, sky) * 0.62;
	shade += c * vec3(1.0, 0.60, 0.26) * through * 0.85;
	shade += c * vec3(1.0, 0.66, 0.34) * warm * 1.25;
	if (part != 4) {
		if (eye_wet > 0.5 && part != 5) {
			wet *= 0.12;                    // under water nothing is wet
			gloss *= 0.4;
		}
		vec3 half_ = normalize(MOON - eye);
		float hit = max(dot(n, half_), 0.0);
		float lies = smoothstep(-0.05, 0.20, faces) * moon;
		shade += MOONLIGHT * lies * gloss * (pow(hit, mix(26.0, 130.0, wet)) * mix(0.08, 0.90, wet) + pow(hit, 10.0) * 0.032);
		float slant = 1.0 - clamp(-dot(n, eye), 0.0, 1.0);
		shade += NIGHT * pow(slant, 5.0) * wet * 0.7 * sky;                        // the sky in the wet
		// The cool edge that makes her stand out from the night.
		float edge = pow(1.0 - clamp(abs(dot(smooth_, eye)), 0.0, 1.0), part == 1 || part == 0 ? 3.6 : 6.0);
		// Strongest where the moon stands behind her.
		float behind_ = clamp(0.55 + 0.75 * dot(eye, MOON), 0.12, 1.0);
		shade += MOONLIGHT * edge * smoothstep(-0.30, 0.65, dot(smooth_, MOON)) * mix(0.35, 0.80, sky) * (part == 5 ? 0.0 : 1.0) * behind_;
	}
	vec3 glow = e + (GOLD * g * 1.9 + vec3(1.0, 0.85, 0.55) * g * 0.22) * shine;
	float high = clamp(1.0 - pow(1.0 - clamp(asin(clamp(eye.y, 0.0, 1.0)) / 1.5708, 0.0, 1.0), 5.56), 0.0, 1.0);
	float air = 1.0 - exp(-far * haze);
#ifdef SOLID
	if (w.y > level) { discard; }
	ALBEDO = shade + glow;
	FOG = vec4(mix(haze_low, haze_high, high), air * 0.86);
#elif defined(MIRROR)
	// Only the light of it, broken up by the ripples, and only where there's water in front.
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	vec3 seen_ = (INV_VIEW_MATRIX * vec4(behind.xyz / behind.w, 1.0)).xyz;
	if (w.y > 0.0 || seen_.y > 0.1 && length(behind.xyz / behind.w) < far || CAMERA_POSITION_WORLD.y < 0.3) { discard; }
	float broken = smoothstep(-0.2, 1.0, sin(w.y * 0.9 + now * 1.4 + sin(w.x * 0.09 + now * 0.7) * 2.2) + 0.7 * sin(w.y * 2.3 - now * 1.9 + w.x * 0.17) * sin(w.x * 0.31 + now * 0.9));
	// It thins out towards the sides, so there's no outline, and there's none on white water.
	float soft = smoothstep(0.05, 0.75, abs(dot(normalize(wn), eye)));
	float foamy = 0.0;
	for (int i = 2; i < 4; i++) {
		vec4 well = sea_stir[i];
		foamy = max(foamy, min(well.z, 1.0) * (1.0 - smoothstep(1.3, 3.6, distance(seen_.xz, well.xy) / max(well.w, 1.0))));
	}
	ALBEDO = (glow * 0.55 + shade * 0.35) * (0.05 + 0.95 * broken) * (1.0 - air);
	ALPHA = 0.26 * exp(w.y * 0.022) * soft * (1.0 - foamy);
	FOG = vec4(0.0);
#else
	// White water round it where it comes out of the sea.
	float foam = 0.0;
	if (part < 3 && w.y < foam_high) {
		float up_ = w.y / foam_high;
		float strings = 0.6 * noise(vec2((w.x - w.z) * 0.75, w.y * 0.16 + now * 3.0)) + 0.4 * noise(vec2((w.x - w.z) * 2.1, w.y * 0.33 + now * 5.0));
		// Right before one's eyes it's many thin runs and drops, not one white patch.
		float close_ = smoothstep(46.0, 14.0, far);
		if (close_ > 0.0) {
			float thin = noise(vec2((w.x - w.z) * 6.3, w.y * 0.75 + now * 6.5)) * 0.6 + noise(vec2((w.x + w.z) * 14.0, w.y * 1.9 + now * 9.0)) * 0.4;
			strings = mix(strings, strings * 0.45 + thin * 0.62 - 0.10, close_);
		}
		foam = smoothstep(0.30 + 0.62 * up_, 0.62 + 0.62 * up_, strings + 0.22) * (1.0 - up_);
	}
	shade = mix(shade, vec3(0.34, 0.45, 0.62) * (0.35 + 0.9 * light + 0.35 * noise(w.xz * 0.6 + now)), foam * 0.8);
	ALBEDO = shade + glow * (1.0 - foam * 0.7);
	// Far coils sink into the haze, but never so far that one could look through her.
	FOG = vec4(mix(haze_low, haze_high, high), air * 0.86);
#endif
}
