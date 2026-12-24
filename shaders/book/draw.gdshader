shader_type canvas_item;
render_mode blend_disabled;
// Step 5, the drawing: washes of colour that don't quite keep inside the lines, strokes that
// follow the shapes, ink, and a loose edge on paper.
uniform sampler2D from : filter_linear, repeat_disable;
uniform sampler2D lines : filter_linear, repeat_disable;
uniform vec2 px;
uniform float seed = 1.0;
uniform vec3 paper = vec3(0.965, 0.938, 0.880);

float roll(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(roll(i), roll(i + vec2(1.0, 0.0)), f.x), mix(roll(i + vec2(0.0, 1.0)), roll(i + vec2(1.0, 1.0)), f.x), f.y);
}

// The mean of a grain along the way a pencil goes: streaks.
float stroke(vec2 at, float shift, int steps) {
	float sum = cloud(at / px / 1.5 + shift);
	float n = 1.0;
	for (int side = 0; side < 2; side++) {
		vec2 here = at;
		float sgn = side == 0 ? 1.0 : -1.0;
		for (int i = 0; i < steps; i++) {
			vec2 way = textureLod(lines, here, 0.0).rg * 2.0 - 1.0;
			here += sgn * normalize(way + vec2(0.00001)) * 1.4 * px;
			sum += cloud(here / px / 1.5 + shift);
			n += 1.0;
		}
	}
	return clamp((sum / n - 0.5) * 3.6 + 0.5, 0.0, 1.0);
}

void fragment() {
	vec2 at = UV / px;
	float s1 = stroke(UV, seed * 17.0, 18);
	float s2 = stroke(UV, seed * 31.0 + 90.0, 10);
	// The hand isn't quite steady.
	vec2 wob = vec2(cloud(at / 60.0 + 3.0) - 0.5, cloud(at / 60.0 + 45.0) - 0.5) * 5.0 + vec2(cloud(at / 16.0 + 14.0) - 0.5, cloud(at / 16.0 + 76.0) - 0.5) * 1.4;
	vec4 wash = textureLod(from, UV + wob * 1.1 * px, 0.0);
	vec3 grey = vec3(dot(wash.rgb, vec3(0.3333)));
	vec3 col = clamp(grey + (wash.rgb - grey) * 1.12, 0.0, 1.0);
	float grain = cloud(at / 2.4 + 8.0);
	col *= 1.0 + 0.20 * (s1 - 0.5) + 0.10 * (cloud(at / 90.0 + 11.0) - 0.5) + 0.10 * (grain - 0.5);
	vec4 l = textureLod(lines, UV, 0.0);
	float light = textureLod(from, UV, 0.0).a;
	float dark = clamp(0.62 - light, 0.0, 1.0);
	float hatch = clamp((dark * 1.5 - s2) * 2.2 + 0.05, 0.0, 1.0) * clamp(dark * 3.0, 0.0, 1.0);
	col *= 1.0 - 0.34 * hatch;
	col += clamp((s1 - 0.84) * 4.0, 0.0, 1.0) * clamp(light * 1.6 - 0.3, 0.0, 1.0) * clamp(1.0 - l.b * 1.6, 0.0, 1.0) * 0.10 * vec3(1.0, 0.97, 0.88);
	float ink = 0.0;
	float n = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			float w = x == 0 && y == 0 ? 2.0 : 1.0;
			ink += textureLod(lines, UV + (wob * 0.45 + vec2(float(x), float(y)) * 0.8) * px, 0.0).a * w;
			n += w;
		}
	}
	ink = clamp(ink / n * (0.55 + 0.75 * cloud(at / 40.0 + 13.0)) * 1.25, 0.0, 1.0);
	col = mix(col, vec3(0.13, 0.12, 0.16), 0.86 * ink);
	// Paper round it.
	vec3 sheet = paper * (1.0 - 0.05 * (grain - 0.5));
	vec2 size = 1.0 / px;
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y) * 0.72);
	float inside = smoothstep(0.0, 1.0, clamp((edge - 0.020 - 0.030 * cloud(at / 110.0 + 21.0) - 0.012 * (s1 - 0.5)) / 0.016, 0.0, 1.0));
	COLOR = vec4(clamp(mix(sheet, col, inside), 0.0, 1.0), 1.0);
}
