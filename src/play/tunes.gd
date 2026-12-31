class_name Tunes
extends RefCounted
## Five songs, and where in one of them everybody is. The notes themselves are written down in
## tools/make_play_sounds.py; how fast a song goes and its key have to say the same there and here.

## beat: seconds. beats: in the whole song. step: beats from one tap of a foot to the next.
## root: the lowest note of its key, for picking notes yourself. feel: how people move to it.
const SONGS := [
	{"id": "morning", "name": "First light", "beat": 60.0 / 92.0, "beats": 64, "step": 1, "root": 67, "feel": "sway"},
	{"id": "sailing", "name": "Round the buoy", "beat": 0.30, "beats": 96, "step": 3, "root": 62, "feel": "sway"},
	{"id": "slow", "name": "Slow tide", "beat": 0.60, "beats": 48, "step": 3, "root": 65, "feel": "slow"},
	{"id": "merry", "name": "Barefoot", "beat": 60.0 / 126.0, "beats": 64, "step": 1, "root": 62, "feel": "dance"},
	{"id": "lullaby", "name": "Sleepy starfish", "beat": 0.42, "beats": 72, "step": 3, "root": 60, "feel": "slow"},
]
const SLOW := 2
const LULLABY := 4
const KINDS := ["guitar", "flute", "drum", "rattle"]
const NOTES := 10                       # from looking down to looking up
const NICE := [0, 2, 4, 7, 9]           # steps of the key that sound well over all of its chords
## The recorded notes to pick, as midi numbers. The ones between are bent a little from these.
const SINGLES := {"guitar": [51, 58, 65, 72], "flute": [63, 70, 77, 84], "piano": [51, 58, 65, 72, 79]}
const LOWEST := {"guitar": 48, "flute": 60, "piano": 60}

static var _streams := {}


static func known(song: Variant) -> bool:
	return song is int and song >= 0 and song < SONGS.size()


static func length(song: int) -> float:
	return float(SONGS[song].beat) * int(SONGS[song].beats)


## Seconds from one tap of a foot to the next.
static func tap(song: int) -> float:
	return float(SONGS[song].beat) * int(SONGS[song].step)


static func stream(file: String) -> AudioStreamOggVorbis:
	if not _streams.has(file):
		var ogg: AudioStreamOggVorbis = load("res://assets/sounds/play/%s.ogg" % file)
		ogg.loop = not file.begins_with("note_")
		_streams[file] = ogg
	return _streams[file]


static func part(song: int, kind: String) -> AudioStreamOggVorbis:
	return stream("%s_%s" % [SONGS[song].id, kind])


## When a song begins that is asked for now. The slow one starts with a sway of the slow dance, so
## whoever dances to it steps on the beat.
static func start(song: int, now: float) -> float:
	return ceilf(now / Sweet.BEAT) * Sweet.BEAT if song == SLOW else now


## The note you pick by looking up or down, from 0 to NOTES - 1.
static func aimed(pitch: float) -> int:
	return clampi(floori(inverse_lerp(-0.62, 0.55, pitch) * NOTES), 0, NOTES - 1)


## Its midi number for an instrument that has notes.
static func midi(song: int, kind: String, note: int) -> int:
	var root := int(SONGS[song].root)
	while root - 12 >= int(LOWEST[kind]):
		root -= 12
	while root < int(LOWEST[kind]):
		root += 12
	return root + 12 * (note / NICE.size()) + int(NICE[note % NICE.size()])


## [the recording, how much faster it plays] for a note picked by hand.
static func single(song: int, kind: String, note: int) -> Array:
	note = clampi(note, 0, NOTES - 1)
	if not SINGLES.has(kind):
		# A drum has a deep middle, a soft leaf and a high rim. A rattle a tick, a shake and a roll.
		var third := note * 3 / NOTES
		return ["note_%s_%d" % [kind, [0, 2, 1][third] if kind == "drum" else [1, 0, 2][third]], 1.0]
	var want := midi(song, kind, note)
	var best := 0
	for i in SINGLES[kind].size():
		if absi(int(SINGLES[kind][i]) - want) < absi(int(SINGLES[kind][best]) - want):
			best = i
	return ["note_%s_%d" % [kind, best], pow(2.0, (want - int(SINGLES[kind][best])) / 12.0)]
