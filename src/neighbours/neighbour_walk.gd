class_name NeighbourWalk
extends RefCounted
## Search only on a new errand. The plan is a short set of timed waypoints.

const LIMIT := 176
const SPEED := 1.55
const MARGIN := 0.27
const DOORSTEP := 0.75             # so far from a door or a round way somebody still stands in it
const ELBOWS := 0.8                # and so far to the side of its middle
const ROUND := ["dinner_table", CafeLoft.TABLE, CafeBelt.KIND, ScoopData.BAR]
const OFFSETS := [Vector2.ZERO, Vector2(0.86, 0.0), Vector2(-0.86, 0.0), Vector2(0.0, 0.86), Vector2(0.0, -0.86),
	Vector2(0.86, 0.86), Vector2(-0.86, 0.86), Vector2(0.86, -0.86), Vector2(-0.86, -0.86)]

var room: NeighbourRoom
var parked: Array = []             # a tractor that stands still and its trailer: [where, from, to], along it
var _standing: Dictionary = {}
var _links: Dictionary = {}
var balconies: Dictionary = {}     # piece id: CafeLoft.Up, the way round up there


func clear() -> void:
	_standing.clear()
	_links.clear()
	balconies.clear()


func stand(c: Vector3i) -> Vector3:
	if _standing.has(c):
		return _standing[c]
	for offset: Vector2 in OFFSETS:
		var at := surface(c, offset)
		if at.is_finite() and clear_at(at):
			_standing[c] = at
			return at
	_standing[c] = Vector3.INF
	return Vector3.INF


func surface(c: Vector3i, offset := Vector2.ZERO, hatch := false) -> Vector3:
	var base := room.base
	var at := Pieces.center(c) + Vector3(offset.x, 0.0, offset.y)
	for p: Base.Piece in room.kinds.get(CafeLoft.KIND, []):
		var high := p.pos.y + CafeLoft.HIGH
		var l := CafeLoft.local(p, at)
		if NeighbourRoom.cell_at(Vector3(at.x, high, at.z)).y == c.y and CafeLoft.depth(l.x, l.z) > 0.0:
			return Vector3(at.x, high, at.z)
	var floor_kind := base.kind_in(Base.key(c, 0))
	if floor_kind == "walnut_pool":
		return Vector3.INF
	if (floor_kind == "hatch" or base.is_room(c) and ReefRooms.way_down(base, c)) and not hatch and maxf(absf(offset.x), absf(offset.y)) < Pieces.HOLE + 0.14:
		return Vector3.INF
	if not base.is_room(c) and floor_kind.is_empty():
		var y := base.world.ground_at(at + Vector3.UP)
		# Every height belongs to one storey at least, so a hillside has no gaps to stop at.
		if y - at.y > 1.95 or y - at.y < -1.15 or base.world.is_rock(Vector3(at.x, y + 1.2, at.z)):
			return Vector3.INF
		at.y = y
	if not base.is_room(c) and at.y < base._still_water(at) + 0.04:
		return Vector3.INF
	if not ReefRooms.inside(base, at, 0.0, Vector3.ONE * MARGIN):
		return Vector3.INF
	return at


func clear_at(at: Vector3, ignore := 0) -> bool:
	var room_for := MARGIN
	for p: Base.Piece in room.kinds.get(CafeLoft.KIND, []):
		if not CafeLoft.clear_at(p, at, MARGIN):
			return false
		if absf(at.y - p.pos.y - CafeLoft.HIGH) < 0.4 and p.pos.distance_squared_to(at) < 20.0:
			room_for = CafeLoft.SQUEEZE
	for box: Array in parked:
		var here: Vector3 = (box[0] as Transform3D).affine_inverse() * at
		if absf(here.y) < 1.6 and absf(here.x) < Tractor.WIDE + MARGIN and here.z > float(box[1]) - MARGIN and here.z < float(box[2]) + MARGIN:
			return false
	var c := NeighbourRoom.cell_at(at)
	# Check adjacent buckets when something straddles a floor seam.
	for x in range(-1, 2):
		for z in range(-1, 2):
			for p: Base.Piece in room.free.get(c + Vector3i(x, 0, z), []):
				var info: Dictionary = Pieces.LIST[p.kind]
				if p.id == ignore or p.kind in [CafeLoft.KIND, FieldData.ROW] or info.get("flat", false) or info.get("wall_prop", false) or absf(p.pos.y - at.y) > 0.8:
					continue
				var size := Base.size_of(p.kind, p.data) * 0.5
				var local := (at - p.pos).rotated(Vector3.UP, -p.yaw)
				if p.kind in ROUND and Vector2(local.x, local.z).length() > size.x + room_for:
					continue                    # there's room at the corners of a round table
				if absf(local.x) < size.x + room_for and absf(local.z) < size.z + room_for:
					return false
	return true


