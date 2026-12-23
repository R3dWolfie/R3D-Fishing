extends Bot
## The Walnut in the real world and over ENet.

const HOUSE_CELL := Vector3i(1, 0, -18)
const HOUSE_DIR := 2
const PORT := 19943


class TestPower:
	static func take(_piece_id: int, amount: float) -> float:
		return amount * 0.5


var yard: Shipyard
var ship: Ship
var house: Base.Piece
var pool: Base.Piece
var role := ""
var sync := ""
var port := PORT


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
		elif arg.begins_with("--port="):
			port = int(arg.trim_prefix("--port="))
	await start()
	yard = world.shipyard
	if role.is_empty():
		await _solo()
	elif role.begins_with("compat"):
		await _compat()
	else:
		await _network()
	finish()


func _solo() -> void:
	Net.play_solo()
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("free_ideas", true)
	world.lurker.set_physics_process(false)
	await wait(0.25)
	if not await _build(false):
		return
	await _bench()
	await _surface()
	await _deck_fishing()
	await _limits()
	_uneven()
	await _obstacles()
	await _pool()
	await _remove_house()
	await _reload()
	await _acorn()
	await _islands()


func _build(free: bool) -> bool:
	me().teleport(Vector3(0.67, 1.34, -54))
	Save.pack = Base.price(ShipDock.HOUSE, 0).duplicate()
	if not free:
		var need := world.base.why_not(ShipDock.HOUSE, HOUSE_CELL, 0)
		check(not need.is_empty(), "boathouse needs a floor on its walkway side")
	var why := world.base.build(ShipDock.HOUSE, HOUSE_CELL, HOUSE_DIR, Vector3.ZERO, 0.0)
	await wait(0.25)
	house = world.base.piece_in(Base.key(HOUSE_CELL, 1))
	check(why.is_empty() and house != null and Save.pack.is_empty(), "paid for a boathouse snapped to the pier (%s)" % why)
	if house == null:
		return false
	if not free:
		check(yard.buy(house.id, "build", Ship.KINDS.walnut.cost) == "Not enough materials", "building a Walnut checks the pack")
		Save.pack = Ship.KINDS.walnut.cost.duplicate()
	why = yard.buy(house.id, "build", Shipyard.price(Ship.KINDS.walnut.cost))
	await wait(0.24)
	ship = yard.moored(house.id)
	check(why.is_empty() and ship != null and ship.berth == Ship.Berth.BUILDING and Save.pack.is_empty(), "paid for a Walnut in the cradle (%s)" % why)
	if ship == null:
		return false
	if free:
		ship.build_left = 0.12
	else:
		await wait(15.0)
		check(ship.berth == Ship.Berth.BUILDING and absf(ship.build_left - 14.5) < 1.2, "construction is still underway halfway through")
	check(await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 17.0), "the cradle finishes the Walnut")
	var triangles := 0
	for node: Node in ship._body.find_children("*", "MeshInstance3D", true, false):
		var mesh: ArrayMesh = (node as MeshInstance3D).mesh as ArrayMesh
		if mesh != null:
			triangles += mesh.surface_get_array_len(0) / 3
	check(triangles <= 6000, "Walnut model uses %d triangles" % triangles)
	return true


func _bench() -> void:
	yard.order(ship.id, "write", {"text": "  Little Pip\n  "})
	await wait(0.21)
	check(ship.title == "Little Pip", "carved and cleaned the ship's name")
	main.hud.panels.open("dock", house.id)
	await wait(0.10)
	var content: Control = main.hud.panels.get_child(0).get_child(0)
	check(content.size.x <= 901 and content.size.y <= 601, "dock controls fit within 900 x 600 (%v)" % content.size)
	main.hud.panels.close()
	Save.give({"poppy": 1, "plank": 4})
	var out := yard.buy(ship.id, "paint", {"poppy": 1}, {"color": Items.FLOWERS.find("poppy")})
	await wait(0.21)
	check(out.is_empty() and ship.paint == 1 and Save.count("poppy") == 0, "painted the shell with a flower")
	check(ship.slots() == 12 and yard.basket_put(ship.id, {"plank": 4}).is_empty(), "basket starts with 12 slots")
	await wait(0.21)
	check(ship.items.get("plank") == 4 and Save.count("plank") == 0, "the dock basket takes a stack")
	yard.order(ship.id, "get", {"items": {"plank": 2}})
	await wait(0.21)
	check(ship.items.get("plank") == 2 and Save.count("plank") == 2, "the dock basket gives a stack back")
	for upgrade: String in ["bright", "roomy"]:
		Save.give(Shipyard.UPGRADES[upgrade].cost)
		yard.buy(ship.id, upgrade, Shipyard.UPGRADES[upgrade].cost)
		await wait(0.21)
	check(ship.bright and ship.slots() == 24, "installed a brighter lantern and bigger basket")
	check(yard._power(house.id, 0.5) == 0.0, "dock works without a grid")
	var power: Callable = yard._take_power
	yard._take_power = TestPower.take
	check(is_equal_approx(yard._power(house.id, 0.5), 0.5), "power gives the lift a share of available power")
	ship.jar = 0.25
	await wait(0.40)
	check(ship.jar > 0.39, "a powered cradle fills the lantern jar")
	yard._take_power = power


