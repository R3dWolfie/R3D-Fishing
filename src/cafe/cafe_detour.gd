class_name CafeDetour
extends RefCounted
## Somebody builds while guests are on their way. Whoever finds the rest of their way closed plans it
## again from where they are: another way round the new table, another sea door to swim in by. Without
## any way out a guest stays where they are until there is one. On the host, and only looked at when
## something was built or taken down.

const STEP := 0.3                      # between two looks at the way ahead
const PATIENT := 75.0                  # so long somebody waits for a way out

const MOVES := ["rowing", "walking", "seating", "going"]


## The number that changes with every piece built or taken away around this guest.
static func _layout(g: CafeGuests, v: Dictionary) -> int:
	if v.has("on"):
		var ship: Ship = g.cafe.world.shipyard.ships.get(v.on)
		return ship.cabin.changes if ship != null and ship.cabin != null else -1
	return g.cafe.world.neighbours._layout


## Called for every guest. True when they've just taken another way.
static func mind(g: CafeGuests, v: Dictionary, s: CafeSite, at: Vector3) -> bool:
	if s == null or not v.phase in MOVES:
		v.erase("layout")
		return false
	var now := _layout(g, v)
	if not v.has("layout"):
		v["layout"] = now                       # just planned
		return false
	if v.layout == now:
		return false
	if v.plan.has("climbs"):
		var climbs: Array = v.plan.climbs
		var gone := NeighbourPose.elapsed(v.plan)
		if v.phase == "going" and gone > float(climbs[0]):
			return false
		if v.phase != "going" and gone < float(climbs[1]):
			return false                        # first over the side, then they look round
	if v.way.get("kind", "") == "swim" and v.phase in ["walking", "seating"] and _swimming(g, at):
		if passes(g.cafe.world.base, v.way.swim):
			return false                        # what's behind the door they see when they're in
		v.layout = now
		return _other_door(g, v, s, at)
	v.layout = now
	if v.phase == "rowing":
		return _other_berth(g, v, s, at)
	var free := _deck_free(v, s) if v.has("on") else _free(g.cafe.world, v)
	if v.phase == "going":
		var way_open: bool = v.way.get("kind", "") != "swim" or passes(g.cafe.world.base, v.way.swim) or _swimming(g, at)
		if free and way_open:
			return false
		if v.has("on"):
			return _down_again(g, v, s, at)
		g._leave(v, at)
		return true
	if free:
		return false
	_again(g, v, s, at)
	return true


# ------------------------------------------------------------------ is it still free?

## What's still ahead of them, every few centimetres.
static func _ahead(plan: Dictionary, until := INF) -> PackedVector3Array:
	var out := PackedVector3Array()
	var points: PackedVector3Array = plan.points
	var times: PackedFloat32Array = plan.times
	var now := NeighbourPose.elapsed(plan)
	for i in range(1, points.size()):
		if times[i] <= now or times[i] > until:
			continue
		var from := points[i - 1].lerp(points[i], clampf(inverse_lerp(times[i - 1], times[i], now), 0.0, 1.0))
		var steps := maxi(1, ceili(from.distance_to(points[i]) / STEP))
		for k in steps:
			out.append(from.lerp(points[i], float(k) / steps))
	if until == INF and not points.is_empty():
		out.append(points[-1])
	return out


static func _free(world: World, v: Dictionary) -> bool:
	var walk := world.neighbours.walk
	var trail := _ahead(v.plan)
	for i in trail.size():
		if world.base.is_wet(trail[i] + Vector3.UP * 0.3):
			continue                            # that's the swim, see passes()
		if i > 1 and not walk.clear_at(trail[i]):
			return false
		if i > 0 and sealed(world, trail[i - 1], trail[i]):
			return false
	return true


## Is there a wall between two places close together?
static func sealed(world: World, a: Vector3, b: Vector3) -> bool:
	var from := NeighbourRoom.cell_at(a)
	var d := Pieces.DIRS.find(NeighbourRoom.cell_at(b) - from)
	return d >= 0 and world.neighbours.walk._across(from, d) < 0


