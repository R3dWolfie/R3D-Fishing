extends Bot
## tools/test.sh table: catch of the day, dishes of your own and the nutshell belt. Alone it goes
## through each with real keys, with --coop a host and a guest share a kitchen and a world's
## cookbook, and the guest tries a few tricks. --part=name runs one part.

const Fixture := preload("res://tests/table_fixture.gd")
const PORT := 24931

var cafe: Cafe
var base: Base
var at := {}
var said: Array[String] = []
var spoken: Array[String] = []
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
	cafe.spoke.connect(func(_visit: int, words: String) -> void: spoken.append(words))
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
			for part: String in ["fresh", "mixes", "own", "tarts", "modded", "belt", "day", "lines", "regulars", "tokens", "asking", "party", "plain_party", "broken_party", "econ", "econ_away", "econ_party"]:
				if _part == part or _part.is_empty() and not part.begins_with("econ"):
					print("-- ", part)
					await call("_" + part)
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


# ------------------------------------------------------------------ helpers

func _hut(part := 0.12, day := 7.0, help := false, plan := "hut") -> void:
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	cafe.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * (day + part)
	var f := Fixture.new()
	at = f.call(plan, help)
	base.load_state(f.rows)
	base.kitchen.send_to(1)
	me().teleport(Vector3(7.6, 1.35, -43.6))
	await wait(0.4)
	_rec().wait = 9999.0
	_rec().open = true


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


func _look_at(p: Base.Piece, local: Vector3, back := 1.7, side := 1.0) -> void:
	var spot := p.node.to_global(Vector3(local.x * 0.5, 0, side * back))
	me().teleport(Vector3(spot.x, p.pos.y + 0.05, spot.z))
	face(p.node.to_global(local))
	await wait(0.16)
	face(p.node.to_global(local))
	await wait(0.05)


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


## Somebody already in their chair, waiting for a dish.
func _sit(who: String, n: int, dish: String) -> Dictionary:
	var s := cafe.site(at.sign)
	var row: Dictionary = s.places[n]
	var v: Dictionary = cafe.guests._new_visit(at.sign, who, row)
	# Beside the chair is where they got to on foot, and where they get up again.
	var beside := s.beside(s.piece(row.seat), row.rest)
	var foot: Vector3 = beside if beside.is_finite() else row.rest
	v.way = {"kind": "foot", "land": foot}
	var plan := NeighbourPose.still(foot, NeighbourPose.SIT, row.seat, row.face)
	plan["rest"] = row.rest
	v.dish = dish
	v.asked = Clock.now
	cafe.guests._go(v, "waiting", plan)
	return v


func _words() -> String:
	return (me().hands.prompt + " | " + me().hands.keys).replace("\n", " / ")


## The host says somebody landed this kind.
func _land(kind: String, n := 1, peer := 1) -> void:
	for i in n:
		cafe.caught.landed(peer, FishDB.ids().find(kind))


# ------------------------------------------------------------------ 1. catch of the day

