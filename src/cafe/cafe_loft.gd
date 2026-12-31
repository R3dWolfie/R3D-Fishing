class_name CafeLoft
## A floor above for the restaurant: a round balcony on four posts with a stair of its own. It's one
## free piece, a storey high, so what stands on it is as high as on the next floor of a house. The sums
## here say where its floor, its posts and its stair are; everybody works them out from the piece.
##
## In its own space the stair comes down at the front (+Z), on the right.

const KIND := "cafe_loft"
const TABLE := "balcony_table"
const IDEA := "upstairs"
const HIGH := Pieces.LEVEL          # the floor, over what it stands on
const ROOM := 4.3                   # free air it needs, from the floor it stands on
const ROUND := 3.2                  # the back is half a circle
const FRONT := 0.9                  # and the front edge is straight
const STAIR := Vector2(1.9, 0.68)   # its middle, and half as wide
const FOOT := 3.3                   # where the lowest step ends
const RAIL := 0.13                  # from the edge to the inside of the rail
const POSTS: Array[Vector2] = [Vector2(-2.9, 0.62), Vector2(2.9, 0.62), Vector2(-1.95, -2.35), Vector2(1.95, -2.35)]
const POST := 0.15
const SQUEEZE := 0.15               # they pass closer to a stool up there, where it's always full
const GUESTS := 4                   # more at once for a restaurant with one
const STAFF := 3
const CELL := 0.3                   # the grid people find their way on up there
const SIDE := 11                    # squares each way from the middle

const PIECES := {
	"cafe_loft": {"name": "Balcony", "tab": "Home", "slot": "free", "cost": {"plank": 40, "copper": 10, "rope": 6}, "size": Vector3(6.5, 3.5, 6.5), "dry": true,
		"light": {"height": 1.75, "color": "ffc98a", "reach": 6.5, "energy": 0.8},
		"about": "A floor above with a stair. Your restaurant takes 4 more guests and 3 more helpers"},
	"balcony_table": {"name": "Little round table", "tab": "Home", "slot": "free", "cost": {"plank": 3, "copper": 1}, "size": Vector3(1.0, 0.9, 1.0), "dry": true, "table": true,
		"about": "Room for three plates, and it fits on a balcony"},
}
const IDEAS := {
	IDEA: {"name": "Second floor", "about": "A balcony with a stair, 4 more guests and 3 more helpers", "price": 6000, "needs": "cafe_help", "branch": "Big plans", "card": Vector2i(2, 0), "pieces": [KIND, TABLE],
		"tip": "Put the balcony in a big dome, a room two storeys high or the open air. Then a table on it"},
}


static func all(base: Base) -> Array:
	if base == null or base.world == null or base.world.neighbours == null:
		return []
	var rooms := base.world.neighbours.rooms
	rooms.index()
	return rooms.kinds.get(KIND, [])


static func local(p: Base.Piece, at: Vector3) -> Vector3:
	return (at - p.pos).rotated(Vector3.UP, -p.yaw)


static func out(p: Base.Piece, at: Vector3) -> Vector3:
	return p.pos + at.rotated(Vector3.UP, p.yaw)


## How far inside the edge of the floor a flat point is. Below zero it's beside it.
static func depth(x: float, z: float) -> float:
	if z <= 0.0:
		return ROUND - Vector2(x, z).length()
	return minf(ROUND - absf(x), FRONT - z)


static func by_stair(x: float, room := 0.0) -> bool:
	return absf(x - STAIR.x) < STAIR.y - room


## The balcony whose floor is right under this point, null for none.
static func holding(base: Base, at: Vector3, room := 0.0) -> Base.Piece:
	for p: Base.Piece in all(base):
		if absf(at.y - p.pos.y - HIGH) < 0.7:
			var l := local(p, at)
			if depth(l.x, l.z) >= room:
				return p
	return null


## Of a stair: how high it is at a flat point, INF beside it.
static func step_at(l: Vector3) -> float:
	if not by_stair(l.x) or l.z < FRONT or l.z > FOOT:
		return INF
	return HIGH * (FOOT - l.z) / (FOOT - FRONT)


