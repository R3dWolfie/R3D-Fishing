class_name ScoopWay
extends RefCounted
## How swimmers get from the sea to a counter and back, worked out once by the host until something
## is built: where they come out of the water, where each one in the queue stands, and a lane of
## its own for whoever walks away, so nobody has to push through anybody.
##
## At a beach they simply wade out. On a pier or a deck they pop up over the edge like a seal.

const STEP := 1.32                  # from one in the queue to the next, rings and all
const FIRST_AT := 1.72              # the first one, from the middle of the counter
const APART := 0.95                 # from people who queue for something else
const ASIDE := 1.36                 # the lane beside the queue
const FAR := 24.0                   # how far out they come from
const LEAST_SEA := 8.0
const WALK_MOST := 34.0
const SWIM := 1.75
const WALK := 1.28
const AFLOAT := 0.26                # how deep somebody sits in the water with a ring round the belly
const SIDES := [0.0, 0.785, -0.785, 1.571, -1.571, 2.356, -2.356, PI]
const TURNS := [0.0, 0.4, -0.4, 0.8, -0.8, 1.25, -1.25, 1.7, -1.7]

var world: World
var spots := PackedVector3Array()   # the queue, the front one first
var heads := PackedVector3Array()   # which way each of them looks
var land := Vector3.INF             # where they get dry feet
var out := Vector3.ZERO             # from there to the open sea
var far := 0.0
var hop := Vector3.INF              # with a pier or a deck: the bit of water beside its edge
var side := 1.0                     # which side of the queue the lane back is on
var layout := -1
var lies := ""                      # what lay here then and wasn't built: the bay's boats, the tea stall, ships at rest
var looked := 0
var why := ""


func look(p: Base.Piece) -> void:
	spots.clear()
	heads.clear()
	land = Vector3.INF
	hop = Vector3.INF
	why = ""
	world.neighbours.rooms.index()
	if world.base.is_room(NeighbourRoom.cell_at(p.pos)):
		why = "Swimmers can't get in here"
		return
	var shore := _shore(p)
	if shore.is_empty():
		why = "Swimmers can't get up here. Put it nearer to the water"
		return
	land = shore.land
	out = shore.out
	far = shore.far
	hop = shore.get("hop", Vector3.INF)
	_queue(p)
	if spots.is_empty():
		why = "There's no room to queue here"


# ------------------------------------------------------------------ out of the water

func _shore(p: Base.Piece) -> Dictionary:
	var beach := _beach(p)
	if not beach.is_empty() and float(beach.walk) < 15.0:
		return beach
	var edge := _edge(p)
	return edge if not edge.is_empty() else beach


## The nearest sand with open water in front of it, and a way on foot to the counter.
func _beach(p: Base.Piece) -> Dictionary:
	var able: Array = []
	var door := _door(p)
	for i in 24:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0)
		for step in range(1, 40):
			var at := p.pos + dir * step * 0.9
			var h := world.terrain.height(at.x, at.z)
			if h > 0.10:
				continue
			# Follow it out: it has to get deep, or it's only a puddle behind a dune.
			var sea := _open_sea(Vector3(at.x, 0, at.z), dir)
			if sea >= LEAST_SEA:
				# Dry feet are where the waves don't reach any more.
				for back in range(1, 14):
					var sand := at - dir * back * 0.4
					var dry := _foot(Vector3(sand.x, world.terrain.height(sand.x, sand.z), sand.z))
					if dry.is_finite():
						able.append([step * 0.9, {"land": dry, "out": dir, "far": sea, "walk": step * 0.9}])
						break
			break
	able.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for row: Array in able.slice(0, 8):
		var to: Dictionary = row[1]
		if _foot(to.land).is_finite() and not _walk(to.land, door).is_empty():
			return to
	return {}


