extends "res://tests/trailer/shot.gd"
## Heads under: the four of them swim down to the reef, a cloud of tiny fish turns out of their way.

const START := Vector3(31.0, -1.5, 48.0)
const DOWN := Vector3(0.66, -0.20, -0.72)
const PACE := 1.7
## Who swims where, counted from the one in front: to the right, up, back.
const WHO := {"sheep": Vector3(-0.75, 0.05, 0.0), "fox": Vector3(0.85, 0.35, 0.7), "otter": Vector3(-1.9, 0.75, 1.5), "dragon": Vector3(2.3, 0.95, 2.1)}


func _init() -> void:
	seconds = 5.0
	still = 2.4
	part = 0.34


func build() -> void:
	for who: String in WHO:
		s.friend(who, START).swimming = true
	play(0.0, 0.0)
	# One of the clouds that live here anyway, a few metres over.
	var clouds: Array = world.base.reef.sea.clouds
	for i in mini(2, clouds.size()):
		var at := START + DOWN * (3.4 + 1.2 * i) + DOWN.cross(Vector3.UP).normalized() * (4.6 - 9.2 * i) + Vector3.UP * (-1.5 + 1.9 * i)
		clouds[i][1] = at
		clouds[i][0].position = at


func _front(t: float) -> Vector3:
	return START + DOWN * PACE * t


func play(t: float, _delta: float) -> void:
	var right := DOWN.cross(Vector3.UP).normalized()
	for who: String in WHO:
		var p: Player = world.players[int(s.CAST[who][0])]
		var o: Vector3 = WHO[who]
		p.net_position = _front(t) + right * o.x + Vector3.UP * (o.y + sin(t * 1.7 + o.x) * 0.07) - DOWN * o.z
		if t == 0.0:
			p.global_position = p.net_position
		p.yaw = atan2(-DOWN.x, -DOWN.z)
		p.pitch = -0.12


func look(t: float) -> Array:
	var at := _front(t)
	return [at + DOWN * lerpf(5.2, 4.4, t / 5.0) + Vector3(0, 0.55, 0), at + Vector3(0, 1.25, 0) - DOWN * 0.8, 50.0]
