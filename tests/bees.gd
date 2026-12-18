extends Bot
## tools/test.sh bees: the bee suit, the bee house, bees over the garden, honey kinds and
## where they are used, saving, then a host and a guest and the host's refusals.

const PORT := 24981
const SEWING := Vector3(6.0, Scenery.DECK, -45.0)
const FIRE := Vector3(-6.0, Scenery.DECK, -45.0)
const SKEP := Vector3(0.0, Scenery.DECK, -39.0)
const HOUSE := Vector3(0.0, Scenery.DECK, -51.0)
const BED := Vector3(3.2, Scenery.DECK, -51.0)

var b: Base
var animals: Animals
var _phase := 0


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	await start()
	b = world.base
	animals = b.animals
	b.said.connect(func(words: String) -> void: print("NOTE ", words))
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


static func row(id: int, kind: String, at: Vector3, data := {}) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, 0.0, data]


func _day(n: float) -> void:
	world.clock._set_now.rpc(n * Clock.DAY)


func _step(seconds: float) -> void:
	Clock.now += seconds
	b._run(seconds, true)


func _look(p: Base.Piece, aim := Vector3.UP * 0.57, back := 2.12) -> void:
	me().teleport(p.pos + Vector3(0, 0.11, back))
	await get_tree().physics_frame
	face(p.pos + aim)
	await get_tree().physics_frame


func _calm() -> void:
	world.lurker.set_physics_process(false)
	Net.set_rule("rain", 0)
	Save.food = 40
	Save.drink = 60
	Controls.set_menu_open(false)


func _solo() -> void:
	Net.play_solo()
	await wait(0.3)
	_calm()
	open_test_ideas()
	Save.tools = ["rod", "axe", "can", "hoe", "hammer"]
	Save.pack = {}
	Save.trophies.erase(BeeWear.TROPHY)
	Save.tally.erase("bee_suit")
	b.load_state([row(1, "sewing", SEWING), row(2, "campfire", FIRE), row(3, "bee_hive", SKEP)])
	await _suit()
	await _calm_bees()
	await _house()
	await _garden()
	await _kinds()
	await _uses()
	await _saved()


func _suit() -> void:
	check(Wardrobe.CLOTHES.has(BeeWear.SUIT) and Wardrobe.CLOTHES.has(BeeWear.HAT) and Wardrobe.CLOTHES.bee_mittens.slot == "hands", "the suit, veiled hat, mittens and boots are in the wardrobe")
	check(not Save.can_wear(BeeWear.SUIT), "the suit has to be sewn before it can be worn")
	check(Ideas.for_recipe(BeeWear.FOLDED) == "bees", "the bee suit comes with the Bees idea")
	var recipe := Items.RECIPES.find_custom(func(r: Dictionary) -> bool: return r.gives == BeeWear.FOLDED)
	check(recipe > Items.RECIPES.find(Smores.RECIPES.back()) and Items.RECIPES[recipe].at == "sewing" and Items.RECIPES[recipe].cost.has("beeswax"), "the suit is sewn at the sewing table from beeswax, after every older recipe")
	var table: Base.Piece = b.pieces[1]
	Save.give({"beeswax": 2, "fibre": 8, "rope": 1})
	me().teleport(table.pos + Vector3(0, 0.05, 1.5))
	await wait(0.2)
	check(b.queue_up(table.id, recipe, 1).is_empty(), "the sewing table takes the job")
	await wait(0.2)
	for i in 8:
		_step(10.0)
	var out: Dictionary = table.data.get("out", {})
	check(out.get(BeeWear.FOLDED, 0) == 1, "a folded bee suit comes off the sewing table")
	b.ask(table.id, "collect", {"items": out.duplicate()})
	await until(func() -> bool: return Save.count(BeeWear.FOLDED) == 1, 2.0)
	me().hold_item(BeeWear.FOLDED)
	face(me().eye() + Vector3(0, -0.3, -5))
	await wait(0.2)
	check(me().hands.keys.contains("Put it on"), "holding it says it can be put on")
	await tap("reel")
	await wait(0.2)
	check(Save.trophies.has(BeeWear.TROPHY) and Save.count(BeeWear.FOLDED) == 0, "putting it on keeps it in the wardrobe")
	check(BeeWear.dressed(Save.look_of_me) and BeeWear.veiled(Save.look_of_me) and Save.look_of_me.wear.feet[0] == "bee_boots", "you are wearing the suit, hat, mittens and boots")
	check(Save.can_wear("bee_hat") and Save.can_wear("bee_mittens"), "every piece can be worn again from the wardrobe")
	for id: String in ["otter", "cat", "rabbit", "sheep", "human", "dragon"]:
		for body: String in ["slim", "ball"]:
			var look := Wardrobe.of_animal(id)
			look.body = body
			look.wear = Save.look_of_me.wear.duplicate(true)
			var c := Critter.new()
			c.look = look
			add_child(c)
			var kits := c._sew()
			var ok: bool = kits.torso.verts.size() > 2000 and kits.face.verts.size() > 2000 and kits.arm0.verts.size() > 100 and kits.leg1.verts.size() > 100
			check(ok, "the suit fits a %s %s" % [body, id])
			c.queue_free()


