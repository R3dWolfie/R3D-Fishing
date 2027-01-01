shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
// The bit between the drum and where the cable lies already: from `a` past `b` to `c`, all in the world.
// The mesh is a rod along X from 0 to 1, a metre thick.

uniform vec3 a;
uniform vec3 b;
uniform vec3 c;
uniform float ran = 0.0;                          // metres that ran out, so the rings move along
uniform float thick = 0.05;

void vertex() {
	float t = VERTEX.x;
	vec3 at = mix(mix(a, b, t), mix(b, c, t), t);
	vec3 way = normalize(mix(b - a, c - b, t) + vec3(0.0001, 0.0, 0.0));
	vec3 side = normalize(cross(way, abs(way.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 up = cross(side, way);
	NORMAL = side * NORMAL.z + up * NORMAL.y;
	VERTEX = at + (side * VERTEX.z + up * VERTEX.y) * thick;
	UV.x = ran + t * length(c - a);
}

void fragment() {
	float ring = smoothstep(0.80, 0.84, fract(UV.x * 0.8)) * smoothstep(1.0, 0.96, fract(UV.x * 0.8));
	ALBEDO = mix(vec3(0.66, 0.16, 0.10), vec3(0.86, 0.72, 0.48), ring);
	ROUGHNESS = 0.9;
}
