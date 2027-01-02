class_name Cafe
extends Node3D
## Restaurants. The host keeps every restaurant's name, menu, guests, plates, money and staff;
## everybody else gets a view of it and draws it. A restaurant belongs to its sign: take the
## sign down and put it up somewhere else, and it is the same restaurant.
##
##   places   sign id -> the restaurant
##   visits   a guest, from the boat to the boat
##   left     what stands on a table after somebody ate: an empty plate, coins, maybe a parcel
##   boats    the bigger boats that bring a party
##   earned   what each player has taken out of tills in this world, in all. Players keep the same
##            number in their pack, so the difference is what they still get: never twice, never lost.
##
## A sign on the Willow has a number below zero, like everything that lives aboard. Then all places
## are in the ship's own space: `out` says where they are in the world. See CafeAfloat.

signal spoke(visit: int, words: String)      # a guest says something, on every computer
signal earned_pieces(kinds: Array)  # a shell brought these: the hammer's window opens on them
signal told(text: String)           # news worth a little longer on the screen: the day's total, a new shell

const STEP := 0.25
const ASK_FRAMES := 8
const TILL_REACH := 4.4

var world: World
var ways := CafeWays.new()
var guests := CafeGuests.new()
var staff := CafeStaff.new()
var afloat := CafeAfloat.new()
var hands := CafeHands.new()
var view := CafeView.new()
var stock := CafeStock.new()        # the fisher, the market boat, the wanted board: src/cafe/stock*.gd
var caught := CafeFresh.new()        # catch of the day
var belt := CafeBelt.new()           # plates that float past in nutshells
var lively := Lively.new()           # a train, popcorn, a sign, a jukebox: src/lively
var regulars := CafeRegulars.new()   # six guests who come back
var party := CafeParty.new()         # somebody books an evening
var show := CafeShow.new()           # the little stage, and guests who listen

var places := {}
var visits := {}
var left := {}
var boats := {}
var earned := {}
var away: Array = []

var _sites := {}
var _areas := {}                       # sign -> [when, CafeSite.area_of]
var _tick := 0.0
var _serial := 0
var _asked := {}
var _dirty := {}
var _guided := {}                   # sign id -> the step we last told whoever is setting it up


func _ready() -> void:
	ways.world = world
	ways.walk = world.neighbours.walk
	guests.cafe = self
	staff.cafe = self
	afloat.cafe = self
	hands.cafe = self
	view.cafe = self
	view.name = "View"
	add_child(view)
	stock.cafe = self
	stock.name = "Stock"
	add_child(stock)
	caught.cafe = self
	caught.name = "Fresh"
	add_child(caught)
	belt.cafe = self
	belt.name = "Belt"
	add_child(belt)
	lively.cafe = self
	add_child(lively)
	regulars.cafe = self
	regulars.name = "Regulars"
	add_child(regulars)
	party.cafe = self
	party.name = "Party"
	add_child(party)
	show.cafe = self
	show.name = "Show"
	add_child(show)
	Net.left.connect(func(peer: int, _who: String) -> void: _asked.erase(peer))


func reset() -> void:
	places.clear()
	visits.clear()
	left.clear()
	boats.clear()
	earned.clear()
	away.clear()
	_sites.clear()
	_dirty.clear()
	_guided.clear()
	_asked.clear()
	ways.forget()
	guests.reset()
	staff.reset()
	afloat.reset()
	hands.reset()
	caught.reset()
	belt.reset()
	lively.reset()
	regulars.reset()
	party.reset()
	show.reset()
	view.reset()
	stock.reset()
	CafeMenu.forget()


# ------------------------------------------------------------------ who and where

static func key_of(peer: int) -> String:
	return FarmStand.key_of(FishingContest.token(peer))


static func my_key() -> String:
	return FarmStand.my_key()


## Is this page of a book for them to change? It belongs to whoever thought of it, as long as they're
## here, and the host can tidy up. Only the host knows everybody's key: a friend knows their own.
static func may_write(peer: int, row: Dictionary, players: Dictionary) -> bool:
	if not Net.multiplayer.is_server():
		return row.key == my_key() or not players.keys().any(func(other: int) -> bool: return other != peer and Net.name_of(other).left(16) == row.by)
	return peer == 1 or row.key == key_of(peer) or not players.keys().any(func(other: int) -> bool: return key_of(other) == row.key)


func signs() -> Array:
	world.neighbours.rooms.index()
	return world.neighbours.rooms.kinds.get(CafeData.SIGN, [])


## Every sign there is by its number: ashore, and on ships.
func sign_ids() -> Array[int]:
	var out := afloat.signs()
	for p: Base.Piece in signs():
		out.append(p.id)
	return out


## A place of a restaurant in the world.
func out(id: int, at: Vector3) -> Vector3:
	var ship := afloat.ship_of(id)
	return at if ship == null else ship.global_transform * (ship._body.transform * at)


