extends Bot
## Solo controls and repeatable host/guest claims in the real world.

const PORT := 24691
const PIER := Vector3(1.04, 1.34, -47)
const POT_EDGE := Vector3(3.8, 0, -47)
const NET_A := Vector3(5, 0, -52)
const NET_B := Vector3(12, 0, -52)

var role := "solo"
var sync := ""
var sea: SeaFinds
var port := PORT


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	port = coop_port(PORT)
	await start()
	sea = world.finds
	Save.tools = ["rod", "bucket", "hammer"]
	Hotbar.first_fill()
	if role == "host":
		await _host()
	elif role == "guest":
		await _guest()
	else:
		await _solo()
	finish()


func _rules() -> void:
	Net.set_rule("hunger", 0.0)
	Net.set_rule("scary", false)
	Net.set_rule("free_ideas", true)
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)


func _solo() -> void:
	Net.play_solo()
	_rules()
	await wait(0.22)
	sea.sites.prepare()
	_spots()
	_stacks()
	await _craft_gear()
	await _bottles()
	await _four()
	await _weather()
	await _pots()
	await _nets()
	await _save()
	_cost()
	Net.leave()


func _spots() -> void:
	var errors := PackedStringArray()
	for i in FindSites.COUNT + 1:
		var at := sea.sites.points[i]
		if not sea.sites.clear(i) or _watch_spot(at) == Vector3.INF:
			errors.append("%d %v" % [i, at])
	check(errors.is_empty(), "%d chart positions have clear ground and a reachable viewpoint (%s)" % [FindSites.COUNT + 1, ", ".join(errors)])
	check(FindSites.COUNT >= 60, "at least 60 fixed ordinary chart positions")
	var at := sea.sites.points[1]
	var cell := Pieces.cell_of(at)
	world.base.load_state([[765, "floor", cell, 0, Vector3.ZERO, 0.0, {}]])
	check(sea.locate(1) >= 0 and sea.locate(1) != 1, "a floor over the cross sends the chart to a clear position")
	world.base.reset()


func _watch_spot(at: Vector3) -> Vector3:
	var aim := at + Vector3.UP * 0.23
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.76, at - Vector3.UP * 0.95, World.SOLID)
	if not at.is_finite() or world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return Vector3.INF
	for i in 8:
		var offset := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * 1.48
		var beside := at + offset
		var ground := world.ground_at(beside + Vector3.UP * 1.0)
		if absf(ground - at.y) > 1.2:
			continue
		beside.y = ground + 0.055
		var eye := beside + Vector3.UP * Player.EYE
		if world.is_rock(eye) or eye.distance_to(aim) > SeaFinds.ARMS or not world.isles.open_view(eye, aim):
			continue
		if not world.is_rock(beside + Vector3.UP * 0.24):
			return beside
	return Vector3.INF


func _stacks() -> void:
	var a := FindData.chart(3)
	var b := FindData.chart(4)
	var items := {a: 11, b: 9}
	check(Save.slots_used(items) == 1 and Base.store_put({}, items, 1) == items and Base.store_take(items.duplicate(), {b: 3}) == {b: 3}, "different charts stack in one slot and keep their identities in chests")
	check(Ideas.LIST.crab_pots.card == Vector2i(0, 1) and Ideas.needs("drift_nets") == "crab_pots" and Ideas.for_piece("trap") == "traps", "Sea ideas use their two cards and leave fish traps alone")


func _craft_gear() -> void:
	var at := PIER + Vector3.BACK * 3.0
	var box := PIER - Vector3.BACK * 3.0
	world.base.load_state([
		[94, "workbench", Pieces.cell_of(at), 0, at, 0.0, {}],
		[95, "chest", Pieces.cell_of(box), 0, box, 0.0, {"items": {"wood": 2, "rope": 3}}],
	])
	me().teleport(PIER)
	await wait(0.18)
	for recipe: Dictionary in FindData.RECIPES:
		Save.give(recipe.cost if recipe.gives == "crab_pot" else {"fibre": 8})
		var index := Items.RECIPES.find(recipe)
		var why := world.base.craft(index) if index >= 0 else "Recipe is missing"
		await wait(0.2)
		check(why.is_empty() and Save.count(recipe.gives) == 1 and not Save.has_all(recipe.cost),
			"workbench makes %s using the existing crafting path" % Items.name_of(recipe.gives))
	check(world.base.pieces[95].data.items.is_empty(), "workbench draws the net's wood and rope from a nearby chest")
	world.base._request_craft.rpc_id(1, {"crab_pot": 2}, {}, {})
	await wait(0.18)
	check(Save.count("crab_pot") == 1, "the older craft request cannot conjure a pot without materials")
	world.base.reset()
	Save.pack.clear()


