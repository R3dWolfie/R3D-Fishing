shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

global uniform float wave_time;
uniform int effect;
varying float age;
varying float brightness;

float pick(float n) {
	return fract(sin(n * 12.9898 + 52.2) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = id + pick(dot(origin.xz, vec2(0.14, 0.31))) * 13.0;
	float seed = pick(phase + 12.0);
	float other = pick(phase + 24.0);
	vec3 at = vec3(0.0);
	vec2 size = vec2(0.04);
	brightness = 1.0;
	if (effect == 0) {
		// Condensation grows and slides downhill across the glass.
		age = fract(wave_time * (0.30 + seed * 0.24) + other);
		float z = mix(-0.35, 0.35, seed);
		float run = sqrt(max(0.0, 0.49 * 0.49 - z * z));
		float x = mix(-run, run, age);
		at = vec3(x, -x * 0.37 + 0.016, z);
		size = vec2(0.023 + other * 0.024, 0.029 + age * 0.055);
	} else if (effect == 1) {
		age = fract(wave_time * (0.49 + seed * 0.26) + other);
		at = vec3(sin(age * 4.6 + phase) * age * 0.23, age * 0.75, age * seed * -0.18);
		size = vec2(0.065 + age * 0.27);
		brightness = 0.56;
	} else if (effect == 2) {
		age = fract(wave_time * (1.74 + seed * 1.6) + other);
		float a = id * 2.4;
		at = vec3(sin(a), 0.0, cos(a)) * (0.07 + seed * 0.13) * (1.0 - age);
		at.y = age * (0.2 + seed * 0.18);
		size = vec2(0.17, 0.28) * (0.4 + (1.0 - age) * 0.75);
	} else if (effect == 3) {
		age = fract(wave_time * (0.55 + seed * 0.53) + other);
		at = vec3(cos(id * 2.6) * 0.215, 0.03 + age * 0.72, sin(id * 2.6) * 0.215);
		size = vec2(0.037 + seed * 0.053);
		brightness = 0.8;
	} else {
		age = fract(wave_time * 1.6 + id * 0.23);
		at = vec3((seed - 0.5) * 0.05, -0.20 * age * age, 0.0);
		size = vec2(0.032, 0.044 + age * 0.06);
	}
	vec3 center = (MODEL_MATRIX * vec4(at, 1.0)).xyz;
	vec3 offset = INV_VIEW_MATRIX[0].xyz * VERTEX.x * size.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y * size.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(center + offset, 1.0)).xyz;
}

void fragment() {
	float radius = length(UV * 2.0 - 1.0);
	float shape = 1.0 - smoothstep(0.17, 1.0, radius);
	vec3 col = vec3(0.56, 0.91, 0.96);
	if (effect == 1) {
		col = vec3(0.84, 0.89, 0.87);
		float puff = length((UV * 2.0 - 1.0 - vec2(-0.25, 0.25)) * vec2(1.2, 1.7));
		shape = max(shape, (1.0 - smoothstep(0.10, 0.78, puff)) * 0.57);
	} else if (effect == 2) {
		col = mix(vec3(1.0, 0.68, 0.18), vec3(0.93, 0.23, 0.035), age);
	} else if (effect == 3) {
		shape *= smoothstep(0.14, 0.56, radius);
	}
	ALBEDO = col;
	ALPHA = shape * smoothstep(0.0, 0.16, age) * (1.0 - smoothstep(0.75, 1.0, age)) * brightness;
}
