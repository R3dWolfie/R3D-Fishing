shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// A soft glow round every bulb of the ferris wheel. It looks at us, and from far out at sea it never
// gets smaller than a few dots, so the wheel stays a ring of lights.

uniform float lit = 0.0;
varying vec3 tint;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float far = length(CAMERA_POSITION_WORLD - at);
	float wide = 0.36 + 0.0055 * far;
	tint = COLOR.rgb * INSTANCE_CUSTOM.x * mix(1.0, 0.62, smoothstep(0.0, 60.0, far));
	VERTEX = (INV_VIEW_MATRIX * vec4((VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(VERTEX.xy * wide, 0.06), 1.0)).xyz;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	if (r > 1.0) { discard; }
	ALBEDO = tint * (pow(1.0 - r, 2.6) * 0.5 + 0.9 * smoothstep(0.22, 0.0, r)) * lit;
	FOG = vec4(0.0);
}
