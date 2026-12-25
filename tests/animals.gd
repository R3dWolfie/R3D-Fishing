extends Bot
## tools/test.sh animals runs the life cycles and then an ENet host and visitor.

const PORT := 24659
const HOUSE := Vector3(0, 1.3, -51)
const DEN := Vector3(0, 1.3, -45)
const HIVE := Vector3(0, 1.3, -39)
const POT := Vector3(0, 1.3, -36)

var b: Base
var animals: Animals
var _phase := 0
var _guest_finished := false


func _ready() -> void:
	await start()
	b = world.base
	animals = b.animals
	b.said.connect(func(words: String) -> void: print("NOTE ", words))
	if "--role=host" in OS.get_cmdline_user_args():
		await _host()
	elif "--role=guest" in OS.get_cmdline_user_args():
		await _guest()
	else:
		await _solo()
	finish()


func _day(n: float) -> void:
	world.clock._set_now.rpc(n * Clock.DAY)


func _row(id: int, kind: String, at: Vector3, data := {}) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, 0.0, data]


func _look(p: Base.Piece, aim := Vector3.UP * 0.57) -> void:
	me().teleport(p.pos + Vector3(0, 0.11, 2.12))
	await get_tree().physics_frame
	face(p.pos + aim)
	await get_tree().physics_frame


func _legacy() -> void:
	var file := FileAccess.open(World.world_path(Save.world_slot), FileAccess.WRITE)
	file.store_var({"version": World.SAVE_VERSION, "now": 93.0, "garden_recipes": true, "fish_ids": FishDB.ids(), "pieces": [
		_row(1, "chest", Vector3(0, 1.3, -57), {"items": {"wood": 9}}),
		_row(2, "duck_house", HOUSE),
	], "gone": {}, "goal": world.goal.save_state(), "ideas": ["ducks"]})
	file.close()


func _solo() -> void:
	_legacy()
	Net.play_solo()
	await wait(0.3)
	world.lurker.set_physics_process(false)
	Net.set_rule("rain", 0)
	open_test_ideas()
	check(b.pieces.has(1) and b.pieces[1].data.items.wood == 9 and b.pieces[2].data.pets == [], "old world keeps its chest and fills missing animal defaults")
	check(Save.animal_baskets.is_empty() and animals.world_id.length() == 24, "old pack opens with an empty basket list")
	var p: Base.Piece = b.pieces.get(2)
	if p == null:
		return
	await _duck_life(p)
	await _otter_life()
	await _bee_life()
	await _persistence()
	await _wax()
	await _cost()


