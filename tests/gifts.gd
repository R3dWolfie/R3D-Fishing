extends Bot
## tools/test.sh gifts: presents, the little winter tree and the cosy things. Alone, then a host
## and a guest who leaves and comes back, with the world closed and opened again in between.

const PORT := 24967
const PIER := Vector3(0.0, 1.35, -50.0)
const BESIDE := Vector3(0.6, 1.35, -51.7)

var t: Together
var g: Gifts
var b: Base
var sync := ""
var noted: Array[String] = []
var moss := "Moss".sha256_text()


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	t = world.together
	g = t.gifts
	b = world.base
	t.noted.connect(func(line: String) -> void: noted.append(line))
	match role:
		"host": await _host()
		"guest": await _guest()
		_: await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _mark(name_: String) -> void:
	FileAccess.open(sync.path_join(name_), FileAccess.WRITE).store_8(1)


func _until_mark(name_: String, seconds := 25.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(sync.path_join(name_)), seconds)


func _calm() -> void:
	world.lurker.set_physics_process(false)
	world.neighbours.set_physics_process(false)
	Controls.set_menu_open(false)


func _prompt(words: String, seconds := 3.0) -> bool:
	return await until(func() -> bool: return me().hands.prompt.contains(words), seconds)


func _hold(action: String, seconds: float) -> void:
	press(action)
	await wait(seconds)
	press(action, false)
	await wait(0.08)


func _pack(items: Dictionary) -> void:
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	Save.hot = 0
	Save.give(items)
	me().pick(0)


func _presents() -> Array:
	return Save.pack.keys().filter(func(id: String) -> bool: return Present.is_one(id))


func _all(kind: String) -> Array:
	return b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == kind)


func _one(kind: String) -> Base.Piece:
	var list := _all(kind)
	return list[0] if not list.is_empty() else null


func _put(kind: String, at: Vector3, yaw := 0.0, data := {}) -> Base.Piece:
	var id := b._next_id
	b._add.rpc(id, kind, Vector3i.ZERO, 0, at, yaw, data, false)
	return b.pieces[id]


func _clear() -> void:
	for id: int in b.pieces.keys():
		b._remove.rpc(id)


func _wrapped(item: String, n: int, by := "Clover") -> String:
	var out := Present.pack(item, n, {}, 2, 0, Present.my_token() if by == "Clover" else by.sha256_text(), by)
	Present.learn(out)
	return out


# ------------------------------------------------------------------ alone

func _solo() -> void:
	Save.player_name = "Clover"
	Net.play_solo()
	await wait(0.4)
	_calm()
	open_test_ideas()
	me().teleport(PIER)
	await wait(0.3)
	_names()
	await _wrap()
	await _down_and_back()
	await _opening()
	await _tickets()
	await _tree()
	await _winter()
	await _islander()
	await _neighbour()
	await _records()
	await _tea()
	await _lights()
	await _seats()
	await _small()
	await _aboard()
	await _again()


func _names() -> void:
	var token := Present.my_token()
	var a := Present.pack("honey_biscuit", 3, {}, 2, 1, token, "Clover")
	var c := Present.pack("honey_biscuit", 3, {}, 2, 1, token, "Clover")
	check(a != c and a.length() <= 64 and Present.learn(a) and Present.learn(c), "two of the same are two presents, and the name fits every list: %d" % a.length())
	var it := Present.read(a)
	check(it.item == "honey_biscuit" and it.n == 3 and it.paper == 2 and it.pattern == 1 and it.name == "Clover" and Present.mine(a), "what went in is what's in it")
	var fish := Present.pack("catch:sprat", 1, {"weight": 0.734, "value": 9}, 9, 3, token, "Ünderwåter Friends")
	it = Present.read(fish)
	check(fish.length() <= 64 and it.item == "catch:sprat" and absf(it.weight - 0.734) < 0.0001 and it.value == 9 and it.name.begins_with("Ünderw"), "a fish keeps its weight and price, a long name is cut whole: %s, %d" % [it.get("name"), fish.length()])
	var odd := ["wrap_", "wrap_" + "A".repeat(59), "wrap_%%%", a + "AAAA" + "A".repeat(20), "wrap_" + "~".repeat(30), a.left(12)]
	check(odd.all(func(s: String) -> bool: return not Present.learn(s) and Present.read(s).is_empty()), "made up names are no presents")
	check(not Present.learn(Present.pack("gold_ribbon", 1, {}, 0, 0, token, "x")) and not Present.learn(Present.pack("gift_box", 1, {}, 0, 0, token, "x")) and not Present.fits(a), "ribbons, empty boxes and presents don't go in one")
	check(HandOver.givable(a) and Save.slots_used({a: 1, c: 1}) == 2 and PackOrder.kind_of(a) == PackOrder.HOME and not Tidy.carries(a), "it can be handed over, takes a place of its own and stays put when you tidy")
	check(Present.rattle(Present.read(Present.pack("stone", 5, {}, 0, 0, token, "x"))).contains("heavy") and Present.rattle(it).contains("sea"), "a shake says a little")
	check(Items.name_of(a) == "Present" and Items.name_of(_wrapped("poppy", 2, "Hazel")) == "Present from Hazel", "and whose it is")
	for item: String in ["gift_box", a, fish]:
		check(Items.mesh_of(item).get_surface_count() == 1, "%s has a look" % item.left(8))


