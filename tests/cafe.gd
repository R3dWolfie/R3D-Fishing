extends Bot
## tools/test.sh cafe: a restaurant from an empty deck to a day that runs by itself. Alone it goes
## through everything with real keys, then a host and a guest share one: one cooks, one serves.
## --part=name runs one part.

const Fixture := preload("res://tests/cafe_fixture.gd")
const PORT := 24911

var cafe: Cafe
var base: Base
var at := {}
var said: Array[String] = []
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
	base.said.connect(func(words: String) -> void: said.append(words))
	cafe.told.connect(func(words: String) -> void: said.append(words))
	Settings.now.pause = 0
	Save.player_name = "Hazel"
	world.lurker.set_physics_process(false)
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	match _role:
		"host":
			await _host()
		"guest":
			await _guest()
		_:
			Net.play_solo()
			for part: String in ["rules", "build", "board", "visit", "range", "squares", "pass_", "kindness", "people", "helpers", "party", "under", "elsewhere", "saves", "econ", "fishing", "away"]:
				if _part == part or _part.is_empty() and not part in ["econ", "fishing", "away"]:
					print("-- ", part)
					await call("_" + part)
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


# ------------------------------------------------------------------ helpers

func _hut(part := 0.12, day := 7.0, help := true) -> void:
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	cafe.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * (day + part)
	var f := Fixture.new()
	at = f.hut(help)
	base.load_state(f.rows)
	base.kitchen.send_to(1)
	me().teleport(Vector3(7.6, 1.35, -43.6))
	await wait(0.4)


func _rec() -> Dictionary:
	return cafe.places.get(at.sign, {})


func _piece(key: String) -> Base.Piece:
	return base.pieces.get(at[key])


func _hold(item: String, n := 1) -> void:
	Save.give({item: n})
	me().hold_item(item)
	await get_tree().physics_frame


func _empty_paws() -> void:
	for i in Hotbar.SIZE:
		if Save.hotbar[i] == "":
			me().pick(i)
			return
	Hotbar.put(Save.hot, "")
	me().pick(Save.hot)


## Stand before a piece's face and look at a point of it.
func _look_at(p: Base.Piece, local: Vector3, back := 1.7, side := 1.0) -> void:
	var spot := p.node.to_global(Vector3(local.x * 0.5, 0, side * back))
	me().teleport(Vector3(spot.x, p.pos.y + 0.05, spot.z))
	face(p.node.to_global(local))
	await wait(0.16)
	face(p.node.to_global(local))
	await wait(0.05)


func _chalk(dishes: Array) -> void:
	for dish: String in dishes:
		_rec().menu.append({"dish": dish, "name": "", "price": 1})
	cafe.tell(at.sign)
	await wait(0.3)


func _ask(id: int, what: String, data := {}) -> void:
	cafe.ask(id, what, data)
	await wait(0.2)


## A guest in a phase, or {}.
func _one(phase: String, seconds: float) -> Dictionary:
	var out := [{}]
	await until(func() -> bool:
		for v: Dictionary in cafe.visits.values():
			if v.phase == phase:
				out[0] = v
				return true
		return false, seconds)
	return out[0]


# ------------------------------------------------------------------ the parts

func _rules() -> void:
	for kind: String in CafeData.PIECES:
		check(Pieces.sample(kind).get_aabb().size.length() > 0.5 and not String(Pieces.LIST[kind].get("about", "")).is_empty(), "%s has a shape and says what it's for" % Pieces.LIST[kind].name)
	for id: String in CafeData.ITEMS:
		check(Items.mesh_of(id).get_aabb().size.length() > 0.3, "%s has a shape" % Items.name_of(id))
	var keys := CafeMenu.all()
	check(keys.size() >= 45 and keys.has("crab_cakes") and keys.has("bake:fish_pie") and keys.has("fish_stew") and not keys.has("odd_stew"), "%d dishes can go on a menu, from the stove, the oven, the campfire and the pass" % keys.size())
	var fair := true
	for key: String in keys:
		var item := CafeMenu.sample(key)
		if not Items.LIST.has(item) or CafeMenu.key_of(item) != key or CafeMenu.price(key, 1) <= CafeMenu.worth(key) or CafeMenu.tags(key).is_empty():
			print("  odd: ", key, " ", item, " ", CafeMenu.price(key, 1), " ", CafeMenu.worth(key), " ", CafeMenu.tags(key))
			fair = false
	check(fair, "every dish has a plate, a kind and a price above what goes in")
	var bare: Array = []
	for key: String in keys:
		var root := Node3D.new()
		var food := cafe.view._set_plate(root, CafeMenu.sample(key), "")
		if food == null or food.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh != null).is_empty():
			bare.append(key)
		root.free()
	check(bare.is_empty(), "and food to see on it, from the campfire too %s" % ", ".join(PackedStringArray(bare)))
	check(CafeMenu.price("crab_cakes", 0) < CafeMenu.price("crab_cakes", 1) and CafeMenu.price("crab_cakes", 1) < CafeMenu.price("crab_cakes", 2), "friendly, fair and fancy prices")
	check(CafeMenu.price("crab_cakes", 1, 3, 5) == CafeMenu.price("crab_cakes", 1, 3) + 20 and CafeMenu.price("crab_cakes", 1, 1, 0) == 16 + CafeMenu.worth("crab_cakes"), "$10, $6 for each star, $4 for each shell and what went in")
	var people := CafePeople.everyone()
	var faces := true
	for who: String in people:
		var look := CafePeople.look(who)
		if CafePeople.TRAVELLERS.has(who) and Wardrobe.tidy(look) != look or not CafeMenu.exists(CafePeople.taste(who).best) or not CafeWords.TABLE.has(CafePeople.taste(who).table):
			print("  odd: ", who, " ", CafePeople.taste(who).best)
			faces = false
	check(faces and people.size() >= 30, "%d people with a face, a favourite dish and a favourite table" % people.size())
	for who: String in NeighbourPeople.PEOPLE:
		if not CafePeople.TALENTS.has(who):
			check(false, "%s has a talent" % who)
	# Whatever a guest says has to fit in one breath, or the bubble leaves words out.
	var long: Array = []
	for line: String in _all_lines():
		for who: String in ["oskar", "juno", "barnaby", "minnow", "pip"]:
			if Talk.phrase(line, CafePeople.look(who)).skimmed:
				long.append(line)
				break
	for line: String in long:
		print("  too long: ", line)
	check(long.is_empty(), "nothing anybody says is too long to hear")
	for key: String in ["snail", "manta", "turtle"]:
		check(not keys.any(func(k: String) -> bool: return CafeMenu.title(k).to_lower().contains(key)), "no %s on any menu" % key)


func _all_lines() -> Array:
	var out: Array = []
	for list: Array in [CafeWords.SAT, CafeWords.AGAIN, CafeWords.CLOSED, CafeWords.ANOTHER_DAY, CafeWords.BEST, CafeWords.WHILE_WAITING, CafeWords.WHILE_EATING,
			CafeWords.ON_THE_WAY, CafeWords.DONE, CafeWords.THANKS, CafeWords.HELLO, CafeWords.YES.values(), CafeWords.TALENT.values(), [CafeWords.NO_WOOD]]:
		out.append_array(list)
	for list: Array in CafeWords.SEATS.values() + CafeWords.VERDICTS.values() + CafeWords.CHATTER:
		out.append_array(list)
	for line: String in CafeWords.ORDERS:
		out.append(line % "Honey butterbelly")
	for who: String in CafePeople.everyone():
		out.append_array(CafeWords.tastes(who))
	out.append(CafeWords.LET_GO % "serving tray")
	out.append(CafeWords.NO_FOOD % "butterbelly")
	return out


