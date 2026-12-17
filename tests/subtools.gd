extends Bot
## The Walnut's arm, drill and fish bowl on real rocks, finds and fish, alone and over ENet.

const HOUSE_CELL := Vector3i(1, 0, -18)
const HOUSE_DIR := 2
const PORT := 19957

var yard: Shipyard
var tools: SubTools
var ship: Ship
var house: Base.Piece
var role := "solo"
var sync := ""
var port := PORT
var heard: Array[String] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	port = coop_port(PORT)
	await start()
	yard = world.shipyard
	tools = yard.tools
	yard.said.connect(func(words: String) -> void: heard.append(words))
	world.base.said.connect(func(words: String) -> void: heard.append(words))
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
	await wait(0.25)
	if not await _build():
		return
	await _buy()
	await _old_worlds()
	if not await _launch():
		return
	await _arm_rock()
	await _drill_crystal()
	await _full_basket()
	await _dig_and_chest()
	await _pot_and_bottle()
	await _bowl()
	await _home()
	await _save_and_load()
	Net.leave()


func _build() -> bool:
	me().teleport(Vector3(0.67, 1.34, -54))
	Net.set_rule("free_building", true)
	var why := world.base.build(ShipDock.HOUSE, HOUSE_CELL, HOUSE_DIR, Vector3.ZERO, 0.0)
	await wait(0.25)
	house = world.base.piece_in(Base.key(HOUSE_CELL, 1))
	check(why.is_empty() and house != null, "a boathouse on the pier (%s)" % why)
	if house == null:
		return false
	why = yard.buy(house.id, "build", Shipyard.price(Ship.KINDS.walnut.cost))
	await wait(0.24)
	ship = yard.moored(house.id)
	if ship == null:
		check(false, "a Walnut in the cradle (%s)" % why)
		return false
	ship.build_left = 0.12
	check(await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 4.0), "the Walnut is finished")
	Net.set_rule("free_building", false)
	return true


func _buy() -> void:
	check(not ship.arm and not ship.drill and not ship.bowl and ship.rig != null, "a new Walnut has no tools yet")
	main.hud.panels.open("dock", house.id)
	await wait(0.12)
	var content: Control = main.hud.panels.get_child(0).get_child(0)
	check(content.size.x <= 901 and content.size.y <= 601, "dock window with three tools fits 900 x 600 (%v)" % content.size)
	main.hud.panels.close()
	Save.pack.clear()
	check(yard.buy(ship.id, "arm", Shipyard.UPGRADES.arm.cost) == "Not enough materials", "the claw arm costs materials")
	for tool: String in SubTools.KINDS:
		Save.give(Shipyard.UPGRADES[tool].cost)
		var why := yard.buy(ship.id, tool, Shipyard.UPGRADES[tool].cost)
		await wait(0.22)
		check(why.is_empty() and ship.get(tool) and not Save.has_all(Shipyard.UPGRADES[tool].cost), "bought the %s at the dock" % Shipyard.UPGRADES[tool].name)
	Save.give(Shipyard.UPGRADES.drill.cost)
	yard.buy(ship.id, "drill", Shipyard.UPGRADES.drill.cost)
	await wait(0.22)
	check(Save.has_all(Shipyard.UPGRADES.drill.cost), "a second drill is refused and paid back")
	Save.pack.clear()
	var triangles := 0
	for node: Node in ship.rig.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh as ArrayMesh
		if mesh != null and node.is_visible_in_tree():
			triangles += mesh.surface_get_array_len(0) / 3
	check(ship.rig._arm.visible and ship.rig._drill.visible and ship.rig._bowl.visible and triangles < 9000, "all three tools show on the ship (%d triangles)" % triangles)
	main.hud.panels.open("basket", ship.id)
	await wait(0.12)
	content = main.hud.panels.get_child(0).get_child(0)
	check(content.size.x <= 901 and content.size.y <= 601, "basket window with the tool row fits 900 x 600 (%v)" % content.size)
	main.hud.panels.close()


