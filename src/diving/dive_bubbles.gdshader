shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
global uniform float wave_time;
uniform float rise = 1.4;
uniform float spread = 0.5;
uniform vec4 tint : source_color = vec4(0.72, 0.94, 0.93, 1.0);
instance uniform bool coral = false;
instance uniform float offset = 0.0;
varying float life;
void vertex() {
	life = fract(wave_time * 0.62 + CUSTOM0.w);
	VERTEX *= (0.6 + life * 0.8);
	VERTEX += CUSTOM0.xyz * (0.14 + spread * life) + vec3(sin(life * 8.0 + CUSTOM0.w * 21.0) * 0.08, life * rise, 0.0);
}
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	ALBEDO = tint.rgb;
	float cadence = mod(wave_time + offset, 12.0);
	float burst = coral ? smoothstep(0.0, 0.45, cadence) * (1.0 - smoothstep(2.6, 3.6, cadence)) : 1.0;
	ALPHA = burst * tint.a * (0.12 + 0.66 * rim) * (1.0 - smoothstep(0.7, 1.0, life));
}
