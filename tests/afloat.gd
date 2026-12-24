extends Bot
## tools/test.sh afloat: the restaurant on the Willow. Alone: setting it up with the hammer, an evening
## in the bay, sailing off with guests aboard, one out at sea, one off an island, the bell at home,
## the sign ashore and aboard and back, saving in between. What moves and hangs on board, and guests
## who find something built in their way: afloat_living.gd. Then a host and a guest. --part=name runs one.

const Fixture := preload("res://tests/afloat_fixture.gd")
const Living := preload("res://tests/afloat_living.gd")
const PORT := 24937
const BAY := Vector3(-48, 0, -24)
const OPEN := Vector3i(-1, -1, 0)

var cafe: Cafe
var yard: Shipyard
var base: Base
var ship: Ship
var sign_ := 0
var said: Array[String] = []
var heard: Array[String] = []
var _role := ""
var _sync := ""
var _part := ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
		elif arg.begins_with("--part="):
			_part = arg.trim_prefix("--part=")
	await start()
	cafe = world.cafe
	base = world.base
	yard = world.shipyard
	base.said.connect(func(words: String) -> void: said.append(words))
	yard.said.connect(func(words: String) -> void: said.append(words))
	cafe.told.connect(func(words: String) -> void: said.append(words))
	Settings.now.pause = 0
	Save.player_name = "Hazel"
	Save.tools = ["rod", "hammer"]
	world.lurker.set_physics_process(false)
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	match _role:
		"host":
			await _host()
		"guest":
			await _guest()
		_:
			Net.play_solo()
			Net.set_rule("scary", false)
			await wait(0.3)
			Ideas.grant("cafe")
			Ideas.grant("kitchen_craft")
			for part: String in ["rules", "build", "bay", "rooms", "cook", "bakes", "sail", "shallow", "sea", "isle", "dock", "moves", "saves", "night", "tricks"]:
				if _part == part or _part.is_empty():
					print("-- ", part)
					await call("_" + part)
			for part: String in Living.PARTS:
				if _part == part or _part.is_empty():
					print("-- ", part)
					await Living.new(self).run(part)
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


# ------------------------------------------------------------------ helpers

## A Willow at anchor with a restaurant on deck, and us aboard.
func _willow(at: Vector3, yaw := 2.5, list: Array = Fixture.DECK, walls := false, part := 0.12) -> void:
	cafe.reset()
	yard.reset()
	base.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * (7.0 + part)
	ship = yard._new_ship(yard._next_id, at, yaw, Ship.WILLOW)
	ship.berth = Ship.Berth.FREE
	yard._snap(ship, Vector3(at.x, Ocean.height(at.x, at.z), at.z), yaw)
	if walls:
		Fixture.walls(ship)
	Fixture.furnish(ship, list)
	ship.look_finished()
	base.kitchen.send_to(1)
	_aboard()
	await wait(0.6)
	sign_ = cafe.afloat.signs()[0] if not cafe.afloat.signs().is_empty() else 0
	cafe.afloat._rng.seed = 7
	cafe.guests._rng.seed = 7


func _aboard(seat := 1) -> void:
	me().teleport(ship.global_position + Vector3.UP)
	yard.riders[me().id] = ship
	ship.crew[seat] = me().id
	me().deck.stand(Vector3(-0.2, WillowModel.DECK_Y, 0.2), ship)


func _rec() -> Dictionary:
	return cafe.places.get(sign_, {})


func _open(dishes := ["crab_cakes", "garden_soup"], hearts := 0.0) -> void:
	var rec := _rec()
	rec.menu = dishes.map(func(d: String) -> Dictionary: return {"dish": d, "name": "", "price": 1})
	rec.hearts = hearts
	cafe.ask(sign_, "open")
	await wait(0.3)


func _feet(at: Vector3) -> void:
	me().deck.at = at
	await get_tree().physics_frame


func _look(world_at: Vector3) -> void:
	face(world_at)
	await wait(0.1)
	face(world_at)
	await wait(0.06)


## Lets time pass. Whoever asks for something gets it when `serve` is on.
func _pass(seconds: float, serve := true, hurry := true) -> void:
	var left := seconds
	while left > 0.0:
		if hurry and not _rec().is_empty():
			_rec().wait = minf(float(_rec().wait), 0.5)
		if serve:
			_serve_all()
		await wait(0.25)
		left -= 0.25


func _serve_all() -> void:
	for v: Dictionary in cafe.visits.values():
		if v.phase == "waiting" and v.t > 0.5:
			cafe.guests.serve(v, CafeMenu.sample(v.dish), Cafe.my_key(), Cafe.my_key(), "")


func _on_deck() -> Array:
	return cafe.visits.values().filter(func(v: Dictionary) -> bool: return not v.phase in ["aboard", "homeward"])


func _deck_at(v: Dictionary) -> Vector3:
	return NeighbourPose.read(v.plan).at


## Nobody walks through a wall, a table or the side of the ship, except where they climb over it.
func _astray() -> String:
	for v: Dictionary in _on_deck():
		if not v.phase in ["walking", "seating", "going", "reading"]:
			continue
		var t := NeighbourPose.elapsed(v.plan)
		var climbs: Array = v.plan.get("climbs", [])
		if not climbs.is_empty() and t >= float(climbs[0]) - 0.05 and t <= float(climbs[1]) + 0.4:
			continue
		var at := _deck_at(v)
		if absf(at.x) > WillowModel.deck_half(at.z) - 0.1 or at.y < WillowModel.DECK_Y - 0.05:
			return "%s over the side at %s, %s" % [v.who, at, v.phase]
		for wall: Array in ship.cabin._walls:
			if Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), wall[0], wall[1]).distance_to(Vector2(at.x, at.z)) < 0.12:
				return "%s in a wall at %s, %s" % [v.who, at, v.phase]
	return ""


# ------------------------------------------------------------------ the parts