func _bottles() -> void:
	var at := sea.sites.points[0]
	var item := FindData.chart(0)
	var id := sea.spawn_bottle(at, true, item)
	me().teleport(_watch_spot(at))
	await wait(0.22)
	face(sea.position(sea.records[id]))
	Save.pack = {"stone": Save.slots() * Items.STACK}
	await tap("interact")
	await wait(0.22)
	check(sea.records.has(id) and Save.count(item) == 0, "a full pack leaves the bottle in the sand")
	Save.pack.clear()
	await tap("interact")
	await wait(0.22)
	check(not sea.records.has(id) and Save.count(item) == 1, "E picks up the chart through the bottle")
	if Save.count(item) == 0:
		return
	var chest := await _excavate(item, 0)
	if chest < 0:
		return
	var before := Save.money
	face(sea.position(sea.records[chest]))
	var carried := Save.pack.duplicate()
	Save.pack = {item: 1, "stone": (Save.slots() - 1) * Items.STACK}
	await tap("interact")
	await wait(0.24)
	check(sea.records.has(chest) and Save.count(item) == 1 and Save.money == before, "a full pack keeps the chest shut and the chart unspent")
	Save.pack = carried
	await tap("interact")
	await wait(0.24)
	check(not sea.records.has(chest) and Save.money > before and Save.count(item) == 0, "E opens the raised chest and spends its chart once")
	sea.use("take", chest)
	await wait(0.23)
	check(Save.count(item) == 0 and Save.money > before and Save.finds_payment.is_empty(), "a repeated chest request leaves the settled pack alone")


func _excavate(item: String, chart: int) -> int:
	var at := sea.sites.points[sea.locate(chart)]
	var stand := _watch_spot(at)
	if not stand.is_finite():
		check(false, "chart %d has a standing position" % chart)
		return -1
	me().teleport(stand)
	me().hold_item(item)
	await wait(0.18)
	face(at + Vector3.UP * 0.23)
	press("reel")
	await wait(0.25)
	check(me().hands.finds.paper._open and me().hands.finds.paper.draw.index == sea.locate(chart), "left mouse raises a drawn chart with the real destination")
	press("reel", false)
	me().hold("bucket")
	await wait(0.16)
	face(at + Vector3.UP * 0.22)
	press("reel")
	await wait(1.55)
	press("reel", false)
	var id := _find("chest", at)
	check(id > 0, "three bucket strokes raise one chest at chart %d" % chart)
	return id


func _four() -> void:
	var first := FindData.FOUR + "0"
	Save.give({first: 1})
	me().hold_item(first)
	press("reel")
	await wait(0.2)
	check(me().hands.finds.paper.draw.fragment == 0 and me().hands.finds._chart_kind() == -1, "one fragment shows no dig site")
	press("reel", false)
	for i in range(1, 4):
		Save.give({FindData.FOUR + str(i): 1})
	var id := await _excavate(first, FindSites.BIG)
	if id < 0:
		return
	face(sea.position(sea.records[id]))
	var before := Save.money
	await tap("interact")
	await wait(0.24)
	check(sea.four_done and Save.money - before == 220 and Save.finds_pages.has("11") and Save.can_wear("pilot_kerchief"), "four scraps lead to Iona's chest, clothes and the last page")
	for i in 4:
		check(Save.count(FindData.FOUR + str(i)) == 0, "joined chart uses scrap %d once" % (i + 1))


func _weather() -> void:
	me().teleport(PIER)
	var owner := sea._owner(1)
	sea.tide[owner] = Clock.now - 1.0
	var before := sea._loose
	sea._spawn_for(me())
	check(sea._loose == before + 1 and float(sea.tide[owner]) > Clock.now + Clock.DAY * 0.7, "one bottle drifts in on the shared daily schedule")
	Clock.now = Clock.DAY * 0.38
	sea.rain_seen = Clock.now
	before = sea._loose
	sea._wash()
	check(sea._loose > before, "rain and wind wash up a small shore find")
	check(FindData.GLASS.size() == 6 and Pieces.LIST.sea_glass_lamp.cost.size() == 8 and Pieces.LIST.sea_glass_chime.cost.size() == 8, "the glass lamp and chime use all six colours")
	await wait(0.1)