## The floor of a balcony at this point, INF where there's none near that height.
static func floor_at(base: Base, at: Vector3) -> float:
	var p := holding(base, at)
	return p.pos.y + HIGH if p != null else INF


## Is a place that has these squares also the one this spot up on a balcony belongs to? It goes with
## the floor under it, and with the middle of the balcony.
static func held(base: Base, cells: Dictionary, at: Vector3) -> bool:
	var p := holding(base, at)
	return p != null and (CafeSite.holds(cells, p.pos) or CafeSite.holds(cells, at - Vector3.UP * HIGH))


# ------------------------------------------------------------------ where one can stand

## Why it can't go here, or "".
static func why_not(base: Base, pos: Vector3, yaw: float) -> String:
	var world := base.world
	if base.is_wet(pos + Vector3.UP * 0.6):
		return "Has to stay dry"
	var c := Pieces.cell_of(pos + Vector3.UP * 0.2)
	var room := ReefRooms.kind_at(base, c)
	if room == ReefHome.DOME:
		var dome := base.piece_in(Base.key(c, 1))
		if Vector2(pos.x, pos.z).distance_to(Vector2(dome.cell.x, dome.cell.z) * Pieces.CELL) > 0.3 or absf(wrapf(yaw, -PI / 4, PI / 4)) > 0.05:
			return "Goes in the middle of the dome"
	elif base.is_room(c):
		return "Needs a room two storeys high, like a big dome"
	if absf(pos.y - base._surface_under(pos)) > 0.35:
		return "Needs a flat place to stand"
	if Vector2(pos.x, pos.z).distance_to(Vector2(Scenery.SHOP.x, Scenery.SHOP.z)) < 9.0:
		return "Too close to the shop"
	if world.isles.blocks(pos, Vector3(6.5, 4.0, 6.5)):
		return "Leave room for the islander"
	if world.reef.blocks_build(pos, Vector3(6.5, 4.0, 6.5), yaw):
		return "The rock is in the way"
	if world.harvest.covers(pos, 3.3):
		return "Something is growing here"
	var turn := Basis(Vector3.UP, yaw)
	for foot: Vector2 in POSTS + [Vector2(STAIR.x, FOOT - 0.1), Vector2(STAIR.x, FOOT + 0.35)]:
		if not base._floor_here(pos + turn * Vector3(foot.x, 0, foot.y), pos.y):
			return "Hangs over the edge"
	for l: Vector2 in _spots():
		var at := pos + turn * Vector3(l.x, 0, l.y)
		var why := _built(base, pos, at)
		if not why.is_empty():
			return why
		if room != ReefHome.DOME and (world.is_rock(at + Vector3.UP * 1.3) or world.is_rock(at + Vector3.UP * 3.2)):
			return "The rock is in the way"
	for p: Base.Piece in base.pieces.values():
		if Pieces.LIST[p.kind].slot != "free" or p.pos.distance_squared_to(pos) > 100.0:
			continue
		if p.kind == KIND:
			if absf(p.pos.y - pos.y) < ROOM and Base._overlap(pos, yaw, Vector3(3.3, 0, 3.3), p.pos, p.yaw, Vector3(3.3, 0, 3.3)):
				return "The balcony is in the way"
		elif Trees.SECONDS.has(p.kind):
			if p.pos.y < pos.y + ROOM and Vector2(p.pos.x - pos.x, p.pos.z - pos.z).length() < 4.3:
				return "A tree is in the way"
		elif touches(pos, yaw, p.kind, p.pos, p.yaw, Base.size_of(p.kind, p.data)):
			return "The %s is in the way" % str(Pieces.LIST[p.kind].name).to_lower()
	return ""


## Points all over it, half a metre apart, and down the stair.
static func _spots() -> Array[Vector2]:
	if _all_spots.is_empty():
		for x in range(-6, 7):
			for z in range(-6, 7):
				var l := Vector2(x, z) * 0.52
				if depth(l.x, l.y) > -0.02 or by_stair(l.x, -0.1) and l.y > 0.0:
					_all_spots.append(l)
	return _all_spots

static var _all_spots: Array[Vector2] = []