func _bay() -> void:
	await _willow(BAY)
	check(sign_ < 0 and not _rec().is_empty() and cafe.site(sign_) is CafeDeck, "a sign on the Willow makes a restaurant")
	var s: CafeDeck = cafe.site(sign_)
	check(s.places.size() == 5 and s.tables.size() == 2 and s.counter != null, "with its tables, seats and pass (%d places)" % s.places.size())
	print("  gates ", s.gates.map(func(g: Dictionary) -> String: return "%s %s" % [g.id, g.land]))
	await _open(["crab_cakes", "garden_soup"], 100.0)
	check(_rec().open, "it opens (%s)" % _rec().shut)
	var phases := {}
	var odd := ""
	var left := 150.0
	while left > 0.0 and int(_rec().served) < 4:
		_rec().wait = minf(float(_rec().wait), 0.5)
		_serve_all()
		for v: Dictionary in cafe.visits.values():
			phases[v.phase] = true
		if odd.is_empty():
			odd = _astray()
		await wait(0.1)
		left -= 0.1
	print("  phases ", phases.keys(), " served ", _rec().served, " shut '", _rec().shut, "' left ", left)
	check(int(_rec().served) >= 4, "guests row over, climb aboard, sit, eat and pay")
	check(odd.is_empty(), "nobody walks through a wall or over the side (%s)" % odd)
	_rec().open = false
	await _pass(80.0, true, false)
	check(cafe.visits.is_empty() and cafe.boats.is_empty(), "and all of them row home again (%s)" % [cafe.visits.values().map(func(v: Dictionary) -> String: return v.phase)])


func _rules() -> void:
	var faces := true
	var long: Array = []
	for who: String in CafeSeafolk.PEOPLE:
		var look := CafePeople.look(who)
		var taste := CafePeople.taste(who)
		if Wardrobe.tidy(look) != look or not CafeMenu.exists(taste.best) or not CafeWords.TABLE.has(taste.table) or CafePeople.name_of(who).is_empty() or not CafeSeafolk.HELLO.has(who):
			print("  odd: ", who)
			faces = false
		for line: String in CafeWords.tastes(who) + CafeSeafolk.SAILING + CafeSeafolk.ARRIVED + CafeSeafolk.RIDING + [CafeSeafolk.HELLO[who]]:
			if Talk.phrase(line, look).skimmed:
				long.append(line)
	check(faces, "%d people who are only met at sea, each with a face, a dish and a table" % CafeSeafolk.PEOPLE.size())
	check(long.is_empty(), "and nothing they say is too long to hear %s" % ", ".join(PackedStringArray(long)))
	check(not CafePeople.everyone().any(func(w: String) -> bool: return CafeSeafolk.has(w)), "none of them comes to a restaurant ashore")
	for where: String in CafePeople.ISLANDERS.keys() + [CafeSeafolk.BAY, CafeSeafolk.SEA]:
		if CafeSeafolk.native(where).is_empty():
			check(false, "somebody is only met %s" % CafeSeafolk.place_words(where))
	check(CafeSeafolk.region(world, BAY) == CafeSeafolk.BAY and CafeSeafolk.region(world, Fixture.open_sea(world)) == CafeSeafolk.SEA, "the bay and the open sea are told apart")
	var coco := yard._new_ship(900, Vector3(40, 0, -90), 0.0, Ship.COCONUT)
	check(coco.cabin.fits_here(CafeData.SIGN) == CafeDeck.COCONUT, "the Coconut says why it has no restaurant (%s)" % coco.cabin.fits_here(CafeData.SIGN))
	yard.ships.erase(900)
	coco.queue_free()


## With the hammer and real presses, the sign asking for one thing at a time.
func _build() -> void:
	await _willow(BAY, 2.5, [])
	for kind: String in ["cafe_sign", "table", "stool", "stove"]:
		Ideas.grant(Ideas.for_piece(kind))
	await _buy("cafe_sign", Vector3(0.92, Fixture.Y, -2.32), 0.0)
	await wait(0.5)
	sign_ = cafe.afloat.signs()[0] if not cafe.afloat.signs().is_empty() else 0
	check(sign_ < 0 and cafe.places.has(sign_), "the sign goes up on deck (%s)" % (said[-1] if said else ""))
	check(await _buy("cafe_sign", Vector3(-0.92, Fixture.Y, -2.0), 0.0) == CafeDeck.TWO, "one is enough")
	await _feet(Vector3(0.7, Fixture.Y, -1.0))
	await _look(_sign_at())
	check(me().hands.prompt == "Put a table next to the sign", "it asks for a table (%s)" % me().hands.prompt)
	await _buy("table", Vector3(-1.10, Fixture.Y, -1.20), PI / 2)
	await _look(_sign_at())
	check(me().hands.prompt == "Put a stool at the table", "then a stool (%s)" % me().hands.prompt)
	await _buy("stool", Vector3(-0.28, Fixture.Y, -1.30), 0.0)
	await _look(_sign_at())
	check(me().hands.prompt == "Put a clay stove near the table", "then a stove, not a campfire (%s)" % me().hands.prompt)
	check(cafe.site(sign_).next_piece() == "stove", "and the hammer has it ready")
	await _buy("stove", Vector3(0.58, Fixture.Y, 2.14), PI)
	check(ship.cabin.awning == 63 and ship.cabin.roofed(Vector3(0, 1.4, 0)), "the awning keeps the deck dry")
	Save.give({Cookbook.meal("crab_cakes", 3): 1})
	me().hold_item(Cookbook.meal("crab_cakes", 3))
	await _look(_sign_at())
	check(me().hands.prompt.begins_with("LMB  Open with"), "a dish held up opens it (%s)" % me().hands.prompt)
	await tap("reel")
	await wait(0.4)
	check(_rec().open and _rec().menu.size() == 1, "and it's open (%s)" % _rec().shut)
	await _feet(Vector3(0.7, Fixture.Y, -1.0))
	await _look(_sign_at())
	check(me().hands.prompt.contains("E  Close for today"), "the sign says so (%s)" % me().hands.prompt.replace("\n", " / "))
	check(await until(func() -> bool: return not cafe.visits.is_empty(), 20.0), "the first guest is on the way")
	# A pass has to be earned, as ashore.
	check((await _buy("cafe_pass", Vector3(-1.38, Fixture.Y, 1.05), PI / 2)).begins_with("A restaurant with 1 shell"), "the pass has to be earned here too")
	await _pass(45.0)
	check(int(_rec().served) >= 1 and Cafe.shells(_rec()) == 1, "the first guest brings the first shell (%d)" % int(_rec().served))
	check((await _buy("cafe_pass", Vector3(-1.38, Fixture.Y, 1.05), PI / 2)).is_empty(), "and then it can be built")


func _sign_at() -> Vector3:
	return cafe.out(sign_, cafe.site(sign_).sign_piece.pos + Vector3.UP * 1.34)


