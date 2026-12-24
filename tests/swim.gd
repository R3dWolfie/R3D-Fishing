extends Bot
## tools/test.sh swim

const POOL := Vector3(14.0, -4.0, -58.0)
const PORT := 24715
var role := "solo"
var sync := ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	if role == "solo":
		Net.play_solo()
		_rules()
		await _solo()
	elif role == "host":
		Save.player_name = "Dive Host"
		check(Net.host({"port": coop_port(PORT)}).is_empty(), "host opens ENet")
		_rules()
		await _host()
	else:
		Save.player_name = "Dive Guest"
		await _guest()
	finish()


func _rules() -> void:
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("thirst", 0.0)
	Net.set_rule("free_ideas", true)
	world.lurker.set_physics_process(false)


func _equip() -> void:
	for gear: String in DiveGear.TOOLS:
		Save.give({gear: 1})


func _solo() -> void:
	await wait(0.28)
	var starting_pack := Save.profile()
	var legacy := starting_pack.duplicate(true)
	legacy.erase("dive_gear")
	legacy.pack = {"wood": 5}
	Save._take_in(legacy)
	check(Save.dive_gear == DiveGear.tidy({}) and Save.count("wood") == 5, "old packs keep materials and start with tidy dive defaults")
	Save._take_in(starting_pack)
	me().teleport(POOL)
	me().yaw = 0.0
	me().pitch = 0.0
	press("forward")
	await wait(1.60)
	var plain := me().velocity.length()
	press("forward", false)
	var oxygen := me().oxygen
	await wait(2.0)
	var spent := oxygen - me().oxygen
	check(plain > 3.2 and plain < 3.7 and spent > 2.0 and spent < 2.7, "bare swimming %.2f m/s and %.2f air in 2 s" % [plain, spent])
	var fog := world.mood.env.fog_density
	await _make_kit()
	me().teleport(POOL)
	_equip()
	await wait(0.2)
	var clear := world.mood.env.fog_density
	check(clear > 0.0 and clear < fog * 0.65, "mask changes fog density %.4f to %.4f" % [fog, clear])
	main.hud.panels.open("pack")
	await wait(0.10)
	var pack: Control = main.hud.panels.get_child(0).get_child(0)
	check(pack.size.x <= 901 and pack.size.y <= 601, "full diving tool row fits the 900 × 600 pack (%v)" % pack.size)
	main.hud.panels.close()
	await wait(0.04)
	me().hold("dive_mask")
	await tap("reel")
	check(not me().dive.worn & DiveGear.MASK, "click stows goggles from the tool row")
	await tap("reel")
	check(me().dive.worn & DiveGear.MASK != 0, "click wears goggles again")
	me().hold("head_lamp")
	await tap("lamp")
	check(me().lamp and me().dive.worn & DiveGear.HEAD_LAMP and me()._lamp.position.y > 0.0, "F lights the head lamp while the suit stays worn")
	me().hold("rod")
	await wait(0.05)
	check(me().dive.worn & DiveGear.SUIT != 0 and DiveView.looking_at_watch(me()) == false, "glow suit stays on with a rod")
	me().pitch = -1.05
	check(DiveView.looking_at_watch(me()), "looking down brings up the wrist watch")
	me().pitch = 0.0
	await _snorkel()
	await _moves()
	await _scooter(plain)
	await _belt()
	await _bottle_coral()
	await _ring()
	await _line()
	await _rooms()
	await _cave_line()
	await _bell()
	await _board()
	await _falls()
	var before := Save.dive_gear.duplicate(true)
	Save.store(false)
	Save.dive_gear = {}
	Save.load_file()
	check(Save.dive_gear == before and Save.tools.has("sea_scooter"), "equipment, spring and ring shape survive the player save")


func _recipe(id: String) -> int:
	return Items.RECIPES.find_custom(func(r: Dictionary) -> bool: return r.gives == id)


