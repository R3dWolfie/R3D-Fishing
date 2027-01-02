class_name CafeWays
extends RefCounted
## How guests get here from outside. By rowing boat to the pier, to the edge of any deck by the
## water or to a beach, and then on foot. A place under the sea has its hatch, its pool or its sea
## door: the boat stops above it, and they put on a helmet and swim down. Worked out on the host when a
## guest sets out, and remembered until something is built.

const PIER_SPOTS := [-15, -16, -14, -17, -13, -18, -12, -19, -11, -20, -10]
const SEA := 46.0                 # how far out the boats come from
const ROOM := 4.4                 # between two boats that lie here
const MOST := 7                   # ways remembered for one restaurant
const SHOPS := 2                   # more places to look for with a print counter and a claw machine about
const DEEP := -0.75

var world: World
var walk: NeighbourWalk
var _known := {}                  # sign id: [layout, Array of ways]
var _site: CafeSite
var _more := 0                    # berths a restaurant with a balcony or a coffee bar needs on top: whoever works there has a boat too


func forget() -> void:
	_known.clear()


## [{kind, dock, land, sea}], the ones with a way on foot to this piece, a chair.
func of(site: CafeSite, goal: Base.Piece, layout: int) -> Array:
	var had: Array = _known.get(site.sign_piece.id, [])
	if not had.is_empty() and int(had[0]) == layout and (not had[1].is_empty() or had[2].has(goal.id)):
		return had[1]
	var tried: Dictionary = had[2] if not had.is_empty() and int(had[0]) == layout else {}
	tried[goal.id] = true
	var out: Array = []
	_site = site
	_more = CafeLoft.GUESTS + CafeLoft.STAFF if site.upstairs else 0
	# Who comes for a print or a go at the claw has a boat as well.
	for kind: String in [PrintData.COUNTER, ClawData.KIND]:
		if _more < SHOPS and world.neighbours.rooms.kinds.has(kind):
			_more += SHOPS / 2
	_more += CoffeeBar.boats(site)      # who comes just for a coffee has a boat too
	_pier(goal, out)
	if out.size() < 4 + _more:
		_decks(site, goal, out)
	if site.under:
		_hatches(site, goal, out)
		_sea_doors(site, goal, out)
	if out.is_empty():
		_beach(site, goal, out)
	if out.is_empty():
		_on_foot(goal, out)
	_known[site.sign_piece.id] = [layout, out, tried]
	return out


func _walks(from: Vector3, goal: Base.Piece) -> bool:
	return from.is_finite() and not _site.way_to(goal, from).is_empty()


## Boats at home tie up along the pier.
func _pier(goal: Base.Piece, out: Array) -> void:
	if goal.pos.distance_squared_to(Neighbours.PIER) > 83.0 ** 2:
		return
	var checked := false
	for z: int in PIER_SPOTS:
		if out.size() >= 5 + _more:
			return
		var pier := Pieces.center(Vector3i(0, 0, z))
		for side: float in [1.0, -1.0]:
			var dock := pier + Vector3(side * 2.36, -1.02, 0)
			if _near_other(dock, out) or world.base.slots.has(Base.key(NeighbourRoom.cell_at(dock + Vector3.UP), 0)):
				continue
			var sea := _from_sea(dock, Vector3(side, 0, 0), 1.0)
			if not sea.is_finite():
				continue
			# One walk from the pier tells for all of it.
			if not checked:
				if not _walks(pier, goal):
					return
				checked = true
			out.append({"kind": "pier", "dock": dock, "land": pier, "sea": sea})


func _near_other(dock: Vector3, out: Array) -> bool:
	for way: Dictionary in out:
		if dock.distance_squared_to(way.dock) < ROOM * ROOM:
			return true
	return false


