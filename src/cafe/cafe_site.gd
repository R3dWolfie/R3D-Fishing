class_name CafeSite
extends RefCounted
## What belongs to one restaurant: the board, the pass, the stoves, and every place at a table
## where somebody could sit down and eat. Worked out from the pieces that stand around the sign,
## the same on every computer, and only again when something was built or taken down.

const LOUNGE := ["hammock", "hot_tub", "deck_chair", "porch_swing"]      # nice, but not for soup
const TURNS := ["stool", "tide_stool"]                                    # no back: sit any way round
const FIRES := ["fireplace", "campfire", "stove", "oven", KitchenRules.LONG]
const COOKS := ["stove", "oven", "campfire", KitchenRules.LONG, ElectricData.STOVE, ElectricData.FRYER, ElectricData.IRON]
const GAP := 0.92                 # from the edge of the table to the middle of the seat
const APART := 0.40               # between two plates

var base: Base
var rooms: NeighbourRoom
var walk: NeighbourWalk
var sign_piece: Base.Piece
var board: Base.Piece
var counter: Base.Piece           # the pass
var stoves: Array[Base.Piece] = []
var cooks: Array[Base.Piece] = []
var gear: Array[Base.Piece] = []    # what runs on sparks: src/electric
var tables: Array[Base.Piece] = []
var places: Array[Dictionary] = []
var bars: Array[Base.Piece] = []     # for a coffee and no more: src/electric/coffee_bar.gd
var stools: Array[Dictionary] = []   # the places at them, like those at tables
var comforts := {}
var upstairs := false             # a guest can sit on a balcony of this one
var under := false                # in a room under the water
var layout := -1
var painted: Array = []           # the squares it was worked out for


func setup(b: Base, r: NeighbourRoom, w: NeighbourWalk, p: Base.Piece) -> void:
	base = b
	rooms = r
	walk = w
	sign_piece = p


## Its pieces by number. On a ship they stand in the ship's own space: src/cafe/cafe_deck.gd.
func piece(id: int) -> Base.Piece:
	return base.pieces.get(id)


## A place of this restaurant in the world, and one in the world as the restaurant sees it.
func out(at: Vector3) -> Vector3:
	return at


func into(at: Vector3) -> Vector3:
	return at


func route(from: Vector3, to: Vector3) -> Dictionary:
	return walk.route(from, to)


## The sign a piece belongs to: the nearest one that reaches it.
static func owner_of(at: Vector3, signs: Array) -> int:
	var best := CafeData.REACH
	var id := 0
	for s: Base.Piece in signs:
		if absf(s.pos.y - at.y) > CafeData.HIGH:
			continue
		var gap := Vector2(s.pos.x - at.x, s.pos.z - at.z).length()
		if gap < best:
			best = gap
			id = s.id
	return id


# ------------------------------------------------------------------ where it ends

## The squares guests may sit on, cell -> true. It's the place the sign stands in: a wall, a door or
## the glass of a dome ends it, on the same floor. Painted ones (CafePlan) take its place.
static func area_of(base: Base, rooms: NeighbourRoom, at: Vector3) -> Dictionary:
	rooms.index()
	var cells := _spread(base, rooms, square(at), at)
	if _any_table(base, rooms, cells):
		return cells
	# Nothing to sit at out here: the sign by a door is for the room behind it.
	var doors: Array = []
	for c: Vector3i in cells:
		for d in 4:
			var p := rooms.edge(c, d)
			if p == null or not p.kind in NeighbourRoom.DOORS and p.kind != ReefHome.DOOR:
				continue
			var gap := _flat(Pieces.center(c) + Vector3(Pieces.DIRS[d]) * 1.5, at)
			if gap < CafeData.BY_DOOR and not cells.has(c + Pieces.DIRS[d]):
				doors.append([gap, c + Pieces.DIRS[d]])
	doors.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for door: Array in doors:
		var inside := _spread(base, rooms, door[1], at)
		if _any_table(base, rooms, inside):
			return inside
	return cells


## The square something stands on. Out on the sand that's the storey nearest to it, over or under.
static func square(at: Vector3) -> Vector3i:
	var c := NeighbourRoom.cell_at(at)
	return c if absf(Pieces.level_y(c.y) - at.y) <= absf(Pieces.level_y(c.y + 1) - at.y) else c + Vector3i.UP


