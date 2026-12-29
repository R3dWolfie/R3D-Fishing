shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never, shadows_disabled;
// A piece of the lens shining up through the sea: `kind` 0 is the light over the water, 1 the round spot
// on it, 2 the shaft under it. The upright ones turn to face us.
uniform vec4 tint : source_color = vec4(1.0, 0.88, 0.58, 1.0);
uniform float strength = 0.0;
uniform int kind = 0;
varying float far;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to_us = CAMERA_POSITION_WORLD - at;
	far = length(to_us.xz);
	if (kind != 1) {
		vec3 side = normalize(vec3(to_us.z, 0.0, -to_us.x) + vec3(0.0001, 0.0, 0.0));
		float wide = 1.0 + far * 0.006;                  // from the other side of the bay it's still a line, not a hair
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at + side * VERTEX.x * wide + vec3(0.0, VERTEX.y, 0.0), 1.0)).xyz;
	}
}

void fragment() {
	float a;
	if (kind == 1) {
		float r = length(UV * 2.0 - 1.0);
		a = pow(max(0.0, 1.0 - r), 2.0) * 0.85;
	} else {
		float x = abs(UV.x * 2.0 - 1.0);
		float up = 1.0 - UV.y;
		float rays = 0.82 + 0.18 * sin(UV.x * 23.0 + TIME * 0.5) * sin(UV.x * 11.0 - TIME * 0.33);
		a = pow(max(0.0, 1.0 - x), 2.2) * rays;
		a *= kind == 0 ? pow(1.0 - up, 1.6) * smoothstep(0.0, 0.03, up) : mix(0.9, 0.35, up);
	}
	float breath = 0.86 + 0.14 * sin(TIME * 0.9);
	ALBEDO = tint.rgb * a * strength * breath;
	FOG = vec4(0.0);
}
