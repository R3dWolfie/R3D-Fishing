// The sea can sink a little, lie still or be stirred up. Ocean.height() says the same: x is the
// level, w how much of the usual small waves there is.
#ifndef SEA_LEVEL_IS_HERE
#define SEA_LEVEL_IS_HERE
global uniform vec4 sea_level;
#endif
#include "calm_patch.gdshaderinc"
// What something very big does to it, the same as in src/great/great_sea.gd. The columns are a
// hill (x, z, how high, which way it runs), how far it reaches (ahead, behind, to the side) and
// what it is (0: nothing on, 1: a hill with a steep front, 2: a dome), and two places where the
// surface is broken (x, z, height of the rim, how wide).
global uniform mat4 sea_stir;
global uniform mat4 sea_rings;           // eight rings that run off: which map, seconds since, how high, how much slower than usual
global uniform mat4 sea_rings_more;
global uniform sampler2DArray sea_shores : filter_linear, repeat_disable;    // when a ring comes by at a spot and how much is left of it, and what's thrown back (GreatShores)
global uniform sampler2D sea_pace : filter_linear, repeat_disable;           // how fast long waves run over this depth
global uniform mat4 sea_ridge;           // eight places in a row (x, z each): along her back, where the sea bulges over her
global uniform mat4 sea_ridge_high;      // and how high it stands at each; the third column says whether there is one
global uniform mat4 sea_white;           // four white patches: x, z, how wide, how much

