extends RefCounted
## A restaurant on the Willow's deck for the tests and the pictures.

const Y := WillowModel.DECK_Y
const OPEN := Vector3i(-1, -1, 0)

## An open deck under the awning: two tables, a stove, the pass along one side.
const DECK := [
	["cafe_sign", Vector3(0.92, Y, -2.32), 0.0], ["stove", Vector3(0.58, Y, 2.14), PI], ["cafe_pass", Vector3(-1.38, Y, 1.05), PI / 2],
	["table", Vector3(1.05, Y, -0.30), PI / 2], ["stool", Vector3(1.05, Y, 0.80), 0.0], ["stool", Vector3(0.22, Y, -0.45), 0.0], ["stool", Vector3(1.05, Y, -1.40), 0.0],
	["table", Vector3(-1.10, Y, -1.30), PI / 2], ["stool", Vector3(-1.05, Y, -2.38), 0.0], ["stool", Vector3(-0.28, Y, -1.45), 0.0],
	["candle", Vector3(-1.10, Y + 0.776, -1.0), 0.0],
]
## Rooms with a roof over the back half, a window table inside and one more on the porch side.
const ROOMS := [
	["cafe_sign", Vector3(0.92, Y, -2.32), 0.0], ["table", Vector3(-1.02, Y, -1.66), PI / 2], ["stool", Vector3(-0.22, Y, -1.45), 0.0], ["stool", Vector3(-0.22, Y, -2.10), 0.0],
	["table", Vector3(-1.08, Y, 0.45), PI / 2], ["chair", Vector3(-1.08, Y, 1.62), 0.0], ["stool", Vector3(-0.26, Y, 0.40), 0.0],
	["stove", Vector3(0.55, Y, 2.14), PI], ["lamp", Vector3(1.40, Y, 0.95), 0.0],
]
const WALLS := [["window", Vector3i(0, 1, 2)], ["round_window", Vector3i(2, 1, 2)], ["round_window", Vector3i(0, 2, 2)], ["window", Vector3i(2, 2, 2)],
	["door", Vector3i(1, 1, 3)], ["window", Vector3i(0, 1, 3)]]


static func furnish(ship: Ship, list: Array) -> Dictionary:
	var out := {}
	for row: Array in list:
		var why := ship.cabin.why_not(row[0], OPEN, row[1], row[2])
		if not why.is_empty() and not why.contains("earns this"):
			print("  can't put the ", row[0], " there: ", why)
		var room := ship.cabin.add(row[0], OPEN, row[1], row[2], {})
		if not out.has(row[0]):
			out[row[0]] = room.id
	return out


static func walls(ship: Ship) -> void:
	for edge: Array in WALLS:
		ship.cabin.add(edge[0], edge[1], Vector3.ZERO, 0.0, {})
	for top: Array in [["roof", Vector3i(0, 1, 1)], ["roof", Vector3i(1, 1, 1)], ["roof", Vector3i(0, 2, 1)], ["skylight", Vector3i(1, 2, 1)]]:
		ship.cabin.add(top[0], top[1], Vector3.ZERO, 0.0, {})


## Deep and open water off an island, facing it, about `far` metres from its middle.
static func off_isle(world: World, who: String, far := 62.0) -> Array:
	for site: IsleSite in world.isles.sites.values():
		if IsleStories.PEOPLE[site.index].id != who:
			continue
		for more: float in [0.0, 6.0, 12.0, 18.0]:
			for i in 16:
				var out := Vector2.from_angle(TAU * i / 16.0)
				var at := site.center + out * (far + more)
				if at.length() < SeaMap.EDGE - 60.0 and _open(world, at, 16.0):
					return [Vector3(at.x, 0, at.y), atan2(out.x, out.y) + 0.9]
	return []


static func _open(world: World, at: Vector2, wide: float) -> bool:
	for i in 12:
		for r: float in [0.0, wide * 0.5, wide]:
			var p := at + Vector2.from_angle(TAU * i / 12.0) * r
			if world.terrain.height(p.x, p.y) > -1.6:
				return false
	return true


static func open_sea(world: World) -> Vector3:
	for i in 60:
		var at := Vector2.from_angle(i * 2.4) * (190.0 + 3.5 * i)
		if CafeSeafolk.region(world, Vector3(at.x, 0, at.y)) == CafeSeafolk.SEA and _open(world, at, 46.0):
			return Vector3(at.x, 0, at.y)
	return Vector3.INF