func _pots() -> void:
	Save.give({"crab_pot": 1, "weed": 1})
	me().teleport(PIER)
	await wait(0.18)
	me().hold_item("crab_pot")
	face(POT_EDGE + Vector3.UP * 0.04)
	await tap("reel")
	await wait(0.22)
	var id := _find("pot", POT_EDGE)
	check(id > 0 and Save.count("weed") == 0 and Save.count("crab_pot") == 0, "baited and lowered the pot from the pier")
	if id > 0:
		Clock.now = sea.records[id].ready + 1.0
		sea._steep(id, sea.records[id])
		check(sea.records[id].catch != "", "the pot soaks and produces a catch on world time")
		await _pull(id, "pier")
	var shallow := Vector3(41, 0, 44)
	var deep := Vector3(153.7, 0, -2.3)
	var weed := Vector3(32.1, 0, 182)
	for at: Vector3 in [shallow, deep, weed]:
		var floor := sea.gear.seabed(at)
		check(floor.is_finite() and floor.y < -3.0, "pot has a floor %.1f m down on %s" % [-floor.y, sea.gear.floor_kind(floor)])
	var rock := sea.gear.floor_kind(Vector3(0, -23, -110))
	check(rock == "rock" and sea.gear.floor_kind(Vector3(30, -5, 155)) == "weed" and sea.gear.floor_kind(Vector3(205, -15, 30)) == "reef", "floor probes distinguish rock, weed and reef")
	var test := sea.gear.pot(Vector3.ZERO, Vector3.DOWN * 5, "weed", 0)
	var weedy := FindGear.pot_catch(test, 0.5)
	test.bait = "fish"
	var fish_baited := FindGear.pot_catch(test, 0.78)
	check(weedy in ["crab", "shrimp", "mussel"] and fish_baited in ["crab", "shrimp", "mussel"] and FindGear.pot_catch(test, 0.013) == "octopus", "pot tables include seafood and an octopus encounter")
	await _swimming_pot()
	await _boat_pot()


func _swimming_pot() -> void:
	var at := Vector3(23, 0, -54)
	me().teleport(at + Vector3(-2.1, -1.6, 0))
	Save.give({"crab_pot": 1, "weed": 1})
	me().hold_item("crab_pot")
	await wait(0.2)
	face(at + Vector3.UP * 0.04)
	await tap("reel")
	await wait(0.24)
	var id := _find("pot", at)
	check(id > 0 and me().swimming, "a swimmer can bait and lower a pot")
	if id > 0:
		Clock.now = sea.records[id].ready + 1.0
		sea._steep(id, sea.records[id])
		await _pull(id, "water")


func _boat_pot() -> void:
	world.shipyard.load_state([{"id": 418, "at": Vector3(13, 0, -57), "yaw": 0.0, "kind": Ship.ACORN}])
	var ship: Ship = world.shipyard.ships.get(418)
	check(ship != null, "Acorn is on the water")
	if ship == null:
		return
	me().teleport(ship.global_position + Vector3(-2, -0.7, 0))
	await wait(0.22)
	world.shipyard.order(418, "board")
	await wait(0.24)
	check(ship.rider(1) >= 0, "boarded the Acorn with its real crew action")
	if ship.rider(1) < 0:
		return
	var end := ship.global_position * Vector3(1, 0, 1) + Vector3(3.4, 0, 1.0)
	Save.give({"crab_pot": 1, "weed": 1})
	me().hold_item("crab_pot")
	face(end + Vector3.UP * 0.04)
	await tap("reel")
	await wait(0.23)
	var id := _find("pot", end)
	check(id > 0, "lowered a pot over the Acorn's side")
	if id > 0:
		Clock.now = sea.records[id].ready + 1.0
		sea._steep(id, sea.records[id])
		await _pull(id, "boat deck")
	me().teleport(PIER)


