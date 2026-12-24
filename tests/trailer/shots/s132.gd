extends "res://tests/trailer/shot.gd"
## Not for the film: the Coconut as a diver sees it. By night with the lamp on, by day, and in the deep.

const C := Vector3(40.0, -9.0, 20.0)
var ship: Ship


func _init() -> void:
	still = 1.0
	part = 0.80
	runs_up = 40
	path = [[0.0, C + Vector3(2.6, 0.2, -10.5), C + Vector3(0.0, -0.2, -2.0), 55.0]]


func build() -> void:
	ship = world.shipyard._new_ship(42, C, 0.0, Ship.COCONUT)
	ship.title = "Coconut"
	ship.diving = true
	ship.lamp = part > 0.6
	ship.look_finished()
	s.crew(ship, {"fox": 0, "otter": 1})
	world.shipyard.set_physics_process(false)
