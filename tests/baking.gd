extends Bot
## tools/test.sh baking: wheat, the mill, the bowl and every tin, the oven, cakes on a table, a guest.

const WORK_AT := Vector3(0, Scenery.DECK, -47.5)
const TABLE_AT := WORK_AT + Vector3.BACK * 4.2
const MILL_COUNTER := WORK_AT + Vector3.FORWARD * 3.5
const BED_AT := WORK_AT + Vector3.FORWARD * 5.5
const PORT := 24912

var base: Base
var oven: Base.Piece
var mill: Base.Piece
var bowl: Base.Piece
var table: Base.Piece
var sync := ""


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	base = world.base
	match role:
		"host":
			await _host()
		"guest":
			await _guest()
		_:
			await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _calm() -> void:
	world.lurker.set_physics_process(false)
	Save.food = 30
	Save.drink = 40
	Controls.set_menu_open(false)


func _build(kind: String, at: Vector3, yaw := 0.0) -> Base.Piece:
	var id := base._next_id
	Save.give(Pieces.cost_of(kind, 0))
	me().teleport(Vector3(at.x, Scenery.DECK + 0.05, at.z + 1.8))
	var why := base.build(kind, Vector3i.ZERO, 0, at, yaw)
	await wait(0.22)
	if not why.is_empty() or not base.pieces.has(id):
		check(false, "could not build %s at %s: %s" % [kind, at, why])
		return null
	return base.pieces[id]


func _on_counter(counter: Base.Piece) -> Vector3:
	return counter.pos + Vector3(0.58, 0.93, 0.21)


func _place_bakery() -> bool:
	check(base.why_not("oven", Vector3i.ZERO, 0, WORK_AT).contains("Baking"), "the oven waits for the Baking idea")
	var idea: Dictionary = Ideas.LIST.get("baking", {})
	var taken := Ideas.LIST.keys().filter(func(id: String) -> bool: return id != "baking" and Ideas.LIST[id].branch == "Home" and Ideas.LIST[id].card == Vector2i(2, 2))
	check(idea.get("needs") == "kitchen_craft" and idea.get("card") == Vector2i(2, 2) and taken.is_empty() and idea.get("price", 0) >= 120,
		"Baking sits alone at card (2, 2) in Home after Kitchen craft")
	Ideas.grant("baking")
	check(Ideas.has("kitchen_craft") and Ideas.has("baking"), "buying Baking brings Kitchen craft with it")
	oven = await _build("oven", WORK_AT)
	table = await _build("dinner_table", TABLE_AT)
	var c1 := await _build("kitchen", MILL_COUNTER)
	if oven == null or table == null or c1 == null:
		return false
	check(base.why_not("flour_mill", Vector3i.ZERO, 0, WORK_AT + Vector3(3, 0, 3)).contains("table"), "a mill on the floor asks for a table or counter")
	mill = await _build("flour_mill", _on_counter(c1))
	bowl = await _build("mixing_bowl", table.pos + Vector3.UP * (Base.top_of(table) - table.pos.y))
	return mill != null and bowl != null


func _find_pieces() -> void:
	for p: Base.Piece in base.pieces.values():
		match p.kind:
			"oven": oven = p
			"flour_mill": mill = p
			"mixing_bowl": bowl = p
			"dinner_table": table = p


func _look(p: Base.Piece, at: Vector3, side := Vector3.BACK, settle := 0.19) -> void:
	var target := p.node.to_global(at)
	var feet := p.pos + side * (1.67 if p.kind != "oven" else 1.95)
	feet.y = Scenery.DECK + 0.04
	me().teleport(feet)
	face(target)
	await wait(settle)
	face(target)


func _empty_hand() -> void:
	for i in Hotbar.SIZE:
		if Save.hotbar[i] == "":
			me().pick(i)
			return
	Hotbar.put(Save.hot, "")
	me().pick(Save.hot)


