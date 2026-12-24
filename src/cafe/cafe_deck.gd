class_name CafeDeck
extends CafeSite
## A restaurant on the Willow. The same tables, seats and rules as ashore, but every place is in the
## ship's own space, so nothing has to be worked out again when she turns or rides a wave. Guests
## come aboard over the side where no wall stands, or else over the bow.

const BESIDE := 1.08               # how far a rowing boat lies off the hull, middle to side
const BESIDE_BIG := 1.40
const ACROSS := 1.12               # and across the bow
const ROWS := [1, 0, 2]            # where a guest climbs over the side, amidships first
const TWO := "Only one sign on board"
const COCONUT := "Guests can't row down to her. The Willow is the one for guests"
const LONG_STOVE := "It's too long for a boat. A clay stove does it all"

var ship: Ship
var path := DeckPath.new()
var gates: Array[Dictionary] = []  # {id, dock, big, heading, climb, land, away}
var _known := {}                   # number -> the piece in the ship's space


## The sign standing on this ship, null for none.
static func sign_on(on: Ship) -> Cabin.Room:
	if on.cabin == null or on.cabin.sign_id == 0 or on.berth == Ship.Berth.BUILDING:
		return null
	return on.cabin.rooms.get(on.cabin.sign_id)


## Why a piece of the restaurant can't stand on this ship, "" when it can.
static func why_not(on: Ship, kind: String) -> String:
	if not kind in CafeData.KINDS:
		return ""
	var need := on.yard.world.cafe.need_shells(kind)
	if not need.is_empty():
		return need
	if kind != CafeData.SIGN:
		return ""
	if on.cabin.sign_id > 0:
		return TWO
	return on.yard.world.cafe.elsewhere("")


func setup_on(on: Ship) -> void:
	ship = on
	var world := on.yard.world
	setup(world.base, world.neighbours.rooms, world.neighbours.walk, null)


func piece(id: int) -> Base.Piece:
	return _known.get(id)


func out(at: Vector3) -> Vector3:
	return ship.global_transform * (ship._body.transform * at)


func into(at: Vector3) -> Vector3:
	return ship._body.transform.affine_inverse() * (ship.global_transform.affine_inverse() * at)


func route(from: Vector3, to: Vector3) -> Dictionary:
	return path.route(from, to)


func look() -> void:
	board = null
	counter = null
	stoves.clear()
	cooks.clear()
	tables.clear()
	places.clear()
	comforts.clear()
	_known.clear()
	sign_piece = null
	path.survey(ship.cabin)
	gates.clear()
	for room: Cabin.Room in ship.cabin.rooms.values():
		if not Cabin.free_piece(room.kind):
			if room.kind in Cosy.WINDOWS:
				comforts["walls"] = true
			continue
		var p := Base.Piece.new()
		p.id = CocoThings.number(ship.id, room.id)
		p.kind = room.kind
		p.pos = room.pos
		p.yaw = room.yaw
		p.data = room.data
		_known[p.id] = p
		if room.id == ship.cabin.sign_id:
			sign_piece = p
	if sign_piece == null:
		_find_gates()
		return
	var seats: Array[Base.Piece] = []
	for p: Base.Piece in _known.values():
		_take_in(p, seats)
	tables.sort_custom(func(a: Base.Piece, b: Base.Piece) -> bool: return a.id > b.id)
	stoves.sort_custom(func(a: Base.Piece, b: Base.Piece) -> bool: return a.id > b.id)
	_seat_people(seats)
	_find_gates()


## The ship's data for a piece may be a new dictionary after news from the host.
func fresh(p: Base.Piece) -> Base.Piece:
	if p != null:
		var room: Cabin.Room = ship.cabin.rooms.get(-p.id & 0xffff)
		if room != null:
			p.data = room.data
	return p


func _surroundings(row: Dictionary) -> void:
	var near := {"window": true}                  # the sea is on every side
	for p: Base.Piece in _known.values():
		if p.kind in FIRES and p.pos.distance_squared_to(row.rest) < 3.4 ** 2:
			near.fire = true
	if tables.size() == 1 or places.filter(func(o: Dictionary) -> bool: return o.table == row.table).size() == 1:
		near.quiet = true
	if places.filter(func(o: Dictionary) -> bool: return o.table == row.table).size() >= 3:
		near.company = true
	row.near = near


func step(menu: Array) -> String:
	if menu.is_empty() and not places.is_empty() and cooks.is_empty():
		return "Put a clay stove near the table"
	return missing(menu)


