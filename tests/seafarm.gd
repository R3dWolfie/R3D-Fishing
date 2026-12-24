extends Bot
## tools/test.sh seafarm [--solo]: a new player from a seed to the first bowl with every
## key counted, sunny and dark water, sea crops with the garden's own keys, a shelf garden
## in a pod, ropes, the round pen, the snail, the kitchen, helpers that fetch things, wild
## barley, saving, then a host and a guest with refusals.

const PORT := 24987

var b: Base
var sync := ""
var spot := Vector3.ZERO
var keys := 0                                     # what the new player pressed so far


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
		"host": await _host()
		"guest": await _guest()
		_: await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


static func row(id: int, kind: String, at: Vector3, data := {}, yaw := 0.0) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, yaw, data]


static func bed(crops: Array, grown := 1.0, extra := {}) -> Dictionary:
	var plots: Array = []
	for crop: String in crops:
		plots.append(Garden.empty() if crop.is_empty() else Garden.plant(crop, 0, grown, grown * 0.9))
	var d := {"plots": plots, "moisture": 0.6, "rich": 0, "garden_turn": 1 << 40}
	d.merge(extra, true)
	return d


func _calm() -> void:
	world.lurker.set_physics_process(false)
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("thirst", 0.0)
	Controls.set_menu_open(false)


func _step(seconds: float) -> void:
	Clock.now += seconds
	b._run(seconds, true)


## Days pass in steps, the way they do when somebody plays.
func _days(days: float) -> void:
	for i in ceili(days * 20.0):
		_step(Clock.DAY / 20.0)


func _flat(high: float, low: float, size := 3) -> Vector3:
	var best := Vector3.INF
	var least := INF
	for x in range(-50, 80, 3):
		for z in range(70, 215, 3):
			var y := world.terrain.height(x, z)
			if y > high or y < low:
				continue
			var rough := 0.0
			for dx in range(-size, size + 1, 2):
				for dz in range(-size, size + 1, 2):
					rough += absf(world.terrain.height(x + dx, z + dz) - y)
			if rough < least and not world.harvest.covers(Vector3(x, y, z), 5.0) and not world.reef.blocks_build(Vector3(x, y, z), Vector3(9, 2, 9), 0.0):
				least = rough
				best = Vector3(x, y, z)
	return best


func _floor(x: float, z: float) -> Vector3:
	var at := spot + Vector3(x, 0, z)
	at.y = world.terrain.height(at.x, at.z)
	return at


## Flat dry ground by the shop, for a fire.
func _beach() -> Vector3:
	var best := Vector3.INF
	var least := INF
	for x in range(-20, 21):
		for z in range(-20, 21):
			var at := world.scenery.shop_spot + Vector3(x, 0, z)
			at.y = world.terrain.height(at.x, at.z)
			var steep := world.terrain.slope(at.x, at.z)
			if at.y > 1.0 and Vector2(x, z).length() > 9.0 and steep < least and not world.harvest.covers(at, 3.0):
				least = steep
				best = at
	return best


## Floats still beside something and looks at a point of it.
func _hover(at: Vector3, to: Vector3) -> void:
	me().teleport(at)
	me().velocity = Vector3.ZERO
	await get_tree().physics_frame
	face(to)
	await get_tree().physics_frame
	me().global_position = at
	face(to)
	await get_tree().physics_frame
	await get_tree().physics_frame


func _by(p: Base.Piece, slot := 4) -> void:
	await _hover(p.pos + Vector3(0, 0.55, 1.9).rotated(Vector3.UP, p.yaw), Garden.at(p, slot))


func _solo() -> void:
	Net.play_solo()
	await wait(0.2)
	_calm()
	Net.set_rule("free_ideas", true)
	Save.tools = ["rod", "axe", "can", "hoe", "hammer"]
	Save.pack = {}
	Clock.now = Clock.DAY * 9.3
	spot = _flat(-5.5, -9.0)
	b.load_state([])
	_catalogue()
	_places()
	await _newcomer()
	await _reef_keys()
	_reef_rules()
	await _build()
	await _shelf()
	await _ropes()
	await _pen()
	_helpers()
	await _snail()
	_kitchen()
	_wild()
	await _footprints()
	_visitor()
	_feeds_two()
	_big()
	await _keeping()


# ------------------------------------------------------------------ what there is

func _catalogue() -> void:
	var spots := {}
	var clash := false
	for id: String in Ideas.LIST:
		var idea: Dictionary = Ideas.LIST[id]
		if idea.branch == "Under water":
			clash = clash or spots.has(idea.card)
			spots[idea.card] = id
	check(not clash and spots.get(Vector2i(0, 2)) == "sea_beds" and spots.get(Vector2i(1, 3)) == "shelf_garden", "the sea farm's ideas sit in rows 2 and 3 of Under water")
	for id: String in SeaAnimals.IDEAS:
		var idea: Dictionary = Ideas.LIST[id]
		check(idea.card.x <= 3 and idea.card.y in [2, 3] and idea.has("tip") and idea.has("about"), "%s has its place, an about and a tip" % idea.name)
	for kind: String in SeaAnimals.KINDS + Garden.LOOSE:
		var info: Dictionary = Pieces.LIST[kind]
		check(info.has("about") and not Ideas.for_piece(kind).is_empty() and Pieces.sample(kind).get_aabb().size.y > 0.3, "%s: an idea opens it, it says what it does and has a model" % info.name)
		for item: String in info.cost:
			check(Items.LIST.has(item), "%s is made of %s" % [info.name, item])
	for crop: String in SeaCrops.CROPS:
		check(not Items.seed_of(crop).is_empty() and Garden.loot(Garden.plant(crop, 0, 1.0, 1.0)).size() == 2, "%s has seeds and gives them back" % Items.CROPS[crop].name)
	check(Items.SEED_PRICES.has("seed_noodle_kelp") and Items.SEED_PRICES.has("seed_sea_grapes") and not Items.SEED_PRICES.has("seed_pearl_barley"), "the shop has two kinds of sea seeds, the third is found")
	check(SeaCrops.CROPS.size() == 3 and SeaAnimals.IDEAS.size() == 4 and Garden.LOOSE.size() + SeaAnimals.KINDS.size() == 6, "three crops, four ideas and six pieces, no more")