func _make_kit() -> void:
	var at := Vector3(0.0, Scenery.DECK, -36.5)
	world.base._add(62, "workbench", Vector3i.ZERO, 0, at, 0.0, {}, false)
	world.base._add(63, "sewing", Vector3i.ZERO, 0, at + Vector3.BACK * 3.0, 0.0, {}, false)
	world.base._add(64, "printer", Vector3i.ZERO, 0, at - Vector3.BACK * 3.0, 0.0, {}, false)
	Save.give({"glass": 8, "fibre": 12, "copper": 8, "filament": 2, "rope": 1, "crystal": 1})
	var cost := Save.count("glass")
	me().teleport(at + Vector3.BACK * 1.55)
	await wait(0.15)
	face(at + Vector3.UP * 0.68)
	await tap("interact")
	check(main.hud.panels.kind == "workbench", "E opens the existing workbench menu")
	main.hud.panels.close()
	var mask := _recipe("dive_mask")
	check(world.base.craft(mask, 1, 62).is_empty() and Save.tools.has("dive_mask") and Save.count("glass") == cost - 2, "workbench charges the recipe and makes the mask")
	var suit := _recipe("glow_suit")
	var watch := _recipe("dive_watch")
	check(world.base.queue_up(63, suit, 1).is_empty() and world.base.queue_up(64, watch, 1).is_empty(), "sewing table and printer accept suit and watch jobs")
	world.base._advance(world.base.pieces[63], 28.0)
	world.base._advance(world.base.pieces[64], 28.0)
	world.base.ask(63, "collect", {"items": {"glow_suit": 1}})
	me().teleport(at + Vector3(0.0, 0.04, -1.5))
	world.base.ask(64, "collect", {"items": {"dive_watch": 1}})
	check(Save.tools.has("glow_suit") and Save.tools.has("dive_watch"), "the sewing and printer output trays give the finished tools")


func _snorkel() -> void:
	me().teleport(Vector3(2.3, -1.74, -48.0))
	me().oxygen = 17.0
	me().pitch = 0.0
	press("down")
	await wait(0.15)
	press("down", false)
	var renewed := me().oxygen
	check(me().under and renewed > 17.0, "snorkel breathes while eyes are under water beside the pier (%.2f air)" % renewed)
	me().teleport(Vector3(0.0, -2.75, -48.0))
	me().oxygen = 25.0
	await wait(0.43)
	check(me().under and me().oxygen < 25.0 and not me().dive.snorkels(), "snorkel stays closed deep under the pier")


func _moves() -> void:
	me().teleport(POOL)
	me().hold("rod")
	me().yaw = -PI * 0.5
	me().pitch = 0.0
	press("forward")
	await wait(0.75)
	await tap("sprint")
	await wait(DiveMotion.BEAT - 0.05)
	await tap("sprint")
	var faster := me().velocity.length()
	check(me().dive.bubbles_until > Clock.now and faster > 5.8, "on-beat kick gives bubbles and %.2f m/s" % faster)
	press("forward", false)
	press("right")
	await tap("down")
	check(me().dive.roll_left > 0.31 and me().dive.roll > 0.0, "crouch and right start a roll")
	press("right", false)
	me().teleport(Vector3(11, -4.2, -53))
	me().pitch = 0.90
	press("up")
	press("forward")
	var breach := await until(func() -> bool: return not me().swimming and me().global_position.y > -0.1, 3.0)
	press("up", false)
	press("forward", false)
	check(breach, "a fast rise breaks the surface")
	me().teleport(Vector3(1.25, Scenery.DECK + 0.05, -52))
	me().yaw = -PI * 0.5
	me().pitch = -0.97
	await wait(0.10)
	press("forward")
	var diving := await until(func() -> bool: return me().dive.dive_entry > 0.0, 2.1)
	press("forward", false)
	check(diving and me().velocity.y < -5.0, "aiming down off the pier gives a quiet, deeper entry")


