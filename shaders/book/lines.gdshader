shader_type canvas_item;
render_mode blend_disabled;
// Step 4: rg which way a pencil would go here, b how sure that is, a where ink goes.
uniform sampler2D slope : filter_linear, repeat_disable;
uniform sampler2D from : filter_linear, repeat_disable;
uniform vec2 px;

void fragment() {
	vec3 t = vec3(0.0);
	float n = 0.0;
	for (int x = -4; x <= 4; x++) {
		for (int y = -4; y <= 4; y++) {
			vec2 at = vec2(float(x), float(y)) * 4.6;
			float w = exp(-dot(at, at) / 162.0);
			t += textureLod(slope, UV + at * px, 0.0).rgb * w;
			n += w;
		}
	}
	t /= n * 100.0;
	float turn = 0.5 * atan(2.0 * t.g, t.r - t.b) + 1.5707963;
	float sure = sqrt((t.r - t.b) * (t.r - t.b) + 4.0 * t.g * t.g) / (t.r + t.b + 0.000001);
	float much = clamp((t.r + t.b) * 9000.0, 0.0, 1.0) * sure;
	vec2 way = vec2(cos(turn), sin(turn));
	if (way.x < 0.0) {
		way = -way;
	}
	// Where nothing says otherwise the strokes lie a little aslant, like everybody's.
	way = normalize(way * much + vec2(0.985, -0.17) * (1.0 - much) + vec2(0.00001));
	// Ink where it's darker than round about, in light and in colour.
	vec4 thin = vec4(0.0);
	vec4 wide = vec4(0.0);
	float a = 0.0;
	float b = 0.0;
	for (int x = -4; x <= 4; x++) {
		for (int y = -4; y <= 4; y++) {
			vec2 at = vec2(float(x), float(y));
			vec4 c = textureLod(from, UV + at * 1.5 * px, 0.0);
			float v = exp(-dot(at, at) * 2.25 / 16.8);
			wide += c * v;
			b += v;
			if (abs(at.x) < 2.5 && abs(at.y) < 2.5) {
				float w = exp(-dot(at, at) / 2.42);
				thin += textureLod(from, UV + at * px, 0.0) * w;
				a += w;
			}
		}
	}
	vec4 d = wide / b - thin / a;
	float ink = clamp((d.a - 0.014) * 30.0, 0.0, 1.0);
	ink = max(ink, 0.7 * clamp(((d.r - d.b) - 0.014) * 30.0, 0.0, 1.0));
	ink = max(ink, 0.7 * clamp(((d.g - d.r) - 0.014) * 30.0, 0.0, 1.0));
	COLOR = vec4(way * 0.5 + 0.5, much, ink);
}
