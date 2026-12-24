shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// All the drops of the night in one go. Where each one is follows from its own four numbers and
// from the second, so nothing has to be kept or sent: off the tips of a crown, one behind the
// other as beads on a string, sprayed from where she cuts the surface, or running off her while
// she's in the air. All of them fall alike.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
#include "great_line.gdshaderinc"
#include "great_water.gdshaderinc"
uniform float now = 0.0;
uniform float fast = 100.0;
uniform float runs[64];
uniform vec4 crowns[4];                // x, z, how far turned, how strong
uniform vec4 crowns_more[4];           // half length, half width, when, how many fingers
uniform vec4 crowns_air[4];            // how high above the sea, how soon the air stops it
uniform vec4 cuts[2];                  // x, z, how wide, how strong
uniform float pull = 26.0;
varying vec2 q;
varying float bright;
varying float warm;
varying vec3 out_;
varying flat vec3 to_side;
varying flat vec3 to_tip;

float roll(float n) {
	return fract(sin(n * 127.1 + 3.7) * 43758.5453);
}

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	vec3 at = vec3(0.0, -500.0, 0.0);
	vec3 v = vec3(0.0, -1.0, 0.0);
	float big = 1.0;
	bright = 0.0;
	warm = 0.0;
	out_ = vec3(0.0, 1.0, 0.0);
	if (own.w < 0.72) {
		int i = int(own.w / 0.72 * 3.999);
		vec4 c = crowns[i];
		vec4 m = crowns_more[i];
		float bead = own.z;                           // which one on its string
		float since = now - m.z - (1.0 - bead) * 0.22;
		if (since > 0.0 && since < 7.5 && c.w > 1.0) {
			float shell = floor(own.y * 2.99);
			float finger = floor(own.x * m.w);
			float a = (finger + 0.5 + 0.30 * (roll(own.x * 91.0) - 0.5)) / m.w * 6.2831853;
			float side;
			float full = crown_high(a, shell, m.w, side);
			full *= mix(1.0, 0.50 + 0.85 * sea_noise(vec2(a * m.w * 0.42, shell * 5.0 + 1.0)), crowns_air[i].z);
			a = rim_turn(a, m.xy);
			vec2 way = vec2(cos(a), sin(a));
			vec2 p = way * m.xy * (1.0 - 0.05 * shell);
			p = vec2(p.x * cos(c.z) - p.y * sin(c.z), p.x * sin(c.z) + p.y * cos(c.z)) + c.xy;
			way = normalize(way / m.xy);
			way = vec2(way.x * cos(c.z) - way.y * sin(c.z), way.x * sin(c.z) + way.y * cos(c.z));
			float k = crowns_air[i].y;
			// A string leaves the finger with its tip ahead. Some lumps come from further down.
			float share = own.y * 2.99 - shell < 0.35 ? 0.45 + 0.55 * bead : 0.92 + 0.34 * bead * bead;
			float up = c.w * full * (1.0 - 0.15 * shell) * share;
			float far = c.w * (0.09 + 0.10 * shell) * (k > 0.01 ? 0.62 : 1.0) * mix(1.0, 0.75 + 0.5 * full, 0.6) * share * (0.94 + 0.12 * roll(own.x * 31.0));
			float slow = k > 0.01 ? exp(-k * since) : 1.0;
			float gone = k > 0.01 ? (1.0 - slow) / k : since;
			v = vec3(way.x * far * slow, up * slow - pull * since, way.y * far * slow);
			at = vec3(p.x + way.x * far * gone, crowns_air[i].x + thrown(up, since, k, pull), p.y + way.y * far * gone);
			big = 0.70 + 1.3 * pow(roll(own.y * 3.0 + own.z), 4.0);
			bright = smoothstep(0.02, 0.30, since);
			warm = 0.35 * exp(-at.y * 0.03);
			out_ = vec3(way.x, 0.2, way.y);
		}
	} else if (own.w < 0.84) {
		// Spray from where she goes through.
		vec4 c = cuts[own.w < 0.78 ? 0 : 1];
		float lasts = 1.3 + own.z * 1.1;
		float n = now / lasts + own.x * 17.0;
		float since = fract(n) * lasts;
		float r1 = roll(floor(n) + own.y * 31.0);
		float a = (own.x * 5.0 + r1) * 6.2831853;
		vec2 way = vec2(cos(a), sin(a));
		float up = (9.0 + 24.0 * r1) * sqrt(c.w);
		float far = 5.0 + 13.0 * own.y;
		if (c.w > 0.05) {
			at = vec3(c.x + way.x * (c.z * 1.02 + far * since), up * since - 0.5 * pull * since * since, c.y + way.y * (c.z * 1.02 + far * since));
			v = vec3(way.x * far, up - pull * since, way.y * far);
			big = 0.8 + own.z;
			bright = 1.0;
			warm = 0.35;
			out_ = vec3(way.x, 0.2, way.y);
		}
	} else {
		// Off her sides, straight down from where it let go.
		float s = own.x * 1501.5;
		float f = clamp(s / gap + 1.0, 0.0, 62.0);
		int i = int(f);
		float much = mix(runs[i], runs[i + 1], f - float(i));
		float lasts = 1.4 + 1.9 * own.y;
		float n = now / lasts + own.x * 23.0;
		float since = fract(n) * lasts;
		if (much > 0.04 + 0.9 * roll(floor(n) + own.x * 57.0) * own.z) {
			vec3 middle;
			mat3 turn;
			frame_at(s, middle, turn);
			vec3 down = normalize(vec3(0.0, -1.0, 0.0) + turn[2] * turn[2].y + vec3(0.0001, 0.0, 0.0));
			float side = (own.z - 0.5) * 2.9;
			out_ = down * cos(side) + cross(turn[2], down) * sin(side);
			at = middle + out_ * thick_at(own.x) * unit;
			if (at.y > 4.0) {
				vec3 go = -turn[2] * fast * 0.20 + out_ * 4.0;
				at += vec3(go.x, 0.0, go.z) * since * exp(-since * 0.45) + vec3(0.0, -0.5 * pull * since * since, 0.0);
				v = vec3(go.x * 0.5, -pull * since, go.z * 0.5);
				big = 0.7 + 0.9 * own.y;
				bright = 0.9;
				warm = 0.55 * exp(-since * 0.7);
			} else {
				at.y = -500.0;
			}
		}
	}
	if (at.y > -400.0 && at.y < sea_swell(at.xz) - 0.4) { at.y = -500.0; }
	float off = distance(at, CAMERA_POSITION_WORLD);
	// Seen from close by they're drops, from far off whole gushes. Round, hardly longer than wide.
	float wide = clamp(off * 0.0026, 0.018, 0.80) * big;
	vec3 along = normalize(v);
	vec3 to = normalize(CAMERA_POSITION_WORLD - at);
	vec3 side_ = normalize(cross(along, to) + vec3(0.0001, 0.0, 0.0));
	float long = wide * (1.0 + min(length(v) * 0.022, 1.1));
	q = VERTEX.xy * 2.0;
	to_side = side_;
	to_tip = along;
	vec3 p = at + side_ * VERTEX.x * 2.0 * wide + along * VERTEX.y * 2.0 * long;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	out_ = normalize(out_ + vec3(0.0, 0.001, 0.0));
	bright *= smoothstep(1.2, 3.0, off);
}

void fragment() {
	float d = length(q);
	if (d > 1.0 || bright < 0.02) { discard; }
	// A little ball: its own light side and dark side.
	vec3 n = normalize(out_ * 0.5 + to_side * q.x + to_tip * q.y + INV_VIEW_MATRIX[2].xyz * sqrt(max(1.0 - d * d, 0.0)));
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	ALBEDO = water_light(n, eye, 0.85, warm * 0.6);
	ALPHA = bright * mix(0.55, 0.95, smoothstep(1.0, 0.5, d));
}
