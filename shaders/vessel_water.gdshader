shader_type spatial;
render_mode diffuse_burley, shadows_disabled;

global uniform float wave_time;
uniform vec4 tint : source_color = vec4(0.28, 0.7, 0.76, 1.0);
varying vec3 surface_at;
varying vec3 facing_up;

void vertex() {
	surface_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing_up = (MODEL_NORMAL_MATRIX * NORMAL).xyz;
}

void fragment() {
	float a = sin(surface_at.x * 18.0 + surface_at.z * 9.0 - wave_time * 1.8);
	float b = sin(surface_at.z * 24.0 - surface_at.x * 8.0 + wave_time * 1.1);
	float top = smoothstep(0.3, 0.99, facing_up.y);
	float glint = smoothstep(1.35, 1.98, a + b) * top;
	float edge = pow(1.0 - max(0.0, dot(NORMAL, VIEW)), 3.0);
	ALBEDO = mix(tint.rgb, vec3(0.69, 0.89, 0.87), glint * 0.3 + edge * 0.14);
	EMISSION = tint.rgb * (0.06 + glint * 0.18);
	ROUGHNESS = 0.29;
	SPECULAR = 0.52;
}
