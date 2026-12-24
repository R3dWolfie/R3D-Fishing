extends RefCounted
## The Willow with a house and a garden on it, as in shot 07.

const DECK := WillowModel.DECK_Y


static func launch(s: Node, from: Vector3, heading: float) -> Ship:
	var ship: Ship = s.world.shipyard._new_ship(41, from, heading, Ship.WILLOW)
	ship.title = "Willow"
	ship.look_finished()
	s.world.shipyard.set_physics_process(false)
	var cabin := ship.cabin
	for edge: Array in [["window", Vector3i(0, 1, 2)], ["round_window", Vector3i(2, 1, 2)], ["round_window", Vector3i(0, 2, 2)], ["window", Vector3i(2, 2, 2)],
			["window", Vector3i(0, 1, 3)], ["door", Vector3i(1, 1, 3)], ["door", Vector3i(0, 2, 3)], ["wall", Vector3i(1, 2, 3)], ["wall", Vector3i(0, 3, 3)], ["round_window", Vector3i(1, 3, 3)]]:
		cabin.add(edge[0], edge[1], Vector3.ZERO, 0.0, {"open": true} if edge[0] == "door" else {})
	for top: Array in [["roof", Vector3i(0, 1, 1)], ["skylight", Vector3i(1, 1, 1)], ["roof", Vector3i(0, 2, 1)], ["roof", Vector3i(1, 2, 1)]]:
		cabin.add(top[0], top[1], Vector3.ZERO, 0.0)
	for thing: Array in [["sofa", Vector3(0.55, DECK, 0.45), PI], ["lamp", Vector3(-1.4, DECK, -0.35), 0.0, {"on": true}], ["lamp", Vector3(1.35, DECK, 2.55), 0.0, {"on": true}], ["bed", Vector3(-0.5, DECK, 2.0), PI / 2],
			["pot_group", Vector3(1.05, DECK, -1.45), -0.4, {"look": 0}], ["hanging_pot", Vector3(1.3, DECK, -2.35), 0.3, {"look": 0}], ["pot_group", Vector3(-1.05, DECK, -1.5), 0.4, {"look": 1}],
			["pot", Vector3(-1.3, DECK, -2.4), 0.0, {"flower": "sunflower"}], ["deck_lanterns", Vector3(0.0, DECK, -1.7), 0.4]]:
		cabin.add(thing[0], Vector3i(-1, -1, 0), thing[1], thing[2], thing[3] if thing.size() > 3 else {})
	ship.lamp = true
	ship.look_finished()
	return ship
