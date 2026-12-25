shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Wet planks: dark where the water has soaked in, with a few puddles that mirror the morning. It dries from
// the edges inwards.
uniform float wet = 1.0;
uniform vec2 ends = vec2(-61.5, -50.0);
varying vec3 at;

float hash_(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise_(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_(i), hash_(i + vec2(1.0, 0.0)), f.x), mix(hash_(i + vec2(0.0, 1.0)), hash_(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Nothing over the gaps between the planks.
	float plank = abs(fract((-28.5 - 0.25 - at.z) / 0.5 + 0.5) - 0.5) * 0.5;
	if (plank > 0.222) { discard; }
	float n = noise_(at.xz * vec2(1.3, 0.9)) * 0.65 + noise_(at.xz * 4.1) * 0.35;
	// It was pushed along here: wettest in the middle, and thinner towards the land.
	float across = 1.0 - smoothstep(0.55, 1.45, abs(at.x) + (n - 0.5) * 0.9);
	float along = 1.0 - smoothstep(-1.6, 0.0, at.z - ends.y + (n - 0.5) * 1.6);
	float much = across * along * smoothstep(1.05 - 1.05 * wet, 1.25 - 1.05 * wet, 0.35 + n);
	float pool = smoothstep(0.60, 0.70, noise_(at.xz * vec2(0.95, 1.6) + 7.3) + 0.10 * across) * across * along * smoothstep(0.25, 0.8, wet);
	if (much + pool < 0.02) { discard; }
	ALBEDO = mix(vec3(0.050, 0.034, 0.024), vec3(0.030, 0.045, 0.055), pool);
	ROUGHNESS = mix(0.42, 0.04, pool);
	SPECULAR = 0.6;
	ALPHA = clamp(much * 0.66 + pool * 0.35, 0.0, 0.85);
}