func _calm_bees() -> void:
	_day(10.09)
	var p: Base.Piece = b.pieces[3]
	b._add(4, "pot", Vector3i.ZERO, 0, SKEP + Vector3(1.6, 0, 0), 0.0, {"flower": "tulip"}, false)
	animals._bees(p)
	p.data.combs = [0, 1]
	b._tell(p)
	await _look(p, Vector3.UP * 0.88)
	await wait(0.56)
	await tap("up")
	await wait(0.4)
	check(float(p.data.get("grumpy", -1.0)) < Clock.now, "jumping beside the hive in the suit leaves the bees calm")
	var honey := Save.count("honey")
	animals.collect(p)
	await wait(0.2)
	check(p.data.combs.is_empty() and Save.count("honey") == honey + 2 and float(p.data.get("calm", -1.0)) < Clock.now, "in the suit the combs come out without smoke")
	await _look(p, Vector3.UP * 0.88)
	check(me().hands.prompt.begins_with("Bee hive"), "an empty skep still says Bee hive")
	var next := Save.look_of_me.duplicate(true)
	next.wear.erase("top")
	next.wear.erase("hat")
	Save.set_look(next)
	p.data.combs = [0]
	await wait(0.3)
	await tap("up")
	check(await until(func() -> bool: return float(p.data.get("grumpy", -1.0)) > Clock.now, 0.6), "without the suit the bees still get stirred")
	_step(Animals.SWARM_TIME + 1.0)
	p.data["grumpy"] = 0.0
	animals.collect(p)
	await wait(0.2)
	Save.set_look(next.merged({"wear": Save.look_of_me.wear.merged({"top": [BeeWear.SUIT, 23], "hat": [BeeWear.HAT, 23]})}, true))


func _house() -> void:
	check(Ideas.for_piece(BeeHouse.KIND) == "bees" and Pieces.LIST.has(BeeHouse.KIND), "the bee house comes with the Bees idea")
	for extra in BeeHouse.MAX_BOXES + 1:
		var mesh := BeeHouse.mesh(extra, extra)
		check(mesh.get_aabb().size.y > BeeHouse.height(extra) - 0.05, "a bee house with %d added boxes stands taller" % extra)
	Save.give({"plank": 30, "fibre": 4, "copper": 1})
	me().teleport(HOUSE + Vector3(0, 0.1, 2.4))
	await wait(0.2)
	check(animals.build(BeeHouse.KIND, HOUSE, 0.0).is_empty(), "the bee house is built with the hammer")
	check(await until(func() -> bool: return b.pieces.values().any(func(q: Base.Piece) -> bool: return q.kind == BeeHouse.KIND), 2.0), "the bee house stands")
	var p: Base.Piece
	for q: Base.Piece in b.pieces.values():
		if q.kind == BeeHouse.KIND:
			p = q
	if p == null:
		return
	check(BeeHouse.room(p) == 5 and BeeHouse.room(b.pieces[3]) == 3, "a bee house holds five combs, a skep still three")
	me().hold_item("hammer")
	await _look(p, Vector3.UP * 0.6, 2.0)
	await wait(0.2)
	check(me().hands.keys.contains("Add a box"), "the hammer on a bee house offers another box")
	var planks := Save.count("plank")
	await tap("reel")
	await wait(0.3)
	check(BeeHouse.boxes(p) == 1 and Save.count("plank") == planks - 4 and BeeHouse.room(p) == 7, "four planks add a box with room for two more combs")
	check(p.parts.house.mesh == BeeHouse.mesh(1, 0) and int(p.parts.walls) == 2, "the box shows and can be bumped into")
	for i in 3:
		animals.order(p.id, "add_box", {}, BeeHouse.BOX_COST)
		await wait(0.4)
	check(BeeHouse.boxes(p) == BeeHouse.MAX_BOXES and Save.count("plank") == planks - 4 * BeeHouse.MAX_BOXES, "three boxes at most, and the refused fourth gives the planks back")
	me().hold_item("can")
	await _look(p, Vector3.UP * 0.6, 2.0)
	await tap("pick_piece")
	await wait(0.3)
	check(BeeHouse.paint(p) == 1 and p.parts.house.mesh == BeeHouse.mesh(3, 1), "right click paints the house the next colour")
	_day(12.05)
	b._add(45, "flower_bed", Vector3i.ZERO, 0, HOUSE + Vector3(-3.0, 0, 0), 0.0, {}, false)
	animals._bees(p)
	_day(13.2)
	animals._bees(p)
	check(p.data.combs.size() > 5 and p.data.combs.size() <= BeeHouse.room(p), "the taller house fills past five combs (%d)" % p.data.combs.size())
	await wait(0.1)
	var tokens: Array = p.parts.tokens
	check(tokens[p.data.combs.size() - 1].visible and not tokens[-1].visible or p.data.combs.size() == BeeHouse.room(p), "every full comb shows in its box")
	var group: MultiMeshInstance3D = p.parts.swarm
	# The headless renderer keeps no instance data to read back, so this checks the counts.
	check(group.multimesh.instance_count == AnimalView.BEE_COUNT + BeeHouse.QUEUE and AnimalView.walkers_of(p) == BeeHouse.QUEUE and AnimalView.walkers_of(b.pieces[3]) == 0, "a few bees queue at the little door, none at the skep")