## The edge of a deck with open water beside it.
func _decks(site: CafeSite, goal: Base.Piece, out: Array) -> void:
	var middle := NeighbourRoom.cell_at(site.sign_piece.pos)
	var found: Array = []
	for x in range(-7, 8):
		for z in range(-7, 8):
			var c := Vector3i(middle.x + x, 0, middle.z + z)
			if absi(c.x) <= 1 and c.z >= -21 and c.z <= -8 or not Pieces.role(world.base.kind_in(Base.key(c, 0))) in ["floor", "hatch"]:
				continue
			for d in 4:
				var side := c + Pieces.DIRS[d]
				if world.base.slots.has(Base.key(side, 0)) or world.base.slots.has(Base.key(side, 1)) or walk._across(c, d) != 0:
					var edge := walk.room.edge(c, d)
					if edge == null or edge.kind != "rail" or world.base.slots.has(Base.key(side, 0)):
						continue
				var way := Vector3(Pieces.DIRS[d])
				var dock := Pieces.center(c) + way * 2.5 - Vector3.UP * 1.02
				if world.terrain.height(dock.x, dock.z) > DEEP or world.base.is_room(Pieces.cell_of(dock - Vector3.UP * 0.6)):
					continue
				found.append([Vector2(x, z).length(), c, way, dock])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for row: Array in found:
		if out.size() >= MOST + _more:
			return
		var dock: Vector3 = row[3]
		if _near_other(dock, out):
			continue
		var land := walk.stand(row[1])
		var sea := _from_sea(dock, row[2], 0.4)
		if land.is_finite() and sea.is_finite() and _walks(land, goal):
			out.append({"kind": "deck", "dock": dock, "land": land, "sea": sea})


## Down through a hatch: from a boat above it, or up through a pool in the floor.
func _hatches(site: CafeSite, goal: Base.Piece, out: Array) -> void:
	var middle := NeighbourRoom.cell_at(site.sign_piece.pos)
	for y in range(-1, 3):
		for x in range(-6, 7):
			for z in range(-6, 7):
				if out.size() >= MOST + _more:
					return
				var c := middle + Vector3i(x, y, z)
				if not world.base.has_hatch(c):
					continue
				var at := Pieces.center(c)
				var top := Vector3(at.x, 0.28, at.z)
				if world.terrain.height(at.x, at.z) > DEEP:
					continue
				var inside: Vector3i
				var swim := PackedVector3Array()
				if world.base.is_room(c) and not world.base.is_room(c - Vector3i.UP):
					# A pool in the floor: round the side, under the room and up.
					inside = c
					var side := _open_side(c)
					if not side.is_finite():
						continue
					top = Vector3(side.x, 0.28, side.z)
					swim = PackedVector3Array([top + Vector3.DOWN * 0.5, side + Vector3.DOWN * 1.6, at + Vector3.DOWN * 1.9, at])
				elif world.base.is_room(c - Vector3i.UP) and not world.base.is_room(c) and world.base.is_wet(at + Vector3.UP * 0.5):
					# A hatch on the roof, with the sea above it.
					inside = c - Vector3i.UP
					swim = PackedVector3Array([top + Vector3.DOWN * 0.5, at + Vector3.UP * 0.5, Pieces.center(inside)])
				else:
					continue
				var stand := walk.stand(inside)
				if not stand.is_finite() or not _walks(stand, goal):
					continue
				var dock := top + Vector3(0, 0, 1.0)
				if _near_other(dock, out):
					continue
				var sea := _from_sea(dock, Vector3.FORWARD.rotated(Vector3.UP, float(c.x * 7 + c.z * 3)), 0.0)
				if sea.is_finite():
					swim.append(stand)
					out.append({"kind": "swim", "dock": dock, "land": stand, "sea": sea, "swim": swim})
					_beside(out)


