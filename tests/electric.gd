extends Bot
## The electric kitchen: stove, fryer, coffee machine, waffle iron, with and without sparks, for
## yourself, for guests and with people who work there. Alone, then a host and a guest:
## tools/test.sh electric [--solo|--coop]. PART=fryer for one of them, PART=econ measures a day.

const Fixture := preload("res://tests/cafe_fixture.gd")
const O := Vector3(3.0, 1.3, -48.6)          # the middle of the kitchen's back wall
const PARTS := ["money", "crop", "stove", "fryer", "iron", "coffee", "art", "sparks", "saved", "bad", "guests", "crew"]

var _role := "solo"
var _sync := ""
var _part := ""
var b: Base
var cafe: Cafe
var said: Array[String] = []
var at := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	_part = OS.get_environment("PART")
	Engine.max_fps = 0 if _role == "solo" else 90
	await start()
	Settings.now.pause = 0
	world.lurker.set_physics_process(false)
	b = world.base
	cafe = world.cafe
	b.said.connect(func(words: String) -> void: said.append(words))
	match _role:
		"solo": await _solo()
		"host": await _host()
		"guest": await _guest()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _write(what: String, words := "x") -> void:
	var f := FileAccess.open(_sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(words)
	f.close()
	DirAccess.rename_absolute(_sync.path_join(what + ".tmp"), _sync.path_join(what))


func _read(what: String, seconds := 60.0) -> String:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)
	return FileAccess.get_file_as_string(_sync.path_join(what))


func _solo() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	Net.play_solo()
	Controls.set_menu_open(false)
	for part: String in PARTS + ["econ"]:
		if _part == part or _part.is_empty() and part != "econ":
			await call("_" + part)


# ------------------------------------------------------------------ helpers

func _kitchen(sparks := 3000.0) -> void:
	Save.pack.clear()                    # what the parts before made would fill it
	Clock.now = Clock.DAY * 7.2
	var f := Fixture.new()
	for x in range(0, 4):
		for z in range(-16, -13):
			f.put("floor", Vector3i(x, 0, z))
	at = {"stove": f.prop("electric_stove", O + Vector3(-2.2, 0, 0)), "fryer": f.prop("fryer", O + Vector3(0.1, 0, 0)),
		"c1": f.prop("kitchen", O + Vector3(2.3, 0, 0)), "c2": f.prop("kitchen", O + Vector3(4.8, 0, 0))}
	at.coffee = f.prop("coffee_machine", O + Vector3(2.88, 0.93, 0.21))
	at.iron = f.prop("waffle_iron", O + Vector3(5.38, 0.93, 0.21))
	at.icebox = f.prop("cafe_icebox", O + Vector3(5.4, 0, 3.2), 0.0, {"items": {}})
	if sparks >= 0.0:
		at.jar = f.prop("granny_jar", O + Vector3(-3.6, 0, 2.4), 0.0, {"sparks": sparks})
	b.load_state(f.rows)
	b.kitchen.send_to(1)
	me().teleport(O + Vector3(0, 0.1, 2.0))
	await wait(1.3)


func _p(key: String) -> Base.Piece:
	return b.pieces.get(at[key])


func _aim(p: Base.Piece, lane: String) -> void:
	var spot: Vector3 = ElectricData.LANES[p.kind][lane]
	var to := p.node.to_global(spot)
	me().teleport(Vector3(to.x, 1.35, p.node.to_global(Vector3(0, 0, 1.45)).z))
	face(to)
	await wait(0.17)
	face(p.node.to_global(spot))
	await wait(0.05)


func _paws(item := "") -> void:
	if not item.is_empty():
		if Save.count(item) <= 0:
			Save.give({item: 1})
		me().hold_item(item)
		return
	for i in Hotbar.SIZE:
		if Save.hotbar[i] == "":
			me().pick(i)
			return
	Hotbar.put(Save.hot, "")
	me().pick(Save.hot)


func _use(p: Base.Piece, lane: String, item := "", key := "reel") -> void:
	_paws(item)
	await _aim(p, lane)
	await tap(key)
	await wait(0.22)


func _prompt() -> String:
	return (me().hands.prompt + " / " + me().hands.keys).replace("\n", " / ")


## A fish in the tackle box, held in the paw.
func _fish() -> String:
	var w: Vector2 = FishDB.LIST[Cookbook.fish_index("catch:sprat")].weight
	Save._bag_fish(Cookbook.fish_index("catch:sprat"), w.x + (w.y - w.x) * 0.4, true)
	Save.touch()
	return "catch:sprat"


func _drain() -> void:
	_p("jar").data.sparks = 0.0


# ------------------------------------------------------------------ the parts

