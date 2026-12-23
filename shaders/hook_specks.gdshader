shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Specks in the water around the camera by the hook. They stay where they are in the sea
// while the camera moves: each one has a spot in a box that repeats in every direction.
global uniform float wave_time;
uniform vec3 tone : source_color = vec3(0.8, 1.0, 0.95);
uniform float much = 0.7;
const float BOX = 4.6;
varying float seen;

vec3 pick(float n) {
	return fract(sin(vec3(n * 12.9898, n * 78.233, n * 37.719) + 4.1) * 43758.5453);
}

void vertex() {
	vec3 seed = pick(float(INSTANCE_ID) + 1.0);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 at = seed * BOX;
	at.y -= wave_time * (0.05 + 0.07 * seed.x);
	at.xz += 0.35 * sin(wave_time * (0.2 + 0.2 * seed.y) + seed.zx * 6.283);
	vec3 off = mod(at - eye, BOX) - BOX * 0.5;
	float far = length(off);
	seen = smoothstep(0.3, 0.9, far) * (1.0 - smoothstep(BOX * 0.32, BOX * 0.5, far));
	// Never smaller than a dot of the little picture, or they would come and go.
	float size = far * (0.017 + 0.013 * seed.z);
	vec3 world = eye + off + INV_VIEW_MATRIX[0].xyz * VERTEX.x * size + INV_VIEW_MATRIX[1].xyz * VERTEX.y * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	ALBEDO = tone;
	ALPHA = seen * much * (1.0 - smoothstep(0.38, 0.5, length(UV - 0.5)));
}
