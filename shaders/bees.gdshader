shader_type spatial;
render_mode diffuse_lambert, shadows_disabled;

global uniform vec3 homely_sky;
uniform vec3 entrance = vec3(0.0, 0.9, 0.62);
uniform vec3 bothered_head = vec3(0.0);
uniform bool grumpy = false;
uniform bool smoking = false;
varying float smoke;
varying float wisp;

mat2 spin(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

void vertex() {
	float t = homely_sky.x;
	float i = float(INSTANCE_ID);
	float lap = fract(t * (0.14 + 0.017 * mod(i, 4.0)) + i * 0.2472);
	float flight = smoothstep(0.06, 0.43, lap) * (1.0 - smoothstep(0.51, 0.94, lap));
	vec3 target = INSTANCE_CUSTOM.xyz;
	vec3 at = mix(entrance, target, flight);
	float a = t * 5.2 + i * 2.4;
	float drift = (0.08 + 0.13 * sin(PI * lap)) * smoothstep(0.0, 0.06, lap) * (1.0 - smoothstep(0.94, 1.0, lap));
	at += vec3(cos(a) * drift, sin(a * 0.7) * drift + sin(PI * flight) * 0.74, sin(a) * drift);
	vec3 facing = (target - entrance) * (lap < 0.5 ? 1.0 : -1.0);
	// Bee house: a few walk up the landing board in a line and go in at the door.
	bool walker = INSTANCE_CUSTOM.w > 1.5 && !grumpy && !smoking;
	if (walker) {
		float q = fract(t * 0.085 + i * 0.25);
		vec3 board = vec3(sin(i * 2.3) * 0.06 * (1.0 - q), 0.006 - 0.016 * (1.0 - q) + abs(sin(t * 7.0 + i * 1.7)) * 0.006, 0.03 + 0.23 * (1.0 - q));
		at = entrance + board;
		facing = vec3(-sin(i * 2.3) * 0.06, 0.0, -0.23);
		VERTEX *= smoothstep(1.0, 0.9, q) * smoothstep(0.0, 0.07, q);
	}
	if (grumpy) {
		a = t * 3.1 + i * 0.79;
		at = bothered_head + vec3(cos(a) * (0.6 + mod(i, 3.0) * 0.10), sin(t * 3.12 + i * 2.11) * 0.21, sin(a) * 0.69);
		facing = vec3(-sin(a), 0.0, cos(a));
	}
	if (CUSTOM0.w > 0.4) {
		float wing = sin(t * (walker ? 31.0 : 94.0) + i * 1.13) * sign(CUSTOM0.x) * (walker ? 0.22 : 0.76);
		VERTEX.xy = CUSTOM0.xy + spin(wing) * (VERTEX.xy - CUSTOM0.xy);
	}
	float yaw = atan(facing.x + 0.00001, facing.z);
	VERTEX.xz = spin(yaw) * VERTEX.xz;
	NORMAL.xz = spin(yaw) * NORMAL.xz;
	smoke = float(smoking);
	wisp = fract(t * 0.83 + i * 0.137);
	if (smoking) {
		float rise = sin(wisp * PI);
		at = entrance + vec3(sin(t * 2.1 + i) * 0.20 * wisp, 0.04 + wisp * 0.86, 0.10 + sin(i) * 0.17 * wisp);
		VERTEX *= rise * (0.8 + 1.4 * wisp);
	}
	VERTEX += at;
}

void fragment() {
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	if (smoke > 0.5) {
		ALBEDO = mix(vec3(0.68, 0.57, 0.52), vec3(0.28, 0.32, 0.33), wisp);
		EMISSION = ALBEDO * 0.11;
	}
	ROUGHNESS = 0.84;
}
