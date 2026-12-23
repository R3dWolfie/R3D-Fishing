class_name ReefClear
## Keeps the sea out of the rooms. Whatever grows, lies or swims asks here how much space it
## has: plants are hidden or cut to fit under a floor, small life moves over, fish turn
## round. Nothing is taken away for good, and when a room goes it all comes back.

const MARGIN := 0.55               # round the glass, which leans out a little
const UNDER := 0.45                # below a floor, for its belly
const OVER := 3.2                  # above it, for its roof
const SQUARE := 6.0
const STUB := 0.6                  # a plant cut to less than this share looks squashed, so it hides


## One drawing with many copies, and where they all belong.
class Field:
	var mesh: MultiMesh
	var home: Array[Transform3D] = []
	var reach := 0.5
	var tall := 1.0
	var below := 0.0               # how far under its own zero it hangs or drifts
	var share := PackedFloat32Array()     # how much of each is showing, 1 for all of it


var base: Base
var columns := {}                  # Vector2i of a cell -> storeys with a room in them
var fields: Array[Field] = []
var clouds: Array = []             # [node, where it belongs, how wide]
var _mouths := {}                  # square -> boxes in front of doors, chutes and windows
var _squares := {}                 # square -> [field, number]
var feet := {}                    # room -> where its columns stand: [spot, how wide]
var _posts := {}                   # square -> the same, to find them fast
var _touched := {}                 # squares where something is hidden just now
var _stale := true
var _shut := true


func clear() -> void:
	columns.clear()
	feet.clear()
	_posts.clear()
	_mouths.clear()
	_stale = true
	_shut = true


func touch() -> void:
	_stale = true
	_shut = true


func room(c: Vector3i, on: bool) -> void:
	var at := Vector2i(c.x, c.z)
	var levels: PackedInt32Array = columns.get(at, PackedInt32Array())
	var n := levels.find(c.y)
	if on and n < 0:
		levels.append(c.y)
	elif not on and n >= 0:
		levels.remove_at(n)
	if levels.is_empty():
		columns.erase(at)
	else:
		columns[at] = levels
	touch()


func add_field(mesh: MultiMesh, home: Array, reach: float, tall: float, below := 0.0) -> void:
	var f := Field.new()
	f.mesh = mesh
	f.home.assign(home)
	f.reach = reach
	f.tall = tall
	f.below = below
	f.share.resize(home.size())
	f.share.fill(1.0)
	fields.append(f)
	for i in home.size():
		_squares.get_or_add(_square(f.home[i].origin), []).append(Vector2i(fields.size() - 1, i))
	_stale = true


static func _square(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / SQUARE), floori(p.z / SQUARE))


## Boxes of open water in front of every way in, where a bubble window sits, and round every
## piece on the sand.
func _find_mouths() -> void:
	_shut = false
	_mouths.clear()
	_posts.clear()
	for id: int in feet:
		for foot: Array in feet[id]:
			var square := _square(foot[0])
			for x in range(-1, 2):
				for z in range(-1, 2):
					_posts.get_or_add(square + Vector2i(x, z), []).append(foot)
	for p: Base.Piece in base.pieces.values():
		if p.kind not in ReefHome.SKINS:
			continue
		var k := Base.slot_key(p.kind, p.cell, p.dir)
		var out := Vector3(Pieces.DIRS[0 if k.w == 2 else 1]) * (1.0 if base.is_room(Vector3i(k.x, k.y, k.z)) else -1.0)
		var from := Base._edge_mid(k)
		var side := Vector3(absf(out.z), 0, absf(out.x)) * 1.5
		var far := 6.5 if p.kind == ReefHome.CHUTE else (3.4 if p.kind == ReefHome.DOOR else 2.1)
		var box := AABB(from - side - Vector3.UP * 0.7, Vector3.ZERO).expand(from + side + out * far + Vector3.UP * 2.6)
		var lo := _square(box.position - Vector3.ONE)
		var hi := _square(box.end + Vector3.ONE)
		_open(box, lo, hi)
	# And what stands on the sand by itself: beds, pens, jars, snails.
	for box: AABB in base.farm.ground.boxes():
		_open(box, _square(box.position - Vector3.ONE), _square(box.end + Vector3.ONE))


func _open(box: AABB, lo: Vector2i, hi: Vector2i) -> void:
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			_mouths.get_or_add(Vector2i(x, z), []).append(box)


