shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
// The striped awning of a restaurant at sea. The alpha of each corner's colour says how loose the
// cloth hangs there: the scallops flutter, the edge on its poles stays put. From dusk on it glows
// a little, because the lamps hang under it.

global uniform vec3 homely_sky;             // world time, part of the day, the sun
#include "wind.gdshaderinc"
instance uniform float lit = 1.0;           // the place is open, so the lamps are on

void vertex() {
	float loose = 1.0 - COLOR.a;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float air = 0.45 + 0.75 * wind_strength(at, wind.w);
	float t = homely_sky.x;
	float beat = sin(t * 3.1 + VERTEX.z * 3.7 + VERTEX.x * 1.3) + 0.5 * sin(t * 5.3 + VERTEX.z * 7.9);
	VERTEX += NORMAL * beat * loose * air * 0.030;
	VERTEX.y += 0.012 * loose * air * sin(t * 2.3 + VERTEX.z * 2.1);
}

void fragment() {
	vec3 col = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float dusk = 1.0 - smoothstep(-0.10, 0.12, homely_sky.z);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = col;
	EMISSION = col * vec3(1.0, 0.72, 0.42) * dusk * lit * 0.42;
	ROUGHNESS = 0.95;
}