func _money() -> void:
	var idea: Dictionary = Ideas.LIST[ElectricData.IDEA]
	check(idea.branch == "Big plans" and idea.price == 2500 and idea.needs == "cafe" and idea.pieces == ElectricData.KINDS, "Electric kitchen is a big plan for $%d with all four pieces" % idea.price)
	var there := {}
	for id: String in Ideas.LIST:
		if Ideas.LIST[id].branch == "Big plans":
			there[Ideas.LIST[id].card] = int(there.get(Ideas.LIST[id].card, 0)) + 1
	check(there.values().max() == 1 and not there.has(Vector2i(1, 2)), "no two cards of the row lie on each other, and there's a place free")
	check(Ideas.comes_along(ElectricData.IDEA).size() > 0 and Topics.IDEAS.has(ElectricData.IDEA), "the first piece comes along, and the card shows up some day")
	for kind: String in ElectricData.KINDS:
		var info: Dictionary = Pieces.LIST[kind]
		check(Pieces.sample(kind).get_aabb().size.length() > 0.5 and Ideas.for_piece(kind) == ElectricData.IDEA and info.cost.keys().all(func(id: String) -> bool: return Items.LIST.has(id)) and Power.KINDS[kind].draw <= 4.0, "%s has a picture, a price in parts and %.0f sparks a second" % [info.name, Power.KINDS[kind].draw])
	check(ElectricData.DRAW.electric_stove + ElectricData.DRAW.fryer + ElectricData.DRAW.waffle_iron <= Power.KINDS.turbine.make, "one wind turbine carries the stove and two more")
	for id: String in ["fries", "fish_chips", "crispy_shrimps", "crab_bites", "tempura", "waffle"]:
		check(CafeMenu.exists(id) and not CafeMenu.tags(id).is_empty() and CafeMenu.price(id, 1) > CafeMenu.worth(id) and CafeMenu.key_of(Cookbook.meal(id, 2)) == id, "%s can go on a menu for $%d" % [CafeMenu.title(id), CafeMenu.price(id, 1, 3, 5)])
	check(CafeMenu.key_of(ElectricFood.waffle(["honey", "cherry"], 3)) == "waffle" and Items.name_of(ElectricFood.waffle(["honey", "cherry"], 3)) == "Cherry and honey waffle", "a waffle with something on it is still a waffle")
	for item: String in [ElectricFood.waffle(["ice_cherry", "apple"], 3), "cup_coffee_3", "cup_iced_2", "cup_milk_1", "coffee_beans"]:
		check(Items.mesh_of(item).get_aabb().size.length() > 0.3 and item.length() <= 64, "%s has a shape" % Items.name_of(item))
	Ideas.bought.clear()
	await _kitchen()
	check(b.why_not("fryer", Vector3i.ZERO, 0, O + Vector3(0, 0, 3)).contains("Electric kitchen"), "without the idea none of it can be built")
	Ideas.grant(ElectricData.IDEA)
	check(Ideas.has("cafe") and b.why_not("fryer", Vector3i.ZERO, 0, O + Vector3(0, 0, 3)).is_empty(), "with it a fryer fits on the floor")
	check(b.why_not("waffle_iron", Vector3i.ZERO, 0, O + Vector3(0, 0, 3)).contains("table"), "a waffle iron wants a table")
	Save.give(Pieces.cost_of("fryer", 0))
	me().teleport(O + Vector3(0, 0.1, 4.4))
	var why := b.build("fryer", Vector3i.ZERO, 0, O + Vector3(0, 0, 3), 0.0)
	await wait(0.3)
	var mine := b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "fryer" and p.id != at.fryer)
	check(why.is_empty() and mine.size() == 1 and Save.count("circuit") == 0, "built for what it costs (%s)" % why)
	if not mine.is_empty():
		b.take_down(mine[0].id)
		await wait(0.3)
		check(Save.count("circuit") == 1, "and taken down it all comes back")


func _crop() -> void:
	check(Items.CROPS.has("coffee") and Items.seed_of("coffee") == "coffee_beans" and Items.SEED_PRICES.coffee_beans > 0, "coffee is a crop, its beans are the seed, and the shop sells them")
	var sizes: Array = range(5).map(func(i: int) -> float: return GardenLooks.crop("coffee", i).get_aabb().size.y)
	check(range(1, 5).all(func(i: int) -> bool: return sizes[i] > sizes[i - 1]), "it grows taller with every stage %s" % [sizes.map(func(y: float) -> String: return "%.2f" % y)])
	Clock.now = Clock.DAY * 7.2
	var f := Fixture.new()
	for x in 3:
		f.put("floor", Vector3i(x, 0, -14))
	var id := f.prop("planter", Vector3(3, 1.3, -42))
	b.load_state(f.rows)
	me().teleport(Vector3(3, 1.35, -40.6))
	await wait(0.4)
	var p: Base.Piece = b.pieces[id]
	p.data.plots[0].merge(Garden.plant("coffee", 0), true)
	for i in 60:
		p.data.moisture = 0.6
		p.parts["garden_elapsed"] = 100.0
		Garden.advance(b, p, Clock.DAY / 60.0, 1.0)
	b._tell(p)
	check(Garden.stage(p.data.plots[0].grown) == 4, "ripe after a day (%.2f)" % p.data.plots[0].grown)


func _stove() -> void:
	await _kitchen()
	var p := _p("stove")
	await _use(p, "pan", "crab")
	await _use(p, "pan", "egg")
	check(p.data.get("pan", {}).get("food", []).size() == 2, "the pan takes two things, one after the other (%s)" % _prompt())
	check(await until(func() -> bool: return KitchenRules.lit(p), 3.0), "sparks heat it by themselves, no wood")
	await _aim(p, "pan")
	var began := Clock.now
	var from := KitchenRules.age(p, p.data.pan)
	await until(func() -> bool: return KitchenRules.age(p, p.data.pan) > KitchenRules.GOLD + 0.3, 6.0)
	var pace := (KitchenRules.age(p, p.data.pan) - from) / (Clock.now - began)
	check(absf(pace - 1.4) < 0.08, "1.4 times as fast as a fire (%.2f)" % pace)
	_paws()
	await _aim(p, "pan")
	await tap("reel")
	await wait(0.2)
	check(p.data.pan.has("flip_heat"), "tossed when golden, like in any pan")
	await until(func() -> bool: return not KitchenRules.output(p, "pan").is_empty(), 5.0)
	await _use(p, "pan", "", "interact")
	check(Save.count("meal_crab_cakes_2") + Save.count("meal_crab_cakes_3") == 1, "crab cakes from the electric pan")
	check(await until(func() -> bool: return not KitchenRules.lit(p), 2.0), "with nothing on it the plates go cold and use nothing")
	await _use(p, "fire", "wood")
	check(p.data.get("off", false) and _prompt().contains("switched off"), "the knob turns it off (%s)" % _prompt())
	await _use(p, "fire")
	check(Save.count("wood") == 1 and not p.data.get("off", false), "and on again. Wood stays in the paws")
	# The oven.
	await _use(p, "bake", Baking.tin_item("honey_cake"))
	check(p.data.has("tin"), "a tin goes in the oven (%s)" % _prompt())
	await until(func() -> bool: return KitchenRules.lit(p), 2.0)
	p.data.fire_heat += 21.0
	await until(func() -> bool: return BakeRules.stars_at(BakeRules.baked(p)) == 3, 4.0)
	await _use(p, "bake", "", "interact")
	check(Save.count("bake_honey_cake_3") == 1 and not p.data.has("tin"), "a golden honey cake comes out (%s)" % _prompt())
	# A pot, with the spoon.
	await _use(p, "pot", "pea")
	await _use(p, "pot", "carrot")
	_paws()
	await _aim(p, "pot")
	press("reel")
	var prev := Vector2(0, -31)
	for i in 160:
		var spot := Vector2(0, -31).rotated(i / 60.0 * TAU * 1.05)
		var motion := InputEventMouseMotion.new()
		motion.relative = spot - prev
		me()._unhandled_input(motion)
		prev = spot
		await get_tree().physics_frame
	press("reel", false)
	check(int(p.data.get("pot", {}).get("turns", 0)) >= 1, "stirred round and round (%s)" % p.data.get("pot", {}).get("turns", 0))
	check(b.why_keep(p.id) == "Serve the food first", "it can't be taken down with soup on it")


