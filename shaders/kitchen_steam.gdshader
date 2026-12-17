shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

global uniform float kitchen_time;
instance uniform vec4 steam_pose; // seed, starting heat, heat clock origin, end of fire
instance uniform float steam_strength = 1.0;
varying float fade;

void vertex() {
	float heat = max(0.0, steam_pose.y + min(kitchen_time, steam_pose.w) - steam_pose.z);
	float rise = fract(kitchen_time * 0.63 + CUSTOM0.w + steam_pose.x);
	float size = sin(rise * PI);
	VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * size * (0.40 + rise * 0.76);
	VERTEX.y += rise * 0.46;
	VERTEX.x += sin(rise * 5.0 + CUSTOM0.w * 9.0) * 0.12 * rise;
	fade = size * 0.33 * steam_strength * smoothstep(0.8, 3.8, heat) * step(kitchen_time, steam_pose.w + 0.7);
}

void fragment() {
	ALBEDO = vec3(1.0, 0.89, 0.74);
	ALPHA = fade * pow(clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.6);
}
