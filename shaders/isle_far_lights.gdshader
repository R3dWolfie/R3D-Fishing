shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// The same lamps from across the water: soft dots that never get smaller than you can see.
// INSTANCE_CUSTOM: its turn, how big, the phase of its twinkle.

instance uniform float since = -1.0;
instance uniform float shine = 0.0;
varying float bright;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to_us = CAMERA_POSITION_WORLD - at;
	float far = length(to_us);
	float lit = smoothstep(INSTANCE_CUSTOM.x * 4.0, INSTANCE_CUSTOM.x * 4.0 + 0.45, since) * shine;
	bright = lit * smoothstep(8.0, 30.0, far) * (0.90 + 0.10 * sin(TIME * 1.3 + INSTANCE_CUSTOM.z * 20.0));
	float wide = INSTANCE_CUSTOM.y * (0.42 + 0.0085 * far) * step(0.001, lit);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at + to_us / max(far, 0.1) * 0.5 + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * wide, 1.0)).xyz;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	if (r > 1.0) { discard; }
	float soft = pow(1.0 - r, 2.2);
	ALBEDO = COLOR.rgb * (soft * 0.50 + 1.3 * smoothstep(0.26, 0.04, r)) * bright;
	FOG = vec4(0.0);
}
