class_name CafeGuests
extends RefCounted
## What guests do, on the host: they set out by boat, tie up, read the board, sit down where
## they like it, order, wait, eat, say what they think, leave coins on the table and go home.
## Every step is a plan with times on the shared clock, so nothing is sent while they walk.

const CARRY_KEPT := 8
const PATIENT := [70.0, 150.0, 330.0]      # a yawn, a second one, and "another day"
const EAT := 15.0
const ENJOY := 3.2
const CLEARS_ITSELF := 80.0                # a table nobody clears: the next guest is kind about it
const ROW := 3.5
const SWIM := 2.3
const ASLEEP := "Everybody is asleep. Guests come in the morning"
const AWAY := 1.5                          # longer between guests while no player is around
const PARTY_FROM := 3                      # shells
const PARTY_CHANCE := 0.16

var cafe: Cafe
var _carried := {}                         # cook's keys for plates in paws: player key -> [rows]
var _rng := RandomNumberGenerator.new()
var _table_tick := 0.0
var _talk_left := 6.0
var _reply := []                           # [seconds, visit id, words]


func reset() -> void:
	_carried.clear()
	_rng.randomize()


func public(v: Dictionary) -> Dictionary:
	var out := {}
	for key: String in ["id", "place", "who", "home", "boat", "seat_no", "phase", "plan", "key", "dish", "plate", "trim", "plate_at", "hearts", "mood", "cook", "asked", "fresh", "party", "hat", "asks", "treat", "on", "drink", "cup", "corn"]:
		if v.has(key):
			out[key] = v[key]
	return out


func publish(v: Dictionary) -> void:
	cafe._visit.rpc(v.id, public(v))


func _drop(v: Dictionary) -> void:
	cafe.visits.erase(v.id)
	cafe._visit.rpc(v.id, {})
	if int(v.home) > 0:
		cafe.world.neighbours.company.send_home(v.home)


func _go(v: Dictionary, phase: String, plan := {}) -> void:
	v.phase = phase
	v.t = 0.0
	if not plan.is_empty():
		if v.has("on") and not phase in ["aboard", "homeward"]:
			plan["on"] = v.on
		v.plan = plan
		if int(v.home) > 0:
			cafe.world.neighbours._set_plan(v.home, plan)
	publish(v)


## Where a guest's head is, for looking at them and for the bubble.
func head_of(v: Dictionary) -> Vector3:
	var pose := NeighbourPose.read(v.plan)
	var at: Vector3 = v.plan.rest if v.plan.has("rest") and not pose.moving else pose.at
	at += Vector3.UP * 0.95 + cafe.lively.jukebox.shift(v.id)
	return cafe.out(v.place, at) if v.plan.has("on") else at


# ------------------------------------------------------------------ the tick

func tick(delta: float) -> void:
	for id: int in cafe.places:
		_invite(id, delta)
	for v: Dictionary in cafe.visits.values():
		_step(v, delta)
	for boat: Dictionary in cafe.boats.values():
		if not boat.has("on"):                 # those are CafeAfloat's
			_sail(boat)
	_small_talk(delta)
	_table_tick -= delta
	if _table_tick <= 0.0:
		_table_tick = 1.0
		for id: int in cafe.left.keys():
			var row: Dictionary = cafe.left[id]
			row.t = float(row.t) + 1.0
			if row.t > CLEARS_ITSELF or cafe.world.base.piece_of(row.table) == null and not _stands(row):
				cafe.settle(id)


## The table a plate was left on. Aboard only a few pieces live, the rest is one mesh.
func _stands(row: Dictionary) -> bool:
	var s := cafe.site(row.place)
	return s != null and s.piece(row.table) != null


## Now and then two people near each other pass the time.
func _small_talk(delta: float) -> void:
	if not _reply.is_empty():
		_reply[0] -= delta
		if _reply[0] <= 0.0:
			var v: Dictionary = cafe.visits.get(_reply[1], {})
			if not v.is_empty() and v.phase in ["choosing", "waiting", "eating", "riding"]:
				cafe._says.rpc(v.id, v.home, _reply[2])
			_reply = []
		return
	_talk_left -= delta
	if _talk_left > 0.0:
		return
	_talk_left = _rng.randf_range(9.0, 17.0)
	var sat: Array = cafe.visits.values().filter(func(v: Dictionary) -> bool: return v.phase in ["choosing", "waiting", "eating", "riding"] and v.t > 3.0 and v.plan.has("rest") and not v.has("party"))
	if sat.size() < 2:
		return
	var a: Dictionary = sat[_rng.randi() % sat.size()]
	for b: Dictionary in sat:
		if b.id != a.id and b.place == a.place and (b.plan.rest as Vector3).distance_to(a.plan.rest) < 3.6:
			var lines: Array = CafeWords.CHATTER[_rng.randi() % CafeWords.CHATTER.size()]
			cafe._says.rpc(a.id, a.home, lines[0])
			_reply = [3.4, b.id, lines[1]]
			return


## Why guests can't come at all right now, or "".
func shut(s: CafeSite) -> String:
	if s is CafeDeck:
		return cafe.afloat.shut(s, true)
	if s.places.is_empty():
		return "Put a stool at the table"
	for row: Dictionary in s.places:
		if not cafe.ways.of(s, cafe.world.base.pieces[row.seat], s.layout).is_empty():
			return ""
	return "Guests can't find a way to the table" + (". Keep one free from a sea door, a hatch or a pool" if s.under else "")