float sea_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float sea_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sea_hash(i), sea_hash(i + vec2(1.0, 0.0)), f.x), mix(sea_hash(i + vec2(0.0, 1.0)), sea_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// A big wave from the side. `u` is how far ahead of its top one is: before it the water is drawn
// away, the front is steep, the back long, and lower ones come after it.
float wave_shape(float u, float front, float back) {
	if (u > 0.0) {
		float e = (u / front - 0.05) / 0.55;       // squared by hand: pow() of a negative number is nothing on some cards
		float dip = (e - 2.2) / 0.85;
		return exp(-1.9 * e * e / (0.30 + e)) - 0.26 * exp(-dip * dip);
	}
	float b = -u / back;
	float low = (b - 1.35) / 0.42;
	float next = (b - 2.2) / 0.36;
	float last = (b - 3.7) / 0.42;
	return exp(-1.5 * b * b / (0.22 + b)) - 0.12 * exp(-low * low) + 0.34 * exp(-next * next) + 0.17 * exp(-last * last);
}

// At the pier a big wave runs through between the posts and over the planks (great_planks): it
// comes up to the knees of whoever stands there and no further.
float sea_lid(vec2 at, float rise_) {
	if (rise_ < 1.0) { return rise_; }
	vec2 off = max(abs(at - vec2(0.0, -45.0)) - vec2(1.6, 16.6), vec2(0.0));
	return 1.0 + (rise_ - 1.0) * mix(0.34, 1.0, smoothstep(1.0, 17.0, length(off)));
}

vec4 sea_ring(int i) {
	return i < 4 ? sea_rings[i] : sea_rings_more[i - 4];
}

// When ring `layer` comes by and how much of it is left. The map ends where only open sea is.
vec4 sea_comes(vec2 at, float layer) {
	vec2 in_ = clamp(at, vec2(-508.0), vec2(508.0));
	vec4 f = textureLod(sea_shores, vec3(in_ / 1024.0 + 0.5, layer), 0.0);
	float out_ = distance(at, in_);
	return vec4(f.x + out_ / 34.0, f.y / (1.0 + out_ * 0.004), f.z + out_ / 34.0, f.w / (1.0 + out_ * 0.004));
}

// How long a ring's front and back are when it's that high.
vec2 sea_reach(float rise_) {
	return vec2(5.0 + 1.5 * rise_, 26.0 + 2.4 * rise_);
}

// The hill she pushes ahead of her: a hollow before it, a steep front, and behind it covers her.
float hill_shape(float u) {
	if (u > 0.0) {
		float e = u / (sea_stir[1].x * 0.85);
		float dip = (e - 2.2) / 0.85;
		return exp(-1.9 * e * e / (0.30 + e)) - 0.24 * exp(-dip * dip);
	}
	return exp(-u * u / (sea_stir[1].y * sea_stir[1].y));
}

vec2 sea_hill_at(vec2 at) {
	vec4 hill = sea_stir[0];
	vec2 d = at - hill.xy;
	float a = d.x * cos(hill.w) + d.y * sin(hill.w);
	float b = d.y * cos(hill.w) - d.x * sin(hill.w);
	// Its wings lag behind.
	float lag_ = 0.45 * sea_stir[1].z;
	return vec2(a + 0.60 * (sqrt(b * b + lag_ * lag_) - lag_), b);
}

// Everything that hit it leaves the bay heaving: long waves from several sides, sharper on top
// than below.
float sea_heave(vec2 at) {
	float heaves_ = sea_ridge_high[2].y;
	if (heaves_ < 0.01) {
		return 0.0;
	}
	const vec4 ROWS[5] = {vec4(0.30, 0.95, 0.121, 0.46), vec4(-0.52, 0.85, 0.187, 0.34), vec4(0.83, 0.56, 0.262, 0.23), vec4(-0.15, 0.99, 0.395, 0.17), vec4(-0.91, 0.41, 0.61, 0.10)};
	float sum = 0.0;
	for (int i = 0; i < 5; i++) {
		vec4 w = ROWS[i];
		float c = cos(dot(at, w.xy) * w.z - wave_time * sqrt(9.8 * w.z) + float(i) * 1.9);
		sum += w.w * (c + 0.85 * w.w * w.z * (2.0 * c * c - 1.0));
	}
	return sum * heaves_;
}

float sea_stirred(vec2 at) {
	float sum = sea_heave(at);
	vec4 hill = sea_stir[0];
	if (hill.z > 0.01) {
		if (sea_stir[1].w > 1.5) {
			vec2 d = at - hill.xy;
			sum += hill.z * exp(-min(dot(d, d) / (sea_stir[1].x * sea_stir[1].x), 40.0));
		} else {
			vec2 q = sea_hill_at(at);
			float b = q.y / (1.25 * sea_stir[1].z);
			sum += hill.z * hill_shape(q.x) * exp(-min(b * b, 40.0));
		}
	}
	if (sea_ridge_high[2].x > 0.5) {
		float most = 0.0;
		for (int i = 0; i < 7; i++) {
			vec2 a = i % 2 == 0 ? sea_ridge[i / 2].xy : sea_ridge[i / 2].zw;
			int k = i + 1;
			vec2 b = (k % 2 == 0 ? sea_ridge[k / 2].xy : sea_ridge[k / 2].zw) - a;
			float share_ = clamp(dot(at - a, b) / dot(b, b), 0.0, 1.0);
			vec2 o = at - a - b * share_;
			float far = dot(o, o) / (33.0 * 33.0);
			most = max(most, mix(sea_ridge_high[i / 4][i % 4], sea_ridge_high[k / 4][k % 4], share_) * exp(-min(far, 40.0)) * step(far, 9.0));
		}
		sum += most;
	}
	for (int i = 2; i < 4; i++) {
		vec4 w = sea_stir[i];
		if (w.z > 0.01) {
			// It's piled up round her and falls off outwards, and heaves inside.
			float r = distance(at, w.xy);
			float off = (r - w.w) / (r > w.w ? 21.0 : 13.0);
			float spread_ = r / (w.w * 1.9);
			sum += w.z * (exp(-off * off) + 0.34 * sin(at.x * 0.19 + wave_time * 3.1) * sin(at.y * 0.23 - wave_time * 2.7) * exp(-spread_ * spread_)) * step(r, w.w * 4.0);
		}
	}
	vec2 home = at - vec2(0.0, -5.0);
	sum *= 1.0 - 0.45 * exp(-dot(home, home) / 5600.0);
	float pace = -1.0;
	for (int i = 0; i < 8; i++) {
		vec4 q = sea_ring(i);
		if (q.z > 0.02) {
			vec4 f = sea_comes(at, q.x);
			if (pace < 0.0) { pace = 34.0 * textureLod(sea_pace, at / 1024.0 + 0.5, 0.0).r; }
			vec2 there = (f.xz - q.y) * pace * q.w;         // metres before its top
			float rise_ = q.z * f.y;
			vec2 reach = sea_reach(rise_);
			if (rise_ > 0.02 && there.x < reach.x * 4.6 && there.x > -reach.y * 4.8) {
				sum += rise_ * wave_shape(there.x, reach.x, reach.y);
			}
			rise_ = q.z * f.w;
			reach = sea_reach(rise_);
			if (rise_ > 0.02 && there.y < reach.x * 4.6 && there.y > -reach.y * 4.8) {
				sum += rise_ * wave_shape(there.y, reach.x, reach.y);
			}
		}
	}
	return sea_lid(at, sum);
}

float sea_swell(vec2 at) {
	return sea_stir[1].w > 0.5 ? sea_level.x + sea_stirred(at) : sea_level.x;
}

// One big wave of that height: x is how much it breaks here and now, y the foam it has left
// behind, z how far its top leans over.
vec3 wave_white(float u, float front, float back, float rise_, float breaks) {
	float top = breaks * smoothstep(1.0, 0.1, u / front) * smoothstep(-0.42, -0.05, u / front);
	float left_ = breaks * (u < 0.0 ? exp(u / (1.6 * back)) : smoothstep(0.5, 0.0, u / front));
	float e = (u / front - 0.05) / 0.55;       // squared by hand: pow() of a negative number is nothing on some cards
	return vec3(top, left_, breaks * rise_ * 0.42 * exp(-e * e));
}

// What's white here (x: breaking now, y: left behind, 0 to 1) and how far the water leans over (zw).
vec4 sea_breaks(vec2 at) {
	vec4 all = vec4(0.0);
	if (sea_stir[1].w < 0.5) {
		return all;
	}
	vec4 hill = sea_stir[0];
	if (hill.z > 1.0 && sea_stir[1].w < 1.5) {
		vec2 q = sea_hill_at(at);
		float b = q.y / (1.25 * sea_stir[1].z);
		float rise_ = hill.z * exp(-min(b * b, 40.0));
		vec3 w = wave_white(q.x, sea_stir[1].x * 0.85, sea_stir[1].y * 0.30, rise_, smoothstep(3.5, 11.0, rise_));
		all.xy = max(all.xy, w.xy);
		all.zw += vec2(cos(hill.w), sin(hill.w)) * w.z;
	}
	for (int i = 2; i < 4; i++) {
		vec4 w = sea_stir[i];
		if (w.z > 0.05) {
			// Boiling right round her.
			float r = distance(at, w.xy) / w.w;
			float heaves_ = min(w.z * 0.5, 1.0);
			all.x = max(all.x, heaves_ * smoothstep(0.55, 0.9, r) * (1.0 - smoothstep(1.15, 1.75, r)));
			all.y = max(all.y, heaves_ * (1.0 - smoothstep(1.2, 2.9, r)));
		}
	}
	for (int i = 0; i < 4; i++) {
		vec4 p = sea_white[i];
		if (p.w > 0.01) {
			float r = distance(at, p.xy) / p.z;
			all.y = max(all.y, p.w * (1.0 - smoothstep(0.35, 1.45, r)));
			all.x = max(all.x, (p.w * 2.0 - 1.0) * (1.0 - smoothstep(0.2, 0.9, r)));
		}
	}
	float pace = -1.0;
	for (int i = 0; i < 8; i++) {
		vec4 q = sea_ring(i);
		if (q.z > 0.3) {
			vec4 f = sea_comes(at, q.x);
			if (pace < 0.0) { pace = 34.0 * textureLod(sea_pace, at / 1024.0 + 0.5, 0.0).r; }
			vec2 there = (f.xz - q.y) * pace * q.w;
			float rise_ = q.z * f.y;
			vec2 reach = sea_reach(rise_);
			if (rise_ > 0.4 && there.x < reach.x * 2.0 && there.x > -reach.y * 4.8) {
				// The slower the water lets it go the sooner it breaks.
				vec3 w = wave_white(there.x, reach.x, reach.y, rise_, smoothstep(0.7, 2.4, rise_ + 0.06 * (34.0 - pace)));
				if (w.z > 0.02) {
					vec2 up = vec2(sea_comes(at + vec2(9.0, 0.0), q.x).x, sea_comes(at + vec2(0.0, 9.0), q.x).x) - f.x;
					all.zw += normalize(up + vec2(0.00001)) * w.z;
				}
				all.xy = max(all.xy, w.xy);
			}
			rise_ = q.z * f.w;
			reach = sea_reach(rise_);
			if (rise_ > 0.4 && there.y < reach.x * 2.0 && there.y > -reach.y * 4.0) {
				all.xy = max(all.xy, 0.8 * wave_white(there.y, reach.x, reach.y, rise_, smoothstep(0.7, 2.4, rise_)).xy);
			}
		}
	}
	return clamp(all, vec4(0.0, 0.0, -14.0, -14.0), vec4(1.0, 1.0, 14.0, 14.0));
}

// Foam is a white skin with holes in it. They're round and of all sizes, and they grow until only
// scraps are left between them. How far a spot is from the holes round it: 0 in the middle of one.
float sea_holes(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	float least = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			float a = sea_hash(i + o + 3.7);
			float b = sea_hash(i + o + 91.3);
			vec2 d = o + vec2(a, b) - f;
			least = min(least, dot(d, d) / (0.16 + 0.84 * fract(a * 7.0 + b * 13.0)));
		}
	}
	return sqrt(least);
}

