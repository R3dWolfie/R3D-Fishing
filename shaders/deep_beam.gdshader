shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// The pale light that falls down the middle of the Well. It fades with distance by
// itself, so it can be seen a little further than the haze would let it.
global uniform float wave_time;
varying vec3 where;

void vertex() {
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), VIEW)), 2.2);
	float along = UV.y;
	float away = length(VERTEX);
	// Finer threads of light wander round inside it.
	float a = UV.x * 6.2831853;
	float drift = 0.5 + 0.3 * sin(a * 5.0 + wave_time * 0.21 + where.y * 0.012) + 0.2 * sin(a * 11.0 - wave_time * 0.33);
	ALBEDO = mix(vec3(1.0, 0.93, 0.72), vec3(0.62, 0.86, 0.95), along);
	ALPHA = edge * drift * 0.034 * (1.0 - smoothstep(0.55, 1.0, along)) * smoothstep(0.0, 0.04, along)
		* (1.0 - smoothstep(55.0, 105.0, away)) * smoothstep(1.0, 9.0, away);
}
