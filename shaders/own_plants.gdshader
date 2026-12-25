shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Plants people grew themselves. Paint is lowpoly's: alpha below 1 glows. CUSTOM0 says what a
// point belongs to: xyz is where its fruit holds on to the plant, w what the fruit does.
// Leaves have w 0 and bend with the wind. A fruit moves in one piece, so nothing tears.
#include "answer.gdshaderinc"
#include "lamps.gdshaderinc"
#include "wind.gdshaderinc"
const int HUMS = 2;
const int BOUNCES = 3;
const int FLOATS = 4;
const int PURRS = 5;
const int SMELLS = 6;
const int STRING = 9;
uniform float glow_strength = 1.1;
instance uniform bool wind_shelter = false;
instance uniform bool tended = false;             // as every plant of a player's has it
instance uniform float watered = -100.0;          // when the can was last here
varying vec3 where;
varying float fade;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float t = wind.w;
	int part = int(floor(CUSTOM0.w + 0.001));
	float own = fract(CUSTOM0.w + 0.001) * 6.283 + root.x * 2.3 + root.z * 1.7;
	vec3 hold = part > 0 && part != STRING ? CUSTOM0.xyz : VERTEX;
	fade = 1.0;
	if (part == HUMS) {
		// A tune with rests: it sways in time and trembles while it holds a note.
		float beat = t * 1.5 + root.x + root.z;
		float note = smoothstep(-0.2, 0.5, sin(beat * 0.42));
		vec3 arm = VERTEX - hold;
		float a = 0.13 * sin(beat * 2.1) * note;
		VERTEX.xy = hold.xy + mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * arm.xy;
		VERTEX.xz += normalize(arm.xz + 0.0001) * 0.0022 * sin(t * 62.0) * note;
	} else if (part == BOUNCES) {
		float beat = fract(t * 0.95 + own * 0.159);
		float up = beat < 0.62 ? sin(beat / 0.62 * 3.1416) : 0.0;
		float low = beat >= 0.62 ? sin((beat - 0.62) / 0.38 * 3.1416) : 0.0;
		vec3 arm = VERTEX - hold;
		arm.y *= 1.0 + 0.10 * up - 0.16 * low;
		arm.xz *= 1.0 - 0.05 * up + 0.09 * low;
		VERTEX = hold + arm + vec3(0.0, 0.085 * up, 0.0);
	} else if (part == FLOATS || part == STRING) {
		float reach = part == STRING ? CUSTOM0.x : 1.0;
		vec2 drift = vec2(sin(t * 0.7 + root.x * 3.0), cos(t * 0.53 + root.z * 3.0)) * 0.035;
		VERTEX += vec3(drift.x, 0.022 * sin(t * 1.1 + root.x * 2.0 + root.z), drift.y) * reach * reach;
	} else if (part == PURRS) {
		float since = t - watered;
		float on = smoothstep(0.0, 0.25, since) * (1.0 - smoothstep(3.6, 4.6, since));
		vec3 arm = VERTEX - hold;
		arm *= 1.0 + 0.045 * sin(t * 3.4) * on + 0.012 * sin(t * 1.7 + own);
		VERTEX = hold + arm + vec3(sin(t * 47.0), 0.0, cos(t * 53.0)) * 0.0032 * on;
	} else if (part == SMELLS) {
		// Little curls that climb and thin out. xyz is where each starts.
		float rise = fract(t * 0.22 + CUSTOM0.w);
		vec3 arm = VERTEX - hold;
		arm *= mix(0.55, 1.15, rise) * smoothstep(0.0, 0.12, rise) * (1.0 - smoothstep(0.66, 1.0, rise));
		VERTEX = hold + arm + vec3(0.03 * sin(rise * 9.0 + own), rise * 0.34, 0.03 * cos(rise * 7.0 + own));
	}
	if (!wind_shelter && root.y > -0.3) {
		// Everything bends as much as the place where it holds on.
		vec2 across = vec2(-wind.y, wind.x);
		float phase = t * 2.05 - dot(root.xz, vec2(0.109, -0.075));
		vec2 bending = wind.xy * (0.72 + 0.32 * sin(phase)) + across * 0.42 * sin(phase * 0.82 + 0.8);
		float h = max(0.0, part == STRING ? VERTEX.y : hold.y);
		VERTEX += wind_horizontal(MODEL_MATRIX, bending * wind_strength(root, t) * h * min(h * 0.8, 0.67) * 0.8);
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float glow = 1.0 - COLOR.a;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * glow * glow_strength * (1.0 + 3.0 * (glow > 0.01 ? answer(where) : 0.0)) * awake(where) + answer_light(where, c);
}
