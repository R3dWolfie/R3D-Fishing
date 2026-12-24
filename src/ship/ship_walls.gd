class_name ShipWalls
extends RefCounted
## What hangs on a wall aboard: the fish clock and the season wreath. On the Willow on a wall you
## built, on either side of it. In the Coconut on the round inside of the hull, leaning as it leans
## there. The place of such a piece is the point of the wall behind its middle, all else follows from it.

const KINDS := [CosyCorner.CLOCK, CosyCorner.WREATH]
const THICK := 0.125                   # half of a wall, as at home
const GAP := 0.045                     # a flat back on a round wall stands off it a little
const STEEP := 0.62                    # higher up the hull is more ceiling than wall
const FRONT := -2.35                   # further forward the captain looks out
const WORDS := "Look at a wall"


static func hangs(kind: String) -> bool:
	return kind in KINDS


## Out of the round wall into the room, at a point of it.
static func inward(at: Vector3) -> Vector3:
	var s := Vector3(CocoHull.IN.x, CocoHull.IN.y if at.y > 0.0 else CocoHull.IN_LOW, CocoHull.IN.z)
	return -(at / s / s).normalized()


## Where a look from inside meets the round wall. INF for nowhere.
static func on_hull(from: Vector3, look: Vector3) -> Vector3:
	for high: float in [CocoHull.IN.y, CocoHull.IN_LOW]:
		var s := Vector3(CocoHull.IN.x, high, CocoHull.IN.z)
		var p := from / s
		var d := look / s
		var a := d.length_squared()
		var b := p.dot(d)
		var c := p.length_squared() - 1.0
		if c > 0.0 or a < 0.00001:
			continue
		var hit := from + look * ((-b + sqrt(maxf(0.0, b * b - a * c))) / a)
		if (hit.y >= 0.0) == (high == CocoHull.IN.y):
			return hit
	return Vector3.INF


## Is this a point of the round wall, and not a window?
static func hull_at(at: Vector3, wide := 0.0) -> bool:
	if absf(CocoHull.out_in(at) - 1.0) * 2.4 > 0.12 or at.y < CocoHull.FLOOR + 0.08:
		return false
	for w: Array in CocoHull.WINDOWS:
		if at.distance_to(w[0]) < float(w[2]) + 0.06 + wide:
			return false
	return true


## How it hangs there, its foot at zero like every piece.
static func stand(plan: ShipRoom, kind: String, at: Vector3, yaw: float) -> Transform3D:
	var size: Vector3 = Pieces.LIST[kind].size
	var turn := Basis(Vector3.UP, yaw)
	var off := size.z * 0.5
	if plan.round:
		var n := inward(at)
		turn = Basis(Vector3.UP, atan2(n.x, n.z)) * Basis(Vector3.RIGHT, -asin(clampf(n.y, -1.0, 1.0)))
		off += GAP
	return Transform3D(turn, at + turn.z * off - turn.y * size.y * 0.5)


## The wall on the Willow that point belongs to, null for none. `out` is the way the piece looks.
static func wall_at(cabin: Cabin, at: Vector3, out: Vector3, half := Vector2.ZERO) -> Cabin.Room:
	for room: Cabin.Room in cabin.rooms.values():
		if room.kind != "wall":
			continue
		var turn := Basis(Vector3.UP, Cabin.edge_yaw(room.slot))
		var d := turn.inverse() * (at - Cabin.edge_mid(room.slot))
		if absf(absf(d.z) - THICK) < 0.03 and absf(d.x) + half.x < Cabin.CELL * 0.5 + 0.02 and d.y - half.y > 0.05 and d.y + half.y < Cabin.TALL - 0.02 and out.dot(turn.z * signf(d.z)) > 0.99:
			return room
	return null


