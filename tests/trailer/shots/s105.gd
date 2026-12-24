extends "res://tests/trailer/film_shot.gd"
## Bar 5. Two can't stand straight with laughing. The sheep comes running, brakes, looks down where the
## dragon went, and jumps after it, rolled up like a ball.

const DECK := 1.31
const LOOKS := 0.50                  # it runs until here, looks, and jumps here:
const JUMPS := 0.90
const RUNS := 8.5
var wet := false
var catch: MeshInstance3D            # what the dragon came with is on its way home


func _init() -> void:
	super()
	seconds = 3.2
	still = 1.3
	part = 0.56


func build() -> void:
	super()
	s.bay(1)
	s.friend("fox", Vector3(-0.95, DECK, -61.55), 0.1)
	s.friend("otter", Vector3(1.0, DECK, -61.3), 0.25)
	s.friend("sheep", Vector3(0.0, DECK, -55.0), 0.0)
	var dragon: Player = s.friend("dragon", Vector3(0.35, -1.0, -65.2), PI)
	dragon.swimming = true
	catch = fish(world, "lantern_gob")
	for p: Player in [who(3), who(2)]:
		CritterMoods.of(p._critter).laugh(3.0)


func play(t: float, _delta: float) -> void:
	var fox := who(3)
	var otter := who(2)
	var sheep := who(5)
	var dragon := who(4)
	var ha := absf(sin(t * 12.5))
	go(fox, Vector3(-0.95, DECK + 0.05 * ha, -61.5), 0.05 + 0.10 * sin(t * 4.0), -0.30 + 0.16 * sin(t * 6.2))
	go(otter, Vector3(1.0, DECK + 0.05 * absf(sin(t * 12.5 + 1.0)), -61.25), 0.30 + 0.1 * sin(t * 3.5 + 1.0), 0.22 + 0.18 * sin(t * 5.4 + 1.0))
	for p: Player in [fox, otter]:
		if not moods(p).laughs():
			moods(p).laugh(2.0)
	var top := Ocean.height(0.35, -65.2)
	dragon.swimming = true
	go(dragon, Vector3(0.35 + 0.1 * sin(t * 2.0), top - 1.0 + 0.08 * sin(t * 5.0), -65.0 - 0.3 * smoothstep(1.4, 1.9, t)), PI + 0.3 * sin(t * 2.0))
	if now(t, 0.02):
		moods(dragon).shake_off()
	var home := Vector3(-1.3 - 1.7 * t, 0.0, -65.3 - 0.5 * t)
	home.y = Ocean.height(home.x, home.z) - 0.28 + 0.10 * sin(t * 7.0)
	catch.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5 - 0.3 + 0.22 * sin(t * 9.0)) * Basis(Vector3.RIGHT, 0.10 * sin(t * 6.0)), home).scaled_local(catch.scale)
	catch.set_instance_shader_parameter("swim_phase", t * 16.0)
	if t < LOOKS:
		var z := -61.75 + RUNS * maxf(LOOKS - 0.16 - t, 0.0) + 0.5 * pow(clampf((LOOKS - t) / 0.16, 0.0, 1.0), 2.0) * float(t > LOOKS - 0.16)
		go(sheep, Vector3(0.0, DECK, z), 0.0, -0.2 if t < LOOKS - 0.16 else 0.55 * sin((t - LOOKS + 0.16) / 0.16 * PI))
		moods(sheep).fall = 0.8 if t > LOOKS - 0.14 else 0.0
	elif t < JUMPS:
		var u := (t - LOOKS) / (JUMPS - LOOKS)
		moods(sheep).fall = 0.0
		sheep.pitch = -0.9 * smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.6, 0.8, u))
		# A little look over the edge, down into the knees.
		go(sheep, Vector3(0.0, DECK - 0.10 * smoothstep(0.7, 1.0, u), -61.75 - 0.12 * smoothstep(0.0, 0.3, u)), 0.0, -0.30 * smoothstep(0.0, 0.3, u))
	else:
		var u := t - JUMPS
		var y := DECK + 7.0 * u - 8.0 * u * u
		var to := Vector3(0.15, y, -61.87 - 3.6 * u)
		var sea := Ocean.height(to.x, to.z)
		if y < sea - 0.4 or wet:
			if not wet:
				wet = true
				for k in 3:
					world.together.plunge.splash(Vector3(to.x + 0.35 * (k - 1), sea, to.z), 1.9 - 0.35 * absf(k - 1))
				lens.splash(0.9, 0.16)
				bump(Vector3(0.0, 2.6, -1.4))
				moods(dragon).fall = 1.0
			sheep.sitting = false
			sheep.swimming = true
			go(sheep, Vector3(0.15, maxf(sheep.global_position.y - 0.05, sea - 1.6), to.z), 0.0, 0.0)
		else:
			sheep.sitting = true                # legs in front, arms up: a ball
			moods(sheep).be_glad(0.3)
			moods(sheep).fall = 0.7
			go(sheep, to, 0.0, minf(9.5 * u, TAU))
	_film(t, sheep)


func _film(t: float, sheep: Player) -> void:
	var sea := Ocean.height(1.4, -67.6)
	at = Vector3(key(t, [[0.0, 2.4], [LOOKS, 2.7], [1.9, 2.2]]), sea + key(t, [[0.0, 0.75], [1.1, 0.55], [1.7, 0.42]]), key(t, [[0.0, -66.4], [LOOKS, -67.0], [1.8, -68.2]]))
	aim = Vector3(0.0, 1.9, -61.6).lerp(sheep.global_position + Vector3.UP * 0.9, smoothstep(LOOKS - 0.35, LOOKS, t) * 0.75)
	zoom = key(t, [[0.0, 40.0], [LOOKS, 48.0], [1.9, 58.0]])
	tilt = 0.10 * sin(t * 3.0 + 0.8)
	hand = 1.7
	turns = 13.0
