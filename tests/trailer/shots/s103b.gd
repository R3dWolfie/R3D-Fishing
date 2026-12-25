extends "res://tests/trailer/film_shot.gd"
## Bar 3, second half: all four bite at once. Everybody is pulled forward, feet sliding, rods bent double.

const DECK := 1.31
const WHO := {"fox": [-0.85, -60.0, 0.0], "otter": [-0.75, -57.6, 0.12], "sheep": [0.50, -59.9, 0.05], "dragon": [0.45, -57.5, 0.17]}
const PULL := 0.10


func _init() -> void:
	super()
	seconds = 2.0
	still = 0.5
	part = 0.40


func build() -> void:
	super()
	s.bay(2)
	var i := 0
	for name_: String in WHO:
		var from := Vector3(WHO[name_][0], DECK, WHO[name_][1])
		var a := act(name_, from, 0.0, "rod", [1.1, 1.0, 0.9, 0.95][i])
		a.p.line = Player.Line.OUT
		a.p.bobber = Vector3(-3.0 + 2.0 * i, 0, -66.5 - 0.8 * (i % 2))
		a.p.hook = a.p.bobber
		a.eyes = a.p.bobber
		var now_: float = PULL + float(WHO[name_][2])
		var hard: float = [4.6, 4.4, 5.0, 4.4][i]
		a.when(now_, func() -> void: a.slip = 0.42; a.bow = 0.46; a.hit(Vector3(0, 0, -hard)))
		# Heels in, and the other way with all their weight.
		a.when(now_ + 0.30 + 0.05 * (i % 3), func() -> void: a.slip = 0.75; a.bow = -0.36)
		if name_ == "sheep":
			a.when(now_ + 0.62, func() -> void: a.hit(Vector3(0.0, 0, -1.3)); a.bow = 0.25)
		i += 1


func play(t: float, delta: float) -> void:
	_t = t
	steps(t, delta)
	var i := 0
	for name_: String in WHO:
		var p := who(int(s.CAST[name_][0]))
		var u := maxf(t - PULL - float(WHO[name_][2]), 0.0)
		var on := smoothstep(0.0, 0.07, u)
		var spot := Vector3(-3.0 + 2.0 * i + 0.8 * sin(t * 9.0 + i * 1.7), 0, -66.0 - 0.8 * (i % 2) + 0.5 * cos(t * 8.0 + i))
		spot.y = Ocean.height(spot.x, spot.z) - 0.1
		p.line = Player.Line.FIGHT if u > 0.0 else Player.Line.OUT
		p.tension = lerpf(0.1, 1.0, on)
		p.bobber = spot
		p.hook = spot
		moods(p).oops = i % 2 == 0
		p._critter.talking = 0.85 * on * (1.0 - smoothstep(0.7, 1.0, u))
		if u > 0.0 and fmod(t + i * 0.04, 0.16) < 1.0 / 60.0:
			world.together.plunge.splash(Vector3(spot.x, Ocean.height(spot.x, spot.z), spot.z), 0.35)
		i += 1
	if now(t, PULL + 0.04):
		bump(Vector3(-1.2, -0.6, -1.0))
	at = Vector3(key(t, [[0.0, 4.0], [1.1, 2.9]]), key(t, [[0.0, 1.0], [0.35, 1.25], [1.1, 1.6]]), key(t, [[0.0, -64.0], [1.1, -64.9]]))
	aim = Vector3(-0.1, 2.05, key(t, [[0.0, -59.6], [0.4, -61.0], [1.1, -61.2]]))
	zoom = 50.0
	tilt = key(t, [[0.05, 0.0], [0.25, -0.16], [0.8, -0.05]])
	hand = 1.8
