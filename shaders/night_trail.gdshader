shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// The light the squid leave in the water while they draw.
// Custom data: who, how long ago, and two of its own. The copy's own height is the sand there.
#include "night.gdshaderinc"
#include "night_school.gdshaderinc"
uniform vec3 middle;
varying vec3 tint;
varying float strong;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float i = floor(own.x * CLASS + 0.5);
	float age = own.y * 4.6;
	float since = max(phase, 0.0) * seconds - age;
	float now = since / seconds;
	vec3 at = middle + swimmer(i, now, since, MODEL_MATRIX[3].y - middle.y);
	at += (vec3(own.z, fract(own.w * 7.3), own.w) - 0.5) * (0.12 + 0.20 * own.y);
	at.y -= 0.02 * age;
	float on = phase < 0.0 ? 0.0 : smoothstep(0.55, 0.60, now) * (1.0 - smoothstep(0.80, 0.84, now)) * pow(1.0 - own.y, 1.3) * smoothstep(0.0, 0.05, own.y);
	on *= 1.0 - 0.95 * shy;
	vec3 seen = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	float away = length(seen);
	float size = mix(0.026, 0.05, own.z);
	float shown = max(size, away * 0.0042);
	strong = on * mix(1.0, 0.5, clamp(1.0 - size / shown, 0.0, 1.0)) * through_haze(away) * (0.7 + 0.3 * sin(wave_time * 4.0 + own.w * 60.0)) * (1.0 + 3.0 * answer(at)) * outside(at);
	seen.xy += VERTEX.xy * shown * 3.4 * (on > 0.001 ? 1.0 : 0.0);
	VERTEX = seen;
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
	float hue = fract(i / CLASS + since * 0.02);
	tint = hue < 0.33 ? mix(vec3(0.25, 0.95, 0.92), vec3(0.45, 0.55, 1.0), hue * 3.0) : (hue < 0.66 ? mix(vec3(0.45, 0.55, 1.0), vec3(1.0, 0.45, 0.85), hue * 3.0 - 1.0) : mix(vec3(1.0, 0.45, 0.85), vec3(0.25, 0.95, 0.92), hue * 3.0 - 2.0));
	if (i < 0.5) {
		tint = vec3(1.0, 0.76, 0.36);
	}
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = mix(tint, vec3(1.0), smoothstep(0.2, 0.0, d) * 0.28) * 1.05;
	ALPHA = clamp(dot_of_light(d) * strong, 0.0, 1.0);
}
