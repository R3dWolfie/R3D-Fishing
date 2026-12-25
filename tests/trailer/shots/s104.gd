extends "res://tests/trailer/film_shot.gd"
## Bar 4. The dragon carries a Lantern Gob as big as itself backwards along the pier. The fox runs
## after it and waves. There is no more pier. The splash goes into the lens.

const DECK := 1.31
const EDGE := -62.35
const STEP := 1.16                  # the second its foot finds nothing
var catch: MeshInstance3D
var free: Vector3                   # the fish on its own in the air
var fall := 0.0


func _init() -> void:
	super()
	seconds = 3.2
	still = 1.0
	part = 0.56
	warm = 30


func build() -> void:
	super()
	s.bay(1)
	var moss := act("dragon", Vector3(-0.05, DECK, -58.45), PI, "", 1.0)
	var hazel := act("fox", Vector3(0.55, DECK, -52.9), 0.0, "", 1.1)
	var clover := act("sheep", Vector3(-0.85, DECK, -56.4), 0.2, "", 0.9)
	catch = fish(trunk(moss.p._critter), "lantern_gob")
	# He can only see where he comes from.
	moss.faces = Vector3(0.0, 1.5, -30.0)
	moss.eyes = Vector3(0.6, 1.2, -56.0)
	moss.to(Vector3(-0.10, DECK, -70.0), 2.9)
	moss.vel = Vector3(0, 0, -2.9)
	moss.bow = -0.14
	# She sees what comes, he hears her too late. The third one has other things on her mind.
	hazel.eyes = moss.p
	hazel.to(Vector3(1.0, DECK, -60.35), Player.RUN)
	hazel.vel = Vector3(0, 0, -5.0)
	hazel.when(0.10, func() -> void: s.gesture(hazel.p, Gestures.WAVE))
	clover.eyes = moss.p
	clover.when(0.42, func() -> void: clover.to(Vector3(-0.85, DECK, -60.6), Player.WALK))
	clover.when(1.62, func() -> void: clover.moods().laugh(1.4))
	moss.falls_in = _splash


func _splash() -> void:
	var moss: Actor = cast.dragon
	var wet := Vector3(moss.at.x, Ocean.height(moss.at.x, moss.at.z), moss.at.z)
	world.together.plunge.splash(wet + Vector3(0.2, 0, -0.5), 1.2)
	lens.splash(0.9, 0.24)
	bump(Vector3(0.2, 2.2, -2.6))
	moss.dives = 1.6
	moss.stay()


func play(t: float, delta: float) -> void:
	_t = t
	var moss: Actor = cast.dragon
	var hazel: Actor = cast.fox
	var body := moss.p._critter
	steps(t, delta)
	catch.set_instance_shader_parameter("swim_phase", t * (30.0 if fmod(t, 0.7) < 0.35 else 14.0))
	if not moss.air and not moss.wet:
		# The load has a will of its own.
		body.holding = 1.38
		moss.bow = -0.14 - 0.06 * sin(t * 8.3) * sin(t * 3.1)
		catch.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5 + 0.13 * sin(t * 9.0) * sin(t * 23.0)) * Basis(Vector3.BACK, 0.12 * sin(t * 7.0 + 1.0)), Vector3(0.50, 1.08 + 0.012 * moss.vel.length() * absf(sin(t * 11.5)), -0.90)).scaled_local(catch.scale)
	else:
		body.holding = 0.0
		if fall == 0.0:
			fall = t
			print("NOTE  no more pier at %.2f" % t)
			moss.bow = -0.75
			moss.eyes = func() -> Vector3: return catch.global_position
			var was := catch.global_transform
			catch.get_parent().remove_child(catch)
			world.add_child(catch)
			catch.global_transform = was
			free = Vector3(-1.9, 5.4, -2.9)
		moss.moods().fall = 1.0 if moss.air else 0.0
		moss.moods().oops = true
		free.y -= Player.GRAVITY * 0.80 * delta
		catch.global_position += free * delta
		catch.rotate(Vector3(0.3, 0.2, 1.0).normalized(), 7.5 * delta)
	hazel.moods().oops = true
	hazel.moods().fall = 0.9 if t > 0.9 and t < 1.5 else 0.0
	_film(t, moss.p)


## In the water in front of the pier, bobbing, looking up; it would like to get out of the way.
func _film(t: float, dragon: Player) -> void:
	var sea := Ocean.height(-0.5, -66.2)
	var back := smoothstep(0.15, 0.6, t - fall) if fall > 0.0 else 0.0
	at = Vector3(-0.75 + 0.15 * sin(t * 1.9), sea + 0.40 + 0.09 * sin(t * 4.2) + 1.55 * (1.0 - smoothstep(0.1, 1.1, t)), -65.9 - 0.9 * back)
	aim = dragon.global_position + Vector3(0.05, 1.05 - 0.5 * back, 0.3)
	zoom = key(t, [[0.0, 44.0], [STEP, 56.0], [STEP + 0.5, 70.0]])
	tilt = 0.09 * sin(t * 2.4)
	hand = 1.7
	quick = 12.0
	turns = 10.0