func _fresh() -> void:
	await _hut()
	var fresh := cafe.caught
	var rec := _rec()
	rec.menu = [{"dish": "salt_sprat", "name": "", "price": 1}, {"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "grilled_fish", "name": "", "price": 1}]
	cafe.tell(at.sign)
	check(fresh.left("salt_sprat") == 0 and fresh.said("salt_sprat").is_empty(), "nobody has caught anything yet")
	# A fish on a real rod.
	cafe.reset()
	world.neighbours.reset()
	base.load_state([])
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -59))
	await wait(0.5)
	Save.gear.box = 3
	for i in 6:
		me().yaw = randf_range(-0.4, 0.4)
		me().pitch = -0.02
		if await cast_to(0.93, 4.0):
			await fish_once(60.0)
		if not fresh.caught.is_empty():
			break
	var all := 0
	for kind: String in fresh.caught:
		all += fresh.caught[kind].size()
	check(all == Save.bag.size() and all >= 1, "a fish landed with a rod is remembered (%s, in the box %s)" % [fresh.caught, Save.bag])
	var twain := FishDB.ids().find("twain")
	var had: int = fresh.caught.get("twain", []).size()
	world.shoal._halves[1] = [twain, Clock.now]
	world.shoal._two_of_it.rpc_id(1)
	world.shoal._two_of_it.rpc_id(1)
	check(fresh.caught.get("twain", []).size() == had + 1, "one landed in two halves is two fresh ones, and only once")
	Save.bag.clear()
	await _hut()
	rec = _rec()
	rec.menu = [{"dish": "salt_sprat", "name": "", "price": 1}, {"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "grilled_fish", "name": "", "price": 1}]
	_land("sprat", 2)
	await wait(0.4)
	check(fresh.left("salt_sprat") == 2 and fresh.left("crab_cakes") == 0 and fresh.left("grilled_fish") == 2, "two sprats: two plates of sprat, or of any fish")
	check(fresh.said("salt_sprat") == "caught by Hazel today", "by name (%s)" % fresh.said("salt_sprat"))
	# On the pass.
	var p := _piece("pass_")
	for i in 3:
		CafePass.put(p, Cookbook.meal("salt_sprat", 3), 1, Cafe.my_key(), "Hazel")
	CafePass.put(p, Cookbook.meal("crab_cakes", 3), 2, Cafe.my_key(), "Hazel")
	base._tell(p)
	_empty_paws()
	await _look_at(p, CafePass.SPOTS[1], 1.5)
	check(_words().contains("Caught by Hazel today"), "a plate on the pass says it (%s)" % _words())
	await _look_at(p, CafePass.SPOTS[2], 1.5)
	check(not _words().contains("aught by"), "crab cakes don't (%s)" % _words())
	await wait(0.4)
	check(p.node.find_children("Fresh", "MeshInstance3D", true, false).size() == 1, "one stack sparkles")
	# On the board, by itself.
	await wait(0.3)
	await _look_at(_piece("board"), Vector3(0, CafeLooks.LINE_TOP, 0.1), 1.6)
	# Today everybody asks for butterbellies, so sprats are fresh and no more. See ShopDay.
	check(_words().contains("Caught by Hazel today. 2 plates of it") and not _words().contains("Catch of the day"), "the board has a hook beside it (%s)" % _words())
	# Three guests, two fish.
	var full := CafeMenu.price("salt_sprat", 1, 3, Cafe.shells(_rec()))
	var paid: Array = []
	var asked := 0
	for i in 3:
		var v := _sit(["oskar", "pip", "ida"][i], i, "salt_sprat")
		await wait(0.3)
		await _hold(Cookbook.meal("salt_sprat", 3))
		await _before(v)
		if i == 0:
			check(_words().contains("Serve Oskar") and _words().contains("Caught by Hazel today"), "in the paws too (%s)" % _words())
		await tap("reel")
		await wait(0.3)
		paid.append(v.bill.pay if v.has("bill") else -1)
		asked += int(not String(v.get("fresh", "")).is_empty())
		if i == 0:
			await _before(v)
			check(_words().contains("caught by Hazel today"), "and in front of the guest (%s)" % _words())
			check(await until(func() -> bool: return said.any(func(l: String) -> bool: return l == "Oskar asks who caught it. You did"), 4.0), "they ask who caught it")
	check(paid == [full + roundi(full / 3.0), full + roundi(full / 3.0), full] and asked == 2, "as many plates as fish pay a third more, then it's an ordinary dish (%s)" % str(paid))
	check(fresh.left("salt_sprat") == 0 and fresh.caught.is_empty(), "and none is left")
	# Whoever caught it is away: their name comes from the plate.
	fresh.caught = {"moonjaw": [["Moss", Clock.day(), false]]}
	var v := _sit("juno", 4, "moon_chowder")
	cafe.guests.serve(v, Cookbook.meal("moon_chowder", 3), "", Cafe.my_key(), "")
	check(await until(func() -> bool: return fresh.find_child("Caught*", false, false) != null, 4.0), "a friend's name floats up")
	# The day ends, but what bites at night is for tomorrow.
	for one: Dictionary in cafe.visits.values():
		cafe.guests._drop(one)
	_land("sprat")
	Clock.now = Clock.DAY * 7.8
	_land("butterbelly")
	await wait(0.4)
	Clock.now = Clock.DAY * 8.1
	await wait(0.6)
	check(not fresh.caught.has("sprat") and fresh.left("ice_plate") == 1 and fresh.said("ice_plate") == "caught by Hazel last night", "yesterday's fish is only fish, last night's is for today (%s)" % str(fresh.caught))
	# Saved with the world.
	var kept: Dictionary = bytes_to_var(var_to_bytes(cafe.save_state()))
	fresh.reset()
	cafe.load_state(kept)
	check(fresh.left("ice_plate") == 1 and fresh._peer_of("Hazel") == 1, "and it's remembered when the world is closed")
	var lines := true
	for line: String in CafeFresh.ASKS:
		for who: String in ["oskar", "juno", "barnaby", "minnow", "pip"]:
			lines = lines and not Talk.phrase(line, CafePeople.look(who)).skimmed
	check(lines, "what they say is short enough to hear")


# ------------------------------------------------------------------ 2. dishes of your own

func _all_foods() -> Array:
	return OwnDish.FOOD.keys() + FishDB.ids().map(func(id: String) -> String: return "catch:" + id)


## The rules alone: what is a dish, what it's called, how it tastes, what it's worth, how it looks.
func _mixes() -> void:
	OwnDish.pages.clear()
	var a := OwnDish.key_for("pan", ["lemon", "crab", "honey"])
	check(a == OwnDish.key_for("pan", ["honey", "lemon", "crab"]) and a == "own_f.crab.honey.lemon", "the same things in any order are the same dish (%s)" % a)
	check(OwnDish.key_for("pan", ["lavender_honey", "crab", "lemon"]) == a, "any honey is honey")
	check(OwnDish.key_for("pan", ["crab"]).is_empty() and OwnDish.key_for("pan", ["crab", "crab", "crab", "crab", "crab"]).is_empty() and OwnDish.key_for("pan", ["crab", "stone"]).is_empty() and OwnDish.key_for("pan", ["crab", "flour"]).is_empty() and OwnDish.key_for("kiln", ["crab", "egg"]).is_empty(),
		"two to four things, all of them food, flour only in a bowl")
	var as_food := func(ids: Array) -> Array: return ids.map(func(id: String) -> Dictionary: return {"id": id, "cut": true})
	check(Cookbook.pick("pan", as_food.call(["crab", "egg"])) == "crab_cakes" and Cookbook.pick("pan", as_food.call(["egg"])) == "mixed_pan" and Cookbook.pick("pot", as_food.call(["crab", "egg"])) == "own_s.crab.egg", "recipes stay recipes, and one thing alone a mixed pan")
	var bad := ["own_f.crab", "own_f.lemon.crab", "own_f.crab.stone", "own_x.crab.lemon", "own_f.crab.lemon.", "own_f..crab", "own_f.CRAB.lemon", "own_f.crab.flour", "own_f.crab.crab.crab.crab.crab", "own_f.crab.lavender_honey", "own_f.#abcdef.crab", "own_f.~nofish.crab", "own_", "own_f." + "a".repeat(60)]
	check(bad.all(func(key: String) -> bool: return not OwnDish.is_key(key) and not OwnDish.learn("meal_%s_3" % key) and not Items.LIST.has("meal_%s_3" % key)), "made up names are nothing")
	check(not OwnDish.learn("meal_own_f.crab.lemon_4") and not OwnDish.learn(7) and not OwnDish.learn("meal_own_f.crab.lemon_33"), "and neither are four stars")
	Items.LIST.erase("meal_own_f.apple.crab_2")
	check(Present.known("meal_own_f.apple.crab_2") and Items.LIST["meal_own_f.apple.crab_2"].stars == 2, "a dish from anywhere says itself what it is")
	var foods := _all_foods()
	var names := {}
	var long: Array = []
	var twice := 0
	var wrong := 0
	var dear := 0
	var count := 0
	for i in foods.size():
		for j in range(i, foods.size()):
			for from: String in ["pan", "pot", "oven", "slab"]:
				for more: Array in [[], ["lemon"], ["honey", "kale"]]:
					var key := OwnDish.key_for(from, [foods[i], foods[j]] + more)
					if key.is_empty():
						continue
					count += 1
					var it := OwnDish.row(key)
					if it.is_empty() or it[2].size() != 2 + more.size() or OwnDish.key_for(from, it[2]) != key or Cookbook.meal(key, 3).length() > 64 or OwnDish.tin(key).length() > 64:
						wrong += 1
					if it[0].length() > OwnDish.NAME_MOST or it[0].length() < 6:
						long.append(it[0])
					if more.is_empty():
						twice += int(names.has(it[0]))
						names[it[0]] = key
					var sum := 0
					for id: String in it[2]:
						sum += CafeMenu.value_of(id)
					if CafeMenu.price(key, 1, 3) > sum + 28 or CafeMenu.price(key, 1, 1) < 16:
						dear += 1
	check(wrong == 0 and count > 5000, "%d mixes keep what's in them" % count)
	check(long.is_empty(), "every one has a name that fits on a board %s" % str(long.slice(0, 4)))
	check(twice * 60 < names.size(), "and nearly every pair its own (%d of %d shared)" % [twice, names.size() + twice])
	check(dear == 0, "none is worth more than what's in it and the work")
	print("NOTE  names: ", ", ".join(PackedStringArray(range(8).map(func(n: int) -> String: return names.keys()[(n * 397 + 31) % names.size()]))))
	check(CafeMenu.worth(OwnDish.key_for("pan", ["catch:moonjaw", "catch:moonjaw", "catch:moonjaw", "catch:moonjaw"])) == CafeMenu.value_of("catch:moonjaw") + OwnDish.REST, "four dear fish on one plate are mostly a pile")
	var like := func(ids: Array) -> int: return OwnDish.harmony(ids)
	check(like.call(["mussel", "lemon", "potato"]) == 3 and like.call(["crab", "lemon"]) == 2 and like.call(["potato", "egg"]) == 1 and like.call(["catch:sprat", "honey"]) == 0 and like.call(["kale", "chocolate"]) == 0, "some go together, some are odd")
	check(OwnDish.missing("own_f.crab.potato") == "lemon", "a guest can say what's missing (%s)" % OwnDish.missing("own_f.crab.potato"))
	var lines: Array = OwnDish.SINGS + OwnDish.ODD + OwnDish.GOOD + OwnDish.HINTS.values()
	for from: String in ["own_f.crab.potato", "own_f.egg.pea", "own_f.pumpkin.radish", "own_s.kale.pumpkin", "own_f.carrot.pea", "own_c.cherry.pea"]:
		lines.append(OwnDish.remark(from, 1))
	var deaf: Array = lines.filter(func(line: String) -> bool: return ["oskar", "juno", "barnaby", "minnow", "pip"].any(func(who: String) -> bool: return Talk.phrase(line, CafePeople.look(who)).skimmed))
	check(deaf.is_empty(), "nothing a guest says about them is too long to hear %s" % str(deaf))
	# Every single thing has a shape, on every kind of plate, and stays on it.
	var off: Array = []
	for id: String in foods:
		for from: String in ["pan", "pot", "oven", "slab"]:
			var key := OwnDish.key_for(from, [id, "egg" if id != "egg" else "kale", "potato"])
			if key.is_empty():
				continue
			var box := OwnDishLooks.food(key).get_aabb()
			if box.size.length() < 0.3 or maxf(box.size.x, box.size.z) > 0.98 or box.end.y > 0.40 or box.position.y < 0.0:
				off.append("%s %s" % [key, box])
	check(off.is_empty(), "%d foods lie on their plate %s" % [foods.size(), str(off.slice(0, 5))])


func _stove_do(lane: Vector3, item: String) -> void:
	await _hold(item)
	await _look_at(_piece("stove"), lane, 1.55)
	await tap("reel")
	await wait(0.25)


func _cook(lane: String, items: Array) -> String:
	var stove := _piece("stove")
	var pos := KitchenRules.PAN if lane == "pan" else KitchenRules.POT + Vector3.UP * 0.12
	if float(stove.data.get("fire_until", 0.0)) - Clock.now < 30.0:
		KitchenRules.refuel(stove, "charcoal")
		base._tell(stove)
	for item: String in items:
		await _stove_do(pos, item)
	var v := KitchenRules.get_vessel(stove, lane)
	if v.get("food", []).size() != items.size():
		check(false, "%s went in the %s (%s)" % [str(items), lane, _words()])
		return ""
	_empty_paws()
	Clock.now += 3.6
	if lane == "pan":
		v.flip_heat = KitchenRules.age(stove, v)
		v.flip_at = Clock.now
	else:
		v.turns = 3
		v.stir_heat = KitchenRules.age(stove, v) + 9.0
		v.caught = 0.0
	base._tell(stove)
	Clock.now += 3.4 if lane == "pan" else 9.9
	await _look_at(stove, pos, 1.55)
	await tap("interact")
	await wait(0.4)
	return me().held_item


## Thrown in a pan, named, written down, on the menu, eaten, and cooked again.
func _own() -> void:
	await _hut()
	var own := base.kitchen.own
	own.reset()
	said.clear()
	_rec().hearts = 60.0
	var item := await _cook("pan", ["chopped_crab", "lemon", "chocolate"])
	var key := OwnDish.key_in(item)
	check(key == "own_f.chocolate.crab.lemon" and Items.LIST[item].stars == 3 and Save.count(item) == 1, "crab, lemon and chocolate from a pan (%s, %s)" % [item, Items.name_of(item) if Items.LIST.has(item) else ""])
	check(OwnDish.pages.has(key) and OwnDish.pages[key].by == "Hazel" and said.any(func(l: String) -> bool: return l.begins_with("You thought of a dish: ")), "it writes itself in the cookbook (%s)" % str(said.filter(func(l: String) -> bool: return l.contains("thought"))).replace("\n", " / "))
	check(not Save.kitchen_learned.has(key) and Save.kitchen_learned.size() == Cookbook.tidy_book(Save.kitchen_learned).size(), "the player's own recipe list stays as it is")
	face(me().eye() + Vector3(0.3, 0.5, 1.0))
	await wait(0.15)
	check(_words().contains("RMB  Its page"), "the line above the hotbar says so (%s)" % _words())
	await tap("pick_piece")
	await wait(0.2)
	check(main.hud.panels.kind == OwnPage.KIND, "the right mouse button opens its page")
	main.hud.panels.close()
	own.ask("name", key, "  Hazel's\nMistake, and quite a lot of other words  ")
	await wait(0.4)
	check(Items.name_of(item) == "Hazel's Mistake, and quite a" and CafeMenu.title(key) == Items.name_of(item), "a name of its own, as long as a board holds (%s)" % Items.name_of(item))
	own.ask("name", key, "Hazel's mistake")
	await wait(0.3)
	# On the menu, and somebody eats it.
	await _look_at(_piece("board"), Vector3(0, CafeLooks.LINE_TOP, 0.1), 1.6)
	check(_words().contains("Put hazel's mistake on the menu"), "held up to the board (%s)" % _words())
	await tap("reel")
	await wait(0.3)
	check(_rec().menu.size() == 1 and _rec().menu[0].dish == key, "and on it")
	var v := _sit("pip", 0, key)
	await _before(v)
	check(_words().contains("Serve Pip"), "a guest wants it (%s)" % _words())
	await tap("reel")
	await wait(0.3)
	check(v.phase == "eating" and v.bill.pay == CafeMenu.price(key, 1, 3, Cafe.shells(_rec())) and cafe.view._table.has(v.id), "and eats it, $%d" % (v.bill.pay if v.has("bill") else 0))
	check(await until(func() -> bool: return v.phase == "enjoying", 20.0) and v.hearts >= 3, "%d hearts for an odd one" % v.hearts)
	# From the card again.
	var stove := _piece("stove")
	await _look_at(stove, KitchenRules.CARD, 1.5)
	check(_words().contains("E  Cookbook") and stove.data.card == key, "its card is up over the stove (%s)" % _words())
	stove.data.card = ""
	for i in 4:
		await tap("pick_piece")
		await wait(0.25)
		if stove.data.card == key:
			break
	check(stove.data.card == key and stove.parts.card_text.text.contains("Hazel's mistake"), "and comes round with the others (%s)" % stove.parts.card_text.text.replace("\n", " / "))
	await tap("interact")
	await wait(0.2)
	check(main.hud.panels.kind == OwnPage.KIND and own.page == key, "E shows all of them")
	main.hud.panels.close()
	var again := await _cook("pan", ["lemon", "chopped_crab", "chocolate"])
	check(again == item and OwnDish.pages.size() == 1, "the same things make the same dish, once in the book")
	# Somebody who works here can cook it too.
	var w := _sit("gus", 1, key)
	w.wait = 5.0
	_piece("icebox").data.items = {"crab": 2, "lemon": 2, "chocolate": 2, "wood": 3}
	var order := cafe.staff._next_order({"home": -5, "place": at.sign, "job": "cook", "task": {}}, cafe.site(at.sign))
	check(order.get("dish", "") == key and order.food.size() == 3, "a cook who works here can make it (%s)" % str(order.get("food", [])).left(90))
	# A pot, and drinking it at home.
	var stew := await _cook("pot", ["mussel", "chopped_potato"])
	check(OwnDish.key_in(stew) == "own_s.mussel.potato" and CafeLooks.soup(stew), "the pot makes something else of it (%s)" % (Items.name_of(stew) if Items.LIST.has(stew) else stew))
	# A full book.
	for id: String in ["pea", "carrot", "kale", "tomato", "pumpkin", "radish", "apple", "cherry", "sweetcorn", "roe"]:
		own.made(1, OwnDish.key_for("pan", ["mussel", id]))
	await wait(0.2)
	check(OwnDish.pages.size() == 12, "a dozen pages")
	said.clear()
	var last := await _cook("pan", ["shrimp", "apple"])
	var new_one := OwnDish.key_in(last)
	check(not OwnDish.pages.has(new_one) and said.any(func(l: String) -> bool: return l.contains("cookbook is full")), "a thirteenth asks (%s)" % str(said.back()).replace("\n", " / "))
	own.ask("write", new_one, "")
	await wait(0.4)
	check(OwnDish.pages.size() == 12 and not OwnDish.pages.has(new_one), "nothing goes by itself")
	own.ask("write", new_one, key)
	await wait(0.4)
	check(OwnDish.pages.has(new_one) and not OwnDish.pages.has(key) and OwnDish.pages.size() == 12, "the page you pick makes room")
	check(CafeMenu.title(key) == OwnDish.row(key)[0] and Items.LIST.has(item), "and a plate of the old one is still a plate (%s)" % Items.name_of(item))
	# Saved, and opened again.
	own.ask("name", new_one, "Apple of the sea")
	await wait(0.3)
	var kept: Dictionary = bytes_to_var(var_to_bytes(own.save_state()))
	own.reset()
	check(Items.name_of(last) != "Apple of the sea", "another world has its own book")
	kept["own_f.stone.crab"] = {"name": "Nope", "by": "Moss", "key": "", "n": 3}
	kept[7] = "x"
	own.load_state(kept)
	check(OwnDish.pages.size() == 12 and Items.name_of(last) == "Apple of the sea", "and this one keeps its names")
	# In a chest, on a table, on the pass, in a world just opened.
	var odd := "meal_own_f.radish.shrimp.shrimp_2"
	for data: Dictionary in [{"items": {odd: 1}}, {"plates": {0: odd}}, {"hot": [{}, {"item": odd, "n": 1}]}]:
		for n in range(1, 4):
			Items.LIST.erase("meal_own_f.radish.shrimp.shrimp_%d" % n)
		var p := _piece("table")
		base._set_data(p.id, data)
		check(Items.LIST.has(odd), "known from %s" % data.keys()[0])
	own.reset()


func _tarts() -> void:
	await _hut()
	base.kitchen.own.reset()
	var f := Fixture.new()
	var oven := {"tin": {"bake": OwnDish.key_for("oven", ["flour", "crab", "lemon"]), "heat": 0.0}, "fire_heat": 24.0, "fire_start": Clock.now, "fire_until": Clock.now + 60.0}
	base._add(9100, "oven", Vector3i.ZERO, 0, Vector3(8.6, 1.3, -46.2), 0.0, oven, false)
	base._add(9101, "mixing_bowl", Vector3i.ZERO, 0, Vector3(5.6, 1.3 + 0.83, -40.4), 0.0, {}, false)
	await wait(0.3)
	var bowl: Base.Piece = base.pieces[9101]
	for id: String in ["flour", "crab", "lemon"]:
		bowl.data.get_or_add("bowl", {"food": []}).food.append({"id": id})
	bowl.data.bowl.turns = BakeRules.MIX_TURNS
	base._tell(bowl)
	await wait(0.2)
	var tin := BakeRules.bowl_output(bowl)
	check(tin == "tin_own_b.crab.flour.lemon" and Items.LIST[tin].tin == "own_b.crab.flour.lemon", "flour, crab and lemon fill a tray (%s)" % Items.name_of(tin))
	check(not Items.LIST[tin].has("food") and CafeMenu.key_of(tin).is_empty(), "which nobody can eat or serve yet")
	var p: Base.Piece = base.pieces[9100]
	_empty_paws()
	await _look_at(p, BakeRules.DOOR, 2.1)
	check(_words().contains("Take out the"), "golden in the oven (%s)" % _words())
	await tap("interact")
	await wait(0.4)
	var tart := Cookbook.meal("own_b.crab.flour.lemon", 3)
	check(Save.count(tart) == 4 and OwnDish.pages.has("own_b.crab.flour.lemon"), "four little tarts, and a page (%s)" % Items.name_of(tart))
	check(CafeMenu.worth("own_b.crab.flour.lemon") <= 4, "each worth a quarter of what went in")
	# On ice, where two things are a plate already.
	var pass_ := _piece("pass_")
	for id: String in ["shrimp", "sea_grapes", "kettle_mint"]:
		await _hold(id)
		await _look_at(pass_, CafePass.ICE, 1.5)
		await tap("reel")
		await wait(0.3)
	_empty_paws()
	await _look_at(pass_, CafePass.ICE, 1.5)
	check(_words().contains("E  Take") and _words().contains("X  Take the"), "on the ice (%s)" % _words())
	await tap("take_down")
	await wait(0.3)
	check(pass_.data.cold.size() == 2 and Save.count("kettle_mint") == 1, "X takes the last thing back")
	_empty_paws()
	await _look_at(pass_, CafePass.ICE, 1.5)
	await tap("interact")
	await wait(0.4)
	check(OwnDish.key_in(me().held_item) == "own_c.sea_grapes.shrimp" and not pass_.data.has("cold"), "E takes the plate (%s)" % me().held_item)
	f.rows.clear()
	base.kitchen.own.reset()


## Food from a mod goes in like any other, and waits aside when the mod is off.
func _modded() -> void:
	await _hut()
	var mod: Dictionary = Mods.clean({"id": "cookies", "name": "Cookies", "items": {"star_cookie": {"name": "Star cookie", "food": 20, "model": [{"blob": [0, 0, 0], "size": [0.4, 0.2, 0.4], "color": "#f2c24c"}]},
		"a_very_long_cookie_name_indeed": {"name": "Long cookie", "food": 12}, "brick": {"name": "Brick"}}})
	Mods.use([mod])
	var key := OwnDish.key_for("pan", ["star_cookie", "a_very_long_cookie_name_indeed", "crab"])
	check(OwnDish.is_key(key) and key.length() < 40 and OwnDish.key_for("pan", ["crab", "brick"]).is_empty(), "food from a mod, but not its bricks (%s)" % key)
	check(OwnDish.row(key)[0].length() <= 28 and OwnDishLooks.food(key).get_aabb().size.length() > 0.3, "with a name and a shape (%s)" % OwnDish.row(key)[0])
	var item := Cookbook.meal(key, 2)
	OwnDish._codes.clear()
	OwnDish._rows.clear()
	check(OwnDish.is_key(key), "found again from its short code")
	Save.give({item: 2})
	Mods.use([])
	check(Save.count(item) == 0 and int(Save.strangers.get(item, 0)) == 2 and not OwnDish.is_key(key), "without the mod it waits aside")
	Mods.use([mod])
	check(Save.count(item) == 2 and not Save.strangers.has(item), "and comes back with it")
	Save.pack.erase(item)
	Hotbar.tidy()
	Mods.use([])
	Save.strangers.clear()


# ------------------------------------------------------------------ 3. the nutshell belt

func _ride(n: int, item: String, by := "") -> void:
	var p := _piece("belt")
	var list := CafeBelt.ride(p)
	list[n] = {"item": item, "by": by if by else Cafe.my_key(), "name": "Hazel", "trim": "", "at": Clock.now - 5.0}
	p.data["ride"] = list
	base._tell(p)


func _riding() -> int:
	return CafeBelt.ride(_piece("belt")).filter(CafeBelt.full).size()


## Hold still by a shell with this in it, and look at it.
func _look_at_shell(n: int) -> void:
	var p := _piece("belt")
	var place := CafeBelt.place_at(p.kind, float(n) / CafeBelt.COUNT[p.kind], Clock.now + 0.2)
	var out := p.node.global_basis * place.basis.z
	var at_ := p.node.to_global(place.origin)
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var spot := at_ + out.rotated(Vector3.UP, turn) * 1.35
		if world.neighbours.walk.clear_at(Vector3(spot.x, 1.3, spot.z)):
			me().teleport(Vector3(spot.x, 1.35, spot.z))
			break
	face(CafeBelt.shell_at(p, n))
	await wait(0.14)
	face(CafeBelt.shell_at(p, n))
	await get_tree().physics_frame
	await get_tree().physics_frame


func _belt() -> void:
	# Where a shell is.
	for kind: String in CafeBelt.KINDS:
		var worst := 0.0
		var most := 0.0
		var many: int = CafeBelt.COUNT[kind]
		for i in 400:
			var a := CafeBelt.place_at(kind, i / 400.0, 3.0)
			var b := CafeBelt.place_at(kind, (i + 1) / 400.0, 3.0)
			worst = maxf(worst, absf(a.origin.distance_to(b.origin) - CafeBelt.length(kind) / 400.0))
			most = maxf(most, (b.origin - a.origin).normalized().distance_to(a.basis.x))
		check(worst < 0.002 and most < 0.05 and CafeBelt.length(kind) / many > 0.5, "%s: %d shells go evenly round %.1f m, %.0f s a round" % [Pieces.LIST[kind].name, many, CafeBelt.length(kind), CafeBelt.length(kind) / CafeBelt.PACE])
		check(CafeBelt.place_at(kind, 0.25, 0.0).origin.distance_to(CafeBelt.place_at(kind, 0.0, 0.25 * CafeBelt.length(kind) / CafeBelt.PACE).origin) < 0.01, "and the clock moves them all alike")
	await _hut(0.12, 7.0, false, "belt_hut")
	var rec := _rec()
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "garden_soup", "name": "", "price": 1}, {"dish": "tide_skewers", "name": "", "price": 1}]
	check(cafe.need_shells(CafeBelt.KIND) == "A restaurant with 3 shells earns this", "three shells earn it")
	var p := _piece("belt")
	var s := cafe.site(at.sign)
	var seats: Array = s.places.filter(func(row: Dictionary) -> bool: return row.table == at.belt)
	check(seats.size() == 6, "six stools stand at it (%d)" % seats.size())
	for row: Dictionary in seats:
		var off := Vector2(row.plate.x - p.pos.x, row.plate.z - p.pos.z).length()
		if off < CafeBeltLooks.REACH + CafeBeltLooks.WIDE + 0.12 or off > CafeBeltLooks.OUT or absf(row.plate.y - p.pos.y - 0.82) > 0.02:
			check(false, "a plate lies on the wood, %.2f m out at %.2f m" % [off, row.plate.y - p.pos.y])
	check(cafe.guests.shut(s).is_empty() and seats.all(func(row: Dictionary) -> bool: return cafe.guests._reachable(row, s)), "guests can get to every one")
	# By hand: put one in, look at it, take it out.
	var meal := Cookbook.meal("crab_cakes", 3)
	p.data.erase("ride")
	_piece("pass_").data.erase("hot")
	await _hold(meal)
	await _look_at_shell(2)
	check(_words().contains("LMB  Send crab cakes round"), "a dish goes in a nutshell (%s)" % _words())
	await tap("reel")
	await wait(0.3)
	check(_riding() == 1 and Save.count(meal) == 0, "and rides")
	check(base.why_keep(p.id).contains("nutshells"), "the belt can't be taken down with plates in it (%s)" % base.why_keep(p.id))
	check(p.node.find_children("*", "MultiMeshInstance3D", true, false).size() >= 4, "shells, lids, flowers and a plate, in a few batches")
	var n := CafeBelt.ride(p).find_custom(CafeBelt.full)
	_empty_paws()
	await _look_at_shell(n)
	check(_words().contains("E  Take crab cakes"), "looking at it says so (%s)" % _words())
	await tap("interact")
	await wait(0.3)
	check(_riding() == 0 and Save.count(meal) == 1 and me().held_item == meal, "E takes it off again")
	await _hold(Baking.item("honey_cake", 3))
	await _look_at_shell(1)
	await tap("reel")
	await wait(0.3)
	check(_riding() == 0 and Save.count(Baking.item("honey_cake", 3)) == 1 and said.back().contains("cut there"), "a whole cake goes over the pass (%s)" % said.back())
	base.kitchen.exchange(p, "take", CafeBelt.LANE, meal, 3)
	await wait(0.2)
	check(said.back() == "Someone took that one", "nothing comes out of an empty shell")
	Save.pack.erase(meal)
	# Somebody sits across from us: looking down is for the plates, looking up for them.
	_ride(2, meal)
	await _look_at_shell(2)
	var off := func(i: int) -> float: return (s.places[i].rest as Vector3).distance_to(me().global_position)
	var far := -1
	for i in s.places.size():
		if s.places[i].table == at.belt and (far < 0 or off.call(i) > off.call(far)):
			far = i
	var across := _sit("tilly", far, "garden_soup")
	await _look_at_shell(2)
	check(_words().contains("E  Take crab cakes"), "a plate can be taken with somebody behind it (%s)" % _words())
	face(cafe.guests.head_of(across))
	await wait(0.15)
	check(_words().contains("Tilly would like"), "and looking up is for them (%s)" % _words())
	cafe.guests._drop(across)
	p.data.ride = []
	base._tell(p)
	# Somebody at it wants what floats by.
	me().teleport(Vector3(4.0, 1.35, -43.0))
	_ride(0, meal)
	_ride(3, Cookbook.meal("garden_soup", 3))
	var first := s.places.find_custom(func(row: Dictionary) -> bool: return row.table == at.belt)
	var v := _sit("minnow", first, "")
	var seen := 0
	for i in 600:
		cafe.guests._order(v, s)
		seen += int(v.dish in ["crab_cakes", "garden_soup"])
	check(v.phase == "waiting" and seen > 300, "they mostly order what they see (%d of 600)" % seen)
	v.dish = "crab_cakes"
	v.wait = 0.0
	var since := Clock.now
	check(await until(func() -> bool: return v.phase == "eating", CafeBelt.length(p.kind) / CafeBelt.PACE + 6.0), "and take it when it comes past, after %.0f s" % (Clock.now - since))
	check(_riding() == 1 and v.server == CafeBelt.BY and v.bill.by == Cafe.my_key() and v.bill.server == CafeBelt.BY, "one less in the nutshells, and the price is still the cook's")
	await wait(1.0)
	var row := s.place(v.key)
	check(cafe.view._table.has(v.id) and cafe.view._table[v.id].root.position.distance_to(row.plate) < 0.01, "the plate hopped to their place")
	v.hearts = 5
	var bill: Dictionary = v.bill
	var tip := roundi(int(bill.pay) * 0.26)
	cafe.guests._pay_up(v, s)
	check(bill.tip == ceili(tip * CafeBelt.TIP) and bill.server.is_empty(), "the tip is small, $%d instead of $%d" % [bill.tip, tip])
	cafe.guests._drop(v)
	for id: int in cafe.left.keys():
		cafe.settle(id)
	# From the pass by itself, and back for somebody at another table.
	p.data.ride = []
	CafePass.put(_piece("pass_"), meal, 1, Cafe.my_key(), "Hazel")
	CafePass.put(_piece("pass_"), meal, 1, Cafe.my_key(), "Hazel")
	CafePass.put(_piece("pass_"), meal, 1, Cafe.my_key(), "Hazel")
	var table_seat := s.places.find_custom(func(r: Dictionary) -> bool: return r.table == at.table)
	var other := _sit("oskar", table_seat, "crab_cakes")
	check(await until(func() -> bool: return _riding() == 2, 9.0), "plates hop over from the pass")
	await wait(4.0)
	check(_riding() == 2 and CafePass.count(_piece("pass_"), "crab_cakes") == 1, "but Oskar's stays for whoever brings it")
	other.dish = "tide_skewers"
	_ride(5, Cookbook.meal("tide_skewers", 3))
	check(await until(func() -> bool: return CafePass.count(_piece("pass_"), "tide_skewers") == 1, 9.0), "what somebody at a table asked for hops back to the pass")
	cafe.guests._drop(other)
	# Nobody there but the belt.
	check(cafe.belt.serves(s), "the belt can feed people alone")
	me().teleport(Vector3(0, 1.35, 60))
	await wait(0.2)
	var free := cafe.guests._free_places(at.sign, s)
	check(free.size() == 6 and free.all(func(r: Dictionary) -> bool: return r.table == at.belt), "then guests only sit down where it goes (%d)" % free.size())
	# Today's fish.
	me().teleport(Vector3(4.0, 1.35, -43.0))
	p.data.ride = []
	_ride(1, Cookbook.meal("salt_sprat", 3))
	_ride(2, Cookbook.meal("salt_sprat", 3))
	_land("sprat")
	check(cafe.belt.said(p, 1) == "Caught by Hazel today" and cafe.belt.said(p, 2).is_empty(), "today's catch is known in a nutshell too")
	var kept: Array = base.save_state().filter(func(r: Array) -> bool: return r[0] == p.id)
	check(kept.size() == 1 and kept[0][6].ride[1].item == Cookbook.meal("salt_sprat", 3), "plates are saved where they float")


