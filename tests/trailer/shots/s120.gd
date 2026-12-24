extends "res://tests/trailer/shots/s11.gd"
## Bar 20: the fox plays its heart out on the little stage, and on the last beat the whole room claps.

const Film := preload("res://tests/trailer/film_shot.gd")
const CLAP := 1.154
var film := Film.new()
var claps := false
var hands := Clappers.new()


func _init() -> void:
	super()
	seconds = 2.6
	still = 0.6
	runs_up = 24
	warm = 20
	path = []


func build() -> void:
	film.s = s
	film.world = world
	film.base = base
	await super()
	s.friend("dragon", Vector3(11.9, Y, -42.6), -PI * 0.5)
	s.friend("otter", Vector3(11.7, Y, -44.5), -PI * 0.5)
	hands.show_ = world.cafe.show
	hands.who = [world.players[4], world.players[2]]
	hands.add_to_group("trailer")
	s.add_child(hands)


## Whoever listens taps along, and that is done late in a frame. This is later.
class Clappers:
	extends Node
	var show_: CafeShow
	var who: Array = []
	var on := false

	func _init() -> void:
		process_priority = 200

	func _process(_delta: float) -> void:
		if on:
			for p: Player in who:
				show_._clap_paws(p._critter, 1.0, p.id)


func play(t: float, _delta: float) -> void:
	var fox: Player = world.players[3]
	var at_ := stage.node.to_global(Vector3(0.22 * sin(t * 5.4), ShowLooks.HIGH + 0.10 * absf(sin(t * 10.9)), 0.1))
	film.go(fox, at_, stage.yaw + PI + 0.35 * sin(t * 5.4), 0.20 * sin(t * 10.9))
	CritterMoods.of(fox._critter).be_glad(0.2)
	for id in [2, 4, 5]:
		var p: Player = world.players[id]
		if id != 5:
			film.go(p, Vector3(p.global_position.x, Y + 0.16 * absf(sin(t * 10.9 + id)), p.global_position.z), -PI * 0.5 if t < CLAP - 0.2 else p.yaw)
		CritterMoods.of(p._critter).be_glad(0.2)
		CritterMoods.of(p._critter).fall = 0.0
	if t >= CLAP - 0.03 and not claps:
		claps = true
		hands.on = true
		for v: Dictionary in world.cafe.visits.values():
			world.cafe.show._clapping[v.id] = Clock.now + 2.0
		s.gesture(world.players[5], Gestures.CLAP)


func look(t: float) -> Array:
	# Over their heads to the stage, and round on the last beat.
	film.at = Vector3(film.key(t, [[0.0, 12.6], [0.9, 13.2], [1.3, 14.2]]), film.key(t, [[0.0, 1.95], [0.9, 2.35], [1.35, 3.0]]), film.key(t, [[0.0, -42.4], [1.3, -43.6]]))
	film.aim = Vector3(14.9, 2.55, -43.5).lerp(Vector3(8.8, 1.7, -43.4), smoothstep(0.86, 1.14, t))
	if t <= 0.0:
		film.cut()
	film.zoom = film.key(t, [[0.0, 58.0], [0.9, 50.0], [1.15, 70.0]])
	film.tilt = film.key(t, [[0.0, -0.08], [0.9, 0.05], [1.05, 0.2], [1.3, 0.0]])
	film.quick = 14.0
	film.turns = 26.0
	film.hand = 1.2
	return film.look(t)