func _pull(id: int, place: String) -> void:
	var r: Dictionary = sea.records[id]
	press("reel")
	var began := sea.time
	while sea.time - began < 9.0 and float(r.pull) < 1.0:
		face(sea.position(r))
		await get_tree().physics_frame
	press("reel", false)
	check(float(r.pull) == 1.0, "held left mouse to haul from the %s" % place)
	if r.pull >= 1.0:
		await wait(0.17)
		var before := Save.count("crab_pot")
		face(sea.position(r))
		await tap("interact")
		await wait(0.24)
		check(not sea.records.has(id) and Save.count("crab_pot") == before + 1, "E retrieves the pot and its catch from the %s" % place)


func _nets() -> void:
	Save.give({"drift_net": 1})
	me().hold_item("drift_net")
	me().teleport(NET_A + Vector3(0, -1.5, 2.2))
	await wait(0.19)
	face(NET_A + Vector3.UP * 0.04)
	await tap("reel")
	await wait(0.39)
	check(me().hands.finds.anchor.is_finite(), "first click ties a real buoy")
	me().teleport(NET_B + Vector3(0, -1.5, 2.2))
	await wait(0.21)
	face(NET_B + Vector3.UP * 0.04)
	await tap("reel")
	await wait(0.26)
	var id := _find("net", NET_A)
	check(id > 0 and Save.count("drift_net") == 0, "second click stretches a net between the two buoys")
	if id < 0:
		return
	var net: Dictionary = sea.records[id]
	var now := Clock.now
	var real := _swimmer(0, 0.2, Vector3(net.at).lerp(net.end, 0.45), -1.4)
	var large := _swimmer(2, 3.0, Vector3(net.at).lerp(net.end, 0.65), -1.4)
	await wait(0.43)
	check(net.fish.size() == 1 and not world.shoal.fish.has(real) and world.shoal.fish.has(large), "a real sprat crossing the mesh is caught, a Grumpfish swims through (%d in mesh, sprat %s, big %s at %v to %v)" % [net.fish.size(), world.shoal.fish.get(real).pos if world.shoal.fish.has(real) else "gone", world.shoal.fish.has(large), net.at, net.end])
	if net.fish.size() == 0:
		return
	Save.bag = []
	while Save.fish_room() > 0:
		Save._bag_fish(0, 0.3)
	face(sea.target(net, me()))
	await tap("interact")
	await wait(0.21)
	check(net.fish.size() == 1, "a full tackle box leaves the fish in the net")
	Save.bag.clear()
	await tap("interact")
	await wait(0.23)
	check(net.fish.is_empty() and Save.bag.size() == 1, "E takes one fish out of the mesh")
	var middle := Vector3(net.at).lerp(net.end, 0.45)
	for i in FindGear.CAPACITY:
		Clock.now = maxf(Clock.now + 0.1, float(net.get("catch_after", 0.0)) + 0.1)
		_swimmer(0, 0.23, middle + Vector3.RIGHT * (0.07 * i), -1.4)
		await wait(0.39)
	Clock.now += 8.0
	var ninth := _swimmer(0, 0.23, middle, -1.4)
	await wait(0.42)
	check(net.fish.size() == 8 and world.shoal.fish.has(ninth), "eight fish fill the mesh and the ninth swims on")
	Save.bag.clear()
	await tap("take_down")
	await wait(0.24)
	check(not sea.records.has(id) and Save.count("drift_net") == 1 and Save.bag.size() == 8, "X hauls the net and all eight fish")
	Clock.now = maxf(Clock.now, now)


func _swimmer(kind: int, weight: float, mid: Vector3, y: float) -> int:
	var shoal := world.shoal
	shoal._add_fish(kind, -1)
	var last := shoal._next_id - 1
	var f: Shoal.Fish = shoal.fish[last]
	f.weight = weight
	f.pos = Vector3(mid.x, y, mid.z + 0.46)
	f.vel = Vector3.FORWARD * 2.3
	f.goal = f.pos + Vector3.FORWARD * 2.0
	f.goal_left = 2.0
	return last