func _places() -> void:
	var trench := Vector3(-20, world.terrain.height(-20, -110), -110)
	check(SeaPlaces.sunny_at(b, spot + Garden.WET_OFFSET) and not SeaPlaces.sunny_at(b, trench + Garden.WET_OFFSET), "the shelf is sunny, the trench is dark")
	check(SeaCrops.happy("noodle_kelp", true) and not SeaCrops.happy("noodle_kelp", false) and SeaCrops.happy("pearl_barley", false) and not SeaCrops.happy("pearl_barley", true), "kelp likes sun and barley the dark")
	check(SeaCrops.happy("sea_grapes", true) and SeaCrops.happy("sea_grapes", false), "sea grapes grow anywhere")
	for sun: bool in [true, false]:
		check(SeaPlaces.words(sun).length() < 40, "one short sentence: %s" % SeaPlaces.words(sun))


# ------------------------------------------------------------------ a bed in the sea

## One press, counted.
func _key(action: String) -> void:
	keys += 1
	await tap(action)
	await wait(0.25)


## Number key for something on the hotbar, counted.
func _number(item: String) -> void:
	keys += 1
	me().pick(Save.hotbar.find(item))
	await wait(0.25)


## Somebody who just bought a few seeds, with a bed in the sea and a fire on the beach.
func _newcomer() -> void:
	var fire := _beach()
	for crop: String in ["sea_grapes", "noodle_kelp"]:
		b.load_state([row(1, "reef_planter", _floor(0, 0), bed(["", "", "", "", "", ""])), row(2, "campfire", fire)])
		var p: Base.Piece = b.pieces[1]
		Save.pack = {}
		Save.food = 40.0
		Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
		Save.hot = 0
		Save.buffs.clear()
		me().hold("rod")
		Save.give({"seed_" + crop: 1})
		keys = 0
		check(Save.hotbar.has("seed_" + crop), "bought seeds are on the hotbar already")
		await _by(p)
		await _number("seed_" + crop)
		check(me().hands.prompt.begins_with("LMB  Plant %s" % Items.name_of("seed_" + crop).to_lower()), "it says what the click does (%s)" % me().hands.prompt.replace("\n", " / "))
		await _key("reel")
		check(p.data.plots[4].get("crop", "") == crop, "one click and it's planted")
		_days(0.5)
		me().hold("rod")
		await _by(p)
		await _key("interact")
		check(Save.count(crop) >= 3 and Save.hotbar.has(crop), "one press picks it, and it's on the hotbar (%d)" % Save.count(crop))
		var had := Save.food
		if crop == "noodle_kelp":
			await _hover(fire + Vector3(0, 0.1, 1.7), fire + Vector3(0, 0.6, 0))
			await wait(0.6)
			await _number(crop)
			check(me().hands.keys == "LMB  Hold over the fire", "by a fire it says so (%s)" % me().hands.keys)
			keys += 1
			press("reel")
			await until(func() -> bool: return me().hands.prompt == "Ready", 6.0)
			press("reel", false)
			check(await until(func() -> bool: return Save.count("kelp_noodles") == 1, 2.0) and me().held_item == "kelp_noodles", "held till it's ready, it's noodles, and they're in the paw")
			await wait(0.3)
		else:
			await _number(crop)
		await _key("reel")
		check(Save.food > had, "and a click eats it (%d to %d)" % [had, Save.food])
		check(keys == (6 if crop == "noodle_kelp" else 5), "from a seed to eating %s: %d presses, no window" % ["the first bowl of noodles" if crop == "noodle_kelp" else "the first sea grapes", keys])
		check(Save.buffs.has("warm") == (crop == "noodle_kelp"), "noodles warm you, grapes don't")


