// The song of the Little Choir: sixteen beats, then again. Who sings when is the same sum for
// the singers and for the rings that leave their mouths.
const float BEAT = 1.5;
const float SONG = 24.0;

// When a row starts to sing, as a share of the round.
float comes_in(float row) {
	return 0.13 + row * 0.115;
}

// How loud a singer of that row is right now, 0 to 1. `since` is seconds into the round.
float singing(float row, float mine, float since, float round_long) {
	float now = since / round_long;
	float on = smoothstep(comes_in(row), comes_in(row) + 0.03, now) * (1.0 - smoothstep(0.80, 0.83, now));
	float beat = since / BEAT;
	// Each row holds its note for two beats, one after another. At the high point they all do.
	float turn = mod(floor(beat * 0.5) + row, 4.0);
	float solo = turn < 1.5 ? 1.0 : 0.0;
	float all = smoothstep(0.54, 0.58, now);
	float in_note = fract(beat * 0.5);
	float shape = smoothstep(0.0, 0.16, in_note) * (1.0 - smoothstep(0.62, 0.96, in_note));
	return on * shape * max(solo, all);
}
