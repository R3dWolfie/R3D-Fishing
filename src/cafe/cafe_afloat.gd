class_name CafeAfloat
extends RefCounted
## The restaurant at sea, on the host. Where the Willow lies still, guests row over: they tie up at
## her side, climb aboard and are guests like any other. Everything they do aboard is planned in
## the ship's own space. When she sails they stay for the ride with their boats in tow, and row
## home from wherever she stops. Friends who came in one boat leave together.
##
## A boat goes: in (rowing over), moored (they climb out), parked (tied on behind the ship), back
## (at her side again, they climb in), out (rowing home, in the world's space again).

const STILL := 3.0                 # seconds she has to lie still
const DRIFT := 0.7                 # metres she may drift and still lie still
const TURN := 0.14
const PATIENT := 40.0              # so long they wait aboard for deep water before they push off anyhow
const LEAVES := 5.0                # a boat needs this long from behind the ship to her side
const CLIMB := 1.05                # metres a second over the side
const FIRST_GUESTS := 4            # this many in a new place are easily pleased
const NATIVE_AFTER := 1            # so many guests before somebody turns up who's only met here
const NATIVE_CHANCE := 0.45
const AGAIN_CHANCE := 0.06
const SAIL_WORDS := "Guests row over where the Willow lies still"
const SHALLOW := "Too shallow here for a rowing boat. Go a little further out"
const NO_WAY := "Guests can't get to the table. Leave them a gap or a door, and room to walk"
const ASHORE := "Your restaurant is ashore. Take its sign down there and bring it along"
const ABOARD := "Your restaurant is on board %s. Take its sign down there first"
const SEASICK := "%s gets seasick and stays ashore"

var cafe: Cafe
var decks := {}                    # ship id -> CafeDeck
var _lay := {}                     # ship id -> [where, heading, seconds she has been there]
var _spoke := {}                   # ship id -> true while a ride goes on that somebody has talked about
var _rng := RandomNumberGenerator.new()


func reset() -> void:
	decks.clear()
	_lay.clear()
	_spoke.clear()
	_rng.randomize()


# ------------------------------------------------------------------ which ships, and do they lie still

func ship_of(id: int) -> Ship:
	return cafe.world.shipyard.ships.get(-id >> 16) if id < 0 else null


## The restaurant on this ship as it stands now, null when no sign does.
func deck(id: int) -> CafeDeck:
	var ship := ship_of(id)
	if ship == null or ship.cabin == null or ship.berth == Ship.Berth.BUILDING or ship.cabin.sign_id == 0 or CocoThings.number(ship.id, ship.cabin.sign_id) != id:
		return null
	return deck_on(ship)


func deck_on(ship: Ship) -> CafeDeck:
	var d: CafeDeck = decks.get(ship.id)
	if d == null or d.ship != ship:
		d = CafeDeck.new()
		d.setup_on(ship)
		decks[ship.id] = d
	if d.layout != ship.cabin.changes:
		d.look()
		d.layout = ship.cabin.changes
	for p: Base.Piece in [d.counter, d.board] + d.stoves:
		d.fresh(p)
	return d


## The signs that stand on ships: their numbers.
func signs() -> Array[int]:
	var out: Array[int] = []
	for ship: Ship in cafe.world.shipyard.ships.values():
		if CafeDeck.sign_on(ship) != null:
			out.append(CocoThings.number(ship.id, ship.cabin.sign_id))
	return out


## Is a restaurant open on this ship?
func open_on(ship: Ship) -> bool:
	return CafeDeck.sign_on(ship) != null and cafe.places.get(CocoThings.number(ship.id, ship.cabin.sign_id), {}).get("open", false)


func lies_still(ship: Ship) -> bool:
	return ship.berth in [Ship.Berth.FREE, Ship.Berth.HELD] and float(_lay.get(ship.id, [0, 0, 0.0])[2]) > STILL


func under_way(place: int) -> bool:
	var ship := ship_of(place)
	return ship != null and not lies_still(ship)


func _watch(ship: Ship, delta: float) -> void:
	var at := Vector2(ship.global_position.x, ship.global_position.z)
	var was: Array = _lay.get(ship.id, [])
	if was.is_empty():
		_lay[ship.id] = [at, ship.rotation.y, STILL * 0.5]        # just loaded, or the first look at her
	elif at.distance_to(was[0]) > DRIFT or absf(angle_difference(ship.rotation.y, was[1])) > TURN or not ship.berth in [Ship.Berth.FREE, Ship.Berth.HELD]:
		_lay[ship.id] = [at, ship.rotation.y, 0.0]
	else:
		was[2] = float(was[2]) + delta


