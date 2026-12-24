shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, depth_draw_never, shadows_disabled;
// What rolling, sliding and small feet leave in the snow. INSTANCE_CUSTOM: since when, what kind
// (0 a groove, 1 a paw, 2 a splash of snow), how deep.
#include "season.gdshaderinc"
global uniform vec4 wind;
varying flat float kind;
varying flat float deep;

void vertex() {
	float age = wind.w - INSTANCE_CUSTOM.x;
	kind = INSTANCE_CUSTOM.y;
	float life = kind > 1.5 ? 26.0 : (kind > 0.5 ? 70.0 : 170.0);
	deep = age < 0.0 || age > life ? 0.0 : INSTANCE_CUSTOM.z * (1.0 - smoothstep(0.55, 1.0, age / life));
	if (deep <= 0.0) { VERTEX *= 0.0; }
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a;
	vec3 c = vec3(0.50, 0.61, 0.80);
	if (kind > 1.5) {
		float r = length(p) * (1.0 + 0.22 * sin(atan(p.y, p.x) * 7.0) + 0.10 * sin(atan(p.y, p.x) * 11.0 + 1.0));
		a = 1.0 - smoothstep(0.72, 0.86, r);
		c = SEASON_SNOW;
	} else if (kind > 0.5) {
		// A pad and three toes.
		a = 1.0 - smoothstep(0.80, 1.0, length((p - vec2(0.0, 0.22)) / vec2(0.62, 0.52)));
		for (int i = -1; i <= 1; i++) {
			a = max(a, 1.0 - smoothstep(0.75, 1.0, length((p - vec2(float(i) * 0.46, -0.52 + 0.12 * abs(float(i)))) / vec2(0.22, 0.26))));
		}
		c = vec3(0.56, 0.66, 0.83);
	} else {
		float x = abs(p.x);
		a = (1.0 - smoothstep(0.62, 0.92, x)) * (1.0 - smoothstep(0.65, 1.0, abs(p.y)));
		c = mix(c, vec3(0.93, 0.96, 1.0), smoothstep(0.48, 0.80, x) * 0.85);      // the snow pushed aside
	}
	ALBEDO = c;
	ALPHA = a * deep;
}
