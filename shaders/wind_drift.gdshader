shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "wind.gdshaderinc"

uniform int kind = 0;
global uniform float daylight;
varying float fade;
varying float tint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	tint = INSTANCE_CUSTOM.y;
	vec3 center = root;
	vec2 size = vec2(0.11, 0.065);
	float angle = 0.0;
	if (kind == 2) {
		bool sheltered = INSTANCE_CUSTOM.a > 0.5;
		float age = fract(wind.w * 0.31 + UV2.x + INSTANCE_CUSTOM.x);
		float rise = age * (sheltered ? 1.0 : 2.0);
		float push = sheltered ? 0.0 : wind_strength(root, wind.w - age * 1.8);
		center.xz += wind.xy * (age * age * push * 1.8) + vec2(sin(age * 7.0), cos(age * 7.0)) * age * 0.14;
		center.y += rise;
		size = vec2(0.21 + 1.02 * age);
		fade = smoothstep(0.0, 0.15, age) * (1.0 - smoothstep(0.34, 1.0, age)) * 0.19;
	} else {
		float age = fract(wind.w * 0.24 + INSTANCE_CUSTOM.x);
		float push = wind_gust(root.xz, wind.w - age * 4.0);
		float speed = (0.7 + 1.6 * push) * (0.65 + wind.z);
		fade = smoothstep(0.30, 0.84, push) * sin(age * 3.141593);
		vec2 side = vec2(-wind.y, wind.x);
		center.xz += wind.xy * (age * speed * 4.0) + side * sin(age * 5.0 + tint * 6.28) * 0.28;
		if (kind == 1) {
			center.y += 0.13 + 0.18 * sin(age * 3.141593);
			size = vec2(1.15, 0.14) * (0.65 + age * 0.75);
			fade *= 0.23;
		} else {
			center.y += 0.33 + sin(age * 3.141593) * (0.8 + 1.4 * tint);
			angle = age * 13.0 + tint * 6.28;
			size *= (0.7 + 0.5 * tint) * vec2(1.0, 0.3 + 0.7 * abs(cos(age * 16.0 + tint * 6.28)));
			fade *= 0.76;
		}
	}
	vec2 point = (UV - 0.5) * size;
	point = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * point;
	vec3 off = INV_VIEW_MATRIX[0].xyz * point.x + INV_VIEW_MATRIX[1].xyz * point.y;
	VERTEX = wind_local(MODEL_MATRIX, center - root + off);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float edge = 1.0 - smoothstep(0.20, 1.0, dot(p, p));
	vec3 color = mix(vec3(0.32, 0.43, 0.10), vec3(0.89, 0.56, 0.60), step(0.53, tint));
	if (kind == 1) {
		color = vec3(0.69, 0.49, 0.29);
	} else if (kind == 2) {
		// Unlit, so it gets darker with the evening by itself. A pale puff looked like a second moon.
		color = mix(vec3(0.055, 0.06, 0.085), vec3(0.37, 0.34, 0.31), smoothstep(0.16, 0.8, daylight));
	}
	ALBEDO = color;
	ALPHA = edge * fade;
}
