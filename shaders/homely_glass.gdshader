shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, unshaded;

varying vec3 local_at;

void vertex() {
	local_at = VERTEX;
}

void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	float across = local_at.x + local_at.y * 0.53 + local_at.z * 0.73;
	float bands = smoothstep(0.85, 0.97, cos(across * 5.2 + VIEW.x * 1.6));
	float glint = bands * (0.064 + 0.19 * edge);
	ALBEDO = mix(pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * vec3(0.45, 0.81, 0.84), vec3(0.78, 0.96, 0.91), 0.67 * edge + glint);
	ALPHA = 0.138 + 0.37 * edge + glint;
}