## How high something may grow from a spot: INF where no room is in its way.
func headroom(at: Vector3, reach: float, tall: float) -> float:
	if base.reef.stands_on(at, reach):
		return 0.0                     # what somebody put down on the sand
	if _shut:
		_find_mouths()
	if columns.is_empty() and _mouths.is_empty():
		return INF
	for foot: Array in _posts.get(_square(at), []):
		if Vector2(foot[0].x - at.x, foot[0].z - at.z).length() < minf(reach, 0.4) + float(foot[1]) and absf(foot[0].y - at.y) < 3.0:
			return 0.0
	var best := INF
	var r := reach + MARGIN
	for x in range(roundi((at.x - r) / Pieces.CELL), roundi((at.x + r) / Pieces.CELL) + 1):
		for z in range(roundi((at.z - r) / Pieces.CELL), roundi((at.z + r) / Pieces.CELL) + 1):
			var levels: Variant = columns.get(Vector2i(x, z))
			if levels == null:
				continue
			for l: int in levels:
				var floor_y := Pieces.level_y(l)
				if at.y < floor_y + OVER and at.y + tall > floor_y - UNDER:
					best = minf(best, maxf(0.0, floor_y - UNDER - at.y))
	for box: AABB in _mouths.get(_square(at), []):
		if box.grow(reach).intersects(AABB(at, Vector3(0.01, tall, 0.01))):
			best = minf(best, maxf(0.0, box.position.y - at.y))
	return best


## Would this be in the way? For things that can't be cut shorter.
func hides(at: Vector3, reach: float, tall: float) -> bool:
	return is_finite(headroom(at, reach, tall))


## Is there no room at all within a ball?
func free_ball(p: Vector3, r: float) -> bool:
	for x in range(roundi((p.x - r) / Pieces.CELL), roundi((p.x + r) / Pieces.CELL) + 1):
		for z in range(roundi((p.z - r) / Pieces.CELL), roundi((p.z + r) / Pieces.CELL) + 1):
			var levels: Variant = columns.get(Vector2i(x, z))
			if levels == null:
				continue
			for l: int in levels:
				if p.y - r < Pieces.level_y(l) + OVER and p.y + r > Pieces.level_y(l) - UNDER:
					return false
	return true


## Where a fish goes that has swum into a room: out by the shortest way.
func push(p: Vector3) -> Vector3:
	var c := Pieces.cell_of(p)
	if not base.rooms.has(c) and not base.reef.lofts.has(c) or base.is_dug(c):
		return p
	var middle := Pieces.center(c)
	var best := Vector3.INF
	var least := INF
	for way: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD, Vector3i.UP, Vector3i.DOWN]:
		var n := c
		for step in 8:
			n += way
			if not base.rooms.has(n) and not base.reef.lofts.has(n):
				break
		var to := p
		if way.y > 0:
			to.y = Pieces.level_y(n.y) + 0.8
		elif way.y < 0:
			to.y = Pieces.level_y(n.y + 1) - 0.8
			if to.y < base.world.terrain.height(p.x, p.z) + 0.5:
				continue
		else:
			var over := (absf(float((n - c)[0 if way.x != 0 else 2])) - 0.5) * Pieces.CELL + 0.6
			to = Vector3(middle.x + way.x * over if way.x != 0 else p.x, p.y, middle.z + way.z * over if way.z != 0 else p.z)
			if to.y < base.world.terrain.height(to.x, to.z) + 0.4:
				continue
		if to.y > -0.8:
			continue
		var far := to.distance_squared_to(p)
		if far < least:
			least = far
			best = to
	return best if best.is_finite() else p


## Turtles and the whale keep their rounds and rise over a home that lies in the way, in a
## long soft arc.
func over(p: Vector3, room_: float) -> Vector3:
	if columns.is_empty():
		return p
	var high := p.y
	var cell := Vector2i(roundi(p.x / Pieces.CELL), roundi(p.z / Pieces.CELL))
	var wide := ceili((room_ + 9.0) / Pieces.CELL)
	for x in range(-wide, wide + 1):
		for z in range(-wide, wide + 1):
			var levels: Variant = columns.get(cell + Vector2i(x, z))
			if levels == null:
				continue
			var far := Vector2(p.x - (cell.x + x) * Pieces.CELL, p.z - (cell.y + z) * Pieces.CELL).length()
			for l: int in levels:
				if p.y > Pieces.level_y(l) - UNDER - room_ - 6.0:
					high = maxf(high, Pieces.level_y(l) + OVER + room_ - maxf(0.0, far - room_ - 2.0) * 0.8)
	return Vector3(p.x, minf(high, maxf(p.y, -1.4)), p.z)


# ------------------------------------------------------------------ making room

func refresh() -> void:
	if not _stale:
		return
	_stale = false
	var squares := {}
	for at: Vector2i in columns:
		var middle := _square(Vector3(at.x, 0, at.y) * Pieces.CELL)
		for x in range(-1, 2):
			for z in range(-1, 2):
				squares[middle + Vector2i(x, z)] = true
	if _shut:
		_find_mouths()
	for square: Vector2i in _mouths:
		squares[square] = true
	for square: Vector2i in _posts:
		squares[square] = true
	for c: Vector3i in base.reef._things:
		if c.y < -1:
			var middle := _square(Pieces.center(c))
			for x in range(-1, 2):
				for z in range(-1, 2):
					squares[middle + Vector2i(x, z)] = true
	var look := squares.duplicate()
	look.merge(_touched)
	_touched.clear()
	for square: Vector2i in look:
		for item: Vector2i in _squares.get(square, []):
			var f := fields[item.x]
			var share := _share(f, item.y)
			if share < 1.0:
				_touched[square] = true
			if share != f.share[item.y]:
				f.share[item.y] = share
				var t := f.home[item.y]
				t.basis = t.basis * Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001) if share <= 0.0 else Vector3(1, share, 1))
				f.mesh.set_instance_transform(item.y, t)
	_gathered(look)
	_move_clouds()