func _wrap() -> void:
	_pack({"fibre": 6, "wood": 2, "poppy": 2, "honey_biscuit": 5})
	var recipe := Items.RECIPES.find_custom(func(r: Dictionary) -> bool: return r.gives == Present.BOX)
	check(recipe >= 0 and Items.RECIPES[recipe].at == "hand" and b.craft(recipe, 1) == "", "a gift box is made by hand")
	await wait(0.2)
	check(Save.count(Present.BOX) == 1 and Save.count("fibre") == 3, "from fibre and driftwood")
	me().hold_item(Present.BOX)
	me().pitch = 0.0
	await wait(0.2)
	check(me().hands.keys.contains("Put something in") and me().hands.keys.contains("Plain paper"), "the box says what it's for: %s" % me().hands.keys)
	await tap("pick_piece")
	await tap("turn")
	check(g.paper == 2 and g.pattern == 1, "right mouse takes the poppies for the paper, R the next pattern")
	await tap("reel")
	await wait(0.2)
	check(main.hud.panels.kind == "wrap", "the left mouse asks what goes in")
	var slots: Array = main.hud.panels.find_children("*", "HFlowContainer", true, false)[0].get_children()
	var at := GivePage.offers().filter(func(i: String) -> bool: return Present.fits(i)).find("honey_biscuit")
	(slots[at] as Button).pressed.emit()
	await wait(0.2)
	var mine := _presents()
	check(mine.size() == 1 and main.hud.panels.kind == "" and Save.count("honey_biscuit") == 0 and Save.count("poppy") == 1 and Save.count(Present.BOX) == 0, "one click and it's wrapped, in poppy paper")
	check(me().held_item == mine[0] and Present.read(mine[0]).n == 5 and Present.read(mine[0]).paper == 2, "all five of them, and it's in your paws")
	# A flower that is all there is goes in, and the paper stays plain.
	_pack({"gift_box": 1, "poppy": 1})
	g.paper = 2
	g.wrap("poppy", 1)
	check(_presents().size() == 1 and Present.read(_presents()[0]).paper == 0 and Save.count("poppy") == 0, "the only flower isn't spent twice")
	# A fish with its weight.
	Save.bag = [{"species": FishDB.ids().find("sprat"), "weight": 0.5, "value": 7}]
	_pack({"gift_box": 1})
	g.wrap("catch:sprat", 1)
	check(Save.bag.is_empty() and _presents().size() == 1 and absf(Present.read(_presents()[0]).weight - 0.5) < 0.001, "a fish goes in too")
	g.open_mine(_presents()[0])
	check(Save.bag.size() == 1 and Save.bag[0].value == 7 and absf(float(Save.bag[0].weight) - 0.5) < 0.001 and _presents().is_empty(), "and comes out the same")
	Save.bag = []
	# No room.
	_pack({"gift_box": 2, "stone": (Save.slots() - 2) * 20, "plank": 5})
	g.wrap("plank", 2)
	check(_presents().is_empty() and Save.count("plank") == 5 and Save.count(Present.BOX) == 2, "with a full pack nothing is wrapped and nothing is gone")


func _down_and_back() -> void:
	_clear()
	g.people[moss] = ["Moss", 5]
	_pack({})
	var mine := _wrapped("honey_biscuit", 3)
	Save.give({mine: 1})
	me().hold_item(mine)
	face(PIER + Vector3(0, 0, -1.7))
	await wait(0.3)
	check(g.addressee() == [moss, "Moss"] and me().hands.prompt == "For Moss", "it would be for the friend who was here: %s" % me().hands.prompt)
	await tap("turn")
	check(g.addressee()[0] == "" and await _prompt("For anyone"), "R makes it for anyone")
	await tap("turn")
	await tap("reel")
	await wait(0.3)
	var p := _one(Present.KIND)
	check(p != null and p.data["for"] == moss and p.data.by == Present.my_token() and _presents().is_empty(), "a click sets it down for Moss")
	if p == null:
		return
	check(Save.gift_book[world.isles.world_id].out.is_empty() and g.settled.size() == 1, "and the book is closed on both sides")
	check(p.parts.words.text == "For Moss\nfrom Clover", "the tag says so: %s" % p.parts.words.text.replace("\n", " / "))
	me().pick(0)
	me().rest_paws()
	face(p.pos + Vector3.UP * 0.2)
	check(await _prompt("For Moss, from you"), "looking at it: %s" % me().hands.prompt.replace("\n", " / "))
	Save.give({"hammer": 1})
	me().hands.builder.choose("table")
	await wait(0.2)
	await tap("turn")
	check(p.data["for"] == moss, "with the hammer out, R turns the table and leaves the tag alone")
	me().rest_paws()
	await _prompt("For Moss")
	check(b.take_down(p.id).contains("present"), "the hammer doesn't take it: %s" % b.take_down(p.id))
	await tap("turn")
	await wait(0.2)
	check(p.data["for"] == "", "R on it writes another name")
	g._ask_name(p.id, "nobody at all")
	check(p.data["for"] == "", "but only one that exists")
	await wait(0.2)
	g._ask_name(p.id, moss)
	await wait(0.2)
	check(p.data["for"] == moss, "Moss again")
	# Over a restart.
	world.save_world()
	Net.leave()
	await wait(0.2)
	Net.play_solo()
	await wait(0.5)
	_calm()
	me().teleport(PIER)
	p = _one(Present.KIND)
	check(p != null and p.data["for"] == moss and p.data.present == mine and g.people.has(moss), "it still waits when the world opens again")
	me().rest_paws()
	await wait(0.2)
	face(p.pos + Vector3.UP * 0.2)
	check(await _prompt("Take it back"), "and is still yours to take back")
	var full := {"stone": Save.slots() * 20}
	Save.pack = full.duplicate()
	await tap("interact")
	await wait(0.3)
	check(_one(Present.KIND) != null and Save.pack == full, "not into a full pack")
	_pack({})
	me().rest_paws()
	await _prompt("Take it back")
	await tap("interact")
	check(await until(func() -> bool: return Save.count(mine) == 1, 2.0) and _one(Present.KIND) == null and g.parcels.is_empty(), "E takes it back, once")
	check([Gifts.may({"for": moss, "by": "x"}, moss), Gifts.may({"for": moss, "by": "x"}, "y"), Gifts.may({"for": "", "by": "x"}, "y"), Gifts.may({"for": "", "by": "x"}, "x"), Gifts.may({"for": moss, "by": "x"}, "")] == ["open", "", "open", "back", ""], "only the right one may open it")


func _opening() -> void:
	_clear()
	_pack({})
	var it := _wrapped("chocolate", 4, "Hazel")
	Save.give({it: 1})
	me().hold_item(it)
	me().pitch = 0.6
	await wait(0.2)
	noted.clear()
	await tap("turn")
	check(noted.size() == 1 and noted[0].contains("smells good"), "R shakes somebody else's: %s" % [noted])
	await _hold("reel", 0.6)
	check(Save.count(it) == 1, "letting go early keeps it shut")
	Save.pack["stone"] = (Save.slots() - 1) * 20
	Save.touch()
	await _hold("reel", 1.7)
	check(Save.count(it) == 1 and Save.count("chocolate") == 0 and noted.back().contains("stays wrapped"), "with no room for it all it stays wrapped: %s" % noted.back())
	Save.pack.erase("stone")
	await _hold("reel", 1.7)
	check(Save.count(it) == 0 and Save.count("chocolate") == 4 and Save.count("fibre") == 2 and noted.back() == "Chocolate x4 from Hazel", "holding the left mouse opens it: %s" % noted.back())
	check(me().held_item == "chocolate", "and it's in your paws")
	# One that stands there, for you.
	_pack({})
	var stood := _wrapped("plush", 1, "Hazel")
	var p := _put(Present.KIND, PIER + Vector3(0, -0.05, -1.5), PI, {"present": stood, "for": Present.my_token(), "for_name": "Clover", "by": "Hazel".sha256_text(), "by_name": "Hazel"})
	me().rest_paws()
	await get_tree().physics_frame
	face(p.pos + Vector3.UP * 0.2)
	check(await _prompt("For you, from Hazel"), "one that waits for you says so: %s" % me().hands.prompt.replace("\n", " / "))
	await _hold("interact", 1.4)
	await wait(0.2)
	check(Save.count("plush") == 1 and not b.pieces.has(p.id), "holding E opens it")
	# And one that isn't.
	p = _put(Present.KIND, PIER + Vector3(0, -0.05, -1.5), PI, {"present": _wrapped("plush", 1, "Hazel"), "for": moss, "for_name": "Moss", "by": "Hazel".sha256_text(), "by_name": "Hazel"})
	await _prompt("For Moss, from Hazel")
	await _hold("interact", 1.4)
	g._ask_take(p.id, true)
	await wait(0.2)
	g._ask_take(p.id, false)
	await wait(0.2)
	check(b.pieces.has(p.id) and Save.count("plush") == 1, "somebody else's stays shut, whatever you ask")
	_clear()


