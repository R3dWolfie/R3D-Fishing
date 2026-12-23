shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// Glimmers that answer the echo shell. They show through rock and dark water.
uniform float age = 0.0;
uniform float stays = 14.0;
varying vec4 tone;
varying float strength;

void vertex() {
	float mine = age - INSTANCE_CUSTOM.x;
	float pop = smoothstep(0.0, 0.25, mine);
	float pulse = 0.82 + 0.18 * sin(TIME * 3.1 + INSTANCE_CUSTOM.y * 6.28);
	strength = pop * smoothstep(0.0, 1.5, stays - age) * (0.75 + 0.6 * exp(-mine * 2.2));
	tone = COLOR;
	vec4 at = VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	// Never smaller than a few pixels, so far ones can still be seen.
	float size = max(0.75, -at.z * 0.045) * pulse * (1.0 + 0.8 * exp(-max(mine, 0.0) * 4.0));
	at.xy += VERTEX.xy * size;
	POSITION = PROJECTION_MATRIX * at;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 q = abs(p);
	float star = max(0.0, 1.0 - min(q.x * 7.0 + q.y * 1.2, q.x * 1.2 + q.y * 7.0));
	float core = smoothstep(0.26, 0.10, r);
	float halo = pow(max(0.0, 1.0 - r), 2.4) * 0.45;
	float ring = smoothstep(0.07, 0.0, abs(r - 0.52)) * 0.45;
	ALBEDO = mix(tone.rgb, vec3(1.0, 1.0, 0.94), core * 0.7);
	ALPHA = clamp(star * 0.8 + core + halo + ring, 0.0, 1.0) * strength;
}
