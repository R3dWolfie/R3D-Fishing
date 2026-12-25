shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Boards, shingles, posts and walls. The pattern is laid out in metres of the world, so boards run
// on from one floor to the next. CUSTOM0.w says what a face is: see DeckSkin.
#include "answer.gdshaderinc"
#include "season.gdshaderinc"

uniform float wet = 0.0;                                                   // rain, on what stands under the sky
instance uniform vec4 paint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform vec4 paint_trim : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform bool snow_cap = false;
// x: which sides are open (1 2 4 8) and which corners (16 32 64 128). y: sides people walk in from.
// z: 1 when something is over it, 2 when there's water under it.
instance uniform vec4 deck_rim = vec4(0.0);

const float BOARD = 0.375;
const float LONG = 2.7;
const float BORDER = 0.17;

varying flat float skin;
varying vec3 at;
varying vec2 cell;

float hash1(float n) {
	return fract(sin(n * 91.345 + 3.17) * 4571.137);
}

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	skin = floor(CUSTOM0.w + 0.5);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cell = at.xz - MODEL_MATRIX[3].xz;
}

// How light a board is, with its seams, ends and nails. x runs along the boards.
// `line` comes back as how dark a gap is here, `edge` as the light on a rounded edge.
float board(vec2 p, float aa, out float line, out float edge, out vec2 id) {
	float v = p.y / BOARD;
	float row = floor(v);
	float low = row + (hash1(row) - 0.5) * 0.2;
	float high = row + 1.0 + (hash1(row + 1.0) - 0.5) * 0.2;
	if (v < low) {
		row -= 1.0;
		high = low;
		low = row + (hash1(row) - 0.5) * 0.2;
	} else if (v > high) {
		row += 1.0;
		low = high;
		high = row + 1.0 + (hash1(row + 1.0) - 0.5) * 0.2;
	}
	float across = min(v - low, high - v) * BOARD;
	float u = (p.x + hash1(row * 1.7 + 0.4) * LONG) / LONG;
	float n = floor(u);
	float from = n + (hash2(vec2(n, row)) - 0.5) * 0.3;
	float to = n + 1.0 + (hash2(vec2(n + 1.0, row)) - 0.5) * 0.3;
	if (u < from) {
		n -= 1.0;
		to = from;
		from = n + (hash2(vec2(n, row)) - 0.5) * 0.3;
	} else if (u > to) {
		n += 1.0;
		from = to;
		to = n + 1.0 + (hash2(vec2(n + 1.0, row)) - 0.5) * 0.3;
	}
	float ends = min(u - from, to - u) * LONG;
	id = vec2(n * 3.0 + 1.0, row);
	float gap = min(across, ends);
	float calm = 1.0 - smoothstep(0.03, 0.12, aa);
	line = (1.0 - smoothstep(0.007, 0.012 + aa * 1.1, gap)) * mix(0.35, 1.0, calm);
	edge = (smoothstep(0.012, 0.02 + aa, gap) - smoothstep(0.025, 0.05 + aa, gap)) * calm;
	// Two nails at each end.
	float mid = ((v - low) / (high - low) - 0.5) * BOARD;
	float nail = length(vec2(ends - 0.085, abs(mid) - 0.085));
	line = max(line, (1.0 - smoothstep(0.013, 0.017 + aa, nail)) * 0.62 * (1.0 - smoothstep(0.012, 0.035, aa)));
	float tone = hash2(id + 7.0);
	// Grain runs along the board, with a knot in some of them.
	float fine = 1.0 - smoothstep(0.008, 0.03, aa);
	float grain = soft_noise(vec2(p.x * 1.6 + tone * 31.0, p.y * 34.0)) - 0.5;
	vec2 knot = vec2(mix(from, to, 0.3 + 0.4 * hash2(id + 3.0)) * LONG - u * LONG, mid - 0.04) * vec2(0.55, 1.0);
	float ring = length(knot);
	grain += step(0.62, hash2(id + 5.0)) * (0.5 * (1.0 - smoothstep(0.012, 0.045, ring)) * -1.0);
	return tone + grain * 0.24 * fine;
}

vec3 wood_tone(float t) {
	vec3 a = vec3(0.452, 0.246, 0.117);
	vec3 b = vec3(0.565, 0.337, 0.171);
	vec3 c = vec3(0.694, 0.456, 0.241);
	return t < 0.5 ? mix(a, b, clamp(t * 2.0, 0.0, 1.0)) : mix(b, c, clamp(t * 2.0 - 1.0, 0.0, 1.0));
}

