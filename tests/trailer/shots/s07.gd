extends "res://tests/trailer/shot.gd"
## The Willow, a house with a garden that swims. Somebody waves from up there.

const FROM := Vector3(-14, 0, -92)
const HEADING := 0.55
const DECK := WillowModel.DECK_Y
var ship: Ship


func _init() -> void:
	seconds = 5.0
	still = 2.4
	warm = 60
	part = 0.647


func build() -> void:
	s.bay(2)
	ship = world.shipyard._new_ship(41, FROM, HEADING, Ship.WILLOW)
	ship.title = "Willow"
	ship.look_finished()
	world.shipyard.set_physics_process(false)
	var cabin := ship.cabin
	for edge: Array in [["window", Vector3i(0, 1, 2)], ["round_window", Vector3i(2, 1, 2)], ["round_window", Vector3i(0, 2, 2)], ["window", Vector3i(2, 2, 2)],
			["window", Vector3i(0, 1, 3)], ["door", Vector3i(1, 1, 3)], ["door", Vector3i(0, 2, 3)], ["wall", Vector3i(1, 2, 3)], ["wall", Vector3i(0, 3, 3)], ["round_window", Vector3i(1, 3, 3)]]:
		_check(cabin, edge[0], edge[1], Vector3.ZERO, 0.0)
		cabin.add(edge[0], edge[1], Vector3.ZERO, 0.0, {"open": true} if edge[0] == "door" else {})
	for top: Array in [["roof", Vector3i(0, 1, 1)], ["skylight", Vector3i(1, 1, 1)], ["roof", Vector3i(0, 2, 1)], ["roof", Vector3i(1, 2, 1)]]:
		_check(cabin, top[0], top[1], Vector3.ZERO, 0.0)
		cabin.add(top[0], top[1], Vector3.ZERO, 0.0)
	for thing: Array in [["sofa", Vector3(0.55, DECK, 0.45), PI], ["lamp", Vector3(-1.4, DECK, -0.35), 0.0, {"on": true}], ["lamp", Vector3(1.35, DECK, 2.55), 0.0, {"on": true}], ["bed", Vector3(-0.5, DECK, 2.0), PI / 2],
			["pot_group", Vector3(1.05, DECK, -1.45), -0.4, {"look": 0}], ["hanging_pot", Vector3(1.3, DECK, -2.35), 0.3, {"look": 0}], ["pot_group", Vector3(-1.05, DECK, -1.5), 0.4, {"look": 1}],
			["pot", Vector3(-1.3, DECK, -2.4), 0.0, {"flower": "sunflower"}], ["deck_lanterns", Vector3(0.0, DECK, -1.7), 0.4]]:
		_check(cabin, thing[0], Vector3i(-1, -1, 0), thing[1], thing[2])
		cabin.add(thing[0], Vector3i(-1, -1, 0), thing[1], thing[2], thing[3] if thing.size() > 3 else {})
	ship.lamp = true
	ship.look_finished()
	s.crew(ship, {"otter": 0, "sheep": 5})
	s.aboard(ship, "fox", 4, Vector3(1.05, DECK, -0.28), -PI * 0.5)


## Only what a player could build aboard.
func _check(cabin: Cabin, kind: String, cell: Vector3i, at: Vector3, yaw: float) -> void:
	var why := cabin.why_not(kind, cell, at, yaw)
	if why:
		print("REFUSED  %s %s %s: %s" % [kind, cell, at, why])


func play(t: float, _delta: float) -> void:
	var way := Vector3(-sin(HEADING), 0, -cos(HEADING))
	var at := FROM + way * 3.4 * t
	at.y = Ocean.height(at.x, at.z)
	ship.global_position = at
	ship.motion = way * 3.4
	world.players[5].yaw = HEADING
	world.players[3].yaw = s.toward(world.players[3].global_position, look(t)[0])
	world.players[2].yaw = s.toward(world.players[2].global_position, look(t)[0])
	if is_equal_approx(t, 1.4):
		s.gesture(world.players[2], Gestures.WAVE)


func look(t: float) -> Array:
	var way := Vector3(-sin(HEADING), 0, -cos(HEADING))
	var side := way.cross(Vector3.UP)
	var at := FROM + way * (3.4 * t)
	return [at - way * lerpf(3.6, 4.8, t / 5.0) + side * 7.4 + Vector3.UP * 1.85, at + way * 0.3 + Vector3.UP * 2.0, 50.0]
