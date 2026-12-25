extends "res://tests/trailer/film_shot.gd"
## Bars 6 and 7. A home in two bars, a handful of pieces on every eighth, four with hammers running about.
## The day runs into the evening, the camera goes round once and comes down on the last beat.

const Home := preload("res://tests/trailer/home.gd")
const EIGHTH := 0.28846
const STEPS := 16
const LEAD := 44.0 / 60.0           # so long the drawing takes: the eighths are counted from the cut
const WHO := ["otter", "fox", "dragon", "sheep"]
## Where they have something to do. Everybody has their own side of the house, so nobody runs through a wall.
const PLACES := {
	"otter": [Vector2(5.6, -50.7), Vector2(8.4, -50.8), Vector2(6.2, -50.7), Vector2(8.6, -50.7), Vector2(5.4, -50.7)],
	"fox": [Vector2(9.0, -48.3), Vector2(11.2, -50.9), Vector2(9.0, -49.3), Vector2(10.4, -48.3), Vector2(9.2, -49.4)],
	"dragon": [Vector2(3.3, -43.2), Vector2(3.2, -47.2), Vector2(5.8, -45.8), Vector2(3.3, -46.4), Vector2(3.2, -47.6)],
	"sheep": [Vector2(14.8, -42.9), Vector2(14.8, -46.4), Vector2(14.8, -43.6), Vector2(14.8, -46.8), Vector2(14.8, -44.4)]}
## The last thing: the windows light up, and everybody stops for a look.
const LIT := 3.18
const ENDS := {"otter": Vector2(5.8, -50.5), "fox": Vector2(9.2, -49.4), "dragon": Vector2(3.3, -47.4), "sheep": Vector2(14.8, -47.6)}
var done := 0


func _init() -> void:
	super()
	seconds = 5.2
	still = 3.0
	part = 0.44


func build() -> void:
	super()
	s.bay(2)
	Home.grow(base, 20)               # the floor is there, everything else comes
	for i in 4:
		var a := act(WHO[i], _spot(i, 0), 0.0, "hammer", [1.0, 1.15, 0.9, 1.05][i])
		_errand(a, i, 1, 0.10 + 0.13 * i)
		var end: Vector2 = ENDS[WHO[i]]
		a.when(LIT + 0.10 * i, func() -> void: a.to(Vector3(end.x, 1.31, end.y), Player.WALK); a.p.swinging = false; a.bow = -0.06; a.eyes = Vector3(10.5, 5.6, -45.0); s.hold(a.p, ""))
		a.when(LIT + 0.62 + 0.13 * i, func() -> void: a.jump(2.6 + 0.35 * i); a.moods().be_glad(3.0))


## Go there, hammer, look what the others do, go on. Nobody takes as long as the one beside them.
func _errand(a: Actor, i: int, n: int, second: float) -> void:
	if second > LIT - 0.5:
		return
	var there := _spot(i, n)
	a.when(second, func() -> void: a.to(there, Player.RUN); a.faces = null; a.eyes = there; a.p.swinging = false; a.bow = 0.0)
	var arrives := second + _spot(i, n - 1).distance_to(there) / (Player.RUN * a.own) + 0.12
	a.when(arrives, func() -> void: a.eyes = there + Vector3(sin(n * 2.0 + i), 0.6, cos(n * 2.0 + i)) * 1.5; a.bow = 0.20)
	for k in 1 + (i + n) % 2:
		a.when(arrives + 0.10 + 0.24 * k, func() -> void: a.p.swinging = true; a.bow = 0.34)
		a.when(arrives + 0.22 + 0.24 * k, func() -> void: a.bow = 0.05)
	_errand(a, i, n + 1, arrives + 0.42 + 0.24 * ((i + n) % 2) + 0.07 * ((i * 3 + n) % 3))


func _spot(i: int, step: int) -> Vector3:
	var mine: Array = PLACES[WHO[i]]
	var p: Vector2 = mine[step % mine.size()]
	return Vector3(p.x, 1.31, p.y)


func play(t: float, _delta: float) -> void:
	# At the cut the floor is there and the first walls stand; from then on every eighth.
	var step := clampi(int((t + LEAD + 0.02) / EIGHTH) - 2, 0, STEPS - 2) if t > 0.0 else 0
	if step > done:
		done = step
		Home.grow(base, 20 + int(ceilf((Home.count() - 20) * step / float(STEPS - 3))), true)
		bump(Vector3(0.0, -0.5, 0.0))
	Clock.now = Clock.DAY * (day + key(t, [[0.0, 0.44], [2.2, 0.60], [3.86, 0.715]]))
	_t = t
	steps(t, _delta)
	# Once round, from high up down to the rail.
	var a: float = key(t, [[0.0, 1.75], [3.8, -0.72]])
	var far: float = key(t, [[0.0, 16.0], [2.0, 13.0], [3.86, 10.8]])
	at = Vector3(9.4 + sin(a) * far, key(t, [[0.0, 8.6], [1.9, 5.4], [3.86, 3.7]]), -46.8 - cos(a) * far)
	aim = Vector3(key(t, [[0.0, 9.4], [3.86, 7.6]]), key(t, [[0.0, 1.6], [3.86, 2.75]]), key(t, [[0.0, -46.6], [3.86, -45.6]]))
	zoom = key(t, [[0.0, 52.0], [3.86, 58.0]])
	tilt = key(t, [[0.0, 0.10], [2.0, -0.05], [3.86, 0.0]])
	quick = 12.0
	hand = 0.8