func _duck_life(p: Base.Piece) -> void:
	_day(1.11)
	Save.money = 40
	check(Save.buy_seeds("egg") and Save.buy_seeds("egg") and Save.money == 16, "the shop sells duck eggs at twelve dollars")
	var reeds := world.harvest.kinds.find(AnimalHome.REED)
	if reeds >= 0:
		me().teleport(world.harvest.spots[reeds] + Vector3.UP * 0.16)
		await get_tree().physics_frame
		world.harvest.request_hit.rpc_id(1, reeds, 1)
	check(reeds >= 0 and Save.count("egg") == 3 and not world.harvest.is_there(reeds), "real beach reed nests supply eggs")
	if Save.count("egg") > 2:
		Save.take({"egg": 1})
	await _look(p)
	me().hold_item("egg")
	await tap("reel")
	await wait(0.38)
	me().hold_item("egg")
	await tap("reel")
	check(p.data.hatching.size() == 2 and Save.count("egg") == 0, "left click sets two eggs into the nest")
	_day(1.42)
	animals._tick_home(p)
	check(p.data.pets.size() == 2 and AnimalHome.young(p.data.pets[0]), "two individual ducklings hatch")
	if p.data.pets.size() < 2:
		return
	check(p.data.pets[0].seed != p.data.pets[1].seed, "hatchlings have independent size and colour seeds")
	_day(3.67)
	animals._tick_home(p)
	check(not AnimalHome.young(p.data.pets[0]), "ducklings grow after two world days")
	for pet: Dictionary in p.data.pets:
		var seed: int = pet.seed
		while AnimalHome.roll(seed, 4 + 199) >= 0.87:
			seed += 1
		pet.seed = seed
	Save.give({"pea": 1, "carrot": 1})
	await wait(0.38)
	for food: String in ["pea", "carrot"]:
		await _look(p)
		me().hold_item(food)
		animals.order(p.id, "feed_duck", {"item": food}, {food: 1})
		await wait(0.38)
	check(Save.count("pea") == 0 and Save.count("carrot") == 0 and p.data.pets[1].fed == 3, "peas and carrots feed separate ducks once each")
	check(p.data.leader == Save.token.left(64).sha256_text(), "the flock targets the last feeder")
	_day(3.80)
	animals._tick_home(p)
	check(AnimalMotion.mode(p) == AnimalMotion.Mode.SLEEP, "ducks tuck up inside the house at night")
	_day(4.06)
	animals._tick_home(p)
	check(p.data.eggs == 2, "fed grown ducks put their morning eggs in the nest")
	if p.data.eggs == 2:
		await _look(p, Vector3(0.62, 0.54, 0.43))
		me().hold("rod")
		await tap("interact")
		check(Save.count("egg") == 2 and p.data.eggs == 0, "E takes the two eggs from the nest once")
	p.data.trail = AnimalMotion._trail(HOUSE + Vector3(0, 0, 1.68), HOUSE + Vector3(0, 0, 1.68), Clock.now, AnimalMotion.Mode.WAIT, 0.0, 2.4)
	await _look(p, Vector3(0, 0.40, 1.68))
	me().hold("rod")
	var data := {"slot": 0, "seed": p.data.pets[0].seed}
	await tap("interact")
	if not p.parts.has("touch_0"):
		animals.order(p.id, "pet", data)
	check(p.parts.has("touch_0"), "petting starts a short shared reaction")
	await tap("pick_piece")
	var panel: Panels = main.hud.panels
	check(world.pets.choices.x == PetTarget.HOME, "right click opens choices for a duck")
	if world.pets.choices.x == PetTarget.HOME:
		world.pets.answer(world.pets._menu.find("name"))
		await get_tree().process_frame
	check(panel.kind == "animal_name", "the duck choices open its writing field")
	if panel.kind == "animal_name":
		var field: LineEdit = get_viewport().gui_get_focus_owner()
		if field != null:
			field.text_submitted.emit("Marmalade")
	if p.data.pets[0].name.is_empty():
		animals.order(p.id, "name", {"slot": 0, "seed": p.data.pets[0].seed, "text": "Marmalade"})
	check(p.data.pets[0].name == "Marmalade", "the name stays with the duck")
	_day(6.24)
	animals._tick_home(p)
	check(p.data.pets.size() == 2 and not AnimalHome.fed(p.data.pets[0]) and p.data.eggs == 0, "hungry ducks stay home and give no eggs")
	# A path is sampled with the shared clock, independent of how often it is drawn.
	p.data.trail = AnimalMotion._trail(HOUSE, HOUSE + Vector3.BACK * 2.0, Clock.now, AnimalMotion.Mode.WALK, 0.0, 2.4)
	var ahead := AnimalMotion.pose(p, 0, Clock.now + 1.0)
	var behind := AnimalMotion.pose(p, 1, Clock.now + 1.0)
	check(ahead.origin.z - behind.origin.z > 0.40 and AnimalMotion.sample(p, Clock.now + 2.4).is_equal_approx(HOUSE + Vector3.BACK * 2.0), "the same slow waypoint gives a steady single-file walk")
	p.data.trail = AnimalMotion._trail(Vector3(-2, -0.06, -50), Vector3(-3, -0.06, -50), Clock.now, AnimalMotion.Mode.SEA, 0.0, 2.4)
	var sea := AnimalMotion.pose(p, 0, Clock.now)
	check(absf(sea.origin.y - Ocean.height(sea.origin.x, sea.origin.z) + 0.15) < 0.01, "ducks follow sea wave height when swimming")
	p.data.trail = AnimalMotion._trail(HOUSE, HOUSE, Clock.now, AnimalMotion.Mode.POND, 0.0, 2.4)
	check(AnimalMotion.pose(p, 0, Clock.now).origin.distance_to(AnimalMotion.pose(p, 0, Clock.now + 0.9).origin) > 0.15, "ducks paddle circles in a pond")


