shader_type spatial;
render_mode blend_premul_alpha, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// Before her head comes up there is only light, deep down before the pier: it wells up, the
// moving water draws it into a net, and it's gone when she's there.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
uniform vec2 place = vec2(-16.0, -150.0);
uniform float much = 0.0;
uniform float wide = 120.0;
uniform float soft = 0.0;              // 1: from very far down, so there are no lines in it any more, only light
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
	float net = 1.0 - smoothstep(0.0, mix(0.17, 0.55, soft), abs(sea_noise(at * mix(0.36, 0.13, soft) + bent * 2.2 + wave_time * 0.45) - 0.5));
	net = max(net, 0.8 * (1.0 - smoothstep(0.0, 0.15, abs(sea_noise(at.yx * 0.85 - bent * 1.7 - wave_time * 0.6) - 0.5))));
	// Every wave bends that light its own way.
	float rough_ = sea_noise(at * 0.55 + vec2(wave_time * 0.8, -wave_time * 0.5)) * 0.6 + sea_noise(at.yx * 1.7 - wave_time * 0.9) * 0.4;
	float glints = (0.10 + 0.85 * net) * (0.10 + 1.45 * smoothstep(0.38, 0.72, rough_));
	net = mix(net, glints * glints * 1.5 + 0.05, soft);
	float deep = pow(1.0 - off, 2.3);
	ALBEDO = mix(vec3(1.0, 0.42, 0.10), vec3(1.0, 0.72, 0.36), deep * much) * much * deep * mix(0.70, 0.10 + 1.25 * net, near);
	// Right over it one looks down into the light; flat along the water it's hardly there.
	float down = abs(normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz).y);
	ALBEDO *= mix(1.0, 0.10 + 0.90 * smoothstep(0.0, 0.55, down), soft);
	// Added to the sea it would turn pale there: from far down it takes the place of the blue.
	float bright = max(ALBEDO.r, 0.0);
	ALBEDO = mix(ALBEDO, vec3(1.0, 0.56, 0.13) * bright, soft);
	ALPHA = soft * clamp(bright * 1.15, 0.0, 0.9);
	FOG = vec4(0.0);
}