# ------------------------------------------------------------------ the tick

func tick(delta: float) -> void:
	var seen := {}
	for id: int in signs() + cafe.boats.values().map(func(b: Dictionary) -> int: return int(b.get("place", 0))):
		var ship := ship_of(id)
		if ship != null and not seen.has(ship):
			seen[ship] = true
			_watch(ship, delta)
			_talk_of_sailing(ship)
	for boat: Dictionary in cafe.boats.values():
		if boat.has("on"):
			_sail(boat)


func aboard(ship: Ship) -> Array:
	return cafe.visits.values().filter(func(v: Dictionary) -> bool: return int(v.get("on", 0)) == ship.id and not v.phase in ["aboard", "homeward"])


## Somebody says something kind when she sets sail with guests on deck, and when she stops.
func _talk_of_sailing(ship: Ship) -> void:
	var moving := float(_lay[ship.id][2]) <= 0.0 and ship.motion.length() > 0.6
	var there := aboard(ship)
	if there.is_empty():
		_spoke.erase(ship.id)
	elif moving and not _spoke.has(ship.id):
		_spoke[ship.id] = true
		var v: Dictionary = there[_rng.randi() % there.size()]
		cafe._says.rpc(v.id, 0, CafeWords.pick(CafeSeafolk.SAILING, v.id))
	elif _spoke.has(ship.id) and lies_still(ship):
		_spoke.erase(ship.id)
		for v: Dictionary in there:
			if v.phase == "riding":
				cafe._says.rpc(v.id, 0, CafeWords.pick(CafeSeafolk.ARRIVED, v.id))
				break


# ------------------------------------------------------------------ rowing over

## Why nobody can come to this deck, "" when they can. `still` leaves out what passes by itself.
func shut(s: CafeDeck, still := false) -> String:
	if s.places.is_empty():
		return "Put a stool at the table"
	if s.gates.is_empty():
		return NO_WAY
	if still:
		return ""
	if not lies_still(s.ship):
		return SAIL_WORDS
	for gate: Dictionary in s.gates:
		if not _path(s, gate, false).is_empty():
			return ""
	return SHALLOW


func reachable(row: Dictionary, s: CafeDeck) -> bool:
	return s.gates.any(func(g: Dictionary) -> bool: return s.leads(g, row))


func region(id: int) -> String:
	var ship := ship_of(id)
	return CafeSeafolk.region(cafe.world, ship.global_position) if ship != null else ""


## Guests this place has had where she lies now.
func been(rec: Dictionary, where: String) -> int:
	return int(rec.get("sea", {}).get("been", {}).get(where, 0))


## The first evening in a new place goes well, whatever happens.
func first_evening(v: Dictionary) -> bool:
	return int(v.get("on", 0)) > 0 and v.get("early", false)


## In the ship's space: from the open water round to her side, bow to bow. {} when there's no way.
## `anyhow` is for going home from a place too shallow to come to: then they push the boat a bit.
func _path(s: CafeDeck, gate: Dictionary, big: bool, anyhow := false) -> Dictionary:
	var held := s.ship.berth == Ship.Berth.HELD
	if held and gate.id != "bow":
		return {}                                  # the jetties are in the way there
	var dock: Vector3 = gate.big if big else gate.dock
	var heading: Vector3 = gate.heading
	var turn := Basis(Vector3.UP, s.ship.rotation.y)
	var flat := Transform3D(turn, Vector3(s.ship.global_position.x, 0.0, s.ship.global_position.z))
	if not anyhow and (not _deep(flat * dock) or not _deep(flat * (dock - heading * 1.6)) or not _deep(flat * (dock + heading * 1.6))):
		return {}
	var away: Vector3 = gate.away
	var isle := _toward_isle(s.ship)
	var ways: Array = []
	for angle: float in [0.0, 0.5, -0.5, 0.95, -0.95, 1.35, -1.35]:
		var dir := away.rotated(Vector3.UP, angle)
		ways.append([-(turn * dir).dot(isle) if isle != Vector3.ZERO else absf(angle), dir])
	ways.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var wide := dock + away * 3.2 - heading * 3.0
	for row: Array in ways:
		var dir: Vector3 = row[1]
		for far: float in [CafeWays.SEA, 34.0, 24.0, 15.0]:
			var sea := dock + dir * far
			if cafe.ways._clear_water(flat * wide, flat * sea, 0.0):
				return {"dock": dock, "sea": sea, "in": _curve(sea, wide, dock - heading * 1.7, dock), "out": _curve(dock, dock + heading * 2.2, dock + away * 3.6 + heading * 3.0, sea)}
	if anyhow:
		var sea := dock + away * 14.0
		return {"dock": dock, "sea": sea, "in": _curve(sea, wide, dock - heading * 1.7, dock), "out": _curve(dock, dock + heading * 2.2, dock + away * 3.6 + heading * 3.0, sea)}
	return {}


