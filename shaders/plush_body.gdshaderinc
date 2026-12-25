// What plush.gdshader and plush_loose.gdshader share: vertex colour, lit softly and a little
// brighter at the edges, as if made of felt. Alpha below 1 glows.
uniform float glow_strength = 2.5;
#include "answer.gdshaderinc"
varying vec3 where;

#ifdef LOOSE
// What hangs on a body and comes after it, see critter_life.gd. UV says what hangs how: x the kind,
// y how much. The rest of the mesh has none and stays where it is.
instance uniform vec4 swing = vec4(0.0);         // how far loose ends are out, and turned behind, now
instance uniform vec4 belly = vec4(0.0);         // the same for the round middle, and a twist from hips to shoulders

void loosen(inout vec3 v, inout vec3 n, vec2 hang) {
	float w = 0.0;
	vec3 out_ = swing.xyz;
	if (hang.x > 6.5) {                       // a tail bends, more towards its tip, and stays as long as it is
		float far = length(v);
		v = normalize(v + out_ * min(far * far * 4.0, 1.4) + vec3(0.0, 0.0, 0.0001)) * far;
		return;
	}
	if (hang.x > 5.5) {                // the ends of a scarf, in front of a belly
		w = smoothstep(0.57, 0.34, v.y);
		out_.z = min(out_.z, 0.004);
	} else if (hang.x > 4.5) {                // a bag
		w = 0.5 * smoothstep(0.16, 0.36, v.z);
		out_.z *= 0.3;
	} else if (hang.x > 3.5) {                // wings
		w = min(dot(v.xy - vec2(0.0, 0.46), v.xy - vec2(0.0, 0.46)) * 3.2, 1.3);
	} else if (hang.x > 2.5) {                // a cape
		w = pow(clamp((0.61 - v.y) / 0.54, 0.0, 1.0), 1.4);
		out_.z = max(out_.z, -0.015);
	} else if (hang.x > 1.5) {                // a skirt, a wide coat
		w = smoothstep(0.38, 0.06, v.y);
		vec2 away = v.xz / max(length(v.xz), 0.001);          // it swings out freely, but inwards there are legs
		out_.xz -= away * min(dot(away, out_.xz), 0.0) * 0.85;
	} else if (hang.x > 0.5) {                // hair and brims, by how far they are off the head
		w = smoothstep(1.24, 2.05, length((v - vec3(0.0, 0.34, 0.0)) / vec3(0.44, 0.37, 0.39)));
		out_.z = v.z > 0.1 ? max(out_.z, -0.02) : out_.z;
	}
	w *= hang.y;
	float mid = smoothstep(0.08, 0.28, v.y) * (1.0 - smoothstep(0.40, 0.63, v.y));
	float turn = belly.w * (v.y - 0.38) + swing.w * w;
	float s = sin(turn);
	float c = cos(turn);
	v.xz = vec2(c * v.x + s * v.z, c * v.z - s * v.x);
	n.xz = vec2(c * n.x + s * n.z, c * n.z - s * n.x);
	v += belly.xyz * mid + out_ * w;
	v.y += dot(out_.xz, out_.xz) * w * 0.9;
}
#endif

void vertex() {
#ifdef LOOSE
	loosen(VERTEX, NORMAL, UV);
#endif
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float lit = 1.0 - COLOR.a > 0.01 ? answer(where) : 0.0;
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = mix(c, sqrt(c), edge * 0.35);
	ROUGHNESS = 0.8;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength * (1.0 + 3.0 * lit) + answer_light(where, c);
}
