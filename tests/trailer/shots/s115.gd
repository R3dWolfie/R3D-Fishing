extends "res://tests/trailer/shots/s10.gd"
## Bars 15 and 16. Out of the dark two lamps and a great round belly. It goes over us, we turn after it, and
## below, room by room on the beats, the lights of the glass home go on. Those inside run to the window.

const BEAT := 0.57692
const Film := preload("res://tests/trailer/film_shot.gd")
var dark: Array = []                 # what goes on, and on which beat
var lit := 0
var film := Film.new()


func _init() -> void:
	super()
	seconds = 5.2
	still = 3.4
	part = 0.765
	warm = 40
	runs_up = 24


func build() -> void:
	film.s = s
	film.world = world
	film.base = base
	await super()
	ship.lamp = true
	ship.bright = true
	ship.look_finished()
	var moon := OmniLight3D.new()
	moon.position = Vector3(0.0, 5.6, 0.8)
	moon.light_color = Color("7fb2ff")
	moon.omni_range = 10.0
	moon.light_energy = 2.2
	ship.add_child(moon)
	var sand := OmniLight3D.new()              # and what the sand throws back at its belly
	sand.position = Vector3(0.0, -5.0, -1.2)
	sand.light_color = Color("ffb877")
	sand.omni_range = 7.5
	sand.light_energy = 1.3
	ship.add_child(sand)
	var o := Pieces.center(C)
	for id: int in base.pieces.keys():           # nobody has to climb over that one
		if base.pieces[id].kind == "chair" and base.pieces[id].pos.distance_to(o + Vector3(0.18, 0, 1.6)) < 0.5:
			base._remove(id)
	# Everything that shines goes out again, to come on one after the other.
	for id: int in base.pieces.keys():
		if base.pieces[id].kind in ["petal_lamp", "cafe_lantern", "jelly_lamp", "home_lantern"]:
			base._remove(id)
	dark = [[4.0, "cafe_lantern", o + Vector3(12.0, 0, 0.6)], [4.0, "cafe_lantern", o + Vector3(16.2, 0, 4.6)], [5.0, "petal_lamp", o + Vector3(-2.7, 0, 1.4)], [5.0, "cafe_lantern", o + Vector3(-2.7, 0, 2.5)],
		[6.0, "jelly_lamp", o + Vector3(0.2, 0, -3.5)], [6.0, "cafe_lantern", o + Vector3(3.4, 0, 1.0)], [7.0, "cafe_lantern", o + Vector3(-8.2, 0, 0.6)], [7.0, "cafe_lantern", o + Vector3(-12.2, 0, 0.5)]]
	base.reef.ways.life._fish.hide()        # they would stand right in front of those two
	world.players[5].sitting = false
	world.players[4].sitting = false
	# Clover sees the lamps first, and runs. Moss sees Clover run.
	var clover := film.act("sheep", o + Vector3(-1.9, 0.12, -0.7), 0.6, "", 1.05) as Film.Actor
	var moss := film.act("dragon", o + Vector3(-0.5, 0.12, -1.7), -0.4, "", 0.92) as Film.Actor
	clover.eyes = o + Vector3(-2.4, 1.0, -2.7)
	moss.eyes = clover.p
	clover.when(4.6 * BEAT, func() -> void: clover.eyes = ship)
	clover.when(5.0 * BEAT, func() -> void: clover.to(o + Vector3(-0.85, 0.12, 2.75), Player.RUN))
	moss.when(4.75 * BEAT, func() -> void: moss.bow = 0.16; moss.eyes = clover.p)
	moss.when(5.15 * BEAT, func() -> void: moss.bow = 0.0; moss.jump(1.8))
	moss.when(5.5 * BEAT, func() -> void: moss.eyes = ship)
	moss.when(5.7 * BEAT, func() -> void: moss.to(o + Vector3(-0.72, 0.12, 1.3), Player.RUN))
	moss.when(6.45 * BEAT, func() -> void: moss.to(o + Vector3(0.42, 0.12, 2.80), Player.WALK))
	clover.when(6.35 * BEAT, func() -> void: clover.jump(3.2))
	clover.when(7.1 * BEAT, func() -> void: clover.jump(3.6))
	moss.when(7.0 * BEAT, func() -> void: s.gesture(moss.p, Gestures.WAVE))
	clover.lands = func(_hard: float) -> void: clover.moods().be_glad(1.2)


## Its way: out of the dark, over our head, round the end of the house and up over the garden behind it.
const ROUTE := [Vector3(24.0, 6.6, 47.0), Vector3(15.0, 6.2, 31.0), Vector3(7.6, 7.0, 17.0), Vector3(12.5, 9.2, 4.5), Vector3(21.0, 10.4, -6.0), Vector3(29.0, 11.0, -20.0)]


func _on(t: float) -> Vector3:
	var o := Pieces.center(C)
	var k := clampf(1.0 + (t + 0.16 * sin(t * 1.3)) / 4.6 * 3.0, 0.0, 3.999)
	var n := int(k)
	return o + (ROUTE[n] as Vector3).cubic_interpolate(ROUTE[n + 1], ROUTE[maxi(n - 1, 0)], ROUTE[mini(n + 2, 5)], k - n)


func play(t: float, _delta: float) -> void:
	film._t = t
	base.reef.ways.life._fish.visible = false
	var way := (_on(t + 0.05) - _on(t)).normalized()
	ship.global_position = _on(t)
	ship.rotation = Vector3(0.03 * sin(t * 1.5), atan2(-way.x, -way.z), 0.05 * sin(t * 1.1))
	ship.motion = way * 9.0
	if film.cast.has("sheep"):
		film.cast.sheep.moods().fall = 0.9 if film.cast.sheep.air else 0.0
	for id in [2, 3]:
		world.players[id].yaw = ship.rotation.y
	while lit < dark.size() and t >= float(dark[lit][0]) * BEAT - 0.02:
		var row: Array = dark[lit]
		base._add(900 + lit, row[1], Vector3i.ZERO, 0, row[2], 0.0, {}, false)
		base.power.rebuild()
		lit += 1
	film.steps(t, _delta)


func look(t: float) -> Array:
	var o := Pieces.center(C)
	if t <= 0.0:
		film.at = _place(0.0)
		film.aim = _on(0.0)
		film.cut()
	film.at = _place(t)
	# At the lamps while they come, over our head with them, and round to the home.
	var home := o + Vector3(-0.4, 1.5, 1.4)
	film.aim = _on(t + 0.05).lerp(home, smoothstep(1.85, 2.75, t))
	film.zoom = film.key(t, [[0.0, 50.0], [1.7, 74.0], [2.6, 66.0], [4.6, 50.0]])
	film.tilt = film.key(t, [[0.0, 0.04], [1.7, -0.22], [2.7, 0.0]])
	film.quick = 7.0
	film.turns = 9.0
	film.hand = 0.9
	return film.look(t)


func _place(t: float) -> Vector3:
	var o := Pieces.center(C)
	return o + film.key(t, [[0.0, Vector3(6.4, 1.5, 17.5)], [2.0, Vector3(5.6, 1.7, 15.6)], [4.6, Vector3(0.6, 1.65, 8.2)]])