## A whole evening with a cook who works here, a belt, and nobody in the room. Every plate that
## leaves the pass is eaten, rides, or lies on the pass again.
func _day() -> void:
	await _hut(0.10, 8.0, false, "long_hut")
	var rec := _rec()
	rec.hearts = 300.0
	rec.owner = Cafe.my_key()
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "garden_soup", "name": "", "price": 1}, {"dish": "tide_skewers", "name": "", "price": 1}, {"dish": OwnDish.key_for("pot", ["mussel", "lemon"]), "name": "", "price": 1}]
	cafe.tell(at.sign)
	var s := cafe.site(at.sign)
	check(s.places.size() >= 10, "a long one has %d places" % s.places.size())
	var p := _piece("pass_")
	var made := [0]
	rec.wait = 1.0
	me().teleport(Vector3(3.0, 1.35, -46.5))
	var worst := [0]
	await until(func() -> bool:
		for line: Dictionary in rec.menu:
			if CafePass.count(p, line.dish) == 0 and CafePass.put(p, CafeMenu.sample(line.dish), -1, Cafe.my_key(), "Hazel").is_empty():
				made[0] += 1
				base._tell(p)
		for id: int in cafe.left.keys():
			if cafe.left[id].t > 4.0:
				cafe.settle(id)
		worst[0] = maxi(worst[0], _riding())
		return Clock.now > Clock.DAY * 8.52, 420.0)
	rec.open = false
	cafe.guests.closing(at.sign)
	await wait(30.0)
	for id: int in cafe.left.keys():
		cafe.settle(id)
	var eaten := int(rec.today.guests)
	var on_pass := 0
	for row: Dictionary in CafePass.hot(p):
		on_pass += int(row.get("n", 0))
	check(eaten >= 10, "%d guests ate at the belt, up to %d plates at once" % [eaten, worst[0]])
	check(made[0] == eaten + _riding() + on_pass, "%d plates: %d eaten, %d still riding, %d on the pass" % [made[0], eaten, _riding(), on_pass])
	print("NOTE  belt: $%d in, $%d tips from %d guests" % [rec.today["in"], rec.today.tips, eaten])