func _scooter(plain: float) -> void:
	me().teleport(POOL)
	me().hold("sea_scooter")
	me().pitch = 0.0
	me().yaw = 0.0
	Save.dive_gear.spring = 18.0
	press("reel")
	await wait(1.38)
	var speed := me().velocity.length()
	check(me().dive.motor and speed >= plain * 2.4 and Save.dive_gear.spring < 17.0, "scooter %.2f m/s, %.2f s left after a 1.38 s run" % [speed, Save.dive_gear.spring])
	me().yaw = PI * 0.46
	await wait(0.62)
	check(me().velocity.x < -6.0, "the scooter follows look direction")
	press("reel", false)
	await wait(0.9)
	var before: float = Save.dive_gear.spring
	await tap("turn")
	await wait(0.32)
	await tap("turn")
	check(Save.dive_gear.spring > before + 20.0, "two R turns wind the spring")
	var stand := Vector3(0.0, Scenery.DECK, -46.0)
	me().teleport(stand + Vector3(0.0, 0.03, 2.0))
	Save.give({"hammer": 1})
	Save.give(Base.price("scooter_stand", 0))
	me().hands.builder.choose("scooter_stand")
	face(stand)
	await wait(0.15)
	await tap("reel")
	var placed: Base.Piece
	for piece: Base.Piece in world.diving.stations.values():
		if piece.kind == "scooter_stand":
			placed = piece
	check(placed != null, "the hammer places a scooter stand on the pier (%s)" % me().hands.builder.why)
	if placed == null:
		return
	me().hold("sea_scooter")
	Save.dive_gear.spring = 1.0
	await wait(0.15)
	face(placed.pos + Vector3.UP * 0.76)
	press("interact")
	await wait(0.92)
	press("interact", false)
	check(Save.dive_gear.spring >= 4.0, "holding E at the stand winds the scooter on the pier")


func _belt() -> void:
	var xz := Vector3(12, 0, -46)
	var floor_y := world.terrain.height(xz.x, xz.z)
	me().teleport(Vector3(xz.x, floor_y + 3.75, xz.z))
	me().hold("weight_belt")
	await wait(0.1)
	await tap("reel")
	await wait(0.56)
	var sink := me().velocity.y
	check(me().dive.weighted and sink < -2.4, "filled belt sinks at %.2f m/s" % -sink)
	check(await until(func() -> bool: return me().is_on_floor(), 2.0), "the belt reaches the sea floor")
	await tap("up")
	check(me().velocity.y > 1.5, "the belt makes a slow moon jump at %.2f m/s" % me().velocity.y)
	await wait(0.30)
	await tap("reel")
	await wait(0.46)
	check(not me().dive.weighted and me().velocity.y > 2.0, "empty belt rises at %.2f m/s" % me().velocity.y)


func _bottle_coral() -> void:
	me().teleport(POOL)
	Save.give({"air_bottle": 2})
	me().hold_item("air_bottle")
	me().oxygen = 8.0
	await wait(0.15)
	await tap("reel")
	check(Save.count("air_bottle") == 1 and me().oxygen > 29.0, "one bottle gives about 22 seconds and leaves the spare")
	me().teleport(world.diving.sites[0] - Vector3.UP * Player.EYE)
	me().oxygen = 6.0
	Clock.now += DiveWorld.CORAL_PERIOD - fposmod(Clock.now, DiveWorld.CORAL_PERIOD) + 0.2
	await wait(0.74)
	check(me().oxygen > 10.0, "bubbling coral gives air within reach")


func _ring() -> void:
	me().teleport(Vector3(9.0, -0.93, -54.0))
	me().hold("swim_ring")
	await wait(0.14)
	await tap("reel")
	check(me().dive.ring == 1, "ring floats as a duck at the surface")
	var shapes := [me().dive.ring]
	for i in 3:
		await tap("pick_piece")
		shapes.append(me().dive.ring)
	check(shapes == [1, 2, 3, 4], "right click cycles duck, frog, seal and swan")
	await wait(0.57)
	me().hold("rod")
	me().yaw = -PI * 0.5
	me().pitch = -0.08
	check(await cast_to(0.44, 3.0), "casts a real fishing line from the swim ring")
	me().angler.cancel()
	await tap("down")
	check(me().dive.ring == 0, "dive slips out of the ring")


func _line() -> void:
	me().teleport(Vector3(0.0, Scenery.DECK + 0.04, -57.0))
	me().hold("home_line")
	me().pitch = -1.04
	await wait(0.13)
	await tap("reel")
	check(me().dive.line.attached(), "click clips a line to the pier")
	if not me().dive.line.attached():
		return
	var at := me().dive.line.anchor()
	me().oxygen = Save.tank_seconds() * 0.49
	me().under = true
	me().dive.after_move()
	check(me().dive.line.tugged, "home line tugs once around half air")
	face(at)
	await tap("interact")
	check(not me().dive.line.attached(), "E reels the line in at its clip")


