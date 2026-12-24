shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
// A scrap of foam behind a ship. It lies on the water and goes up and down with it, and its
// edge is torn. For ships further off than the rings on the water reach (SeaRipples).
global uniform float wave_time;
global uniform float daylight;
#include "sea_level.gdshaderinc"
varying float own;

void vertex() {
	own = fract(float(INSTANCE_ID) * 0.618);
	VERTEX.y = sea_high(VERTEX.xz) + 0.05;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p) + 0.75 * (sea_noise(p * 2.2 + own * 40.0) - 0.5) + 0.35 * (sea_noise(p * 5.5 - own * 30.0) - 0.5);
	float torn = 1.0 - smoothstep(0.42, 0.62, r);
	torn *= 0.55 + 0.45 * smoothstep(0.25, 0.60, sea_noise(p * 4.0 + own * 90.0));
	ALBEDO = vec3(0.90, 0.96, 0.97) * mix(0.16, 1.0, daylight);
	ALPHA = torn * 0.72;
}
