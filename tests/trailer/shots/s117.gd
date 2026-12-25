extends "res://tests/trailer/film_shot.gd"
## Bar 17, first half: up through the pool in the floor into a warm room, dripping.

const C := Vector3i(50, -6, -10)
var next := 1
var o := Vector3.ZERO
var up := -2.75                       # her feet over the floor, and how fast they rise
var rises := 6.0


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
	var clover := act("sheep", o + Vector3(1.75, 0.12, -1.35), PI * 0.5 + 0.4, Cookbook.meal("lemon_tea", 2), 1.05)
	var olive := act("otter", o + Vector3(-1.25, 0.12, -1.85), PI - 0.5, "", 0.95)
	# They look into the water; something is coming. A step back, and then of course right up to it.
	clover.eyes = o + Vector3(0.1, -0.6, -0.2)
	olive.eyes = clover.eyes
	clover.bow = 0.22
	olive.bow = 0.30
	clover.when(0.36, func() -> void: clover.bow = -0.25; clover.jump(1.9, Vector3(0.8, 0, -0.5)))
	olive.when(0.44, func() -> void: olive.bow = -0.10; olive.jump(3.3, Vector3(-0.15, 0, -0.1)))
	clover.when(0.72, func() -> void: clover.bow = 0.26; clover.eyes = who(3); clover.to(o + Vector3(1.85, 0.12, -1.25), Player.WALK))
	olive.when(0.86, func() -> void: olive.eyes = who(3); olive.moods().laugh(1.0))
	var fox: Player = s.friend("fox", o + Vector3(0.1, -3.4, 0.2), 0.0)
	fox.swimming = true


func play(t: float, delta: float) -> void:
	_t = t
	var fox := who(3)
	# Up as fast as she can swim, out as far as that takes her, and down on her elbows on the edge.
	if delta > 0.0:
		if t > 0.5 and rises < 0.0 and up < -0.40:
			rises += ((-0.60 - up) * 170.0 - rises * 13.0) * delta
		elif up > -1.2:
			rises -= 16.0 * delta
		up += rises * delta
	var over := smoothstep(0.36, 0.72, t)
	fox.swimming = t < 0.36
	go(fox, o + Vector3(0.05 + 0.04 * sin(t * 7.0) * float(t > 0.6), up, 0.02 - 0.70 * smoothstep(0.30, 0.66, t)), 0.12 + 0.10 * sin(t * 5.0) * over, -0.16 * over)
	if now(t, 0.40):
		world.together.plunge.splash(o + Vector3(0, -0.12, -0.4), 1.0)
	if now(t, 0.70):
		moods(fox).shake_off()
	if t < 0.40 and fmod(t, 0.12) < 1.0 / 60.0:
		puff(fox.global_position + Vector3.UP * 0.6)
	if t > 0.40:
		moods(fox).be_glad(0.2)
		moods(fox).fall = 0.55 if t < 0.8 else 0.0
	steps(t, delta)
	moods(who(5)).be_glad(0.2 if t > 0.66 else 0.0)
	moods(who(5)).fall = 0.7 if t > 0.36 and t < 0.62 else 0.0
	moods(who(2)).be_glad(0.2 if t > 0.42 else 0.0)
	moods(who(2)).fall = 0.85 if t > 0.44 and t < 0.8 else 0.0
	# Up inside the wooden shaft after her, and only over the edge when it's above it.
	at = o + Vector3(key(t, [[0.0, -0.5], [0.24, -0.30], [0.52, -0.40], [1.15, -1.75]]), key(t, [[0.0, -3.2], [0.42, -0.30], [0.62, 0.55], [1.15, 0.95]]), key(t, [[0.0, 1.4], [0.22, 0.80], [0.52, 0.86], [0.80, 1.5], [1.15, 1.3]]))
	aim = o + Vector3(key(t, [[0.4, 0.0], [1.15, 0.35]]), key(t, [[0.0, 0.6], [0.5, 1.0], [1.15, 0.85]]), key(t, [[0.0, -0.4], [1.15, -1.6]]))
	zoom = 72.0
	tilt = key(t, [[0.0, 0.16], [0.5, -0.05], [1.0, 0.03]])
	quick = 22.0
	turns = 12.0
	if now(t, 0.42):
		lens.splash(0.8, 0.10)