## Is there a floor, a roof or a wall in the air this one needs?
static func _built(base: Base, pos: Vector3, at: Vector3) -> String:
	var low := Pieces.cell_of(at + Vector3.UP * 0.2)
	for l in range(low.y, low.y + 3):
		var c := Vector3i(low.x, l, low.z)
		var y := Pieces.level_y(l)
		if y > pos.y + 0.6 and y < pos.y + ROOM and (base.slots.has(Base.key(c, 0)) or Pieces.role(base.kind_in(Base.key(c, 1))) == "roof"):
			return "Needs two storeys of air. A floor or a roof is in the way"
		if y < pos.y + ROOM and Pieces.role(base.kind_in(Base.key(c, 1))) == "stairs":
			return "The stairs are in the way"
	# From the middle straight to that point: whatever side of a cell it crosses is a wall or isn't.
	var steps := ceili(pos.distance_to(at) / 0.4)
	var from := Pieces.cell_of(pos + Vector3.UP * 0.2)
	for i in range(1, steps + 1):
		var to := Pieces.cell_of(pos.lerp(at, float(i) / steps) + Vector3.UP * 0.2)
		to.y = from.y
		while to != from:
			var step := Vector3i(signi(to.x - from.x), 0, 0) if to.x != from.x else Vector3i(0, 0, signi(to.z - from.z))
			var d := Pieces.DIRS.find(step)
			for up in 2:
				if base.slots.has(Base.edge_key(from + Vector3i(0, up, 0), d)) and Pieces.level_y(from.y + up) < pos.y + ROOM:
					return "A wall is in the way"
			if base.is_room(from) != base.is_room(from + step) or base.is_room(from) and not base.side_open(from, d):
				return "A wall is in the way"
			from += step
	return ""


## Does something under a balcony run into a post, the stair, or the floor over it?
static func touches(pos: Vector3, yaw: float, kind: String, at: Vector3, turn: float, size: Vector3) -> bool:
	var info: Dictionary = Pieces.LIST[kind]
	var up := at.y - pos.y
	if up > HIGH - 0.6 or up < -1.5:
		return false
	var half := size * 0.5
	var stair := pos + Vector3(STAIR.x, 0, (FRONT + FOOT) * 0.5).rotated(Vector3.UP, yaw)
	if not info.get("flat", false):
		for post: Vector2 in POSTS:
			var foot := pos + Vector3(post.x, 0, post.y).rotated(Vector3.UP, yaw)
			if Base._overlap(foot, yaw, Vector3(POST, 0, POST), at, turn, half):
				return true
	if Base._overlap(stair, yaw, Vector3(STAIR.y, 0, (FOOT - FRONT) * 0.5), at, turn, half):
		return true
	if up + size.y < HIGH - 0.16:
		return false
	var l := (at - pos).rotated(Vector3.UP, -yaw)
	return depth(l.x, l.z) > -maxf(half.x, half.z)


## Something new next to a balcony that's there already: is it in the way? Floors, roofs and walls.
static func blocks(base: Base, kind: String, c: Vector3i, dir: int) -> bool:
	var slot: String = Pieces.LIST[kind].slot
	for p: Base.Piece in all(base):
		var y := Pieces.level_y(c.y)
		if slot == "edge":
			if y > p.pos.y + ROOM - 0.1 or y < p.pos.y - 1.3:
				continue
			var mid := Pieces.center(c) + Vector3(Pieces.DIRS[dir]) * 1.5
			var along := Vector3(Pieces.DIRS[(dir + 1) % 4])
			for i in range(-3, 4):
				var l := local(p, mid + along * i * 0.5)
				if _inside(l, 0.0):
					return true
			continue
		if slot == "plane" and (y < p.pos.y + 0.6 or y > p.pos.y + ROOM):
			continue
		if slot == "volume" and (y < p.pos.y - 0.2 or y > p.pos.y + ROOM or not Pieces.role(kind) in ["stairs", "roof"] or Pieces.role(kind) == "roof" and y < p.pos.y + 0.6):
			continue
		for x in range(-3, 4):
			for z in range(-3, 4):
				if _inside(local(p, Pieces.center(c) + Vector3(x, 0, z) * 0.48), 0.05):
					return true
	return false