func _garden() -> void:
	_day(13.3)
	b._add(46, "planter", Vector3i.ZERO, 0, BED, 0.0, {}, false)
	var bed: Base.Piece = b.pieces[46]
	for plot: Dictionary in bed.data.plots:
		plot["crop"] = "carrot"
		plot["grown"] = 0.6
	var p := _house_piece()
	animals._bees(p)
	var paths: PackedVector3Array = p.data.flowers
	var over_bed := false
	for at: Vector3 in paths:
		if at.distance_to(Garden.at(bed, 0)) < 0.6:
			over_bed = true
	check(over_bed, "a bee flies over the carrots near a working hive")
	animals._flying = true
	me().hold_item("can")
	me().teleport(Garden.at(bed, 0) + Vector3(0, 0.3, 1.5))
	await get_tree().physics_frame
	face(Garden.at(bed, 0))
	await wait(0.2)
	check(me().hands.prompt.contains("Bees visit"), "looking at the bed says the bees visit it")


func _house_piece() -> Base.Piece:
	for q: Base.Piece in b.pieces.values():
		if q.kind == BeeHouse.KIND:
			return q
	return null


func _kinds() -> void:
	var p: Base.Piece = b.pieces[3]
	b._remove(4)
	b._remove(45)
	b._remove(46)
	var house := _house_piece()
	b._remove(house.id)
	for flower: String in Honey.FROM:
		for id in range(20, 26):
			if b.pieces.has(id):
				b._remove(id)
		for i in 3:
			b._add(20 + i, "pot", Vector3i.ZERO, 0, SKEP + Vector3(1.5 + i * 0.7, 0, 1.0), 0.0, {"flower": flower}, false)
		if flower == "glowcap":
			for i in 3:
				b._remove(20 + i)
			b._add(23, "planter", Vector3i.ZERO, 0, SKEP + Vector3(2.5, 0, 1.0), 0.0, {}, false)
			for i in 4:
				b.pieces[23].data.plots[i]["crop"] = "glowcap"
				b.pieces[23].data.plots[i]["grown"] = 1.0
		b._add(25, "pot", Vector3i.ZERO, 0, SKEP + Vector3(-1.5, 0, 1.0), 0.0, {"flower": "daisy"}, false)
		_day(14.05 + Honey.FROM.keys().find(flower))
		animals._bees(p)
		p.data.combs.clear()
		p.data.get("tastes", []).clear()
		p.data.nectar = 0.0
		_day(14.6 + Honey.FROM.keys().find(flower))
		animals._bees(p)
		var goods := AnimalHome.produce(p)
		check(goods.has(Honey.FROM[flower]) and not goods.has("honey"), "a hive mostly among %s gives %s" % [flower, Honey.name_of(Honey.FROM[flower]).to_lower()])
		check(Items.mesh_of(Honey.FROM[flower]).get_aabb().size.y > 0.4, "%s has its own jar" % Honey.name_of(Honey.FROM[flower]).to_lower())
	for id in range(20, 26):
		if b.pieces.has(id):
			b._remove(id)
	b._add(20, "pot", Vector3i.ZERO, 0, SKEP + Vector3(1.5, 0, 1.0), 0.0, {"flower": "lavender"}, false)
	b._add(21, "pot", Vector3i.ZERO, 0, SKEP + Vector3(2.2, 0, 1.0), 0.0, {"flower": "sunflower"}, false)
	_day(20.05)
	animals._bees(p)
	p.data.combs.clear()
	p.data.get("tastes", []).clear()
	_day(20.6)
	animals._bees(p)
	check(AnimalHome.produce(p).has("honey") and Items.name_of("honey") == "Wildflower honey", "a mixed patch gives wildflower honey")
	var worth: Array = Honey.kinds().map(func(id: String) -> int: return Items.LIST[id].get("worth", 0))
	check(worth.min() == Items.LIST.honey.worth and Items.LIST.glowcap_honey.worth > Items.LIST.honey.worth, "flower honey is worth a little more")
	var old := Base.Piece.new()
	old.kind = "bee_hive"
	old.data = {"combs": [1, 0], "nectar": 0.2, "blend": 0.1, "last_nectar": 1.0}
	check(AnimalHome.produce(old) == {"honey": 2, "beeswax": 2}, "an old skep's combs are ordinary honey as before")


