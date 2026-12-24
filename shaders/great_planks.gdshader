shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, depth_draw_never;
// The water on the pier: its top (part 0), what falls off at the sides (1), and what is pressed up
// between the planks as the wave goes by below (2). See GreatPlanks.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
#include "sea_light.gdshaderinc"
const float TALL = 1.15;                 // the highest any jet gets
uniform int part = 0;
uniform float now = 0.0;
uniform vec4 washes[4];                // when a wave comes to the end of the pier, and how high it is there
uniform int many = 0;
uniform float long = 33.0;
uniform float half_ = 1.55;
uniform float fast = 12.5;
varying float deep;
varying float front;
varying float wet;
varying vec3 at;
varying flat float id;
varying flat float late;

// How deep the water is `z` metres along the planks, how near its front is, and for how long they've been wet.
vec3 on_deck(float z) {
	vec3 all = vec3(0.0);
	for (int i = 0; i < many; i++) {
		float much = clamp((washes[i].y - 0.8) / 1.5, 0.0, 1.0);
		float reach = 5.0 + 25.0 * much;
		float part_ = z / reach;
		float since = now - washes[i].x;
		if (part_ < 0.98 && since > 0.0) {
			float here = since + reach / fast * log(1.0 - part_);        // seconds since its front came by
			float d = (0.10 + 0.40 * much) * (1.0 - 0.65 * part_) * smoothstep(0.0, 0.14, here) * exp(-max(here - 0.25, 0.0) / (0.75 + 0.5 * much));
			all.x = max(all.x, d);
			all.y = max(all.y, smoothstep(-0.02, 0.10, here) * exp(-max(here, 0.0) * 3.2) * (0.35 + 0.65 * much));
			all.z = max(all.z, smoothstep(0.0, 0.3, here) * (1.0 - smoothstep(9.0, 30.0, here)));
		}
	}
	return all;
}

