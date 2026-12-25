shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// A shoal of small fish that swims as one body. The script only says where eight points along
// it are; every fish has its own place around that line: thick in the middle, thin towards the
// ends, some big, some small. Where the line bends they all lean over, and the light runs
// through them. If somebody swims into it, it opens and closes again behind them.
#include "answer.gdshaderinc"
#include "hull_dry.gdshaderinc"
global uniform float daylight;
uniform vec3 spine[8];                  // from the head of the shoal to its end
uniform vec4 shy[8];                    // who is close: where, and how much room they get
uniform float wide = 1.9;
uniform float far_off = 0.0;            // 1 beyond 60 m: a glimmer in the shape of a shoal, no fish any more
varying vec3 where;
varying float flash;
varying vec2 skin_;
varying float own;

vec3 along(float u) {
	float at = clamp(u, 0.0, 1.0) * 7.0;
	int i = min(int(at), 6);
	float t = at - float(i);
	vec3 a = spine[max(i - 1, 0)];
	vec3 b = spine[i];
	vec3 c = spine[i + 1];
	vec3 d = spine[min(i + 2, 7)];
	return b + 0.5 * t * (c - a + t * (2.0 * a - 5.0 * b + 4.0 * c - d + t * (3.0 * (b - c) + d - a)));
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz) * (1.0 + 0.7 * far_off);
	own = INSTANCE_CUSTOM.w;
	float t = wave_time;
	float u = INSTANCE_CUSTOM.x + 0.018 * sin(t * (0.5 + 0.4 * own) + own * 40.0);
	vec3 mid = along(u);
	vec3 way = normalize(along(u - 0.05) - along(u + 0.05) + vec3(0.0001, 0.0, 0.0));
	vec3 next = normalize(along(u - 0.20) - along(u - 0.10) + vec3(0.0001, 0.0, 0.0));
	vec3 side = normalize(cross(way, vec3(0.0, 1.0, 0.0)));
	// Drawn in at the ends, and breathing.
	float full = pow(max(sin(3.1416 * clamp(u * 0.92 + 0.04, 0.0, 1.0)), 0.0), 0.65) * (1.0 + 0.10 * sin(t * 0.5 + u * 5.0));
	vec3 at = mid + side * INSTANCE_CUSTOM.z * wide * full + vec3(0.0, INSTANCE_CUSTOM.y * wide * 0.62 * full, 0.0);
	at += 0.09 * vec3(sin(t * 1.1 + own * 50.0), sin(t * 0.9 + own * 80.0), cos(t * 1.2 + own * 30.0));
	float push = 0.0;
	for (int i = 0; i < 8; i++) {
		if (shy[i].w <= 0.0) { continue; }
		vec3 off = at - shy[i].xyz;
		float far = max(length(off), 0.05);
		float close = (1.0 - smoothstep(shy[i].w * 0.25, shy[i].w, far));
		at += off / far * close * (shy[i].w * 0.95 - far) * step(far, shy[i].w);
		way = normalize(way + off / far * close * 0.9);
		push = max(push, close);
	}
	at.y = min(at.y, -0.45);
	side = normalize(cross(way, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, way);
	// In a turn, and in waves by themselves, they roll their silver to the light.
	float turn = clamp(cross(way, next).y * 3.0, -1.0, 1.0);
	float ripple = pow(clamp(0.5 + 0.5 * sin(u * 13.0 - t * 2.1 + INSTANCE_CUSTOM.y * 0.8), 0.0, 1.0), 9.0);
	flash = clamp(abs(turn) * 0.75 + ripple * 0.8 + push * 0.6, 0.0, 1.0) * (0.55 + 0.45 * sin(own * 91.0 + t * 3.0));
	float lean = -turn * 0.9 + ripple * 0.6;
	vec3 tilted = side * cos(lean) + up * sin(lean);
	up = up * cos(lean) - side * sin(lean);
	side = tilted;
	float wiggle = sin(t * (13.0 + 5.0 * own) + own * 40.0 - VERTEX.z * 4.0) * 0.11 * (VERTEX.z + 0.5);
	skin_ = vec2(VERTEX.y, VERTEX.z);
	vec3 v = side * (VERTEX.x + wiggle) + up * VERTEX.y - way * VERTEX.z;
	where = at + v * size;
	NORMAL = normalize(side * NORMAL.x + up * NORMAL.y - way * NORMAL.z);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(where, 1.0)).xyz;
	flash = mix(flash, 0.25 + 0.75 * flash, far_off);
}

void fragment() {
	if (in_hull(where)) { discard; }
	vec3 paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	// The back is the colour of the water above, the belly of the light: hard to see until they turn.
	vec3 back = vec3(0.045, 0.22, 0.36);
	vec3 belly = vec3(0.50, 0.72, 0.76);
	vec3 c = mix(belly, back, smoothstep(-0.02, 0.10, skin_.x));
	c = mix(c, vec3(0.92, 0.62, 0.12), (1.0 - smoothstep(0.022, 0.050, abs(skin_.x - 0.045))) * 0.85);       // a gold stripe
	c *= mix(vec3(1.0), paint, 0.8) * (0.85 + 0.3 * own);
	// The eyes are painted dark in the mesh and stay so.
	float eye = 1.0 - smoothstep(0.03, 0.14, dot(paint, vec3(0.333)));
	c = mix(c, paint, eye);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float side = (1.0 - smoothstep(0.30, 1.0, abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y)));
	EMISSION = c * (0.05 + 0.10 * daylight + 2.0 * answer(where)) + vec3(0.80, 0.97, 1.0) * flash * side * (1.0 - eye) * (0.06 + 1.25 * daylight) * (1.0 - smoothstep(0.02, 0.16, skin_.x));
}