## Ships saved before the tools load as they were.
func _old_worlds() -> void:
	var card := yard._card(ship, true)
	for key: String in ["arm", "drill", "bowl", "tools"]:
		card.erase(key)
	var copy := Ship.new()
	copy.yard = yard
	copy.kind = Ship.WALNUT
	copy.spec = Ship.KINDS.walnut
	add_child(copy)
	SubTools.apply(copy, card)
	check(not copy.arm and not copy.drill and not copy.bowl and copy.rig.fish.is_empty() and copy.rig.held.is_empty(), "an old Walnut loads without tools")
	var acorn := yard._card(ship, true)
	acorn["kind"] = Ship.ACORN
	var boat := Ship.new()
	boat.yard = yard
	boat.kind = Ship.ACORN
	boat.spec = Ship.KINDS.acorn
	add_child(boat)
	SubTools.apply(boat, acorn)
	check(not boat.arm and boat.rig == null and not SubTools.can_fit(boat, "arm"), "the Acorn takes no submarine tools")
	copy.queue_free()
	boat.queue_free()
	await wait(0.05)


func _launch() -> bool:
	await wait(0.2)
	yard.order(ship.id, "board")
	if not await until(func() -> bool: return ship.rider(me().id) == 0, 1.0):
		check(false, "boarded the Walnut")
		return false
	return true


## Sets the ship down above `at`, bow toward it, the pilot looking at it.
func _hover(at: Vector3, high := 1.35, back := 2.1, yaw := INF) -> void:
	if ship.dock != 0:
		yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	if is_inf(yaw):
		yaw = 0.0
		for i in 16:
			var turn := TAU * i / 16.0
			var spot := at + Basis(Vector3.UP, turn) * Vector3(0, high, back)
			if not world.is_rock(spot) and ship.fits(spot):
				yaw = turn
				break
	var from := at + Basis(Vector3.UP, yaw) * Vector3(0, high, back)
	yard._snap(ship, from, yaw)
	ship.diving = true
	yard._new_helm(ship)
	await wait(0.25)
	face(at)
	await wait(0.12)


func _node(kinds: Array, wet := true) -> int:
	var h := world.harvest
	var best := -1
	var near := INF
	for i in h.spots.size():
		if not h.is_there(i) or not h.kinds[i] in kinds:
			continue
		var at := h.middle(i)
		if wet != world.base.is_wet(at + Vector3.UP * 1.4) or at.y > -3.0 or world.caves.is_inside(at + Vector3.UP):
			continue
		var d := Vector2(at.x, at.z).length()
		if d < near:
			near = d
			best = i
	return best


func _arm_rock() -> void:
	var i := _node(["copper", "scrap"])
	if i < 0:
		check(false, "found an ore node under water")
		return
	var h := world.harvest
	var kind := h.kinds[i]
	await _hover(h.middle(i))
	tools.chosen[ship.id] = "arm"
	await wait(0.12)
	check(me().hands.keys.contains("LMB  Grab") and me().hands.prompt.begins_with("LMB  Grab the"), "the keys line and prompt offer the claw (%s | %s)" % [me().hands.keys, me().hands.prompt])
	check(ship.rig.bead.visible and ship.rig._light.visible, "a soft light shows where the claw reaches")
	await tap("reel")
	await wait(0.2)
	check(ship.rig.held.get("what") == kind and not h.is_there(i), "the claw picks up the %s" % kind)
	check(ship.rig.reach_left > 0.0, "everyone sees the claw reach out")
	await wait(0.6)
	await tap("reel")
	await wait(0.2)
	check(ship.rig.held.is_empty(), "the second click drops it in the basket")
	var gives: String = Harvest.KINDS[kind].gives.keys()[0]
	check(int(ship.items.get(gives, 0)) >= 1, "the basket holds %s from the claw" % gives)
	# X lets go: the rock goes back where it was.
	var j := _node(["pebble", "copper", "scrap"])
	h.away.erase(j)
	h._show(j, true)
	await wait(0.6)
	await _hover(h.middle(j))
	await tap("reel")
	await wait(0.2)
	var took := not ship.rig.held.is_empty()
	await wait(0.6)
	await tap("take_down")
	await wait(0.2)
	check(took and ship.rig.held.is_empty() and h.is_there(j), "X lets go and the stone is back on the sea floor")
	# Too far for the claw.
	yard._snap(ship, h.middle(j) + Vector3(0, 6.5, 6.5), 0.0)
	await wait(0.4)
	face(h.middle(j))
	await tap("reel")
	await wait(0.2)
	check(ship.rig.held.is_empty() and h.is_there(j), "the claw cannot reach six metres away")


