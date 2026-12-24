shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// One puff of cloud by night: bright where the moon falls on it, blue below, and warm where she passes.
// Custom: its own number, how wide (in 200 m), two more numbers.
global uniform float wave_time;
global uniform mat4 sea_sky;           // the first column: which way the moon is
uniform vec4 head;                     // where she is, and how bright she shines
uniform float much = 1.0;
varying vec2 seed;
varying float near_;
varying float warm;
varying float lifted;

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	seed = INSTANCE_CUSTOM.xz * 40.0;
	vec3 at = MODEL_MATRIX[3].xyz;
	float wide = INSTANCE_CUSTOM.y * 200.0;
	// Her head pushes it aside, and it stays there a while.
	vec3 off = at - head.xyz;
	float gap = length(off);
	at += off / max(gap, 1.0) * 46.0 * smoothstep(120.0, 20.0, gap);
	at.x += 5.0 * sin(wave_time * 0.05 + seed.x);
	float far = distance(at, CAMERA_POSITION_WORLD);
	near_ = smoothstep(wide * 0.10, wide * 0.75, far);
	// It has to be gone before it passes sideways through our eyes, or it would vanish all at once.
	near_ *= smoothstep(0.0, wide * 0.42, -(VIEW_MATRIX * vec4(at, 1.0)).z);
	warm = head.w * smoothstep(190.0, 30.0, gap);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 p = at + (right * VERTEX.x + up * VERTEX.y * 0.62) * wide;
	lifted = (p.y - at.y) / wide;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	vec2 p = q * 1.7 + seed;
	float lumps = soft(p * 1.6 + wave_time * 0.02) * 0.55 + soft(p * 3.7) * 0.28 + soft(p * 8.0) * 0.17;
	float thick = smoothstep(0.22, 0.95, (1.0 - r) * 1.25 + (lumps - 0.5) * 0.95);
	thick *= smoothstep(1.0, 0.80, r) * near_ * much;
	if (thick < 0.004) { discard; }
	// The moon comes from above and a little from one side.
	float light = clamp(0.42 + 0.75 * lifted + 0.55 * (lumps - 0.5) + 0.18 * q.x, 0.0, 1.0);
	vec3 c = mix(vec3(0.050, 0.075, 0.170), vec3(0.42, 0.50, 0.70), light * light);
	c += vec3(1.0, 0.45, 0.14) * warm * 0.30 * (0.4 + lumps);
	ALBEDO = c;
	ALPHA = clamp(thick * 0.62, 0.0, 1.0);
	FOG = vec4(0.0);
}
