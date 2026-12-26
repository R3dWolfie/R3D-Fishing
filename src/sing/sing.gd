class_name Sing
extends RefCounted
## A small singing machine. It makes words out of sounds and a tune out of the words, all
## while the game runs, so everybody can turn every knob. Nothing in it is a recording.

const RATE := 24000
const STEP := 48                 # samples to a frame of the slow things: 2 ms
const FRAME := float(STEP) / RATE
const TABLE := 1024
const TAIL := 0.30

## What a player can turn: how far, what it is when nobody touched it, and the words at both ends.
const KNOBS := {
	"high": [20, 12, "Low", "High"], "size": [10, 5, "Big", "Tiny"],
	"tune": [10, 5, "Flat", "Tuneful"], "pace": [10, 5, "Slow", "Quick"],
	"slide": [10, 6, "Steps", "Slides"], "bright": [10, 6, "Soft", "Bright"],
	"wobble": [10, 4, "Steady", "Wobbly"], "shake": [10, 5, "Lazy", "Nervous"],
	"air": [10, 0, "Clear", "Airy"], "nose": [10, 0, "Open", "Nosy"],
	"growl": [10, 0, "Smooth", "Growly"], "tin": [10, 0, "Warm", "Tin can"],
	"retro": [10, 0, "New", "Retro"], "echo": [10, 3, "Close", "Echoey"],
}
## Who sings along, in half tones from you.
const FRIENDS := [["Alone", []], ["Twin", [0.10, -0.11]], ["Duet", [4.0]], ["Octave", [12.05]], ["Trio", [4.0, 7.03]], ["Robots", [7.0, 12.0]], ["Choir", [4.0, 7.06, 12.05, -0.09]]]
const MOODS := [["Happy", [0, 2, 4, 7, 9]], ["Sad", [0, 3, 5, 7, 10]], ["Strange", [0, 1, 6, 7, 11]]]
## Ready voices to start from.
const SINGERS := {
	"Star": {"high": 9, "size": 5}, "River": {"high": 10, "size": 3},
	"Tiny": {"high": 17, "size": 9, "tune": 6, "pace": 7, "wobble": 3, "shake": 8, "bright": 5},
	"Bear": {"high": 2, "size": 1, "tune": 4, "pace": 4, "bright": 8, "shake": 2},
	"Cloud": {"high": 11, "slide": 8, "bright": 1, "air": 8, "wobble": 3, "shake": 3},
	"Console": {"high": 13, "slide": 0, "wobble": 0, "bright": 8, "retro": 5},
	"Chorus": {"high": 10, "bright": 5, "echo": 6, "friends": 6},
	"Rock": {"high": 8, "tune": 7, "bright": 9, "growl": 8, "wobble": 5, "mood": 1},
	"Tin": {"high": 8, "size": 4, "tune": 0, "slide": 0, "wobble": 0, "bright": 8, "tin": 8, "friends": 5},
	"Opera": {"high": 11, "size": 3, "tune": 9, "pace": 1, "slide": 8, "wobble": 9, "bright": 7, "echo": 7},
	"Idol": {"high": 14, "size": 7, "tune": 7, "pace": 6, "slide": 2, "wobble": 5, "shake": 6, "bright": 9, "friends": 1},
	"Sleepy": {"high": 6, "size": 3, "tune": 4, "pace": 2, "slide": 10, "wobble": 2, "shake": 1, "bright": 2, "air": 4, "mood": 1},
	"Leek": {"high": 10, "size": 6, "tune": 6, "pace": 6, "slide": 3, "wobble": 3, "shake": 6, "bright": 8, "nose": 2},
	"Baguette": {"high": 10, "size": 6, "tune": 8, "pace": 7, "slide": 3, "wobble": 5, "shake": 6, "bright": 9, "nose": 8, "growl": 2, "echo": 2},
}

