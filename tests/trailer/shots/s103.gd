extends "res://tests/trailer/film_shot.gd"
## Bar 3, first half: four casts, four plops on the eighths. The last one lands on the lens.

const DECK := 1.31
const WHO := {"fox": [Vector3(-0.90, DECK, -61.0), Vector3(-3.1, 0, -66.2)], "sheep": [Vector3(0.62, DECK, -61.1), Vector3(0.6, 0, -67.0)],
	"otter": [Vector3(-0.35, DECK, -59.2), Vector3(-1.6, 0, -67.9)], "dragon": [Vector3(0.85, DECK, -59.0), Vector3(-0.35, 0, -69.35)]}
const FLY := 0.36
const PLOPS := [0.24, 0.53, 0.82, 1.08]


func _init() -> void:
	super()
	seconds = 2.0
	still = 0.6
	part = 0.40


func build() -> void:
	super()
	s.bay(2)
	var i := 0
	for name_: String in WHO:
		var from: Vector3 = WHO[name_][0]
		var to_: Vector3 = WHO[name_][1]
		var a := act(name_, from, s.toward(from, to_), "rod", [1.1, 0.9, 1.0, 0.95][i])
		var go_: float = PLOPS[i] - FLY
		a.eyes = to_
		a.bow = -0.34 if go_ < 0.25 else -0.05
		if go_ > 0.22:
			a.when(go_ - 0.24, func() -> void: a.bow = -0.36)
		a.when(maxf(go_ - 0.03, 0.0), func() -> void: a.bow = [0.42, 0.30, 0.50, 0.55][WHO.keys().find(name_)]; if name_ != "sheep": a.jump([1.7, 0.0, 1.2, 2.4][WHO.keys().find(name_)]))
		a.when(PLOPS[i] + 0.12, func() -> void: a.bow = 0.0)
		# Whoever is done looks how the next one does.
		var next: String = WHO.keys()[mini(i + 1, 3)]
		a.when(PLOPS[i] + 0.20, func() -> void: a.eyes = (func() -> Vector3: return who(int(s.CAST[next][0])).bobber) if next != name_ else at)
		i += 1


func play(t: float, delta: float) -> void:
	_t = t
	steps(t, delta)
	var i := 0
	for name_: String in WHO:
		var p := who(int(s.CAST[name_][0]))
		var from: Vector3 = WHO[name_][0]
		var to: Vector3 = WHO[name_][1]
		to.y = Ocean.height(to.x, to.z)
		var down: float = PLOPS[i]
		var let_go := down - FLY
		if t >= let_go:
			var k := clampf((t - let_go) / FLY, 0.0, 1.0)
			p.line = Player.Line.OUT
			var tip := from + Vector3(0, 2.3, -0.9)
			p.bobber = tip.lerp(to, k) + Vector3.UP * 4.0 * 1.35 * k * (1.0 - k)
			p.hook = p.bobber - Vector3(0, 0.6 * float(k >= 1.0), 0)
		if now(t, down):
			world.together.plunge.splash(to, 0.34 if i < 3 else 0.55)
			if i == 3:
				lens.splash(0.8)
				bump(Vector3(0, 1.4, -0.6))
		if t > down + 0.1:
			moods(p).be_glad(0.15)
		i += 1
	# From one float to the next, always a bit late, like somebody who watches.
	var float_ := clampi(int(t / 0.29), 0, 3)
	var eye_on: Vector3 = WHO.values()[float_][1]
	at = Vector3(-1.6 + 0.5 * t, Ocean.height(-1.5, -71.0) + 0.55, -71.3)
	aim = Vector3(lerpf(0.0, eye_on.x, 0.55), 1.15 - 0.25 * t, -63.0)
	zoom = 44.0
	tilt = 0.05 * sin(t * 5.0)
	quick = 9.0
	hand = 1.6