func _board() -> bool:
	if ship.rider(me().id) >= 0:
		return true
	await wait(0.18)
	yard.order(ship.id, "board")
	return await until(func() -> bool: return ship.rider(me().id) == 0, 0.7)


func _get_out(what: String, dry := false) -> void:
	await wait(0.21)
	var exit := yard.exit_at(ship, maxi(ship.rider(me().id), 0))
	yard.order(ship.id, "leave")
	await wait(0.13)
	check(ship.rider(me().id) < 0 and exit.is_finite() and not world.is_rock(me().eye()) and (not dry or not me().under), what + " (%v)" % exit)


func _surface() -> void:
	me().teleport(Vector3(0.67, 1.34, -54))
	await wait(0.22)
	face(ship.global_position + Vector3.UP * 0.70)
	await tap("interact")
	check(ship.rider(me().id) == 0, "boarded by looking at the Walnut and pressing E")
	if not await _board():
		return
	await _get_out("cradle lets you out onto the pier", true)
	check(await _board(), "boarded again from the pier")
	await wait(0.2)
	await tap("down")
	check(await until(func() -> bool: return ship.berth == Ship.Berth.FREE, 3.6), "the ropes lower the Walnut to the waves")
	var at := ship.global_position
	press("forward")
	await wait(1.6)
	press("forward", false)
	check(ship.global_position.distance_to(at) > 2.6 and ship.at_surface(), "pedalled straight out of the dock and floated")
	var start := ship.global_position
	press("down")
	await wait(2.2)
	press("down", false)
	check(ship.global_position.y < start.y - 3.1 and not me().under, "dived on the swim key with air in the cabin")
	await tap("lamp")
	check(ship.lamp and world.sealife.call_at.distance_to(ship.global_position) < 2.0, "the lantern calls to the sea")
	await _get_out("got out next to the Walnut under water")
	# Ring from the same walkway. The ship is now empty and a few metres away.
	me().teleport(Vector3(0.65, 1.34, -54))
	await wait(0.22)
	yard.order(house.id, "bell")
	await wait(0.25)
	check(ship.berth == Ship.Berth.HELD and ship.dock == house.id, "the bell brings an empty ship home")
	check(await _board(), "boarded the returned Walnut")
	await wait(0.25)
	await tap("forward")
	check(await until(func() -> bool: return ship.berth == Ship.Berth.FREE, 4.0), "the forward key sets off from the dock")
	press("forward")
	press("left")
	await wait(1.5)
	press("left", false)
	press("forward", false)
	await wait(0.8)
	check(yard.dock_for(ship) == house and me().hands.prompt == "E  Dock", "offers the dock from %.1f m off" % ship.global_position.distance_to(ShipDock.released_at(house)))
	await tap("interact")
	var held := await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 16.0)
	check(held and not ship.scuffed, "one key brings it in, turns it round and lifts it (%v)" % ship.global_position)
	check(absf(angle_difference(ship.rotation.y, yard._yaw_of(house))) < 0.02, "it lies with the bow out to sea")
	if ship.berth == Ship.Berth.HELD:
		await _get_out("stepped out on the walkway after docking", true)


func _place_ship(at: Vector3, heading: float, crew := true) -> void:
	if ship.dock != 0:
		yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	yard._snap(ship, at, heading)
	ship.diving = at.y < -0.6
	ship.clear_until = yard._time + 1.0
	if not crew and ship.rider(me().id) >= 0:
		yard._clear_seat(ship, me().id)
	if crew and ship.rider(me().id) < 0:
		me().teleport(at + Vector3(0.2, -0.40, 1.6))
		await wait(0.22)
		await _board()
	await wait(0.10)


func _deck_fishing() -> void:
	await _place_ship(Vector3(10, -0.10, -54), 0.0, false)
	# Put the local bot on a rail so it can use the real cast controls.
	ship.crew[2] = me().id
	yard.riders[me().id] = ship
	await wait(0.15)
	me().hold("rod")
	face(ship.global_position + Vector3(-7, 0.15, 2.0))
	check(await cast_to(0.66, 2.0), "cast from the rail with the Walnut at the surface")
	await _get_out("stepped off the fishing rail")


func _limits() -> void:
	var at := Vector3(10, -57, -350)
	await _place_ship(at, 0.0)
	press("down")
	await wait(5.0)
	press("down", false)
	check(ship.global_position.y > -60.4 and ship.global_position.y < -58.7, "first shell presses up at the 60 m limit (%.2f m)" % -ship.global_position.y)
	await _get_out("got out at the first shell limit")
	me().teleport(Vector3(0.65, 1.34, -54))
	await wait(0.23)
	yard.order(house.id, "bell")
	await wait(0.21)
	Save.give(Shipyard.UPGRADES.shell.cost)
	yard.buy(ship.id, "shell", Shipyard.UPGRADES.shell.cost)
	await wait(0.24)
	check(ship.depth_limit() == 120.0, "dock fitted the thicker shell")
	await _place_ship(Vector3(10, -117, -392), 0.0)
	press("down")
	await wait(5.1)
	press("down", false)
	check(ship.global_position.y > -120.4 and ship.global_position.y < -118.6, "thicker shell presses up at the 120 m limit (%.2f m)" % -ship.global_position.y)
	await _get_out("got out at 120 m without entering the rock")


