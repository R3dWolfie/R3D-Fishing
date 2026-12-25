shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// The small squid of the Night School. They swim by themselves on the shared clock and write
// on their own skin: the teacher shows a pattern, the class repeats it, one gets it wrong.
// When somebody blinks a lamp at them, `reply` runs the same blinks back.
// CUSTOM0: 1 an arm (its angle and how far along it), 2 a fin, 3 an eyelid (its middle), 5 an eye.
// Custom data: who, and two of its own.
#include "night.gdshaderinc"
#include "night_school.gdshaderinc"
uniform float reply = 0.0;           // how bright their answer is right now
uniform float listening = 0.0;       // 1 while they watch a lamp or answer it
uniform vec3 middle;
varying vec3 skin;                   // the place on the body, before it moves
varying float who;
varying float up_;
varying float now_;
varying flat float ink;              // 0 skin that can write, 1 everything else

void vertex() {
	float i = floor(INSTANCE_CUSTOM.x * CLASS + 0.5);
	float size = i < 0.5 ? 1.55 : 0.86 + 0.30 * INSTANCE_CUSTOM.y;
	float now = max(phase, 0.0);
	float since = now * seconds;
	float sand = MODEL_MATRIX[3].y - middle.y;
	vec3 at = swimmer(i, now, since, sand);
	vec3 next = swimmer(i, now + 0.3 / seconds, since + 0.3, sand);
	vec3 way = (next - at) / 0.3;
	float up = smoothstep(0.03, 0.09, now) * (1.0 - smoothstep(0.945, 0.985, now)) * (1.0 - 0.6 * shy);
	up = phase < 0.0 ? 0.0 : up;
	float fast = clamp(length(way) * 0.5, 0.0, 1.0);
	skin = VERTEX;
	vec3 v = VERTEX;
	ink = CUSTOM0.w > 2.5 ? 1.0 : 0.0;
	float beat = since * (3.2 + 2.4 * fast) + i * 1.9;
	if (CUSTOM0.w > 0.5 && CUSTOM0.w < 1.5) {
		// Arms: they trail, curl a little and open and close with each stroke.
		float far = CUSTOM0.y;
		vec2 out_ = vec2(cos(CUSTOM0.x), sin(CUSTOM0.x));
		v.xz += out_ * far * far * (0.075 + 0.055 * sin(beat - far * 1.6));
		v.x += 0.035 * far * far * sin(beat * 0.7 + CUSTOM0.x * 3.0);
		v.y += 0.05 * far * far * (1.0 - up) * 2.0;
	} else if (CUSTOM0.w > 1.5 && CUSTOM0.w < 2.5) {
		v.y += 0.045 * sin(beat * 1.3 + abs(v.x) * 9.0) * smoothstep(0.10, 0.26, abs(v.x));
	} else if (CUSTOM0.w > 2.5 && CUSTOM0.w < 4.5) {
		// Lids are only there while they sleep.
		v = CUSTOM0.xyz + (v - CUSTOM0.xyz) * mix(1.0, 0.02, smoothstep(0.35, 0.8, up));
	}
	v.xz *= 1.0 + 0.05 * sin(beat) * smoothstep(-0.1, 0.35, v.y);
	// Awake they hang upright and lean where they go. Asleep they lie half in the sand.
	vec2 flat_ = way.xz;
	vec2 to = i < 0.5 ? -front : front;
	vec2 facing = normalize(mix(to, length(flat_) > 0.02 ? normalize(flat_) : to, smoothstep(0.25, 0.9, length(flat_))) + vec2(0.001));
	float nods = (chance(i + 9.0) - 0.5) * 1.5;
	vec2 bed_way = vec2(front.x * cos(nods) - front.y * sin(nods), front.x * sin(nods) + front.y * cos(nods));
	facing = normalize(mix(bed_way, facing, up) + vec2(0.0001));
	float lean = 0.55 * fast * up - 0.22 * (1.0 - up);
	v = vec3(v.x, v.y * cos(lean) + v.z * sin(lean), v.z * cos(lean) - v.y * sin(lean));
	vec3 n = vec3(NORMAL.x, NORMAL.y * cos(lean) + NORMAL.z * sin(lean), NORMAL.z * cos(lean) - NORMAL.y * sin(lean));
	// -Z looks where it faces.
	vec3 ahead = vec3(facing.x, 0.0, facing.y);
	vec3 across = vec3(-ahead.z, 0.0, ahead.x);
	vec3 place = across * v.x + vec3(0.0, v.y, 0.0) - ahead * v.z;
	at.y += mix(0.015, 0.0, up) * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(middle + at + place * size, 1.0)).xyz;
	NORMAL = normalize(across * n.x + vec3(0.0, n.y, 0.0) - ahead * n.z);
	who = i;
	up_ = up;
	now_ = now;
}