## Where a restaurant's sign stands, INF when it's gone.
func sign_at(id: int) -> Vector3:
	var p := world.base.piece_of(id)
	return p.pos if p != null and p.kind == CafeData.SIGN else Vector3.INF


## Why a sign can't go up here while the restaurant is somewhere else: there's only one of it, and
## it goes where its sign goes. Two signs ashore are as they always were.
func elsewhere(kind := CafeData.SIGN) -> String:
	if not away.is_empty():
		return ""
	for id: int in places:
		if id < 0 and kind in ["", CafeData.SIGN]:
			return CafeAfloat.ABOARD % afloat.ship_of(id).title if afloat.ship_of(id) != null else ""
		if id > 0 and kind.is_empty():
			return CafeAfloat.ASHORE
	return ""


## Does a guest sit on this chair aboard?
func taken(ship: Ship, room: Cabin.Room) -> bool:
	var seat := CocoThings.number(ship.id, room.id)
	for v: Dictionary in visits.values():
		if int(v.get("on", 0)) == ship.id and v.plan.has("rest") and v.key.get_slice(":", 1).to_int() == seat:
			return true
	return false


## The restaurant's pieces, looked at again only when something was built.
func site(id: int) -> CafeSite:
	if id < 0:
		return afloat.deck(id)
	var p: Base.Piece = world.base.pieces.get(id)
	if p == null or p.kind != CafeData.SIGN:
		_sites.erase(id)
		return null
	var s: CafeSite = _sites.get(id)
	if s == null or s.sign_piece != p:
		s = CafeSite.new()
		s.setup(world.base, world.neighbours.rooms, world.neighbours.walk, p)
		_sites[id] = s
	if s.layout != world.neighbours._layout or s.painted != places.get(id, {}).get("tiles", []):
		s.painted = places.get(id, {}).get("tiles", []).duplicate()
		s.look()
		s.layout = world.neighbours._layout
	return s


## The squares where guests of this restaurant may sit, cell -> true: painted ones, or CafeSite.area_of.
func area(sign_: Base.Piece) -> Dictionary:
	var tiles: Array = places.get(sign_.id, {}).get("tiles", [])
	var key := [world.neighbours._layout, tiles.hash(), sign_.pos]
	var row: Array = _areas.get(sign_.id, [])
	if row.is_empty() or row[0] != key:
		var cells := {}
		for c: Vector3i in tiles:
			cells[c] = true
		row = [key, cells if not cells.is_empty() else CafeSite.area_of(world.base, world.neighbours.rooms, sign_.pos)]
		_areas[sign_.id] = row
	return row[1]


## The restaurant whose guests may sit here: of all signs that count for this spot the nearest one, 0 for none.
func holder(at: Vector3) -> int:
	var best := INF
	var id := 0
	for s: Base.Piece in world.neighbours.rooms.kinds.get(CafeData.SIGN, []):
		var gap := s.pos.distance_squared_to(at)
		if gap < best and (CafeSite.holds(area(s), at) or CafeLoft.held(world.base, area(s), at)):
			best = gap
			id = s.id
	return id


## The restaurant a board, pass, stove or table belongs to, 0 for none.
func place_of(p: Base.Piece) -> int:
	if p == null:
		return 0
	if p.kind == CafeData.SIGN:
		return p.id
	if p.id < 0:
		var ship := afloat.ship_of(p.id)
		return CocoThings.number(ship.id, ship.cabin.sign_id) if ship != null and ship.cabin.sign_id > 0 else 0
	return holder(p.pos) if CafeSite.for_guests(p) and not signs().is_empty() else CafeSite.owner_of(p.pos, signs())


func of_place(id: int) -> Array:
	return visits.values().filter(func(v: Dictionary) -> bool: return v.place == id)


## Guests at the same time.
func at_once(id: int, s: CafeSite) -> int:
	return int(CafeData.AT_ONCE[shells(places[id])]) + (CafeLoft.GUESTS if s != null and s.upstairs else 0)


## People on the staff.
func staff_most(s: CafeSite) -> int:
	return CafeStaff.MOST + (CafeLoft.STAFF if s != null and s.upstairs else 0)


static func shells(rec: Dictionary) -> int:
	return CafeData.shells_for(float(rec.get("hearts", 0.0)))


static func title(rec: Dictionary) -> String:
	return rec.name if not String(rec.get("name", "")).is_empty() else "The restaurant"


## The same in the middle of a sentence.
static func called(rec: Dictionary) -> String:
	return rec.name if not String(rec.get("name", "")).is_empty() else "the restaurant"


static func fresh() -> Dictionary:
	return {"name": "", "open": false, "owner": "", "owner_name": "", "menu": [], "hearts": 0.0, "served": 0,
		"share": {}, "book": {}, "staff": {}, "today": day_sheet(), "last": {}, "recent": [], "returns": {}, "shut": "", "wait": 4.0, "wanted": [], "debt": {}, "sea": {}, "tiles": []}