func _click(p: Base.Piece, at: Vector3, item: String) -> void:
	if item.is_empty():
		_empty_hand()
	else:
		me().hold_item(item)
	await _look(p, at)
	await tap("reel")
	await wait(0.2)


func _take(p: Base.Piece, at: Vector3) -> void:
	await _look(p, at)
	await tap("interact")
	await wait(0.2)


func _circle(seconds: float) -> void:
	var prev := Vector2(0.0, -31.0)
	var left := seconds
	press("reel")
	await wait(0.3)
	while left > 0.0:
		var at := Vector2(0.0, -31.0).rotated((seconds - left) * TAU * 1.06)
		var motion := InputEventMouseMotion.new()
		motion.relative = at - prev
		me()._unhandled_input(motion)
		prev = at
		left -= get_physics_process_delta_time()
		await get_tree().physics_frame
	press("reel", false)
	await wait(0.25)


func _fuel(item := "wood") -> void:
	Save.give({item: 1})
	await _click(oven, BakeRules.HEARTH, item)


## Ingredients into the bowl, a few turns of the spoon, and the tin out.
func _mix(needs: Array) -> String:
	for id: String in needs:
		if id.begins_with("catch:"):
			var n := Cookbook.fish_index(id)
			var w: Vector2 = FishDB.LIST[n].weight
			Save._bag_fish(n, w.x + (w.y - w.x) * 0.4, true)
			Save.touch()
		else:
			Save.give({id: 1})
		await _click(bowl, BakeRules.BOWL, id)
	var b := BakeRules.bowl(bowl)
	if b.get("food", []).size() != needs.size():
		check(false, "the bowl took %s (has %s, prompt %s)" % [str(needs), str(b), me().hands.prompt])
		return ""
	_empty_hand()
	await _look(bowl, BakeRules.BOWL)
	await _circle(3.9)
	var tin := BakeRules.bowl_output(bowl)
	await _take(bowl, BakeRules.BOWL)
	if Save.count(tin) == 0 or not BakeRules.bowl(bowl).is_empty():
		print("NOTE bowl take: %s, journal %s, prompt %s, aimed %s" % [str(BakeRules.bowl(bowl)), str(base.kitchen.journal.values().back() if not base.kitchen.journal.is_empty() else {}), me().hands.prompt, me().hands.cooking.lane])
		return ""
	return tin


func _solo() -> void:
	Net.play_solo()
	_calm()
	await _wheat()
	if not await _place_bakery():
		return
	await _milling()
	await _spark_mill()
	await _tins()
	await _oven()
	await _table()
	await _refusals()
	await _saves()
	await _presents()
	_models()


func _wheat() -> void:
	check(Items.SEED_PRICES.get(Baking.SEED, 0) == Baking.PRICE and Items.CROPS.wheat.get("liking") == "dry" and absf(Items.CROPS.wheat.days - 0.45) < 0.01,
		"wheat seeds cost $%d and like a dry bed" % Baking.PRICE)
	Save.money = 50
	check(Save.buy_seeds(Baking.SEED) and Save.count(Baking.SEED) == 1, "buying wheat seeds in the shop")
	base.load_state([[1, "planter", Vector3i.ZERO, 0, BED_AT, 0.0, {}]])
	await wait(0.2)
	var p: Base.Piece = base.pieces[1]
	me().teleport(p.pos + Vector3(0, 0.06, 1.4))
	me().hold_item(Baking.SEED)
	await wait(0.2)
	face(Garden.at(p, 4))
	await wait(0.1)
	await tap("reel")
	await wait(0.1)
	check(p.data.plots[4].get("crop", "") == Baking.CROP, "wheat seeds go into loose earth")
	var stages: Array[int] = []
	for i in 80:
		if p.data.plots[4].grown >= 1.0:
			break
		p.data.moisture = 0.35
		for plot: Dictionary in p.data.plots:
			plot.erase("weed")
		Clock.now += Clock.DAY * 0.02
		base._run(Clock.DAY * 0.02, true)
		var stage := Garden.stage(p.data.plots[4].grown)
		if stage not in stages:
			stages.append(stage)
	check(stages.size() >= 4 and p.data.plots[4].grown >= 1.0, "wheat grows through its stages in a dry bed")
	var heights: Array[float] = []
	for step in 5:
		var mesh := GardenLooks.crop(Baking.CROP, step)
		heights.append(mesh.get_aabb().size.y)
		check(mesh.get_surface_count() > 0 and mesh.get_aabb().size.y > 0.05 and mesh.get_aabb().size.y < 0.85, "wheat stage %d has its own model in a planter bed" % step)
	check(heights[4] > heights[1] and heights[2] > heights[0], "wheat stands taller as it grows")
	await wait(0.1)
	face(Garden.at(p, 4))
	await wait(0.1)
	await tap("interact")
	await wait(0.2)
	check(Save.count("wheat") >= 3 and Save.count(Baking.SEED) >= 1, "golden wheat gives wheat and a seed back (%d wheat)" % Save.count("wheat"))
	base.load_state([])
	base.kitchen.send_to(1)
	await wait(0.2)