## Can somebody still swim that way, or is there glass where the door was?
static func passes(base: Base, swim: PackedVector3Array) -> bool:
	for i in range(1, swim.size()):
		var steps := maxi(1, ceili(swim[i - 1].distance_to(swim[i]) / 0.2))
		for k in steps:
			var a := Pieces.cell_of(swim[i - 1].lerp(swim[i], float(k) / steps))
			var b := Pieces.cell_of(swim[i - 1].lerp(swim[i], (k + 1.0) / steps))
			if a == b or not base.is_room(a) and not base.is_room(b):
				continue
			if a.y != b.y:
				if not base.has_hatch(a if a.y > b.y else b) and not ReefRooms.way_down(base, a if a.y > b.y else b):
					return false
				continue
			var d := Pieces.DIRS.find(b - a)
			if d < 0:
				continue
			var edge := base.piece_in(Base.edge_key(a, d))
			if edge != null and base.reef.doors.has(edge):
				continue
			if edge != null or not base.is_room(a) or not base.is_room(b):
				return false
	return true


static func _swimming(g: CafeGuests, at: Vector3) -> bool:
	return g.cafe.world.base.is_wet(at + Vector3.UP * 0.4)


static func _deck_free(v: Dictionary, s: CafeDeck) -> bool:
	var until := float(v.plan.climbs[0]) if v.phase == "going" and v.plan.has("climbs") else INF
	var trail := _ahead(v.plan, until)
	for i in range(1, trail.size()):
		if s.path.near(trail[i], 0.24) == Vector3.INF and trail[i].y > WillowModel.DECK_Y - 0.05:
			return false
	return true


# ------------------------------------------------------------------ another way

## On foot: to the board or to a chair, the same one if they can still get there.
static func _again(g: CafeGuests, v: Dictionary, s: CafeSite, at: Vector3) -> void:
	if v.phase == "walking":
		var goal := s.before(s.reads(), 1.15)
		var trail := s.route(at, goal) if goal.is_finite() else {}
		if not trail.is_empty():
			trail = shorter(g, v, trail)
			var plan := NeighbourPose.make(trail, NeighbourPose.WAIT, 0, s.reads().pos - goal)
			if v.plan.has("moored"):
				plan.moored = v.plan.moored
			g._go(v, "walking", plan)
			return
	if g._to_seat(v, s, at):
		return
	v.key = ""
	if not g._to_seat(v, s, at):
		g._leave(v, at)


## A way ashore begins in the middle of the floor somebody stands on. In the middle of a walk that
## would be a step back first, so what can be left out is left out.
static func shorter(g: CafeGuests, v: Dictionary, trail: Dictionary) -> Dictionary:
	if v.has("on"):
		return trail
	var points: PackedVector3Array = trail.points
	while points.size() > 2 and not trail.doors.has(1) and not trail.doors.has(2) and _straight(g.cafe.world, points[0], points[2]):
		points.remove_at(1)
		var doors := {}
		for i: int in trail.doors:
			doors[i - 1] = trail.doors[i]
		trail.doors = doors
	trail.points = points
	return trail


static func _straight(world: World, a: Vector3, b: Vector3) -> bool:
	if absf(a.y - b.y) > 0.1 or not world.neighbours.walk._clear_line(a, b):
		return false
	var steps := maxi(1, ceili(a.distance_to(b) / STEP))
	for i in steps:
		if sealed(world, a.lerp(b, float(i) / steps), a.lerp(b, (i + 1.0) / steps)):
			return false
	return true


## Still in the boat: does it lie anywhere people can get in from?
static func _other_berth(g: CafeGuests, v: Dictionary, s: CafeSite, at: Vector3) -> bool:
	var way: Dictionary = v.way
	var seat := s.place(v.key)
	if seat.is_empty():
		return false                            # they find another one when they're here
	var open := passes(g.cafe.world.base, way.swim) if way.kind == "swim" else true
	if open and g.cafe.ways._clear_water(at, way.dock, 0.0) and not s.way_to(s.piece(seat.seat), way.land).is_empty():
		return false
	for other: Dictionary in g.cafe.ways.of(s, s.piece(seat.seat), s.layout):
		if other.kind != "foot" and g._berth_free(other.dock) and g.cafe.ways._clear_water(at, other.dock, 0.0):
			v.way = other
			g._go(v, "rowing", CafeGuests._row(at, other.dock))
			return true
	g._leave(v, at)
	return true