// Three things they can write: stripes that run up, spots, and rings round the middle.
float written(float which, vec3 p, float t) {
	float a = atan(p.x, -p.z);
	if (which < 0.5) {
		return smoothstep(0.15, 0.75, sin(p.y * 34.0 - t * 5.5));
	}
	if (which < 1.5) {
		vec2 cell = vec2(a * 2.4, p.y * 11.0 + 0.5 * floor(mod(a * 2.4, 2.0)));
		vec2 in_ = fract(cell) - 0.5;
		float grown = 0.5 + 0.5 * sin(t * 3.0 + chance(dot(floor(cell), vec2(3.1, 7.7))) * 6.3);
		return smoothstep(0.44, 0.22, length(in_)) * (0.35 + 0.65 * grown);
	}
	float d = length(vec2(a * 0.24, p.y - 0.30));
	return smoothstep(0.2, 0.8, sin(d * 40.0 - t * 5.0));
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float since = now_ * seconds;
	// A lesson takes six seconds: first the teacher, then everybody.
	float lesson = since / 6.0;
	float n = floor(lesson);
	float in_ = fract(lesson);
	float shows = who < 0.5 ? smoothstep(0.02, 0.10, in_) * (1.0 - smoothstep(0.42, 0.50, in_))
		: smoothstep(0.50, 0.58, in_ - 0.03 * chance(who)) * (1.0 - smoothstep(0.90, 0.98, in_));
	float which = mod(n, 3.0);
	if (abs(who - 6.0) < 0.5) {
		which = mod(which + 1.0, 3.0);
		shows = smoothstep(0.56, 0.62, in_) * (1.0 - smoothstep(0.86, 0.94, in_));
	}
	float class_ = smoothstep(0.15, 0.19, now_) * (1.0 - smoothstep(0.50, 0.54, now_));
	float draws = smoothstep(0.53, 0.59, now_) * (1.0 - smoothstep(0.80, 0.86, now_));
	float write = mix(shows * class_ * written(which, skin, since), written(0.0, skin, since * 1.6), draws);
	vec3 hue = who < 0.5 ? vec3(1.0, 0.70, 0.28) : mix(vec3(0.20, 0.92, 0.95), vec3(1.0, 0.42, 0.82), fract(who * 0.37));
	write *= 1.0 - listening;
	float quiet = up_ * (1.0 - shy);
	vec3 glow = hue * (write * 1.7 + 0.16 + 0.12 * draws) + mix(hue, vec3(1.0, 0.92, 0.74), 0.75) * reply * 1.9;
	glow *= ink < 0.5 ? quiet : 0.0;
	ALBEDO = c * 0.8;
	ROUGHNESS = 0.8;
	EMISSION = glow + c * (0.05 + 0.10 * up_ + 0.09 * dim * (1.0 - up_)) + c * (1.0 - COLOR.a) * 0.6 * (0.10 + 0.90 * up_) + answer_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, c);
}
