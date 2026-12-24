shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
// A small cloud of breath on a cold morning: it swells, rises and fades in about a second.
global uniform vec4 wind;
global uniform float wind_steps_time;
instance uniform float born = -100.0;
varying float fade;

void vertex() {
	float age = wind_steps_time - born;
	fade = age < 0.0 ? 0.0 : (1.0 - smoothstep(0.2, 1.5, age)) * smoothstep(0.0, 0.12, age);
	VERTEX *= 0.7 + age * 1.1;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(wind.x * wind.z * 0.2, 0.12, wind.y * wind.z * 0.2)) * age;
}

void fragment() {
	if (fade < 0.01) { discard; }
	ALBEDO = vec3(0.93, 0.95, 1.0);
	ALPHA = fade * 0.40 * smoothstep(0.05, 0.95, dot(normalize(NORMAL), VIEW));      // no hard edge
}
