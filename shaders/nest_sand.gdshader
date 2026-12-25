shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Warm sand: fine ripples, damp and dark along the water, pressed smooth where she lies.
#include "nest_light.gdshaderinc"
uniform vec4 feet[28];                 // what stands on it: x, z, how wide, how dark; less than nothing: how much it shines
varying vec3 w;
varying vec3 wn;
varying float pressed;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (flip < 0.0) {
		// The same hall upside down, trembling a little.
		vec3 p = w;
		p.y = 0.84 - p.y;
		p.xz += vec2(sin(p.y * 0.40 + wave_time * 0.7), sin(p.y * 0.33 + wave_time * 0.55)) * 0.016 * clamp(-p.y, 0.0, 70.0);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	}
	pressed = COLOR.r;
}

float dunes(vec2 p, float far) {
	// Little ripples a paw wide, here and there, that run into each other.
	float bend = n2(p * 0.11) * 9.0 + n2(p * 0.60) * 2.6 + n2(p * 1.9) * 0.9;
	float h = 0.0;
	if (far < 60.0) { h += 0.011 * sin((p.x * 0.55 + p.y * 1.25) * 9.5 + bend) * (1.0 - pressed) * smoothstep(0.30, 0.65, n2(p * 0.23 + 3.0)) * (1.0 - smoothstep(18.0, 60.0, far)); }
	h += 0.22 * n2(p * 0.30) + 0.05 * n2(p * 0.95);
	if (far < 45.0) { h += 0.028 * n2(p * 3.3) * (1.0 - smoothstep(20.0, 45.0, far)); }
	if (far < 16.0) { h += 0.011 * n2(p * 11.0) * (1.0 - smoothstep(6.0, 16.0, far)); }
	// Where she has lain one sees the print of her scales.
	if (pressed > 0.02) {
		vec2 s = p * 0.42 + 0.5 * vec2(n2(p * 0.17), n2(p * 0.19 + 4.0));
		s.x += 0.5 * mod(floor(s.y), 2.0);
		vec2 f = fract(s) - 0.5;
		h += pressed * 0.27 * smoothstep(0.455, 0.24, length(f * vec2(1.0, 0.92))) * (0.35 + 0.65 * smoothstep(0.25, 0.6, n2(p * 0.21 + 11.0)));
	}
	return h;
}

void fragment() {
	float far = length(VERTEX);
	// What's below the water one doesn't see from above: there it mirrors.
	if (w.y < -0.4 && CAMERA_POSITION_WORLD.y > 0.4) { discard; }
	vec3 n = normalize(wn);
	float e = mix(0.03, 0.35, smoothstep(6.0, 90.0, far));
	float h = dunes(w.xz, far);
	n = normalize(n - vec3(dunes(w.xz + vec2(e, 0.0), far) - h, 0.0, dunes(w.xz + vec2(0.0, e), far) - h) / e * 0.50);
	vec3 sand = mix(vec3(1.0, 0.80, 0.52), vec3(0.90, 0.66, 0.42), n2(w.xz * 0.12));
	sand *= 0.90 + 0.18 * n2(w.xz * 6.0) * (1.0 - smoothstep(10.0, 40.0, far));
	float wet = smoothstep(1.25, 0.25, w.y + 0.5 * n2(w.xz * 0.35));
	sand *= mix(1.0, 0.46, wet);
	vec3 c = sand * nest_light(w + vec3(0, 0.5, 0), n, 0.46) * 1.12;
	// Whatever stands there takes some of the light away.
	if (far < 90.0) {
		for (int i = 0; i < 28; i++) {
			if (feet[i].w == 0.0) { continue; }
			vec2 off = (w.xz - feet[i].xy) / feet[i].z;
			float there = exp(-dot(off, off) * 1.6);
			c = feet[i].w > 0.0 ? c * (1.0 - feet[i].w * there) : c - sand * vec3(1.0, 0.55, 0.22) * feet[i].w * there;
		}
	}
	// A grain here and there catches it.
	if (far < 22.0) {
		float grain = step(0.985, h2(floor(w.xz * 42.0))) * (1.0 - smoothstep(6.0, 22.0, far));
		c += vec3(1.0, 0.72, 0.40) * grain * hers(w, n, 0.5) * 0.45;
	}
	c += vec3(1.0, 0.50, 0.20) * wet * water_net(w.xz * 0.5, wave_time) * hers(w, vec3(0, 1, 0), 0.8) * 0.12;
	float air = 1.0 - exp(-far * 0.0030);
	c = mix(c, AIR + vec3(0.30, 0.105, 0.045) * hers(w, n, 1.0) * 0.55, air * 0.60);
	ALBEDO = c;
	FOG = outside_air(w, CAMERA_POSITION_WORLD);
}
