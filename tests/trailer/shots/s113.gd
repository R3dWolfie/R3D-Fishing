extends "res://tests/trailer/film_shot.gd"
## Bar 13. Into a shoal of hundreds. It opens in front of the fox and closes again behind the camera.

const FROM := Vector3(-19.0, -4.5, -57.6)
const WAY := Vector3(-0.97, -0.03, -0.24)


func _init() -> void:
	super()
	seconds = 3.0
	still = 1.2
	part = 0.32
	warm = 30


func build() -> void:
	super()
	for name_: String in ["fox", "dragon"]:
		s.friend(name_, FROM).swimming = true
	var way := WAY.normalized()
	var side := way.cross(Vector3.UP).normalized()
	# It comes straight at us, and parts.
	shoal(0, 5.5, func(t: float) -> Vector3:
		return FROM + way * (9.6 - 5.2 * t) + side * (1.0 * sin(t * 1.5 + 0.3) - 0.75) + Vector3.UP * (0.55 + 0.35 * sin(t * 2.0)))


func play(t: float, _delta: float) -> void:
	var way := WAY.normalized()
	var side := way.cross(Vector3.UP).normalized()
	var yaw := atan2(-way.x, -way.z)
	var fox := who(3)
	var dragon := who(4)
	go(fox, FROM + way * (2.2 + 2.7 * t) + side * 0.35 * sin(t * 2.4) + Vector3.UP * (-0.75 + 0.12 * sin(t * 4.0)), yaw + 0.25 * sin(t * 2.4 + 1.2))
	go(dragon, FROM + way * (3.0 + 2.6 * t) - side * (1.7 - 0.2 * t) + Vector3.UP * (-0.2 + 0.12 * sin(t * 3.4 + 1.0)), yaw - 0.15)
	fox.pitch = 0.15
	if t > 0.8:
		moods(fox).be_glad(0.2)
		moods(fox).fall = 0.7
	if now(t, 0.75):
		puff(fox.global_position + Vector3.UP * 0.9 + way * 0.5)
	at = FROM + way * (0.2 + 2.6 * t) + side * (0.7 * sin(t * 1.3)) + Vector3.UP * (0.35 + 0.25 * sin(t * 1.7))
	aim = at + way * 5.0 + side * key(t, [[0.0, 0.5], [1.0, 0.0], [2.5, -0.7]]) + Vector3.UP * key(t, [[0.0, -0.4], [1.4, 0.4], [2.5, 0.3]])
	zoom = 72.0
	tilt = key(t, [[0.0, -0.10], [1.2, 0.12], [2.3, 0.03]])
	hand = 1.4
	quick = 8.0
	turns = 7.0
