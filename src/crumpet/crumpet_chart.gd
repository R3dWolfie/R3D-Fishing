class_name CrumpetChart
extends RefCounted
## Finds Crumpet a way from anywhere to anywhere, round land, piers and what people have built.
## Only the host needs it, and only when somebody steered it off its round or built in its way.

const CELL := 5.0
const HALF := 94                       # cells from the middle to the edge
const DEEP := -4.2                     # it wants this much water
const WIDE := 11.5                     # and this much room round its middle
const EDGE := 430.0

var world: World
var _grid: AStarGrid2D
var _row := -HALF                      # what's been looked at, a few rows at a time
var _land := {}
var _built := {}                       # 3 m columns with something at the surface
var _built_seen := Vector2i(-1, -1)


func _init(in_world: World) -> void:
	world = in_world


func forget() -> void:
	_grid = null
	_row = -HALF
	_land.clear()
	_built.clear()
	_built_seen = Vector2i(-1, -1)


static func cell(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x / CELL), roundi(p.y / CELL))


## Some more of the map. True when all of it is known.
func look(rows := 6) -> bool:
	if _row > HALF:
		return true
	if _grid == null:
		_grid = AStarGrid2D.new()
		_grid.region = Rect2i(-HALF, -HALF, HALF * 2 + 1, HALF * 2 + 1)
		_grid.cell_size = Vector2.ONE * CELL
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
	for n in rows:
		for x in range(-HALF, HALF + 1):
			var at := Vector2(x, _row) * CELL
			if at.length() > EDGE or world.terrain.height(at.x, at.y) > DEEP or _fixed(at):
				_land[Vector2i(x, _row)] = true
		_row += 1
		if _row > HALF:
			_widen()
			return true
	return false


## The pier and the boat moored at it.
static func _fixed(at: Vector2) -> bool:
	return absf(at.x) < 5.5 and at.y < -26.0 and at.y > -64.0


func _widen() -> void:
	var reach := ceili(WIDE / CELL)
	for c: Vector2i in _land:
		# Only what lies at the edge has anything to say.
		if _land.has(c + Vector2i.LEFT) and _land.has(c + Vector2i.RIGHT) and _land.has(c + Vector2i.UP) and _land.has(c + Vector2i.DOWN):
			_grid.set_point_solid(c)
			continue
		for x in range(-reach, reach + 1):
			for z in range(-reach, reach + 1):
				var d := c + Vector2i(x, z)
				if Vector2(x, z).length() * CELL <= WIDE and _grid.is_in_boundsv(d):
					_grid.set_point_solid(d)


func ready() -> void:
	while not look(40):
		pass


## The columns people have built in, looked through again when something was put up or taken away.
func _houses() -> Dictionary:
	var pieces := world.base.pieces
	var last := 0
	if not pieces.is_empty():
		last = pieces.keys()[-1]
	if _built_seen != Vector2i(pieces.size(), last):
		_built_seen = Vector2i(pieces.size(), last)
		_built.clear()
		for p: Base.Piece in pieces.values():
			var at := p.pos if p.pos != Vector3.ZERO else p.at()
			if at.y > -4.5 and at.y < 9.0:
				_built[Vector2i(roundi(at.x / 3.0), roundi(at.z / 3.0))] = true
	return _built


## Is there something built within `wide` metres of a spot?
func crowded(at: Vector2, wide := WIDE) -> bool:
	var built := _houses()
	if built.is_empty():
		return false
	var reach := ceili(wide / 3.0)
	var c := Vector2i(roundi(at.x / 3.0), roundi(at.y / 3.0))
	for x in range(-reach, reach + 1):
		for z in range(-reach, reach + 1):
			if built.has(c + Vector2i(x, z)) and (Vector2(c + Vector2i(x, z)) * 3.0).distance_to(at) < wide + 1.5:
				return true
	return false


func open(at: Vector2) -> bool:
	ready()
	var c := cell(at)
	return _grid.is_in_boundsv(c) and not _grid.is_point_solid(c) and not crowded(at)


## From a to b without coming close to anything, or nothing when there's no way. When we start
## close to something, like a pier it was steered to, the first bit goes straight out.
func find(from: Vector2, to: Vector2) -> PackedVector2Array:
	ready()
	var extra: Array[Vector2i] = []
	for column: Vector2i in _houses():
		var c := cell(Vector2(column) * 3.0)
		for x in range(-3, 4):
			for z in range(-3, 4):
				var d := c + Vector2i(x, z)
				if Vector2(x, z).length() * CELL <= WIDE + 1.5 and _grid.is_in_boundsv(d) and not _grid.is_point_solid(d):
					_grid.set_point_solid(d)
					extra.append(d)
	var a := _free_near(from)
	var b := _free_near(to)
	var out := PackedVector2Array()
	if a.x < 9999 and b.x < 9999 and Vector2(b).distance_to(to / CELL) < 1.6:
		var cells := _grid.get_id_path(a, b)
		if not cells.is_empty():
			out.append(from)
			for i in cells.size():
				if i > 0 and i < cells.size() - 1 or i == 0 and from.distance_to(Vector2(cells[0]) * CELL) > CELL:
					out.append(Vector2(cells[i]) * CELL)
			out.append(to)
			out = _smooth(_straight(out))
	for d in extra:
		_grid.set_point_solid(d, false)
	return out


func _free_near(at: Vector2) -> Vector2i:
	var c := cell(at)
	for reach in 7:
		var best := Vector2i(9999, 9999)
		for x in range(-reach, reach + 1):
			for z in range(-reach, reach + 1):
				var d := c + Vector2i(x, z)
				if maxi(absi(x), absi(z)) == reach and _grid.is_in_boundsv(d) and not _grid.is_point_solid(d) and (Vector2(d) * CELL).distance_to(at) < (Vector2(best) * CELL).distance_to(at):
					best = d
		if best.x < 9999:
			return best
	return Vector2i(9999, 9999)


func _clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 2.5)
	for i in range(0, n + 1):
		var c := cell(a.lerp(b, float(i) / maxi(n, 1)))
		if not _grid.is_in_boundsv(c) or _grid.is_point_solid(c):
			return false
	return true


func _straight(path: PackedVector2Array) -> PackedVector2Array:
	if path.size() < 3:
		return path
	var out := PackedVector2Array([path[0]])
	var i := 0
	while i < path.size() - 1:
		var j := path.size() - 1
		while j > i + 1 and not _clear(path[i], path[j]):
			j -= 1
		out.append(path[j])
		i = j
	return out


static func _smooth(path: PackedVector2Array) -> PackedVector2Array:
	for turn in 3:
		var out := PackedVector2Array([path[0]])
		for i in path.size() - 1:
			var a := path[i]
			var b := path[i + 1]
			var k := minf(0.25, 6.0 / maxf(a.distance_to(b), 0.1))
			out.append(a.lerp(b, k))
			out.append(a.lerp(b, 1.0 - k))
		out.append(path[-1])
		path = out
	return path
