extends "res://tests/trailer/shot.gd"
## A manta carries the sheep through an arch of rock, just under the camera. The fox swims after them.

var arch: Transform3D
var level := -9.0


func _init() -> void:
	seconds = 5.0
	still = 2.5
	warm = 30
	part = 0.34


func build() -> void:
	arch = world.reef.arches[0].at
	level = world.reef.arches[0].floor + 2.7
	var pet := {"kind": "manta", "name": "Pancake", "span": 5.4, "look_seed": RayLook.mix(3, 1), "body": 0, "lights": 0}
	var p: Player = s.friend("sheep", _on(0.0))
	p.swimming = true
	p.set_companion(pet, _on(0.0), -arch.basis.z)
	p.companion.mounted = true
	var q: Player = s.friend("fox", _on(-1.6))
	q.swimming = true
	play(0.0, 0.0)
	p.companion.global_position = p.companion.net_at


## Along the way through it, out towards the camera, turning a little to its right.
func _on(t: float) -> Vector3:
	var far := 6.0 - 3.4 * t
	var at := arch * Vector3(0.09 * maxf(0.0, -far) * maxf(0.0, -far), 0, far)
	at.y = level + 0.25 * t
	return at


func play(t: float, _delta: float) -> void:
	var p: Player = world.players[5]
	var way := (_on(t + 0.1) - _on(t)).normalized()
	var at := _on(t)
	p.companion.net_at = at
	p.companion.net_heading = way
	p.companion.net_bank = lerpf(0.0, 0.16, smoothstep(1.2, 3.0, t))
	p.net_position = at + Vector3.UP * p.companion.drop()
	p.yaw = atan2(-way.x, -way.z)
	p.pitch = 0.75                       # looks up and ahead
	var q: Player = world.players[3]
	var back := _on(t - 1.5) + arch.basis.x * 0.9 + Vector3.UP * 0.3
	q.net_position = back
	q.yaw = p.yaw
	q.pitch = 0.0


func look(t: float) -> Array:
	var from := arch * Vector3(-1.9, 0, -7.4)
	from.y = level + 2.0
	var to := arch * Vector3(0.3, 0, lerpf(1.0, -3.4, t / 5.0))
	to.y = level + 0.75
	return [from, to, 56.0]
