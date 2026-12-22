shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// The breath a lantern carries under its bell. It shrinks away when somebody takes it
// and grows back.
global uniform float wave_time;
#include "deep_lantern.gdshaderinc"

void vertex() {
	float own = INSTANCE_CUSTOM.z * 6.283 + INSTANCE_CUSTOM.x * 40.0;
	float beat = sin(wave_time * 1.25 + own);
	VERTEX *= INSTANCE_CUSTOM.w * vec3(1.0 + 0.03 * beat, 1.0 - 0.03 * beat, 1.0 + 0.03 * beat);
	VERTEX += lantern_at(INSTANCE_CUSTOM, wave_time) + vec3(0.0, beat * 0.09 - 0.36, 0.0);
}

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.8);
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float shine = pow(clamp(dot(up, normalize(vec3(0.4, 0.8, 0.3))), 0.0, 1.0), 18.0);
	ALBEDO = mix(vec3(0.72, 0.95, 0.97), vec3(1.0), shine);
	ALPHA = 0.1 + 0.62 * rim + 0.8 * shine;
}
