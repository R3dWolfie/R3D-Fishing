shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// Slow Fireworks: the seeds of light a feather star lets go of when it opens. They run out in
// a ball, slower and slower, hang there, and sink like a willow. Before that a few go up with
// it as a tail. The copy's own place is its way out from the middle, 1 long.
// Custom data: which burst, how far along its line, and two of its own.
#include "night.gdshaderinc"
const int MANY = 16;
uniform vec3 middle;
uniform vec4 bursts[MANY];           // where, from the middle, and when in the round
uniform vec4 looks[MANY];            // its colour, and how wide it gets
uniform float kinds[MANY];           // 0 a ball, 1 a ring with a ball in it, 2 a willow
varying vec3 tint;
varying float strong;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	int n = int(own.x * float(MANY) + 0.25);
	vec4 from = bursts[n];
	vec4 look = looks[n];
	float kind = kinds[n];
	float age = (phase - from.w) * seconds;
	vec3 way = MODEL_MATRIX[3].xyz - middle;          // the copy's own place, 1 long
	vec3 at = middle + from.xyz;
	bool great = n > 7;
	float on = 0.0;
	float size = mix(0.036, 0.066, own.z) * (great ? 1.35 : 1.0);
	bool tail = own.w > 0.94;
	if (phase >= 0.0 && tail) {
		// Going up with it, one behind another.
		float lag = own.z * 3.4;
		float rise = clamp((age + 6.0 - lag) / 6.0, 0.0, 1.0);
		at.y -= from.y * (1.0 - rise) * 0.92;
		at.xz += way.xz * 0.10 * (0.4 + lag);
		on = step(-6.0, age - lag) * smoothstep(-6.0, -5.0, age - lag) * (1.0 - smoothstep(-0.6, 0.8, age)) * 0.6;
	} else if (phase >= 0.0) {
		float grown = 1.0 - exp(-max(age, 0.0) * (great ? 0.46 : 0.55));
		float far = look.w * mix(0.30, 1.0, own.y);
		bool ring = kind > 0.5 && kind < 1.5 && own.w < 0.62;
		if (ring) {
			way = normalize(vec3(way.x, way.y * 0.10 + 0.05, way.z));
			far = look.w * mix(0.86, 1.12, own.y);
		} else if (kind > 0.5 && kind < 1.5) {
			far *= 0.52;
		} else if (kind > 1.5) {
			way = normalize(way + vec3(0.0, 0.55, 0.0));
		}
		float sink = kind > 1.5 ? 0.056 : 0.022;
		at += way * far * grown;
		at.y -= sink * age * age * mix(0.6, 1.3, own.z) * step(0.0, age);
		at.xz += vec2(sin(wave_time * 0.7 + own.z * 40.0), cos(wave_time * 0.6 + own.y * 40.0)) * 0.03 * max(age, 0.0);
		float ends = (kind > 1.5 ? 11.0 : 9.0) + (great ? 2.5 : 0.0);
		on = step(0.0, age) * smoothstep(0.0, 0.5, age) * (1.0 - smoothstep(ends * 0.45, ends, age + 1.6 * own.z)) * mix(0.35, 1.0, own.y);
		size *= 1.0 + 0.8 * exp(-max(age, 0.0) * 1.2);
		on *= 0.72 + 0.28 * sin(wave_time * 3.1 + own.z * 90.0);
	}
	on *= 1.0 - 0.95 * shy;
	vec3 seen = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	float away = length(seen);
	float shown = max(size, away * 0.0040);
	strong = on * mix(1.0, 0.5, clamp(1.0 - size / shown, 0.0, 1.0)) * through_haze(away) * (1.0 + 3.0 * answer(at)) * outside(at);
	seen.xy += VERTEX.xy * shown * 3.4 * (on > 0.001 ? 1.0 : 0.0);
	VERTEX = seen;
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
	tint = mix(look.rgb, vec3(1.0, 0.86, 0.62), own.y > 0.93 || tail ? 0.65 : 0.0);
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = mix(tint, vec3(1.0, 0.97, 0.9), smoothstep(0.16, 0.0, d) * 0.35) * 1.5;
	ALPHA = clamp(dot_of_light(d) * strong * 1.35, 0.0, 1.0);
}
