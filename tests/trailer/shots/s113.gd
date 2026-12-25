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
	var w := WAY.normalized()
	var out := w.cross(Vector3.UP).normalized()
	var hazel := act("fox", FROM + w * 2.0 + Vector3.DOWN * 0.75, atan2(-w.x, -w.z), "", 1.05)
	var moss := act("dragon", FROM + w * 4.4 + out * 2.7 + Vector3.DOWN * 0.3, atan2(-w.x, -w.z), "", 0.9)
	for a: Actor in cast.values():
		a.wet = true
		a.vel = w * 3.0
	hazel.to(FROM + w * 30.0 + Vector3.DOWN * 0.4, 3.0)
	moss.to(FROM + w * 30.0 + out * 5.0 + Vector3.UP * 0.6, 2.8)
	# They are there: she stops and holds out her paws, he turns right round after them.
	hazel.when(1.25, func() -> void: hazel.to(hazel.at + w * 1.3 + Vector3.UP * 0.35 - out * 0.25, 1.0); hazel.eyes = func() -> Vector3: return hazel.at + w * (2.6 - 5.0 * minf(_t - 1.25, 1.1)) + out * 2.4 + Vector3.UP * 1.9)
	moss.when(1.45, func() -> void: moss.to(FROM + w * 10.2 + out * 4.8 + Vector3.UP * 0.35, 2.0); moss.eyes = func() -> Vector3: return moss.at + w * (2.4 - 5.6 * minf(_t - 1.45, 1.0)) - out * 2.2 + Vector3.UP * 1.7; moss.faces = moss.eyes)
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
	if t > 1.7:
		moods(dragon).be_glad(0.2)
		moods(dragon).fall = 0.6
	_t = t
	steps(t, _delta)
	if t > 1.3:
		moods(fox).be_glad(0.2)
		moods(fox).fall = 0.8
	if now(t, 0.75):
		puff(fox.global_position + Vector3.UP * 0.9 + way * 0.5)
	at = FROM + way * key(t, [[0.0, 0.2], [1.25, 3.3], [3.0, 4.5]]) + side * (0.7 * sin(t * 1.3)) + Vector3.UP * (0.35 + 0.25 * sin(t * 1.7))
	aim = at + way * 5.0 + side * key(t, [[0.0, 0.5], [1.0, 0.0], [2.5, -0.3]]) + Vector3.UP * key(t, [[0.0, -0.4], [1.4, 0.4], [2.5, 0.3]])
	zoom = 72.0
	tilt = key(t, [[0.0, -0.10], [1.2, 0.12], [2.3, 0.03]])
	hand = 1.4
	quick = 8.0
	turns = 7.0
