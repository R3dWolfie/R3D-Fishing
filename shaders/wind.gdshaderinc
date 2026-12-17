// xy is downwind, z is the day's strength, w is world time.
global uniform vec4 wind;
global uniform vec2 wind_clouds;
global uniform float wind_rotor;

float wind_front(vec2 at, float time) {
	return time - dot(vec2(0.819152, -0.573576), at) / 8.0;
}

float wind_gust(vec2 at, float time) {
	float phase = wind_front(at, time);
	return smoothstep(0.16, 0.91, 0.65 * sin(phase * 0.48) + 0.35 * sin(phase * 0.77 + 1.7));
}

float wind_exposure(float y) {
	return 1.0 + 0.23 * (1.0 - smoothstep(2.0, 8.0, y)) + 0.26 * smoothstep(9.0, 25.0, y);
}

float wind_strength(vec3 at, float time) {
	return wind.z * (0.68 + 1.20 * wind_gust(at.xz, time)) * wind_exposure(at.y);
}

vec2 wind_swell(vec3 at) {
	float phase = dot(at.xz, vec2(0.094, -0.061)) - wind.w * 0.72;
	return vec2(sin(phase), 0.55 * cos(phase * 1.24 + at.y * 0.045));
}

vec3 wind_local(mat4 model, vec3 offset) {
	// Props and MultiMeshes can have different scale and yaw.
	mat3 axes = mat3(model);
	vec3 scale_sq = vec3(dot(axes[0], axes[0]), dot(axes[1], axes[1]), dot(axes[2], axes[2]));
	return transpose(axes) * offset / max(scale_sq, vec3(0.000001));
}

vec3 wind_horizontal(mat4 model, vec2 offset) {
	return wind_local(model, vec3(offset.x, 0.0, offset.y));
}
