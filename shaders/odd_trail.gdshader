shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;
// Where a snail has been: a wet, silvery line that glitters. UV.x is how far along it is in metres,
// UV.y goes across from 0 to 1. Only what it has done so far is there.
instance uniform float so_far = 0.0;

float rnd(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	float across = abs(UV.y - 0.5) * 2.0;
	float edge = 0.72 + 0.20 * sin(UV.x * 5.3) * sin(UV.x * 2.1 + 1.0);
	float here = (1.0 - smoothstep(edge - 0.12, edge, across)) * smoothstep(0.0, 0.25, so_far - UV.x) * smoothstep(0.0, 0.3, UV.x);
	vec2 grid = vec2(UV.x * 9.0, UV.y * 3.0);
	vec2 cell = floor(grid);
	vec2 spot = fract(grid) - 0.5 - 0.3 * vec2(rnd(cell + 1.0) - 0.5, rnd(cell + 2.0) - 0.5);
	float dot_ = 1.0 - smoothstep(0.02, 0.20, abs(spot.x) * abs(spot.y) * 9.0 + 0.35 * length(spot));
	float glint = step(0.62, rnd(cell)) * dot_ * pow(0.5 + 0.5 * sin(TIME * (1.0 + 2.0 * rnd(cell + 3.0)) + 40.0 * rnd(cell + 7.0)), 5.0);
	float rim = smoothstep(edge - 0.42, edge - 0.14, across);
	ALBEDO = vec3(0.80, 0.93, 1.0);
	ROUGHNESS = 0.12;
	SPECULAR = 0.9;
	EMISSION = vec3(0.80, 0.92, 1.0) * (glint * 1.2 + 0.10 * rim);
	ALPHA = here * clamp(0.10 + 0.20 * rim + glint, 0.0, 0.95);
}
