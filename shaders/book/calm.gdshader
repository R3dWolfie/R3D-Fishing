shader_type canvas_item;
render_mode blend_disabled;
// Drawing, step 1: every spot with the mean of what's round it, and in alpha how restless it is there.
uniform sampler2D from : filter_linear, repeat_disable;
uniform vec2 px;                 // one pixel of the drawing

void fragment() {
	vec3 mean = vec3(0.0);
	vec3 square = vec3(0.0);
	float all = 0.0;
	for (int x = -4; x <= 4; x++) {
		for (int y = -4; y <= 4; y++) {
			vec2 at = vec2(float(x), float(y)) * 1.7;
			float w = exp(-dot(at, at) / 19.0);
			vec3 c = textureLod(from, UV + at * px, 0.0).rgb;
			mean += c * w;
			square += c * c * w;
			all += w;
		}
	}
	mean /= all;
	COLOR = vec4(mean, dot(square / all - mean * mean, vec3(1.0)));
}