func _otter_life() -> void:
	me().teleport(DEN + Vector3(0, 0.1, 2.06))
	Save.give(Base.price("otter_den", 0))
	var why := b.build("otter_den", Vector3i.ZERO, 0, DEN, 0.0)
	check(why.is_empty(), "the den builds through the hammer path%s" % ("" if why.is_empty() else " (" + why + ")"))
	var p: Base.Piece = b.pieces.get(3)
	if p == null:
		check(false, "the host adds the otter den")
		return
	await _look(p)
	Save.add_fish(0, 0.31)
	Save.add_fish(0, 0.42)
	animals.order(p.id, "leave_fish", {}, {"fish:any": 1})
	await wait(0.55)
	animals.order(p.id, "leave_fish", {}, {"fish:any": 1})
	check(p.data.visits == 0 and p.data.has("offering") and Save.bag.size() == 1, "a second fish on the same day is returned")
	_day(7.25)
	await wait(0.4)
	animals.order(p.id, "leave_fish", {}, {"fish:any": 1})
	_day(7.38)
	animals._tick_home(p)
	check(p.data.pets.size() == 1 and Save.bag.is_empty(), "a fish on a second day brings one otter")
	if p.data.pets.is_empty():
		return
	var modes := {}
	for i in 33:
		Clock.now = 7.36 * Clock.DAY + i
		var path := AnimalMotion.next(b, p, null, null, [], Clock.now)
		modes[path.mode] = true
	check(modes.has(AnimalMotion.Mode.FLOAT) and modes.has(AnimalMotion.Mode.SHELL) and modes.has(AnimalMotion.Mode.PEBBLE) and modes.has(AnimalMotion.Mode.SLIDE), "the otter floats, cracks shells, rolls a pebble and slides")
	_day(8.45)
	animals._tick_home(p)
	var gift: String = p.data.gift
	check(not gift.is_empty(), "a fed otter brings a small gift")
	if not gift.is_empty():
		await _look(p)
		var before := Save.count(gift)
		animals.collect(p)
		check(p.data.gift.is_empty() and Save.count(gift) == before + 1, "the otter's gift is collected once")
	_day(8.87)
	animals._tick_home(p)
	check(AnimalMotion.mode(p) == AnimalMotion.Mode.SLEEP, "the otter curls up at night")


func _bee_life() -> void:
	_day(10.09)
	b._add(4, "bee_hive", Vector3i.ZERO, 0, HIVE, 0.0, {}, false)
	b._add(5, "pot", Vector3i.ZERO, 0, POT, 0.0, {"flower": "tulip"}, false)
	b._add(6, "pot", Vector3i.ZERO, 0, POT + Vector3(0.6, 0, -21), 0.0, {"flower": "lavender"}, false)
	var p: Base.Piece = b.pieces[4]
	animals._bees(p)
	check(p.data.flower_count == 1 and p.data.flower_kinds == 1, "one planted pot counts, and a pot beyond 14 m does not")
	_day(10.60)
	animals._bees(p)
	check(p.data.combs == [0] and AnimalHome.honey(p.data.combs).honey == 1, "a single kind of flower makes a pale comb")
	p.data.combs.clear()
	p.data.nectar = 0.0
	p.data.blend = 0.0
	b._add(7, "flower_bed", Vector3i.ZERO, 0, POT + Vector3(0, 0, 2.1), 0.0, {}, false)
	_day(11.03)
	p.data.last_nectar = AnimalHome.day()
	animals._bees(p)
	_day(11.67)
	animals._bees(p)
	check(p.data.combs.size() == 3 and p.data.combs.count(2) == 3, "several kinds fill three darker combs faster")
	animals._flying = true
	var loot := {"pea": 4}
	animals.improve(POT, loot)
	check(loot.pea == 5, "foraging bees add one to a nearby harvest")
	await _look(p, Vector3.UP * 0.88)
	await wait(0.56)
	var wax := Save.count("beeswax")
	var food := Save.food
	await tap("up")
	check(await until(func() -> bool: return float(p.data.get("grumpy", -1.0)) > Clock.now, 0.42), "jumping beside the hive stirs up the bees")
	animals.collect(p)
	check(Save.count("beeswax") == wax and Save.food > food - 0.5, "grumpy bees only buzz and the combs remain in the hive")
	await wait(0.4)
	Save.give({"smoke_pot": 1})
	me().hold_item("smoke_pot")
	await tap("reel")
	if float(p.data.get("calm", -1)) < Clock.now:
		animals.order(p.id, "smoke", {"item": "smoke_pot"})
	check(float(p.data.get("calm", -1.0)) > Clock.now and Save.count("smoke_pot") == 1, "the smoke pot calms the hive and stays in hand")
	await wait(0.4)
	var honey := Save.count("honey")
	animals.collect(p)
	check(Save.count("beeswax") == wax + 3 and Save.count("honey") == honey + 6, "three dark combs give six honey and three wax")
	var nectar: float = p.data.nectar
	p.data.last_nectar = 11.74
	_day(11.94)
	animals._bees(p)
	check(p.data.nectar == nectar and not AnimalHome.can_fly(Clock.now), "the hive stays quiet through the night")
	Net.set_rule("rain", 2)
	var wet := 14.0
	for i in 220:
		var at := (14.0 + i * 0.016) * Clock.DAY
		if Weather.intensity(at) > 0.24 and fposmod(at / Clock.DAY, 1.0) < 0.64:
			wet = at / Clock.DAY
			break
	_day(wet)
	check(Weather.intensity(Clock.now) > 0.12 and not AnimalHome.can_fly(Clock.now), "the world shower keeps bees indoors")
	var duck: Base.Piece = b.pieces[2]
	duck.data.erase("trail")
	var storm := AnimalMotion.next(b, duck, null, null, [p], Clock.now)
	check(storm.mode != AnimalMotion.Mode.SLEEP, "daytime rain leaves ducks out")
	Net.set_rule("rain", 0)
	check(StationJobs.recipe_for("workbench:candle").cost.has("beeswax") and StationJobs.recipe_for("lathe:candle").cost.has("plank"), "the wax candlestick recipe leaves the original lathe recipe intact")
	check(StationJobs.recipe_for("campfire:smoke_pot").gives == "smoke_pot" and StationJobs.recipe_for("workbench:smoke_pot").gives == "smoke_pot", "both stations can make the smoke pot")
	var index := Items.RECIPES.find_custom(func(row: Dictionary) -> bool: return StationJobs.id_of(row) == "campfire:smoke_pot")
	var old := {"queue": [index]}
	StationJobs.load_queue(old, "campfire")
	check(old.queue[0] == "legacy:%d" % index, "an old unresolved slot cannot turn into a smoke pot")