func _save() -> void:
	world.base.load_state([[101, "chest", Pieces.cell_of(PIER), 0, PIER, 0.0, {"items": {FindData.chart(6): 2, "wood": 7}}]])
	var mark := sea.spawn_bottle(Vector3(26, 0, -51), false, FindData.chart(8))
	var key := sea.key
	var seabed := sea.gear.seabed(POT_EDGE)
	var pot := sea.gear.pot(POT_EDGE, seabed, "weed", 2)
	pot["owner"] = sea._owner(1)
	pot.pull = 0.73
	var deployed := sea.add(pot)
	var sweep := sea.add({"kind": "net", "at": NET_A, "end": NET_B, "color": 3, "owner": sea._owner(1),
		"born": Clock.now, "fish": [{"id": "sprat", "weight": 0.32, "u": 0.56, "y": -1.13}]})
	world.save_world()
	Save.store()
	Net.leave()
	Save.load_file()
	Net.play_solo()
	_rules()
	await wait(0.21)
	check(sea.key == key and sea.four_done and sea.records.has(mark) and Save.finds_pages.has("11"), "world and player saves keep finds, treasure and Letters")
	check(world.base.pieces.has(101) and world.base.pieces[101].data.items == {FindData.chart(6): 2, "wood": 7}, "a saved chest holds maps and older items")
	check(sea.records.has(deployed) and is_equal_approx(float(sea.records[deployed].pull), 0.73)
		and sea.records.get(sweep, {}).get("fish", []).size() == 1 and sea.views._tile_for.has(deployed)
		and sea.gear.has_nets(), "saved pot progress and a net's fish return to the world and the interaction index")
	var file := FileAccess.open(world.world_path(Save.world_slot), FileAccess.READ)
	var old: Dictionary = file.get_var()
	file.close()
	Net.leave()
	old.erase("finds")
	FileAccess.open(world.world_path(Save.world_slot), FileAccess.WRITE).store_var(old)
	Net.play_solo()
	_rules()
	await wait(0.17)
	check(not sea.key.is_empty() and not sea.four_done and world.base.pieces.has(101) and world.base.pieces[101].data.items.wood == 7, "an old world with no sea finds field keeps its pieces and inventory")


func _cost() -> void:
	for i in 32:
		var spot := Vector3(40.0 + i % 8 * 26, 0, -105.0 - i / 8 * 26)
		for j in 4:
			var at := spot + Vector3.RIGHT * (j * 2.4)
			var pot := sea.gear.pot(at, at - Vector3.UP * 9.0, "weed", i)
			pot["owner"] = "scale_%02d" % i
			sea.add(pot)
		for j in 2:
			var at := spot + Vector3.BACK * (4 + j * 3)
			sea.add({"kind": "net", "at": at, "end": at + Vector3.RIGHT * 8.0, "color": i,
				"owner": "scale_%02d" % i, "born": Clock.now, "fish": []})
	me().teleport(Vector3(46, 0, -107))
	var start_at := Time.get_ticks_usec()
	for i in 600:
		sea.views.hovered(me())
	var average := (Time.get_ticks_usec() - start_at) / 600.0
	check(average < 1200.0, "interaction scan over 192 deployed pieces averages %.1f μs" % average)
	for id: int in sea.records.keys():
		sea.remove(id)


func _find(kind: String, at: Vector3) -> int:
	for id: int in sea.records:
		var r: Dictionary = sea.records[id]
		if r.kind == kind and r.at.distance_squared_to(at) < 1.2:
			return id
	return -1


func _flag(name: String) -> void:
	FileAccess.open(sync.path_join(name), FileAccess.WRITE).store_string(name)


func _flagged(name: String) -> bool:
	return FileAccess.file_exists(sync.path_join(name))