func _fryer() -> void:
	await _kitchen()
	var p := _p("fryer")
	_paws()
	await _aim(p, "fry")
	check(_prompt().contains("the basket is empty") and _prompt().contains("Hold a potato"), "it says what goes in (%s)" % _prompt())
	await _use(p, "fry", "potato")
	check(Electric.fry(p).food.size() == 1 and _prompt().begins_with("Fries in the basket"), "a potato in the basket (%s)" % _prompt())
	await _use(p, "fry", "", "interact")
	check(Electric.fry(p).food.is_empty() and Save.count("potato") == 1, "and out again while it's raw")
	for row: Array in [["fries", ["potato"], 9.0, 3], ["fish_chips", ["", "potato"], 8.0, 3], ["crispy_shrimps", ["shrimp"], 5.0, 2], ["crab_bites", ["crab"], 15.0, 1], ["tempura", ["kale", "carrot"], 9.0, 3]]:
		for id: String in row[1]:
			await _use(p, "fry", id if not id.is_empty() else _fish())
		_paws()
		await _aim(p, "fry")
		await tap("reel")
		var ok := await until(func() -> bool: return Electric.fry(p).down and KitchenRules.lit(p), 2.0)
		await wait(0.1)
		var bubbles := _prompt()
		await until(func() -> bool: return Electric.fry_age(p) >= row[2], 20.0)
		await tap("reel")
		await wait(0.3)
		var age := Electric.fry_age(p)
		await wait(0.8)
		check(ok and not Electric.fry(p).down and is_equal_approx(age, Electric.fry_age(p)), "%s: down, %.0f s, up, and it stops browning (%s)" % [row[0], age, bubbles])
		_paws()
		await _aim(p, "fry")
		await tap("interact")
		await wait(0.25)
		var item := Cookbook.meal(row[0], row[3])
		check(Save.count(item) == 1 and Electric.fry(p).food.is_empty() and Save.kitchen_learned.has(row[0]), "%s with %d stars, and the recipe stays" % [Items.name_of(item), row[3]])
	await _use(p, "fry", "honey")
	check(Electric.fry(p).food.is_empty(), "honey doesn't go in")


func _iron() -> void:
	await _kitchen()
	var p := _p("iron")
	await _use(p, "iron", "flour")
	await _use(p, "iron", "egg")
	check(int(Electric.iron(p).get("batter", 0)) == 2, "flour and an egg make batter for two (%s)" % _prompt())
	for row: Array in [[5.2, 5.2, 3], [3.0, 3.0, 2], [13.0, 4.0, 1]]:
		if int(Electric.iron(p).get("batter", 0)) == 0:
			p.data.iron.batter = 2
		await _use(p, "iron")
		check(Electric.iron(p).get("food", false), "poured")
		await _use(p, "iron")
		check(Electric.iron(p).get("shut", false) and await until(func() -> bool: return KitchenRules.lit(p), 2.0), "closed, and it heats")
		await wait(0.4)
		var steam := _prompt()
		await until(func() -> bool: return Electric.side_age(p) >= row[0], 20.0)
		await _use(p, "iron")
		check(p.data.iron.has("flip") and steam.contains("It steams"), "it steams, then it's turned over (%s)" % steam)
		await until(func() -> bool: return Electric.side_age(p) >= row[1], 20.0)
		if row[2] == 3:
			await _aim(p, "iron")
			check(_prompt().contains("The steam has stopped"), "the steam says when (%s)" % _prompt())
		await _use(p, "iron")
		check(not Electric.iron(p).shut and Electric.iron_stars(p) == row[2], "opened after %.0f and %.0f s: %d stars" % [Electric.sides(p).x, Electric.sides(p).y, Electric.iron_stars(p)])
		if row[2] == 3:
			await _use(p, "iron", "cherry")
			await _use(p, "iron", "cone_honey")
			await _use(p, "iron", "lemon")
			check(Electric.iron(p).tops == ["cherry", "ice_honey"] and Save.count("lemon") == 1, "a cherry and a scoop of ice cream on it, and no third (%s)" % [Electric.iron(p).tops])
			await _use(p, "iron", "", "interact")
			check(Save.count("waffle_cherry.ice_honey_3") == 1 and Save.kitchen_learned.has("waffle"), "taken: %s" % Items.name_of("waffle_cherry.ice_honey_3"))
		else:
			await _use(p, "iron", "", "interact")
			check(Save.count(Cookbook.meal("waffle", row[2])) == 1, "a plain waffle with %d" % row[2])


func _coffee() -> void:
	await _kitchen()
	var p := _p("coffee")
	for i in 4:
		await _use(p, "cup", "coffee_beans")
	check(int(Electric.coffee(p).get("beans", 0)) == 4, "beans go in")
	# Full, half, and over the rim.
	for row: Array in [[3.15, 3, false], [2.2, 2, false], [4.3, 2, true]]:
		_paws()
		await _use(p, "cup")
		check(not Electric.cup(p).is_empty(), "a cup under it")
		await until(func() -> bool: return KitchenRules.lit(p), 2.0)
		press("reel")
		await until(func() -> bool: return float(Electric.cup(p).get("from", 0.0)) > 0.0, 1.0)
		await wait(row[0])
		press("reel", false)
		await wait(0.5)
		var c := Electric.cup(p)
		check(float(c.from) <= 0.0 and Drinks.stars(c) == row[1] and c.get("spilt", false) == row[2], "held for %.1f s: %.2f full, %d stars%s" % [row[0], c.fill, Drinks.stars(c), ", some in the saucer" if row[2] else ""])
		await _use(p, "cup", "", "interact")
		check(Save.count("cup_coffee_%d" % row[1]) >= 1 and Electric.cup(p).is_empty(), "taken")
	Save.buffs.clear()
	_paws("cup_coffee_3")
	me().teleport(O + Vector3(-1, 0.1, 3.5))
	face(me().eye() + Vector3(0, 0.4, 5))
	await wait(0.2)
	await tap("reel")
	await wait(0.2)
	check(Save.buffs.get("legs", 0.0) > 150.0 and Save.count("cup_coffee_3") == 0, "drunk, and quick on your feet for %.0f s" % Save.buffs.get("legs", 0.0))
	# Ice out of the icebox close by.
	await _use(p, "cup")
	await _aim(p, "cup")
	check(_prompt().contains("Ice in it"), "an icebox near means ice (%s)" % _prompt())
	await tap("pick_piece")
	await wait(0.3)
	check(Electric.cup(p).kind == "iced", "iced coffee")
	Electric.cup(p).fill = 0.95
	b._tell(p)
	await _use(p, "cup", "", "interact")
	check(Save.count("cup_iced_3") == 1, "taken with its ice")


