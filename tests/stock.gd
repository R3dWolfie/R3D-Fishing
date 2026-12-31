extends "res://tests/cafe.gd"
## tools/test.sh stock: how the restaurant gets its food. A neighbour with a rod, the market boat in
## the morning, the wanted board, and how the three know about each other. Alone it goes through every
## part, then a host and a guest share a board and a boat. --part=name runs one part.

const STOCK_PORT := 24931

var stock: CafeStock
var side: Array[String] = []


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
	stock = cafe.stock
	base = world.base
	base.said.connect(func(words: String) -> void: said.append(words))
	cafe.told.connect(func(words: String) -> void: said.append(words))
	stock.side.connect(func(words: String) -> void: side.append(words))
	Settings.now.pause = 0
	Save.player_name = "Hazel"
	world.lurker.set_physics_process(false)
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	match _role:
		"host":
			await _stock_host()
		"guest":
			await _stock_guest()
		_:
			Net.play_solo()
			for part: String in ["things", "words", "spots", "fisher", "trouble", "two", "pool", "keeps", "board", "party", "circle", "till", "market", "market_day", "beach", "market_trade", "together", "store", "day", "helped"]:
				if _part == part or _part.is_empty() and not part in ["day", "helped"]:
					print("-- ", part)
					await call("_s_" + part)
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


# ------------------------------------------------------------------ helpers

func _open(menu: Array, part := 0.12, help := true) -> void:
	await _hut(part, 7.0, help)
	stock.market.day = Clock.day()             # the market comes when a test asks for it
	side.clear()
	said.clear()
	await _chalk(menu)
	var rec := _rec()
	rec.open = true
	rec.owner = Cafe.my_key()
	rec.owner_name = "Hazel"
	rec.wait = 99999.0
	cafe.tell(at.sign)
	me().teleport(Vector3(7.6, 1.35, -43.6))
	await wait(0.3)


func _fill(items: Dictionary) -> void:
	_piece("icebox").data.items = items
	base._tell(_piece("icebox"))


func _in_box(item: String) -> int:
	return int(_piece("icebox").data.get("items", {}).get(item, 0))


## Give somebody a rod the way a test needs it, without the walk over.
func _angler(n: int, who: String, rod := StockData.ROD) -> int:
	var home := _move_in(n, who)
	_rec().staff[home] = {"who": who, "job": StockData.JOB, "tool": rod, "xp": {}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}
	return home


func _crew(home: int) -> Dictionary:
	return cafe.staff.crew.get(home, {})


func _wanted() -> Base.Piece:
	return base.pieces.get(at.get("wanted", 0))


## The board, on the porch next to the menu.
func _put_board() -> void:
	at.wanted = await _place(StockData.BOARD, Vector3(7.6, 1.3, -36.9), 0.0)
	await wait(0.4)


func _place(kind: String, pos: Vector3, yaw := 0.0) -> int:
	Ideas.grant("cafe_help")
	var p := await _put(kind, pos, yaw)
	return p.id if p != null else 0


func _at_note(i: int) -> void:
	await _look_at(_wanted(), StockLooks.NOTES[i], 1.6)


# ------------------------------------------------------------------ the things themselves

## A chest out on the pier that the restaurant takes from.
func _s_store() -> void:
	await _open(["crab_cakes", "garden_soup"])
	var cook := _move_in(0, "fig")
	_rec().staff[cook] = {"who": "fig", "job": "cook", "tool": Cookbook.PREP_PAN, "xp": {}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}
	var box := await _place("chest", Vector3(-0.9, 1.3, -30.0), PI / 2)
	var p: Base.Piece = base.pieces[box]
	var room := stock.room
	check(room.place_near(p) == at.sign and not room.by_kitchen(p), "too far for a cook to reach in: %.0f m" % StockNeeds.kitchen(cafe.site(at.sign)).distance_to(p.pos))
	p.data.items = {"crab": 30, "egg": 30, "wood": 50, "stone": 20, "chopped_carrot": 9}
	base._tell(p)
	await wait(12.0)
	check(int(p.data.items.crab) == 30, "nobody takes from a chest that doesn't say so")
	world.hired.ask(box, "kitchen", {"on": true})
	check(p.data.get("kitchen", false) and HiredData.words(p).contains("The restaurant takes from here"), "now it does")
	var sum := func(item: String) -> int: return _in_box(item) + int(base.pieces[box].data.items.get(item, 0))
	var carried := false
	var even := true
	var t := 0.0
	while t < 120.0 and (_in_box("crab") < 4 or _in_box("egg") < 4 or _in_box("wood") < 5):
		await wait(0.25)
		t += 0.25
		carried = carried or _crew(cook).get("step", "") == "room_back" and not _crew(cook).carry.is_empty()
		even = even and sum.call("crab") == 30
	print("NOTE  after %.0f s: icebox %s, chest %s" % [t, _piece("icebox").data.items, base.pieces[box].data.items])
	check(_in_box("crab") >= 4 and _in_box("egg") >= 4 and _in_box("wood") >= 5, "the cook brings what the menu needs, and wood for the fire")
	check(carried and even, "seen in their paws, and never lost on the way")
	check(_in_box("stone") == 0 and _in_box("crab") < 12, "nothing the kitchen has no use for, and not all of it")
	# Somebody empties it while they're on the way.
	_piece("icebox").data.items = {"wood": 20}
	await until(func() -> bool: return _crew(cook).get("step", "") == "room_to", 40.0)
	base.pieces[box].data.items = {}
	await until(func() -> bool: return _crew(cook).get("step", "") == "", 60.0)
	check(_in_box("crab") == 0, "nothing comes from an empty chest")
	base._remove(box)
	await wait(1.0)
	check(_crew(cook).get("step", "") == "", "and nobody misses the chest when it's gone")


func _s_things() -> void:
	for kind: String in StockData.PIECES:
		check(Pieces.sample(kind).get_aabb().size.length() > 0.5 and not String(Pieces.LIST[kind].about).is_empty(), "%s has a shape and says what it's for" % Pieces.LIST[kind].name)
	for id: String in StockData.ITEMS:
		check(Items.mesh_of(id).get_aabb().size.length() > 0.3 and Items.LIST[id].about.length() > 12, "%s has a shape" % Items.name_of(id))
	var ways: Array = Items.recipes_at("workbench").map(func(r: Dictionary) -> String: return r.gives)
	check(StockData.RODS.all(func(id: String) -> bool: return id in ways), "both rods are made at the workbench")
	check(StockData.RODS.all(func(id: String) -> bool: return id in CafeData.IDEAS.cafe_help.recipes) and StockData.BOARD in CafeData.IDEAS.cafe_help.pieces, "with the idea of helping paws, no new one to buy")
	Ideas.bought.clear()
	Ideas.grant("cafe")
	check(not base.why_not(StockData.BOARD, Vector3i.ZERO, 0, Vector3(6, 1.3, -40)).is_empty(), "somebody new sees none of it")
	Ideas.grant("cafe_help")
	# Carrying things between the boat, the board, the shop and the stand never earns a coin.
	var fair := true
	var unsold := true
	for id: String in Cookbook.FOODS.keys() + FishDB.LIST.map(func(f: Dictionary) -> String: return "catch:" + str(f.id)):
		if not StockMarket.sells(id):
			continue
		var item := StockMarket.item_of(id)
		if StockData.market_price(id) <= StockData.pay(id) or StockData.market_price(id) <= FarmStand.price_of(item) and FarmStand.sellable(item):
			print("  odd: ", id, " ", StockData.market_price(id), " ", StockData.pay(id), " ", FarmStand.price_of(item))
			fair = false
		if id.begins_with("catch:") and (FarmStand.sellable(item) or item.begins_with("fish:")):
			unsold = false
	check(fair, "the market boat is dearer than the board, the shop and the farm stand pay")
	check(unsold, "and its fish come cleaned, so the shop won't take them")
	var gain := []
	for key: String in CafeMenu.all():
		var cost := 0
		var whole := true
		for need: String in CafeMenu.needs(key):
			whole = whole and StockMarket.sells(Honey.plain(need))
			cost += StockData.market_price(Honey.plain(need)) if whole else 0
		if whole and CafeMenu.vessel(key) != "oven":
			gain.append([CafeMenu.price(key, 1) - cost, key])
	gain.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	print("  dishes from market goods only: ", gain.size(), ", the least earns $", gain[0][0], " (", gain[0][1], "), the best $", gain[-1][0], " (", gain[-1][1], ")")
	check(gain.size() > 12 and gain[0][0] > 0, "a dish made only from market goods still earns a little")
	# And one where friends brought everything: the cook keeps something, moonjaw or not.
	var poor: Array = []
	for key: String in CafeMenu.all():
		var paid := 0
		for need: String in CafeMenu.needs(key):
			paid += StockData.pay(Honey.plain(need)) if StockNeeds.countable(need) else 0
		if CafeMenu.vessel(key) != "oven" and CafeMenu.price(key, 1) <= paid:
			poor.append([key, CafeMenu.price(key, 1), paid])
	check(poor.is_empty(), "a dish always brings in more than the board paid for what's in it %s" % str(poor))