func _tickets() -> void:
	_pack({})
	var key := world.isles.world_id
	var lost := _wrapped("carrot", 2)
	var there := _wrapped("carrot", 3)
	Save.gift_book = {key: {"out": {"a".repeat(24): lost, "b".repeat(24): there}, "had": []}}
	g.settled.append("b".repeat(24))
	g.send_to(1)
	await wait(0.2)
	check(Save.count(lost) == 1 and Save.count(there) == 0 and Save.gift_book[key].out.is_empty(), "one the host never saw comes back, one it has doesn't")
	g.parcels["c".repeat(24)] = {"to": Present.my_token(), "present": there, "open": false, "from": "Hazel"}
	g.send_to(1)
	g.send_to(1)
	await wait(0.2)
	check(Save.count(there) == 1 and g.parcels.is_empty(), "one that was on its way arrives once, however often it's sent")
	g._parcel(key, "c".repeat(24), there, false)
	check(Save.count(there) == 1, "even when it comes again later")
	g._ask_down("d".repeat(24), there, Vector3(0, 90, 0), 0.0, "")
	g._ask_down("d".repeat(24), "wrap_nonsense", PIER, 0.0, "")
	g._ask_down("short", there, PIER, 0.0, "")
	g._ask_down("e".repeat(24), Present.pack("catch:sprat", 1, {"weight": 4000.0, "value": 900000}, 0, 0, Present.my_token(), "x"), PIER + Vector3(0, 0, -1), 0.0, "")
	await wait(0.3)
	g._ask_down("9".repeat(24), there, PIER + Vector3(0, -0.05, -1.4), 0.0, "7".repeat(64))
	check(_all(Present.KIND).is_empty(), "far away, made up for a stranger or with an impossible fish in it: nothing is set down")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Save.gift_book))
	check(Present.tidy(saved) == Save.gift_book and Present.tidy("x") == {} and Present.tidy({"k": {"out": {"no": 3}, "had": [4]}}) == {}, "the book survives a save, and nonsense doesn't get in")
	# In a chest, and out of the save again.
	var chest := _put("chest", PIER + Vector3(1.0, -0.05, 0), 0.0, {"items": {}})
	b.ask(chest.id, "put", {"paid": {there: 1}})
	Save.pack.erase(there)
	await wait(0.2)
	check(chest.data.items == {there: 1}, "a present goes into a chest")
	Items.LIST.erase(there)
	Items.LIST.erase(lost)
	b.load_state(b.save_state())
	Save.remap_items()
	check(Items.LIST.has(there) and Items.LIST.has(lost) and Save.pack.has(lost), "and the game knows it again after a restart")
	_clear()


