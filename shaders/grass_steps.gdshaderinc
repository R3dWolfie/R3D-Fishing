global uniform sampler2D wind_steps : filter_nearest, repeat_disable;
global uniform float wind_steps_time;

vec2 grass_step(vec3 root) {
	ivec2 cell = ivec2(floor(root.xz / 0.8)) & ivec2(63);
	vec4 last = texelFetch(wind_steps, cell, 0);
	vec2 away = root.xz - last.xz;
	float distance = length(away);
	float fade = 1.0 - smoothstep(0.06, 0.8, wind_steps_time - last.w);
	return away / max(distance, 0.1) * 0.57 * fade
		* (1.0 - smoothstep(0.2, 0.8, distance)) * (1.0 - smoothstep(0.35, 0.9, abs(root.y - last.y)));
}
