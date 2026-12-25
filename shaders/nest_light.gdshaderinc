// In there the only light is hers: points along her, gold, that swell and sink with her breath. What's far from
// them lies in deep violet. Rock, sand, water and steam all ask here, so they agree.
global uniform float wave_time;
uniform vec4 lamps[14];               // where, in the world, and how bright
uniform float breath = 1.0;
uniform float home = 1.0;             // 0 when she's out
uniform vec2 hall = vec2(0.0);        // the middle of it
uniform vec4 murk = vec4(0.0);        // for eyes below the water in there: its colour, and how thick it is
uniform vec4 sea_haze = vec4(0.0);    // the air out at sea: its colour, and how thick it is
uniform vec3 outwards = vec3(0.0, 1.0, 1000.0);       // which way the sea lies (x, z), and how far from the middle its air begins

// How far outside of the rock a place is, in metres. Inside it's less than nothing.
float outside(vec3 p) { return dot(p.xz - hall, outwards.xy) - outwards.z; }

// The sea's haze, but only for the part of the way that lies out there.
vec4 outside_air(vec3 at, vec3 eye) {
	if (murk.a > 0.0) { return vec4(murk.rgb * (0.55 + 0.9 * smoothstep(-22.0, 0.0, min(at.y, eye.y))), 1.0 - exp(-distance(at, eye) * murk.a)); }
	float a = outside(at);
	float b = outside(eye);
	float part = (max(a, 0.0) + max(b, 0.0) - 2.0 * min(max(a, 0.0), max(b, 0.0))) / max(abs(a - b), 0.01);
	if (a > 0.0 && b > 0.0) { part = 1.0; }
	return vec4(sea_haze.rgb, 1.0 - exp(-distance(at, eye) * part * sea_haze.a));
}
uniform float flip = 1.0;             // -1: this is the picture of it below the water
const vec3 HERS = vec3(1.0, 0.50, 0.185);
const vec3 FAR_AWAY = vec3(0.034, 0.017, 0.072);
const vec3 AIR = vec3(0.034, 0.017, 0.058);         // how the thick air looks where no light gets to

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// How much of her light gets there. `wrap` 0: only what faces it, 1: from everywhere.
float hers(vec3 p, vec3 n, float wrap) {
	float sum = 0.0;
	for (int i = 0; i < 14; i++) {
		if (lamps[i].w <= 0.0) { continue; }
		vec3 d = lamps[i].xyz - p;
		float f = dot(d, d);
		float faces = clamp(dot(n, d) * inversesqrt(f) * (1.0 - wrap) + wrap, 0.0, 1.0);
		sum += lamps[i].w * faces * exp(-f / 26000.0) / (1.0 + f / 760.0);
	}
	return sum * breath;
}

vec3 nest_light(vec3 p, vec3 n, float wrap) {
	float much = hers(p, n, wrap);
	// Weak light is redder than strong light.
	vec3 gold = mix(vec3(0.98, 0.33, 0.13), HERS, smoothstep(0.01, 0.24, much));
	gold = mix(gold, vec3(1.0, 0.69, 0.36), smoothstep(0.25, 1.1, much));
	return FAR_AWAY * (0.75 + 0.35 * n.y) + gold * much;
}

// The net that light draws when it comes off moving water.
float water_net(vec2 p, float t) {
	vec2 bent = vec2(n2(p * 0.6 + t * 0.5), n2(p.yx * 0.7 - t * 0.4)) - 0.5;
	float a = 1.0 - smoothstep(0.0, 0.24, abs(n2(p + bent * 1.5 + t * 0.35) - 0.5));
	float b = 1.0 - smoothstep(0.0, 0.20, abs(n2(p.yx * 1.7 - bent * 1.3 - t * 0.5) - 0.5));
	return (a * a * 0.8 + 0.6 * b * b + 0.5 * a * b) * smoothstep(0.25, 0.85, n2(p * 0.30 - t * 0.2) + 0.15);
}
