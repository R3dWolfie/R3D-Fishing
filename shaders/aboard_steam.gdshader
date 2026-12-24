shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;
// Steam over a kettle on board. All kettles of a ship are one mesh: CUSTOM0 is the middle of a puff
// in the ship's space and when it rises, CUSTOM1.x how big the kettle is. It goes straight up, also
// when the ship leans.

global uniform vec3 homely_sky;
varying float fade;

void vertex() {
	float rise = fract(homely_sky.x * 0.42 + CUSTOM0.w);
	float size = sin(rise * PI);
	vec3 up = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
	VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * size * (0.40 + rise * 0.76);
	VERTEX += up * rise * 0.52 * CUSTOM1.x;
	VERTEX.x += sin(rise * 5.0 + CUSTOM0.w * 9.0) * 0.12 * rise * CUSTOM1.x;
	fade = size * 0.36;
}

void fragment() {
	ALBEDO = vec3(1.0, 0.93, 0.84);
	ALPHA = fade * pow(clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.6);
}
