shader_type spatial;
render_mode cull_back, diffuse_lambert;
// What cooks in the big pot, seen from above: thick, glossy, dragged round by the spoon.
global uniform float kitchen_time;
instance uniform vec4 stew : source_color = vec4(0.75, 0.14, 0.26, 1.0);   // colour, and how hot it is
instance uniform vec4 spoon_at = vec4(0.0);                                 // where the spoon stands (x, z), how long ago it moved, the turn so far
varying vec2 where;

void vertex() {
	where = VERTEX.xz;
	float r = length(where);
	float t = kitchen_time;
	float calm = 1.0 - r * r;
	float up = 0.030 * sin(t * 3.1 + where.x * 7.0) * sin(t * 2.6 + where.y * 8.0) * stew.a;
	// The jam piles up in front of the spoon and leaves a hollow behind it.
	float gap = length(where - spoon_at.xy);
	float moving = 1.0 - smoothstep(0.0, 0.5, spoon_at.z);
	up += moving * 0.10 * exp(-gap * gap * 14.0) - moving * 0.05 * r;
	VERTEX.y += up * (0.3 + 0.7 * calm);
	NORMAL = normalize(vec3(-0.35 * cos(t * 3.1 + where.x * 7.0) * stew.a * calm, 1.0, -0.35 * cos(t * 2.6 + where.y * 8.0) * stew.a * calm));
}

void fragment() {
	float r = length(where);
	float a = atan(where.y, where.x) - spoon_at.w - r * 3.2;
	float swirl = 0.5 + 0.5 * sin(a * 3.0);
	vec3 c = stew.rgb * mix(0.66, 0.98, swirl * smoothstep(0.05, 0.4, r));
	c = mix(c, stew.rgb * 1.15 + 0.04, smoothstep(0.86, 1.0, r) * 0.55);     // a paler rim of foam at the edge
	ALBEDO = c;
	ROUGHNESS = 0.22;
	SPECULAR = 0.55;
	EMISSION = stew.rgb * 0.05;
}
