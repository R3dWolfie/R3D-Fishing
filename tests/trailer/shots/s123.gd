extends "res://tests/trailer/film_shot.gd"
## Bars 23 to 26. Night. The camera rises from the end of the pier; with every beat another light, and then
## the lighthouse, and its beam goes over all of it.

const Home := preload("res://tests/trailer/home.gd")
const BEAT := 0.57692
var done := -1
var lamps: Array[int] = []


func _init() -> void:
	super()
	seconds = 9.6
	still = 5.0
	day = 10.0
	part = 0.742
	warm = 30


func build() -> void:
	super()
	Home.grow(base, Home.count())
	await s._pass(0.2)
	s.bay(6)
	await s._pass(3.0)
	world.goal._apply([true, true, true, true], false)
	for id: int in base.pieces.keys():
		if base.pieces[id].kind in ["lamp", "deck_lanterns"]:
			lamps.append(id)
	# Two at the end of the pier, waiting for something. The other two are on their way to them.
	var olive := act("otter", Vector3(0.74, 1.31, -60.95), 0.35, "", 0.9)
	var hazel := act("fox", Vector3(-0.62, 1.31, -61.25), -0.12, "", 1.1)
	var clover := act("sheep", Vector3(0.5, 1.31, -42.0), 0.0, "", 1.0)
	var moss := act("dragon", Vector3(-0.3, 1.31, -38.0), 0.0, "", 0.95)
	var lamp := world.scenery._pier_light.global_position if world.scenery._pier_light is Node3D else Vector3(1.2, 3.4, -61.9)
	hazel.eyes = Vector3(-3.0, 0.3, -72.0)
	olive.eyes = Vector3(2.5, 0.2, -72.0)
	# A light beside them. One looks up, then the other. Then one over the shoulder, there are more of them.
	hazel.when(0.22, func() -> void: hazel.eyes = lamp)
	olive.when(0.46, func() -> void: olive.eyes = lamp)
	hazel.when(0.92, func() -> void: hazel.eyes = Vector3(0.4, 2.6, -47.0); hazel.faces = Vector3(4.0, 2.0, -57.0))
	hazel.when(1.30, func() -> void: hazel.faces = null; hazel.jump(2.9))
	# From far away they are small, but nobody stands there like a post.
	hazel.when(2.30, func() -> void: hazel.eyes = olive.p; hazel.bow = 0.14)
	hazel.when(2.95, func() -> void: hazel.eyes = Vector3(7.0, 3.0, -46.0); hazel.bow = -0.08)
	hazel.when(3.55, func() -> void: hazel.jump(2.4); hazel.bow = 0.0)
	hazel.when(4.10, func() -> void: hazel.eyes = clover.p)
	olive.when(3.35, func() -> void: olive.eyes = hazel.p; olive.moods().laugh(1.2))
	olive.when(3.95, func() -> void: olive.eyes = clover.p; olive.bow = 0.12)
	olive.when(4.40, func() -> void: olive.jump(2.7); olive.bow = 0.0)
	hazel.when(1.52, func() -> void: s.gesture(hazel.p, Gestures.POINT))
	olive.when(1.38, func() -> void: olive.eyes = hazel.p)
	olive.when(1.80, func() -> void: olive.eyes = Vector3(6.0, 3.0, -48.0); olive.to(Vector3(0.75, 1.31, -60.1), Player.WALK * 0.6))
	olive.when(2.60, func() -> void: olive.stay(); olive.jump(3.1))
	clover.when(1.5, func() -> void: clover.to(Vector3(0.35, 1.31, -57.6), Player.RUN))
	moss.when(1.9, func() -> void: moss.to(Vector3(-0.5, 1.31, -56.4), Player.RUN))
	# And over there the big one goes on. Everybody turns, one after the other.
	var tower := Scenery.LIGHTHOUSE + Vector3.UP * 14.0
	hazel.when(4.86, func() -> void: hazel.eyes = tower)
	olive.when(5.02, func() -> void: olive.eyes = tower)
	clover.when(5.10, func() -> void: clover.eyes = tower)
	moss.when(5.30, func() -> void: moss.eyes = tower; moss.jump(3.0))
	hazel.when(5.25, func() -> void: hazel.jump(3.4))
	for a: Actor in cast.values():
		a.lands = func(_hard: float) -> void: a.moods().be_glad(1.4)
	_beat(-1)


## What burns after so many beats.
func _beat(n: int) -> void:
	world.scenery._pier_light.visible = n >= 0
	world.bay.hung = clampi((n + 0) * 3, 0, Bay.LAMPS.size())          # along the pier: beats 1 to 4
	world.bay.strung = 0 if n < 7 else Bay.ROWS.size()
	world.bay.boats = 0 if n < 6 else Bay.MOORINGS.size()
	for i in lamps.size():
		var id := lamps[i]
		var up: bool = base.pieces[id].pos.y > 3.0
		var on := n >= (5 if up else 4)
		var data: Dictionary = base.pieces[id].data.duplicate(true)
		if data.get("on", true) != on:
			data["on"] = on
			base._set_data(id, data)
	if n == 8:
		world.goal._apply([true, true, true, true], true)


func play(t: float, _delta: float) -> void:
	var n := int((t + 0.02) / BEAT) if t > 0.0 else 0
	if n != done and n <= 8:
		done = n
		_beat(n)
	steps(t, _delta)
	for a: Actor in cast.values():
		a.moods().fall = 0.95 if a.air else 0.0
		a.moods().oops = false
	at = key(t, [[0.0, Vector3(2.6, 2.1, -64.6)], [0.95, Vector3(3.3, 2.3, -65.0)], [2.6, Vector3(13.0, 6.5, -70.5)], [4.62, Vector3(21.0, 8.8, -73.0)], [9.4, Vector3(23.5, 10.2, -75.5)]])
	aim = key(t, [[0.0, Vector3(-0.2, 2.3, -60.0)], [0.95, Vector3(-0.1, 2.35, -60.2)], [2.6, Vector3(1.5, 2.4, -48.0)], [4.62, Vector3(-12.0, 5.2, -46.0)], [9.4, Vector3(-14.0, 7.0, -45.5)]])
	zoom = key(t, [[0.0, 56.0], [4.62, 50.0]])
	quick = 5.0
	turns = 5.0
	hand = 0.7