static func day_sheet() -> Dictionary:
	return {"day": Clock.day(), "guests": 0, "in": 0, "tips": 0, "wages": 0, "food": 0, "hearts": 0}


## The most shells any restaurant in this world has, for what the hammer can build.
func best_shells() -> int:
	var most := 0
	for rec: Dictionary in places.values() + away:
		most = maxi(most, shells(rec))
	return most


## Pieces a restaurant earns. "" when it may be built.
func need_shells(kind: String) -> String:
	var want := int(CafeData.EARNED.get(kind, 0))
	if want == 0 or best_shells() >= want or Rules.on("free_ideas") or Rules.on("free_building"):
		return ""
	return "A restaurant with %d shell%s earns this" % [want, "" if want == 1 else "s"]


## Without a till the coins go straight to whoever cooked and served, wherever they are.
func _pocket(id: int) -> void:
	var rec: Dictionary = places[id]
	if rec.share.is_empty():
		return
	var s := site(id)
	if s == null or s.counter != null:
		return
	for key: String in rec.share:
		earned[key] = int(earned.get(key, 0)) + int(rec.share[key])
	rec.share = {}
	tell(id)
	for peer: int in world.players:
		pay_out(peer)


func serial() -> int:
	_serial += 1
	return _serial


## Is this chair part of a restaurant's day right now? Residents leave it for guests.
func keeps(seat: int) -> bool:
	for v: Dictionary in visits.values():
		if v.key.get_slice(":", 1).to_int() == seat and not v.phase in ["going", "out", "homeward"]:
			return true
	for row: Dictionary in left.values():
		if String(row.get("key", "")).get_slice(":", 1).to_int() == seat:
			return true
	return false


func rider_near(at: Vector3, reach: float) -> bool:
	for p: Player in world.players.values():
		if not p.asleep and world.isles.player_pos(p).distance_squared_to(at) < reach * reach:
			return true
	return false


# ------------------------------------------------------------------ saving

func save_state() -> Dictionary:
	var kept := {}
	for id: int in places:
		kept[id] = _kept(id)
	return {"places": kept, "away": away, "earned": earned, "stock": stock.save_state(), "fresh": caught.save_state(), "regulars": regulars.save_state(), "party": party.save_state()}


## Guests on their way aren't saved, but what they owe is.
func _kept(id: int) -> Dictionary:
	var rec: Dictionary = places[id].duplicate(true)
	for row: Dictionary in left.values():
		if row.place == id:
			_settle_into(rec, row)
	for v: Dictionary in visits.values():
		if v.place == id and v.has("bill"):
			_settle_into(rec, v.bill)
	return rec


func load_state(data: Dictionary) -> void:
	earned = data.get("earned", {})
	away = data.get("away", [])
	var kept: Dictionary = data.get("places", {})
	for id: int in kept:
		var rec := fresh()
		rec.merge(kept[id], true)
		rec.menu = rec.menu.filter(func(line: Dictionary) -> bool: return CafeMenu.exists(line.get("dish", "")))
		places[id] = rec
	stock.load_state(data.get("stock", {}))
	caught.load_state(data.get("fresh"))
	regulars.load_state(data.get("regulars"))
	party.load_state(data.get("party"))
	staff.woke()


func send_to(peer: int) -> void:
	for id: int in places:
		_place.rpc_id(peer, id, public(id))
	for id: int in visits:
		_visit.rpc_id(peer, id, guests.public(visits[id]))
	for id: int in left:
		_left.rpc_id(peer, id, left[id])
	for id: int in boats:
		_boat.rpc_id(peer, id, boats[id])
	staff.send_to(peer)
	caught.send_to(peer)
	regulars.send_to(peer)
	party.send_to(peer)
	show.send_to(peer)
	lively.send_to(peer)
	view.send_trays(peer)
	stock.send_to(peer)
	pay_out(peer)


func public(id: int) -> Dictionary:
	var rec: Dictionary = places[id]
	var out := {}
	for key: String in ["name", "open", "owner", "owner_name", "menu", "hearts", "served", "share", "book", "today", "last", "shut", "returns", "staff", "wanted", "debt", "sea", "tiles"]:
		out[key] = rec[key]
	return out


func tell(id: int) -> void:
	_dirty[id] = true


@rpc("authority", "reliable", "call_local")
func _place(id: int, row: Dictionary) -> void:
	if not world.hosting:
		if row.is_empty():
			places.erase(id)
		else:
			places[id] = row
	view.place_changed(id)


@rpc("authority", "reliable", "call_local")
func _visit(id: int, row: Dictionary) -> void:
	if not world.hosting:
		if row.is_empty():
			visits.erase(id)
		else:
			visits[id] = row
	view.visit_changed(id, row)


