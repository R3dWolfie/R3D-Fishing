class_name ShipRoom
extends RefCounted
## What Cabin has to know about the room of a ship: how high its floor is, where a thing may
## stand, what has to stay free, and how much fits. The Willow has its open deck with a little
## grid for walls and roofs. The Coconut is one round room, its hull is wall and roof.

var floor_y := WillowModel.DECK_Y
var most := Cabin.MOST
var grid := true                      # walls and roofs can be built
var round := false                    # the wall is the round inside of the hull
var words := "Look at the deck"
## Places that have to stay free: [middle, half size, what to say].
var spared: Array = []

static var _willow: ShipRoom
static var _coconut: ShipRoom


static func of(kind: String) -> ShipRoom:
	if kind == Ship.COCONUT:
		if _coconut == null:
			_coconut = ShipRoom.new()
			_coconut.floor_y = CocoHull.FLOOR
			_coconut.most = 60
			_coconut.grid = false
			_coconut.round = true
			_coconut.words = "Look at the floor"
			_coconut.spared = [
				[Vector3(0, 0, -2.95), Vector3(0.72, 0, 0.80), "Leave the captain some room"],
				[Vector3(-1.16, 0, -2.02), Vector3(0.34, 0, 0.34), "Leave the seat free"],
				[Vector3(1.16, 0, -2.02), Vector3(0.34, 0, 0.34), "Leave the seat free"],
				[Vector3(CocoHull.POOL.x, 0, CocoHull.POOL.y + 0.1), Vector3(1.16, 0, 1.32), "Leave the pool free"],
				[Vector3(CocoHull.LADDER.x - 0.12, 0, CocoHull.LADDER.y - 0.05), Vector3(0.46, 0, 0.36), "Leave the ladder free"],
			]
		return _coconut
	if _willow == null:
		_willow = ShipRoom.new()
		_willow.spared = [[Vector3(0, 0, WillowModel.BENCH_Z), Vector3(1.3, 0, 0.3), "Leave the bench free"]]
	return _willow


## Why something this big can't stand here, before anybody's furniture is looked at. "" when it can.
func why_not(pos: Vector3, yaw: float, half: Vector3) -> String:
	var turn := Basis(Vector3.UP, yaw)
	for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		var p := pos + turn * (corner * Vector3(half.x, 0, half.z))
		if round:
			# The wall bends out over the floor and in again higher up, so look at both ends of it.
			if CocoHull.out_in(p, 0.02) > 1.0:
				return "The wall is in the way"
			if CocoHull.out_in(p + Vector3.UP * half.y * 2.0, 0.03) > 1.0:
				return "It's too tall to stand there"
		elif p.z < WillowModel.DECK.x + 0.08 or p.z > WillowModel.STERN - 0.05 or absf(p.x) > WillowModel.deck_half(p.z) - 0.04:
			return "Keep it on the boards"
	for place: Array in spared:
		if Base._overlap(pos, yaw, half, place[0], 0.0, place[1]):
			return place[2]
	return ""


## Somewhere we can stand, for getting out of a bed.
func stands(at: Vector3) -> bool:
	if round:
		if CocoWalk.hold(at).distance_to(at) > 0.02 or Vector2(at.x, at.z).distance_to(CocoHull.POOL) < CocoHull.RIM:
			return false
		return true
	return absf(at.x) < WillowModel.deck_half(at.z) - 0.2 and at.z > WillowModel.DECK.x and at.z < WillowModel.STERN