# ------------------------------------------------------------------ a host and a guest

# ------------------------------------------------------------------ 4. regulars

## How people talk: every line fits its bubble and its breath, and stays plain.
func _lines() -> void:
	var n := 0
	for line: String in CafeTales.spoken():
		n += 1
		if line.is_empty() or line.length() > 60 or line.contains("!") or line.contains("—") or line.contains("\n"):
			check(false, "plain: " + line)
	check(n > 100, "%d lines, all of them short and plain" % n)
	# In the voice of whoever says it, or of anybody who may.
	for who: String in CafeRegulars.ORDER:
		var row: Dictionary = CafeTales.REGULARS[who]
		_breath([row.sits, row.other, row.loved, row.fine, row.poor, row.likes] + row.bits.reduce(func(all: Array, bit: Array) -> Array: return all + bit, []), [who])
		check(CafePeople.TRAVELLERS.has(who) and row.bits.size() == CafeRegulars.BITS.size() and CafeTokens.has(CafeTokens.START + who), who + " has everything to say, and something to bring")
	var everyone := CafePeople.everyone()
	for key: String in CafeTales.PARTIES:
		var row: Dictionary = CafeTales.PARTIES[key]
		_breath(row.ask + [row.yes] + row.toast, [key] if CafePeople.TRAVELLERS.has(key) else CafePeople.NEIGHBOURS.keys())
	_breath(CafeTales.anyone(), everyone)


func _breath(lines: Array, who: Array) -> void:
	for line: String in lines:
		for one: String in who:
			if Talk.phrase(line, CafePeople.look(one)).skimmed:
				check(false, "too long for %s: %s" % [one, line])
				break


## One evening for one of them: sits, orders, is served by hand, eats, pays, leaves.
## A new day sends home whoever still sits there from the last one, so the next guest waits for it.
func _new_day() -> void:
	await until(func() -> bool: return int(_rec().today.day) == Clock.day(), 4.0)


func _evening(who: String, item := "", seat := -1) -> Dictionary:
	await _new_day()
	var s := cafe.site(at.sign)
	var free := cafe.guests._free_places(at.sign, s)
	var row := cafe.regulars.seat(who, free, s) if seat < 0 else s.places[seat]
	if row.is_empty():
		row = cafe.guests._choose_seat(free, who, at.sign, s)
	var best: String = CafePeople.taste(who).best
	var v := _sit(who, s.places.find(row), best)
	cafe.guests._remark(v, s)
	await wait(0.3)
	cafe.guests.serve(v, item if not item.is_empty() else CafeMenu.sample(best, 3), Cafe.my_key(), Cafe.my_key(), "")
	v.t = CafeGuests.EAT - 0.5
	v.plate_at = Clock.now - CafeGuests.EAT + 0.5
	return v


func _gone(v: Dictionary, seconds := 24.0) -> bool:
	return await until(func() -> bool: return not cafe.visits.has(v.id) or v.phase in ["going", "out", "homeward"], seconds)


func _regulars() -> void:
	await _hut(0.6)
	var r := cafe.regulars
	var rec := _rec()
	rec.menu = [{"dish": "moon_chowder", "name": "", "price": 1}, {"dish": "crab_cakes", "name": "", "price": 1}]
	check(r.due(at.sign).is_empty(), "nobody comes back to a place that never had a guest")
	rec.served = 3
	check(r.due(at.sign) == "minnow", "after three guests Minnow turns up")
	check(r.due(at.sign).is_empty(), "one at a time")
	rec.served = 60
	r._tried.clear()
	Clock.now = Clock.DAY * 7.10
	check(r.due(at.sign) == "minnow" and r.due(at.sign).is_empty(), "the others come later in the day")
	var strangers := range(150).map(func(_i: int) -> String: return cafe.guests._somebody(rec))
	check(not strangers.any(CafeRegulars.one_of), "the boats bring other people")
	# Oskar, evening after evening.
	Clock.now = Clock.DAY * 7.6
	await wait(0.5)                              # the place begins its new day before anybody sits down
	var s := cafe.site(at.sign)
	me().teleport(s.places[0].plate + Vector3(0, 0, 2.0))
	var told_at := []
	for evening in range(1, 10):
		spoken.clear()
		Clock.now = Clock.DAY * (7.0 + evening * 2 + 0.5)
		await wait(0.5)
		var v := await _evening("oskar", "", 1 if evening == 1 else -1)
		check(s.places.find(s.place(v.key)) == 1, "evening %d: his own chair" % evening)
		var had := int(r._row("oskar").told)
		check(await until(func() -> bool: return v.phase == "enjoying", 4.0), "he eats up")
		var page: Dictionary = r.book.oskar
		if int(page.told) > had:
			told_at.append(evening)
			var bit: Array = CafeTales.REGULARS.oskar.bits[had]
			check(await until(func() -> bool: return bit[0] in spoken and bit[1] in spoken, 12.0) and v.phase == "enjoying", "and tells us: %s %s" % bit)
		check(await _gone(v), "then he goes home")
		check(int(page.good) == evening and int(page.next) > Clock.day() + 1 and int(page.next) <= Clock.day() + 3, "a good evening, and back in two or three days")
		check(r.due(at.sign) != "oskar", "not before that")
		if evening == 1:
			check(CafeTales.REGULARS.oskar.loved in spoken and page.place == at.sign and CafeRegulars._same(page.seat, s.places[1].plate), "it's his chair from now on")
			await wait(1.2)
			check(r._mats.has("oskar") and r._mats.oskar.at == s.places[1].plate, "with a mat where his plate goes")
		if evening == 2:
			check(CafeTales.REGULARS.oskar.sits in spoken, "he says so when he sits down (%s)" % str(spoken))
		for left_id: int in cafe.left.keys():
			var gift: String = cafe.left[left_id].gift
			check(not Present.is_one(gift) or evening == 9, "no present before the ninth")
			if evening < 9:
				cafe.settle(left_id)
	check(told_at == [2, 4, 6, 9], "something new after the 2nd, 4th, 6th and 9th (%s)" % str(told_at))
	# The present.
	var row: Dictionary = cafe.left.values()[0] if not cafe.left.is_empty() else {"gift": ""}
	check(Present.is_one(row.gift) and Present.read(row.gift).item == "token_oskar" and r.book.oskar.box, "a wrapped box beside the plate (%s)" % row.gift)
	_empty_paws()
	me().teleport(row.at + Vector3(-1.1, -0.75, 0.9))
	face(row.at)
	await wait(0.3)
	face(row.at)
	await wait(0.1)
	check(_words().contains("Oskar left you a present"), "it says so (%s)" % _words())
	var wrapped: String = row.gift
	await tap("interact")
	check(await until(func() -> bool: return Save.count(wrapped) == 1, 3.0) and cafe.left.is_empty(), "into the pack with it")
	world.together.gifts.open_mine(wrapped)
	check(Save.count("token_oskar") == 1 and Save.count(wrapped) == 0, "his old float is in it")
	Save.take({"token_oskar": 1})
	await until(func() -> bool: return cafe.visits.values().all(func(o: Dictionary) -> bool: return o.who != "oskar" or o.phase == "out"), 60.0)      # out of our sight first
	face(row.at)
	await wait(0.2)
	check(_words().contains("Oskar's place. Comes for moonjaw chowder"), "his mat says whose it is (%s)" % _words())
	# He stays a regular, there's just no second box.
	Clock.now = Clock.DAY * 30.5
	await wait(0.5)
	var again := await _evening("oskar")
	check(await _gone(again) and cafe.left.values().all(func(l: Dictionary) -> bool: return not Present.is_one(l.gift)), "one box is all there is")
	for left_id: int in cafe.left.keys():
		cafe.settle(left_id)
	# Somebody else is on his chair.
	Clock.now = Clock.DAY * 33.5
	await _new_day()
	var other := _sit("tilly", 1, "moon_chowder")
	spoken.clear()
	var moved := await _evening("oskar")
	check(moved.key != other.key and CafeTales.REGULARS.oskar.other in spoken, "his chair is taken, another will do (%s)" % str(spoken))
	check(await _gone(moved) and CafeRegulars._same(r.book.oskar.seat, s.places[1].plate), "it stays his all the same")
	cafe.guests._drop(other)
	check(r.kept(s.places[1], "tilly", at.sign) > 1.0 and r.kept(s.places[1], "oskar", at.sign) == 0.0 and r.kept(s.places[0], "tilly", at.sign) == 0.0, "others would rather sit somewhere else")
	# A bit that nobody hears waits.
	r.book["gus"] = {"good": 1, "told": 0, "next": 0, "place": at.sign, "seat": s.places[0].plate, "box": false}
	me().teleport(Vector3(0, 1.35, -60))
	await wait(0.3)
	var gus := await _evening("gus")
	check(await _gone(gus) and r.book.gus.good == 2 and r.book.gus.told == 0, "nobody was there to hear it")
	Clock.now += Clock.DAY * 3
	await wait(0.5)
	for left_id: int in cafe.left.keys():
		cafe.settle(left_id)
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	await _new_day()
	gus = _sit("gus", 0, "crab_cakes")
	await _before(gus)
	spoken.clear()
	await tap("interact")
	check(await until(func() -> bool: return CafeTales.REGULARS.gus.bits[0][0] in spoken and CafeTales.REGULARS.gus.bits[0][1] in spoken, 6.0) and r.book.gus.told == 1, "so he tells whoever says hello (%s)" % str(spoken))
	# And whoever missed it asks another day.
	spoken.clear()
	for i in 4:
		r.hello(gus)
		await wait(CafeRegulars.LINE * 2.0 + 0.6)
	check(CafeTales.REGULARS.gus.likes in spoken and CafeTales.REGULARS.gus.bits[0][1] in spoken, "you can hear it again (%s)" % str(spoken))
	cafe.guests._drop(gus)
	# Not served today: he tries tomorrow.
	Clock.now = Clock.DAY * 40.5
	await _new_day()
	gus = _sit("gus", 0, "crab_cakes")
	await wait(0.5)
	cafe.guests._leave(gus, gus.plan.rest)
	check(r.book.gus.next == Clock.day() + 1 and r.book.gus.good == 2, "no dinner, no hard feelings, back tomorrow")
	cafe.guests._drop(gus)
	# Their taste in dishes of your own.
	var sour := OwnDish.key_for("pan", ["shrimp", "lemon"])
	check(r.favourite("juno", "glow_tide") and r.favourite("juno", sour) and not r.favourite("juno", "crab_cakes") and not r.favourite("tilly", "crab_cakes"), "Juno comes for the glowing soup, or for something of yours with lemon (%s)" % OwnDish.tastes_of(sour))
	# It's all in the world's book.
	var kept: Dictionary = bytes_to_var(var_to_bytes(cafe.save_state()))
	r.load_state(kept.regulars)
	check(r.book.oskar.good >= 9 and r.book.oskar.box and r.book.gus.told == 1 and CafeRegulars._same(r.book.oskar.seat, s.places[1].plate), "saved and loaded")
	r.load_state(null)
	check(r.book.is_empty(), "a world from before has no regulars yet")
	r.load_state({"oskar": {"good": 3}, "nobody": {"good": 9}, 4: 5})
	check(r.book.keys() == ["oskar"] and r.book.oskar.box == false, "and only people we know come in")
	# The chair goes: the next good evening they pick another.
	r.load_state(kept.regulars)
	base._remove(s.places[1].seat)
	await wait(1.4)
	check(not r._mats.has("oskar"), "no chair, no mat")
	Clock.now = Clock.DAY * 44.5
	await wait(0.5)
	var new_chair := await _evening("oskar")
	check(await _gone(new_chair), "he finds another")
	check(CafeRegulars._same(r.book.oskar.seat, cafe.site(at.sign).place(new_chair.key).plate), "and that's his now")
	# They come by themselves: boat, board, chair.
	r.load_state(kept.regulars)
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	Clock.now = Clock.DAY * 50.05
	await wait(0.5)
	_rec().wait = 0.0
	_rec().served = 4
	check(await until(func() -> bool: return cafe.visits.values().any(func(v: Dictionary) -> bool: return v.who == "minnow"), 8.0), "Minnow rows over by herself")