## Every home on the sea floor has a sea door. From the boat straight down in front of it, and in.
func _sea_doors(site: CafeSite, goal: Base.Piece, out: Array) -> void:
	var middle := NeighbourRoom.cell_at(site.sign_piece.pos)
	if not world.base.reef.can_get_in(middle):
		return
	var found: Array = []
	for door: Base.Piece in world.base.reef.doors:
		var k := Base.slot_key(door.kind, door.cell, door.dir)
		var a := Vector3i(k.x, k.y, k.z)
		var b := a + (Vector3i(1, 0, 0) if k.w == 2 else Vector3i(0, 0, 1))
		var inside := a if world.base.is_room(a) else b
		var far := Vector3(inside - middle).length()
		if far < 9.0:
			found.append([far, inside, Base._edge_mid(k), (Pieces.center(b) - Pieces.center(a)).normalized() * (1.0 if inside == a else -1.0)])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for row: Array in found:
		if out.size() >= MOST + _more:
			return
		var step: Vector3 = row[2]
		var way: Vector3 = row[3]
		var outside := step + way * 1.7 + Vector3.UP * 0.35
		var clear := world.terrain.height(outside.x, outside.z) < DEEP
		for i in 7:
			var p := outside.lerp(Vector3(outside.x, -0.2, outside.z), i / 6.0) + Vector3.UP * 0.4
			clear = clear and not world.is_rock(p) and not world.base.is_room(Pieces.cell_of(p))
		var stand := walk.stand(row[1])
		if not clear or not stand.is_finite() or not _walks(stand, goal):
			continue
		var top := Vector3(outside.x, 0.28, outside.z)
		var dock := top + way * 1.0
		if _near_other(dock, out):
			continue
		var sea := _from_sea(dock, way, 0.0)
		if sea.is_finite():
			out.append({"kind": "swim", "dock": dock, "land": stand, "sea": sea,
				"swim": PackedVector3Array([top + Vector3.DOWN * 0.5, outside, step + Vector3.UP * 0.1, stand])})
			_beside(out)


## One door is enough for many guests, but their boats need room: more places beside the last one,
## from where they swim over along the surface.
func _beside(out: Array) -> void:
	if _more == 0:
		return
	var way: Dictionary = out[-1]
	var off: Vector3 = (way.sea - way.dock).slide(Vector3.UP).normalized()
	for side: float in [1.0, -1.0, 2.0, -2.0, 3.0, -3.0]:
		var dock: Vector3 = way.dock + off.cross(Vector3.UP) * side * 5.2 + off * 0.8
		if out.size() >= MOST + _more or _near_other(dock, out) or not _clear_water(way.dock, dock, 0.0):
			continue
		var sea := _from_sea(dock, off, 0.0)
		if sea.is_finite():
			var swim := PackedVector3Array([Vector3(dock.x, way.swim[0].y, dock.z)])
			swim.append_array(way.swim)
			out.append({"kind": "swim", "dock": dock, "land": way.land, "sea": sea, "swim": swim})


## A way in under a room that isn't blocked by the next room. The middle of that side, at floor height.
func _open_side(c: Vector3i) -> Vector3:
	for d in 4:
		var clear := true
		var at := Pieces.center(c) + Vector3(Pieces.DIRS[d]) * 3.1
		for step: Vector3i in [Pieces.DIRS[d], Pieces.DIRS[d] - Vector3i.UP, -Vector3i.UP]:
			if world.base.slots.has(Base.key(c + step, 1)):
				clear = false
		for k in 6:
			var p := Vector3(at.x, lerpf(0.0, at.y - 1.6, k / 5.0), at.z)
			if world.is_rock(p) or world.base.is_room(Pieces.cell_of(p)):
				clear = false
		if clear and not world.is_rock(Pieces.center(c) + Vector3.DOWN * 1.9):
			return at
	return Vector3.INF


