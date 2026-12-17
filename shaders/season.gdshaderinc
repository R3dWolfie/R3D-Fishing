// The seasons, from the shared clock (Seasons in src/world/seasons.gd).
// season: how much spring, summer, autumn and winter is showing. They add up to 1.
global uniform vec4 season;
// Snow lying about: a little all winter, more just after a fall.
global uniform float season_snow;

const vec3 SEASON_SNOW = vec3(0.86, 0.9, 0.96);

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
	vec3 spring = c * vec3(1.0, 1.1, 0.78) + vec3(0.012, 0.02, 0.0);
	vec3 summer = c * vec3(0.8, 0.93, 0.7);
	vec3 autumn = mix(vec3(0.56, 0.1, 0.03), vec3(0.72, 0.38, 0.04), spot) * clamp(lum / 0.26, 0.55, 1.15);
	autumn = mix(c * vec3(1.08, 0.92, 0.62), autumn, turns);
	vec3 winter = mix(c, vec3(lum) * vec3(1.06, 1.1, 1.02) + vec3(0.03, 0.03, 0.032), 0.55 * turns + 0.15);
	winter = mix(winter, SEASON_SNOW, tip * 0.75);
	vec3 now = spring * season.x + summer * season.y + autumn * season.z + winter * season.w;
	return mix(c, now, green);
}

// Pink blossom in patches on some trees in spring.
vec3 season_blossom(vec3 c, vec3 at, float spot) {
	if (season.x <= 0.01 || spot < 0.5) {
		return c;
	}
	float green = smoothstep(0.008, 0.05, c.g - max(c.r, c.b));
	float patch = step(0.5, season_hash(floor(at.xz * 2.3) + floor(at.y * 2.3) * 7.13));
	vec3 pink = mix(vec3(0.9, 0.3, 0.48), vec3(1.0, 0.6, 0.7), season_hash(floor(at.xz * 4.1)));
	return mix(c, pink, green * patch * season.x);
}

// Snow on what faces the sky. `up` is the world normal's height.
vec3 season_snow_on(vec3 c, float up, float amount) {
	return mix(c, SEASON_SNOW, smoothstep(0.5, 0.8, up) * clamp(amount, 0.0, 1.0));
}