func _milling() -> void:
	Save.give({"wheat": 4})
	var start := Save.count("wheat")
	for i in 4:
		await _click(mill, BakeRules.MILL, "wheat")
	var m := BakeRules.mill(mill)
	check(int(m.get("wheat", 0)) == BakeRules.HOPPER and Save.count("wheat") == start - BakeRules.HOPPER, "wheat pours into the mill, three at a time")
	_empty_hand()
	await _look(mill, BakeRules.MILL)
	check(me().hands.keys.contains("circle"), "the mill says to circle with the button held")
	await _circle(4.4)
	m = BakeRules.mill(mill)
	check(int(m.get("flour", 0)) >= 2 and int(m.get("wheat", 0)) < BakeRules.HOPPER and m.has("puff_at"), "turning the stone grinds wheat into flour (%d flour)" % int(m.get("flour", 0)))
	await _circle(3.0)
	var flour := int(BakeRules.mill(mill).get("flour", 0))
	var had := Save.count("flour")
	await _take(mill, BakeRules.MILL)
	check(Save.count("flour") == had + flour and flour == BakeRules.HOPPER and int(BakeRules.mill(mill).get("flour", 0)) == 0, "E takes all the flour from the sack")


## The step from paws to sparks: the same circles work, and on a grid it grinds alone.
func _spark_mill() -> void:
	var counter := await _build("kitchen", TABLE_AT + Vector3.BACK * 3.2)
	if counter == null:
		return
	check(base.why_not(SparkMill.KIND, Vector3i.ZERO, 0, _on_counter(counter)).contains("Spark kitchen"), "the spark mill waits for the Spark kitchen idea")
	var idea: Dictionary = Ideas.LIST.get("spark_kitchen", {})
	var taken := Ideas.LIST.keys().filter(func(id: String) -> bool: return id != "spark_kitchen" and Ideas.LIST[id].branch == "Home" and Ideas.LIST[id].card == Vector2i(3, 2))
	check(idea.get("needs") == "baking" and taken.is_empty() and Ideas.LIST.baking.pieces == Baking.HAND_PIECES, "Spark kitchen sits alone at card (3, 2) after Baking")
	Ideas.grant("spark_kitchen")
	var sm := await _build(SparkMill.KIND, _on_counter(counter))
	if sm == null:
		return
	_empty_hand()
	await _look(sm, SparkMill.AIM)
	var sparks_idea := Ideas.has("first_sparks")
	check(sparks_idea or me().hands.prompt.contains("The First sparks idea lets it grind by itself"), "before First sparks it says what the idea would do")
	Save.give({"wheat": SparkMill.HOPPER + 1})
	var wheat := Save.count("wheat")
	for i in SparkMill.HOPPER + 1:
		await _click(sm, SparkMill.AIM, "wheat")
	var m := BakeRules.mill(sm)
	check(int(m.get("wheat", 0)) == SparkMill.HOPPER and Save.count("wheat") == wheat - SparkMill.HOPPER and me().hands.prompt.begins_with("Spark mill, %d wheat in" % SparkMill.HOPPER),
		"a whole harvest pours into the glass hopper, ten and no more (%s, %d left, %s)" % [str(m), Save.count("wheat"), me().hands.prompt])
	_empty_hand()
	await _look(sm, SparkMill.AIM)
	check(me().hands.keys.contains("circle"), "by hand it says to circle, like the hand mill")
	await _circle(2.4)
	var by_hand := int(BakeRules.mill(sm).get("flour", 0))
	check(by_hand >= 1 and not BakeRules.mill(sm).get("motor", false), "turning it by hand grinds flour (%d)" % by_hand)
	Ideas.grant("first_sparks")
	await _look(sm, SparkMill.AIM)
	check(me().hands.prompt.contains("A crank or jar within 7.5 m would grind it by itself"), "with the idea but no grid it says what to build")
	await _build("workbench", counter.pos + Vector3.BACK * 4.5)
	var jar := await _build("spark_jar", counter.pos + Vector3.BACK * 1.9)
	if jar == null:
		return
	jar.data.sparks = 180.0
	base.power.invalidate()
	var running := await until(func() -> bool: return BakeRules.mill(sm).get("motor", false), 3.0)
	await _look(sm, SparkMill.AIM)
	check(running and me().hands.prompt.contains("Grinding on sparks") and sm.parts.spark_bulb.visible, "on a grid the motor runs, the bulb shows and it says so: %s" % me().hands.prompt.get_slice("\n", 1))
	me().teleport(WORK_AT + Vector3(0, 0, 30))
	var before := int(BakeRules.mill(sm).get("flour", 0))
	var alone := await until(func() -> bool: return int(BakeRules.mill(sm).get("flour", 0)) >= before + 2, 10.0)
	check(alone and float(jar.data.sparks) < 180.0, "it keeps grinding with nobody near, on the jar's sparks (%d flour)" % int(BakeRules.mill(sm).get("flour", 0)))
	jar.data.sparks = 0.0
	var stopped := await until(func() -> bool: return not BakeRules.mill(sm).get("motor", false), 3.0)
	await _look(sm, SparkMill.AIM)
	check(stopped and me().hands.prompt.contains("By hand. The grid is out of sparks"), "out of sparks it stops and says why")
	var flour := int(BakeRules.mill(sm).get("flour", 0))
	var had := Save.count("flour")
	await _take(sm, SparkMill.AIM)
	check(Save.count("flour") == had + flour and int(BakeRules.mill(sm).get("flour", 0)) == 0, "E takes all %d flour from its sack" % flour)
	check(KitchenRules.guarded(sm) == "Empty the mill first", "wheat left in it keeps it from being taken down")


