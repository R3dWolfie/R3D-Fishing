// What everything in the six night places shares: how far the round has got, and who's shy.
#include "answer.gdshaderinc"
#include "hull_dry.gdshaderinc"
uniform float phase = -1.0;          // 0 to 1 through a round, below 0 by day
uniform float seconds = 66.0;        // how long a round is
uniform float shy = 0.0;             // 1 while somebody's lamp shines on them
uniform float dim = 0.0;             // 1 where no daylight gets: sleepers glow a little there

// 0 before a, 1 after b.
float upto(float a, float b) {
	return smoothstep(a, b, phase);
}

// Comes between a and b, goes between c and d.
float between(float a, float b, float c, float d) {
	return smoothstep(a, b, phase) * (1.0 - smoothstep(c, d, phase));
}

vec3 turned(vec3 v, float a) {
	return vec3(v.x * cos(a) + v.z * sin(a), v.y, -v.x * sin(a) + v.z * cos(a));
}

float chance(float n) {
	return fract(sin(n * 91.3458) * 47453.5453);
}

// A small light: a bright middle and a soft edge. `d` is 0 in the middle, 1 at the rim.
float dot_of_light(float d) {
	float soft = pow(max(0.0, 1.0 - d), 2.4);
	float core = 1.0 - smoothstep(0.10, 0.34, d);
	return soft * 0.38 + core;
}

// 0 inside a Coconut that hangs right over them: nothing drifts through its room.
float outside(vec3 at) {
	return in_hull(at) ? 0.0 : 1.0;
}

// The haze takes some of it on the way to the eye.
float through_haze(float away) {
	return exp(-away * 0.024);
}

// Seen from a pier or a boat: the more water lies between, the less gets through. Without it
// the sea floor, too dark to see from up there, cuts a hard edge into whatever glows behind it.
float through_water(vec3 at, vec3 eye) {
	float deep = max(0.0, -at.y);
	return eye.y < 0.0 ? 1.0 : exp(-distance(at, eye) * deep / max(0.3, eye.y + deep) * 0.15);
}