## Full speed over Wi-Fi: positions sent evenly arrive in bunches, now and then after a pause.
func _uneven() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for pace: float in [1.0, 1.35]:
		var fast := ship.speed_limit() * pace
		ship.leeway = Shipyard.SEND_EVERY * 3.0
		var heard := 0.0          # when the last message came
		var there := 0.0          # and how far the host let the ship go
		var refused := 0
		for i in range(1, 121):
			var sent := i * Shipyard.SEND_EVERY
			var comes := maxf(heard, sent + rng.randf_range(0.02, 0.17) + (0.6 if i == 60 else 0.0))
			if i > 60 and i < 69:
				comes = maxf(comes, 60 * Shipyard.SEND_EVERY + 0.75)
			if comes - heard < 0.031:
				continue              # too soon after the last one, the next carries on from here
			if Shipyard._honest(ship, fast * sent - there, 0.0, 0.0, comes - heard):
				there = fast * sent
			else:
				refused += 1
			heard = comes
		if pace == 1.0:
			check(refused == 0, "at full speed no uneven message pulls the ship back, %d of 120" % refused)
		else:
			check(refused > 20 and there < ship.speed_limit() * heard * 1.12 + 14.0, "somebody going a third too fast is still held back, %d refused" % refused)


func _bump(label: String, at: Vector3, yaw: float, duration: float) -> void:
	await _place_ship(at, yaw)
	ship.scuffed = false
	var forward := ship.basis * Vector3.FORWARD
	press("forward")
	await wait(duration)
	press("forward", false)
	var stopped := ship.global_position
	check(ship.fits(stopped) and ship.scuffed and stopped.distance_to(at) > 0.5, "soft bump at speed against %s (%v)" % [label, stopped])
	press("back")
	await wait(1.4)
	press("back", false)
	check((stopped - ship.global_position).dot(forward) > 0.8, "backed away from %s" % label)
	await _get_out("got out beside " + label)


func _obstacles() -> void:
	await _bump("the island", Vector3(9, -0.12, -51), PI, 7.8)
	await _bump("the pier", Vector3(10, -0.12, -50), PI / 2, 3.7)
	var c := Vector3i(4, -2, -22)
	Save.give({"glass": 20, "copper": 20, "scrap": 10})
	var why := world.base.build("pod", c, 0, Vector3.ZERO, 0.0)
	if why.is_empty():
		await wait(0.2)
		var at := Pieces.center(c)
		await _bump("a base pod", at + Vector3(6, 0.1, 0), PI / 2, 3.3)
	else:
		check(false, "built a base pod for the collision run (%s)" % why)
	await _bump("the Bell Room cave wall", Vector3(25, -32, -55), -PI / 2, 4.0)


func _pool() -> void:
	var c := Vector3i(0, 999, 0)
	for z in range(-24, -17):
		for x in range(4, 10):
			if c.y != 999:
				break
			for level in [-2, -3, -4]:
				var try_cell := Vector3i(x, level, z)
				if not world.base.why_not("pod", try_cell, 0).is_empty() or not world.base.why_not("pod", try_cell + Vector3i.RIGHT, 0).is_empty():
					continue
				var at := Pieces.center(try_cell)
				if world.base._ground_max(at - Vector3.UP * 2.0, 0.95) < at.y - 3.2:
					c = try_cell
					break
	if c.y == 999:
		check(false, "found a pod site with water below")
		return
	Save.give({"glass": 20, "copper": 20, "scrap": 10})
	for off: Vector3i in [Vector3i.ZERO, Vector3i.RIGHT]:
		world.base.build("pod", c + off, 0, Vector3.ZERO, 0.0)
	await wait(0.23)
	me().teleport(Pieces.center(c + Vector3i.RIGHT) + Vector3.UP * 0.08)
	Save.give(Base.price(ShipDock.POOL, c.y))
	var why := world.base.build(ShipDock.POOL, c, 0, Vector3.ZERO, 0.0)
	await wait(0.25)
	pool = world.base.piece_in(Base.key(c, 0))
	check(why.is_empty() and pool != null and pool.kind == ShipDock.POOL, "fitted a round pool inside the pod (%s)" % why)
	if pool == null:
		return
	var water: Variant = world.base.pool_at(pool.at() - Vector3.UP * 0.3)
	check(water is Vector3 and not world.base.is_wet(pool.at() + Vector3.UP * 0.23), "water stays in the opening and the room is dry")
	var lower := ShipDock.released_at(pool)
	await _place_ship(lower - Vector3.UP * 1.18 + Vector3(0.14, 0.0, -0.06), 0.8)
	await wait(1.1)
	press("up")
	var catches := await until(func() -> bool: return ship.berth != Ship.Berth.FREE, 3.0)
	press("up", false)
	check(catches and await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 4.0), "rose through the round opening and was caught")
	if ship.berth != Ship.Berth.HELD:
		return
	await _get_out("stepped dry into the pod beside the moon pool", true)
	check(await _board(), "boarded from the dry room")
	await wait(0.22)
	var id := pool.id
	var no := world.base.take_down(id)
	await wait(0.13)
	check(no.is_empty() and world.base.pieces.has(id) and ship.berth == Ship.Berth.LOWERING, "taking down an occupied pool starts by lowering its ship")
	check(await until(func() -> bool: return not world.base.pieces.has(id), 4.5), "pool is removed after lowering")
	check(ship.berth == Ship.Berth.FREE and ship.fits(ship.global_position), "removal leaves the ship clear of the restored floor")
	await _get_out("passenger can get out after the pool comes down")