func _tins() -> void:
	var wanted := {"bread_loaf": "loaf", "honey_cake": "cake", "pumpkin_pie": "pie", "honey_buns": "tray", "fish_pie": "pie", "apple_pie": "pie", "lemon_cake": "cake"}
	for bake: String in wanted:
		var needs: Array = Baking.BAKES[bake].needs.map(func(id: String) -> String: return "catch:sprat" if id == Baking.ANY_FISH else id)
		var tin := await _mix(needs)
		check(tin == Baking.tin_item(bake) and Baking.BAKES[bake].tin == wanted[bake], "%s mixes into a %s" % [Baking.BAKES[bake].name, Baking.TIN_NAMES[wanted[bake]]])
	var odd := await _mix(["flour"])
	check(odd == Baking.tin_item(Baking.FALLBACK), "flour alone still bakes as odd buns")
	var own := await _mix(["flour", "pea"])
	check(own == Baking.tin_item(OwnDish.key_for("oven", ["pea", "flour"])) and Items.LIST.has(own), "and a mix with no recipe is a dish of your own (%s)" % Items.name_of(own).to_lower())


func _bake(tin: String, heat: float) -> String:
	if float(oven.data.get("fire_until", 0.0)) - Clock.now < heat + 4.0:
		await _fuel("charcoal")
	await _click(oven, BakeRules.DOOR, tin)
	if not oven.data.has("tin"):
		check(false, "the oven took the %s (prompt %s)" % [tin, me().hands.prompt])
		return ""
	Clock.now += heat
	await wait(0.2)
	var out := BakeRules.output(oven)
	_empty_hand()
	await _take(oven, BakeRules.DOOR)
	return out if not oven.data.has("tin") and Save.count(out) > 0 else ""