func _deep(at: Vector3) -> bool:
	return cafe.world.terrain.height(at.x, at.z) < -0.42


## Off an island people come from its beach.
func _toward_isle(ship: Ship) -> Vector3:
	var where := CafeSeafolk.region(cafe.world, ship.global_position)
	for site: IsleSite in cafe.world.isles.sites.values():
		if IsleStories.PEOPLE[site.index].id == where:
			return Vector3(site.center.x - ship.global_position.x, 0, site.center.y - ship.global_position.z).normalized()
	return Vector3.ZERO


static func _curve(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 17:
		out.append(a.bezier_interpolate(b, c, d, i / 16.0))
	return out


static func _row(points: PackedVector3Array, on: int) -> Dictionary:
	var plan := NeighbourPose.make({"points": points, "doors": {}}, NeighbourPose.BOAT, 0, points[-1] - points[-2], CafeGuests.ROW)
	if on > 0:
		plan["on"] = on
	return plan


## A gate no boat lies at or is on its way to.
func _free_gate(s: CafeDeck, but := 0) -> Array:
	var used := {}
	for boat: Dictionary in cafe.boats.values():
		if int(boat.get("on", 0)) == s.ship.id and boat.id != but and boat.phase != "parked" and not (boat.phase == "out" and NeighbourPose.elapsed(boat.plan) > 5.0):
			used[boat.way.gate] = true
	var out: Array = []
	for gate: Dictionary in s.gates:
		# The bow is for when the sides are full or built over: it's a climb.
		if not used.has(gate.id):
			out.append(gate)
	return out


func set_out(id: int, rec: Dictionary, s: CafeDeck, free: Array) -> bool:
	var where := region(id)
	var room := mini(int(CafeData.AT_ONCE[Cafe.shells(rec)]) - cafe.guests._here(id), CafeData.WORLD_MOST - cafe.visits.size())
	var early := been(rec, where) < FIRST_GUESTS
	var able := free.filter(func(row: Dictionary) -> bool: return reachable(row, s))
	if able.is_empty() or room <= 0:
		return false
	var who := _company(rec, where, mini(room, able.size()))
	if who.is_empty():
		return false
	var big := who.size() > 1
	for gate: Dictionary in _free_gate(s):
		var seats := able.filter(func(row: Dictionary) -> bool: return s.leads(gate, row))
		if seats.is_empty():
			continue
		var path := _path(s, gate, big)
		if path.is_empty():
			continue
		var boat := {"id": cafe.serial(), "place": id, "on": s.ship.id, "small": not big, "phase": "in", "since": 0.0, "slot": 0, "party": [], "plan": _row(path["in"], s.ship.id),
			"way": {"gate": gate.id, "dock": path.dock, "sea": path.sea, "land": gate.land, "out": path.out}}
		cafe.boats[boat.id] = boat
		var table := 0
		for i in who.size():
			var seat := cafe.guests._choose_seat(seats.filter(func(row: Dictionary) -> bool: return table == 0 or row.table == table), who[i], id, s)
			if seat.is_empty():
				seat = cafe.guests._choose_seat(seats, who[i], id, s)
			if seat.is_empty():
				break
			seats.erase(seat)
			table = seat.table
			var v := cafe.guests._new_visit(id, who[i], seat)
			v.on = s.ship.id
			v.early = early
			v.boat = boat.id
			v.seat_no = i
			v.way = {"kind": "climb", "gate": gate.id, "dock": path.dock, "land": gate.land, "sea": path.sea, "climb": gate.climb}
			boat.party.append(v.id)
			cafe.guests._go(v, "aboard", boat.plan)
		cafe._boat.rpc(boat.id, boat)
		return true
	return false


## Who sits in the next boat. Off an island its own people come first, with a friend.
func _company(rec: Dictionary, where: String, most: int) -> Array[String]:
	var here := {}
	for v: Dictionary in cafe.visits.values():
		here[v.who] = true
	for home: Dictionary in cafe.world.neighbours.homes.values():
		here[home.who] = true
	if not cafe.world.neighbours.visits.visit.is_empty():
		here[cafe.world.neighbours.visits.visit.who] = true
	for who: String in rec.recent + cafe.world.bay.folk.out():
		here[who] = true
	var out: Array[String] = []
	var native := CafeSeafolk.native(where)
	var met: Dictionary = rec.get("sea", {}).get("met", {})
	var chance := AGAIN_CHANCE if met.has(native) else (NATIVE_CHANCE if been(rec, where) >= NATIVE_AFTER else 0.0)
	var isle: String = where if CafePeople.ISLANDERS.has(where) else ""
	var visiting := false
	for site: IsleSite in cafe.world.isles.sites.values():
		visiting = visiting or IsleStories.PEOPLE[site.index].id == isle and (site.actor.visiting.is_finite() or not site.actor.walk_plan.is_empty())
	if not native.is_empty() and not here.has(native) and _rng.randf() < chance:
		out.append(native)
		if most > 1 and not isle.is_empty() and not here.has(isle) and not visiting:
			out.append(isle)
	elif been(rec, where) == 0 and not isle.is_empty() and not here.has(isle) and not visiting:
		out.append(isle)                              # who else would come first
	var size := maxi(out.size(), mini(most, CafeSeafolk.crew_size(where, Cafe.shells(rec), _rng.randf())))
	while out.size() < size:
		var list: Array = []
		var sum := 0.0
		for who: String in CafePeople.everyone():
			if here.has(who) or out.has(who) or visiting and who == isle:
				continue
			var weight := CafeSeafolk.fondness(who, where, Cafe.shells(rec))
			var taste := CafePeople.taste(who)
			for line: Dictionary in rec.menu:
				weight *= 1.8 if line.dish == taste.best else 1.0
			if weight > 0.0:
				list.append([who, weight])
				sum += weight
		var pick := _rng.randf() * sum
		for row: Array in list:
			pick -= float(row[1])
			if pick <= 0.0:
				out.append(row[0])
				break
		if list.is_empty():
			break
	for who: String in out:
		rec.recent.append(who)
	while rec.recent.size() > 7:
		rec.recent.pop_front()
	return out


# ------------------------------------------------------------------ the boats

func _members(boat: Dictionary) -> Array:
	return boat.party.filter(func(id: int) -> bool: return cafe.visits.has(id)).map(func(id: int) -> Dictionary: return cafe.visits[id])


func _tell(boat: Dictionary) -> void:
	cafe._boat.rpc(boat.id, boat)


func _sail(boat: Dictionary) -> void:
	var done := NeighbourPose.finished(boat.plan)
	var ship: Ship = cafe.world.shipyard.ships.get(boat.on)
	var party := _members(boat)
	var home := party.all(func(v: Dictionary) -> bool: return v.phase == "homeward")
	if ship == null:
		boat.phase = "out"
		done = true
	match String(boat.phase):
		"in":
			if home or ship.berth != Ship.Berth.HELD and not lies_still(ship) and float(_lay.get(ship.id, [0, 0, 1.0])[2]) <= 0.0 and ship.motion.length() > 0.6:
				# She set sail, or the sign was turned round, before they got here.
				for v: Dictionary in party:
					v.phase = "homeward"
				_row_home(boat, ship)
			elif done:
				boat.phase = "moored"
				boat.since = Clock.now
				_tell(boat)
		"moored":
			if home:
				_row_home(boat, ship)
			elif party.all(func(v: Dictionary) -> bool: return v.phase != "aboard" and (v.phase != "walking" and v.phase != "seating" or NeighbourPose.elapsed(v.plan) > float(v.plan.get("climbs", [0.0, 0.0])[1]))):
				boat.phase = "parked"
				boat.since = Clock.now
				boat.slot = _free_slot(boat)
				_tell(boat)
		"parked":
			if party.is_empty():
				boat.phase = "out"
				boat.plan = _row(PackedVector3Array([boat.way.dock, boat.way.dock + Vector3(0, 0, 0.1)]), 0)
			elif lies_still(ship) and party.all(func(v: Dictionary) -> bool: return v.phase == "riding" and (v.t > 1.0 or not v.get("sat", false))):
				_go_home(boat, party, ship)
		"back":
			if home:
				_row_home(boat, ship)
		"out":
			if done:
				for v: Dictionary in party:
					cafe.guests._drop(v)
				cafe.boats.erase(boat.id)
				cafe._boat.rpc(boat.id, {})


func _free_slot(boat: Dictionary) -> int:
	var used := {}
	for other: Dictionary in cafe.boats.values():
		if int(other.get("on", 0)) == int(boat.on) and other.id != boat.id and other.phase == "parked":
			used[int(other.slot)] = true
	var n := 0
	while used.has(n):
		n += 1
	return n


## From the ship out to sea, in the world's space: from here on it's got nothing to do with her.
func _row_home(boat: Dictionary, ship: Ship) -> void:
	var from := _where(boat, ship)
	var points := PackedVector3Array()
	var flat := Transform3D(Basis(Vector3.UP, ship.rotation.y), Vector3(ship.global_position.x, 0.0, ship.global_position.z))
	if boat.phase == "in":
		var back: PackedVector3Array = boat.plan.points
		points = _curve(from, from + (from - flat.origin).slide(Vector3.UP).normalized() * 4.0, flat * back[0].lerp(from, 0.3), flat * back[0])
	else:
		for p: Vector3 in boat.way.out:
			points.append(flat * p)
		if not cafe.ways._clear_water(points[6], points[-1], 0.0):
			# She has sailed since they came. Any open water will do.
			var away := (points[8] - flat.origin).slide(Vector3.UP).normalized()
			var sea := cafe.ways._from_sea(points[6], away, 0.0)
			points = _curve(points[0], points[3], points[8], sea if sea.is_finite() else points[0] + away * 9.0)
	boat.phase = "out"
	boat.since = Clock.now
	boat.plan = _row(points, 0)
	for v: Dictionary in _members(boat):
		cafe.guests._go(v, "homeward", boat.plan)
	_tell(boat)


## Where a boat is now, in the world.
func _where(boat: Dictionary, ship: Ship) -> Vector3:
	var at: Vector3 = NeighbourPose.read(boat.plan).at
	return at if not boat.plan.has("on") else ship.global_transform * at


## Everybody from one boat has had enough: it comes to the side, and they climb down to it.
func _go_home(boat: Dictionary, party: Array, ship: Ship) -> void:
	var s := deck_on(ship)
	var free := _free_gate(s, boat.id)
	free.sort_custom(func(a: Dictionary, _b: Dictionary) -> bool: return a.id == boat.way.gate)
	for gate: Dictionary in free:
		var path := _path(s, gate, not boat.small, party[0].t > PATIENT)
		# Not through a wall somebody has built since, as long as there's another way.
		var trails: Array = party.map(func(v: Dictionary) -> Dictionary: return s.path.route(NeighbourPose.read(v.plan).at, gate.land, 0.45))
		if path.is_empty() or trails.any(func(t: Dictionary) -> bool: return t.is_empty()) and party[0].t < PATIENT:
			continue
		boat.way = {"gate": gate.id, "dock": path.dock, "sea": path.sea, "land": gate.land, "out": path.out}
		boat.plan = _row(PackedVector3Array([path.dock - gate.heading * 0.4, path.dock]), ship.id)
		boat.phase = "back"
		boat.since = Clock.now
		_tell(boat)
		for i in party.size():
			var v: Dictionary = party[i]
			v.way = {"kind": "climb", "gate": gate.id, "dock": path.dock, "land": gate.land, "sea": path.sea, "climb": gate.climb}
			var at: Vector3 = NeighbourPose.read(v.plan).at
			var trail: Dictionary = trails[i]
			if trail.is_empty():
				trail = {"points": PackedVector3Array([at, gate.land]), "doors": {}}
			var plan := with_climb(v, trail, NeighbourPose.WAIT, 0, gate.away, true)
			_wait_first(plan, LEAVES + i * 1.4)
			cafe.guests._go(v, "going", plan)
		return
	# Too shallow, or every side is busy: they stay a little longer.
	if s.gates.is_empty() and party[0].t > PATIENT:
		cast_off(ship)                             # walled in all round: over the side they go


## A walk with the climb over the side before it, or after it on the way home.
func with_climb(v: Dictionary, trail: Dictionary, job: String, target: int, face: Vector3, back := false) -> Dictionary:
	var climb: PackedVector3Array = v.way.climb.duplicate()
	var points: PackedVector3Array = trail.points
	var doors := {}
	var first := 0
	if back:
		climb.reverse()
		doors = trail.doors
		first = points.size() - 1
		points.append_array(climb.slice(1))
	else:
		for i: int in trail.doors:
			doors[i + climb.size() - 1] = trail.doors[i]
		climb.append_array(points.slice(1))
		points = climb
	var plan := NeighbourPose.make({"points": points, "doors": doors}, job, target, face)
	# Over the side they take their time.
	var steps: int = v.way.climb.size() - 1
	var more := 0.0
	var began := float(plan.times[first])
	for i in range(1, points.size()):
		if i > first and i <= first + steps:
			more += points[i - 1].distance_to(points[i]) * (1.0 / CLIMB - 1.0 / NeighbourWalk.SPEED)
		plan.times[i] += more
	for door: int in plan.doors:
		if not back:
			plan.doors[door] = float(plan.doors[door]) + more
	plan["climbs"] = [began, float(plan.times[first + steps])]
	plan["on"] = v.on
	return plan


## Everything in a plan this much later: they get up when their boat is there.
static func _wait_first(plan: Dictionary, seconds: float) -> void:
	plan.points.insert(0, plan.points[0])
	for i in plan.times.size():
		plan.times[i] += seconds
	plan.times.insert(0, 0.0)
	for door: int in plan.doors:
		plan.doors[door] = float(plan.doors[door]) + seconds
	plan.climbs = [float(plan.climbs[0]) + seconds, float(plan.climbs[1]) + seconds]


# ------------------------------------------------------------------ one guest

## They're done here. They stay where they are until their friends are too and she lies still.
func done(v: Dictionary) -> void:
	v["sat"] = v.plan.has("rest")
	cafe.guests._go(v, "riding")


## A door that's shut on their way is opened, and stays open for the next one.
func mind_doors(v: Dictionary) -> void:
	var ship: Ship = cafe.world.shipyard.ships.get(v.on)
	if ship == null or v.plan.doors.is_empty():
		return
	for id: int in v.plan.doors.keys():
		if NeighbourPose.elapsed(v.plan) > float(v.plan.doors[id]) - 0.6:
			v.plan.doors.erase(id)
			var door: Cabin.Room = ship.cabin.rooms.get(id)
			if door != null and door.kind == "door" and not door.data.get("open", false):
				door.data["open"] = true
				ship.cabin.refresh()
				ship.yard._publish(ship)


## Counted after every guest: how well this place is known here, and who has been met.
func fed(v: Dictionary, rec: Dictionary) -> void:
	var where := region(v.place)
	if where.is_empty():
		return
	var sea: Dictionary = rec.get_or_add("sea", {})
	var places: Dictionary = sea.get_or_add("been", {})
	places[where] = int(places.get(where, 0)) + 1
	var met: Dictionary = sea.get_or_add("met", {})
	if CafeSeafolk.has(v.who) and not met.has(v.who):
		met[v.who] = Clock.day()
		for peer: int in cafe.world.players:
			if cafe.world.isles.player_pos(cafe.world.players[peer]).distance_to(ship_of(v.place).global_position) < 30.0:
				cafe._tell_all.rpc_id(peer, "You've met %s\n%s" % [CafePeople.name_of(v.who), CafeSeafolk.PEOPLE[v.who].about])


# ------------------------------------------------------------------ the ship is called away

## Somebody rings for the Willow from her dock. Guests don't come along for that: they're in their
## boats before she's gone, and row home from where she lay.
func cast_off(ship: Ship) -> void:
	for boat: Dictionary in cafe.boats.values():
		if int(boat.get("on", 0)) != ship.id or boat.phase == "out":
			continue
		for v: Dictionary in _members(boat):
			if v.has("bill"):
				cafe.guests._settle_early(v)
			v.dish = ""
			v.phase = "homeward"
		if not boat.phase in ["in", "back"]:
			boat.plan = _row(PackedVector3Array([boat.way.dock - Vector3(0, 0, 0.1), boat.way.dock]), ship.id)
			boat.plan.start = float(boat.plan.start) - 1.0
		_row_home(boat, ship)
	_lay.erase(ship.id)
