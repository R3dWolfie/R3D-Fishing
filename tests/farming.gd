extends Bot
## tools/test.sh farming: holding E or LMB to work a whole bed, fruit trees through the
## year, shaking fruit, blossom for the bees, the seasonal crops, the farm stand, the
## ideas, saving, then a host and a guest doing the same with refusals.

const PORT := 24971
const BED_A := Vector3(0.0, 1.3, -40.0)          # on the pier
const BED_B := Vector3(0.0, 1.3, -44.0)
const BED_C := Vector3(0.0, 1.3, -48.0)
const STAND := Vector3(0.0, 1.3, -54.0)

var b: Base
var sync := ""
var ground := Vector3.ZERO                        # open soil for trees


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	b = world.base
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


static func row(id: int, kind: String, at: Vector3, data := {}, yaw := 0.0) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, yaw, data]


func _calm() -> void:
	world.lurker.set_physics_process(false)
	Save.food = 60
	Save.drink = 60
	Controls.set_menu_open(false)


func _step(seconds: float) -> void:
	Clock.now += seconds
	b._run(seconds, true)


static func bed(crops: Array, grown := 1.0, extra := {}) -> Dictionary:
	var plots: Array = []
	for crop: String in crops:
		if crop.is_empty():
			plots.append(Garden.empty())
		elif crop == "firm":
			plots.append(Garden.empty(0, true))
		else:
			plots.append(Garden.plant(crop, 0, grown, grown * 0.9))
	var d := {"plots": plots, "moisture": 0.6, "rich": 0, "garden_turn": 1 << 40}
	d.merge(extra)
	return d


func _piece(kind: String) -> Base.Piece:
	for p: Base.Piece in b.pieces.values():
		if p.kind == kind:
			return p
	return null


func _stand_by(p: Base.Piece, side := Vector3(0, 0.06, 1.4)) -> void:
	me().teleport(p.pos + side)
	await wait(0.25)


## Open grass near the pier where trees may grow.
func _find_ground() -> Vector3:
	for x in range(-30, 30, 2):
		for z in range(-30, 10, 2):
			var at := Vector3(x, world.terrain.height(x, z), z)
			if at.y > 1.8 and b.why_not("tree_palm", Vector3i.ZERO, 0, at, 0.0).is_empty() and Vector2(x - Scenery.SHOP.x, z - Scenery.SHOP.z).length() > 8.0:
				return at
	return Vector3(6, world.terrain.height(6, -20), -20)


func _solo() -> void:
	Net.play_solo()
	await wait(0.2)
	_calm()
	Save.tools = ["rod", "axe", "can", "hoe", "hammer"]
	Save.pack = {}
	Save.money = 0
	b.load_state([])
	Clock.now = Clock.DAY * 8.3                 # summer
	ground = _find_ground()
	await _ideas()
	await _pick_bed()
	await _plant_bed()
	await _hoe_bed()
	_summary()
	_crops()
	await _tree_year()
	await _shake()
	_bees()
	await _stand()
	await _selling()
	await _neighbour_buys()
	await _save_load()


# ------------------------------------------------------------------ ideas

func _ideas() -> void:
	Ideas.bought.clear()
	var spots := {}
	var clash := false
	for id: String in Ideas.LIST:
		var idea: Dictionary = Ideas.LIST[id]
		if idea.branch == "Garden":
			clash = clash or spots.has(idea.card)
			spots[idea.card] = id
	check(not clash, "every Garden card has its own spot")
	check(spots.get(Vector2i(3, 1)) == "orchard" and Ideas.needs("orchard") == "flowers" and Ideas.LIST.orchard.price == 110, "Orchard sits at Garden (3,1), after the flower garden, for $110")
	check(spots.get(Vector2i(3, 2)) == "farm_stand" and Ideas.LIST.farm_stand.price == 60, "Farm stand sits at Garden (3,2) for $60 (0,2 already holds Ducks)")
	check(Ideas.for_piece("tree_cherry") == "orchard" and Ideas.for_piece(FarmStand.KIND) == "farm_stand", "the ideas open the saplings and the stand")
	var card: Vector2i = Ideas.LIST.orchard.card
	check(99 + card.x * 186 + 174 <= 835, "the cards fit on the ideas board")
	check(b.why_not("tree_apple", Vector3i.ZERO, 0, ground, 0.0) == Ideas.price_text("orchard"), "a locked sapling names its idea")
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.1, 0))
	await wait(0.2)
	Save.money = 400
	check(world.buy_idea("orchard") == "Buy Flower garden first", "the orchard needs the flower garden first")
	check(world.buy_idea("flowers").is_empty(), "bought the flower garden")
	await until(func() -> bool: return Ideas.bought.has("flowers"), 2.0)
	check(world.buy_idea("orchard").is_empty() and world.buy_idea("farm_stand").is_empty(), "bought Orchard and Farm stand")
	check(await until(func() -> bool: return Ideas.bought.has("orchard") and Ideas.bought.has("farm_stand"), 2.0) and Save.money == 400 - 25 - 110 - 60, "they cost 110 and 60 (%d left)" % Save.money)
	for id: String in Orchard.PRICES:
		var price: int = Items.SEED_PRICES.get(id, 0)
		check(price >= 30 and price <= 50, "%s sells for $%d at the shop" % [Items.name_of(id), price])
	check(b.why_not("tree_apple", Vector3i.ZERO, 0, ground, 0.0).is_empty(), "an apple sapling may go on open ground")
	check(not b.why_not("tree_apple", Vector3i.ZERO, 0, BED_A, 0.0).is_empty(), "but not on the pier")


