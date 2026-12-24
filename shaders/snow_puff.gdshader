shader_type spatial;
render_mode cull_back, unshaded, shadows_disabled;
// Crumbs of snow that fly up and come down again. INSTANCE_CUSTOM: which way (xyz) and since when (w).
// Nothing runs per crumb: the shared wind clock moves them.
global uniform vec4 wind;
global uniform float daylight;
varying float left;

void vertex() {
	float age = wind.w - INSTANCE_CUSTOM.w;
	float size = length(MODEL_MATRIX[0].xyz);
	float life = 0.55 + 0.75 * fract(size * 191.7);
	float t = age / life;
	left = t < 0.0 || t > 1.0 ? 0.0 : (1.0 - t * t) * smoothstep(0.0, 0.06, t);
	vec3 way = INSTANCE_CUSTOM.xyz * (1.0 - exp(-2.2 * max(age, 0.0))) / 2.2 + vec3(wind.x * 0.25 * age * age, -2.6 * age * age, wind.y * 0.25 * age * age);
	VERTEX = VERTEX * left + way / max(size, 0.0001);
}

void fragment() {
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	vec3 c = mix(vec3(0.58, 0.68, 0.86), vec3(0.93, 0.96, 1.0), smoothstep(-0.8, 0.5, up));
	ALBEDO = c * mix(0.16, 1.0, daylight);
}
