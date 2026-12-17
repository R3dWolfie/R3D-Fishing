shader_type spatial;
render_mode unshaded, cull_back;
global uniform float wave_time;
instance uniform float birth = -100.0;
varying float fade;

void vertex() {
	float age = max(0.0, wave_time - birth);
	float t = clamp(age / 2.15, 0.0, 1.0);
	VERTEX.xz *= 1.0 + (1.0 - pow(1.0 - t, 3.0)) * (0.9 + COLOR.r * 1.8);
	VERTEX.y += sin(t * 2.55) * (0.06 + COLOR.g * 0.34);
	VERTEX.x += t * COLOR.b * 0.23;
	fade = smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(0.18, 1.0, t));
}

void fragment() {
	ALBEDO = mix(vec3(0.45, 0.30, 0.17), vec3(0.73, 0.60, 0.39), COLOR.g);
	ALPHA = fade * 0.57;
}
