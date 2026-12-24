extends "res://tests/trailer/film_shot.gd"
## Bar 4. The dragon carries a Lantern Gob as big as itself backwards along the pier. The fox runs
## after it and waves. There is no more pier. The splash goes into the lens.

const DECK := 1.31
const EDGE := -62.35
const STEP := 1.16                  # the second its foot finds nothing
var catch: MeshInstance3D
var free: Vector3                   # the fish on its own in the air
var spin := 0.0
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
	var dragon: Player = s.friend("dragon", Vector3(0.1, DECK, -58.0), PI)
	s.friend("fox", Vector3(0.7, DECK, -53.0), 0.0)
	s.friend("sheep", Vector3(-0.8, DECK, -55.4), 0.2)
	catch = fish(dragon._critter, "lantern_gob")


func play(t: float, delta: float) -> void:
	var dragon := who(4)
	var fox := who(3)
	var sheep := who(5)
	var body := dragon._critter
	catch.set_instance_shader_parameter("swim_phase", t * (30.0 if fmod(t, 0.7) < 0.35 else 14.0))
	# Backwards in small quick steps, from side to side, the fish between its arms and its nose.
	var z := run(t, [[0.0, -59.2], [STEP, EDGE + 0.05]]) as float
	var x := 0.15 + 0.22 * sin(t * 6.0)
	if t < STEP:
		body.holding = 1.38
		go(dragon, Vector3(x, DECK, z), PI + 0.22 * sin(t * 6.0 + 0.8), 0.16 + 0.07 * sin(t * 12.0))
		catch.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5 + 0.10 * sin(t * 17.0)) * Basis(Vector3.BACK, 0.13 * sin(t * 13.0)), Vector3(0.42, 1.10 + 0.05 * absf(sin(t * 12.0)), -0.62)).scaled_local(catch.scale)
	else:
		var u := t - STEP
		# One foot out, a moment in which it knows, then down, back first.
		var hang := smoothstep(0.0, 0.16, u)
		fall += Player.GRAVITY * delta * smoothstep(0.10, 0.24, u)
		var y := maxf(dragon.global_position.y - fall * delta, -1.9)
		body.holding = 0.0
		go(dragon, Vector3(x, y, EDGE + 0.05 - 0.42 * hang - 2.3 * maxf(u - 0.1, 0.0)), PI, minf(0.30 + 1.0 * u, 0.95))
		moods(dragon).fall = 1.0 if y > -0.6 else 0.0
		moods(dragon).oops = true
		if catch.get_parent() == body:
			var was := catch.global_transform
			body.remove_child(catch)
			world.add_child(catch)
			catch.global_transform = was
			free = Vector3(0.35, 5.6, -2.5)
		free.y -= Player.GRAVITY * 0.80 * delta
		catch.global_position += free * delta
		catch.rotate(Vector3(0.3, 0.2, 1.0).normalized(), 7.5 * delta)
		if y < 0.15 and spin == 0.0:
			spin = t
			var wet := Vector3(dragon.global_position.x, Ocean.height(x, z), dragon.global_position.z)
			world.together.plunge.splash(wet, 1.9)
			world.together.plunge.splash(wet + Vector3(0.2, 0, -0.5), 1.2)
			lens.splash(0.9, 0.24)
			bump(Vector3(0.2, 2.2, -2.6))
	# The fox sees it coming, runs, waves, and brakes on its heels.
	go(fox, Vector3(0.75, DECK, run(t, [[0.0, -54.4], [1.05, -60.1], [1.35, -61.0], [1.6, -61.4]])), 0.05, key(t, [[0.9, -0.20], [1.2, 0.42], [1.7, 0.10]]))
	moods(fox).fall = 0.9 if t > 0.25 and t < 1.45 else 0.0
	moods(fox).oops = true
	go(sheep, Vector3(-0.85, DECK, run(t, [[0.2, -57.2], [1.5, -60.6]])), 0.0, key(t, [[0.4, 0.0], [0.6, -0.14]]))
	if t > 1.75:
		moods(sheep).be_glad(0.2)
	_film(t, dragon)


## In the water in front of the pier, bobbing, looking up; it would like to get out of the way.
func _film(t: float, dragon: Player) -> void:
	var sea := Ocean.height(-0.5, -66.2)
	var back := smoothstep(STEP + 0.15, STEP + 0.6, t)
	at = Vector3(-0.75 + 0.15 * sin(t * 1.9), sea + 0.40 + 0.09 * sin(t * 4.2) + 1.55 * (1.0 - smoothstep(0.1, STEP - 0.05, t)), -65.9 - 0.9 * back)
	aim = dragon.global_position + Vector3(0.05, 1.05 - 0.5 * back, 0.3)
	zoom = key(t, [[0.0, 44.0], [STEP, 56.0], [STEP + 0.5, 70.0]])
	tilt = 0.09 * sin(t * 2.4)
	hand = 1.7
	quick = 12.0
	turns = 10.0
