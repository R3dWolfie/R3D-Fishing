shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

global uniform float wave_time;
global uniform float daylight;
varying vec2 shape;
varying vec3 world;
varying float phase;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	phase = root.x * 0.13 + root.z * 0.19;
	root.xz += vec2(sin(phase * 9.1), cos(phase * 7.6)) * 1.9;
	vec2 heading = CAMERA_POSITION_WORLD.xz - root.xz;
	vec2 side = vec2(heading.y, -heading.x) / max(length(heading), 0.001);
	shape = vec2(VERTEX.x, -VERTEX.y / 11.0);
	world = root + vec3(0.0, VERTEX.y, 0.0);
	world.xz += side * (0.26 + shape.y * 1.6) * VERTEX.x;
	world.xz += vec2(0.44, -0.29) * -VERTEX.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	float width = pow(max(0.0, 1.0 - abs(shape.x)), 2.0);
	float length_fade = smoothstep(0.0, 0.16, shape.y) * (1.0 - smoothstep(0.22, 1.0, shape.y));
	float distance = length(world - CAMERA_POSITION_WORLD);
	float edge = smoothstep(1.0, 4.0, distance) * (1.0 - smoothstep(8.0, 13.0, distance));
	float shimmer = 0.7 + 0.3 * sin(wave_time * 0.65 + phase);
	ALBEDO = vec3(0.47, 0.88, 0.83);
	ALPHA = width * length_fade * edge * daylight * shimmer * 0.16;
}