static func _inside(l: Vector3, room: float) -> bool:
	return depth(l.x, l.z) > room or by_stair(l.x) and l.z > 0.0 and l.z < FOOT


## Something that should stand up there: all of it on the floor, and clear of the rail and the stair.
static func why_on(base: Base, p: Base.Piece, pos: Vector3, yaw: float, size: Vector3) -> String:
	var turn := Basis(Vector3.UP, yaw)
	var dome := base.piece_in(Base.key(Pieces.cell_of(p.pos + Vector3.UP * 0.2), 1))
	for x: float in [-0.5, 0.0, 0.5]:
		for z: float in [-0.5, 0.0, 0.5]:
			var at := pos + turn * Vector3(x * size.x, 0, z * size.z) * 0.92
			var l := local(p, at)
			if depth(l.x, l.z) < 0.08:
				return "Hangs over the edge"
			if by_stair(l.x, -0.1) and l.z > -0.1:
				return "Keep the top of the stair free"
			if dome != null and dome.kind == ReefHome.DOME and not ReefShape.in_dome(at + Vector3.UP * size.y - Pieces.center(dome.cell)):
				return "Keep it clear of the glass"
	return ""


## Why it has to stay, or "". Nobody is left standing in the air.
static func why_keep(base: Base, p: Base.Piece) -> String:
	for f: Base.Piece in base.pieces.values():
		if Pieces.LIST[f.kind].slot == "free" and f.id != p.id and holding(base, f.pos) == p:
			return "The %s is standing on it" % str(Pieces.LIST[f.kind].name).to_lower()
	if base.world.hosting and _anybody(base, p):
		return "Somebody is on it. Wait a moment"
	return ""


static func _anybody(base: Base, p: Base.Piece) -> bool:
	for home: Dictionary in base.world.neighbours.homes.values():
		if _uses(p, home.plan):
			return true
	for v: Dictionary in base.world.cafe.visits.values():
		if not v.has("on") and _uses(p, v.plan):
			return true
	return false


## Are they up there or on the stair, now or later on this walk?
static func _uses(p: Base.Piece, plan: Dictionary) -> bool:
	if plan.is_empty() or not plan.has("points"):
		return false
	var points: PackedVector3Array = plan.points
	var times: PackedFloat32Array = plan.times
	var now := NeighbourPose.elapsed(plan)
	for i in points.size():
		if i < points.size() - 1 and times[i + 1] < now:
			continue
		if points[i].y - p.pos.y > 0.3 and points[i].y - p.pos.y < HIGH + 0.6:
			var l := local(p, points[i])
			if depth(l.x, l.z) > -0.1 or step_at(l) < INF:
				return true
	return false


# ------------------------------------------------------------------ walking

## Is there room for somebody at this point, as far as the balcony itself goes?
static func clear_at(p: Base.Piece, at: Vector3, room: float) -> bool:
	var l := local(p, at)
	var up := at.y - p.pos.y
	if absf(up) < 0.8:
		for post: Vector2 in POSTS:
			if Vector2(l.x - post.x, l.z - post.y).length() < POST + room:
				return false
		return not (absf(l.x - STAIR.x) < STAIR.y + room * 0.7 and l.z > FRONT - 0.4 and l.z < FOOT)
	if absf(up - HIGH) < 0.4 and depth(l.x, l.z) > -0.2:
		return depth(l.x, l.z) > RAIL + room * 0.55 or by_stair(l.x, 0.2) and l.z > 0.0
	return true


static func top(p: Base.Piece) -> Vector3:
	return out(p, Vector3(STAIR.x, HIGH, FRONT - 0.45))


static func foot(p: Base.Piece) -> Vector3:
	return out(p, Vector3(STAIR.x, 0, FOOT + 0.42))


## Between the floor below and the one above, over the steps.
static func climb(p: Base.Piece) -> PackedVector3Array:
	return PackedVector3Array([foot(p), out(p, Vector3(STAIR.x, 0.06, FOOT)), out(p, Vector3(STAIR.x, HIGH, FRONT + 0.02)), top(p)])


