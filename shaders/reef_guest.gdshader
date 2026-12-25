shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Small fish that come to look in at a window or to eat at a feeder. Each one knows its
// spot, and the clock moves it: it drifts, looks, darts off and comes back.
global uniform float wave_time;
global uniform float daylight;
// x: its own number, y: how far it wanders, z: 0 at a window, 1 round a feeder, w: size
varying vec3 where;

float hash(float n) { return fract(sin(n * 91.7) * 4375.3); }

void vertex() {
	float own = INSTANCE_CUSTOM.x;
	float t = wave_time * (0.32 + 0.2 * hash(own)) + own * 60.0;
	float trip = fract(t * 0.09);
	vec3 at;
	vec3 way;
	if (INSTANCE_CUSTOM.z > 0.5) {
		float a = own * 6.283 + wave_time * (0.5 + 0.3 * hash(own + 2.0)) * (hash(own + 5.0) > 0.25 ? 1.0 : -1.0);
		float turn = hash(own + 5.0) > 0.25 ? 1.0 : -1.0;
		float r = INSTANCE_CUSTOM.y * (0.55 + 0.45 * sin(t * 0.8 + own * 9.0));
		at = vec3(cos(a) * r, sin(t * 0.7) * 0.45 + (hash(own + 1.0) - 0.4) * 1.1, sin(a) * r);
		way = normalize(vec3(-sin(a) * turn, 0.25 * cos(t * 0.7), cos(a) * turn));
	} else {
		// Local -Z looks in at the glass.
		float off = smoothstep(0.72, 0.80, trip) * (1.0 - smoothstep(0.92, 1.0, trip));
		at = vec3(sin(t * 0.9) * INSTANCE_CUSTOM.y, sin(t * 0.63 + 2.0) * 0.3, cos(t * 0.5) * 0.22 + off * 2.4);
		float side = clamp(cos(t * 0.9), -1.0, 1.0);
		way = normalize(vec3(side * 1.1, 0.12 * cos(t * 0.63), -0.75));
		if (trip > 0.72 && trip < 0.86) { way = normalize(vec3(side, 0.1, 1.4)); }
	}
	vec3 left = normalize(cross(vec3(0.0, 1.0, 0.0), way));
	vec3 up = cross(way, left);
	float size = INSTANCE_CUSTOM.w;
	float wag = sin(wave_time * (7.0 + 4.0 * hash(own + 3.0)) + own * 40.0) * 0.22 * smoothstep(-0.1, 0.55, VERTEX.z) * VERTEX.z;
	vec3 v = VERTEX * size;
	VERTEX = at + left * (v.x + wag * size) + up * v.y - way * v.z;
	NORMAL = normalize(left * NORMAL.x + up * NORMAL.y - way * NORMAL.z);
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (0.12 + 0.12 * (1.0 - daylight));
}
