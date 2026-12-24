shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, cull_disabled;
// Laid over the boats of that night: how warm wood and leaf are from the string of lanterns above them.
uniform float now = 0.0;
uniform float gone = -1.0;
varying vec3 here;

void vertex() { here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz; }

void fragment() {
	float rim = 0.65 + 0.35 * clamp(dot(NORMAL, normalize(vec3(0.0, 0.8, 0.6))), 0.0, 1.0);
	ALBEDO = COLOR.rgb * COLOR.rgb * vec3(1.0, 0.50, 0.18) * 0.42 * rim * smoothstep(4.4, 6.4, now) * (1.0 - smoothstep(9.0, 11.0, gone));
	FOG = vec4(0.0);
}
