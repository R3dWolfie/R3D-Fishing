// Shared by the ground and the caves: the paint, and where rooms have been dug.
uniform sampler2D dug : filter_nearest, repeat_disable;
uniform sampler2D doors : filter_nearest, repeat_disable;   // which sides of a room are open, as bits

vec2 cell_hash(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

vec3 srgb(float r, float g, float b) {
	return pow(vec3(r, g, b) / 255.0, vec3(2.2));
}

// Two dug stretches per 3 m column: from.x to .y and .z to .w
bool is_dug(vec3 w) {
	ivec2 c = ivec2(floor(w.xz / 3.0 + 0.5)) + 168;
	vec4 d = texelFetch(dug, c, 0);
	if ((w.y > d.x && w.y < d.y) || (w.y > d.z && w.y < d.w)) { return true; }
	// The last bit of rock in front of an opening goes too.
	vec2 f = w.xz / 3.0 - floor(w.xz / 3.0 + 0.5);
	bool along_x = abs(f.x) > abs(f.y);
	float edge = 0.5 - max(abs(f.x), abs(f.y));
	if (edge > 0.27) { return false; }
	ivec2 to = along_x ? ivec2(f.x > 0.0 ? 1 : -1, 0) : ivec2(0, f.y > 0.0 ? 1 : -1);
	// Sides are numbered +x, +z, -x, -z; we need the neighbour's side facing us.
	int side = along_x ? (f.x > 0.0 ? 2 : 0) : (f.y > 0.0 ? 3 : 1);
	int open = int(texelFetch(doors, c + to, 0).r * 255.0 + 0.5);
	if ((open >> side & 1) == 0) { return false; }
	d = texelFetch(dug, c + to, 0);
	return (w.y > d.x && w.y < d.y) || (w.y > d.z && w.y < d.w);
}

vec3 ground_paint(float y, float up, float k) {
	vec3 c;
	if (y > 1.5 && up > 0.8) {
		c = mix(srgb(127.0, 179.0, 79.0), srgb(148.0, 196.0, 92.0), k);
	} else if (y > -2.0) {
		c = mix(srgb(236.0, 214.0, 160.0), srgb(244.0, 226.0, 180.0), k);
	} else {
		float deep = smoothstep(8.0, 45.0, -y);
		c = mix(srgb(211.0, 197.0, 148.0), srgb(91.0, 106.0, 134.0), deep);
		c = mix(c, srgb(109.0, 127.0, 134.0), k * 0.3);
	}
	if (up < 0.72) {
		c = mix(srgb(138.0, 127.0, 120.0), srgb(77.0, 84.0, 112.0), smoothstep(4.0, 40.0, -y));
		c = mix(c, srgb(109.0, 102.0, 112.0), k * 0.4);
	}
	return c;
}
