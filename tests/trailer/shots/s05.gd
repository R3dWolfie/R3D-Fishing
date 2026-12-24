extends "res://tests/trailer/shot.gd"
## An afternoon in a few seconds: from bare water to a home on stilts, the four of them hammering.

const Home := preload("res://tests/trailer/home.gd")
const WHO := ["otter", "fox", "dragon", "sheep"]
const SPOTS := [Vector3(6.4, 1.31, -46.0), Vector3(9.3, 1.31, -47.6), Vector3(12.4, 1.31, -51.0), Vector3(8.8, 1.31, -51.4)]
const FACES := [Vector3(7.6, 2, -45.4), Vector3(9.0, 2, -46.4), Vector3(11.2, 1, -53.0), Vector3(7.9, 1, -53.0)]


func _init() -> void:
	seconds = 9.0
	still = 4.45
	part = 0.30
	path = [[0.0, Vector3(1.6, 4.1, -57.6), Vector3(10.0, 2.1, -46.4), 46.0], [9.0, Vector3(3.0, 4.5, -59.4), Vector3(10.2, 2.7, -46.4), 48.0]]


func build() -> void:
	s.bay(2)
	for i in 4:
		s.friend(WHO[i], SPOTS[i], 0.0, "hammer")


func play(t: float, _delta: float) -> void:
	var n := int(t / 8.0 * Home.count())
	Home.grow(base, n, true)
	Clock.now = Clock.DAY * (day + part + 0.028 * t)
	for i in 4:
		var p: Player = world.players[int(s.CAST[WHO[i]][0])]
		# Everybody has a corner of it, and steps along with what comes next.
		var next := Home.middle(maxi(0, n - n % 4 + i))
		var spot: Vector3 = SPOTS[i]
		spot.x += clampf((next.x - spot.x) * 0.12, -0.6, 0.6)
		p.net_position = p.net_position.move_toward(spot, 0.09)
		p.yaw = s.toward(p.net_position, FACES[i])
		p.swinging = fmod(t + i * 0.21, 0.5) < 0.1
