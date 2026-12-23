shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, depth_test_disabled, blend_mix;
// "Your planks are in here": a soft golden column over a chest, seen through walls so you
// can walk up to it, and fainter the nearer you are.
global uniform float wave_time;
varying vec2 at;
varying float far;

void vertex() {
	at = UV;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 away = CAMERA_POSITION_WORLD - root;
	far = length(away);
	// Always turned to whoever looks.
	float turn = atan(away.x, away.z);
	VERTEX = vec3(VERTEX.x * cos(turn), VERTEX.y, -VERTEX.x * sin(turn));
}

void fragment() {
	float across = 1.0 - abs(at.x * 2.0 - 1.0);
	float up = 1.0 - at.y;
	float beam = pow(across, 1.6) * pow(max(1.0 - up, 0.0), 1.2) * (0.72 + 0.14 * sin(wave_time * 2.4));
	// Little lights drift up in it.
	vec2 cell = vec2(at.x * 5.0, up * 7.0 - wave_time * 0.7);
	vec2 id = floor(cell);
	float pick = fract(sin(dot(id, vec2(12.9, 78.2))) * 43758.5);
	float dot_ = smoothstep(0.22, 0.0, length(fract(cell) - vec2(0.3 + 0.4 * pick, 0.5))) * step(0.55, pick);
	float glow = beam + dot_ * across * (1.0 - up) * 1.3;
	ALBEDO = mix(vec3(1.0, 0.66, 0.16), vec3(1.0, 0.93, 0.62), clamp(glow, 0.0, 1.0));
	ALPHA = clamp(glow * 1.15, 0.0, 0.92) * smoothstep(0.5, 2.2, far);
}
