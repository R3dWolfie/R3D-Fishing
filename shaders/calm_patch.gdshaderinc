// One place at sea where the water lies still as glass and mirrors the sky. src/world/calm_patch.gd
// sets it and says the same for boats and swimmers. With none of it (w is 0) it costs one comparison.
global uniform vec4 sea_calm;           // x and z of its middle, how far it reaches, how much of it there is
global uniform vec4 sea_calm_low;       // x, z, which way, how much: where the water is a little darker
global uniform vec4 sea_calm_glim;      // how bright, and how far open

// 1 in the still water, 0 outside. The edge isn't a circle drawn with a compass.
float calm_at(vec2 at) {
	if (sea_calm.w <= 0.0) { return 0.0; }
	vec2 d = at - sea_calm.xy;
	float a = atan(d.y, d.x);
	float r = length(d) / sea_calm.z + 0.045 * sin(a * 3.0 + 0.7) + 0.030 * sin(a * 5.0 - 1.9);
	return sea_calm.w * (1.0 - smoothstep(0.72, 1.04, r));
}

// Where one looks to when the look goes on under the water, that far down.
vec2 calm_below(vec2 at, vec3 to_eye, float down) {
	return at - to_eye.xz * down / sqrt(max(1.77 - dot(to_eye.xz, to_eye.xz), 0.05));
}

vec2 calm_turned(vec2 p) {
	vec2 d = p - sea_calm_low.xy;
	float c = cos(sea_calm_low.z);
	float s = sin(sea_calm_low.z);
	return vec2(d.x * c + d.y * s, d.y * c - d.x * s);
}

// How much of the sky is missing in the water there.
float calm_dark(vec2 at, vec3 to_eye) {
	if (sea_calm_low.w <= 0.0) { return 0.0; }
	vec2 q = calm_turned(calm_below(at, to_eye, 4.0)) / vec2(38.0, 30.0);
	float a = atan(q.y, q.x);
	float r = length(q) + 0.07 * sin(a * 2.0 + 0.4) + 0.05 * sin(a * 3.0 - 1.1) + 0.025 * sin(a * 7.0 + 2.0);
	return sea_calm_low.w * (1.0 - smoothstep(0.58, 1.10, r));
}

vec3 calm_glim(vec2 at, vec3 to_eye, float dot_) {
	if (sea_calm_glim.x <= 0.0) { return vec3(0.0); }
	vec2 q = calm_turned(calm_below(at, to_eye, 2.6));
	const vec3 ROW[5] = {vec3(-3.3, 23.6, 0.72), vec3(-1.9, 23.2, 0.80), vec3(0.15, 23.9, 1.0), vec3(2.0, 23.3, 0.78), vec3(3.2, 23.7, 0.70)};
	float sum = 0.0;
	// One looks along the water, so a round dot is drawn long: this makes it round again.
	float flat_ = clamp(abs(to_eye.y), 0.05, 1.0);
	vec2 along = normalize(calm_turned(sea_calm_low.xy + to_eye.xz) + vec2(0.0001));
	for (int i = 0; i < 5; i++) {
		vec2 d = q - ROW[i].xy;
		float far = dot(d, along) * flat_;
		float side = dot(d, vec2(-along.y, along.x));
		float open_ = max(sea_calm_glim.y, 0.04);
		float r = length(vec2(side, far / open_));
		float size_ = max(0.060 * ROW[i].z, dot_ * 0.55);
		float halo = 0.10 * exp(-r / (min(size_, 0.12) * 2.0)) * open_ * smoothstep(5.0, 1.0, length(d));
		sum += ROW[i].z * ((1.0 - smoothstep(size_ * 0.55, size_ * 1.25, r)) + halo) * smoothstep(0.0, 0.25, sea_calm_glim.y);
	}
	return vec3(1.0, 0.68, 0.36) * sum * sea_calm_glim.x * 0.9;
}
