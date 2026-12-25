extends "res://tests/trailer/film_shot.gd"
## Bar 8, second half: a stone skips six times over the water, straight at the camera, which jumps aside.

const FEET := Vector2(-9.4, -29.5)
const LENS_AT := Vector3(-10.9, 0.0, -45.4)
const TIMES := [0.0, 0.24, 0.42, 0.58, 0.72, 0.85, 0.97, 1.09]
var points := PackedVector3Array()
var skips := 0
var stone := MeshInstance3D.new()


func _init() -> void:
	super()
	seconds = 2.0
	still = 0.6
	part = 0.56


func build() -> void:
	super()
	s.bay(1)
	var feet: Vector3 = s.ground(FEET.x, FEET.y)
	var hazel := act("fox", feet, s.toward(feet, LENS_AT) + 0.6, "", 1.1)
	var clover := act("sheep", s.ground(-7.5, -29.0), 0.6, "", 1.05)
	var moss := act("dragon", s.ground(-11.6, -28.4), -0.4, "", 0.9)
	hazel.eyes = LENS_AT
	hazel.bow = -0.22
	hazel.when(0.05, func() -> void: hazel.bow = 0.45; hazel.hit(Vector3(-0.2, 0, -1.6)))
	hazel.when(0.34, func() -> void: hazel.bow = 0.12)
	for a: Actor in [clover, moss]:
		a.eyes = func() -> Vector3: return stone.global_position
	# She runs down to the water with it, he counts on his toes.
	clover.when(0.20, func() -> void: clover.to(s.ground(-8.5, -31.0), Player.RUN))
	clover.when(0.66, func() -> void: clover.jump(3.4))
	moss.when(0.42, func() -> void: moss.jump(2.3))
	moss.when(0.80, func() -> void: moss.jump(2.9))
	hazel.when(0.72, func() -> void: hazel.jump(3.6); hazel.bow = 0.0)
	var from := feet + Vector3(0.1, 1.1, -0.6)
	points.append(from)
	for i in 6:
		var k := 0.30 + 0.115 * i
		points.append(Vector3(lerpf(from.x, LENS_AT.x + 0.22, k), 0.0, lerpf(from.z, LENS_AT.z, k)))
	points.append(LENS_AT + Vector3(0.16, 0.85, 0.35))
	stone.mesh = Items.mesh_of(PlayThings.PEBBLE)
	stone.material_override = Scenery.material()
	stone.scale = Vector3.ONE * 0.36
	stone.add_to_group("trailer")
	world.add_child(stone)


func play(t: float, _delta: float) -> void:
	var fox := who(3)
	var feet: Vector3 = s.ground(FEET.x, FEET.y)
	var i := 0
	while i < TIMES.size() - 2 and t >= float(TIMES[i + 1]):
		i += 1
	var k := clampf(inverse_lerp(float(TIMES[i]), float(TIMES[i + 1]), t), 0.0, 1.0)
	var a := points[i]
	var b := points[mini(i + 1, points.size() - 1)]
	if i > 0:
		a.y = Ocean.height(a.x, a.z) + 0.05
	if i + 1 < points.size() - 1:
		b.y = Ocean.height(b.x, b.z) + 0.05
	stone.global_position = a.lerp(b, k) + Vector3.UP * (0.0 if i == 0 else 4.0 * (0.62 - 0.06 * i) * k * (1.0 - k))
	stone.rotation = Vector3(0.25, t * 30.0, 0.1)
	if i > skips:
		skips = i
		if i < 7:
			world.together.plunge.splash(Vector3(a.x, Ocean.height(a.x, a.z), a.z), 0.30 + 0.05 * i)
	# A throw with everything it has, and it keeps turning.
	_t = t
	steps(t, _delta)
	fox._critter.working = key(t, [[0.0, -1.2], [0.14, 1.2], [0.5, 0.2]])
	for one: Actor in cast.values():
		one.moods().fall = 0.95 if one.air else 0.0
		one.moods().oops = false
		if t > 0.35 + 0.1 * (one.p.id % 3):
			one.moods().be_glad(0.2)
	if now(t, 0.98):
		bump(Vector3(-4.6, -2.0, 0.0))            # jumps out of the way
	if now(t, 1.0):
		lens.splash(0.7)
	at = LENS_AT + Vector3(0, Ocean.height(LENS_AT.x, LENS_AT.z) + 0.55, 0)
	aim = (feet + Vector3.UP * 0.7).lerp(stone.global_position, 0.35 + 0.3 * smoothstep(0.4, 0.9, t))
	zoom = key(t, [[0.0, 24.0], [0.9, 40.0]])
	tilt = key(t, [[0.8, 0.0], [1.05, 0.30]])
	hand = 1.2
	quick = 12.0
