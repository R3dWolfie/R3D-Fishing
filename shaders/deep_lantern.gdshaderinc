// Where a lantern of the Well is right now. DeepSea.lantern_at does the same sum.
// Custom data: angle (part of a turn), distance / 40, start, and how full its bubble is.
vec3 lantern_at(vec4 mine, float now) {
	float a = mine.x * 6.2831853 + now * 0.02;
	float r = mine.y * 40.0 + 1.5 * sin(now * 0.11 + mine.z * 6.2831853);
	float y = mix(-182.0, -72.0, 0.5 - 0.5 * cos(6.2831853 * (now / 260.0 + mine.z)));
	return vec3(cos(a) * r, y, sin(a) * r);
}
