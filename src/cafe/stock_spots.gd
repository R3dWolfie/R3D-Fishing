class_name StockSpots
extends RefCounted
## Where somebody with a rod can sit: a chair behind a rod holder, the end of the pier, the edge of
## a deck, and a beach when there's nothing else. In a place under the sea it's the pool in the
## floor. Looked for once, best first, and again only when something was built; whether a place is
## taken right now is asked every time.
##
##   {at, face, float, deep, seat, rest, kind, back}   seat: a chair's piece id, 0 for the bare planks

const EDGE := 0.17                 # from the edge of the planks: feet over the water
const RAIL := 0.74                 # and behind a rail
const ROPE := 0.56                 # or the ropes of a walkway
const APART := 1.05                # between two people
const FLOATS := 1.0                # and between two floats
const FRIEND := 2.7                # two who fish like to sit within earshot
const SHALLOW := 1.25
const FAR := [6.6, 5.4, 7.6, 4.4]
const TURNS := [0.0, 0.3, -0.3, 0.55, -0.55]
const KEPT := 64                   # spots remembered for one restaurant
const ROUTES := 2                  # ways looked for in one go

var world: World
var walk: NeighbourWalk
var _known := {}                   # sign id: {layout, list, asked}


func forget() -> void:
	_known.clear()


## The best free spot for this fisher, or {}. `others` are the spots of whoever fishes here too.
## Finding a way there costs something, so this may say "ask again" with {"wait": true}.
func pick(s: CafeSite, layout: int, from: Vector3, others: Array) -> Dictionary:
	var row: Dictionary = _known.get(s.sign_piece.id, {})
	if row.is_empty() or int(row.layout) != layout:
		row = {"layout": layout, "list": look(s)}
		_known[s.sign_piece.id] = row
	var able: Array = []
	for spot: Dictionary in row.list:
		if not spot.get("no_way", false) and vacant(spot, others):
			var score: float = spot.score
			for other: Dictionary in others:
				if spot.at.distance_to(other.at) < FRIEND:
					score += 26.0
			able.append([score, spot])
	able.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var tried := 0
	for entry: Array in able:
		var spot: Dictionary = entry[1]
		if from.distance_to(spot.at) < 0.4 or not walk.route(from, spot.at).is_empty():
			return spot
		spot["no_way"] = true
		tried += 1
		if tried >= ROUTES:
			return {"wait": true}
	return {}


## Everything that would do, best first.
func look(s: CafeSite) -> Array:
	var out: Array = []
	if s.under:
		_pools(s, out)
	_chairs(s, out)
	_pier(s, out)
	_decks(s, out)
	if out.is_empty():
		_beach(s, out)
	var home := s.sign_piece.pos
	for spot: Dictionary in out:
		spot.score = float(spot.score) + minf(float(spot.deep), 14.0) * 1.2 - spot.at.distance_to(home) * 0.8
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	return out.slice(0, KEPT)


## Is it still a place to sit, with water in front of it?
func stands(spot: Dictionary) -> bool:
	if int(spot.seat) > 0:
		var p: Base.Piece = world.base.pieces.get(spot.seat)
		return p != null and p.pos.distance_to(spot.rest) < 1.2 and _open(spot.float, spot.kind)
	var floor_at := walk.surface(NeighbourRoom.cell_at(spot.at), _offset(spot.at))
	return floor_at.is_finite() and absf(floor_at.y - spot.at.y) < 0.25 and walk.clear_at(spot.at) and _open(spot.float, spot.kind)


## Nobody sits there, no boat lies where the float goes.
func vacant(spot: Dictionary, others: Array) -> bool:
	for other: Dictionary in others:
		if spot.at.distance_to(other.at) < APART or _flat(spot.float, other.float) < FLOATS:
			return false
	for p: Player in world.players.values():
		if world.isles.player_pos(p).distance_to(spot.at) < 0.85:
			return false
	if world.bay.folk.sits_at(spot.at):
		return false
	for home: Dictionary in world.neighbours.homes.values():
		var plan: Dictionary = home.plan
		var points: PackedVector3Array = plan.points
		if plan.job == NeighbourPose.FISH and not plan.has("stock") and points[-1].distance_to(spot.at) < 0.95:
			return false
		if int(spot.seat) > 0 and plan.job == NeighbourPose.SIT and int(plan.target) == int(spot.seat) and not plan.has("stock"):
			return false
	if spot.kind == "pool":
		return true
	if world.cafe.keeps(int(spot.seat)) or world.cafe.stock.market.lies_at(spot.float, 2.4) or world.delivery.lies_at(spot.float, 2.4):
		return false
	for ship: Ship in world.shipyard.ships.values():
		if _flat(ship.global_position, spot.float) < 3.4:
			return false
	return true


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _offset(at: Vector3) -> Vector2:
	var mid := Pieces.center(NeighbourRoom.cell_at(at))
	return Vector2(at.x - mid.x, at.z - mid.z)