// How white a spot is when there's `fresh` and `old` foam on it. `dot_` is how wide a dot of the
// picture is there: the holes get as big as they have to, so that they don't swarm.
float sea_foam(vec2 at, float fresh, float old, float dot_) {
	if (max(fresh, old) < 0.015) {
		return 0.0;
	}
	float slow = wave_time * 0.13;
	float step_ = log2(max(dot_ * 5.5, 1.0));
	float a = exp2(-floor(step_));
	float share_ = smoothstep(0.55, 1.0, fract(step_));
	vec2 bent = at + 2.6 * vec2(sea_noise(at * 0.17 + slow), sea_noise(at * 0.17 + 40.0 - slow)) + 0.55 * vec2(sea_noise(at * 0.9 + slow), sea_noise(at * 0.9 + 20.0 - slow));
	float big = sea_noise(bent * vec2(0.045, 0.085) + 7.0) * 0.55 + sea_noise(bent * 0.19 - slow) * 0.45;
	float hole = mix(sea_holes(bent * a * 0.86 + slow * 0.4), sea_holes(bent * a * 0.43 + slow * 0.4), share_);
	hole += 0.42 * (sea_noise(bent * a * 3.1 + slow) - 0.5);                 // torn, not cut out
	float small = sea_holes(bent * a * 2.4 - slow * 0.5);
	// The older the wider the holes. It lies in drifts, not everywhere alike.
	float age = 1.30 - 0.95 * old * (0.32 + 1.05 * big);
	float sum = smoothstep(age - 0.10, age + 0.10, hole) * mix(0.55, 1.0, smoothstep(0.25, 0.6, small)) * smoothstep(0.02, 0.22, old);
	// What breaks just now is thick, with lumps in it and a torn edge.
	float lumps = sea_noise(bent * a * 1.9 + wave_time * 0.5) * 0.45 + big * 0.55;
	float now_ = smoothstep(0.80 - 0.60 * fresh, 1.0 - 0.58 * fresh, lumps) * smoothstep(0.03, 0.30, fresh);
	now_ *= mix(0.62, 1.0, smoothstep(0.15, 0.55, small));
	return clamp(max(sum * 0.9, now_), 0.0, 1.0);
}