## The shape of the mouth: three hums of it, in Hz.
const VOWELS := {
	"IY": [300, 2350, 3050], "IH": [410, 2020, 2650], "EH": [570, 1870, 2550], "AE": [720, 1720, 2480], "AA": [770, 1180, 2500],
	"AO": [590, 900, 2500], "AH": [640, 1230, 2450], "UH": [450, 1060, 2300], "UW": [330, 930, 2300], "ER": [490, 1350, 1700],
}
const GLIDES := {
	"EY": [520, 1950, 2550, 320, 2300, 2950], "AY": [760, 1250, 2500, 360, 2150, 2700], "OW": [540, 980, 2450, 380, 820, 2350],
	"AW": [760, 1300, 2500, 420, 900, 2400], "OY": [560, 880, 2450, 360, 2100, 2650],
}
## Mouth, how loud the hum is, and seconds.
const HUMS := {
	"M": [260, 1000, 2200, 0.42, 0.075], "N": [260, 1550, 2550, 0.42, 0.07], "NG": [260, 2050, 2650, 0.42, 0.08], "L": [370, 1080, 2700, 0.62, 0.07],
	"R": [340, 1120, 1560, 0.62, 0.075], "W": [310, 720, 2250, 0.6, 0.07], "Y": [290, 2300, 3000, 0.6, 0.06],
}
## Where the hiss is, how wide, how loud, seconds, and how loud the hum under it is.
const HISSES := {
	"S": [6800, 2600, 0.34, 0.10, 0.0], "SH": [3300, 1500, 0.36, 0.10, 0.0], "F": [5200, 5200, 0.12, 0.085, 0.0], "TH": [5600, 5200, 0.10, 0.08, 0.0],
	"Z": [6800, 2600, 0.20, 0.08, 0.30], "ZH": [3300, 1500, 0.22, 0.08, 0.3], "V": [5000, 5000, 0.06, 0.06, 0.42], "DH": [5200, 5000, 0.04, 0.05, 0.5], "HH": [1700, 2600, 0.16, 0.06, 0.0],
}
const POPS := {
	"P": [1000, 900, false], "T": [4600, 2200, false], "K": [2100, 1100, false], "B": [900, 800, true], "D": [3900, 2000, true], "G": [1900, 1000, true],
	"CH": [3600, 1700, false], "JH": [3600, 1700, true],
}


class Sound:
	var kind := ""
	var from := 0.0
	var to := 0.0
	var note := NAN              # vowels carry the tune
	var loud := 1.0
	var strong := false
	var last := false            # before a breath
	var word := 0
	var long := false            # in a word with more than one or two sounds
	var caps := false


var voice := {}                  # the knobs, turned into numbers
var sounds: Array[Sound] = []
var words := 0
var length := 0.0
var clip: AudioStreamWAV         # when it's ready
var _seed := 0
var _task := -1


## A proper voice out of whatever came over the network or out of a file. Empty: the animal's own.
static func tidy(raw: Variant) -> Dictionary:
	if raw is not Dictionary or raw.is_empty():
		return {}
	var out := {}
	for key: String in KNOBS:
		var at: Variant = raw.get(key, KNOBS[key][1])
		out[key] = int(clampf(at, 0, KNOBS[key][0])) if at is int or at is float and is_finite(at) else KNOBS[key][1]
	for pair: Array in [["friends", FRIENDS], ["mood", MOODS]]:
		var at: Variant = raw.get(pair[0], 0)
		out[pair[0]] = int(clampf(at, 0, pair[1].size() - 1)) if at is int or at is float and is_finite(at) else 0
	return out


static func surprise() -> Dictionary:
	var out := {}
	for key: String in KNOBS:
		out[key] = randi_range(0, KNOBS[key][0])
	# The strong spices only now and then, or every one of them would be a broken radio.
	for key: String in ["air", "nose", "growl", "tin", "retro"]:
		if randf() < 0.68:
			out[key] = 0
	out.pace = randi_range(2, 8)
	out.echo = randi_range(0, 6)
	out.friends = randi_range(1, FRIENDS.size() - 1) if randf() < 0.35 else 0
	out.mood = randi_range(0, MOODS.size() - 1)
	return tidy(out)


func _init(song: Dictionary, text: String) -> void:
	var k := tidy(song if not song.is_empty() else {"high": 12})
	_seed = text.hash()
	voice = {
		"root": 40.0 + 2.0 * k.high, "size": 0.74 + 0.06 * k.size, "wide": k.tune / 5.0, "slow": 1.6 * pow(0.375, k.pace / 10.0),
		"glide": 0.0025 * pow(50.0, k.slide / 10.0), "wobble": 0.9 * pow(k.wobble / 10.0, 1.5), "shake": 3.5 + 0.5 * k.shake, "tilt": 1.55 - 0.1 * k.bright,
		"air": k.air / 8.0, "nose": k.nose / 10.0, "growl": k.growl / 11.0, "tin": k.tin / 14.0, "retro": k.retro, "echo": k.echo / 3.0,
		"friends": FRIENDS[k.friends][1], "scale": MOODS[k.mood][1],
	}