## Open water: deep enough, and no planks, room or pier above it.
func _open(at: Vector3, kind := "deck") -> bool:
	if kind == "pool":
		return world.base.pool_at(at) != null
	if world.terrain.height(at.x, at.z) > -SHALLOW or absf(at.x) < Scenery.PIER_HALF + 0.5 and at.z < Scenery.PIER_START and at.z > Scenery.PIER_END - 0.6:
		return false
	if at.distance_squared_to(world.bay.moored_at()) < 9.0:
		return false
	var c := NeighbourRoom.cell_at(Vector3(at.x, 0.8, at.z))
	return not world.base.slots.has(Base.key(c, 0)) and not world.base.slots.has(Base.key(c, 1)) and not world.base.is_room(c - Vector3i.UP)


## The spot, once a float has somewhere to go, straight ahead or a little to the side.
func _with_float(at: Vector3, face: Vector3, score: float, kind: String, seat := 0, rest := Vector3.INF) -> Dictionary:
	var best := {}
	for turn: float in TURNS:
		for far: float in FAR:
			var to := at + face.rotated(Vector3.UP, turn) * far
			to.y = 0.0
			if not _open(to) or not _open(at + (to - at) * 0.72):
				continue
			var deep := -world.terrain.height(to.x, to.z)
			if best.is_empty() or deep > float(best.deep) + 0.8:
				best = {"at": at, "face": face.rotated(Vector3.UP, turn * 0.5), "float": to, "deep": deep, "seat": seat, "rest": rest if rest.is_finite() else at, "kind": kind, "score": score}
		if not best.is_empty():
			break                      # straight ahead is nicest
	return best


func _add(out: Array, spot: Dictionary) -> void:
	if not spot.is_empty():
		out.append(spot)


## You put a rod holder where you like to fish. So do they, best of all on the chair behind it.
func _chairs(s: CafeSite, out: Array) -> void:
	for holder: Base.Piece in walk.room.kinds.get("rod_holder", []):
		if holder.pos.distance_to(s.sign_piece.pos) > StockData.WALK or int(holder.data.get("who", 0)) != 0:
			continue
		var c := NeighbourRoom.cell_at(holder.pos)
		for x in range(-1, 2):
			for z in range(-1, 2):
				for p: Base.Piece in walk.room.free.get(c + Vector3i(x, 0, z), []):
					if not Pieces.LIST[p.kind].has("seat") or p.kind in CafeSite.LOUNGE or p.pos.distance_to(holder.pos) > 1.9 or absf(p.pos.y - holder.pos.y) > 0.4:
						continue
					var face := (holder.pos - p.pos).slide(Vector3.UP).normalized()
					var deep: float = Homely.SEAT_IN.get(p.kind, RoomFurniture.SEAT_IN.get(p.kind, 0.02))
					var rest := p.pos + Vector3(0, float(Pieces.LIST[p.kind].seat) - 0.34, deep).rotated(Vector3.UP, p.yaw)
					var stand := walk.near_piece(p, s.sign_piece.pos)
					if stand.is_finite():
						_add(out, _with_float(stand, face, 74.0, "chair", p.id, rest))
		# No chair: on the planks right beside it.
		for d in 4:
			var way := Vector3(Pieces.DIRS[d])
			if _open(holder.pos + way * 4.0):
				for side: float in [0.62, -0.62]:
					_edge(out, holder.pos + way.rotated(Vector3.UP, PI * 0.5) * side - way * 0.1, way, 62.0, "holder", true)


## `back` is behind something, so their feet stay on the planks.
func _edge(out: Array, at: Vector3, way: Vector3, score: float, kind: String, back := false) -> void:
	var stand := walk.surface(NeighbourRoom.cell_at(at), _offset(at))
	if stand.is_finite() and walk.clear_at(stand):
		var spot := _with_float(stand, way, score, kind)
		if not spot.is_empty():
			spot["back"] = back
			out.append(spot)


