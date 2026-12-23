// The round inside of the two nearest Coconuts, each seen as a ball of size 1 (CocoHull.tell).
// No sea, rain or weed is drawn in there. Far away or without a ship both are nowhere.
global uniform mat4 hull_near;
global uniform mat4 hull_next;

bool in_hull(vec3 at) {
	vec3 a = (hull_near * vec4(at, 1.0)).xyz;
	vec3 b = (hull_next * vec4(at, 1.0)).xyz;
	// The top is cut off flat, where the sand lies.
	return (dot(a, a) < 1.0 && a.y < 0.87) || (dot(b, b) < 1.0 && b.y < 0.87);
}