func _reef_keys() -> void:
	b.load_state([row(1, "reef_planter", _floor(0, 0), bed(["", "", "", "", "", ""]))])
	var p: Base.Piece = b.pieces[1]
	Save.pack = {"seed_noodle_kelp": 7, "seed_pearl_barley": 1, "compost": 2, "seed_potato": 1}
	me().hold_item("seed_noodle_kelp")
	await _by(p)
	check(me().hands.prompt.contains("LMB  Plant noodle kelp seeds") and not me().hands.prompt.contains("likes"), "kelp in the sun: nothing to warn about (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await until(func() -> bool: return p.data.plots[4].has("crop"), 1.0)
	check(p.data.plots[4].get("crop", "") == "noodle_kelp", "a click plants it")
	me().hold_item("seed_pearl_barley")
	await _by(p, 1)
	check(me().hands.prompt.contains("It likes dark water. Here it grows slowly"), "barley in the sun: one sentence (%s)" % me().hands.prompt.replace("\n", " / "))
	await wait(0.3)
	await tap("reel")
	await until(func() -> bool: return p.data.plots[1].has("crop"), 1.0)
	for slot in [1, 4]:
		p.data.plots[slot].grown = 0.8
	b._tell(p)
	await wait(0.7)
	var sad: Node3D = p.parts.garden_plants[1]
	var glad: Node3D = p.parts.garden_plants[4]
	check(sad.rotation.x > 0.3 and sad.scale.y < 0.7 and glad.rotation.x < 0.05 and glad.scale.y > 0.95, "barley in the sun hangs its head, kelp stands tall (%.2f, %.2f)" % [sad.scale.y, glad.scale.y])
	me().hold_item("seed_potato")
	await _by(p, 3)
	check(me().hands.prompt.contains("won't grow here"), "potatoes don't grow in the sea")
	me().hold("hoe")
	await _by(p, 0)
	check(me().hands.prompt.contains("Sunny water, good for noodle kelp") and me().hands.prompt.contains("E  Seeds"), "an empty place says what the water is like (%s)" % me().hands.prompt.replace("\n", " / "))
	me().hold_item("compost")
	await _by(p, 4)
	check(me().hands.prompt.contains("LMB  Add compost, rich for 4 harvests"), "compost, with the words from the garden (%s)" % me().hands.prompt.replace("\n", " / "))
	await wait(0.3)
	await tap("reel")
	check(await until(func() -> bool: return p.data.rich == Garden.RICH_HARVESTS, 1.0) and Save.count("compost") == 1, "a click feeds the bed for %d harvests, like on land" % Garden.RICH_HARVESTS)
	check(b._refund_cost(p).get("seed_noodle_kelp", 0) == 1, "taking the bed down gives back the plants")


func _reef_rules() -> void:
	b.load_state([row(1, "reef_planter", _floor(0, 0), bed(["noodle_kelp", "pearl_barley", "noodle_kelp", "sea_grapes", "", ""], 0.05)), row(2, "planter", _floor(4, 0), bed(["glow", "noodle_kelp", "", "", "", ""], 0.05))])
	var p: Base.Piece = b.pieces[1]
	var q: Base.Piece = b.pieces[2]
	_days(0.3)
	check(float(p.data.plots[0].grown) > 0.6 and float(p.data.plots[1].grown) > 0.1 and float(p.data.plots[1].grown) < 0.4, "in the sun kelp shoots up and barley creeps along, but it grows (%.2f, %.2f)" % [p.data.plots[0].grown, p.data.plots[1].grown])
	check(absf(float(q.data.plots[0].grown) - 0.05 - 0.3 / 0.5) < 0.05 and float(q.data.plots[1].grown) > 0.6, "glow bait keeps its old pace in an old planter, and kelp grows there too (%.2f)" % q.data.plots[0].grown)
	check(BedWords.outlook(b, p, p.data.plots[0]).begins_with("Ripe "), "it says when: %s" % BedWords.outlook(b, p, p.data.plots[0]))
	check(Garden.hint(p.data.plots[0], 0.6, Garden.season_word(b, p, p.data.plots[0])).contains("happy here"), "and how it is: %s" % Garden.hint(p.data.plots[0], 0.6, Garden.season_word(b, p, p.data.plots[0])))
	check(Garden.hint(p.data.plots[1], 0.6, Garden.season_word(b, p, p.data.plots[1])).contains("likes dark water"), "barley says what it likes")
	for cut in 3:
		while float(p.data.plots[0].grown) < 1.0:
			_days(0.05)
		var got := Garden.loot(p.data.plots[0])
		check(int(got.noodle_kelp) >= 1, "cut %d gives kelp (%s)" % [cut + 1, str(got)])
		check(Garden.hint(p.data.plots[0], 0.6).contains("E  Cut, it grows back") == (cut < 2), "%s" % Garden.hint(p.data.plots[0], 0.6))
		Garden.harvest(p, 0)
	check(not p.data.plots[0].has("crop") and not p.data.plots[0].get("firm", false), "after three cuts it's done, and the sand stays loose")
	# The right water, compost and no weeds make three stars. The wrong water makes one.
	b.load_state([row(1, "reef_planter", _floor(0, 0), bed(["noodle_kelp", "pearl_barley", "", "", "", ""], 0.0, {"rich": 4}))])
	p = b.pieces[1]
	_days(0.42)
	while float(p.data.plots[0].grown) < 1.0:
		_days(0.05)
	check(Garden.stars(p.data.plots[0]) == 3 and Garden.stars(p.data.plots[1]) == 1, "happy, fed kelp earns three stars, barley in the sun one (%d, %d)" % [Garden.stars(p.data.plots[0]), Garden.stars(p.data.plots[1])])
	check(Garden.loot(p.data.plots[0]).noodle_kelp == 5, "and three stars give five")
	var turn := 1
	while Garden.roll(p.id, 3, turn, 7) >= 0.085:
		turn += 1
	p.data.garden_turn = turn - 1
	Garden._events(p, turn - 1, turn)
	check(p.data.plots[3].get("weed", false), "weeds find a sea bed too")
	check(not Garden.wants_water(p) and Garden.moisture_word(Items.CROPS.noodle_kelp, 0.0).is_empty(), "nothing in the sea is ever thirsty")
	check(b.why_not("reef_planter", Vector3i.ZERO, 0, Vector3(0, 1.3, -48), 0.0).contains("deeper water"), "a reef planter wants the sea")


func _build() -> void:
	b.load_state([])
	Save.pack = {"stone": 20, "sand": 12, "rope": 16, "copper": 12, "sea_pearl": 1}
	for want: Array in [["reef_planter", 0.0, 0.0], ["mussel_rope", 3.0, 0.0], ["fish_pen", 0.0, -4.0], ["clam_light", -2.4, 1.6]]:
		var at := _floor(want[1], want[2])
		await _hover(at + Vector3(0, 1.2, 1.9), at)
		var why := b.build(want[0], Vector3i.ZERO, 0, at, 0.0)
		var there := await until(func() -> bool: return b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == want[0]), 1.0)
		check(why.is_empty() and there, "%s goes up on the sea floor%s" % [Pieces.LIST[want[0]].name, "" if why.is_empty() else ": " + why])
		await wait(0.3)
	check(Save.count("sea_pearl") == 0 and Save.count("rope") == 16 - 4 - 7, "each took what it costs (%d rope left)" % Save.count("rope"))
	var light: Base.Piece = b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "clam_light")[0]
	check(b.why_not("clam_light", Vector3i.ZERO, 0, Vector3(0, 1.3, -48), 0.0).is_empty() and light.parts.light.visible, "a pearl light glows, and may stand on land too")
	check(b.why_not("snail_house", Vector3i.ZERO, 0, _floor(5, 4), 0.0) == "Has to stay dry", "the snail lives indoors")


# ------------------------------------------------------------------ indoors

func _pods(more: Array) -> Vector3:
	var cell := Pieces.cell_of(spot + Vector3(0, 1.6, 0))
	b.load_state([[90, "pod", cell, 0, Vector3.ZERO, 0.0, {}], [91, "pod", cell + Vector3i(1, 0, 0), 0, Vector3.ZERO, 0.0, {}]] + more.map(func(r: Array) -> Array:
		r[4] = Pieces.center(cell) + r[4]
		return r))
	return Pieces.center(cell)


