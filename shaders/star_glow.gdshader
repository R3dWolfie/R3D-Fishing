shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Stars. Each is a small square that's turned to us and drawn round, never smaller than a pixel,
// so it neither flickers with bare eyes nor turns into a square in a telescope.
uniform float glow_strength = 2.0;       // 0 by day
uniform float rows = 300.0;              // of real pixels in the picture, before it's blown up
uniform float near_ = 0.0;               // 1 through a telescope: rays, and a softer middle
varying float bright;
varying vec2 at;
varying float beat;

void vertex() {
	vec3 d = normalize(mat3(MODEL_MATRIX) * VERTEX);
	float pixel = 2.0 / (PROJECTION_MATRIX[1][1] * rows);
	float wide = mix(0.0016, 0.0052, COLOR.a);
	float drawn = max(wide, pixel * 0.54);
	// What's smaller than a pixel is dimmer instead.
	bright = mix(0.45, 1.25, COLOR.a) * min(1.0, 0.35 + 0.65 * wide / drawn);
	bright *= smoothstep(0.015, 0.16, d.y);                          // lost in the haze low down
	beat = fract(sin(dot(VERTEX.xz, vec2(12.9898, 78.233))) * 43758.5453);
	bright *= 1.0 + 0.16 * sin(TIME * (1.6 + 2.2 * beat) + beat * 40.0) * (0.4 + 0.6 * COLOR.a);
	at = UV;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float far = length(VERTEX);
	vec3 world = CAMERA_POSITION_WORLD + d * far + (right * UV.x + up * UV.y) * drawn * far * mix(1.0, 3.2, near_);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	if (bright * glow_strength < 0.01) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
}

void fragment() {
	float r = length(at) * mix(1.0, 3.2, near_);
	float core = 1.0 - smoothstep(0.55, 1.0, r);
	float glow = near_ * (exp(-r * 1.7) * 0.42 + 0.34 * exp(-abs(at.x * at.y) * 110.0) * exp(-r * 1.0) * COLOR.a);
	float edge = 1.0 - smoothstep(0.35, 0.98, length(at));
	float lit = (core + glow) * mix(1.0, edge, near_);
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * lit * bright * glow_strength * 0.62;
}
