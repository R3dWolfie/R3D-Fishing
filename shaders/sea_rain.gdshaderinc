// What fell up comes down again: a wall of rain that starts where the sea was hit and spreads over
// the bay. x, z where it starts, how far it has come, how heavy it is. The same as GreatSea.rain_at().
global uniform vec4 sea_rain;

float sea_rain_at(vec2 at) {
	if (sea_rain.w < 0.005) { return 0.0; }
	float off = distance(at, sea_rain.xy);
	return sea_rain.w * smoothstep(sea_rain.z + 7.0, sea_rain.z - 9.0, off);
}