static func holds(cells: Dictionary, at: Vector3) -> bool:
	var c := NeighbourRoom.cell_at(at)
	for up: int in [0, -1, 1]:
		if cells.has(c + Vector3i(0, up, 0)) and absf(Pieces.level_y(c.y + up) - at.y) < CafeData.FLOOR:
			return true
	return false


## As far as somebody can paint.
static func paintable(c: Vector3i, at: Vector3) -> bool:
	return _flat(Pieces.center(c), at) < CafeData.REACH - 1.5 and absf(Pieces.level_y(c.y) - at.y) < CafeData.HIGH


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Every bit of floor one can walk to from there without a door: all of it between four walls, else what's near the sign.
static func _spread(base: Base, rooms: NeighbourRoom, start: Vector3i, at: Vector3) -> Dictionary:
	var room := _flood(base, rooms, start, at, CafeData.HALL)
	return room if not room.is_empty() else _flood(base, rooms, start, at, CafeData.ROOMY)


static func _flood(base: Base, rooms: NeighbourRoom, start: Vector3i, at: Vector3, far: float) -> Dictionary:
	var cells := {start: true}
	var todo: Array[Vector3i] = [start]
	var i := 0
	while i < todo.size():
		var c := todo[i]
		i += 1
		for d in 4:
			var side := c + Pieces.DIRS[d]
			if cells.has(side) or walled(base, rooms, c, d):
				continue
			if _stands(base, side) and _flat(Pieces.center(side), at) < far:
				cells[side] = true
				todo.append(side)
			elif far > CafeData.ROOMY:
				return {}                  # it goes on without a wall: not a room
	return cells


## Is there something to stand on in that cell: a floor, or dry ground that isn't quite level?
static func _stands(base: Base, c: Vector3i) -> bool:
	if base.is_room(c) or Pieces.role(base.kind_in(Base.key(c, 0))) in ["floor", "hatch"]:
		return true
	var at := Pieces.center(c)
	var y := base.world.ground_at(at + Vector3.UP * CafeData.FLOOR)
	return absf(y - at.y) < CafeData.FLOOR and not base.is_wet(Vector3(at.x, y + 0.18, at.z))


## Does the place end at this side of the cell?
static func walled(base: Base, rooms: NeighbourRoom, c: Vector3i, d: int) -> bool:
	var side := c + Pieces.DIRS[d]
	var p := rooms.edge(c, d)
	if p != null and (rooms.mostly_wall(p.kind) or p.kind == ReefHome.DOOR):
		return true
	if base.is_room(c) != base.is_room(side) or base.is_dug(c) != base.is_dug(side):
		return true
	var both := [ReefRooms.kind_at(base, c), ReefRooms.kind_at(base, side)]
	return both[0] != both[1] and (ReefHome.DOME in both or ReefHome.TUNNEL in both)


static func _any_table(base: Base, rooms: NeighbourRoom, cells: Dictionary) -> bool:
	for c: Vector3i in cells:
		for up: int in [0, -1, 1]:
			for p: Base.Piece in rooms.free.get(c + Vector3i(0, up, 0), []):
				if is_table(p) and (holds(cells, p.pos) or CafeLoft.held(base, cells, p.pos)):
					return true
	return false


## Tables and seats: where guests may end up.
static func for_guests(p: Base.Piece) -> bool:
	return is_table(p) or Pieces.LIST[p.kind].has("seat") or p.kind == ElectricData.BAR


static func is_table(p: Base.Piece) -> bool:
	var info: Dictionary = Pieces.LIST[p.kind]
	if info.slot != "free" or info.get("small", false) or info.get("flat", false) or info.get("wall_prop", false) or info.get("station", false):
		return false
	if not (info.get("table", false) or p.kind.contains("table")):
		return false
	var top := Base.top_of(p) - p.pos.y
	return top > 0.3 and top < 1.15


