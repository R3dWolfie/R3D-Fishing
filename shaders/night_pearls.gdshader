shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// Rising Snow: every pearl leaves its bud once a round, drifts up to the waves, floats there
// a moment and goes out. Few at first, and then all the rest at once.
// The copy's own place is the bud it sat in. Custom data: four numbers of its own.
// The Snail Tree lets go of a few gold ones too, when all its lamps are lit.
#include "night.gdshaderinc"
uniform float high = 6.0;            // from the sand to the waves
uniform float early = 0.36;          // how many don't wait for the high point
uniform vec2 rush = vec2(0.545, 0.115);     // when the rest go, and over how long
uniform vec3 one : source_color = vec3(1.0, 0.66, 0.70);
uniform vec3 two : source_color = vec3(1.0, 0.84, 0.54);
uniform vec3 three : source_color = vec3(1.0, 0.93, 0.86);
uniform vec3 middle;
uniform float wide = 0.0;             // the whole cloud is a dome this wide: the further out, the lower they go out. 0: no dome
varying vec3 tint;
varying float strong;

float waves(vec2 at) {
	// The same sum as Ocean.height.
	return 0.16 * sin(at.x * 0.23 + wave_time * 0.9) + 0.12 * sin(at.y * 0.31 - wave_time * 1.1 + at.x * 0.1)
		+ 0.06 * sin((at.x + at.y) * 0.6 + wave_time * 1.7);
}

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	// A third come out one by one, more and more of them. The rest wait for the high point.
	float born = own.y < early ? 0.07 + 0.49 * pow(own.x, 0.55) : rush.x + rush.y * own.x;
	float age = (phase - born) * seconds;
	float pace = high / 15.0 * (0.72 + 0.62 * own.z);
	float climb = high / pace;
	float floats = 7.0 + 4.0 * own.w;
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float up = max(age, 0.0) * pace;
	float way = own.w * 6.2831 + own.x * 40.0;
	float loose = smoothstep(0.0, 5.0, age);
	at.xz += vec2(cos(way), sin(way)) * (0.15 + 0.11 * max(age, 0.0) * own.z) * loose;
	at.xz += vec2(sin(wave_time * 0.55 + own.x * 50.0 + up * 0.8), cos(wave_time * 0.47 + own.z * 50.0 + up * 0.7)) * 0.20 * loose;
	at.y += up + 0.06;
	float top = waves(at.xz) + 0.03;
	float afloat = smoothstep(top - 0.5, top, at.y);
	at.y = min(at.y, top);
	float on = age < 0.0 || phase < 0.0 ? 0.0 : smoothstep(0.0, 0.9, age) * (1.0 - smoothstep(climb + floats * 0.35, climb + floats, age)) * (1.0 - smoothstep(0.93, 0.98, phase));
	if (wide > 0.0) {
		float out_there = length(at.xz - middle.xz) / wide;
		float roof = 1.22 - 1.15 * out_there * out_there + 0.34 * (own.w - 0.5);
		on *= 1.0 - smoothstep(roof - 0.22, roof, up / high);
	}
	on *= 1.0 - 0.94 * shy;
	vec3 seen = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	float away = length(seen);
	float size = mix(0.018, 0.036, own.z * own.z) * (own.x > 0.95 ? 2.4 : 1.0);
	float least = away * 0.0036;                      // never less than a speck on screen, only fainter
	float shown = max(size, least);
	strong = on * pow(min(1.0, size / shown), 1.15) * through_haze(away) * (0.62 + 0.22 * sin(wave_time * 2.1 + own.y * 60.0)) * (own.x > 0.95 ? 0.55 : 1.0);
	strong *= (1.0 + 3.0 * answer(at)) * mix(1.0, 0.75, afloat) * outside(at) * through_water(at, CAMERA_POSITION_WORLD);
	seen.xy += VERTEX.xy * shown * 3.4 * (on > 0.001 ? 1.0 : 0.0);
	VERTEX = seen;
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
	tint = own.w < 0.46 ? one : (own.w < 0.88 ? two : three);
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float lit = dot_of_light(d);
	ALBEDO = mix(tint, vec3(1.0, 0.93, 0.82), smoothstep(0.22, 0.0, d) * 0.45);
	ALPHA = clamp(lit * strong, 0.0, 1.0);
}