func next_piece() -> String:
	var kind := super()
	return "stove" if kind == "campfire" else kind


# ------------------------------------------------------------------ where people stand

func sides(p: Base.Piece, from: Vector3) -> Array[Vector3]:
	var out_: Array[Vector3] = []
	if p == null:
		return out_
	var half := Base.size_of(p.kind, p.data) * 0.5
	for i in 4:
		var dir := Vector3(Pieces.DIRS[i])
		var to := p.pos + (dir * (Vector3(half.x, 0, half.z).dot(dir.abs()) + 0.34)).rotated(Vector3.UP, p.yaw)
		var at := path.near(to, 0.3)
		if at.is_finite():
			out_.append(at)
	out_.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
	return out_


## As close to it as somebody can get. A chair between two tables is reached with one long step.
func way_to(p: Base.Piece, from: Vector3) -> Dictionary:
	if p == null:
		return {}
	return path.route(from, p.pos, _near_enough(p))


static func _near_enough(p: Base.Piece) -> float:
	var half := Base.size_of(p.kind, p.data) * 0.5
	return Vector2(half.x, half.z).length() + 0.42


## Can a guest get from this gate to that seat?
func leads(g: Dictionary, row: Dictionary) -> bool:
	return g.seats.has(row.key)


func way_from(_p: Base.Piece, to: Vector3, near: Vector3) -> Dictionary:
	return path.route(near, to)


func before(p: Base.Piece, metres: float, along := 0.0) -> Vector3:
	return path.near(p.pos + Vector3(along, 0, metres).rotated(Vector3.UP, p.yaw), 0.75) if p != null else Vector3.INF


# ------------------------------------------------------------------ coming aboard

## One on each side and one at the bow: of all the places somebody could climb over, the one that
## leads to the most seats.
func _find_gates() -> void:
	gates.clear()
	for side: float in [1.0, -1.0]:
		var able: Array[Dictionary] = []
		for row: int in ROWS:
			for along: float in [0.0, 0.45, -0.45]:
				able.append(_side_gate(side, row, along))
		_best(able)
	var bows: Array[Dictionary] = []
	for x: float in [0.66, -0.66]:
		var land := Vector3(x, WillowModel.BENCH, WillowModel.BENCH_Z)
		var bow := -WillowModel.LONG - ACROSS
		bows.append({"id": "bow", "dock": Vector3(0, 0, bow), "big": Vector3(0, 0, bow - 0.32), "heading": Vector3.RIGHT, "away": Vector3.FORWARD, "land": land,
			"climb": PackedVector3Array([Vector3(x, 0.40, bow + 0.25), Vector3(x, 0.66, -4.02), Vector3(x, WillowModel.DECK_Y + 0.92, -3.62), land])})
	_best(bows)


func _best(able: Array[Dictionary]) -> void:
	var best := {}
	for g: Dictionary in able:
		if g.is_empty():
			continue
		g["seats"] = {}
		for row: Dictionary in places:
			var seat := piece(row.seat)
			if path.joined(g.land, seat.pos, _near_enough(seat)):
				g.seats[row.key] = true
		if best.is_empty() or g.seats.size() > best.seats.size():
			best = g
	# No ladder where all it leads to is the back of a table.
	if not best.is_empty() and (places.is_empty() or not best.seats.is_empty()):
		gates.append(best)


## Over the low side beside this row of the little grid, when no wall is in the way.
func _side_gate(side: float, row: int, along: float) -> Dictionary:
	if ship.cabin.slots.has(Vector3i(0 if side < 0.0 else Cabin.COLS, row, 2)):
		return {}
	var z := Cabin.FRONT + Cabin.CELL * (row + 0.5) + along
	var land := path.near(Vector3(side * 1.5, WillowModel.DECK_Y, z), 0.24)
	if not land.is_finite():
		return {}
	var hull := WillowModel.half(z)
	var top := WillowModel.edge_height(z) + 0.06
	return {"id": "left" if side < 0.0 else "right", "dock": Vector3(side * (hull + BESIDE), 0, z), "big": Vector3(side * (hull + BESIDE_BIG), 0, z),
		"heading": Vector3.FORWARD, "away": Vector3(side, 0, 0), "land": land,
		"climb": PackedVector3Array([Vector3(side * (hull + 0.75), 0.36, z), Vector3(side * (hull + 0.22), 0.46, z), Vector3(side * hull, top, z), Vector3(side * (hull - 0.26), top, z), land])}


func gate(id: String) -> Dictionary:
	for g: Dictionary in gates:
		if g.id == id:
			return g
	return {}