## The balcony somebody stands on or whose stair they're on: [piece, on the stair], [] for none.
static func under(walk: NeighbourWalk, at: Vector3) -> Array:
	for p: Base.Piece in walk.room.kinds.get(KIND, []):
		var l := local(p, at)
		var up := at.y - p.pos.y
		if absf(up - HIGH) < 0.4 and depth(l.x, l.z) > -0.1:
			return [p, false]
		if step_at(l) < INF and up > 0.15 and absf(up - step_at(l)) < 0.5:
			return [p, true]
	return []


## A way that begins or ends up there. `walk.route` asks this first.
static func route(walk: NeighbourWalk, from: Vector3, to: Vector3, ignore: int, a: Array, b: Array) -> Dictionary:
	var points := PackedVector3Array()
	if not a.is_empty() and not b.is_empty() and a[0] == b[0] and not a[1] and not b[1]:
		points = _across(walk, a[0], from, to, ignore)
		return {"points": points, "doors": {}} if not points.is_empty() else {}
	if not a.is_empty():
		var p: Base.Piece = a[0]
		if a[1]:
			points.append(from)                      # in the middle of the stair
			if b.is_empty() or b[0] != p:
				points.append_array(PackedVector3Array([climb(p)[1], foot(p)]))
			else:
				points.append_array(PackedVector3Array([climb(p)[2], top(p)]))
				var rest := _across(walk, p, top(p), to, ignore)
				if rest.is_empty():
					return {}
				points.append_array(rest.slice(1))
				return {"points": points, "doors": {}}
		else:
			points = _across(walk, p, from, top(p), ignore)
			if points.is_empty():
				return {}
			var down := climb(p)
			down.reverse()
			points.append_array(down.slice(1))
	var here: Vector3 = points[-1] if not points.is_empty() else from
	var there := foot(b[0]) if not b.is_empty() else to
	var level := walk.route(here, there, ignore) if here.distance_to(there) > 0.05 else {"points": PackedVector3Array([here]), "doors": {}}
	if level.is_empty():
		return {}
	var doors := {}
	var before := maxi(0, points.size() - 1)
	for i: int in level.doors:
		doors[i + before] = level.doors[i]
	if points.is_empty():
		points = level.points
	else:
		points.append_array((level.points as PackedVector3Array).slice(1))
	if not b.is_empty():
		var p: Base.Piece = b[0]
		points.append_array(climb(p).slice(1))
		var rest := _across(walk, p, top(p), to, ignore)
		if rest.is_empty():
			return {}
		points.append_array(rest.slice(1))
	return {"points": points, "doors": doors}


## What stands on its floor: [middle, yaw, half its size, round, piece id], and the squares left free.
class Up:
	var things: Array = []
	var grid := AStarGrid2D.new()


static func _known(walk: NeighbourWalk, p: Base.Piece) -> Up:
	if walk.balconies.has(p.id):
		return walk.balconies[p.id]
	var up := Up.new()
	var c := NeighbourRoom.cell_at(p.pos + Vector3.UP * HIGH)
	for x in range(-2, 3):
		for z in range(-2, 3):
			for f: Base.Piece in walk.room.free.get(c + Vector3i(x, 0, z), []):
				var info: Dictionary = Pieces.LIST[f.kind]
				if info.get("flat", false) or info.get("wall_prop", false) or absf(f.pos.y - p.pos.y - HIGH) > 0.8:
					continue
				up.things.append([local(p, f.pos), f.yaw - p.yaw, Base.size_of(f.kind, f.data) * 0.5, f.kind in NeighbourWalk.ROUND, f.id])
	up.grid.region = Rect2i(-SIDE, -SIDE, SIDE * 2 + 1, SIDE * 2 + 1)
	up.grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	up.grid.update()
	for x in range(-SIDE, SIDE + 1):
		for z in range(-SIDE, SIDE + 1):
			up.grid.set_point_solid(Vector2i(x, z), not _room_at(up, Vector2(x, z) * CELL, 0))
	walk.balconies[p.id] = up
	return up