func _rooms() -> void:
	var cell := Vector3i(2, -2, -23)
	var at := Pieces.center(cell)
	world.base._add(81, "hatch", cell, 0, Vector3.ZERO, 0.0, {}, false)
	world.base._add(82, "pod", cell, 0, Vector3.ZERO, 0.0, {}, false)
	me().teleport(at + Vector3(1.05, 0.05, 0.0))
	me().oxygen = 15.0
	await wait(0.65)
	check(not me().under and me().oxygen > 28.0 and me().depth > 1.0, "with the whole kit a submerged pod still gives dry air")
	me().teleport(at + Vector3(0.0, -1.87, 0.0))
	me().oxygen = 20.0
	await wait(0.10)
	check(me().under and me().dive.snorkels(), "the snorkel reaches air in a pod's moon pool")
	var cave := Vector3.INF
	for run: PackedVector3Array in world.caves.runs:
		for point: Vector3 in run:
			if point.y < -3.0 and world.base.is_wet(point) and world.caves.is_inside(point) and world.cover_at(point) > 0.55:
				cave = point
				break
		if cave.is_finite():
			break
	check(cave.is_finite(), "found a submerged cave passage")
	if cave.is_finite():
		me().teleport(cave - Vector3.UP * Player.EYE)
		me().oxygen = 23.0
		me().hold("sea_scooter")
		await wait(0.23)
		check(me().under and not me().dive.snorkels() and world.mood.mask_clarity and me().oxygen < 23.0, "goggles improve sight in a cave without extending snorkel reach")


func _cave_line() -> void:
	var cell := Vector3i(4, 0, 4)
	var slab := Pieces.center(cell)
	world.base._add(83, "floor", cell, 0, Vector3.ZERO, 0.0, {}, false)
	me().teleport(slab + Vector3(0.56, 0.05, 0.58))
	me().hold("home_line")
	await wait(0.14)
	face(slab + Vector3(-0.26, 0.02, 0.0))
	await tap("reel")
	if not me().dive.line.attached():
		check(false, "the line clips to a floor at the cave pool")
		return
	var tank := Save.tank_level
	Save.tank_level = 2
	me().oxygen = Save.tank_seconds()
	var route: PackedVector3Array = world.caves.runs[1]
	var through := true
	for point: Vector3 in route.slice(0, 4):
		if not await swim_to(point, 2.05, 7.0):
			through = false
			break
	var trail := me().dive.line.route
	check(through and me().dive.line.attached() and trail.size() >= 2 and world.caves.is_inside(me().eye()),
		"the line keeps %d bends while following the cave pool route" % trail.size())
	me().dive.line.clear()
	Save.tank_level = tank
	me().oxygen = Save.tank_seconds()


func _bell() -> void:
	var at := Vector3(14, world.terrain.height(14, -58), -58)
	world.base._add(72, "air_bell", Vector3i.ZERO, 0, at, 0.0, {"air": 50.0}, false)
	me().teleport(at + Vector3(0, 0.35, -2.05))
	me().hold("rod")
	me().oxygen = 10.0
	await wait(0.15)
	face(at + Vector3(0, 1.25, 0.0))
	await tap("interact")
	await wait(0.92)
	var air := DiveWorld.air_left(world.base.pieces[72])
	check(me().dive.bell == 72 and me().oxygen > 10.0 and air < 50.0, "E rests in the bell and shares %.1f air from its supply" % (50.0 - air))
	await tap("interact")
	await wait(1.1)
	check(me().dive.bell == 0 and DiveWorld.air_left(world.base.pieces[72]) > air, "leaving the bench lets the bell fill again")
	world.save_world()
	world.load_world()
	check(world.diving.stations.has(72) and DiveWorld.air_left(world.base.pieces[72]) > 0.0, "world saves the air bell and its remaining air")
	var piece: Base.Piece = world.base.pieces[72]
	world.base.power.step(1.0, Clock.now, false)
	var grid: Power.Grid = world.base.power._grid_of.get(piece.id)
	if grid != null:
		var unpowered := DiveWorld.air_left(piece)
		grid.spare = 4.0
		world.diving.fill(0.5)
		check(DiveWorld.air_left(piece) - unpowered > 2.0 and grid.spare < 3.0, "bell turns sparks from its grid into more air")
	else:
		check(false, "the bell has a spark connection")
	var pump := Base.Piece.new()
	pump.kind = "garden_pump"
	pump.pos = piece.pos + Vector3(0.0, 4.0, 2.0)
	check(world.base.power._wants(pump, Power.KINDS.garden_pump, Power.Grid.new()), "a nearby bell calls for the garden pump even without plants")