func _tree() -> void:
	_clear()
	_pack({"wood": 9, "fibre": 20, "stone": 9, "poppy": 2, "honey_biscuit": 1, "stone_": 0})
	check(b.build(WinterTree.KIND, Vector3i.ZERO, 0, PIER + Vector3(0, -0.05, -1.6), 0.0) == "", "the hammer builds a little tree")
	await wait(0.2)
	var p := _one(WinterTree.KIND)
	check(p != null and p.data.owner == Present.my_token() and Save.count("wood") == 6, "for driftwood, fibre and stones")
	if p == null:
		return
	me().rest_paws()
	face(p.pos + Vector3.UP * 0.8)
	check(await _prompt("Bare as a twig"), "it starts bare")
	me().hold_item("poppy")
	check(await _prompt("E  Hang your poppy on it"), "a flower in your paw can hang on it: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return WinterTree.count(p.data) == 1, 2.0) and Save.count("poppy") == 1, "E hangs it up")
	check(p.parts.hung.filter(func(m: MeshInstance3D) -> bool: return m.mesh != null).size() == 1, "and it's there to see")
	await wait(0.3)
	me().hold_item("honey_biscuit")
	await _prompt("honey biscuit")
	await tap("interact")
	await until(func() -> bool: return WinterTree.count(p.data) == 2, 2.0)
	check(b.why_keep(p.id).contains("off the tree"), "it isn't taken down with things on it")
	check(WinterTree.fits("poppy") and WinterTree.fits("honey_biscuit") and WinterTree.fits("charm_star") and not WinterTree.fits("plank") and not WinterTree.fits("axe") and not WinterTree.fits("gift_box") and not WinterTree.fits("seed_potato") and not WinterTree.fits(_wrapped("poppy", 1)), "small lovely things hang, planks and tools don't")
	me().rest_paws()
	await wait(0.3)
	for i in 2:
		var spot := WinterTree.hung(p.data).find_custom(func(item: String) -> bool: return not item.is_empty())
		var at := p.node.to_global(WinterTree.spots()[spot] - Vector3.UP * 0.05)
		me().rest_paws()
		me().teleport(at + (at - p.pos).normalized() * Vector3(1.3, 0, 1.3) - Vector3.UP * (at.y - PIER.y))
		await wait(0.2)
		face(at)
		check(await _prompt("E  Take the"), "looking at one: %s" % me().hands.prompt)
		await tap("interact")
		await wait(0.4)
	check(WinterTree.count(p.data) == 0 and Save.count("poppy") == 2 and Save.count("honey_biscuit") == 1, "both come off again")
	var full := []
	for i in 12:
		full.append("poppy")
	p.data["hung"] = full
	b._tell(p)
	me().hold_item("poppy")
	await wait(0.2)
	check(not me().hands.prompt.contains("Hang"), "twelve is all it holds")
	check(WinterTree.request(b, p, 1, "gift_hang", {"side": 3, "item": "poppy"}, {"poppy": 1}) != "" and WinterTree.request(b, p, 1, "gift_hang", {"side": 3, "item": "poppy"}, {}) != "" and WinterTree.request(b, p, 1, "gift_unhang", {"side": 40, "item": "poppy"}, {}) != "", "and the host counts too")
	p.data["hung"] = []
	b._tell(p)
	me().teleport(PIER)


func _winter() -> void:
	_clear()
	var day := Clock.day()
	while Seasons.festival(day) != Seasons.WINTER:
		day += 1
	var before := Clock.now
	Clock.now = (day - 1) * Clock.DAY + Clock.DAY * 0.05
	check(Seasons.festival_now() == Seasons.WINTER, "it's the morning of Star fishing")
	g.tree.morning()
	check(_all(Present.KIND).is_empty(), "without a tree nobody leaves anything")
	_put(WinterTree.KIND, PIER + Vector3(0.9, -0.05, 1.2), 0.0, {"owner": moss})
	var own := _put(WinterTree.KIND, PIER + Vector3(-0.6, -0.05, -4.0), 0.0, {"owner": Present.my_token()})
	g.tree.morning()
	g.tree.morning()
	var found := _all(Present.KIND)
	check(found.size() == 1 and found[0].pos.distance_to(own.pos) < 1.2 and found[0].data["for"] == Present.my_token(), "one present lies under your own tree")
	if found.is_empty():
		return
	check(", ".join(Gifts.tag_words(found[0].data, Present.my_token())) == "For you, from the islanders", "from the islanders")
	g.load_state(g.save_state())
	g.tree.morning()
	check(_all(Present.KIND).size() == 1, "once, over a restart too")
	_pack({})
	me().rest_paws()
	me().teleport(found[0].pos + Vector3(1.0, 0.05, 1.0))
	await wait(0.2)
	face(found[0].pos + Vector3.UP * 0.2)
	await _prompt("For you")
	await _hold("interact", 1.4)
	await wait(0.2)
	var got: Array = WinterTree.SURPRISES.filter(func(row: Array) -> bool: return Save.count(row[0]) == row[1])
	check(got.size() == 1, "something small is in it: %s" % [Save.pack])
	check(WinterTree.SURPRISES.all(func(row: Array) -> bool: return Items.LIST.has(row[0]) and Present.fits(row[0])), "all they give exists")
	Clock.now = before
	me().teleport(PIER)


func _islander() -> void:
	_clear()
	Clock.now = floorf(Clock.now / Clock.DAY) * Clock.DAY + Clock.DAY * 0.30
	var quests := world.isles.quests
	var site: IsleSite = world.isles.sites[1]
	me().teleport(site.home + Vector3(0, 1.0, 1.5))
	await wait(0.6)
	var at: Vector3 = site.actor.schedule(Clock.now).at
	me().teleport(at + Vector3(1.2, 0.4, 0.9))
	await wait(0.6)
	var who: Dictionary = IsleStories.PEOPLE[1]
	var liked := _wrapped("kettle_mint", 1)
	var second := _wrapped("kettle_mint", 1)
	_pack({liked: 1, second: 1})
	me().hold_item(liked)
	var hearts := int(quests._books[1].hearts.get(who.id, 0))
	face((site.actor.schedule(Clock.now).at as Vector3) + Vector3.UP * 0.9)
	check(await _prompt("E  Give %s your present" % who.name), "an islander takes a present: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return Save.count(liked) == 0, 2.0), "E gives it")
	check(int(quests._books[1].hearts.get(who.id, 0)) == hearts + 2, "wrapped, something they like is two hearts and not one")
	await wait(0.5)
	me().hold_item(second)
	face((site.actor.schedule(Clock.now).at as Vector3) + Vector3.UP * 0.9)
	await _prompt("Give")
	noted.clear()
	await tap("interact")
	await wait(0.4)
	check(Save.count(second) == 1 and int(quests._books[1].hearts.get(who.id, 0)) == hearts + 2 and noted.size() > 0 and noted[0].contains("today"), "one a day, and the second comes back: %s" % [noted])
	me().teleport(PIER)
	await wait(0.2)


func _neighbour() -> void:
	var talk := world.neighbours.talk
	talk._peers[1] = {"hearts": {}, "days": {}}
	world.neighbours.homes[901] = {"who": "fig", "leaving": false, "plan": {}, "parcel": "", "phase": "waiting"}
	var row: Dictionary = NeighbourPeople.PEOPLE.fig
	var likes: String = row.likes[0]
	var said := _quiet_unwrap(likes)
	check(said[0] == "" and int(talk._peers[1].hearts.fig) == 3 and said[1].begins_with("All wrapped up"), "a neighbour likes it better wrapped: %s" % [said])
	check(_quiet_unwrap(likes)[0].contains("today") and int(talk._peers[1].hearts.fig) == 3, "once a day")
	talk._peers[1].days = {}
	check(_quiet_unwrap(row.dislike)[1].contains("bow") and int(talk._peers[1].hearts.fig) == 4, "and is kind about the rest")
	world.neighbours.homes.erase(901)
	talk._peers.erase(1)


## Without a body to pause.
func _quiet_unwrap(item: String) -> Array:
	world.neighbours.homes[901].plan = NeighbourPose.still(PIER, "idle")
	return world.neighbours.talk.unwrap(1, 901, item)


func _records() -> void:
	_clear()
	_pack({"plank": 9, "copper": 9, "gear": 3})
	check(b.build(CosyCorner.RECORDS, Vector3i.ZERO, 0, PIER + Vector3(0, -0.05, -1.5), 0.0) == "", "a record player is built")
	await wait(0.2)
	var p := _one(CosyCorner.RECORDS)
	me().rest_paws()
	face(p.pos + Vector3.UP * 0.2)
	check(await _prompt("E  Play “Warm kettle”"), "it offers the first record: %s" % me().hands.prompt)
	var heard := []
	for i in 5:
		await wait(0.3)
		await tap("interact")
		await wait(0.5)
		heard.append(CosyCorner.playing(p.data))
	check(heard == [1, 2, 3, 4, 0], "E goes through all four and off again: %s" % [heard])
	p.data = {"tune": 2, "since": Clock.now - 5.0}
	b._tell(p)
	await wait(0.7)
	check(g.record_near and g._music.playing and absf(g._music.get_playback_position() - CosyCorner.needle(p.data)) < 1.2, "it plays from the right place: %.2f and %.2f" % [g._music.get_playback_position(), CosyCorner.needle(p.data)])
	check(t.sweet.music_near(PIER), "and two could dance to it")
	for i in range(1, 5):
		var wave := CosyCorner.stream(i)
		check(wave.get_length() > 25.0 and wave.loop_mode == AudioStreamWAV.LOOP_FORWARD, "“%s” is %.0f s and goes round" % [CosyCorner.TUNES[i - 1][0], wave.get_length()])
	me().teleport(PIER + Vector3(0, 0, 40))
	await wait(0.7)
	check(not g.record_near and not g._music.playing, "far away it's quiet")
	me().teleport(PIER)
	check(CosyCorner.change(g, 1, CosyCorner.RECORDS, {}, "gift_record", 9, "") != "" and CosyCorner.change(g, 1, CosyCorner.TEA, {}, "gift_record", 1, "") != "", "there is no ninth record")


func _tea() -> void:
	_clear()
	_pack({"lavender": 1, "kettle_mint": 3, "plank": 1})
	var p := _put(CosyCorner.TEA, PIER + Vector3(0, -0.05, -1.4))
	me().rest_paws()
	face(p.pos + Vector3.UP * 0.7)
	check(await _prompt("Bring mint"), "an empty kettle says what it wants")
	me().hold_item("kettle_mint")
	check(await _prompt("E  Put your kettle mint in"), "mint goes in: %s" % me().hands.prompt)
	await tap("interact")
	await until(func() -> bool: return int(p.data.get("cups", 0)) == 6, 2.0)
	check(int(p.data.get("cups", 0)) == 6 and Save.count("kettle_mint") == 2 and p.parts.steam.visible, "six cups from one, and it steams")
	await wait(0.3)
	me().rest_paws()
	Save.drink = 40.0
	Save.buffs.erase("warm")
	check(await _prompt("E  Pour a warm cup"), "then it pours: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await until(func() -> bool: return Save.buffs.has("warm"), 2.0)
	check(int(p.data.cups) == 5 and Save.drink > 60.0 and float(Save.buffs.warm) > 200.0, "a cup helps against thirst and keeps you warm")
	var d := {"cups": 10, "leaf": "kettle_mint"}
	check(CosyCorner.change(g, 1, CosyCorner.TEA, d, "gift_brew", 0, "kettle_mint") != "" and CosyCorner.change(g, 1, CosyCorner.TEA, d, "gift_brew", 0, "plank") != "" and d.cups == 10, "a full kettle and a plank are refused")
	check(CosyCorner.change(g, 1, CosyCorner.TEA, {"cups": 0}, "gift_pour", 0, "") != "", "an empty one doesn't pour")
	check(Items.LIST.has("meal_mint_tea_3") and Items.LIST.meal_mint_tea_3.buff == "warm" and Cookbook.fresh("kettle_mint") and Items.LIST.has("chopped_kettle_mint") and Cookbook.pick("pot", [{"id": "honey"}, {"id": "kettle_mint"}]) == "mint_tea", "kettle mint has a dish of its own")


func _lights() -> void:
	_clear()
	_pack({"rope": 3, "glass": 3, "copper": 3, "hammer_": 0})
	var a := _put("flag_post", PIER + Vector3(-1.2, -0.05, -2.0))
	var c := _put("flag_post", PIER + Vector3(1.2, -0.05, -2.0))
	Save.give({"hammer": 1})
	await wait(0.3)
	me().hands.builder.choose(CosyCorner.LIGHTS)
	me().pitch = 1.2
	await wait(0.2)
	check(me().hands.prompt.contains("Aim at a wall"), "the sky holds nothing: %s" % me().hands.prompt)
	face(a.pos + Vector3(0, 2.0, 0))
	check(await _prompt("LMB  Hang one end here"), "a post does")
	await tap("reel")
	check(not FairyLights.from.is_empty(), "one end hangs")
	face(c.pos + Vector3(0, 2.0, 0))
	check(await _prompt("LMB  Hang the other end here"), "and the other: %s" % me().hands.prompt)
	await tap("turn")
	await tap("reel")
	await wait(0.4)
	var p := _one(FairyLights.KIND)
	check(p != null and Save.count("rope") == 2 and p.data.shape == 1 and FairyLights.ends(p.data) == [a.id, c.id], "a string of stars hangs between them")
	if p == null:
		return
	check(FairyLights.point(FairyLights.reach(p.data), 0.5).y < -0.15, "and sags a little")
	var before := b.save_state().size()
	b.load_state(b.save_state())
	check(b.pieces.size() == before and _one(FairyLights.KIND) != null, "it's saved with the world")
	p = _one(FairyLights.KIND)
	me().rest_paws()
	await wait(0.2)
	face(p.pos + FairyLights.point(FairyLights.reach(p.data), 0.5) - Vector3.UP * 0.03)
	check(await _prompt("E  Put them out"), "looking at it: %s" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(p.data.on == false, "E puts them out")
	Save.pack.erase("wood")
	check(b.take_down(a.id) == "", "a post is taken down")
	await wait(0.3)
	check(_one(FairyLights.KIND) == null and Save.count("rope") == 3 and Save.count("glass") == 3 and b.pieces.has(c.id), "and its string comes down into the same pack")
	_put(FairyLights.KIND, PIER + Vector3(0, 2, 0), 0.0, {"to": Vector3(2, 0, 0), "a": 4242, "b": 0, "shape": 0, "build_cost": {"rope": 1}})
	await wait(2.4)
	check(_one(FairyLights.KIND) == null and Save.count("rope") == 4, "one whose wall is gone comes down by itself")
	g._ask_string(PIER + Vector3(0, 30, 0), PIER + Vector3(2, 30, 0), 0, {"rope": 1, "glass": 1, "copper": 1}, {})
	await wait(0.3)
	g._ask_string(PIER, PIER + Vector3(0, 0, 60), 0, {"rope": 1, "glass": 1, "copper": 1}, {})
	check(_one(FairyLights.KIND) == null, "in the air or too long, the host says no")
	me().rest_paws()


func _seats() -> void:
	_clear()
	_pack({})
	for spec: Array in [[CosyCorner.CHAIR, Vector3(0, -0.05, -2.2)], [CosyCorner.NEST, Vector3(0, -0.05, -2.4)]]:
		var p := _put(spec[0], PIER + spec[1])
		me().teleport(PIER)
		await wait(0.3)
		face(p.pos + Vector3.UP * 0.35)
		check(await _prompt("E  Sit"), "%s: %s" % [spec[0], me().hands.prompt])
		await tap("interact")
		await wait(0.4)
		check(me().sitting and Vector2(me().global_position.x - p.pos.x, me().global_position.z - p.pos.z).length() < 0.5, "you sit in it")
		await tap("up")
		await wait(0.4)
		check(not me().sitting and me().global_position.distance_to(p.pos) > 0.7, "and get up in front of it")
		_clear()
	check(Snug.wide(CosyCorner.NEST) and not Snug.wide(CosyCorner.CHAIR) and Snug.wide(ReefHome.WINDOW), "the cushions and the bubble window have room for two, the chair for one")
	for z: float in [0.0, -0.2, -0.44, -0.8]:
		check(ReefFittings.swell(z) * ReefShape.TUBE < 1.54, "the bubble keeps clear of the next side at %.2f" % z)


func _small() -> void:
	_clear()
	check(CosyCorner.PIECES.keys().all(func(kind: String) -> bool: return Ideas.for_piece(kind) == "cosy_corners") and CosyCorner.ON_WALLS.keys().all(func(kind: String) -> bool: return Ideas.for_piece(kind) == "cosy_corners"), "one idea opens all of them")
	var seen := {}
	for id: String in Ideas.LIST:
		if Ideas.LIST[id].branch == "Home":
			check(not seen.has(Ideas.LIST[id].card), "%s has a place of its own" % id)
			seen[Ideas.LIST[id].card] = true
	for kind: String in CosyCorner.PIECES.keys() + CosyCorner.ON_WALLS.keys() + [WinterTree.KIND, Present.KIND]:
		var mesh := Pieces.sample(kind)
		check(mesh != null and mesh.get_aabb().size.length() > 0.2, "%s has a look" % kind)
	check(Cosy.given(CosyCorner.TEA, {}) == ["fire"] and Cosy.given(CosyCorner.NEST, {}) == ["seat", "soft"] and Cosy.given(CosyCorner.CLOCK, {}) == ["walls"] and Cosy.given(CosyCorner.RECORDS, {}) == ["keepsake"] and Cosy.given(WinterTree.KIND, {}) == ["light", "green"] and Cosy.given(CosyCorner.LIGHTS, {}) == ["light"], "cosy rooms count them")
	# A ship in a bottle.
	_put(CosyCorner.BOTTLE, PIER + Vector3(0, -0.05, -1.3))
	var p := _one(CosyCorner.BOTTLE)
	check(not CosyCorner.show_ship(world, {}, false), "no ship, an empty sea")
	for kind: String in [Ship.ACORN, Ship.HAZELNUT, Ship.WALNUT, Ship.WILLOW]:
		var ship := CosyCorner.mini_ship(kind, {"hull": 3}, -1)
		check(ship != null and ship.scale.x < 0.12 and ship.find_children("*", "MeshInstance3D", true, false).size() > 2, "%s fits into a bottle" % kind)
		ship.free()
	me().rest_paws()
	face(p.pos + Vector3.UP * 0.12)
	check(await _prompt("A bottle with a sea in it"), "it says what it waits for")
	for season in 4:
		check(CosyLooks.wreath(season).get_aabb().size.x > 0.6, "a wreath for season %d" % season)
	check(WallSnap.HANGS == ["trophy", "tool_wall"] and Pieces.plain("trophy_hung").get_aabb().position.y > 1.0 and Pieces.plain("trophy").get_aabb().position.y < 0.05 and Pieces.plain("tool_wall_hung").get_aabb().position.y > 0.8, "boards on a wall have no legs")
	_clear()


## The same tree, records and tea on the Willow's deck.
func _aboard() -> void:
	_clear()
	Net.set_rule("free_building", true)
	var yard := world.shipyard
	var ship: Ship = null
	for z in range(-19, -10):
		for side: Array in [[Vector3i(-1, 0, z), 0], [Vector3i(1, 0, z), 2]]:
			if ship != null or not b.why_not(ShipDock.HOUSEBOAT, side[0], side[1]).is_empty():
				continue
			me().teleport(Pieces.center(side[0] + Pieces.DIRS[side[1]]) + Vector3(0, 0.05, 0))
			await wait(0.3)
			b.build(ShipDock.HOUSEBOAT, side[0], side[1], Vector3.ZERO, 0.0)
			await wait(0.3)
			var dock := b.piece_in(Base.key(side[0], 1))
			if dock != null:
				yard.buy(dock.id, "build", {})
				await wait(0.3)
				ship = yard.moored(dock.id)
	check(ship != null, "a Willow lies at its dock")
	if ship == null:
		return
	ship.build_left = 0.02
	await wait(0.6)
	var y := WillowModel.DECK_Y
	check(Cabin.allowed(WinterTree.KIND) == "" and Cabin.allowed(CosyCorner.TEA) == "" and Cabin.allowed(CosyCorner.RECORDS) == "" and Cabin.allowed(CosyCorner.NEST) == "" and Cabin.allowed(CosyCorner.CHAIR) != "" and Cabin.allowed(FairyLights.KIND) != "" and Cabin.allowed(CosyCorner.CLOCK) != "" and Cabin.allowed(Present.KIND) != "", "the tree, records, tea and cushions go aboard, what hangs or slides stays ashore")
	var tree := ship.cabin.add(WinterTree.KIND, Vector3i(-1, -1, 0), Vector3(0.4, y, 0.2), 0.0)
	var player := ship.cabin.add(CosyCorner.RECORDS, Vector3i(-1, -1, 0), Vector3(-1.0, y, 0.2), 0.0)
	var kettle := ship.cabin.add(CosyCorner.TEA, Vector3i(-1, -1, 0), Vector3(-0.9, y, -1.4), 0.0)
	await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 6.0)
	me().teleport(b.pieces[ship.dock].node.global_transform * Vector3(HouseboatDock.SIDE, 0.05, 1.5))
	await wait(0.3)
	face(ship.global_position + Vector3.UP * 0.8)
	await _prompt("E  Board")
	await tap("interact")
	await until(func() -> bool: return ship.rider(1) >= 0, 3.0)
	await wait(0.5)
	await tap("up")
	await until(func() -> bool: return me().deck.up, 2.0)
	check(me().deck.up, "aboard and on your feet")
	_pack({"poppy": 1, "lemon": 1})
	for step: Array in [[tree, Vector3(0.4, 0.75, 0.2), "poppy", "Hang your poppy", "interact"], [kettle, Vector3(-0.9, 0.6, -1.4), "lemon", "Put your lemon in", "interact"], [player, Vector3(-1.0, 0.4, 0.2), "", "Play", "interact"], [tree, Vector3(0.4, 0.75, 0.2), "", "Take the poppy", "interact"]]:
		me().deck.at = Vector3(-0.3, ship.deck_height(Vector3(-0.3, y, -0.75)), -0.75)
		me().deck.landed = true
		if step[2]:
			me().hold_item(step[2])
		else:
			me().rest_paws()
		await wait(0.4)
		var spot: Vector3 = ship._body.global_transform * (Vector3(0, y, 0) + step[1])
		if step[3] == "Take the poppy":
			var n := WinterTree.hung(tree.data).find("poppy")
			spot = ship._body.global_transform * (tree.pos + WinterTree.spots()[maxi(0, n)] - Vector3.UP * 0.05)
		face(spot)
		check(await _prompt(step[3]), "on deck: %s" % me().hands.prompt.replace("\n", " / "))
		await tap(step[4])
		await wait(0.4)
	check(Save.count("poppy") == 1 and Save.count("lemon") == 0 and WinterTree.count(tree.data) == 0 and int(kettle.data.get("cups", 0)) == 4 and CosyCorner.playing(player.data) == 1, "hung, taken off, brewed and played: %s" % [Save.pack])
	await wait(0.6)
	check(g.record_near and g._music.playing, "and the music sails along")
	check(GiftThings.request_aboard(yard, ship, tree, 1, 0, {"do": "gift_hang", "n": 0, "item": "poppy"}) != "" and GiftThings.request_aboard(yard, ship, tree, 1, 5, {"do": "gift_hang", "n": 90, "item": "poppy"}) != "" and GiftThings.request_aboard(yard, ship, tree, 1, 5, {"do": "gift_unhang", "n": 0, "item": "poppy"}) != "", "odd requests are turned down there too")
	tree.data["hung"] = ["poppy"]
	check(ship.cabin.why_keep(tree.id).contains("off the tree"), "a tree with things on it stays")
	yard.order(ship.id, "leave")
	await wait(0.5)
	me().teleport(PIER)
	Net.set_rule("free_building", false)
	_clear()


## A world from before all this, and everything through a save.
func _again() -> void:
	var state := t.save_state()
	state.erase("gifts")
	t.load_state(state)
	check(g.people.is_empty() and g.parcels.is_empty() and g.settled.is_empty(), "a world from before opens with nothing in the book")
	g.load_state({"people": {"x": 1, moss: ["Moss", 3]}, "settled": [1, "f".repeat(24)], "parcels": {"no": 3}, "mornings": {moss: 4.0}})
	check(g.people == {moss: ["Moss", 3]} and g.settled == ["f".repeat(24)] and g.parcels.is_empty() and g.mornings == {moss: 4}, "and nonsense stays out")


# ------------------------------------------------------------------ a host and a guest

func _host() -> void:
	Save.player_name = "Clover"
	check(Net.host({"port": coop_port(PORT), "max_players": 4}) == "", "host starts")
	await wait(0.3)
	_calm()
	open_test_ideas()
	me().teleport(PIER)
	_mark("world")
	if not await until(func() -> bool: return world.players.size() == 2, 25.0):
		check(false, "Hazel joins")
		return
	await _until_mark("guest_here")
	var hazel: Player = world.players.values().filter(func(p: Player) -> bool: return p != me())[0]
	var token: String = g.here[hazel.id]
	_pack({})
	# From paw to paw.
	var first := _wrapped("chocolate", 2)
	Save.give({first: 1})
	me().hold_item(first)
	face(Together.chest(hazel))
	check(await _prompt("E  Hold out a present to Hazel"), "a present is held out like anything else: %s" % me().hands.prompt)
	await tap("interact")
	_mark("held_out")
	check(await until(func() -> bool: return Save.count(first) == 0, 10.0), "Hazel takes it")
	await _until_mark("opened_first")

	# Set down for Hazel.
	var second := _wrapped("plush", 1)
	Save.give({second: 1})
	me().hold_item(second)
	face(PIER + Vector3(-0.9, 0, 0.9))
	await wait(0.6)
	check(g.addressee()[1] == "Hazel", "the friend you looked at comes first: %s" % [g.addressee()])
	await tap("reel")
	check(await until(func() -> bool: return _one(Present.KIND) != null, 3.0), "it's set down")
	var third := _wrapped("candle", 1)
	g.people[moss] = ["Moss", 4]
	b._add.rpc(b._next_id, Present.KIND, Vector3i.ZERO, 0, PIER + Vector3(0.9, -0.05, 0.9), 0.0, {"present": third, "for": moss, "for_name": "Moss", "by": Present.my_token(), "by_name": "Clover"}, true)
	_put(CosyCorner.RECORDS, PIER + Vector3(0, -0.05, 1.8), 0.0, {"tune": 3, "since": Clock.now - 7.0})
	_put(WinterTree.KIND, PIER + Vector3(0, -0.05, -3.4), 0.0, {"owner": token})
	await wait(0.6)
	_mark("stands")
	check(await _until_mark("tricks_done", 30.0), "Hazel tried everything")
	check(_all(Present.KIND).size() == 2, "both presents are still there")

	# Hazel leaves, the world closes and opens again, and hers has waited.
	check(await until(func() -> bool: return world.players.size() == 1, 15.0), "Hazel leaves")
	check(_one(Present.KIND) != null, "her present waits")
	world.save_world()
	Net.leave()
	await wait(0.5)
	check(Net.host({"port": coop_port(PORT), "max_players": 4}) == "", "the world opens again")
	await wait(0.4)
	_calm()
	open_test_ideas()
	me().teleport(PIER + Vector3(0, 0, 3))
	check(_all(Present.KIND).size() == 2 and g.people.has(token), "with both presents, and Hazel's name for the next one")
	_mark("again")
	check(await _until_mark("opened_second", 40.0), "Hazel comes back and opens hers")
	await wait(0.3)
	check(_all(Present.KIND).size() == 1 and g.parcels.is_empty(), "it's gone from the floor and nothing is owed: %s" % [g.parcels])
	check(await until(func() -> bool: return noted.has("Hazel opened your present"), 3.0), "and Clover hears about it")

	# Both at one that's for anyone, in the same moment.
	var shared := _wrapped("sunflower", 5, "Moss")
	_pack({})
	b._add.rpc(b._next_id, Present.KIND, Vector3i.ZERO, 0, PIER + Vector3(-0.9, -0.05, 0.9), 0.0, {"present": shared, "for": "", "for_name": "", "by": moss, "by_name": "Moss"}, true)
	var id := b._next_id - 1
	me().teleport(PIER + Vector3(-0.4, 0, 1.6))
	_mark("race")
	await _until_mark("race_ready")
	g._ask_take.rpc_id(1, id, true)
	await _until_mark("race_done")
	await wait(0.5)
	var theirs := int(FileAccess.get_file_as_string(sync.path_join("race_count")))
	check(Save.count("sunflower") + theirs == 5 and not b.pieces.has(id), "one of you got it, all five: %d and %d" % [Save.count("sunflower"), theirs])

	# The winter morning, for both.
	var day := Clock.day()
	while Seasons.festival(day) != Seasons.WINTER:
		day += 1
	Clock.now = (day - 1) * Clock.DAY + Clock.DAY * 0.05
	check(await until(func() -> bool: return _all(Present.KIND).filter(func(p: Base.Piece) -> bool: return p.data.by == "").size() == 2, 6.0), "on the winter morning there's one for each of you under Hazel's tree")
	_mark("winter")
	await _until_mark("winter_done")
	await wait(0.4)
	_mark("end")
	await wait(0.6)


func _guest() -> void:
	Save.player_name = "Hazel"
	await _until_mark("world", 25.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest connects")
	if not await until(func() -> bool: return Net.active and world.players.size() == 2 and me() != null, 16.0):
		check(false, "guest is in")
		return
	_calm()
	_pack({})
	me().teleport(BESIDE)
	var clover: Player = world.players[1]
	await wait(0.6)
	_mark("guest_here")

	await _until_mark("held_out")
	face(Together.chest(clover))
	check(await _prompt("E  Take a present from Clover"), "a present is held out: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return _presents().size() == 1, 5.0), "and taken")
	var it: String = _presents()[0] if not _presents().is_empty() else ""
	check(Items.name_of(it) == "Present from Clover" and not Present.mine(it), "it says who it's from")
	me().hold_item(it)
	me().pitch = 0.7
	await wait(0.2)
	await _hold("reel", 1.8)
	check(Save.count("chocolate") == 2 and _presents().is_empty() and Save.count("fibre") == 2, "holding the left mouse opens it: %s" % [Save.pack])
	_mark("opened_first")

	await _until_mark("stands")
	await until(func() -> bool: return _all(Present.KIND).size() == 2 and _one(CosyCorner.RECORDS) != null, 3.0)
	me().teleport(PIER + Vector3(0.2, 0, 0.1))
	await wait(0.6)
	var record := _one(CosyCorner.RECORDS)
	check(g.record_near and absf(g._music.get_playback_position() - CosyCorner.needle(record.data)) < 0.6 and CosyCorner.playing(record.data) == 3, "the record plays here too, at the same place: %.2f and %.2f" % [g._music.get_playback_position(), CosyCorner.needle(record.data)])
	# What isn't hers, and other tricks.
	var others: Base.Piece = _all(Present.KIND).filter(func(p: Base.Piece) -> bool: return p.data.for_name == "Moss")[0]
	face(others.pos + Vector3.UP * 0.2)
	check(await _prompt("For Moss, from Clover"), "Moss's present says so: %s" % me().hands.prompt)
	await _hold("interact", 1.5)
	g._ask_take.rpc_id(1, others.id, true)
	await wait(0.3)
	g._ask_take.rpc_id(1, others.id, false)
	await wait(0.3)
	g._ask_name.rpc_id(1, others.id, g.here[me().id])
	await wait(0.3)
	b._request_remove.rpc_id(1, others.id)
	await wait(0.3)
	b._request_build.rpc_id(1, Present.KIND, Vector3i.ZERO, 0, PIER + Vector3(0, 0, -1), 0.0, {"gift_box": 1}, {})
	b._request_use.rpc_id(1, others.id, "toggle", {})
	await wait(0.2)
	g._parcel.rpc_id(1, world.isles.world_id, "a".repeat(24), others.data.present, true)
	g._popped.rpc_id(1, me().id, "wrap_x", Vector3.ZERO, 0.0)
	g._ask_down.rpc_id(1, "b".repeat(24), "wrap_nonsense", PIER, 0.0, "")
	g._ask_use.rpc_id(1, record.id, "gift_record", 77, "", 0)
	g._ask_use.rpc_id(1, record.id, "gift_brew", 0, "kettle_mint", 0)
	await wait(0.5)
	check(b.pieces.has(others.id) and others.data.for_name == "Moss" and _presents().is_empty() and Save.count("candle") == 0, "none of it moves Moss's present")
	check(CosyCorner.playing(record.data) == 3, "or the record")
	# Setting one down twice with the same ticket is one present.
	var mine := Present.pack("carrot", 2, {}, 5, 2, Present.my_token(), "Hazel")
	Present.learn(mine)
	Save.give({mine: 1})
	var ticket := g._let_go(mine)
	g._ask_down.rpc_id(1, ticket, mine, PIER + Vector3(1.0, -0.05, -1.0), 0.0, "")
	g._ask_down.rpc_id(1, ticket, mine, PIER + Vector3(1.0, -0.05, -1.6), 0.0, "")
	await wait(0.6)
	var down := _all(Present.KIND).filter(func(p: Base.Piece) -> bool: return p.data.present == mine)
	check(down.size() == 1 and Save.count(mine) == 0 and Save.gift_book[world.isles.world_id].out.is_empty(), "asked twice, one stands there")
	if not down.is_empty():
		g._ask_take.rpc_id(1, down[0].id, false)
		g._ask_take.rpc_id(1, down[0].id, false)
	check(await until(func() -> bool: return Save.count(mine) == 1, 3.0), "and comes back once")
	await wait(0.3)
	check(Save.count(mine) == 1, "really once")
	_pack({})
	_mark("tricks_done")
	await wait(0.5)
	Net.leave()

	await _until_mark("again", 30.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest comes back")
	if not await until(func() -> bool: return Net.active and world.players.size() == 2 and me() != null, 16.0):
		check(false, "guest is in again")
		return
	_calm()
	await wait(0.6)
	var hers := _all(Present.KIND).filter(func(p: Base.Piece) -> bool: return p.data["for"] == Present.my_token())
	check(hers.size() == 1, "her present is still there")
	if hers.is_empty():
		_mark("opened_second")
		return
	me().teleport(hers[0].pos + Vector3(0.8, 0.05, -0.9))
	await wait(0.4)
	me().rest_paws()
	face(hers[0].pos + Vector3.UP * 0.2)
	check(await _prompt("For you, from Clover"), "and it's for her: %s" % me().hands.prompt.replace("\n", " / "))
	await _hold("interact", 1.6)
	check(await until(func() -> bool: return Save.count("plush") == 1, 4.0), "she opens it")
	_mark("opened_second")

	await _until_mark("race")
	await until(func() -> bool: return _all(Present.KIND).any(func(p: Base.Piece) -> bool: return p.data["for"] == ""), 3.0)
	var anyone: Base.Piece = _all(Present.KIND).filter(func(p: Base.Piece) -> bool: return p.data["for"] == "")[0]
	me().teleport(anyone.pos + Vector3(0.9, 0.05, -0.2))
	await wait(0.5)
	_mark("race_ready")
	g._ask_take.rpc_id(1, anyone.id, true)
	g._ask_take.rpc_id(1, anyone.id, true)
	await wait(1.0)
	FileAccess.open(sync.path_join("race_count"), FileAccess.WRITE).store_string(str(Save.count("sunflower")))
	_mark("race_done")

	await _until_mark("winter")
	check(await until(func() -> bool: return _all(Present.KIND).filter(func(p: Base.Piece) -> bool: return p.data["for"] == Present.my_token() and p.data.by == "").size() == 1, 5.0), "one of the winter presents is Hazel's")
	_mark("winter_done")
	await _until_mark("end", 15.0)
