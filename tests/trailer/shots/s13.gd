extends "res://tests/trailer/shot.gd"
## The whole bay at night: their house with every lamp on, the pier, the lanterns they let go, and
## over on the island the lighthouse comes on.

const Home := preload("res://tests/trailer/home.gd")
const LIT := 2.0


func _init() -> void:
	seconds = 8.0
	still = 5.0
	day = 10.0
	part = 0.735
	path = [[0.0, Vector3(30.0, 6.4, -74.0), Vector3(-16.0, 3.4, -45.0), 46.0], [8.0, Vector3(33.0, 9.0, -77.0), Vector3(-16.0, 5.0, -45.0), 46.0]]


func build() -> void:
	Home.grow(base, Home.count())
	await s._pass(0.2)
	s.bay(6)
	await s._pass(3.0)
	s.friend("otter", Vector3(0.6, 1.31, -60.9), 0.3)
	s.friend("fox", Vector3(-0.3, 1.31, -61.1), 0.0)


func play(t: float, _delta: float) -> void:
	if t == 0.0:
		world.goal._apply([true, true, true, true], false)
		afloat()
	if is_equal_approx(t, LIT):
		world.goal._apply([true, true, true, true], true)


## Three from each of the four, let go at the end of the pier a little while ago.
func afloat() -> void:
	var out: Array = []
	for i in 12:
		out.append([-1.2 + (i % 4) * 0.8, -62.6, Clock.now - 14.0 - i * 9.0, i])
	world.festivals._set_lanterns(out)
