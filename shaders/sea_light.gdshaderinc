// The sky as the water sees it (Ocean._process): where the sun or the moon stands and how strong it is, its
// colour and how much it's night, the sky straight up, and the sky low over the sea.
global uniform mat4 sea_sky;

vec3 sea_sky_at(vec3 way) {
	float up = clamp(abs(way.y), 0.0, 1.0);
	return mix(sea_sky[3].rgb, sea_sky[2].rgb, 1.0 - pow(1.0 - up, 3.2));
}

// A path of glitter towards the light. Far off thousands of small waves lie in one dot of the
// picture, so there it's a soft sheen with sparks in it; close by each ripple has its own.
vec3 sea_glitter(vec2 at, vec3 n, vec3 to_eye, float far, float lively, float time) {
	vec3 to = sea_sky[0].xyz;
	// The moon's path would lie at our feet: it stands high. A lower one is prettier.
	to = normalize(vec3(to.x, mix(to.y, to.y * 0.30, sea_sky[1].w), to.z));
	vec3 between_ = normalize(to + to_eye);
	vec2 want = between_.xz / max(between_.y, 0.05);
	vec2 have = n.xz / max(n.y, 0.05);
	float soft = 0.006 + 0.030 * smoothstep(20.0, 260.0, far) * (0.4 + lively);
	vec2 off = want - have;
	float much = exp(-dot(off, off) / (2.0 * soft));
	// Sparks: patches of water that happen to stand right, for a moment.
	float s = max(1.0, far * 0.022);
	float lod = floor(log2(s));
	vec2 p = at * exp2(-lod) * 0.9;
	float beat = sea_noise(p * vec2(0.9, 1.6) + time * 0.8) * 0.55 + sea_noise(p * vec2(2.3, 3.1) - time * 1.1) * 0.45;
	float spark = mix(smoothstep(0.60, 0.68, beat), smoothstep(0.52, 0.80, beat), smoothstep(20.0, 90.0, far));
	return sea_sky[1].rgb * sea_sky[0].w * much * (0.10 + 1.5 * spark);
}

// By day: a path of glitter from under the sun to our feet. A warm sheen where many small waves
// lean the right way, and on it sparks, each a wave that stands just so for an instant. Close by
// one sees which ripple it is. `lean` is the slope of the big waves, `all_` with every ripple on them.
vec3 sea_sun_path(vec2 at, vec2 lean, vec2 all_, vec3 to_eye, float far, float dot_, float lively, float time) {
	vec3 to = sea_sky[0].xyz;
	// The higher the sun the shorter its path. Drawn as if it stood lower than it does, there's always one.
	to = normalize(vec3(to.x, min(to.y, 0.09 + to.y * 0.20), to.z));
	vec3 mid = normalize(to + to_eye);
	vec2 want = -mid.xz / max(mid.y, 0.05);
	float loose = 0.0045 + 0.020 * lively;
	vec2 d = want - lean;
	float path = exp(-dot(d, d) / (2.0 * loose));
	d = want - all_;
	float here = exp(-dot(d, d) / 0.0042) * smoothstep(70.0, 14.0, far);
	// Sparks as wide as a dot of the picture, for a tenth of a second.
	float grain = max(0.085, dot_ * 1.25);
	vec2 cell = floor(at / grain);
	// Wrapped, or far out and on later days the numbers get too big for sea_hash and it draws a sieve.
	cell = mod(cell, 509.0);
	float beat = mod(floor(time * 9.0 + sea_hash(cell) * 9.0), 61.0);
	float spark = step(1.0 - 0.34 * path * path, sea_hash(cell * 1.31 + beat * 0.77));
	// A thin veil of warm light on blue water looks like mud. Under a high sun the sheen has the
	// colour of the sky, and only what really glitters that of the sun; a low sun colours all of it.
	float warm_ = 1.0 - smoothstep(0.55, 0.75, sea_sky[0].y);
	vec3 veil = mix(sea_sky[2].rgb * 1.1, sea_sky[1].rgb, warm_);
	vec3 gold = mix(veil, sea_sky[1].rgb, smoothstep(0.10, 0.55, here));
	return sea_sky[0].w * (veil * 0.16 * path + sea_sky[1].rgb * 1.35 * spark * smoothstep(0.02, 0.25, path) + gold * 0.95 * here);
}
