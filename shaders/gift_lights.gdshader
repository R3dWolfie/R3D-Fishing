shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "lamps.gdshaderinc"
// Small bulbs: asleep by day, warm and softly twinkling from dusk on. The alpha of each bulb's
// colour says when its turn is, so a whole string is one mesh.

global uniform vec3 homely_sky;             // world time, part of the day, the sun
instance uniform vec4 lamp = vec4(1.0, 0.0, 0.0, 0.0);      // on, its own beat, always dark here, how much it sways
varying float own;

void vertex() {
	own = COLOR.a;
	float t = homely_sky.x;
	VERTEX.x += lamp.w * sin(t * 1.1 + VERTEX.x * 1.7 + lamp.y);
	VERTEX.z += lamp.w * cos(t * 0.9 + VERTEX.x * 1.3 + lamp.y);
}

void fragment() {
	vec3 col = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float dusk = max(1.0 - smoothstep(-0.10, 0.12, homely_sky.z), lamp.z);
	float beat = homely_sky.x * 1.35 + own * 6.283 * 3.0 + lamp.y * 1.7;
	float twinkle = 0.80 + 0.20 * sin(beat) * sin(beat * 0.37 + own * 9.0);
	float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(col * 0.80, vec3(1.0, 0.95, 0.86), 0.25 * edge);
	EMISSION = col * lamp.x * twinkle * mix(0.30, 1.75, dusk) * (0.65 + 0.35 * edge) * awake((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ROUGHNESS = 0.55;
}