// Foam by day, seen from close by: a net of threads round holes of three sizes. Much of it is nearly
// a skin, with little holes; when it gets old the wide ones open and only threads are left.
float sea_lace(vec2 at, float fresh, float old, float dot_) {
	float most_ = max(fresh * 1.15, old);
	if (most_ < 0.03) { return 0.0; }
	float slow = wave_time * 0.11;
	vec2 bent = at + 0.9 * vec2(sea_noise(at * 0.45 + slow), sea_noise(at * 0.45 + 40.0 - slow)) + 0.28 * vec2(sea_noise(at * 1.7 + 9.0), sea_noise(at * 1.7 + 30.0));
	if (dot_ < 0.10) {
		// Small bends, so that from close by no hole is round.
		bent += 0.17 * (vec2(sea_noise(at * 5.1), sea_noise(at * 5.1 + 7.0)) - 0.5) + 0.07 * (vec2(sea_noise(at * 13.0), sea_noise(at * 13.0 + 7.0)) - 0.5);
	}
	float drift_ = sea_noise(bent * 0.33 + 3.0) * 0.6 + sea_noise(bent * 0.9 - 4.0) * 0.4;
	float much_ = clamp(most_ * (0.35 + 1.25 * drift_), 0.0, 0.86);
	if (much_ < 0.03) { return 0.0; }
	// What's smaller than a dot of the picture would swarm: then only how white it is on the whole.
	float a = mix(smoothstep(1.16 - 1.05 * much_, 1.34 - 1.05 * much_, sea_holes(bent * 1.15)), much_ * 0.7, smoothstep(0.35, 0.90, dot_));
	float b = mix(smoothstep(1.08 - 0.95 * much_, 1.30 - 0.95 * much_, sea_holes(bent * 2.9 + 5.0)), much_ * 0.7, smoothstep(0.13, 0.36, dot_));
	float c = 0.5;
	if (dot_ < 0.16) { c = mix(smoothstep(0.98 - 0.85 * much_, 1.24 - 0.85 * much_, sea_holes(bent * 6.5 - 3.0)), 0.5, smoothstep(0.06, 0.16, dot_)); }
	float d = 0.5;
	if (dot_ < 0.06) { d = mix(smoothstep(0.85 - 0.75 * much_, 1.15 - 0.75 * much_, sea_holes(bent * 15.0 + 1.0)), 0.5, smoothstep(0.02, 0.06, dot_)); }
	float net_ = max(a * (0.22 + 0.78 * b) * (0.34 + 0.66 * c) * (0.50 + 0.50 * d), 0.62 * b * c * (0.5 + 0.5 * d) * smoothstep(0.30, 0.80, much_));
	net_ = max(net_, 0.30 * c * d * smoothstep(0.45, 0.86, much_)) * 1.15;
	return clamp(net_ * smoothstep(0.04, 0.30, much_), 0.0, 1.0);
}