func _uses() -> void:
	Save.pack = {}
	Save.give({"lavender_honey": 1, "sunflower_honey": 1, "bluebell_honey": 1, "spire_honey": 1, "glowcap_honey": 1, "cocoa_beans": 4, "egg": 2, "coconut": 2})
	check(Save.has_all({"honey": 5}) and not Save.has_all({"honey": 6}), "any honey counts as honey for a recipe")
	var fire: Base.Piece = b.pieces[2]
	me().teleport(fire.pos + Vector3(0, 0.05, 1.5))
	await wait(0.2)
	for gives: String in ["chocolate", "marshmallow", "honey_biscuit"]:
		var recipe := Items.RECIPES.find_custom(func(r: Dictionary) -> bool: return r.at == "campfire" and r.gives == gives)
		check(recipe >= 0 and b.queue_up(fire.id, recipe, 1).is_empty(), "%s on the campfire takes flower honey" % Items.name_of(gives).to_lower())
	await wait(0.3)
	check(Save.count("lavender_honey") == 0 and Save.count("sunflower_honey") == 0 and Save.count("bluebell_honey") == 0, "the campfire used three different honeys")
	for i in 4:
		_step(10.0)
	var out: Dictionary = fire.data.get("out", {})
	check(out.get("chocolate", 0) == 2 and out.get("marshmallow", 0) == 3 and out.get("honey_biscuit", 0) == 3, "chocolate, marshmallows and biscuits come out the same")
	b.ask(fire.id, "collect", {"items": out.duplicate()})
	await wait(0.3)
	check(Cookbook.pick("pan", [{"id": "carrot"}, {"id": "glowcap_honey"}]) == "honey_carrots" and Cookbook.pick("pot", [{"id": "egg"}, {"id": "spire_honey"}, {"id": "coconut"}]) == "honey_custard", "flower honey cooks honey carrots and honey custard")
	for id: String in Honey.ITEMS:
		check(Cookbook.fresh(id) and Items.LIST.has(Cookbook.chopped(id)) and Hotbar.fits(id), "%s goes in the kitchen and on the hotbar" % Items.name_of(id).to_lower())
	check(Honey.likes(["honey", "pumpkin"], "lavender_honey") and not Honey.likes(["pumpkin"], "lavender_honey"), "a neighbour who likes honey likes every honey")
	check(Power.paid_for({"honey": 2, "egg": 1}, {"lavender_honey": 1, "egg": 1}, {"honey": 1}) and not Power.paid_for({"honey": 1}, {"lavender_honey": 2}, {}), "the host counts a flower honey as honey, and no more")
	check(Honey.settle({"honey": 2}, func(id: String) -> int: return 1 if id == "spire_honey" else 0, {"honey": 3}) == {"spire_honey": 1, "honey": 1}, "a cost takes the pack's honey first, then the chest's")


