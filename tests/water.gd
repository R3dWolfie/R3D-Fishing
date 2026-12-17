extends Bot
## tools/test.sh water runs the world and the two-player draw race.

const PORT := 24684
const PIER := Vector3(0.0, 1.3, -45.0)
const RACE := Vector3(0.0, 1.3, -49.0)
var b: Base
var role := ""
var _racing := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	await start()
	b = world.base
	Save.tools = ["rod", "can", "hammer"]
	match role:
		"host":
			await _host()
		"guest":
			await _guest()
		_:
			await _solo()
	finish()


func _solo() -> void:
	Net.play_solo()
	open_test_ideas()
	world.clock.set_process(false)
	world.lurker.set_physics_process(false)
	await wait(0.2)
	_weather()
	_machines()
	await _hands()
	await _pool_and_food()
	_survives()
	_idea_layout()


static func _row(id: int, kind: String, at: Vector3, data := {}) -> Array:
	return [id, kind, Pieces.cell_of(at + Vector3.UP * 0.05), 0, at, 0.0, data]


static func _wet_time() -> float:
	for i in range(840 * 20):
		if Weather.strength(i, 840.0) > 0.85:
			return float(i)
	return 0.0


func _weather() -> void:
	var wet := 0
	var two := 0
	var soft := true
	var first := true
	var more := 0
	var start_at := 0
	for d in 140:
		var showers := 0
		var last := 0.0
		for s in 840:
			var at := d * 840 + s
			var a := Weather.strength(at, 840.0)
			first = first and (at >= 286 or a == 0.0)
			more += int(Weather._strength(at, 840.0, 2.0) > 0.01)
			soft = soft and a == Weather.strength(at, 840.0) and absf(a - last) < 0.16 and a >= 0.0 and a <= 1.0
			if last == 0.0 and a > 0.0:
				showers += 1
				start_at = at
			if a == 0.0 and last > 0.0:
				soft = soft and at - start_at >= 59 and at - start_at <= 171
			last = a
		wet += int(showers > 0)
		two += int(showers == 2)
	check(soft and first, "same clock gives the same soft showers, 60 to 170 seconds, none before noon on day 1")
	check(wet >= 55 and wet <= 85 and two > 0 and more > wet * 105, "%d of 140 days have rain, %d have two showers" % [wet, two])
	me().teleport(PIER + Vector3(0, 0.1, 0))
	Save.give({"plank": 5, "rope": 1})
	var why := b.build("barrel", Vector3i.ZERO, 0, PIER + Vector3(0, 0, 1.4), 0.0)
	check(why.is_empty() and b.pieces.has(1) and Waterworks.fills(b.pieces[1]) == 0, "new barrel builds empty")
	b.set_physics_process(false)
	var outside := PIER + Vector3(0, 0, 1.4)
	var inside := PIER + Vector3(0, 0, -3.0)
	b.load_state([
		_row(1, "barrel", outside, {"water": 0}),
		_row(2, "barrel", inside, {"water": 0}),
		_row(3, "roof", inside + Vector3.UP * Pieces.LEVEL),
	])
	Clock.now = _wet_time()
	check(Weather.rain_at(outside + Vector3.UP) > 0.85 and Weather.rain_at(inside + Vector3.UP) == 0.0, "an open-sided roof keeps rain out")
	check(Weather.rain_at(Vector3(10, -1, -53)) == 0.0, "no rain under the sea")
	var cave := false
	for hall: Dictionary in world.caves.halls:
		if hall.land and world.caves.is_inside(hall.at):
			cave = Weather.rain_at(hall.at) == 0.0
			break
	check(cave, "a dry cave has rock overhead and no rain")
	b.water.step(45.0, Clock.now, true)
	check(Waterworks.fills(b.pieces[1]) > 8 and Waterworks.fills(b.pieces[2]) == 0, "strong rain fills the uncovered barrel only")
	b.water.step(120.0, Clock.now, true)
	check(Waterworks.fills(b.pieces[1]) == 20, "barrel holds twenty fills")
	b.pieces[1].data.water = 3
	b.water.step(90.0, 90.0, true)
	check(Waterworks.fills(b.pieces[1]) == 3, "a dry spell never fills a barrel")
	Net.set_rule("rain", 0.0)
	check(Weather.rain_at(outside + Vector3.UP) == 0.0, "the None world rule stops rain")
	Net.set_rule("rain", 1.0)


