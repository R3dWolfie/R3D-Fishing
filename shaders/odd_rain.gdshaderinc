// Very many sprats that come down round whoever looks, each one again and again at another place.
// Into the sea with a small splash, or onto the boards of the pier: there they bounce twice and hop
// over the edge. The ones that stay lying are not these, see SpratDay. INSTANCE_CUSTOM holds four
// numbers of its own for each.
global uniform float wave_time;
#include "sea_level.gdshaderinc"
uniform float now = 0.0;             // seconds of the world's clock
uniform vec2 from_to = vec2(0.0);    // when the shower begins and ends
uniform vec3 eye = vec3(0.0);
uniform sampler2D floors : filter_nearest, repeat_disable;       // how high roofs and ground stand round us (Weather)
uniform vec2 floors_from = vec2(0.0);
const float HIGH = 14.0;
const float FALL = 1.45;
const float ROUND = 3.6;
const float BOX = 20.0;
const float DECK = 1.3;
varying float wet;

vec4 rnd(vec2 p) {
	vec4 q = fract(vec4(p.xyxy) * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	q += dot(q, q.wzxy + 33.33);
	return fract((q.xxyz + q.yzzw) * q.zywx);
}

mat3 about(vec3 axis, float a) {
	float s = sin(a);
	float c = cos(a);
	vec3 t = axis * (1.0 - c);
	return mat3(t * axis.x + vec3(c, s * axis.z, -s * axis.y), t * axis.y + vec3(-s * axis.z, c, s * axis.x), t * axis.z + vec3(s * axis.y, -s * axis.x, c));
}

void vertex() {
	float since = now + INSTANCE_CUSTOM.x * ROUND;
	float turn = floor(since / ROUND);
	float t = since - turn * ROUND;
	vec4 r = rnd(vec2(INSTANCE_CUSTOM.y * 977.0 + float(INSTANCE_ID), mod(turn, 4096.0)));
	vec2 at = (r.xy + round(eye.xz / BOX - r.xy)) * BOX;
	// More of them where the boards are, or one sees only splashes.
	if (r.z > 0.78 && abs(eye.x) < 6.0) { at.x = (r.x - 0.5) * 2.6; }
	bool pier = abs(at.x) < 1.42 && at.y < -29.5 && at.y > -61.0;
	float ground = textureLod(floors, (at - floors_from + vec2(0.5)) / 49.0, 0.0).r;
	bool shown = now - t > from_to.x && now - t < from_to.y && (pier ? ground < DECK + 0.1 : ground < -0.25) && at.y < -29.0 && at.y > -78.0
			&& distance(at, eye.xz) > 1.1;               // none right before the eyes
	float sea = sea_high(at) ;
	vec3 to = vec3(at.x, pier ? DECK + 0.06 : sea, at.y);
	vec3 here = vec3(to.x, mix(HIGH, to.y, (t / FALL) * (t / FALL)), to.z);
	float side = at.x + (r.w - 0.5) * 1.4 > 0.0 ? 1.0 : -1.0;
	float spin = t * (5.0 + 5.0 * r.w) + r.z * 6.28;
	float over = t - FALL;                       // since it landed
	float in_water = over;
	vec2 splash = at;
	mat3 lies = about(vec3(0.0, 1.0, 0.0), r.w * 6.28) * about(vec3(1.0, 0.0, 0.0), spin);
	if (pier && over > 0.0) {
		// Two bounces to the nearer edge, then down into the sea.
		float gap = (1.85 - side * at.x) * side;
		float k = clamp(over / 1.05, 0.0, 1.0);
		float hop = over < 0.55 ? sin(over / 0.55 * 3.1416) * 0.55 : sin(clamp((over - 0.55) / 0.50, 0.0, 1.0) * 3.1416) * 0.30;
		float drop_ = max(over - 1.05, 0.0);
		here = vec3(at.x + gap * k + side * drop_ * 0.9, DECK + 0.06 + hop - 4.9 * drop_ * drop_, at.y);
		splash = here.xz;
		sea = sea_high(splash);
		in_water = drop_ - sqrt(max(DECK - sea, 0.01) / 4.9);
		lies = about(vec3(0.0, 1.0, 0.0), r.w * 6.28 + over * 3.0) * about(vec3(0.0, 0.0, 1.0), 1.5708 + 0.5 * sin(over * 21.0));
	}
	bool swims = in_water > 0.0;
	wet = 0.0;
#ifdef CROWN
	// A ring that opens, and drops that go up and come down again.
	float k = in_water / 0.55;
	shown = shown && swims && k < 1.0;
	float wide = 0.07 + 0.25 * sqrt(clamp(k, 0.0, 1.0));
	float up = sin(clamp(k, 0.0, 1.0) * 3.1416);
	VERTEX = vec3(splash.x, sea, splash.y) + VERTEX * vec3(wide, 0.40 * up + 0.02, wide);
	NORMAL = vec3(0.0, 1.0, 0.0);
#else
	shown = shown && !swims;
	float big = 0.78 + 0.5 * r.w;
	float flap = sin(TIME * 27.0 + r.x * 40.0) * 0.30;
	VERTEX.x += flap * VERTEX.z * VERTEX.z * sign(VERTEX.z) * 2.4;
	VERTEX = here + lies * (VERTEX * big);
	NORMAL = lies * NORMAL;
#endif
	if (!shown) { VERTEX = vec3(0.0, -90.0, 0.0); }
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	SPECULAR = 0.5;
	EMISSION = c * (1.0 - COLOR.a) * 2.0;
#ifdef CROWN
	ROUGHNESS = 0.4;
	EMISSION += c * 0.25;
	ALPHA = 0.72;                     // only here: whatever has an alpha is drawn before the sea, and the sea covers it
#else
	ROUGHNESS = 0.35;
#endif
}
