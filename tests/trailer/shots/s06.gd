extends "res://tests/trailer/shot.gd"
## The Acorn runs along before the wind with three aboard, a kite tied to its stern.

const FROM := Vector3(-74, 0, -8)
const HEADING := 0.12
var ship: Ship


func _init() -> void:
	seconds = 5.0
	still = 2.2
	warm = 60
	part = 0.52


func build() -> void:
	s.bay(2)
	ship = world.shipyard._new_ship(40, FROM, HEADING, Ship.ACORN)
	ship.title = "Peanut"
	ship.looks = {"hull": 2, "trim": 5, "pattern": 1, "leaf": 3, "leaf_tint": 0, "figure": 1, "flag": 4, "flag_main": 5, "flag_trim": 1, "flowers": 1, "bunting": 1, "cushions": 5, "lantern": 1}
	ship.look_finished()
	world.shipyard.set_physics_process(false)
	world.play.kites._hang([91, 0, 0, 4.6, "x".sha256_text(), "Hazel", 0, 40, Kites.stern(ship)])
	s.crew(ship, {"fox": 0, "otter": 1, "dragon": 3})


func play(t: float, _delta: float) -> void:
	var way := Vector3(-sin(HEADING), 0, -cos(HEADING))
	var at := FROM + way * 6.5 * t
	at.y = Ocean.height(at.x, at.z)
	ship.global_position = at
	ship.motion = way * 6.5
	for id in [2, 3, 4]:
		world.players[id].yaw = HEADING
	if is_equal_approx(t, 1.0):
		s.gesture(world.players[2], Gestures.WAVE)


func look(t: float) -> Array:
	var way := Vector3(-sin(HEADING), 0, -cos(HEADING))
	var side := way.cross(Vector3.UP)
	var at := FROM + way * (6.5 * t + lerpf(3.9, 2.4, t / 5.0))
	return [at - side * 5.3 + Vector3.UP * 3.2, FROM + way * (6.5 * t - 0.4) + Vector3.UP * 2.0, 55.0]
