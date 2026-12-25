shader_type spatial;
render_mode diffuse_lambert;
#include "wind.gdshaderinc"
#include "lamps.gdshaderinc"

global uniform vec3 homely_sky;
instance uniform vec4 homely_motion; // mode, piece id, offset, pivot height
instance uniform bool wind_shelter = false;

varying vec3 local_at;
varying float strength;

mat2 spin(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

void vertex() {
	float mode = homely_motion.x;
	float id = homely_motion.y;
	float t = homely_sky.x + homely_motion.z;
	vec3 root = MODEL_MATRIX[3].xyz;
	strength = 1.0;
	local_at = VERTEX;
	if (mode == 1.0) {
		float beat = t * 10.9 + id * 1.13;
		VERTEX.y *= 0.83 + 0.14 * sin(beat) + 0.10 * sin(beat * 1.72);
		VERTEX.x += VERTEX.y * (0.1 * sin(beat * 0.54) + 0.037 * cos(beat * 2.7));
		strength = 0.82 + 0.13 * sin(beat * 0.71);
	} else if (mode == 2.0 || mode == 3.0) {
		bool hammock = mode == 3.0;
		float breeze = wind_shelter ? 0.0 : min(1.5, wind_strength(root, t));
		float angle = sin(t * (hammock ? 1.66 : 1.91) + id * 0.71) * ((hammock ? 0.037 : 0.084) + breeze * 0.049);
		mat2 pose = spin(angle);
		vec2 hinge = vec2(homely_motion.w, 0.0);
		VERTEX.yz = hinge + pose * (VERTEX.yz - hinge);
		NORMAL.yz = pose * NORMAL.yz;
	} else if (mode >= 4.0 && mode <= 6.0) {
		if (mode == 4.0 && homely_motion.z > 0.5) {
			// The fish on the clock wags its tail.
			VERTEX.x += smoothstep(0.075, 0.0, VERTEX.y) * 0.016 * sin(homely_sky.x * 4.2);
		}
		float angle = -TAU * (homely_sky.y * (mode == 4.0 ? 2.0 : 24.0) + (mode == 4.0 ? 0.5 : 0.0));
		if (mode == 6.0) {
			angle = sin(t * PI + id * 0.11) * 0.229;
		}
		mat2 pose = spin(angle);
		vec2 hinge = vec2(0.0, homely_motion.w);
		VERTEX.xy = hinge + pose * (VERTEX.xy - hinge);
		NORMAL.xy = pose * NORMAL.xy;
	} else if (mode == 7.0) {
		float part = mod(t + id * 2.39, 32.0);
		float peek = smoothstep(0.0, 0.65, part) * (1.0 - smoothstep(4.0, 4.65, part));
		float perch = smoothstep(16.0, 16.36, part) * (1.0 - smoothstep(22.0, 22.37, part));
		float roof = step(15.0, part);
		float tilt = sin(part * 2.0) * 0.23;
		VERTEX.xz = spin(tilt) * VERTEX.xz;
		NORMAL.xz = spin(tilt) * NORMAL.xz;
		VERTEX *= max(peek * 0.86, perch);
		VERTEX += roof * vec3(-0.13, 0.574, 0.005);
		VERTEX.y += sin(part * 4.0) * 0.013 * max(peek, perch);
	} else if (mode == 8.0) {
		float beat = (t + id * 2.3) / 5.4;
		float phase = fract(beat);
		float jump = smoothstep(0.0, 0.13, phase);
		float a = (floor(beat) + jump) * TAU / 5.0 + 0.28;
		float arc = sin(jump * PI);
		float blink = 1.0 - 0.92 * smoothstep(0.95, 0.992, cos((t + id) * 1.64));
		VERTEX.y = mix(VERTEX.y, CUSTOM0.y + (VERTEX.y - CUSTOM0.y) * blink, CUSTOM0.w);
		VERTEX.xz = spin(-a + PI * 0.93) * VERTEX.xz;
		NORMAL.xz = spin(-a + PI * 0.93) * NORMAL.xz;
		VERTEX += vec3(cos(a) * 0.55, 0.269 + arc * 0.34 + sin(t * 4.5) * 0.004, sin(a) * 0.47);
	} else if (mode == 9.0) {
		float rise = fract(t * 0.63 + CUSTOM0.w + id * 0.17);
		float size = sin(rise * PI);
		VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * size;
		VERTEX.y += rise * 0.16;
		strength = size * 0.66;
	} else if (mode == 11.0) {
		strength = 1.0 - smoothstep(-0.11, 0.075, homely_sky.z);
	} else if (mode == 12.0) {
		VERTEX.y += 0.008 * sin(t * 4.1 + VERTEX.x * 8.0 + VERTEX.z * 11.0);
	}
}

void fragment() {
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = tint;
	if (homely_motion.x == 12.0) {
		float distance = length(local_at.xz + vec2(0.1, -0.13));
		float wave = pow(0.5 + 0.5 * sin(distance * 33.0 - homely_sky.x * 3.1), 12.0);
		ALBEDO += vec3(0.07, 0.15, 0.14) * wave * (1.0 - smoothstep(0.36, 1.0, distance));
		ROUGHNESS = 0.25;
	} else {
		ROUGHNESS = 0.86;
	}
	EMISSION = tint * ((1.0 - COLOR.a) * strength * 2.7 + (homely_motion.x == 9.0 ? 0.09 * strength : 0.0)) * awake((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	if (homely_motion.x == 11.0) {
		ALBEDO *= mix(0.7, 1.0, strength);
	}
}