## Water you can swim in, straight out from the shore: how many metres of it.
func _open_sea(from: Vector3, dir: Vector3) -> float:
	var gone := 0.0
	while gone < FAR:
		gone += 1.0
		var at := from + dir * gone
		var h := world.terrain.height(at.x, at.z)
		if gone > 9.0 and h > -0.38 or h > 0.30 or not _clear_water(at):
			break
	return gone - 1.0


## In one word, so we look again when a boat comes to stay or a ship sails off.
func what_lies_near(at: Vector3) -> String:
	var out_ := world.bay.looks()
	for ship: Ship in world.shipyard.ships.values():
		if ship.motion.length() < 0.3 and Vector2(ship.global_position.x - at.x, ship.global_position.z - at.z).length() < WALK_MOST:
			out_ += " %d:%d,%d" % [ship.id, roundi(ship.global_position.x / 2.0), roundi(ship.global_position.z / 2.0)]
	var old := world.crumpet
	if old.motion.length() < 0.3 and Vector2(old.global_position.x - at.x, old.global_position.z - at.z).length() < WALK_MOST + 8.0:
		out_ += " turtle:%d,%d" % [roundi(old.global_position.x / 2.0), roundi(old.global_position.z / 2.0)]
	return out_


func _under_a_ship(at: Vector3) -> bool:
	for ship: Ship in world.shipyard.ships.values():
		var wide := 5.0 if ship.kind in [Ship.WILLOW, Ship.COCONUT] else (2.4 if ship.kind == Ship.HAZELNUT else 3.6)
		if ship.motion.length() < 0.3 and Vector2(ship.global_position.x - at.x, ship.global_position.z - at.z).length() < wide:
			return true
	return false


func _clear_water(at: Vector3) -> bool:
	if Vector2(at.x, at.z).length() > SeaMap.EDGE - 4.0:
		return false
	if absf(at.x) < 2.7 and at.z < Scenery.PIER_START + 0.5 and at.z > Scenery.PIER_END - 1.5:
		return false
	if world.bay.lies_at(at, 1.4) or _under_a_ship(at) or world.crumpet.blocks(at, at, 1.0):
		return false
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.9, 0.9]:
			var c := NeighbourRoom.cell_at(Vector3(at.x + x, 0.8, at.z + z))
			if world.base.slots.has(Base.key(c, 0)) or world.base.slots.has(Base.key(c, 1)):
				return false
	return true


## The edge of the pier or of a deck near the counter, with water beside it to pop out of.
func _edge(p: Base.Piece) -> Dictionary:
	var walk := world.neighbours.walk
	var middle := NeighbourRoom.cell_at(p.pos)
	var door := _door(p)
	var found: Array = []
	for x in range(-5, 6):
		for z in range(-5, 6):
			var c := middle + Vector3i(x, 0, z)
			var pier := c.x == 0 and Pieces.center(c).z < Scenery.PIER_START - 1.0 and Pieces.center(c).z > Scenery.PIER_END + 1.0 and c.y == 0
			if not pier and not Pieces.role(world.base.kind_in(Base.key(c, 0))) in ["floor"]:
				continue
			for d in 4:
				var side_ := c + Pieces.DIRS[d]
				if pier and d % 2 == 1 or world.base.slots.has(Base.key(side_, 0)) or world.base.slots.has(Base.key(side_, 1)) or walk._across(c, d) != 0:
					continue
				var way := Vector3(Pieces.DIRS[d])
				var edge := Pieces.center(c) + way * (1.62 if pier else 1.5)
				var wet := edge + way * 0.95
				if edge.y > 2.2 or world.terrain.height(wet.x, wet.z) > -0.7 or not _clear_water(wet + way * 0.9):
					continue
				var dry := edge - way * 0.62
				if not _free(dry, 0.40):
					continue
				var near_ladder := Scenery.LADDERS.any(func(l: Array) -> bool: return (l[0] as Vector2).distance_to(Vector2(wet.x, wet.z)) < 1.6)
				var gap := dry.distance_to(door)
				if near_ladder or gap < 1.4:
					continue
				found.append([gap, dry, way, Vector3(wet.x, 0, wet.z)])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var tries := 0
	for row: Array in found:
		var sea := 0.0
		var dir: Vector3 = row[2]
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
			var length := _open_sea(row[3] + row[2] * 0.6, (row[2] as Vector3).rotated(Vector3.UP, turn))
			if length > sea + 3.0:
				sea = length
				dir = (row[2] as Vector3).rotated(Vector3.UP, turn)
		if sea < LEAST_SEA:
			continue
		tries += 1
		if tries > 8:
			break
		if not _walk(row[1], door).is_empty():
			return {"land": row[1], "out": dir, "far": sea, "hop": row[3], "walk": row[0]}
	return {}


