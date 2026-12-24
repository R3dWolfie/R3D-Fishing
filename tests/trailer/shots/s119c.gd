extends "res://tests/trailer/shots/s11.gd"
## Bars 19 and 20: the sheep runs through the room with four plates and one on its head, between two who
## dance and will not look.

const Film := preload("res://tests/trailer/film_shot.gd")
var film := Film.new()
var plates: Array[MeshInstance3D] = []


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
		world.players[5]._critter.add_child(m)
		plates.append(m)


func _way(t: float) -> Vector3:
	return Vector3(film.key(t, [[0.0, 9.6], [0.8, 7.3], [1.25, 5.6], [1.8, 3.7]]), Y, film.key(t, [[0.0, -40.9], [0.5, -40.2], [0.95, -40.6], [1.4, -41.2], [1.8, -40.7]]))


func play(t: float, _delta: float) -> void:
	var sheep: Player = world.players[5]
	var here := _way(t)
	var on := _way(t + 0.05) - here
	var turn := 0.34 * sin(t * 7.4)
	film.go(sheep, here + Vector3.UP * 0.07 * absf(sin(t * 15.0)), atan2(-on.x, -on.z) + 0.3 * sin(t * 7.4), 0.16 * sin(t * 9.0))
	sheep._critter.holding = 1.45
	var m := CritterMoods.of(sheep._critter)
	m.oops = true
	sheep._critter.talking = 0.5 + 0.4 * absf(sin(t * 8.0))
	# Two on each side, one on the head, and each has a will of its own.
	var spots := [Vector3(-0.42, 0.86, -0.46), Vector3(0.42, 0.86, -0.46), Vector3(-0.60, 1.02, -0.05), Vector3(0.60, 1.02, -0.05), Vector3(0, 1.62, -0.02)]
	for i in 5:
		var w := turn * (1.0 + 0.35 * i) + 0.15 * sin(t * 13.0 + i * 1.8)
		plates[i].position = spots[i] + Vector3(0.10 * w, 0.05 * absf(sin(t * 11.0 + i)), 0.05 * sin(t * 8.0 + i))
		plates[i].rotation = Vector3(0.05 * sin(t * 10.0 + i), 0.0, -0.24 * w)
	var middle := Vector3(6.3, Y, -40.45)
	for i in 2:
		var p: Player = world.players[[2, 4][i]]
		var a := t * 4.4 + PI * i
		film.go(p, middle + Vector3(cos(a) * 0.62, 0.09 * absf(sin(t * 10.9)), sin(a) * 0.62), atan2(cos(a), sin(a)), 0.10)
		p._critter.holding = 1.3
		CritterMoods.of(p._critter).be_glad(0.2)


func look(t: float) -> Array:
	var sheep: Player = world.players[5]
	film.at = Vector3(film.key(t, [[0.0, 5.2], [0.8, 4.0], [1.8, 2.7]]), 2.55 + 0.15 * sin(t * 2.0), film.key(t, [[0.0, -39.3], [1.0, -39.2], [1.8, -40.0]]))
	film.aim = sheep.global_position + Vector3(1.2, 1.25, -0.5)
	if t <= 0.0:
		film.cut()
	film.zoom = 58.0
	film.tilt = 0.08 * sin(t * 4.0)
	film.hand = 1.6
	film.quick = 9.0
	film.turns = 10.0
	return film.look(t)