## No deck by the water: onto the sand nearest to the place.
func _beach(site: CafeSite, goal: Base.Piece, out: Array) -> void:
	var from := site.sign_piece.pos
	for i in 16:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		var last := Vector3.INF
		for step in range(1, 26):
			var at := from + dir * step * 1.6
			var h := world.terrain.height(at.x, at.z)
			if h < 0.42:
				break
			if h < 1.9:
				last = Vector3(at.x, h, at.z)
		if not last.is_finite():
			continue
		var land := walk.stand(NeighbourRoom.cell_at(last))
		if not land.is_finite() or absf(land.y - last.y) > 1.2:
			continue
		var dock := Vector3.INF
		for step in range(1, 15):
			var at := last + dir * step * 1.0
			if world.terrain.height(at.x, at.z) < -0.5:
				dock = Vector3(at.x, 0.28, at.z)
				break
		if not dock.is_finite() or _near_other(dock, out):
			continue
		var sea := _from_sea(dock, dir, 1.5)
		if sea.is_finite() and _walks(land, goal):
			out.append({"kind": "beach", "dock": dock, "land": land, "sea": sea})
			if out.size() >= 4:
				return


## Cut off from the water: they walk over from the beach at home, or are already nearby.
func _on_foot(goal: Base.Piece, out: Array) -> void:
	var beach := Neighbours.BEACH
	beach.y = world.ground_at(beach + Vector3.UP)
	for from: Vector3 in [beach, Neighbours.PIER]:
		if _walks(from, goal):
			out.append({"kind": "foot", "dock": from, "land": from, "sea": from})
			return
	# The far end of whatever is joined to the restaurant, out of the way of the tables.
	var c := NeighbourRoom.cell_at(goal.pos)
	var seen := {c: true}
	var todo: Array[Vector3i] = [c]
	var far := goal.pos
	var i := 0
	while i < todo.size() and i < 60:
		var here := todo[i]
		i += 1
		for link: Array in walk._from(here):
			if not seen.has(link[0]):
				seen[link[0]] = true
				todo.append(link[0])
				var at := walk.stand(link[0])
				if at.is_finite() and at.distance_squared_to(goal.pos) > far.distance_squared_to(goal.pos):
					far = at
	# Nobody appears inside a closed little room, or where something stands in the only doorway.
	if far.distance_to(goal.pos) > 3.0 and todo.size() >= 24 and _walks(far, goal):
		out.append({"kind": "foot", "dock": far, "land": far, "sea": far})


## Where a boat for `dock` comes from: open water all the way, or INF. The first `skip` metres
## may lie along the deck it ties up at.
func _from_sea(dock: Vector3, out_way: Vector3, skip: float) -> Vector3:
	for turn: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1]:
		var dir := out_way.rotated(Vector3.UP, turn)
		for far: float in [SEA, 30.0, 18.0]:
			if _clear_water(dock, dock + dir * far, skip):
				return dock + dir * far
	return Vector3.INF


func _clear_water(a: Vector3, b: Vector3, skip: float) -> bool:
	var length := a.distance_to(b)
	var steps := ceili(length / 2.0)
	for i in steps + 1:
		var gone := length * i / steps
		if gone < skip:
			continue
		var at := a.lerp(b, float(i) / steps)
		if Vector2(at.x, at.z).length() > SeaMap.EDGE - 4.0 or world.terrain.height(at.x, at.z) > -0.45:
			return false
		if absf(at.x) < 3.0 and at.z < Scenery.PIER_START and at.z > Scenery.PIER_END - 2.0 or at.distance_squared_to(world.bay.moored_at()) < 12.0:
			return false
		var c := NeighbourRoom.cell_at(Vector3(at.x, 0.8, at.z))
		if world.base.slots.has(Base.key(c, 0)) or world.base.slots.has(Base.key(c, 1)):
			return false
		for side: Vector3i in Pieces.DIRS:
			var next := Pieces.center(c + side)
			if (world.base.slots.has(Base.key(c + side, 0)) or world.base.slots.has(Base.key(c + side, 1))) \
				and absf(next.x - at.x) < 2.5 and absf(next.z - at.z) < 2.5:
				return false
	return true