# ------------------------------------------------------------------ the queue

func _front(p: Base.Piece, turn := 0.0) -> Vector3:
	var at := p.pos + Vector3(0, 0, FIRST_AT).rotated(Vector3.UP, p.yaw + turn)
	return _foot(at)


## The first side of the counter, going round from its front, where somebody can stand.
func _door(p: Base.Piece) -> Vector3:
	for turn: float in SIDES:
		var at := _front(p, turn)
		if _free(at, 0.42):
			return at
	return Vector3.INF


## From the front of the counter outwards, bending towards the water where there's room, one
## place after the other. Shorter where there isn't.
func _queue(p: Base.Piece) -> void:
	var best := PackedVector3Array()
	for turn: float in SIDES:
		var line := _line(p, turn)
		if line.size() > best.size():
			best = line
		if best.size() >= (4 if turn == 0.0 else 3):
			break
	spots = best
	for i in spots.size():
		var to := (p.pos if i == 0 else spots[i - 1]) - spots[i]
		heads.append(to.slide(Vector3.UP).normalized())
	if spots.is_empty():
		return
	# The lane back is on the side with more room, seen along the whole queue.
	var score := 0.0
	for s: float in [1.0, -1.0]:
		var free := 0.0
		for i in spots.size():
			free += float(_free(_beside(i, s), 0.36))
			free -= 0.02 * _beside(i, s).distance_to(land)
		if s == 1.0:
			score = free
		else:
			side = 1.0 if score >= free else -1.0


func _line(p: Base.Piece, turn: float) -> PackedVector3Array:
	var line := PackedVector3Array()
	var at := _front(p, turn)
	if not _free(at, 0.42) or absf(at.y - p.pos.y) > 0.9 or _walk(land, at).is_empty():
		return line
	line.append(at)
	var theirs := _theirs(p)
	var dir := (at - p.pos).slide(Vector3.UP).normalized()
	while line.size() < ScoopData.LINE_MOST:
		var to := (land - at).slide(Vector3.UP)
		if to.length() < 1.8:
			break                     # nobody queues with their feet in the way of the next one
		var want := dir.signed_angle_to(to.normalized(), Vector3.UP)
		var found := Vector3.INF
		var bend := 0.0
		for off: float in TURNS:
			var angle := clampf(want, -0.55, 0.55) + off
			if absf(angle) > 1.35:
				continue
			var next := _foot(at + dir.rotated(Vector3.UP, angle) * STEP)
			if not next.is_finite() or absf(next.y - at.y) > 0.5 or not _free(next, 0.42) or next.distance_to(p.pos) < FIRST_AT or not _open(at, next):
				continue
			var clear := true
			for other: Vector3 in theirs:
				clear = clear and other.distance_to(next) > APART
			for other: Vector3 in line:
				clear = clear and other.distance_to(next) > STEP * 0.93
			if clear and not _walk(land, next).is_empty():
				found = next
				bend = angle
				break
		if not found.is_finite():
			break
		dir = dir.rotated(Vector3.UP, bend)
		at = found
		line.append(at)
	return line


