extends "res://tests/trailer/shot.gd"
## Evening on the sea floor: the Coconut glides over the glass home, lamps on, friends at the table.

const C := Vector3i(50, -6, -10)
const WAY := Vector3(0.87, 0, 0.49)
const HEADING := -2.085
var ship: Ship
var next := 1


func _init() -> void:
	seconds = 6.0
	still = 3.0
	warm = 40
	part = 0.70


func put(kind: String, c: Vector3i, dir := 0, data := {}) -> void:
	_check(kind, c, dir, Vector3.ZERO, 0.0)
	base._add(next, kind, c, dir, Vector3.ZERO, 0.0, data, false)
	next += 1


## Only what a player could build here.
func _check(kind: String, c: Vector3i, dir: int, at: Vector3, yaw: float) -> void:
	var why := base.why_not(kind, c, dir, at, yaw)
	if why:
		print("REFUSED  %s %s %s: %s" % [kind, c, at, why])


func prop(kind: String, at: Vector3, yaw := 0.0, data := {}) -> int:
	_check(kind, Vector3i.ZERO, 0, at, yaw)
	base._add(next, kind, Vector3i.ZERO, 0, at, yaw, data, false)
	next += 1
	return next - 1


func build() -> void:
	put("big_dome", C)
	for x: int in [2, 3, 4]:
		put("pod", C + Vector3i(x, 0, 0))
	put("pod", C + Vector3i(4, 0, 1))
	put("pod", C + Vector3i(-2, 0, 0))
	put("pod", C + Vector3i(-3, 0, 0))
	put("pod", C + Vector3i(-3, 1, 0), 0, {"ladder": 1})
	put("bubble_window", C + Vector3i(0, 0, 1), 1)
	put("bubble_window", C + Vector3i(4, 0, 1), 1)
	put("sea_door", C + Vector3i(-3, 0, 0), 1)
	var o := Pieces.center(C)
	prop("dinner_table", o + Vector3(1.6, 0, 1.6))
	for i in 4:
		var a := i * PI / 2.0
		prop("chair", o + Vector3(1.6 + sin(a) * 1.42, 0, 1.6 + cos(a) * 1.42), a)
	prop("sofa", o + Vector3(2.6, 0, -2.6), -PI / 4)
	prop("petal_lamp", o + Vector3(-2.7, 0, 1.4))
	prop("cafe_lantern", o + Vector3(-0.6, 0, 3.6))
	prop("jelly_lamp", o + Vector3(0.2, 0, -3.5))
	prop("kitchen", o + Vector3(-2.4, 0, -2.75), PI / 4)
	for i in 5:
		prop("home_lantern", s.ground(o.x - 10.0 + i * 1.7 + 8.3 * int(i > 2), o.z + 6.6 + sin(i * 1.3) * 0.8))
	base.power.rebuild()
	var seats := {"sheep": 1, "dragon": 3}
	for who: String in seats:
		var a: float = seats[who] * PI / 2.0
		var at := o + Vector3(1.6 + sin(a) * 1.42, 0.12, 1.6 + cos(a) * 1.42)
		var p: Player = s.friend(who, at, a)
		p.sitting = true
	ship = world.shipyard._new_ship(42, _on(0.0), HEADING, Ship.COCONUT)
	ship.title = "Coconut"
	ship.diving = true
	ship.look_finished()
	s.crew(ship, {"fox": 0, "otter": 1})
	world.shipyard.set_physics_process(false)


func _on(t: float) -> Vector3:
	return Pieces.center(C) + Vector3(-9.2, 5.9, 1.4) + WAY * 1.1 * t


func play(t: float, _delta: float) -> void:
	ship.global_position = _on(t)
	ship.motion = WAY * 1.1
	for id in [2, 3]:
		world.players[id].yaw = HEADING


func look(t: float) -> Array:
	var o := Pieces.center(C)
	return [o + Vector3(7.5 - 0.2 * t, 3.8, 11.0), o + Vector3(-0.2, 3.0, 0), 62.0]