func _remove_house() -> void:
	var cell := Vector3i(-1, 0, -18)
	me().teleport(Vector3(-0.63, 1.34, -54))
	await wait(0.22)
	Save.give(Base.price(ShipDock.HOUSE, 0))
	var no := world.base.build(ShipDock.HOUSE, cell, 0, Vector3.ZERO, 0.0)
	await wait(0.23)
	var dock := world.base.piece_in(Base.key(cell, 1))
	check(no.is_empty() and dock != null, "built a second boathouse on the other side of the pier (%s)" % no)
	if dock == null:
		return
	yard._snap(ship, ShipDock.held_at(dock), yard._yaw_of(dock))
	yard._hold(ship, dock)
	var id := dock.id
	no = world.base.take_down(id)
	await wait(0.14)
	check(no.is_empty() and world.base.pieces.has(id) and ship.berth == Ship.Berth.LOWERING, "taking down a boathouse lowers the ship on its ropes")
	check(await until(func() -> bool: return not world.base.pieces.has(id), 4.6) and ship.at_surface(), "the boathouse comes down after the Walnut is afloat")


func _reload() -> void:
	me().teleport(Vector3(0.63, 1.34, -54))
	await wait(0.23)
	yard.order(house.id, "bell")
	await wait(0.23)
	var id := ship.id
	var dock_id := house.id
	world.save_world()
	world.load_world()
	await wait(0.30)
	var loaded: Ship = yard.ships.get(id)
	check(loaded != null and loaded.title == "Little Pip" and loaded.paint == 1 and loaded.items.get("plank") == 2 and loaded.shell and loaded.bright and loaded.roomy and loaded.dock == dock_id and loaded.lamp, "world reload kept position, name, paint, cargo, upgrades, lantern and dock")
	var path := World.world_path(Save.world_slot)
	var read := FileAccess.open(path, FileAccess.READ)
	var old: Dictionary = read.get_var()
	read.close()
	old.erase("walnuts")
	old.pieces = old.pieces.filter(func(row: Array) -> bool: return not ShipDock.is_dock(row[1]))
	var write := FileAccess.open(path, FileAccess.WRITE)
	write.store_var(old)
	write.close()
	world.load_world()
	check(yard.ships.is_empty() and not world.base.pieces.is_empty(), "a world from before ships opens with its old base")


