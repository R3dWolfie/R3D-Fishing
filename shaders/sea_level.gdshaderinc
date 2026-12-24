// The sea can sink a little, lie still, and one long soft wave can run in from the north.
// Ocean.height() says the same: x is the level, y where the top of the wave is (z), z how high
// it is, w how much of the usual small waves there is.
global uniform vec4 sea_level;

float sea_swell(vec2 at) {
	float off = (at.y - sea_level.y) / 21.0;
	return sea_level.x + sea_level.z * exp(-off * off);
}