func _board() -> void:
	me().teleport(Vector3(0.67, 1.34, -54))
	var cell := Vector3i(1, 0, -18)
	Save.give(Base.price("boat_dock", cell.y))
	var why := world.base.build("boat_dock", cell, 2, Vector3.ZERO, 0.0)
	await wait(0.22)
	var dock := world.base.piece_in(Base.key(cell, 1))
	if dock == null:
		check(false, "can build an Acorn dock with dive gear (%s)" % why)
		return
	Save.give(Ship.KINDS.acorn.cost)
	world.shipyard.buy(dock.id, "build", Shipyard.price(Ship.KINDS.acorn.cost))
	await wait(0.21)
	var ship := world.shipyard.moored(dock.id)
	if ship == null:
		check(false, "Acorn exists for boarding")
		return
	ship.build_left = 0.12
	await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 1.2)
	me().teleport(ship.global_position + Vector3(0, 1.2, 1.9))
	me().hold("sea_scooter")
	await wait(0.12)
	face(ship.global_position + Vector3.UP * 0.65)
	await tap("interact")
	await wait(0.22)
	check(world.shipyard.aboard(me().id) == ship and not me().dive.motor and me().dive.worn & DiveGear.MASK, "board the Acorn with the full kit and keep the helm behavior")


func _signal_file(id: String) -> void:
	var file := FileAccess.open(sync.path_join(id), FileAccess.WRITE)
	if file != null:
		file.store_string("ready")


func _seen(id: String) -> bool:
	return FileAccess.file_exists(sync.path_join(id))