func _s_words() -> void:
	for row: Array in [["mussel", 3, "3 mussels"], ["crab", 2, "2 crabs"], ["lemon", 1, "a lemon"], ["egg", 1, "a duck egg"], ["apple", 1, "an apple"], ["honey", 4, "some wildflower honey"],
			["catch:butterbelly", 3, "3 butterbellies"], ["catch:grumpfish", 2, "2 grumpfish"], ["catch:sprat", 2, "2 puddle sprats"], ["tomato", 5, "5 tomatoes"], ["mussel", 1, "mussels"]]:
		check(StockData.count_words(row[0], row[1]) == row[2], "%s" % StockData.count_words(row[0], row[1]))
	var long: Array = []
	var lines: Array = [StockData.YES, StockData.YES_LONG, StockData.TALENT, StockData.NO_SPOT, StockData.NO_POOL, StockData.NO_BOX, StockData.FULL_BOX, StockData.GONE_SPOT, StockData.CAUGHT_FIRST, StockData.WANTED_ONE] + StockData.CAUGHT + StockData.DELIVERED
	for list: Array in StockData.CHATTER:
		lines.append_array(list)
	for line: String in StockBasil.lines():
		lines.append(line % "puddle sprat" if line.contains("%s") else line)
	for line: String in lines:
		for look: Dictionary in [CafePeople.look("oskar"), CafePeople.look("juno"), StockBasil.look()]:
			if Talk.phrase(line, look).skimmed:
				long.append(line)
				break
	check(long.is_empty(), "nothing they say is too long to hear %s" % str(long))
	check(StockBasil.lines().size() <= 9, "Basil gets by on %d lines" % StockBasil.lines().size())
	check(not Wardrobe.COLORS.any(func(c: Color) -> bool: return Vector3(c.r - StockBasil.SCARF.r, c.g - StockBasil.SCARF.g, c.b - StockBasil.SCARF.b).length() < 0.25), "and a scarf in a colour nobody can buy")
	await _open(["crab_cakes", "salt_sprat"])
	var s := cafe.site(at.sign)
	var likes := StockNeeds.likes(_rec().menu)
	check(likes.get("crab", 0) == 4 and likes.get("egg", 0) == 4 and likes.get("catch:sprat", 0) == 3 and likes.get("sea_salt", 0) == 3, "a kitchen likes three of everything, four for the special (%s)" % str(likes))
	check(StockNeeds.line(_rec().menu, s) == "Short of crab, duck egg and more", "the sign: %s" % StockNeeds.line(_rec().menu, s))
	_fill({"crab": 4, "egg": 4, "chopped_sprat": 1})
	await wait(0.2)
	check(StockNeeds.line(_rec().menu, s) == "Short of sea salt", "%s" % StockNeeds.line(_rec().menu, s))
	_fill({"crab": 4, "chopped_egg": 4, "chopped_sprat": 1, "sea_salt": 2})
	check(StockNeeds.line(_rec().menu, s) == "Enough for today", "%s" % StockNeeds.line(_rec().menu, s))
	_rec().served = 3
	cafe.tell(at.sign)
	_empty_paws()
	await _look_at(_piece("sign"), CafeLooks.SIGN_FACE)
	check(me().hands.prompt.begins_with("Open. The next shell brings"), "with enough of everything it says what comes next (%s)" % me().hands.prompt.replace("\n", " / "))
	base._remove(at.icebox)
	await wait(0.3)
	check(StockNeeds.line(_rec().menu, cafe.site(at.sign)).is_empty(), "no chest, no line")


# ------------------------------------------------------------------ somebody with a rod

func _s_spots() -> void:
	await _open(["salt_sprat"])
	var s := cafe.site(at.sign)
	var list := stock.fisher.spots.look(s)
	check(list.size() >= 6 and list[0].kind == "pier", "%d places to sit, the end of the pier first" % list.size())
	var good := true
	for spot: Dictionary in list:
		var wet := world.terrain.height(spot.float.x, spot.float.z)
		if wet > -StockSpots.SHALLOW or not world.neighbours.walk.clear_at(spot.at) or absf(base._surface_under(spot.at + Vector3.UP * 0.1) - spot.at.y) > 0.3 or not stock.fisher.spots.stands(spot):
			print("  odd: ", spot)
			good = false
	check(good, "all of them on firm ground with deep water in front")
	for spot: Dictionary in list.slice(0, 6):
		print("  ", spot.kind, " ", spot.at, " float ", spot.float, " ", snappedf(spot.deep, 0.1), " m, score ", snappedf(spot.score, 0.1))
	var here: Vector3 = Vector3(3.0, 1.3, -44.0)
	var first := stock.fisher.spots.pick(s, s.layout, here, [])
	check(first.get("kind", "") == "pier", "and they can walk there")
	var second := stock.fisher.spots.pick(s, s.layout, here, [first])
	check(second.get("kind", "") == "pier" and second.at.distance_to(first.at) > StockSpots.APART and second.at.distance_to(first.at) < StockSpots.FRIEND and StockSpots._flat(second.float, first.float) >= StockSpots.FLOATS, "a second one sits down beside the first, %.1f m away" % second.at.distance_to(first.at))
	me().teleport(first.at + Vector3.UP * 0.05)
	await wait(0.1)
	var other := stock.fisher.spots.pick(s, s.layout, here, [])
	check(other.at.distance_to(first.at) > 0.9, "where you stand is taken")
	# A narrow walkway: on its planks, not beside them.
	var jetty := Fixture.new()
	at = jetty.hut(false)
	for x in range(1, 5):
		jetty.put("walkway", Vector3i(-x, 0, -18))
	base.load_state(jetty.rows)
	await wait(0.4)
	var on: Array = stock.fisher.spots.look(cafe.site(at.sign)).filter(func(r: Dictionary) -> bool: return base.kind_in(Base.key(NeighbourRoom.cell_at(r.at), 0)) == "walkway")
	check(on.size() >= 4 and on.all(func(r: Dictionary) -> bool: return not DeckSkin.beside_planks(base.piece_in(Base.key(NeighbourRoom.cell_at(r.at), 0)), r.at)), "%d places along a narrow jetty, all on its planks" % on.size())
	# A fishing corner of your own: they like the chair behind the holder best.
	var f := Fixture.new()
	at = f.hut(true)
	at.holder = f.prop("rod_holder", Vector3(13.2, 1.3, -36.0), PI / 2)
	at.seat = f.prop("cove_chair", Vector3(12.1, 1.3, -35.9), -PI / 2)
	base.load_state(f.rows)
	await wait(0.4)
	s = cafe.site(at.sign)
	list = stock.fisher.spots.look(s)
	check(list[0].kind == "chair" and int(list[0].seat) == at.seat, "a rod holder says where you'd like them: on the chair behind it (%s, %.1f m deep)" % [list[0].kind, list[0].deep])
	var pick := stock.fisher.spots.pick(s, s.layout, here, [])
	check(pick.get("kind", "") == "chair", "and there they go")
	var home := _angler(0, "nell")
	_rec().menu = [{"dish": "salt_sprat", "name": "", "price": 1}]
	_rec().open = true
	_rec().wait = 99999.0
	me().teleport(Vector3(7.6, 1.35, -43.6))
	check(await until(func() -> bool: return _crew(home).get("step", "") == "fish", 80.0), "Nell sits down")
	await wait(1.0)
	var actor: NeighbourActor = world.neighbours.actors[home]
	check(actor.critter.sitting and actor.position.distance_to(pick.rest) < 0.12, "in the chair, %.2f m off" % actor.position.distance_to(pick.rest))
	check((-actor.global_basis.z).dot(((pick.float - actor.position) as Vector3).slide(Vector3.UP).normalized()) > 0.95, "looking at the float")


func _hired(who: String) -> int:
	return cafe.staff.crew.keys().filter(func(h: int) -> bool: return cafe.staff.crew[h].who == who).front()


