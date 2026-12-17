uniform int find_hole_count = 0;
uniform vec4 find_holes[12];

bool in_find_hole(vec3 at) {
	for (int i = 0; i < find_hole_count; i++) {
		vec3 d = at - find_holes[i].xyz;
		if (abs(d.y) < 0.36 && dot(d.xz, d.xz) < find_holes[i].w) {
			return true;
		}
	}
	return false;
}