## One step too many, a jump, a hop on the spot, wading in, and a friend who comes down from high up.
func _falls() -> void:
	var plunge := world.together.plunge
	var fell: Array = []
	var up: Array[int] = []
	var laughs: Array[int] = []
	plunge.fell_in.connect(func(who: int, hard: float, oops: bool) -> void: fell.append([who, hard, oops]))
	plunge.came_up.connect(func(who: int) -> void: up.append(who))
	plunge.laughed.connect(func(who: int) -> void: laughs.append(who))
	me().dive.ring = 0
	me().dive.weighted = false
	Net.roster[31] = {"name": "Hazel", "color": 3, "look": {}}
	world._sync_players()
	var pal: Player = world.players[31]
	pal.net_position = Vector3(0.4, Scenery.DECK, -55.6)
	pal.global_position = pal.net_position
	me().teleport(Vector3(0.3, Scenery.DECK + 0.05, -53.0))
	me().yaw = -PI * 0.5
	me().pitch = 0.0
	await wait(0.4)
	await tap("up")
	var most := 0.0
	for i in 50:
		await get_tree().process_frame
		most = maxf(most, plunge.much(me().id))
	check(most == 0.0 and fell.is_empty(), "a hop on the spot is no fall")
	press("forward")
	var paws := [0.0]
	await until(func() -> bool:
		paws[0] = maxf(paws[0], plunge.much(me().id))
		return not fell.is_empty(), 4.0)
	press("forward", false)
	check(fell.size() == 1 and fell[0][0] == me().id and fell[0][2], "one step too many off the pier: in, and not on purpose %s" % [fell])
	check(paws[0] > 0.8, "with the paws up on the way (%.2f)" % paws[0])
	check(await until(func() -> bool: return laughs.has(31), 1.0) and pal._critter.moods.laughs(), "a friend close by laughs about it")
	await until(func() -> bool: return pal._critter.moods.joy() > 0.9, 1.5)
	var beams: bool = pal._critter.moods.joy() > 0.9 and not pal._critter._eyes.visible
	press("up")
	check(await until(func() -> bool: return up.has(me().id), 5.0), "up again, with a wet head")
	var splashes := fell.size()
	await wait(3.0)
	press("up", false)
	check(fell.size() == splashes, "bobbing at the surface makes no new splash")
	await until(func() -> bool: return pal._critter.moods.joy() <= 0.0, 4.0)
	await wait(0.2)
	check(beams and pal._critter._eyes.visible and absf(pal._critter.head.rotation.z) < 0.01, "the laugh goes over the whole face and leaves it as it was")
	fell.clear()
	me().teleport(Vector3(-0.6, Scenery.DECK + 0.05, -53.0))
	await wait(0.4)
	press("forward")
	press("sprint")
	await until(func() -> bool: return me().global_position.x > 1.0, 2.0)
	press("up")
	await until(func() -> bool: return not fell.is_empty(), 4.0)
	let_go()
	check(fell.size() == 1 and not fell[0][2] and fell[0][1] > 0.8, "a jump is a jump, and splashes more %s" % [fell])
	fell.clear()
	me().teleport(Vector3(-9.0, world.terrain.height(-9.0, -27.0) + 0.1, -27.0))
	me().yaw = 0.0
	await wait(0.4)
	press("forward")
	await until(func() -> bool: return me().swimming, 6.0)
	press("forward", false)
	await wait(0.4)
	check(me().swimming and fell.is_empty(), "wading in from the beach is no plunge")
	# Somebody else, as their packets tell it: from the top of a house.
	var at := Vector3(5.0, 8.6, -57.0)
	pal.net_position = at
	pal.global_position = at
	await wait(0.2)
	var speed := 0.0
	var turned := 0.0
	var tick := 0
	while at.y > -1.0:
		await get_tree().physics_frame
		speed += Player.GRAVITY / 60.0
		at.y -= speed / 60.0
		tick += 1
		if tick % 3 == 0:
			pal.net_position = at
			pal.swimming = at.y < -1.0
		turned = minf(turned, pal._critter.rotation.x)
	check(turned < -PI, "from high up it's head over heels (%.1f)" % turned)
	await wait(0.3)
	check(fell.size() == 1 and fell[0][0] == 31 and fell[0][1] > 1.4 and absf(pal._critter.rotation.x) < 0.01 and absf(pal._critter.position.y) < 0.01,
		"in with a big splash and the right way up again %s" % [fell])
	# A leap off the pier by somebody else is a leap, not a slip.
	fell.clear()
	at = Vector3(1.0, Scenery.DECK, -57.0)
	pal.swimming = false
	pal.net_position = at
	pal.global_position = at
	await wait(0.5)
	speed = -Player.JUMP
	tick = 0
	while at.y > -1.0:
		await get_tree().physics_frame
		speed += Player.GRAVITY / 60.0
		at += Vector3(4.0, -speed, 0.0) / 60.0
		tick += 1
		if tick % 3 == 0:
			pal.net_position = at
			pal.swimming = at.y < -1.0
	await wait(0.3)
	check(fell.size() == 1 and fell[0][0] == 31 and not fell[0][2], "a friend's leap is seen as a leap %s" % [fell])
	# No big waves here, so the water where they stand is told to have been lower a moment ago.
	fell.clear()
	pal.swimming = false
	pal.net_position = Vector3(0.0, -1.2, -30.0)
	pal.global_position = pal.net_position
	await wait(1.2)
	var trip: Plunge.Trip = plunge._trips[31]
	for i in 20:
		trip.level -= 0.04
		await get_tree().process_frame
	pal.swimming = true
	await wait(0.2)
	check(fell.size() == 1 and fell[0][0] == 31 and fell[0][2], "a wave that comes over somebody takes them in too %s" % [fell])
	# The host moving somebody somewhere else is not a fall either.
	fell.clear()
	pal.net_position = Vector3(20.0, -2.0, -70.0)
	pal.swimming = true
	await wait(0.5)
	check(fell.is_empty(), "being put somewhere else makes no splash")
	Net.roster.erase(31)
	world._sync_players()


