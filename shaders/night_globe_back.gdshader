shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// The inside of the Night globe's glass: a night sky that's a little lighter at the sand.
varying float up;

void vertex() {
	up = normalize(VERTEX).y;
}

void fragment() {
	vec3 low = vec3(0.045, 0.115, 0.235);
	vec3 high = vec3(0.012, 0.022, 0.075);
	ALBEDO = mix(low, high, smoothstep(-0.7, 0.8, up));
}
