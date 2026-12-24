shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Rings on the water where a stone touched it. INSTANCE_CUSTOM.x is when, y how hard.
global uniform vec4 wind;
global uniform float wave_time;
varying float age;
varying float hard;

void vertex() {
	age = wind.w - INSTANCE_CUSTOM.x;
	hard = INSTANCE_CUSTOM.y;
	float wide = (0.16 + 0.95 * (1.0 - exp(-age * 1.5))) * (0.6 + 0.5 * hard);
	VERTEX.xz *= age < 0.0 || age > 2.6 ? 0.0 : wide;
	// It rides on the same waves as the water: Ocean.height().
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += 0.16 * sin(at.x * 0.23 + wave_time * 0.9) + 0.12 * sin(at.z * 0.31 - wave_time * 1.1 + at.x * 0.1)
		+ 0.06 * sin((at.x + at.z) * 0.6 + wave_time * 1.7) + 0.035;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float line = smoothstep(0.10, 0.0, abs(r - 0.90)) + 0.55 * smoothstep(0.09, 0.0, abs(r - 0.58)) * step(0.18, age);
	float drop = smoothstep(0.42, 0.0, r) * (1.0 - smoothstep(0.0, 0.32, age));
	ALBEDO = vec3(0.93, 0.98, 1.0);
	ALPHA = clamp((line + drop) * (1.0 - smoothstep(0.7, 2.5, age)) * 0.52, 0.0, 1.0);
}
