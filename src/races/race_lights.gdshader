shader_type spatial;
render_mode unshaded, cull_disabled, blend_add;

global uniform float wave_time;
instance uniform float course_order = 0.0;
uniform vec4 tint : source_color = vec4(0.50, 0.94, 0.75, 0.65);

void vertex() {
	float ripple = wave_time * 2.3 - dot(MODEL_MATRIX[3].xz, vec2(0.13, 0.08));
	VERTEX.y += 0.06 * sin(ripple);
}

void fragment() {
	ALBEDO = tint.rgb;
	float pulse = 0.73 + 0.27 * sin(wave_time * 3.0);
	float along = fract(wave_time * 0.24 - COLOR.a);
	float chase = 0.24 + 0.76 * pow(1.0 - along, 3.3);
	ALPHA = tint.a * mix(pulse, chase, course_order);
}