func open_now() -> bool:
	return Clock.part() > CafeData.OPENS and Clock.part() < CafeData.last_boat(cafe.world)


## Is anybody there to look after guests?
func _minded(id: int, s: CafeSite) -> bool:
	return cafe.rider_near(s.out(s.sign_piece.pos), 60.0) or cafe.staff.can_run(id, s)


func _here(id: int) -> int:
	return cafe.of_place(id).filter(func(v: Dictionary) -> bool: return not v.has("bar") and not v.phase in ["going", "out", "homeward"]).size()


func gap(rec: Dictionary, where := "") -> float:
	var g := CafeData.GAP * lerpf(1.25, 0.68, Cafe.shells(rec) / 5.0)
	var pull := 0.0
	for line: Dictionary in rec.menu:
		pull += float(CafeData.PRICE_PULL[int(line.price)])
	if not rec.menu.is_empty():
		g *= pull / rec.menu.size()
	if Clock.part() > 0.42:
		g *= 0.82                          # people like to eat out in the evening
	if cafe.world.weather.is_raining():
		g *= 1.2
	if CafeDays.special(Cafe.shells(rec)) != "":
		g *= 0.75
	if not where.is_empty() and cafe.afloat.been(rec, where) < CafeAfloat.FIRST_GUESTS:
		g *= 0.7                           # somebody new in these waters
	return g


func _invite(id: int, delta: float) -> void:
	var rec: Dictionary = cafe.places[id]
	if not rec.open or not open_now() and int(rec.served) > 0 or cafe.party.holds(id):
		return
	rec.wait = float(rec.get("wait", 3.0)) - delta
	if rec.wait > 0.0:
		return
	rec.wait = 3.0
	var s := cafe.site(id)
	if s == null:
		return
	var why := s.missing(rec.menu)
	if why.is_empty() and s is CafeDeck:
		why = cafe.afloat.shut(s)
	if why.is_empty() and not _minded(id, s):
		return
	if why.is_empty() and _here(id) < cafe.at_once(id, s) and cafe.visits.size() < CafeData.WORLD_MOST:
		if _set_out(id, rec, s):
			rec.wait = gap(rec, cafe.afloat.region(id)) * _rng.randf_range(0.8, 1.2) * cafe.staff.call_in(id) * Tower.pull(cafe.world.base, s.out(s.sign_piece.pos)) * cafe.lively.pull(s)
			if not cafe.rider_near(s.out(s.sign_piece.pos), 60.0):
				rec.wait *= AWAY            # they come for the food, and to see you
		elif not s is CafeDeck and not _free_places(id, s).is_empty():
			why = shut(s)                  # a wall where the door was, say
			if why.is_empty() and s.under and _pick_way(s, _free_places(id, s)[0]).is_empty():
				why = "No room for one more boat. A sea door lets guests swim in"
	if rec.shut != why:
		rec.shut = why
		cafe.tell(id)


func call_boat(id: int) -> String:
	var rec: Dictionary = cafe.places[id]
	if not rec.open:
		return "Turn the sign to open first"
	if not open_now():
		return ASLEEP
	if Clock.now < float(rec.get("called", -100.0)) + 45.0 and Clock.now > float(rec.get("called", -100.0)):
		return "Somebody is already on the way"
	rec["called"] = Clock.now
	rec.wait = minf(float(rec.wait), 1.0)
	return ""


# ------------------------------------------------------------------ setting out

func _free_places(id: int, s: CafeSite, stools: Array[Dictionary] = []) -> Array:      # the stools at a coffee bar are apart
	var taken := {}
	for v: Dictionary in cafe.visits.values():
		if v.place == id and v.phase not in ["going", "out", "homeward"]:
			taken[v.key] = true
	for row: Dictionary in cafe.left.values():
		if row.place == id:
			taken[row.key] = true
	var out: Array = []
	for row: Dictionary in s.places if stools.is_empty() else stools:
		if taken.has(row.key):
			continue
		var busy := _player_on(row, s)
		for home: Dictionary in cafe.world.neighbours.homes.values():
			if home.plan.job == NeighbourPose.SIT and home.plan.target == row.seat and not home.plan.has("rest"):
				busy = true
				break
		var table := s.piece(row.table)
		if table == null:
			continue
		for n: int in table.data.get("plates", {}) if table.node != null else {}:
			var spots := KitchenRules.spots(table)
			if n < spots.size() and table.node.to_global(spots[n]).distance_squared_to(row.plate) < 0.36 ** 2:
				busy = true
				break
		if not busy:
			out.append(row)
	return cafe.belt.seats(id, s, out) if stools.is_empty() else out


func _player_on(row: Dictionary, s: CafeSite) -> bool:
	for p: Player in cafe.world.players.values():
		if not row.is_empty() and p.sitting and cafe.world.isles.player_pos(p).distance_squared_to(s.out(row.rest)) < 0.7 ** 2:
			return true
	return false