func _drill_crystal() -> void:
	var i := _node(["crystal"])
	if i < 0:
		print("NOTE  no crystal lies in open water on this map, drilling ore instead")
		i = _node(["copper", "scrap"])
	if i < 0:
		check(false, "found ore under water")
		return
	var h := world.harvest
	await _hover(h.middle(i), 1.2, 1.7)
	tools.chosen[ship.id] = "drill"
	await wait(0.1)
	var gives: String = Harvest.KINDS[h.kinds[i]].gives.keys()[0]
	var before := int(ship.items.get(gives, 0))
	var started := tools._time
	press("reel")
	var done := await until(func() -> bool: return not h.is_there(i), 4.0)
	var took := tools._time - started
	check(ship.rig.drill_left > 0.0 or ship.rig._puffs.emitting or done, "the drill turns and puffs sand")
	press("reel", false)
	var pick: float = Harvest.KINDS[h.kinds[i]].hp * 0.55
	check(done and took < pick * 0.7, "the drill mines %s in %.1f s, a pickaxe takes %.1f s" % [h.kinds[i], took, pick])
	check(int(ship.items.get(gives, 0)) > before, "drilled %s goes straight in the basket" % gives)
	# From the passenger's seat the drill stays still.
	check(not SubTools.seat_can("drill", 1) and SubTools.seat_can("arm", 1) and SubTools.seat_can("bowl", 1), "the drill is for the helm, claw and bowl for both front seats")


func _full_basket() -> void:
	var i := _node(["copper", "scrap", "pebble"])
	var h := world.harvest
	h.away.erase(i)
	h._show(i, true)
	var kept := ship.items.duplicate()
	ship.items = {"stone": ship.slots() * Items.STACK}
	await _hover(h.middle(i), 1.2, 1.7)
	heard.clear()
	press("reel")
	await wait(1.2)
	press("reel", false)
	check(h.is_there(i) and h._hp.get(i, 99) == 99 and heard.has("The basket is full"), "a full basket stops the drill before it starts")
	tools.chosen[ship.id] = "arm"
	await wait(0.4)
	await tap("reel")
	await wait(0.2)
	var holding := not ship.rig.held.is_empty()
	await wait(0.3)
	heard.clear()
	await tap("reel")
	await wait(0.2)
	check(holding and not ship.rig.held.is_empty() and heard.has("The basket is full"), "the claw keeps hold when the basket is full")
	await wait(0.3)
	await tap("take_down")
	await wait(0.2)
	ship.items = kept


func _dig_and_chest() -> void:
	var sea := world.finds
	sea.sites.prepare()
	var chart := -1
	var spot := -1
	for c in FindSites.COUNT:
		var index := sea.locate(c)
		if index >= 0 and world.base.is_wet(sea.sites.points[index] + Vector3.UP * 2.0) and sea.sites.points[index].y < -3.0 and not world.caves.is_inside(sea.sites.points[index] + Vector3.UP):
			chart = c
			spot = index
			break
	if chart < 0:
		check(false, "a chart's cross lies under water")
		return
	var item := FindData.chart(chart)
	Save.give({item: 1})
	var at := sea.sites.points[spot]
	await _hover(at, 1.3, 1.6)
	tools.chosen[ship.id] = "drill"
	await wait(0.15)
	press("reel")
	var chest := await until(func() -> bool: return sea._at_spot.has(spot), 4.0)
	press("reel", false)
	check(chest, "the drill digs out the chest at the cross")
	if not chest:
		return
	var money := Save.money
	tools.chosen[ship.id] = "arm"
	face(sea.position(sea.records[sea._at_spot[spot]]))
	await wait(0.4)
	await tap("reel")
	check(await until(func() -> bool: return Save.money > money and Save.count(item) == 0, 3.0), "the claw opens the chest like paws would, and the chart is used")
	check(not sea._at_spot.has(spot), "the chest is gone from the sea floor")