func _host() -> void:
	check(Net.host({"port": port}).is_empty(), "listening over ENet")
	_rules()
	await wait(0.27)
	var at := sea.sites.points[0]
	var item := FindData.chart(0)
	var id := sea.spawn_bottle(at, true, item)
	Save.give({item: 1})
	var bench := PIER + Vector3.BACK * 3.0
	var box := PIER - Vector3.BACK * 3.0
	world.base.load_state([
		[94, "workbench", Pieces.cell_of(bench), 0, bench, 0.0, {}],
		[95, "chest", Pieces.cell_of(box), 0, box, 0.0, {"items": {"wood": 3, "rope": 2}}],
	])
	show_home()
	_flag("host_ready")
	check(await until(func() -> bool: return _flagged("guest_took"), 12.0), "guest made a local pickup")
	check(not sea.records.has(id), "host removed the shared bottle")
	if not _flagged("guest_took"):
		return
	var chest := await _excavate(item, 0)
	if chest < 0:
		return
	_flag("race")
	check(await until(func() -> bool: return _flagged("guest_race"), 8.0), "guest is alongside the chest")
	await wait(0.38)
	var record: Dictionary = sea.records.get(chest, {})
	var before := Save.money
	if not record.is_empty():
		face(sea.position(record))
		await tap("interact")
	await wait(0.75)
	check(not sea.records.has(chest) and sea.treasure_count == 1, "the two clients opened exactly one chest")
	check((Save.money > before and Save.count(item) == 0) or (Save.money == before and Save.count(item) == 1), "the losing host keeps their chart")
	_flag("done")
	check(await until(func() -> bool: return _flagged("guest_gear"), 9.0), "guest lowered a pot in the host world")
	var pot := _find("pot", POT_EDGE)
	check(pot > 0 and sea.records[pot].owner != sea._owner(1), "host assigned ownership to the guest")
	check(world.base.pieces[95].data.items.is_empty(), "host charged workbench stock once for the guest's pot")
	if pot >= 0:
		me().teleport(PIER)
		await wait(0.21)
		face(sea.position(sea.records[pot]))
		Clock.now = float(sea.records[pot].ready) + 2.0
		var r: Dictionary = sea.records[pot]
		sea.use("pull", pot)
		await wait(0.33)
		check(is_zero_approx(float(r.pull)), "host player cannot haul another player's buoy")
	_flag("gear_done")
	await wait(0.45)
	Net.leave()


func _guest() -> void:
	check(await until(func() -> bool: return _flagged("host_ready"), 12.0), "host prepared the beach")
	check(Net.join("127.0.0.1:%d" % port).is_empty(), "guest called the host")
	if not await until(func() -> bool: return me() != null and not sea.key.is_empty() and not sea.records.is_empty(), 10.0):
		check(false, "guest got the world snapshot")
		return
	var item := FindData.chart(0)
	var at := sea.sites.points[0]
	sea.use("take", _find("beach_bottle", at))
	await wait(0.24)
	check(Save.count(item) == 0 and _find("beach_bottle", at) > 0, "far request cannot take a bottle")
	me().teleport(_watch_spot(at) + Vector3(0.36, 0, 0))
	await wait(0.35)
	var id := _find("beach_bottle", at)
	face(sea.position(sea.records[id]))
	await wait(0.22)
	await tap("interact")
	check(await until(func() -> bool: return Save.count(item) == 1, 3.0), "guest E gets the shared bottle")
	_flag("guest_took")
	if not await until(func() -> bool: return _flagged("race"), 9.0):
		check(false, "guest saw the host dig")
		return
	var chest := _find("chest", at)
	if chest < 0:
		check(false, "guest received the raised chest")
		return
	face(sea.position(sea.records[chest]))
	_flag("guest_race")
	await wait(0.36)
	await tap("interact")
	await wait(0.77)
	check(not sea.records.has(chest) and ((Save.money > 0 and Save.count(item) == 0) or (Save.money == 0 and Save.count(item) == 1)), "the guest gets the chest or keeps the chart")
	check(Save.finds_payment.is_empty(), "guest has no unsettled payment")
	await until(func() -> bool: return _flagged("done"), 3.0)
	me().teleport(PIER)
	Save.give({"fibre": 4, "weed": 1})
	await wait(0.31)
	var recipe := Items.RECIPES.find(FindData.RECIPES[0])
	var problem := world.base.craft(recipe) if recipe >= 0 else "Recipe is missing"
	check(problem.is_empty() and await until(func() -> bool: return Save.count("crab_pot") == 1, 3.0),
		"guest makes a pot from their fibre and the shared chest")
	me().hold_item("crab_pot")
	await wait(0.31)
	face(POT_EDGE + Vector3.UP * 0.04)
	await wait(0.21)
	await tap("reel")
	check(await until(func() -> bool: return _find("pot", POT_EDGE) > 0 and Save.count("crab_pot") == 0, 3.0),
		"guest's pot and exact bait payment settle once")
	_flag("guest_gear")
	await until(func() -> bool: return _flagged("gear_done"), 4.0)
	Net.leave()
