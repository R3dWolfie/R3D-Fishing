class_name BayDeeds
## How far the bay has filled up. Read from what the world already keeps, apart from the number of
## fish, and anything you like doing counts: cooking, building, sailing, diving, fishing, animals, people.

## Points for each step from 0 to 6.
const NEED := [0, 1, 5, 10, 15, 20, 25]
const LAST := 6
const SERVED := [30, 120, 300, 700]         # guests, all in all, on top of the shells
const PIECES := [25, 80, 200, 450, 900, 1500]   # how much somebody has built
const KINDS := [5, 9, 13, 17, 20]           # kinds of fish landed in this world
const FISH := [10, 25, 50, 90, 150, 250, 400]      # and how many: somebody who only fishes sees it fill up too
const LAMP := 3                             # once it burns, on top of its four pieces
const ISLES_MOST := 3
const ANIMALS := [["duck_house"], ["bee_hive", "bee_house"], ["otter_den"]]


## What counts, one number for each thing. On the host.
static func parts(world: World) -> Dictionary:
	var served := 0
	for rec: Dictionary in world.cafe.places.values() + world.cafe.away:
		served = maxi(served, int(rec.served))
	var ships := {}
	for ship: Ship in world.shipyard.ships.values():
		if ship is not Tractor:
			ships[ship.kind] = true
	var people := 0
	for home: Dictionary in world.neighbours.homes.values():
		people += int(not home.get("leaving", false))
	world.neighbours.rooms.index()
	var animals := 0
	for kinds: Array in ANIMALS:
		animals += int(kinds.any(func(kind: String) -> bool: return not world.neighbours.rooms.kinds.get(kind, []).is_empty()))
	return {
		"restaurant": world.cafe.best_shells() + _past(served, SERVED),      # the best one, or thirty people are done in an evening
		"people": people,
		"building": _past(world.base.pieces.size(), PIECES),
		"ships": ships.size(),
		"light": world.goal.count() + LAMP * int(world.goal.burning),
		"animals": animals,
		"fishing": _past(world.contest.records.size(), KINDS) + _past(world.bay.fish, FISH),
		"islands": mini(world.isles.met().size(), ISLES_MOST),
	}


static func _past(n: int, marks: Array) -> int:
	return marks.filter(func(mark: int) -> bool: return n >= mark).size()


static func points(world: World) -> int:
	var sum := 0
	for n: int in parts(world).values():
		sum += n
	return sum


static func step_for(sum: int) -> int:
	var step := 0
	for i in NEED.size():
		if sum >= NEED[i]:
			step = i
	return step