## The six presents: hung up, stood on a table, touched, taken down.
func _tokens() -> void:
	await _hut(0.3)
	for who: String in CafeRegulars.ORDER:
		var kind := CafeTokens.START + who
		check(Items.LIST.has(kind) and Pieces.LIST.has(kind) and Items.mesh_of(kind) != null and Pieces.sample(kind) != null and Present.fits(kind) and Base.price(kind, 0) == {kind: 1}, "%s: %s" % [who, Items.name_of(kind)])
		var box := Present.pack(kind, 1, {}, 2, 1, "regular:" + who, CafePeople.name_of(who))
		check(Present.known(box) and Present.read(box).item == kind and Items.name_of(box) == "Present from " + CafePeople.name_of(who), "fits in a box")
	var table := _piece("round")
	var y := Base.top_of(table)
	var on := table.pos + Vector3(0.2, 0, 0.2)
	check(base.why_not("token_oskar", Vector3i.ZERO, 0, Vector3(on.x, y, on.z), 0.0).is_empty(), "the float stands on a table (%s)" % base.why_not("token_oskar", Vector3i.ZERO, 0, Vector3(on.x, y, on.z), 0.0))
	check(base.why_not("token_oskar", Vector3i.ZERO, 0, Vector3(6.2, 1.3, -43.0), 0.0) == CafeTales.STANDS, "not on the floor")
	check(base.why_not("token_barnaby", Vector3i.ZERO, 0, Vector3(on.x, y, on.z), 0.0) == CafeTales.HOOKS_UP, "coat hooks want a wall")
	check(base.why_not("token_juno", Vector3i.ZERO, 0, Vector3(on.x, y, on.z), 0.0).is_empty(), "a map can lean on a table")
	# The horn with real keys: down on the table, a toot, and back into the pack.
	await _hold("token_gus")
	me().teleport(table.pos + Vector3(-1.05, 0.05, 1.75))
	face(Vector3(table.pos.x - 0.2, y, table.pos.z + 0.35))
	await wait(0.4)
	check(me().hands.builder.why.is_empty(), "here is fine (%s, %s)" % [me().hands.builder.why, _words()])
	await tap("reel")
	var horn := func() -> Array: return base.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "token_gus")
	check(await until(func() -> bool: return horn.call().size() == 1 and Save.count("token_gus") == 0, 3.0), "the horn stands there")
	_empty_paws()
	var h: Base.Piece = horn.call()[0]
	face(h.pos + Vector3.UP * 0.15)
	await wait(0.3)
	check(_words().contains("Blow it"), "it can be blown (%s)" % _words())
	await tap("interact")
	check(await until(func() -> bool: return Sfx._streams.has("table_horn"), 2.0), "it toots")
	check(await until(func() -> bool: return Sfx._streams.has("table_goat"), 4.0), "and a goat answers")
	# On a wall, by the builder's own aim.
	var wall := Pieces.center(Vector3i(3, 0, -16)) + Vector3(0, 1.6, -Pieces.CELL * 0.5 + 0.09)
	await _hold("token_barnaby")
	me().teleport(Vector3(wall.x, 1.35, wall.z + 1.9))
	face(wall)
	await wait(0.4)
	check(me().hands.builder.why.is_empty(), "the keys go on the wall (%s, %s)" % [me().hands.builder.why, _words()])
	await tap("reel")
	var keys := func() -> Array: return base.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "token_barnaby")
	check(await until(func() -> bool: return keys.call().size() == 1, 3.0), "there they hang")
	_empty_paws()
	var k: Base.Piece = keys.call()[0]
	face(k.pos + Vector3(0.212, 0.30, 0.05))
	await wait(0.3)
	check(CafeTokens._key_at(k, me().hands._piece_hit.get("position", k.pos)) == 4, "the key we look at")
	await tap("interact")
	await wait(0.1)
	check(k.parts.keys[4].rotation.x < -0.01, "goes down")
	check("walls" in Cosy.given("token_juno", {}) and "keepsake" in Cosy.given("token_oskar", {}), "and both make a room cosier")
	base._remove(k.id)
	base._remove(h.id)


# ------------------------------------------------------------------ 5. parties

func _party_hut(part := 0.2, day := 9.0) -> void:
	await _hut(part, day)
	var rec := _rec()
	rec.hearts = 140.0
	rec.served = 40
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "garden_soup", "name": "", "price": 1}, {"dish": "bake:honey_cake", "name": "", "price": 1}]
	cafe.tell(at.sign)
	var p := _piece("sign")
	me().teleport(p.node.to_global(Vector3(0.9, 0.05, 2.0)))
	face(p.pos + Vector3.UP * 1.3)
	await wait(0.2)


func _look_at_sign() -> void:
	var p := _piece("sign")
	me().teleport(p.node.to_global(Vector3(0.55, 0.05, 1.9)))
	face(p.node.to_global(CafeLooks.SIGN_FACE))
	await wait(0.2)
	face(p.node.to_global(CafeLooks.SIGN_FACE))
	await wait(0.1)


func _asker_there() -> Dictionary:
	await until(func() -> bool: return cafe.visits.values().any(func(v: Dictionary) -> bool: return v.phase == "asking"), 60.0)
	for v: Dictionary in cafe.visits.values():
		if v.phase == "asking":
			return v
	return {}


func _asking() -> void:
	await _party_hut()
	var party := cafe.party
	party.good = 4
	party._maybe_ask()
	check(party.now.is_empty(), "nobody asks before five good evenings")
	party.added_up({"today": {"guests": 5, "hearts": 16}})
	party.added_up({"today": {"guests": 3, "hearts": 15}})
	party.added_up({"today": {"guests": 6, "hearts": 12}})
	check(party.good == 5, "a good evening is a few guests who liked it")
	cafe.regulars.book["gus"] = {"good": 3, "told": 1, "next": 99, "place": 0, "seat": Vector3.INF, "box": false}
	_rec().wait = 9999.0
	spoken.clear()
	party._slow = 0.0
	check(await until(func() -> bool: return party.now.get("stage", "") == "asking", 6.0), "somebody comes to ask")
	check(party.now.who == "gus" and party.now.title == "Aunt Ottilie's birthday" and party.now.size in [6, 8] and party.now.mains.size() == 2 and party.now.mains.all(func(d: String) -> bool: return not CafeParty.is_treat(d)), "Gus, for his aunt: %d guests, %s" % [party.now.size, party.now.mains])
	var v := await _asker_there()
	check(not v.is_empty() and NeighbourPose.read(v.plan).at.distance_to(_piece("sign").pos) < 2.2, "he stands at the sign")
	check(await until(func() -> bool: return CafeTales.PARTIES.gus.ask[0] in spoken and CafeTales.PARTIES.gus.ask[1] in spoken, 8.0), "and says what for")
	await _look_at_sign()
	check(_words().contains("Gus asks for Aunt Ottilie's birthday in 3 days") and _words().contains("E  Yes") and _words().contains("X  Another time"), "the sign says it (%s)" % _words())
	check(me().hands.prompt.length() < 150 and me().hands.prompt.count("\n") == 1, "in two lines")
	face(cafe.guests.head_of(v) - Vector3.UP * 0.2)
	await wait(0.2)
	check(_words().contains("Gus asks for") or _words().contains("E  Yes"), "and so does he (%s)" % _words())
	await _look_at_sign()
	await tap("take_down")
	check(await until(func() -> bool: return party.now.is_empty(), 3.0) and base.pieces.has(at.sign), "X is another time, and the sign stays up")
	check(party.rest == Clock.day() + CafeParty.LATER and CafeTales.NO.any(func(l: String) -> bool: return l in spoken), "he takes it well (%s)" % str(spoken))
	check(await until(func() -> bool: return v.phase in ["going", "out"] or not cafe.visits.has(v.id), 8.0), "and rows home")
	party._maybe_ask()
	check(party.now.is_empty(), "nobody asks again for a while")
	# Another day, somebody else asks, and we say yes.
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	Clock.now += Clock.DAY * 6
	party._slow = 0.0
	v = await _asker_there()
	check(not v.is_empty() and v.who != "gus", "another day, another question (%s: %s)" % [party.now.get("who", ""), party.now.get("title", "")])
	await _look_at_sign()
	# A visitor walks by in front of the sign: the answer is still for whoever asked.
	var visits := world.neighbours.visits
	var before := visits.actor
	var passer := NeighbourActor.new()
	passer.who = "pike"
	passer.world = world
	passer.luggage = false
	passer.plan = NeighbourPose.still(me().global_position.lerp(CafeBelt.out(cafe.site(at.sign), _piece("sign").pos), 0.7), NeighbourPose.WAIT)
	passer.position = NeighbourPose.read(passer.plan).at
	visits.add_child(passer)
	visits.actor = passer
	await wait(0.1)
	check(visits.hands(me()).contains("Pike") and _words().contains("E  Yes") and not _words().contains("Talk to"), "somebody in front of the sign doesn't take the answer (%s)" % visits.hands(me()))
	await tap("interact")
	visits.actor = before
	passer.queue_free()
	check(await until(func() -> bool: return party.now.get("stage", "") == "booked", 3.0) and party.now.day == Clock.day() + 3 and _rec().open, "yes, in three days")
	check(CafeTales.PARTIES[party.now.tale].yes in spoken, "that's a plan")
	await until(func() -> bool: return v.phase == "going" or not cafe.visits.has(v.id), 10.0)
	await _look_at_sign()
	# A guest on the way to a table may cross in front of it, and then a hello comes first.
	await until(func() -> bool: return not _words().contains("Say hello"), 20.0)
	check(_words().begins_with("Open. The party in 3 days still needs "), "the sign says when, and what's missing (%s)" % _words())
	# What it needs.
	party.now.mains = ["crab_cakes", "garden_soup"]
	party.now.size = 8
	party.now.kind = "birthday"
	party._tell()
	var lack := party.needs(at.sign)
	check(lack.dishes == {"crab_cakes": 4, "garden_soup": 4} and lack.treat, "four of each and a treat (%s)" % lack)
	var each := CafeMenu.needs("crab_cakes")
	check(int(lack.things.get("crab", 0)) == 4 * each.count("crab"), "and what goes in (%s)" % lack.things)
	var box: Base.Piece = null
	for p: Base.Piece in base.pieces.values():
		if Base.is_store(p.kind) and cafe.place_of(p) == at.sign:
			box = p
	check(box != null, "there's a chest here")
	box.data["items"] = {"crab": 3}
	check(int(party.needs(at.sign).things.get("crab", 0)) == 4 * each.count("crab") - 3, "three crabs less")
	for need: String in CafeMenu.needs("crab_cakes") + CafeMenu.needs("garden_soup"):
		box.data.items[Cookbook.pack_id(need)] = 20
	check(party.needs(at.sign).things.is_empty() and party.missing(at.sign).ends_with(CafeTales.A_CAKE), "all in the chest but the cake (%s)" % party.missing(at.sign))
	CafePass.put(_piece("pass_"), Baking.item("honey_cake", 3), -1, Cafe.my_key(), "Hazel")
	check(not party.needs(at.sign).treat, "a cake is six pieces")
	for i in 4:
		CafePass.put(_piece("pass_"), CafeMenu.sample("crab_cakes", 3), -1, Cafe.my_key(), "Hazel")
	check(party.needs(at.sign).dishes == {"garden_soup": 4}, "plates that are ready count too")
	check(party.missing(at.sign) == CafeTales.READY or party.missing(at.sign).contains("chair"), "nothing to cook with is missing (%s)" % party.missing(at.sign))
	var chairs := cafe.site(at.sign).places.size()
	party.now.size = chairs + 2
	party._tell()
	check(party.missing(at.sign).contains("2 chairs"), "it even counts chairs (%s)" % party.missing(at.sign))
	# Kept with the world.
	var kept: Dictionary = bytes_to_var(var_to_bytes(party.save_state()))
	party.load_state(kept)
	check(party.now.stage == "booked" and party.now.title == kept.now.title and party.asked_for.size() == 2 and party.shown.day == party.now.day, "saved and loaded")
	party.load_state({"good": 7, "now": {"tale": "nobody", "mains": ["x"], "who": "?"}})
	check(party.now.is_empty() and party.good == 7, "a party nobody knows is no party")
	party.load_state(null)
	check(party.now.is_empty() and party.good == 0, "nor is one in a world from before")


## Booked for today, with this for a wish.
func _book(tale: String, size := 6, part := 0.40) -> void:
	await _party_hut(part)
	var rec := _rec()
	var row: Dictionary = CafeTales.PARTIES[tale]
	var who := tale if CafePeople.TRAVELLERS.has(tale) else "fig"
	cafe.party.now = {"who": who, "tale": tale, "kind": row.kind, "title": row["for"] % CafePeople.name_of(who) if row["for"].contains("%s") else row["for"], "place": at.sign, "size": size,
		"mains": ["crab_cakes", "garden_soup"], "day": Clock.day(), "stage": "booked", "by": {}, "moved": false}
	cafe.party._tell()
	rec.wait = 0.0
	me().teleport(_piece("table").pos + Vector3(1.8, 0.05, 1.2))


func _guests() -> Array:
	return cafe.party._all_guests()


func _serve_mains() -> void:
	for v: Dictionary in _guests():
		if v.phase == "waiting":
			cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")


func _until_step(step: String, seconds: float) -> bool:
	return await until(func() -> bool: return cafe.party.run.get("step", "") == step, seconds)


