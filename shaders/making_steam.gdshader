shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

global uniform float wave_time;
instance uniform float simmer = 0.0;
varying float opacity;
varying float mist;

void vertex() {
	vec3 center = CUSTOM0.xyz;
	vec3 edge = VERTEX - center;
	float mode = floor(CUSTOM0.w);
	mist = 1.0 - step(1.5, mode);
	float seed = fract(CUSTOM0.w);
	float f = fract(wave_time * (0.52 + seed * 0.34) + seed * 8.1);
	float sway = sin(wave_time * 3.0 + seed * 28.0);
	if (mode < 1.5) {
		center += vec3(f * (0.12 + 0.21 * sway), f * (0.43 + 0.25 * simmer), f * (-0.06 + seed * 0.14));
		VERTEX = center + edge * mix(0.59, 1.43, f);
		opacity = sin(f * 3.14159) * mix(0.17, 0.30, simmer);
	} else if (mode < 2.5) {
		VERTEX = center + vec3(0.0, 0.035 * f, 0.0) + edge * (0.4 + 0.65 * f);
		opacity = smoothstep(0.06, 0.34, f) * (1.0 - smoothstep(0.77, 1.0, f)) * mix(0.25, 0.78, simmer);
	} else {
		VERTEX += vec3(0.010 * sway, 0.006 * sin(wave_time * 4.5 + seed * 9.5), 0.009 * cos(wave_time * 2.5 + seed * 18.0));
		opacity = 0.96;
	}
}

void fragment() {
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.63);
	ALPHA = opacity * mix(1.0, edge, mist);
}
