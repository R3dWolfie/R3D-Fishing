shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// What floats round a nutshell belt: the shells, their lids, the plates and the food in them.
// Each copy is one shell. Its place comes from the shared clock alone, so nothing is sent or
// moved while it rides. INSTANCE_CUSTOM: which shell (as a share of the way round), when it
// last changed (in wave_time), 1 with a plate in it, and how big its food is.
// The same way round is in CafeBelt.place_at.
#include "answer.gdshaderinc"
uniform float reach = 0.60;      // from the middle of a bend to the middle of the stream
uniform float straight = 0.0;    // half as long as its straight sides
uniform float pace = 0.17;
uniform int part = 0;            // 0 what lies in the shell, 1 the lid on its hinge
uniform float glow_strength = 2.2;
varying vec3 where;

const float HINGE_Y = 0.045;
const float HINGE_Z = -0.150;

vec2 turned(vec2 v, float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v;
}

void vertex() {
	float id = INSTANCE_CUSTOM.r;
	float since = wave_time - INSTANCE_CUSTOM.g;
	bool full = INSTANCE_CUSTOM.b > 0.5;
	float around = 4.0 * straight + 2.0 * PI * reach;
	float s = mod(id * around + wave_time * pace, around);
	vec2 at;
	vec2 dir;
	float side = 2.0 * straight;
	float bend = PI * reach;
	if (s < side) {
		at = vec2(s - straight, reach);
		dir = vec2(1.0, 0.0);
	} else if (s < side + bend) {
		float a = (s - side) / reach;
		at = vec2(straight + reach * sin(a), reach * cos(a));
		dir = vec2(cos(a), -sin(a));
	} else if (s < 2.0 * side + bend) {
		at = vec2(straight - (s - side - bend), -reach);
		dir = vec2(-1.0, 0.0);
	} else {
		float a = (s - 2.0 * side - bend) / reach;
		at = vec2(-straight - reach * sin(a), -reach * cos(a));
		dir = vec2(-cos(a), sin(a));
	}
	float beat = id * 43.0;
	if (part == 1) {
		// The other half of the nut: wide open over a plate, half open over flowers. It swings up
		// with a little bounce when a plate comes, and claps when somebody takes it.
		float open = full ? 1.22 : 0.98;
		float soft = clamp(since / 0.7, 0.0, 1.0);
		float bounce = exp(-4.5 * soft) * cos(soft * 11.0);
		float angle = full ? open - bounce * (open - 0.05) : open + (since < 1.6 ? 0.72 * exp(-since * 2.4) * cos(since * 9.0) : 0.0);
		angle += 0.045 * sin(wave_time * 1.9 + beat);
		VERTEX.yz = turned(VERTEX.yz - vec2(HINGE_Y, HINGE_Z), -angle) + vec2(HINGE_Y, HINGE_Z);
		NORMAL.yz = turned(NORMAL.yz, -angle);
	} else if (INSTANCE_CUSTOM.a > 0.0) {
		// A plate lands with a small squash.
		float grow = full ? clamp(since / 0.28, 0.0, 1.0) : 1.0;
		grow *= 1.0 + 0.14 * exp(-6.0 * max(since - 0.28, 0.0)) * sin(max(since - 0.28, 0.0) * 22.0);
		VERTEX = since < 0.0 ? vec3(0.0) : VERTEX * vec3(1.0, grow, 1.0);
	}
	// Slowly bobbing, one after the other.
	float roll = 0.050 * sin(wave_time * 1.35 + beat);
	float pitch = 0.040 * sin(wave_time * 1.1 + beat * 1.7);
	VERTEX.yz = turned(VERTEX.yz, roll);
	NORMAL.yz = turned(NORMAL.yz, roll);
	VERTEX.xy = turned(VERTEX.xy, pitch);
	NORMAL.xy = turned(NORMAL.xy, pitch);
	VERTEX.y += 0.010 * sin(wave_time * 1.7 + beat);
	vec2 v = VERTEX.xz;
	vec2 n = NORMAL.xz;
	VERTEX.xz = at + dir * v.x + vec2(-dir.y, dir.x) * v.y;
	NORMAL.xz = dir * n.x + vec2(-dir.y, dir.x) * n.y;
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength + answer_light(where, c);
}