func _score(row: Dictionary, who: String, friends: Dictionary) -> float:
	var like: String = CafePeople.taste(who).table
	var near: Dictionary = row.near
	var n := _rng.randf() * 0.8
	if near.has(like):
		n += 2.2
	if near.has("window"):
		n += 0.5
	if near.has("up"):
		n += 0.7
	n += cafe.lively.train.draws(row)
	if like == "company" and friends.has(row.table):
		n += 1.6
	elif like == "quiet" and friends.has(row.table):
		n -= 1.4
	return n


func _set_out(id: int, rec: Dictionary, s: CafeSite) -> bool:
	var free := _free_places(id, s)
	if free.is_empty():
		return false
	if s is CafeDeck:
		return cafe.afloat.set_out(id, rec, s, free)
	if Cafe.shells(rec) >= PARTY_FROM and _rng.randf() < PARTY_CHANCE * (2.0 if s.upstairs else 1.0) and _party(id, rec, s, free):
		return true
	var known := cafe.regulars.due(id)          # somebody who comes every few days
	if known in cafe.world.bay.folk.out():
		known = ""                              # already here, on the edge of the pier
	var home := _resident(id, rec, s) if known.is_empty() and _rng.randf() < 0.3 else 0
	var who: String = cafe.world.neighbours.homes[home].who if home > 0 else (known if not known.is_empty() else _somebody(rec))
	if who.is_empty():
		return false
	var seat := cafe.regulars.seat(who, free, s)
	if seat.is_empty():
		seat = _choose_seat(free, who, id, s)
	if seat.is_empty():
		return false
	if home > 0:
		var v := _new_visit(id, who, seat)
		v.home = home
		if not _walk_in(v, s, NeighbourPose.read(cafe.world.neighbours.homes[home].plan).at):
			cafe.visits.erase(v.id)
			return false
		return true
	var way := _pick_way(s, seat)
	if way.is_empty():
		return false
	var v := _new_visit(id, who, seat)
	v.way = way
	if way.kind == "foot":
		if not _walk_in(v, s, way.land):
			cafe.visits.erase(v.id)
			return false
		return true
	_go(v, "rowing", _row(way.sea, way.dock))
	return true


## Somebody you know from their island: whoever is near the restaurant hears that they've come.
func _is_here(v: Dictionary) -> void:
	if not CafePeople.ISLANDERS.has(v.who) or v.has("on") or v.has("here"):
		return
	v["here"] = true
	var at := cafe.sign_at(v.place)
	for peer: int in cafe.world.players:
		if at.is_finite() and cafe.world.isles.player_pos(cafe.world.players[peer]).distance_to(at) < 60.0:
			cafe.stock._side.rpc_id(peer, "%s is here today" % CafePeople.name_of(v.who))


func _new_visit(id: int, who: String, seat: Dictionary) -> Dictionary:
	var v := {"id": cafe.serial(), "place": id, "who": who, "home": 0, "boat": 0, "seat_no": 0, "phase": "", "plan": {}, "t": 0.0,
		"key": seat.key, "way": {}, "dish": "", "plate": "", "trim": "", "plate_at": 0.0, "hearts": 0, "mood": 0, "wait": 0.0, "cook": "",
		"hello": false, "greeted": false, "asked": 0.0}
	cafe.visits[v.id] = v
	return v


## Residents who have nothing better to do come to eat too.
func _resident(id: int, rec: Dictionary, s: CafeSite) -> int:
	var n := cafe.world.neighbours
	var able: Array = []
	for home: int in n.homes:
		var row: Dictionary = n.homes[home]
		if row.leaving or n.company.busy(home) or rec.staff.has(home) or int(row.get("ate", 0)) == Clock.day() \
			or row.phase in ["rowing", "arriving", "sleep", "waiting", ""] or row.at.distance_to(s.sign_piece.pos) > 60.0:
			continue
		if cafe.visits.values().any(func(v: Dictionary) -> bool: return v.who == row.who):
			continue
		able.append(home)
	if able.is_empty():
		return 0
	var home: int = able[_rng.randi() % able.size()]
	n.homes[home]["ate"] = Clock.day()
	return home


func _somebody(rec: Dictionary) -> String:
	var here := {}
	for v: Dictionary in cafe.visits.values():
		here[v.who] = true
	for home: Dictionary in cafe.world.neighbours.homes.values():
		here[home.who] = true
	if not cafe.world.neighbours.visits.visit.is_empty():
		here[cafe.world.neighbours.visits.visit.who] = true
	for who: String in rec.recent + cafe.world.bay.folk.out() + cafe.world.print_shop.out():
		here[who] = true
	var sum := 0.0
	var able: Array = []
	for who: String in CafePeople.everyone():
		if here.has(who) or CafeRegulars.one_of(who) or CafePeople.ISLANDERS.has(who) and not _from_an_island(who, rec):
			continue
		var weight := 1.0
		if CafePeople.ISLANDERS.has(who):
			weight = 1.6 if rec.book.has(who) else 9.0         # you've met, and they'd like to see the place
		var taste := CafePeople.taste(who)
		for line: Dictionary in rec.menu:
			if line.dish == taste.best:
				weight += 1.6
			for tag: String in taste.tags:
				if tag in CafeMenu.tags(line.dish):
					weight += 0.4
		if int(rec.book.get(who, [0])[0]) >= 2:
			weight += 0.8                     # regulars
		able.append([who, weight])
		sum += weight
	var pick := _rng.randf() * sum
	for row: Array in able:
		pick -= float(row[1])
		if pick <= 0.0:
			rec.recent.append(row[0])
			while rec.recent.size() > 7:
				rec.recent.pop_front()
			return row[0]
	return ""


