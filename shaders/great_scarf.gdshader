shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// The loose end of a scarf in a strong wind. UV.y runs from the neck to the fringe.
uniform vec4 dye : source_color = vec4(0.54, 0.39, 0.79, 1.0);
uniform float blow = 1.0;
global uniform float wave_time;

void vertex() {
	float free = UV.y;
	float wave = sin(free * 9.0 - wave_time * 27.0) * 0.6 + sin(free * 15.0 - wave_time * 41.0) * 0.4;
	VERTEX.y += wave * 0.085 * free * blow;
	VERTEX.x += sin(free * 7.0 - wave_time * 19.0) * 0.05 * free;
	NORMAL = normalize(vec3(0.0, 1.0, -0.8 * cos(free * 9.0 - wave_time * 27.0) * free));
}

void fragment() {
	// Two stripes near the end, and a fringe.
	float stripe = step(abs(UV.y - 0.76), 0.035) + step(abs(UV.y - 0.88), 0.035);
	if (UV.y > 0.95 && fract(UV.x * 5.0) > 0.62) { discard; }
	ALBEDO = mix(dye.rgb, vec3(0.96, 0.92, 0.84), stripe * 0.8);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
