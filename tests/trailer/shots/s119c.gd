extends "res://tests/trailer/shots/s11.gd"
## Bars 19 and 20: the sheep runs through the room with four plates and one on its head, between two who
## dance and will not look.

const Film := preload("res://tests/trailer/film_shot.gd")
var film := Film.new()
const BEAT := 0.57692
const DANCE := Vector3(6.1, 1.3, -42.1)
var plates: Array[MeshInstance3D] = []
var slid: Array[Vector3] = []          # how far each plate has slid, and how fast
var slides: Array[Vector3] = []
var was := Vector3.ZERO
var on_top := Vector3.INF              # the fifth stands on her head and goes where that goes


func _init() -> void:
	super()
	seconds = 2.6
	still = 0.9
	runs_up = 24
	warm = 20
	path = []


func build() -> void:
	film.s = s
	film.world = world
	film.base = base
	await super()
	s.hold(world.players[5], "")
	s.friend("otter", Vector3(6.6, Y, -40.6), 0.0)
	s.friend("dragon", Vector3(7.5, Y, -40.4), PI)
	for dish: String in ["crab_cakes", "honey_custard", "berry_shell", "moon_chowder", "shore_platter"]:
		var m := MeshInstance3D.new()
		m.mesh = DishLooks.mesh(dish)
		m.material_override = Scenery.material()
		m.scale = Vector3.ONE * 0.8
		film.trunk(world.players[5]._critter).add_child(m)
		plates.append(m)
		slid.append(Vector3.ZERO)
		slides.append(Vector3.ZERO)
	# Full tilt, right at the two who dance. Brakes, round them, and on.
	var clover := film.act("sheep", Vector3(9.9, Y, -40.35), PI * 0.5, "", 1.1) as Film.Actor
	clover.vel = Vector3(-4.2, 0, -0.2)
	was = clover.vel
	clover.eyes = Vector3(3.0, 2.6, -40.6)
	clover.to(Vector3(5.0, Y, -41.4), Player.RUN)
	clover.when(0.27, func() -> void: clover.eyes = DANCE + Vector3.UP * 1.2; clover.to(Vector3(7.5, Y, -40.0), 2.4); clover.bow = -0.26)
	clover.when(0.72, func() -> void: clover.bow = 0.10; clover.eyes = Vector3(3.2, 2.2, -40.2); clover.to(Vector3(5.6, Y, -39.75), Player.RUN))
	clover.when(1.16, func() -> void: clover.to(Vector3(4.5, Y, -40.2), Player.RUN); clover.eyes = Vector3(1.5, 2.0, -39.4); clover.bow = 0.0)


func play(t: float, delta: float) -> void:
	var clover: Film.Actor = film.cast.sheep
	film.steps(t, delta)
	var c := clover.p._critter
	c.holding = 1.45
	var m := CritterMoods.of(c)
	m.oops = true
	c.talking = 0.5 + 0.4 * absf(sin(t * 8.0)) * float(t > 0.34)
	# Two on each side, one on the head. What her feet do the plates do later, each in its own time.
	if not on_top.is_finite():
		on_top = c.head.to_local(film.trunk(c).to_global(Vector3(0.0, 1.60, -0.02)))
		plates[4].reparent(c.head, false)
	var pull := Vector3.ZERO
	if delta > 0.0:
		pull = (clover.vel - was) / delta
		was = clover.vel
	pull = Basis(Vector3.UP, -clover.yaw) * pull + Vector3(-clover._turn * 1.6, 0, 0)
	var spots := [Vector3(-0.47, 0.66, -0.66), Vector3(0.47, 0.66, -0.66), Vector3(-0.90, 0.80, -0.08), Vector3(0.90, 0.80, -0.08), Vector3.ZERO]
	for i in 5:
		slides[i] += (-pull * 0.32 - slid[i] * (70.0 + 22.0 * i) - slides[i] * (4.2 + 0.5 * i)) * delta
		slid[i] = (slid[i] + slides[i] * delta).limit_length(0.13)
		var step := 0.05 * clover.vel.length() / Player.RUN * absf(sin(t * 15.0 + i * 0.5))
		plates[i].position = (spots[i] if i < 4 else on_top) + slid[i] + Vector3.UP * step
		plates[i].rotation = Vector3(slid[i].z * 2.2, 0.0, -slid[i].x * 2.2)
	# A quarter round on every half beat, with a hop, and a rest at the end of it.
	var half := BEAT * 0.5
	var n := floorf(t / half)
	var turn := (n + smoothstep(0.0, 0.72, fposmod(t, half) / half)) * PI * 0.25
	for i in 2:
		var p: Player = world.players[[2, 4][i]]
		var a := turn + PI * i
		film.go(p, DANCE + Vector3(cos(a) * 0.66, film.hops(t, half, 0.20, i), sin(a) * 0.66), atan2(cos(a), sin(a)) + 0.12 * sin(n * 2.1 + i), -0.12 - 0.05 * sin(n * 1.7 + i))
		p._critter.holding = 1.3
		CritterMoods.of(p._critter).be_glad(0.2)


func look(t: float) -> Array:
	var sheep: Player = world.players[5]
	film.at = Vector3(film.key(t, [[0.0, 5.2], [0.8, 4.0], [1.8, 1.8]]), 2.65 + 0.15 * sin(t * 2.0), film.key(t, [[0.0, -39.3], [0.8, -39.3], [1.8, -40.7]]))
	film.aim = sheep.global_position + Vector3(0.9, 1.25, -0.5)
	if t <= 0.0:
		film.cut()
	film.zoom = 58.0
	film.tilt = 0.08 * sin(t * 4.0)
	film.hand = 1.6
	film.quick = 9.0
	film.turns = 10.0
	return film.look(t)
