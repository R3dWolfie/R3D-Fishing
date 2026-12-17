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
	await _obstacles()
	await _pool()
	await _remove_house()
	await _reload()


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
		check(yard.buy(house.id, "build", Shipyard.BUILD_COST) == "Not enough materials", "building a Walnut checks the pack")
		Save.pack = Shipyard.BUILD_COST.duplicate()
	why = yard.buy(house.id, "build", Shipyard.price(Shipyard.BUILD_COST))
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
	check(yard._power(house.id, 0.5) == 0.0, "dock works with no power class or service")
	var power: Object = yard._power_source
	yard._power_source = TestPower
	check(is_equal_approx(yard._power(house.id, 0.5), 0.5), "optional Power.take gives the lift a share of available power")
	ship.jar = 0.25
	await wait(0.40)
	check(ship.jar > 0.39, "a powered cradle fills the lantern jar")
	yard._power_source = power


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
	press("back")
	await wait(2.0)
	press("back", false)
	check(ship.global_position.distance_to(at) > 2.6 and ship.at_surface(), "pedalled out of the boathouse and floated")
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
	yard.order(ship.id, "launch")
	await until(func() -> bool: return ship.berth == Ship.Berth.FREE, 4.0)
	press("back")
	await wait(1.45)
	press("back", false)
	await wait(2.8)
	press("forward")
	await until(func() -> bool: return ship.global_position.distance_to(ShipDock.released_at(house)) < 1.1, 3.0)
	press("forward", false)
	var held := await until(func() -> bool:
		if ship.berth != Ship.Berth.FREE:
			return ship.berth == Ship.Berth.HELD
		press("forward", ship.global_position.distance_to(ShipDock.released_at(house)) > 0.6 and ship.motion.length() < 0.5)
		return false, 5.5)
	press("forward", false)
	check(held and not ship.scuffed, "the surface cradle catches a slow approach and lifts it (%v)" % ship.global_position)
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
	check(Net.join("127.0.0.1:%d" % port) == "", "guest can join the protocol 5 host")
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
		press("back")
		await wait(1.35)
		press("back", false)
		await wait(0.80)
		await until(func() -> bool: return yard._send_left < 0.026 and yard._send_left > 0.0, 0.6)
		ship.sent += 1
		yard._sail.rpc_id(1, ship.id, ship.lease, ship.sent, ship.global_position + Vector3(30, 0, 0), ship.rotation.y, false)
		_mark("driver_ready")
		check(await until(func() -> bool: return _seen("late_boarded") and ship.crew[1] > 0, 19.0), "driver sees the late guest in the cabin")
		var at := ship.global_position
		press("back")
		await wait(2.1)
		press("back", false)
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
		Net.leave()
		_mark("passenger_left")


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
	check(await until(func() -> bool: return _seen("passenger_left") and ship.crew[1] == 0 and ship.crew[0] == 1, 8.0), "passenger disconnect clears its seat and keeps the current helm")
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
