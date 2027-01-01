shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// A cable on the sea floor. UV.x is metres along it, UV2 when this bit ran out and how high over it the
// water is: it sinks down to where it lies. Little lights go along it while it carries sparks.

uniform float now = 0.0;                          // this computer's seconds
instance uniform float carries = 0.0;             // sparks go to the island
instance uniform float pulse = -1000.0;           // when it was plugged in
varying float along;

void vertex() {
	along = UV.x;
	float takes = 1.2 + UV2.y * 0.34;
	float down = clamp((now - UV2.x) / takes, 0.0, 1.0);
	VERTEX.y += UV2.y * (1.0 - down * down * (3.0 - 2.0 * down));
}

void fragment() {
	float ring = smoothstep(0.80, 0.84, fract(along * 0.8)) * smoothstep(1.0, 0.96, fract(along * 0.8));
	vec3 rubber = mix(vec3(0.66, 0.16, 0.10), vec3(0.86, 0.72, 0.48), ring);
	float weed = smoothstep(0.55, 0.9, sin(along * 0.9) * sin(along * 0.37 + 1.7));
	ALBEDO = mix(rubber, vec3(0.13, 0.26, 0.12), weed * 0.45);
	ROUGHNESS = 0.9;
	float bead = fract(along / 11.0 - TIME * 0.42);
	float lights = exp(-pow((bead - 0.5) * 22.0, 2.0)) * carries;
	float head = along - (now - pulse) * 55.0;
	float runs = exp(-pow(head * 0.22, 2.0)) + 0.5 * exp(-pow((head + 26.0) * 0.22, 2.0));
	EMISSION = vec3(1.0, 0.66, 0.26) * (lights * 1.5 + runs * 4.0);
}
