extends "res://tests/trailer/film_shot.gd"
## Bar 3, first half: four casts, four plops on the eighths. The last one lands on the lens.

const DECK := 1.31
const WHO := {"fox": [Vector3(-1.05, DECK, -60.6), Vector3(-3.1, 0, -66.2)], "sheep": [Vector3(0.25, DECK, -61.2), Vector3(0.6, 0, -67.0)],
	"otter": [Vector3(-0.35, DECK, -60.2), Vector3(-1.6, 0, -67.9)], "dragon": [Vector3(1.05, DECK, -60.8), Vector3(-0.35, 0, -69.35)]}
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
	for name_: String in WHO:
		s.friend(name_, WHO[name_][0], s.toward(WHO[name_][0], WHO[name_][1]), "rod")


func play(t: float, _delta: float) -> void:
	var i := 0
	for name_: String in WHO:
		var p := who(int(s.CAST[name_][0]))
		var from: Vector3 = WHO[name_][0]
		var to: Vector3 = WHO[name_][1]
		to.y = Ocean.height(to.x, to.z)
		var down: float = PLOPS[i]
		var let_go := down - FLY
		# Back with the whole body, forward with a hop, and after it with the nose.
		var back: float = key(t, [[let_go - 0.22, 0.10], [let_go - 0.04, 0.46], [let_go + 0.10, -0.34], [down + 0.1, -0.12]])
		var hop := maxf(0.0, sin(clampf((t - let_go + 0.06) / 0.24, 0.0, 1.0) * PI)) * 0.16
		go(p, from + Vector3(0, hop, 0), s.toward(from, to), back)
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
		if t > down:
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
