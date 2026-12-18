// The seasons, from the shared clock (Seasons in src/world/seasons.gd).
// season: how much spring, summer, autumn and winter is showing. They add up to 1.
global uniform vec4 season;
// Snow lying about: a little all winter, more just after a fall.
global uniform float season_snow;

const vec3 SEASON_SNOW = vec3(0.86, 0.9, 0.96);
// Linear colours. Seasons.leaf() in seasons.gd does the same sums for the tests.
const vec3 SEASON_STRAW = vec3(0.7, 0.56, 0.24);

float season_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Leaves and grass, linear colour in and out. `spot` picks this plant's autumn
// colour (0 red, 1 gold), `turns` is how much it changes (pines hardly do), `tip`
// is 1 at the top of a blade, where frost sits.
vec3 season_leaf(vec3 c, float spot, float turns, float tip) {
	float green = smoothstep(0.008, 0.05, c.g - max(c.r, c.b));
	if (green <= 0.0) {
		return c;
	}
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// Spring is light and a little yellow, summer deep and full.
	vec3 spring = c * vec3(1.22, 1.18, 0.72) + vec3(0.04, 0.05, 0.016);
	vec3 summer = c * vec3(0.5, 0.74, 0.6);
	float summer_lum = dot(summer, vec3(0.2126, 0.7152, 0.0722));
	summer = max(vec3(summer_lum) + (summer - vec3(summer_lum)) * 1.1, vec3(0.0));
	vec3 autumn = mix(vec3(0.56, 0.1, 0.03), vec3(0.72, 0.38, 0.04), spot) * clamp(lum / 0.26, 0.55, 1.15);
	autumn = mix(c * vec3(1.08, 0.92, 0.62), autumn, turns);
	vec3 winter = mix(c, vec3(lum) * vec3(1.06, 1.1, 1.02) + vec3(0.03, 0.03, 0.032), 0.55 * turns + 0.15);
	winter = mix(winter, SEASON_SNOW, tip * 0.75);
	vec3 now = spring * season.x + summer * season.y + autumn * season.z + winter * season.w;
	return mix(c, now, green);
}

// Round dots on a 3D grid: how much of this spot is covered, fading to the
// average far away so they never flicker. Two grids, half a cell apart, so the
// dots can overlap and stay round. `far` is the distance to the camera
// (derivatives go wrong inside branches), `pick` is a number for the dot.
float season_dots(vec3 p, float fill, float far, out float pick) {
	float cover = 0.0;
	pick = 0.0;
	float w = far * 0.0019;
	for (int g = 0; g < 2; g++) {
		vec3 q = p + float(g) * vec3(0.5, 0.37, 0.5);
		vec3 cell = floor(q);
		vec2 key = cell.xz + cell.y * 7.13 + float(g) * 31.7;
		vec3 off = vec3(season_hash(key + 3.1), season_hash(key + 5.7), season_hash(key + 1.3)) * 0.2 + 0.4;
		float r = mix(0.2, 0.36, season_hash(key + 9.4)) * step(season_hash(key), fill);
		float here = 1.0 - smoothstep(r - w, r + w, length(fract(q) - off));
		if (here > cover) {
			cover = here;
			pick = season_hash(key + 2.7);
		}
	}
	return mix(cover, fill * 0.3, smoothstep(0.2, 0.45, w));
}

// Pink and white blossom dotted over some trees and bushes in spring, thickest
// toward the tips (`reach` 1). `at` is a place that stays on the leaf when it sways.
vec3 season_blossom(vec3 c, vec3 at, float spot, float reach, float far) {
	if (season.x <= 0.01 || spot < 0.3) {
		return c;
	}
	float green = smoothstep(0.008, 0.05, c.g - max(c.r, c.b));
	if (green <= 0.0) {
		return c;
	}
	float pick;
	float cover = season_dots(at * 2.6, mix(0.45, 1.0, reach), far * 2.6, pick);
	float tips = smoothstep(0.55, 0.85, reach) * 0.9;
	vec3 pink = mix(vec3(1.0, 0.42, 0.5), vec3(0.92, 0.24, 0.38), step(0.72, pick));
	vec3 bloom = mix(pink, vec3(1.0, 0.86, 0.9), step(pick, 0.3));
	bloom = mix(vec3(1.0, 0.4, 0.52), bloom, step(tips, cover));
	return mix(c, bloom, green * max(cover, tips) * smoothstep(0.0, 0.6, season.x));
}

// The ground under the grass: little flowers dotted about in spring, and a pale
// dry edge where the grass meets the sand in summer. `at` is the world position.
vec3 season_ground(vec3 c, vec3 at, float up, float far) {
	float green = smoothstep(0.008, 0.05, c.g - max(c.r, c.b)) * smoothstep(0.7, 0.9, up);
	if (green <= 0.0) {
		return c;
	}
	if (season.y > 0.01) {
		float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
		float dry = (1.0 - smoothstep(1.2, 2.6, at.y)) * 0.65 * season.y;
		c = mix(c, SEASON_STRAW * clamp(lum / 0.3, 0.75, 1.2), dry * green);
	}
	if (season.x > 0.01) {
		float pick;
		float cover = season_dots(vec3(at.x, 0.5, at.z) * 3.2, 0.3, far * 3.2, pick);
		vec3 flower = pick < 0.45 ? vec3(0.95, 0.93, 0.88) : (pick < 0.75 ? vec3(1.0, 0.78, 0.12) : vec3(0.85, 0.45, 0.85));
		c = mix(c, flower, cover * green * smoothstep(0.0, 0.6, season.x));
	}
	return c;
}

// Blades bleached by the summer sun at their tips, most on the low ground by
// the beach. `low` is 1 there. Flowers keep their colour.
vec3 season_dry_tip(vec3 c, float tip, float low) {
	float dry = season.y * tip * mix(0.3, 0.85, low) * smoothstep(0.008, 0.05, c.g - max(c.r, c.b));
	if (dry <= 0.01) {
		return c;
	}
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	return mix(c, SEASON_STRAW * clamp(lum / 0.25, 0.8, 1.3), dry);
}

// Little sparkles of sun on shallow water, most in summer. `amount` is 0 to 1
// for how shallow, near and sunny it is here.
vec3 season_glitter(vec2 at, float time, float amount, float far) {
	amount *= dot(season, vec4(0.4, 1.0, 0.25, 0.35));
	if (amount <= 0.01) {
		return vec3(0.0);
	}
	vec2 p = at * 2.1;
	vec2 cell = floor(p);
	float h = season_hash(cell);
	float beat = pow(max(sin(time * (1.3 + 1.7 * h) + h * 40.0), 0.0), 8.0) * step(0.4, season_hash(cell + 9.1));
	vec2 off = vec2(season_hash(cell + 3.3), season_hash(cell + 6.6)) * 0.6 + 0.2;
	float star = 1.0 - smoothstep(0.04, 0.13 + far * 0.004, length(fract(p) - off));
	return vec3(1.0, 0.95, 0.82) * star * beat * amount * 4.0;
}

// Snow on what faces the sky. `up` is the world normal's height.
vec3 season_snow_on(vec3 c, float up, float amount) {
	return mix(c, SEASON_SNOW, smoothstep(0.5, 0.8, up) * clamp(amount, 0.0, 1.0));
}