func _oven() -> void:
	Save.give({Baking.tin_item("honey_cake"): 1})
	await _click(oven, BakeRules.DOOR, Baking.tin_item("honey_cake"))
	Clock.now += 30.0
	await wait(0.2)
	check(oven.data.has("tin") and BakeRules.output(oven).is_empty() and not KitchenRules.lit(oven), "a cold oven keeps the batter as it is")
	await _look(oven, BakeRules.DOOR)
	check(me().hands.prompt.contains("Rising") or me().hands.prompt.contains("rise"), "the door says the bake is waiting (%s)" % me().hands.prompt)
	await _fuel("wood")
	check(KitchenRules.lit(oven) and Save.count("wood") == 0, "wood lights the oven through its hearth")
	Clock.now += 6.0
	await wait(0.2)
	check(BakeRules.output(oven).is_empty(), "too soon it can't come out yet")
	Clock.now += BakeRules.GOLDEN - 6.0 + 2.0
	await wait(0.2)
	var cake := BakeRules.output(oven)
	_empty_hand()
	await _take(oven, BakeRules.DOOR)
	check(cake == Baking.item("honey_cake", 3) and Save.count(cake) == 1 and Baking.known("honey_cake"), "golden honey cake comes out with three stars and is learned")
	var bread := await _bake(Baking.tin_item("bread_loaf"), BakeRules.DARK + 5.0)
	check(bread == Baking.item("bread_loaf", 1), "left too long the bread is dark, one star, still bread")
	var pie := await _bake(Baking.tin_item("pumpkin_pie"), BakeRules.PALE + 2.0)
	check(pie == Baking.item("pumpkin_pie", 2), "taken early the pie is pale with two stars")
	var buns_before := Save.count(Baking.item("honey_buns", 3))
	var buns := await _bake(Baking.tin_item("honey_buns"), BakeRules.GOLDEN + 3.0)
	check(buns == Baking.item("honey_buns", 3) and Save.count(buns) == buns_before + Baking.TRAY and Items.LIST[buns].has("food"), "a tray of honey buns gives %d buns to eat" % Baking.TRAY)
	var fish := await _bake(Baking.tin_item("fish_pie"), BakeRules.GOLDEN + 1.0)
	check(fish == Baking.item("fish_pie", 3) and Items.LIST[fish].get("whole", false), "the fish pie comes out whole")
	check(Save.count(Baking.item("bread_loaf", 1)) == 1 and Items.LIST[Baking.item("bread_loaf", 1)].stars == 1, "stars stay with the bake in the pack")


