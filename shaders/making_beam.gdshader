shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

varying float along;

void vertex() {
	along = clamp(-VERTEX.y, 0.0, 1.0);
}

void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fade = smoothstep(0.0, 0.19, along);
	ALBEDO = mix(vec3(0.75, 0.57, 0.26), vec3(1.0, 0.80, 0.48), along);
	ALPHA = fade * (0.027 + 0.080 * pow(face, 0.57)) * (0.54 + 0.67 * along);
}
