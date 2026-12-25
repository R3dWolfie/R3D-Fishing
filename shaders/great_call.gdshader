shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// One band of light on the sea for everybody who calls along. It sets off from the end of the
// pier, runs out over the waves and stays, beating slowly. When the answer comes they all swing
// round and meet far out.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
uniform float since = 0.0;
uniform float way = 0.0;            // which way it runs, 0 is north
uniform float meet = 0.0;
uniform float tune = 0.0;
varying vec2 at;                     // across, -1 to 1, and metres from the pier

void vertex() {
	float far = pow(UV.y, 2.2) * 620.0;
	at = vec2(UV.x * 2.0 - 1.0, far);
	float turn = way * mix(1.0, smoothstep(420.0, 0.0, far), meet);
	float wide = 1.7 + 0.050 * far;
	vec2 dir = vec2(sin(turn), -cos(turn));
	// It sways like something that floats.
	float sway = (0.9 + 0.020 * far) * sin(far * 0.045 - wave_time * 1.1 + tune * 2.0) * smoothstep(0.0, 40.0, far);
	vec2 p = vec2(0.0, -63.5) + dir * far + vec2(-dir.y, dir.x) * (at.x * wide + sway);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p.x, sea_high(p) + 0.12 + 0.0045 * distance(p, CAMERA_POSITION_WORLD.xz), p.y, 1.0)).xyz;
}

void fragment() {
	float head = 70.0 * max(since, 0.0) * smoothstep(0.0, 0.7, since);          // the bright front of it
	if (since <= 0.0 || at.y > head) { discard; }
	float far = max(length(VERTEX), 3.0);
	float wave = log(far) * 13.0;
	float front = exp(-pow(abs((head - at.y) / (9.0 + head * 0.10)), 2.0));
	float beat = 0.60 + 0.40 * sin(at.y * 0.055 - wave_time * 3.2 + tune);
	// Broken into glints by the waves, closer ones bigger.
	float bent = (sea_noise(vec2(wave * 0.8 + wave_time * 0.8, tune * 7.0)) - 0.5) * 0.7;
	float glints = sea_noise(vec2(at.x * 2.2 + bent * 2.0, wave * 2.4 - wave_time * 1.9 + tune * 5.0)) * 0.6 + sea_noise(vec2(at.x * 6.0, wave * 5.6 + wave_time * 2.6)) * 0.4;
	float soft = pow(max(0.0, 1.0 - abs(at.x + bent * 0.5)), 1.3);
	float heart = exp(-pow(abs((at.x + bent * 0.5) * 2.6), 2.0));
	float stays = 0.42 + 0.35 * meet;
	float much = (front * 1.5 + stays * beat) * smoothstep(0.0, 5.0, at.y) * (1.0 - 0.6 * smoothstep(250.0, 600.0, at.y) * (1.0 - meet));
	vec3 c = mix(vec3(1.0, 0.47, 0.11), vec3(1.0, 0.66, 0.26), fract(tune * 0.37));
	ALBEDO = c * soft * (0.18 + 0.95 * smoothstep(0.36, 0.70, glints)) * much + vec3(1.0, 0.82, 0.5) * heart * smoothstep(0.52, 0.78, glints) * much * 0.7;
	FOG = vec4(0.0);
}
