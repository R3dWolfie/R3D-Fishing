// Coordinates are metres on the building grid, even on sloped faces.
const vec3 ROOM_TONES[16] = {
	vec3(0.965,0.886,0.706), vec3(0.737,0.451,0.302), vec3(0.651,0.267,0.310),
	vec3(0.933,0.635,0.549), vec3(0.910,0.725,0.341), vec3(0.561,0.655,0.408),
	vec3(0.259,0.471,0.408), vec3(0.475,0.718,0.675), vec3(0.702,0.820,0.859),
	vec3(0.306,0.471,0.616), vec3(0.384,0.310,0.502), vec3(0.710,0.608,0.733),
	vec3(1.000,0.945,0.871), vec3(0.420,0.275,0.251), vec3(0.333,0.439,0.455),
	vec3(0.792,0.580,0.447)
};

vec2 room_cell(vec2 p, vec2 step_size) {
	return mod(p + step_size * 0.5, step_size) - step_size * 0.5;
}
float room_ink(float d, float aa) {
	return 1.0 - smoothstep(-aa, aa, d);
}
float room_disc(vec2 p, float r, float aa) {
	return room_ink(length(p) - r, aa);
}
float room_box(vec2 p, vec2 half_size, float radius) {
	return length(max(abs(p) - half_size + radius, 0.0)) + min(max(abs(p.x)-half_size.x+radius, abs(p.y)-half_size.y+radius), 0.0) - radius;
}
float room_star(vec2 p, float r) {
	p = abs(p) / r;
	return (p.x + p.y + 2.4 * min(p.x, p.y) - 1.0) * r * 0.38;
}
// Round cell centres before hashing so floating-point cancellation cannot draw streaks.
vec2 room_tile_id(vec2 center) {
	return floor(center * 16.0 + vec2(0.318, 0.614));
}
float room_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
vec2 room_hex(vec2 p, float width) {
	vec2 tile = vec2(1.0, 1.73205) * width;
	vec2 a = room_cell(p, tile);
	vec2 b = room_cell(p - tile * 0.5, tile);
	return dot(a, a) < dot(b, b) ? a : b;
}
float room_hex_edge(vec2 p) {
	p = abs(p);
	return max(p.x, dot(p, vec2(0.5, 0.866025)));
}
vec3 room_pattern(int style, int palette, vec2 p, vec2 tile_point, int edges, float aa) {
	vec3 a = ROOM_TONES[palette & 15];
	vec3 b = ROOM_TONES[(palette >> 4) & 15];
	vec3 c = ROOM_TONES[(palette >> 8) & 15];
	vec3 distant = mix(mix(a, b, 0.39), c, 0.14);
	if (aa >= 0.14) { return distant; }
	vec3 col = a;
	if (style == 0) {
		float x = abs(room_cell(p, vec2(0.6)).x);
		col = mix(a, b, room_ink(x - 0.075, aa));
		col = mix(col, c, room_ink(abs(x - 0.158) - 0.025, aa));
	} else if (style == 1) {
		vec2 q = room_cell(p + vec2(floor(p.y / 0.6 + 0.5) * 0.30, 0), vec2(0.60));
		float stalk = room_ink(room_box(q + vec2(0.01, 0.075), vec2(0.020, 0.10), 0.018), aa);
		float leaves = room_disc((q + vec2(-0.048, 0.095)) * vec2(1, 1.9), 0.055, aa);
		col = mix(a, c, max(stalk, leaves));
		float petals = min(length(q - vec2(0.045, 0)), length(q + vec2(0.045, 0)));
		petals = min(petals, min(length(q - vec2(0, 0.045)), length(q + vec2(0, 0.045))));
		col = mix(col, b, room_ink(petals - 0.046, aa));
		col = mix(col, a, room_disc(q, 0.029, aa));
	} else if (style == 2) {
		float curve = sin(p.x * 10.47198) * 0.09 + sin(p.x * 20.94395) * 0.020;
		float y = room_cell(vec2(p.y + curve), vec2(0.5)).x;
		col = mix(a, b, room_ink(abs(y - 0.055) - 0.031, aa));
		col = mix(col, c, room_ink(abs(y + 0.025) - 0.034, aa));
	} else if (style == 3) {
		vec2 q = room_cell(p, vec2(0.52));
		col = mix(a, b, room_disc(q, 0.084, aa));
		col = mix(col, c, room_disc(room_cell(p + 0.26, vec2(0.52)), 0.047, aa));
	} else if (style == 4) {
		float x = room_cell(p, vec2(0.61)).x - 0.065 * sin(p.y * 5.2);
		float y = room_cell(p, vec2(0.46)).y;
		col = mix(a, c, room_ink(abs(x) - 0.024, aa));
		vec2 leaf = vec2(x - 0.087 * sign(y), y - 0.105 * sign(x));
		col = mix(col, b, room_disc(vec2(leaf.x + 0.80 * leaf.y, leaf.y * 1.7), 0.112, aa));
	} else if (style == 5) {
		vec2 q = room_cell(p + vec2(floor(p.y / 0.55 + 0.5) * 0.36, 0), vec2(0.72, 0.55));
		float shell = max(length(q * vec2(1.0, 1.16)) - 0.209, -q.y - 0.08 + abs(q.x) * 0.55);
		col = mix(a, b, room_ink(shell, aa));
		float rib = abs(room_cell(vec2(atan(q.x, q.y + 0.125)), vec2(0.43)).x) * max(length(q + vec2(0, 0.125)), 0.02);
		col = mix(col, c, room_ink(max(shell + 0.022, rib - 0.017), aa));
	} else if (style == 6) {
		vec2 q = room_cell(p + vec2(floor(p.y / 0.65 + 0.5) * 0.34, 0), vec2(0.68, 0.65));
		col = mix(a, b, room_ink(room_star(q, 0.152), aa));
		col = mix(col, c, room_disc(room_cell(p + vec2(0.25, 0.24), vec2(0.68, 0.65)), 0.041, aa));
	} else if (style == 7) {
		vec2 q = room_cell(p + vec2(floor(p.y / 0.64 + 0.5) * 0.48, 0), vec2(0.96, 0.64));
		float cloud = min(room_box(q + vec2(0, 0.054), vec2(0.267, 0.085), 0.078), length(q + vec2(0.04, -0.023)) - 0.14);
		cloud = min(cloud, length(q - vec2(0.115, 0.013)) - 0.095);
		col = mix(a, mix(c, b, smoothstep(-0.14, -0.065, q.y)), room_ink(cloud, aa));
	} else if (style == 8) {
		vec2 q = abs(room_cell(p, vec2(0.52)));
		float x = room_ink(q.x - 0.13, aa);
		float y = room_ink(q.y - 0.13, aa);
		col = mix(mix(a, b, max(x, y)), c, x * y);
	} else if (style == 9) {
		float x = abs(room_cell(p, vec2(0.60)).x);
		col = mix(a, b, room_ink(x - 0.14, aa) * 0.53);
		col = mix(col, c, room_ink(abs(x - 0.244) - 0.020, aa));
		col = mix(col, b, room_ink(abs(x - 0.19) - 0.019, aa) * 0.65);
	} else if (style == 10) {
		vec2 q = room_cell(p + vec2(floor(p.y / 0.33 + 0.5) * 0.37, 0), vec2(0.74, 0.33));
		float seam = room_ink(room_box(q, vec2(0.347, 0.146), 0.047), aa);
		col = mix(c, mix(a, b, 0.3 + 0.65 * room_hash(room_tile_id(p - q))), seam);
	} else if (style == 11) {
		float row = floor(p.y / 0.62 + 0.5);
		vec2 q = room_cell(p + vec2(row * 0.29, 0), vec2(0.91, 0.62));
		q.x *= mod(row, 2.0) * 2.0 - 1.0;
		float body = length((q - vec2(0.031, 0)) * vec2(0.83, 1.65)) - 0.125;
		float tail = max(abs(q.y) + (q.x + 0.23) * 0.74 - 0.09, -q.x - 0.24);
		col = mix(a, b, room_ink(min(body, tail), aa));
		col = mix(col, c, max(room_disc(q - vec2(0.098, 0.022), 0.028, aa), room_disc(q - vec2(0.25, 0.11), 0.038, aa)));
	} else if (style == 12) {
		vec2 q = room_cell(p + vec2(floor(p.y / 0.67 + 0.5) * 0.29, 0), vec2(0.65, 0.67));
		float cap = max(length((q - vec2(0, 0.015)) * vec2(1.0, 1.2)) - 0.188, -q.y - 0.016);
		col = mix(a, c, room_ink(room_box(q + vec2(0, 0.066), vec2(0.060, 0.105), 0.033), aa));
		col = mix(col, b, room_ink(cap, aa));
		col = mix(col, c, max(room_disc(q - vec2(-0.08, 0.074), 0.036, aa), room_disc(q - vec2(0.055, 0.105), 0.042, aa)));
	} else if (style == 13 || style == 18) {
		float width = style == 13 ? 0.38 : 0.65;
		vec2 q = room_hex(p, width);
		float edge = room_hex_edge(q);
		col = mix(c, mix(a, b, room_hash(room_tile_id(p - q)) * 0.82), room_ink(edge - width * 0.5 + 0.022, aa));
	} else if (style == 14) {
		vec2 q = room_cell(p, vec2(0.48));
		float tile = room_ink(room_box(q, vec2(0.216), 0.033), aa);
		col = mix(c, mix(a, b, 0.26 + 0.63 * room_hash(room_tile_id(p - q))), tile);
		col = mix(col, c, room_disc(q - vec2(-0.105, 0.10), 0.035, aa) * 0.48);
	} else if (style == 15) {
		vec2 q = vec2(room_cell(p, vec2(7.5, 2.5)).x, mod(p.y, 2.5));
		col = mix(a, b, room_ink(q.y - 0.78 - 0.12 * sin(q.x * 1.68), aa));
		float hill = length(vec2((q.x + 0.63) * 0.54, (q.y - 0.51) * 1.28)) - 0.86;
		col = mix(col, b, room_ink(hill, aa) * 0.8);
		col = mix(col, c, room_disc(q - vec2(1.05, 1.83), 0.274, aa));
		float line = abs(q.y - 0.31 - 0.065 * sin(q.x * 5.0265));
		col = mix(col, a, room_ink(line - 0.027, aa) * 0.7);
	} else if (style == 16) {
		vec2 q = p / 0.6 + 0.5;
		vec2 joint = abs(fract(q) - 0.5);
		col = mix(a, b, mod(floor(q.x) + floor(q.y), 2.0));
		col = mix(col, c, 0.5 * room_ink(0.5 - max(joint.x, joint.y) - 0.027, aa / 0.6));
	} else if (style == 17) {
		// Interlocking 3:1 blocks on diagonal strips.
		vec2 q = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * p / 0.23;
		vec2 cell = floor(q);
		bool across = mod(cell.x - cell.y, 6.0) < 3.0;
		vec2 uv = across ? q : q.yx;
		float row = floor(uv.y);
		vec2 board = vec2(mod(uv.x - row - (across ? 0.0 : 1.0), 3.0) - 1.5, fract(uv.y) - 0.5);
		float block = room_ink(room_box(board, vec2(1.43, 0.43), 0.08), aa / 0.23);
		col = mix(c, mix(a, b, across ? 0.22 : 0.74), block);
	} else if (style == 19) {
		float row = floor(p.y / 0.29);
		vec2 q = room_cell(p + vec2(row * 0.63, -0.145), vec2(1.82, 0.29));
		col = mix(c, mix(a, b, room_hash(room_tile_id(p - q)) * 0.72), room_ink(room_box(q, vec2(0.888, 0.128), 0.018), aa));
	} else if (style == 20 || style == 24 || style == 25) {
		vec2 q = room_hex(p, style == 25 ? 0.43 : 0.51);
		float seed = room_hash(room_tile_id(p - q));
		q += vec2(seed, room_hash(room_tile_id(p - q) + 8.0)) * 0.10 - 0.05;
		if (style == 25) {
			q.x += 0.45 * q.y;
			col = mix(a, seed > 0.49 ? b : c, room_ink(room_box(q, vec2(0.062 + seed * 0.034, 0.053), 0.021), aa));
		} else if (style == 24) {
			float patch = min(length(q * vec2(0.85, 1.24)) - 0.137 - seed * 0.045,
				length((q + vec2(0.13, 0.05)) * vec2(1.32, 0.89)) - 0.095);
			col = mix(a, b, room_ink(patch, aa) * (0.42 + seed * 0.45));
			col = mix(col, c, room_disc(q - vec2(0.044, 0.067), 0.034, aa) * step(0.50, seed));
		} else {
			q.y *= 1.0 + seed * 0.5;
			float spot = room_disc(q, 0.168 + seed * 0.061, aa);
			col = mix(a, mix(b, c, seed), spot);
			col = mix(col, c, room_disc(q + vec2(0.035, -0.039), 0.066, aa) * 0.28);
		}
	} else if (style == 21) {
		vec2 q = p + vec2(1.5, 1.5);
		vec2 panel = room_cell(q - vec2(0.75, 1.5), vec2(1.5, 3.0));
		float edge = max(abs(panel.x) - 0.70, abs(panel.y) - 1.45);
		float stitch = room_ink(abs(room_cell(panel, vec2(0.18)).y) - 0.022, aa);
		col = mix(c, mix(a, b, 0.46 + 0.11 * stitch), room_ink(edge, aa));
	} else if (style == 22) {
		// One compass fits nine floor cells, with a ring that crosses the joints.
		vec2 q = room_cell(p - vec2(3.0), vec2(9.0));
		vec2 sq = (floor(q / 0.18) + 0.5) * 0.18;
		float r = length(sq);
		float compass = min(room_star(sq, 3.21), room_star(vec2(sq.x + sq.y, sq.y - sq.x), 2.4));
		col = mix(a, b, room_ink(abs(r - 3.59) - 0.17, aa));
		col = mix(col, c, room_ink(compass, aa));
		col = mix(col, b, room_ink(compass + 0.10, aa) * step(0.0, sq.x * sq.y));
		col = mix(col, c, room_disc(sq, 0.33, aa));
		col *= 0.94 + 0.06 * room_hash(floor(q / 0.18));
	} else if (style == 23) {
		vec2 q = abs(room_cell(p, vec2(0.37)));
		col = mix(a, b, room_ink((q.x + q.y - 0.098) * 0.7071, aa) * 0.58);
		float edge = 3.0;
		if ((edges & 1) != 0) { edge = min(edge, 1.5 - tile_point.x); }
		if ((edges & 2) != 0) { edge = min(edge, 1.5 - tile_point.y); }
		if ((edges & 4) != 0) { edge = min(edge, 1.5 + tile_point.x); }
		if ((edges & 8) != 0) { edge = min(edge, 1.5 + tile_point.y); }
		if ((edges & 16) != 0) { edge = min(edge, length(tile_point - vec2(1.5, 1.5))); }
		if ((edges & 32) != 0) { edge = min(edge, length(tile_point - vec2(-1.5, 1.5))); }
		if ((edges & 64) != 0) { edge = min(edge, length(tile_point - vec2(-1.5, -1.5))); }
		if ((edges & 128) != 0) { edge = min(edge, length(tile_point - vec2(1.5, -1.5))); }
		col = mix(col, b, room_ink(edge - 0.21, aa));
		col = mix(col, c, room_ink(abs(edge - 0.138) - 0.027, aa));
	} else if (style == 26) {
		vec2 q = room_cell(p + 0.38, vec2(0.75));
		float petal = length(q) - 0.16 - 0.039 * cos(8.0 * atan(q.y, q.x));
		col = mix(a, b, room_ink(petal, aa));
		col = mix(col, c, room_disc(q, 0.073, aa));
	} else if (style == 28) {
		// Long narrow boards with pale caulking between, like the deck of a ship.
		float row = floor(p.y / 0.22);
		vec2 q = room_cell(p + vec2(row * 0.97, -0.11), vec2(2.6, 0.22));
		float board = room_ink(room_box(q, vec2(1.29, 0.094), 0.01), aa);
		col = mix(c, mix(a, b, room_hash(room_tile_id(p - q)) * 0.8), board);
		vec2 peg = vec2(abs(q.x) - 1.20, q.y);
		col = mix(col, c, room_disc(peg, 0.024, aa) * 0.8);
	} else if (style == 29) {
		// Three straws over, three straws under.
		vec2 tile = floor(p / 0.36);
		vec2 q = p - (tile + 0.5) * 0.36;
		bool over = mod(tile.x + tile.y, 2.0) < 0.5;
		vec2 uv = over ? q : q.yx;
		float straw = abs(room_cell(vec2(uv.y), vec2(0.12)).x);
		float bow = 1.0 - pow(abs(uv.x) / 0.18, 2.0) * 0.55;
		col = mix(c, mix(b, a, clamp(bow, 0.0, 1.0)), room_ink(max(straw - 0.052, abs(uv.x) - 0.172), aa));
	} else if (style == 30) {
		// Big flat stones with round corners, no two alike, and something green between.
		float row = floor(p.y / 0.62);
		float slide = room_hash(vec2(row, 3.0)) * 0.9;
		float col_at = floor((p.x + slide) / 0.82);
		vec2 q = vec2(p.x + slide - (col_at + 0.5) * 0.82, p.y - (row + 0.5) * 0.62);
		float seed = room_hash(vec2(col_at + 40.0, row + 17.0));
		q += (vec2(seed, room_hash(vec2(row + 5.0, col_at + 71.0))) - 0.5) * 0.05;
		float stone = room_box(q, vec2(0.355 - seed * 0.035, 0.262 - 0.03 * fract(seed * 7.0)), 0.15);
		col = mix(c, mix(a, b, seed * 0.75), room_ink(stone, aa));
		col = mix(col, mix(col, a, 0.5), room_ink(abs(stone + 0.045) - 0.012, aa) * 0.6);
	} else {
		float layer = floor(p.y / 0.33);
		vec2 q = room_cell(p + vec2(layer * 0.31, 0), vec2(0.62, 0.66));
		float arc = abs(length(q + vec2(0.0, 0.18)) - 0.28);
		col = mix(a, b, room_ink(length(q + vec2(0.0, 0.18)) - 0.28, aa));
		col = mix(col, c, room_ink(arc - 0.025, aa));
	}
	// Beyond the readable repeat size, settle to a calm midtone.
	return mix(col, distant, smoothstep(0.035, 0.14, aa));
}