func _table() -> void:
	var cake := Baking.item("honey_cake", 3)
	var spot := 0
	await _click(table, KitchenRules.spots(table)[spot], cake)
	check(table.data.get("plates", {}).get(spot) == cake and table.data.get("slices", {}).get(spot) == Baking.SLICES and Save.count(cake) == 0,
		"a whole honey cake goes on the table with six slices")
	check(not base.why_keep(table.id).is_empty(), "a cake on the table keeps the table standing")
	var slice := Baking.slice_item("honey_cake", 3)
	for i in 2:
		_empty_hand()
		await _take(table, KitchenRules.spots(table)[spot])
	check(Save.count(slice) == 2 and table.data.slices.get(spot) == Baking.SLICES - 2 and Items.LIST[slice].has("food") and Cookbook.serving(slice),
		"E takes a slice at a time, and the cake gets smaller")
	var food := Save.food
	check(Save.eat(slice) and Save.food > food and Save.buffs.has("legs"), "a slice is a meal")
	var mesh := BakeLooks.on_table(cake, 4)
	check(mesh.get_aabb().size.x > 0.3 and mesh != BakeLooks.dish(Items.LIST[cake].dish), "the table shows the cake with two slices gone")


func _refusals() -> void:
	var count := Save.count("carrot")
	Save.give({"carrot": 1})
	me().hold_item("carrot")
	await _look(oven, BakeRules.HEARTH)
	var fire: float = oven.data.get("fire_until", 0.0)
	base.kitchen.exchange(oven, "fuel", "hearth", "carrot")
	await wait(0.2)
	check(Save.count("carrot") == count + 1 and float(oven.data.get("fire_until", 0.0)) == fire, "the oven refuses a carrot as fuel and gives it back")
	await _click(oven, BakeRules.DOOR, "carrot")
	check(not oven.data.has("tin") and Save.count("carrot") == count + 1, "only a filled tin goes in the oven")
	Save.give({"egg": 1})
	var wheat := int(BakeRules.mill(mill).get("wheat", 0))
	var eggs_before := Save.count("egg")
	await _click(mill, BakeRules.MILL, "egg")
	base.kitchen.exchange(mill, "load", "mill", "egg")
	await wait(0.2)
	check(Save.count("egg") == eggs_before and int(BakeRules.mill(mill).get("wheat", 0)) == wheat, "the mill takes only wheat")
	Save.give({"egg": 1})
	var eggs := Save.count("egg")
	me().hold_item("egg")
	await _look(bowl, BakeRules.BOWL)
	me().teleport(bowl.pos + Vector3.BACK * 11.0)
	base.kitchen.exchange(bowl, "load", "bowl", "egg")
	await wait(0.2)
	var last: Dictionary = base.kitchen.journal.values().back()
	check(Save.count("egg") == eggs and BakeRules.bowl(bowl).is_empty() and last.why == "Come closer", "the host refuses an egg from across the pier and gives it back")
	await _look(table, KitchenRules.spots(table)[0])
	base.kitchen.exchange(table, "eat", "table", Baking.item("honey_cake", 3), 0)
	await wait(0.2)
	last = base.kitchen.journal.values().back()
	check(table.data.slices.get(0) == Baking.SLICES - 2 and last.why == "Take a slice", "nobody can eat a whole cake in one go")


func _saves() -> void:
	await _fuel("charcoal")
	Save.give({Baking.tin_item("chocolate_cake"): 1})
	await _click(oven, BakeRules.DOOR, Baking.tin_item("chocolate_cake"))
	Clock.now += 8.0
	Save.give({"wheat": 2})
	await _click(mill, BakeRules.MILL, "wheat")
	Save.give({"flour": 1})
	await _click(bowl, BakeRules.BOWL, "flour")
	await wait(0.2)
	var snapshot := base.save_state().duplicate(true)
	var baked := BakeRules.baked(oven)
	Save.store(false)
	world.save_world()
	world.load_world()
	base.kitchen.send_to(1)
	await wait(0.25)
	_find_pieces()
	Save.load_file()
	check(base.save_state() == snapshot, "the world keeps a bake mid-way, wheat in the mill, flour in the bowl and a half-eaten cake")
	check(absf(BakeRules.baked(oven) - baked) < 1.0 and table.data.slices.get(0) == Baking.SLICES - 2, "after loading the oven picks up where it was")
	check(Baking.known("honey_cake") and Baking.known("bread_loaf") and Save.kitchen_learned.has("bake:fish_pie"), "learned bakes stay in the player's cookbook")
	Clock.now += BakeRules.GOLDEN
	await wait(0.2)
	_empty_hand()
	await _take(oven, BakeRules.DOOR)
	check(Save.count(Baking.item("chocolate_cake", 3)) == 1, "and the chocolate cake comes out golden")
	for i in Baking.SLICES - 2:
		_empty_hand()
		await _take(table, KitchenRules.spots(table)[0])
	check(not table.data.get("plates", {}).has(0) and not table.data.has("slices") and KitchenRules.guarded(table).is_empty(), "the last slice clears the table")


