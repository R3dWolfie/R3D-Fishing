extends "res://tests/trailer/film_shot.gd"
## Bar 12. The camera runs down the pier behind all four and jumps in with them. On the third beat it hits
## the water, and everything is blue and still.

const DECK := 1.31
const EDGE := -62.2
const WET := 1.154
const RUNS := 8.6
const LEAP := 3.7
## Lane, how far ahead of the camera, and how it jumps.
const WHO := {"fox": [-0.80, 1.3, 0.0], "sheep": [0.50, 2.0, 0.0], "otter": [-0.15, 2.8, 1.0], "dragon": [1.00, 1.5, 0.0]}
var down := {}


func _init() -> void:
	super()
	seconds = 3.0
	still = 0.5
	part = 0.36
	hand = 2.2


func build() -> void:
	super()
	s.bay(2)
	for name_: String in WHO:
		s.friend(name_, Vector3(WHO[name_][0], DECK, _start() - float(WHO[name_][1])), 0.0)


## The camera's own feet: it leaves the edge so that it's in the water on the beat.
func _start() -> float:
	return EDGE + RUNS * (WET - _air(DECK + 0.45))


static func _air(high: float) -> float:
	return (LEAP + sqrt(LEAP * LEAP + 2.0 * Player.GRAVITY * high)) / Player.GRAVITY


func play(t: float, _delta: float) -> void:
	for name_: String in WHO:
		var p := who(int(s.CAST[name_][0]))
		var row: Array = WHO[name_]
		var z := _start() - float(row[1]) - RUNS * t
		var air := (EDGE - z) / RUNS
		var y := DECK + absf(sin(t * 15.0 + float(row[1]))) * 0.09
		if air > 0.0:
			y = DECK + LEAP * air - Player.GRAVITY * 0.5 * air * air
		var sea := Ocean.height(float(row[0]), z)
		if y < sea - 0.5 and not down.has(p.id):
			down[p.id] = [t, z, sea]
			world.together.plunge.splash(Vector3(float(row[0]), sea, z), 1.5)
			puff(Vector3(float(row[0]), sea - 1.0, z))
		if down.has(p.id):
			# In deep, slower, and they look round for each other.
			var u: float = t - float(down[p.id][0])
			var far: float = float(down[p.id][1]) - 3.9 * (1.0 - exp(-2.2 * u))
			p.swimming = true
			moods(p).fall = 0.75 * (1.0 - smoothstep(0.25, 0.7, u))
			moods(p).be_glad(0.2 if u > 0.3 else 0.0)
			if fmod(t + p.id * 0.13, 0.42) < 1.0 / 60.0:
				puff(p.global_position + Vector3(0, 1.0, 0))
			go(p, Vector3(float(row[0]) * (1.0 + 1.7 * (1.0 - exp(-2.0 * u))), sea - 0.9 - 1.6 * (1.0 - exp(-2.8 * u)) + 0.35 * smoothstep(0.7, 1.4, u), far), PI * (0.62 if float(row[0]) > 0.0 else -0.62) * smoothstep(0.25, 0.9, u), 0.0)
			continue
		moods(p).fall = 0.95 if air > 0.05 else 0.0
		if air > 0.05:
			moods(p).be_glad(0.2)
		# Hands up, a turn in the air for the one, a somersault for the other.
		go(p, Vector3(float(row[0]) + 0.12 * sin(t * 7.0 + float(row[1])), y, z), 0.0, -0.22 if air <= 0.0 else -TAU * float(row[2]) * smoothstep(0.05, 0.65, air) - 0.2)
	var mine := _start() - RUNS * t
	var flight := (EDGE - mine) / RUNS
	if t < WET:
		var eye := DECK + 0.95 + 0.12 * absf(sin(t * 13.0))
		if flight > 0.0:
			eye = DECK + 0.95 + LEAP * flight - Player.GRAVITY * 0.5 * flight * flight
		at = Vector3(0.1 + 0.10 * sin(t * 6.5), eye, mine + 1.0)
		aim = at + Vector3(0.05 * sin(t * 6.5), key(t, [[0.0, -0.06], [0.7, -0.10], [WET, -0.85]]), -1.0) * 4.0
		quick = 60.0
		turns = 18.0
		tilt = 0.09 * sin(t * 6.5)
	else:
		var u := t - WET
		at = Vector3(0.1, -0.35 - 1.75 * (1.0 - exp(-3.2 * u)), _start() - RUNS * WET + 1.0 - 0.9 * (1.0 - exp(-3.0 * u)))
		aim = Vector3(0.1 + 0.3 * sin(u), -1.75 + 0.15 * u, _start() - RUNS * WET - 5.2)
		quick = 14.0
		turns = 6.0
		tilt = 0.10 * exp(-2.0 * u)
		hand = 0.6
	if now(t, WET - 0.02):
		lens.splash(0.0, 0.05)
		for k in 5:
			puff(Vector3(0.1 + 0.5 * sin(k * 2.4), -0.7 - 0.25 * k, mine + 0.2 - 0.5 * k))
	zoom = key(t, [[0.0, 66.0], [WET, 78.0], [2.3, 64.0]])