func _art() -> void:
	await _kitchen()
	var p := _p("coffee")
	p.data.coffee = {"beans": 5}
	await _use(p, "cup", "coconut")
	check(int(Electric.coffee(p).get("milk", 0)) == 3, "a coconut is foam for three cups")
	_paws()
	await _use(p, "cup")
	Electric.cup(p).fill = 0.95
	b._tell(p)
	await _aim(p, "cup")
	check(_prompt().contains("Coconut foam on top") and _prompt().contains("Draw in the foam"), "full: foam, or draw (%s)" % _prompt())
	await tap("pick_piece")
	await wait(0.3)
	check(Electric.cup(p).kind == "milk" and int(Electric.coffee(p).milk) == 2, "foam on top")
	await _aim(p, "cup")
	press("reel")
	await wait(0.1)
	check(me().hands.cooking.baking.electric.drawing == p.id, "holding it starts a picture")
	var look := me().yaw
	for i in 110:
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(3.0, 0).rotated(i / 110.0 * TAU)
		me()._unhandled_input(motion)
		await get_tree().physics_frame
	press("reel", false)
	await wait(0.5)
	var art: String = Electric.cup(p).get("art", "")
	check(not art.is_empty() and Drinks.clean_art(art) == art and art.length() <= Drinks.MOST * 2, "the picture is on the cup, %d letters" % art.length())
	check(is_equal_approx(look, me().yaw), "and drawing didn't turn your head")
	await _use(p, "cup", "", "interact")
	var item := "cup_milk_3_" + art
	check(Save.count(item) == 1 and Drinks.price(item) == 14, "taken with its picture, worth $%d" % Drinks.price(item))
	var before := Drinks.points(art)
	Items.LIST.erase(item)
	check(Present.known(item) and Drinks.points(Drinks.art_of(item)) == before, "the game knows it again from its name alone")
	check(DrinkLooks.mesh(Items.LIST[item].dish).get_faces().size() > DrinkLooks.mesh("cup:milk:").get_faces().size(), "and draws it")
	for bad: Variant in ["", "0", "0000", "zz" .repeat(17), "00000000", "V V V V ", "VVVVVV\n", 7, null, "cup", "éééééé"]:
		check(Drinks.clean_art(bad).is_empty(), "no picture: %s" % str(bad).c_escape())
	for bad: Variant in ["cup_milk_4", "cup_milk_3_", "cup_tea_3", "cup_milk_3_000000", "cup_milk_3_VVVVVV_x", "cup_" + "V".repeat(60)]:
		check(not Present.known(bad), "no cup: %s" % bad)


## Sparks that were never there, and sparks that go in the middle of it.
func _sparks() -> void:
	await _kitchen(-1.0)
	for row: Array in [["stove", "pan", "crab", "pan"], ["fryer", "fry", "potato", "fry"], ["iron", "iron", "flour", ""], ["coffee", "cup", "coffee_beans", ""]]:
		var p := _p(row[0])
		await _use(p, row[1], row[2])
		await wait(0.5)
		_paws()
		await _aim(p, row[1])
		check(_prompt().contains("needs sparks") and not _prompt().split(" / ")[0].contains("\n") and not KitchenRules.lit(p), "%s without sparks says so (%s)" % [Pieces.LIST[p.kind].name, _prompt()])
	var stove := _p("stove")
	await wait(3.0)
	check(KitchenRules.age(stove, stove.data.pan) == 0.0 and stove.data.pan.food.size() == 1, "and the food in the pan waits")

	await _kitchen(400.0)
	stove = _p("stove")
	var fryer := _p("fryer")
	var iron := _p("iron")
	stove.data.pot = {"food": [{"id": "pea", "cut": true}], "heat": Electric.heat(stove)}
	stove.data.tin = {"bake": "honey_cake", "heat": Electric.heat(stove)}
	fryer.data.fry = {"food": [{"id": "potato", "cut": false}], "down": false}
	Electric.put_down(fryer, true)
	iron.data.iron = {"batter": 1}
	Electric.pour_batter(iron)
	Electric.set_lid(iron, true)
	await wait(3.0)
	check([stove, fryer, iron].all(func(p: Base.Piece) -> bool: return KitchenRules.lit(p)), "all of them run at once")
	_drain()
	check(await until(func() -> bool: return [stove, fryer, iron].all(func(p: Base.Piece) -> bool: return not KitchenRules.lit(p)), 5.0), "the jar runs dry and they go cold")
	var was := [KitchenRules.age(stove, stove.data.pot), BakeRules.baked(stove), Electric.fry_age(fryer), Electric.iron_age(iron)]
	await wait(20.0)
	var now := [KitchenRules.age(stove, stove.data.pot), BakeRules.baked(stove), Electric.fry_age(fryer), Electric.iron_age(iron)]
	check(was.all(func(x: float) -> bool: return x > 2.0) and range(4).all(func(i: int) -> bool: return is_equal_approx(was[i], now[i])), "twenty seconds later nothing burned or got lost %s" % [was])
	_paws()
	await _aim(fryer, "fry")
	check(_prompt().contains("out of sparks") and _prompt().contains("Pull the basket up"), "it says why (%s)" % _prompt())
	_p("jar").data.sparks = 500.0
	check(await until(func() -> bool: return KitchenRules.lit(fryer) and KitchenRules.lit(stove), 9.0), "sparks again, and it goes on")
	await wait(1.0)
	check(Electric.fry_age(fryer) > was[2] and KitchenRules.age(stove, stove.data.pot) > was[0], "from where it was")
	# A night slept away isn't cooking.
	was = [KitchenRules.age(stove, stove.data.pot), Electric.fry_age(fryer)]
	Clock.now += 300.0
	await wait(1.0)
	check(KitchenRules.age(stove, stove.data.pot) < was[0] + 4.0 and Electric.fry_age(fryer) < was[1] + 4.0, "asleep for five minutes, and it waited (%.1f, %.1f)" % [KitchenRules.age(stove, stove.data.pot), Electric.fry_age(fryer)])
	# Too few: a hand crank's worth for all of it.
	for key: String in ["stove", "fryer"]:
		check(Electric.ready(b.power, _p(key)), "%s is ready again" % key)