func _presents() -> void:
	var cake := Baking.item("honey_cake", 3)
	Save.give({cake: 1})
	check(Cookbook.gift_in({cake: 1, "potato": 3}) == cake and Cookbook.serving(cake), "islanders take a three-star bake as a present")
	var fig: Dictionary = NeighbourPeople.PEOPLE.fig
	check(fig.get("adores") == "honey_cake" and Baking.pack_family("honey_cake").has(cake) and world.neighbours.talk._stock("fig").has(cake), "Fig the baker adores honey cake and is offered it")


func _models() -> void:
	for bake: String in Baking.BAKES:
		var spec: Dictionary = Baking.BAKES[bake]
		var ids: Array[String] = [Baking.tin_item(bake), Baking.item(bake, 3), Baking.item(bake, 1)]
		if spec.tin != "tray":
			ids.append(Baking.slice_item(bake, 2))
		for id in ids:
			var mesh := Items.mesh_of(id)
			if mesh == null or mesh.get_aabb().size.length() < 0.3 or not Hotbar.fits(id):
				check(false, "%s has a model and fits the hotbar" % id)
				return
	for id: String in Baking.ITEMS:
		check(Items.mesh_of(id).get_aabb().size.length() > 0.3 and Hotbar.fits(id), "%s has a model and fits the hotbar" % Items.name_of(id))
	for kind: String in Baking.PIECES:
		check(Pieces.sample(kind).get_aabb().size.length() > 0.3, "the %s has a model to place" % Pieces.LIST[kind].name.to_lower())
	check(true, "every bake has a tin, a whole or a tray, and slices")


func _host() -> void:
	Net.profile_folder = sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(PORT)
	var error := Net.host({"port": port, "keep_packs": "server"})
	check(error.is_empty(), "opened a local bakery server")
	if not error.is_empty():
		return
	_calm()
	if not await _place_bakery():
		_signal("failed")
		return
	await _fuel("charcoal")
	Save.give({Baking.tin_item("carrot_cake"): 1})
	await _click(oven, BakeRules.DOOR, Baking.tin_item("carrot_cake"))
	Save.give({"wheat": 2})
	await _click(mill, BakeRules.MILL, "wheat")
	await _click(mill, BakeRules.MILL, "wheat")
	Save.give({Baking.item("honey_cake", 3): 1})
	await _click(table, KitchenRules.spots(table)[0], Baking.item("honey_cake", 3))
	_signal("port", str(port))
	if not await _await_signal("milled"):
		check(false, "guest did not grind")
		return
	check(int(BakeRules.mill(mill).get("flour", 0)) >= 1, "the guest's turns ground flour on the host")
	_signal("slice")
	if not await _await_signal("sliced"):
		check(false, "guest did not take a slice")
		return
	var before := Save.drink
	_empty_hand()
	await _take(table, KitchenRules.spots(table)[0])
	check(Save.count(Baking.slice_item("honey_cake", 3)) == 1 and table.data.slices.get(0) == Baking.SLICES - 2 and Save.drink > before + 6.0,
		"host takes a slice after the guest and both get the company bonus")
	_signal("host-sliced")
	check(await _await_signal("spammed"), "guest finished its fast clicks")
	check(BakeRules.bowl(bowl).get("food", []).size() == 1, "fast clicks from the guest put exactly one egg in the bowl")
	_signal("done")
	await _await_signal("guest-done")