@rpc("authority", "reliable", "call_local")
func _left(id: int, row: Dictionary) -> void:
	if not world.hosting:
		if row.is_empty():
			left.erase(id)
		else:
			left[id] = row
	view.left_changed(id, row)


@rpc("authority", "reliable", "call_local")
func _boat(id: int, row: Dictionary) -> void:
	if not world.hosting:
		if row.is_empty():
			boats.erase(id)
		else:
			boats[id] = row
	view.boat_changed(id, row)


## Who is on duty. The host has more to say about them in staff.crew.
@rpc("authority", "reliable", "call_local")
func _crew(home: int, row: Dictionary) -> void:
	if not world.hosting:
		if row.is_empty():
			staff.crew.erase(home)
		else:
			staff.crew[home] = row
	view.crew_changed(home, row)


# ------------------------------------------------------------------ the host's slow tick

func _physics_process(delta: float) -> void:
	if not Net.active or not world.hosting:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = STEP
	_mind_signs()
	stock.tick(STEP)                  # before a till without a pass is emptied: it pays for what people brought
	for id: int in places:
		_mind_day(id)
		_pocket(id)
		_guide(id)
	afloat.tick(STEP)
	guests.tick(STEP)
	CoffeeBar.tick(self, STEP)        # who comes just for a coffee: src/electric
	staff.tick(STEP)
	caught.tick()
	regulars.tick()
	party.tick(STEP)
	show.tick(STEP)
	belt.tick(STEP)
	lively.tick(STEP)
	for id: int in _dirty:
		if places.has(id):
			_place.rpc(id, public(id))
	_dirty.clear()


## A new sign opens a book of its own, or carries on where the last one stopped.
func _mind_signs() -> void:
	var up := {}
	for id: int in sign_ids():
		up[id] = true
		if not places.has(id):
			var rec: Dictionary = away.pop_back() if not away.is_empty() else fresh()
			rec.open = false
			rec.today = day_sheet() if int(rec.today.get("day", 0)) != Clock.day() else rec.today
			rec.merge({"tiles": []})
			places[id] = rec
			tell(id)
	for id: int in places.keys():
		if up.has(id):
			continue
		guests.send_everyone_home(id)
		for key: int in left.keys():
			if left[key].place == id:
				settle(key)
		for v: Dictionary in of_place(id):
			if v.has("bill"):
				_settle_into(places[id], v.bill)
				v.erase("bill")
		staff.off_duty(id)
		places[id].open = false
		away.append(places[id])
		places.erase(id)
		_place.rpc(id, {})


## A place that never had a guest says the next step by itself, one at a time.
func _guide(id: int) -> void:
	var rec: Dictionary = places[id]
	var s := site(id)
	if s == null or rec.open or int(rec.served) > 0:
		return
	var step := s.step(rec.menu)
	if step == _guided.get(id, ""):
		return
	_guided[id] = step
	if not step.is_empty():
		_tell_near(s.out(s.sign_piece.pos), step, s.next_piece())


func _tell_near(at: Vector3, words: String, piece := "") -> void:
	for peer: int in world.players:
		if world.isles.player_pos(world.players[peer]).distance_to(at) < CafeData.REACH:
			_lead.rpc_id(peer, words, piece)


## Whoever just put up the sign gets the table's outline next, then the stool's and the campfire's.
@rpc("authority", "reliable", "call_local")
func _lead(words: String, piece: String) -> void:
	told.emit(words)
	var builder := world.me.hands.builder
	if not piece.is_empty() and Pieces.LIST.has(piece) and world.me.building() and builder.kind in [CafeData.SIGN, "table", "stool"]:
		builder.choose(piece)


## Night: the last guests have gone, wages are paid and the day is added up.
func _mind_day(id: int) -> void:
	var rec: Dictionary = places[id]
	# A very first guest may come at any hour.
	var night := Clock.part() > CafeData.lights_out(world) and int(rec.served) > 0
	if int(rec.today.day) != Clock.day() or night and not rec.today.has("done"):
		if night or int(rec.served) > 0:        # or it was slept away with people at the tables
			guests.closing(id)
		if not rec.today.has("done") and (int(rec.today.guests) > 0 or not rec.staff.is_empty()):
			add_up(id)
		if int(rec.today.day) != Clock.day():
			rec.today = day_sheet()
		else:
			rec.today["done"] = true
		tell(id)