func _saved() -> void:
	await _kitchen()
	var p := _p("coffee")
	var art := Drinks.write(PackedVector2Array([Vector2(-0.5, 0.0), Vector2(0.0, 0.5), Vector2(0.5, 0.0), Vector2(0.0, -0.4)]))
	p.data.coffee = {"beans": 5, "milk": 2, "cup": {"kind": "milk", "fill": 0.95, "from": 0.0, "at": Clock.now, "art": art, "done": true}}
	_p("fryer").data.fry = {"food": [{"id": "potato", "cut": false}], "down": false}
	Electric.put_down(_p("fryer"), true)
	_p("iron").data.iron = {"batter": 2}
	Electric.pour_batter(_p("iron"))
	_p("iron").data.iron.tops = []
	_p("stove").data.pan = {"food": [{"id": "crab", "cut": true}], "heat": 0.0}
	await wait(4.0)
	var rows: Array = bytes_to_var(var_to_bytes(b.save_state()))
	var was := [Electric.fry_age(_p("fryer")), KitchenRules.age(_p("stove"), _p("stove").data.pan)]
	b.load_state(rows)
	await wait(0.1)
	check(Electric.cup(_p("coffee")).art == art and int(Electric.coffee(_p("coffee")).beans) == 5, "beans, foam and the picture are still there after loading")
	check(absf(Electric.fry_age(_p("fryer")) - was[0]) < 0.5 and absf(KitchenRules.age(_p("stove"), _p("stove").data.pan) - was[1]) < 0.6, "and the fries go on where they were (%.1f)" % was[0])
	check(int(Electric.iron(_p("iron")).batter) == 1 and Electric.iron(_p("iron")).food, "the batter too")
	var by := 1000.0
	var before := Electric.fry_age(_p("fryer"))
	b.kitchen.shift_times(b.save_state(), by)
	Clock.now += by
	check(absf(Electric.fry_age(_p("fryer")) - before) < 0.5, "a new length of the day moves its times along")
	check(b.why_keep(at.coffee) == "Take the cup first" and b.why_keep(at.fryer) == "Empty the basket first" and b.why_keep(at.iron) == "Take the waffle out first", "none of them comes down with something in it")
	var cost := {}
	Electric.add_refund(_p("coffee"), cost)
	check(cost.get("coffee_beans", 0) == 5, "the beans come back with the machine")


## Words no honest game sends.
func _bad() -> void:
	await _kitchen()
	var k := b.kitchen
	var p := _p("coffee")
	p.data.coffee = {"beans": 5, "milk": 3, "cup": {"kind": "coffee", "fill": 0.95, "from": 0.0, "at": Clock.now}}
	_paws()
	await _aim(p, "cup")
	for card: String in ["x".repeat(400), "0000", "000000000000", "VVVVV", "V V V V "]:
		k.work(p, "art", "cup", 0.0, card)
		await wait(0.2)
		check(String(Electric.cup(p).get("art", "")).is_empty(), "a picture like %s isn't kept" % card.left(12))
	k.work(p, "art", "cup", NAN, "VVVVVVXX")
	await wait(0.2)
	check(Electric.cup(p).get("art", "") == "VVVVVVXX", "a small real one is")
	k.work(p, "art", "cup", 0.0, "XXXXXXVV")
	await wait(0.2)
	check(Electric.cup(p).art == "VVVVVVXX", "and only once")
	for row: Array in [["stop", "cup"], ["pour", "cup"], ["foam", "cup"], ["ice", "cup"], ["dip", "cup"], ["turn", "iron"], ["knob", "cup"], ["", ""], ["cup", "fry"]]:
		var was := str(p.data.coffee)
		k.work(p, row[0], row[1])
		await wait(0.2)
		check(str(p.data.coffee) == was, "%s at a finished cup does nothing" % str(row))
	p.data.coffee.cup = {"kind": "coffee", "fill": 0.0, "from": 0.0, "at": Clock.now - 50.0, "by": 7, "ground": true}
	await wait(0.8)
	check(Electric.cup(p).is_empty(), "a cup somebody on the staff left there is put away")
	# From far away.
	var fryer := _p("fryer")
	fryer.data.fry = {"food": [{"id": "potato", "cut": false}], "down": false}
	me().teleport(O + Vector3(0, 0.1, 7.5))
	await wait(0.3)
	k.work(fryer, "dip", "fry")
	await wait(0.3)
	check(not Electric.fry(fryer).down, "not from seven metres away")
	# Things that don't belong, and stars that aren't there.
	for row: Array in [["load", "fry", "stone"], ["load", "fry", "catch:nothing"], ["take", "fry", "meal_fries_3"], ["take", "fry", "crystal"], ["load", "cup", "potato"], ["fuel", "fry", "wood"]]:
		await _aim(fryer, "fry")
		var reply := {}
		var why: Variant = Electric.apply(k, fryer, row[0], row[1], row[2], reply, {})
		check(why is String and not why.is_empty() and not reply.has("give"), "%s: %s" % [row, why])
	check(Electric.apply(k, _p("stove"), "fuel", "fire", "wood", {}, {}) == "It runs on sparks", "wood in the electric stove")


# ------------------------------------------------------------------ guests