func _guest() -> void:
	var ready := await until(func() -> bool: return _seen("port") or _seen("failed"), 20.0)
	if not ready or _seen("failed"):
		check(false, "host did not finish the bakery")
		return
	var address := "127.0.0.1:" + FileAccess.get_file_as_string(sync.path_join("port"))
	check(Net.join(address).is_empty(), "connected to the bakery host")
	if not await _synced():
		return
	_calm()
	await wait(0.3)
	var inside: Node3D = oven.parts.get("inside")
	var bake_seen := inside != null and inside.has_node("Bake")
	var flame: MeshInstance3D = oven.parts.get("flame")
	check(oven.data.get("tin", {}).get("bake") == "carrot_cake" and KitchenRules.lit(oven) and bake_seen and flame != null and flame.visible,
		"the guest sees the fire, the tin and the rising cake through the window")
	check(table.data.get("plates", {}).get(0) == Baking.item("honey_cake", 3), "the guest sees the honey cake on the table")
	_empty_hand()
	await _look(mill, BakeRules.MILL)
	await _circle(2.6)
	var ground := await until(func() -> bool: return int(BakeRules.mill(mill).get("flour", 0)) >= 1, 3.0)
	check(ground, "the guest's grinding shows flour in the sack")
	_signal("milled")
	if not await _await_signal("slice"):
		return
	_empty_hand()
	await _take(table, KitchenRules.spots(table)[0])
	var got := await until(func() -> bool: return Save.count(Baking.slice_item("honey_cake", 3)) == 1, 3.0)
	check(got and Items.LIST[Baking.slice_item("honey_cake", 3)].has("food"), "the guest takes a slice of the host's honey cake")
	var before := Save.drink
	_signal("sliced")
	check(await _await_signal("host-sliced") and await until(func() -> bool: return Save.drink > before + 6.0, 3.0), "the guest gets the company bonus when the host eats too")
	# Fast clicks: only one paid request is ever in flight, nothing is lost.
	Save.give({"egg": 3})
	var eggs := Save.count("egg")
	me().hold_item("egg")
	await _look(bowl, BakeRules.BOWL)
	for i in 5:
		base.kitchen.exchange(bowl, "load", "bowl", "egg")
	await wait(0.6)
	check(Save.count("egg") == eggs - 1 and Save.kitchen_payment.is_empty(), "five fast clicks pay for exactly one egg")
	var last := base.kitchen._next - 1
	base.kitchen._exchange.rpc_id(1, bowl.id, "load", "bowl", "egg", -1, last + 5, "cd".repeat(12), {})
	base.kitchen._work.rpc_id(1, oven.id, "grind", "oven", 0.4, "", 1)
	await wait(0.4)
	check(BakeRules.bowl(bowl).get("food", []).size() == 1 and Save.count("egg") == eggs - 1, "out-of-order and wrong-place requests change nothing")
	_signal("spammed")
	await _await_signal("done")
	_signal("guest-done")


func _synced() -> bool:
	var ok := await until(func() -> bool:
		if base.kitchen._next <= 0 or not is_instance_valid(me()):
			return false
		_find_pieces()
		return oven != null and mill != null and bowl != null and table != null, 15.0)
	check(ok, "received the bakery pieces and exchange state")
	return ok


func _await_signal(name: String) -> bool:
	return await until(func() -> bool: return _seen(name), 25.0)


func _seen(name: String) -> bool:
	return FileAccess.file_exists(sync.path_join(name))


func _signal(name: String, value := "ready") -> void:
	var f := FileAccess.open(sync.path_join(name), FileAccess.WRITE)
	f.store_string(value)
	f.close()