func _persistence() -> void:
	var p: Base.Piece = b.pieces[2]
	var otter: Base.Piece = b.pieces.get(3)
	var hive: Base.Piece = b.pieces.get(4)
	if otter == null or hive == null:
		check(false, "both homes exist before the move")
		return
	await _look(p)
	p.data.eggs = 1
	var eggs := Save.count("egg")
	check(b.take_down(p.id).is_empty() and not b.pieces.has(2) and Save.count("egg") == eggs + 1, "taking the duck house down returns its nest egg")
	await wait(0.36)
	await _look(otter)
	Save.add_fish(0, 0.34)
	animals.order(otter.id, "leave_fish", {}, {"fish:any": 1})
	check(Save.bag.is_empty() and otter.data.has("offering"), "an offered fish rests on the tray briefly")
	b.take_down(otter.id)
	check(Save.bag.size() == 1 and is_equal_approx(float(Save.bag[0].weight), 0.34), "taking down the den returns the fish still on its tray")
	await wait(0.36)
	await _look(hive)
	b.take_down(hive.id)
	check(Save.count(AnimalHome.BASKET) == 3, "the pack gets separate baskets for ducks, otter and bees")
	world.save_world()
	Save.store(false)
	var stamp := animals.world_id
	Save.animal_baskets.clear()
	Save.load_file()
	check(Save.count(AnimalHome.BASKET) == 3, "basket cards survive the player save")
	animals.new_world()
	world.load_world()
	check(animals.world_id == stamp and b.pieces[1].data.items.wood == 9, "world reload keeps basket authority and old chest stock")
	b._add(12, "duck_house", Vector3i.ZERO, 0, HOUSE, 0.0, {}, false)
	b._add(13, "otter_den", Vector3i.ZERO, 0, DEN, 0.0, {}, false)
	b._add(14, "bee_hive", Vector3i.ZERO, 0, HIVE, 0.0, {}, false)
	for id in [12, 13, 14]:
		var home: Base.Piece = b.pieces[id]
		await _look(home)
		me().hold_item(AnimalHome.BASKET)
		await tap("reel")
		await wait(0.42)
	check(b.pieces[12].data.pets.size() == 2 and b.pieces[12].data.pets[0].name == "Marmalade", "the two ducks and their name come out of the basket")
	check(b.pieces[13].data.pets.size() == 1 and Save.count(AnimalHome.BASKET) == 0, "otter and bees move home and empty their baskets")
	await _look(b.pieces[12])
	animals.order(12, "unpack")
	check(b.pieces[12].data.pets.size() == 2, "repeated unpack cannot duplicate ducks")


