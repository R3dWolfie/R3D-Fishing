shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// Before her head comes up there is only light, deep down before the pier: it wells up, the
// moving water draws it into a net, and it's gone when she's there.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
uniform vec2 place = vec2(-16.0, -150.0);
uniform float much = 0.0;
uniform float wide = 120.0;
varying vec2 at;

void vertex() {
	vec2 p = place + (UV - 0.5) * 2.0 * wide;
	at = p;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p.x, sea_high(p) + 0.2, p.y, 1.0)).xyz;
}

void fragment() {
	float off = distance(at, place) / wide;
	if (off > 1.0) { discard; }
	float far = length(VERTEX);
	vec2 bent = vec2(sea_noise(at * 0.21 + wave_time * 0.5), sea_noise(at.yx * 0.23 - wave_time * 0.4)) - 0.5;
	float near = 1.0 - smoothstep(50.0, 190.0, far);
	float net = 1.0 - smoothstep(0.0, 0.17, abs(sea_noise(at * 0.36 + bent * 2.2 + wave_time * 0.45) - 0.5));
	net = max(net, 0.8 * (1.0 - smoothstep(0.0, 0.15, abs(sea_noise(at.yx * 0.85 - bent * 1.7 - wave_time * 0.6) - 0.5))));
	float deep = pow(1.0 - off, 2.3);
	ALBEDO = mix(vec3(1.0, 0.42, 0.10), vec3(1.0, 0.72, 0.36), deep * much) * much * deep * mix(0.70, 0.10 + 1.25 * net, near);
	FOG = vec4(0.0);
}