func look() -> void:
	board = null
	counter = null
	stoves.clear()
	cooks.clear()
	gear.clear()
	tables.clear()
	places.clear()
	bars.clear()
	stools.clear()
	comforts.clear()
	upstairs = false
	rooms.index()
	var signs: Array = rooms.kinds.get(CafeData.SIGN, [])
	var seats: Array[Base.Piece] = []
	var middle := NeighbourRoom.cell_at(sign_piece.pos)
	under = base.is_room(middle) and Pieces.center(middle).y < 0.0
	var wide := ceili(CafeData.REACH / Pieces.CELL)
	for y in range(-3, 4):
		for x in range(-wide, wide + 1):
			for z in range(-wide, wide + 1):
				var c := middle + Vector3i(x, y, z)
				for p: Base.Piece in rooms.free.get(c, []):
					if (base.world.cafe.holder(p.pos) if for_guests(p) else owner_of(p.pos, signs)) == sign_piece.id:
						_take_in(p, seats)
				for slot in 2:
					var deck := base.piece_in(Base.key(c, slot))
					if deck != null and RoomFinishes.floor_face(deck, 0) and RoomFinishes.on_face(deck, 0).x > 0:
						comforts["soft"] = true
				for d in 2:
					var wall := rooms.edge(c, d)
					if wall != null and (RoomFinishes.on_face(wall, 0).x > 0 or RoomFinishes.on_face(wall, 1).x > 0):
						comforts["walls"] = true
	tables.sort_custom(func(a: Base.Piece, b2: Base.Piece) -> bool: return a.id < b2.id)
	stoves.sort_custom(func(a: Base.Piece, b2: Base.Piece) -> bool: return a.id < b2.id)
	_seat_people(seats)


func _take_in(p: Base.Piece, seats: Array[Base.Piece]) -> void:
	for comfort: String in Cosy.given(p.kind, p.data):
		comforts[comfort] = true
	match p.kind:
		CafeData.BOARD:
			if board == null or p.pos.distance_squared_to(sign_piece.pos) < board.pos.distance_squared_to(sign_piece.pos):
				board = p
		CafeData.PASS:
			if counter == null or p.id < counter.id:
				counter = p
		CafeData.LANTERN:
			comforts["light"] = true
		CafeData.TANK:
			comforts["keepsake"] = true
	if KitchenRules.is_stove(p.kind):
		stoves.append(p)
	if p.kind in COOKS:
		cooks.append(p)
	if p.kind in ElectricData.KINDS:
		gear.append(p)
	if p.kind == ElectricData.BAR:
		bars.append(p)
	elif is_table(p):
		tables.append(p)
	elif Pieces.LIST[p.kind].has("seat") and not p.kind in LOUNGE:
		seats.append(p)


## Every seat goes to the table it stands at, and gets its own spot for a plate.
func _seat_people(seats: Array[Base.Piece]) -> void:
	var pairs: Array = []
	for table: Base.Piece in tables + bars:
		if Pieces.LIST[table.kind].has("seat"):
			_own_cushion(table)
			continue
		for seat: Base.Piece in seats:
			if absf(seat.pos.y - table.pos.y) > 0.4 or seat.pos.distance_squared_to(table.pos) > 3.4 ** 2:
				continue
			var size := Base.size_of(seat.kind, seat.data)
			var spots := [0.0] if size.x < 1.45 else [-0.43, 0.43]
			for i in spots.size():
				var row := _place(table, seat, float(spots[i]), i)
				if not row.is_empty():
					pairs.append(row)
	pairs.sort_custom(func(a: Dictionary, b2: Dictionary) -> bool: return a.gap < b2.gap)
	var used := {}
	for row: Dictionary in pairs:
		var chair := "%d:%d" % [row.seat, row.part]
		if used.has(chair):
			continue
		var free := true
		for other: Dictionary in places:
			if other.plate.distance_squared_to(row.plate) < APART * APART:
				free = false
				break
		if free:
			used[chair] = true
			places.append(row)
	for row: Dictionary in places:
		_surroundings(row)
	places.sort_custom(func(a: Dictionary, b2: Dictionary) -> bool: return a.key < b2.key)
	if not bars.is_empty():
		stools = places.filter(func(row: Dictionary) -> bool: return piece(row.table) in bars)
		places = places.filter(func(row: Dictionary) -> bool: return not piece(row.table) in bars)
	for row: Dictionary in places:
		if CafeLoft.holding(base, piece(row.table).pos) != null:
			row.near.up = true
			upstairs = true