func _machines() -> void:
	var noon := Clock.DAY * 0.28
	var night := Clock.DAY * 0.85
	b.load_state([
		_row(1, "sun_still", PIER + Vector3(0, 0, -12), {"water": 0, "brine": 15.0}),
		_row(2, "kettle_still", PIER + Vector3(0, 0, 14), {"water": 0, "brine": 16.0}),
		_row(3, "water_filter", PIER, {"water": 0, "media": 16.0}),
		_row(4, "spark_jar", PIER + Vector3(0, 0, 2), {"sparks": 0.0}),
		_row(5, "roof", PIER + Vector3(0, Pieces.LEVEL, 15)),
	])
	var sun: Base.Piece = b.pieces[1]
	var kettle: Base.Piece = b.pieces[2]
	var filter: Base.Piece = b.pieces[3]
	b.power.step(35.0, night)
	check(Waterworks.fills(sun) == 0 and Waterworks.fills(kettle) == 0 and Waterworks.fills(filter) == 0, "at night the unlit, unfuelled and unpowered machines are idle")
	b.power.step(35.0, noon)
	check(Waterworks.fills(sun) >= 4 and sun.data.brine < 12.0, "sun still makes fresh water from brine by day")
	check(Waterworks.fills(kettle) == 0 and Waterworks.fills(filter) == 0, "daylight alone gives the other two machines nothing")
	var before := Waterworks.fills(sun)
	b.water.step(36.0, _wet_time(), true)
	check(Waterworks.fills(sun) > before and sun.data.catching, "sun still jar also catches rain")
	kettle.data.wood = 2
	b.power.step(20.0, night)
	check(Waterworks.fills(kettle) == 10 and kettle.data.salt == 1 and kettle.data.working, "fuel boils ten fills indoors at night and leaves sea salt")
	b.power.step(4.0, noon)
	check(Waterworks.fills(kettle) == 12, "kettle still works by day and stops when the jar is full")
	b.pieces[4].data.sparks = 100.0
	b.power.step(10.0, night)
	check(Waterworks.fills(filter) == 8 and filter.data.media < 8.0 and b.pieces[4].data.sparks < 61.0, "filter works at night with a filling, sea water and sparks")
	b.power.step(10.0, noon)
	check(Waterworks.fills(filter) == 16 and is_zero_approx(filter.data.media), "filter keeps working by day until its filling wears out")
	filter.data.water = 0
	var sparks: float = b.pieces[4].data.sparks
	b.power.step(4.0, noon)
	check(Waterworks.fills(filter) == 0 and b.pieces[4].data.sparks == sparks, "spent media uses no sparks")
	check(not Waterworks.sea_intake(world, Vector3(30, 8, 30)), "filter needs a sea intake")
	b.load_state([
		_row(1, "sun_still", PIER + Vector3(0, 0, -3), {"water": 6}),
		_row(2, "water_tank", PIER + Vector3(0, 0, -6), {"water": 78}),
		_row(3, "barrel", PIER + Vector3(0, 0, -9), {"water": 0}),
		_row(4, "water_tank", PIER + Vector3(0, 0, 8), {"water": 0}),
		_row(5, "sprinkler", PIER + Vector3(0, 0, -12)),
		_row(6, "planter", PIER + Vector3(0, 0, -14), {"crop": "potato", "grown": 0.1, "water": 0.0}),
	])
	b.water.step(2.0, noon, true)
	check(Waterworks.fills(b.pieces[2]) == 80 and Waterworks.fills(b.pieces[3]) == 4 and Waterworks.fills(b.pieces[4]) == 0, "nearby tank fills first, then the barrel, no transfers past 9 m")
	b._run(0.5, false)
	check(b.pieces[6].data.moisture == Garden.AUTO_WATER and Waterworks.fills(b.pieces[3]) == 3, "sprinkler takes a fill through its hose")
	b.load_state([
		_row(1, "sun_still", PIER + Vector3(0, 0, -3), {"water": 4}),
		_row(2, "garden_pump", PIER + Vector3(0, 0, 2.0)),
		_row(3, "spark_jar", PIER + Vector3(0, 0, 3.0), {"sparks": 100.0}),
		_row(4, "planter", PIER + Vector3(0, 0, 5), {"crop": "potato", "grown": 0.1, "water": 0.0}),
	])
	b.power.step(4.0, noon)
	check(b.pieces[4].data.moisture == Garden.AUTO_WATER and Waterworks.fills(b.pieces[1]) == 3, "powered garden pump draws from a still")


