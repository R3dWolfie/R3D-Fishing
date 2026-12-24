extends "res://tests/trailer/film_shot.gd"
## Bars 6 and 7. A home in two bars, a handful of pieces on every eighth, four with hammers running about.
## The day runs into the evening, the camera goes round once and comes down on the last beat.

const Home := preload("res://tests/trailer/home.gd")
const EIGHTH := 0.28846
const STEPS := 16
const LEAD := 44.0 / 60.0           # so long the drawing takes: the eighths are counted from the cut
const WHO := ["otter", "fox", "dragon", "sheep"]
## Where somebody has something to do, over the whole floor.
const PLACES := [Vector2(5.0, -42.5), Vector2(8.4, -46.6), Vector2(13.0, -45.6), Vector2(6.4, -50.6), Vector2(15.4, -50.2), Vector2(11.2, -51.0), Vector2(3.6, -47.4), Vector2(15.2, -42.6), Vector2(9.0, -49.2)]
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
		s.friend(WHO[i], _spot(i, 0), 0.0, "hammer")


func _spot(i: int, step: int) -> Vector3:
	var p: Vector2 = PLACES[(i * 2 + step * (3 if i % 2 else 4) + i * step) % PLACES.size()]
	return Vector3(p.x, 1.31, p.y)


func play(t: float, _delta: float) -> void:
	# At the cut the floor is there and the first walls stand; from then on every eighth.
	var step := clampi(int((t + LEAD + 0.02) / EIGHTH) - 2, 0, STEPS - 2) if t > 0.0 else 0
	if step > done:
		done = step
		Home.grow(base, 20 + int(ceilf((Home.count() - 20) * step / float(STEPS - 3))), true)
		bump(Vector3(0.0, -0.5, 0.0))
	Clock.now = Clock.DAY * (day + key(t, [[0.0, 0.44], [2.2, 0.60], [3.86, 0.715]]))
	for i in 4:
		var p := who(int(s.CAST[WHO[i]][0]))
		# Two eighths per errand: run there, then hammer.
		var trip := (t + LEAD) / (EIGHTH * 2.0) + i * 0.27
		var n := int(trip)
		var k := smoothstep(0.0, 0.62, trip - n)
		var from := _spot(i, n)
		var to := _spot(i, n + 1)
		var here := from.lerp(to, k)
		here.y += absf(sin(k * PI * 3.0)) * 0.10
		var works := trip - n > 0.62
		go(p, here, s.toward(from, to) + (0.5 * sin(t * 9.0) if works else 0.0), -0.20 * sin(k * PI) + (0.12 * sin(t * 24.0) if works else 0.0))
		p.swinging = works
	# Once round, from high up down to the rail.
	var a: float = key(t, [[0.0, 1.75], [3.8, -0.95]])
	var far: float = key(t, [[0.0, 16.0], [2.0, 13.0], [3.86, 10.8]])
	at = Vector3(9.4 + sin(a) * far, key(t, [[0.0, 8.6], [1.9, 5.4], [3.86, 3.7]]), -46.8 - cos(a) * far)
	aim = Vector3(key(t, [[0.0, 9.4], [3.86, 7.6]]), key(t, [[0.0, 1.6], [3.86, 2.75]]), key(t, [[0.0, -46.6], [3.86, -45.6]]))
	zoom = key(t, [[0.0, 52.0], [3.86, 58.0]])
	tilt = key(t, [[0.0, 0.10], [2.0, -0.05], [3.86, 0.0]])
	quick = 12.0
	hand = 0.8
