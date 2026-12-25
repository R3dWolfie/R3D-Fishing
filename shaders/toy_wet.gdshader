shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_schlick_ggx, shadows_disabled;
// Wet spots: the trail of the tin snail and the prints of whoever got their feet watered.
// INSTANCE_CUSTOM: when it got wet, how long it stays, how round it is. Dries from the edge inwards.
global uniform float wave_time;
varying vec2 at;
varying float left;

void vertex() {
	at = VERTEX.xz * 2.0;
	left = clamp(1.0 - (wave_time - INSTANCE_CUSTOM.r) / max(INSTANCE_CUSTOM.g, 0.1), 0.0, 1.0);
	VERTEX *= step(0.001, left) * smoothstep(0.0, 0.4, wave_time - INSTANCE_CUSTOM.r + 0.05);
}

void fragment() {
	float r = length(at);
	float rim = mix(0.25, 1.0, smoothstep(0.0, 0.5, left));
	ALBEDO = vec3(0.07, 0.10, 0.09);
	ROUGHNESS = 0.55;
	SPECULAR = 0.15;
	ALPHA = 0.42 * (1.0 - smoothstep(rim * 0.72, rim, r)) * smoothstep(0.0, 0.25, left);
}
