shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The sun. It's turned flat to the picture and always as big, so it's round wherever it stands in it;
// the engine's own is part of the sky and gets as tall as an egg towards the edge. It lies behind
// everything, and the sea is drawn over it when it goes down.
const float HALO = 6.5;                  // how far the shine goes, in suns
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float wide = 0.05;               // half of it, as far as it's away
uniform vec3 core : source_color = vec3(1.0);
uniform vec3 shine : source_color = vec3(1.0);
uniform float strong = 1.0;
varying vec2 from_middle;

void vertex() {
	vec3 middle = mat3(VIEW_MATRIX) * normalize(to_sun);
	from_middle = UV * 2.0 - 1.0;
	POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	if (middle.z < -0.05) {
		vec4 at = PROJECTION_MATRIX * vec4(middle, 1.0);
		at.xy += from_middle * vec2(1.0, -1.0) * wide * HALO * vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]) * at.w;
		POSITION = vec4(at.xy, 0.0000001 * at.w, at.w);
	}
}

void fragment() {
	float far = length(from_middle) * HALO;
	float edge = max(fwidth(far), 0.02);
	float disc = 1.0 - smoothstep(1.0 - edge, 1.0 + edge, far);
	float out_ = clamp((far - 1.0) / (HALO - 1.0), 0.0, 1.0);
	float glow = 0.52 * pow(1.0 - out_, 2.6);
	ALBEDO = mix(shine, core * 1.15, disc);
	ALPHA = strong * max(disc, glow);
}
