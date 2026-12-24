shader_type canvas_item;
// Looking through a telescope: a round picture with a dark tube round it, and a glint of brass
// on the rim on the side where there's something to find.
uniform vec2 size = vec2(900.0, 600.0);
uniform float much = 1.0;
uniform vec3 glint = vec3(0.0);
uniform float night = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * size / size.y;
	float r = length(p);
	float open = mix(1.3, 0.455, much);
	float w = 1.5 / size.y;
	float tube = smoothstep(open - w, open + w, r);
	// The inside of the tube catches a little light, then a ring of brass, then dark.
	float ring = smoothstep(open, open + 0.010, r) * (1.0 - smoothstep(0.018, 0.030, r - open));
	vec3 c = mix(vec3(0.030, 0.024, 0.030), vec3(0.62, 0.44, 0.22) * mix(1.0, 0.42, night), ring);
	float a = tube;
	// Dimmer towards the edge, like a real one.
	a = max(a, smoothstep(open * 0.72, open, r) * 0.42 * much);
	if (glint.z > 0.01) {
		float along = dot(normalize(p + vec2(0.0001)), normalize(glint.xy));
		float spot = pow(max(along, 0.0), 60.0) * glint.z * exp(-abs(r - open - 0.012) * 70.0);
		spot *= 0.8 + 0.2 * sin(TIME * 4.0);
		c = mix(c, vec3(1.0, 0.86, 0.50), clamp(spot * 1.6, 0.0, 1.0));
		a = max(a, clamp(spot * 1.4, 0.0, 1.0));
	}
	COLOR = vec4(c, a * smoothstep(0.0, 0.25, much));
}
