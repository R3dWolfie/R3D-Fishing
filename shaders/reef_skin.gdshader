shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, unshaded;
// The skin of water in a sea door. It wobbles, shines like a soap bubble, and rings run
// out from where somebody just slipped through.
global uniform float wave_time;
global uniform float daylight;
instance uniform float touched = -100.0;
varying vec2 disc;
varying float high;

void vertex() {
	disc = VERTEX.xy;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	float r = length(VERTEX.xy);
	float hold = 1.0 - smoothstep(0.55, 1.0, r);
	float since = wave_time - touched;
	float ring = since >= 0.0 && since < 3.0 ? sin(r * 13.0 - since * 11.0) * exp(-since * 1.7) * 0.16 : 0.0;
	VERTEX.z += hold * (0.05 * sin(wave_time * 1.7 + VERTEX.x * 3.0) + 0.045 * sin(wave_time * 1.3 + VERTEX.y * 3.6) + ring);
}

void fragment() {
	float r = length(disc);
	float ang = atan(disc.y, disc.x);
	float film = 0.5 + 0.5 * sin(r * 9.0 - wave_time * 0.8 + sin(ang * 3.0 + wave_time * 0.5) * 1.3);
	vec3 soap = mix(vec3(0.45, 0.86, 0.86), vec3(0.97, 0.78, 0.86), film);
	soap = mix(soap, vec3(1.0, 0.95, 0.72), smoothstep(0.75, 1.0, sin(ang * 2.0 + r * 4.0 + wave_time * 0.4)));
	float rim = smoothstep(0.45, 1.0, r);
	float lit = mix(0.42, 1.0, clamp(daylight, 0.0, 1.0));
	ALBEDO = soap * lit;
	ALPHA = 0.16 + 0.34 * rim + 0.10 * film * rim;
	ALPHA *= CAMERA_POSITION_WORLD.y > 0.1 ? exp(min(high, 0.0) * 0.55) : 1.0;
}