## Put up by hand on a bare deck. The sign asks for one thing at a time, and a dish opens it.
func _build() -> void:
	var f := Fixture.new()
	for x in range(1, 5):
		for z in range(-16, -11):
			f.put("floor", Vector3i(x, 0, z))
	base.load_state(f.rows)
	base.kitchen.send_to(1)
	Clock.now = Clock.DAY * 7.12
	Ideas.bought.clear()
	await wait(0.2)
	check(base.why_not("cafe_sign", Vector3i.ZERO, 0, Vector3(6, 1.3, -40)).contains("A restaurant"), "the sign needs its idea first")
	Ideas.grant("cafe")
	check(not Ideas.has("kitchen_craft") and base.why_not("cafe_icebox", Vector3i.ZERO, 0, Vector3(6, 1.3, -40)).contains("Helping paws"), "one idea is enough to start, and the icebox comes with the next one")
	for row: Array in [["cafe_pass", "1 shell "], ["cafe_board", "2 shells"], ["cafe_lantern", "3 shells"], ["cafe_tank", "5 shells"]]:
		check(base.why_not(row[0], Vector3i.ZERO, 0, Vector3(6, 1.3, -40)).contains(row[1]), "%s comes later, with %s" % [Pieces.LIST[row[0]].name, row[1].strip_edges()])
	check(_shown() == ["cafe_sign"], "until then the hammer only shows the sign %s" % str(_shown()))
	var sign := await _put("cafe_sign", Vector3(6.0, 1.3, -38.2))
	if sign == null:
		return
	at = {"sign": sign.id}
	await wait(0.4)
	check(cafe.places.has(sign.id) and not _rec().open, "a sign is a restaurant, closed to begin with")
	await _asks(sign, "Put a table next to the sign")
	var table := await _put("table", Vector3(8.5, 1.3, -42.0))
	await _asks(sign, "Put a stool at the table")
	Save.give({"chair": 1})
	var chair := await _put("chair", Vector3(8.5, 1.3, -40.9), PI)
	await _asks(sign, "Put a stool at the table")
	base.take_down(chair.id)
	await wait(0.2)
	chair = await _put("chair", Vector3(8.5, 1.3, -40.9), 0.0)
	await _asks(sign, "Put a campfire near the table")
	check(await _put("campfire", Vector3(12.0, 1.3, -40.0)) != null, "a fire of its own")
	await _asks(sign, "Cook something and hold it up to the sign")
	check(table != null and said.count("Put a table next to the sign") == 1, "each step also comes by itself, once")
	await tap("interact")
	await wait(0.3)
	check(not _rec().open, "it won't open with nothing to eat")
	# The first dish goes on the menu from the paws and opens the place, without a board or a pass.
	await _hold(Cookbook.meal("crab_cakes", 3))
	await _look_at(sign, CafeLooks.SIGN_FACE)
	check(me().hands.prompt == "LMB  Open with crab cakes", "a dish held up to the sign (%s)" % me().hands.prompt)
	await tap("reel")
	await wait(0.3)
	check(_rec().open and _rec().owner == Cafe.my_key() and _rec().menu.size() == 1 and Save.count(Cookbook.meal("crab_cakes", 3)) == 1, "one click opens it, and the dish stays in the paws")
	for dish: String in ["garden_soup", "tide_skewers", "moon_chowder"]:
		await _hold(Cookbook.meal(dish, 3))
		await _look_at(sign, CafeLooks.SIGN_FACE)
		if dish == "moon_chowder":
			check(me().hands.prompt.contains("It takes the place of crab cakes"), "a fourth one takes the first one's place (%s)" % me().hands.prompt.replace("\n", " / "))
		await tap("reel")
		await wait(0.3)
	check(_rec().menu.map(func(l: Dictionary) -> String: return l.dish) == ["garden_soup", "tide_skewers", "moon_chowder"], "the sign holds three dishes")
	_empty_paws()
	await _look_at(sign, CafeLooks.SIGN_FACE)
	check(me().hands.prompt.begins_with("Open\nE  Close for today\n1 seat for guests"), "E closes it (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.3)
	check(not _rec().open, "and it is closed")
	await _look_at(sign, CafeLooks.SIGN_FACE)
	check(me().hands.prompt.begins_with("Closed\nE  Open\n1 seat for guests"), "E opens it again (%s)" % me().hands.prompt.replace("\n", " / "))
	# Its name, and what happens when the sign moves.
	await _ask(sign.id, "name", {"text": "  The Salty\nPaw, and a very long rest of the name  "})
	check(_rec().name.length() <= CafeData.NAME_MOST and _rec().name.begins_with("The Salty Paw"), "a name fits the sign (%s)" % _rec().name)
	_rec().hearts = 100.0
	me().teleport(sign.pos + Vector3(0, 0.05, 1.6))
	await wait(0.2)
	var why := base.take_down(sign.id)
	await wait(0.5)
	check(why.is_empty() and cafe.places.is_empty() and cafe.away.size() == 1, "the sign comes down")
	sign = await _put("cafe_sign", Vector3(3.6, 1.3, -38.2))
	await wait(0.5)
	at.sign = sign.id
	check(_rec().get("hearts", 0.0) == 100.0 and _rec().name.begins_with("The Salty") and cafe.away.is_empty(), "put up somewhere else, it's the same restaurant with its shells")
	check(base.why_not("cafe_lantern", Vector3i.ZERO, 0, Vector3(6, 1.3, -46)).is_empty() and _shown().size() == 4, "three shells open the pass, the board and the fish lantern")


## The restaurant's pieces the hammer's window shows, bought or not, without the ones of Helping paws.
func _shown() -> Array:
	return [CafeData.SIGN, CafeData.PASS, CafeData.BOARD, CafeData.LANTERN, CafeData.TANK].filter(func(kind: String) -> bool: return cafe.need_shells(kind).is_empty())


func _asks(sign: Base.Piece, what: String) -> void:
	await _look_at(sign, CafeLooks.SIGN_FACE)
	check(me().hands.prompt == what, "it says: %s (%s)" % [what, me().hands.prompt])


func _put(kind: String, pos: Vector3, yaw := 0.0) -> Base.Piece:
	Save.give(Pieces.cost_of(kind, 0))
	me().teleport(pos + Vector3(0, 0.05, 1.9))
	await wait(0.12)
	var id := base._next_id
	var why := base.build(kind, Vector3i.ZERO, 0, pos, yaw)
	await wait(0.2)
	if not why.is_empty() or not base.pieces.has(id):
		check(false, "could not build %s: %s" % [kind, why])
		return null
	return base.pieces[id]


## The menu is yours: order, names, prices, the special.
func _board() -> void:
	await _hut()
	await _chalk(["crab_cakes", "moon_chowder", "tide_skewers"])
	var p := _piece("board")
	_empty_paws()
	var y := func(line: int) -> Vector3: return Vector3(0.0, CafeLooks.LINE_TOP - CafeLooks.LINE_STEP * line, 0.11)
	await _look_at(p, y.call(1), 1.5)
	check(me().hands.prompt.contains("E  Change the price"), "a look at a line says what you can do with it (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.25)
	check(_rec().menu[1].price == 2, "E makes it dearer")
	await tap("interact")
	await wait(0.25)
	check(_rec().menu[1].price == 0, "and then friendly")
	await tap("turn")
	await wait(0.25)
	check(Cafe.special(_rec()) == "moon_chowder" and _rec().menu[0].dish == "moon_chowder" and _rec().menu.size() == 3, "R makes it today's special, at the top")
	await _look_at(p, y.call(2), 1.5)
	await tap("take_down")
	await wait(0.25)
	check(_rec().menu.size() == 2 and base.pieces.has(p.id), "X wipes a line, not the board")
	await _look_at(p, y.call(0), 1.5)
	await tap("pick_piece")
	await wait(0.2)
	check(main.hud.panels.kind == "cafe_dish", "right mouse writes a name")
	main.hud.panels.close()
	await _ask(at.sign, "title", {"at": 0, "text": "Hazel's moonlight chowder and more words than fit"})
	check(_rec().menu[0].name == "Hazel's moonlight chowder and more words than fit".left(CafeData.DISH_MOST).strip_edges() and Cafe.dish_name(_rec(), "moon_chowder").begins_with("Hazel's"), "a dish has the name you give it (%s)" % _rec().menu[0].name)
	# From memory, with empty paws.
	Save.kitchen_learned = {"honey_custard": true, "garden_fry": true}
	cafe.hands.offer = 0
	await _look_at(p, y.call(2), 1.5)
	check(me().hands.prompt.contains("Write down"), "a recipe you know goes up from memory (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(0.25)
	check(_rec().menu.size() == 3 and _rec().menu[2].dish in ["honey_custard", "garden_fry"], "and is on the board")
	await _ask(at.sign, "chalk", {"dish": "sprinkler"})
	await _ask(at.sign, "chalk", {"dish": "mixed_pan"})
	await _ask(at.sign, "chalk", {"dish": "moon_chowder"})
	check(_rec().menu.size() == 3, "nothing that isn't a dish, and nothing twice")
	await _ask(at.sign, "chalk", {"dish": "crab_coconut"})
	await _ask(at.sign, "chalk", {"dish": "mussel_broth"})
	_rec().menu.resize(CafeData.LINES[0])
	check(_rec().menu.size() == CafeData.LINES[0], "a new place has %d lines" % CafeData.LINES[0])
	me().teleport(Vector3(0, 1.35, -58))
	await wait(0.1)
	await _ask(at.sign, "wipe", {"at": 0})
	check(_rec().menu.size() == CafeData.LINES[0], "nobody wipes the board from afar")


## One guest from the open sea to the open sea, and every coin counted.
func _visit() -> void:
	await _hut(0.12)
	await _chalk(["crab_cakes"])
	_rec().wait = 0.0
	me().teleport(_piece("sign").pos + Vector3(0, 0.05, 1.7))
	await _ask(at.sign, "open")
	check(_rec().open, "open for the day")
	var v := await _one("rowing", 6.0)
	if v.is_empty():
		check(false, "a guest sets out")
		return
	var from: Vector3 = NeighbourPose.read(v.plan).at
	check(from.distance_to(v.way.dock) > 15.0 and world.terrain.height(from.x, from.z) < -0.4, "%s rows in from %.0f m out" % [CafePeople.name_of(v.who), from.distance_to(v.way.dock)])
	# From here on nobody may walk through a wall, a table or the air.
	var bad := [""]
	var steps := [0]
	var watch: Callable = func() -> bool:
		if v.phase in ["walking", "reading", "seating"] and cafe.view.actors.has(v.id):
			var where: Vector3 = NeighbourPose.read(v.plan).at
			steps[0] += 1
			if where.y > 1.0 and not world.neighbours.walk.clear_at(where) and v.phase != "walking" and NeighbourPose.read(v.plan).moving:
				bad[0] = "%s at %v" % [v.phase, where]
			if where.y > 1.0 and absf(where.y - base._surface_under(where + Vector3.UP * 0.1)) > 0.3:
				bad[0] = "in the air at %v" % where
		return v.phase == "waiting"
	check(await until(func() -> bool: return v.phase == "walking", 20.0), "ties up and climbs out")
	check(await until(func() -> bool: return v.phase == "reading", 40.0), "walks to the board")
	var s := cafe.site(at.sign)
	check(NeighbourPose.read(v.plan).at.distance_to(s.board.pos) < 1.6, "and reads it")
	check(await until(watch, 40.0), "sits down and orders")
	check(String(bad[0]).is_empty() and steps[0] > 30, "never in a wall, a table or the air (%s)" % bad[0])
	if v.phase != "waiting":
		return
	var actor: NeighbourActor = cafe.view.actors[v.id]
	await wait(0.6)
	var row := s.place(v.key)
	check(actor.critter.sitting and actor.position.distance_to(row.rest) < 0.15, "in the chair, %.2f m off" % actor.position.distance_to(row.rest))
	check((-actor.global_basis.z).dot(row.face) > 0.9, "facing the plate")
	check(v.dish == "crab_cakes" and cafe.view._bubbles.has(v.id), "with a picture of crab cakes over their head")
	check(cafe.view._cards.size() == 1, "and a card over the stove")
	# The wrong plate first, then the right one.
	await _hold(Cookbook.meal("garden_soup", 3))
	await _before(v)
	check(me().hands.prompt.contains("would like crab cakes"), "looking at them says what they'd like (%s)" % me().hands.prompt.replace("\n", " / "))
	var soup := Save.count(Cookbook.meal("garden_soup", 3))
	await tap("reel")
	await wait(0.3)
	check(Save.count(Cookbook.meal("garden_soup", 3)) == soup and v.phase == "waiting", "the wrong plate stays in the paws, uneaten")
	base.kitchen.exchange(_piece("sign"), "serve", "guest", Cookbook.meal("garden_soup", 3), v.id)
	await wait(0.3)
	check(Save.count(Cookbook.meal("garden_soup", 3)) == soup and said.back().contains("asked for crab cakes"), "the host says no too and gives it back")
	var meal := Cookbook.meal("crab_cakes", 3)
	await _hold(meal)
	await _before(v)
	check(me().hands.prompt.begins_with("LMB  Serve "), "the right plate (%s)" % me().hands.prompt)
	var before := Save.count(meal)
	Save.food = 20.0
	me().eat_held()                                            # a click that missed them
	check(Save.count(meal) == before and Save.food < 25.0, "a click beside them doesn't eat their dinner")
	# The same with real clicks, several in a row, looking past them, and with something they didn't ask for.
	var soup_bowl := Cookbook.meal("garden_soup", 3)
	for keys: String in ["classic", "block"]:
		var used: String = Settings.now.key_set
		Settings.put("key_set", keys)
		for dish: String in [meal, soup_bowl]:
			await _hold(dish)
			var has := Save.count(dish)
			face(me().eye() + Vector3(0.3, 4.0, 0.4))
			await wait(0.1)
			var heard: Array[String] = []
			var hear := func(t: String) -> void: heard.append(t)
			me().angler.message.connect(hear)
			for i in 4:
				_real("use" if keys == "block" else "reel", true)
				await wait(0.1)
				_real("use" if keys == "block" else "reel", false)
				await wait(0.3)
			check(Save.count(dish) == has and not heard.is_empty() and heard[0].ends_with("Hold %s to eat it yourself" % ("RMB" if keys == "block" else "LMB")), "%s keys: four clicks past them eat nothing (%s)" % [keys, heard.slice(0, 1)])
			me().angler.message.disconnect(hear)
			_real("use" if keys == "block" else "reel", true)
			await wait(1.3)
			_real("use" if keys == "block" else "reel", false)
			check(Save.count(dish) == has - 1, "%s keys: held down it's yours" % keys)
			Save.food = 20.0
		Settings.put("key_set", used)
	Save.give({meal: 2})
	await _hold(meal)
	before = Save.count(meal)
	await _before(v)
	await tap("reel")
	await wait(0.3)
	check(v.phase == "eating" and Save.count(meal) == before - 1 and cafe.view._table.has(v.id), "set down in front of them")
	var bill: Dictionary = v.bill.duplicate()
	check(bill.pay == CafeMenu.price("crab_cakes", 1, 3, Cafe.shells(_rec())), "for the price on the board, $%d" % bill.pay)
	await _hold(meal)
	base.kitchen.exchange(_piece("sign"), "serve", "guest", meal, v.id)
	await wait(0.3)
	check(Save.count(meal) == before, "nobody is served twice")
	check(await until(func() -> bool: return v.phase == "enjoying", 20.0), "they eat it up")
	check(v.hearts >= 3 and _rec().hearts == float(v.hearts) and _rec().served == 1 and _rec().book.has(v.who), "%d hearts, and a page in the guest book" % v.hearts)
	check(await until(func() -> bool: return not cafe.left.is_empty(), 8.0), "coins on the table")
	var plate: Dictionary = cafe.left.values()[0].duplicate()
	check(plate.pay == bill.pay and plate.tip == roundi(bill.pay * float(CafeData.TIPS[v.hearts])), "$%d and a $%d tip" % [plate.pay, plate.tip])
	check(not cafe.guests._free_places(at.sign, s).any(func(r: Dictionary) -> bool: return r.key == plate.key), "that place is taken until it's cleared")
	_empty_paws()
	await _before_at(plate.at)
	check(me().hands.prompt.begins_with("E  Take the plate"), "looking at it says so (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.4)
	if not String(plate.gift).is_empty():
		await _before_at(plate.at)
		await tap("interact")
		await wait(0.4)
	check(cafe.left.is_empty() and Cafe.in_till(_rec()) == plate.pay + plate.tip, "cleared, and the coins are in the till")
	var money := Save.money
	await _look_at(_piece("pass_"), CafePass.TILL, 1.5)
	check(me().hands.prompt.begins_with("E  Take $%d" % (plate.pay + plate.tip)) and me().hands.prompt.contains("1 guest"), "the till says what came in (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.3)
	check(Save.money == money + plate.pay + plate.tip and Cafe.in_till(_rec()) == 0, "E takes it, $%d" % (Save.money - money))
	cafe.pay_out(1)
	cafe._pay(world.isles.world_id, int(cafe.earned[Cafe.my_key()]))
	await wait(0.2)
	check(Save.money == money + plate.pay + plate.tip, "hearing it twice pays once")
	check(await until(func() -> bool: return v.phase == "out", 40.0), "back to their boat")
	check(await until(func() -> bool: return not cafe.visits.has(v.id) and not cafe.view.actors.has(v.id), 25.0), "and out of sight")
	# Closing up with somebody still waiting.
	_rec().wait = 0.0
	v = await _one("waiting", 70.0)
	check(not v.is_empty(), "another guest")
	me().teleport(_piece("sign").pos + Vector3(0, 0.05, 1.7))
	await _ask(at.sign, "close")
	check(not _rec().open and (v.is_empty() or v.phase == "going"), "closing sends them home with a kind word")
	check(said.any(func(l: String) -> bool: return l.contains("today: 1 guest, $")), "and the day is added up (%s)" % said.filter(func(l: String) -> bool: return l.contains("today:")).back())


## Stand in front of a guest and look at them.
func _before(v: Dictionary) -> void:
	var row := cafe.site(v.place).place(v.key)
	var head := cafe.guests.head_of(v)
	var spot := head + (row.face as Vector3) * 2.3 + (row.face as Vector3).cross(Vector3.UP) * 0.7
	me().teleport(Vector3(spot.x, base._surface_under(row.rest + Vector3.UP) + 0.05, spot.z))
	face(head - Vector3.UP * 0.2)
	await wait(0.16)
	face(head - Vector3.UP * 0.2)
	await wait(0.05)


func _before_at(where: Vector3) -> void:
	for side: Vector3 in [Vector3(1.4, 0, 0.6), Vector3(-1.4, 0, 0.6), Vector3(0.6, 0, 1.5), Vector3(-0.6, 0, -1.5)]:
		var spot := where + side
		if world.neighbours.walk.clear_at(Vector3(spot.x, 1.3, spot.z)):
			me().teleport(Vector3(spot.x, 1.35, spot.z))
			break
	face(where)
	await wait(0.16)
	face(where)
	await wait(0.05)


## Plates wait on the pass, get dressed, go on a tray, and cold ones are made on the ice.
func _pass_() -> void:
	await _hut()
	var p := _piece("pass_")
	var spot := func(n: int) -> Vector3: return CafePass.SPOTS[n]
	var meal := Cookbook.meal("crab_cakes", 3)
	Save.give({meal: 3})
	await _hold(meal)
	await _look_at(p, spot.call(1), 1.5)
	check((me().hands.prompt + me().hands.keys).contains("Put crab cakes on the pass"), "a finished dish goes on the pass (%s)" % me().hands.prompt)
	await tap("reel")
	await wait(0.3)
	await tap("reel")
	await wait(0.3)
	var row: Dictionary = CafePass.hot(p)[1]
	check(row.item == meal and row.n == 2 and row.by == Cafe.my_key() and Save.count(meal) == 2, "two of a kind share a place")
	check(not base.why_keep(p.id).is_empty(), "the pass can't be taken down with plates on it")
	await _hold("lemon")
	await _look_at(p, spot.call(1), 1.5)
	check(me().hands.prompt.contains("LMB  Dress it with lemon"), "a slice of lemon dresses a plate (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(0.3)
	check(CafePass.hot(p)[1].trim == "lemon" and Save.count("lemon") == 0, "and is on it")
	# A whole pie is cut here.
	var pie := Baking.item("fish_pie", 3)
	await _hold(pie)
	await _look_at(p, spot.call(4), 1.5)
	await tap("reel")
	await wait(0.3)
	check(CafePass.count(p, "bake:fish_pie") == 6 and Save.count(pie) == 0, "a whole pie is six plates")
	# Onto a tray, two at first.
	await _hold(CafeData.TRAY)
	Save.cafe_served = 0
	await _look_at(p, spot.call(1), 1.5)
	var had := Save.count(meal)
	for n in 3:
		if me().hands.prompt.contains("E  Take"):       # with the block keys the same button would put one back
			await tap("interact")
		await wait(0.3)
	check(me().held_item == CafeData.TRAY and cafe.hands.on_tray() == [meal, meal] and Save.count(meal) == had + 2, "the tray carries two, and stays in the paws")
	check(me().hands.prompt != "" and CafePass.count(p, "crab_cakes") == 0, "the pass is empty there")
	await _look_at(p, spot.call(1), 1.5)
	await tap("reel")
	await wait(0.3)
	check(cafe.hands.on_tray() == [meal] and CafePass.count(p, "crab_cakes") == 1, "a click puts the last one back")
	_empty_paws()
	await _look_at(p, spot.call(1), 1.5)
	await tap("interact")
	await wait(0.3)
	check(me().held_item == meal, "with empty paws a plate goes in the paw")
	# On the ice.
	await _hold("lemon")
	await _look_at(p, CafePass.ICE, 1.5)
	check(me().hands.keys.contains("Put lemon on the ice"), "cold things go on the ice (%s)" % me().hands.keys)
	await tap("reel")
	await wait(0.3)
	Save._bag_fish(Cookbook.fish_index("catch:butterbelly"), 1.1, true)
	var caught: Dictionary = Save.bag.back().duplicate()
	me().hold_item("catch:butterbelly")
	await _look_at(p, CafePass.ICE, 1.5)
	await tap("reel")
	await wait(0.3)
	check(p.data.cold.size() == 2 and Save.bag.is_empty(), "a whole fish too")
	_empty_paws()
	await _look_at(p, CafePass.ICE, 1.5)
	await tap("take_down")
	await wait(0.3)
	check(Save.bag.size() == 1 and Save.bag[0].weight == caught.weight and Save.bag[0].value == caught.value, "and the very same fish comes back")
	me().hold_item("catch:butterbelly")
	await _look_at(p, CafePass.ICE, 1.5)
	await tap("reel")
	await wait(0.3)
	await _hold("sea_salt")
	await _look_at(p, CafePass.ICE, 1.5)
	await tap("reel")
	await wait(0.3)
	check(CafePass.chilled(p) == "ice_plate", "butterbelly, lemon and salt is a plate")
	_empty_paws()
	await _look_at(p, CafePass.ICE, 1.5)
	await tap("interact")
	await wait(0.3)
	check(CafeMenu.key_of(me().held_item) == "ice_plate" and Save.kitchen_learned.has("ice_plate") and not p.data.has("cold"), "E takes it, learned for good (%s)" % me().held_item)
	for item: String in [Baking.item("bread_loaf", 3), Cookbook.meal("corn_chowder", 3)]:
		await _hold(item)
		await _look_at(p, CafePass.ICE, 1.5)
		await tap("reel")
		await wait(0.3)
	_empty_paws()
	await _look_at(p, CafePass.ICE, 1.5)
	await tap("interact")
	await wait(0.3)
	check(Save.count(Cookbook.meal("bread_bowl", 3)) == 2, "a loaf and a soup make two bread bowls")
	await _hold("stone")
	base.kitchen.exchange(p, "serve", "pass", "stone", 0)
	await wait(0.2)
	check(Save.count("stone") >= 1 and CafePass.count(p, "bake:fish_pie") == 6, "a stone comes straight back")
	# The icebox takes fish for the cooks.
	var box := _piece("icebox")
	Save.bag.clear()
	Save._bag_fish(Cookbook.fish_index("catch:grumpfish"), 3.0, true)
	Save._bag_fish(Cookbook.fish_index("catch:sprat"), 0.2, true)
	_empty_paws()
	await _look_at(box, Vector3(0, 0.7, 0.4), 1.5)
	check(me().hands.keys.contains("puddle sprat"), "the icebox offers the smallest fish first (%s)" % me().hands.keys)
	await tap("reel")
	await wait(0.3)
	check(int(box.data.items.get("chopped_sprat", 0)) == 1 and Save.bag.size() == 1, "cleaned and on ice")
	check(int(base.stock_near(_piece("stove").pos).get("chopped_sprat", 0)) == 1, "within reach of the stove")


## Two pans and two pots over one fire, all going at once.
func _range() -> void:
	await _hut()
	base._remove(at.stove)
	Ideas.grant("cafe_help")
	var stove := await _put("long_stove", Vector3(3.6, 1.3, -48.4))
	if stove == null:
		return
	at.stove = stove.id
	await wait(0.4)
	check(cafe.site(at.sign).stoves.size() == 1, "a long stove counts as the kitchen")
	await _hold("charcoal")
	await _look_at(stove, KitchenRules.FIRE, 1.7)
	await tap("reel")
	await wait(0.3)
	check(KitchenRules.lit(stove), "one fire for all of it")
	var want := {"pan": "garden_fry", "pan2": "glowcap_omelette", "pot": "garden_soup", "pot2": "corn_chowder"}
	for lane: String in want:
		for need: String in Cookbook.DISHES[want[lane]][2]:
			var cut := Cookbook.chopped(need)
			await _hold(cut)
			await _look_at(stove, KitchenRules.lane_at(stove.kind, lane) + (Vector3.UP * 0.12 if KitchenRules.is_pot(lane) else Vector3.ZERO), 1.45)
			await tap("reel")
			await wait(0.3)
	check(KitchenRules.lanes(stove.kind).all(func(lane: String) -> bool: return KitchenRules.get_vessel(stove, lane).get("food", []).size() == Cookbook.DISHES[want[lane]][2].size()), "four things cooking at once")
	_empty_paws()
	for lane: String in ["pot", "pot2"]:
		await _look_at(stove, KitchenRules.lane_at(stove.kind, lane) + Vector3.UP * 0.12, 1.45)
		press("reel")
		await wait(0.2)
		for n in 170:
			var motion := InputEventMouseMotion.new()
			motion.relative = Vector2(0, -31).rotated((n + 1) * TAU / 60.0) - Vector2(0, -31).rotated(n * TAU / 60.0)
			me()._unhandled_input(motion)
			await get_tree().physics_frame
		press("reel", false)
		await wait(0.2)
	for lane: String in ["pan", "pan2"]:
		var v := KitchenRules.get_vessel(stove, lane)
		if v.is_empty() or v.has("flip_heat"):
			continue
		await _look_at(stove, KitchenRules.lane_at(stove.kind, lane), 1.45)
		await tap("reel")
		await wait(0.3)
	Clock.now += 14.0
	base.kitchen.stoves[stove.id].data.fire_until += 14.0
	await wait(0.3)
	var got := 0
	for lane: String in want:
		await _look_at(stove, KitchenRules.lane_at(stove.kind, lane) + (Vector3.UP * 0.12 if KitchenRules.is_pot(lane) else Vector3.ZERO), 1.45)
		await tap("interact")
		await wait(0.3)
		got += int(CafeMenu.key_of(me().held_item) == want[lane])
	check(got == 4, "and four different dishes come off it (%d)" % got)
	check(base.why_keep(stove.id).is_empty(), "empty again")


## Being nice pays, and so does the calendar.
func _kindness() -> void:
	await _hut(0.5)
	await _chalk(["crab_cakes", "salt_sprat"])
	_rec().open = true
	_rec().wait = 0.0
	var v := await _one("waiting", 70.0)
	if v.is_empty():
		check(false, "a guest")
		return
	_empty_paws()
	await _before(v)
	await tap("interact")
	await wait(0.3)
	var actor: NeighbourActor = cafe.view.actors.get(v.id)
	check(v.hello and actor != null and actor.speech._line != null, "saying hello, and they say something back")
	var s := cafe.site(at.sign)
	v.plate = Cookbook.meal(v.dish, 2)
	v.mood = 0
	var plain := cafe.guests._hearts(v, s)
	v.trim = "lemon"
	v.greeted = true
	var kind := cafe.guests._hearts(v, s)
	v.mood = 2
	v.trim = ""
	v.greeted = false
	var late := cafe.guests._hearts(v, s)
	check(kind >= plain and late <= plain and late >= 1, "hearts: %d plain, %d with a trimmed plate and a greeting, %d after a long wait" % [plain, kind, late])
	v.mood = 0
	v.wait = CafeGuests.PATIENT[0] - 0.3
	check(await until(func() -> bool: return v.mood == 1, 3.0), "a yawn after a while")
	var had: float = _rec().hearts
	v.wait = CafeGuests.PATIENT[2]
	check(await until(func() -> bool: return v.phase == "going", 3.0) and _rec().hearts == had and cafe.left.is_empty(), "too long, and they come back another day. Nothing is lost")
	Clock.now = Clock.DAY * (Seasons.LENGTH - 1 + 0.5)
	check(CafeDays.special() == "moon" and CafeDays.title() == "Full moon dinner", "a full moon dinner on the seventh evening")
	Clock.now = Clock.DAY * (Seasons.FESTIVAL_DAY - 1 + 0.3)
	check(CafeDays.special() == "feast", "and a feast on every festival")
	Clock.now = Clock.DAY * 9.3
	check(CafeDays.special().is_empty(), "other days are just nice")
	var cheap := {"menu": [{"dish": "crab_cakes", "name": "", "price": 0}], "hearts": 0.0}
	var dear := {"menu": [{"dish": "crab_cakes", "name": "", "price": 2}], "hearts": 0.0}
	check(cafe.guests.gap(cheap) < cafe.guests.gap(dear), "friendly prices bring people sooner, %.0f s against %.0f s" % [cafe.guests.gap(cheap), cafe.guests.gap(dear)])


## Somebody moves in across the pier, awake and up.
func _move_in(n: int, who: String) -> int:
	var nb := world.neighbours
	var mat: int = at.homes[n].mat
	nb.rooms.index()
	nb._arrive(mat, who, nb.rooms.inspect(base.pieces[mat], true))
	var record: Dictionary = nb.homes[mat]
	record.phase = "seat"
	record.plan = NeighbourPose.still(base.pieces[mat].pos + Vector3(0.4, 0, 0), NeighbourPose.WAIT)
	nb.publish(mat)
	nb.talk.join(1, {})
	return mat


## Asked face to face, with the thing for the job. Then they run the place.
func _people() -> void:
	await _hut(0.10)
	Save.neighbour_book = {}
	await _chalk(["crab_cakes", "garden_soup"])
	var cook := _move_in(0, "fig")
	var server := _move_in(1, "tansy")
	await wait(0.6)
	check(world.neighbours.homes.size() == 2, "two neighbours live across the pier")
	await _hold(Cookbook.PREP_PAN)
	await _face_actor(cook)
	check(me().hands.prompt.contains("Ask Fig to cook here"), "a pan for Fig (%s)" % me().hands.prompt)
	await tap("reel")
	await wait(0.4)
	check(_rec().staff.has(cook) and _rec().staff[cook].job == "cook" and Save.count(Cookbook.PREP_PAN) == 0, "Fig cooks here now, and keeps the pan")
	await _hold(CafeData.CLOTH)
	await _face_actor(server)
	await tap("reel")
	await wait(0.4)
	check(_rec().staff[server].job == "clear" and CafeStaff.level(_rec().staff[server]) == 1, "Tansy clears tables, and has a talent for it")
	await _hold(CafeData.TRAY)
	await _face_actor(server)
	await tap("reel")
	await wait(0.4)
	check(_rec().staff[server].job == "serve" and Save.count(CafeData.CLOTH) == 1 and Save.count(CafeData.TRAY) == 0, "handed a tray, Tansy serves instead and gives the cloth back")
	# Food for the cook, some of it from a fish on ice.
	var box := _piece("icebox")
	box.data.items = {"crab": 6, "egg": 6, "pea": 6, "carrot": 6, "wood": 6}
	base._tell(box)
	_rec().open = true
	_rec().owner = Cafe.my_key()
	_rec().wait = 0.0
	cafe.tell(at.sign)
	me().teleport(Vector3(7.6, 1.35, -43.6))
	check(await until(func() -> bool: return cafe.staff.crew.size() == 2, 20.0), "both start work when the sign says open")
	await wait(0.5)
	var actor: NeighbourActor = world.neighbours.actors[cook]
	check(actor.critter.look.wear.top[0] == "cafe_apron", "in an apron")
	var seen := {}
	var steps := [0]
	var stove := _piece("stove")
	var done: bool = await until(func() -> bool:
		steps[0] += 1
		for c: Dictionary in cafe.staff.crew.values():
			if not String(c.act).is_empty():
				seen["%s %s" % [c.job, c.act]] = true
			if not String(c.step).is_empty():
				seen["%s: %s" % [c.job, c.step]] = true
		if stove.data.has("pan") or stove.data.has("pot"):
			seen["stove"] = true
		if _piece("chopping").data.has("board"):
			seen["board"] = true
		return int(_rec().today.guests) >= 2, 200.0)
	check(done, "two guests are cooked for and served with nobody lifting a paw (%d)" % _rec().today.guests)
	check(seen.has("stove") and seen.has("board") and seen.has("cook: chop") and seen.has("cook: heat"), "Fig chops on the board and cooks on the real stove (%s)" % ", ".join(PackedStringArray(seen.keys())))
	check(seen.has("serve carry"), "Tansy carries plates")
	check(int(box.data.items.get("crab", 0)) + int(box.data.items.get("pea", 0)) < 12 and int(_rec().today.food) > 0, "from the icebox, $%d of food" % _rec().today.food)
	check(int(_rec().staff[cook].xp.get("cook", 0)) >= 2 and int(_rec().staff[server].xp.get("serve", 0)) >= 2, "both get better at it")
	for id: int in cafe.left.keys():
		cafe.settle(id)
	var till := Cafe.in_till(_rec())
	check(till > 0 and _rec().share.keys() == [Cafe.my_key()], "$%d in the till, all yours" % till)
	# Talk about work, face to face. A hungry guest in between would come first.
	_rec().wait = 9999.0
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	_empty_paws()
	await _face_actor(server)
	check(me().hands.prompt.contains("Serves here"), "a look says what they do and what they earn (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await _ms(400)
	var talk := world.neighbours.talk
	var work: int = talk.panel.get("picks", []).find_custom(func(r: Dictionary) -> bool: return r.action == "cafe_work")
	check(work >= 0, "you can talk about work")
	if work >= 0:
		talk.answer(work)
		await _ms(400)
		check(talk.panel.line.contains("a day") and talk.panel.picks[0].action == "cafe_thank", "they tell you how it's going (%s)" % talk.panel.line)
		talk.answer(0)
		await _ms(400)
		check(_rec().staff[server].thanked == Clock.day(), "and like to be thanked")
	talk.close()
	# Night: wages, and home to bed.
	var wages: int = CafeStaff.wage(_rec().staff[cook]) + CafeStaff.wage(_rec().staff[server])
	till = Cafe.in_till(_rec())
	Clock.now = (floorf(Clock.now / Clock.DAY) + 0.81) * Clock.DAY
	check(await until(func() -> bool: return cafe.staff.crew.is_empty(), 60.0), "they go home at night")
	await wait(0.6)
	for id: int in cafe.left.keys():
		cafe.settle(id)
	check(int(_rec().today.wages) == mini(wages, till), "wages come out of the till, $%d of $%d" % [_rec().today.wages, wages])
	check(actor.critter.look == NeighbourPeople.outfit("fig") or await until(func() -> bool: return actor.critter.look.wear.get("top", []) == NeighbourPeople.outfit("fig").wear.get("top", []), 2.0), "without the apron")
	# Let somebody go, kindly.
	cafe.staff.let_go(1, server)
	await wait(0.3)
	check(not _rec().staff.has(server) and Save.count(CafeData.TRAY) == 1, "let go with thanks, the tray comes back")
	world.neighbours.homes[cook].leaving = true
	Clock.now = (floorf(Clock.now / Clock.DAY) + 1.2) * Clock.DAY
	await wait(0.8)
	check(_rec().staff.is_empty() and _rec().returns.get(Cookbook.PREP_PAN, 0) == 1, "whoever moves away leaves the pan by the till")


## The other two jobs, and the hand bell in your own paw.
func _helpers() -> void:
	await _hut(0.2)
	await _chalk(["crab_cakes", "salt_sprat"])
	var clear := _move_in(0, "reed")
	var greet := _move_in(1, "kip")
	await wait(0.5)
	for row: Array in [[clear, CafeData.CLOTH, "clear"], [greet, CafeData.BELL, "greet"]]:
		await _hold(row[1])
		await _face_actor(row[0])
		await tap("reel")
		await wait(0.4)
		check(_rec().staff.has(row[0]) and _rec().staff[row[0]].job == row[2], "%s: %s" % [Items.name_of(row[1]), row[2]])
	var rec := _rec()
	rec.open = true
	rec.owner = Cafe.my_key()
	rec.wait = 9999.0
	cafe.tell(at.sign)
	me().teleport(Vector3(7.6, 1.35, -43.6))
	check(await until(func() -> bool: return cafe.staff.crew.size() == 2, 20.0), "both at work")
	check(cafe.staff.call_in(at.sign) < 0.85, "a bell at the door brings people sooner")
	var s := cafe.site(at.sign)
	for n in 2:
		var row: Dictionary = s.places[n]
		var id := cafe.serial()
		cafe.left[id] = {"id": id, "place": at.sign, "key": row.key, "table": row.table, "at": row.plate, "pay": 30, "tip": 4, "by": Cafe.my_key(), "server": Cafe.my_key(), "t": 0.0, "gift": "honey" if n == 0 else "", "who": "pip"}
		cafe._left.rpc(id, cafe.left[id])
	check(await until(func() -> bool: return cafe.left.is_empty(), 60.0), "Reed clears the table")
	check(int(rec.share.get(Cafe.my_key(), 0)) == 68 and rec.returns.get("honey", 0) == 1, "coins in the till, the parcel beside it")
	Save.pack.erase("honey")
	_empty_paws()
	await _look_at(_piece("pass_"), CafePass.TILL, 1.5)
	await tap("pick_piece")
	await wait(0.4)
	check(Save.count("honey") == 1 and rec.returns.is_empty(), "and it's yours")
	# Call a boat, and Kip meets whoever comes.
	await _hold(CafeData.BELL)
	me().teleport(_piece("sign").pos + Vector3(1.2, 0.05, 1.4))
	face(Vector3(0, 1.6, -20))
	await wait(0.3)
	check(me().hands.keys.contains("Ring for a boat"), "a hand bell calls a boat (%s)" % me().hands.keys)
	await tap("reel")
	var v := await _one("rowing", 5.0)
	check(not v.is_empty(), "and one comes")
	if v.is_empty():
		return
	check(await until(func() -> bool: return v.greeted, 60.0), "Kip says hello")
	check(await until(func() -> bool: return v.phase == "waiting", 60.0), "and they sit down")
	cafe.guests.send_everyone_home(at.sign)
	# In the morning Reed is still at home over the water. He comes first and works then.
	var record: Dictionary = world.neighbours.homes[clear]
	cafe.staff._end_shift(clear)
	world.neighbours._is_home(clear)
	await wait(0.2)
	check(not cafe.staff.crew.has(clear), "nobody works from their own doorstep")
	check(await until(func() -> bool: return cafe.staff.crew.has(clear), 120.0) and not record.out, "Reed comes over and is at work")
	check(world.neighbours.actors[clear].position.distance_to(s.sign_piece.pos) < 60.0, "here, not at home")
	# Left out on the water by an older version: home, and over again.
	world.neighbours._set_plan(clear, NeighbourPose.still(Vector3(-26.4, 0.28, -64.3), NeighbourPose.WAIT))
	check(await until(func() -> bool: return record.out or not cafe.staff.crew.has(clear), 20.0), "somebody left out at sea goes home")
	check(await until(func() -> bool: return cafe.staff.crew.has(clear), 120.0), "and rows over to work")


func _ms(n: int) -> void:
	var stamp := Time.get_ticks_msec()
	await until(func() -> bool: return Time.get_ticks_msec() - stamp > n, 8.0)


func _face_actor(home: int) -> void:
	var actor: NeighbourActor = world.neighbours.actors[home]
	for side: Vector3 in [Vector3(1.8, 0, 0.3), Vector3(-1.8, 0, 0.3), Vector3(0.2, 0, 1.8), Vector3(0.2, 0, -1.8)]:
		var spot := actor.position + side
		if world.neighbours.walk.clear_at(Vector3(spot.x, 1.3, spot.z)) and world.isles.open_view(spot + Vector3.UP * 1.35, actor.position + Vector3.UP * 0.8):
			me().teleport(Vector3(spot.x, actor.position.y + 0.05, spot.z))
			break
	for n in 6:
		face(actor.position + Vector3.UP * 0.75)
		await get_tree().physics_frame


## A bigger boat with friends, once people have heard of the place.
func _party() -> void:
	await _hut(0.3)
	await _chalk(["crab_cakes", "garden_soup", "tide_skewers"])
	var rec := _rec()
	rec.hearts = 130.0
	rec.open = true
	rec.wait = 9999.0
	var s := cafe.site(at.sign)
	var free := cafe.guests._free_places(at.sign, s)
	check(cafe.guests._party(at.sign, rec, s, free), "a party sets out")
	check(cafe.boats.size() == 1 and cafe.visits.size() >= 3 and cafe.view._boats.size() == 1, "%d friends in one boat" % cafe.visits.size())
	var tables := {}
	for v: Dictionary in cafe.visits.values():
		tables[v.key.get_slice(":", 0)] = true
	check(tables.size() == 1, "to one table")
	await wait(4.0)
	var rider: NeighbourActor = cafe.view.actors.values()[0]
	var boat: Node3D = cafe.view._boats.values()[0]
	print("  rider ", rider.global_position, " boat ", boat.global_position, " visible ", rider.visible)
	check(rider.global_position.distance_to(boat.global_position) < 1.6 and rider.critter.sitting and not rider._boat.visible, "sitting in it")
	check(await until(func() -> bool: return cafe.visits.values().all(func(v: Dictionary) -> bool: return v.phase == "waiting"), 80.0), "everybody sits and orders")
	var began := Time.get_ticks_usec()
	for n in 400:
		cafe._mind_signs()
		cafe.guests.tick(0.0)
		cafe.staff.tick(0.0)
	var each := (Time.get_ticks_usec() - began) / 400.0
	began = Time.get_ticks_usec()
	for n in 20:
		cafe.site(at.sign).look()
	var look := (Time.get_ticks_usec() - began) / 20.0
	print("  a tick with %d guests takes %.0f us, four times a second. Looking round after building takes %.0f us" % [cafe.visits.size(), each, look])
	check(each < 2500.0 and look < 25000.0, "cheap enough for a big world")
	for v: Dictionary in cafe.visits.values():
		cafe.guests.serve(v, Cookbook.meal(v.dish, 3) if v.phase == "waiting" else "", Cafe.my_key(), Cafe.my_key(), "")
	check(await until(func() -> bool: return cafe.boats.is_empty(), 110.0), "eats, and rows home together")
	check(cafe.visits.is_empty() and rec.served >= 3, "%d served" % rec.served)


## In a glass room under the sea: a helmet, a swim, and up through the pool.
func _under() -> void:
	cafe.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * 8.2
	var f := Fixture.new()
	at = f.reef()
	base.load_state(f.rows)
	base.kitchen.send_to(1)
	me().teleport(Vector3(18.0, Pieces.level_y(-3) + 0.1, -60.0))
	await wait(0.5)
	await _chalk(["crab_cakes"])
	var s := cafe.site(at.sign)
	check(s.under and s.missing(_rec().menu).is_empty() and s.places.size() >= 5, "twelve pods make a place with %d seats (%s)" % [s.places.size(), s.missing(_rec().menu)])
	check(s.places.all(func(r: Dictionary) -> bool: return not s.way_to(base.pieces[r.seat], Vector3(15.86, Pieces.level_y(-3), -63.0)).is_empty()), "every chair can be reached from the pool")
	for r: Dictionary in s.places:
		if s.way_to(base.pieces[r.seat], Vector3(15.86, Pieces.level_y(-3), -63.0)).is_empty():
			print("  no way to ", r.key, " at ", base.pieces[r.seat].pos, " sides ", s.sides(base.pieces[r.seat], Vector3.ZERO))
	check(cafe.guests.shut(s).is_empty(), "guests can get in (%s)" % cafe.guests.shut(s))
	_rec().open = true
	_rec().wait = 0.0
	var v := await _one("rowing", 6.0)
	if v.is_empty():
		check(false, "a guest rows over")
		return
	check(v.way.kind == "swim", "to the water above it")
	check(await until(func() -> bool: return v.phase == "walking", 20.0), "over the side")
	var wet := [false]
	var hat := [false]
	var rock := [""]
	check(await until(func() -> bool:
		var where: Vector3 = NeighbourPose.read(v.plan).at
		if v.phase == "walking":
			var actor: NeighbourActor = cafe.view.actors.get(v.id)
			if actor != null and actor.critter.swimming:
				wet[0] = true
				hat[0] = hat[0] or actor.critter.look.wear.get("hat", [""])[0] == "diving_helmet"
			if world.is_rock(where + Vector3.UP * 0.3):
				rock[0] = "rock at %v" % where
		return v.phase == "reading", 40.0), "comes up inside and reads the board")
	check(wet[0] and hat[0] and String(rock[0]).is_empty(), "swimming down in a round helmet %s" % rock[0])
	check(await until(func() -> bool: return v.phase == "waiting", 40.0), "and sits down to eat")
	var actor: NeighbourActor = cafe.view.actors[v.id]
	check(not actor.critter.swimming and actor.critter.look.wear.get("hat", [""])[0] != "diving_helmet", "dry again, without the helmet")
	cafe.guests.serve(v, Cookbook.meal("crab_cakes", 3), Cafe.my_key(), Cafe.my_key(), "")
	check(await until(func() -> bool: return v.phase == "out", 60.0), "eats, swims up and rows off")


## No pier needed: on the sand, on an island, and on a deck out in the water.
func _elsewhere() -> void:
	Clock.now = Clock.DAY * 8.2
	var spots := {"the home beach": Vector3(9, 0, -22)}
	for n: int in world.isles.sites:
		var site: IsleSite = world.isles.sites[n]
		spots["%s" % IsleStories.PEOPLE[n].isle] = site.home + Vector3(6, 0, 5)
	for name_: String in spots:
		var found := _camp(spots[name_])
		if not found:
			print("  no flat spot at ", name_)
			continue
		await wait(0.4)
		var s := cafe.site(at.sign)
		var why := cafe.guests.shut(s)
		var kinds := {}
		if not s.places.is_empty():
			for way: Dictionary in cafe.ways.of(s, base.pieces[s.places[0].seat], s.layout):
				kinds[way.kind] = true
		if not why.is_empty():
			var seat: Base.Piece = base.pieces[s.places[0].seat] if not s.places.is_empty() else s.sign_piece
			print("  seat ", seat.pos, " sides ", s.sides(seat, Vector3.ZERO), " cell ", world.neighbours.walk.stand(NeighbourRoom.cell_at(seat.pos)), " links ", world.neighbours.walk._from(NeighbourRoom.cell_at(seat.pos)).size())
		check(why.is_empty() and s.places.size() >= 1, "a table on %s: guests come by %s %s" % [name_, ", ".join(PackedStringArray(kinds.keys())), why])
	# A raft of planks off the pier, joined to nothing.
	var f := Fixture.new()
	for x in range(9, 12):
		for z in range(-15, -12):
			f.put("floor", Vector3i(x, 0, z))
	var mid := Vector3(30, 1.3, -42)
	at = {"sign": f.prop("cafe_sign", mid + Vector3(-3.4, 0, -3.6)), "board": f.prop("cafe_board", mid + Vector3(-0.6, 0, -3.6))}
	f.prop("table", mid)
	f.prop("stool", mid + Vector3(-0.43, 0, 0.95))
	f.prop("cafe_pass", mid + Vector3(2.6, 0, 0.4), PI / 2, {})
	f.prop("campfire", mid + Vector3(3.2, 0, 3.2))
	base.load_state(f.rows)
	await wait(0.4)
	var s := cafe.site(at.sign)
	var kinds := {}
	for way: Dictionary in cafe.ways.of(s, base.pieces[s.places[0].seat], s.layout) if not s.places.is_empty() else []:
		kinds[way.kind] = true
	check(kinds.has("deck"), "a deck on its own in the water has its own landing (%s, %s)" % [kinds.keys(), cafe.guests.shut(s)])
	await _chalk(["fish_stew"])
	_rec().open = true
	_rec().wait = 0.0
	me().teleport(mid + Vector3(1.4, 0.1, 2.2))
	var v := await _one("waiting", 80.0)
	check(not v.is_empty(), "and somebody rows up, climbs on and orders")
	_rec().open = false
	cafe.guests.send_everyone_home(at.sign)
	check(await until(func() -> bool: return cafe.visits.is_empty(), 60.0), "and leaves the same way")
	# Fence it in, and the sign says why nobody comes.
	for x in range(9, 12):
		for z in range(-15, -12):
			for d in 4:
				if not base.slots.has(Base.key(Vector3i(x, 0, z) + Pieces.DIRS[d], 0)):
					f.put("wall", Vector3i(x, 0, z), d)
	base.load_state(f.rows)
	await wait(0.3)
	_rec().open = true
	_rec().wait = 0.0
	var told_so := await until(func() -> bool: return String(_rec().shut).contains("find a way"), 8.0)
	check(told_so, "walled in, the sign says guests can't find a way")


## A table by a campfire on open ground, on the first flat bit near `near`.
func _camp(near: Vector3) -> bool:
	for ring in 10:
		for turn in 12:
			var mid := near + Vector3(ring * 1.5, 0, 0).rotated(Vector3.UP, turn * TAU / 12.0)
			mid.y = world.terrain.height(mid.x, mid.z)
			var flat := mid.y > 0.5
			for x: float in [-4.0, 0.0, 4.0]:
				for z: float in [-4.0, 0.0, 4.0]:
					flat = flat and absf(world.terrain.height(mid.x + x, mid.z + z) - mid.y) < 0.75
			if not flat:
				continue
			var f := Fixture.new()
			var down := func(p: Vector3) -> Vector3: return Vector3(mid.x + p.x, world.terrain.height(mid.x + p.x, mid.z + p.z), mid.z + p.z)
			at = {"sign": f.prop("cafe_sign", down.call(Vector3(-3.4, 0, -3.0))), "board": f.prop("cafe_board", down.call(Vector3(-0.8, 0, -3.4)))}
			f.prop("table", down.call(Vector3.ZERO))
			f.prop("stool", down.call(Vector3(-0.43, 0, 0.95)))
			f.prop("cafe_pass", down.call(Vector3(3.2, 0, 0)), PI / 2, {})
			f.prop("campfire", down.call(Vector3(3.0, 0, 3.4)))
			base.load_state(f.rows)
			return true
	return false


## The world keeps it all. What a guest owes isn't lost when the world closes.
func _saves() -> void:
	await _hut(0.2)
	await _chalk(["crab_cakes", "moon_chowder"])
	var rec := _rec()
	rec.name = "Clover's Corner"
	rec.hearts = 77.0
	rec.menu[1].name = "Moon soup"
	rec.open = true
	rec.owner = Cafe.my_key()
	rec.share = {Cafe.my_key(): 40}
	rec.wait = 0.0
	var worker := _move_in(0, "mica")
	await _hold(Cookbook.PREP_PAN)
	await _face_actor(worker)
	await tap("reel")
	await wait(0.3)
	check(rec.staff.has(worker), "Mica cooks here")
	var v := await _one("waiting", 70.0)
	if v.is_empty():
		check(false, "a guest to serve")
		return
	cafe.guests.serve(v, Cookbook.meal(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
	var owed: int = v.bill.pay
	CafePass.put(_piece("pass_"), Cookbook.meal("crab_cakes", 2), -1, Cafe.my_key(), "Hazel")
	base._tell(_piece("pass_"))
	Save.touch()
	world.save_world()
	cafe.reset()
	base.reset()
	world.neighbours.reset()
	world.load_world()
	await wait(0.5)
	rec = _rec()
	check(rec.get("name", "") == "Clover's Corner" and rec.hearts == 77.0 and rec.menu.size() == 2 and rec.menu[1].name == "Moon soup" and rec.open, "name, shells and menu come back")
	check(int(rec.share.get(Cafe.my_key(), 0)) == 40 + owed, "so does what was being eaten, $%d and $%d" % [40, owed])
	check(cafe.visits.is_empty() and cafe.left.is_empty(), "nobody is stuck in a chair")
	check(CafePass.count(_piece("pass_"), "crab_cakes") == 1, "the plate on the pass is still warm")
	check(rec.staff.size() == 1 and rec.staff.values()[0].job == "cook", "and whoever works there still does")
	# A world from before restaurants, and one put back to an earlier day.
	cafe.load_state({})
	check(cafe.earned.is_empty(), "an old world has none")
	Save.cafe_paid[world.isles.world_id] = 300
	cafe.earned = {Cafe.my_key(): 100}
	var money := Save.money
	cafe.pay_out(1)
	await wait(0.2)
	check(Save.money == money and int(cafe.earned[Cafe.my_key()]) == 300, "a world put back a day pays nothing twice")
	cafe.earned[Cafe.my_key()] += 25
	cafe.pay_out(1)
	await wait(0.2)
	check(Save.money == money + 25, "and new money still counts")


# ------------------------------------------------------------------ with a friend

func _signal(what: String, value := "ready") -> void:
	var f := FileAccess.open(_sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(value)
	f.close()
	DirAccess.rename_absolute(_sync.path_join(what + ".tmp"), _sync.path_join(what))


func _seen(what: String) -> bool:
	return FileAccess.file_exists(_sync.path_join(what))


func _await_signal(what: String, seconds := 40.0) -> bool:
	return await until(func() -> bool: return _seen(what), seconds)


## Hazel cooks and Moss serves.
func _host() -> void:
	Net.profile_folder = _sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(PORT)
	var error := Net.host({"port": port, "keep_packs": "server"})
	check(error.is_empty(), "opened a world with server-kept packs")
	if not error.is_empty():
		return
	await _hut(0.3)
	await _chalk(["crab_cakes"])
	var rec := _rec()
	rec.name = "Two Paws"
	rec.wait = 9999.0
	CafePass.put(_piece("pass_"), Cookbook.meal("crab_cakes", 3), 0, Cafe.my_key(), "Hazel")
	CafePass.put(_piece("pass_"), Cookbook.meal("crab_cakes", 3), 0, Cafe.my_key(), "Hazel")
	base._tell(_piece("pass_"))
	cafe.tell(at.sign)
	_signal("ids", JSON.stringify({"sign": at.sign, "board": at.board, "pass_": at.pass_, "stove": at.stove, "table": at.table, "icebox": at.icebox}))
	_signal("port", str(port))
	check(await until(func() -> bool: return world.players.size() == 2, 30.0), "a friend joined")
	check(await _await_signal("opened"), "the friend turned the sign")
	check(rec.open, "and it's open here too")
	rec.wait = 0.0
	var v := await _one("waiting", 80.0)
	if v.is_empty():
		check(false, "a guest came")
		_signal("failed")
		return
	rec.wait = 9999.0
	_signal("waiting", str(v.id))
	check(await until(func() -> bool: return v.phase == "eating", 40.0), "the friend serves them")
	check(v.server != Cafe.my_key() and v.bill.by == Cafe.my_key(), "the plate was mine, the serving was theirs")
	var shells := Cafe.shells(rec)
	check(await _await_signal("cleared"), "the friend clears the table")
	var other: String = v.server
	check(int(rec.share.get(Cafe.my_key(), 0)) == CafeMenu.price("crab_cakes", 1, 3, shells) and int(rec.share.get(other, 0)) > 0, "the price is for the cook, $%d, the tip for who served, $%d" % [rec.share.get(Cafe.my_key(), 0), rec.share.get(other, 0)])
	_signal("shared", str(int(rec.share.get(other, 0))))
	check(await _await_signal("paid"), "the friend took their part")
	check(not rec.share.has(other) and rec.share.has(Cafe.my_key()), "mine is still there")
	check(await _await_signal("left", 30.0) and await until(func() -> bool: return world.players.size() == 1, 10.0), "the friend leaves")
	check(cafe.earned.has(other), "and what they had is remembered")
	check(await _await_signal("back", 40.0), "and comes back")
	_signal("done")
	await _await_signal("guest_done", 20.0)


func _guest() -> void:
	Save.player_name = "Moss"
	if not await _await_signal("port", 40.0):
		check(false, "the host never opened")
		return
	at = JSON.parse_string(FileAccess.get_file_as_string(_sync.path_join("ids")))
	for key: String in at:
		at[key] = int(at[key])
	var address := "127.0.0.1:" + FileAccess.get_file_as_string(_sync.path_join("port"))
	check(Net.join(address).is_empty(), "joining")
	check(await _synced(), "the restaurant is there, with its name and its menu")
	Controls.set_menu_open(false)
	check(CafePass.count(_piece("pass_"), "crab_cakes") == 2, "two plates on the pass")
	# Out of reach nothing happens.
	me().teleport(Vector3(0, 1.35, -56))
	await wait(0.4)
	cafe.ask(at.sign, "open")
	await wait(0.6)
	check(not _rec().open, "the sign can't be turned from the end of the pier")
	me().teleport(_piece("sign").pos + Vector3(0, 0.05, 1.6))
	await wait(0.5)
	face(_piece("sign").node.to_global(CafeLooks.SIGN_FACE))
	await wait(0.2)
	await tap("interact")
	check(await until(func() -> bool: return _rec().open, 5.0), "but from in front of it (%s)" % me().hands.prompt.replace("\n", " / "))
	_signal("opened")
	if not await _await_signal("waiting", 90.0):
		check(false, "nobody came")
		return
	var id := FileAccess.get_file_as_string(_sync.path_join("waiting")).to_int()
	check(await until(func() -> bool: return cafe.visits.has(id) and cafe.visits[id].phase == "waiting", 5.0) and cafe.view.actors.has(id) and cafe.view._bubbles.has(id), "the guest sits here too, with a picture of what they'd like")
	await _look_at(_piece("pass_"), CafePass.SPOTS[0], 1.5)
	await wait(0.4)
	await _look_at(_piece("pass_"), CafePass.SPOTS[0], 1.5)
	await tap("interact")
	var meal := Cookbook.meal("crab_cakes", 3)
	check(await until(func() -> bool: return Save.count(meal) == 1 and me().held_item == meal, 5.0), "a plate off the pass (%s)" % me().hands.prompt.replace("\n", " / "))
	await wait(0.3)
	await _before(cafe.visits[id])
	await wait(0.4)
	await _before(cafe.visits[id])
	await tap("reel")
	check(await until(func() -> bool: return cafe.visits.has(id) and cafe.visits[id].phase == "eating", 5.0) and Save.count(meal) == 0, "set down in front of them")
	# The same request again: a copy of the last one, as after a bad line.
	var last: Dictionary = {"seq": base.kitchen._next - 1}
	base.kitchen._exchange.rpc_id(1, at.sign, "serve", "guest", meal, id, last.seq, "ab".repeat(12), {})
	check(await until(func() -> bool: return cafe.left.values().any(func(r: Dictionary) -> bool: return int(r.pay) > 0), 60.0), "coins on the table")
	var row: Dictionary = cafe.left.values()[0]
	await _before_at(row.at)
	await wait(0.4)
	await _before_at(row.at)
	await tap("interact")
	check(await until(func() -> bool: return not cafe.left.has(row.id) or int(cafe.left[row.id].pay) == 0, 5.0), "cleared")
	check(int(Save.cafe_served) == 1, "one served")
	_signal("cleared")
	if not await _await_signal("shared"):
		return
	var tip := FileAccess.get_file_as_string(_sync.path_join("shared")).to_int()
	var money := Save.money
	await wait(0.4)
	await _look_at(_piece("pass_"), CafePass.TILL, 1.5)
	await wait(0.4)
	check(me().hands.prompt.begins_with("E  Take $%d" % tip), "the till knows my part (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return Save.money == money + tip, 5.0), "the tip is mine, $%d" % tip)
	_signal("paid")
	await wait(0.6)
	await Net.leave_gracefully()
	_signal("left")
	await wait(0.6)
	check(Net.join(address).is_empty(), "joining again")
	check(await _synced(), "everything is still there")
	await wait(0.8)
	check(Save.money == money + tip, "and nothing is paid twice ($%d)" % (Save.money - money))
	_signal("back")
	await _await_signal("done", 20.0)
	_signal("guest_done")


func _synced() -> bool:
	return await until(func() -> bool:
		return is_instance_valid(me()) and base.kitchen._next > 0 and base.pieces.has(at.sign) and _rec().get("name", "") == "Two Paws" and _rec().menu.size() == 1, 25.0)


## Not a test: what a day brings in, for the table in the docs. --part=econ, and ECON="five shells" for one of them.
func _econ() -> void:
	for plan: Array in [["first day, only grilled fish", 0.0, 1, ["grilled_fish"]], ["new place, friendly", 0.0, 0], ["new place, fair", 0.0, 1], ["two shells, fair", 50.0, 1], ["five shells, fair", 500.0, 1], ["five shells, fancy", 500.0, 2]]:
		if not OS.get_environment("ECON").is_empty() and OS.get_environment("ECON") not in plan[0]:
			continue
		await _hut(0.04, 8.0, false)
		var rec := _rec()
		rec.hearts = plan[1]
		rec.menu = [{"dish": "salt_sprat", "name": "", "price": plan[2]}, {"dish": "crab_cakes", "name": "", "price": plan[2]}, {"dish": "tide_skewers", "name": "", "price": plan[2]}, {"dish": "grump_hash", "name": "", "price": plan[2]}]
		if plan.size() > 3:
			rec.menu = plan[3].map(func(dish: String) -> Dictionary: return {"dish": dish, "name": "", "price": plan[2]})
		rec.open = true
		rec.wait = 1.0
		rec.owner = Cafe.my_key()
		me().teleport(Vector3(7.6, 1.35, -43.6))
		var worth := [0]
		var stop := Clock.DAY * 8.79
		await until(func() -> bool:
			for v: Dictionary in cafe.visits.values():
				if v.phase == "waiting" and v.wait > 14.0:          # one pair of paws, not hurrying
					worth[0] += CafeMenu.worth(v.dish)
					cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
			for id: int in cafe.left.keys():
				if cafe.left[id].t > 6.0:
					cafe.settle(id)
			return Clock.now > stop, 900.0)
		var t: Dictionary = rec.today
		# A minute of the whole day, night and all, like the 14 minutes somebody plays through.
		var minutes := Clock.DAY / 60.0
		var all := int(t["in"]) + int(t.tips)
		print("  ECON %s: %d guests, $%d in, $%d tips, $%d of ingredients at shop prices. $%.0f a minute with your own, $%.0f with bought ones" % [plan[0], t.guests, t["in"], t.tips, worth[0], all / minutes, (all - worth[0]) / minutes])


## Nor is this: what a rod brings in, to compare. --part=fishing
func _fishing() -> void:
	Save.gear.box = 3
	base.load_state([])
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -59))
	await wait(0.5)
	# Line step, depth, glow bait: each depth with the shortest line that reaches it.
	for plan: Array in [[0, 4.0, false], [1, 18.0, false], [1, 28.0, false], [2, 42.0, true], [2, 55.0, true]]:
		Save.line_level = plan[0]
		Save.glow_bait = 20
		me().angler.want_glow = plan[2]
		Save.bag.clear()
		var began := Engine.get_physics_frames()
		for i in 10:
			world.lurker.mode = Lurker.Mode.LEAVE
			world.lurker._timer = 999.0
			me().yaw = randf_range(-0.4, 0.4)
			me().pitch = -0.02
			if await cast_to(0.93, plan[1]):
				await fish_once(60.0)
		var minutes := (Engine.get_physics_frames() - began) / 3600.0
		print("  FISH hook at %d m: %d caught, $%d in %.1f minutes, $%.0f a minute" % [plan[1], Save.bag.size(), Save.bag_value(), minutes, Save.bag_value() / minutes])


## A whole day run by neighbours while you're away on an island. --part=away
func _away() -> void:
	await _hut(0.05, 8.0)
	var rec := _rec()
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "garden_soup", "name": "", "price": 1}, {"dish": "tide_skewers", "name": "", "price": 1}]
	rec.hearts = 50.0
	rec.owner = Cafe.my_key()
	var crew := {_move_in(0, "fig"): ["cook", Cookbook.PREP_PAN], _move_in(1, "brisk"): ["serve", CafeData.TRAY]}
	for home: int in crew:
		rec.staff[home] = {"who": world.neighbours.homes[home].who, "job": crew[home][0], "tool": crew[home][1], "xp": {crew[home][0]: 30}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}
	_piece("icebox").data.items = {"crab": 40, "egg": 40, "pea": 40, "carrot": 40, "shrimp": 40, "tomato": 40, "wood": 60}
	rec.open = true
	rec.wait = 1.0
	var isle: IsleSite = world.isles.sites.values()[0]
	me().teleport(isle.home + Vector3(3, 1.0, 3))
	await wait(1.0)
	check(me().global_position.distance_to(_piece("sign").pos) > 70.0, "you're %.0f m away" % me().global_position.distance_to(_piece("sign").pos))
	await until(func() -> bool: return Clock.now > Clock.DAY * 8.83, 900.0)
	var t: Dictionary = rec.last if not rec.last.is_empty() else rec.today
	print("  AWAY %d guests, $%d in, $%d tips, $%d wages, $%d of food, $%d in the till" % [t.guests, t["in"], t.tips, t.wages, t.food, Cafe.in_till(rec)])
	check(int(t.guests) >= 5 and int(t.wages) > 0 and Cafe.in_till(rec) > 100, "the place ran by itself")


# ------------------------------------------------------------------ where guests may sit

## A dining room with the sign, a bedroom with a table of its own behind the wall, a table out on
## the terrace: only the dining room is for guests, until somebody paints more squares from above.
func _squares() -> void:
	var f := Fixture.new()
	for x in range(1, 7):
		for z in range(-16, -10):
			f.put("floor", Vector3i(x, 0, z))
	for x in range(1, 5):                     # rooms from x 1 to 4, z -16 to -13. The rest is terrace
		for z in range(-16, -12):
			f.put("roof", Vector3i(x, 1, z))
	for x in range(1, 5):
		f.put("wall", Vector3i(x, 0, -16), 3)
		f.put("door" if x == 2 else "wall", Vector3i(x, 0, -13), 1)
	for z in range(-16, -12):
		f.put("wall", Vector3i(1, 0, z), 2)
		f.put("wall", Vector3i(4, 0, z), 0)
		f.put("door" if z == -15 else "wall", Vector3i(2, 0, z), 0)
	base.load_state(f.rows)
	base.kitchen.send_to(1)
	Clock.now = Clock.DAY * 7.12
	Ideas.grant("cafe")
	await wait(0.3)
	var spots: Dictionary = {"dining": Vector3(3.5, 1.3, -47.5), "bedroom": Vector3(12.0, 1.3, -45.0), "terrace": Vector3(9.0, 1.3, -33.0)}
	var tables := {}
	for room: String in spots:
		tables[room] = (await _put("table", spots[room])).id
		await _put("stool", spots[room] + Vector3(0, 0, 0.95))
	var sign := await _put("cafe_sign", Vector3(3.5, 1.3, -40.0))
	if sign == null:
		return
	at = {"sign": sign.id}
	await wait(0.4)
	var used := func() -> Array:
		var rooms: Array = tables.keys().filter(func(r: String) -> bool: return cafe.site(at.sign) != null and cafe.site(at.sign).places.any(func(p: Dictionary) -> bool: return p.table == tables[r]))
		return rooms
	check(used.call() == ["dining"], "guests keep to the room the sign stands in (%s)" % [used.call()])
	check(cafe.place_of(base.pieces[tables.bedroom]) == 0, "the table by the bed isn't the restaurant's")

	# The line on the floor.
	var line: CafeLine = cafe.view.get_node("Line")
	_empty_paws()
	await _look_at(sign, Vector3(0, 1.4, 0))
	check(await until(func() -> bool: return line.visible, 2.0) and line._dots.multimesh.instance_count > 20, "looking at the sign shows the line, %d dots" % line._dots.multimesh.instance_count)
	check(line._rings.multimesh.instance_count == 1, "and a ring for every seat (%d)" % line._rings.multimesh.instance_count)
	var inside := true
	for one: Transform3D in CafeLine.dots(world, cafe.area(sign)):
		var p := one.origin
		inside = inside and p.x > 1.4 and p.x < 7.6 and p.z > -49.6 and p.z < -37.4 and absf(p.y - 1.33) < 0.02
	check(inside and line._dots.multimesh.instance_count == 60, "it runs along the walls of that room, on the floor")
	face(me().eye() + Vector3(0, 3, 0.2))
	check(await until(func() -> bool: return not line.visible, 3.0), "and goes when nobody looks")

	# From above, with a real mouse.
	await _look_at(sign, Vector3(0, 1.4, 0))
	check(me().hands.prompt.contains("Expand it") or me().hands.prompt.contains("Put a campfire"), "first things first at the sign (%s)" % me().hands.prompt.replace("\n", " / "))
	_rec().menu.append({"dish": "crab_cakes", "name": "", "price": 1})
	cafe.tell(sign.id)
	await wait(0.4)
	check(me().hands.prompt.contains("1 seat for guests. 2 tables nearby aren't used yet\nR  Expand it"), "how many seats, what's left out, and the key (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("turn")
	await wait(0.4)
	check(main.hud.panels.kind == CafeGrow.KIND, "R says how it grows")
	var what := CafeGrow.rows(world.cafe, main.hud.panels.id)
	check(what.size() >= 8 and what.any(func(row: Array) -> bool: return row[3] == CafeGrow.EARN and row[0] == "cafe_tank") and what.all(func(row: Array) -> bool: return not String(row[4]).is_empty() and (row[3] != CafeGrow.BUY or not Ideas.has(row[5]))), "each thing says whether one makes, buys or earns it (%s)" % [what.map(func(row: Array) -> String: return "%s: %s" % [row[1], row[4]])])
	main.hud.panels.open(CafePlan.KIND, main.hud.panels.id)
	check(main.hud.panels.kind == CafePlan.KIND, "and the seats are on the page beside it")
	var plans: Array = main.hud.panels.find_children("*", "CafePlan", true, false)
	if plans.is_empty():
		check(false, "the picture from above")
		return
	var plan: CafePlan = plans[0]
	check(plan.cell_under(plan.to_screen(12.0, -45.0)) == NeighbourRoom.cell_at(spots.bedroom), "a square on the picture is that square of floor")
	await _press_on(plan, spots.bedroom)
	check(await until(func() -> bool: return used.call() == ["dining", "bedroom"], 2.0), "a click on the bedroom floor lets guests in (%s)" % [used.call()])
	await _press_on(plan, spots.dining)
	check(await until(func() -> bool: return used.call() == ["bedroom"], 2.0), "a click on a square that counts takes it away (%s)" % [used.call()])
	await _press_on(plan, spots.terrace)
	check(await until(func() -> bool: return used.call() == ["bedroom", "terrace"], 2.0), "outside works too (%s)" % [used.call()])
	var kept: Array = _rec().tiles.duplicate()
	plan.start_over()
	check(await until(func() -> bool: return used.call() == ["dining"], 2.0) and _rec().tiles.is_empty(), "and one button puts it back to the room")
	main.hud.panels.close()
	await wait(0.3)
	await _ask(sign.id, "tiles", {"cells": [Vector3i(40, 0, -15)]})
	check(_rec().tiles.is_empty() and said.has("That's too far from the sign"), "not on the other side of the bay")

	# It's kept with the world, and somebody who sits where it's taken away finds another place.
	await _ask(sign.id, "tiles", {"cells": kept})
	var state: Dictionary = bytes_to_var(var_to_bytes(cafe.save_state()))
	cafe.load_state(state)
	check(kept.size() > 5 and kept.all(func(c: Vector3i) -> bool: return _rec().tiles.has(c)), "painted squares are saved")
	await _ask(sign.id, "tiles", {"cells": []})
	base.take_down(tables.dining)
	await wait(0.4)
	check(used.call().is_empty(), "with no table in the room there's no seat, not in the bedroom either")

	# A sign outside by the door is for the room behind it, unless there's a table outside.
	base.take_down(sign.id)
	base.take_down(tables.terrace)
	tables.dining = (await _put("table", spots.dining)).id
	sign = await _put("cafe_sign", Vector3(4.5, 1.3, -36.4))
	at = {"sign": sign.id}
	await wait(0.4)
	check(used.call() == ["dining"], "a sign outside by the door is for the room behind it (%s)" % [used.call()])
	tables.terrace = (await _put("table", spots.terrace)).id
	await wait(0.4)
	check(used.call() == ["terrace"], "with a table out there it's the terrace (%s)" % [used.call()])


func _press_on(plan: CafePlan, spot: Vector3) -> void:
	var there := plan.get_global_transform_with_canvas() * plan.to_screen(spot.x, spot.z)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = there
		e.global_position = there
		plan.get_viewport().push_input(e, true)
		await get_tree().process_frame
	await wait(0.3)