func _acorn() -> void:
	var cell := Vector3i(-1, 0, -17)
	me().teleport(Vector3(-0.6, 1.34, -51))
	await wait(0.3)
	Save.give(Base.price(ShipDock.SLIP, 0))
	var why := world.base.build(ShipDock.SLIP, cell, 0, Vector3.ZERO, 0.0)
	await wait(0.25)
	var slip := world.base.piece_in(Base.key(cell, 1))
	check(why.is_empty() and slip != null and slip.kind == ShipDock.SLIP, "built a boat dock beside the pier (%s)" % why)
	if slip == null:
		return
	check(world.base.why_not("floor", cell, 0) != "" and world.base.why_not("floor", cell + Vector3i.LEFT, 0) == "", "the dock keeps its own water open")
	Save.pack = Ship.KINDS.acorn.cost.duplicate()
	why = yard.buy(slip.id, "build", Shipyard.price(Ship.KINDS.acorn.cost))
	await wait(0.25)
	ship = yard.moored(slip.id)
	check(why.is_empty() and ship != null and ship.kind == Ship.ACORN and Save.pack.is_empty(), "paid for an Acorn (%s)" % why)
	if ship == null:
		return
	check(await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 18.0), "the Acorn is ready")
	var triangles := 0
	for node: Node in ship._body.find_children("*", "MeshInstance3D", true, false):
		var mesh: ArrayMesh = (node as MeshInstance3D).mesh as ArrayMesh
		if mesh != null:
			triangles += mesh.surface_get_array_len(0) / 3
	check(triangles <= 14000, "Acorn model uses %d triangles" % triangles)
	await wait(1.0)
	check(absf(ship.global_position.y - Ocean.height(ship.global_position.x, ship.global_position.z)) < 0.05, "it rises and falls with the waves at the dock")
	face(ship.global_position + Vector3.UP * 0.6)
	await tap("interact")
	check(ship.rider(me().id) == 0 and me()._critter.sitting and not me().under, "boarded and sat down at the stem")
	me().hold("rod")
	await wait(0.2)
	face(ship.global_position + Vector3(-7, 0.2, 2.0))
	check(await cast_to(0.66, 2.0), "cast a line from the helm while it lies still")
	var catch := ""
	for i in 4:
		if me().angler.state != Angler.State.WAIT:
			face(ship.global_position + Vector3(-7, 0.2, 2.0))
			await cast_to(0.66, 4.0)
		catch = await fish_once(70.0)
		if catch == "caught":
			break
	check(catch == "caught" and ship.rider(me().id) == 0, "lands a fish sitting in the boat (%s)" % catch)
	me().angler.cancel()
	await wait(0.3)
	await _afoot(ship)
	await tap("forward")
	check(await until(func() -> bool: return ship.berth == Ship.Berth.FREE, 1.0), "casts off with the forward key")
	var from := ship.global_position
	press("forward")
	await wait(3.0)
	var calm := ship.motion.length()
	press("sprint")
	await wait(2.0)
	var quick := ship.motion.length()
	press("sprint", false)
	press("forward", false)
	check(ship.global_position.distance_to(from) > 12.0 and calm > 6.5 and quick > calm * 1.15, "sails %.1f m/s, %.1f with the run key" % [calm, quick])
	press("down")
	await wait(1.5)
	press("down", false)
	check(absf(ship.global_position.y - Ocean.height(ship.global_position.x, ship.global_position.z)) < 0.05 and not me().under, "a sailing boat never dives")
	await _over_the_side(ship)
	me().teleport(ship.global_position + ship.basis * Vector3(1.7, -0.4, 0))
	await wait(0.3)
	check(await _board(), "climbed back in")
	# From an awkward place: off to the side, the wrong way round.
	yard._snap(ship, ShipDock.released_at(slip) + ShipDock.turn(slip) * Vector3(4.6, 0, 1.4), yard._yaw_of(slip) + 2.2)
	ship.global_position.y = Ocean.height(ship.global_position.x, ship.global_position.z)
	await wait(0.3)
	check(yard.dock_for(ship) == slip, "the boat dock is offered from the side")
	await tap("interact")
	check(await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 18.0), "came in from the side the wrong way round (%v, berth %d)" % [ShipDock.seen_from(slip, ship.global_position), ship.berth])
	await _get_out("stepped onto the walkway from the boat", true)
	check(me().global_position.y > 1.2, "with dry feet on the pier")
	check(await _board(), "back aboard")
	await tap("forward")
	await wait(0.4)
	# By hand: straight in with the bow first.
	yard._snap(ship, ShipDock.released_at(slip) + ShipDock.turn(slip) * Vector3(0.1, 0, 3.4), yard._yaw_of(slip) + PI)
	await wait(4.2)
	press("forward")
	await wait(0.55)
	press("forward", false)
	check(await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 9.0), "drifting in slowly by hand ties up too (%v)" % ShipDock.seen_from(slip, ship.global_position))
	await tap("forward")
	await wait(0.4)
	# The beach: get out onto the sand.
	var beach := Vector3.ZERO
	for z in range(-50, -20):
		var p := Vector3(9, 0, z)
		if world.terrain.height(p.x, p.z) > -0.95:
			beach = p + Vector3(0, 0, -1.0)
			break
	yard._snap(ship, beach, PI)
	press("forward")
	await wait(1.5)
	press("forward", false)
	await wait(0.4)
	check(ship.fits(ship.global_position), "runs softly onto the beach (%v)" % ship.global_position)
	await _get_out("stepped out at the beach")
	check(me().global_position.y > -0.4 and not me().swimming, "and can walk ashore (%v)" % me().global_position)
	# Into the side of the pier at full speed.
	yard._snap(ship, Vector3(-9, 0, -46), -PI / 2)
	me().teleport(ship.global_position + Vector3(0.2, -0.4, 1.4))
	await wait(0.3)
	check(await _board(), "boarded from the water")
	press("forward")
	press("sprint")
	await wait(3.0)
	press("sprint", false)
	press("forward", false)
	check(ship.fits(ship.global_position) and ship.global_position.x < -0.8 and ship.scuffed, "bumps softly into the pier (%v)" % ship.global_position)
	await _get_out("climbed from the boat straight onto the pier", true)
	var was := ship.global_position
	var other := yard._new_ship(yard._next_id, Vector3(40, -0.1, -90), 0.0)
	check(other.kind == Ship.WALNUT and other.title == "Walnut", "a ship without a kind is a Walnut, as in older worlds")
	world.save_world()
	world.load_world()
	await wait(0.3)
	var kinds := {}
	for s: Ship in yard.ships.values():
		kinds[s.kind] = s
	check(kinds.has(Ship.ACORN) and kinds.has(Ship.WALNUT) and kinds[Ship.ACORN].global_position.distance_to(was) < 0.5, "both ships come back from the save as what they are")
	ship = kinds[Ship.ACORN]
	slip = yard.dock_piece(ship.home)
	me().teleport(Vector3(-0.6, 1.34, -51))
	await wait(0.3)
	yard.order(slip.id, "bell")
	await wait(0.3)
	check(ship.berth == Ship.Berth.HELD, "the bell brings the boat back to its dock")
	var no := world.base.take_down(slip.id)
	await wait(0.3)
	check(no.is_empty() and not world.base.pieces.has(slip.id) and ship.berth == Ship.Berth.FREE, "taking the dock down leaves the boat afloat")