## Where people stand for something else near by: in front of every other counter, and in the queues that are there.
func _theirs(mine: Base.Piece) -> PackedVector3Array:
	var list := PackedVector3Array()
	for p: Base.Piece in world.scoop.bars() + world.fair.crowd.bars():
		if p != mine and p.pos.distance_squared_to(mine.pos) < 400.0:
			var first := Vector3(0, 0, FIRST_AT) if p.kind == ScoopData.BAR else (FairWheel.WAIT_AT if p.kind == FairData.WHEEL else Arcade.WATCH)
			list.append(p.pos + first.rotated(Vector3.UP, p.yaw))
			var w: ScoopWay = (world.scoop if p.kind == ScoopData.BAR else world.fair.crowd)._ways.get(p.id)
			if w != null and w != self:
				list.append_array(w.spots)
	for shop: Dictionary in world.print_shop._shops.values():
		if (shop.get("front", Vector3.INF) as Vector3).is_finite():
			list.append(shop.front)
			list.append_array(PackedVector3Array(shop.get("spots", [])))
	return list


## Beside somebody in the queue, on the lane that leads back to the sea.
func _beside(i: int, s := 0.0) -> Vector3:
	var turn := heads[i].cross(Vector3.UP) * (s if s != 0.0 else side)
	var at := spots[i] + turn * ASIDE
	var foot := _foot(at)
	return foot if foot.is_finite() else at


# ------------------------------------------------------------------ what the ground allows

## The ground or the floor there, INF where nobody can stand.
func _foot(at: Vector3) -> Vector3:
	for up: float in [0.0, 0.6, -0.6]:             # a slope may just have passed into the next storey
		var c := NeighbourRoom.cell_at(at + Vector3.UP * up)
		var foot := world.neighbours.walk.surface(c, Vector2(at.x - Pieces.center(c).x, at.z - Pieces.center(c).z))
		if foot.is_finite() and absf(foot.y - at.y) < 1.3:
			return foot
	return Vector3.INF


## Room for somebody with a ring: dry, nothing built there, no rock and no trunk.
func _free(at: Vector3, wide: float) -> bool:
	if not at.is_finite() or not world.neighbours.walk.clear_at(at) or world.harvest.covers(at, wide + 0.25) or world.bay.lies_at(at, wide):
		return false
	for i in 6:
		var rim := at + Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0)) * wide
		if world.is_rock(rim + Vector3.UP * 0.75):
			return false
	return world.base.piece_in(Base.key(NeighbourRoom.cell_at(at), 1)) == null or Pieces.role(world.base.kind_in(Base.key(NeighbourRoom.cell_at(at), 1))) != "stairs"


## Can somebody walk straight from one to the other?
func _open(a: Vector3, b: Vector3) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 0.4))
	var last := a
	for i in range(1, steps + 1):
		var at := _foot(a.lerp(b, float(i) / steps))
		if not at.is_finite() or absf(at.y - last.y) > 0.34 or not _free(at, 0.22):
			return false
		var c := NeighbourRoom.cell_at(last)
		var d := NeighbourRoom.cell_at(at)
		if c != d and c.y == d.y:
			var way := Pieces.DIRS.find(d - c)
			if way >= 0 and world.neighbours.walk._across(c, way) != 0:
				return false
		last = at
	return true


## Straight over the sand if that's possible, else round whatever stands there. [] for no way.
func _walk(a: Vector3, b: Vector3) -> PackedVector3Array:
	if not a.is_finite() or not b.is_finite():
		return PackedVector3Array()
	if a.distance_to(b) < WALK_MOST and _open(a, b):
		return _over(a, b)
	var trail := world.neighbours.walk.route(a, b)
	if trail.is_empty() or not trail.doors.is_empty():
		return PackedVector3Array()
	var points: PackedVector3Array = trail.points
	var long := 0.0
	for i in range(1, points.size()):
		long += points[i - 1].distance_to(points[i])
	return points if long < WALK_MOST * 1.5 else PackedVector3Array()