## Islanders come once somebody here has met them, one more with every shell, and never two at a
## time. Who has eaten here before may always come again.
func _from_an_island(who: String, rec: Dictionary) -> bool:
	var came := 0
	for other: String in CafePeople.ISLANDERS:
		came += int(rec.book.has(other))
	if not rec.book.has(who) and came >= Cafe.shells(rec):
		return false
	if cafe.visits.values().any(func(v: Dictionary) -> bool: return CafePeople.ISLANDERS.has(v.who)):
		return false
	return (rec.book.has(who) or who in cafe.world.isles.met()) and cafe.world.isles.may_go(who)


func _choose_seat(free: Array, who: String, id: int, s: CafeSite, table := 0) -> Dictionary:
	var friends := {}
	for v: Dictionary in cafe.of_place(id):
		friends[int(v.key.get_slice(":", 0))] = true
	var list: Array = []
	for row: Dictionary in free:
		if table == 0 or row.table == table:
			list.append([_score(row, who, friends) - cafe.regulars.kept(row, who, id), row])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for entry: Array in list:
		if _reachable(entry[1], s):
			return entry[1]
	return {}


## Can anybody get to this chair at all? Asked once for every way things stand.
func _reachable(row: Dictionary, s: CafeSite) -> bool:
	if s is CafeDeck:
		return cafe.afloat.reachable(row, s)
	if not row.has("ok"):
		var seat: Base.Piece = cafe.world.base.pieces[row.seat]
		var in_ways := cafe.ways.of(s, seat, s.layout)
		row["ok"] = not in_ways.is_empty() and not s.way_to(seat, in_ways[0].land).is_empty()
	return row.ok


## A berth no other boat lies at.
func _pick_way(s: CafeSite, seat: Dictionary) -> Dictionary:
	var able := cafe.ways.of(s, cafe.world.base.pieces[seat.seat], s.layout).filter(func(w: Dictionary) -> bool: return w.kind == "foot" or _berth_free(w.dock) and not cafe.world.crumpet.blocks(w.dock, w.sea))
	return able[_rng.randi() % mini(able.size(), 4)] if not able.is_empty() else {}


func _berth_free(dock: Vector3, for_market := false) -> bool:
	if cafe.stock.market.lies_at(dock, 3.4) or cafe.world.delivery.lies_at(dock, 3.4) or cafe.world.print_shop.lies_at(dock, 3.6) or not for_market and cafe.world.bay.keeps_berth(dock):
		return false
	if cafe.world.scoop.pops_up_at(dock) or cafe.world.fair.crowd.pops_up_at(dock) or cafe.world.crumpet.blocks(dock, dock):
		return false
	# Whoever sits on the edge of the pier would be climbed over.
	if absf(dock.x) < 3.0 and cafe.world.bay.folk.sits_at(Vector3(signf(dock.x) * Scenery.PIER_HALF, Scenery.DECK, dock.z), 1.5):
		return false
	for v: Dictionary in cafe.visits.values():
		if v.way.has("dock") and not v.has("on") and dock.distance_squared_to(v.way.dock) < 3.6 ** 2:
			return false
	for b: Dictionary in cafe.boats.values():
		if not b.has("on") and dock.distance_squared_to(b.way.dock) < 5.0 ** 2:
			return false
	var other: Dictionary = cafe.world.neighbours.visits.visit
	if other.has("dock") and dock.distance_squared_to(other.dock) < 3.6 ** 2:
		return false
	for home: Dictionary in cafe.world.neighbours.homes.values():
		var moored: Vector3 = home.plan.get("moored", Vector3.INF)
		if moored.is_finite() and dock.distance_squared_to(moored) < 3.6 ** 2:
			return false
	for ship: Ship in cafe.world.shipyard.ships.values():
		if Vector2(ship.global_position.x - dock.x, ship.global_position.z - dock.z).length() < 5.0:
			return false
	return true


static func _row(from: Vector3, to: Vector3, face := Vector3.FORWARD) -> Dictionary:
	return NeighbourPose.make({"points": PackedVector3Array([from, to]), "doors": {}}, NeighbourPose.BOAT, 0, face, ROW)


# ------------------------------------------------------------------ a boat with a party

func _party(id: int, rec: Dictionary, s: CafeSite, free: Array) -> bool:
	var by_table := {}
	for row: Dictionary in free:
		by_table.get_or_add(row.table, []).append(row)
	var room: int = cafe.at_once(id, s) - _here(id)
	for table: int in by_table:
		var size := mini(mini(by_table[table].size(), room), 4)
		if size < 3 or cafe.visits.size() + size > CafeData.WORLD_MOST:
			continue
		var first := _choose_seat(free, "minnow", id, s, table)
		if first.is_empty():
			continue
		var able := cafe.ways.of(s, cafe.world.base.pieces[first.seat], s.layout).filter(func(w: Dictionary) -> bool: return w.kind in ["pier", "deck"] and _berth_free(w.dock))
		if able.is_empty():
			return false
		var way: Dictionary = able[0]
		var boat := {"id": cafe.serial(), "way": way, "phase": "in", "plan": _row(way.sea, way.dock), "party": []}
		cafe.boats[boat.id] = boat
		for i in size:
			var who := _somebody(rec)
			var seat: Dictionary = by_table[table][i]
			if who.is_empty() or not _reachable(seat, s):
				continue
			var v := _new_visit(id, who, seat)
			v.way = way
			v.boat = boat.id
			v.seat_no = i
			boat.party.append(v.id)
			_go(v, "aboard", boat.plan)
		cafe._boat.rpc(boat.id, boat)
		return true
	return false