func _shelf() -> void:
	Clock.now = Clock.DAY * 23.3                   # winter outside
	var crops := ["tomato", "carrot", "pea", "potato", "radish", "daisy"]
	var middle := _pods([row(1, "grow_shelf", Vector3(-0.2, 0, 1.0), bed(crops, 0.05), PI), row(2, "planter", Vector3(3.0, 0, 0.8), bed(crops, 0.05))])
	var p: Base.Piece = b.pieces[1]
	var q: Base.Piece = b.pieces[2]
	check(Seasons.of(int(Clock.now / Clock.DAY) + 1) == Seasons.WINTER and Garden.season_word(b, q, q.data.plots[0]).is_empty() and not Garden.outdoors(b, q), "winter doesn't reach a bed in a pod")
	check(b.why_not("grow_shelf", Vector3i.ZERO, 0, middle + Vector3(2.4, 0, -0.9), 0.0).is_empty(), "a shelf garden goes in a pod")
	check(b.why_not("grow_shelf", Vector3i.ZERO, 0, _floor(6, 5), 0.0) == "Has to stay dry", "and not in the sea")
	check(Garden.can_plant(b, p, Items.CROPS.tomato).is_empty() and Garden.can_plant(b, p, Items.CROPS.noodle_kelp) == "That won't grow here", "land crops grow on it, sea crops don't")
	Clock.now = Clock.DAY * 23.72                  # after sunset
	for bed_: Base.Piece in [p, q]:
		bed_.data.moisture = 0.6
	_days(0.1)
	var plain := float(p.data.plots[1].grown)
	check(plain > 0.1, "it grows without sparks too (%.2f)" % plain)
	b.load_state(b.save_state() + [row(3, "spark_jar", middle + Vector3(1.6, 0, 1.0), {"sparks": 180.0})])
	p = b.pieces[1]
	b.power.rebuild()
	b.power.step(1.0, Clock.now)
	check(GrowShelf.light(b, p).x > 0.9 and GrowShelf.served(b, p) > 0.9 and p.parts.grow_light.visible, "a jar lights its lamps")
	check(b.power.hint(p).contains("Lamps on"), "and it says so: %s" % b.power.hint(p).replace("\n", " / "))
	Clock.now = Clock.DAY * 23.72
	for plot: Dictionary in p.data.plots:
		plot.grown = 0.05
	p.data.moisture = 0.6
	b.pieces[3].data.sparks = 180.0
	for i in 2:
		b.power.step(1.0, Clock.now)
		_step(Clock.DAY / 20.0)
	var lit := float(p.data.plots[1].grown)
	check((lit - 0.05) > (plain - 0.05) * 1.6, "lamps on, it grows far quicker in the evening (%.2f against %.2f)" % [lit, plain])
	# Water: by hand, or through a hose from a tank.
	p.data.moisture = 0.2
	_step(1.0)
	check(float(p.data.moisture) < 0.25 and GrowShelf.words(b, p).contains("by hand"), "nothing near: it waits for the can (%s)" % GrowShelf.words(b, p))
	b.load_state(b.save_state() + [row(4, "water_tank", middle + Vector3(3.2, 0, -0.7), {"water": 5})])
	p = b.pieces[1]
	_step(1.0)
	check(float(p.data.moisture) >= Garden.AUTO_WATER - 0.02 and int(b.pieces[4].data.water) == 4, "with a tank in reach it drinks one fill through its hose")
	check(GrowShelf.words(b, p).contains("hose"), GrowShelf.words(b, p))
	me().teleport(middle + Vector3(-0.2, 0.05, -0.7))
	me().hold("hoe")
	await wait(0.2)
	for slot in [1, 4]:
		face(Garden.at(p, slot) + Vector3.UP * 0.02)
		await wait(0.12)
		check(me().hands.garden.slot == slot, "looking at place %d on the shelf picks that place (%d)" % [slot, me().hands.garden.slot])
	p.data.plots[4].grown = 1.0
	b._tell(p)
	await wait(0.1)
	await tap("interact")
	await wait(0.3)
	check(not p.data.plots[4].has("crop") and not p.data.plots[4].get("firm", false) and Save.count("radish") > 0, "E picks it, and moss needs no hoe")
	# In a cave without a crystal lamp a shelf still grows, just slowly.
	check(b.power.devices.has(p.id) and not GrowShelf.growing(b.pieces[2]) == false, "the grid knows the shelf")


# ------------------------------------------------------------------ the animals

func _ropes() -> void:
	Clock.now = Clock.DAY * 9.3
	b.load_state([row(1, "mussel_rope", _floor(0, 0))])
	var p: Base.Piece = b.pieces[1]
	check(p.data.out.is_empty(), "a new rope is empty")
	_days(0.4)
	check(SeaAnimals.mussels(p) >= 2 and SeaAnimals.mussels(p) <= 5, "mussels settle on it by themselves (%d)" % SeaAnimals.mussels(p))
	_days(1.0)
	check(SeaAnimals.mussels(p) == 6, "six bunches and it's full")
	var pearls := 0
	for day in 60:
		p.data.out = {}
		_days(0.8)
		pearls += int(p.data.out.get("sea_pearl", 0))
	check(pearls >= 8 and pearls <= 40, "sixty full ropes brought %d pearls" % pearls)
	p.data.out = {"mussel": 6, "sea_pearl": 1}
	b._tell(p)
	Save.pack = {}
	me().hold("hoe")
	await _hover(p.pos + Vector3(0.1, 0.4, 1.8), p.pos + Vector3(0, 1.1, 0))
	check(me().hands.prompt.begins_with("E  Take 6 mussels and a pearl"), "it says what you'd get (%s)" % me().hands.prompt.replace("\n", " / "))
	check(b.why_keep(p.id).contains("Empty it first"), "and a rope with something on it stays up")
	await tap("interact")
	check(await until(func() -> bool: return Save.count("mussel") == 6, 1.0) and Save.count("sea_pearl") == 1 and p.data.out.is_empty(), "E takes it")


