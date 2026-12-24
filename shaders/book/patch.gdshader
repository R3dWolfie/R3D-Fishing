shader_type canvas_item;
render_mode blend_disabled;
// Step 2: flat, calm patches of colour. Each spot takes the calmest of nine places round it, and
// gets back a little of the crispness it had.
uniform sampler2D from : filter_linear, repeat_disable;
uniform sampler2D calm : filter_linear, repeat_disable;
uniform vec2 px;

void fragment() {
	vec4 best = textureLod(calm, UV, 0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		vec4 c = textureLod(calm, UV + vec2(cos(a), sin(a)) * 4.2 * px, 0.0);
		if (c.a < best.a) {
			best = c;
		}
	}
	vec3 near = vec3(0.0);
	vec3 wide = vec3(0.0);
	float n = 0.0;
	float m = 0.0;
	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			vec2 at = vec2(float(x), float(y));
			float w = exp(-dot(at, at) / 2.9);
			near += textureLod(from, UV + at * px, 0.0).rgb * w;
			n += w;
			float v = exp(-dot(at, at) * 9.0 / 50.0);
			wide += textureLod(from, UV + at * 3.0 * px, 0.0).rgb * v;
			m += v;
		}
	}
	vec3 out_ = clamp(best.rgb + 0.45 * (near / n - wide / m), 0.0, 1.0);
	COLOR = vec4(out_, dot(out_, vec3(0.3, 0.59, 0.11)));
}
