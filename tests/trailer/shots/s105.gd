extends "res://tests/trailer/film_shot.gd"
## Bar 5. Two can't stand straight with laughing. The sheep comes running, brakes, looks down where the
## dragon went, and jumps after it, rolled up like a ball.

const DECK := 1.31
const LOOKS := 0.50                  # it runs until here, looks, and jumps here:
const JUMPS := 0.90
var catch: MeshInstance3D            # what the dragon came with is on its way home


func _init() -> void:
	super()
	seconds = 3.2
	still = 1.3
	part = 0.56


func build() -> void:
	super()
	s.bay(1)
	var hazel := act("fox", Vector3(-1.36, DECK, -61.45), 0.1, "", 1.1)
	var olive := act("otter", Vector3(0.94, DECK, -61.36), 0.25, "", 0.95)
	var clover := act("sheep", Vector3(-0.24, DECK, -55.6), 0.0, "", 1.05)
	var moss: Player = s.friend("dragon", Vector3(0.35, -1.0, -65.2), PI)
	moss.swimming = true
	catch = fish(world, "lantern_gob")
	hazel.eyes = moss
	olive.eyes = moss
	# One doubles over, the other throws his head back; then they see her come.
	hazel.moods().laugh(1.5)
	olive.moods().laugh(1.9)
	hazel.bow = 0.42
	olive.bow = -0.13
	hazel.when(0.34, func() -> void: hazel.bow = 0.10)
	hazel.when(0.46, func() -> void: hazel.eyes = clover.p; hazel.to(hazel.at + Vector3(-0.05, 0, 0.55), 2.0))
	olive.when(0.60, func() -> void: olive.bow = 0.22; olive.eyes = clover.p)
	olive.when(1.10, func() -> void: olive.jump(2.6); olive.eyes = clover.p)
	hazel.when(1.32, func() -> void: hazel.bow = 0.0; hazel.moods().laugh(1.4); hazel.jump(2.3))
	# At a run, on the brakes, one look down where he went, into the knees, and off.
	clover.vel = Vector3(0, 0, -Player.RUN)
	clover.to(Vector3(-0.24, DECK, -61.30), Player.RUN)
	clover.eyes = Vector3(0.2, 0.6, -66.0)
	clover.when(LOOKS, func() -> void: clover.bow = 0.34; clover.eyes = moss)
	clover.when(JUMPS - 0.12, func() -> void: clover.bow = 0.55)
	clover.when(JUMPS, func() -> void: clover.stay(); clover.bow = 0.0; clover.jump(6.6, Vector3(0.10, 0, -3.3)); clover.p.sitting = true)
	clover.falls_in = _splash


func _splash() -> void:
	var clover: Actor = cast.sheep
	var top := Ocean.height(clover.at.x, clover.at.z)
	for k in 3:
		world.together.plunge.splash(Vector3(clover.at.x + 0.35 * (k - 1), top, clover.at.z), 1.7 - 0.35 * absf(k - 1))
	lens.splash(0.9, 0.16)
	bump(Vector3(0.0, 2.6, -1.4))
	clover.p.sitting = false
	clover.spin = 0.0
	clover.dives = 1.2


func play(t: float, delta: float) -> void:
	_t = t
	var clover: Actor = cast.sheep
	var moss := who(4)
	if clover.air and t > JUMPS:
		clover.spin = minf(clover.spin + (8.6 - 2.5 * (t - JUMPS)) * delta, TAU)          # rolled up like a ball
	steps(t, delta)
	clover.moods().fall = 0.9 if clover.air else (0.7 if t > LOOKS - 0.12 and t < LOOKS + 0.08 else 0.0)
	clover.moods().oops = false
	clover.moods().be_glad(0.2 if t > JUMPS else 0.0)
	# Moss in the water shakes his head, looks up, and sees what's coming.
	var top := Ocean.height(0.35, -65.2)
	moss.swimming = true
	var away := smoothstep(JUMPS + 0.35, JUMPS + 0.85, t)
	go(moss, Vector3(0.45 + 0.9 * away, top - 1.0 + 0.07 * sin(t * 4.3) - 0.35 * away, -65.0 - 0.6 * away), PI + 0.25 * sin(t * 1.7) + 0.5 * away)
	moss.pitch = 0.15 + 0.5 * smoothstep(JUMPS, JUMPS + 0.3, t)
	if now(t, 0.02):
		moods(moss).shake_off()
	moods(moss).oops = true
	moods(moss).fall = away
	var home := Vector3(-1.3 - 1.7 * t, 0.0, -65.3 - 0.5 * t)
	home.y = Ocean.height(home.x, home.z) - 0.28 + 0.10 * sin(t * 7.0)
	catch.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5 - 0.3 + 0.22 * sin(t * 9.0)) * Basis(Vector3.RIGHT, 0.10 * sin(t * 6.0)), home).scaled_local(catch.scale)
	catch.set_instance_shader_parameter("swim_phase", t * 16.0)
	_film(t, clover.p)


func _film(t: float, sheep: Player) -> void:
	var sea := Ocean.height(1.4, -67.6)
	at = Vector3(key(t, [[0.0, 2.4], [LOOKS, 2.7], [1.9, 2.2]]), sea + key(t, [[0.0, 0.75], [1.1, 0.55], [1.7, 0.42]]), key(t, [[0.0, -66.4], [LOOKS, -67.0], [1.8, -68.2]]))
	aim = Vector3(0.0, 1.9, -61.6).lerp(sheep.global_position + Vector3.UP * 0.9, smoothstep(LOOKS - 0.35, LOOKS, t) * 0.75)
	zoom = key(t, [[0.0, 40.0], [LOOKS, 48.0], [1.9, 58.0]])
	tilt = 0.10 * sin(t * 3.0 + 0.8)
	hand = 1.7
	turns = 13.0