## Wages from the till, then the day in one line for everybody who works here or stands near.
func add_up(id: int) -> void:
	var rec: Dictionary = places[id]
	var words := staff.pay_day(id)
	var t: Dictionary = rec.today
	rec.last = t.duplicate()
	party.added_up(rec)
	# Slept away: then it's told the next morning.
	var line := "%s %s: %s, $%d in" % [title(rec), "today" if int(t.day) == Clock.day() else "yesterday", "%d guest%s" % [t.guests, "" if int(t.guests) == 1 else "s"], int(t["in"]) + int(t.tips)]
	if int(t.wages) > 0:
		line += ", and $%d went to your helpers" % t.wages
	line += stock.board.day_words(t)
	var at := sign_at(id)
	for peer: int in world.players:
		var p: Player = world.players[peer]
		if rec.share.has(key_of(peer)) or rec.owner == key_of(peer) or at.is_finite() and world.isles.player_pos(p).distance_to(at) < 30.0:
			var more := words if not words.is_empty() else (to_sea(id, rec) if not to_sea(id, rec).is_empty() else next_goal(rec))
			_tell_all.rpc_id(peer, line + ("\n" + more if not more.is_empty() else ""))
	tell(id)


## Whoever has a Willow and a restaurant hears once an evening that the two go together, until they do.
func to_sea(id: int, rec: Dictionary) -> String:
	if id < 0 or not rec.get("sea", {}).is_empty() or shells(rec) < 1 or not world.shipyard.ships.values().any(func(s: Ship) -> bool: return s.kind == Ship.WILLOW):
		return ""
	return "You can put the sign on the Willow too. Guests row over when she lies still"


## Something to look forward to. Help is only talked about once there's enough to do.
static func next_goal(rec: Dictionary) -> String:
	if shells(rec) >= 2 and rec.staff.is_empty() and not Ideas.has("cafe_help"):
		return "Neighbours could help you here. See Helping paws in Ideas"
	return CafeHands.standing(rec)


# ------------------------------------------------------------------ money

func _settle_into(rec: Dictionary, row: Dictionary) -> void:
	var by: String = row.by if not String(row.by).is_empty() else rec.owner
	var server: String = row.server if not String(row.server).is_empty() else rec.owner
	rec.share[by] = int(rec.share.get(by, 0)) + int(row.pay)
	if int(row.tip) > 0:
		rec.share[server] = int(rec.share.get(server, 0)) + int(row.tip)
	rec.today["in"] = int(rec.today["in"]) + int(row.pay)
	rec.today.tips = int(rec.today.tips) + int(row.tip)
	# A present nobody picked up waits by the till.
	if not String(row.get("gift", "")).is_empty():
		rec.returns[row.gift] = int(rec.returns.get(row.gift, 0)) + 1


## The coins of a cleared table go in the till, for whoever cooked and whoever served.
func settle(id: int) -> void:
	var row: Dictionary = left.get(id, {})
	if row.is_empty():
		return
	left.erase(id)
	if places.has(row.place):
		_settle_into(places[row.place], row)
		tell(row.place)
	_left.rpc(id, {})


static func in_till(rec: Dictionary) -> int:
	var sum := 0
	for key: String in rec.share:
		sum += int(rec.share[key])
	return sum


## What the till owes this player goes on their total, and they take the difference.
func take_till(peer: int, id: int) -> String:
	var rec: Dictionary = places[id]
	var key := key_of(peer)
	var mine := int(rec.share.get(key, 0))
	if mine <= 0:
		return "Nothing of yours in the till yet" if in_till(rec) == 0 else "What's in the till is for the others"
	rec.share.erase(key)
	earned[key] = int(earned.get(key, 0)) + mine
	tell(id)
	pay_out(peer)
	return ""


func pay_out(peer: int, from := "from your guests") -> void:
	var total := int(earned.get(key_of(peer), 0))
	if total > 0:
		_pay.rpc_id(peer, world.isles.world_id, total, from)


@rpc("authority", "reliable", "call_local")
func _pay(world_key: String, total: int, from := "from your guests") -> void:
	var had := int(Save.cafe_paid.get(world_key, 0))
	if had > total:
		# This world was put back to an earlier day. Say so once, so new money counts from here.
		_was_paid.rpc_id(1, had)
		return
	if total == had:
		return
	Save.cafe_paid[world_key] = total
	Save.money += total - had
	Save.touch()
	base_store()
	Sfx.play("coin", -4.0)
	world.base.said.emit("$%d %s" % [total - had, from])


@rpc("any_peer", "reliable", "call_local")
func _was_paid(had: int) -> void:
	if not multiplayer.is_server():
		return
	var key := key_of(Net.sender())
	if not key.is_empty() and had > int(earned.get(key, 0)) and had < 100_000_000:
		earned[key] = had


## Money and its number are written down together.
func base_store() -> void:
	world.base.kitchen._save_pack()


# ------------------------------------------------------------------ asking the host

func ask(id: int, what: String, data := {}) -> void:
	_ask.rpc_id(1, id, what, data)


@rpc("authority", "reliable", "call_local")
func _note(words: String) -> void:
	world.base.said.emit(words)


@rpc("authority", "reliable", "call_local")
func _tell_all(words: String) -> void:
	told.emit(words)