func _party() -> void:
	Save.pictures = []
	await _book("gus", 7, 0.40)
	var party := cafe.party
	await wait(4.0)
	check(cafe.visits.is_empty() and party.holds(at.sign), "nobody else comes in right before it")
	check(party._room.get("strings", []).size() >= 2, "garlands go up by themselves (%d)" % party._room.get("strings", []).size())
	said.clear()
	spoken.clear()
	check(await until(func() -> bool: return party.on(at.sign), 30.0), "and in the evening it begins")
	check(said.any(func(l: String) -> bool: return l.begins_with("Aunt Ottilie's birthday. They'd like ")), "we're told (%s)" % str(said))
	var all := _guests()
	check(all.size() == 7 and all[0].who == "gus" and all[1].who == "ottilie" and cafe.boats.size() == 1 and cafe.boats.values()[0].big and cafe.boats.values()[0].party.size() == 7, "one big boat with seven people")
	check(cafe.party.look_of(all[2]).wear.hat[0] == "party_hat" and cafe.party.look_of(all[1]).wear.hat[0] == "flower_crown", "in party hats")
	check(await _until_step("mains", 80.0), "everybody sits down")
	check(party._sat().size() == 7 and party._sat().map(func(v: Dictionary) -> String: return v.key).all(func(k: String) -> bool: return not k.is_empty()), "each on a chair")
	var tables := {}
	for v: Dictionary in party._sat():
		tables[v.key.get_slice(":", 0)] = true
	check(tables.size() <= 3, "together (%d tables)" % tables.size())
	check(all.filter(func(v: Dictionary) -> bool: return v.phase == "waiting" and v.dish == "crab_cakes").size() == 4, "four want crab cakes, three want soup")
	check(cafe._at_sign(1, at.sign, _rec(), cafe.site(at.sign), "close", {}) == CafeTales.STILL_ON and _rec().open, "nobody can close on them")
	# In the middle of it the world is saved: they'd come again tonight.
	var kept: Dictionary = bytes_to_var(var_to_bytes(cafe.save_state()))
	check(kept.party.now.stage == "booked" and kept.party.now.day == Clock.day() and not kept.party.now.has("host"), "a restart brings them again")
	await _look_at_sign()
	check(_words().begins_with("Aunt Ottilie's birthday"), "the sign only says whose evening it is (%s)" % _words())
	# One plate with our own paws, the rest at once.
	var one: Dictionary = all.filter(func(v: Dictionary) -> bool: return v.phase == "waiting")[0]
	await _hold(CafeMenu.sample(one.dish, 3))
	await _before(one)
	check(_words().contains("Serve"), "they're served like anybody (%s)" % _words())
	await tap("reel")
	check(await until(func() -> bool: return one.phase == "eating", 3.0), "one plate by hand")
	_serve_mains()
	var before := Cafe.in_till(_rec())
	check(await _until_step("toast", 40.0) and int(party.run.ate) == 7, "seven empty plates, and nobody gets up")
	check(Cafe.in_till(_rec()) > before + 7 * 30, "all paid for ($%d)" % (Cafe.in_till(_rec()) - before))
	CafePass.put(_piece("pass_"), Baking.item("honey_cake", 3), -1, Cafe.my_key(), "Hazel")
	check(await until(func() -> bool: return CafeTales.PARTIES.gus.toast[0] in spoken and CafeTales.PARTIES.gus.toast[1] in spoken, 20.0), "a toast")
	check(await _until_step("treat", 20.0), "then the cake")
	check(await until(func() -> bool: return party.run.has("served"), 5.0) and CafePass.count(_piece("pass_"), "bake:honey_cake") == 0 and all.filter(func(v: Dictionary) -> bool: return v.phase == "eating" and v.get("treat", false)).size() == 6, "six pieces for six of them, straight from the pass")
	check(await until(func() -> bool: return party.run.has("slip"), 20.0) and party.run.mishap == "drop", "a piece of it goes flying")
	check(await until(func() -> bool: return party._room.has("landed"), 4.0), "and lands on a hat")
	check(await until(func() -> bool: return CafeTales.DROPPED[0] in spoken and CafeTales.DROPPED[1] in spoken, 12.0), "nobody minds (%s)" % CafeTales.DROPPED[1])
	check(await _until_step("song", 40.0), "a song")
	check(await until(func() -> bool: return party.run.get("hum", false) and CafeTales.HUM in spoken, 2.0), "nobody has a record player, so they hum")
	check(await _until_step("photo", 30.0), "and a picture")
	before = Cafe.in_till(_rec())
	said.clear()
	check(await _until_step("bye", 20.0), "then it's late")
	check(Save.pictures.size() == 1, "the picture is ours")
	var photo := PictureBox.unpack(Save.pictures[0]) if not Save.pictures.is_empty() else {"who": []}
	check(photo.who.size() == 8 and photo.who.any(func(w: Dictionary) -> bool: return w.name == "Hazel") and photo.who.any(func(w: Dictionary) -> bool: return w.name == "Aunt Ottilie"), "with everybody in it, and us (%d, %d letters)" % [photo.who.size(), Save.pictures[0].length() if not Save.pictures.is_empty() else 0])
	check(photo.who.all(func(w: Dictionary) -> bool: return absf(float(w.turn)) < 0.8), "looking at whoever hangs it up")
	check(PictureBox.caption(photo).begins_with("Aunt Ottilie's birthday, day "), PictureBox.caption(photo))
	var purse := Cafe.in_till(_rec()) - before
	check(purse > 250 and said.any(func(l: String) -> bool: return l.contains("$%d on top" % purse)), "$%d on top, all of it in the till" % purse)
	check(await until(func() -> bool: return party.now.is_empty(), 40.0), "and everybody goes home")
	check(party.rest == Clock.day() + CafeParty.REST and party.held == 1, "nobody asks for a few days")
	check(await until(func() -> bool: return _guests().is_empty() and not cafe.boats.values().any(func(b: Dictionary) -> bool: return b.get("big", false)), 60.0), "the boat is gone")
	await wait(1.6)
	check(party._room.is_empty(), "and so are the garlands")
	check(Clock.part() < CafeData.LIGHTS_OUT, "before it's night (%.2f)" % Clock.part())


## Nothing on the pass, nobody serves: it's still a nice evening, with a smaller thank you.
func _plain_party() -> void:
	Save.pictures = []
	var party := cafe.party
	await _book("oskar", 6, 0.53)
	party.held = 1
	party._tell()
	await wait(0.5)
	check(await until(func() -> bool: return party.on(at.sign), 20.0), "the herring boat comes in, a bit late")
	check(_guests().any(func(v: Dictionary) -> bool: return v.who == "stig"), "Stig is on it")
	spoken.clear()
	check(await _until_step("toast", 220.0), "they wait, and then there's bread")
	check(CafeTales.BREAD.any(func(l: String) -> bool: return l in spoken) and int(party.run.ate) == 0 and _guests().size() == 6, "nobody leaves hungry, nobody leaves (%s)" % str(spoken.slice(-4)))
	check(_guests().all(func(v: Dictionary) -> bool: return int(v.mood) == 0), "and nobody yawns")
	check(await _until_step("song", 90.0) and CafeTales.NO_TREAT in spoken, "no cake either")
	var before := Cafe.in_till(_rec())
	check(await _until_step("bye", 60.0) and Save.pictures.size() == 1, "still a picture")
	var purse := Cafe.in_till(_rec()) - before
	check(purse > 60 and purse < 260, "and still something on top ($%d)" % purse)
	check(await until(func() -> bool: return party.now.is_empty(), 40.0) and Clock.part() < CafeData.LIGHTS_OUT + 0.01, "everybody home before night (%.2f)" % Clock.part())


## Missed days, a sign that goes, a chair that goes, somebody who shuts the world in the middle.
func _broken_party() -> void:
	var party := cafe.party
	await _book("minnow", 6, 0.43)
	me().teleport(Vector3(0, 1.35, -140))
	said.clear()
	await wait(3.0)
	check(not party.on(at.sign), "nobody here, nobody comes")
	Clock.now = Clock.DAY * (float(int(Clock.now / Clock.DAY)) + 0.57)
	await wait(1.5)
	check(party.now.day == Clock.day() + 1 and party.now.moved, "tomorrow, then")
	var day: int = party.now.day
	Clock.now += Clock.DAY * 3
	await wait(1.5)
	check(party.now.day >= day + 2, "however long we're away")
	# Closed that evening.
	Clock.now = Clock.DAY * (float(party.now.day) - 1.0 + 0.43)
	me().teleport(_piece("table").pos + Vector3(1.8, 0.05, 1.2))
	_rec().open = false
	await wait(2.0)
	check(not party.on(at.sign), "a closed place is left alone")
	_rec().open = true
	check(await until(func() -> bool: return party.on(at.sign), 5.0), "open it, and they come")
	check(await _until_step("mains", 80.0), "Minnow's friends sit down")
	var v: Dictionary = _guests()[2]
	var seat: int = v.key.get_slice(":", 1).to_int()
	base._remove(seat)
	await wait(3.0)
	check(not cafe.visits.has(v.id) or v.key.get_slice(":", 1).to_int() != seat, "a chair that goes sends one of them to another")
	_serve_mains()
	await wait(2.0)
	# The sign is taken down in the middle.
	said.clear()
	base._remove(at.sign)
	check(await until(func() -> bool: return party.now.get("stage", "") == "booked", 5.0) and party.now.day == Clock.day() + 1, "no sign, no party today")
	check(said.any(func(l: String) -> bool: return l.contains("They come again tomorrow")), "we're told (%s)" % str(said))
	check(party.shown.stage == "booked", "and so is everybody else")
	check(await until(func() -> bool: return _guests().all(func(g: Dictionary) -> bool: return g.phase in ["going", "homeward", "out"]), 5.0), "they go back to the boat")
	await wait(1.5)
	check(int(party.now.place) == 0, "it belongs to no sign now")
	var id := base._next_id
	base._next_id += 1
	base._add(id, "cafe_sign", Vector3i.ZERO, 0, Vector3(2.55, 1.3, -36.75), 0.0, {}, false)
	check(await until(func() -> bool: return int(party.now.place) == id, 5.0), "and finds the next one")
	at.sign = id
	# The world is opened again.
	var kept: Dictionary = bytes_to_var(var_to_bytes(cafe.save_state()))
	for one: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[one])
	party.load_state(kept.party)
	Clock.now = Clock.DAY * (float(party.now.day) - 1.0 + 0.43)
	_rec().open = true
	check(await until(func() -> bool: return party.on(id), 8.0), "tomorrow they're back")
	check(await until(func() -> bool: return party._sat().size() == _guests().size(), 80.0), "and sit down again")
	# The third time it's the wrong paper that goes round.
	party.held = 2
	party._plan_mishap(party._sat())
	spoken.clear()
	party._step("toast")
	check(await until(func() -> bool: return CafeTales.PARTIES.minnow.toast[1] in spoken, 20.0) and CafeTales.PAPER[0] in spoken and CafeTales.PAPER[1] in spoken and party.run.mishap == "paper", "somebody reads out a shopping list first (%s)" % CafeTales.PAPER[0])
	# Music, when there's something to play it on.
	var s := cafe.site(id)
	check(party._player(s) == null, "nothing to play music on")
	for kind: String in ["music_box", "record_player"]:
		var one := base._next_id
		base._next_id += 1
		base._add(one, kind, Vector3i.ZERO, 0, Vector3(8.2, 1.3, -44.0), 0.0, {}, false)
	var player := party._player(s)
	check(player != null and player.kind == "record_player", "a music box without sparks is only a box, a record player always works")
	party._put_on(player)
	check(CosyCorner.playing(player.data) == 2, "somebody puts the boat one on")
	party._lift_needle()
	check(CosyCorner.playing(player.data) == 0, "and lifts the needle again")
	party._put_on(null)
	player.data["tune"] = 3
	party._put_on(player)
	party._lift_needle()
	check(CosyCorner.playing(player.data) == 3, "what was playing already is left alone")
	# Late already: they still get their picture and get home.
	Clock.now = Clock.DAY * (float(int(Clock.now / Clock.DAY)) + 0.768)
	Save.pictures = []
	check(await _until_step("photo", 3.0) and await until(func() -> bool: return party.now.is_empty(), 60.0) and Save.pictures.size() == 1, "late, but a picture there is")


