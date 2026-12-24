shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx, shadows_disabled, depth_draw_never;
// The warm puddle on Crumpet's back: clear, with slow rings from the middle.
global uniform float wave_time;
global uniform float daylight;
varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX.y += 0.012 * sin(VERTEX.x * 4.1 + wave_time * 1.3) + 0.010 * sin(VERTEX.z * 5.3 - wave_time * 1.7);
}

void fragment() {
	float r = length(at.xz);
	float ring = sin(r * 13.0 - wave_time * 1.5 + 0.8 * sin(at.x * 3.0 + wave_time * 0.4));
	float light = smoothstep(0.86, 1.0, ring) * 0.35;
	float edge = smoothstep(0.72, 1.0, r / 1.34);
	vec3 c = mix(vec3(0.30, 0.66, 0.63), vec3(0.62, 0.90, 0.84), edge * 0.8 + light);
	ALBEDO = c;
	ROUGHNESS = 0.18;
	SPECULAR = 0.5;
	ALPHA = clamp(0.50 + light * 0.4 + edge * 0.12, 0.0, 1.0);
}