// ------------------------------------------------------------------ every day

// Eight long waves that roll over the open sea, each with its own way and length: how high each
// is just now and where in its swing (Ocean._stir works that out from the shared clock and the wind).
global uniform mat4 sea_waves;
global uniform sampler2D sea_quiet : filter_linear, repeat_disable;       // how much of them gets to a spot: nothing at home, at beaches and at houses in the sea
// Which way it runs, and two pi over its length. The same as Ocean.ROWS.
const vec3 SEA_ROWS[8] = {vec3(0.819, -0.574, 0.101), vec3(0.518, -0.855, 0.146), vec3(0.985, -0.174, 0.203), vec3(0.707, -0.707, 0.273), vec3(0.259, -0.966, 0.370), vec3(0.996, 0.087, 0.503), vec3(0.643, -0.766, 0.698), vec3(0.906, -0.423, 0.967)};

// The small ones that are always there, everywhere.
float sea_small(vec2 p) {
	return 0.16 * sin(p.x * 0.23 + wave_time * 0.9)
		+ 0.12 * sin(p.y * 0.31 - wave_time * 1.1 + p.x * 0.1)
		+ 0.06 * sin((p.x + p.y) * 0.6 + wave_time * 1.7);
}

// The same some seconds ago.
float sea_small_at(vec2 p, float ago) {
	float t = wave_time - ago;
	return 0.16 * sin(p.x * 0.23 + t * 0.9) + 0.12 * sin(p.y * 0.31 - t * 1.1 + p.x * 0.1) + 0.06 * sin((p.x + p.y) * 0.6 + t * 1.7);
}

vec2 sea_wave_now(int i) {
	return i % 2 == 0 ? sea_waves[i / 2].xy : sea_waves[i / 2].zw;
}

