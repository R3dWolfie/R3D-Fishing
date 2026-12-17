shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
global uniform float wave_time;
global uniform float daylight;
uniform bool steam = true;
varying vec2 cloud;
varying float phase;

void vertex() {
	vec2 across = vec2(cos(CUSTOM0.w), sin(CUSTOM0.w));
	cloud = vec2(dot(VERTEX.xz - CUSTOM0.xz, across), VERTEX.y);
	phase = CUSTOM0.w;
	float swell = sin(wave_time * 0.68 + phase);
	VERTEX.x += sin(wave_time * 0.34 + VERTEX.y * 1.6 + phase) * (steam ? 0.42 : 0.81);
	VERTEX.y = max(0.03, VERTEX.y + swell * 0.27);
}

void fragment() {
	float climb = fract(wave_time * (steam ? 0.23 : 0.085) + phase * 0.39);
	float drift = sin(climb * 6.283 + phase) * 0.26;
	vec2 p = vec2((cloud.x - drift) * 1.33, cloud.y - (0.34 + climb * 1.15));
	float fade = (1.0 - smoothstep(0.19, 0.76, length(p))) * sin(climb * 3.14159);
	float wisps = 0.77 + 0.23 * sin(cloud.x * 6.1 + cloud.y * 4.7 - wave_time * 1.2);
	ALBEDO = COLOR.rgb * (0.67 + daylight * 0.33);
	ALPHA = fade * wisps * (steam ? 0.28 : 0.19);
}
