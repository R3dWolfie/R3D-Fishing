extends "res://tests/trailer/shots/s117.gd"
## Bar 17, second half: somebody pushes a hot cup into wet paws, and leans against them.

var cup := MeshInstance3D.new()


func _init() -> void:
	super()
	still = 0.6


func build() -> void:
	s.add_child(lens)
	room()
	await s._pass(0.3)
	var hazel := act("fox", o + Vector3(1.26, 0.12, -1.75), -1.75, "", 1.05)
	var clover := act("sheep", o + Vector3(3.25, 0.12, -1.0), 1.3, "", 0.95)
	var olive := act("otter", o + Vector3(-0.95, 0.12, -2.6), -1.7)
	hazel.eyes = clover.p
	hazel.faces = o + Vector3(2.3, 1.0, -0.75)                 # both a little open towards us
	hazel.bow = 0.16
	clover.eyes = hazel.p
	clover.faces = o + Vector3(1.35, 1.0, -0.95)
	clover.to(o + Vector3(2.52, 0.12, -1.52), 2.6)
	clover.vel = Vector3(-1.5, 0, -1.0)
	clover.when(0.34, func() -> void: clover.bow = 0.20)
	hazel.when(0.44, func() -> void: hazel.eyes = o + Vector3(2.0, 0.95, -1.5); hazel.bow = 0.02)
	clover.when(0.56, func() -> void: clover.bow = -0.04; clover.to(o + Vector3(2.42, 0.12, -1.55), 1.4); clover.faces = o + Vector3(1.5, 1.0, -0.4))
	hazel.when(0.80, func() -> void: hazel.eyes = clover.p)
	olive.eyes = hazel.p
	olive.when(0.15, func() -> void: olive.to(o + Vector3(0.18, 0.12, -2.72), Player.WALK))
	var mug := Soft.new()
	CosyLooks.cup(mug, Vector3.ZERO, Color("f2ece0"), 0.6)
	cup.mesh = mug.commit()
	cup.material_override = Critter.felt()
	cup.scale = Vector3.ONE * 2.1
	cup.add_to_group("trailer")
	world.add_child(cup)


func play(t: float, delta: float) -> void:
	_t = t
	var fox := who(3)
	var sheep := who(5)
	var otter := who(2)
	var given := smoothstep(0.34, 0.52, t)
	var clover: Actor = cast.sheep
	var hazel: Actor = cast.fox
	clover.rolls = 0.13 * smoothstep(0.62, 0.95, t)            # a wet shoulder is still a shoulder
	steps(t, delta)
	fox._critter.rotation.z += 0.020 * sin(t * 70.0) * (1.0 - given)          # shivers
	fox._critter.position.x = 0.012 * sin(t * 70.0) * (1.0 - given)
	fox._critter.holding = 1.15 * smoothstep(0.18, 0.36, t)
	sheep._critter.holding = 1.25 * (1.0 - smoothstep(0.55, 0.8, t))
	var from := trunk(sheep._critter).to_global(Vector3(0.0, 0.62, -0.50))
	var to := trunk(fox._critter).to_global(Vector3(0.0, 0.60 + 0.04 * smoothstep(0.75, 1.0, t), -0.50))
	cup.global_position = from.lerp(to, given)
	cup.rotation = Vector3(0.10 * sin(t * 13.0), t * 0.4, 0.0)
	moods(sheep).be_glad(0.2)
	moods(fox).be_glad(0.2 if t > 0.42 else 0.0)
	moods(otter).be_glad(0.2)
	at = o + Vector3(key(t, [[0.0, 1.35], [1.15, 1.25]]), key(t, [[0.0, 1.15], [1.15, 1.25]]), key(t, [[0.0, 0.75], [1.15, 0.25]]))
	aim = o + Vector3(key(t, [[0.0, 2.15], [0.5, 1.95], [1.15, 1.86]]), 0.98, -1.75)
	zoom = 50.0
	tilt = key(t, [[0.0, -0.05], [1.1, 0.05]])
	hand = 1.2