@rpc("any_peer", "reliable", "call_local")
func _ask(id: int, what: String, data: Dictionary) -> void:
	if not multiplayer.is_server() or not Net.active or what.length() > 12 or data.size() > 4:
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	if who == null or who.frozen or who.asleep or key_of(peer).is_empty():
		return
	var frame := Engine.get_physics_frames()
	if frame < int(_asked.get(peer, -100)) + ASK_FRAMES:
		return
	_asked[peer] = frame
	var why := _do(peer, who, id, what, data)
	if not why.is_empty():
		_note.rpc_id(peer, why)


func _by(who: Player, at: Vector3, reach := TILL_REACH) -> bool:
	return (world.isles.player_pos(who) + Vector3.UP * Player.EYE).distance_to(at) < reach + (0.0 if who.local else 0.4)


func _line(rec: Dictionary, data: Dictionary) -> int:
	var at: Variant = data.get("at")
	return at if at is int and at >= 0 and at < rec.menu.size() else -1


func _do(peer: int, who: Player, id: int, what: String, data: Dictionary) -> String:
	if what in ["pin", "unpin", "greet"]:
		return stock.act(peer, who, id, what, data)
	var rec: Dictionary = places.get(id, {})
	var s := site(id)
	if rec.is_empty() or s == null:
		return "That restaurant is gone"
	match what:
		"open", "close", "name", "start", "tiles":
			if not _by(who, s.out(s.sign_piece.pos + Vector3.UP * 1.3)):
				return "Come closer to the sign"
			return _at_sign(peer, id, rec, s, what, data)
		"chalk", "wipe", "price", "special", "title":
			if s.board == null or not _by(who, s.out(s.board.pos + Vector3.UP)):
				return "Come closer to the board"
			return _at_board(id, rec, what, data)
		"till", "ring", "back":
			if s.counter == null or not _by(who, s.out(s.counter.pos + Vector3.UP)):
				return "Come closer to the pass"
			match what:
				"till":
					return take_till(peer, id)
				"back":
					return _give_back(peer, rec, id)
			_ring.rpc(id, s.counter.id)
			rec["rung"] = Clock.now           # whoever serves takes what's ready, without waiting for you
		"call":
			# The hand bell. Boats further out hear it.
			if who.held_item != CafeData.BELL or not _by(who, s.out(s.sign_piece.pos), CafeData.REACH + 4.0):
				return "Ring it at your restaurant"
			_ring.rpc(id, 0)
			return guests.call_boat(id)
		"clear":
			var row: Dictionary = left.get(int(data.get("left", 0)), {})
			if row.is_empty() or row.place != id:
				return ""
			if not _by(who, out(id, row.at)):
				return "Come closer to the table"
			var whole := who.held_item == CafeData.CLOTH or lively.washer.working(id) != null
			var plates := 0
			for key: int in left.keys():
				if key == row.id or whole and left[key].place == id and left[key].table == row.table:
					if String(left[key].gift).is_empty():
						plates += 1
						settle(key)
					else:
						_bank(key)
			lively.washer.cleared(peer, id, plates)
			_wipe.rpc(out(id, row.at))
		"hello":
			var v: Dictionary = visits.get(int(data.get("visit", 0)), {})
			if v.is_empty() or v.place != id:
				return ""
			if not _by(who, guests.head_of(v), 5.4):
				return "Come closer"
			guests.hello(v)
		"card":
			var v: Dictionary = visits.get(int(data.get("visit", 0)), {})
			if v.is_empty() or v.place != id or v.phase != "waiting":
				return "That order is done"
			var mine := Net.name_of(peer).left(16)
			v.cook = "" if v.get("cook", "") == mine else mine
			guests.publish(v)
	return ""


## Everything on that table but the parcel, which waits for a paw.
func _bank(id: int) -> void:
	var row: Dictionary = left[id]
	if int(row.pay) + int(row.tip) <= 0:
		return
	var gift: String = row.gift
	row.gift = ""
	_settle_into(places[row.place], row)
	row.gift = gift
	row.pay = 0
	row.tip = 0
	tell(row.place)
	_left.rpc(id, row)


func _give_back(peer: int, rec: Dictionary, id: int) -> String:
	if rec.returns.is_empty():
		return ""
	if not rec.owner in ["", key_of(peer)] and _owner_here(rec):
		return "That's for %s" % rec.owner_name
	var got: Dictionary = rec.returns.duplicate()
	rec.returns = {}
	tell(id)
	world.base._give.rpc_id(peer, got)
	return ""


func _owner_here(rec: Dictionary) -> bool:
	for peer: int in world.players:
		if key_of(peer) == rec.owner:
			return true
	return false