static func is_vowel(kind: String) -> bool:
	return VOWELS.has(kind) or GLIDES.has(kind)


## Adds the sounds of one word from `at` on. Returns when it's over.
func add(phones: PackedStringArray, at: float, caps: bool, breath: bool) -> float:
	var vowels := 0
	var strong := -1
	for i in phones.size():
		if is_vowel(phones[i]):
			vowels += 1
			if strong < 0 and phones[i] not in ["AH", "ER", "IH"]:
				strong = i
	if vowels == 0:
		return at
	var n := 0
	for i in phones.size():
		var s := Sound.new()
		s.kind = phones[i]
		s.word = words
		s.caps = caps
		s.long = phones.size() > 2
		s.from = at
		var time := 0.0
		if is_vowel(s.kind):
			n += 1
			s.strong = i == strong or strong < 0 and n == 1 or vowels == 1
			s.last = breath and n == vowels
			time = (0.115 if s.strong else 0.075) * (1.12 if GLIDES.has(s.kind) else 1.0) * (1.75 if s.last else 1.0) * (1.35 if caps else 1.0) * (0.72 if phones.size() <= 2 and not breath else 1.0) * float(voice.slow)
			s.loud = 1.15 if caps else (1.0 if s.strong else 0.8)
		else:
			if HUMS.has(s.kind):
				time = HUMS[s.kind][4]
			elif HISSES.has(s.kind):
				time = HISSES[s.kind][3]
			else:
				time = 0.12 if s.kind in ["CH", "JH"] else (0.055 if POPS[s.kind][2] else 0.075)
			time *= 0.82 * sqrt(voice.slow)
			s.loud = 1.15 if caps else 1.0
		at += time
		s.to = at
		sounds.append(s)
	words += 1
	length = at
	return at