func _place(table: Base.Piece, seat: Base.Piece, along: float, part: int) -> Dictionary:
	var deep: float = Homely.SEAT_IN.get(seat.kind, RoomFurniture.SEAT_IN.get(seat.kind, 0.02))
	var rest := seat.pos + Vector3(along, float(Pieces.LIST[seat.kind].seat) - 0.34, deep).rotated(Vector3.UP, seat.yaw)
	var size := Base.size_of(table.kind, table.data) * 0.5
	var local := (rest - table.pos).rotated(Vector3.UP, -table.yaw)
	if table.kind == ElectricData.BAR and (local.z < size.z or absf(local.x) > size.x):
		return {}                           # behind it somebody works
	var edge := Vector3(clampf(local.x, -size.x, size.x), 0, clampf(local.z, -size.z, size.z))
	if table.kind in ["dinner_table", CafeLoft.TABLE]:
		var out := Vector2(local.x, local.z)
		edge = Vector3(out.normalized().x, 0, out.normalized().y) * minf(0.86 if table.kind == "dinner_table" else 0.48, out.length())
	if table.kind in CafeBelt.KINDS:
		edge = CafeBelt.edge(table.kind, local)
	if table.kind in LivelyData.RAILS:
		edge = RailTrack.edge(table.kind, local)
		if not edge.is_finite():
			return {}
	var toward := Vector3(edge.x - local.x, 0, edge.z - local.z)
	var gap := toward.length()
	if gap > GAP or gap < 0.04:
		return {}
	toward = toward.normalized()
	var face := toward.rotated(Vector3.UP, table.yaw)
	if not seat.kind in TURNS:
		var forward := Vector3.FORWARD.rotated(Vector3.UP, seat.yaw)
		if Homely.SEAT_IN.has(seat.kind) or RoomFurniture.SEAT_IN.has(seat.kind):
			forward = -forward
		if forward.dot(face) < -0.1:
			return {}                       # its back is to the table
	var inward := minf(0.24, maxf(0.05, minf(size.x, size.z) * 0.62))
	if table.kind == CafeLoft.TABLE:
		inward = 0.16                       # a small top: three plates only fit near its edge
	if table.kind in CafeBelt.KINDS:
		inward = 0.165                      # on the wood, with the stream behind it
	if table.kind in LivelyData.RAILS:
		inward = 0.170                      # and here with the rails behind it
	var plate := edge + toward * inward
	var top := Base.top_of(table) + 0.02
	var at := table.pos + plate.rotated(Vector3.UP, table.yaw)
	return {"key": "%d:%d:%d" % [table.id, seat.id, part], "table": table.id, "seat": seat.id, "part": part, "gap": gap,
		"rest": rest, "face": face, "plate": Vector3(at.x, top, at.z)}


## A low table with its own cushion.
func _own_cushion(table: Base.Piece) -> void:
	var rest := Homely.seat_pose(table, base.world)
	var face := (table.pos - rest).slide(Vector3.UP)
	if face.length_squared() < 0.02:
		return
	face = face.normalized()
	var at := table.pos - face * 0.12
	places.append({"key": "%d:%d:0" % [table.id, table.id], "table": table.id, "seat": table.id, "part": 0, "gap": 0.3,
		"rest": rest, "face": face, "plate": Vector3(at.x, Base.top_of(table) + 0.02, at.z)})


## What somebody would like about this seat.
func _surroundings(row: Dictionary) -> void:
	var near := {}
	var c := NeighbourRoom.cell_at(row.rest)
	if base.is_room(c) and base.is_pod(c):
		near.window = true
	for d in 4:
		var edge := rooms.edge(c, d)
		if edge != null and Pieces.role(edge.kind) == "window" or (edge == null or Pieces.role(edge.kind) == "rail") and rooms.sea_facing(c, d) and not rooms.covered(c):
			near.window = true
	for x in range(-1, 2):
		for z in range(-1, 2):
			for p: Base.Piece in rooms.free.get(c + Vector3i(x, 0, z), []):
				if p.kind in FIRES and p.pos.distance_squared_to(row.rest) < 4.2 ** 2:
					near.fire = true
	var alone := true
	var rails: bool = piece(row.table).kind in LivelyData.RAILS      # one long table, however many tiles it has
	for table: Base.Piece in tables:
		if rails and table.kind in LivelyData.RAILS:
			continue
		if table.id != row.table and table.pos.distance_squared_to(piece(row.table).pos) < 3.2 ** 2:
			alone = false
	if alone:
		near.quiet = true
	if places.filter(func(o: Dictionary) -> bool: return o.table == row.table or rails and piece(o.table).kind in LivelyData.RAILS).size() >= 3:
		near.company = true
	row.near = near


