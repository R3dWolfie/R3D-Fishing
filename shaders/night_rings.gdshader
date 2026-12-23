shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// The notes of the Little Choir: soft rings of light that leave a mouth, rise and widen.
// The copy's own place is that mouth. Custom data: row, which of its notes, and two of its own.
#include "night.gdshaderinc"
#include "night_choir.gdshaderinc"
uniform vec3 middle;
varying vec3 tint;
varying float strong;
varying float thin;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float row = floor(own.x * 4.0 + 0.5);
	float slot = floor(own.y * 4.0 + 0.5);
	float since = max(phase, 0.0) * seconds;
	// One note every two beats. This copy shows each fourth of them.
	float note = floor(since / (BEAT * 2.0));
	note -= mod(note - slot, 4.0);
	float born = note * BEAT * 2.0 + 0.30 + 1.5 * own.w;
	float age = since - born;
	float loud = singing(row, own.z, note * BEAT * 2.0 + 1.0, seconds);
	float on = phase < 0.0 || age < 0.0 || note < 0.0 ? 0.0 : loud * smoothstep(0.0, 0.5, age) * (1.0 - smoothstep(5.5, 10.0, age));
	on *= 1.0 - 0.94 * shy;
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	at.y += 0.12 + age * 0.52;
	vec2 out_ = at.xz - middle.xz;
	at.xz += out_ * 0.035 * age + vec2(sin(wave_time * 0.6 + own.z * 30.0), cos(wave_time * 0.5 + own.w * 30.0)) * 0.05 * age;
	float wide = 0.10 + 0.115 * age;
	vec3 look = normalize(CAMERA_POSITION_WORLD - at);
	// Lying flat like a halo, and tipped a little to whoever watches.
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), look, 0.42));
	vec3 side = normalize(cross(up, vec3(0.31, 0.0, 0.95)));
	vec3 deep = cross(side, up);
	vec3 place = at + (side * VERTEX.x + deep * VERTEX.y) * wide * 1.5 * (on > 0.001 ? 1.0 : 0.0);
	vec4 seen = VIEW_MATRIX * vec4(place, 1.0);
	POSITION = PROJECTION_MATRIX * seen;
	VERTEX = seen.xyz;
	float away = length(seen.xyz);
	strong = on * 0.50 * through_haze(away) * (1.0 + 3.0 * answer(at)) * outside(at);
	thin = clamp(0.085 + away * 0.0036 / wide, 0.085, 0.36);
	tint = row < 0.5 ? vec3(1.0, 0.72, 0.34) : (row < 1.5 ? vec3(0.42, 0.95, 0.72) : (row < 2.5 ? vec3(0.45, 0.70, 1.0) : vec3(0.86, 0.52, 1.0)));
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float off = abs(d - 0.64);
	float line = 1.0 - smoothstep(thin * 0.35, thin, off);
	float glow = exp(-off * off * 38.0) * 0.36;
	ALBEDO = tint;
	ALPHA = clamp((line * 0.62 + glow * 0.55) * strong, 0.0, 1.0) * (1.0 - smoothstep(0.92, 1.0, d));
}