func _saved() -> void:
	var p: Base.Piece = b.pieces[3]
	p.data.combs = [1, 0]
	p.data["tastes"] = ["lavender_honey", "honey"]
	Save.give({"plank": 10, "fibre": 4, "copper": 1})
	b._add(30, BeeHouse.KIND, Vector3i.ZERO, 0, HOUSE, 0.0, {}, false)
	var house: Base.Piece = b.pieces[30]
	house.data.boxes = 2
	house.data.paint = 6
	house.data.combs = [0, 0, 2]
	house.data.tastes = ["glowcap_honey", "glowcap_honey", "honey"]
	world.save_world()
	Save.store()
	var look := Save.look_of_me.duplicate(true)
	Net.leave()
	await wait(0.3)
	Save.load_file()
	check(Save.look_of_me == look and Save.trophies.has(BeeWear.TROPHY), "the suit stays on and in the wardrobe after saving")
	Net.play_solo()
	await wait(0.4)
	_calm()
	var again: Base.Piece = b.pieces.get(30)
	check(again != null and BeeHouse.boxes(again) == 2 and BeeHouse.paint(again) == 6 and again.data.tastes[0] == "glowcap_honey", "the bee house keeps its boxes, paint and honey after loading")
	check(b.pieces.get(3) != null and b.pieces[3].data.tastes == ["lavender_honey", "honey"], "the skep keeps its combs' honey")


# ------------------------------------------------------------------ co-op

func _host() -> void:
	check(Net.host({"port": coop_port(PORT)}) == "", "bee host opens a port")
	await wait(0.4)
	_calm()
	var hive := AnimalHome.fresh("bee_hive")
	hive.combs = [0, 0]
	hive["tastes"] = ["sunflower_honey", "honey"]
	var house := AnimalHome.fresh(BeeHouse.KIND)
	house.combs = [1]
	b.load_state([row(1, "bee_hive", SKEP, hive), row(2, BeeHouse.KIND, HOUSE, house)])
	animals.set_physics_process(false)
	check(await until(func() -> bool: return world.players.size() == 2, 12.0), "guest joins the bee world")
	if world.players.size() != 2:
		return
	check(await until(func() -> bool: return _phase == 1, 25.0), "the guest's requests reach the host")
	check(BeeHouse.boxes(b.pieces[2]) == 1, "the host added exactly one box for the guest")
	check(b.pieces[1].data.combs.is_empty(), "the guest took the skep's combs in the suit")
	await wait(1.0)


func _guest() -> void:
	await wait(1.7)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest connects to the host")
	check(await until(func() -> bool: return b.pieces.has(2), 12.0), "guest gets the hive and the bee house")
	if not b.pieces.has(2):
		return
	_calm()
	var house: Base.Piece = b.pieces[2]
	Save.pack = {}
	Save.give({"plank": 4})
	me().teleport(Vector3(0, 1.5, -30))
	await wait(0.5)
	animals.order(2, "add_box", {}, BeeHouse.BOX_COST)
	await wait(0.6)
	check(Save.count("plank") == 4 and BeeHouse.boxes(house) == 0, "the host refuses a box from far away and returns the planks")
	await _look(house, Vector3.UP * 0.6)
	await wait(0.5)
	var ticket := b._use_serial
	animals.order(2, "add_box", {}, BeeHouse.BOX_COST)
	await wait(0.6)
	animals._order.rpc_id(1, ticket + 1, 2, "add_box", {"paid": BeeHouse.BOX_COST})
	await wait(0.4)
	check(Save.count("plank") == 0 and await until(func() -> bool: return BeeHouse.boxes(house) == 1, 2.0), "a box goes on once, and the replay is ignored")
	animals.order(2, "add_box", {}, {})
	await wait(0.6)
	check(BeeHouse.boxes(house) == 1, "no planks, no box")
	animals.order(2, "add_box", {}, {"stone": 4})
	await wait(0.5)
	check(BeeHouse.boxes(house) == 1 and Save.count("stone") == 0, "stones are not planks")
	# Without the suit the skep is still fine to take from by walking up slowly.
	var skep: Base.Piece = b.pieces[1]
	Save.trophies.append(BeeWear.TROPHY)
	var next := Save.look_of_me.duplicate(true)
	next.wear["top"] = [BeeWear.SUIT, 23]
	Save.set_look(next)
	await wait(0.5)
	check(await until(func() -> bool: return BeeWear.dressed(Net.character_of(Net.roster.get(multiplayer.get_unique_id(), {}))), 3.0), "the host sees the guest in the suit")
	await _look(skep, Vector3.UP * 0.88)
	await wait(0.5)
	animals.collect(skep)
	check(await until(func() -> bool: return Save.count("sunflower_honey") == 1 and Save.count("honey") == 1, 3.0), "the guest gets sunflower honey and wildflower honey from the skep")
	animals.collect(skep)
	await wait(0.5)
	check(Save.count("sunflower_honey") == 1 and Save.count("beeswax") == 2, "taking again gives nothing more")
	_go.rpc_id(1, 1)
	await wait(0.6)


@rpc("any_peer", "reliable")
func _go(phase: int) -> void:
	_phase = phase