## From handing over the rod to fish in the icebox.
func _s_fisher() -> void:
	await _open(["salt_sprat", "honey_butterbelly"], 0.08)
	var home := _move_in(0, "tansy")
	await wait(0.5)
	await _hold(StockData.ROD)
	await _face_actor(home)
	check(me().hands.prompt.contains("Ask Tansy to fish here"), "a rod for Tansy (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(0.4)
	var row: Dictionary = _rec().staff.get(home, {})
	check(row.get("job", "") == "fish" and row.tool == StockData.ROD and Save.count(StockData.ROD) == 0, "Tansy fishes for you now")
	me().teleport(Vector3(7.6, 1.35, -43.6))
	check(await until(func() -> bool: return _crew(home).get("step", "") == "to_spot", 12.0), "and sets off")
	var c := _crew(home)
	var actor: NeighbourActor = world.neighbours.actors[home]
	await wait(0.6)
	check(actor.critter.look.wear.top[0] == "raincoat", "in a yellow coat")
	var bad := [""]
	check(await until(func() -> bool:
		var where: Vector3 = NeighbourPose.read(world.neighbours.homes[home].plan).at
		if absf(where.y - base._surface_under(where + Vector3.UP * 0.1)) > 0.3:
			bad[0] = "in the air at %v" % where
		return c.step == "fish", 60.0), "sits down by the water")
	check(String(bad[0]).is_empty(), "having walked all the way %s" % bad[0])
	if c.get("step", "") != "fish":
		return
	var line: Dictionary = c.line
	check(actor.critter.sitting and actor.position.distance_to(c.spot.at) < 0.3 and world.terrain.height(line.float.x, line.float.z) < -1.0, "with a float in %.0f m of water" % -world.terrain.height(line.float.x, line.float.z))
	await wait(0.4)
	var g: Dictionary = stock.view._gear.get(home, {})
	check(not g.is_empty() and g.rod.visible and g.float.visible and g.bucket.visible and not actor._gear.rod.visible, "a real rod, a line, a float and a bucket")
	var wait_for: float = float(line.bite) - float(line.cast)
	check(wait_for > 24.0 and wait_for < 130.0, "a bite takes a while, %.0f s" % wait_for)
	# Somebody says hello: they stay where they are.
	cafe.staff.pause(home, me().global_position)
	await wait(0.4)
	check(c.step == "fish" and NeighbourPose.read(world.neighbours.homes[home].plan).job == NeighbourPose.FISH, "talking to them doesn't pull them up")
	me().teleport(c.spot.at + Vector3(1.4, 0.05, 1.2))
	await _face_actor(home)
	check(me().hands.prompt.contains("Fishes here") and not me().hands.prompt.contains("bucket"), "a look says what they do (%s)" % me().hands.prompt.replace("\n", " / "))
	me().teleport(Vector3(7.6, 1.35, -43.6))
	var seen := {}
	var kinds := {}
	check(await until(func() -> bool:
		seen[c.step] = true
		seen["act " + str(c.act)] = true
		if StockView.dozing(c.get("line", {})) > 0.9:
			seen["nap"] = true
		seen[StockView.moment(c.get("line", {}))] = true
		if c.get("line", {}).has("fish"):
			kinds[int(c.line.fish)] = true
		return seen.has("pour") and c.step == "", 620.0), "the bucket goes to the icebox")
	check(seen.has("nap") and seen.has("cast") and seen.has("pull") and seen.has("proud"), "casts, nods off, pulls, looks proud (%s)" % ", ".join(PackedStringArray(seen.keys())))
	var got := 0
	for item: String in _piece("icebox").data.items:
		got += _in_box(item)
		check(Items.LIST[item].get("ingredient", "").begins_with("catch:") and not FarmStand.sellable(item), "%d %s on ice" % [_in_box(item), Items.name_of(item).to_lower()])
	check(got >= 2 and got <= StockData.BUCKET[StockData.ROD], "%d fish. They don't wait for a full bucket when the kitchen is out" % got)
	var wish := ShopDay.wanted(world)
	check(kinds.keys().all(func(i: int) -> bool: return i >= 0 and i != wish and FishDB.get_species(i).value.y <= StockData.DEAREST[StockData.ROD] and not FishDB.get_species(i).glow), "nothing rare, not the shop's wish: %s" % ", ".join(PackedStringArray(kinds.keys().map(func(i: int) -> String: return FishDB.get_species(i).name))))
	check(int(row.xp.get("fish", 0)) == got and Save.bag.is_empty(), "Tansy got better at it, and nothing landed in your tackle box")
	var s := cafe.site(at.sign)
	check(stock.fisher.missed(["butterbelly"], s) and not stock.fisher.missed(["sprat"], s) and not stock.fisher.missed(["lampion"], s), "with sprats in the house, more sprats can wait for a full bucket")
	# A better rod: the first one comes back.
	await _hold(StockData.LONG_ROD)
	await _face_actor(home)
	check(me().hands.prompt.contains("Ask Tansy to fish here"), "a longer rod (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(0.4)
	check(_rec().staff[home].tool == StockData.LONG_ROD and Save.count(StockData.ROD) == 1 and Save.count(StockData.LONG_ROD) == 0, "is swapped for the little one")
	check(int(_rec().staff[home].xp.get("fish", 0)) == got, "without forgetting anything")
	s = cafe.site(at.sign)
	var deep := stock.fisher.chances({"float": Vector3.ZERO, "deep": 24.0, "kind": "pier"}, s, StockData.LONG_ROD)
	var near := stock.fisher.chances({"float": Vector3.ZERO, "deep": 24.0, "kind": "pier"}, s, StockData.ROD)
	var shallow := stock.fisher.chances({"float": Vector3.ZERO, "deep": 2.5, "kind": "beach"}, s, StockData.LONG_ROD)
	print("  little rod: ", near.keys().map(func(i: int) -> String: return FishDB.get_species(i).id), " long rod: ", deep.keys().map(func(i: int) -> String: return FishDB.get_species(i).id), " in the shallows: ", shallow.keys().map(func(i: int) -> String: return FishDB.get_species(i).id))
	check(deep.size() > near.size() and deep.has(2) and not near.has(2) and not shallow.has(2), "a long line reaches grumpfish, where it's deep enough")
	# Night: wages, and home.
	var till := {Cafe.my_key(): 50}
	_rec().share = till.duplicate()
	_rec().served = 3
	Clock.now = (floorf(Clock.now / Clock.DAY) + 0.79) * Clock.DAY
	check(await until(func() -> bool: return cafe.staff.crew.is_empty(), 60.0), "home before the lights go out")
	await wait(0.6)
	check(int(_rec().today.wages) == CafeStaff.wage(_rec().staff[home]) and Cafe.in_till(_rec()) == 50 - int(_rec().today.wages), "paid from the till like the others, $%d" % _rec().today.wages)
	cafe.staff.let_go(1, home)
	await wait(0.3)
	check(Save.count(StockData.LONG_ROD) == 1 and not _rec().staff.has(home), "let go, the rod comes back")
	Save.pack.clear()


## What they say when something is missing, and that nothing gets lost.
func _s_trouble() -> void:
	await _open(["salt_sprat"], 0.1)
	base._remove(at.icebox)
	await wait(0.3)
	var home := _angler(0, "pike")
	check(CafeStaff.level(_rec().staff[home]) == 1, "Pike was born with a rod")
	_rec().staff[home]["bucket"] = ["sprat", "sprat", "butterbelly", "sprat"]
	check(await until(func() -> bool: return _crew(home).get("trouble", "") == "box", 20.0), "a full bucket and no icebox: Pike says so")
	_rec().served = 1
	cafe.tell(at.sign)
	_empty_paws()
	await _look_at(_piece("sign"), CafeLooks.SIGN_FACE)
	check(me().hands.prompt.contains("Pike needs an icebox"), "and so does the sign (%s)" % me().hands.prompt.replace("\n", " / "))
	await until(func() -> bool: return cafe.staff._there(_crew(home)) and world.neighbours.actors[home].position.distance_to(_piece("sign").pos) < 3.5, 40.0)
	await _face_actor(home)
	check(me().hands.prompt.contains("Wants an icebox"), "and a look at Pike (%s)" % me().hands.prompt.replace("\n", " / "))
	me().teleport(Vector3(7.6, 1.35, -43.6))
	var full := {}
	for i in Base.CHEST_SLOTS:
		full[Items.LIST.keys()[i]] = Items.STACK
	at.icebox = await _place("cafe_icebox", Vector3(8.6, 1.3, -48.8), 0.0)
	_fill(full)
	check(await until(func() -> bool: return _crew(home).get("trouble", "") == "full", 20.0), "a full icebox is something else")
	_fill({})
	check(await until(func() -> bool: return _in_box("chopped_sprat") == 3 and _in_box("chopped_butterbelly") == 1, 60.0), "with room in it, the fish go in")
	check(_crew(home).get("trouble", "") == "" and _rec().staff[home].bucket.is_empty(), "and all is well")
	# A chest where cleaned fish are at home will do.
	base._remove(at.icebox)
	at.icebox = 0
	var chest := await _place("chest", Vector3(8.6, 1.3, -48.8), 0.0)
	await wait(0.2)
	var s := cafe.site(at.sign)
	check(StockNeeds.fish_box(s) == null, "an ordinary chest isn't a place for fish")
	base.pieces[chest].data["wants"] = "chopped_sprat"
	check(StockNeeds.fish_box(s) != null and StockNeeds.fish_box(s).id == chest, "one with their picture on it is")
	# The place goes while they sit there.
	check(await until(func() -> bool: return _crew(home).get("step", "") == "fish", 80.0), "back at the water")
	var c := _crew(home)
	var was: Vector3 = c.spot.at
	c.spot = c.spot.duplicate()
	c.spot.at = was + Vector3(0, 0, -6)            # as if the planks were gone
	check(await until(func() -> bool: return c.step == "" or c.step == "to_spot", 5.0), "the planks go, and they get up")
	check(await until(func() -> bool: return c.step == "fish" and absf(c.spot.at.y - 1.3) < 0.1, 60.0), "and find another place")
	# Closed with fish in the bucket: nothing is lost.
	_rec().staff[home].bucket = ["sprat", "twain"]
	cafe.staff.off_duty(at.sign)
	_rec().open = false
	await wait(0.4)
	check(cafe.staff.crew.is_empty() and _rec().staff[home].bucket.size() == 2, "closed early, the bucket keeps")
	base.pieces[chest].data.erase("wants")
	cafe.staff.let_go(1, home)
	check(int(_rec().returns.get("chopped_sprat", 0)) == 1 and int(_rec().returns.get("chopped_twain", 0)) == 1, "let go with nowhere to put them, two fish wait by the till")
	# No water anywhere near.
	await _open(["salt_sprat"], 0.1)
	home = _angler(0, "dew")
	stock.fisher.spots._known[at.sign] = {"layout": cafe.site(at.sign).layout, "list": []}
	check(await until(func() -> bool: return _crew(home).get("trouble", "") == "spot", 12.0), "no place by the water, and they say so")
	Save.pack.clear()


func _s_two() -> void:
	await _open(["salt_sprat"], 0.1)
	var a := _angler(0, "reed")
	var b := _angler(1, "kip", StockData.LONG_ROD)
	check(await until(func() -> bool: return _crew(a).get("step", "") == "fish" and _crew(b).get("step", "") == "fish", 90.0), "two at once")
	if _crew(a).get("step", "") != "fish" or _crew(b).get("step", "") != "fish":
		return
	var gap: float = _crew(a).spot.at.distance_to(_crew(b).spot.at)
	check(gap > StockSpots.APART and gap < StockSpots.FRIEND, "beside each other, %.1f m apart, each with a float" % gap)
	stock.fisher._talk = 0.0
	await wait(0.5)
	check(not stock.fisher._reply.is_empty(), "and one of them says something")
	# The clock goes on without them, as when you sleep.
	var had: float = _crew(a).line.cast
	Clock.now += 400.0
	await wait(0.6)
	check(_crew(a).get("line", {}).get("cast", had) != had, "a jump of the clock is one bite, not forty")
	check(_rec().staff[a].get("bucket", []).size() == 1, "one fish in the bucket")


## In a restaurant under the sea they sit at the pool in the floor.
func _s_pool() -> void:
	cafe.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * 8.1
	var f := Fixture.new()
	at = f.reef()
	base.load_state(f.rows)
	base.kitchen.send_to(1)
	me().teleport(Vector3(18.0, Pieces.level_y(-3) + 0.1, -60.0))
	await wait(0.5)
	await _chalk(["salt_sprat"])
	var s := cafe.site(at.sign)
	var list := stock.fisher.spots.look(s)
	check(s.under and not list.is_empty() and list[0].kind == "pool", "under the sea it's the pool in the floor (%d places)" % list.size())
	if list.is_empty():
		return
	var spot: Dictionary = list[0]
	check(base.pool_at(spot.float) != null and world.neighbours.walk.clear_at(spot.at), "a float in it, and dry feet nearly")
	var near := stock.fisher.chances(spot, s, StockData.ROD)
	print("  in the pool, ", snappedf(-float(spot.float.y), 0.1), " m down and ", snappedf(spot.deep, 0.1), " m of water under it: ", near.keys().map(func(i: int) -> String: return FishDB.get_species(i).id))
	check(not near.is_empty(), "something lives down there")
	var nb := world.neighbours
	var here := Vector3(20.0, Pieces.level_y(-3), -59.0)
	nb.homes[7001] = {"who": "brine", "mat": 0, "at": here, "plan": NeighbourPose.still(here, NeighbourPose.WAIT), "phase": "seat", "day": Clock.day(), "watered": [], "lights": [], "leaving": false, "parcel": "", "landing": here, "layout": nb._layout, "welcome": ""}
	nb.publish(7001)
	_rec().staff[7001] = {"who": "brine", "job": StockData.JOB, "tool": StockData.ROD, "xp": {}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}
	_rec().open = true
	_rec().wait = 99999.0
	check(await until(func() -> bool: return _crew(7001).get("step", "") == "fish", 60.0), "Brine walks over and sits down at it")
	await wait(1.0)
	var c := _crew(7001)
	check(c.get("line", {}).get("pool", false) and base.pool_at(c.line.float) != null, "with the line in the pool")
	_rec().staff[7001].bucket = ["sprat", "sprat", "sprat", "sprat"]
	c.line.bite = Clock.now
	c.line.up = Clock.now
	c.line.done = Clock.now
	c.line.fish = -1
	check(await until(func() -> bool: return int(_piece("icebox").data.items.get("chopped_sprat", 0)) == 4, 40.0), "and the bucket goes to the icebox down there")
	base._remove(base.piece_in(Base.key(Vector3i(5, -3, -21), 0)).id)
	await wait(0.3)
	check(not stock.fisher.spots.look(cafe.site(at.sign)).any(func(r: Dictionary) -> bool: return r.kind == "pool"), "no pool, no fishing through the glass")
	check(await until(func() -> bool: return _crew(7001).get("trouble", "") == "pool", 40.0), "and Brine says what's missing")


## Saved in the middle of it all.
func _s_keeps() -> void:
	await _open(["salt_sprat", "crab_cakes"], 0.1)
	await _put_board()
	var home := _angler(0, "sol", StockData.LONG_ROD)
	_rec().staff[home]["bucket"] = ["sprat", "butterbelly"]
	_rec().staff[home].xp = {"fish": 9}
	check(await until(func() -> bool: return _crew(home).get("step", "") == "fish", 80.0), "Sol is fishing")
	check(await until(func() -> bool: return not _rec().wanted.is_empty(), 6.0), "and the board has notes")
	_rec()["owed"] = {"somebody": 12}
	_rec().debt = {"crab": 2}
	stock.market.set_out(at.sign, stock.market._berth(cafe.site(at.sign)))
	stock.market.boat.goods[0].n = 1
	var goods := str(stock.market.boat.goods)
	Save.touch()
	world.save_world()
	cafe.reset()
	base.reset()
	world.neighbours.reset()
	world.load_world()
	await wait(0.6)
	var rec := _rec()
	check(rec.staff.has(home) and rec.staff[home].tool == StockData.LONG_ROD and rec.staff[home].bucket == ["sprat", "butterbelly"] and CafeStaff.level(rec.staff[home]) == 1, "the rod, the practice and the bucket come back")
	check(not rec.wanted.is_empty() and rec.owed == {"somebody": 12} and rec.debt.get("crab", 0) == 2, "so do the notes, and what the till owes")
	check(stock.boat.get("phase", "") == "moored" and str(stock.market.boat.goods) == goods, "and the market boat lies there with what was left")
	check(await until(func() -> bool: return _crew(home).get("step", "") == "fish", 80.0), "Sol goes back to the water")
	# A world from before all this.
	var old := cafe.save_state()
	old.erase("stock")
	for id: int in old.places:
		for key: String in ["wanted", "wanted_off", "owed", "debt"]:
			old.places[id].erase(key)
	cafe.reset()
	cafe.load_state(old)
	await wait(0.6)
	check(_rec().has("wanted") and stock.boat.is_empty() and stock.market.boat.is_empty(), "a world from before opens as it was")


# ------------------------------------------------------------------ the wanted board

func _s_board() -> void:
	await _open(["crab_cakes", "salt_sprat"], 0.3)
	_fill({"crab": 1, "egg": 9, "sea_salt": 3, "chopped_sprat": 3})
	await _put_board()
	var p := _wanted()
	check(p != null, "up on the porch")
	if p == null:
		return
	check(await until(func() -> bool: return not _rec().wanted.is_empty(), 6.0) and _rec().wanted.size() == 1 and _rec().wanted[0].id == "crab" and _rec().wanted[0].n == 3, "it asks for what's short by itself: %s" % str(_rec().wanted))
	check(side.has("The kitchen needs 3 crabs") or side.is_empty(), "whoever is near sees it there")
	_empty_paws()
	await _at_note(0)
	check(me().hands.prompt == "The kitchen needs 3 crabs, $%d each from the till" % StockData.pay("crab"), "a note says what and how much (%s)" % me().hands.prompt.replace("\n", " / "))
	_rec().share = {"someone": 100}
	cafe.tell(at.sign)
	Save.give({"crab": 2})
	await _at_note(0)
	check(me().hands.prompt == "E  Bring a crab  $%d, 3 still needed" % StockData.pay("crab"), "with one in the pack: %s" % me().hands.prompt.replace("\n", " / "))
	var money := Save.money
	await tap("interact")
	await wait(0.4)
	check(Save.count("crab") == 1 and _in_box("crab") == 2 and _rec().wanted[0].n == 2, "one goes in the icebox")
	check(Save.money == money + StockData.pay("crab") and Cafe.in_till(_rec()) == 100 - StockData.pay("crab"), "and is paid from the till, $%d" % (Save.money - money))
	# Held down, everything goes.
	Save.give({"crab": 3})
	await _at_note(0)
	press("interact")
	await until(func() -> bool: return _rec().wanted.is_empty(), 6.0)
	await wait(0.3)
	press("interact", false)
	check(_rec().wanted.is_empty() and _in_box("crab") == 4 and Save.count("crab") == 2, "hold E for all of it, and it stops when the kitchen has enough")
	check(Save.money == money + 3 * StockData.pay("crab"), "$%d for three" % (Save.money - money))
	await _look_at(p, Vector3(0, 1.08, 0.08), 1.6)
	check(me().hands.prompt == "The kitchen has all it needs", "%s" % me().hands.prompt)
	# Fish straight from the tackle box.
	_fill({"crab": 9, "egg": 9, "sea_salt": 3})
	await until(func() -> bool: return not _rec().wanted.is_empty(), 6.0)
	check(_rec().wanted[0].id == "catch:sprat", "out of fish, it asks for sprats")
	Save.bag.clear()
	Save._bag_fish(1, 1.0, true)
	Save._bag_fish(0, 0.3, true)
	Save._bag_fish(0, 0.2, true)
	money = Save.money
	await _at_note(0)
	check(me().hands.prompt.begins_with("E  Bring a puddle sprat"), "straight from the tackle box (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.4)
	check(Save.bag.size() == 2 and Save.bag.any(func(b: Dictionary) -> bool: return int(b.species) == 1) and _in_box("chopped_sprat") == 1, "the smallest of that kind, cleaned and on ice")
	check(Save.money - money == StockData.pay("catch:sprat") and Save.money - money > FishDB.value_of(0, 0.3), "for more than the shop, $%d" % (Save.money - money))
	# Your own note.
	await _hold("pumpkin", 2)
	await _at_note(1)
	check(me().hands.keys.contains("LMB  Pin up pumpkin"), "a thing in the paws can be pinned (%s)" % me().hands.keys)
	await tap("reel")
	await wait(0.4)
	var mine := StockBoard.note(_rec(), "pumpkin")
	check(mine.get("n", 0) == StockData.PIN_FIRST and mine.get("name", "") == "Hazel" and Save.count("pumpkin") == 2, "three pumpkins, says Hazel")
	await _at_note(0)
	check(me().hands.keys.contains("Ask for one more") and me().hands.prompt.begins_with("E  Put a pumpkin in the icebox"), "your own note pays nobody (%s / %s)" % [me().hands.prompt.replace("\n", " / "), me().hands.keys])
	await tap("reel")
	await wait(0.4)
	check(StockBoard.note(_rec(), "pumpkin").n == StockData.PIN_FIRST + 1, "one more")
	money = Save.money
	var till := Cafe.in_till(_rec())
	await _at_note(0)
	await tap("interact")
	await wait(0.4)
	check(Save.money == money and Cafe.in_till(_rec()) == till and _in_box("pumpkin") == 1, "it goes in the icebox, and the coins stay where they are")
	_empty_paws()
	await _at_note(0)
	check(me().hands.keys.contains("X  Take the note off"), "X takes it off (%s)" % me().hands.keys)
	await tap("take_down")
	await wait(0.4)
	check(StockBoard.note(_rec(), "pumpkin").is_empty() and base.pieces.has(p.id), "the note, not the board")
	await _at_note(0)
	await tap("take_down")
	await wait(3.0)
	check(StockBoard.note(_rec(), "catch:sprat").is_empty(), "one the kitchen wrote stays off for today")
	# Things that don't belong, and tricks.
	for bad: Array in [["pin", {"item": "stone"}], ["pin", {"item": "meal_crab_cakes_3"}], ["pin", {"item": 7}], ["unpin", {"item": "nothing"}]]:
		await _ask(at.sign, bad[0], bad[1])
	check(_rec().wanted.is_empty(), "no stones, no dinners")
	await _hold("stone")
	base.kitchen.exchange(p, "serve", "wanted", "stone", 0)
	await wait(0.3)
	check(Save.count("stone") >= 1, "a stone comes straight back")
	Save.give({"chopped_sprat": 1})
	_rec().wanted = [{"id": "catch:sprat", "n": 3, "by": "", "name": ""}]
	base.kitchen.exchange(p, "serve", "wanted", "chopped_sprat", 0)
	await wait(0.3)
	check(Save.count("chopped_sprat") == 1, "so does a fish that's been cleaned already")
	me().teleport(Vector3(0, 1.35, -58))
	Save.give({"crab": 1})
	_rec().wanted = [{"id": "crab", "n": 3, "by": "someone", "name": "Moss"}]
	await wait(0.2)
	var crabs := Save.count("crab")
	base.kitchen.exchange(p, "serve", "wanted", "crab", 0)
	await wait(0.3)
	check(Save.count("crab") == crabs, "nobody hands things over from the end of the pier")
	# Away from home, one line, not a stream of them.
	side.clear()
	stock.board._told.clear()
	stock.board._news.clear()
	_rec().wanted = []
	_rec().wanted_off = {}
	_fill({"egg": 9, "sea_salt": 3})
	await wait(5.0)
	check(side.size() == 1 and side[0] == "The kitchen needs 4 crabs and 3 puddle sprats", "away at the pier you read one line: %s" % str(side))
	_fill({"crab": 9, "chopped_sprat": 9})
	await wait(5.0)
	check(side.size() == 1, "and no second one right after")
	Save.pack.clear()
	Save.bag.clear()


## Nothing is paid twice, whichever way it's carried.
## Somebody has booked an evening: what the party needs goes up before the kitchen's own notes.
func _s_party() -> void:
	await _open(["garden_soup", "salt_sprat"], 0.3)
	_fill({})
	await _put_board()
	var rec: Dictionary = cafe.places[at.sign]
	rec.served = 5
	check(await until(func() -> bool: return rec.get("wanted", []).size() == StockData.NOTES, 6.0), "the kitchen's own notes fill the board (%s)" % [rec.get("wanted", [])])
	check(StockBoard.note(rec, "crab").is_empty(), "and no crab among them")
	cafe.party.now = {"who": "gus", "tale": "gus", "kind": "birthday", "title": "Aunt Ottilie's birthday", "place": at.sign, "size": 8, "mains": ["crab_cakes", "garden_soup"], "day": Clock.day() + 2, "stage": "booked", "by": {}, "moved": false}
	cafe.party._tell()
	check(await until(func() -> bool: return not StockBoard.note(rec, "crab").is_empty(), 6.0), "a booked party writes its crab on it (%s)" % [rec.wanted])
	check(rec.wanted.size() <= StockData.NOTES, "four notes at most")
	_fill({"crab": 20})
	check(await until(func() -> bool: return StockBoard.note(rec, "crab").is_empty(), 6.0), "enough crab, and the note comes down")
	_fill({})
	cafe.party.now = {}
	cafe.party._tell()
	await wait(3.0)
	check(StockBoard.note(rec, "crab").is_empty(), "no party, no crab")


func _s_circle() -> void:
	await _open(["tide_skewers", "salt_sprat"], 0.3)
	_fill({"shrimp": 9, "tomato": 4, "sea_salt": 9, "chopped_sprat": 9})
	await _put_board()
	await wait(2.5)
	check(_rec().wanted.is_empty(), "nothing wanted")
	_rec().share = {"someone": 500}
	# Take three out of the icebox: a note goes up. Bring them back.
	var box := _piece("icebox")
	me().teleport(box.pos + Vector3(0, 0.05, 1.5))
	await wait(0.3)
	base.ask(box.id, "get", {"items": {"tomato": 4}})
	await until(func() -> bool: return Save.count("tomato") == 4, 3.0)
	check(Save.count("tomato") == 4 and _in_box("tomato") == 0, "four tomatoes out of the icebox")
	await until(func() -> bool: return not _rec().wanted.is_empty(), 6.0)
	check(StockBoard.note(_rec(), "tomato").get("n", 0) == 4, "the board misses them")
	var money := Save.money
	await _at_note(0)
	check(me().hands.prompt.begins_with("E  Put a tomato back in the kitchen"), "it knows where they came from (%s)" % me().hands.prompt.replace("\n", " / "))
	for i in 4:
		await _at_note(0)
		await tap("interact")
		await wait(0.4)
	check(_in_box("tomato") == 4 and Save.money == money and Cafe.in_till(_rec()) == 500, "back in the icebox, and not a coin moved")
	check(_rec().debt.is_empty(), "all square")
	# Round and round, with one of your own among them.
	Save.give({"tomato": 1})
	for turn in 3:
		me().teleport(box.pos + Vector3(0, 0.05, 1.5))
		await wait(0.2)
		base.ask(box.id, "get", {"items": {"tomato": _in_box("tomato")}})
		await wait(0.6)
		await until(func() -> bool: return not _rec().wanted.is_empty(), 6.0)
		while not StockBoard.note(_rec(), "tomato").is_empty() and Save.count("tomato") > 0:
			await _at_note(0)
			await tap("interact")
			await wait(0.4)
	var made := Save.money - money
	check(made <= StockData.pay("tomato"), "three times round with five tomatoes pays for the one that was yours at most, $%d" % made)
	# Cooked is cooked: what a cook used can be brought again, and is paid.
	_fill({"shrimp": 9, "tomato": 4, "sea_salt": 9, "chopped_sprat": 9})
	_rec().debt = {}
	stock.board._had.clear()
	await wait(2.5)
	check(base._pull({"tomato": 4}, _piece("stove").pos), "the cook takes four")
	await wait(2.5)
	check(int(_rec().debt.get("tomato", 0)) == 0 and StockBoard.note(_rec(), "tomato").get("n", 0) == 4, "that's used up, not borrowed")
	Save.pack.erase("tomato")
	Save.give({"tomato": 1})
	money = Save.money
	await _at_note(0)
	check(me().hands.prompt.begins_with("E  Bring a tomato  $"), "and somebody who brings one is paid (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.4)
	check(Save.money == money + StockData.pay("tomato"), "$%d" % (Save.money - money))
	# A player takes some out and cooks them.
	_fill({"shrimp": 9, "tomato": 4, "sea_salt": 9, "chopped_sprat": 9})
	_rec().debt = {}
	stock.board._had.clear()
	await wait(2.5)
	me().teleport(box.pos + Vector3(0, 0.05, 1.5))
	await wait(0.2)
	base.ask(box.id, "get", {"items": {"tomato": 1}})
	await wait(2.6)
	check(int(_rec().debt.get("tomato", 0)) == 1, "one tomato out")
	me().hold_item("tomato")
	await _look_at(_piece("stove"), KitchenRules.lane_at("stove", "pan"), 1.5)
	await tap("reel")
	await wait(0.4)
	check(_rec().debt.is_empty(), "into the pan, and nobody has to bring it back (%s)" % str(_rec().debt))
	Save.pack.clear()


## The till never holds more or less than it should.
func _s_till() -> void:
	await _open(["crab_cakes"], 0.3)
	_fill({"egg": 9})
	await _put_board()
	await until(func() -> bool: return not _rec().wanted.is_empty(), 6.0)
	var mine := Cafe.my_key()
	var pay := StockData.pay("crab")
	# From the owner's part first, the others' next, your own last.
	_rec().owner = "owner"
	_rec().share = {"owner": pay - 2, "other": 50, mine: 30}
	Save.give({"crab": 9})
	var money := Save.money
	var had: int = int(cafe.earned.get(mine, 0))
	await _at_note(0)
	await tap("interact")
	await wait(0.4)
	check(_rec().share == {"other": 48, mine: 30} and Save.money == money + pay, "the owner's part first: %s" % str(_rec().share))
	check(int(cafe.earned[mine]) == had + pay and int(Save.cafe_paid[world.isles.world_id]) == int(cafe.earned[mine]), "both books say the same")
	# Nothing in it: written down, and paid with the next guest.
	_rec().share = {}
	money = Save.money
	await _at_note(0)
	await tap("interact")
	await wait(0.4)
	check(Save.money == money and _rec().owed.get(mine, 0) == pay and said.any(func(l: String) -> bool: return l.contains("till is empty")), "an empty till says so and writes it down (%s)" % said.back())
	_rec().share = {"other": pay - 3}
	await wait(0.5)
	check(Save.money == money + pay - 3 and _rec().owed.get(mine, 0) == 3 and Cafe.in_till(_rec()) == 0, "it pays what it can")
	_rec().share = {"other": 40}
	await wait(0.5)
	check(Save.money == money + pay and _rec().owed.is_empty() and Cafe.in_till(_rec()) == 37, "and the rest later, once")
	# Alone it's your own money, and it comes to the same.
	_rec().owner = mine
	_rec().share = {mine: 60}
	money = Save.money
	await _at_note(0)
	await tap("interact")
	await wait(0.4)
	check(Save.money == money + pay and Cafe.in_till(_rec()) == 60 - pay, "alone it's all yours anyway")
	# Without a pass the coins go straight through, and what's owed comes off first.
	base._remove(at.pass_)
	await wait(0.4)
	_rec().owed = {"friend": 10}
	_rec().share = {mine: 25}
	money = Save.money
	await wait(0.6)
	check(Save.money == money + 15 and int(cafe.earned.get("friend", 0)) == 10, "without a pass too: $15 for you, $10 for the friend who brought crabs")
	Save.pack.clear()


# ------------------------------------------------------------------ the market boat

func _s_market() -> void:
	await _open(["crab_cakes", "lemon_sprat", "moon_chowder"], 0.05)
	_fill({"egg": 9})
	var rec := _rec()
	check(not stock.market.comes_to(rec), "no market boat at a new place")
	rec.served = StockData.AFTER
	check(stock.market.comes_to(rec), "after %d guests there is" % StockData.AFTER)
	stock.market.day = 0
	me().teleport(Vector3(3.0, 1.35, -44.0))
	check(await until(func() -> bool: return stock.boat.get("phase", "") == "in", 5.0), "at dawn it rows over")
	var b := stock.boat
	if b.is_empty():
		return
	check(b.kind == "pier" and world.terrain.height(b.dock.x, b.dock.z) < -0.5, "to the pier, where guests tie up (%v)" % b.dock)
	check(cafe.guests._berth_free(b.dock) == false, "nobody else takes that berth")
	check(await until(func() -> bool: return stock.boat.get("phase", "") == "moored", 40.0), "ties up")
	await wait(0.3)
	check(side.any(func(l: String) -> bool: return l.contains("market boat is in")), "and rings: %s" % str(side))
	b = stock.boat
	var ids: Array = b.goods.map(func(g: Dictionary) -> String: return g.id)
	print("  for sale: ", ids)
	check(b.goods.size() == StockData.GOODS and ids.has("crab") and ids.has("lemon") and ids.has("catch:sprat") and ids[-1] == StockData.SPICE, "what the menu lacks, and a jar of spice")
	check(range(6).all(func(_i: int) -> bool: return stock.market.goods(at.sign).any(func(g: Dictionary) -> bool: return g.id == "lemon")), "and always lemons")
	check(not ids.has("catch:moonjaw"), "but no moonjaw. That one is yours to catch")
	var at_pier: bool = StockLooks.good_at(b, 0).distance_to(Vector3(signf(b.dock.x) * 1.4, 2.9, b.dock.z)) < StockData.MARKET_REACH
	check(at_pier, "all of it within reach of the planks")
	# Buy one, then more.
	Save.money = 200
	var n: int = ids.find("lemon")
	await _at_good(n)
	check(me().hands.prompt.begins_with("E  Buy a lemon  $%d" % StockData.market_price("lemon")), "name and price (%s / %s)" % [me().hands.prompt.replace("\n", " / "), me().hands.keys])
	check(me().hands.prompt.contains("short of this") and me().hands.keys.begins_with("%d left" % b.goods[n].n), "how many are left, and that your kitchen wants it")
	var left: int = b.goods[n].n
	await tap("interact")
	await wait(0.4)
	check(Save.count("lemon") == 1 and Save.money == 200 - StockData.market_price("lemon") and stock.boat.goods[n].n == left - 1, "one lemon, $%d" % (200 - Save.money))
	await _at_good(n)
	press("interact")
	await until(func() -> bool: return stock.boat.goods[n].n == 0, 8.0)
	await wait(0.4)
	press("interact", false)
	check(Save.count("lemon") == left and Save.money == 200 - left * StockData.market_price("lemon"), "hold E for the rest: %d lemons for $%d" % [Save.count("lemon"), 200 - Save.money])
	await _at_good(n)
	check(me().hands.prompt.contains("sold out"), "%s" % me().hands.prompt)
	n = ids.find("catch:sprat")
	await _at_good(n)
	check(me().hands.prompt.contains("a puddle sprat, cleaned"), "fish come cleaned (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.4)
	check(Save.count("chopped_sprat") == 1 and Save.bag.is_empty(), "for the pan, not for the shop")
	Save.money = 2
	await _at_good(ids.find("crab"))
	check(me().hands.prompt.contains("You have $2"), "without the coins it says so (%s)" % me().hands.prompt)
	var crabs: int = stock.boat.goods[ids.find("crab")].n
	await tap("interact")
	await wait(0.3)
	check(Save.count("crab") == 0 and Save.money == 2 and stock.boat.goods[ids.find("crab")].n == crabs, "and nothing happens")
	# Say hello.
	await _at_seller()
	check(me().hands.prompt == "E  Say hello to Basil", "%s" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(stock.view._speech._line != null, "Basil says something back")
	# Eating from the crates.
	var sum := func() -> int: return stock.market.boat.goods.reduce(func(a: int, g: Dictionary) -> int: return a + int(g.n), 0)
	var before: int = sum.call()
	stock.market.boat.goods[0].n = 4
	before = sum.call()
	stock.market._munch()
	await wait(0.3)
	check(sum.call() == before - 1 or not stock.boat.has("munch"), "and eats one of the goods now and then")
	# From afar, twice, or when the boat's gone.
	me().teleport(Vector3(7.6, 1.35, -43.6))
	Save.money = 200
	await wait(0.2)
	base.kitchen.exchange(_piece("sign"), "take", "market", "crab", ids.find("crab"))
	await wait(0.3)
	check(Save.count("crab") == 0 and Save.money == 200, "nobody shops from the kitchen")
	Clock.now = (floorf(Clock.now / Clock.DAY) + StockData.NOON + 0.002) * Clock.DAY
	check(await until(func() -> bool: return stock.boat.get("phase", "") == "out", 5.0), "at noon it rows home")
	base.kitchen.exchange(_piece("sign"), "take", "market", "crab", ids.find("crab"))
	await wait(0.3)
	check(Save.count("crab") == 0 and Save.money == 200, "with the goods")
	check(await until(func() -> bool: return stock.boat.is_empty() and stock.view._boat == null, 40.0), "until it's out of sight")
	Save.pack.clear()


func _at_good(n: int) -> void:
	var b := stock.boat
	var to := StockLooks.good_at(b, n)
	var side_ := signf(b.dock.x)
	me().teleport(Vector3(side_ * 1.25, 1.35, to.z + 0.05))
	for i in 8:
		face(StockLooks.good_at(b, n))
		await get_tree().physics_frame


func _at_seller() -> void:
	var b := stock.boat
	me().teleport(Vector3(signf(b.dock.x) * 1.1, 1.35, StockLooks.seller_at(b).z + 0.9))
	for i in 8:
		face(StockLooks.seller_at(b) + Vector3.UP * 0.25)
		await get_tree().physics_frame


## Which mornings, and what gets in the way.
func _s_market_day() -> void:
	await _open(["crab_cakes"], 0.05)
	var rec := _rec()
	rec.served = 50
	var came := 0
	for day in range(3, 33):
		if (day * 7 + 3) % StockData.DAY_OFF != 0:
			came += 1
	check(came >= 22 and came < 30, "most mornings, %d of 30" % came)
	rec.open = false
	stock.market.day = 0
	await wait(2.5)
	check(stock.boat.is_empty(), "a closed place gets no market boat")
	rec.open = true
	Clock.now = Clock.DAY * 9.5
	await wait(2.5)
	check(stock.boat.is_empty(), "and nobody comes in the afternoon")
	Clock.now = Clock.DAY * 10.05
	check(await until(func() -> bool: return stock.boat.get("phase", "") == "in", 5.0), "the next morning there is one")
	check(await until(func() -> bool: return stock.boat.get("phase", "") == "moored", 40.0), "and ties up")
	# A guest comes at the same time.
	rec.wait = 0.0
	var v := await _one("rowing", 8.0)
	check(v.is_empty() or v.way.dock.distance_to(stock.boat.dock) > 3.0, "a guest ties up somewhere else")
	# The sign is taken down.
	base._remove(at.sign)
	check(await until(func() -> bool: return stock.boat.get("phase", "out") == "out", 5.0), "no restaurant, and it rows home without a fuss")


## A table on an island's sand has no pier: the boat ties up in the shallows, near enough to reach.
func _s_beach() -> void:
	Clock.now = Clock.DAY * 8.1
	var found := false
	for site: IsleSite in world.isles.sites.values():
		if not _camp(site.home + Vector3(6, 0, 5)):
			continue
		await wait(0.5)
		var s := cafe.site(at.sign)
		var way := stock.market._berth(s)
		if way.is_empty():
			print("  no berth at ", site.home)
			continue
		found = true
		stock.market.set_out(at.sign, way)
		var boat := stock.market.boat
		boat.plan = stock.market._row(boat.dock, boat.dock)
		var near := 0.0
		for i in StockData.GOODS:
			var to := StockLooks.good_at(boat, i)
			var best := INF
			for turn in 24:
				for far: float in [1.4, 2.0, 2.6, 3.4]:
					var stand: Vector3 = boat.dock + Vector3(far, 0, 0).rotated(Vector3.UP, turn * TAU / 24.0)
					stand.y = world.terrain.height(stand.x, stand.z)
					if stand.y > -0.9:
						best = minf(best, (stand + Vector3.UP * Player.EYE).distance_to(to))
			near = maxf(near, best)
		check(near < StockData.MARKET_REACH - 0.3, "%s: everything on the boat can be reached from where you can stand, %.1f m" % [way.kind, near])
		stock.market.reset()
		stock._boat({})
		var spots := stock.fisher.spots.look(s)
		check(not spots.is_empty(), "and somebody could fish from here (%s)" % ", ".join(PackedStringArray(spots.slice(0, 3).map(func(r: Dictionary) -> String: return r.kind))))
	check(found, "the market boat finds an island")


## The spice, on a plate.
func _s_market_trade() -> void:
	await _open(["crab_cakes"], 0.3)
	var p := _piece("pass_")
	CafePass.put(p, Cookbook.meal("crab_cakes", 2), 0, Cafe.my_key(), "Hazel")
	base._tell(p)
	await _hold(StockData.SPICE, 2)
	await _look_at(p, CafePass.SPOTS[0], 1.5)
	check(me().hands.prompt.contains("Dress it with sunset spice"), "a pinch over a plate (%s)" % me().hands.prompt)
	await tap("reel")
	await wait(0.4)
	check(CafePass.hot(p)[0].trim == StockData.SPICE and Save.count(StockData.SPICE) == 1, "and it's on")
	var v := {"who": "juno", "dish": "crab_cakes", "plate": Cookbook.meal("crab_cakes", 2), "trim": "", "hello": false, "greeted": false, "mood": 0, "place": at.sign}
	_rec().served = 5
	var plain := cafe.guests._hearts(v, null)
	v.trim = "lemon"
	var lemon := cafe.guests._hearts(v, null)
	v.trim = StockData.SPICE
	var spiced := cafe.guests._hearts(v, null)
	check(spiced > lemon and spiced > plain, "hearts: %d plain, %d with lemon, %d with spice" % [plain, lemon, spiced])
	var root := Node3D.new()
	add_child(root)
	cafe.view._garnish(root, StockData.SPICE)
	check(root.get_child_count() == 1, "you can see it on the food")
	root.queue_free()
	Save.pack.clear()


# ------------------------------------------------------------------ all of it together

func _s_together() -> void:
	await _open(["honey_butterbelly", "lemon_sprat"], 0.05)
	_rec().served = 20
	_fill({"honey": 6, "lemon": 6, "chopped_sprat": 6})
	await _put_board()
	await until(func() -> bool: return not _rec().wanted.is_empty(), 6.0)
	var s := cafe.site(at.sign)
	check(_rec().wanted.map(func(r: Dictionary) -> String: return r.id) == ["catch:butterbelly"], "the board asks for butterbelly")
	stock._asked.clear()
	var spot := {"float": Vector3.ZERO, "deep": 9.0, "kind": "pier"}
	var asked := stock.fisher.chances(spot, s, StockData.ROD)
	_rec().wanted = []
	_fill({"honey": 6, "lemon": 6, "chopped_sprat": 6, "chopped_butterbelly": 6})
	stock._asked.clear()
	var usual := stock.fisher.chances(spot, s, StockData.ROD)
	if ShopDay.wanted(world) != 1:
		check(asked.get(1, 0.0) > 4.0 * usual.get(1, 1.0), "whoever fishes looks at it first")
	_fill({"honey": 6, "chopped_sprat": 6})
	var goods := stock.market.goods(at.sign).map(func(g: Dictionary) -> String: return g.id)
	check(goods.has("catch:butterbelly") and goods.has("lemon"), "the market boat brings some of it: %s" % str(goods))
	check(StockNeeds.line(_rec().menu, s) == "Short of butterbelly and lemon" or StockNeeds.line(_rec().menu, s) == "Short of lemon and butterbelly", "and the sign says: %s" % StockNeeds.line(_rec().menu, s))
	var n := FishDB.ids().find("butterbelly")
	_rec().wanted = [{"id": "catch:butterbelly", "n": 3, "by": "", "name": ""}]
	check(stock.on_a_note(n) and not stock.on_a_note(0), "the fish log marks it too")
	var began := Time.get_ticks_usec()
	for i in 200:
		stock.board._left = 0.0
		stock.board.tick(0.25)
	print("  a look at the board takes %.0f us, every two seconds" % ((Time.get_ticks_usec() - began) / 200.0))
	began = Time.get_ticks_usec()
	for i in 10:
		stock.fisher.spots.look(s)
	print("  looking for places to fish takes %.1f ms, once after building" % ((Time.get_ticks_usec() - began) / 10000.0))


## Not a test: what one fisher brings in a day, for the docs. --part=day
func _s_day() -> void:
	for plan: Array in [["little rod, new", StockData.ROD, 0], ["little rod, a natural", StockData.ROD, 90], ["long rod, a natural", StockData.LONG_ROD, 90]]:
		await _open(["salt_sprat", "honey_butterbelly", "grump_hash"], 0.03)
		var home := _angler(0, "tansy", plan[1])
		_rec().staff[home].xp = {"fish": plan[2]}
		_rec().share = {Cafe.my_key(): 100}
		await until(func() -> bool: return Clock.part() > 0.84, 900.0)
		var worth := 0
		var n := 0
		for item: String in _piece("icebox").data.items:
			n += _in_box(item)
			worth += _in_box(item) * CafeMenu.value_of(Items.LIST[item].ingredient)
		print("  DAY %s: %d fish, worth $%d in a dish, $0 at the shop, wage $%d. %s" % [plan[0], n, worth, CafeStaff.wage(_rec().staff[home]), str(_piece("icebox").data.items)])


## Nor this: a place run by a cook, somebody who serves and a fisher while you're away. --part=helped
func _s_helped() -> void:
	for with_rod: bool in [false, true]:
		await _hut(0.05, 8.0)
		stock.market.day = 9999
		var rec := _rec()
		rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "salt_sprat", "name": "", "price": 1}, {"dish": "honey_butterbelly", "name": "", "price": 1}]
		rec.hearts = 50.0
		rec.owner = Cafe.my_key()
		var crew := {_move_in(0, "fig"): ["cook", Cookbook.PREP_PAN], _move_in(1, "brisk"): ["serve", CafeData.TRAY]}
		for home: int in crew:
			rec.staff[home] = {"who": world.neighbours.homes[home].who, "job": crew[home][0], "tool": crew[home][1], "xp": {crew[home][0]: 30}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}
		_piece("icebox").data.items = {"crab": 20, "egg": 20, "sea_salt": 20, "honey": 20, "wood": 60}
		if not with_rod:
			_piece("icebox").data.items.merge({"chopped_sprat": 20, "chopped_butterbelly": 20})
		else:
			var third := _third_home("pike")
			rec.staff[third] = {"who": "pike", "job": StockData.JOB, "tool": StockData.ROD, "xp": {"fish": 30}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}
		rec.open = true
		rec.wait = 1.0
		me().teleport(world.isles.sites.values()[0].home + Vector3(3, 1.0, 3))
		await until(func() -> bool: return Clock.now > Clock.DAY * 8.83, 900.0)
		var t: Dictionary = rec.last if not rec.last.is_empty() else rec.today
		print("  HELPED %s: %d guests, $%d in, $%d tips, $%d wages, $%d of food, $%d in the till" % ["with a fisher and no fish in the house" if with_rod else "with fish in the icebox", t.guests, t["in"], t.tips, t.wages, t.food, Cafe.in_till(rec)])


## A third neighbour, in a room at the end of the row.
func _third_home(who: String) -> int:
	at.homes.append(at.homes[1])
	var nb := world.neighbours
	var id := 900001
	var spot: Vector3 = base.pieces[at.homes[1].mat].pos + Vector3(1.2, 0, 0)
	nb.homes[id] = {"who": who, "mat": 0, "at": spot, "plan": NeighbourPose.still(spot, NeighbourPose.WAIT), "phase": "seat", "day": Clock.day(), "watered": [], "lights": [], "leaving": false, "parcel": "", "landing": spot, "layout": nb._layout, "welcome": ""}
	nb.publish(id)
	return id


# ------------------------------------------------------------------ with a friend

## Hazel's kitchen is short of crab. Moss brings some, shops on the boat and hires somebody.
func _stock_host() -> void:
	Net.profile_folder = _sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(STOCK_PORT)
	var error := Net.host({"port": port, "keep_packs": "server"})
	check(error.is_empty(), "opened a world")
	if not error.is_empty():
		_signal("failed")
		return
	await _open(["crab_cakes", "lemon_sprat"], 0.06)
	var rec := _rec()
	rec.name = "Two Paws"
	rec.served = 20
	rec.share = {Cafe.my_key(): 100}
	_fill({"egg": 9, "lemon": 9, "chopped_sprat": 9})
	await _put_board()
	var home := _angler(0, "reed")
	var spare := _move_in(1, "kip")
	stock.market.set_out(at.sign, stock.market._berth(cafe.site(at.sign)))
	check(await until(func() -> bool: return stock.boat.phase == "moored", 60.0), "the market boat is in")
	check(await until(func() -> bool: return _crew(home).get("step", "") == "fish" and not rec.wanted.is_empty(), 90.0), "Reed is fishing, and there's a note")
	stock.market.boat.goods[0] = {"id": "tomato", "item": "tomato", "n": 1, "price": 8}
	stock.market.boat.goods[1] = {"id": "carrot", "item": "carrot", "n": 4, "price": 7}
	stock.market.boat["munched"] = Clock.now + 9999.0
	stock.market._publish()
	cafe.tell(at.sign)
	await wait(0.4)
	_signal("ids", JSON.stringify({"sign": at.sign, "wanted": at.wanted, "icebox": at.icebox, "pass_": at.pass_, "home": home, "spare": spare}))
	_signal("port", str(port))
	check(await until(func() -> bool: return world.players.size() == 2, 40.0), "a friend joined")
	check(await _await_signal("brought", 60.0), "Moss brought something")
	check(_in_box("crab") == 2 and StockBoard.note(rec, "crab").get("n", 0) == 2, "two crabs in the icebox, two to go")
	var moss: String = cafe.earned.keys().filter(func(k: String) -> bool: return k != Cafe.my_key()).front() if cafe.earned.size() > 0 else ""
	check(int(cafe.earned.get(moss, 0)) == 2 * StockData.pay("crab") and Cafe.in_till(rec) == 100 - 2 * StockData.pay("crab"), "$%d out of my part of the till for Moss, and nothing out of thin air" % int(cafe.earned.get(moss, 0)))
	_signal("counted")
	check(await _await_signal("ready_last", 40.0), "Moss wants the last tomato")
	Save.money = 50
	_signal("go_last")
	base.kitchen.exchange(_piece("sign"), "take", "market", "tomato", 0)
	me().teleport(Vector3(signf(stock.boat.dock.x) * 1.25, 1.35, StockLooks.good_at(stock.boat, 0).z))
	await wait(0.3)
	base.kitchen.exchange(_piece("sign"), "take", "market", "tomato", 0)
	await wait(1.0)
	_signal("mine", str(Save.count("tomato")))
	check(await _await_signal("last", 20.0), "both reached for it")
	var theirs := FileAccess.get_file_as_string(_sync.path_join("last")).to_int()
	check(theirs + Save.count("tomato") == 1 and int(stock.market.boat.goods[0].n) == 0, "one tomato, one basket: %d for me, %d for Moss" % [Save.count("tomato"), theirs])
	check(Save.money == 50 - 8 * Save.count("tomato"), "and only one of us paid")
	check(await _await_signal("hired", 40.0) and rec.staff.has(spare) and rec.staff[spare].job == "fish", "Moss hired Kip")
	check(await until(func() -> bool: return _crew(spare).get("step", "") == "fish", 80.0), "who sits down to fish")
	# A bite while the friend looks.
	_crew(home).line.bite = Clock.now + 3.0
	_crew(home).line.up = Clock.now + 3.0 + StockFisher.PULL
	_crew(home).line.done = Clock.now + 3.0 + StockFisher.PULL + StockFisher.PROUD
	cafe.staff._tell(_crew(home))
	_signal("bite")
	check(await _await_signal("left", 60.0) and await until(func() -> bool: return world.players.size() == 1, 10.0), "Moss leaves")
	check(await _await_signal("back", 60.0), "and comes back")
	_signal("done")
	await _await_signal("guest_done", 20.0)


func _stock_guest() -> void:
	Save.player_name = "Moss"
	if not await _await_signal("port", 120.0):
		check(false, "the host never opened")
		return
	at = JSON.parse_string(FileAccess.get_file_as_string(_sync.path_join("ids")))
	for key: String in at:
		at[key] = int(at[key])
	var address := "127.0.0.1:" + FileAccess.get_file_as_string(_sync.path_join("port"))
	check(Net.join(address).is_empty(), "joining")
	var here := func() -> bool: return is_instance_valid(me()) and base.kitchen._next > 0 and base.pieces.has(at.wanted) and _rec().get("name", "") == "Two Paws" and not stock.boat.is_empty()
	check(await until(here, 40.0), "everything is there")
	Controls.set_menu_open(false)
	check(StockBoard.note(_rec(), "crab").get("n", 0) == 4, "the note about crabs: %s" % str(_rec().get("wanted", [])))
	check(stock.boat.goods.size() == StockData.GOODS and stock.view._boat != null, "the market boat with all its goods")
	check(await until(func() -> bool: return _crew(at.home).get("line", {}).has("float"), 5.0), "somebody fishing, seen by who came later")
	# From where nobody can reach.
	me().teleport(Vector3(7.6, 1.35, -43.6))
	Save.give({"crab": 2})
	Save.money = 40
	await wait(0.6)
	base.kitchen.exchange(_wanted(), "serve", "wanted", "crab", 0)
	await wait(0.8)
	check(Save.count("crab") == 2, "not from across the room")
	# At the board.
	await _at_note(0)
	await wait(0.5)
	await _at_note(0)
	check(me().hands.prompt.begins_with("E  Bring a crab  $"), "at the board (%s)" % me().hands.prompt.replace("\n", " / "))
	for i in 2:
		await tap("interact")
		await wait(0.9)
	check(Save.count("crab") == 0 and Save.money == 40 + 2 * StockData.pay("crab"), "two crabs, $%d" % (Save.money - 40))
	# The same one again, as after a bad line, and one we don't have.
	base.kitchen._exchange.rpc_id(1, at.wanted, "serve", "wanted", "crab", 0, base.kitchen._next - 1, "ab".repeat(12), {})
	await wait(0.6)
	_signal("brought")
	await _await_signal("counted", 20.0)
	check(Save.money == 40 + 2 * StockData.pay("crab"), "asking twice pays once")
	# Shopping.
	await _at_good(1)
	await wait(0.5)
	await _at_good(1)
	check(me().hands.prompt.begins_with("E  Buy a carrot  $7"), "at the boat (%s)" % me().hands.prompt.replace("\n", " / "))
	var money := Save.money
	await tap("interact")
	await wait(0.9)
	check(Save.count("carrot") == 1 and Save.money == money - 7 and int(stock.boat.goods[1].n) == 3, "a carrot, and three left for everybody")
	await _at_good(0)
	await wait(0.4)
	_signal("ready_last")
	await _await_signal("go_last", 20.0)
	money = Save.money
	base.kitchen.exchange(_piece("sign"), "take", "market", "tomato", 0)
	await _await_signal("mine", 20.0)
	await wait(0.5)
	check(Save.money == money - 8 * Save.count("tomato"), "the last tomato: %d for me" % Save.count("tomato"))
	_signal("last", str(Save.count("tomato")))
	# Somebody to fish.
	await _hold(StockData.ROD)
	await wait(0.4)
	await _face_actor(at.spare)
	await wait(0.5)
	await _face_actor(at.spare)
	check(me().hands.prompt.contains("Ask Kip to fish here"), "a rod for Kip (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	check(await until(func() -> bool: return _rec().staff.has(at.spare), 5.0) and Save.count(StockData.ROD) == 0, "Kip takes it")
	_signal("hired")
	if not await _await_signal("bite", 120.0):
		return
	me().teleport(_crew(at.home).line.spot + Vector3(0.9, 0.05, 1.6))
	var seen := {}
	await until(func() -> bool:
		seen[StockView.moment(_crew(at.home).get("line", {}))] = true
		if stock.view._gear.has(at.home) and stock.view._gear[at.home].catch.visible:
			seen["fish"] = true
		return seen.has("proud") and seen.has("fish"), 14.0)
	check(seen.has("pull") and seen.has("proud") and seen.has("fish"), "a bite, a pull, and a fish held up, here too (%s)" % ", ".join(PackedStringArray(seen.keys())))
	money = Save.money
	await Net.leave_gracefully()
	_signal("left")
	await wait(0.6)
	check(Net.join(address).is_empty(), "joining again")
	check(await until(here, 30.0), "everything is still there")
	await wait(0.8)
	check(Save.money == money and Save.count("carrot") == 1, "nothing is paid or bought twice ($%d)" % (Save.money - money))
	_signal("back")
	await _await_signal("done", 20.0)
	_signal("guest_done")