func _share(f: Field, i: int) -> float:
	var t := f.home[i]
	var size := t.basis.y.length()
	var tall := (f.tall + f.below) * size
	var high := headroom(t.origin - Vector3.UP * f.below * size, f.reach * maxf(t.basis.x.length(), 0.01) + (0.3 if tall > 3.0 else 0.0), tall)
	if not is_finite(high):
		return 1.0
	return clampf((high - 0.1) / tall, 0.0, 1.0) if f.below == 0.0 and f.tall > 1.6 and high > tall * STUB else 0.0


## Things to pick or dig, and glow bait. Their numbers stay, only hidden ones can't be taken.
func _gathered(squares: Dictionary) -> void:
	var h := base.world.harvest
	var seen := {}
	for square: Vector2i in squares:
		var at := Vector3(square.x + 0.5, 0, square.y + 0.5) * SQUARE
		seen[Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))] = true
		for x: float in [-4.0, 4.0]:
			for z: float in [-4.0, 4.0]:
				seen[Vector2i(floori((at.x + x) / 8.0), floori((at.z + z) / 8.0))] = true
	for cell: Vector2i in seen:
		for i: int in h._near.get(cell, []):
			if h.spots[i].y > -1.0:
				continue
			var kelp := h.kinds[i] == "kelp"
			var tall := 5.2 if kelp else 1.3
			var high := headroom(h.spots[i], 0.9 if kelp else 0.6, tall)
			if is_finite(high):
				_touched[_square(h.spots[i])] = true         # so it's looked at again when the room goes
			h.make_room(i, 1.0 if not is_finite(high) else (clampf((high - 0.1) / tall, 0.0, 1.0) if kelp and high > 1.3 else 0.0))       # still something to pick
	var beds := base.world.beds
	for i in beds.spots.size():
		beds.make_room(i, not hides(beds.spots[i], 0.5, 1.2))


## A cloud of small fish finds another place close to its own.
func _move_clouds() -> void:
	for cloud: Array in clouds:
		var node: Node3D = cloud[0]
		var home: Vector3 = cloud[1]
		var wide: float = cloud[2] * 1.3 + 0.6
		var spot := home
		if not free_ball(home, wide):
			spot = Vector3.INF
			for far: float in [7.0, 11.0, 16.0, 23.0, 32.0]:
				for i in 8:
					var p := home + Vector3(cos(TAU * i / 8.0) * far, 0, sin(TAU * i / 8.0) * far)
					if free_ball(p, wide) and base.world.terrain.height(p.x, p.z) < p.y - 3.0:
						spot = p
						break
				if spot.is_finite():
					break
		node.visible = spot.is_finite()
		if spot.is_finite():
			node.position = spot


# ------------------------------------------------------------------ is anything still inside?

## Every plant, rock and fish that shows in dry air. Should be an empty list.
func trespassers() -> Array:
	var out: Array = []
	for f in fields:
		for i in f.home.size():
			if f.share[i] <= 0.0:
				continue
			var t := f.home[i]
			for part: float in [0.05, 0.35, 0.7, 1.0]:
				var p := t.origin + Vector3.UP * lerpf(-f.below, f.tall * f.share[i], part) * t.basis.y.length()
				if _inside(p):
					out.append(["plant", p])
					break
	var h := base.world.harvest
	for i in h.spots.size():
		if h.is_there(i) and h.spots[i].y < -1.0:
			var tall := 5.2 * h.room_for[i] if h.kinds[i] == "kelp" else 0.8
			for part: float in [0.05, 0.5, 1.0]:
				if _inside(h.spots[i] + Vector3.UP * tall * part):
					out.append([h.kinds[i], h.spots[i]])
					break
	for i in base.world.beds.spots.size():
		if not base.world.beds.hidden.has(i) and _inside(base.world.beds.spots[i] + Vector3.UP * 0.5):
			out.append(["glow bait", base.world.beds.spots[i]])
	for f: Shoal.Fish in base.world.shoal.fish.values():
		if _inside(f.pos):
			out.append(["fish", f.pos])
	for cloud: Array in clouds:
		if (cloud[0] as Node3D).visible:
			for i in 12:
				var a := TAU * i / 12.0
				if _inside((cloud[0] as Node3D).position + Vector3(cos(a), 0.4 * sin(a * 3.0), sin(a) * 0.75) * float(cloud[2]) * 1.2):
					out.append(["small fish", (cloud[0] as Node3D).position])
					break
	for b: Sealife.Beast in base.world.sealife.beasts:
		if b.node.visible and _inside(b.node.position):
			out.append([b.kind, b.node.position])
	return out


func _inside(p: Vector3) -> bool:
	return base.is_pod(Pieces.cell_of(p)) or base.reef.lofts.has(Pieces.cell_of(p))