## In a door, in the round way between two rooms under water, or in a glass hallway: nobody gets past
## somebody who stands there.
func in_way(at: Vector3) -> bool:
	var base := room.base
	var c := NeighbourRoom.cell_at(at)
	if ReefRooms.kind_at(base, c) == ReefHome.TUNNEL:
		return true
	var off := at - Pieces.center(c)
	for d in 4:
		var way := Vector3(Pieces.DIRS[d])
		if off.dot(way) < Pieces.CELL * 0.5 - DOORSTEP or absf(off.dot(way.cross(Vector3.UP))) > ELBOWS:
			continue
		var p := room.edge(c, d)
		if p != null and p.kind in NeighbourRoom.DOORS or base.is_room(c) and ReefRooms.join(base, c, d) in [ReefRooms.Join.PORT, ReefRooms.Join.DOOR]:
			return true
	return false


## The nearest place out of such a way, on the side of `toward`. The same place when it's fine or when there's none.
## `here`: not through the door to the other side.
func aside(at: Vector3, toward := Vector3.INF, here := false) -> Vector3:
	if not at.is_finite() or not in_way(at):
		return at
	var best := at
	var least := INF
	var c := NeighbourRoom.cell_at(at)
	for side: Vector3i in [Vector3i.ZERO] + Pieces.DIRS:
		var cell := c + side
		if side != Vector3i.ZERO and (here or _across(c, Pieces.DIRS.find(side)) < 0):
			continue
		for offset: Vector2 in OFFSETS:
			var to := surface(cell, offset * 1.08)
			if not to.is_finite() or absf(to.y - at.y) > 0.9 or in_way(to) or not clear_at(to):
				continue
			var far := to.distance_to(at) + (0.3 * to.distance_to(toward) if toward.is_finite() else 0.0)
			if far < least:
				least = far
				best = to
	return best


## Where to stand at a piece. Not where somebody of `taken` stands, then its corners will do as well.
func near_piece(p: Base.Piece, toward: Vector3, taken: Array = []) -> Vector3:
	var first := NeighbourRoom.cell_at(p.pos)
	var best := Vector3.INF
	var best_distance := INF
	var size := Base.size_of(p.kind, p.data) * 0.5
	for i in (4 if taken.is_empty() else 8):
		var dir := Vector3(Pieces.DIRS[i % 4])
		var off := dir * (Vector3(size.x, 0, size.z).dot(dir.abs()) + 0.42)
		if i > 3:
			var next := Vector3(Pieces.DIRS[(i + 1) % 4])
			off = off * 0.87 + next * (Vector3(size.x, 0, size.z).dot(next.abs()) + 0.42) * 0.87
		var to := p.pos + off.rotated(Vector3.UP, p.yaw)
		var cell := NeighbourRoom.cell_at(to)
		var at := surface(cell, Vector2(to.x - Pieces.center(cell).x, to.z - Pieces.center(cell).z))
		if at.is_finite() and clear_at(at) and (cell == first or _adjacent_open(first, cell)):
			var distance := at.distance_squared_to(toward) + (1000.0 if in_way(at) else 0.0) + (4000.0 if taken.any(func(o: Vector3) -> bool: return o.distance_to(at) < 0.62) else 0.0)
			if distance < best_distance:
				best_distance = distance
				best = at
	return best


func _adjacent_open(a: Vector3i, b: Vector3i) -> bool:
	var d := Pieces.DIRS.find(b - a)
	if d < 0:
		return false
	return _across(a, d) >= 0


func _across(c: Vector3i, d: int) -> int:
	var base := room.base
	var other := c + Pieces.DIRS[d]
	var edge := room.edge(c, d)
	if edge != null:
		if edge.kind in NeighbourRoom.DOORS:
			return edge.id
		if Pieces.role(edge.kind) in ["wall", "window", "rail", "fence"]:
			return -1
	if base.is_room(c) and not base.side_open(c, d):
		return -1
	if base.is_room(other) and not base.side_open(other, (d + 2) % 4):
		return -1
	return 0