// The long ones. `cell` is how wide the squares of the mesh are there: what's too short for them
// is left out (0: nothing is). `fold` comes back as how close the water is to breaking.
float sea_roll(vec2 p, float cell, out float fold) {
	fold = 0.0;
	if (sea_waves[0].x + sea_waves[2].x < 0.004) { return 0.0; }
	float quiet = textureLod(sea_quiet, p / 1024.0 + 0.5, 0.0).r * (1.0 - calm_at(p));
	if (quiet < 0.004) { return 0.0; }
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 now_ = sea_wave_now(i);
		vec3 row = SEA_ROWS[i];
		float seen = 1.0 - smoothstep(0.17, 0.30, cell * row.z * 0.15915);
		if (seen <= 0.0) { break; }
		float c = cos(dot(p, row.xy) * row.z - now_.y);
		// Sharper on top, broad below.
		float sharp = min(1.5 * row.z * now_.x, 0.24);
		sum += now_.x * seen * (c + sharp * (2.0 * c * c - 1.0));
		fold += now_.x * row.z * c;
	}
	fold *= quiet;
	return sum * quiet;
}

// How close it was to breaking `ago` seconds before.
float sea_folded(vec2 p, float ago) {
	if (sea_waves[0].x < 0.02) { return 0.0; }
	float quiet = textureLod(sea_quiet, p / 1024.0 + 0.5, 0.0).r * (1.0 - calm_at(p));
	float fold = 0.0;
	for (int i = 0; i < 6; i++) {
		vec2 now_ = sea_wave_now(i);
		vec3 row = SEA_ROWS[i];
		fold += now_.x * row.z * cos(dot(p, row.xy) * row.z - now_.y + ago * sqrt(9.8 * row.z));
	}
	return fold * quiet;
}

// The slope of those that are too short for the mesh, for light and shade. `dot_`: how wide a dot of the picture is there.
vec2 sea_roll_fine(vec2 p, float cell, float dot_) {
	if (sea_waves[2].x < 0.002) { return vec2(0.0); }
	vec2 sum = vec2(0.0);
	for (int i = 1; i < 8; i++) {
		vec3 row = SEA_ROWS[i];
		float left_out = smoothstep(0.17, 0.30, cell * row.z * 0.15915) * smoothstep(1.7, 0.6, dot_ * row.z);
		if (left_out > 0.0) {
			vec2 now_ = sea_wave_now(i);
			sum -= row.xy * (now_.x * row.z * left_out * sin(dot(p, row.xy) * row.z - now_.y));
		}
	}
	return sum * textureLod(sea_quiet, p / 1024.0 + 0.5, 0.0).r * (1.0 - calm_at(p));
}

// How the everyday sea slopes at a spot, straight out of the sums above: smooth at any distance.
vec2 sea_slope(vec2 p) {
	float a = 0.16 * 0.23 * cos(p.x * 0.23 + wave_time * 0.9);
	float b = 0.12 * cos(p.y * 0.31 - wave_time * 1.1 + p.x * 0.1);
	float c = 0.06 * 0.6 * cos((p.x + p.y) * 0.6 + wave_time * 1.7);
	vec2 sum = vec2(a + 0.1 * b + c, 0.31 * b + c) * sea_level.w * (1.0 - calm_at(p));
	if (sea_waves[0].x + sea_waves[2].x < 0.004) { return sum; }
	float quiet = textureLod(sea_quiet, p / 1024.0 + 0.5, 0.0).r * (1.0 - calm_at(p));
	if (quiet < 0.004) { return sum; }
	for (int i = 0; i < 8; i++) {
		vec2 now_ = sea_wave_now(i);
		vec3 row = SEA_ROWS[i];
		float turn_ = dot(p, row.xy) * row.z - now_.y;
		float sharp = min(1.5 * row.z * now_.x, 0.24);
		sum -= row.xy * (now_.x * row.z * quiet * sin(turn_) * (1.0 + 4.0 * sharp * cos(turn_)));
	}
	return sum;
}

// How high the sea stands at a spot, all of it: the same as Ocean.height().
float sea_high(vec2 p) {
	float fold;
	return sea_small(p) * (1.0 - calm_at(p)) * sea_level.w + sea_roll(p, 0.0, fold) + sea_swell(p);
}