func _sail(boat: Dictionary) -> void:
	var done := NeighbourPose.finished(boat.plan)
	match String(boat.phase):
		"in":
			if done:
				boat.phase = "moored"
				boat["since"] = Clock.now
				cafe._boat.rpc(boat.id, boat)
		"moored":
			var party: Array = boat.party.filter(func(id: int) -> bool: return cafe.visits.has(id))
			if party.all(func(id: int) -> bool: return cafe.visits[id].phase == "homeward"):
				boat.phase = "out"
				boat.plan = _row(boat.way.dock, boat.way.sea)
				for id: int in party:
					_go(cafe.visits[id], "homeward", boat.plan)
				cafe._boat.rpc(boat.id, boat)
		"out":
			if done:
				for id: int in boat.party:
					if cafe.visits.has(id):
						_drop(cafe.visits[id])
				cafe.boats.erase(boat.id)
				cafe._boat.rpc(boat.id, {})


# ------------------------------------------------------------------ one guest, step by step

func _step(v: Dictionary, delta: float) -> void:
	v.t = float(v.t) + delta
	var plan: Dictionary = v.plan
	var done := NeighbourPose.finished(plan)
	var at: Vector3 = NeighbourPose.read(plan).at
	var s := cafe.site(v.place)
	if v.has("on"):
		cafe.afloat.mind_doors(v)
	elif int(v.home) == 0 and not plan.doors.is_empty():
		cafe.world.neighbours._plan_doors(plan, at)
	if int(v.home) > 0 and not cafe.world.neighbours.homes.has(v.home):
		_drop(v)
		return
	if s == null and v.phase not in ["going", "out", "homeward", "aboard", "riding"]:
		_leave(v, at)
		return
	if cafe.party.steps(v, s, done, at, delta):
		return
	if CafeDetour.mind(self, v, s, at):            # somebody built in their way
		return
	if CoffeeBar.step(self, v, s, at, delta):      # who came just for a coffee
		return
	match String(v.phase):
		"rowing":
			if done and not _walk_in(v, s, v.way.land):
				_leave(v, at)
		"aboard":
			var boat: Dictionary = cafe.boats.get(v.boat, {})
			if boat.is_empty():
				_drop(v)
			elif boat.phase == "moored" and Clock.now - float(boat.since) > 0.6 + v.seat_no * 1.3 and not _walk_in(v, s, v.way.land):
				_go(v, "homeward")
		"walking":
			if done:
				_go(v, "reading")
		"reading":
			if v.t > (2.6 if v.has("read") else 0.3) + float(int(v.id) % 3) * 0.5 and not _to_seat(v, s, at):
				_leave(v, at)
		"seating":
			if done and v.t > 0.8:
				if _player_on(s.place(v.key), s):
					# You were quicker. Another chair will do.
					v.key = ""
				if not s.place(v.key).is_empty():
					_go(v, "choosing")
					_is_here(v)
					_remark(v, s)
				elif not _to_seat(v, s, at):
					_leave(v, at)
		"choosing":
			if not _still_there(v, s, at):
				return
			if v.t > 2.4 + float(int(v.id) % 4) * 0.7:
				_order(v, s)
		"waiting":
			if not _still_there(v, s, at):
				return
			if not cafe.afloat.under_way(v.place):       # on a round trip nobody minds waiting
				v.wait = float(v.wait) + delta
			var mood := 0
			for limit: float in PATIENT:
				mood += int(v.wait > limit * cafe.lively.patience(v))
			if cafe.afloat.first_evening(v):
				mood = mini(mood, 1)
			if mood >= 3:
				cafe._says.rpc(v.id, v.home, CafeWords.pick(CafeWords.ANOTHER_DAY, v.id))
				_leave(v, at)
			elif mood != int(v.mood):
				v.mood = mood
				publish(v)
		"eating":
			if v.t > EAT:
				v.hearts = _hearts(v, s)
				_go(v, "enjoying")
				_react(v)
		"enjoying":
			if v.t > ENJOY + cafe.regulars.stays(v):
				if cafe.show.keeps(v, s):
					_go(v, "listening")               # somebody plays, and there's room for the next one
					return
				_pay_up(v, s)
				if not cafe.world.fair.arcade.lures(v, s, at):
					_leave(v, at)
		"arcade":                                   # a game on the way out: src/fair
			if cafe.world.fair.arcade.guest_step(v, done):
				_leave(v, at)
		"listening":
			if not cafe.show.keeps(v, s):
				_pay_up(v, s)
				_leave(v, at)
		"riding":
			if not v.has("on") and v.t > 1.5:          # no way out: they look again
				_leave(v, at)
				v.t = 0.0
		"going":
			if done and int(v.home) > 0:
				_drop(v)
			elif done:
				if int(v.boat) > 0:
					_go(v, "homeward", cafe.boats[v.boat].plan if cafe.boats.has(v.boat) else {})
				elif v.way.get("kind", "foot") == "foot":
					_drop(v)
				else:
					_go(v, "out", _row(v.way.dock, v.way.sea))
		"out":
			if done:
				_drop(v)
		"homeward":
			if not cafe.boats.has(v.boat):
				_drop(v)