## In the water, and the door is gone: up, over to the next one and down again. The boat stays where it is.
static func _other_door(g: CafeGuests, v: Dictionary, s: CafeSite, at: Vector3) -> bool:
	var seat := s.place(v.key)
	var other := _joined(g, v.way, s, s.piece(seat.seat) if not seat.is_empty() else s.reads(), Vector3.INF)
	var up: PackedVector3Array = [at, Vector3(v.way.swim[1].x, at.y, v.way.swim[1].z), v.way.swim[0]]
	if other.is_empty():
		g._go(v, "going", NeighbourPose.make({"points": PackedVector3Array([at, v.way.swim[0], v.way.dock]), "doors": {}}, NeighbourPose.WAIT, 0, Vector3.BACK, CafeGuests.SWIM))
		return true
	v.way = other
	up.append_array(other.swim)
	var trail := {"points": up, "doors": {}}
	var goal := s.before(s.reads(), 1.15)
	var walk := s.route(other.land, goal) if goal.is_finite() else {}
	if walk.is_empty():
		walk = {"points": PackedVector3Array([other.land]), "doors": {}}
	for i: int in walk.doors:
		trail.doors[i + up.size()] = walk.doors[i]
	trail.points.append_array(walk.points)
	var plan := NeighbourPose.make(trail, NeighbourPose.WAIT, 0, s.reads().pos - (trail.points[-1] as Vector3), CafeGuests.SWIM)
	plan.moored = other.dock
	g._go(v, "walking", plan)
	return true


## The boat's own place with the door of another way: they swim over to it along the surface. {} for none.
static func _joined(g: CafeGuests, way: Dictionary, s: CafeSite, goal: Base.Piece, inside: Vector3, seat := {}) -> Dictionary:
	for other: Dictionary in g.cafe.ways.of(s, goal, s.layout):
		if other.kind != "swim" or not passes(g.cafe.world.base, other.swim) or not g.cafe.ways._clear_water(way.dock, other.dock, 0.0):
			continue
		if inside.is_finite() and _to_door(s, inside, other.land, seat).is_empty():
			continue
		var swim := PackedVector3Array([(way.swim as PackedVector3Array)[0]])
		swim.append_array(other.swim)
		return {"kind": "swim", "dock": way.dock, "sea": way.sea, "land": other.land, "swim": swim}
	return {}


## On foot to a sea door. Whoever sits at a table gets up beside the chair first.
static func _to_door(s: CafeSite, at: Vector3, land: Vector3, seat: Dictionary) -> Dictionary:
	var trail := s.route(at, land)
	return trail if not trail.is_empty() or seat.is_empty() else s.way_from(s.piece(seat.seat), land, at)


## Going home on foot and through the water: the way they came, or another one. Sets v.way. {} when
## there's none at all just now.
static func out(g: CafeGuests, v: Dictionary, at: Vector3) -> Dictionary:
	var walk := g.cafe.world.neighbours.walk
	var s := g.cafe.site(v.place)
	var way: Dictionary = v.way
	if way.kind == "foot" and at.distance_to(way.land) < 0.6:
		return {"points": PackedVector3Array([at, way.land]), "doors": {}}      # there already
	var open: bool = way.kind != "swim" or passes(g.cafe.world.base, way.swim)
	var trail := walk.route(at, way.land)
	var seat := s.place(v.key) if s != null and trail.is_empty() else {}
	if not seat.is_empty():
		trail = s.way_from(g.cafe.world.base.pieces[seat.seat], way.land, at)
	if open and not trail.is_empty():
		return trail
	if s == null or s.places.is_empty():
		return {}
	var chair := s.piece(seat.seat if not seat.is_empty() else s.places[0].seat)
	if way.kind == "swim":
		var other := _joined(g, way, s, chair, at, seat)
		if not other.is_empty():
			v.way = other
			return _to_door(s, at, other.land, seat)
		return {}
	for other: Dictionary in g.cafe.ways.of(s, chair, s.layout):
		var there := walk.route(at, other.land) if other.kind != "swim" else {}
		if there.is_empty() and not seat.is_empty() and other.kind != "swim":
			there = s.way_from(chair, other.land, at)          # up from their chair first
		if not there.is_empty() and (other.kind == "foot" or g._berth_free(other.dock)):
			v.way = other
			return there
	return {}


## Nothing leads out: they stay for now. False once they've waited long enough.
static func stays(v: Dictionary) -> bool:
	v["waited"] = float(v.get("waited", 0.0)) + (1.5 if v.phase == "riding" else 0.0)
	return v.waited < PATIENT


## On the Willow: down to the boat past what was built.
static func _down_again(g: CafeGuests, v: Dictionary, s: CafeSite, at: Vector3) -> bool:
	var trail: Dictionary = (s as CafeDeck).path.route(at, v.way.land, 0.45)
	if trail.is_empty():
		return false
	g._go(v, "going", g.cafe.afloat.with_climb(v, trail, NeighbourPose.WAIT, 0, v.plan.face, true))
	return true
