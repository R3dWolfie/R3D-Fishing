shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;
// The water in the hall, still and dark, with all of her light in it.
#include "nest_light.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 pools[5];                // warm places in it: x, z, how wide, how bright
uniform vec4 rings[4];                // what stirs it: x, z, how much, how long ago it began
uniform sampler2D coil : filter_linear, repeat_disable;      // round what lies in it: how far to where it breaks the surface, its dark shape below, its light
uniform float coil_wide = 420.0;
uniform float in_there = 1.0;              // 0 for eyes that are still out in the open sea, below the waves
varying vec3 w;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p.y += 0.05 * sin(p.x * 0.10 + wave_time * 0.9) + 0.04 * sin(p.z * 0.13 - wave_time * 0.7);
	w = p;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

// Which way the water leans there: small waves from many sides, too fine to see far off.
vec2 lean_(vec2 p, float far) {
	vec2 bent = vec2(n2(p * 0.05 + wave_time * 0.03), n2(p.yx * 0.06 - wave_time * 0.02)) * 6.0;
	vec2 sum = vec2(0.0);
	for (int i = 0; i < 9; i++) {
		float a = float(i) * 2.399 + 0.5;
		float k = 0.42 * pow(1.55, float(i));
		vec2 way = vec2(cos(a), sin(a));
		float seen = 1.0 - smoothstep(14.0 / k, 60.0 / k, far);
		if (seen <= 0.0) { continue; }
		sum += way * cos(dot(p, way) * k + dot(bent, way) * (1.0 + k * 0.6) + wave_time * sqrt(9.8 * k) * 0.42) * 0.0145 * seen;
	}
	return sum;
}