func _hands() -> void:
	b.set_physics_process(true)
	Clock.now = Clock.DAY * 0.85
	b.load_state([
		_row(1, "sun_still", PIER + Vector3(0, 0, -2), {"water": 5}),
		_row(2, "planter", PIER + Vector3(0, 0, 2), {"crop": "potato", "grown": 0.1, "water": 0.0}),
		_row(3, "kettle_still", PIER + Vector3(0, 0, -5), {"water": 0, "brine": 2.0, "salt": 2}),
		_row(4, "water_filter", PIER + Vector3(0, 0, -10), {"water": 0}),
	])
	me().hold("can")
	me().teleport(PIER + Vector3(1.1, 0.1, 0.0))
	await wait(0.25)
	face(PIER + Vector3(2.6, -1.3, 0.0))
	await tap("reel")
	await wait(0.35)
	check(me().can_water == 8 and me().can_salt, "left mouse scoops eight fills of salt water from the sea")
	face(b.pieces[2].pos + Vector3.UP * 0.35)
	await tap("reel")
	await wait(0.33)
	check(me().can_water == 8 and is_zero_approx(b.pieces[2].data.moisture) and me().hands.prompt.contains("fresh"), "salt water stays out of the planter and the hint explains why")
	b.water.ask(1, "draw")
	await wait(0.33)
	check(me().can_water == 8 and me().can_salt and Waterworks.fills(b.pieces[1]) == 5, "a direct draw cannot mix fresh and salt")
	face(b.pieces[1].pos + Vector3.UP * 0.35)
	await tap("reel")
	await wait(0.33)
	check(me().can_water == 0 and not me().can_salt and b.pieces[1].data.brine == 8.0, "left mouse pours only salt water into the still's basin")
	await tap("reel")
	await wait(0.33)
	check(me().can_water == 5 and not me().can_salt and Waterworks.fills(b.pieces[1]) == 0, "left mouse takes the fresh water in the jar")
	face(b.pieces[2].pos + Vector3.UP * 0.35)
	await tap("reel")
	await wait(0.4)
	check(me().can_water == 4 and b.pieces[2].data.moisture > 0.25, "watering a bed spends one fresh fill")
	face(PIER + Vector3(2.3, -1.0, 0.0))
	Save.drink = 40.0
	await tap("reel")
	await wait(0.35)
	check(me().can_water == 3 and Save.drink > 55.0, "left mouse drinks fresh water from the can")
	Save.drink = 40.0
	await tap("take_down")
	await wait(0.35)
	check(me().can_water == 0 and not me().can_salt and Save.drink < 41.0, "X pours the rest out")
	me().teleport(PIER + Vector3(0.2, 0.1, -3.4))
	me().hold("rod")
	await wait(0.33)
	face(b.pieces[3].pos + Vector3.UP * 0.68)
	await tap("interact")
	await wait(0.33)
	check(Save.count("sea_salt") == 2 and b.pieces[3].data.salt == 0, "E takes the kettle's salt")
	Save.give({"wood": 1})
	await tap("interact")
	await wait(0.33)
	check(Save.count("wood") == 0 and (b.pieces[3].data.get("wood", 0) > 0 or b.pieces[3].data.get("charge", 0.0) > 0.0), "E adds one wood to the kettle")
	Save.give(Waterworks.REFILL)
	me().teleport(PIER + Vector3(0.2, 0.1, -8.1))
	await wait(0.33)
	face(b.pieces[4].pos + Vector3.UP * 0.85)
	await tap("interact")
	await wait(0.33)
	check(b.pieces[4].data.get("media", 0.0) == Waterworks.CARTRIDGE and Save.count("charcoal") == 0, "E installs a full filter filling using the right materials")
	b.set_physics_process(false)


func _pool_and_food() -> void:
	var pool := Pieces.center(Vector3i(2, -2, -23))
	b.load_state([_row(1, "pod", pool), _row(2, "hatch", pool)])
	b.set_physics_process(true)
	me().teleport(pool + Vector3(-1.05, 0.08, 0))
	me().hold("can")
	me().can_water = 0
	me().can_salt = false
	await wait(0.55)
	face(pool - Vector3.UP * 0.7)
	await tap("reel")
	await wait(0.35)
	check(me().can_salt and me().can_water == Player.CAN_HOLDS, "can scoops salt water through an open moon pool")
	var fire := PIER + Vector3(0, 0, -2)
	var kiln := PIER + Vector3(0, 0, 2)
	b.load_state([_row(1, "campfire", fire), _row(2, "kiln", kiln)])
	me().teleport(PIER + Vector3(0, 0.1, 0.25))
	Save.pack = {"wood": 2, "sea_salt": 1}
	Save.add_fish(0, 0.23)
	var charcoal := -1
	var fish := -1
	for i in Items.RECIPES.size():
		match Items.RECIPES[i].gives:
			"charcoal": charcoal = i
			"salted_fish": fish = i
	var fired := b.queue_up(2, charcoal, 1)
	var cooked := b.queue_up(1, fish, 1)
	b._run(14.0, true)
	check(fired.is_empty() and b.pieces[2].data.get("out", {}).get("charcoal", 0) == 3, "kiln burns wood into charcoal")
	check(cooked.is_empty() and b.pieces[1].data.get("out", {}).get("salted_fish", 0) == 1 and Save.bag.is_empty(), "campfire salts a fish with sea salt")
	b.set_physics_process(false)