## The chair or the table went while they were on it.
func _still_there(v: Dictionary, s: CafeSite, at: Vector3) -> bool:
	if not s.place(v.key).is_empty():
		return true
	if not _to_seat(v, s, at):
		_leave(v, at)
	else:
		v.dish = ""
	return false


## In front of the board, beside whoever reads it already.
func reading_spot(v: Dictionary, s: CafeSite) -> Vector3:
	var middle := s.before(s.reads(), 1.15)
	for side: float in [0.0, 0.66, -0.66]:
		var spot := middle if side == 0.0 else s.before(s.reads(), 1.15, side)
		if spot.is_finite() and not cafe.of_place(v.place).any(func(o: Dictionary) -> bool: return o.id != v.id and o.phase in ["walking", "reading"] and (o.plan.points[-1] as Vector3).distance_to(spot) < 0.6):
			return spot
	return middle


## From the boat to the board, or straight to the table when there's no room to read it.
func _walk_in(v: Dictionary, s: CafeSite, from: Vector3) -> bool:
	if s == null:
		return false
	if v.has("party") or v.has("bar"):
		return _to_seat(v, s, from, true)        # they know what they want
	var goal := reading_spot(v, s)
	var to_board := goal.is_finite()
	var trail := s.route(from, goal) if to_board else {}
	if trail.is_empty():
		to_board = false
		return _to_seat(v, s, from, true)
	v.read = true
	_go(v, "walking", _with_way(v, trail, NeighbourPose.WAIT, 0, s.reads().pos - goal))
	return true


## A plan for the walk in, with the swim down in front of it and the boat left behind.
func _with_way(v: Dictionary, trail: Dictionary, job: String, target: int, face: Vector3, back := false) -> Dictionary:
	var way: Dictionary = v.way
	if way.get("kind", "") == "climb":
		return cafe.afloat.with_climb(v, trail, job, target, face, back)
	var pace := NeighbourWalk.SPEED
	if way.get("kind", "") == "swim":
		var swim: PackedVector3Array = way.swim.duplicate()
		var points: PackedVector3Array = trail.points
		var doors := {}
		if back:
			swim.reverse()
			points.append_array(swim)
			doors = trail.doors
		else:
			for i: int in trail.doors:
				doors[i + swim.size()] = trail.doors[i]
			swim.append_array(points)
			points = swim
		trail = {"points": points, "doors": doors}
		pace = SWIM
	var plan := NeighbourPose.make(trail, job, target, face, pace)
	if int(v.boat) == 0 and way.has("dock") and way.kind != "foot":
		plan.moored = way.dock
	return plan


func _to_seat(v: Dictionary, s: CafeSite, from: Vector3, first := false) -> bool:
	var row := s.place(v.key)
	if row.is_empty():
		row = _choose_seat(CoffeeBar.empty_stools(cafe, v.place, s) if v.has("bar") else _free_places(v.place, s), v.who, v.place, s)
		if row.is_empty():
			return false
		v.key = row.key
	var trail := s.way_to(s.piece(row.seat), from)
	if trail.is_empty():
		return false
	trail = CafeDetour.shorter(self, v, trail)
	var plan := _with_way(v, trail, NeighbourPose.SIT, row.seat, row.face) if first else NeighbourPose.make(trail, NeighbourPose.SIT, row.seat, row.face)
	if v.plan.has("moored"):
		plan.moored = v.plan.moored
	plan["rest"] = row.rest
	if v.has("on"):
		plan["chair"] = s.piece(row.seat).kind
	_go(v, "seating", plan)
	return true


func _remark(v: Dictionary, s: CafeSite) -> void:
	if cafe.regulars.sat(v, s):
		return
	var rec: Dictionary = cafe.places[v.place]
	var row := s.place(v.key)
	var like: String = CafePeople.taste(v.who).table
	var words := ""
	if CafeSeafolk.HELLO.has(v.who) and not rec.book.has(v.who):
		words = CafeSeafolk.HELLO[v.who]
	elif int(rec.book.get(v.who, [0])[0]) >= 2 and int(v.id) % 2 == 0:
		words = CafeWords.pick(CafeWords.AGAIN, v.id)
	elif row.near.has(like):
		words = CafeWords.pick(CafeWords.SEATS[like], v.id)
	elif int(v.id) % 2 == 0:
		words = CafeWords.pick(CafeWords.SAT, v.id)
	if not words.is_empty():
		cafe._says.rpc(v.id, v.home, words)


# ------------------------------------------------------------------ ordering and eating

