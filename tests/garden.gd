extends Bot
## tools/test.sh garden [--coop]

const PORT := 24643
const BED := Vector3(0.0, 1.3, -51.0)
const BIN := Vector3(0.0, 1.3, -46.0)
const BARREL := Vector3(1.0, 1.3, -48.75)

var b: Base
var _race := false
var _guest_done := false


func _ready() -> void:
	await start()
	b = world.base
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--role=host":
			await _host()
			finish()
			return
		if arg == "--role=guest":
			await _guest()
			finish()
			return
	Net.play_solo()
	await wait(0.2)
	world.lurker.set_physics_process(false)
	Save.tools = ["rod", "axe", "can"]
	Save.pack = {"wood": 2, "stone": 2, "seed_tomato": 2, "seed_carrot": 2, "fibre": 3}
	b.load_state([row(1, "planter", BED), row(2, "compost_bin", BIN), row(3, "barrel", BARREL, {"water": 8})])
	await _hands()
	_likings()
	await _surprises()
	_gulls()
	await _legacy()
	await _cooking()
	_sprinkler()
	_scale()
	finish()


static func row(id: int, kind: String, at: Vector3, data := {}) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, 0.0, data]


func _look(p: Base.Piece, slot := 4, side := 1.0) -> void:
	me().teleport(p.pos + Vector3(0, 0.06, 1.40 * side))
	await wait(0.16)
	face(Garden.at(p, slot) if p.kind == "planter" else p.pos + Vector3.UP * 0.65)
	await wait(0.07)


