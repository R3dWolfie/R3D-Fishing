shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// The lamp itself, looking at us: a small bright spot, and for the moment in which the light sweeps over us a
// warm glare all round it.
uniform vec4 tint : source_color = vec4(1.0, 0.90, 0.66, 1.0);
varying float into;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to_us = CAMERA_POSITION_WORLD - at;
	float far = length(to_us);
	into = pow(abs(dot(normalize(to_us), normalize(MODEL_MATRIX[2].xyz))), 400.0) * smoothstep(420.0, 40.0, far);
	float wide = 2.0 + 0.012 * far + into * (10.0 + far * 0.42);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at + to_us / max(far, 0.1) * 2.2 + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * wide, 1.0)).xyz;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	if (r > 1.0) { discard; }
	float soft = pow(1.0 - r, 2.0);
	ALBEDO = tint.rgb * (soft * mix(0.55, 0.85, into) + 1.3 * smoothstep(mix(0.30, 0.10, into), 0.0, r));
	FOG = vec4(0.0);
}
