shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Stones on the sea floor. They're all one shape or three, so what sets them apart is worked
// out from where they lie: weed on top in the shallows, pink crust on the sides, bare further down.
#include "answer.gdshaderinc"
#include "hull_dry.gdshaderinc"
#include "undersea.gdshaderinc"
global uniform float daylight;
uniform bool simple = false;          // no net of light, for slow computers
uniform bool in_garden = false;        // planted by the reef, which says what's built over
varying vec3 where;
varying vec3 out_;
varying float own;

float lumps(vec3 p) {
	vec3 q = p + 0.7 * sin(p.yzx * 1.7 + 1.3);
	return 0.5 + 0.25 * (sin(q.x * 2.3) + sin(q.y * 2.9 + 2.0) * sin(q.z * 2.1 + 4.0));
}

void vertex() {
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_ = normalize(mat3(MODEL_MATRIX) * NORMAL);
	own = under_hash(floor(MODEL_MATRIX[3].xz * 3.1)).x;
	if (in_garden && INSTANCE_CUSTOM.a > 0.5) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (in_hull(where)) { discard; }
	float depth = -where.y;
	float low = smoothstep(12.0, 46.0, depth);
	float n = lumps(where * 1.6);
	float fine = lumps(where * 5.3 + 3.0);
	vec3 c = mix(vec3(0.27, 0.235, 0.22), vec3(0.105, 0.115, 0.195), low) * (0.72 + 0.5 * own);
	c *= 0.72 + 0.42 * n + 0.22 * fine;
	// Weed on top, thick in the shallows and thin and blue further down.
	float weed = smoothstep(0.30, 0.62, out_.y + 0.55 * (n - 0.5) + 0.25 * (fine - 0.5)) * smoothstep(0.5, 2.5, depth);
	vec3 green = mix(mix(vec3(0.17, 0.27, 0.07), vec3(0.30, 0.33, 0.08), fine), vec3(0.07, 0.17, 0.17), low);
	c = mix(c, green * (0.8 + 0.5 * n), weed * mix(0.92, 0.45, low));
	// A crust in one warm colour on some of them.
	float crust = smoothstep(0.62, 0.74, lumps(where * 2.7 + own * 40.0)) * (1.0 - weed) * step(0.35, own) * (1.0 - 0.6 * low);
	c = mix(c, mix(vec3(0.52, 0.16, 0.20), vec3(0.62, 0.33, 0.10), step(0.68, own)), crust * 0.75);
	c *= mix(0.62, 1.0, smoothstep(-0.55, 0.35, out_.y));
	// Whatever sits on it brings its own colour; stone itself is white in the mesh.
	c = mix(c, pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)), step(0.2, 1.0 - min(COLOR.g, COLOR.b)));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = (c * 0.6 + vec3(0.04, 0.12, 0.14)) * rim * (0.05 + 0.40 * daylight) + answer_light(where, c);
	float reach = sea_net_reach(depth, daylight) * (1.0 - smoothstep(18.0, 28.0, length(VERTEX)));
	if (reach > 0.01 && !simple) {
		EMISSION += vec3(0.85, 1.0, 0.78) * sea_net(where.xz * 1.12 + where.y * 0.35, wave_time) * reach * clamp(dot(NORMAL, up) + 0.1, 0.0, 1.0) * (c + 0.03) * 1.2;
	}
}