func _survives() -> void:
	var old := [_row(1, "barrel", PIER, {"water": 16, "drip": 0.8})]
	_write_old(old)
	world.load_world()
	check(Waterworks.fills(b.pieces[1]) == 16, "an old save keeps all sixteen fills from its full barrel")
	b.load_state(old + [
		_row(2, "sun_still", PIER, {"water": 2, "brine": 5.6, "fresh_work": 0.37}),
		_row(3, "kettle_still", PIER, {"water": 1, "salt": 3, "wood": 2, "charge": 4.5}),
		_row(4, "water_filter", PIER, {"water": 8, "media": 15.25}),
		_row(5, "water_tank", PIER, {"water": 61}),
	])
	Clock.now = _wet_time()
	var rain := Weather.rain_at(PIER + Vector3.UP)
	var state := b.save_state().duplicate(true)
	world.save_world()
	Clock.now = 11.0
	b.reset()
	world.load_world()
	var same := b.save_state() == state
	var again := Weather.rain_at(PIER + Vector3.UP)
	check(same and rain > 0.0 and is_equal_approx(again, rain),
		"save and load keep levels, filling, fuel, unfinished work and the same shower (pieces %s, rain %.3f/%.3f)" % [same, rain, again])


func _write_old(pieces: Array) -> void:
	var file := FileAccess.open(World.world_path(Save.world_slot), FileAccess.WRITE)
	file.store_var({"version": World.SAVE_VERSION, "now": 110.0, "fish_ids": FishDB.ids(), "pieces": pieces, "gone": {}, "goal": world.goal.save_state()})


func _idea_layout() -> void:
	var cards := {}
	var clear := true
	for id: String in Ideas.LIST:
		var idea: Dictionary = Ideas.LIST[id]
		var square := Vector3i(idea.card.x, idea.card.y, Ideas.BRANCHES.find(idea.branch))
		clear = clear and not cards.has(square)
		cards[square] = id
	for id: String in ["kettle_water", "filter_water"]:
		var idea: Dictionary = Ideas.LIST[id]
		if idea.has("needs"):
			var need: Dictionary = Ideas.LIST[idea.needs]
			clear = clear and need.branch == idea.branch and need.card.x + 1 == idea.card.x
	check(clear, "water ideas fit their cards and the filter line crosses only the gap between columns")


func _host() -> void:
	check(Net.host({"port": PORT}) == "", "host opens a water test")
	world.clock.set_process(false)
	world.lurker.set_physics_process(false)
	Clock.now = _wet_time()
	b._add.rpc(11, "kettle_still", Vector3i.ZERO, 0, RACE, 0.0, {"water": 6}, false)
	me().teleport(RACE + Vector3(0.5, 0.1, 1.5))
	me().hold("can")
	check(await until(func() -> bool: return _racing, 30.0), "both players face the same still")
	b.water.ask(11, "draw")
	check(await until(func() -> bool:
		return world.players.values().any(func(p: Player) -> bool: return not p.local and _racing and p.can_water + me().can_water == 6), 8.0),
		"host gives exactly six fills total during two competing draws")
	check(Waterworks.fills(b.pieces[11]) == 0, "the jar is empty after the race")
	_race_result.rpc(me().can_water)
	check(await until(func() -> bool: return world.players.size() == 1, 16.0), "guest received the result")


func _guest() -> void:
	await wait(2.0)
	check(Net.join("127.0.0.1:%d" % PORT) == "", "guest connects")
	check(await until(func() -> bool: return Net.active and me() != null and b.pieces.has(11), 20.0), "guest sees the still and its six fills")
	if me() == null or not b.pieces.has(11):
		return
	me().teleport(RACE + Vector3(-0.5, 0.1, 1.5))
	me().hold("can")
	await wait(0.6)
	_racing = true
	_race.rpc_id(1)
	b.water.ask(11, "draw")
	check(await until(func() -> bool: return not _racing and Waterworks.fills(b.pieces[11]) == 0, 12.0), "guest sees the empty jar")
	Net.leave()


@rpc("any_peer", "reliable")
func _race() -> void:
	if multiplayer.is_server():
		_racing = true


@rpc("authority", "reliable")
func _race_result(host_fills: int) -> void:
	check(me().can_water + host_fills == 6 and not me().can_salt, "both can levels agree with the host")
	_racing = false
