// When a lantern is lit, and how it flickers.
uniform float now = 0.0;             // seconds into the ride
uniform float gone = -1.0;           // seconds into the goodbye

float lantern_on(vec4 own) {
	float from = own.y * 20.0;
	// It catches, dips once and then burns. In the end those farthest off go out first.
	float since = now - from;
	float dip = (since - 0.55) / 0.16;                 // times itself: pow() of something below 0 is no number here
	float on_ = smoothstep(0.0, 0.35, since) * (1.0 - 0.45 * exp(-dip * dip));
	return on_ * (1.0 - smoothstep(0.0, 1.4, gone - (15.0 - from * 1.0)));
}

float lantern_flicker(float own, float time) {
	return 0.90 + 0.07 * sin(time * (5.0 + own * 3.0) + own * 60.0) + 0.05 * sin(time * 13.0 + own * 90.0);
}