func _restaurant(hearts := 500.0, menu := ["fries", "waffle", "crab_cakes"]) -> void:
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	cafe.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * 7.06
	var f := Fixture.new()
	at = f.hut(true)
	at.fryer = f.prop("fryer", Vector3(5.0, 1.3, -47.2), 0.4)
	at.t2 = f.prop("table", Vector3(8.4, 1.3, -43.2), PI)
	at.coffee = f.prop("coffee_machine", Vector3(8.4, 1.3 + 0.78, -43.2), PI)
	at.t3 = f.prop("table", Vector3(10.3, 1.3, -48.6), 0.0)
	at.iron = f.prop("waffle_iron", Vector3(10.3, 1.3 + 0.78, -48.6), 0.0)
	at.jar = f.prop("granny_jar", Vector3(2.2, 1.3, -48.6), 0.0, {"sparks": 3000.0})
	b.load_state(f.rows)
	for key: Array in [["t2", "coffee"], ["t3", "iron"]]:
		var p: Base.Piece = b.pieces[at[key[1]]]
		p.pos.y = Base.top_of(b.pieces[at[key[0]]])
		b._model(p)
	b.power.invalidate()
	b.kitchen.send_to(1)
	me().teleport(Vector3(7.6, 1.35, -44.2))
	await wait(1.4)
	var rec: Dictionary = cafe.places[at.sign]
	rec.hearts = hearts
	rec.owner = Cafe.my_key()
	rec.menu = menu.map(func(d: String) -> Dictionary: return {"dish": d, "name": "", "price": 1})
	rec.open = true
	rec.wait = 0.5
	cafe.tell(at.sign)


func _seat(phase := "waiting", seconds := 60.0) -> Dictionary:
	var out := [{}]
	await until(func() -> bool:
		for v: Dictionary in cafe.visits.values():
			if v.phase == phase:
				out[0] = v
				return true
		return false, seconds)
	return out[0]