func _pot_and_bottle() -> void:
	var sea := world.finds
	await wait(2.6)
	var water := Vector3.INF
	for i in 400:
		var probe := Vector3(-60 + (i % 20) * 6.0, 0, -40 - (i / 20) * 6.0)
		var ground := world.terrain.height(probe.x, probe.z)
		if ground < -7.0 and ground > -18.0 and sea.gear.seabed(probe).is_finite():
			water = probe
			break
	if not water.is_finite():
		check(false, "open water for a crab pot")
		return
	var bed := sea.gear.seabed(water)
	var pot := sea.gear.pot(water, bed, "weed", 0)
	pot["owner"] = sea._owner(me().id)
	pot["who"] = "me"
	pot["steeped"] = true
	pot["catch"] = "crab"
	var id := sea.add(pot)
	await _hover(water.lerp(bed, 0.35), 0.4, 2.0)
	tools.chosen[ship.id] = "arm"
	Save.pack.clear()
	await wait(0.2)
	await tap("reel")
	check(await until(func() -> bool: return Save.count("crab_pot") == 1 and Save.count("crab") >= 1, 3.0), "the claw hauls the crab pot up by its rope")
	check(not sea.records.has(id), "the pot is out of the water")
	await wait(2.6)
	var item := FindData.chart(2)
	var bottle := sea.spawn_bottle(water + Vector3(4, 0, 4), false, item)
	var floating := sea.position(sea.records[bottle])
	await _hover(floating, 0.2, 2.0)
	ship.global_position.y = ship.waterline(ship.global_position) - Ship.FLOAT_SET
	ship.diving = false
	await wait(0.2)
	face(sea.position(sea.records[bottle]))
	await wait(0.1)
	await tap("reel")
	check(await until(func() -> bool: return Save.count(item) == 1, 3.0), "the claw fishes a bottle off the waves")


func _bowl() -> void:
	var shoal := world.shoal
	shoal.set_physics_process(false)
	var at := Vector3(20, -5.0, -80)
	for i in 30:
		var probe := Vector3(20 + i * 3.0, -5.0, -80 - i * 2.0)
		if world.terrain.height(probe.x, probe.z) < -9.0:
			at = probe
			break
	yard._snap(ship, at, 0.0)
	ship.diving = true
	await wait(0.3)
	tools.chosen[ship.id] = "bowl"
	var front := ship.global_transform * SubToolRig.BOWL_ROOT + ship.global_basis * (SubTools.AXIS * 1.3)
	var sprat := _fish(0, front)
	face(front)
	await wait(0.15)
	check(me().hands.prompt.contains("Puddle Sprat"), "the bowl offers the sprat in front (%s)" % me().hands.prompt)
	await tap("reel")
	check(await until(func() -> bool: return ship.rig.fish.size() == 1, 2.5), "the slow scoop brings a sprat into the bowl")
	check(not shoal.fish.has(sprat), "the sprat left the shoal alive")
	var big := _fish(1, front)
	heard.clear()
	await wait(0.4)
	await tap("reel")
	await wait(1.4)
	check(ship.rig.fish.size() == 1 and shoal.fish.has(big) and heard.size() > 0, "a butterbelly is too big for the bowl (%s)" % ", ".join(heard))
	shoal.fish[big].pos = Vector3(0, -40, 0)
	for n in 2:
		_fish(0, front)
		await wait(0.4)
		await tap("reel")
		await until(func() -> bool: return ship.rig.fish.size() == n + 2, 2.5)
	check(ship.rig.fish.size() == SubTools.BOWL_ROOM, "three small fish swim in the bowl")
	var spare := _fish(0, front)
	heard.clear()
	await wait(0.4)
	await tap("reel")
	await wait(1.4)
	check(shoal.fish.has(spare) and ship.rig.fish.size() == 3 and heard.has("The bowl is full. Bring them home to an aquarium"), "a fourth fish stays in the sea")
	var swimming := 0
	for s: MeshInstance3D in ship.rig._swimmers:
		swimming += int(s.visible)
	check(swimming == 3, "you can see the three fish in the bowl")
	shoal.set_physics_process(true)