func _level_links(c: Vector3i, d: int, at: Vector3, out: Array) -> void:
	var side := c + Pieces.DIRS[d]
	var door := _across(c, d)
	if door < 0:
		return
	var mid := Pieces.center(c) + Vector3(Pieces.DIRS[d]) * 1.5
	for other: Vector3i in [side, side + Vector3i.UP, side - Vector3i.UP]:
		if other != side and (door > 0 or room.base.is_room(c) or room.base.is_room(other)):
			continue
		var to := stand(other)
		if not to.is_finite() or absf(to.y - at.y) > 1.05 or other != side and _across(other, (d + 2) % 4) != 0:
			continue
		mid.y = (at.y + to.y) * 0.5
		var one := _local_path(c, at, mid)
		var two := _local_path(other, mid, to)
		if (one.is_empty() or two.is_empty()) and door == 0:
			# A chair stands right in the middle: go round it, nearer to one of the corners.
			var along := Vector3(Pieces.DIRS[(d + 1) % 4]) * 0.94
			for beside: Vector3 in [mid + along, mid - along]:
				one = _local_path(c, at, beside)
				two = _local_path(other, beside, to)
				if not one.is_empty() and not two.is_empty():
					break
		if one.is_empty() or two.is_empty():
			continue
		var points := PackedVector3Array()
		points.append_array(one)
		points.append_array(two)
		out.append([other, points, door, one.size() - 1])
		return


func _local_path(c: Vector3i, from: Vector3, to: Vector3, ignore := 0) -> PackedVector3Array:
	if _clear_line(from, to, ignore):
		return PackedVector3Array([to])
	# One or two side steps get around a bed without making the whole base a fine grid.
	var candidates: Array[Vector3] = []
	var one := Vector3.INF
	var two := Vector3.INF
	var best := INF
	for offset: Vector2 in OFFSETS:
		var point := surface(c, offset)
		if not point.is_finite() or not clear_at(point):
			continue
		candidates.append(point)
		if _clear_line(from, point) and _clear_line(point, to, ignore):
			var length := from.distance_to(point) + point.distance_to(to)
			if length < best:
				one = point
				best = length
	if one.is_finite():
		return PackedVector3Array([one, to])
	for first: Vector3 in candidates:
		if not _clear_line(from, first):
			continue
		for second: Vector3 in candidates:
			var length := from.distance_to(first) + first.distance_to(second) + second.distance_to(to)
			if length < best and _clear_line(first, second) and _clear_line(second, to, ignore):
				one = first
				two = second
				best = length
	return PackedVector3Array([one, two, to]) if two.is_finite() else PackedVector3Array()


func _clear_line(a: Vector3, b: Vector3, ignore := 0) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 0.58))
	for i in range(1, steps + 1):
		if not clear_at(a.lerp(b, float(i) / steps), ignore):
			return false
	return true


func _vertical(c: Vector3i, out: Array) -> void:
	var base := room.base
	var top := c + Vector3i.UP
	if (base.has_hatch(top) or ReefRooms.way_down(base, top)) and base.is_room(c) and stand(top).is_finite():
		out.append([top, PackedVector3Array([Pieces.center(c), Pieces.center(top), stand(top)]), 0])
	if ReefRooms.way_down(base, c) and base.is_room(c - Vector3i.UP) and stand(c - Vector3i.UP).is_finite():
		out.append([c - Vector3i.UP, PackedVector3Array([Pieces.center(c), Pieces.center(c - Vector3i.UP), stand(c - Vector3i.UP)]), 0])
	for d in 4:
		var way := Pieces.DIRS[d]
		var stair := base.piece_in(Base.key(c + way, 1))
		if stair != null and Pieces.role(stair.kind) == "stairs" and stair.dir == d:
			var upper := stair.cell + way + Vector3i.UP
			var at := stand(upper)
			if at.is_finite() and _across(c, d) == 0 and _across(upper, (d + 2) % 4) == 0:
				var center := Pieces.center(stair.cell)
				out.append([upper, PackedVector3Array([center - Vector3(way) * 0.7, center + Vector3(way) * 1.49 + Vector3.UP * Pieces.LEVEL, at]), 0])
		stair = base.piece_in(Base.key(c + way - Vector3i.UP, 1))
		if stair != null and Pieces.role(stair.kind) == "stairs" and stair.dir == (d + 2) % 4:
			var lower := stair.cell + way
			var at := stand(lower)
			if at.is_finite() and _across(c, d) == 0 and _across(lower, (d + 2) % 4) == 0:
				var center := Pieces.center(stair.cell)
				out.append([lower, PackedVector3Array([center - Vector3(way) * 1.49 + Vector3.UP * Pieces.LEVEL, center + Vector3(way) * 0.7, at]), 0])


