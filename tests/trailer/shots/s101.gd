extends "res://tests/trailer/shots/s01.gd"
## Bar 1. Your own eyes: the line is tight, the big one leaps and throws water at you.

const Lens := preload("res://tests/trailer/lens.gd")
const LEAP := 0.10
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
	for id in [3, 4, 5]:
		var p: Player = world.players[id]
		p.yaw = s.toward(p.global_position, me.global_position)
		CritterMoods.of(p._critter).fall = 0.95 if t > LEAP + 0.25 and t < 1.5 else 0.0
		CritterMoods.of(p._critter).be_glad(0.2 if t > 0.8 else 0.0)
