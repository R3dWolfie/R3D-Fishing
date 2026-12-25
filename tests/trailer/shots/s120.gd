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
	var moss := film.act("dragon", Vector3(11.9, Y, -42.6), -PI * 0.5, "", 0.95) as Film.Actor
	var olive := film.act("otter", Vector3(11.7, Y, -44.5), -PI * 0.5, "", 1.05) as Film.Actor
	# One hops on every beat, the other one when he thinks of it.
	for a: Film.Actor in [moss, olive]:
		a.eyes = world.players[3]
	# What a last chord. They have to look at each other.
	moss.when(CLAP + 0.10, func() -> void: moss.eyes = olive.p)
	olive.when(CLAP + 0.22, func() -> void: olive.eyes = moss.p; olive.moods().laugh(1.2))
	s.friend("sheep", Vector3(9.4, Y, -40.4), -PI * 0.5)
	for i in 2:
		moss.when(0.02 + 0.577 * i, func() -> void: moss.jump(1.9 + 0.5 * (i % 2)))
	olive.when(0.34, func() -> void: olive.jump(2.3))
	olive.when(0.62, func() -> void: olive.eyes = moss.p)
	olive.when(0.90, func() -> void: olive.eyes = world.players[3]; olive.jump(3.0))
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


func play(t: float, delta: float) -> void:
	var fox: Player = world.players[3]
	# With the music: small hops, from one foot to the other, and one great leap that lands on the last beat.
	var half := 0.28846
	var n := floorf(t / half)
	var way_ := (1.0 if int(n) % 2 == 0 else -1.0) * smoothstep(0.0, 0.6, fposmod(t, half) / half)
	var from_ := -(1.0 if int(n) % 2 == 0 else -1.0) * (1.0 - smoothstep(0.0, 0.6, fposmod(t, half) / half))
	var side := way_ + from_
	var leap := clampf((t - (CLAP - 0.42)) / 0.42, 0.0, 1.0)
	var high := 0.40 * 4.0 * leap * (1.0 - leap) if leap > 0.0 and leap < 1.0 else film.hops(t, half, 0.13, 1.0) as float
	var at_ := stage.node.to_global(Vector3(0.17 * side, ShowLooks.HIGH + high, 0.1))
	film.go(fox, at_, stage.yaw + PI + 0.26 * side, -0.16 * sin(leap * PI) + 0.08 * absf(side))
	CritterMoods.of(fox._critter).be_glad(0.2)
	film.steps(t, delta)
	for id in [2, 4, 5]:
		var p: Player = world.players[id]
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
	film.at = Vector3(film.key(t, [[0.0, 12.4], [0.9, 12.9], [1.3, 13.9]]), film.key(t, [[0.0, 1.95], [0.9, 2.35], [1.35, 3.0]]), film.key(t, [[0.0, -43.0], [1.3, -43.6]]))
	film.aim = Vector3(14.9, 2.55, -43.5).lerp(Vector3(8.8, 1.7, -43.4), smoothstep(0.86, 1.14, t))
	if t <= 0.0:
		film.cut()
	film.zoom = film.key(t, [[0.0, 58.0], [0.9, 50.0], [1.15, 70.0]])
	film.tilt = film.key(t, [[0.0, -0.08], [0.9, 0.05], [1.05, 0.2], [1.3, 0.0]])
	film.quick = 14.0
	film.turns = 26.0
	film.hand = 1.2
	return film.look(t)
