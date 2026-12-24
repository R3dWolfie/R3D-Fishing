shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
// The flame under the balloon: a fat drop that licks upward. `heat` is how far it's open.
instance uniform float heat = 0.15;
instance uniform float beat = 0.0;
varying float up;
varying vec3 out_n;

void vertex() {
	up = VERTEX.y;                      // 0 at the foot, 1 at the tip
	float t = TIME * 9.0 + beat;
	float grow = mix(0.20, 1.0, heat);
	float lick = up * up * (0.10 + 0.05 * heat);
	VERTEX.x = VERTEX.x * mix(0.42, 1.0, heat) + sin(t + up * 5.0) * lick;
	VERTEX.z = VERTEX.z * mix(0.42, 1.0, heat) + cos(t * 0.83 + up * 4.0) * lick;
	VERTEX.y = up * grow * (1.0 + 0.10 * sin(t * 1.7) * heat);
}

void fragment() {
	float face = abs(dot(NORMAL, VIEW));
	vec3 hot = mix(vec3(1.0, 0.86, 0.48), vec3(1.0, 0.42, 0.14), smoothstep(0.15, 0.9, up));
	ALBEDO = hot * (0.45 + 0.65 * pow(face, 1.6));
	ALPHA = smoothstep(0.05, 0.6, face) * (1.0 - smoothstep(0.55, 1.0, up)) * smoothstep(0.0, 0.08, up) * mix(0.45, 0.8, heat);
}
