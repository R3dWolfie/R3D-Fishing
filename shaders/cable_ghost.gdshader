shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled, depth_draw_never;
// The cable you're about to hang, and the rings on the ends it can go to.
// Sags like the real cable, and a soft beat runs along it towards the far end.
uniform vec4 tone : source_color = vec4(1.0, 0.82, 0.42, 1.0);
uniform float sag = 0.0;
uniform float strength = 0.6;
uniform float rings = 0.0;

varying float along;

void vertex() {
	along = VERTEX.x;
	float span = length(MODEL_MATRIX[0].xyz);
	// The same sag as the real cable, though this one is drawn thicker.
	VERTEX.y -= sag * min(0.74, span * 0.07) * 4.0 * along * (1.0 - along) / max(0.01, length(MODEL_MATRIX[1].xyz));
}

void fragment() {
	float beat = 0.78 + 0.22 * sin(TIME * 4.2 - along * 20.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float bubble = mix(0.22, 1.0, rim) * (0.86 + 0.14 * sin(TIME * 3.0));
	ALBEDO = mix(tone.rgb * beat, COLOR.rgb * (0.9 + 0.3 * rim), rings);
	ALPHA = strength * mix(beat, bubble * COLOR.a, rings);
}
