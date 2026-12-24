shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The clouds of a heavy shower: a dark, torn lid that hangs low over the sea and moves with the
// wind. Towards the horizon it thins out, and on the side of the sun there's light behind it.
global uniform vec2 wind_clouds;
uniform float heavy = 0.0;
varying vec3 lid_at;

float sea_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float sea_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sea_hash(i), sea_hash(i + vec2(1.0, 0.0)), f.x), mix(sea_hash(i + vec2(0.0, 1.0)), sea_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

#include "sea_light.gdshaderinc"

void vertex() {
	lid_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 way = normalize(lid_at - CAMERA_POSITION_WORLD);
	if (way.y < 0.14) { discard; }
	vec2 p = lid_at.xz * 0.0046 - wind_clouds * 0.0060;
	p += 0.45 * vec2(sea_noise(p * 1.7), sea_noise(p * 1.7 + 9.0));
	float body = sea_noise(p) * 0.52 + sea_noise(p * 2.3 + 4.0) * 0.30 + sea_noise(p * 5.1 - 3.0) * 0.18;
	// Bellies dark, edges paler where they're torn.
	float thick = smoothstep(0.30, 0.66, body);
	vec3 dark = sea_sky[2].rgb * 0.62;
	vec3 pale = mix(sea_sky[2].rgb, sea_sky[3].rgb, 0.45);
	vec3 c = mix(pale, dark, thick);
	float low = exp(-way.y * 7.0);
	float side = max(dot(normalize(way.xz), normalize(sea_sky[0].xz + vec2(0.0001))), 0.0);
	c = mix(c, sea_sky[3].rgb * 1.08, low * (0.35 + 0.55 * side * side));
	ALBEDO = c;
	ALPHA = heavy * smoothstep(0.140, 0.300, way.y) * mix(0.72, 0.97, thick);
}