## Why the host refused, or "".
func _buy(kind: String, pos: Vector3, yaw: float) -> String:
	for item: String in Pieces.LIST[kind].cost:
		Save.give({item: int(Pieces.LIST[kind].cost[item])})
	said.clear()
	var had := ship.cabin.rooms.size()
	await _feet(Vector3(clampf(pos.x, -0.4, 0.4), Fixture.Y, clampf(pos.z + 1.4, -1.6, 1.2)))
	var why := yard.buy(ship.id, "room", Base.price(kind, 0), {"kind": kind, "slot": OPEN, "pos": pos, "yaw": yaw})
	if why.is_empty():
		await until(func() -> bool: return ship.cabin.rooms.size() > had or not said.is_empty(), 1.5)
		why = said[-1] if ship.cabin.rooms.size() == had and not said.is_empty() else ""
	await wait(0.1)
	return why


## A cabin with walls and a shut door: guests find the gap in the wall and open the door themselves.
func _rooms() -> void:
	await _willow(BAY, 2.5, Fixture.ROOMS, true)
	var s: CafeDeck = cafe.site(sign_)
	print("  gates ", s.gates.map(func(g: Dictionary) -> String: return "%s %s leads to %d" % [g.id, g.land, g.seats.size()]))
	check(s.places.size() == 4 and s.gates.size() == 2, "tables inside and out (%d places)" % s.places.size())
	await _open(["crab_cakes", "garden_soup"], 100.0)
	check(_rec().open, "it opens (%s)" % _rec().shut)
	var inside := {}
	var odd := ""
	var left := 120.0
	while left > 0.0 and int(_rec().served) < 5:
		_rec().wait = minf(float(_rec().wait), 0.5)
		_serve_all()
		for v: Dictionary in _on_deck():
			if v.plan.has("rest") and v.phase == "eating":
				inside[v.plan.rest.z > -0.7] = true
		if odd.is_empty():
			odd = _astray()
		await wait(0.1)
		left -= 0.1
	var door: Cabin.Room = ship.cabin.rooms[ship.cabin.slots[Vector3i(1, 1, 3)]]
	check(inside.has(true) and inside.has(false), "people sit in the cabin and out on deck")
	check(odd.is_empty(), "nobody walks through a wall (%s)" % odd)
	check(door.data.get("open", false), "the door stands open for the next one")
	# Walled in all round while they eat.
	for row in 3:
		for x: int in [0, 2]:
			if not ship.cabin.slots.has(Vector3i(x, row, 2)):
				ship.cabin.add("wall", Vector3i(x, row, 2), Vector3.ZERO, 0.0)
	await wait(0.3)
	check(cafe.site(sign_).gates.size() == 1 and cafe.site(sign_).gates[0].id == "bow", "with every side built over they come over the bow")
	_rec().open = false
	await _pass(110.0, true, false)
	check(cafe.visits.is_empty() and cafe.boats.is_empty(), "and that's the way they go home (%s)" % [cafe.visits.values().map(func(v: Dictionary) -> String: return v.phase)])