func _order(v: Dictionary, s: CafeSite) -> void:
	var rec: Dictionary = cafe.places[v.place]
	if rec.menu.is_empty():
		_leave(v, NeighbourPose.read(v.plan).at)
		return
	var taste := CafePeople.taste(v.who)
	var asked := {}
	for other: Dictionary in cafe.of_place(v.place):
		if other.phase == "waiting":
			asked[other.dish] = int(asked.get(other.dish, 0)) + 1
	var weights: Array[float] = []
	var sum := 0.0
	var menu := cafe.lively.train.lines(v, cafe.belt.lines(v, rec.menu))     # at a nutshell belt also what floats by
	for line: Dictionary in menu:
		var w := 1.0
		for tag: String in taste.tags:
			w += 1.3 * float(tag in CafeMenu.tags(line.dish))
		w += 2.6 * float(line.dish == taste.best)
		w += 1.5 * float(line.dish == Cafe.special(rec))
		w += 1.0 * float(CafeMenu.wanted(line.dish, cafe.world)) + 0.5 * float(CafeMenu.in_season(line.dish))
		w += cafe.caught.pull(line.dish)
		w *= cafe.regulars.pull(v, line.dish)
		w *= [1.35, 1.0, 0.7][int(line.price)] * OwnDish.pull(line.dish) * cafe.belt.tempts(v, line.dish) * cafe.lively.train.tempts(v, line.dish) * ElectricCafe.pull(line.dish)
		# They look at what's on the pass, so cooking ahead is never for nothing.
		if CafePass.count(s.counter, line.dish) > int(asked.get(line.dish, 0)):
			w *= 2.6
		weights.append(w)
		sum += w
	var pick := _rng.randf() * sum
	var at := 0
	for i in weights.size():
		pick -= weights[i]
		if pick <= 0.0:
			at = i
			break
	v.dish = menu[at].dish
	v.wait = 0.0
	v.asked = Clock.now
	ElectricCafe.order(cafe, v, s, _rng)
	_go(v, "waiting")
	cafe._says.rpc(v.id, v.home, CafeWords.order(Cafe.dish_name(rec, v.dish), v.id))


## A plate set down in front of them. The bill is fixed now, whatever happens after.
func serve(v: Dictionary, item: String, by: String, server: String, trim: String) -> void:
	var rec: Dictionary = cafe.places[v.place]
	v.plate = item
	v.trim = trim
	v.plate_at = Clock.now
	v.server = server
	var pay := CafeMenu.price(v.dish, Cafe.price_level(rec, v.dish), CafeMenu.stars(item), Cafe.shells(rec))
	if CafeDays.special(Cafe.shells(rec)) == "moon":
		pay = roundi(pay * 1.2)
	pay = cafe.caught.served(v, pay)          # a third more for a fish somebody here caught today
	pay = ElectricCafe.on_bill(v, pay, item)
	v.bill = {"place": v.place, "pay": pay, "tip": 0, "by": by, "server": server, "gift": ""}
	_go(v, "eating")
	for peer: int in cafe.world.players:
		if server == Cafe.key_of(peer):
			cafe._count_served.rpc_id(peer)


func _hearts(v: Dictionary, s: CafeSite) -> int:
	var rec: Dictionary = cafe.places[v.place]
	var n := float(CafeMenu.stars(v.plate))
	var taste := CafePeople.taste(v.who)
	if v.dish == taste.best:
		n += 1.6
	elif taste.tags.any(func(tag: String) -> bool: return tag in CafeMenu.tags(v.dish)):
		n += 0.8
	n += 0.6 * float(not String(v.trim).is_empty()) + (StockData.SPICE_HEARTS if v.trim == StockData.SPICE else 0.0)
	n += 0.4 * float(v.hello) + 0.4 * float(v.greeted)
	n += clampf((s.comforts.size() if s != null else 0) / 8.0, 0.0, 1.0) * 0.9
	n += [0.3, 0.0, -0.4][Cafe.price_level(rec, v.dish)]
	n -= [0.0, 0.5, 1.1, 1.1][int(v.mood)]
	if v.dish == Cafe.special(rec) or CafeMenu.wanted(v.dish, cafe.world):
		n += 0.3
	n = OwnDish.hearts(v.dish, n)            # somebody's own mix: how well it goes together
	n += cafe.regulars.hearts(v) + ElectricCafe.hearts(v) + cafe.lively.hearts(v)
	if int(rec.served) == 0:
		n = maxf(n + 0.6, 3.0)               # the very first guest is glad you opened
	if cafe.afloat.first_evening(v):
		n = maxf(n + 0.8, 3.0)               # and the first ones in a new place are glad you came
	return clampi(roundi(n), 1, 5)


func _react(v: Dictionary) -> void:
	var rec: Dictionary = cafe.places[v.place]
	var had := Cafe.shells(rec)
	rec.hearts = float(rec.hearts) + v.hearts
	rec.served = int(rec.served) + 1
	rec.today.guests = int(rec.today.guests) + 1
	rec.today.hearts = int(rec.today.hearts) + int(v.hearts)
	var page: Array = rec.book.get(v.who, [0, 0])
	rec.book[v.who] = [int(page[0]) + 1, maxi(int(page[1]), int(v.hearts))]
	if int(v.home) > 0:
		for peer: int in cafe.world.players:
			if v.server == Cafe.key_of(peer) and v.hearts >= 4:
				cafe.world.neighbours.talk.friend(peer, v.who)
	if v.has("on"):
		cafe.afloat.fed(v, rec)
	cafe.tell(v.place)
	if not cafe.regulars.ate(v):
		cafe._says.rpc(v.id, v.home, CafeWords.verdict(v.who, v.dish, v.hearts, v.id) if v.dish else CoffeeBar.verdict(v))
	var now := Cafe.shells(rec)
	if now > had:
		cafe._step_up.rpc(v.place, now)


