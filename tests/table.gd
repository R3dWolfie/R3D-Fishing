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
			for part: String in ["fresh", "mixes", "own", "tarts", "modded", "belt", "day", "econ", "econ_away"]:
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
	v.way = {"kind": "foot", "land": row.rest}
	var plan := NeighbourPose.still(row.rest, NeighbourPose.SIT, row.seat, row.face)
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
	check(all == Save.bag.size() and all >= 1, "a fish landed with a rod is remembered (%s)" % str(fresh.caught))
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
	check(_words().contains("Catch of the day, caught by Hazel today. 2 plates of it"), "the board has a hook beside it (%s)" % _words())
	# Three guests, two fish.
	var full := CafeMenu.price("salt_sprat", 1, 3)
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
	check(v.phase == "eating" and v.bill.pay == CafeMenu.price(key, 1, 3) and cafe.view._table.has(v.id), "and eats it, $%d" % (v.bill.pay if v.has("bill") else 0))
	check(await until(func() -> bool: return v.phase == "enjoying", 20.0) and v.hearts >= 3, "%d hearts for an odd one" % v.hearts)
	# From the card again.
	var stove := _piece("stove")
	await _look_at(stove, KitchenRules.CARD, 1.5)
	check(_words().contains("E  Your own dishes") and stove.data.card == key, "its card is up over the stove (%s)" % _words())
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
	for i in 60:
		cafe.guests._order(v, s)
		seen += int(v.dish in ["crab_cakes", "garden_soup"])
	check(v.phase == "waiting" and seen > 36, "they mostly order what they see (%d of 60)" % seen)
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
	check(guest.get("fresh", "") == "caught by Moss today" and guest.bill.pay == CafeMenu.price("salt_sprat", 1, 3) + roundi(CafeMenu.price("salt_sprat", 1, 3) / 3.0), "their own catch, for a third more (%s, $%d)" % [guest.get("fresh", ""), guest.bill.pay])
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
	_signal("done")
	await _await_signal("guest_done", 20.0)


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