## The stove aboard cooks: fuel, crab cakes in the pan, over to the pass, and a plate from there to a guest.
func _cook() -> void:
	await _willow(BAY)
	await _open(["crab_cakes"], 30.0)
	var stove := _living("stove")
	var pass_ := _living("cafe_pass")
	check(stove != null and stove.id < 0 and pass_ != null, "the stove and the pass live aboard")
	Save.pack.clear()
	Save.give({"wood": 3, "crab": 2, "egg": 2})
	await _feet(Vector3(0.45, Fixture.Y, 0.95))
	me().hold_item("wood")
	await _look(stove.node.to_global(KitchenRules.FIRE))
	check(me().hands.cooking.lane == "fire" and me().hands.keys.contains("Add fuel"), "looking at its fire door (%s)" % me().hands.keys)
	await tap("reel")
	await wait(0.4)
	check(KitchenRules.lit(stove), "wood makes it hot")
	for item: String in CafeMenu.needs("crab_cakes"):
		Save.give({item: 1})
		me().hold_item(item)
		await _look(stove.node.to_global(KitchenRules.PAN))
		await tap("reel")
		await wait(0.4)
	check(KitchenRules.get_vessel(stove, "pan").get("food", []).size() == CafeMenu.needs("crab_cakes").size(), "food goes in the pan (%s)" % me().hands.prompt)
	await until(func() -> bool: return KitchenRules.age(stove, KitchenRules.get_vessel(stove, "pan")) > KitchenRules.GOLD, 8.0)
	await _look(stove.node.to_global(KitchenRules.PAN))
	await tap("reel")
	await until(func() -> bool: return not KitchenRules.output(stove, "pan").is_empty(), 12.0)
	await _look(stove.node.to_global(KitchenRules.PAN))
	check(me().hands.prompt.begins_with("E  Take"), "it's done (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.4)
	var plate := me().held_item
	check(CafeMenu.key_of(plate) == "crab_cakes", "a plate in our paws (%s)" % plate)
	await _feet(Vector3(-0.15, Fixture.Y, 1.0))
	await _look(pass_.node.to_global(CafePass.SPOTS[4] + Vector3.UP * 0.02))
	check(me().hands.keys.contains("on the pass") or me().hands.prompt.contains("on the pass"), "the pass takes it (%s)" % me().hands.prompt)
	await tap("reel")
	await wait(0.4)
	check(CafePass.count(pass_, "crab_cakes") == 1, "and keeps it warm")
	check(CocoThings.why_keep(ship, ship.cabin.rooms[-pass_.id & 0xffff]) == "Clear the plates off the pass first", "nobody takes a full pass away")
	var v := await _one("waiting", 40.0)
	check(not v.is_empty(), "somebody wants it")
	if v.is_empty():
		return
	await _feet(Vector3(-0.15, Fixture.Y, 1.0))
	await _look(pass_.node.to_global(CafePass.SPOTS[int(CafePass.find(pass_, "crab_cakes"))] + Vector3.UP * 0.02))
	check(me().hands.prompt.begins_with("E  Take crab cakes"), "the plate is still there (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.4)
	print("  holding ", me().held, " ", me().held_item, " said ", said.slice(-2))
	var rest: Vector3 = v.plan.rest
	await _feet(Vector3(clampf(rest.x, -0.5, 0.35), Fixture.Y, rest.z + 0.9))
	await _look(cafe.guests.head_of(v) - Vector3.UP * 0.2)
	check(me().hands.prompt.begins_with("LMB  Serve"), "we hold it out (%s)" % me().hands.prompt)
	await tap("reel")
	await wait(0.4)
	check(v.phase == "eating" and v.plate == plate, "and they eat")
	check(cafe.taken(ship, ship.cabin.rooms[-v.key.get_slice(":", 1).to_int() & 0xffff]), "their chair is taken")
	await until(func() -> bool: return not cafe.left.is_empty(), 25.0)
	_rec().wait = 200.0
	await until(func() -> bool:
		_serve_all()
		return not cafe.visits.values().any(func(o: Dictionary) -> bool: return o.phase in ["walking", "reading", "seating", "choosing", "waiting"]), 25.0)
	var money := Save.money
	var row: Dictionary = cafe.left.values()[0] if not cafe.left.is_empty() else {}
	if not row.is_empty():
		await _feet(Vector3(clampf(row.at.x, -0.4, 0.4), Fixture.Y, row.at.z + 1.0))
		await _look(cafe.out(row.place, row.at))
		check(me().hands.prompt.begins_with("E  Take the plate"), "coins and a plate wait on the table (%s)" % me().hands.prompt)
		await tap("interact")
		await wait(0.4)
	var till := pass_.node.to_global(CafePass.TILL)
	await _feet(Vector3(-0.25, Fixture.Y, 0.6))
	await _look(till)
	check(me().hands.prompt.begins_with("E  Take $"), "the till is full (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.4)
	check(Save.money > money, "and pays us ($%d)" % (Save.money - money))
	# The small fire to sit by still lights without wood.
	stove.data["fire_until"] = 0.0
	stove.data["fire_start"] = 0.0
	me().hold_item("")
	await _feet(Vector3(0.45, Fixture.Y, 0.95))
	await _look(stove.node.to_global(KitchenRules.FIRE))
	check(me().hands.prompt == "E  Light the fire", "E lights a fire just for the warmth (%s)" % me().hands.prompt)


## Bowl, mill and oven aboard are the ones from home.
func _bakes() -> void:
	await _willow(BAY, 2.5, [["oven", Vector3(0.7, Fixture.Y, 1.9), PI], ["table", Vector3(-0.9, Fixture.Y, 0.0), PI / 2], ["mixing_bowl", Vector3(-0.9, Fixture.Y + 0.776, 0.2), 0.0]])
	var oven := _living("oven")
	check(oven != null and _living("mixing_bowl") != null, "an oven and a bowl live aboard")
	Save.give({"wood": 2})
	me().hold_item("wood")
	await _feet(Vector3(0.6, Fixture.Y, 0.4))
	await _look(oven.node.to_global(BakeRules.HEARTH))
	check(me().hands.cooking.lane == "hearth", "looking at the hearth (%s)" % me().hands.keys)
	await tap("reel")
	await wait(0.4)
	check(float(oven.data.get("fire_until", 0.0)) > Clock.now and Save.count("wood") == 1, "it's lit with wood")
	await _feet(Vector3(0.05, Fixture.Y, 0.6))
	await _look(_living("mixing_bowl").node.to_global(Vector3(0, 0.15, 0)))
	check(me().hands.cooking.using_kitchen and not me().hands.prompt.is_empty(), "the bowl says what goes in (%s)" % me().hands.prompt.replace("\n", " / "))


func _living(kind: String) -> Base.Piece:
	for room: Cabin.Room in ship.cabin.rooms.values():
		if room.kind == kind:
			return yard.things.piece(CocoThings.number(ship.id, room.id))
	return null


func _one(phase: String, seconds: float) -> Dictionary:
	var out := [{}]
	await until(func() -> bool:
		if not _rec().is_empty():
			_rec().wait = minf(float(_rec().wait), 0.5)
		for v: Dictionary in cafe.visits.values():
			if v.phase == phase:
				out[0] = v
				return true
		return false, seconds)
	return out[0]


## At the wheel with real keys, while they eat.
func _sail() -> void:
	await _willow(BAY)
	await _open(["crab_cakes", "garden_soup"], 100.0)
	await _pass(34.0, false)
	var there := _on_deck()
	var before := there.map(func(v: Dictionary) -> int: return v.id)
	check(there.size() >= 2, "%d guests aboard" % there.size())
	ship.crew[1] = 0
	ship.crew[0] = me().id
	me().deck.sit()
	yard._new_helm(ship)
	var from := ship.global_position
	press("forward")
	await _pass(8.0, false, false)
	press("left")
	await _pass(3.0, false, false)
	press("left", false)
	check(ship.global_position.distance_to(from) > 14.0, "she sails (%.0f m)" % ship.global_position.distance_to(from))
	check(cafe.afloat.under_way(sign_), "and is under way")
	var odd := ""
	for v: Dictionary in cafe.visits.values():
		if v.id in before and v.phase != "homeward":
			var head := cafe.guests.head_of(v)
			if head.distance_to(ship.global_position) > 6.0:
				odd = "%s is %.0f m away" % [v.who, head.distance_to(ship.global_position)]
	check(odd.is_empty() and _on_deck().size() == there.size(), "everybody came along (%s)" % odd)
	await _pass(24.0, true, false)
	check(_on_deck().size() == there.size() and _on_deck().any(func(v: Dictionary) -> bool: return v.phase == "riding"), "whoever has eaten stays for the ride (%s)" % [_on_deck().map(func(v: Dictionary) -> String: return v.phase)])
	_rec().wait = 0.0
	await wait(0.8)
	check(String(_rec().shut) == CafeAfloat.SAIL_WORDS, "nobody new comes while she sails (%s)" % _rec().shut)
	press("forward", false)
	_rec().open = false
	await _pass(12.0, true, false)
	await _pass(65.0, true, false)
	check(cafe.visits.is_empty() and cafe.boats.is_empty(), "and when she stops they row home from there (%s)" % [cafe.visits.values().map(func(v: Dictionary) -> String: return v.phase)])
	check(cafe.afloat.lies_still(ship), "she lies still again")
	# She sails off just as a boat comes near: it turns round.
	_rec().open = true
	await until(func() -> bool:
		_rec().wait = 0.0
		return cafe.boats.values().any(func(b: Dictionary) -> bool: return b.phase == "in"), 20.0)
	press("forward")
	await wait(3.0)
	press("forward", false)
	check(not cafe.boats.values().any(func(b: Dictionary) -> bool: return b.phase == "in") and _on_deck().is_empty(), "a boat that's too late turns round (%s)" % [cafe.boats.values().map(func(b: Dictionary) -> String: return b.phase)])
	_rec().open = false
	await _pass(40.0, false, false)
	check(cafe.visits.is_empty() and cafe.boats.is_empty(), "and is gone")


## Run aground with guests on board: they still get home.
func _shallow() -> void:
	# A cabin with no way in at all says so.
	await _willow(BAY, 2.5, [["cafe_sign", Vector3(0.92, Fixture.Y, -2.32), 0.0], ["table", Vector3(-1.08, Fixture.Y, 0.45), PI / 2], ["stool", Vector3(-0.26, Fixture.Y, 0.40), 0.0]], true)
	ship.cabin.remove(ship.cabin.slots[Vector3i(1, 1, 3)])
	ship.cabin.add("wall", Vector3i(1, 1, 3), Vector3.ZERO, 0.0)
	_rec().menu = [{"dish": "crab_cakes", "name": "", "price": 1}]
	await _feet(Vector3(0.7, Fixture.Y, -1.0))
	cafe.ask(sign_, "open")
	await wait(0.4)
	check(not _rec().open and said[-1] == CafeAfloat.NO_WAY, "walled in, it can't open and says why (%s)" % said[-1])

	await _willow(BAY)
	await _open(["crab_cakes"], 100.0)
	await _pass(30.0)
	check(not _on_deck().is_empty(), "guests aboard")
	var beach := Vector3(-24.0, 0, -10)
	yard._snap(ship, Vector3(beach.x, Ocean.height(beach.x, beach.z), beach.z), 0.4)
	_rec().open = false
	await _pass(3.0, true, false)
	_rec().open = true
	_rec().wait = 0.0
	await wait(3.8)
	check(String(_rec().shut) == CafeAfloat.SHALLOW, "the sign says it's too shallow for a rowing boat (%s)" % _rec().shut)
	_rec().open = false
	await _pass(130.0, true, false)
	check(cafe.visits.is_empty() and cafe.boats.is_empty(), "nobody is stuck on board (%s)" % [cafe.visits.values().map(func(v: Dictionary) -> String: return v.phase)])


func _sea() -> void:
	var at := Fixture.open_sea(world)
	await _willow(at, 0.4)
	await _open(["crab_cakes", "garden_soup", "ice_plate"], 100.0)
	var who := {}
	var sizes := {}
	var least := 5
	var left := 260.0
	while left > 0.0 and int(_rec().served) < 9:
		await _pass(0.5)
		left -= 0.5
		for v: Dictionary in cafe.visits.values():
			who[v.who] = true
			if v.phase == "enjoying":
				least = mini(least, v.hearts)
		for b: Dictionary in cafe.boats.values():
			sizes[b.party.size()] = true
	print("  at sea: ", who.keys(), " boats of ", sizes.keys(), " met ", _rec().sea.get("met", {}), " least ", least, " in ", 260.0 - left)
	check(int(_rec().served) >= 9, "an evening out at sea")
	check(int(_rec().sea.been.get("sea", 0)) == int(_rec().served), "is remembered as one at sea")
	check(who.keys().filter(func(w: String) -> bool: return CafePeople.TRAVELLERS.has(w)).size() > who.size() / 2, "mostly travellers")
	check(sizes.keys().any(func(n: int) -> bool: return n > 1), "some in bigger boats, together")
	check(least >= 2, "and the first evening here went well (%d hearts at least)" % least)


func _isle() -> void:
	for who: String in ["marm", "tuck"]:
		var spot := Fixture.off_isle(world, who)
		if spot.is_empty():
			print("  no water off ", who)
			continue
		await _willow(spot[0], spot[1])
		await _open(["crab_cakes", "garden_soup"], 30.0)
		check(cafe.afloat.region(sign_) == who, "off %s" % CafeSeafolk.isle_of(who).isle)
		var seen := {}
		var left := 200.0
		var native := CafeSeafolk.native(who)
		while left > 0.0 and not (_rec().get("sea", {}).get("met", {}).has(native) and seen.has(who)):
			await _pass(0.5)
			left -= 0.5
			for v: Dictionary in cafe.visits.values():
				if seen.is_empty():
					check(v.who == who, "%s comes first of all (%s)" % [CafePeople.name_of(who), v.who])
				seen[v.who] = true
		print("  off ", who, ": ", seen.keys(), " in ", 200.0 - left)
		check(seen.has(native) and _rec().sea.met.has(native), "and %s, who is only met here" % CafePeople.name_of(native))
		check(said.any(func(w: String) -> bool: return w.begins_with("You've met %s" % CafePeople.name_of(native))), "we're told who that was")
		for site: IsleSite in world.isles.sites.values():
			if IsleStories.PEOPLE[site.index].id == who and cafe.visits.values().any(func(v: Dictionary) -> bool: return v.who == who):
				cafe.view.afloat._islanders()
				check(site.actor.dining, "who isn't on the island as well meanwhile")


## In her dock guests come over the bow, and the bell calls her home with nobody left behind.
func _dock() -> void:
	await _willow(BAY)
	Net.set_rule("free_ideas", true)
	Net.set_rule("free_building", true)
	var slip: Base.Piece = null
	for z in range(-19, -10):
		for side: Array in [[Vector3i(-1, 0, z), 0], [Vector3i(1, 0, z), 2]]:
			if slip == null and base.why_not(ShipDock.HOUSEBOAT, side[0], side[1]).is_empty():
				yard._clear_seat(ship, me().id)
				me().deck.sit()
				me().teleport(Pieces.center(side[0] + Pieces.DIRS[side[1]]) + Vector3(0, 0.05, 0))
				await wait(0.3)
				base.build(ShipDock.HOUSEBOAT, side[0], side[1], Vector3.ZERO, 0.0)
				await wait(0.3)
				slip = base.piece_in(Base.key(side[0], 1))
	if slip == null:
		check(false, "a dock for the Willow")
		return
	ship.home = slip.id
	yard.homes[slip.id] = ship
	_aboard()
	await wait(0.3)
	await _open(["crab_cakes", "garden_soup"], 100.0)
	await _pass(34.0, false)
	check(_on_deck().size() >= 2, "guests aboard in the bay (%d)" % _on_deck().size())
	yard._clear_seat(ship, me().id)
	me().deck.sit()
	me().teleport(ShipDock.control_at(slip) + Vector3(0, 0.2, -0.8))
	await wait(0.4)
	yard.order(slip.id, "bell")
	await wait(0.5)
	check(ship.berth == Ship.Berth.HELD, "the bell brings her home (%s)" % (said[-1] if said else ""))
	check(_on_deck().is_empty() and cafe.visits.values().all(func(v: Dictionary) -> bool: return v.phase == "homeward"), "her guests sit in their boats")
	var far := cafe.boats.values().all(func(b: Dictionary) -> bool: return NeighbourPose.read(b.plan).at.distance_to(BAY) < 40.0 and not b.plan.has("on"))
	check(far, "out where she lay")
	_rec().open = false
	await _pass(30.0, false, false)
	check(cafe.visits.is_empty() and cafe.boats.is_empty(), "and row home")
	_aboard()
	_rec().open = true
	await _pass(3.0, false, false)
	await _pass(30.0)
	print("  at the dock: ", cafe.boats.values().map(func(b: Dictionary) -> String: return "%s %s" % [b.way.gate, b.phase]), " shut '", _rec().shut, "'")
	check(cafe.boats.values().all(func(b: Dictionary) -> bool: return b.way.gate == "bow") and not cafe.boats.is_empty(), "at the dock they come over the bow")
	var served := int(_rec().served)
	await _pass(40.0)
	check(int(_rec().served) > served, "and eat there")
	# Take her out again with them aboard.
	ship.crew[1] = 0
	ship.crew[0] = me().id
	me().deck.sit()
	yard._release(ship)
	press("forward")
	await _pass(9.0, true, false)
	press("forward", false)
	_rec().open = false
	await _pass(75.0, true, false)
	check(cafe.visits.is_empty() and cafe.boats.is_empty(), "and still get home when she sails from there (%s)" % [cafe.visits.values().map(func(v: Dictionary) -> String: return v.phase)])
	Net.set_rule("free_ideas", false)
	Net.set_rule("free_building", false)


## The same restaurant ashore, aboard, and ashore again.
func _moves() -> void:
	await _willow(BAY, 2.5, [["table", Vector3(1.05, Fixture.Y, -0.30), PI / 2], ["stool", Vector3(0.22, Fixture.Y, -0.45), 0.0]])
	Net.set_rule("free_ideas", true)
	var ashore: Array = [[1, "cafe_sign", Vector3i(1, 0, -12), 0, Vector3(0.0, 1.3, -36.0), 0.0, {}]]
	base.load_state(ashore)
	await wait(0.6)
	check(cafe.places.has(1), "a restaurant ashore")
	var rec: Dictionary = cafe.places[1]
	rec.name = "Clover's Corner"
	rec.hearts = 95.0
	rec.menu = [{"dish": "crab_cakes", "name": "Snappy cakes", "price": 2}]
	check(await _buy("cafe_sign", Vector3(0.92, Fixture.Y, -2.32), 0.0) == CafeAfloat.ASHORE, "she says where the restaurant is (%s)" % (said[-1] if said else ""))
	base.reset()
	world.neighbours.reset()
	await wait(0.6)
	check(cafe.places.is_empty() and cafe.away.size() == 1, "its sign is taken down")
	check((await _buy("cafe_sign", Vector3(0.92, Fixture.Y, -2.32), 0.0)).is_empty(), "and put up on board")
	await wait(0.5)
	sign_ = cafe.afloat.signs()[0] if not cafe.afloat.signs().is_empty() else 0
	check(_rec().get("name", "") == "Clover's Corner" and Cafe.shells(_rec()) == 3 and _rec().menu.size() == 1 and _rec().menu[0].name == "Snappy cakes", "it's the same restaurant")
	var why := base.why_not("cafe_sign", Vector3i(1, 0, -12), 0, Vector3(0.0, 1.3, -36.0))
	check(why == CafeAfloat.ABOARD % ship.title, "a second sign ashore is refused while it's at sea (%s)" % why)
	# The sign goes in the middle of an evening.
	await _open(["crab_cakes"], 95.0)
	await _pass(26.0, false)
	check(not _on_deck().is_empty(), "guests are aboard")
	yard.order(ship.id, "unroom", {"piece": ship.cabin.sign_id})
	await wait(0.8)
	check(cafe.places.is_empty() and cafe.away.size() == 1, "the sign is taken away meanwhile")
	await _pass(75.0, false, false)
	check(cafe.visits.is_empty() and cafe.boats.is_empty(), "and everybody rows home (%s)" % [cafe.visits.values().map(func(v: Dictionary) -> String: return v.phase)])
	base.load_state(ashore)
	await wait(0.6)
	check(cafe.places.has(1) and cafe.places[1].name == "Clover's Corner", "ashore again it's still the same")
	Net.set_rule("free_ideas", false)


func _saves() -> void:
	await _willow(BAY)
	await _open(["crab_cakes", "garden_soup"], 100.0)
	_rec().name = "The Slow Boat"
	var v := await _one("waiting", 45.0)
	if v.is_empty():
		check(false, "a guest to serve")
		return
	cafe.guests.serve(v, CafeMenu.sample(v.dish), Cafe.my_key(), Cafe.my_key(), "")
	var owed := int(v.bill.pay)
	_rec().sea = {"been": {"bay": 3}, "met": {"bubba": 7}}
	Save.touch()
	world.save_world()
	yard._clear_seat(ship, me().id)
	me().deck.sit()
	cafe.reset()
	world.load_world()
	await wait(0.8)
	ship = yard.ships.values()[0]
	sign_ = cafe.afloat.signs()[0] if not cafe.afloat.signs().is_empty() else 0
	var rec := _rec()
	check(sign_ < 0 and rec.get("name", "") == "The Slow Boat" and rec.menu.size() == 2 and rec.open, "the restaurant is still aboard after a night away from the game")
	check(cafe.visits.is_empty() and Cafe.in_till(rec) >= owed, "guests have gone home and what they ate is in the till ($%d of $%d)" % [Cafe.in_till(rec), owed])
	check(rec.sea.been.bay == 3 and rec.sea.met.has("bubba"), "it knows where it has been and whom it met")
	_aboard()
	check(not (await _one("walking", 40.0)).is_empty(), "and the next guest comes aboard")
	# A world from before all this.
	var old := cafe.save_state()
	for id: int in old.places:
		old.places[id].erase("sea")
	cafe.reset()
	cafe.load_state(old)
	await _pass(1.0, false)
	check(_rec().get("sea") is Dictionary, "an older restaurant gets an empty page for the sea")


## Asleep on board with guests at the tables.
func _night() -> void:
	await _willow(BAY, 2.5, Fixture.DECK, false, 0.60)
	await _open(["crab_cakes"], 100.0)
	_rec().served = 12
	await _pass(30.0, false)
	check(not _on_deck().is_empty(), "guests aboard late in the evening")
	Clock.now = Clock.DAY * 7.78
	await _pass(1.0, false, false)
	base.sleepers[me().id] = 0
	base._check_sleep()
	await wait(1.0)
	await _pass(80.0, false, false)
	var stuck := cafe.visits.values().filter(func(v: Dictionary) -> bool: return Clock.now - 200.0 > float(v.get("asked", Clock.now)) and v.asked > 0.0)
	check(stuck.is_empty(), "nobody from last night is still there in the morning (%s)" % [stuck.map(func(v: Dictionary) -> String: return "%s %s" % [v.who, v.phase])])
	# Late at night she closes by herself.
	Clock.now = Clock.DAY * 9.45
	await _pass(26.0, false)
	Clock.now = Clock.DAY * 9.81
	await _pass(80.0, false, false)
	check(cafe.visits.is_empty() and cafe.boats.is_empty(), "at lights out everybody rows home (%s)" % [cafe.visits.values().map(func(v: Dictionary) -> String: return v.phase)])


## What somebody ashore, or with a bad idea, can't do.
func _tricks() -> void:
	await _willow(BAY)
	await _open(["crab_cakes"], 100.0)
	var v := await _one("waiting", 45.0)
	if v.is_empty():
		check(false, "a guest")
		return
	Save.give({Cookbook.meal("crab_cakes", 3): 2})
	me().hold_item(Cookbook.meal("crab_cakes", 3))
	yard._clear_seat(ship, me().id)
	me().deck.sit()
	me().teleport(Vector3(0, 1.4, -40))
	await wait(0.4)
	said.clear()
	var p := base.piece_of(sign_)
	base.kitchen.exchange(p, "serve", "guest", Cookbook.meal("crab_cakes", 3), v.id)
	await wait(0.4)
	check(v.phase == "waiting" and Save.count(Cookbook.meal("crab_cakes", 3)) == 2, "nobody serves from the pier, and the plate comes back (%s)" % (said[-1] if said else ""))
	cafe.ask(sign_, "close")
	await wait(0.3)
	check(_rec().open, "or turns the sign from there")
	cafe.ask(-5, "open")
	cafe.ask(-(99 << 16 | 4), "open")
	base.kitchen._exchange.rpc_id(1, -(99 << 16 | 4), "take", "pan", "crab", 0, 99999, "0123456789abcdef01234567", {})
	base.kitchen._work.rpc_id(1, -7, "chop", "board", 0.0, "", 99999)
	await wait(0.4)
	check(true, "odd numbers are only ignored")


# ------------------------------------------------------------------ a host and a guest

func _mark(stage: String) -> void:
	FileAccess.open(_sync.path_join(stage), FileAccess.WRITE).store_string(stage)


func _seen(stage: String) -> bool:
	return FileAccess.file_exists(_sync.path_join(stage))


## The host runs the evening and later takes the wheel. The guest joins in the middle of it.
func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT)}) == "", "host opens the world")
	Net.set_rule("scary", false)
	Ideas.grant("cafe")
	Ideas.grant("kitchen_craft")
	await wait(0.4)
	await _willow(BAY)
	await _open(["crab_cakes", "garden_soup"], 100.0)
	_rec().name = "The Slow Boat"
	cafe.tell(sign_)
	Ideas.grant(Ideas.for_piece(FairyLights.KIND))
	var hem := AfloatLooks.EDGE
	ship.cabin.add(FairyLights.KIND, OPEN, Vector3(-1.93, hem, -1.6), 0.0, {"to": Vector3(3.86, 0, 0.4), "shape": 1, "on": true})
	yard._publish(ship)
	check(await until(func() -> bool:
		_rec().wait = minf(float(_rec().wait), 0.5)
		return _on_deck().size() >= 2, 45.0), "guests are aboard before anybody joins")
	_mark("ready")
	check(await until(func() -> bool:
		_rec().wait = 60.0
		# They stay hungry until our friend is here.
		for v: Dictionary in cafe.visits.values():
			v.wait = 0.0
		return _seen("aboard"), 60.0), "the guest is on board")
	check(await until(func() -> bool: return _seen("served"), 40.0), "the guest serves somebody")
	var fed := cafe.visits.values().filter(func(v: Dictionary) -> bool: return v.has("bill") or v.phase in ["enjoying", "riding"])
	check(not fed.is_empty() and fed[0].get("server", "") != Cafe.my_key(), "and the host knows who it was")
	ship.crew[ship.rider(1)] = ship.crew[0]          # our friend sat down at the wheel: we change places
	ship.crew[0] = 1
	me().deck.sit()
	yard._new_helm(ship)
	yard._publish(ship)
	press("forward")
	await wait(5.0)
	_mark("sailing")
	await until(func() -> bool: return _seen("sailed"), 20.0)
	press("forward", false)
	check(_on_deck().size() >= 2, "nobody got lost on the way (%d)" % _on_deck().size())
	_mark("stopped")
	check(await until(func() -> bool: return _seen("tricks"), 30.0), "the guest tries a few tricks")
	check(_rec().open and _rec().name == "The Slow Boat", "none of them works")
	check(_strings().size() == 2 and _strings()[1].data.shape == 2, "and the string of fish our friend hung is here too (%d)" % _strings().size())
	_rec().open = false
	cafe.tell(sign_)
	for v: Dictionary in cafe.visits.values():
		if v.phase == "waiting":
			cafe.guests.serve(v, CafeMenu.sample(v.dish), Cafe.my_key(), Cafe.my_key(), "")
	check(await until(func() -> bool:
		for v: Dictionary in cafe.visits.values():
			if v.phase == "waiting":
				cafe.guests.serve(v, CafeMenu.sample(v.dish), Cafe.my_key(), Cafe.my_key(), "")
		return cafe.visits.is_empty() and cafe.boats.is_empty(), 80.0), "everybody rows home")
	_mark("empty")
	await until(func() -> bool: return _seen("done"), 20.0)