## The end of the pier, two beside each other, then its sides far from where boats tie up.
func _pier(s: CafeSite, out: Array) -> void:
	if s.sign_piece.pos.distance_to(Vector3(0, Scenery.DECK, Scenery.PIER_END)) < StockData.WALK:
		for x: float in [-0.86, 0.34]:
			_edge(out, Vector3(x, Scenery.DECK, Scenery.PIER_END + EDGE), Vector3.FORWARD, 46.0, "pier")
	for z: float in [-58.6, -57.2, -55.8, -36.4, -34.8]:
		for side: float in [1.0, -1.0]:
			var at := Vector3(side * (Scenery.PIER_HALF - EDGE), Scenery.DECK, z)
			if at.distance_to(s.sign_piece.pos) < StockData.WALK:
				_edge(out, at, Vector3(side, 0, 0), 16.0, "pier")


func _decks(s: CafeSite, out: Array) -> void:
	var middle := NeighbourRoom.cell_at(s.sign_piece.pos)
	var wide := ceili(StockData.WALK * 0.62 / Pieces.CELL)
	for x in range(-wide, wide + 1):
		for z in range(-wide, wide + 1):
			var c := Vector3i(middle.x + x, 0, middle.z + z)
			var kind := world.base.kind_in(Base.key(c, 0))
			if Pieces.role(kind) != "floor":
				continue
			var narrow := kind == "walkway"
			var half := DeckSkin.PLANK if narrow else Pieces.CELL * 0.5
			for d in 4:
				var side := c + Pieces.DIRS[d]
				if world.base.slots.has(Base.key(side, 0)) or world.base.slots.has(Base.key(side, 1)):
					continue
				var edge := walk.room.edge(c, d)
				var rail := edge != null and Pieces.role(edge.kind) == "rail"
				if edge != null and not rail:
					continue
				var way := Vector3(Pieces.DIRS[d])
				if world.terrain.height(Pieces.center(side).x, Pieces.center(side).z) > -SHALLOW:
					continue
				var along := way.rotated(Vector3.UP, PI * 0.5)
				for shift: float in ([0.0] if narrow else [0.68, -0.68]):
					# A walkway has its own ropes on every open side: in the middle of it, behind them.
					_edge(out, Pieces.center(c) + way * (half - (RAIL if rail and not narrow else (ROPE if narrow else EDGE))) + along * shift, way, 20.0 if rail or narrow else 32.0, "deck", rail or narrow)


## On the sand with their feet nearly wet.
func _beach(s: CafeSite, out: Array) -> void:
	var from := s.sign_piece.pos
	for i in 20:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 20.0)
		var last := Vector3.INF
		for step in range(1, 29):
			var at := from + dir * step * 1.5
			var h := world.terrain.height(at.x, at.z)
			if h < 0.5:
				break
			if h < 1.3:
				last = Vector3(at.x, h, at.z)
		if last.is_finite():
			_edge(out, last, dir, 8.0, "beach")


## Under the sea: on the edge of the pool in the floor, feet in the water.
func _pools(s: CafeSite, out: Array) -> void:
	var middle := NeighbourRoom.cell_at(s.sign_piece.pos)
	for y in range(-1, 2):
		for x in range(-7, 8):
			for z in range(-7, 8):
				var c := middle + Vector3i(x, y, z)
				if not world.base.is_room(c) or world.base.is_room(c - Vector3i.UP) or world.base.kind_in(Base.key(c, 0)) != "hatch":
					continue
				var mid := Pieces.center(c)
				var deep := mid.y - world.terrain.height(mid.x, mid.z)
				if deep < SHALLOW:
					continue
				for d in 4:
					var way := Vector3(Pieces.DIRS[d])
					var at := mid - way * (Pieces.HOLE + 0.40)
					var stand := walk.surface(c, _offset(at))
					if stand.is_finite() and walk.clear_at(stand):
						var along := way.rotated(Vector3.UP, PI * 0.5) * 0.16
						out.append({"at": stand, "face": way, "float": Vector3(mid.x, mid.y - 0.25, mid.z) + along + way * 0.1, "deep": deep - mid.y, "seat": 0, "rest": stand, "kind": "pool", "score": 90.0})
