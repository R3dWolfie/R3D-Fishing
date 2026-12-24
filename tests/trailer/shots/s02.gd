extends "res://tests/trailer/shot.gd"
## Four friends at the end of the pier, casting side by side. The first float dips.

## Across the pier and along it, so nobody stands in front of anybody.
const PLACES := {"fox": Vector2(-1.12, -60.30), "otter": Vector2(-0.37, -60.66), "sheep": Vector2(0.38, -61.0), "dragon": Vector2(1.14, -61.32)}


func _init() -> void:
	seconds = 5.0
	still = 2.4
	part = 0.545
	path = [[0.0, Vector3(-3.7, 1.15, -66.9), Vector3(0.0, 2.2, -60.8), 37.0], [5.0, Vector3(-2.6, 1.05, -67.3), Vector3(0.0, 2.2, -60.8), 37.0]]


func build() -> void:
	s.bay(2)
	var i := 0
	for who: String in PLACES:
		var at := Vector3(PLACES[who].x, 1.31, PLACES[who].y)
		var out := Vector3(-2.6 + i * 1.7, 0, -68.0 - 1.6 * (i % 2))
		var p: Player = s.friend(who, at, s.toward(at, out))
		s.fishes(p, out)
		p.pitch = -0.12
		i += 1


func play(t: float, _delta: float) -> void:
	var fox: Player = world.players[3]
	if t > 1.9:
		fox.line = Player.Line.BITE
