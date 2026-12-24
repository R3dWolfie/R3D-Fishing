shader_type canvas_item;
render_mode blend_disabled;
// Step 3, small: which way light and dark run, as three numbers that can be blurred.
uniform sampler2D from : filter_linear, repeat_disable;
uniform vec2 px;

float tone(vec2 at) {
	float l = 0.0;
	float n = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			vec2 o = vec2(float(x), float(y)) * 2.0;
			float w = exp(-dot(o, o) / 18.0);
			l += textureLod(from, at + o * px, 0.0).a * w;
			n += w;
		}
	}
	return l / n;
}

void fragment() {
	float gx = tone(UV + vec2(px.x, 0.0)) - tone(UV - vec2(px.x, 0.0));
	float gy = tone(UV + vec2(0.0, px.y)) - tone(UV - vec2(0.0, px.y));
	COLOR = vec4(vec3(gx * gx, gx * gy + 0.0, gy * gy) * 100.0, 1.0);
}