## Up from the bench, round the deck, a fish from where we stand, and back to the stem.
func _afoot(ship: Ship) -> void:
	var low := me().camera.global_position.y - ship.global_position.y
	await tap("up")
	await wait(0.5)
	check(me().deck.up and ship.rider(me().id) == 0 and not me()._critter.sitting, "Space stands us up")
	check(me().camera.global_position.y - ship.global_position.y > low + 0.2, "and we see from higher up")
	me().yaw = ship.rotation.y
	press("forward")
	await wait(1.2)
	press("forward", false)
	var at := me().deck.at
	check(at.z < -0.6 and at.z >= AcornModel.DECK.x - 0.01 and ship.berth == Ship.Berth.HELD, "walked to the bow (%v), and the boat stayed tied" % at)
	var inside := true
	for way: String in ["left", "back", "right", "forward", "left"]:
		press(way)
		press("sprint", way == "back")
		for i in 24:
			await get_tree().physics_frame
			at = me().deck.at
			inside = inside and absf(at.x) < AcornModel.deck_half(at.z, at.y) and at.y > 0.05 and at.y < 0.45
		press(way, false)
	press("sprint", false)
	check(inside and me().deck.up, "running into the boards all round keeps us in the boat")
	check(me().global_position.distance_to(ship.deck_pose(me().deck.at).origin) < 0.02, "our feet go where the boat goes")
	me().hold("rod")
	await wait(0.3)
	var catch := ""
	for i in 4:
		if me().angler.state != Angler.State.WAIT:
			face(ship.global_position + Vector3(-7, 0.2, 2.0))
			await cast_to(0.66, 4.0)
		catch = await fish_once(70.0)
		if catch == "caught":
			break
	check(catch == "caught" and me().deck.up, "lands a fish standing up (%s)" % catch)
	me().angler.cancel()
	await wait(0.4)
	face(ship.deck_pose(Vector3(0, 0.44, 0.98)).origin)
	await wait(0.1)
	check(me().hands.prompt == "E  Steer", "looking at the stem offers to steer (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(not me().deck.up and ship.rider(me().id) == 0 and me()._critter.sitting, "sat down at the stem again")


## A run, a hop, and into the sea.
func _over_the_side(ship: Ship) -> void:
	await tap("up")
	await wait(0.4)
	me().yaw = ship.rotation.y + PI * 0.5
	press("forward")
	press("sprint")
	for i in 6:
		await tap("up")
		await wait(0.35)
		if yard.aboard(me().id) == null:
			break
	press("forward", false)
	press("sprint", false)
	check(yard.aboard(me().id) == null and not me().deck.up and ship.crew[0] == 0, "hopped over the side")
	check(await until(func() -> bool: return me().swimming, 3.0), "and into the water")


## The boat's reason to be: sail up to every island and step ashore.
func _islands() -> void:
	ship = null
	for s: Ship in yard.ships.values():
		if s.kind == Ship.ACORN:
			ship = s
	check(world.isles.sites.size() == 5, "five islands in this world")
	for site: IsleSite in world.isles.sites.values():
		var middle := Vector3(site.center.x, 0, site.center.y)
		var from := Vector3.INF
		for i in 16:
			var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
			var at := middle + out * 46.0
			if Vector2(at.x, at.z).length() < SeaMap.EDGE - 5.0 and world.terrain.height(at.x, at.z) < -2.5 and ship.fits(at, atan2(out.x, out.z)):
				from = at
				break
		if not from.is_finite():
			check(false, "open water off island %d" % site.index)
			continue
		var to := middle - from
		if ship.rider(me().id) >= 0:
			yard._clear_seat(ship, me().id)
		yard._snap(ship, from, atan2(-to.x, -to.z))
		me().teleport(from + Vector3(0.2, -0.4, 1.4))
		await wait(0.4)
		if not await _board():
			check(false, "boarded off island %d" % site.index)
			continue
		press("forward")
		press("sprint")
		await wait(5.5)
		press("sprint", false)
		press("forward", false)
		await wait(0.6)
		await _get_out("landed at island %d (%v)" % [site.index, ship.global_position])
		var feet := me().global_position
		check(not me().swimming and feet.y > -0.75 and feet.distance_to(middle) < 34.0, "ashore on island %d, %.1f m from its middle at %.2f m" % [site.index, feet.distance_to(middle), feet.y])


func _mark(stage: String) -> void:
	var file := FileAccess.open(sync.path_join(stage), FileAccess.WRITE)
	file.store_string(stage)


func _seen(stage: String) -> bool:
	return FileAccess.file_exists(sync.path_join(stage))


func _network() -> void:
	Save.player_name = role.capitalize()
	if role == "host":
		await _network_host()
		return
	if not await until(func() -> bool: return _seen("ready" if role == "driver" else "driver_ready"), 24.0):
		check(false, "found the host and the Walnut")
		return
	if role == "rider":
		await wait(0.45)
	check(Net.join("127.0.0.1:%d" % port) == "", "guest can join the host")
	if not await until(func() -> bool: return Net.active and yard.ships.size() == 1 and me() != null, 14.0):
		check(false, "late joiner receives the Walnut")
		return
	ship = yard.ships.values()[0]
	check(Shipyard.supported() and yard.dock_piece(ship.home) != null, "joiner got the ship and its dock")
	var boarding := Vector3(0.65, 1.34, -54) if role == "driver" else ship.global_position + Vector3(0, -0.36, 1.55)
	me().teleport(boarding)
	await wait(0.35)
	yard.order(ship.id, "board")
	var seat := 0 if role == "driver" else 1
	check(await until(func() -> bool: return ship.rider(me().id) == seat, 3.0), "%s gets seat %d" % [role, seat + 1])
	if role == "driver":
		await wait(0.23)
		yard.order(ship.id, "launch")
		check(await until(func() -> bool: return ship.berth == Ship.Berth.FREE, 5.0), "guest lowers from the pier")
		press("forward")
		await wait(1.1)
		press("forward", false)
		await wait(0.80)
		await until(func() -> bool: return yard._send_left < 0.026 and yard._send_left > 0.0, 0.6)
		ship.sent += 1
		yard._sail.rpc_id(1, ship.id, ship.lease, ship.sent, ship.global_position + Vector3(30, 0, 0), ship.rotation.y, false)
		_mark("driver_ready")
		check(await until(func() -> bool: return _seen("late_boarded") and ship.crew[1] > 0, 19.0), "driver sees the late guest in the cabin")
		var at := ship.global_position
		press("forward")
		await wait(1.2)
		press("forward", false)
		check(ship.global_position.distance_to(at) > 3.0, "guest steers locally over the network")
		press("down")
		await wait(2.2)
		press("down", false)
		check(ship.global_position.y < at.y - 3.0 and not me().under, "guest drives and dives with cabin air")
		_mark("driver_dove")
		await until(func() -> bool: return _seen("observed"), 6.0)
		Net.leave()
		_mark("driver_left")
	else:
		await wait(0.25)
		_mark("late_boarded")
		press("forward")
		var error := 0.0
		var began := ship.global_position
		var deadline := Time.get_ticks_msec() + 13000
		while not _seen("driver_dove") and Net.active and ship.rider(me().id) >= 0 and Time.get_ticks_msec() < deadline:
			error = maxf(error, me().global_position.distance_to(ship.seat_pose(seat).origin))
			if _seen("observed"):
				break
			await get_tree().physics_frame
		press("forward", false)
		check(error < 0.35 and ship.global_position.distance_to(began) > 3.0, "late passenger follows ship motion in its own seat (%.3f m off)" % error)
		check(await until(func() -> bool: return ship.crew[0] == 0 and _seen("driver_left"), 10.0), "passenger sees the disconnected helm clear")
		yard.order(ship.id, "helm")
		check(await until(func() -> bool: return ship.crew[0] == me().id, 3.0), "remaining passenger can take the freed helm")
		_mark("new_helm")
		await _get_out("passenger disembarks over the network")
		_mark("guest_out")
		check(await until(func() -> bool: return _seen("host_helm") and ship.crew[0] == 1, 9.0), "guest sees the host at the helm")
		me().teleport(ship.global_position + Vector3(0, -0.36, 1.55))
		await wait(0.4)
		yard.order(ship.id, "board")
		check(await until(func() -> bool: return ship.crew[1] == me().id, 3.5), "guest boards again as a passenger")
		_mark("rider_back")
		await until(func() -> bool: return _seen("host_saw_rider"), 5.0)
		await _crew_afoot()
		Net.leave()
		_mark("passenger_left")


const SECOND := 77
const AT_SEA := Vector3(16, 0, -78)


## The guest's side: gets into an Acorn, sees the captain up, takes the stem, gets up too.
func _crew_afoot() -> void:
	check(await until(func() -> bool: return yard.ships.has(SECOND) and _seen("captain_aboard"), 9.0), "guest sees the sailing boat")
	var boat: Ship = yard.ships.get(SECOND)
	if boat == null:
		return
	yard.order(ship.id, "leave")
	await wait(0.4)
	me().teleport(boat.global_position + Vector3(1.6, -0.4, 0.2))
	await wait(0.4)
	yard.order(boat.id, "board")
	check(await until(func() -> bool: return boat.rider(me().id) == 1, 3.5), "guest boards the Acorn")
	_mark("crew_aboard")
	var captain: Player = world.players[1]
	check(await until(func() -> bool: return captain.deck.up and _seen("captain_up"), 6.0), "guest sees the captain get up")
	await wait(0.6)
	check(captain.deck.at.z < -0.5 and captain.global_position.distance_to(boat.deck_pose(captain.deck.at).origin) < 0.25, "and walk to the bow of the boat (%v)" % captain.deck.at)
	me().take_bench(boat, 0)
	check(await until(func() -> bool: return boat.crew[0] == me().id and boat.crew[1] == 1, 3.0), "guest takes the stem while the captain is up")
	var from := boat.global_position
	press("forward")
	await wait(1.5)
	press("forward", false)
	check(boat.global_position.distance_to(from) > 2.0, "and sails")
	_mark("took_stem")
	await tap("up")
	await wait(0.4)
	press("right")
	await wait(0.6)
	press("right", false)
	check(me().deck.up and absf(me().deck.at.x) > 0.2, "guest is up and about too")
	_mark("crew_up")
	await until(func() -> bool: return _seen("saw_crew_up"), 6.0)


func _captain_afoot(rider: int) -> Ship:
	var boat := yard._new_ship(SECOND, Vector3(AT_SEA.x, Ocean.height(AT_SEA.x, AT_SEA.z), AT_SEA.z), 0.0, Ship.ACORN)
	boat.look_finished()
	yard._publish(boat)
	yard.order(ship.id, "leave")
	await wait(0.4)
	me().teleport(boat.global_position + Vector3(-1.6, -0.4, 0.2))
	await wait(0.4)
	yard.order(boat.id, "board")
	check(await until(func() -> bool: return boat.crew[0] == 1, 3.0), "host boards the Acorn")
	_mark("captain_aboard")
	check(await until(func() -> bool: return boat.crew[1] == rider and _seen("crew_aboard"), 14.0), "with the guest as crew")
	yard.order(boat.id, "sit", {"seat": 1})
	await wait(0.3)
	check(boat.crew[0] == 1 and boat.crew[1] == rider, "nobody is pushed off their bench")
	me().yaw = boat.rotation.y
	await tap("up")
	press("forward")
	await wait(1.1)
	press("forward", false)
	_mark("captain_up")
	check(await until(func() -> bool: return boat.crew[0] == rider and _seen("took_stem"), 10.0), "the crew took over the stem")
	# The guest now steers, so the boat moves when its packets arrive: give the deck a frame or two to catch up.
	check(await until(func() -> bool: return me().deck.up and me().global_position.distance_to(boat.deck_pose(me().deck.at).origin) < 0.05, 0.5),
		"the captain still stands at the bow of the moving boat")
	var crew: Player = world.players[rider]
	check(await until(func() -> bool: return crew.deck.up and _seen("crew_up"), 8.0), "host sees the crew get up")
	await wait(0.4)
	check(not crew._critter.sitting and crew.global_position.distance_to(boat.deck_pose(crew.deck.at).origin) < 0.3, "standing where they stand (%v)" % crew.deck.at)
	_mark("saw_crew_up")
	return boat


func _network_host() -> void:
	check(Net.host({"port": port, "rules": {"free_building": true, "scary": false}}) == "", "network host starts")
	world.lurker.set_physics_process(false)
	await wait(0.25)
	if not await _build(true):
		return
	_mark("ready")
	check(await until(func() -> bool: return _seen("driver_ready") and Net.roster.size() == 2 and ship.crew[0] > 0, 16.0), "host and one guest share the helm state")
	await wait(0.15)
	check(ship.global_position.distance_to(ShipDock.released_at(house)) < 8.0, "host rejects a helm update that jumps 30 m")
	check(await until(func() -> bool: return _seen("late_boarded") and ship.crew[0] > 0 and ship.crew[1] > 0, 26.0), "host keeps exactly one helm and a passenger after a late join")
	if ship.crew[0] == 0 or ship.crew[1] == 0:
		return
	var pilot := ship.crew[0]
	var rider := ship.crew[1]
	check(pilot != rider and Net.roster.size() == 3, "three separate peers share the ship world")
	check(await until(func() -> bool: return ship.pedalling.has(rider), 6.0), "passenger pedalling reaches the host")
	check(ship.top_speed() > Ship.BASE_SPEED, "a friend adds thrust")
	check(await until(func() -> bool: return _seen("driver_dove") and ship.global_position.y < -2.7, 12.0), "host accepts the distant driver's dive")
	_mark("observed")
	check(await until(func() -> bool: return not Net.roster.has(pilot) and _seen("new_helm"), 13.0), "host grants a new helm after a disconnect")
	check(await until(func() -> bool: return _seen("guest_out") and not ship.occupied(), 8.0), "the empty ship remains in the world")
	me().teleport(ship.global_position + Vector3(0, -0.3, 1.48))
	await wait(0.30)
	check(await _board(), "host can board the boat the guests left at sea")
	_mark("host_helm")
	check(await until(func() -> bool: return _seen("rider_back") and ship.crew[1] == rider, 12.0), "host sees the guest aboard again")
	_mark("host_saw_rider")
	ship = await _captain_afoot(rider)
	check(await until(func() -> bool: return _seen("passenger_left") and ship.crew[0] == 0 and ship.rider(1) == 1, 8.0), "passenger disconnect clears its seat and leaves the captain aboard")
	Net.leave()


func _compat() -> void:
	Save.player_name = "New game"
	if role == "compat-host":
		check(Net.host({"port": port, "rules": {"free_building": true}}) == "", "new host opens a version 5 world")
		await wait(0.3)
		if not await _build(true):
			return
		_mark("ready")
		check(await until(func() -> bool: return _seen("old-guest-joined") and Net.roster.size() == 2, 16.0), "0.4.1 guest joined while the Walnut is built")
		var c := Vector3i(1, 0, -17)
		check(world.base.build("floor", c, 0, Vector3.ZERO, 0.0).is_empty(), "shared a normal floor with 0.4.1")
		check(await until(func() -> bool: return _seen("old-guest-done"), 9.0), "0.4.1 guest still receives ordinary pieces")
	else:
		check(await until(func() -> bool: return _seen("ready"), 15.0), "0.4.1 host is listening")
		check(Net.join("127.0.0.1:%d" % port) == "", "new guest opens a connection to 0.4.1")
		var c := Vector3i(1, 0, -17)
		check(await until(func() -> bool: return Net.active and world.base.kind_in(Base.key(c, 0)) == "floor", 13.0), "new guest sees 0.4.1's base")
		check(not Shipyard.supported() and yard.ships.is_empty() and world.base.why_not(ShipDock.HOUSE, HOUSE_CELL, HOUSE_DIR).contains("newer host"), "old host leaves the ship feature unavailable")
		_mark("new-guest-done")
	Net.leave()
