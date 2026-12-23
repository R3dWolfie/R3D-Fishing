shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// A woven rug of any size. The mesh is one metre square; INSTANCE_CUSTOM is both paints, the
// pattern, its own number and 2 when something is over it.
#include "season.gdshaderinc"

uniform vec4 dyes[32] : source_color;
uniform float wet = 0.0;
uniform vec4 preview = vec4(-1.0);

varying flat vec3 main_tone;
varying flat vec3 trim_tone;
varying flat vec2 size;
varying flat vec2 way;          // 1,0 when it's longer from side to side
varying flat float look;
varying flat float over;
varying vec2 at;
varying vec2 where;

vec3 linear(vec3 c) {
	return pow(c, vec3(2.2));
}

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	vec4 info = preview.x >= 0.0 ? preview : INSTANCE_CUSTOM;
	int both = int(info.x + 0.5);
	int main_dye = both & 31;
	int trim_dye = both / 32;
	main_tone = trim_dye > 0 ? dyes[trim_dye - 1].rgb : linear(vec3(0.886, 0.443, 0.373));
	trim_tone = main_dye > 0 && main_dye != trim_dye ? dyes[main_dye - 1].rgb : linear(vec3(0.42, 0.68, 0.66));
	look = info.y;
	over = floor(mod(info.w / 2.0, 2.0));
	size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	at = VERTEX.xz * size;
	way = size.x >= size.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 cream = linear(vec3(0.984, 0.933, 0.824));
	// u runs along the rug, v across it.
	vec2 half_size = way.x > 0.5 ? size * 0.5 : size.yx * 0.5;
	vec2 p = way.x > 0.5 ? at : at.yx;
	float aa = max(length(dFdx(p)), length(dFdy(p))) * 0.7;
	float end = half_size.x - abs(p.x);
	float side = half_size.y - abs(p.y);
	// Fringe at both ends.
	if (end < 0.09) {
		float strand = abs(fract(p.y / 0.055 + 0.25 * sin(p.x * 40.0)) - 0.5);
		if (strand > 0.34 && aa < 0.03) { discard; }
	}
	float edge = min(end - 0.09, side);
	vec3 c = cream;
	int style = int(look + 0.5);
	if (style == 0) {
		// Wide stripes, evenly fitted.
		float n = max(3.0, round(half_size.x * 2.0 / 0.42));
		float s = floor((p.x / (half_size.x * 2.0) + 0.5) * n);
		c = mod(s, 2.0) < 0.5 ? main_tone : cream;
		c = mod(s, 4.0) == 3.0 ? trim_tone : c;
	} else if (style == 1) {
		// Diamonds down the middle.
		float n = max(1.0, round(half_size.x * 2.0 / 0.8));
		float step_by = half_size.x * 2.0 / n;
		float q = abs(fract(p.x / step_by + 0.5 * mod(n, 2.0)) - 0.5) * step_by;
		float d = (abs(q - step_by * 0.5) + abs(p.y) * step_by * 0.5 / max(half_size.y - 0.2, 0.2)) - step_by * 0.44;
		c = mix(main_tone, cream, smoothstep(-aa, aa, d));
		c = mix(trim_tone, c, smoothstep(-aa, aa, d + step_by * 0.17));
		c = mix(cream, c, smoothstep(-aa, aa, d + step_by * 0.3));
	} else if (style == 2) {
		// Waves.
		float w = abs(fract((p.y + 0.07 * sin(p.x * 7.0)) / 0.36) - 0.5) * 0.36;
		c = mix(main_tone, cream, smoothstep(-aa, aa, w - 0.075));
		c = mix(trim_tone, c, smoothstep(-aa, aa, abs(w - 0.13) - 0.016));
	} else if (style == 3) {
		// Oval rings, like a braided mat.
		float r = half_size.y - min(side, end);
		vec2 q = vec2(max(0.0, abs(p.x) - (half_size.x - half_size.y)), p.y);
		r = length(q);
		float ring = floor(r / 0.16);
		c = mod(ring, 3.0) == 0.0 ? cream : (mod(ring, 3.0) == 1.0 ? main_tone : trim_tone);
		c *= 0.93 + 0.07 * step(0.5, fract(atan(q.y, q.x) * r * 3.2 + p.x * 5.0));
	} else if (style == 4) {
		// Little shells all over.
		vec2 g = vec2(0.34, 0.3);
		float row = floor(p.y / g.y);
		vec2 q = vec2(mod(p.x + row * g.x * 0.5, g.x) - g.x * 0.5, fract(p.y / g.y) * g.y - 0.09);
		float fan = length(q) - 0.105;
		c = mix(cream, main_tone, smoothstep(-aa, aa, max(fan, -q.y - 0.045)));
		float rib = abs(fract(atan(q.x, q.y + 0.05) / 0.42) - 0.5) * 0.42 * length(q + vec2(0.0, 0.05));
		c = mix(c, trim_tone, (1.0 - smoothstep(0.006, 0.01 + aa, rib)) * (1.0 - smoothstep(-aa, aa, max(fan + 0.012, -q.y - 0.035))));
	} else {
		// Plain, with three thin lines at each end.
		c = main_tone;
		float l = end - 0.34;
		c = mix(cream, c, smoothstep(0.018, 0.022 + aa, abs(l)));
		c = mix(cream, c, smoothstep(0.018, 0.022 + aa, abs(l - 0.09)));
		c = mix(trim_tone, c, smoothstep(0.018, 0.022 + aa, abs(l - 0.18)));
	}
	// A border, then the weave.
	if (style != 3) {
		c = mix(trim_tone, c, smoothstep(-aa, aa, edge - 0.075));
		c = mix(cream, c, smoothstep(-aa, aa, abs(edge - 0.095) - 0.018));
	}
	if (end < 0.09) { c = cream * 0.92; }
	float fine = 1.0 - smoothstep(0.004, 0.016, aa);
	c *= 1.0 - 0.13 * fine * step(0.5, fract(p.x / 0.03 + 0.5 * step(0.5, fract(p.y / 0.03)))) ;
	c *= 0.95 + 0.08 * hash2(floor(where * 3.0));
	c *= COLOR.rgb;
	c *= 1.0 - 0.12 * (1.0 - smoothstep(0.0, 0.05, min(side, end)));
	if (season_snow > 0.01 && over < 0.5) {
		c = mix(c, SEASON_SNOW, 0.5 * min(season_snow, 1.0) * smoothstep(0.35, 0.75, hash2(floor(where * 7.0)) * 0.3 + 0.55));
	}
	ALBEDO = c * (1.0 - 0.3 * wet * (1.0 - over));
	ROUGHNESS = 1.0;
}