## What guests can't come without, or "".
func missing(menu: Array) -> String:
	if tables.is_empty():
		return "Put a table next to the sign"
	if places.is_empty():
		return "Put a stool at the table"
	if menu.is_empty():
		return "Cook something and hold it up to the sign"
	return ""


## The one thing to do next. A fire isn't a must, food from anywhere will do, but it's a good start.
func step(menu: Array) -> String:
	if menu.is_empty() and not places.is_empty() and cooks.is_empty():
		return "Put a campfire near the table"
	return missing(menu)


## The piece that step asks for, so the hammer can have it ready.
func next_piece() -> String:
	if tables.is_empty():
		return "table"
	if places.is_empty():
		return "stool"
	return "campfire" if cooks.is_empty() else ""


## Where the menu is read: the board, or the sign until there is one.
func reads() -> Base.Piece:
	return board if board != null else sign_piece


func place(key: String) -> Dictionary:
	for row: Dictionary in places + stools:
		if row.key == key:
			return row
	return {}


## Somewhere a person can stand to use a piece, near where they come from.
func beside(p: Base.Piece, from: Vector3) -> Vector3:
	var list := sides(p, from)
	return list[0] if not list.is_empty() else Vector3.INF


## Every side of a piece with room to stand, the nearest first.
func sides(p: Base.Piece, from: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if p == null:
		return out
	var first := NeighbourRoom.cell_at(p.pos)
	var half := Base.size_of(p.kind, p.data) * 0.5
	for i in 4:
		var dir := Vector3(Pieces.DIRS[i])
		var to := p.pos + (dir * (Vector3(half.x, 0, half.z).dot(dir.abs()) + 0.42)).rotated(Vector3.UP, p.yaw)
		var cell := NeighbourRoom.cell_at(to)
		var at := walk.surface(cell, Vector2(to.x - Pieces.center(cell).x, to.z - Pieces.center(cell).z))
		if at.is_finite() and walk.clear_at(at) and (cell == first or walk._adjacent_open(first, cell)):
			out.append(at)
	if out.size() < 2 and CafeLoft.holding(base, p.pos) != null:
		out.append_array(CafeLoft.round_about(walk, p, half))
	var far := {}
	for at in out:
		far[at] = at.distance_squared_to(from) + (1000.0 if walk.in_way(at) else 0.0)
	out.sort_custom(func(a: Vector3, b: Vector3) -> bool: return far[a] < far[b])
	return out


## The way to a piece: {points, doors}, from whichever side it can be reached.
func way_to(p: Base.Piece, from: Vector3) -> Dictionary:
	var list := sides(p, from)
	for at: Vector3 in list:
		var trail := walk.route(from, at)
		if not trail.is_empty():
			return trail
	# Between a table and the wall there's often no way through the middle of the cell: come in
	# straight from the cell next door.
	for at: Vector3 in list:
		var c := NeighbourRoom.cell_at(at)
		for d in 4:
			var side := c + Pieces.DIRS[d]
			var near := walk.stand(side)
			if not near.is_finite() or absf(near.y - at.y) > 0.6 or walk._across(side, (d + 2) % 4) != 0:
				continue
			var leg := walk._local_path(c, near, at)
			if leg.is_empty():
				continue
			var trail := walk.route(from, near)
			if not trail.is_empty():
				trail.points.append_array(leg)
				return trail
	return {}


## The same way backwards, from a piece out to `to`.
func way_from(p: Base.Piece, to: Vector3, near: Vector3) -> Dictionary:
	var trail := way_to(p, to)
	if trail.is_empty():
		return {}
	var points: PackedVector3Array = trail.points.duplicate()
	points.reverse()
	if points[0].distance_to(near) > 0.05:
		if not walk._clear_line(near, points[0], p.id):
			return {}
		points.insert(0, near)
	var doors := {}
	for i: int in trail.doors:
		doors[points.size() - 1 - i] = trail.doors[i]
	return {"points": points, "doors": doors}


## In front of the board, the stove or the pass: the side its face looks to.
func before(p: Base.Piece, metres: float, along := 0.0) -> Vector3:
	if p == null:
		return Vector3.INF
	var at := p.pos + Vector3(along, 0, metres).rotated(Vector3.UP, p.yaw)
	var c := NeighbourRoom.cell_at(at)
	var spot := walk.surface(c, Vector2(at.x - Pieces.center(c).x, at.z - Pieces.center(c).z))
	return spot if spot.is_finite() and walk.clear_at(spot) else Vector3.INF