## The same as NeighbourWalk.clear_at for a flat point up there, without asking the whole base.
static func _room_at(up: Up, l: Vector2, ignore: int) -> bool:
	if not (depth(l.x, l.y) > RAIL + NeighbourWalk.MARGIN * 0.55 or by_stair(l.x, 0.2) and l.y > 0.0 and l.y < FRONT):
		return false
	var near := SQUEEZE + 0.01
	for f: Array in up.things:
		if f[4] == ignore:
			continue
		var d := Vector2(l.x - f[0].x, l.y - f[0].z).rotated(f[1])
		var half: Vector3 = f[2]
		if absf(d.x) < half.x + near and absf(d.y) < half.z + near and (not f[3] or d.length() < half.x + near):
			return false
	return true


static func _free_line(up: Up, a: Vector2, b: Vector2, ignore: int) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 0.15))
	for i in range(1, steps + 1):
		if not _room_at(up, a.lerp(b, float(i) / steps), ignore):
			return false
	return true


## From one place on its floor to another, round the tables. Empty when there's no way.
static func _across(walk: NeighbourWalk, p: Base.Piece, from: Vector3, to: Vector3, ignore: int) -> PackedVector3Array:
	var up := _known(walk, p)
	var one := local(p, from)
	var two := local(p, to)
	var raw := PackedVector2Array([Vector2(one.x, one.z)])
	var last := Vector2(two.x, two.z)
	if not _free_line(up, raw[0], last, ignore):
		var a := _node(up, raw[0], ignore)
		var b := _node(up, last, ignore)
		if a.x > SIDE or b.x > SIDE:
			return PackedVector3Array()
		var list := up.grid.get_id_path(a, b)
		if list.is_empty():
			return PackedVector3Array()
		for c: Vector2i in list:
			raw.append(Vector2(c) * CELL)
	raw.append(last)
	# Straight on wherever nothing stands in between.
	var points := PackedVector3Array([out(p, Vector3(raw[0].x, HIGH, raw[0].y))])
	var i := 0
	while i < raw.size() - 1:
		var far := i + 1
		for k in range(raw.size() - 1, i + 1, -1):
			if _free_line(up, raw[i], raw[k], ignore):
				far = k
				break
		points.append(out(p, Vector3(raw[far].x, HIGH, raw[far].y)))
		i = far
	return points


## Places to stand round something small up there, from every side: little floors are full.
static func round_about(walk: NeighbourWalk, p: Base.Piece, half: Vector3) -> Array[Vector3]:
	var out_: Array[Vector3] = []
	for i in 12:
		var way := Vector3(sin(TAU * i / 12.0), 0, cos(TAU * i / 12.0))
		var at := p.pos + way * (maxf(half.x, half.z) + 0.38)
		if holding(walk.room.base, at) != null and walk.clear_at(at):
			out_.append(at)
	return out_


## The free square nearest to a point that can be walked to straight from there.
static func _node(up: Up, at: Vector2, ignore: int) -> Vector2i:
	var l := at / CELL
	var best := Vector2i(SIDE + 1, 0)
	var gap := INF
	for x in range(roundi(l.x) - 3, roundi(l.x) + 4):
		for z in range(roundi(l.y) - 3, roundi(l.y) + 4):
			var c := Vector2i(x, z)
			var d := l.distance_squared_to(Vector2(c))
			if d < gap and up.grid.is_in_boundsv(c) and not up.grid.is_point_solid(c) and _free_line(up, at, Vector2(c) * CELL, ignore):
				gap = d
				best = c
	return best


# ------------------------------------------------------------------ the hammer

## In a dome it goes in the middle, and turns a quarter at a time.
static func aim(builder: Builder) -> void:
	var base := builder.player.world.base
	var c := Pieces.cell_of(builder._pos + Vector3.UP * 0.2)
	builder._yaw = snappedf(builder.player.yaw, PI / 2) + builder._turns * PI / 2
	if ReefRooms.kind_at(base, c) == ReefHome.DOME:
		var middle := Pieces.center(base.piece_in(Base.key(c, 1)).cell)
		builder._pos = Vector3(middle.x, builder._pos.y, middle.z)