func _pen() -> void:
	b.load_state([row(1, "fish_pen", _floor(0, 0))])
	var p: Base.Piece = b.pieces[1]
	Save.pack = {"weed": 2}
	Save.bag = [{"species": 1, "weight": 1.2, "value": 14}, {"species": 0, "weight": 0.3, "value": 6}, {"species": 5, "weight": 60.0, "value": 300}]
	me().hold("hoe")
	var at := p.pos + Vector3(0, 0.7, 2.9)
	var to := p.pos + Vector3(0, 0.7, 1.5)
	await _hover(at, to)
	check(me().hands.prompt.begins_with("LMB  Let in your Puddle Sprat") and me().hands.keys.contains("RMB  Another fish"), "a pen offers to let in a fish (%s, %s)" % [me().hands.prompt.replace("\n", " / "), me().hands.keys])
	await tap("pick_piece")
	await _hover(at, to)
	check(me().hands.prompt.begins_with("LMB  Let in your Butterbelly"), "right mouse looks at another one")
	await tap("reel")
	check(await until(func() -> bool: return p.data.fish.size() == 1, 1.0) and Save.bag.size() == 2, "a click lets it in")
	await wait(0.3)
	await _hover(at, to)
	await tap("interact")
	check(await until(func() -> bool: return p.data.fish.size() == 2, 1.0), "and the sprat after it")
	await wait(0.3)
	await _hover(at, to)
	check(not me().hands.prompt.contains("Moonjaw") and Save.bag.size() == 1, "a moonjaw is too big to be asked in")
	check(p.parts.models.size() == 2, "both swim in it")
	check(SeaAnimals.fish_name(p, p.data.fish[0]) != SeaAnimals.fish_name(p, p.data.fish[1]) and me().hands.prompt.contains(SeaAnimals.fish_name(p, p.data.fish[1])), "and have names: %s" % me().hands.prompt.replace("\n", " / "))
	check(b.why_keep(p.id).contains("Take the fish out first"), "a pen with fish in it stays up")
	me().hold_item("weed")
	await _hover(at, to)
	check(me().hands.prompt.contains("hungry") and me().hands.keys.begins_with("LMB  Feed the fish"), "hungry fish and a weed in hand (%s)" % me().hands.keys)
	await tap("reel")
	check(await until(func() -> bool: return int(p.data.fed) == SeaAnimals.today(), 1.0) and Save.count("weed") == 1, "one weed feeds them all")
	await wait(0.3)
	b.farm.order(p.id, "feed", {"weed": 1})
	await wait(0.2)
	check(Save.count("weed") == 1, "a second helping comes back")
	_days(1.0)
	check(int(p.data.out.get("roe", 0)) == 2, "by morning each left one roe (%s)" % str(p.data.out))
	await _hover(at, to)
	check(me().hands.prompt.begins_with("E  Take 2 roe"), "it says so (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return Save.count("roe") == 2, 1.0) and p.data.out.is_empty(), "E takes what they left")
	await wait(0.3)
	var many: int = p.data.fish.size()
	await _hover(at, to)
	await tap("take_down")
	check(await until(func() -> bool: return p.data.fish.size() == many - 1, 1.0) and Save.bag.size() == 2, "X takes one out again")
	_days(3.0)
	check(p.data.fish.size() == many - 1, "forgotten for days, they're all still there")


## Whatever picks beds and empties machines finds the sea farm too: a helper that knows
## only Garden and data.out, the way the wind-up crab does it.
func _helpers() -> void:
	Clock.now = Clock.DAY * 9.3
	b.load_state([row(1, "reef_planter", _floor(0, 0), bed(["sea_grapes", "noodle_kelp", "pearl_barley", "", "", ""], 1.0)), row(2, "mussel_rope", _floor(3, 0), {"out": {"mussel": 6}}), row(3, "fish_pen", _floor(-4, 0), {"out": {"roe": 3}})])
	var p: Base.Piece = b.pieces[1]
	var home := {}
	for slot in 3:
		var crop: String = p.data.plots[slot].crop
		var got := Garden.loot(p.data.plots[slot])
		Garden.harvest(p, slot)
		if not p.data.plots[slot].has("crop"):
			check(int(got.get(Items.seed_of(crop), 0)) > 0, "%s brings a seed to plant it again" % Items.CROPS[crop].name)
			p.data.plots[slot] = Garden.plant(crop, int(p.data.plots[slot].rev) + 1)
		home.merge(got)
	check(p.data.plots[0].crop == "sea_grapes" and p.data.plots[1].crop == "noodle_kelp" and p.data.plots[2].crop == "pearl_barley" and home.has("noodle_kelp"), "a helper that only knows the garden picks and plants again")
	for id in [2, 3]:
		home.merge(b.pieces[id].data.out)
		b.pieces[id].data.out = {}
		b._tell(b.pieces[id])
	_days(0.4)
	check(int(home.mussel) == 6 and int(home.roe) == 3 and SeaAnimals.mussels(b.pieces[2]) > 0, "it empties ropes and pens through data.out, and they fill up again")


func _snail() -> void:
	Clock.now = Clock.DAY * 9.3
	var middle := _pods([row(2, "planter", Vector3(0.5, 0, 0.8), bed(["carrot", "carrot", "carrot", "carrot", "carrot", "carrot"], 0.1))])
	check(GrowShelf.light(b, b.pieces[2]).y == 0.0, "glass gets cloudy by itself")
	middle = _pods([row(1, "snail_house", Vector3(-1.0, 0, -1.0)), row(2, "planter", Vector3(0.5, 0, 0.8), bed(["carrot", "carrot", "carrot", "carrot", "carrot", "carrot"], 0.1))])
	var p: Base.Piece = b.pieces[1]
	me().teleport(middle + Vector3(-0.3, 0.05, 0.2))
	me().hold("hoe")
	await wait(0.2)
	face(p.pos + Vector3.UP * 0.25)
	await wait(0.15)
	check(me().hands.prompt.begins_with("E  Say hello"), "a snail to say hello to (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return p.data.has("hello"), 1.0), "and it hears you")
	check(GrowShelf.light(b, b.pieces[2]).y > 0.1, "clean glass lets more light on the beds in there")
	b.farm._place_snail(p)
	check(int(p.parts.side) >= 0, "it goes up a pane of the pod")
	var first := int(p.parts.side)
	var pane: Vector3 = SeaAnimals._pane(Pieces.cell_of(p.pos + Vector3.UP * 0.2), first).origin
	b.load_state(b.save_state() + [row(9, "bookshelf", Vector3(pane.x, p.pos.y, pane.z).lerp(Vector3(middle.x, p.pos.y, middle.z), 0.2))])
	p = b.pieces[1]
	b.farm._place_snail(p)
	check(int(p.parts.side) >= 0 and int(p.parts.side) != first, "and picks another one when a bookshelf stands in front")


# ------------------------------------------------------------------ the kitchen

func _kitchen() -> void:
	for food: String in SeaCrops.CROPS.keys() + ["roe"]:
		var n := 0
		for dish: String in Cookbook.DISHES:
			n += int(food in Cookbook.DISHES[dish][2])
		check(Cookbook.FOODS.has(food) and Items.LIST.has("chopped_" + food) and n + int(SeaFood.OVER_FIRE.has(food)) >= (1 if food == "roe" else 2), "%s: %d dishes%s" % [Items.name_of(food), n, " and noodles" if SeaFood.OVER_FIRE.has(food) else ""])
	var sets := {}
	var twice := false
	for dish: String in Cookbook.DISHES:
		var spec: Array = Cookbook.DISHES[dish]
		if spec[2].is_empty():
			continue
		var needs: Array = spec[2].duplicate()
		needs.sort()
		var key := str(spec[1]) + str(needs)
		twice = twice or sets.has(key)
		sets[key] = true
	check(not twice, "no two dishes ask for the same things")
	check(Cookbook.pick("pan", [{"id": "roe"}, {"id": "pearl_barley"}]) == "roe_barley" and Cookbook.pick("pan", [{"id": "shrimp"}, {"id": "sea_grapes"}]) == "grape_prawns", "two dishes for the pan")
	check(Cookbook.pick("pot", [{"id": "sea_grapes"}, {"id": "noodle_kelp"}, {"id": "pearl_barley"}, {"id": "mussel"}]) == "reef_pot", "and one for the pot, with everything in it")
	check(str(Items.LIST.kelp_noodles.about).contains("cold won't slow you") and str(Items.LIST.noodle_kelp.about).contains("over a fire"), "kelp says how to cook it, noodles say what they do")
	Save.buffs.clear()
	Save.food = 40.0
	Save.pack = {"kelp_noodles": 1}
	check(Save.eat("kelp_noodles") and Save.buffs.has("warm"), "eating noodles warms you")
	var slow := _swim_speed(false)
	var quick := _swim_speed(true)
	check(quick > slow * 1.08, "warm inside, the cold at 70 m no longer slows you (%.2f to %.2f m/s)" % [slow, quick])
	Save.buffs.clear()
	check(Cookbook.FUEL.has("kelp") and Items.LIST.kelp.get("hold", false), "wild kelp burns in a stove, so a kitchen down there needs no wood")
	check(Garden.compostable("noodle_kelp") and Garden.compostable("kelp"), "and what's left over makes compost")


func _swim_speed(warm: bool) -> float:
	if warm:
		Save.buffs["warm"] = 60.0
	else:
		Save.buffs.erase("warm")
	me().velocity = Vector3.ZERO
	Controls.set_menu_open(false)
	press("forward")
	for i in 120:
		me()._swim(Vector2(0, -1), 73.0, 1.0 / 60.0)
	press("forward", false)
	var speed := me().velocity.length()
	me().velocity = Vector3.ZERO
	return speed


func _wild() -> void:
	var h := world.harvest
	var barley := 0
	var good := true
	for i in h.kinds.size():
		if h.kinds[i] == SeaCrops.WILD_BARLEY:
			barley += 1
			good = good and h.spots[i].y < -23.0 and not SeaPlaces.sunny_at(b, h.spots[i] + Garden.WET_OFFSET)
	var first := h.kinds.find(SeaCrops.WILD_BARLEY)
	check(barley >= 20 and good, "pearl barley grows wild where it's dark (%d)" % barley)
	check(first > h.kinds.rfind(DeepData.STONE) and first > h.kinds.rfind(DeepData.PEARL_NODE), "it comes after everything older saves count")


## What grows on the sea floor makes room for what's built there, and comes back after.
func _footprints() -> void:
	var h := world.harvest
	var fields: Array = world.scenery.sea_fields
	var kelp: Array = fields.filter(func(f: Array) -> bool: return f[3] > 5.0)
	check(not kelp.is_empty(), "the loose kelp is known")
	var rows: Array = []
	var kinds := [SeaCrops.BED, SeaAnimals.ROPE, SeaCrops.BED, SeaAnimals.PEN, SeaCrops.BED, SeaAnimals.CLAM]
	for f: Array in kelp:
		for t: Transform3D in f[1]:
			if rows.size() < kinds.size() and rows.all(func(r: Array) -> bool: return r[4].distance_to(t.origin) > 9.0):
				rows.append(row(rows.size() + 1, kinds[rows.size()], t.origin + Vector3(0.2, 0, 0.1), {}, rows.size() * 0.4))
	# One right on kelp to pick, as an old world might have it.
	var pick := -1
	for i in h.kinds.size():
		if h.kinds[i] == "kelp" and h.is_there(i) and rows.all(func(r: Array) -> bool: return r[4].distance_to(h.spots[i]) > 9.0):
			pick = i
			break
	rows.append(row(20, SeaCrops.BED, h.spots[pick]))
	var before := h.save_state()
	b.load_state(rows)
	await wait(0.1)
	var ground := b.farm.ground
	check(ground.hidden() >= kinds.size() and ground.trespassers().is_empty(), "nothing grows through a bed, a rope, a pen or a light (%d plants and rocks made room)" % ground.hidden())
	check(not h.is_there(pick) and h.save_state() == before, "kelp to pick under a bed waits, and its number in the save stays")
	check(world.reef.covered(b.pieces[4].pos + Vector3(1.4, 0.0, 0.0), 0.3) and not world.reef.covered(b.pieces[4].pos + Vector3(4.5, 0.0, 0.0), 0.3), "corals keep out of the whole pen, not only its middle")
	for p: Base.Piece in b.pieces.values():
		b._remove(p.id)
	await wait(0.1)
	check(ground.hidden() == 0 and h.is_there(pick), "and it all comes back when they're taken down")


func _visitor() -> void:
	Clock.now = Clock.DAY * 9.3
	b.load_state([row(1, "reef_planter", _floor(0, 0), bed(["sea_grapes", "sea_grapes", "sea_grapes", "sea_grapes", "", ""], 1.0))])
	var p: Base.Piece = b.pieces[1]
	var days := 0
	for day in 40:
		Clock.now = Clock.DAY * (9.3 + day)
		days += int(SeaGuests.here(b, p))
	check(days > 12 and days < 32, "on about half the days a seahorse moves into a tidy bed (%d of 40)" % days)
	while not SeaGuests.here(b, p):
		Clock.now += Clock.DAY
	SeaGuests.dress(b, p)
	var got := {"sea_grapes": 3, "seed_sea_grapes": 1}
	SeaGuests.improve(b, p, got)
	check(got == {"sea_grapes": 4, "seed_sea_grapes": 1} and p.parts.has("guest"), "then every harvest there gives one more")
	p.data.plots[4]["weed"] = true
	SeaGuests.dress(b, p)
	check(not SeaGuests.here(b, p) and not p.parts.has("guest"), "it doesn't care for weeds")


## Two people, four rooms: two planters and a fire are enough.
func _feeds_two() -> void:
	b.load_state([row(1, "reef_planter", _floor(0, 0), bed(["noodle_kelp", "noodle_kelp", "noodle_kelp", "noodle_kelp", "noodle_kelp", "noodle_kelp"], 0.0, {"rich": 4})),
		row(2, "reef_planter", _floor(3, 0), bed(["sea_grapes", "sea_grapes", "sea_grapes", "sea_grapes", "sea_grapes", "sea_grapes"], 0.0, {"rich": 4}))])
	var food := 0.0
	var drink := 0.0
	var days := 4
	for i in days * 20:
		_step(Clock.DAY / 20.0)
		if i % 10 != 9:
			continue                       # two rounds a day
		for id in [1, 2]:
			var p: Base.Piece = b.pieces[id]
			for slot in 6:
				p.data.plots[slot]["weed"] = false
				if float(p.data.plots[slot].get("grown", 0.0)) >= 1.0:
					var crop: String = p.data.plots[slot].crop
					var got := Garden.loot(p.data.plots[slot])
					# Kelp becomes noodles at the fire, one each.
					var eaten: String = SeaFood.OVER_FIRE.get(crop, crop)
					food += Items.LIST[eaten].food * int(got[crop])
					drink += Items.LIST[eaten].get("drink", 0) * int(got[crop])
					Garden.harvest(p, slot)
					if not p.data.plots[slot].has("crop"):
						p.data.plots[slot] = Garden.plant(crop)
	var eats := 2.0 * days * Clock.DAY * 100.0 / 1500.0
	var drinks := 2.0 * days * Clock.DAY * 100.0 / 1300.0
	check(food >= eats and drink >= drinks * 0.6, "two beds, tended twice a day, feed two for four days (%d food for %d, %d to drink for %d)" % [food, eats, drink, drinks])


## A farm for a whole server: the host's half-second round has to stay small.
func _big() -> void:
	var rows: Array = []
	var crops := SeaCrops.CROPS.keys()
	for i in 100:
		rows.append(row(i + 1, "reef_planter", _floor(-30 + (i % 10) * 5.0, -20 + (i / 10) * 4.0), bed([crops[i % 3], crops[i % 3], crops[(i + 1) % 3], crops[i % 3], "", crops[i % 3]], 0.3)))
	for i in 12:
		rows.append(row(200 + i, "mussel_rope", _floor(-28 + i * 4.0, 22)))
		rows.append(row(300 + i, "fish_pen", _floor(-28 + i * 4.0, 27), {"fish": [{"id": 1, "species": 1, "weight": 1.0, "place": 0}], "fed": SeaAnimals.today()}))
	var took := Time.get_ticks_usec()
	b.load_state(rows)
	var load_ms := (Time.get_ticks_usec() - took) / 1000.0
	b._run(2.0, false)                          # the first look at the water of every bed
	took = Time.get_ticks_usec()
	for i in 20:
		Clock.now += 0.5
		b._run(0.5, false)
	var each := (Time.get_ticks_usec() - took) / 20000.0
	check(each < 12.0, "a hundred beds, twelve ropes and twelve pens take %.2f ms each half second (loading them %d ms)" % [each, load_ms])
	took = Time.get_ticks_usec()
	b.reef.sea.touch()
	b.reef.sea.refresh()
	print("NOTE  clearing the ground for all of them: %.1f ms" % ((Time.get_ticks_usec() - took) / 1000.0))


func _keeping() -> void:
	Clock.now = Clock.DAY * 9.3
	b.load_state([row(1, "reef_planter", _floor(0, 0), bed(["pearl_barley", "sea_grapes", "", "", "", ""], 0.4, {"rich": 2})), row(2, "fish_pen", _floor(5, 0), {"fish": [{"id": 3, "species": 1, "weight": 1.0}], "fed": 9, "out": {"roe": 2}}), row(4, "mussel_rope", _floor(0, 4), {"out": {"mussel": 3, "sea_pearl": 1}}), row(6, "clam_light", _floor(-3, 4), {"on": false})])
	var saved := var_to_str(b.save_state())
	b.load_state(str_to_var(saved))
	await wait(0.2)
	check(b.pieces.size() == 4 and int(b.pieces[1].data.rich) == 2 and b.pieces[2].data.fish.size() == 1 and int(b.pieces[2].data.out.roe) == 2 and SeaAnimals.mussels(b.pieces[4]) == 3 and int(b.pieces[4].data.out.sea_pearl) == 1 and not b.pieces[6].data.on, "a saved sea farm comes back as it was")
	b.load_state([row(1, "planter", _floor(0, 0), {"crop": "glow", "grown": 0.4, "water": 0.0})])
	await wait(0.1)
	check(b.pieces[1].data.plots[0].crop == "glow", "an old sea planter loads with its glow bait")
	_days(0.4)
	check(float(b.pieces[1].data.plots[0].grown) >= 1.0 and not b.pieces[1].data.plots.any(func(plot: Dictionary) -> bool: return plot.get("weed", false)), "and grows as it always did, without weeds")


# ------------------------------------------------------------------ host and guest

func _signal(name_: String, words := "") -> void:
	var f := FileAccess.open(sync.path_join(name_ + ".part"), FileAccess.WRITE)
	f.store_string(words)
	f.close()
	DirAccess.rename_absolute(sync.path_join(name_ + ".part"), sync.path_join(name_))


func _seen(name_: String) -> bool:
	return FileAccess.file_exists(sync.path_join(name_))


func _await_signal(name_: String, seconds := 45.0) -> bool:
	return await until(func() -> bool: return _seen(name_), seconds)


func _host() -> void:
	Net.profile_folder = sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(PORT)
	check(Net.host({"port": port}).is_empty(), "opened a host with a sea farm")
	await wait(0.3)
	_calm()
	Net.set_rule("free_ideas", true)
	Clock.now = Clock.DAY * 9.15
	spot = _flat(-5.5, -9.0)
	b.load_state([row(1, "reef_planter", _floor(0, 0), bed(["sea_grapes", "", "", "", "", ""], 1.0)), row(2, "fish_pen", _floor(5, 0)), row(3, "campfire", _beach()), row(4, "mussel_rope", _floor(0, 4), {"out": {"mussel": 6, "sea_pearl": 1}})])
	me().teleport(b.pieces[2].pos + Vector3(0.5, 1.2, -3.2))
	me().set_physics_process(false)
	FileAccess.open(sync.path_join("spot"), FileAccess.WRITE).store_var(spot)
	_signal("port", str(port))
	if not await _await_signal("guest-planted"):
		check(false, "the guest never planted")
		return
	var p: Base.Piece = b.pieces[1]
	check(p.data.plots[4].get("crop", "") == "noodle_kelp" and int(p.data.rich) == Garden.RICH_HARVESTS, "the guest planted and fed the bed on the host")
	if not await _await_signal("guest-fed"):
		check(false, "the guest never fed the fish")
		return
	var pen: Base.Piece = b.pieces[2]
	check(pen.data.fish.size() == 1 and int(pen.data.fed) == SeaAnimals.today() and pen.data.pair, "the guest's fish is in the pen, fed while two of us were there")
	if not await _await_signal("guest-done", 60.0):
		check(false, "the guest never finished")
		return
	check(pen.data.fish.size() == 1 and b.pieces[4].data.out.is_empty(), "the host ends with the same farm")
	_signal("host-done")
	await wait(0.5)


func _guest() -> void:
	if not await until(func() -> bool: return _seen("port"), 25.0):
		check(false, "no host port")
		return
	check(Net.join("127.0.0.1:" + FileAccess.get_file_as_string(sync.path_join("port"))).is_empty(), "joined the host")
	if not await until(func() -> bool: return b.pieces.size() >= 4 and is_instance_valid(me()), 16.0):
		check(false, "never saw the farm")
		return
	_calm()
	spot = FileAccess.open(sync.path_join("spot"), FileAccess.READ).get_var()
	var p: Base.Piece = b.pieces[1]
	Save.pack = {"seed_noodle_kelp": 2, "compost": 2, "weed": 3}
	me().hold_item("seed_noodle_kelp")
	for i in 6:
		await _by(p)
	await tap("reel")
	check(await until(func() -> bool: return p.data.plots[4].get("crop", "") == "noodle_kelp", 3.0) and Save.count("seed_noodle_kelp") == 1, "the guest plants kelp in the sea bed")
	me().hold_item("compost")
	await wait(0.3)
	for i in 4:
		await _by(p)
	await tap("reel")
	check(await until(func() -> bool: return int(p.data.rich) == Garden.RICH_HARVESTS, 3.0) and Save.count("compost") == 1, "and feeds it compost")
	# Asking again for a bed that is full gives the compost back.
	await wait(0.4)
	me().hands.garden.order(p, 4, "feed", "compost")
	await wait(0.6)
	check(Save.count("compost") == 1, "a second helping is refused and comes back")
	_signal("guest-planted")
	var pen: Base.Piece = b.pieces[2]
	Save.bag = [{"species": 1, "weight": 1.2, "value": 14}]
	var at := pen.pos + Vector3(0, 0.7, 2.9)
	for i in 6:
		await _hover(at, pen.pos + Vector3(0, 0.7, 1.5))
	await tap("interact")
	check(await until(func() -> bool: return pen.data.fish.size() == 1, 3.0) and Save.bag.is_empty(), "the guest lets a fish into the pen")
	await wait(0.4)
	for i in 6:
		await _hover(at, pen.pos + Vector3(0, 0.7, 1.5))
	check(me().hands.prompt.contains("here, they leave one more"), "it says two are better than one (%s)" % me().hands.prompt.replace("\n", " / "))
	b.farm.order(pen.id, "feed", {"weed": 1})
	check(await until(func() -> bool: return int(pen.data.fed) == SeaAnimals.today(), 3.0) and Save.count("weed") == 2, "and feeds it")
	_signal("guest-fed")
	# What the host must refuse. Nothing may be lost or come twice.
	await wait(0.4)
	b.farm.order(pen.id, "feed", {"weed": 1})
	await wait(0.6)
	check(Save.count("weed") == 2, "fed twice in a day: the weed comes back")
	b.farm.rpc_id(1, &"_order", 100000, pen.id, "feed", {"paid": {"stone": 1}})
	await wait(0.4)
	b.farm.rpc_id(1, &"_order", 100001, pen.id, "let_in", {"paid": {"fish:1": 1}, "fish": [1, 9999.0]})
	await wait(0.4)
	b.farm.rpc_id(1, &"_order", 100002, pen.id, "let_in", {"paid": {}, "fish": [0, 0.3]})
	await wait(0.4)
	check(pen.data.fish.size() == 1, "a giant sprat and a fish nobody paid with stay out")
	var rope: Base.Piece = b.pieces[4]
	await _hover(rope.pos + Vector3(0, 0.6, 12.0), rope.pos)
	await wait(0.5)
	b.farm.rpc_id(1, &"_order", 100003, rope.id, "collect", {"paid": {}})
	await wait(0.5)
	check(Save.count("mussel") == 0 and SeaAnimals.mussels(rope) == 6, "too far away: no mussels")
	for i in 6:
		await _hover(rope.pos + Vector3(0, 0.4, 1.8), rope.pos + Vector3(0, 1.0, 0))
	b.farm.rpc_id(1, &"_order", 100004, rope.id, "collect", {"paid": {}})
	b.farm.rpc_id(1, &"_order", 100004, rope.id, "collect", {"paid": {}})
	check(await until(func() -> bool: return Save.count("mussel") == 6, 3.0), "close by the guest gets six")
	check(Save.count("sea_pearl") == 1, "and the pearl")
	await wait(0.5)
	check(Save.count("mussel") == 6, "and the same order twice gives them once")
	await _guest_noodles()
	_signal("guest-done")
	await _await_signal("host-done", 10.0)


## Kelp over the host's fire, and tries to get noodles for nothing.
func _guest_noodles() -> void:
	var fire: Vector3 = b.pieces[3].pos
	Save.give({"noodle_kelp": 2})
	me().hold_item("noodle_kelp")
	for i in 8:
		await _hover(fire + Vector3(0, 0.1, 1.7), fire + Vector3(0, 0.6, 0))
	await wait(0.8)
	press("reel")
	await until(func() -> bool: return me().hands.prompt == "Ready", 6.0)
	await wait(0.3)
	press("reel", false)
	check(await until(func() -> bool: return Save.count("kelp_noodles") == 1, 3.0) and Save.count("noodle_kelp") == 1, "the guest makes noodles over the host's fire")
	var toasting := world.toasting
	toasting._serial += 1
	toasting._pending[toasting._serial] = {"noodle_kelp": 1}
	Save.take({"noodle_kelp": 1})
	toasting._ask.rpc_id(1, 3.0, false, {"noodle_kelp": 1}, toasting._serial)
	await wait(0.6)
	check(Save.count("noodle_kelp") == 1 and Save.count("kelp_noodles") == 1, "without holding it there it's refused, and the kelp comes back")