func _host() -> void:
	_signal_file("ready")
	check(await until(func() -> bool: return world.players.size() == 2, 28.0), "guest joins")
	if world.players.size() != 2:
		return
	me().teleport(POOL + Vector3.RIGHT * 1.65)
	me().oxygen = 6.0
	await wait(0.32)
	_signal_file("air")
	var friend: Player
	for p: Player in world.players.values():
		if not p.local:
			friend = p
	check(await until(func() -> bool: return friend.dive.worn & DiveGear.MASK != 0, 8.0), "guest dive wear reaches the host through player flags")
	check(await until(func() -> bool: return world.diving._bottle_wait.has(friend.id) and me().oxygen > 20.0, 8.0), "host gets the guest's bottle through a validated handoff")
	_signal_file("accepted")
	check(await until(func() -> bool: return _seen("done"), 15.0), "guest verifies refunds and keeps playing")
	var pos := Vector3(15.0, world.terrain.height(15.0, -58.0), -58.0)
	world.base._add.rpc(73, "air_bell", Vector3i.ZERO, 0, pos, 0.0, {"air": 61.0}, false)
	me().teleport(pos + Vector3(-0.51, 0.34, -1.9))
	me().oxygen = 9.0
	await wait(0.22)
	face(pos + Vector3(0, 1.30, 0))
	await tap("interact")
	_signal_file("bell")
	var shared := await until(func() -> bool: return world.diving.rests.size() == 2, 6.5)
	var seats: Array = world.diving.rests.values()
	check(shared and seats[0].y != seats[1].y, "a host and guest share two separate spots on the bench (%d occupied)" % seats.size())
	check(await until(func() -> bool: return _seen("seated"), 6.0), "guest receives a breath from the bell")
	check(me().oxygen > 10.0, "bell supplies air to the host too")
	me().dive.leave_bell()
	me().teleport(Vector3(9.0, -0.97, -54.0))
	_equip()
	me().hold("swim_ring")
	await wait(0.33)
	await tap("reel")
	_signal_file("ring")
	check(await until(func() -> bool: return int(world.diving.grips.get(friend.id, 0)) == me().id, 9.0), "host accepts one friend holding onto the ring")
	await until(func() -> bool: return _seen("gripped"), 3.0)
	me().yaw = -PI * 0.5
	press("forward")
	await wait(1.25)
	press("forward", false)
	_signal_file("paddle")
	check(await until(func() -> bool: return _seen("moving"), 7.0), "friend drifts with the paddling ring")
	check(await until(func() -> bool: return _seen("scooting"), 7.0), "guest starts a scooter run")
	check(await until(func() -> bool: return friend.dive.motor, 2.3), "host sees active scooter from the admitted spring")
	check(await until(func() -> bool: return _seen("bad-move"), 5.0), "guest sends an overspeed position")
	check(friend.net_position.distance_to(POOL) < 55.0, "host refuses a 250 m scooter jump")
	var turns: float = world.diving._motors.get(friend.id, [14.0])[0]
	check(turns < 13.7, "host spent the guest scooter's spring (%.1f s left)" % turns)
	var fell: Array = []
	var laughs: Array[int] = []
	world.together.plunge.fell_in.connect(func(who: int, _hard: float, oops: bool) -> void: fell.append([who, oops]))
	world.together.plunge.laughed.connect(func(who: int) -> void: laughs.append(who))
	me().teleport(Vector3(0.4, Scenery.DECK + 0.05, -55.4))
	await wait(0.3)
	_signal_file("watching")
	check(await until(func() -> bool: return fell.has([friend.id, true]), 9.0), "host sees the guest step off the pier and fall in %s" % [fell])
	check(await until(func() -> bool: return laughs.has(me().id), 1.0), "and laughs, without a word being sent")
	await until(func() -> bool: return _seen("wet"), 5.0)
	_signal_file("end")