func _guests() -> void:
	await _restaurant()
	var s := cafe.site(at.sign)
	check(s.gear.size() == 3 and s.stoves.size() == 1 and s.cooks.size() >= 3, "the restaurant knows its machines")
	check(ElectricCafe.machine(cafe, s) == null, "no beans, no coffee")
	var v := await _seat()
	check(not v.is_empty() and not v.has("drink"), "and nobody asks for one")
	_p("coffee").data.coffee = {"beans": 12, "milk": 3}
	check(ElectricCafe.machine(cafe, s) == _p("coffee"), "with beans in there is some")
	if v.is_empty():
		return
	var asked := {"": 0, "coffee": 0, "milk": 0, "iced": 0}
	for i in 400:
		ElectricCafe.order(cafe, v, s, cafe.guests._rng)
		asked[v.get("drink", "")] += 1
	check(asked[""] > 40 and asked.coffee > 50 and asked.milk > 40 and asked.iced > 20, "most would like one in the morning, all three kinds %s" % asked)
	# By hand, before the plate.
	v.drink = "milk"
	cafe.guests.publish(v)
	var item := "cup_milk_3_" + Drinks.write(PackedVector2Array([Vector2(-0.4, 0), Vector2(0, 0.5), Vector2(0.4, 0), Vector2(0, -0.4)]))
	var head := cafe.guests.head_of(v)
	me().teleport(Vector3(head.x, 1.35, head.z) + (Vector3(7.6, 0, -43.6) - head).slide(Vector3.UP).normalized() * 1.7)
	_paws()
	face(head)
	await wait(0.3)
	check(_prompt().contains(" and a coconut coffee"), "it says what they'd like with it (%s)" % _prompt())
	_paws(item)
	await wait(0.2)
	face(cafe.guests.head_of(v))
	await wait(0.1)
	check(_prompt().begins_with("LMB  Give"), "with the cup in the paws (%s)" % _prompt())
	await tap("reel")
	await wait(0.3)
	check(v.get("cup", "") == item and Save.count(item) == 0 and int(v.get("drink_due", 0)) == 14, "they have it, $%d" % v.get("drink_due", 0))
	var pay := CafeMenu.price(v.dish, 1, 3, 5)
	cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
	check(int(v.bill.pay) == pay + 14 and not v.has("drink_due"), "on the bill with the dish: $%d" % v.bill.pay)
	check(ElectricCafe.by_hand(cafe, v, item) != "", "one drink is enough")
	# After the plate, and somebody who gets none.
	var w := await _seat("waiting", 60.0)
	if not w.is_empty():
		w.erase("cup")
		w.drink = "coffee"
		cafe.guests.serve(w, ElectricFood.waffle(["honey", "cherry"], 3) if w.dish == "waffle" else CafeMenu.sample(w.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
		var alone: int = w.bill.pay
		ElectricCafe.serve(cafe, w, "cup_coffee_2", true)
		check(int(w.bill.pay) == alone + 9, "a coffee after the plate counts too, $9")
	var u := await _seat("waiting", 80.0)
	if not u.is_empty():
		u.erase("cup")
		u.drink = "iced"
		cafe.guests.serve(u, CafeMenu.sample(u.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
		check(await until(func() -> bool: return u.phase in ["enjoying", "going"], 30.0) and int(u.hearts) >= 3, "without their drink they're just as fine (%d hearts)" % u.hearts)
	check(ElectricCafe.morning() == (Clock.part() < ElectricCafe.NOON) and (ElectricCafe.pull("waffle") > 1.0) == ElectricCafe.morning() and ElectricCafe.pull("fries") == 1.0, "waffles are for the morning")


# ------------------------------------------------------------------ people who work here

func _move_in(n: int) -> int:
	var nb := world.neighbours
	var mat: int = at.homes[n].mat
	nb.rooms.index()
	var who: String = nb.offers(mat)[0]
	nb._arrive(mat, who, nb.rooms.inspect(b.pieces[mat], true))
	var record: Dictionary = nb.homes[mat]
	record.phase = "seat"
	record.plan = NeighbourPose.still(b.pieces[mat].pos + Vector3(0.4, 0, 0), NeighbourPose.WAIT)
	nb.publish(mat)
	return mat


func _hire(home: int, tool: String) -> void:
	var job: String = CafeStaff.JOBS[tool]
	cafe.places[at.sign].staff[home] = {"who": world.neighbours.homes[home].who, "job": job, "tool": tool, "xp": {job: 30}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}


func _crew() -> void:
	await _restaurant(500.0, ["fries", "waffle", "crab_cakes", "fish_chips"])
	var rec: Dictionary = cafe.places[at.sign]
	_hire(_move_in(0), Cookbook.PREP_PAN)
	_hire(_move_in(1), CafeData.TRAY)
	_p("icebox").data.items = {"potato": 30, "flour": 20, "egg": 30, "crab": 20, "chopped_sprat": 10, "coffee_beans": 20, "coconut": 6, "wood": 20}
	b._tell(_p("icebox"))
	me().teleport(Vector3(0, 1.35, -30))
	var seen := {"fry": false, "press": false, "brew": false, "cups": {}, "plates": {}, "kinds": {}}
	await until(func() -> bool:
		rec.wait = minf(rec.wait, 2.0)
		seen.fry = seen.fry or Electric.fry(_p("fryer")).down
		seen.press = seen.press or Electric.iron(_p("iron")).get("shut", false)
		seen.brew = seen.brew or Electric.cup(_p("coffee")).has("by")
		for v: Dictionary in cafe.visits.values():
			if v.has("cup"):
				seen.cups[v.id] = v.cup
			if not String(v.plate).is_empty():
				seen.plates[v.id] = v.plate
				seen.kinds[v.dish] = CafeMenu.stars(v.plate)
		return seen.fry and seen.press and seen.brew and seen.cups.size() >= 3 and seen.kinds.has("fries") and seen.kinds.has("waffle"), 300.0)
	print("NOTE crew %s, on duty %s" % [seen, cafe.staff.crew.values().map(func(c: Dictionary) -> String: return "%s %s" % [c.job, c.step])])
	check(seen.fry and seen.press, "the cook uses the fryer and the waffle iron")
	check(seen.kinds.get("fries", 2) == 2 and seen.kinds.get("waffle", 2) == 2 and seen.kinds.has("fries"), "their fries and waffles have two stars")
	check(seen.brew and seen.cups.size() >= 2 and seen.cups.values().all(func(c: String) -> bool: return Items.LIST[c].stars == 2), "whoever serves makes the coffee, two stars (%s)" % [seen.cups.values()])
	check(int(_p("icebox").data.items.get("coffee_beans", 0)) < 20, "the beans come out of the icebox")


# ------------------------------------------------------------------ measuring

## A whole day of a five shell place, for the table in the docs. The first four plans have one pair of
## paws at the tables, and every plate is handed to it. Then two people work there while you're away, and while you're near.
func _econ() -> void:
	for plan: Array in [["paws, without", false, false], ["paws, with", true, false], ["crew, without", false, true], ["crew, with", true, true], ["here, without", false, true], ["here, with", true, true]]:
		if not OS.get_environment("ECON").is_empty() and OS.get_environment("ECON") != plan[0]:
			continue
		seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 5)
		await _restaurant(500.0, ["salt_sprat", "crab_cakes", "tide_skewers", "grump_hash"] if not plan[2] else ["crab_cakes", "garden_soup", "tide_skewers"])
		cafe.guests._rng.seed = int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 5
		var rec: Dictionary = cafe.places[at.sign]
		if plan[1]:
			var old := _p("stove")
			if plan[2]:                          # the same place in the kitchen
				var spot := old.pos
				b._remove.rpc(old.id)
				await wait(0.2)
				b._add.rpc(old.id, "electric_stove", Vector3i.ZERO, 0, spot, 0.0, {}, false)
				b.power.invalidate()
			_p("coffee").data.coffee = {"beans": 12, "milk": 6}
		else:
			for key: String in ["coffee", "iron", "fryer"]:
				b._remove.rpc(at[key])
		await wait(0.5)
		if plan[2]:
			_hire(_move_in(0), Cookbook.PREP_PAN)
			_hire(_move_in(1), CafeData.TRAY)
			_p("icebox").data.items = {"crab": 90, "egg": 90, "pea": 90, "carrot": 90, "shrimp": 90, "tomato": 90, "wood": 90, "coffee_beans": 60, "coconut": 20}
			var isle: IsleSite = world.isles.sites.values()[0]
			me().teleport(isle.home + Vector3(3, 1.0, 3) if plan[0].begins_with("crew") else Vector3(0, 1.35, -30))      # by the pier, where guests like to see you
		var sum := {"worth": 0, "cups": 0, "drinks": 0, "seen": {}}
		await until(func() -> bool:
			_p("jar").data.sparks = 3000.0
			for v: Dictionary in cafe.visits.values():
				if v.has("cup") and not sum.seen.has(v.id):
					sum.seen[v.id] = true
					sum.cups += 1
					sum.drinks += Drinks.price(v.cup)
				if plan[2]:
					continue
				if v.phase == "waiting" and v.wait > 14.0:
					sum.worth += CafeMenu.worth(v.dish)
					cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
				elif ElectricCafe.wants(v) and v.phase == "eating" and v.t > 3.0:
					sum.worth += 5
					ElectricCafe.serve(cafe, v, Drinks.plain(v.drink, 3), true)
			if not plan[2]:
				for id: int in cafe.left.keys():
					if cafe.left[id].t > 6.0:
						cafe.settle(id)
			return Clock.now > Clock.DAY * 7.83, 900.0)
		var t: Dictionary = rec.last if not rec.last.is_empty() and int(rec.today.guests) == 0 else rec.today
		var all := int(t["in"]) + int(t.tips)
		print("NOTE  ECON %s: %d guests, $%d in, $%d tips, $%d wages, %d drinks for $%d, food $%d. $%.0f a minute, $%.0f after wages, $%.1f a guest" % [plan[0], t.guests, t["in"], t.tips, t.wages, sum.cups, sum.drinks, maxi(sum.worth, int(t.get("food", 0))), all / 14.0, (all - int(t.wages)) / 14.0, all / maxf(1.0, t.guests)])


# ------------------------------------------------------------------ together

func _host() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	check(Net.host({"port": coop_port(24570), "keep_packs": "server"}).is_empty(), "host opened")
	Controls.set_menu_open(false)
	await wait(0.4)
	await _kitchen()
	# Something is already going on before they come.
	var fryer := _p("fryer")
	fryer.data.fry = {"food": [{"id": "potato", "cut": false}], "down": false}
	Electric.put_down(fryer, true)
	b._tell(fryer)
	var coffee := _p("coffee")
	var art := Drinks.write(PackedVector2Array([Vector2(-0.5, 0.0), Vector2(0.0, 0.5), Vector2(0.5, 0.0), Vector2(0.0, -0.4)]))
	coffee.data.coffee = {"beans": 5, "milk": 3, "cup": {"kind": "coffee", "fill": 0.95, "from": 0.0, "at": Clock.now, "art": art, "done": true}}
	b._tell(coffee)
	await wait(2.0)
	_write("ready", JSON.stringify(at))
	check(await until(func() -> bool: return multiplayer.get_peers().size() == 1, 60.0), "a friend comes")
	show_home()
	await _read("saw", 60.0)
	check(await until(func() -> bool: return not Electric.fry(fryer).down, 30.0), "the friend pulled the basket up")
	check(await until(func() -> bool: return Electric.fry(fryer).food.is_empty(), 20.0), "and took the fries")
	check(await until(func() -> bool: return Electric.cup(coffee).is_empty(), 30.0), "and the cup with my picture")
	check(await until(func() -> bool: return Electric.cup(coffee).get("fill", 0.0) > 0.5, 40.0), "and poured one, %.2f full" % Electric.cup(coffee).get("fill", 0.0))
	check(await until(func() -> bool: return not String(Electric.cup(coffee).get("art", "")).is_empty(), 40.0), "and drew on it")
	_write("art", Electric.cup(coffee).get("art", ""))
	check(await until(func() -> bool: return Electric.iron(_p("iron")).get("food", false) and Electric.iron(_p("iron")).get("shut", false), 40.0), "their batter is in the iron")
	await wait(1.5)
	_drain()
	b._tell(_p("jar"))
	await until(func() -> bool: return not KitchenRules.lit(_p("iron")), 8.0)
	_write("dry", "%.3f" % Electric.iron_age(_p("iron")))
	await _read("bad", 40.0)
	check(int(Electric.coffee(coffee).beans) >= 0 and Electric.fry(fryer).food.is_empty() and not _p("stove").data.get("off", false), "nothing came of the words a cheater sends")
	_write("end")
	await until(func() -> bool: return multiplayer.get_peers().is_empty(), 30.0)


func _guest() -> void:
	at = JSON.parse_string(await _read("ready", 60.0))
	for key: String in at:
		at[key] = int(at[key])
	Net.join("127.0.0.1:%d" % coop_port(24570))
	check(await until(func() -> bool: return Net.active and me() != null and b.pieces.has(at.iron) and b.kitchen._next > 0, 60.0), "in their kitchen")
	Controls.set_menu_open(false)
	await until(func() -> bool: return KitchenRules.lit(_p("fryer")), 10.0)
	await wait(1.0)
	var fryer := _p("fryer")
	var coffee := _p("coffee")
	var art: String = Electric.cup(coffee).get("art", "")
	check(Electric.fry(fryer).down and Electric.fry_age(fryer) > 0.5 and fryer.parts.has("basket"), "late, and the basket is down already, %.1f s" % Electric.fry_age(fryer))
	check(not art.is_empty() and Drinks.clean_art(art) == art, "and there's a picture in the cup")
	_write("saw")
	_paws()
	await _aim(fryer, "fry")
	await until(func() -> bool: return Electric.fry_age(fryer) > 7.6, 20.0)
	await _aim(fryer, "fry")
	await tap("reel")
	check(await until(func() -> bool: return not Electric.fry(fryer).down, 5.0), "I pull it up")
	await wait(0.4)
	await _use(fryer, "fry", "", "interact")
	check(await until(func() -> bool: return Save.count("meal_fries_3") + Save.count("meal_fries_1") == 1, 5.0), "my fries (%s)" % [Save.pack.keys()])
	await _use(coffee, "cup", "", "interact")
	check(await until(func() -> bool: return Save.count("cup_coffee_3_" + art) == 1, 5.0), "their cup, with their picture")
	# One of my own.
	_paws()
	await _use(coffee, "cup")
	await until(func() -> bool: return not Electric.cup(coffee).is_empty() and KitchenRules.lit(coffee), 5.0)
	press("reel")
	await until(func() -> bool: return Electric.fill(Electric.cup(coffee)) > 0.93, 8.0)
	press("reel", false)
	check(await until(func() -> bool: return float(Electric.cup(coffee).get("from", 1.0)) <= 0.0, 3.0), "it stops when I let go")
	var c := Electric.cup(coffee)
	check(float(c.fill) > 0.86 and float(c.fill) < 1.12, "a full cup over the network too (%.2f)" % c.fill)
	await _aim(coffee, "cup")
	press("reel")
	for i in 150:
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(3.0, 0).rotated(i / 100.0 * TAU)
		me()._unhandled_input(motion)
		await get_tree().physics_frame
	press("reel", false)
	var theirs := await _read("art", 40.0)
	check(not theirs.is_empty() and Electric.cup(coffee).get("art", "") == theirs, "my picture is the same on both screens (%s)" % theirs)
	# Waffles, and the sparks go in the middle.
	var iron := _p("iron")
	Save.give({"flour": 1, "egg": 1})
	await _use(iron, "iron", "flour")
	await wait(0.3)
	await _use(iron, "iron", "egg")
	await until(func() -> bool: return int(Electric.iron(iron).get("batter", 0)) > 0, 5.0)
	await _use(iron, "iron")
	await until(func() -> bool: return Electric.iron(iron).get("food", false), 5.0)
	await wait(0.4)
	await _use(iron, "iron")
	check(await until(func() -> bool: return KitchenRules.lit(iron), 6.0), "my waffle is baking")
	var age := (await _read("dry", 40.0)).to_float()
	await wait(1.5)
	check(absf(Electric.iron_age(iron) - age) < 0.4 and not KitchenRules.lit(iron), "no sparks: it waits on both screens (%.1f, %.1f)" % [Electric.iron_age(iron), age])
	_paws()
	await _aim(iron, "iron")
	check(_prompt().contains("sparks"), "and it says why (%s)" % _prompt())
	# What a cheater sends.
	var k := b.kitchen
	for row: Array in [["dip", "fry", 0.0, ""], ["art", "cup", NAN, "x".repeat(5000)], ["cup", "cup", INF, ""], ["knob", "fire", 0.0, ""], ["pour", "pour1", 0.0, ""], ["toolongaction", "cup", 0.0, ""]]:
		k._work.rpc_id(1, at.fryer if row[1] == "fry" else at.stove, row[0], row[1], row[2], row[3], 5000 + randi() % 5)
		await wait(0.25)
	k._work.rpc_id(1, -77, "dip", "fry", 0.0, "", 6000)
	k._exchange.rpc_id(1, at.fryer, "take", "fry", "meal_fries_3", -1, k._next, "f".repeat(24), {})
	await wait(0.8)
	check(Save.count("meal_fries_3") <= 1, "no fries out of nothing")
	_write("bad")
	await _read("end", 30.0)
