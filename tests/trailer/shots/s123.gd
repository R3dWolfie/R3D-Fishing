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
	s.friend("otter", Vector3(0.55, 1.31, -61.3), 0.2)
	s.friend("fox", Vector3(-0.35, 1.31, -61.4), -0.1)
	s.friend("sheep", Vector3(6.6, 1.31, -51.2), 0.3)
	s.friend("dragon", Vector3(8.0, 1.31, -51.0), -0.2)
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
	for id in [2, 3]:
		var p := who(id)
		go(p, Vector3(0.55 if id == 2 else -0.35, 1.31 + 0.10 * absf(sin(t * 5.4 + id)) * float(t > 4.6), -61.3), 0.2 if t < 0.6 else key(t, [[0.6, 0.2], [1.6, PI * 0.9]]))
		moods(p).be_glad(0.2 if t > 4.6 else 0.0)
	at = key(t, [[0.0, Vector3(2.6, 2.1, -64.6)], [2.3, Vector3(13.0, 6.5, -70.5)], [4.62, Vector3(21.0, 8.8, -73.0)], [9.4, Vector3(23.5, 10.2, -75.5)]])
	aim = key(t, [[0.0, Vector3(-0.2, 2.3, -60.0)], [2.3, Vector3(1.5, 2.4, -48.0)], [4.62, Vector3(-12.0, 5.2, -46.0)], [9.4, Vector3(-14.0, 7.0, -45.5)]])
	zoom = key(t, [[0.0, 56.0], [4.62, 50.0]])
	quick = 5.0
	turns = 5.0
	hand = 0.7
