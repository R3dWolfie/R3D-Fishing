shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

global uniform vec3 homely_sky;
global uniform vec4 wind;
instance uniform vec4 homely_motion;
varying float fade;

void vertex() {
	float rise = fract(homely_sky.x * 0.19 + CUSTOM0.w + homely_motion.y * 0.27);
	vec3 center = CUSTOM0.xyz;
	VERTEX = center + (VERTEX - center) * mix(0.34, 1.4, rise);
	VERTEX.y += rise * 0.91;
	VERTEX.xz += (0.11 * vec2(sin(CUSTOM0.w * 31.0), cos(CUSTOM0.w * 24.0)) + wind.xy * wind.z * 0.26) * rise;
	fade = sin(rise * PI) * 0.17;
}

void fragment() {
	float cotton = pow(clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.65);
	ALBEDO = vec3(1.0, 0.92, 0.82);
	ALPHA = fade * cotton * mix(0.6, 1.0, clamp(homely_sky.z, 0.0, 1.0));
}
