shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// The small moving parts of what regulars bring and of a party: a float that bobs in its glass,
// ribbon ends, a pudding that rocks when somebody pokes it, garlands. `keep` says how it moves,
// when it was last touched (in wave_time), its own beat, and the height it hangs from or turns at.
#include "answer.gdshaderinc"
uniform float glow_strength = 2.2;
instance uniform vec4 keep = vec4(0.0, -100.0, 0.0, 0.0);
varying vec3 where;

vec2 turned(vec2 v, float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v;
}

void vertex() {
	int how = int(keep.x + 0.5);
	float since = max(wave_time - keep.y, 0.0);
	float t = wave_time + keep.z * 7.31;
	if (how == 1) {
		// Bobbing, and right under when it's poked.
		float dip = 0.050 * exp(-2.1 * since) * cos(since * 9.0) * step(since, 4.0);
		float a = 0.09 * sin(t * 1.3) + 0.35 * exp(-1.7 * since) * sin(since * 7.0) * step(since, 4.0);
		float b = 0.07 * sin(t * 1.7 + 1.0);
		VERTEX.y -= keep.w;
		VERTEX.xy = turned(VERTEX.xy, a);
		NORMAL.xy = turned(NORMAL.xy, a);
		VERTEX.yz = turned(VERTEX.yz, b);
		NORMAL.yz = turned(NORMAL.yz, b);
		VERTEX.y += keep.w + 0.006 * sin(t * 1.9) - dip;
	} else if (how == 2) {
		// Hanging cloth: the lower, the further it goes.
		float low = max(keep.w - VERTEX.y, 0.0);
		VERTEX.x += low * (0.045 * sin(t * 1.5 + VERTEX.y * 7.0) + 0.02 * sin(t * 2.7));
		VERTEX.z += low * 0.055 * sin(t * 1.2 + VERTEX.y * 5.0 + VERTEX.x * 9.0);
	} else if (how == 3) {
		// Something heavy on a round foot.
		float a = 0.17 * exp(-1.5 * since) * sin(since * 12.0) * step(since, 5.0);
		VERTEX.y -= keep.w;
		VERTEX.xy = turned(VERTEX.xy, a);
		NORMAL.xy = turned(NORMAL.xy, a);
		VERTEX.y += keep.w;
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength + answer_light(where, c);
}
