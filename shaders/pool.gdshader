shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never, specular_disabled;
// The still water surface in caves and under pod hatches.
global uniform float wave_time;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float z = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float thick = max(0.0, length(behind.xyz / behind.w) - length(VERTEX));
	vec2 p = floor(world.xz * 3.0) / 3.0;
	float ripple = sin(p.x * 2.3 + wave_time * 1.4) * sin(p.y * 2.7 - wave_time * 1.1) + 0.5 * sin((p.x + p.y) * 4.1 + wave_time * 2.0);
	float edge = 1.0 - smoothstep(0.0, 0.3, thick);
	vec3 c = mix(vec3(0.05, 0.28, 0.36), vec3(0.2, 0.62, 0.68), smoothstep(0.75, 1.2, ripple) * 0.6);
	ALBEDO = mix(c, vec3(0.8, 0.95, 0.95), edge * 0.8);
	ROUGHNESS = 0.4;
	EMISSION = c * 0.10;
	ALPHA = clamp(0.45 + 0.45 * (1.0 - exp(-thick * 0.35)) + edge * 0.4, 0.0, 0.95);
}
