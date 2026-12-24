extends "res://tests/trailer/film_shot.gd"
## Bar 14. On the back of a manta through the arch. Two hang on to its tail and are swung about.

var arch: Transform3D
var level := -9.0


func _init() -> void:
	super()
	seconds = 3.2
	still = 1.0
	part = 0.34
	warm = 30


func build() -> void:
	super()
	arch = world.reef.arches[0].at
	level = world.reef.arches[0].floor + 2.9
	var p: Player = s.friend("sheep", _on(0.0))
	p.swimming = true
	p.set_companion({"kind": "manta", "name": "Pancake", "span": 5.4, "look_seed": RayLook.mix(3, 1), "body": 0, "lights": 0}, _on(0.0), (_on(0.1) - _on(0.0)).normalized())
	p.companion.mounted = true
	for name_: String in ["fox", "dragon"]:
		s.friend(name_, _on(-1.0)).swimming = true
	play(0.0, 0.0)
	p.companion.global_position = p.companion.net_at


## From outside, round the leg of the arch, through it, and up.
func _on(t: float) -> Vector3:
	var z := 11.0 - 7.6 * t
	var at_ := arch * Vector3(2.6 * sin(z * 0.17), 0, z)
	at_.y = level + 0.55 * sin(t * 1.9 - 0.6) + 0.9 * maxf(t - 1.6, 0.0)
	return at_


func play(t: float, _delta: float) -> void:
	var p := who(5)
	var way := (_on(t + 0.06) - _on(t)).normalized()
	var next := (_on(t + 0.36) - _on(t + 0.30)).normalized()
	var turning := way.cross(next).y
	p.companion.net_at = _on(t)
	p.companion.net_heading = way
	p.companion.net_bank = clampf(-turning * 2.2, -0.6, 0.6)
	p.net_position = _on(t) + Vector3.UP * p.companion.drop()
	p.yaw = atan2(-way.x, -way.z)
	p.pitch = 0.5
	moods(p).fall = 0.8 if t > 0.55 and t < 1.7 else 0.0
	moods(p).be_glad(0.2)
	# The two behind: each holds on to what's in front of it and swings out in the turn.
	var i := 0
	for name_: String in ["fox", "dragon"]:
		var q := who(int(s.CAST[name_][0]))
		var late := 0.42 + 0.20 * i
		var back := _on(t - late)
		var ahead := (_on(t - late + 0.1) - back).normalized()
		var side := ahead.cross(Vector3.UP).normalized()
		go(q, back + side * (0.35 * sin(t * 7.0 + i * 1.9) * (1.0 + i)) + Vector3.UP * (0.15 * sin(t * 9.0 + i)) - Vector3.UP * 0.45, atan2(-ahead.x, -ahead.z) + 0.3 * sin(t * 7.0 + i))
		moods(q).fall = 0.9
		moods(q).oops = i == 1
		moods(q).be_glad(0.2 if i == 0 else 0.0)
		if fmod(t + i * 0.2, 0.36) < 1.0 / 60.0:
			puff(back)
		i += 1
	# Beside it, under it, and out on the other side.
	var mid := _on(t)
	var right := way.cross(Vector3.UP).normalized()
	at = _on(t + key(t, [[0.0, 0.62], [1.0, 0.50], [2.3, 0.10]])) + right * key(t, [[0.0, 2.6], [1.0, 0.6], [2.3, -4.2]]) + Vector3.UP * key(t, [[0.0, 1.5], [1.0, -0.5], [2.3, 0.7]])
	aim = mid + Vector3.UP * 0.55 - way * 0.6
	zoom = key(t, [[0.0, 58.0], [1.0, 76.0], [2.3, 62.0]])
	tilt = key(t, [[0.0, 0.10], [1.0, -0.14], [2.3, 0.06]])
	quick = 12.0
	turns = 14.0
	hand = 1.2