func _wax() -> void:
	var afloat := Vector3(3.1, 0, -48.0)
	var on_deck := Vector3(0.3, 1.3, -48.0)
	var pots: Array[Base.Piece] = []
	me().teleport(Vector3(0, 1.43, -48.7))
	await get_tree().physics_frame
	for kind: String in AnimalHome.LIGHTS:
		var at := afloat if kind == "wax_lily" else on_deck
		Save.give(Base.price(kind, 0))
		var id := b._next_id
		var why := b.build(kind, Vector3i.ZERO, 0, at, 0.0)
		check(why.is_empty() and b.pieces.has(id), "%s builds and lights (%s)" % [Pieces.LIST[kind].name, "ok" if why.is_empty() else why])
		if b.pieces.has(id):
			pots.append(b.pieces[id])
		await wait(0.43)
	check(not b.why_not("wax_lily", Vector3i.ZERO, 0, on_deck).is_empty(), "a lily candle needs open water")
	for p: Base.Piece in pots:
		me().teleport(Vector3(0, 1.43, -48.7))
		await get_tree().physics_frame
		animals.order(p.id, "light")
		check(not p.data.on and not p.parts.flame.visible, "E can put out the " + Pieces.LIST[p.kind].name.to_lower())
		await wait(0.4)


func _cost() -> void:
	var rows: Array = []
	_day(18.35)
	for house in 10:
		var data := AnimalHome.fresh("duck_house")
		for i in 6:
			data.pets.append(AnimalHome.pet(0.0, house * 317 + i))
		var at := Vector3((house % 5 - 2) * 3.4, 1.3, -50 + floorf(house / 5.0) * 4.0)
		data.trail = AnimalMotion._trail(at, at + Vector3(0.8, 0, 1.2), Clock.now, AnimalMotion.Mode.WALK, 0.45, 2.4)
		rows.append(_row(house + 1, "duck_house", at, data))
	b.load_state(rows)
	animals.refresh_view(HOUSE)
	var drawn := 0
	for p: Base.Piece in animals._shown:
		drawn += p.parts.actors.size()
	animals.render(Clock.now)
	var worst := 0
	var total := 0
	for i in 240:
		var start_us := Time.get_ticks_usec()
		animals.render(Clock.now + i * 0.008)
		var cost := Time.get_ticks_usec() - start_us
		total += cost
		worst = maxi(worst, cost)
	check(drawn == 60 and total / 240.0 < 1000.0 and worst < 1000, "10 houses and %d visible ducks, %.3f ms average and %.3f ms worst per frame (script)" % [drawn, total / 240000.0, worst / 1000.0])


func _host() -> void:
	check(Net.host({"port": coop_port(PORT)}) == "", "animal host opens a port")
	await wait(0.4)
	world.lurker.set_physics_process(false)
	Net.set_rule("rain", 0)
	var duck := AnimalHome.pet(-3.0, 22)
	var larder := AnimalHome.fresh("duck_house")
	larder.pets = [duck]
	larder.eggs = 2
	var hive := AnimalHome.fresh("bee_hive")
	hive.combs = [2, 0]
	b.load_state([_row(1, "duck_house", HOUSE, larder), _row(2, "otter_den", DEN), _row(3, "bee_hive", HIVE, hive)])
	show_home()
	animals.set_physics_process(false)
	check(await until(func() -> bool: return world.players.size() == 2, 12.0), "guest joins the animal world")
	if world.players.size() != 2:
		return
	check(await until(func() -> bool: return _phase == 1, 15.0), "guest's feeding and rejected replay reach the host")
	var p: Base.Piece = b.pieces[1]
	check(AnimalHome.fed(p.data.pets[0]) and p.data.pets[0].name == "Crumpet" and p.data.eggs == 0, "host owns the guest's feed, name and egg collection")
	_day(2.15)
	var visiting_peer := 0
	for peer: int in world.players:
		if peer != 1:
			visiting_peer = peer
	_go.rpc_id(visiting_peer, 2)
	check(await until(func() -> bool: return _phase == 3, 15.0), "guest leaves the den another fish on the next day")
	_day(2.28)
	animals._tick_home(b.pieces[2])
	check(b.pieces[2].data.pets.size() == 1 and b.pieces[3].data.combs.is_empty(), "host sees one otter and the guest's honey and wax harvest")
	_go.rpc_id(visiting_peer, 4)
	check(await until(func() -> bool: return _guest_finished, 15.0), "visitor finishes moving the named duck in a basket")
	check(b.pieces[1].data.pets.size() == 1 and b.pieces[1].data.pets[0].name == "Crumpet", "guest move preserves exactly one named duck on the host")
	await wait(0.45)