## The squares for guests, painted from above. An empty list: the room the sign stands in.
func _paint(id: int, rec: Dictionary, s: CafeSite, cells: Variant) -> String:
	if id < 0 or cells is not Array or cells.size() > CafeData.TILES:
		return ""
	var at := s.sign_piece.pos
	var tiles: Array = []
	for c: Variant in cells:
		if c is not Vector3i or not CafeSite.paintable(c, at):
			return "That's too far from the sign"
		if not tiles.has(c):
			tiles.append(c)
	rec["tiles"] = tiles
	tell(id)
	return ""


func _at_sign(peer: int, id: int, rec: Dictionary, s: CafeSite, what: String, data: Dictionary) -> String:
	match what:
		"name":
			rec.name = CafeData.tidy_name(data.get("text"), CafeData.NAME_MOST)
			tell(id)
		"open", "start":
			if what == "start":
				# A dish held up to the sign goes on the menu, and that opens the place too.
				var no := _chalk(rec, data.get("dish"), -1, s.board == null)
				if not no.is_empty():
					return no
				_chalked.rpc(id)
				tell(id)
				if rec.open:
					return ""
			var need := s.missing(rec.menu)
			if not need.is_empty():
				return need
			var shut := guests.shut(s)
			if not shut.is_empty():
				rec.shut = shut
				tell(id)
				return shut
			rec.shut = ""
			rec.open = true
			rec.wait = 2.5
			rec.today.erase("done")
			if String(rec.owner).is_empty():
				rec.owner = key_of(peer)
				rec.owner_name = Net.name_of(peer).left(16)
			tell(id)
			_opened.rpc(id, true)
			if int(rec.served) == 0:
				_tell_near(s.out(s.sign_piece.pos), "You're open. Somebody is rowing over" if not afloat.under_way(id) else CafeAfloat.SAIL_WORDS)
		"tiles":
			return _paint(id, rec, s, data.get("cells"))
		"close":
			if party.on(id):
				return CafeTales.STILL_ON
			rec.open = false
			guests.closing(id)
			staff.off_duty(id)
			if int(rec.today.guests) > 0:
				add_up(id)
				rec.today = day_sheet()
				rec.today["done"] = true
			tell(id)
			_opened.rpc(id, false)
	return ""


func _at_board(id: int, rec: Dictionary, what: String, data: Dictionary) -> String:
	var at := _line(rec, data)
	match what:
		"chalk":
			var no := _chalk(rec, data.get("dish"), at, false)
			if not no.is_empty():
				return no
		"wipe":
			if at < 0:
				return ""
			rec.menu.remove_at(at)
		"price":
			if at < 0:
				return ""
			rec.menu[at].price = (int(rec.menu[at].price) + 1) % 3
		"special":
			if at < 0:
				return ""
			rec.menu.push_front(rec.menu.pop_at(at))
		"title":
			if at < 0:
				return ""
			rec.menu[at].name = CafeData.tidy_name(data.get("text"), CafeData.DISH_MOST)
	_chalked.rpc(id)
	tell(id)
	return ""


## One more dish on the menu. The sign alone holds a few: there a new one takes the oldest's place.
func _chalk(rec: Dictionary, dish: Variant, at: int, swap: bool) -> String:
	if dish is not String or dish.length() > 64 or not CafeMenu.exists(dish):
		return "That can't go on a menu"
	if rec.menu.any(func(line: Dictionary) -> bool: return line.dish == dish):
		return "That's on the menu already"
	if rec.menu.size() >= int(CafeData.LINES[shells(rec)]):
		if not swap:
			return "The board is full. X wipes a dish off"
		rec.menu.pop_front()
	rec.menu.insert(clampi(at if at >= 0 else rec.menu.size(), 0, rec.menu.size()), {"dish": dish, "name": "", "price": 1})
	return ""


## The dish at the top of the menu is today's special.
static func special(rec: Dictionary) -> String:
	return rec.menu[0].dish if not rec.get("menu", []).is_empty() else ""


## What a dish is called here.
static func dish_name(rec: Dictionary, dish: String) -> String:
	for line: Dictionary in rec.get("menu", []):
		if line.dish == dish and not String(line.name).is_empty():
			return line.name
	return CafeMenu.title(dish)


static func price_level(rec: Dictionary, dish: String) -> int:
	for line: Dictionary in rec.get("menu", []):
		if line.dish == dish:
			return int(line.price)
	return 1


# ------------------------------------------------------------------ things that change hands

