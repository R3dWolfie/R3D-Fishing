extends "res://tests/trailer/shot.gd"
## The fox skips a stone from the beach, the others count the hops.

const FEET := Vector2(-9.4, -29.5)


func _init() -> void:
	seconds = 5.0
	still = 1.85
	part = 0.56
	path = [[0.0, Vector3(-12.2, 0.6, -42.5), Vector3(-10.6, 0.9, -30.1), 32.0], [5.0, Vector3(-12.1, 0.58, -41.9), Vector3(-10.6, 0.9, -30.1), 32.0]]


func build() -> void:
	s.bay(1)
	var at: Vector3 = s.ground(FEET.x, FEET.y)
	s.friend("fox", at, 0.18)
	s.hold(world.players[3], PlayThings.PEBBLE)
	var sheep: Vector3 = s.ground(-7.8, -29.0)
	s.friend("sheep", sheep, 0.3)
	var dragon: Vector3 = s.ground(-11.1, -28.5)
	s.friend("dragon", dragon, -0.2)


func play(t: float, _delta: float) -> void:
	if is_equal_approx(t, 1.0):
		var fox: Player = world.players[3]
		var points := world.play.stones.throw(fox.global_position + Vector3.UP * Player.EYE, fox.yaw, -0.09, 1.0, 0.9, 5)
		print("NOTE  hops ", points)
		if not points.is_empty():
			world.play.stones._thrown(3, points, Stones.End.SINKS, Clock.now)
	if is_equal_approx(t, still):
		print("NOTE  the stone is at ", world.play.stones._throws.map(func(r: Array) -> Vector3: return r[6].global_position))
	if is_equal_approx(t, 1.2):
		s.gesture(world.players[5], Gestures.WAVE)