func _hands() -> void:
	var p: Base.Piece = b.pieces[1]
	await _look(p)
	var hoe := Items.RECIPES.find_custom(func(r: Dictionary) -> bool: return r.gives == "hoe")
	check(b.craft(hoe).is_empty() and Save.tools.has("hoe"), "made a stone hoe by hand")
	me().hold("hoe")
	await wait(0.05)
	check(me().held == "hoe", "takes out the hoe")
	check(p.data.plots.size() == 6 and not p.data.plots[4].firm, "a new bed has six loose places")
	await tap("interact")
	var panels: Panels = main.hud.panels
	var buttons := panels.find_children("*", "Button", true, false)
	var first_seed: int = buttons.find_custom(func(button: Button) -> bool: return button.text == "Hold" and not button.disabled)
	check(panels.kind == "planter" and first_seed >= 0, "E opens the seed picker on loose earth")
	if first_seed >= 0:
		buttons[first_seed].pressed.emit()
	check(me().held_item == "seed_tomato" and Save.count("seed_tomato") == 2, "choosing seeds holds them without planting")
	await tap("reel")
	check(p.data.plots[4].get("crop", "") == "tomato" and Save.count("seed_tomato") == 1, "left click plants just the pointed place")
	await _look(p, 5)
	me().hold_item("seed_carrot")
	await tap("reel")
	check(p.data.plots[5].get("crop", "") == "carrot", "a second place in the same bed grows a different crop")

	# Find a natural weed roll and use the same rule as the running world.
	var turn := 1
	while Garden.roll(p.id, 4, turn, 7) >= 0.036:
		turn += 1
	Garden._events(p, turn - 1, turn)
	b._tell(p)
	await _look(p)
	check(p.data.plots[4].get("weed", false) and me().hands.prompt.contains("Pull weed"), "a weed comes up beside the tomato")
	await tap("interact")
	check(not p.data.plots[4].get("weed", false) and Save.count("weed") == 1, "E pulls a weed and gives it to the player")

	var bin: Base.Piece = b.pieces[2]
	await _look(bin)
	check(Compost.words(bin.data) == "Compost bin, empty", "an empty bin says so")
	me().hold_item("weed")
	await tap("reel")
	await wait(0.20)
	check(Compost.words(bin.data).contains("One more starts it") and not bin.data.has("compost_left"), "one scrap says another starts it: " + Compost.words(bin.data))
	me().hold_item("fibre")
	await tap("reel")
	check(bin.data.scraps == 2 and not bin.data.has("compost_ready"), "weeds and fibre go into a warming compost bin")
	check(bin.data.has("compost_due") and Compost.words(bin.data).contains("2 scraps in: 1 compost"), "a warming bin says what comes out and when: " + Compost.words(bin.data))
	check(bin.parts.has("compost_top") and bin.parts.compost_top.visible, "the heap shows inside the bin")
	var small := 0
	Save.bag = [{"species": small, "weight": 0.2, "value": 4}]
	await wait(0.20)
	me().hold("hoe")
	await wait(0.1)
	check(me().hands.prompt.contains("LMB  Add a small fish"), "the bin asks for the fish in the box: " + me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	check(bin.data.scraps == 3 and Save.bag.is_empty(), "a small fish can be composted by hand")
	_step(Clock.DAY * Garden.COMPOST_DAYS + 2.0)
	await wait(0.20)
	check(Compost.words(bin.data) == "Compost bin, 2 compost ready" and not bin.data.has("compost_due"), "a ready bin says how much is in it")
	check(bin.parts.compost_top.get_meta("look") == "compost_rich", "ready compost looks dark and crumbly")
	await tap("interact")
	check(Save.count("compost") == 2 and not bin.data.has("compost_ready"), "E collects the finished compost")
	check(not bin.parts.compost_top.visible, "the bin is empty again inside")

	var barrel: Base.Piece = b.pieces[3]
	await _look(barrel)
	me().hold("can")
	await wait(0.05)
	await tap("interact")
	check(me().can_water == 8, "E fills the can at the barrel")
	await _look(p)
	p.data.moisture = 0.40
	await tap("reel")
	check(is_equal_approx(p.data.moisture, 0.70) and me().can_water == 7, "left click tips one measure of water into the whole bed")
	me().hold_item("compost")
	await wait(0.22)
	await tap("reel")
	check(p.data.rich == 4 and Save.count("compost") == 1, "left click feeds the bed with compost")

	p.data.garden_turn = 1000
	for i in Garden.PLACES:
		p.data.plots[i].erase("weed")
	for harvest: int in 3:
		for span in 9:
			p.data.moisture = 0.72
			_step(Clock.DAY * 0.1)
		await _look(p)
		var plot: Dictionary = p.data.plots[4]
		check(plot.grown == 1.0 and Garden.stars(plot) == 3 and me().hands.prompt.begins_with("Tomato, ripe") and p.parts.garden_best.has(4), "tomato harvest %d ripens with three stars, and a gold one stands over it (%s, %s)" % [harvest + 1, me().hands.prompt.replace("\n", " / "), p.parts.garden_best.keys()])
		await tap("interact")
		await wait(0.20)
		if harvest < 2:
			check(p.data.plots[4].picked == harvest + 1, "the tomato stays in the soil and bears again")
	check(Save.count("tomato") == 21 and Save.count("seed_tomato") == 4, "three good picks give 21 tomatoes and return seeds")
	check(p.data.plots[4].get("firm", false) and me().hands.prompt.contains("Firm earth"), "after the third harvest the earth is firm")
	me().hold("hoe")
	await wait(0.05)
	await tap("reel")
	await wait(0.2)
	check(not p.data.plots[4].firm, "the hoe loosens firm earth with left click")
	check(p.data.rich == 1 and Save.tally.get("harvested", 0) >= 3 and Save.tally.get("planted", 0) >= 2, "harvesting uses up compost and counts toward progress")

	var sleeping: Base.Piece = b.pieces[1]
	sleeping.data.plots[0] = Garden.plant("flax")
	sleeping.data.moisture = 0.42
	Clock.now = (floorf(Clock.now / Clock.DAY) + 0.70) * Clock.DAY
	var skipped := world.clock.sleep()
	b._run(skipped, true, true)
	check(skipped > 0.0 and sleeping.data.plots[0].grown > 0.40, "sleep moves crops forward through the skipped night")


func _step(seconds: float) -> void:
	Clock.now += seconds
	b._run(seconds, true)


func _likings() -> void:
	var data := {}
	Garden.prepare(data)
	for i in 3:
		data.plots[i] = Garden.plant(["flax", "potato", "tomato"][i])
	var dry := data.duplicate(true)
	var middle := data.duplicate(true)
	var thirsty := data.duplicate(true)
	Garden._grow(dry, 30.0, 0.29, 0.8, false, false, true)
	Garden._grow(middle, 30.0, 0.47, 0.8, false, false, true)
	Garden._grow(thirsty, 30.0, 0.79, 0.8, false, false, true)
	check(dry.plots[0].grown > 0.06 and dry.plots[2].grown == 0.0, "dry-loving flax grows where thirsty tomatoes stop")
	check(middle.plots[1].grown > dry.plots[1].grown, "potatoes prefer middle moisture")
	check(thirsty.plots[2].grown > middle.plots[2].grown and thirsty.plots[0].grown < middle.plots[0].grown, "thirsty tomatoes like a wet bed that slows flax")
	check(Garden.wilt(dry.plots[2], 0.29) and not Garden.wilt(dry.plots[2], 0.65), "wilted plants stand up when watered")
	var weedy := data.duplicate(true)
	weedy.plots[0]["weed"] = true
	Garden._grow(weedy, 30.0, 0.47, 0.8, false, false, true)
	check(weedy.plots[1].grown < middle.plots[1].grown, "weeds slow other crops in the same bed")
	check(Garden.loot(Garden.plant("tomato", 0, 1.0, 0.15)).tomato == 2 and Garden.loot(Garden.plant("tomato", 0, 1.0, 0.7)).tomato == 4, "one and two stars give different yields")
	data.plots[3] = Garden.plant("glowcap")
	Garden._grow(data, 20.0, 0.0, 0.0, false, true, false)
	check(data.plots[3].grown > 0.0 and data.plots[2].grown == 0.0, "glowcaps keep growing in the dark")


func _surprises() -> void:
	var p: Base.Piece = b.pieces[1]
	p.data.plots[0] = Garden.plant("pumpkin", 0, 1.0, 1.0)
	p.data.plots[1] = Garden.plant("pumpkin", 0, 1.0, 1.0)
	for turn in 24:
		Garden._pair(p, 0, 1, turn)
	b._tell(p)
	check(p.data.plots[0].get("giant", -1) == 1 and p.data.plots[1].get("giant", -1) == 0, "two three-star pumpkins can grow together")
	await _look(p, 0, -1.0)
	me().hold("axe")
	await wait(0.05)
	await tap("interact")
	check(Save.count("pumpkin") == 0, "E leaves the giant pumpkin in place")
	await tap("reel")
	check(Save.count("pumpkin") == 14 and p.data.plots[0].firm and p.data.plots[1].firm, "an axe harvests the giant and frees both places")
	check(Save.trophies.has("giant_grower") and Save.can_wear("straw_hat"), "the giant pumpkin earns the straw hat")

	p.data.moisture = 0.6
	p.data.plots[0] = Garden.plant("daisy", 1, 0.9, 0.65)
	p.data.plots[1] = Garden.plant("poppy", 1, 0.9, 0.65)
	p.data.plots[2] = Garden.empty()
	p.data.plots[3] = Garden.empty()
	for turn in 24:
		Garden._pair(p, 0, 1, turn)
		if p.data.plots[3].get("crop", "") == "peachbloom":
			break
	check(p.data.plots[3].get("crop", "") == "peachbloom" and Items.FLOWERS[-3] == "peachbloom", "two flowers set a peachbloom in a nearby place and it is a paint colour")
	p.data.plots[3].grown = 1.0
	p.data.plots[3].care = 0.74
	b._tell(p)
	await _look(p, 3)
	await tap("interact")
	check(Save.count("peachbloom") > 0 and Save.trophies.has("flower_cross") and Save.can_wear("flower_crown"), "picking the crossed flower earns its achievement")

	var figurine_at := Vector3(-0.8, 1.3, -49.4)
	b._add(19, "figurine", Vector3i.ZERO, 0, figurine_at, 0.0, {"species": 0}, false)
	var fig: Base.Piece = b.pieces[19]
	Save.tools.append("brush")
	await _look(fig)
	face(figurine_at + Vector3.UP * 0.23)
	me().hold("brush")
	await wait(0.05)
	await tap("pick_piece")
	var panels: Panels = main.hud.panels
	for button: Button in panels.find_children("*", "Button", true, false):
		if button.text.begins_with("Peachbloom"):
			button.pressed.emit()
			break
	await tap("reel")
	check(fig.data.get("paint", -1) == Items.FLOWERS.find("peachbloom"), "peachbloom paint works on a figurine through the brush picker")


func _gulls() -> void:
	var p: Base.Piece = b.pieces[1]
	Clock.now = (floorf(Clock.now / Clock.DAY) + 0.30) * Clock.DAY
	p.data.plots[5] = Garden.plant("pea", 4)
	p.data.plots[5]["sown_at"] = Clock.now
	var turn := 1
	while Garden.roll(p.id, 5, turn, 41) >= 0.12:
		turn += 1
	p.data.garden_turn = turn
	me().teleport(p.pos + Vector3(0, 0.1, 8.0))
	check(Garden._gulls(b, p, true, true) and p.data.gull.slot == 5, "an unwatched fresh seed can draw a gull by day")
	me().teleport(p.pos + Vector3(0, 0.1, 1.0))
	check(Garden._gulls(b, p, true, false) and p.data.gull.has("off") and p.data.plots[5].crop == "pea", "the gull leaves the seed when a player approaches")
	p.data.erase("gull")
	me().teleport(p.pos + Vector3(0, 0.1, 8.0))
	b._add(20, "scarecrow", Vector3i.ZERO, 0, p.pos + Vector3(0, 0, 7.0), 0.0, {}, false)
	check(not Garden._gulls(b, p, true, true) and p.data.plots[5].crop == "pea", "a scarecrow protects fresh seeds within 12 m")
	b._remove(20)
	Garden._gulls(b, p, true, true)
	Clock.now += Garden.GULL_DINE + 0.1
	check(Garden._gulls(b, p, true, false) and not p.data.plots[5].has("crop"), "an unattended gull takes only the newly planted seed")
	GardenLooks.dress(b, p)
	check(p.data.plots[5].get("pecked", false) and p.parts.get("garden_feathers", {}).has(5), "a feather stays where the gull ate")
	check(BedWords.line(b, p, 5).contains("A gull took"), "the place says a gull took the seedling")
	p.data.plots[5] = Garden.plant("pea", p.data.plots[5].rev + 1)
	GardenLooks.dress(b, p)
	check(not p.parts.garden_feathers.has(5), "planting again clears the feather")
	b._add(21, "scarecrow", Vector3i.ZERO, 0, p.pos + Vector3(0, 0, 7.0), 0.0, {}, false)
	check(BedWords.scarecrow(b, b.pieces[21]).contains("keeping gulls off"), "a scarecrow says how many beds it guards")
	b._remove(21)
	_words()


## What things say: times of day, meals, ingredients, seed bags, beds.
func _words() -> void:
	var dawn := floorf(Clock.now / Clock.DAY) * Clock.DAY
	check(GrowWords.when(10.0, dawn) == "soon", "a moment away is soon")
	check(GrowWords.when(Clock.DAY * 0.55, dawn + Clock.DAY * 0.05) == "this evening", "later the same day is this evening")
	check(GrowWords.when(Clock.DAY * 0.3, dawn + Clock.DAY * 0.8) == "by morning", "from the night the next morning is by morning")
	check(GrowWords.when(Clock.DAY * 1.05, dawn + Clock.DAY * 0.1) == "tomorrow morning", "a day on is tomorrow")
	check(GrowWords.when(Clock.DAY * 3.1, dawn) == "in about 3 days", "far off is in days")
	var meal := Cookbook.meal("honey_carrots", 2)
	check(str(Items.LIST[meal].about).begins_with("Quick legs for 6 min"), "a meal says what it does: " + Items.LIST[meal].about)
	check(str(Items.LIST.salted_fish.about).begins_with("Full for 4 min") and Items.BUFF_SECONDS < Items.LIST[Cookbook.meal("honey_carrots", 1)].buff_seconds, "campfire dishes say how long they last, a little less than one star from the stove")
	check(str(Items.LIST[Baking.slice_item("honey_cake", 3)].about).contains("Quick legs"), "a slice of cake says what it does")
	for id: String in Items.LIST:
		if Items.LIST[id].has("dish") and Items.LIST[id].has("food"):
			var line := Panels.describe(id)
			if UiKit.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x > 850.0:
				check(false, "the pack line fits: " + line)
	Save.kitchen_learned = {}
	check(GrowWords.uses("kale").contains("still to find") or GrowWords.uses("kale").contains("Goes into"), "kale says it goes into dishes: " + GrowWords.uses("kale"))
	Save.kitchen_learned = {"honey_carrots": true}
	var carrot := Panels.describe("carrot")
	check(carrot.contains("honey carrots") and UiKit.FONT.get_string_size(carrot, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x <= 850.0, "a carrot names the dishes you know: " + carrot)
	check(GrowWords.uses("plank").is_empty() and GrowWords.uses(meal).is_empty(), "planks and meals go into nothing")
	for seed: String in ["seed_potato", "seed_tomato", "seed_flax", "seed_pumpkin", "seed_carrot", "seed_pea"]:
		check(not str(Items.LIST[seed].get("shop", "")).is_empty(), "%s has a word on the bag" % Items.name_of(seed))
	for dish: String in ["kale_soup", "kale_crisps", "honey_radishes", "corn_fritters", "lemon_tea"]:
		check(Items.LIST.has(Cookbook.meal(dish, 3)), "the kitchen knows %s" % Cookbook.DISHES[dish][0])
	check(Cookbook.pick("pot", [{"id": "lemon"}, {"id": "lavender_honey"}]) == "lemon_tea" and Items.LIST[Cookbook.meal("lemon_tea", 2)].drink > 30, "honey lemon tea is mostly drink, with any honey")
	var bed: Base.Piece = b.pieces[1]
	# A place says what it is and the one thing that matters now, the most pressing first.
	bed.data.plots[0] = Garden.plant("carrot", bed.data.plots[0].rev + 1, 0.5, 0.36)
	bed.data.moisture = 0.6
	check(BedWords.line(b, bed, 0).begins_with("Carrot, ripe "), "a growing one says when it's ripe: " + BedWords.line(b, bed, 0))
	check(not BedWords.drinks(bed), "it has enough water, so nothing asks for more")
	var rain := Garden.outdoors(b, bed) and Weather.rain_at(bed.pos + Garden.WET_OFFSET, world, Clock.now) > 0.0
	bed.data.moisture = 0.2
	check(rain or BedWords.line(b, bed, 0) == "Carrot, thirsty" and BedWords.drinks(bed), "a dry one is thirsty: " + BedWords.line(b, bed, 0))
	bed.data.moisture = 0.95
	check(BedWords.line(b, bed, 0) == "Carrot, too wet, so it's slow", BedWords.line(b, bed, 0))
	bed.data.plots[0]["weed"] = true
	check(BedWords.line(b, bed, 0) == "Carrot, a weed is in the way", "a weed comes before everything else: " + BedWords.line(b, bed, 0))
	var longest := 0
	for crop: String in Items.CROPS:
		for grown: float in [0.0, 0.5, 1.0]:
			for damp: float in [0.1, 0.6, 1.0]:
				bed.data.moisture = damp
				bed.data.plots[0] = Garden.plant(crop, 90, grown, grown * 0.9)
				longest = maxi(longest, BedWords.line(b, bed, 0).length())
	check(longest <= 46, "one short line, whatever grows there (%d)" % longest)
	bed.data.moisture = 0.6


func _legacy() -> void:
	var old := {"crop": "strawberry", "grown": 0.63, "water": 70.0, "fed": true}
	b.load_state([row(1, "planter", BED, old)])
	var p: Base.Piece = b.pieces[1]
	check(p.data.plots.size() == 6 and p.data.plots.all(func(plot: Dictionary) -> bool: return plot.crop == "strawberry" and plot.grown == 0.63), "an old planter keeps six plants at the old age")
	_step(Clock.DAY)
	check(p.data.plots[0].grown == 0.63 and not p.parts.garden_plants.has(0), "a missing mod crop sleeps without losing its age")
	world.save_world()
	world.load_world()
	p = b.pieces[1]
	check(p.data.plots[5].grown == 0.63 and p.data.rich == 6, "saved world reload keeps all six dormant crops and the old fertilizer")
	Mods.use([Mods.read("res://examples/mods/strawberry_bay")])
	b._tell(p)
	p.data.moisture = 0.68
	_step(40.0)
	check(p.parts.garden_plants.has(0) and p.data.plots[0].grown > 0.63, "putting Strawberry Bay back wakes the crop at the saved age")
	var old_queue := [row(2, "campfire", BED, {"queue": [Items.first_new_recipe], "left": 6.0})]
	Garden.shift_old_recipes(old_queue)
	check(Items.RECIPES[old_queue[0][6].queue[0]].gives == "strawberry_cake", "an old mod recipe in the queue still makes the same dish")
	Mods.use([])


func _cooking() -> void:
	var meals := ["roast_carrot", "pea_bowl"]
	b.load_state([row(1, "campfire", BED)])
	me().teleport(BED + Vector3(0, 0.07, 1.5))
	Save.give({"carrot": 2, "pea": 2})
	for meal: String in meals:
		var recipe := Items.RECIPES.find_custom(func(r: Dictionary) -> bool: return r.at == "campfire" and r.gives == meal)
		check(recipe >= 0 and b.queue_up(1, recipe, 1).is_empty(), "%s goes on the campfire" % Items.name_of(meal))
	_step(18.0)
	var p: Base.Piece = b.pieces[1]
	check(p.data.get("out", {}).get("roast_carrot") == 1 and p.data.get("out", {}).get("pea_bowl") == 1, "the campfire cooks both new dishes")
	await wait(0.1)


func _sprinkler() -> void:
	b.load_state([
		row(1, "planter", BED, {"crop": "flax", "grown": 0.2}),
		row(2, "sprinkler", BED + Vector3(0, 0, 2)),
		row(3, "barrel", BED + Vector3(0, 0, 4), {"water": 3}),
		row(4, "planter", BED + Vector3(0, 0, -5), {"crop": "tomato", "grown": 0.2}),
	])
	b._run(0.5, false)
	check(b.pieces[1].data.moisture == Garden.AUTO_WATER and b.pieces[3].data.water == 2 and b.pieces[4].data.moisture < Garden.AUTO_LOW, "the sprinkler fills to the middle range and uses one barrel measure")
	b._run(0.5, false)
	check(b.pieces[3].data.water == 2, "a damp bed does not use another barrel measure")


func _scale() -> void:
	var beds: Array[Base.Piece] = []
	for i in 200:
		var p := Base.Piece.new()
		p.id = i + 100
		p.kind = "planter"
		p.pos = BED + Vector3(float(i % 9) * 0.6, 0, float(i) * 0.5)
		p.data = {"crop": "potato", "grown": 0.25, "water": 120.0}
		Garden.prepare(p.data)
		beds.append(p)
	var worst := 0.0
	var total := 0.0
	for pass_ in 40:
		Clock.now += 0.5
		var begin := Time.get_ticks_usec()
		for p in beds:
			Garden.advance(b, p, 0.5, 1.0)
		var span := (Time.get_ticks_usec() - begin) / 1000.0
		worst = maxf(worst, span)
		total += span
	var average := total / 40.0
	check(average < 18.0, "200 beds with 1,200 plants, staggered tick: %.2f ms average, %.2f ms worst" % [average, worst])


func _host() -> void:
	check(Net.host({"port": coop_port(PORT)}) == "", "garden host opens a port")
	await wait(0.3)
	world.lurker.set_physics_process(false)
	b.load_state([row(1, "planter", BED, {"crop": "potato", "grown": 1.0, "water": 200.0})])
	show_home()
	var p: Base.Piece = b.pieces[1]
	await _look(p)
	check(await until(func() -> bool: return world.players.size() == 2, 40.0), "guest joins the garden")
	if world.players.size() != 2:
		return
	var guest: Player = world.players.values().filter(func(who: Player) -> bool: return not who.local)[0]
	check(await until(func() -> bool: return guest.eye().distance_to(Garden.at(p, 4)) < 3.0, 25.0), "both players stand in reach")
	await tap("interact")                              # the host is first, the guest still asks with the old number
	_start_race.rpc_id(guest.id)
	check(await until(func() -> bool: return _guest_done, 25.0), "both requests reached the host")
	check(Save.count("potato") == 3 and p.data.plots[4].firm and p.data.plots[3].grown == 1.0, "two picks of one plant pay once and leave the next place intact")
	_second_pick.rpc_id(guest.id)
	check(await until(func() -> bool: return p.data.plots[3].get("firm", false), 25.0), "guest can pick a different place in the same bed")
	await wait(0.6)


func _guest() -> void:
	await wait(1.5)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "garden guest connects")
	check(await until(func() -> bool: return b.pieces.has(1), 40.0), "guest receives the individual plot snapshot")
	if not b.pieces.has(1):
		return
	var p: Base.Piece = b.pieces[1]
	await _look(p)
	check(await until(func() -> bool: return _race, 25.0), "guest starts the same harvest")
	# Keep the original revision even if the host update has already arrived.
	b.ask(1, "garden", {"serial": 900, "action": "pick", "item": "", "slot": 4, "rev": 0})
	await wait(0.45)
	check(Save.count("potato") == 0 and p.data.plots[4].firm, "a stale pick cannot pay out twice")
	_race_done.rpc_id(1)
	check(await until(func() -> bool: return Save.count("potato") == 3, 25.0), "guest receives the other harvest")
	Net.leave()


@rpc("authority", "reliable")
func _start_race() -> void:
	_race = true


@rpc("any_peer", "reliable")
func _race_done() -> void:
	_guest_done = true


@rpc("authority", "reliable")
func _second_pick() -> void:
	await _look(b.pieces[1], 3)
	await tap("interact")