## A straight walk with a point every metre, so nobody cuts through a hump or floats over a dip.
func _over(a: Vector3, b: Vector3) -> PackedVector3Array:
	var line := PackedVector3Array([a])
	var steps := maxi(1, ceili(a.distance_to(b)))
	for i in range(1, steps):
		var at := _foot(a.lerp(b, float(i) / steps))
		line.append(at if at.is_finite() else a.lerp(b, float(i) / steps))
	line.append(b)
	return line


# ------------------------------------------------------------------ plans

## Out of the sea to a place in the queue: {points, times, wet, hop}. `wide` keeps friends apart.
func way_in(i: int, wide: float) -> Dictionary:
	var over := out.cross(Vector3.UP) * wide
	var dry := land + (over * 0.35 if not hop.is_finite() else Vector3.ZERO)
	if not hop.is_finite():
		var foot := _foot(dry)
		dry = foot if foot.is_finite() else land
	var steps := _walk(dry, spots[i])
	if steps.is_empty():
		return {}
	var sea := PackedVector3Array()
	var start := (hop if hop.is_finite() else Vector3(land.x, 0, land.z)) + out * far + over
	var near := hop if hop.is_finite() else dry + out * 0.8 + over * 0.3
	for k in 6:
		sea.append((start as Vector3).lerp(near, k / 5.0) * Vector3(1, 0, 1))
	return _timed(sea, steps, true)


## From where they stand back into the water, along the lane beside the queue.
func way_out(at: Vector3, i: int, wide: float) -> Dictionary:
	var over := out.cross(Vector3.UP) * wide
	var steps := PackedVector3Array()
	if i >= 0 and i < spots.size():
		# One step aside, then along the queue until there's nobody left to pass.
		var lane := PackedVector3Array([at])
		for k in range(i, spots.size()):
			lane.append(_beside(k))
		var clear := true
		for k in range(1, lane.size()):
			clear = clear and _open(lane[k - 1], lane[k])
		var last := _walk(lane[-1], land)
		if clear and not last.is_empty():
			steps = lane
			steps.append_array(last.slice(1))
	if steps.is_empty():
		steps = _walk(at, land)
	if steps.is_empty():
		steps = PackedVector3Array([at, land])
	var sea := PackedVector3Array()
	var near := hop if hop.is_finite() else land + out * 0.8
	for k in 6:
		sea.append((near.lerp((hop if hop.is_finite() else Vector3(land.x, 0, land.z)) + out * far + over, k / 5.0)) * Vector3(1, 0, 1))
	return _timed(sea, steps, false)


## One plan of both parts. `wet` is the seconds between which they are in the water, `hop` those of
## the jump over the edge.
func _timed(sea: PackedVector3Array, steps: PackedVector3Array, inward: bool) -> Dictionary:
	var points := PackedVector3Array()
	var times := PackedFloat32Array()
	var parts: Array = [[sea, SWIM], [steps, WALK]] if inward else [[steps, WALK], [sea, SWIM]]
	var wet := Vector2.ZERO
	var jump := Vector2(-1.0, -1.0)
	for n in 2:
		for i in parts[n][0].size():
			var at: Vector3 = parts[n][0][i]
			if points.is_empty():
				times.append(0.0)
			elif i == 0 and n == 1:
				# From one into the other: over the edge, or just out of the shallows.
				var long := 0.62 if hop.is_finite() else maxf(0.05, points[-1].distance_to(at) / WALK)
				if hop.is_finite():
					jump = Vector2(times[-1], times[-1] + long)
				times.append(times[-1] + long)
			else:
				times.append(times[-1] + maxf(0.02, points[-1].distance_to(at) / float(parts[n][1])))
			points.append(at)
		if n == 0:
			wet = Vector2(0.0, times[-1]) if inward else Vector2(times[-1], 0.0)
	if not inward:
		wet = Vector2(jump.y if hop.is_finite() else wet.x, times[-1] + 1.0)
	return {"points": points, "times": times, "wet": wet, "hop": jump}