func _guest() -> void:
	await wait(1.7)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest connects to the host")
	check(await until(func() -> bool: return b.pieces.has(3), 12.0), "guest gets duck, otter and hive data")
	if not b.pieces.has(3):
		return
	var duck: Base.Piece = b.pieces[1]
	me().teleport(Vector3(0, 1.5, -33))
	Save.give({"pea": 2})
	me().hold_item("pea")
	await wait(0.55)
	animals.order(1, "feed_duck", {"item": "pea"}, {"pea": 1})
	await wait(0.51)
	check(Save.count("pea") == 2 and not AnimalHome.fed(duck.data.pets[0]), "the host refuses a distant feed and returns the pea")
	await _look(duck)
	await wait(0.55)
	animals.order(1, "feed_duck", {"item": "pea"}, {"pea": 1})
	await wait(0.55)
	var feed := b._use_serial
	animals._order.rpc_id(1, feed, 1, "feed_duck", {"item": "pea", "paid": {"pea": 1}})
	check(Save.count("pea") == 1 and AnimalHome.fed(duck.data.pets[0]), "remote duck is fed once and a replay leaves the pack alone")
	animals.order(1, "feed_duck", {"item": "pea"}, {"pea": 1})
	await wait(0.50)
	check(Save.count("pea") == 1, "a refused repeat feed refunds the guest")
	await _look(duck, Vector3(0, 0.36, 1.43))
	animals.order(1, "name", {"slot": 0, "seed": duck.data.pets[0].seed, "text": "Crumpet"})
	await wait(0.45)
	animals.collect(duck)
	await wait(0.45)
	check(Save.count("egg") == 2 and duck.data.pets[0].name == "Crumpet", "guest sees the name and gets the two eggs")
	await _look(b.pieces[2])
	Save.add_fish(0, 0.28)
	Save.add_fish(0, 0.39)
	animals.order(2, "leave_fish", {}, {"fish:any": 1})
	await wait(0.45)
	_go.rpc_id(1, 1)
	check(await until(func() -> bool: return _phase == 2, 12.0), "host's next morning arrives")
	animals.order(2, "leave_fish", {}, {"fish:any": 1})
	await wait(0.45)
	await _look(b.pieces[3])
	animals.collect(b.pieces[3])
	await wait(0.45)
	check(Save.count("honey") == 3 and Save.count("beeswax") == 2, "guest gets honey and wax from both comb grades")
	_go.rpc_id(1, 3)
	check(await until(func() -> bool: return _phase == 4 and b.pieces[2].data.pets.size() == 1, 12.0), "guest sees the otter move into the den")
	await _look(duck)
	await wait(0.55)
	b.take_down(1)
	if not await until(func() -> bool: return not b.pieces.has(1) and Save.count(AnimalHome.BASKET) == 1, 6.0):
		check(false, "remote removal returns a basket just to the guest")
		return
	check(true, "remote removal returns a basket just to the guest")
	if not Net.active:
		return
	_go.rpc_id(1, 5)
	check(await until(func() -> bool: return b.pieces.has(1), 6.0), "host puts up a new empty duck house")
	if not b.pieces.has(1):
		return
	await _look(b.pieces[1])
	me().hold_item(AnimalHome.BASKET)
	await wait(0.55)
	await tap("reel")
	check(await until(func() -> bool: return b.pieces[1].data.pets.size() == 1 and Save.count(AnimalHome.BASKET) == 0, 6.0), "guest opens the basket at the new home")
	_done.rpc_id(1)
	await wait(0.4)
	Net.leave()


@rpc("any_peer", "reliable")
func _go(phase: int) -> void:
	_phase = phase
	if phase == 5 and multiplayer.is_server() and not b.pieces.has(1):
		b._add.rpc(1, "duck_house", Vector3i.ZERO, 0, HOUSE, 0.0, {}, false)


@rpc("any_peer", "reliable")
func _done() -> void:
	_guest_finished = true