func _from(c: Vector3i) -> Array:
	if _links.has(c):
		return _links[c]
	var out: Array = []
	var at := stand(c)
	if at.is_finite():
		for d in 4:
			_level_links(c, d, at, out)
		_vertical(c, out)
	_links[c] = out
	return out


func route(from: Vector3, to: Vector3, ignore := 0) -> Dictionary:
	if not from.is_finite() or not to.is_finite() or from.distance_squared_to(to) > 105.0 ** 2:
		return {}
	if room.kinds.has(CafeLoft.KIND):
		var a := CafeLoft.under(self, from)
		var b := CafeLoft.under(self, to)
		if not a.is_empty() or not b.is_empty():
			return CafeLoft.route(self, from, to, ignore, a, b)
	return _ways_on(from, to, ignore)


func _ways_on(from: Vector3, to: Vector3, ignore: int) -> Dictionary:
	var start := NeighbourRoom.cell_at(from)
	var goal := NeighbourRoom.cell_at(to)
	if goal == start:
		var local := _local_path(start, from, to, ignore)
		if not local.is_empty():
			local.insert(0, from)
			return {"points": local, "doors": {}}
	var a := stand(start)
	var b := stand(goal)
	var first := _local_path(start, from, a) if a.is_finite() else PackedVector3Array()
	if first.is_empty():
		start = _way_out(start, from)
		a = stand(start)
		if a.is_finite():
			first = PackedVector3Array([a])
	var last := _local_path(goal, b, to, ignore) if b.is_finite() else PackedVector3Array()
	if last.is_empty():
		# Close in front of something that fills its cell: straight in from the cell next door.
		for d in 4:
			var near := stand(goal + Pieces.DIRS[d]) if _across(goal, d) == 0 else Vector3.INF
			last = _local_path(goal + Pieces.DIRS[d], near, to, ignore) if near.is_finite() and absf(near.y - to.y) < 0.6 else PackedVector3Array()
			if not last.is_empty():
				goal += Pieces.DIRS[d]
				break
	if first.is_empty() or last.is_empty():
		return {}
	first.insert(0, from)
	var open: Array[Vector3i] = [start]
	var cost := {start: 0.0}
	var parent := {}
	var visited := {}
	while not open.is_empty() and visited.size() < LIMIT:
		var best := 0
		var score := INF
		for i in open.size():
			var point := open[i]
			var estimate: float = cost[point] + Vector3(point - goal).length()
			if estimate < score:
				best = i
				score = estimate
		var c := open[best]
		open.remove_at(best)
		if c == goal:
			return _assemble(c, start, parent, first, last)
		visited[c] = true
		for link: Array in _from(c):
			var next: Vector3i = link[0]
			var g: float = cost[c] + Vector3(next - c).length()
			if visited.has(next) or g >= float(cost.get(next, INF)):
				continue
			if not cost.has(next):
				open.append(next)
			cost[next] = g
			parent[next] = [c, link]
	return {}


## Somebody ended up between a stall and a saw, where nothing leads on: the nearest place they can get to.
func _way_out(c: Vector3i, from: Vector3) -> Vector3i:
	var best := c
	var gap := INF
	for d in 4:
		if _across(c, d) < 0:
			continue
		for side: Vector3i in [c + Pieces.DIRS[d], c + Pieces.DIRS[d] + Vector3i.UP, c + Pieces.DIRS[d] - Vector3i.UP]:
			var at := stand(side)
			if at.is_finite() and absf(at.y - from.y) < 1.4 and at.distance_to(from) < gap:
				gap = at.distance_to(from)
				best = side
	return best


func _assemble(c: Vector3i, start: Vector3i, parent: Dictionary, points: PackedVector3Array, last: PackedVector3Array) -> Dictionary:
	var steps: Array = []
	while c != start:
		var leg: Array = parent[c]
		steps.push_front(leg[1])
		c = leg[0]
	var doors := {}
	for leg: Array in steps:
		if leg[2] > 0:
			doors[points.size() + int(leg[3])] = leg[2]
		points.append_array(leg[1])
	points.append_array(last)
	return {"points": points, "doors": doors}