func _guest() -> void:
	if not await until(func() -> bool: return _seen("ready"), 30.0):
		check(false, "host is ready")
		return
	_equip()
	Save.dive_gear.spring = 14.0
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)).is_empty(), "guest connects over loopback")
	check(await until(func() -> bool: return _seen("air") and world.me != null, 24.0), "joined the host's diving world")
	if world.me == null:
		return
	Save.give({"air_bottle": 2})
	me().teleport(POOL - Vector3.RIGHT * 0.20)
	me().hold_item("air_bottle")
	await wait(0.56)
	var host: Player = world.players[1]
	face(host.global_position + Vector3.UP * 1.22)
	await wait(0.13)
	await tap("reel")
	var spent := await until(func() -> bool: return _seen("accepted") and Save.count("air_bottle") == 1, 8.0)
	check(spent, "valid handoff spends one bottle on the guest (%d left, receipt %d)" % [Save.count("air_bottle"), world.diving._pending])
	world.diving.bottle(1)
	await wait(0.62)
	check(Save.count("air_bottle") == 1, "repeating too soon keeps the second bottle (%d left)" % Save.count("air_bottle"))
	me().teleport(POOL - Vector3(11.0, 0, 0))
	await wait(1.5)
	world.diving.bottle(1)
	await wait(0.65)
	check(Save.count("air_bottle") == 1, "out-of-reach handoff leaves the bottle in the pack (%d left)" % Save.count("air_bottle"))
	_signal_file("done")

	if not await until(func() -> bool: return _seen("bell") and world.base.pieces.has(73), 10.0):
		check(false, "host sends the air bell")
		return
	var pos: Vector3 = world.base.pieces[73].pos
	me().teleport(pos + Vector3(0.63, 0.34, -2.01))
	me().oxygen = 9.0
	me().hold("rod")
	await wait(0.52)
	face(pos + Vector3(0, 1.30, 0))
	await wait(0.10)
	var bench_hint := me().hands.prompt
	await tap("interact")
	var seated := await until(func() -> bool: return me().dive.bell == 73 and me().oxygen > 10.0, 4.0)
	check(seated, "guest rests and gets air in the second place (%s)" % bench_hint)
	_signal_file("seated")
	await until(func() -> bool: return _seen("ring"), 8.0)
	me().dive.leave_bell()
	me().teleport(Vector3(7.39, -1.15, -54.0))
	await wait(0.48)
	face(host.global_position + Vector3.UP * 0.91)
	await wait(0.12)
	var hint := me().hands.prompt
	var ring := host.dive.ring
	await tap("interact")
	check(await until(func() -> bool: return me().dive.friend_ring == 1, 3.0),
		"E lets the guest grip the host's ring (shape %d, %s)" % [ring, hint])
	_signal_file("gripped")
	var from := me().global_position
	await until(func() -> bool: return _seen("paddle"), 6.0)
	check(me().global_position.distance_to(from) > 0.8, "the ring carries its friend while moving")
	_signal_file("moving")
	me().teleport(POOL)
	me().hold("sea_scooter")
	me().pitch = 0.0
	me().yaw = -PI * 0.5
	await wait(1.48)
	press("reel")
	_signal_file("scooting")
	await wait(0.78)
	var bits := 1 | me().held_code() << 8 | me().dive.flags() << 24
	world._player_state.rpc_id(1, me().global_position + Vector3.RIGHT * 250, me().yaw, me().pitch, bits, 0, Vector3.ZERO, Vector3.ZERO, 0.0, 0)
	await wait(0.34)
	_signal_file("bad-move")
	press("reel", false)
	if await until(func() -> bool: return _seen("watching"), 12.0):
		me().hold("rod")
		me().dive.ring = 0
		me().teleport(Vector3(0.3, Scenery.DECK + 0.05, -53.0))
		me().yaw = -PI * 0.5
		me().pitch = 0.0
		await wait(0.8)
		press("forward")
		var saw: Array[int] = []
		world.together.plunge.laughed.connect(func(who: int) -> void: saw.append(who))
		await until(func() -> bool: return me().swimming, 5.0)
		press("forward", false)
		check(await until(func() -> bool: return saw.has(1), 2.0), "the host's laugh shows on the guest's screen too")
		await wait(1.0)
	_signal_file("wet")
	check(await until(func() -> bool: return _seen("end"), 12.0), "host finished validating the dive")