# ------------------------------------------------------------------ holding to work a bed

func _pick_bed() -> void:
	var d := bed(["potato", "carrot", "pea", "tomato", "potato", "radish"])
	d.plots[2]["weed"] = true
	d.plots[5].grown = 0.4                      # still growing: left alone
	b.load_state([row(1, "planter", BED_A, d), row(2, "planter", BED_B, bed(["potato", "potato", "potato", "", "", ""]))])
	await wait(0.2)
	var p: Base.Piece = b.pieces[1]
	var q: Base.Piece = b.pieces[2]
	me().hold("hoe")
	# A quick tap still picks just one.
	await _stand_by(q)
	face(Garden.at(q, 1))
	await wait(0.2)
	check(me().hands.prompt.contains("Hold E  Whole bed"), "a bed with several ripe crops offers to pick it all (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.6)
	var left: int = q.data.plots.filter(func(plot: Dictionary) -> bool: return plot.get("crop", "") == "potato").size()
	check(left == 2, "a tap picks one place (%d left)" % left)
	await _stand_by(p)
	face(Garden.at(p, 4))
	await wait(0.2)
	var potatoes := Save.count("potato")
	var weeds := Save.count("weed")
	var before := me().hands.prompt
	press("interact")
	var ringed := false
	var done := false
	for i in 200:
		await get_tree().physics_frame
		if i == 40:
			print("NOTE  holding E: %s | %s | sweep %s %.2f done %d pending %s" % [before.replace("\n", " / "), me().hands.prompt.replace("\n", " / "), me().hands.garden._sweep, me().hands.garden._sweep_for, me().hands.garden._sweep_done, str(me().hands.garden._pending)])
		ringed = ringed or me().hands.garden._hold_ring.visible
		if p.data.plots.all(func(plot: Dictionary) -> bool: return not plot.get("weed", false) and (not plot.has("crop") or float(plot.grown) < 1.0)):
			done = true
			break
	press("interact", false)
	check(done, "holding E picks every ripe crop and pulls the weed")
	check(ringed, "a ring round the crosshair shows the hold working")
	check(p.data.plots[5].get("crop", "") == "radish", "a crop still growing is left in the ground")
	check(Save.count("potato") > potatoes and Save.count("weed") == weeds + 1 and Save.count("carrot") > 0 and Save.count("tomato") > 0, "everything went into the pack")
	check(p.data.plots[3].get("crop", "") == "tomato", "tomatoes stay for their next fruit")
	await wait(0.3)
	check(not me().hands.garden._hold_ring.visible, "the ring goes when the key comes up")


func _plant_bed() -> void:
	b.load_state([row(1, "planter", BED_A, bed(["", "", "", "firm", "", ""]))])
	await wait(0.2)
	var p: Base.Piece = b.pieces[1]
	Save.give({"seed_radish": 4})
	me().hold_item("seed_radish")
	await _stand_by(p)
	face(Garden.at(p, 1))
	await wait(0.2)
	check(me().hands.prompt.contains("LMB  Plant radish seeds") and me().hands.prompt.contains("Hold LMB  All free places"), "seeds over a bed: plant one, or hold for all (%s)" % me().hands.prompt)
	press("reel")
	await until(func() -> bool: return Save.count("seed_radish") == 0, 4.0)
	await wait(0.3)
	press("reel", false)
	var planted: int = p.data.plots.filter(func(plot: Dictionary) -> bool: return plot.get("crop", "") == "radish").size()
	check(planted == 4 and Save.count("seed_radish") == 0, "holding LMB plants while there are seeds (%d)" % planted)
	check(p.data.plots[3].get("firm", false) and not p.data.plots[3].has("crop"), "firm earth is skipped")
	# More seeds than places: the rest stay in the pack.
	b.load_state([row(1, "planter", BED_A, bed(["", "", "", "", "", ""]))])
	await wait(0.2)
	p = b.pieces[1]
	Save.give({"seed_sweetcorn": 9})
	me().hold_item("seed_sweetcorn")
	await wait(0.2)
	face(Garden.at(p, 4))
	await wait(0.15)
	press("reel")
	await until(func() -> bool: return p.data.plots.all(func(plot: Dictionary) -> bool: return plot.get("crop", "") == "sweetcorn"), 4.0)
	await wait(0.4)
	press("reel", false)
	check(p.data.plots.all(func(plot: Dictionary) -> bool: return plot.get("crop", "") == "sweetcorn") and Save.count("seed_sweetcorn") == 3, "six places planted, three seeds left over (%d)" % Save.count("seed_sweetcorn"))


func _hoe_bed() -> void:
	b.load_state([row(1, "planter", BED_A, bed(["firm", "firm", "potato", "firm", "firm", "firm"], 0.3))])
	await wait(0.2)
	var p: Base.Piece = b.pieces[1]
	me().hold("hoe")
	await _stand_by(p)
	face(Garden.at(p, 0))
	await wait(0.2)
	check(me().hands.prompt.contains("LMB  Loosen"), "the hoe over firm earth loosens it")
	press("reel")
	await until(func() -> bool: return p.data.plots.all(func(plot: Dictionary) -> bool: return not plot.get("firm", false)), 4.0)
	press("reel", false)
	check(p.data.plots.all(func(plot: Dictionary) -> bool: return not plot.get("firm", false)), "holding LMB with the hoe loosens the whole bed")
	check(p.data.plots[2].get("crop", "") == "potato", "and leaves the potato growing")


func _summary() -> void:
	var p: Base.Piece = b.pieces[1]
	p.data = bed(["potato", "tomato", "pea", "", "", ""], 1.0)
	p.data.plots[1].grown = 0.5
	p.data.plots[2].grown = 0.5
	p.data.plots[3]["weed"] = true
	p.data.moisture = 0.2
	check(BedWords.line(b, p, 0) == "Potato, ripe" and BedWords.line(b, p, 3) == "A weed", "each place speaks for itself: %s, %s" % [BedWords.line(b, p, 0), BedWords.line(b, p, 3)])
	p.data = bed(["potato", "", "", "", "", ""], 0.4)
	check(BedWords.line(b, p, 0).begins_with("Potato, ripe "), "a happy one only says when it's ripe: %s" % BedWords.line(b, p, 0))
	var wet_was: float = p.data.moisture
	p.data.moisture = 0.40
	check(BedWords.line(b, p, 0).ends_with(", with water"), "one that will run dry before that says so: %s" % BedWords.line(b, p, 0))
	p.data.moisture = wet_was


# ------------------------------------------------------------------ crops for the seasons

func _crops() -> void:
	var day := Clock.DAY
	var at := func(season: int) -> float: return (season * 7 + 2.5) * day
	check(is_equal_approx(Seasons.crop_pace("radish", true, at.call(Seasons.SPRING)), FieldCrops.LOVED_PACE), "radishes race along in spring")
	check(is_equal_approx(Seasons.crop_pace("sweetcorn", true, at.call(Seasons.SUMMER)), FieldCrops.LOVED_PACE), "sweetcorn loves summer")
	check(is_equal_approx(Seasons.crop_pace("kale", true, at.call(Seasons.WINTER)), FieldCrops.LOVED_PACE), "kale grows best in winter, even outside")
	check(Seasons.crop_pace("sweetcorn", true, at.call(Seasons.WINTER)) < 0.8 and is_equal_approx(Seasons.crop_pace("sweetcorn", false, at.call(Seasons.WINTER)), 1.0), "sweetcorn sulks outside in winter, not under glass")
	check(is_equal_approx(Seasons.crop_pace("potato", true, at.call(Seasons.SUMMER)), 1.0), "the old crops keep their pace")
	var loved: Array = FieldCrops.LOVES.values()
	check(loved.has(Seasons.SPRING) and loved.has(Seasons.SUMMER) and loved.has(Seasons.AUTUMN) and loved.has(Seasons.WINTER), "every season has a crop that loves it")
	check(is_equal_approx(Seasons.crop_pace("pumpkin", true, at.call(Seasons.AUTUMN)), FieldCrops.LOVED_PACE) and Seasons.crop_pace("pumpkin", true, at.call(Seasons.WINTER)) < 0.8, "pumpkins love autumn and still sulk in winter")
	for seed_id: String in ["seed_sweetcorn", "seed_radish", "seed_kale", "seed_pumpkin"]:
		check(Items.SEED_PRICES.has(seed_id) and str(Items.LIST[seed_id].get("shop", "")).begins_with("Loves "), "%s says its season on the shop row" % Items.name_of(seed_id))
	var was := Clock.now
	Clock.now = at.call(Seasons.WINTER)
	var cold: Base.Piece = b.pieces[1]
	cold.data = bed(["sweetcorn", "kale", "", "", "", ""], 0.4)
	check(not Garden.outdoors(b, cold) or BedWords.line(b, cold, 0).contains("too cold") and not BedWords.line(b, cold, 1).contains("cold"), "in winter sweetcorn says it's cold, kale doesn't (%s, %s)" % [BedWords.line(b, cold, 0), BedWords.line(b, cold, 1)])
	Clock.now = was
	for crop: String in FieldCrops.CROPS:
		check(Pieces.crop(crop, 4).get_aabb().size.y > 0.1 and Items.mesh_of(crop).get_aabb().size.length() > 0.3, "%s has its own plant and pack models" % crop)
	check(Pieces.crop("sweetcorn", 4).get_aabb().size.y > Pieces.crop("tomato", 4).get_aabb().size.y, "sweetcorn grows tall")
	check(not Items.CROPS.has("strawberry"), "no crop takes the example mod's strawberry id")
	check(Garden.compostable("radish") and Garden.compostable("apple"), "spare radishes and apples go in the compost")
	for dish: String in ["baked_apples", "cherry_compote", "lemon_sprat"]:
		check(Cookbook.DISHES.has(dish) and Items.LIST.has(Cookbook.meal(dish, 3)), "the kitchen knows %s" % Cookbook.DISHES[dish][0])
	for fruit: String in ["apple", "cherry", "lemon"]:
		check(Cookbook.FOODS.has(fruit) and Items.LIST[fruit].has("food") and Cookbook.fresh(fruit) and FarmStand.sellable(fruit), "%s is food, cooks and sells" % fruit)


# ------------------------------------------------------------------ fruit trees

func _tree_year() -> void:
	Clock.now = Clock.DAY * 0.3                   # the first spring
	b.load_state([row(1, "tree_apple", ground, {"grown": 0.0}), row(2, "tree_lemon", ground + Vector3(3.0, 0, 0), {"grown": 0.0})])
	await wait(0.2)
	var apple: Base.Piece = b.pieces[1]
	var lemon: Base.Piece = b.pieces[2]
	var stages := [Trees.stage(apple)]
	for i in 40:
		_step(Clock.DAY * 0.1)
		if stages.back() != Trees.stage(apple):
			stages.append(Trees.stage(apple))
	check(stages == [0, 1, 2, 3], "sapling, young, then a full crown over a few days (%s)" % str(stages))
	check(Clock.now / Clock.DAY < 5.5, "it is still spring")
	check(Orchard.in_blossom(apple) and Orchard.fruit_on(apple) == 0, "in spring the apple tree blossoms, no fruit yet")
	await wait(0.1)
	var spring_mesh: Mesh = apple.parts.tree.mesh
	check(apple.parts.tree.scale.is_equal_approx(Vector3.ONE) or apple.parts.has("stretch"), "the grown tree stands full size")
	check(apple.parts.body.get_child_count() > 0, "a grown trunk stops players")
	Clock.now = Clock.DAY * 7.2                   # summer
	for i in 12:
		_step(Clock.DAY * 0.06)
	await wait(0.1)
	check(int(apple.data.season) == Seasons.SUMMER and Orchard.fruit_on(apple) == Orchard.MOST.tree_apple, "summer fills the tree with apples (%d)" % Orchard.fruit_on(apple))
	check(apple.parts.tree.mesh != spring_mesh, "and it looks different")
	check(Orchard.words(apple).contains("6 apples"), "looking at it counts the apples: %s" % Orchard.words(apple))
	Clock.now = Clock.DAY * 14.2                  # autumn
	_step(10.0)
	check(int(apple.data.season) == Seasons.AUTUMN and Orchard.fruit_on(apple) > 0, "autumn still has fruit")
	var autumn_mesh: Mesh = apple.parts.tree.mesh
	Clock.now = Clock.DAY * 21.2                  # winter
	_step(10.0)
	await wait(0.1)
	check(int(apple.data.season) == Seasons.WINTER and Orchard.fruit_on(apple) == 0, "winter: the apples are gone, the branches bare")
	check(apple.parts.tree.mesh != autumn_mesh and apple.parts.tree.mesh.get_aabb().size.x < autumn_mesh.get_aabb().size.x + 0.01, "bare branches with snow")
	check(Orchard.fruit_on(lemon) > 0, "the lemon tree keeps its lemons through winter (%d)" % Orchard.fruit_on(lemon))
	var before := Orchard.fruit_on(lemon)
	for i in 6:
		_step(Clock.DAY * 0.1)
	check(Orchard.fruit_on(lemon) == before, "but grows no new ones in the cold")
	check(Orchard.words(apple).contains("resting for winter"), "it says it is resting: %s" % Orchard.words(apple))
	Clock.now = Clock.DAY * 29.2                  # spring again
	_step(10.0)
	check(Orchard.in_blossom(apple), "and in spring it blossoms again")


func _shake() -> void:
	var apple: Base.Piece = b.pieces[1]
	Clock.now = Clock.DAY * 8.2
	_step(10.0)
	apple.data.fruit = 5
	b._tell(apple)
	await wait(0.2)
	for flower: String in ["daisy", "poppy", "tulip", "lavender", "weed"]:
		Save.pack.erase(flower)                # what the beds were cleared of fills the pack
	me().hold("hoe")
	me().teleport(apple.pos + Vector3(0, 0.1, 2.0))
	await wait(0.3)
	face(apple.pos + Vector3.UP * 1.6)
	await wait(0.2)
	check(me().hands.prompt.contains("E  Shake"), "a tree with fruit can be shaken (%s)" % me().hands.prompt)
	var apples := Save.count("apple")
	var kids := apple.node.get_child_count()
	await tap("interact")
	check(await until(func() -> bool: return Save.count("apple") >= apples + 5, 2.0), "shaking it brings the apples into the pack (%d)" % (Save.count("apple") - apples))
	check(Orchard.fruit_on(apple) == 0 and apple.data.get("shaken", []).size() == 3, "the tree is bare and everyone sees it shaken")
	await wait(0.3)
	check(apple.node.get_child_count() >= kids + 5, "the fruit tumbles down (%d)" % (apple.node.get_child_count() - kids))
	await tap("interact")
	await wait(0.2)
	check(Save.count("apple") >= apples + 5 and Save.count("apple") <= apples + 6, "shaking a bare tree gives nothing")
	# A swing of the axe leaves a grown tree alone; the hammer's X takes it out.
	me().hold("axe")
	await wait(0.2)
	check(not me().hands.prompt.contains("LMB  Take out"), "an axe doesn't fell a grown fruit tree")
	press("reel")
	await wait(0.8)
	press("reel", false)
	check(b.pieces.has(apple.id), "it is still standing")
	me().hold("hammer")
	await wait(0.2)
	face(apple.pos + Vector3.UP * 1.6)
	await wait(0.2)
	check(me().hands.prompt.contains("X  Take out"), "the hammer offers to take it out (%s)" % me().hands.prompt)
	var saplings := Save.count("sapling_apple")
	await tap("take_down")
	await until(func() -> bool: return not b.pieces.has(apple.id), 3.0)
	await wait(0.3)
	check(not b.pieces.has(apple.id) and Save.count("sapling_apple") == saplings + 1, "taken out, the sapling comes back")


func _bees() -> void:
	Clock.now = Clock.DAY * 1.2
	b.load_state([row(1, "tree_cherry", ground, {"grown": 1.0}), row(2, "bee_hive", ground + Vector3(4.0, 0, 0))])
	_step(5.0)
	var tree: Base.Piece = b.pieces[1]
	check(Orchard.in_blossom(tree), "the cherry tree is in blossom")
	var near := b.animals.nearby(ground, AnimalFlowers.REACH, AnimalFlowers.SOURCES)
	check(near.has(tree), "bees look for flowers on fruit trees")
	var found := AnimalFlowers.forage(world.harvest, [tree], ground + Vector3(4.0, 0.9, 0))
	var none := AnimalFlowers.forage(world.harvest, [], ground + Vector3(4.0, 0.9, 0))
	check(int(found.count) >= int(none.count) + 4 and int(found.kinds) == int(none.kinds) + 1, "a tree in blossom counts as flowers for the bees (%d spots)" % (int(found.count) - int(none.count)))
	Clock.now = Clock.DAY * 8.2
	_step(5.0)
	var wild := AnimalFlowers.forage(world.harvest, [], ground + Vector3(4.0, 0.9, 0))
	found = AnimalFlowers.forage(world.harvest, [tree], ground + Vector3(4.0, 0.9, 0))
	check(int(found.count) == int(wild.count), "out of blossom it doesn't (%d, %d wild)" % [found.count, wild.count])


# ------------------------------------------------------------------ the farm stand

func _stand() -> void:
	b.load_state([])
	me().teleport(STAND + Vector3(0, 0.06, -2.4))
	await wait(0.3)
	Save.pack = {}
	Save.give({"plank": 8, "fibre": 8, "rope": 2, "apple": 12, "honey": 2, "seed_potato": 3})
	check(b.build(FarmStand.KIND, Vector3i.ZERO, 0, STAND, PI).is_empty(), "the farm stand goes up")
	check(await until(func() -> bool: return _piece(FarmStand.KIND) != null, 2.0), "the host built it")
	check(Pieces.LIST[FarmStand.KIND].tab == "Garden" and Pieces.sample(FarmStand.KIND).get_aabb().size.y > 1.8, "a Garden piece with its own model and awning")
	var p := _piece(FarmStand.KIND)
	check(p.data.baskets.size() == 3 and p.parts.has("goods"), "three empty baskets")
	me().hold_item("apple")
	await wait(0.2)
	face(p.pos + Vector3.UP * 0.95)
	await wait(0.2)
	check(me().hands.prompt.contains("LMB  Put out apple"), "apples in hand: put them out (%s)" % me().hands.prompt)
	await tap("reel")
	check(await until(func() -> bool: return FarmStand.held(p) == 1, 1.5) and Save.count("apple") == 11, "a click puts one apple in a basket")
	press("reel")
	await until(func() -> bool: return FarmStand.held(p) >= 8, 4.0)
	press("reel", false)
	await wait(0.4)
	var held := FarmStand.held(p)
	check(held >= 8 and Save.count("apple") == 12 - held, "holding LMB keeps putting them out (%d), nothing lost" % held)
	check(p.parts.goods.get_child_count() > 0, "they show in the baskets")
	me().hold_item("seed_potato")
	await wait(0.2)
	face(p.pos + Vector3.UP * 0.95)
	await wait(0.15)
	if not Controls.block():                    # there the click is for what the screen offers: taking them back
		await tap("reel")
	await wait(0.3)
	check(Save.count("seed_potato") == 3 and not me().hands.prompt.contains("LMB  Put out"), "seeds don't go on the stand")
	var mine := FarmStand.my_key()
	check(not mine.is_empty() and p.data.baskets.any(func(bk: Dictionary) -> bool: return bk.get("owner", "") == mine), "the host knows they're ours, by a key that is not our token")
	check(not var_to_str(p.data).contains(Save.token), "no token in the stand's data")
	# E takes our goods back while the tin is empty.
	me().hold("hoe")
	await wait(0.2)
	face(p.pos + Vector3.UP * 0.95)
	await wait(0.15)
	check(me().hands.prompt.contains("E  Take your goods back"), "E offers the goods back")
	var apples := Save.count("apple")
	await tap("interact")
	check(await until(func() -> bool: return FarmStand.held(p) == 0, 1.5) and Save.count("apple") == apples + held, "and gives every apple back")


func _selling() -> void:
	var p := _piece(FarmStand.KIND)
	var mine := FarmStand.my_key()
	p.data.baskets[0] = {"item": "apple", "n": 3, "owner": mine, "name": "Me", "price": FarmStand.price_of("apple")}
	p.data.baskets[2] = {"item": "honey", "n": 1, "owner": "someone", "name": "Friend", "price": FarmStand.price_of("honey")}
	p.data.erase("next_sale")
	b._tell(p)
	check(FarmStand.price_of("apple") >= 3 and FarmStand.price_of("egg") > Items.SEED_PRICES.egg, "prices: an apple $%d, an egg the shop's $%d plus a bit" % [FarmStand.price_of("apple"), Items.SEED_PRICES.egg])
	_step(1.0)
	var t0 := Clock.now
	var sold_at := -1.0
	for i in 400:
		_step(Clock.DAY * 0.01)
		if FarmStand.held(p) < 4 and sold_at < 0.0:
			sold_at = Clock.now
	check(sold_at > t0 + Clock.DAY * 0.02, "buyers come now and then, not all at once (%.2f days)" % ((sold_at - t0) / Clock.DAY))
	check(FarmStand.held(p) == 0, "over time everything sells")
	var tin: Dictionary = p.data.tin
	check(int(tin.get(mine, 0)) == 3 * FarmStand.price_of("apple") and int(tin.get("someone", 0)) == FarmStand.price_of("honey"), "each stocker's coins wait in the tin for them (%s)" % str(tin))
	check(p.data.get("sale", []).size() == 4, "the last sale is kept for the visit")
	# A long sleep never sells more than it holds.
	p.data.baskets[1] = {"item": "apple", "n": 2, "owner": mine, "name": "Me", "price": 6}
	_step(Clock.DAY * 5.0)
	_step(1.0)
	_step(Clock.DAY * 3.0)
	check(FarmStand.held(p) == 0 and int(p.data.tin[mine]) == 3 * FarmStand.price_of("apple") + 12, "two apples, two sales, no more (%d)" % int(p.data.tin[mine]))
	_one_buyer(p, mine)
	var money := Save.money
	me().hold("hoe")
	me().teleport(STAND + Vector3(0, 0.06, -2.4))
	await wait(0.2)
	face(p.pos + Vector3.UP * 0.95)
	await wait(0.2)
	check(me().hands.prompt.contains("E  Take $%d" % int(p.data.tin[mine])), "E offers our coins (%s)" % me().hands.prompt)
	var coins := int(p.data.tin[mine])
	await tap("interact")
	check(await until(func() -> bool: return Save.money == money + coins, 1.5), "the coins go to whoever stocked the stand ($%d)" % coins)
	check(not p.data.tin.has(mine) and int(p.data.tin.someone) == FarmStand.price_of("honey"), "a friend's coins stay for them")
	check(b.why_keep(p.id).contains("Empty"), "the stand can't be taken down with coins in the tin")


## Whoever is here anyway comes and buys, by day. At night nobody does.
func _neighbour_buys() -> void:
	var n := world.neighbours
	var p := _piece(FarmStand.KIND)
	var mine := FarmStand.my_key()
	n.reset()
	b.stand.forget()
	while range(0, 20).any(func(i: int) -> bool: return Weather.intensity(Clock.DAY * (floorf(Clock.now / Clock.DAY) + i * 0.05)) > 0.0):
		Clock.now += Clock.DAY              # a day without rain
	Clock.now = (floorf(Clock.now / Clock.DAY) - 0.2) * Clock.DAY
	p.data.tin = {}
	p.data.baskets[0] = {"item": "apple", "n": 8, "owner": mine, "name": "Me", "price": 6}
	for i in 30:
		_step(Clock.DAY * 0.01)
	check(Clock.part() > 0.09 and FarmStand.held(p) in [6, 7, 5], "nobody buys in the night, the first ones come in the morning (%d left at %.2f)" % [FarmStand.held(p), Clock.part()])
	p.data.baskets[0].n = 8
	p.data.tin = {}
	var mat := Vector3(0, 1.3, -40.0)
	b._add(9300, NeighbourPeople.MAT, Vector3i.ZERO, 0, mat, 0.0, {}, false)
	await wait(0.3)
	n._receive(9300, {"who": "reed", "mat": 9300, "at": mat, "plan": NeighbourPose.still(mat, NeighbourPose.VISIT), "leaving": false})
	n.homes[9300].merge({"phase": n._stage(n.check_room(9300)), "day": Clock.day(), "watered": [], "lights": [], "parcel": "", "parcel_day": Clock.day(), "welcome": "", "layout": n._layout})
	b.stand._next = Clock.now
	me().teleport(STAND + Vector3(3, 0.06, -3))
	b.stand.tick(p)
	check(b.stand.buyers.holds(9300), "the neighbour on the pier sets out for the stand")
	check(FarmStand.held(p) == 8, "and nothing is sold before they get there")
	check(await until(func() -> bool: return FarmStand.held(p) < 8, 30.0), "they buy when they get there (%d left)" % FarmStand.held(p))
	var at: Vector3 = NeighbourPose.read(n.homes[9300].plan).at
	var front := p.pos + FarmStandLooks.STAND_AT.rotated(Vector3.UP, p.yaw)
	check(at.distance_to(front) < 0.9 and not NeighbourPose.read(n.homes[9300].plan).moving, "standing in front of the baskets (%.2f m)" % at.distance_to(front))
	check(n.actors[9300].position.distance_to(at) < 0.3 and not is_instance_valid(p.parts.get("buyer")), "that's who everybody sees, and nobody else pops up")
	check(int(p.data.tin.get(mine, 0)) == (8 - FarmStand.held(p)) * 6, "the coins are in the tin")
	check(await until(func() -> bool: return not b.stand.buyers.out() and n.homes[9300].phase != "stand", 6.0), "then they go on with their day (%s)" % n.homes[9300].phase)
	# Talked to on the way: they stop, and the stand waits for the next one.
	b.stand._next = Clock.now
	n.homes[9300].phase = "visit"
	n._set_plan(9300, NeighbourPose.still(mat, NeighbourPose.VISIT))
	var left := FarmStand.held(p)
	b.stand.tick(p)
	check(b.stand.buyers.holds(9300), "they come again")
	await wait(0.5)
	n.chat_pause(9300, me())
	await wait(0.4)
	check(not b.stand.buyers.out() and FarmStand.held(p) == left, "talked to on the way they stay for the talk, nothing is sold")
	n.reset()
	# Somebody who rowed over and keeps us company does too, and comes back to us.
	b.stand.forget()
	me().teleport(STAND + Vector3(0.6, 0.06, 9.0))
	await wait(0.3)
	var pier := Vector3(0, 1.3, -36.0)
	n.visits.visit = {"who": "brine", "peer": 1, "phase": "ashore", "pier": pier, "dock": pier + Vector3(2.36, -1.02, 0), "sea": pier + Vector3(14, -1.0, -9), "thanked": {1: true}, "turn": 0,
		"until": Clock.now + 200.0, "more": Clock.now + 100.0, "plan": NeighbourPose.still(STAND + Vector3(0.2, 0, 6.6), NeighbourPose.VISIT)}
	n.visits._publish()
	left = FarmStand.held(p)
	b.stand._open = true
	b.stand._next = Clock.now
	b.stand.tick(p)
	check(b.stand.buyers.out() and b.stand.buyers.trip.home == 0, "somebody on a visit sets out for it")
	check(await until(func() -> bool: return FarmStand.held(p) < left, 20.0) and n.visits.actor.position.distance_to(p.pos) < 1.9, "and buys something (%d left, %.1f m off)" % [FarmStand.held(p), n.visits.actor.position.distance_to(p.pos)])
	check(await until(func() -> bool: return not b.stand.buyers.out() and n.visits.actor.position.distance_to(me().global_position) < 4.0, 15.0), "then they're with us again (%.1f m)" % n.visits.actor.position.distance_to(me().global_position))
	n.reset()
	b._remove(9300)
	p.data.baskets[0] = {}
	p.data.tin = {"someone": FarmStand.price_of("honey")}
	b._tell(p)


## Four stands, still one buyer at a time, and raw cocoa is worth what other crops are.
func _one_buyer(p: Base.Piece, mine: String) -> void:
	check(FarmStand.price_of("cocoa_beans") == 6, "raw cocoa beans go for $6")
	var tin: Dictionary = p.data.tin.duplicate()
	var counts: Array[int] = []
	for many: int in [1, 4]:
		var extra: Array[int] = []
		for i in many - 1:
			b._add(9100 + i, FarmStand.KIND, Vector3i.ZERO, 0, STAND + Vector3(4 + 3 * i, 0, 0), PI, FarmStand.fresh(), false)
			extra.append(9100 + i)
		var stands: Array = [p] + extra.map(func(id: int) -> Base.Piece: return b.pieces[id])
		var sold := 0
		var each := {}
		for day in 6:
			for stand: Base.Piece in stands:
				stand.data.baskets[0] = {"item": "apple", "n": 50, "owner": mine, "name": "Me", "price": 1}
			for i in 100:
				_step(Clock.DAY * 0.01)
			for stand: Base.Piece in stands:
				sold += 50 - int(stand.data.baskets[0].n)
				each[stand] = int(each.get(stand, 0)) + 50 - int(stand.data.baskets[0].n)
		counts.append(sold)
		check(each.values().all(func(n: int) -> bool: return n > 0) and stands.all(func(s: Base.Piece) -> bool: return s.data.next_sale == p.data.next_sale), "%d stand%s: %d sales in six days, each had some (%s)" % [many, "" if many == 1 else "s", sold, each.values()])
		for id in extra:
			b._remove(id)
	check(absi(counts[0] - counts[1]) < 12, "four stands sell as much as one (%s)" % [counts])
	p.data.baskets[0] = {}
	p.data.tin = tin
	b._tell(p)


func _save_load() -> void:
	Clock.now = Clock.DAY * 9.2
	var stand := _piece(FarmStand.KIND)
	stand.data.baskets[1] = {"item": "radish", "n": 4, "owner": "x", "name": "X", "price": 4}
	b.load_state(b.save_state() + [row(40, "tree_cherry", ground, {"grown": 1.0, "season": Seasons.SUMMER, "fruit": 3, "fruit_wait": 0.02})])
	await wait(0.2)
	var saved := var_to_str(b.save_state())
	b.load_state(str_to_var(saved))
	await wait(0.3)
	var tree: Base.Piece = b.pieces.get(40)
	var back := _piece(FarmStand.KIND)
	check(tree != null and Orchard.fruit_on(tree) == 3 and tree.parts.has("tree"), "a saved tree keeps its fruit and shows it")
	check(back != null and int(back.data.baskets[1].n) == 4 and int(back.data.tin.someone) > 0, "a saved stand keeps its baskets and its tin")
	var old := [row(41, "tree_palm", ground + Vector3(6, 0, 0), {"grown": 0.5}), row(42, "planter", BED_C, {"crop": "potato", "grown": 0.4, "water": 1.0})]
	b.load_state(old)
	await wait(0.2)
	check(b.pieces.has(41) and b.pieces.has(42) and b.pieces[42].data.plots.size() == 6, "old palms and old beds load as before")


# ------------------------------------------------------------------ host and guest

func _host() -> void:
	Net.profile_folder = sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(PORT)
	check(Net.host({"port": port}).is_empty(), "opened a host with a garden")
	await wait(0.3)
	_calm()
	Clock.now = Clock.DAY * 8.3
	for idea: String in ["flowers", "orchard", "farm_stand"]:
		Ideas.grant(idea)
	ground = _find_ground()
	var loose := bed(["", "firm", "", "firm", "", ""])
	var stall := FarmStand.fresh()
	stall["build_cost"] = Pieces.LIST[FarmStand.KIND].cost
	b.load_state([row(1, "planter", BED_A, bed(["potato", "pea", "potato", "carrot", "potato", "pea"])), row(2, "planter", BED_B, loose),
		row(3, "tree_apple", ground, {"grown": 1.0, "season": Seasons.SUMMER, "fruit": 4}), row(4, FarmStand.KIND, STAND, stall, PI)])
	FileAccess.open(sync.path_join("ground"), FileAccess.WRITE).store_var(ground)
	_signal("port", str(port))
	if not await _await_signal("guest-picked"):
		check(false, "the guest never picked")
		return
	var a: Base.Piece = b.pieces[1]
	check(a.data.plots.all(func(plot: Dictionary) -> bool: return not plot.has("crop")), "the guest's hold picked the whole bed on the host")
	if not await _await_signal("guest-stocked"):
		check(false, "the guest never stocked the stand")
		return
	var p: Base.Piece = b.pieces[4]
	var guest := ""
	for bk: Dictionary in p.data.baskets:
		if bk.get("item", "") == "apple":
			guest = bk.owner
	check(not guest.is_empty() and guest != FarmStand.my_key(), "the guest's apples are marked as the guest's")
	check(Orchard.fruit_on(b.pieces[3]) == 0, "the guest shook the tree on the host")
	p.data["next_sale"] = Clock.now
	for i in 30:
		_step(Clock.DAY * 0.12)
	check(int(p.data.tin.get(guest, 0)) > 0 and not p.data.tin.has(FarmStand.my_key()), "sales pay the guest, not the host (%s)" % str(p.data.tin))
	_signal("sold", str(int(p.data.tin.get(guest, 0))))
	if not await _await_signal("guest-done"):
		check(false, "the guest never finished")
		return
	check(not p.data.tin.has(guest), "the guest took their coins")
	var q: Base.Piece = b.pieces[2]
	check(q.data.plots[1].get("firm", false) and q.data.plots[3].get("firm", false), "refused places stayed as they were")
	_signal("host-done")


func _guest() -> void:
	if not await until(func() -> bool: return _seen("port"), 20.0):
		check(false, "no host port")
		return
	var address := "127.0.0.1:" + FileAccess.get_file_as_string(sync.path_join("port"))
	check(Net.join(address).is_empty(), "joined the host")
	if not await until(func() -> bool: return b.pieces.size() >= 4 and is_instance_valid(me()), 14.0):
		check(false, "never saw the garden")
		return
	_calm()
	ground = FileAccess.open(sync.path_join("ground"), FileAccess.READ).get_var()
	Save.tools = ["rod", "axe", "can", "hoe", "hammer"]
	var a: Base.Piece = b.pieces[1]
	me().hold("hoe")
	await _stand_by(a)
	face(Garden.at(a, 4))
	await wait(0.3)
	var potatoes := Save.count("potato")
	press("interact")
	var all := await until(func() -> bool: return a.data.plots.all(func(plot: Dictionary) -> bool: return not plot.has("crop")), 8.0)
	press("interact", false)
	check(all and Save.count("potato") > potatoes, "the guest holds E and picks the whole bed")
	_signal("guest-picked")
	# Planting a bed, with two places the guest wrongly thinks are loose.
	var q: Base.Piece = b.pieces[2]
	Save.give({"seed_carrot": 6})
	var seeds := Save.count("seed_carrot")
	me().hold_item("seed_carrot")
	await _stand_by(q)
	face(Garden.at(q, 0))
	await wait(0.3)
	q.data.plots[1].erase("firm")
	q.data.plots[3].erase("firm")
	press("reel")
	await until(func() -> bool: return q.data.plots.filter(func(plot: Dictionary) -> bool: return plot.get("crop", "") == "carrot").size() == 4 and me().hands.garden._pending.is_empty(), 8.0)
	await wait(0.8)
	press("reel", false)
	await wait(0.4)
	var planted: int = q.data.plots.filter(func(plot: Dictionary) -> bool: return plot.get("crop", "") == "carrot").size()
	check(planted == 4, "the guest's hold planted the four loose places (%d)" % planted)
	check(Save.count("seed_carrot") == seeds - 4, "the two refused seeds came back (%d left of %d)" % [Save.count("seed_carrot"), seeds])
	# Shaking the tree.
	var tree: Base.Piece = b.pieces[3]
	me().hold("hoe")
	me().teleport(ground + Vector3(0, 0.1, 2.0))
	await wait(0.4)
	face(ground + Vector3.UP * 1.6)
	await wait(0.2)
	var apples := Save.count("apple")
	await tap("interact")
	check(await until(func() -> bool: return Save.count("apple") >= apples + 4, 3.0), "the guest shakes four apples down")
	# The stand: put three apples out, then try from too far away.
	var p: Base.Piece = b.pieces[4]
	me().teleport(STAND + Vector3(0, 0.06, -2.4))
	me().hold_item("apple")
	await wait(0.4)
	face(p.pos + Vector3.UP * 0.95)
	await wait(0.2)
	for i in 3:
		await tap("reel")
		await wait(0.35)
	check(await until(func() -> bool: return FarmStand.held(p) == 3, 3.0) and Save.count("apple") == apples + 1, "the guest puts three apples out")
	me().teleport(STAND + Vector3(0, 0.06, -9.0))
	await wait(0.4)
	var before := Save.count("apple")
	var receipt := b._hold_payment({"apple": 1}, [])
	Save.take({"apple": 1})
	b._send_paid_use(p.id, "stand_stock", {"item": "apple"}, receipt)
	await until(func() -> bool: return not b._use_pending.has(receipt), 3.0)
	check(Save.count("apple") == before and FarmStand.held(p) == 3, "from far away the host says no and the apple comes back")
	_signal("guest-stocked")
	if not await _await_signal("sold"):
		check(false, "nothing sold")
		return
	var coins := FileAccess.get_file_as_string(sync.path_join("sold")).to_int()
	await until(func() -> bool: return FarmStand.coins_for(p, FarmStand.my_key()) == coins, 3.0)
	me().teleport(STAND + Vector3(0, 0.06, -2.4))
	me().hold("hoe")
	await wait(0.4)
	face(p.pos + Vector3.UP * 0.95)
	await wait(0.2)
	var money := Save.money
	check(me().hands.prompt.contains("E  Take $%d" % coins), "the guest sees their own coins in the tin (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return Save.money == money + coins, 3.0), "and takes $%d" % coins)
	_signal("guest-done")
	await _await_signal("host-done")


func _await_signal(name: String) -> bool:
	return await until(func() -> bool: return _seen(name), 25.0)


func _seen(name: String) -> bool:
	return FileAccess.file_exists(sync.path_join(name))


func _signal(name: String, value := "ready") -> void:
	var f := FileAccess.open(sync.path_join(name), FileAccess.WRITE)
	f.store_string(value)
	f.close()