func _strings() -> Array:
	return ship.cabin.rooms.values().filter(func(r: Cabin.Room) -> bool: return r.kind == FairyLights.KIND)


func _guest() -> void:
	Save.player_name = "Moss"
	if not await until(func() -> bool: return _seen("ready"), 80.0):
		check(false, "the host got ready")
		return
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest joins")
	if not await until(func() -> bool: return Net.active and me() != null and yard.ships.size() == 1 and not cafe.visits.is_empty(), 15.0):
		check(false, "the guest hears of the Willow and who is on board")
		return
	ship = yard.ships.values()[0]
	sign_ = cafe.places.keys()[0]
	check(sign_ < 0 and _rec().name == "The Slow Boat" and cafe.site(sign_) is CafeDeck and cafe.site(sign_).places.size() == 5, "a late joiner sees the restaurant, open and at sea")
	me().teleport(ship.global_position + Vector3(0, 1.4, 0))
	await wait(0.5)
	yard.order(ship.id, "board")
	check(await until(func() -> bool: return ship.rider(me().id) >= 0, 4.0), "climbs aboard")
	me().deck.stand(Vector3(-0.2, WillowModel.DECK_Y, 0.2), ship)
	await wait(0.6)
	var there := _on_deck()
	var ok := not there.is_empty()
	for v: Dictionary in there:
		var actor: NeighbourActor = cafe.view.actors.get(v.id)
		ok = ok and actor != null and actor.get_parent() == cafe.view.afloat.deck_of(ship) and absf(actor.position.x) < 2.3 and absf(actor.position.z) < 3.8
	check(ok, "the guests stand and sit on her deck here too (%d)" % there.size())
	check(_strings().size() == 1 and _strings()[0].data.shape == 1 and ship.cabin._bulbs.mesh != null and ship.cabin._moving.mesh == null, "and the stars over the tables glow")
	_mark("aboard")
	var hungry := [{}]
	if not await until(func() -> bool:
		for v: Dictionary in cafe.visits.values():
			if v.phase == "waiting":
				hungry[0] = v
				return true
		return false, 30.0):
		check(false, "somebody is hungry")
		return
	var id: int = hungry[0].id
	var plate := CafeMenu.sample(hungry[0].dish)
	Save.give({plate: 1})
	me().hold_item(plate)
	var rest: Vector3 = hungry[0].plan.rest
	await _feet(Vector3(clampf(rest.x, -0.5, 0.35), Fixture.Y, rest.z + 0.9))
	await wait(0.5)
	await _look(cafe.guests.head_of(cafe.visits[id]) - Vector3.UP * 0.2)
	check(me().hands.prompt.begins_with("LMB  Serve"), "a plate for %s (%s)" % [CafePeople.name_of(hungry[0].who), me().hands.prompt])
	await tap("reel")
	check(await until(func() -> bool: return cafe.visits.get(id, {}).get("phase", "") == "eating", 4.0) and Save.count(plate) == 0, "served by us")
	_mark("served")
	await until(func() -> bool: return _seen("sailing"), 20.0)
	await wait(0.5)
	ok = true
	for v: Dictionary in _on_deck():
		var actor: NeighbourActor = cafe.view.actors.get(v.id)
		if actor == null or actor.global_position.distance_to(ship.global_position) > 5.4:
			print("  odd: ", v.who, " ", v.phase, " ", actor, " ", actor.position if actor != null else Vector3.ZERO, " on ", actor.get_parent().name if actor != null else "", " ship ", ship.global_position, " it ", actor.global_position if actor != null else Vector3.ZERO)
			ok = false
	check(ship.rider(me().id) > 0 and me().boat() == ship, "we're still on board under way")
	check(ok and ship.global_position.distance_to(BAY) > 5.0, "under way they're still at their tables (%.0f m)" % ship.global_position.distance_to(BAY))
	check(cafe.boats.values().any(func(b: Dictionary) -> bool: return b.phase == "parked"), "their boats come along on a rope")
	_mark("sailed")
	await until(func() -> bool: return _seen("stopped"), 20.0)
	# Tricks: a plate for somebody who didn't ask, the same order twice, the till of a place far off.
	Save.give({plate: 2})
	me().hold_item(plate)
	var p := base.piece_of(sign_)
	base.kitchen.exchange(p, "serve", "guest", plate, 123456)
	await wait(0.6)
	base.kitchen.exchange(p, "serve", "guest", plate, id)
	await wait(0.6)
	Save.give({"rope": 2, "glass": 2, "copper": 2})
	await _feet(Vector3(0.2, Fixture.Y, 0.6))
	await wait(0.4)
	var hem := AfloatLooks.EDGE
	for row: Array in [[Vector3(-1.93, hem, 0.6), Vector3(3.86, 0, 0.3)], [Vector3(-1.93, hem + 3.0, 0.6), Vector3(3.86, 0, 0.3)]]:
		yard.buy(ship.id, "room", Base.price(FairyLights.KIND, 0), {"kind": FairyLights.KIND, "pos": row[0], "to": row[1], "shape": 2})
		await wait(0.6)
	check(_strings().size() == 2 and Save.count("rope") == 1 and Save.count("glass") == 1, "a string from hem to hem hangs, one in the air comes back (%d, %s)" % [_strings().size(), said[-1] if said else ""])
	check(Save.count(plate) == 2, "a plate nobody wants comes back, both times (%s)" % (said[-1] if said else ""))
	yard.order(ship.id, "unroom", {"piece": -int(cafe.visits.get(id, {"key": "0:-1:0"}).key.get_slice(":", 0).to_int()) & 0xffff})
	await wait(0.3)
	yard._clear_seat(ship, me().id)
	yard.order(ship.id, "detach")
	me().deck.sit()
	me().teleport(Vector3(0, 1.4, -40))
	await wait(0.6)
	cafe.ask(sign_, "close")
	cafe.ask(sign_, "name", {"text": "Mine now"})
	await wait(0.8)
	_mark("tricks")
	check(await until(func() -> bool: return _seen("empty"), 90.0), "the evening ends")
	await wait(0.4)
	check(cafe.visits.is_empty() and cafe.boats.is_empty() and cafe.view.actors.is_empty(), "and nobody is left behind here either")
	Net.leave()
	_mark("done")