func _signal(what: String, value := "ready") -> void:
	var f := FileAccess.open(_sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(value)
	f.close()
	DirAccess.rename_absolute(_sync.path_join(what + ".tmp"), _sync.path_join(what))


func _await_signal(what: String, seconds := 40.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)


func _read_signal(what: String) -> String:
	return FileAccess.get_file_as_string(_sync.path_join(what))


const MINE := "own_f.crab.sweetcorn"        # no recipe wants these two: Moss takes it off the fire
const HERS := "own_s.kale.mussel"


## Hazel keeps the place, Moss fishes, cooks, names and serves.
func _host() -> void:
	Net.profile_folder = _sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(PORT)
	var error := Net.host({"port": port, "keep_packs": "server"})
	check(error.is_empty(), "opened a world")
	if not error.is_empty():
		return
	await _hut(0.2, 7.0, false, "belt_hut")
	var rec := _rec()
	rec.name = "Two Paws"
	rec.menu = [{"dish": "salt_sprat", "name": "", "price": 1}, {"dish": "crab_cakes", "name": "", "price": 1}]
	cafe.tell(at.sign)
	base.kitchen.own.reset()
	base.kitchen.own.made(1, HERS)
	var stove := _piece("stove")
	KitchenRules.refuel(stove, "charcoal")
	KitchenRules.add(stove, "pan", "crab", true)
	KitchenRules.add(stove, "pan", "sweetcorn", true)
	var v := KitchenRules.get_vessel(stove, "pan")
	Clock.now += 3.6
	v.flip_heat = KitchenRules.age(stove, v)
	v.flip_at = Clock.now
	base._tell(stove)
	var ids := {}
	for key: String in ["sign", "board", "pass_", "stove", "table", "belt"]:
		ids[key] = at[key]
	_signal("ids", JSON.stringify(ids))
	_signal("port", str(port))
	check(await until(func() -> bool: return world.players.size() == 2, 30.0), "a friend joined")
	if not await _await_signal("here"):
		check(false, "the friend got ready")
		return
	var moss: int = world.players.keys().filter(func(peer: int) -> bool: return peer != 1)[0]
	_land("sprat", 1, moss)
	_signal("landed")
	# Moss serves today's sprat to somebody.
	var guest := _sit("oskar", 0, "salt_sprat")
	_signal("oskar", str(guest.id))
	check(await until(func() -> bool: return guest.phase == "eating", 40.0), "the friend serves Oskar")
	check(guest.get("fresh", "") == "caught by Moss today" and guest.bill.pay == CafeMenu.price("salt_sprat", 1, 3, Cafe.shells(_rec())) + roundi(CafeMenu.price("salt_sprat", 1, 3, Cafe.shells(_rec())) / 3.0), "their own catch, for a third more (%s, $%d)" % [guest.get("fresh", ""), guest.bill.pay])
	check(cafe.caught.caught.is_empty(), "the one fish is used up, whatever the friend's own list says")
	# Their dish.
	check(await _await_signal("named"), "the friend took a dish off the fire and named it")
	check(OwnDish.pages.get(MINE, {}).get("by", "") == "Moss" and OwnDish.pages[MINE].name == "Moss's very own thing, and s" and CafeMenu.title(MINE).length() == 28, "Moss's page, and a name no longer than a board (%s)" % CafeMenu.title(MINE))
	check(await _await_signal("tricks"), "the friend tried a few tricks")
	check(OwnDish.pages[HERS].name.is_empty() and OwnDish.pages[HERS].by == "Hazel", "Hazel's page is still Hazel's")
	check(OwnDish.pages.size() == 2, "and nothing else got in the book (%d)" % OwnDish.pages.size())
	# The belt.
	check(await _await_signal("belted"), "the friend put a plate in a nutshell")
	var p := _piece("belt")
	check(_riding() == 1 and CafeBelt.ride(p).filter(CafeBelt.full)[0].by != Cafe.my_key(), "one plate rides here too, and it's theirs")
	_signal("seen")
	check(await _await_signal("taken"), "and took it off again")
	check(_riding() == 0, "all nutshells are empty")
	base.kitchen.own.made(1, "own_f.egg.radish")
	_signal("more")
	check(await _await_signal("left", 30.0) and await until(func() -> bool: return world.players.size() == 1, 10.0), "the friend leaves")
	check(base.kitchen.own.may(1, MINE), "somebody else may look after their page now")
	check(await _await_signal("back", 40.0), "and comes back")
	await _host_evenings()
	_signal("done")
	await _await_signal("guest_done", 20.0)


## Regulars and a party, with a friend in the same world.
func _host_evenings() -> void:
	var moss := func() -> int: return world.players.keys().filter(func(peer: int) -> bool: return peer != 1).front() if world.players.size() > 1 else 0
	var r := cafe.regulars
	var party := cafe.party
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	me().teleport(Vector3(0, 1.35, -58))
	world.clock._set_now.rpc(Clock.DAY * 12.5)
	r.book["oskar"] = {"good": 1, "told": 0, "next": 0, "place": 0, "seat": Vector3.INF, "box": false}
	var v := _sit("oskar", 0, "salt_sprat")
	_signal("regular", str(v.id))
	check(await until(func() -> bool: return v.phase == "eating", 40.0), "the friend serves Oskar again")
	v.t = CafeGuests.EAT - 0.3
	v.plate_at = Clock.now - CafeGuests.EAT + 0.3
	check(await until(func() -> bool: return int(r.book.oskar.told) == 1, 6.0) and r.book.oskar.good == 2, "a second good evening, and the friend is there to hear it")
	check(await _await_signal("heard", 20.0), "they heard it")
	r.book.oskar.good = 9
	r.book.oskar.told = 4
	await until(func() -> bool: return not cafe.visits.has(v.id) or v.phase == "going", 14.0)
	for id: int in cafe.left.keys():
		cafe.settle(id)
	r.book.oskar.box = false
	var gift := r.gift(v, "")
	var row := {"id": cafe.serial(), "place": at.sign, "key": "", "table": at.table, "at": cafe.site(at.sign).places[0].plate, "t": 0.0, "who": "oskar", "plate": "", "pay": 12, "tip": 2, "by": Cafe.my_key(), "server": "", "gift": gift}
	cafe.left[row.id] = row
	cafe._left.rpc(row.id, row)
	_signal("gift", str(row.id))
	check(await _await_signal("gifted", 30.0) and cafe.left.is_empty(), "the friend took the box")
	check(r.gift(v, "") == "", "there's no second one, whoever asks")
	# A horn on the table.
	var horn := base._next_id
	base._next_id += 1
	base._add.rpc(horn, "token_gus", Vector3i.ZERO, 0, Vector3(_piece("table").pos.x, Base.top_of(_piece("table")), _piece("table").pos.z), 0.0, {}, false)
	_signal("horn", str(horn))
	check(await _await_signal("tooted", 30.0), "it was blown")
	# Somebody asks. The friend answers for the place.
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	var sign_ := _piece("sign")
	var stands := cafe.site(at.sign).before(sign_, CafeParty.ASKERS)
	world.clock._set_now.rpc(Clock.DAY * 13.3)
	var asker: Dictionary = cafe.guests._new_visit(at.sign, "gus", {"key": ""})
	asker.way = {"kind": "foot", "land": stands}
	asker["asks"] = true
	party.now = {"who": "gus", "tale": "gus", "kind": "birthday", "title": "Aunt Ottilie's birthday", "place": at.sign, "size": 6, "mains": ["salt_sprat", "crab_cakes"], "day": Clock.day() + 3, "stage": "asking", "visit": asker.id, "by": {}, "moved": false}
	cafe.guests._go(asker, "asking", NeighbourPose.still(stands, NeighbourPose.WAIT, 0, Vector3.BACK))
	party._tell()
	_signal("asks")
	check(await _await_signal("far", 20.0) and party.now.stage == "asking", "nobody answers from the pier")
	_signal("still")
	check(await until(func() -> bool: return party.now.get("stage", "") == "booked", 30.0), "the friend says yes at the sign")
	check(await _await_signal("booked", 20.0) and party.now.stage == "booked", "and a no afterwards changes nothing")
	# The evening. The friend leaves and comes back in the middle of it.
	party.now.day = Clock.day() + 1
	if cafe.visits.has(asker.id):
		cafe.guests._drop(asker)
	world.clock._set_now.rpc(Clock.DAY * 14.43)
	me().teleport(_piece("table").pos + Vector3(1.6, 0.05, 1.4))
	check(await until(func() -> bool: return party.on(at.sign), 20.0), "it begins")
	_signal("on", str(_guests().size()))
	check(await _await_signal("again", 60.0), "the friend is back for the rest of it")
	check(party.on(at.sign) and _rec().open, "nobody closed on them")
	party.now.by = {Cafe.key_of(moss.call()): 4, Cafe.my_key(): 2}
	_signal("click")
	party.run["ate"] = 6
	party._step("photo")
	check(await until(func() -> bool: return party.run.get("step", "") == "bye", 20.0), "the picture is taken")
	check(int(_rec().share.get(Cafe.key_of(moss.call()), 0)) > int(_rec().share.get(Cafe.my_key(), 0)) and int(_rec().share.get(Cafe.my_key(), 0)) > 0, "whoever did more gets more of it (%s)" % str(_rec().share.values()))
	check(await _await_signal("pictured", 30.0), "and both have it")


func _guest_evenings(address: String) -> void:
	await _await_signal("regular", 20.0)
	var id := _read_signal("regular").to_int()
	check(await until(func() -> bool: return cafe.visits.has(id), 6.0), "Oskar sits here again")
	var sprat := Cookbook.meal("salt_sprat", 3)
	await _hold(sprat)
	await wait(0.4)
	await _before(cafe.visits[id])
	await wait(0.4)
	await _before(cafe.visits[id])
	spoken.clear()
	await tap("reel")
	check(await until(func() -> bool: return CafeTales.REGULARS.oskar.bits[0][0] in spoken and CafeTales.REGULARS.oskar.bits[0][1] in spoken, 30.0), "he tells me about his float (%s)" % str(spoken))
	check(await until(func() -> bool: return cafe.regulars.book.get("oskar", {}).get("good", 0) == 2 and cafe.regulars._mats.has("oskar"), 5.0), "and there's a mat at his place on my side too")
	# My own copy of the book is only for looking.
	cafe.regulars.book.oskar.good = 99
	_signal("heard")
	await _await_signal("gift", 40.0)
	var left_id := _read_signal("gift").to_int()
	check(await until(func() -> bool: return cafe.left.has(left_id), 5.0), "a box beside a plate")
	var wrapped: String = cafe.left[left_id].gift
	_empty_paws()
	var spot: Vector3 = cafe.left[left_id].at
	me().teleport(spot + Vector3(-1.1, -0.75, 0.9))
	face(spot)
	await wait(0.6)
	face(spot)
	await wait(0.2)
	check(_words().contains("Oskar left you a present"), "from Oskar (%s)" % _words())
	base.kitchen.exchange(_piece("sign"), "take", "gift", "token_rolo", left_id)
	await wait(0.6)
	check(Save.count("token_rolo") == 0 and cafe.left.has(left_id), "there's only in it what he put in")
	await tap("interact")
	check(await until(func() -> bool: return Save.count(wrapped) == 1 and not cafe.left.has(left_id), 6.0), "mine")
	base.kitchen.exchange(_piece("sign"), "take", "gift", wrapped, left_id)
	await wait(0.6)
	check(Save.count(wrapped) == 1, "once")
	world.together.gifts.open_mine(wrapped)
	check(Save.count("token_oskar") == 1, "his old float")
	_signal("gifted")
	await _await_signal("horn", 20.0)
	var horn := _read_signal("horn").to_int()
	check(await until(func() -> bool: return base.pieces.has(horn), 5.0), "a horn on the table")
	me().teleport(Vector3(0, 1.35, -58))
	await wait(0.5)
	cafe.regulars._poke.rpc_id(1, horn, 0)
	cafe.regulars._poke.rpc_id(1, at.table, 0)
	cafe.regulars._poke.rpc_id(1, 987654, 3)
	await wait(0.8)
	check(not Sfx._streams.has("table_horn"), "nobody blows it from the pier")
	var h: Base.Piece = base.pieces[horn]
	me().teleport(h.pos + Vector3(-1.2, -0.9, 0.9))
	face(h.pos + Vector3.UP * 0.15)
	await wait(0.6)
	face(h.pos + Vector3.UP * 0.15)
	await wait(0.2)
	await tap("interact")
	check(await until(func() -> bool: return Sfx._streams.has("table_horn"), 4.0), "it toots for me too (%s)" % _words())
	_signal("tooted")
	# Somebody asks.
	await _await_signal("asks", 30.0)
	var party := cafe.party
	check(await until(func() -> bool: return party.shown.get("stage", "") == "asking", 5.0), "Gus has a question")
	me().teleport(Vector3(0, 1.35, -58))
	await wait(0.6)
	party._answer.rpc_id(1, true)
	await wait(0.8)
	check(party.shown.stage == "asking", "too far away to answer")
	_signal("far")
	await _await_signal("still", 10.0)
	await _look_at_sign()
	await wait(0.4)
	await _look_at_sign()
	check(_words().contains("Gus asks for Aunt Ottilie's birthday"), "at the sign (%s)" % _words())
	await tap("interact")
	check(await until(func() -> bool: return party.shown.get("stage", "") == "booked", 5.0), "yes, they can")
	party._answer.rpc_id(1, false)
	party._answer.rpc_id(1, true)
	await wait(0.8)
	await _look_at_sign()
	check(party.shown.stage == "booked" and _words().contains("The party") and _words().contains("still needs"), "and it stays a yes (%s)" % _words())
	_signal("booked")
	await _await_signal("on", 40.0)
	var many := _read_signal("on").to_int()
	check(await until(func() -> bool: return party.shown.get("stage", "") == "on" and _guests().size() == many, 6.0), "%d people in a boat" % many)
	await wait(0.5)
	await Net.leave_gracefully()
	await wait(0.6)
	check(party.shown.is_empty() and party._room.is_empty(), "their party stays with their world")
	check(Net.join(address).is_empty(), "joining in the middle of it")
	check(await until(func() -> bool: return is_instance_valid(me()) and base.kitchen._next > 0 and base.pieces.has(at.sign) and party.shown.get("stage", "") == "on" and _guests().size() == many, 25.0), "they're all still here (%d)" % _guests().size())
	Controls.set_menu_open(false)
	var birthday: Dictionary = _guests().filter(func(g: Dictionary) -> bool: return g.who == "gus")[0]
	check(await until(func() -> bool: return cafe.view.actors.has(birthday.id), 4.0) and cafe.view.actors[birthday.id].look.wear.hat[0] == "party_hat", "in their hats")
	check(await until(func() -> bool: return party._room.get("strings", []).size() >= 2, 4.0), "with the garlands up")
	await _look_at_sign()
	await wait(0.4)
	said.clear()
	cafe.ask(at.sign, "close")
	check(await until(func() -> bool: return said.any(func(l: String) -> bool: return l == CafeTales.STILL_ON), 4.0), "I can't send them home")
	Save.pictures = []
	_signal("again")
	await _await_signal("click", 20.0)
	me().teleport(_piece("table").pos + Vector3(-1.4, 0.05, 1.5))
	check(await until(func() -> bool: return Save.pictures.size() == 1, 20.0), "the picture is mine too")
	var names: Array = PictureBox.unpack(Save.pictures[0]).get("who", []).map(func(w: Dictionary) -> String: return w.name) if not Save.pictures.is_empty() else []
	check("Moss" in names and "Hazel" in names and "Aunt Ottilie" in names and names.size() == many + 2, "all of us (%s)" % str(names))
	check(await until(func() -> bool: return said.any(func(l: String) -> bool: return l.contains("on top, and a picture")), 8.0), "and what they left (%s)" % str(said))
	_signal("pictured")


func _guest() -> void:
	Save.player_name = "Moss"
	if not await _await_signal("port", 40.0):
		check(false, "the host never opened")
		return
	at = JSON.parse_string(_read_signal("ids"))
	for key: String in at:
		at[key] = int(at[key])
	var address := "127.0.0.1:" + _read_signal("port")
	check(Net.join(address).is_empty(), "joining")
	var ready_ := func() -> bool: return is_instance_valid(me()) and base.kitchen._next > 0 and base.pieces.has(at.sign) and _rec().get("name", "") == "Two Paws" and OwnDish.pages.has(HERS)
	check(await until(ready_, 25.0), "the restaurant and its cookbook are there")
	Controls.set_menu_open(false)
	check(CafeMenu.title(HERS) == OwnDish.row(HERS)[0] and OwnDish.pages[HERS].by == "Hazel" and CafeMenu.known(HERS), "Hazel's dish can be cooked here (%s)" % CafeMenu.title(HERS))
	_signal("here")
	await _await_signal("landed")
	check(await until(func() -> bool: return cafe.caught.left("salt_sprat") == 1, 5.0) and cafe.caught.said("salt_sprat") == "caught by Moss today", "the host saw me land a sprat")
	# My own copy can say what it likes.
	cafe.caught.landed(Net.my_id(), 0)
	cafe.caught.landed(Net.my_id(), 0)
	await _await_signal("oskar")
	var id := _read_signal("oskar").to_int()
	check(await until(func() -> bool: return cafe.visits.has(id), 5.0), "Oskar sits here")
	var sprat := Cookbook.meal("salt_sprat", 3)
	await _hold(sprat)
	await wait(0.4)
	await _before(cafe.visits[id])
	await wait(0.4)
	await _before(cafe.visits[id])
	check(_words().contains("Serve Oskar") and _words().contains("Caught by Moss today"), "a plate of it in my paws (%s)" % _words())
	await tap("reel")
	check(await until(func() -> bool: return said.any(func(l: String) -> bool: return l == "Oskar asks who caught it. You did"), 8.0), "and he asks for me")
	# A dish of my own off the fire.
	var stove := _piece("stove")
	_empty_paws()
	await _look_at(stove, KitchenRules.PAN, 1.55)
	await wait(0.4)
	await _look_at(stove, KitchenRules.PAN, 1.55)
	await tap("interact")
	var item := Cookbook.meal(MINE, 3)
	check(await until(func() -> bool: return Save.count(item) == 1 and OwnDish.pages.has(MINE), 6.0), "crab and sweetcorn, and a page of mine (%s)" % _words())
	check(base.kitchen.own.may(Net.my_id(), MINE) and not base.kitchen.own.may(Net.my_id(), HERS), "my page has a line for its name, Hazel's hasn't")
	base.kitchen.own.ask("name", MINE, "\n Moss's very own thing, and some more words ")
	check(await until(func() -> bool: return Items.name_of(item).begins_with("Moss's very own"), 5.0), "I give it a name (%s)" % Items.name_of(item))
	_signal("named")
	# Tricks: somebody else's page, a page without a dish, dishes that aren't, far too much at once.
	said.clear()
	await wait(0.4)
	base.kitchen.own.ask("name", HERS, "Mine now")
	check(await until(func() -> bool: return said.any(func(l: String) -> bool: return l.contains("The name is theirs")), 4.0), "Hazel's page keeps its name (%s)" % str(said))
	await wait(0.4)
	base.kitchen.own.ask("write", "own_f.apple.shrimp")
	check(await until(func() -> bool: return said.any(func(l: String) -> bool: return l.contains("Hold the dish")), 4.0), "no page without the dish in your paws")
	for one: String in ["own_f.stone.crab", "own_f.crab", "own_f." + "crab.".repeat(30), "salt_sprat", ""]:
		await wait(0.3)
		base.kitchen.own.ask("write", one)
	await wait(0.3)
	for i in 30:
		base.kitchen.own.ask("name", MINE, "spam %d" % i)
	await wait(0.6)
	check(Items.name_of(item) == "spam 0", "one name at a time (%s)" % Items.name_of(item))
	base.kitchen.own.ask("name", MINE, "Moss's very own thing, and some more words")
	await wait(0.6)
	_signal("tricks")
	# The belt, from too far away and then close by.
	var belt := _piece("belt")
	me().teleport(Vector3(0, 1.35, -56))
	await wait(0.5)
	me().hold_item(item)
	await wait(0.3)
	base.kitchen.exchange(belt, "serve", CafeBelt.LANE, item, 0)
	await wait(0.8)
	check(Save.count(item) == 1 and _riding() == 0, "nothing goes in a nutshell from the pier")
	await _look_at_shell(1)
	await wait(0.5)
	base.kitchen.exchange(belt, "serve", CafeBelt.LANE, item, 99)
	await wait(0.8)
	check(Save.count(item) == 1 and _riding() == 0, "nor in the ninety-ninth of seven")
	me().hold_item(item)
	await wait(0.3)
	await _look_at_shell(2)
	await tap("reel")
	check(await until(func() -> bool: return _riding() == 1 and Save.count(item) == 0, 5.0), "but close by it does (%s)" % _words())
	_signal("belted")
	await _await_signal("seen")
	var n := CafeBelt.ride(belt).find_custom(CafeBelt.full)
	await _look_at_shell(n)
	await wait(0.3)
	base.kitchen.exchange(belt, "take", CafeBelt.LANE, item, n)
	check(await until(func() -> bool: return Save.count(item) == 1 and _riding() == 0, 5.0), "and comes back")
	# The same request again, as after a bad line.
	base.kitchen._exchange.rpc_id(1, belt.id, "take", CafeBelt.LANE, item, n, base.kitchen._next - 1, "ab".repeat(12), {})
	await wait(0.3)
	base.kitchen.exchange(belt, "take", CafeBelt.LANE, item, n)
	await wait(0.6)
	check(Save.count(item) == 1, "only once")
	_signal("taken")
	await _await_signal("more")
	check(await until(func() -> bool: return OwnDish.pages.size() == 3, 5.0), "a new page of Hazel's comes in")
	await wait(0.5)
	await Net.leave_gracefully()
	check(await until(func() -> bool: return OwnDish.pages.is_empty(), 3.0), "the cookbook stays with its world")
	_signal("left")
	await wait(0.6)
	check(Net.join(address).is_empty(), "joining again")
	check(await until(ready_, 25.0) and OwnDish.pages.size() == 3 and Items.name_of(item).begins_with("Moss's very own"), "the book is as we left it")
	check(await until(func() -> bool: return Save.count(item) == 1, 5.0), "and the dish is in my pack")
	_signal("back")
	await _guest_evenings(address)
	await _await_signal("done", 20.0)
	_signal("guest_done")


## Not a test: what a day brings in, for the table in the docs. The same bot as in tests/cafe.gd.
## --part=econ, or --part=econ_away for a belt and a cook while you're on an island.
func _econ() -> void:
	var sings := [OwnDish.key_for("pan", ["shrimp", "lemon", "tomato"]), OwnDish.key_for("pot", ["mussel", "lemon", "potato"]), OwnDish.key_for("pan", ["crab", "sweetcorn", "lemon"]), OwnDish.key_for("pan", ["egg", "tomato", "sea_salt"])]
	var plain := [OwnDish.key_for("pan", ["pea", "radish"]), OwnDish.key_for("pot", ["carrot", "tomato"]), OwnDish.key_for("pan", ["crab", "pumpkin"]), OwnDish.key_for("pan", ["egg", "potato"])]
	for plan: Array in [["two shells, recipes with fish, bought or from traps", ["salt_sprat", "lemon_sprat", "honey_butterbelly", "grump_hash"], false], ["two shells, the same with your own catch", ["salt_sprat", "lemon_sprat", "honey_butterbelly", "grump_hash"], true],
			["two shells, plain dishes of your own", plain, false], ["two shells, dishes of your own that sing", sings, false]]:
		await _hut(0.04, 8.0)
		var rec := _rec()
		rec.hearts = 50.0
		rec.menu = (plan[1] as Array).map(func(dish: String) -> Dictionary: return {"dish": dish, "name": "", "price": 1})
		rec.wait = 1.0
		rec.owner = Cafe.my_key()
		me().teleport(Vector3(7.6, 1.35, -43.6))
		if plan[2]:
			_land("sprat", 12)
			_land("butterbelly", 6)
			_land("grumpfish", 5)
		var worth := [0]
		var stop := Clock.DAY * 8.79
		await until(func() -> bool:
			for v: Dictionary in cafe.visits.values():
				if v.phase == "waiting" and v.wait > 14.0:
					worth[0] += CafeMenu.worth(v.dish)
					cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
			for id: int in cafe.left.keys():
				if cafe.left[id].t > 6.0:
					cafe.settle(id)
			return Clock.now > stop, 900.0)
		var t: Dictionary = rec.today
		print("  ECON %s: %d guests, $%d in, $%d tips, $%d of ingredients, $%.0f a minute above them" % [plan[0], t.guests, t["in"], t.tips, worth[0], (int(t["in"]) + int(t.tips) - worth[0]) / (Clock.DAY * 0.75 / 60.0)])


func _econ_away() -> void:
	await _hut(0.05, 8.0, true, "belt_hut")
	var rec := _rec()
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "garden_soup", "name": "", "price": 1}, {"dish": "tide_skewers", "name": "", "price": 1}]
	rec.hearts = 100.0
	rec.owner = Cafe.my_key()
	var n := world.neighbours
	var mat: int = at.homes[0].mat
	n.rooms.index()
	n._arrive(mat, "fig", n.rooms.inspect(base.pieces[mat], true))
	n.homes[mat].phase = "seat"
	n.homes[mat].plan = NeighbourPose.still(base.pieces[mat].pos + Vector3(0.4, 0, 0), NeighbourPose.WAIT)
	n.publish(mat)
	rec.staff[mat] = {"who": "fig", "job": "cook", "tool": Cookbook.PREP_PAN, "xp": {"cook": 30}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}
	_piece("icebox").data.items = {"crab": 40, "egg": 40, "pea": 40, "carrot": 40, "shrimp": 40, "tomato": 40, "wood": 60}
	rec.wait = 1.0
	var isle: IsleSite = world.isles.sites.values()[0]
	me().teleport(isle.home + Vector3(3, 1.0, 3))
	await wait(1.0)
	await until(func() -> bool: return Clock.now > Clock.DAY * 8.83, 900.0)
	var t: Dictionary = rec.last if not rec.last.is_empty() else rec.today
	print("  AWAY with a belt and a cook: %d guests, $%d in, $%d tips, $%d wages, $%d of food, $%d in the till, $%.0f a minute" % [t.guests, t["in"], t.tips, t.wages, t.food, Cafe.in_till(rec), (int(t["in"]) + int(t.tips) - int(t.wages) - int(t.food)) / 14.0])
	check(int(t.guests) >= 5 and _riding() >= 0, "the place ran by itself")


