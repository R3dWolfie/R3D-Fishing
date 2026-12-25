shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// The little gold star over the best ones in a bed. It always faces whoever looks, and bobs.

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float own = at.x * 3.1 + at.z * 2.3;
	at.y += 0.018 * sin(TIME * 1.9 + own);
	float size = length(MODEL_MATRIX[0].xyz) * (1.0 + 0.07 * sin(TIME * 2.7 + own));
	float lean = 0.13 * sin(TIME * 1.3 + own);
	vec2 v = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * VERTEX.xy * size;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 toward = INV_VIEW_MATRIX[2].xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + right * v.x + up * v.y + toward * VERTEX.z * size, 1.0);
}

void fragment() {
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}