// How far this spot is from where the deck ends, and which way that edge runs.
float rim_distance(int sides, out float along) {
	float d = 9.0;
	along = 0.0;
	if ((sides & 1) != 0 && 1.5 - cell.x < d) { d = 1.5 - cell.x; along = at.z; }
	if ((sides & 2) != 0 && 1.5 - cell.y < d) { d = 1.5 - cell.y; along = at.x; }
	if ((sides & 4) != 0 && 1.5 + cell.x < d) { d = 1.5 + cell.x; along = at.z + 40.0; }
	if ((sides & 8) != 0 && 1.5 + cell.y < d) { d = 1.5 + cell.y; along = at.x + 40.0; }
	vec2 near[4] = { vec2(1.5, 1.5), vec2(-1.5, 1.5), vec2(-1.5, -1.5), vec2(1.5, -1.5) };
	for (int i = 0; i < 4; i++) {
		if ((sides & (16 << i)) != 0) {
			vec2 q = abs(cell - near[i]);
			float corner = max(q.x, q.y);
			if (corner < d) { d = corner; along = 0.7; }
		}
	}
	return d;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 bit = fwidth(at);
	float aa = max(bit.x, max(bit.y, bit.z)) * 0.7;
	bool over = mod(deck_rim.z, 2.0) >= 1.0;
	bool sea = deck_rim.z >= 2.0;
	float snow = 0.0;
	float shine = 0.0;
	if (skin == 1.0) {
		float line;
		float edge;
		vec2 id;
		float tone = board(at.xz, aa, line, edge, id);
		int sides = int(deck_rim.x + 0.5);
		float along;
		float d = rim_distance(sides, along);
		if (d < BORDER) {
			// The board that runs round the outside.
			float run = floor(along / 1.5);
			float joint = abs(fract(along / 1.5) - 0.5) * 1.5;
			tone = 0.12 + 0.3 * hash1(run) + (soft_noise(vec2(along * 1.6, d * 34.0)) - 0.5) * 0.2 * (1.0 - smoothstep(0.008, 0.03, aa));
			line = max(1.0 - smoothstep(0.008, 0.014 + aa, BORDER - d), 1.0 - smoothstep(0.006, 0.01 + aa, 0.75 - joint));
			line *= 1.0 - 0.4 * smoothstep(0.03, 0.12, aa);
			edge = (1.0 - smoothstep(0.0, 0.05 + aa, d)) * 1.3;
		}
		c = wood_tone(tone);
		// Sun and feet bleach the open middle in soft patches, most where people come in.
		float foot = smoothstep(0.42, 0.85, soft_noise(at.xz * 0.42 + 3.0)) * 0.55;
		int doors = int(deck_rim.y + 0.5);
		vec2 step_at[4] = { vec2(1.5, 0.0), vec2(0.0, 1.5), vec2(-1.5, 0.0), vec2(0.0, -1.5) };
		for (int i = 0; i < 4; i++) {
			if ((doors & (1 << i)) != 0) {
				foot = max(foot, 1.0 - smoothstep(0.35, 1.35, length((cell - step_at[i]) * vec2(i % 2 == 0 ? 0.75 : 1.2, i % 2 == 0 ? 1.2 : 0.75))));
			}
		}
		c = mix(c, vec3(dot(c, vec3(0.35, 0.5, 0.15))) * vec3(1.42, 1.18, 0.86) + vec3(0.03), foot * 0.42);
		c *= 1.0 + edge * 0.16;
		c = mix(c, c * vec3(0.24, 0.2, 0.19), line);
		if (sea && !over) {
			// Salt on the outer edge and a little moss in the corners near the water.
			float crust = (1.0 - smoothstep(0.0, 0.09, d)) * smoothstep(0.35, 0.75, soft_noise(at.xz * 5.0));
			c = mix(c, vec3(0.82, 0.79, 0.71), crust * 0.45);
			float moss = smoothstep(0.62, 0.78, soft_noise(at.xz * 1.35 + 9.0)) * (1.0 - smoothstep(0.1, 0.5, d)) * smoothstep(0.25, 0.6, soft_noise(at.xz * 9.0));
			c = mix(c, vec3(0.16, 0.27, 0.085), moss * 0.7);
		}
		snow = 0.55 + 0.6 * (1.0 - smoothstep(0.05, 0.75, d)) - foot * 0.7 + (soft_noise(at.xz * 1.1) - 0.5) * 0.9;
		shine = 0.55 + 0.45 * soft_noise(at.xz * 1.7);
	} else if (skin == 2.0) {
		// Round shingles that follow the slope, each row over the one below.
		vec2 p = at.xz;
		float down = 0.0;
		if (up.y < 0.995) {
			vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), up));
			vec3 slope = cross(up, side);
			p = vec2(dot(at, side), dot(at, slope));
			down = 1.0;
		}
		const vec2 TILE = vec2(0.43, 0.33);
		float best = 0.0;
		vec2 id = vec2(0.0);
		float rim = 9.0;
		// The row whose round end covers this spot: rows further up lie on top.
		for (int i = 1; i >= 0; i--) {
			float row = floor(p.y / TILE.y) + float(i);
			float shift = mod(row, 2.0) * 0.5 + (hash1(row) - 0.5) * 0.12;
			float col = floor(p.x / TILE.x + shift);
			vec2 q = vec2((p.x / TILE.x + shift - col - 0.5) * TILE.x, p.y - row * TILE.y);
			float reach = 0.13 * sqrt(max(0.0, 1.0 - pow(abs(q.x) / (TILE.x * 0.5), 2.6)));
			// q.y counts up the roof from this row's line; its round end hangs below it.
			float lip = q.y + reach;
			if (lip > 0.0) {
				best = 1.0;
				id = vec2(col, row);
				rim = min(lip, (TILE.x * 0.5 - abs(q.x)) * 1.4 + max(0.0, q.y) * 0.4);
				break;
			}
		}
		float calm = 1.0 - smoothstep(0.03, 0.13, aa);
		float tone = hash2(id + 11.0);
		c *= 0.82 + 0.36 * tone;
		c = mix(c, c * vec3(1.18, 1.12, 0.92) + vec3(0.03, 0.014, 0.0), step(0.86, hash2(id + 2.0)));
		c *= 1.0 + 0.09 * (soft_noise(p * 0.6) - 0.5);
		float gap = 1.0 - smoothstep(0.012, 0.024 + aa, rim);
		c = mix(c, c * vec3(0.42, 0.34, 0.36), gap * mix(0.3, 0.9, calm));
		c *= 1.0 + 0.2 * (smoothstep(0.02, 0.035 + aa, rim) - smoothstep(0.04, 0.09 + aa, rim)) * calm;
		snow = 0.0;
		shine = 0.6;
	} else if (skin == 3.0) {
		// Posts in the sea: dark where it's always wet, green above that, a line of salt.
		float turn = atan(cell.x - round(cell.x), cell.y - round(cell.y));
		float ragged = (soft_noise(vec2(turn * 1.6 + cell.x * 7.0, cell.y * 5.0)) - 0.5) * 0.22 + 0.03 * sin(turn * 5.0 + cell.x * 3.0);
		c *= 0.9 + 0.22 * soft_noise(vec2(turn * 5.0 + cell.x * 9.0, at.y * 0.9));
		float y = at.y + ragged;
		if (deck_rim.z >= 2.0) {
			// Wet wood, then a pale coat of what settles there, in patches that get bigger further down.
			c = mix(c, c * vec3(0.66, 0.66, 0.66), 1.0 - smoothstep(0.02, 0.2, y));
			float coat = smoothstep(0.38, 0.62, soft_noise(vec2(turn * 2.2 + cell.x * 5.0, at.y * 1.1 + cell.y * 3.0)) + 0.16 * clamp(-at.y * 0.2, 0.0, 1.0));
			c = mix(c, vec3(0.40, 0.50, 0.36), coat * 0.62 * (1.0 - smoothstep(-0.75, -0.3, y)));
			c = mix(c, vec3(0.15, 0.27, 0.10), smoothstep(-0.55, 0.02, y) * (1.0 - smoothstep(0.24, 0.42, y)) * 0.82);
			c = mix(c, vec3(0.8, 0.77, 0.69), smoothstep(0.42, 0.5, y) * (1.0 - smoothstep(0.52, 0.66, y)) * 0.34);
		}
		shine = 0.3;
	} else if (skin == 4.0) {
		// Walls: the same boards, lying on their side, quieter.
		float line;
		float edge;
		vec2 id;
		vec2 p = vec2(at.x + at.z, at.y - 1.3);
		float tone = board(p + vec2(0.0, 40.0), aa, line, edge, id);
		c *= 0.86 + 0.26 * tone;
		c *= 1.0 + edge * 0.07;
		c = mix(c, c * vec3(0.5, 0.44, 0.42), line * 0.72);
	} else {
		c *= 0.93 + 0.14 * soft_noise(vec2(at.x + at.z, at.y) * 3.3);
		snow = up.y > 0.75 && deck_rim.x >= 0.0 ? 0.5 : 0.0;
		shine = 0.35;
	}
	float body = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, paint.rgb * clamp(0.45 + body * 1.35, 0.0, 1.15), paint.a);
	if (skin == 2.0 && snow_cap && season_snow > 0.01) {
		c = season_snow_on(c, up.y + 0.35, season_snow * 1.4);
	} else if (season_snow > 0.01 && !over && up.y > 0.6 && snow > 0.0) {
		c = mix(c, SEASON_SNOW, smoothstep(0.8, 1.15, snow + season_snow * 0.5) * min(season_snow * 1.5, 1.0) * 0.92);
	}
	float rain = over ? 0.0 : wet;
	c *= 1.0 - 0.34 * rain * smoothstep(-0.2, 0.7, up.y);
	ALBEDO = c;
	SPECULAR = 0.42 * rain * shine * smoothstep(0.5, 0.9, up.y);
	ROUGHNESS = mix(1.0, 0.3, rain * shine);
	EMISSION = answer_light(at, c);
}
