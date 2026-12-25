shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// The Coconut's husk, its white inside and its floor. Fibres run from bow to stern, and
// round holes are left where the windows and the pool are. Takes the same paints and
// patterns as the other hulls (ship_paint.gdshader).
#include "answer.gdshaderinc"
const int HOLES = 10;
uniform vec4 holes[HOLES];               // middle of each, w is how wide
uniform vec3 ways[HOLES];                // the way each one looks out
uniform float fibres = 1.0;              // 0 for the smooth inside
uniform float glow_strength = 2.5;
uniform float panel = -100.0;            // under this the inside is clad with short boards
uniform vec4 panel_tone : source_color = vec4(0.9, 0.7, 0.5, 1.0);
uniform float flat_top = 100.0;          // the husk stops here, the sand lies on it
instance uniform vec4 paint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform vec4 hull_main : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform vec4 hull_trim : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform int pattern = 0;
instance uniform float cut = 1000.0;     // nothing above this: half-built ships
varying vec3 local;
varying vec3 where;

void vertex() {
	local = VERTEX;
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float inside(float d) {
	float w = fwidth(d) * 0.8 + 0.0005;
	return smoothstep(-w, w, d);
}

vec2 cell(vec2 p, float rows) {
	vec2 q = p * rows;
	q.x += 0.5 * mod(floor(q.y), 2.0);
	return fract(q) - 0.5;
}

// The same patterns as on the other ships, a little bigger.
float drawn(int kind, vec2 p) {
	if (kind == 1) {
		return inside(0.22 - abs(fract(p.y * 1.5) - 0.5));
	} else if (kind == 2) {
		return inside(0.21 - length(cell(p, 1.7)));
	} else if (kind == 3) {
		float y = fract(p.y * 1.2 + 0.15 * sin(p.x * 3.0));
		return inside(0.17 - abs(y - 0.5)) + 0.35 * inside(0.05 - abs(y - 0.12));
	} else if (kind == 4) {
		vec2 q = p * vec2(2.0, 2.6);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float r = length(vec2(fract(q.x) - 0.5, fract(q.y) + 0.05));
		return 0.3 * inside(0.42 - r) * smoothstep(0.1, 0.45, r) + inside(0.055 - abs(r - 0.5));
	} else if (kind == 5) {
		vec2 c = cell(p, 1.2);
		float r = 0.30 * mix(0.5, 1.0, pow(abs(cos(atan(c.x, c.y) * 2.5)), 1.6));
		return inside(r - length(c));
	} else if (kind == 6) {
		float y = p.y * 2.4;
		return inside(0.05 - min(fract(y), 1.0 - fract(y))) + 0.22 * mod(floor(y), 2.0);
	}
	return 0.0;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Soft noise that joins up with itself after `round_it` steps.
float rough(vec2 p, float round_it) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float left = mod(i.x, round_it);
	float right = mod(i.x + 1.0, round_it);
	return mix(mix(hash(vec2(left, i.y)), hash(vec2(right, i.y)), f.x), mix(hash(vec2(left, i.y + 1.0)), hash(vec2(right, i.y + 1.0)), f.x), f.y);
}

void fragment() {
	if (local.y > min(cut, flat_top)) { discard; }
	for (int i = 0; i < HOLES; i++) {
		vec3 off = local - holes[i].xyz;
		float along = dot(off, ways[i]);
		if (along > -1.15 && length(off - ways[i] * along) < holes[i].w) { discard; }
	}
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	if (fibres > 0.0) {
		// Long soft hairs, side by side round the hull. They fade out before they'd shimmer.
		float turn = atan(local.y / 2.5, local.x / 3.0) / 6.2831853 + 0.5;
		float far = 1.0 - smoothstep(9.0, 30.0, length(VERTEX));
		float bend = 0.008 * sin(local.z * 1.7 + turn * 18.849556);
		float broad = rough(vec2((turn + bend) * 54.0, local.z * 0.45), 54.0) - 0.5;
		float fine = rough(vec2((turn + bend) * 210.0, local.z * 1.3 + 7.0), 210.0) - 0.5;
		float pole = smoothstep(1.0, 0.86, abs(local.z) / 4.5);
		c *= 1.0 + fibres * (0.42 * broad + 0.40 * fine * far * pole);
	}
	if (local.y < panel) {
		// Upright boards with round shoulders, side by side along the wall.
		float along = (atan(local.x / 2.78, local.z / 4.28) / 6.2831853 + 0.5) * 72.0;
		float one = floor(along);
		float across = abs(fract(along) - 0.5) * 2.0;
		c = panel_tone.rgb * (0.90 + 0.13 * hash(vec2(one, 3.0))) * mix(1.0, 0.60, smoothstep(0.80, 1.0, across));
		c *= mix(0.80, 1.0, smoothstep(-1.15, -0.95, local.y));
	}
	float grain = dot(c, vec3(0.3, 0.59, 0.11));
	float shade = clamp(0.45 + grain * 1.35, 0.0, 1.15);
	if (COLOR.a > 0.99) {
		c = mix(c, paint.rgb * shade, paint.a);
		vec3 base = hull_main.a > 0.0 ? hull_main.rgb * shade : c;
		vec3 second = hull_trim.a > 0.0 ? hull_trim.rgb * shade : mix(hull_main.a > 0.0 ? hull_main.rgb : c, vec3(1.0, 0.93, 0.8), 0.55) * shade;
		float amount = pattern > 0 ? clamp(drawn(pattern, vec2(local.z, 2.6 * atan(abs(local.x) / 3.0, local.y / 2.5))), 0.0, 1.0) : 0.0;
		c = mix(base, second, amount);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength + answer_light(where, c);
}
