class_name Greenhouse
## A little glasshouse with two warm beds. It is a planter with walls: the same six
## places, three down each side of the path, and the same keys, saving and host checks.
## Inside it is warm in every season, no rain falls and cocoa grows at its proper pace.

const KIND := "greenhouse"
const SIZE := Vector3(2.2, 2.42, 3.0)
const HALF_W := 1.1
const HALF_L := 1.5
const EAVE := 1.48               # where the glass walls round over into the roof
const RIDGE := 2.28              # top of the arched roof, under the finial
const BED_X := 0.75              # middle of each bed, from the path
const BED_W := 0.5
const BED_FROM := -0.92          # the beds run from near the door to the shelf
const BED_TO := 1.02
const BED_TOP := 0.5
const SOIL := 0.43               # soil sits a little below the rim of the bed
const ROW := [-0.6, 0.05, 0.7]   # the three places along each bed
const DOOR_HALF := 0.45          # half the doorway, wider than a player
const DOOR_SPRING := 1.5         # where the round top of the door starts
const COCOA_COLD := 0.25         # how fast cocoa grows away from glass
const COLD_WORDS := "Cocoa wants the warmth of a greenhouse"
const PIECES := {
	"greenhouse": {"name": "Greenhouse", "tab": "Garden", "slot": "free", "cost": {"plank": 6, "glass": 10}, "size": SIZE, "dry": true,
		"about": "Two warm beds under glass. Grows at full pace in every season, and cocoa loves it"},
}
const IDEAS := {
	"greenhouse": {"name": "Greenhouse", "price": 120, "needs": "flowers", "branch": "Garden", "card": Vector2i(3, 0), "pieces": ["greenhouse"]},
}

## Standing greenhouses for each base, found again whenever pieces come or go.
static var _standing := {}


## Where a place sits, from the middle of the greenhouse. 0-2 left bed, 3-5 right.
static func center(slot: int) -> Vector3:
	return Vector3(-BED_X if slot < 3 else BED_X, SOIL, ROW[slot % 3])


static func nearest(here: Vector3) -> int:
	var best := 0
	for i in 3:
		if absf(here.z - ROW[i]) < absf(here.z - ROW[best]):
			best = i
	return best + (0 if here.x < 0.0 else 3)


## Is this spot over a bed, rather than the path, the glass or the door?
static func on_bed(local: Vector3) -> bool:
	return absf(absf(local.x) - BED_X) < BED_W * 0.5 + 0.05 and local.z > BED_FROM - 0.05 and local.z < BED_TO + 0.05 and local.y < BED_TOP + 0.9


## Height of the glass roof over a point across the greenhouse, from its floor.
static func roof_height(across: float) -> float:
	var t := clampf(absf(across) / HALF_W, 0.0, 1.0)
	return EAVE + (RIDGE - EAVE) * sqrt(1.0 - t * t)


static func standing(base: Base) -> Array:
	var key := base.get_instance_id()
	var seen: Array = _standing.get(key, [-1, -1, []])
	var stamp: Array[int] = [base.pieces.size(), base._next_id]
	var fresh: bool = seen[0] == stamp[0] and seen[1] == stamp[1]
	if fresh:
		for p: Base.Piece in seen[2]:
			if base.pieces.get(p.id) != p:
				fresh = false
				break
	if not fresh:
		var found: Array = []
		for p: Base.Piece in base.pieces.values():
			if p.kind == KIND:
				found.append(p)
		seen = [stamp[0], stamp[1], found]
		_standing[key] = seen
	return seen[2]


static func local_of(p: Base.Piece, at: Vector3) -> Vector3:
	return (at - p.pos).rotated(Vector3.UP, -p.yaw)


## The greenhouse this point is inside of, or null.
static func around(base: Base, at: Vector3) -> Base.Piece:
	if base == null:
		return null
	for p: Base.Piece in standing(base):
		var l := local_of(p, at)
		if absf(l.x) < HALF_W and absf(l.z) < HALF_L and l.y > -0.6 and l.y < roof_height(l.x):
			return p
	return null


static func covers(base: Base, at: Vector3) -> bool:
	return around(base, at) != null


## Where rain falling at this map spot stops on a greenhouse roof, -INF if none is
## over it. `grow` widens each roof a little so no drop slips inside by the walls.
static func rain_stop(near: Array, x: float, z: float, grow := 0.5) -> float:
	var top := -INF
	for p: Base.Piece in near:
		var l := local_of(p, Vector3(x, p.pos.y, z))
		if absf(l.x) < HALF_W + grow and absf(l.z) < HALF_L + grow:
			top = maxf(top, p.pos.y + roof_height(l.x))
	return top


## Greenhouses within `reach` of a point, for the rain map.
static func near(base: Base, at: Vector3, reach: float) -> Array:
	var out: Array = []
	for p: Base.Piece in standing(base):
		if absf(p.pos.x - at.x) < reach + 2.0 and absf(p.pos.z - at.z) < reach + 2.0:
			out.append(p)
	return out


## Cocoa only keeps its pace under glass. Elsewhere it creeps along.
static func pace(crop: String, glass: bool) -> float:
	return COCOA_COLD if crop == Smores.CROP and not glass else 1.0


## Is this bed under glass: a greenhouse, or a skylight with sun coming through?
static func glass_over(base: Base, p: Base.Piece) -> bool:
	if p.kind == KIND:
		return true
	if base.is_wet(p.pos + Garden.WET_OFFSET) or base.is_dark(p.pos):
		return false
	return base.under_sky(p.pos) and Seasons.roofed(base, p.pos)


## A second line under the bed hint when cocoa is out in the cold.
static func note(base: Base, p: Base.Piece, crop: String) -> String:
	if crop != Smores.CROP or glass_over(base, p):
		return ""
	return "\n" + COLD_WORDS


## Where the door is, for reach checks.
static func door_point(p: Base.Piece) -> Vector3:
	return p.pos + Vector3(0, 1.0, -HALF_L).rotated(Vector3.UP, p.yaw)


static func is_door(p: Base.Piece, at: Vector3) -> bool:
	var l := local_of(p, at)
	return l.z < -HALF_L + 0.3 and absf(l.x) < DOOR_HALF + 0.1 and l.y < DOOR_SPRING + DOOR_HALF + 0.1


## The host opens or closes the door. Anyone close enough may.
static func toggle_door(base: Base, p: Base.Piece, who: Player) -> String:
	var reach := Hands.ARM + (0.25 if not who.local else 0.0)
	if who.eye().distance_squared_to(door_point(p)) > reach * reach:
		return "Move closer"
	p.data["open"] = not p.data.get("open", false)
	base._tell(p)
	return ""


## Taking it down gives back what grows in its beds: a seed for each young plant,
## the harvest of each ripe one. Nothing planted is lost.
static func add_plants(p: Base.Piece, cost: Dictionary) -> void:
	for plot: Dictionary in p.data.get("plots", []):
		var crop: String = plot.get("crop", "")
		if not Items.CROPS.has(crop):
			continue
		var got := Garden.loot(plot) if float(plot.get("grown", 0.0)) >= 1.0 else {}
		if got.is_empty():
			var seed_item := Items.seed_of(crop)
			if not seed_item.is_empty():
				got[seed_item] = 1
		for item: String in got:
			cost[item] = int(cost.get(item, 0)) + int(got[item])