func _pay_up(v: Dictionary, s: CafeSite) -> void:
	var bill: Dictionary = v.bill
	v.erase("bill")
	var tip := roundi(int(bill.pay) * float(CafeData.TIPS[int(v.hearts)]))
	if String(v.server).begins_with("staff"):
		tip = ceili(tip * CafeBelt.tip_share(v.server))      # it's nicest from you
		bill.server = ""
	bill.tip = tip
	if v.hearts >= 4 and _rng.randf() < (0.16 if v.hearts == 4 else 0.3):
		bill.gift = CafeWords.gift(v.who, _rng)
	bill.gift = cafe.regulars.gift(v, bill.gift)
	cafe.show.paid(v, int(bill.pay))         # and something in the hat for whoever played
	var row := s.place(v.key) if s != null else {}
	if row.is_empty():
		cafe._settle_into(cafe.places[v.place], bill)
		cafe.tell(v.place)
		return
	bill.merge({"id": cafe.serial(), "key": v.key, "table": row.table, "at": row.plate, "t": 0.0, "who": v.who, "plate": v.plate})
	cafe.left[bill.id] = bill
	cafe._left.rpc(bill.id, bill)


# ------------------------------------------------------------------ going home

func _leave(v: Dictionary, at: Vector3) -> void:
	if v.has("bill"):
		_settle_early(v)
	ElectricCafe.leaves(cafe, v)
	v.dish = ""
	if int(v.home) > 0:
		_drop(v)
		return
	if cafe.world.claw.calls(v, at):               # one go at the claw machine on the way out: src/claw
		_drop(v)
		return
	if v.phase == "aboard":
		_go(v, "homeward")
		return
	if v.has("on"):
		cafe.afloat.done(v)
		return
	var way: Dictionary = v.way
	if way.is_empty():
		_drop(v)
		return
	if v.phase == "rowing":
		_go(v, "out", _row(at, way.sea))
		return
	var trail := CafeDetour.out(self, v, at)
	if trail.is_empty() and CafeDetour.stays(v):
		if v.phase != "riding":
			_go(v, "riding", {} if v.plan.has("rest") and NeighbourPose.finished(v.plan) else _stay(v, at))
		return
	way = v.way
	if trail.is_empty():
		trail = {"points": PackedVector3Array([at, way.land]), "doors": {}} if at.distance_to(way.land) < 6.0 else {"points": PackedVector3Array([way.land]), "doors": {}}
	_go(v, "going", _with_way(v, trail, NeighbourPose.WAIT, 0, Vector3.BACK, true))


## Standing still where they are, their boat still there.
func _stay(v: Dictionary, at: Vector3) -> Dictionary:
	var plan := NeighbourPose.still(at, NeighbourPose.WAIT, 0, NeighbourPose.read(v.plan).face)
	if v.plan.has("moored"):
		plan.moored = v.plan.moored
	return plan


## Served, and then the place closed or the chair went: the money still counts.
func _settle_early(v: Dictionary) -> void:
	if cafe.places.has(v.place):
		cafe._settle_into(cafe.places[v.place], v.bill)
		cafe.tell(v.place)
	v.erase("bill")


## The sign is turned round: whoever hasn't got a plate yet goes home without a grumble.
func closing(id: int) -> void:
	for v: Dictionary in cafe.of_place(id):
		if v.phase in ["rowing", "walking", "reading", "seating", "choosing", "waiting", "thirsty"]:
			if v.phase != "rowing":
				cafe._says.rpc(v.id, v.home, CafeWords.pick(CafeWords.CLOSED, v.id))
			_leave(v, NeighbourPose.read(v.plan).at)
		elif v.phase == "aboard":
			_go(v, "homeward")


func send_everyone_home(id: int) -> void:
	for v: Dictionary in cafe.of_place(id):
		if v.phase not in ["going", "out", "homeward", "riding"]:
			_leave(v, NeighbourPose.read(v.plan).at)


# ------------------------------------------------------------------ small kindnesses

func hello(v: Dictionary) -> void:
	if v.phase in ["rowing", "aboard", "out", "homeward", "asking"]:
		return
	if cafe.party.hello(v) or cafe.regulars.hello(v):
		return
	v.hello = true
	var rec: Dictionary = cafe.places[v.place]
	cafe._says.rpc(v.id, v.home, CafeWords.chat(v.who, v, rec))


## Whose plate a player took off the pass, so the cook gets paid when somebody else serves.
func carried(key: String, row: Dictionary) -> void:
	var list: Array = _carried.get_or_add(key, [])
	list.append(row)
	while list.size() > CARRY_KEPT:
		list.pop_front()


func was_carrying(key: String, item: String) -> Dictionary:
	var list: Array = _carried.get(key, [])
	for i in list.size():
		if list[i].item == item:
			return list.pop_at(i)
	return {}
