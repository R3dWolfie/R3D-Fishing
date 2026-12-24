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
	# Everything that shines goes out again, to come on one after the other.
	for id: int in base.pieces.keys():
		if base.pieces[id].kind in ["petal_lamp", "cafe_lantern", "jelly_lamp", "home_lantern"]:
			base._remove(id)
	dark = [[4.0, "cafe_lantern", o + Vector3(12.0, 0, 0.6)], [4.0, "cafe_lantern", o + Vector3(16.2, 0, 4.6)], [5.0, "petal_lamp", o + Vector3(-2.7, 0, 1.4)], [5.0, "cafe_lantern", o + Vector3(-0.6, 0, 3.6)],
		[6.0, "jelly_lamp", o + Vector3(0.2, 0, -3.5)], [6.0, "cafe_lantern", o + Vector3(3.4, 0, 1.0)], [7.0, "cafe_lantern", o + Vector3(-8.2, 0, 0.6)], [7.0, "cafe_lantern", o + Vector3(-12.2, 0, 0.5)]]
	base.reef.ways.life._fish.hide()        # they would stand right in front of those two
	for id in [4, 5]:
		world.players[id].sitting = false


func _on(t: float) -> Vector3:
	var o := Pieces.center(C)
	var k := t / 4.6
	return o + Vector3(18.5, 5.2, 34.0).lerp(Vector3(-15.0, 7.4, -9.0), k) + Vector3(0, -0.35 * sin(k * PI), 0)


func play(t: float, _delta: float) -> void:
	var way := (_on(t + 0.05) - _on(t)).normalized()
	ship.global_position = _on(t)
	ship.rotation = Vector3(0.03 * sin(t * 1.5), atan2(-way.x, -way.z), 0.05 * sin(t * 1.1))
	ship.motion = way * 9.0
	for id in [2, 3]:
		world.players[id].yaw = ship.rotation.y
	while lit < dark.size() and t >= float(dark[lit][0]) * BEAT - 0.02:
		var row: Array = dark[lit]
		base._add(900 + lit, row[1], Vector3i.ZERO, 0, row[2], 0.0, {}, false)
		base.power.rebuild()
		lit += 1
	# From the table to the window, and paws up at the glass.
	var o := Pieces.center(C)
	var i := 0
	for id in [5, 4]:
		var p: Player = world.players[id]
		var go := clampf((t - 5.0 * BEAT - 0.12 * i) / 0.75, 0.0, 1.0)
		var from := o + Vector3(1.6 - 1.4 * i, 0.12, 1.2)
		var to := o + Vector3(-0.55 + 1.1 * i, 0.12, 3.55)
		var at_ := from.lerp(to, smoothstep(0.0, 1.0, go))
		film.go(p, at_ + Vector3(0, absf(sin(t * 11.0 + i)) * 0.22 * float(go >= 1.0), 0), lerp_angle(1.2, PI, smoothstep(0.0, 0.4, go)))
		var m := CritterMoods.of(p._critter)
		m.be_glad(0.2 if go > 0.3 else 0.0)
		m.fall = 0.9 if go >= 1.0 else 0.0
		i += 1


func look(t: float) -> Array:
	var o := Pieces.center(C)
	if t <= 0.0:
		film.at = _place(0.0)
		film.aim = _on(0.0)
		film.cut()
	film.at = _place(t)
	# At the lamps while they come, over our head with them, and round to the home.
	var home := o + Vector3(-0.4, 1.5, 1.4)
	film.aim = _on(t + 0.05).lerp(home, smoothstep(1.75, 2.7, t))
	film.zoom = film.key(t, [[0.0, 50.0], [1.7, 74.0], [2.6, 66.0], [4.6, 50.0]])
	film.tilt = film.key(t, [[0.0, 0.04], [1.7, -0.22], [2.7, 0.0]])
	film.quick = 7.0
	film.turns = 9.0
	film.hand = 0.9
	return film.look(t)


func _place(t: float) -> Vector3:
	var o := Pieces.center(C)
	return o + film.key(t, [[0.0, Vector3(6.4, 1.5, 17.5)], [2.0, Vector3(5.6, 1.7, 15.6)], [4.6, Vector3(1.4, 1.75, 9.4)]])
