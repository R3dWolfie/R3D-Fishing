shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;
// Steam in the barrel, off somebody who just came out of it, and smoke from the pipe.
// INSTANCE_CUSTOM.x is each puff's own number. `steam`: how much, how high it goes, how wide, how
// fast.
global uniform float wave_time;
global uniform float daylight;
global uniform vec4 wind;
instance uniform vec4 steam = vec4(0.0, 1.0, 1.0, 0.2);
instance uniform float outside = 0.0;            // 1 where the wind gets at it
varying float fade;

void vertex() {
	float n = INSTANCE_CUSTOM.x;
	float rise = fract(wave_time * steam.w * (0.75 + 0.5 * fract(n * 3.7)) + n * 7.31);
	float a = n * 40.0;
	VERTEX *= mix(0.30, 1.0, sqrt(rise)) * mix(0.7, 1.15, fract(n * 5.3));
	VERTEX.y += rise * steam.y;
	float away = steam.z * (0.15 + 0.85 * smoothstep(0.0, 0.8, rise));
	VERTEX.xz += vec2(sin(a + rise * 1.4), cos(a * 1.7 + rise) * (1.0 + 0.9 * (1.0 - outside))) * away;
	VERTEX.xz += wind.xy * outside * rise * rise * 0.9;
	fade = sin(rise * PI) * steam.x * smoothstep(0.0, 0.05, steam.x);
}

void fragment() {
	float cotton = pow(clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.6);
	ALBEDO = vec3(1.0, 0.97, 0.93) * mix(0.30, 1.0, daylight);
	// Right in front of our eyes it's only mist.
	ALPHA = fade * cotton * smoothstep(0.25, 1.1, length(VERTEX));
}