## A party's evening against an ordinary one, from the same hour on: --part=econ_party.
func _econ_party() -> void:
	for plan: Array in [["two shells", 50.0, false], ["two shells, a party", 50.0, true], ["four shells", 300.0, false], ["four shells, a party", 300.0, true]]:
		await _party_hut(0.40, 8.0)
		var rec := _rec()
		rec.hearts = plan[1]
		rec.menu = ["crab_cakes", "garden_soup", "tide_skewers"].map(func(dish: String) -> Dictionary: return {"dish": dish, "name": "", "price": 1})
		rec.wait = 1.0
		rec.owner = Cafe.my_key()
		cafe.party.rest = 99
		var worth := [0]
		if plan[2]:
			cafe.party.now = {"who": "gus", "tale": "gus", "kind": "birthday", "title": "Aunt Ottilie's birthday", "place": at.sign, "size": mini(8, cafe.site(at.sign).places.size()), "mains": ["crab_cakes", "garden_soup"], "day": Clock.day(), "stage": "booked", "by": {}, "moved": false}
			cafe.party._tell()
			for i in 2:
				CafePass.put(_piece("pass_"), Baking.item("honey_cake", 3), -1, Cafe.my_key(), "Hazel")
				worth[0] += CafeMenu.worth("bake:honey_cake") * 6
		me().teleport(Vector3(7.6, 1.35, -43.6))
		var from := Clock.now
		await until(func() -> bool:
			for v: Dictionary in cafe.visits.values():
				if v.phase == "waiting" and v.wait > 14.0:
					worth[0] += CafeMenu.worth(v.dish)
					cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
			for id: int in cafe.left.keys():
				if cafe.left[id].t > 6.0:
					cafe.settle(id)
			return Clock.part() > 0.79 or plan[2] and cafe.party.now.is_empty(), 900.0)
		var t: Dictionary = rec.today if int(rec.today.guests) > 0 else rec.last
		print("  ECON evening, %s: %d plates, $%d in, $%d tips, $%d of ingredients, $%d above them in %.1f minutes" % [plan[0], t.guests, t["in"], t.tips, worth[0], int(t["in"]) + int(t.tips) - worth[0], (Clock.now - from) / 60.0])
