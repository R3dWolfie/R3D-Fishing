shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 antisolar;
uniform float strength;
varying vec3 outward;

void vertex() {
	outward = VERTEX;
}

void fragment() {
	vec3 ray = normalize(outward);
	float angle = degrees(acos(clamp(dot(ray, antisolar), -1.0, 1.0)));
	float band = (angle - 38.2) / 5.5;
	float veil = smoothstep(0.0, 0.18, band) * (1.0 - smoothstep(0.87, 1.0, band));
	if (veil < 0.001 || ray.y < 0.0) { discard; }
	vec3 violet = vec3(0.67, 0.46, 0.87);
	vec3 blue = vec3(0.30, 0.66, 0.95);
	vec3 green = vec3(0.48, 0.87, 0.54);
	vec3 gold = vec3(1.0, 0.89, 0.43);
	vec3 coral = vec3(1.0, 0.47, 0.45);
	vec3 hue = mix(violet, blue, smoothstep(0.08, 0.28, band));
	hue = mix(hue, green, smoothstep(0.28, 0.48, band));
	hue = mix(hue, gold, smoothstep(0.48, 0.71, band));
	hue = mix(hue, coral, smoothstep(0.71, 0.91, band));
	ALBEDO = hue;
	ALPHA = 0.63 * veil * strength * smoothstep(0.0, 0.045, ray.y);
}