## Where it would go from this look: pos, yaw and why not.
static func plan(cabin: Cabin, kind: String, from: Vector3, look: Vector3) -> Dictionary:
	var out := {"slot": Vector3i(-1, -1, 0), "pos": Vector3.ZERO, "yaw": 0.0, "why": WORDS, "seen": false}
	var size: Vector3 = Pieces.LIST[kind].size
	if cabin.plan.round:
		var hit := on_hull(from, look)
		if not hit.is_finite() or hit.y < CocoHull.FLOOR + 0.05 or hit.distance_to(from) > Cabin.REACH:
			return out
		out.pos = hit
		var n := inward(hit)
		out.yaw = atan2(n.x, n.z)
	else:
		var seen: Array = cabin.aimed(from, look, Cabin.REACH)
		var wall: Cabin.Room = cabin.rooms.get(seen[0])
		if wall == null or wall.kind != "wall":
			return out
		var turn := Basis(Vector3.UP, Cabin.edge_yaw(wall.slot))
		var mid := Cabin.edge_mid(wall.slot)
		var side := signf((turn.inverse() * (from - mid)).z)
		var d := turn.inverse() * (from + look * float(seen[1]) - mid)
		var most := Cabin.CELL * 0.5 - size.x * 0.5
		d.x = clampf(snappedf(d.x, 0.1), -most, most)
		d.y = clampf(snappedf(d.y, 0.1), size.y * 0.5 + 0.1, Cabin.TALL - size.y * 0.5 - 0.06)
		out.pos = mid + turn * Vector3(d.x, d.y, side * THICK)
		var face := turn.z * side
		out.yaw = atan2(face.x, face.z)
	out.seen = true
	out.why = cabin.why_not(kind, out.slot, out.pos, out.yaw)
	return out


## Why it can't hang there, the same on the host. "" when it can.
static func why_not(cabin: Cabin, kind: String, at: Vector3, yaw: float) -> String:
	if not at.is_finite() or not is_finite(yaw):
		return WORDS
	var size: Vector3 = Pieces.LIST[kind].size
	var half := maxf(size.x, size.y) * 0.5
	if cabin.plan.round:
		if at.z < FRONT:
			return "Leave the captain some room"
		if at.y - half < CocoHull.FLOOR + 0.12:
			return "A little higher up"
		if not hull_at(at):
			return "Not over a window" if absf(CocoHull.out_in(at) - 1.0) < 0.05 else WORDS
		if not hull_at(at, half - 0.05):
			return "Too close to the window"
		if absf(inward(at).y) > STEEP:
			return "A little further down"
	elif wall_at(cabin, at, Basis(Vector3.UP, yaw).z, Vector2(size.x, size.y) * 0.5) == null:
		return "Needs room on a wall"
	var middle := stand(cabin.plan, kind, at, yaw) * Vector3(0, size.y * 0.5, 0)
	for room: Cabin.Room in cabin.rooms.values():
		if room.kind == CosyCorner.LIGHTS or room.kind in Cabin.EDGES or room.kind in Cabin.TOPS:
			continue
		if hangs(room.kind):
			var other: Vector3 = Pieces.LIST[room.kind].size
			if room.pos.distance_to(at) < half + maxf(other.x, other.y) * 0.5 and inward_of(cabin, room).dot(Basis(Vector3.UP, yaw).z if not cabin.plan.round else inward(at)) > 0.0:
				return "The %s is in the way" % Pieces.LIST[room.kind].name.to_lower()
			continue
		var box: Array = cabin._box(room)
		var d := ((box[0] as Transform3D).affine_inverse() * middle).abs() - (box[1] as Vector3)
		if maxf(d.x, maxf(d.y, d.z)) < 0.10:
			return "The %s is in the way" % Pieces.LIST[room.kind].name.to_lower()
	return ""


static func inward_of(cabin: Cabin, room: Cabin.Room) -> Vector3:
	return inward(room.pos) if cabin.plan.round else Basis(Vector3.UP, room.yaw).z


## What hangs on this wall, null for nothing: that has to come down first.
static func on(cabin: Cabin, wall: Cabin.Room) -> Cabin.Room:
	for room: Cabin.Room in cabin.rooms.values():
		if hangs(room.kind) and wall_at(cabin, room.pos, Basis(Vector3.UP, room.yaw).z) == wall:
			return room
	return null
