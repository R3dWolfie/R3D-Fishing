shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, unshaded;
// The same glass as the Walnut's bubble, for a bubble of any size.
uniform vec3 middle = vec3(0.0);
uniform vec3 radii = vec3(1.0);
varying vec3 dome;

void vertex() {
	dome = (VERTEX - middle) / radii;
}

void fragment() {
	vec3 shell = normalize(dome);
	float rim = pow(max(0.0, 1.0 - abs(dot(normalize(NORMAL), VIEW))), 2.6);
	float shine = pow(max(0.0, dot(shell, normalize(vec3(-0.60, 0.74, -0.32)))), 26.0);
	vec3 reflected = normalize(VIEW + vec3(-0.55, 0.68, 0.0));
	float glint = pow(max(0.0, dot(normalize(NORMAL), reflected)), 23.0);
	vec3 teal = vec3(0.16, 0.55, 0.52);
	vec3 sky = vec3(0.74, 0.95, 0.88);
	ALBEDO = mix(teal, sky, min(1.0, rim * 0.85 + shine * 0.65 + glint * 0.80));
	ALPHA = FRONT_FACING ? 0.20 + rim * 0.52 + shine * 0.18 + glint * 0.19 : 0.04 + rim * 0.12;
}
