class_name ToyWays
extends RefCounted
## Where a toy goes and how long that takes. The host and everybody's screen use the same sums, so
## the claw is there when the tomato comes off.

const CRAB_SPEED := 0.85           # metres a second, sideways
const DIG := 2.7                   # the mole goes down, comes up in the right place
const DIG_WRONG := 5.0             # or looks out of another hole first
const SPRAY := 1.5                 # the snail turns and stretches
const SPRAY_FEET := 3.4            # and somebody's feet come first
const STEPS := [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9]
const CLEAR := 0.2                 # so far its arm stays from the other plants, if it can
const AWAY := 0.7                  # how far off a bed's edge the crab's middle stays


## Where the crab stands to reach this place: along the side of the bed it lives on, a step to the
## left or right when a tall plant would be in the way of its arm.
static func stand(p: Base.Piece, bed: Base.Piece, slot: int) -> Vector3:
	var half: Vector3 = Pieces.LIST[bed.kind].size * 0.5
	var home := (p.pos - bed.pos).rotated(Vector3.UP, -bed.yaw)
	var place := Garden.center(slot, bed.kind)
	var along := absf(home.z) - half.z >= absf(home.x) - half.x           # it lives on a long side
	var out := Vector3(0, 0, signf(home.z) * maxf(half.z + AWAY, minf(absf(home.z), half.z + 0.8))) if along else Vector3(signf(home.x) * maxf(half.x + AWAY, minf(absf(home.x), half.x + 0.8)), 0, 0)
	var side := Vector3.RIGHT if along else Vector3.BACK
	var most := (half.x if along else half.z) + 0.15
	var best := out
	var room := -1.0
	for step: float in STEPS:
		var at := out + side * clampf(place.dot(side) + step, -most, most)
		var free := _free(bed, slot, at, place)
		if free > room + 0.02:
			best = at
			room = free
		if room >= CLEAR:
			break
	var there := bed.pos + best.rotated(Vector3.UP, bed.yaw)
	there.y = p.pos.y
	return there


## How far the nearest tall plant is from its arm when it stands here, seen from above.
static func _free(bed: Base.Piece, slot: int, from: Vector3, to: Vector3) -> float:
	var way := Vector2(to.x - from.x, to.z - from.z)
	var ahead := sqrt(maxf(0.04, way.length_squared() - ToyLooks.SHOULDER.x * ToyLooks.SHOULDER.x))
	var yaw := facing(from, to) - atan2(ToyLooks.SHOULDER.x, ahead)
	var claw := from + Basis(Vector3.UP, yaw) * Vector3(ToyLooks.SHOULDER.x, 0, ToyLooks.SHOULDER.z)
	var room := CLEAR
	var plots: Array = bed.data.get("plots", [])
	for i in plots.size():
		if i == slot or not plots[i].has("crop") or float(plots[i].get("grown", 0.0)) < 0.35:
			continue
		var other := Garden.center(i, bed.kind)
		var near := Geometry2D.get_closest_point_to_segment(Vector2(other.x, other.z), Vector2(claw.x, claw.z), Vector2(to.x, to.z))
		room = minf(room, near.distance_to(Vector2(other.x, other.z)))
	return room


## Where the mole looks out by mistake: another free place, or a gap between two plants.
static func wrong_hole(bed: Base.Piece, slot: int, turn: int) -> Vector3:
	var plots: Array = bed.data.get("plots", [])
	for i in plots.size():
		var other := (slot + 1 + turn + i) % plots.size()
		if other != slot and not plots[other].has("crop") and not plots[other].get("weed", false):
			return Garden.at(bed, other)
	var side := 1 if slot % 3 < 2 else -1
	return (Garden.at(bed, slot) + Garden.at(bed, slot + side)) * 0.5


## Turned towards a spot on the ground, from here.
static func facing(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)