## The tune: a line that comes down slowly, jumps up on what's strong, and goes up at the end of a question.
func compose(asks: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var start := 2 + rng.randi_range(0, 1)
	var ups := 0
	for s: Sound in sounds:
		if not is_vowel(s.kind):
			continue
		var step := start + (2 if s.strong and s.long else 0) + (1 if s.caps else 0) - roundi(2.2 * s.word / maxi(1, words - 1)) + rng.randi_range(-1, 1)
		if asks and s.word == words - 1:
			step += 1 + 2 * ups
			ups = 1
		step = clampi(roundi(2.0 + (step - 2) * float(voice.wide)), -3, 9)      # higher would be a whistle
		s.note = float(voice.root)
		if voice.wide > 0.0:
			s.note += 12.0 * floorf(step / 5.0) + float(voice.scale[posmod(step, 5)])


## Makes the sound beside the game, and leaves it in `clip`.
func start() -> void:
	_task = WorkerThreadPool.add_task(func() -> void: clip = render(), false, "a voice")


func ready() -> bool:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	return _task < 0 and clip != null


## For whoever can't come back later.
func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


static func _smooth(row: PackedFloat32Array, seconds: float) -> PackedFloat32Array:
	var half := maxi(0, roundi(seconds / FRAME / 4.0))
	if half == 0:
		return row
	var size := row.size()
	for again in 2:                      # twice a plain average is a soft one
		var sum := 0.0
		var out := PackedFloat32Array()
		out.resize(size)
		for i in range(-half, half + 1):
			sum += row[clampi(i, 0, size - 1)]
		for i in size:
			out[i] = sum / (half * 2 + 1)
			sum += row[mini(i + half + 1, size - 1)] - row[maxi(i - half, 0)]
		row = out
	return row


## One turn of the voice: many overtones for a bright one, few for a soft one.
static func _wave(tilt: float, highest: float, odd: bool) -> PackedFloat32Array:
	var wave := PackedFloat32Array()
	wave.resize(TABLE + 1)
	var most := clampi(int(10500.0 / highest), 1, 110)
	for h in range(1, most + 1, 2 if odd else 1):
		var loud := pow(h, -tilt)
		var turn := TAU * h / TABLE
		for i in TABLE:
			wave[i] += sin(turn * i) * loud
	wave[TABLE] = wave[0]
	return wave


## Hiss of a certain height into `into`, between two times.
static func _hiss(into: PackedFloat32Array, rng: RandomNumberGenerator, from: float, to: float, high: float, wide: float, loud: float, shape: int) -> void:
	var a := int(from * RATE)
	var n := mini(int((to - from) * RATE), into.size() - a)
	if n < 8:
		return
	var turn := TAU * minf(high, 10500.0) / RATE
	var alpha := sin(turn) * minf(wide * 1.9 / high, 2.2) / 2.0
	var b := alpha / (1.0 + alpha)
	var c := -2.0 * cos(turn) / (1.0 + alpha)
	var d := (1.0 - alpha) / (1.0 + alpha)
	var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0; var z1 := 0.0; var z2 := 0.0
	var row := PackedFloat32Array()
	row.resize(n)
	var power := 0.0
	for i in n:
		var x := rng.randf() * 2.0 - 1.0
		var y := b * (x - x2) - c * y1 - d * y2
		var z := b * (y - y2) - c * z1 - d * z2
		x2 = x1; x1 = x; y2 = y1; y1 = y; z2 = z1; z1 = z
		row[i] = z
		power += z * z
	var gain := loud * sqrt(wide * 1.2533 / 24000.0) / maxf(sqrt(power / n), 0.0001)
	for i in n:
		var u := float(i) / n
		var env := pow(sin(PI * u), 0.6) if shape == 0 else (1.0 - 0.85 * u if shape == 1 else sin(PI * u) * sin(PI * u))
		into[a + i] += row[i] * gain * env


func render() -> AudioStreamWAV:
	var frames := int((length + TAIL) / FRAME) + 2
	var size := (frames - 1) * STEP
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	# ---- the slow things: mouth, tune, breath
	var mouth: Array[PackedFloat32Array] = []
	for z in 3:
		var row := PackedFloat32Array()
		row.resize(frames)
		mouth.append(row)
	var hum := mouth[0].duplicate()
	var note := hum.duplicate()
	var open := hum.duplicate()
	var puff := hum.duplicate()
	var hiss := PackedFloat32Array()
	hiss.resize(size)
	var last := [500.0, 1500.0, 2500.0]
	var end := 0
	for i in sounds.size():
		var s := sounds[i]
		var a := int(s.from / FRAME)
		var b := mini(int(s.to / FRAME), frames)
		var next := last
		for j in range(i + 1, sounds.size()):
			if VOWELS.has(sounds[j].kind) or GLIDES.has(sounds[j].kind):
				next = (VOWELS.get(sounds[j].kind, GLIDES.get(sounds[j].kind)) as Array).slice(0, 3)
				break
		var one: Array = last
		var two: Array = next
		var loud := 0.0
		if VOWELS.has(s.kind):
			one = VOWELS[s.kind]; two = one; loud = 0.95 * s.loud
		elif GLIDES.has(s.kind):
			one = GLIDES[s.kind].slice(0, 3); two = GLIDES[s.kind].slice(3); loud = 0.95 * s.loud
		elif HUMS.has(s.kind):
			one = HUMS[s.kind].slice(0, 3); two = one; loud = HUMS[s.kind][3] * s.loud
		elif HISSES.has(s.kind):
			var h: Array = HISSES[s.kind]
			loud = h[4] * s.loud
			if s.kind == "HH":
				for f in range(a, b):
					puff[f] = 0.75 * pow(sin(PI * float(f - a) / (b - a)), 0.6)
			else:
				_hiss(hiss, rng, s.from, s.to, h[0], h[1], h[2] * 4.2 * s.loud, 0)
		else:
			var p: Array = POPS[s.kind]
			loud = 0.10 if p[2] else 0.0
			_hiss(hiss, rng, maxf(s.from, s.to - (0.014 if p[2] else 0.030)), s.to, p[0], p[1], (0.9 if p[2] else 1.5) * s.loud, 1)
			if s.kind in ["CH", "JH"]:
				_hiss(hiss, rng, (s.from + s.to) / 2.0, s.to, 3300, 1500, 1.5, 2)
		for f in range(a, b):
			var u := clampf(float(f - a) / maxi(b - a, 1) * 1.35 - 0.2, 0.0, 1.0)
			for z in 3:
				mouth[z][f] = one[z] + (two[z] - one[z]) * u
			hum[f] = loud
			note[f] = s.note if not is_nan(s.note) else 0.0
			open[f] = 1.0 if not is_nan(s.note) else 0.0
		last = two
		end = b
	var coming := float(voice.root)
	for s: Sound in sounds:
		if not is_nan(s.note):
			coming = s.note
	for f in range(frames - 1, -1, -1):
		if note[f] > 0.0:
			coming = note[f]
		note[f] = coming
	for z in 3:
		var stay := mouth[z][maxi(end - 1, 0)]
		for f in frames:
			if f >= end:
				mouth[z][f] = stay
			elif mouth[z][f] <= 0.0:
				mouth[z][f] = 500.0 * (1 + 2 * z)
		mouth[z] = _smooth(mouth[z], 0.040)
	hum = _smooth(hum, 0.013)
	puff = _smooth(puff, 0.008)
	open = _smooth(open, 0.054)
	note = _smooth(note, voice.glide)
	var highest := 0.0
	for f in frames:
		highest = maxf(highest, note[f])
	# ---- the throat
	var sings: Array[float] = [0.0]
	for off: float in voice.friends:
		sings.append(off)
	var many := sings.size()
	var waves: Array[PackedFloat32Array] = []
	var phases := PackedFloat64Array()
	phases.resize(many)
	var steps := PackedFloat64Array()
	steps.resize(many)
	for k in many:
		waves.append(_wave(voice.tilt, 440.0 * pow(2.0, (highest + sings[k] + 1.0 - 69.0) / 12.0), voice.retro >= 4))
		phases[k] = k * 0.27
	var small: float = voice.size
	var nose: float = voice.nose
	var air: float = voice.air
	var growl: float = voice.growl
	var clear := 1.0 - 0.45 * minf(1.0, air)
	air *= 0.55
	var r1 := exp(-PI * (75.0 + 190.0 * nose) / RATE); var r2 := exp(-PI * 105.0 / RATE); var r3 := exp(-PI * 150.0 / RATE); var r4 := exp(-PI * 260.0 / RATE)
	var c1 := -r1 * r1; var c2 := -r2 * r2; var c3 := -r3 * r3; var c4 := -r4 * r4
	var b4 := 2.0 * r4 * cos(TAU * minf(4600.0, 3650.0 * small) / RATE)
	var a4 := 1.0 - b4 - c4
	# A nose is one more small room, beside the mouth.
	var rn := exp(-PI * 220.0 / RATE); var cn := -rn * rn; var bn := 2.0 * rn * cos(TAU * 1050.0 * small / RATE); var an := (1.0 - bn - cn) * 1.6 * nose
	var p1 := 0.0; var q1 := 0.0; var p2 := 0.0; var q2 := 0.0; var p3 := 0.0; var q3 := 0.0; var p4 := 0.0; var q4 := 0.0; var pn := 0.0; var qn := 0.0
	var out := PackedFloat32Array()
	out.resize(size)
	var peak := 0.0001
	var before := 0.0
	var rough := 0.0
	var i := 0
	var wave0 := waves[0]
	for f in frames - 1:
		var t := f * FRAME
		var b1 := 2.0 * r1 * cos(TAU * mouth[0][f] * small / RATE)
		var b2 := 2.0 * r2 * cos(TAU * mouth[1][f] * small * (1.0 + 0.08 * nose) / RATE)
		var b3 := 2.0 * r3 * cos(TAU * minf(mouth[2][f] * small, 4400.0) / RATE)
		var a1 := 1.0 - b1 - c1; var a2 := 1.0 - b2 - c2; var a3 := 1.0 - b3 - c3
		var tone := note[f] + pow(open[f], 3.0) * float(voice.wobble) * sin(TAU * float(voice.shake) * t)
		for k in many:
			steps[k] = 440.0 * pow(2.0, (tone + sings[k] - 69.0) / 12.0) * (1.0 + 0.002 * sin(TAU * (0.7 + 0.3 * k) * t + k * 2.0)) / RATE
		var loud := hum[f]
		var more := (hum[f + 1] - loud) / STEP
		var blow := puff[f]
		var quiet := loud < 0.0005 and hum[f + 1] < 0.0005 and blow < 0.0005
		if quiet and absf(p4) < 0.0001:
			i += STEP
			for k in many:
				phases[k] = fposmod(phases[k] + steps[k] * STEP, 6.0)
			continue
		for s in STEP:
			var at := phases[0] + steps[0]
			if at >= 6.0:
				at -= 6.0
			phases[0] = at
			var spot := (at - floorf(at)) * TABLE
			var cell := int(spot)
			var x := wave0[cell] + (wave0[cell + 1] - wave0[cell]) * (spot - cell)
			for k in range(1, many):
				var ph := phases[k] + steps[k]
				if ph >= 6.0:
					ph -= 6.0
				phases[k] = ph
				x += waves[k][int((ph - floorf(ph)) * TABLE)] * 0.7
			if growl > 0.0:
				rough += (rng.randf() - 0.5) * 0.05 - rough * 0.012
				x *= (1.0 - growl * 0.5 * (1.0 + sin(PI * at + 0.6 * sin(TAU * at / 3.0)))) * (1.0 + 2.0 * growl * rough)
			loud += more
			x *= loud * clear
			if air > 0.0 or blow > 0.0:
				var white := rng.randf() * 2.0 - 1.0
				x += (white - before) * loud * air * 1.7 + white * blow * 1.7
				before = white
			var n := an * x + bn * pn + cn * qn
			qn = pn; pn = n
			x = a1 * x + b1 * p1 + c1 * q1
			q1 = p1; p1 = x
			x = a2 * (x + n) + b2 * p2 + c2 * q2
			q2 = p2; p2 = x
			x = a3 * x + b3 * p3 + c3 * q3
			q3 = p3; p3 = x
			x = a4 * x + b4 * p4 + c4 * q4
			q4 = p4; p4 = x
			out[i] = x
			if x > peak:
				peak = x
			i += 1
	return _finish(out, hiss, peak)


## The room, the tin, the old console, and an even loudness.
func _finish(dry: PackedFloat32Array, hiss: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var size := dry.size()
	var gain := 1.0 / peak
	for i in size:
		dry[i] = dry[i] * gain + hiss[i] * 0.16
	var far := 1.0 + maxf(0.0, float(voice.echo) - 1.0) * 1.8
	var d1 := int(0.011 * far * RATE); var d2 := int(0.019 * far * RATE); var d3 := int(0.031 * far * RATE); var d4 := int(0.047 * far * RATE)
	var wet := minf(1.7, float(voice.echo))
	var g1 := 0.22 * wet; var g2 := -0.16 * wet; var g3 := 0.11 * wet; var g4 := -0.08 * wet
	var tin: float = voice.tin
	var hold := 1 + roundi(voice.retro * 0.6)
	var levels := 26.0 - 2.0 * float(voice.retro)
	var turn := TAU * 88.0 / RATE
	var comb := int(0.006 * RATE)
	var low := 0.0
	var soft := 0.0
	var softer := 0.0
	var kept := 0.0
	var power := 0.0
	var heard := 1
	var out := PackedFloat32Array()
	out.resize(size)
	for i in size:
		var x := dry[i]
		if i >= d4:
			x += dry[i - d1] * g1 + dry[i - d2] * g2 + dry[i - d3] * g3 + dry[i - d4] * g4
		elif i >= d1:                          # one after the other, or their start would click
			x += dry[i - d1] * g1 + (dry[i - d2] * g2 if i >= d2 else 0.0) + (dry[i - d3] * g3 if i >= d3 else 0.0)
		low += (x - low) * 0.036               # nothing under 140 Hz
		x -= low
		soft += (x - soft) * 0.86
		softer += (soft - softer) * 0.86
		x = tanh(softer * 1.5)
		if tin > 0.0:
			x *= 1.0 - tin + tin * sin(turn * i)
			if i >= comb:
				x += 0.5 * out[i - comb]
		if hold > 1:
			if i % hold == 0:
				kept = roundf(x * levels) / levels
			x = kept
		out[i] = x
		if absf(x) > 0.02:
			power += x * x
			heard += 1
	gain = minf(3.0, 0.30 / maxf(sqrt(power / heard), 0.001))
	var data := PackedByteArray()
	data.resize(size * 2)
	for i in size:
		data.encode_s16(i * 2, int(tanh(out[i] * gain) * 31000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
