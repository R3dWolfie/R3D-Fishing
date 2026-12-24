extends "res://tests/trailer/film_shot.gd"
## Bar 17, first half: up through the pool in the floor into a warm room, dripping.

const C := Vector3i(50, -6, -10)
var next := 1
var o := Vector3.ZERO
var out := false


func _init() -> void:
	super()
	seconds = 2.0
	still = 0.9
	part = 0.78
	warm = 40


func put(kind: String, c: Vector3i, dir := 0, data := {}) -> void:
	base._add(next, kind, c, dir, Vector3.ZERO, 0.0, data, false)
	next += 1


func prop(kind: String, at_: Vector3, yaw := 0.0, data := {}) -> void:
	base._add(next, kind, Vector3i.ZERO, 0, at_, yaw, data, false)
	next += 1


func room() -> void:
	put("big_dome", C)
	put("pod", C + Vector3i(2, 0, 0))
	put("pod", C + Vector3i(-2, 0, 0))
	put("bubble_window", C + Vector3i(0, 0, 1), 1)
	put("walnut_pool", C)
	o = Pieces.center(C)
	prop("sofa", o + Vector3(2.7, 0, -2.5), -PI / 4)
	prop("rug", o + Vector3(1.5, 0, -2.6), 0.4)
	prop("petal_lamp", o + Vector3(-2.7, 0, 1.6))
	prop("cafe_lantern", o + Vector3(3.6, 0, -0.7))
	prop("cafe_lantern", o + Vector3(-0.8, 0, 3.6))
	prop("jelly_lamp", o + Vector3(0.0, 0, -3.6))
	prop("kitchen", o + Vector3(-2.4, 0, -2.75), PI / 4)
	prop("pot", o + Vector3(2.2, 0, 3.0), 0.0, {"flower": "tulip"})
	base.power.rebuild()


func build() -> void:
	super()
	room()
	await s._pass(0.3)
	s.friend("sheep", o + Vector3(1.0, 0.12, -2.3), PI, Cookbook.meal("lemon_tea", 2))
	s.friend("otter", o + Vector3(-1.5, 0.12, -2.0), PI + 0.5)
	var fox: Player = s.friend("fox", o + Vector3(0.1, -3.4, 0.2), 0.0)
	fox.swimming = true


func play(t: float, _delta: float) -> void:
	var fox := who(3)
	var sheep := who(5)
	var otter := who(2)
	# Up, half out with a jump, elbows on the edge.
	var y: float = key(t, [[0.0, -2.7], [0.46, -0.35], [0.66, -0.62], [0.9, -0.55]])
	fox.swimming = t < 0.36
	go(fox, o + Vector3(0.05, y + 0.03 * sin(t * 6.0), -0.35 - 0.35 * smoothstep(0.4, 0.8, t)), 0.12)
	if now(t, 0.40):
		out = true
		world.together.plunge.splash(o + Vector3(0, -0.12, -0.4), 1.0)
		moods(fox).shake_off()
	if t < 0.40 and fmod(t, 0.12) < 1.0 / 60.0:
		puff(fox.global_position + Vector3.UP * 0.6)
	if t > 0.40:
		moods(fox).be_glad(0.2)
		moods(fox).fall = 0.55
	go(sheep, o + Vector3(0.95 - 0.3 * smoothstep(0.4, 0.9, t), 0.12 + absf(sin(t * 12.0)) * 0.10 * float(t > 0.45), -2.35 + 0.35 * smoothstep(0.4, 0.9, t)), PI + 0.3)
	go(otter, o + Vector3(-1.45, 0.12 + absf(sin(t * 11.0 + 1.0)) * 0.12 * float(t > 0.5), -2.05), PI - 0.5)
	for p: Player in [sheep, otter]:
		moods(p).be_glad(0.2 if t > 0.42 else 0.0)
	moods(otter).fall = 0.85 if t > 0.5 else 0.0
	at = o + Vector3(key(t, [[0.0, -0.5], [0.5, -0.85], [1.15, -1.75]]), key(t, [[0.0, -3.2], [0.42, -0.30], [0.62, 0.55], [1.15, 0.95]]), key(t, [[0.0, 1.4], [0.6, 1.5], [1.15, 1.3]]))
	aim = o + Vector3(key(t, [[0.4, 0.0], [1.15, 0.35]]), key(t, [[0.0, 0.6], [0.5, 1.0], [1.15, 0.85]]), key(t, [[0.0, -0.4], [1.15, -1.6]]))
	zoom = 72.0
	tilt = key(t, [[0.0, 0.16], [0.5, -0.05], [1.0, 0.03]])
	quick = 22.0
	turns = 12.0
	if now(t, 0.42):
		lens.splash(0.8, 0.10)