func _fish(species: int, at: Vector3) -> int:
	var shoal := world.shoal
	shoal._add_fish(species, -1)
	var id: int = shoal.fish.keys()[-1]
	var f: Shoal.Fish = shoal.fish[id]
	f.pos = at
	f.home = at
	f.goal = at
	f.weight = FishDB.LIST[species].weight.x
	f.mode = Shoal.Mode.SWIM
	if shoal.views.has(id):
		shoal.views[id].position = at
		shoal.views[id].target = at
		shoal.views[id].weight = f.weight
	return id


func _home() -> void:
	# An aquarium on the pier next to the boathouse takes the bowl's fish when the ship comes in.
	Net.set_rule("free_building", true)
	var tank: Base.Piece = null
	for at: Vector3 in [Vector3(0.0, 1.3, -48.0), Vector3(0.0, 1.32, -50.0), Vector3(0.0, 1.35, -57.0), Vector3(0.0, 1.4, -45.0)]:
		var why := world.base.build("aquarium", Vector3i.ZERO, 0, at, 0.0)
		print("NOTE  aquarium at %v: %s" % [at, why])
		if why.is_empty():
			await get_tree().physics_frame
			tank = world.base.pieces.values()[-1]
			break
	Net.set_rule("free_building", false)
	if tank == null:
		check(false, "an aquarium stands near the dock")
		return
	var carried: Dictionary = ship.rig.fish[0].duplicate()
	ship.rig.fish.remove_at(0)
	Save.bowl_fish = [carried]
	yard._snap(ship, ShipDock.released_at(house), yard._yaw_of(house))
	ship.diving = false
	await wait(0.2)
	yard._start_lift(ship, house)
	check(await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 18.0), "the Walnut comes home")
	check(await until(func() -> bool: return ship.rig.fish.is_empty(), 4.0) and tank.data.fish.size() == 2, "at the dock the bowl's fish swim into the aquarium (%d)" % tank.data.fish.size())
	yard.order(ship.id, "leave")
	await wait(0.4)
	me().teleport(tank.pos + Vector3(0, 0.1, 2.2))
	await wait(0.25)
	face(tank.pos + Vector3.UP * 0.6)
	await wait(0.2)
	check(me().hands.prompt == "E  Let the fish from the bowl in", "carrying bowl fish, E offers the aquarium (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return Save.bowl_fish.is_empty() and tank.data.fish.size() == 3, 2.0), "E lets the carried fish into the aquarium")
	if main.hud.panels.kind:
		main.hud.panels.close()


func _save_and_load() -> void:
	ship.rig.fish = [{"species": 0, "weight": 0.2}]
	world.harvest.away[3] = 600.0
	world.harvest._show(3, false)
	ship.rig.held = {"kind": "node", "what": "copper", "node": 3}
	var saved := yard.save_state()
	yard.load_state(saved)
	await wait(0.2)
	var back: Ship = yard.ships.values()[0]
	check(back.arm and back.drill and back.bowl and back.rig.fish.size() == 1 and back.rig.held.get("what") == "copper", "tools, the bowl's fish and the claw's load stay with the ship")
	var junk := saved.duplicate(true)
	junk[0]["tools"] = {"fish": [{"species": 5, "weight": 60.0}, "x", {"species": 0}], "held": "rock"}
	yard.load_state(junk)
	await wait(0.2)
	back = yard.ships.values()[0]
	check(back.rig.fish.is_empty() and back.rig.held.is_empty(), "a damaged save keeps no big or broken fish")
	back.rig.held = {"kind": "node", "what": "copper", "node": 3}
	world.harvest.away.erase(3)
	world.harvest._show(3, true)
	check(await until(func() -> bool: return back.rig.held.is_empty(), 1.0), "a stone that grew back on the floor leaves the claw")


# ------------------------------------------------------------------ two players

func _flag(name: String) -> void:
	FileAccess.open(sync.path_join(name), FileAccess.WRITE).store_string(name)


func _flagged(name: String) -> bool:
	return FileAccess.file_exists(sync.path_join(name))


func _host() -> void:
	check(Net.host({"port": port}).is_empty(), "listening over ENet")
	_rules()
	await wait(0.3)
	if not await _build():
		return
	for tool: String in SubTools.KINDS:
		ship.set(tool, true)
	ship.look_finished()
	var i := _node(["copper", "scrap"])
	var at := world.harvest.middle(i)
	if ship.dock != 0:
		yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	var from := at + Vector3(0, 1.35, 2.1)
	for n in 16:
		var spot := at + Basis(Vector3.UP, TAU * n / 16.0) * Vector3(0, 1.35, 2.1)
		if ship.fits(spot):
			from = spot
			yard._snap(ship, spot, TAU * n / 16.0)
			break
	ship.diving = true
	yard._publish(ship)
	me().teleport(Vector3(0.67, 1.34, -54))
	_flag("host_ready")
	check(await until(func() -> bool: return _flagged("guest_grabbed"), 30.0), "the guest worked the claw")
	check(not world.harvest.is_there(i) and ship.rig.held.get("what") == world.harvest.kinds[i], "the host took the ore from the sea floor once")
	check(await until(func() -> bool: return _flagged("guest_dropped"), 10.0) and ship.rig.held.is_empty(), "the guest dropped it in the basket")
	var gives: String = Harvest.KINDS[world.harvest.kinds[i]].gives.keys()[0]
	check(int(ship.items.get(gives, 0)) == int(Harvest.KINDS[world.harvest.kinds[i]].gives[gives]), "the basket got the ore exactly once")
	check(await until(func() -> bool: return _flagged("guest_done"), 12.0), "the guest finished")
	check(ship.rig.held.is_empty() and int(ship.items.get(gives, 0)) == int(Harvest.KINDS[world.harvest.kinds[i]].gives[gives]), "forged and repeated requests changed nothing")
	_flag("host_done")
	await wait(0.4)
	Net.leave()


func _guest() -> void:
	check(await until(func() -> bool: return _flagged("host_ready"), 30.0), "host is ready")
	check(Net.join("127.0.0.1:%d" % port).is_empty(), "guest calls the host")
	if not await until(func() -> bool: return me() != null and yard.ships.size() == 1, 12.0):
		check(false, "the guest got the Walnut")
		return
	_rules()
	ship = yard.ships.values()[0]
	check(await until(func() -> bool: return ship.arm and ship.drill and ship.bowl, 4.0), "the guest sees all three tools fitted")
	# Before boarding nothing works.
	tools._use.rpc_id(1, ship.id, "arm", SubTools.AXIS, "")
	await wait(0.4)
	check(ship.rig.held.is_empty(), "the host ignores the claw from somebody not aboard")
	me().teleport(ship.global_position + ship.global_basis * Vector3(0, -0.2, 1.7))
	await wait(0.4)
	yard.order(ship.id, "board")
	if not await until(func() -> bool: return ship.rider(me().id) == 0, 3.0):
		check(false, "the guest took the helm")
		return
	var i := -1
	var h := world.harvest
	var best := INF
	for n in h.spots.size():
		if h.is_there(n) and h.kinds[n] in ["copper", "scrap"] and h.middle(n).distance_to(ship.global_position) < best:
			best = h.middle(n).distance_to(ship.global_position)
			i = n
	tools.chosen[ship.id] = "arm"
	await wait(0.3)
	face(h.middle(i))
	await wait(0.3)
	await tap("reel")
	check(await until(func() -> bool: return ship.rig.held.get("kind", "") == "node", 3.0), "the guest's claw holds the ore, as the host says")
	check(not h.is_there(i), "the ore is gone for the guest too")
	check(ship.rig.reach_left > 0.0, "the guest sees the claw reach out")
	_flag("guest_grabbed")
	await wait(0.5)
	await tap("reel")
	check(await until(func() -> bool: return ship.rig.held.is_empty() and not ship.items.is_empty(), 3.0), "the guest sees it in the basket")
	_flag("guest_dropped")
	await wait(0.5)
	# Requests for another ship, broken aims and more fish than the bowl holds.
	tools._use.rpc_id(1, ship.id + 7, "drill", SubTools.AXIS, "")
	tools._use.rpc_id(1, ship.id, "spoon", SubTools.AXIS, "")
	tools._use.rpc_id(1, ship.id, "bowl", Vector3(INF, 0, 0), "")
	tools._carry.rpc_id(1, ship.id, 99)
	await wait(1.0)
	_flag("guest_done")
	await until(func() -> bool: return _flagged("host_done"), 6.0)
	Net.leave()
