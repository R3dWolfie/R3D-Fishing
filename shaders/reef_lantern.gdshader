shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
#include "lamps.gdshaderinc"
// A glass float on a line. It sways with the swell, and its light swells as the wave of
// light passes that runs along a row of them towards home.
global uniform float wave_time;
instance uniform float home = -1.0;                  // metres to the nearest door, -1 when there is none
varying float beat;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float own = root.x * 0.7 + root.z * 0.9;
	float high = max(VERTEX.y - 0.25, 0.0);
	VERTEX.x += sin(wave_time * 0.8 + own) * high * high * 0.035;
	VERTEX.z += cos(wave_time * 0.65 + own * 1.3) * high * high * 0.03;
	float t = home < 0.0 ? 0.5 + 0.5 * sin(wave_time * 1.1 + own) : fract((home + wave_time * 9.0) / 42.0);
	beat = home < 0.0 ? t * 0.35 : pow(1.0 - t, 5.0);
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * (1.5 + 4.5 * beat) * awake((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