## The kitchen's exchange asks here for a restaurant's lanes: is the player close enough?
func near(peer: int, p: Base.Piece, lane: String, spot: int) -> bool:
	if lane in ScoopData.LANES:
		return world.scoop.near(peer, p, lane, spot)
	if lane in PrintShopData.LANES:
		return world.print_shop.near(peer, p, lane, spot)
	if lane in LivelyData.LANES:
		return lively.near(peer, p, lane, spot)
	var who: Player = world.players.get(peer)
	if who == null or p == null or who.sitting or who.frozen or who.asleep:
		return false
	if lane in StockData.LANES:
		return stock.near(who, p, lane, spot)
	match lane:
		"pass", "trim", "slab":
			return p.kind == CafeData.PASS and _by(who, p.pos + Vector3.UP)
		CafeBelt.LANE:
			return CafeBelt.is_one(p) and _by(who, p.pos + Vector3.UP, 5.6 if p.kind == CafeBelt.LONG else TILL_REACH)
		"guest":
			return visits.has(spot) and _by(who, guests.head_of(visits[spot]), 5.0)
		"gift":
			return left.has(spot) and _by(who, out(left[spot].place, left[spot].at))
		"hire":
			return p.kind == CafeData.SIGN and p.id > 0 and world.neighbours.homes.has(spot) and _by(who, NeighbourPose.read(world.neighbours.homes[spot].plan).at + Vector3.UP * 0.8, 5.0)
	return false


## And here the exchange happens. Returns why not, or "".
func apply(peer: int, p: Base.Piece, action: String, lane: String, item: String, spot: int, reply: Dictionary, fish: Dictionary) -> String:
	if lane in ScoopData.LANES:
		return world.scoop.apply(peer, p, action, lane, item, spot, reply)
	if lane in PrintShopData.LANES:
		return world.print_shop.apply(peer, p, action, lane, item, spot, reply)
	if lane in StockData.LANES:
		return stock.apply(peer, p, action, lane, item, spot, reply, fish)
	if lane in LivelyData.LANES:
		return lively.apply(peer, p, action, lane, item, spot, reply)
	var who: Player = world.players[peer]
	var trayed := who.held_item == CafeData.TRAY
	if action == "serve" and who.held_item != item and not trayed:
		return "Hold it in your paws"
	match lane:
		"pass":
			if action == "serve":
				return CafePass.put(p, item, spot, key_of(peer), Net.name_of(peer).left(16))
			if action == "take":
				var row := CafePass.take(p, item, spot)
				if row.is_empty():
					return "Someone took that one"
				reply.give = row.item
				reply.hold = not trayed
				if trayed:
					reply.tray = true
				guests.carried(key_of(peer), row)
				if trayed and view.trays.get(peer, []).size() >= CafeHands.tray_size(best_shells()):
					lively.washer.spend(place_of(p))          # the one more is on a clean plate
				return ""
		CafeBelt.LANE:
			return belt.apply(peer, p, action, item, spot, reply, trayed)
		"trim":
			return CafePass.trim(p, item, spot) if action == "serve" else "Try the pass"
		"slab":
			return CafePass.slab(self, p, action, item, reply, fish)
		"guest":
			var v: Dictionary = visits.get(spot, {})
			if Drinks.is_cup(item):
				return ElectricCafe.by_hand(self, v, item, peer)
			if item == LivelyData.BAG:
				return lively.popcorn.by_hand(peer, v)
			if v.is_empty() or v.phase != "waiting":
				return "They've been served"
			var dish := CafeMenu.key_of(item)
			if dish.is_empty() or Baking.whole(item):
				return "Put it on the pass first"
			if dish != v.dish:
				return "%s asked for %s" % [CafePeople.name_of(v.who), dish_name(places[v.place], v.dish).to_lower()]
			var row := guests.was_carrying(key_of(peer), item)
			guests.serve(v, item, row.get("by", key_of(peer)), key_of(peer), row.get("trim", ""))
			reply.served = true
			return ""
		"gift":
			var row: Dictionary = left.get(spot, {})
			if row.is_empty() or row.gift != item or item.is_empty():
				return "Someone took that one"
			_bank(spot)
			row.gift = ""
			reply.give = item
			settle(spot)
			return ""
		"hire":
			return staff.hire(peer, p.id, spot, item, reply)
	return "Try the pass"


# ------------------------------------------------------------------ small things everybody hears

@rpc("authority", "reliable", "call_local")
func _count_served() -> void:
	Save.cafe_served += 1
	Save.touch()


@rpc("authority", "reliable", "call_local")
func _opened(id: int, open: bool) -> void:
	view.opened(id, open)


@rpc("authority", "reliable", "call_local")
func _chalked(id: int) -> void:
	view.chalked(id)


@rpc("authority", "unreliable", "call_local")
func _ring(id: int, piece: int) -> void:
	view.rang(id, piece)


@rpc("authority", "unreliable", "call_local")
func _wipe(at: Vector3) -> void:
	view.wiped(at)


@rpc("authority", "reliable", "call_local")
func _says(visit: int, home: int, words: String) -> void:
	spoke.emit(visit, words)
	view.says(visit, home, words)


@rpc("authority", "reliable", "call_local")
func _step_up(id: int, shell: int) -> void:
	view.step_up(id, shell)


@rpc("any_peer", "reliable", "call_local")
func _tray(list: Array) -> void:
	view.tray_seen(Net.sender(), list)
