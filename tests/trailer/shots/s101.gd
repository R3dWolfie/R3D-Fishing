extends "res://tests/trailer/shots/s01.gd"
## Bar 1. Your own eyes: the line is tight, the big one leaps and throws water at you.

const Lens := preload("res://tests/trailer/lens.gd")
const Film := preload("res://tests/trailer/film_shot.gd")
const LEAP := 0.10
var film := Film.new()
var lens := Lens.new()


func _init() -> void:
	super()
	seconds = 3.0
	still = 0.6
	runs_up = 24


func build() -> void:
	s.add_child(lens)
	await super()
	s.me().hook = Vector3(1.35, -0.6, -66.2)
	# Three in the other boat: they see it come, duck, and then look at you.
	film.s = s
	film.world = world
	var n := 0
	for id: int in [3, 5, 4]:
		var p: Player = world.players[id]
		var a: Film.Actor = film.rider(str(id), p, s.toward(p.global_position, s.me().global_position), 1.1 - 0.12 * n)
		a.loose = 0.55
		a.eyes = func() -> Vector3: return s.me().hook + Vector3.UP * 0.6
		a.when(LEAP + 0.18 + 0.13 * n, func() -> void: a.bow = -0.32)
		a.when(LEAP + 0.62 + 0.15 * n, func() -> void: a.bow = 0.16; a.eyes = s.me())
		a.when(LEAP + 1.0 + 0.2 * n, func() -> void: a.bow = 0.0)
		n += 1


func play(t: float, delta: float) -> void:
	var me: Player = s.me()
	var a := me.angler
	if a.fight == null:
		return
	if delta > 0.0 and t >= LEAP and t < LEAP + 0.016:
		a.fight._side = -1.0
		a.fight._set_move(FishFight.Move.JUMP, 2.4)
	if delta > 0.0 and t >= LEAP + 0.16 and t < LEAP + 0.176:
		lens.splash(0.75)
		world.together.plunge.splash(Vector3(me.hook.x, Ocean.height(me.hook.x, me.hook.z), me.hook.z), 1.2)
	# It nearly takes you along.
	s.face(me.hook + Vector3(0.55 + 0.06 * sin(t * 21.0), 0.42 + 0.05 * sin(t * 27.0), 0))
	me.kick.x = 0.020 * sin(t * 24.0)
	me.shake = maxf(me.shake, 0.30 if t < 1.2 else 0.12)
	s.press("reel", a.fight.move != FishFight.Move.JUMP and me.tension < 0.85)
	film.steps(t, delta)
	for id in [3, 4, 5]:
		var moods := CritterMoods.of(world.players[id]._critter)
		moods.fall = 0.95 if t > LEAP + 0.14 + 0.05 * id and t < 1.1 + 0.1 * id else 0.0
		moods.be_glad(0.2 if t > 0.62 + 0.08 * id else 0.0)