void vertex() {
	float z = VERTEX.z;
	vec3 d = on_deck(z);
	deep = d.x;
	front = d.y;
	wet = d.z;
	id = UV2.x;
	late = UV2.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (part == 0) {
		float side = 1.0 - pow(abs(VERTEX.x) / half_, 6.0) * 0.55;        // lower where it goes over the edge
		w.y += 0.012 + max(sea_swell(w.xz) - 1.28, 0.0) * step(0.004, wet) + deep * side * (1.0 + 0.30 * (sea_noise(w.xz * 1.7 + vec2(0.0, -now * 5.0)) - 0.5)) + front * 0.16 * sea_noise(w.xz * 3.1 - vec2(0.0, now * 7.0));
	} else if (part == 1) {
		// It shoots out a little over the edge and drops.
		float v = UV.y;
		w.x += id * (deep * 1.3 + 0.04) * v;
		w.y = mix(w.y + deep * 0.45, sea_swell(w.xz) - 0.05, 0.0) - 0.0;
		w.y = 1.30 + deep * 0.45 - v * v * (1.30 + deep * 0.45 - sea_swell(w.xz) + 0.1);
	} else {
		w.y += VERTEX.y * TALL;
	}
	at = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec3 eye = normalize(CAMERA_POSITION_WORLD - at);
	vec3 moon = sea_sky[1].rgb;
	vec3 white_ = vec3(0.30, 0.38, 0.55) + moon * 0.22;
	vec3 dark = vec3(0.012, 0.030, 0.070);
	if (part == 0) {
		vec2 flow = at.xz * vec2(1.0, 0.8) - vec2(0.0, now * 1.2);
		float n = sea_noise(flow * 2.1) * 0.6 + sea_noise(flow * 5.3 + 3.0) * 0.4;
		vec3 up = normalize(vec3((sea_noise(flow * 3.0 + 9.0) - 0.5) * 0.5, 1.0, (n - 0.5) * 0.7));
		float glass = 0.04 + 0.85 * pow(1.0 - clamp(dot(up, eye), 0.0, 1.0), 4.0);
		vec3 shine = sea_sky_at(reflect(-eye, up)) * 1.2 + moon * 0.55 * pow(clamp(dot(reflect(-eye, up), normalize(vec3(sea_sky[0].x, sea_sky[0].y * 0.5, sea_sky[0].z))), 0.0, 1.0), 22.0);
		// Running water, foam in front and lace behind it.
		float lace = sea_foam(at.xz * 2.6 - vec2(0.0, now * 0.7), front * 1.15, clamp(deep * 2.6, 0.0, 0.85), 0.1);
		float water = smoothstep(0.004, 0.05, deep);
		// Afterwards: dark and shining, and puddles that get smaller.
		float puddle = smoothstep(0.62 - 0.45 * wet, 0.72 - 0.45 * wet, sea_noise(at.xz * vec2(1.3, 0.55) + 4.0) * 0.7 + sea_noise(at.xz * 2.9) * 0.3);
		puddle *= wet * smoothstep(half_, half_ - 0.35, abs(at.x));
		vec3 c = mix(dark, shine, clamp(glass * 1.4, 0.0, 1.0));
		float a = max(water * 0.62, max(puddle * 0.62, wet * 0.13));
		ALBEDO = mix(c, white_, lace);
		ALPHA = clamp(max(a, lace * 0.94), 0.0, 1.0);
	} else if (part == 1) {
		float v = UV.y;
		vec2 p = vec2(at.z * 3.1, v * 1.7 - now * 2.6);
		float strings = sea_noise(p) * 0.65 + sea_noise(p * vec2(2.6, 1.4) + 5.0) * 0.35;
		float much = clamp(deep * 4.5, 0.0, 1.0);
		float there = smoothstep(0.80 - 0.62 * much, 0.98 - 0.62 * much, strings + 0.15 * (1.0 - v)) * smoothstep(0.01, 0.05, deep + 0.03 * wet);
		// Later single strings of drops.
		float drips = step(0.86, sea_hash(vec2(floor(at.z * 4.0), 2.0))) * step(0.72, fract(v * 0.8 - now * (0.9 + 0.5 * sea_hash(vec2(floor(at.z * 4.0), 7.0))))) * wet * step(abs(fract(at.z * 4.0) - 0.5), 0.16);
		ALBEDO = mix(white_ * 0.75, white_ * 1.15, strings);
		ALPHA = clamp(max(there * 0.86, drips * 0.8), 0.0, 1.0);
	} else {
		// Between two planks it squirts up here and there: a little crown that opens, throws a few
		// drops to all sides, each on its own arc, and falls back. No two alike.
		float jets = 0.0;
		float y = UV.y * TALL;
		float size = max(0.011, length(VERTEX) * 0.0026);
		for (int i = 0; i < many; i++) {
			float much = clamp((washes[i].y - 0.7) / 1.5, 0.0, 1.0);
			for (int k = 0; k < 3; k++) {
				float wide = 0.62 + 0.13 * float(k);
				float row = floor(at.x / wide + 0.37 * float(k)) + float(k) * 40.0;
				vec2 own = vec2(sea_hash(vec2(row, id + float(i) * 7.0)), sea_hash(vec2(row + 9.0, id)));
				if (own.x > much * 0.42) { continue; }
				float x = (fract(at.x / wide + 0.37 * float(k)) - 0.40 - 0.20 * own.y) * wide;
				float since = now - washes[i].x - late - own.x * 0.55 + 0.10;
				if (since < 0.0 || since > 0.85) { continue; }
				float hard = (0.35 + 0.65 * own.y * own.y) * sqrt(much);
				// The crown at its foot: low, open, gone at once.
				float round_ = 0.025 + 0.34 * hard * since;
				float rim_ = 0.10 * hard * (1.0 - since * 5.5) * (0.65 + 0.35 * cos(x * 95.0 + own.y * 20.0));
				jets = max(jets, 0.75 * step(0.0, rim_) * step(y, rim_) * smoothstep(size, 0.0, abs(abs(x) - round_ * (0.6 + y * 5.0)) - size * 0.3));
				for (int d = 0; d < 5; d++) {
					vec2 r = vec2(sea_hash(vec2(row + float(d) * 3.7, id + 2.0)), sea_hash(vec2(row + 5.0, id + float(d) * 5.3)));
					float gone = since - 0.05 * r.x;
					if (gone < 0.0) { continue; }
					vec2 go = vec2((float(d) - 2.0 + (r.x - 0.5) * 1.4) * 0.24 * (0.4 + hard), (1.0 + 2.9 * r.y) * hard + 0.5);
					vec2 drop = vec2(go.x * gone, go.y * gone - 4.9 * gone * gone);
					if (drop.y < 0.0) { continue; }
					float big = size * (0.45 + 1.0 * r.y * r.y);
					jets = max(jets, smoothstep(big, big * 0.55, length(vec2(x - drop.x, (y - drop.y) * 0.85))));
				}
			}
		}
		if (jets < 0.05) { discard; }
		ALBEDO = white_ * 1.2;
		ALPHA = jets * 0.9 * smoothstep(0.8, 2.0, length(VERTEX));
	}
}
