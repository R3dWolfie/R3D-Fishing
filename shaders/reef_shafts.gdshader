shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Light that falls through the waves in long slanted beams. Each is a card that turns to you,
// with a few soft streaks of different widths in it that wander, come and go.
global uniform float wave_time;
global uniform float daylight;
uniform vec2 slant = vec2(0.44, -0.29);        // metres aside for each metre down, from the sun
uniform vec3 tone : source_color = vec3(0.62, 0.95, 0.86);
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
#include "hull_dry.gdshaderinc"
varying vec2 shape;
varying vec3 world;
varying float phase;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	phase = fract(sin(dot(floor(root.xz * 0.1), vec2(12.9898, 78.233))) * 43758.5453) * 6.283;
	root.xz += vec2(sin(phase * 9.1), cos(phase * 7.6)) * 3.6;
	vec2 heading = CAMERA_POSITION_WORLD.xz - root.xz;
	vec2 side = vec2(heading.y, -heading.x) / max(length(heading), 0.001);
	float down = -VERTEX.y * 1.5;                      // the mesh is 11 long
	shape = vec2(VERTEX.x, -VERTEX.y / 11.0);
	world = root - vec3(0.0, down, 0.0);
	world.xz += side * (0.7 + shape.y * 2.3) * VERTEX.x;
	world.xz += slant * down;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	if (in_hull(world)) { discard; }
	float x = shape.x;
	float t = wave_time;
	float streak = 0.55 + 0.45 * sin(x * 5.0 + phase + t * 0.31);
	streak *= 0.55 + 0.45 * sin(x * 11.0 - phase * 2.0 - t * 0.23 + shape.y * 1.5);
	streak += 0.35 * pow(clamp(0.5 + 0.5 * sin(x * 19.0 + phase * 3.0 + t * 0.4), 0.0, 1.0), 4.0);
	float width = max(0.0, 1.0 - x * x);
	width *= width;
	float long_ = smoothstep(0.0, 0.10, shape.y) * pow(clamp(1.0 - shape.y, 0.0, 1.0), 1.5);
	float distance = length(world - CAMERA_POSITION_WORLD);
	float near = smoothstep(1.5, 7.0, distance) * (1.0 - smoothstep(20.0, 33.0, distance));
	float pulse = 0.55 + 0.45 * sin(t * 0.42 + phase * 1.7);
	// Soft where it meets the ground, or it ends in a hard line.
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float clear_ = smoothstep(0.0, 1.6, -there.z / there.w + VERTEX.z);
	ALBEDO = tone;
	ALPHA = width * long_ * near * streak * pulse * clear_ * daylight * 0.30;
}