void fragment() {
	float far = length(VERTEX);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	vec2 lean = lean_(w.xz, far);
	for (int i = 0; i < 4; i++) {
		if (rings[i].z <= 0.0) { continue; }
		vec2 off = w.xz - rings[i].xy;
		float d = length(off);
		float in_ = smoothstep(rings[i].w * 1.6 + 1.0, rings[i].w * 1.6 - 3.0, d) * exp(-d / 9.0);
		lean += off / max(d, 0.1) * cos(d * 3.4 - wave_time * 4.6) * rings[i].z * in_;
	}
	// Where she comes up and goes down again: rings, a little foam, and between them a dark shape under the water.
	vec4 lies = vec4(1000.0, 0.0, 0.0, 0.0);
	float froth = 0.0;
	float ring_ = 0.0;
	if (home > 0.5) {
		vec2 off = w.xz - hall;
		vec2 xx = vec2(outwards.y, -outwards.x);
		vec2 at = vec2(dot(off, xx), dot(off, outwards.xy)) / coil_wide + 0.5;
		float e = 2.0 / coil_wide;
		lies = texture(coil, at);
		if (lies.r < 30.0) {
			vec2 up = vec2(texture(coil, at + vec2(e, 0.0)).r, texture(coil, at + vec2(0.0, e)).r) - lies.r;
			up /= max(length(up), 0.05);
			vec2 away = xx * up.x + outwards.xy * up.y;
			float d = max(lies.r, 0.0);
			float torn = n2(w.xz * 0.9 + wave_time * 0.10) * 0.6 + n2(w.xz * 2.6 - wave_time * 0.13) * 0.4;
			ring_ = exp(-d / 11.0) * (0.45 + 0.55 * smoothstep(-0.2, 0.7, sin(d * 0.95 + 1.5 * torn - wave_time * 1.1)));
			float swell = 0.6 + 0.4 * sin(wave_time * 0.62);
			lean += away * cos(d * 1.15 + 1.2 * torn - wave_time * 1.3) * 0.085 * exp(-d / 9.0) * swell;
			// Drawn wider the further off it is, or it would be lost between two dots of the picture.
			float far_wide = 1.3 + far * 0.022;
			froth = 1.0 - smoothstep(0.25 * far_wide, (0.7 + 2.0 * torn) * far_wide, lies.r);
			float line = d - 4.6 - 1.4 * sin(wave_time * 0.31);
			froth = max(froth, 0.5 * exp(-line * line * 3.0) * smoothstep(0.45, 0.70, torn));
		}
	}
	vec3 n = normalize(vec3(-lean.x, 1.0, -lean.y));
	// What's too fine to see blurs what's mirrored, most of all up and down.
	float rough_ = 0.012 + 0.055 * smoothstep(15.0, 200.0, far);
	vec3 r = reflect(eye, n);
	r.y = abs(r.y);
	// What lies above it: the violet of the ceiling, the gold of her sides.
	vec3 above = vec3(0.0);                // the mirrored hall itself lies below (GreatNest)
	float gleam = 0.0;
	float blaze = 0.0;
	for (int i = 0; i < 14; i++) {
		if (lamps[i].w <= 0.0) { continue; }
		vec3 d = lamps[i].xyz - w;
		float f = length(d);
		d /= f;
		// Drawn out towards us, as light on water is.
		vec2 flat_r = normalize(r.xz + vec2(1e-5));
		vec2 flat_d = normalize(d.xz + vec2(1e-5));
		float side = flat_r.x * flat_d.y - flat_r.y * flat_d.x;
		float ahead_ = step(0.0, dot(flat_r, flat_d));
		float high = r.y - d.y;
		float wide = 0.10 + 9.0 / f;
		float s_ = ahead_ * exp(-side * side / (wide * wide + rough_ * rough_));
		blaze += lamps[i].w * s_ * exp(-high * high / (0.012 + rough_ * 0.55)) / (1.0 + f * f / 26000.0);
		gleam += lamps[i].w * ahead_ * exp(-side * side / 0.30) * exp(-high * high / 0.16) / (1.0 + f * f / 9000.0);
	}
	above += (vec3(0.85, 0.24, 0.085) * gleam * 0.05 + vec3(1.0, 0.47, 0.13) * blaze * 0.38) * breath;
	float mirror = 0.05 + 0.95 * pow(1.0 - clamp(dot(-eye, n), 0.0, 1.0), 4.0);
	// And what lies below.
	vec3 deep = vec3(0.010, 0.008, 0.024) + vec3(0.17, 0.060, 0.030) * hers(w, vec3(0, 1, 0), 0.7) * 0.32;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	vec3 bed = (INV_VIEW_MATRIX * vec4(behind.xyz / behind.w, 1.0)).xyz;
	float shallow = 0.0;
	deep += vec3(0.42, 0.20, 0.10) * shallow * hers(w, vec3(0, 1, 0), 0.8) * (0.45 + 0.7 * water_net(w.xz * 0.45, wave_time));
	deep = mix(deep, vec3(0.006, 0.004, 0.012), 0.9 * lies.g) + vec3(1.0, 0.52, 0.18) * lies.b * breath * (0.26 + 0.20 * water_net(w.xz * 0.4, wave_time));
	for (int i = 0; i < 5; i++) {
		if (pools[i].w <= 0.0) { continue; }
		float off = distance(w.xz, pools[i].xy) / pools[i].z;
		if (off < 1.0) {
			float glow = pow(1.0 - off, 1.7) * pools[i].w * (0.85 + 0.15 * sin(wave_time * 0.9 + float(i) * 2.0));
			deep += vec3(1.0, 0.47, 0.13) * glow * (0.42 + 0.85 * water_net(w.xz * 0.55 + float(i), wave_time * 1.2));
		}
	}
	// One looks through it at what it mirrors: clear flat along it, and down into the dark.
	// A small wave turned towards us shows the dark below, one turned away the hall: that's what makes it water.
	float facet = dot(lean, normalize(eye.xz + vec2(1e-5)));
	float through = clamp(0.06 + 0.80 * pow(1.0 - clamp(dot(-eye, n), 0.0, 1.0), 1.7) + facet * 5.5, 0.03, 0.92);
	// It's stillest round the bank. Out by the walls slow waves cross and the picture in it breaks up and fades.
	float out_ = smoothstep(74.0, 175.0, distance(w.xz, hall));
	vec2 across = normalize(hall - CAMERA_POSITION_WORLD.xz + vec2(1e-3));
	float bands = 0.5 + 0.5 * sin(dot(w.xz, across) * 0.62 + 3.0 * n2(w.xz * 0.045 + wave_time * 0.08) - wave_time * 0.55);
	bands = mix(bands, n2(w.xz * vec2(0.16, 0.22) + wave_time * 0.12), mix(0.80, 0.45, smoothstep(20.0, 70.0, far)));
	through *= mix(1.0, 0.22 + 0.55 * smoothstep(0.30, 0.80, bands), out_);
	through *= (1.0 - 0.80 * lies.g) * (1.0 - 0.85 * ring_);
	vec3 c = deep + above * mirror / max(1.0 - through, 0.07);
	float air = 1.0 - exp(-far * 0.0026);
	c = mix(c, AIR + vec3(0.30, 0.105, 0.045) * hers(w, vec3(0, 1, 0), 1.0) * 0.45, air * 0.35);
	c = mix(c, vec3(1.0, 0.74, 0.52) * (0.20 + min(hers(w, vec3(0, 1, 0), 1.0), 1.0) * 0.80), 0.85 * froth);
	ALBEDO = c;
	// Thin along the sand.
	ALPHA = (1.0 - through) * smoothstep(0.0, 0.8, w.y - bed.y);
	ALPHA = max(ALPHA, 0.9 * froth);
	// In the way in it becomes the sea, slowly.
	ALPHA *= 1.0 - smoothstep(-64.0, -16.0, outside(w));
	if (CAMERA_POSITION_WORLD.y < w.y) {
		// From below: right overhead one sees out, beside that her light runs along it.
		float open_ = smoothstep(0.52, 0.80, abs(dot(eye, n)) + 0.6 * (lean.x + lean.y));
		float much = hers(w, vec3(0.0, -1.0, 0.0), 1.0);
		vec3 low = vec3(0.016, 0.009, 0.022) + vec3(1.0, 0.46, 0.15) * much * (0.10 + 0.75 * water_net(w.xz * 0.16, wave_time * 0.8));
		ALBEDO = mix(low, vec3(0.05, 0.022, 0.03) + vec3(1.0, 0.50, 0.18) * much * 0.25, open_);
		ALPHA = mix(0.95, 0.45, open_) * (1.0 - smoothstep(-64.0, -16.0, outside(w))) * in_there;
	}
	FOG = outside_air(w, CAMERA_POSITION_WORLD);
}
