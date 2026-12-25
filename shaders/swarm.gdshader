shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// A cloud of tiny fish going round together. Each one's place comes from its own
// numbers (start, distance, height, speed), so no script has to move them. The whole cloud
// rolls slowly, squeezes in and opens up, and a wave of silver runs through it as they lean.
#include "answer.gdshaderinc"
#include "hull_dry.gdshaderinc"
#include "undersea.gdshaderinc"
global uniform float daylight;
instance uniform float scare = 0.0;
varying vec3 where;
varying float flash;
varying vec2 skin_;

vec3 place(vec4 own, float t, vec3 root) {
	float seed = root.x * 0.7 + root.z * 0.3;
	float a = own.x * 6.283 + t * 0.55 * own.w;
	float breath = 1.0 + 0.12 * sin(t * 0.31 + seed) + 0.08 * sin(t * 0.7 + own.x * 12.0);
	float r = own.y * breath * (1.0 + scare * 1.5);
	vec3 at = vec3(cos(a) * r, own.z + 0.4 * sin(a * 2.0 + own.x * 5.0), sin(a) * r * 0.75);
	// The ring they swim in tips over one way and then the other.
	float tip = 0.55 * sin(t * 0.17 + seed * 1.7);
	at.xy = mat2(vec2(cos(tip), sin(tip)), vec2(-sin(tip), cos(tip))) * at.xy;
	// Never further out than ReefClear._move_clouds leaves room for.
	return at + vec3(sin(t * 0.13 + seed), 0.4 * sin(t * 0.19 + seed * 2.0), cos(t * 0.11 + seed)) * 0.35;
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 at = place(INSTANCE_CUSTOM, wave_time, root);
	vec3 way = normalize(place(INSTANCE_CUSTOM, wave_time + 0.08, root) - at);
	vec3 side = normalize(cross(way, vec3(0.0, 1.0, 0.0)));      // the other way round and they're inside out
	vec3 up = cross(side, way);
	float a = INSTANCE_CUSTOM.x * 6.283 + wave_time * 0.55 * INSTANCE_CUSTOM.w;
	flash = pow(clamp(0.5 + 0.5 * sin(a - wave_time * 1.5 + INSTANCE_CUSTOM.z * 1.3), 0.0, 1.0), 10.0);
	float lean = 0.9 * flash;
	vec3 tilted = side * cos(lean) + up * sin(lean);
	up = up * cos(lean) - side * sin(lean);
	side = tilted;
	float wiggle = sin(wave_time * 14.0 + INSTANCE_CUSTOM.x * 40.0 - VERTEX.z * 4.0) * 0.12 * (VERTEX.z + 0.5);
	skin_ = vec2(VERTEX.y, VERTEX.z);
	vec3 v = side * (VERTEX.x + wiggle) + up * VERTEX.y - way * VERTEX.z;
	VERTEX = v + at / max(size, 0.001);
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(side * NORMAL.x + up * NORMAL.y - way * NORMAL.z);
}

void fragment() {
	if (in_hull(where)) { discard; }
	vec3 c = mix(pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)), vec3(0.22, 0.38, 0.44), 0.38);
	// Dark back, light belly: against the light they nearly vanish, and then they flash.
	c *= mix(1.25, 0.62, smoothstep(-0.02, 0.12, skin_.x));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float side = (1.0 - smoothstep(0.35, 0.95, abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y)));
	EMISSION = c * (0.10 + 0.22 * daylight + 3.0 * answer(where)) + mix(vec3(0.75, 0.95, 1.0), c, 0.35) * flash * side * (0.08 + 0.75 * daylight);
}
