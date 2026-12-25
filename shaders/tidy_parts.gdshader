shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// The driftwood cradle, the wheels a basket line hangs on and the fish in the barrel. All of it
// runs on the shared clock, so no script moves anything and every player sees the same. CUSTOM0.xyz is where a part turns and
// CUSTOM0.w which part it is. The paint rules are lowpoly's: alpha below 1 glows.
#include "answer.gdshaderinc"
const int CRADLE = 1;
const int WHEEL = 2;
const int SINKING = 3;
const int ORBIT = 4;
uniform int mode = 0;
uniform float glow_strength = 2.2;
instance uniform float pace = 1.0;          // Tidy.Pace: 0 full, 1 slow, 2 wound, 3 sparks, 4 waiting
instance uniform vec4 paint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform vec4 orbit = vec4(0.3, 0.7, 0.0, 0.5);     // radius, height, start, speed
varying vec3 where;

vec3 turn_y(vec3 v, float a) {
	return vec3(v.x * cos(a) + v.z * sin(a), v.y, -v.x * sin(a) + v.z * cos(a));
}

vec3 turn_z(vec3 v, float a) {
	return vec3(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a), v.z);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float seed = fract(dot(root.xz, vec2(0.37, 0.71))) * 6.283;
	if (mode == CRADLE) {
		// The net hangs in the water: more play the lower it hangs. The corks bob.
		if (CUSTOM0.w > 1.5) {
			VERTEX.y += 0.035 * sin(wave_time * 1.6 + seed + CUSTOM0.x * 3.0);
		} else if (CUSTOM0.w > 0.5) {
			float low = clamp((1.3 - VERTEX.y) / 0.8, 0.0, 1.0);
			VERTEX.x += low * 0.075 * sin(wave_time * 0.9 + seed);
			VERTEX.z += low * 0.06 * sin(wave_time * 0.71 + seed * 1.7);
			VERTEX.y += low * 0.02 * sin(wave_time * 1.3 + seed);
		}
	} else if (mode == WHEEL) {
		if (CUSTOM0.w > 2.5) {
			VERTEX.x += INSTANCE_CUSTOM.b * CUSTOM0.x;  // the arm of a pole, out to its wheel
		} else if (CUSTOM0.w > 1.5) {
			VERTEX.y -= INSTANCE_CUSTOM.g;              // the foot of a mast, down to the floor
		} else if (CUSTOM0.w > 0.5) {
			float a = wave_time < INSTANCE_CUSTOM.r ? wave_time * 5.0 : 0.0;
			VERTEX = turn_z(VERTEX, a);
			NORMAL = turn_z(NORMAL, a);
		}
	} else if (mode == SINKING) {
		// Now and then something sinks down out of the blue, turning over, into the net.
		float t = fract((wave_time + seed * 9.0) / 21.0) * 2.6;
		float a = t * 5.0 + seed;
		VERTEX = turn_y(turn_z(VERTEX, 0.6 * sin(a)), a * 0.6);
		NORMAL = turn_y(turn_z(NORMAL, 0.6 * sin(a)), a * 0.6);
		float down = clamp(t, 0.0, 1.0);
		VERTEX *= step(t, 1.0) * step(0.5, pace) * smoothstep(0.0, 0.12, t);
		VERTEX += vec3(0.35 * sin(a * 0.8) * (1.0 - down), mix(5.2, 0.95, down), 0.35 * cos(a * 0.7) * (1.0 - down));
	} else if (mode == ORBIT) {
		float a = orbit.z + wave_time * orbit.w;
		VERTEX.x += sin(wave_time * 7.0 + orbit.z * 5.0 - VERTEX.z * 9.0) * 0.012 * clamp(VERTEX.z * 6.0 + 0.6, 0.0, 1.6);
		VERTEX = turn_y(VERTEX + vec3(orbit.x, 0.0, 0.0), a);
		VERTEX.y += orbit.y + 0.05 * sin(wave_time * 0.8 + orbit.z * 3.0);
		NORMAL = turn_y(NORMAL, a);
	}
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float grain = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, paint.rgb * clamp(0.45 + grain * 1.35, 0.0, 1.15), paint.a * step(0.99, COLOR.a));
	float lit = 1.0 - COLOR.a > 0.01 ? answer(where) : 0.0;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * (1.0 - COLOR.a) * glow_strength * (1.0 + 3.0 * lit) + answer_light(where, c);
}
