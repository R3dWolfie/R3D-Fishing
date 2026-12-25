extends Bot
## The Dandelion, a hot air balloon: its stage, flying by the winds, every island and home
## again, landing anywhere, hopping off, sandbags, fishing from up there, rain and saving.
## tools/test.sh sky, and --coop with a guest.

const PORT := 20761

var yard: Shipyard
var ship: Balloon
var dock: Base.Piece
var role := "solo"
var part := ""
var sync := ""
var said: Array[String] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--part="):
			part = arg.trim_prefix("--part=")
		elif arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	yard = world.shipyard
	world.base.said.connect(func(words: String) -> void: said.append(words))
	world.together.noted.connect(func(words: String) -> void: said.append(words))
	world.together.told.connect(func(words: String) -> void: said.append(words))
	Save.tools = ["rod", "hammer"]
	Save.hotbar = ["rod", "hammer", "", "", "", "", "", "", ""]
	if part == "server":
		await _server()
	elif role == "solo":
		Save.player_name = "Hazel"
		Net.play_solo()
		_rules()
		await wait(0.3)
		me().angler.message.connect(func(words: String) -> void: said.append(words))
		await call("_" + part)
	elif role == "host":
		await _host()
	else:
		await _guest()
	finish()


func _rules() -> void:
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("thirst", 0.0)
	Net.set_rule("rain", 0.0)
	Net.set_rule("free_ideas", true)
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	Clock.now = Clock.DAY * 1.3


# ------------------------------------------------------------------ helpers

func heard(words: String) -> bool:
	return said.any(func(s: String) -> bool: return s.contains(words))


func _stage_spot(from := Vector2(16, -8)) -> Vector3i:
	var best := Vector3i.MAX
	var near := INF
	for x in range(-14, 15):
		for z in range(-14, 15):
			var at := Vector2(x * 3.0, z * 3.0)
			if at.distance_to(from) >= near:
				continue
			for y in 4:
				var c := Vector3i(x, y, z)
				if world.base.why_not(BalloonStage.KIND, c, 3).is_empty():
					best = c
					near = at.distance_to(from)
					break
	return best


func _build() -> bool:
	var c := _stage_spot()
	if c == Vector3i.MAX:
		check(false, "there's room for a stage near the pier")
		return false
	me().teleport(Pieces.center(c) + Vector3(2.7, 1.0, 0.2))
	await wait(0.4)
	var why := world.base.build(BalloonStage.KIND, c, 3, Vector3.ZERO, 0.0)
	await wait(0.3)
	dock = world.base.piece_in(Base.key(c, 1))
	check(why.is_empty() and dock != null, "a balloon stage stands near the pier at %s (%s)" % [Pieces.center(c), why])
	if dock == null:
		return false
	why = yard.buy(dock.id, "build", {})
	await wait(0.3)
	ship = yard.moored(dock.id) as Balloon
	check(ship != null, "and builds a Dandelion (%s)" % why)
	if ship == null:
		return false
	ship.build_left = 0.05
	return await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 3.0)


## A balloon in the air somewhere, with us at the burner.
func _fly_at(at: Vector3) -> void:
	if ship == null:
		ship = yard._new_ship(yard._next_id, at, 0.0, Ship.BALLOON) as Balloon
	yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	yard._snap(ship, at, 0.0)
	ship.landed = false
	await _aboard(0)


func _aboard(seat: int) -> void:
	if yard.aboard(me().id) != ship:
		if yard.aboard(me().id) != null:
			yard._clear_seat(yard.aboard(me().id), me().id)
		ship.crew[seat] = me().id
		yard.riders[me().id] = ship
		ship.boarded(me().id)
		yard._new_helm(ship)
		yard._publish(ship)
	await wait(0.15)
	if seat == 0 and me().deck.up:
		me().take_bench(ship, 0)
		await wait(0.15)


func _keys_off() -> void:
	for key: String in ["up", "down", "forward", "back", "left", "right", "sprint"]:
		press(key, false)


## Flies like a person who can read the dial: picks the height whose wind goes there, helps along
## with WASD, and comes down when it's below. Returns the seconds it took, or -1.
func _go_to(to: Vector3, limit := 200.0, till_stage := false) -> float:
	var time := 0.0
	var clear := maxf(to.y, 1.0) + 5.0
	var slow := 0.0
	while time < limit:
		var at := ship.global_position
		var flat := Vector2(to.x - at.x, to.z - at.z)
		var far := flat.length()
		var want := Winds.height_for(Winds.toward(at, to))
		if far < 45.0:
			want = to.y - 2.0 if far < 4.0 else clear        # low down there's hardly any wind: the rest by hand
		me().yaw = atan2(-flat.x, -flat.y)
		press("forward", far > 1.0)
		press("sprint", far > 1.0)
		# Trees in the way: anybody would go up a bit.
		var hangs := time > 4.0 and far > 6.0 and Vector2(ship.motion.x, ship.motion.z).length() < 0.8
		slow = clampf(slow + get_physics_process_delta_time() * (1.0 if hangs else -0.5), 0.0, 2.5)
		press("up", at.y < want - 1.5 or slow > 1.5)
		press("down", slow <= 1.5 and (at.y > want + 1.5 or far < 4.0))
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
		if fposmod(time, 15.0) < 0.02 and OS.has_environment("SKY_TRACE"):
			print("  at %3.0f s: %.0f m away, %.1f up, wants %.1f, going %s" % [time, far, at.y, want, ship.motion.snappedf(0.1)])
		if far < 6.0 and ship.landed or till_stage and ship.dock_near() != null:
			break
	_keys_off()
	await wait(0.3)
	return time if time < limit else -1.0


## Flat dry land for the basket near there.
func _beach(isle: Vector2, reach: float) -> Vector3:
	var best := Vector3.INF
	var least := INF
	for i in 24:
		for r: float in [reach * 0.3, reach * 0.5, reach * 0.7, reach * 0.85]:
			var p := isle + Vector2.from_angle(TAU * i / 24.0) * r
			var y := world.terrain.height(p.x, p.y)
			var steep := world.terrain.slope(p.x, p.y)
			var at := Vector3(p.x, y + 0.1, p.y)
			if y < 0.4 or steep > 0.25 or not ship.fits(at + Vector3.UP * 0.25, 0.0):
				continue
			if steep + r * 0.001 < least:
				least = steep + r * 0.001
				best = at
	return best


# ------------------------------------------------------------------ parts

func _shape() -> void:
	check(Ideas.LIST.has("balloon") and Ideas.for_piece(BalloonStage.KIND) == "balloon", "an idea brings the balloon stage")
	for id: String in Ideas.LIST:
		if id != "balloon" and Ideas.LIST[id].branch == Ideas.LIST.balloon.branch:
			check(Ideas.LIST[id].card != Ideas.LIST.balloon.card, "its card lies on no other (%s)" % id) if Ideas.LIST[id].card == Ideas.LIST.balloon.card else null
	# The winds: once all the way round, and no way is far from a height.
	var worst := 0.0
	for day: float in [1.2, 2.5, 9.7]:
		var now := Clock.DAY * day
		for i in 36:
			var there := TAU * i / 36.0 - PI
			var high := Winds.height_for(there, now)
			worst = maxf(worst, absf(angle_difference(Winds.way(high, now), there)))
			check(high >= Winds.LOW and high <= Winds.TOP, "a height for every way") if high < Winds.LOW or high > Winds.TOP else null
	check(worst < 0.02, "there's a height for every way the wind can go (%.3f off)" % worst)
	check(absf(angle_difference(Winds.start(Clock.DAY * 1.5), Winds.start(Clock.DAY * 2.5))) > 0.02, "and each day it starts somewhere else")
	check(Winds.at(40.0, Clock.DAY * 1.5).length() < ship_limit() and Winds.TOP < Balloon.MOST, "never faster than the host allows")
	# Nobody's head in the burner or through the next one's.
	var free := INF
	for a in BalloonModel.SEATS.size():
		for b in a:
			free = minf(free, (BalloonModel.SEATS[a] as Vector3).distance_to(BalloonModel.SEATS[b]))
	check(free > 1.15, "four big heads fit beside each other (%.2f m apart)" % free)
	var tall := 0.0
	for animal: String in Wardrobe.ANIMALS:
		var c := Critter.new()
		c.look = Wardrobe.of_animal(animal)
		add_child(c)
		for m: Node in c.find_children("*", "MeshInstance3D", true, false):
			tall = maxf(tall, (m.global_transform * (m as MeshInstance3D).mesh.get_aabb()).end.y) if (m as MeshInstance3D).mesh != null else tall
		c.queue_free()
	check(tall < BalloonModel.RING_Y - 0.15, "the tallest ears stay under the ring (%.2f of %.2f m)" % [tall, BalloonModel.RING_Y])
	var root := Node3D.new()
	add_child(root)
	BalloonModel.wear(BalloonModel.dress(root), {"bunting": 1})
	var triangles := 0
	var n := 0
	for m: Node in root.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).mesh != null:
			triangles += Pieces_tris((m as MeshInstance3D).mesh)
			n += 1
			if Pieces_tris((m as MeshInstance3D).mesh) > 2500:
				print("  %s: %d" % [m.get_index(), Pieces_tris((m as MeshInstance3D).mesh)])
	check(triangles < 50000 and n < 40, "all of it is %d triangles in %d meshes" % [triangles, n])
	root.queue_free()
	# Where the stage may stand.
	check(world.base.why_not(BalloonStage.KIND, Vector3i(10, 0, -30), 0) == "Put it on a beach, a meadow or a deck", "not on the open sea (%s)" % world.base.why_not(BalloonStage.KIND, Vector3i(10, 0, -30), 0))
	Net.set_rule("free_ideas", false)
	Net.set_rule("free_building", false)
	Ideas.bought.clear()
	var c := _stage_spot()
	check(c == Vector3i.MAX, "and nowhere without the idea")
	Net.set_rule("free_ideas", true)
	c = _stage_spot()
	Save.pack = {}
	me().teleport(Pieces.center(c) + Vector3(2.7, 1.0, 0.2))
	await wait(0.3)
	check(world.base.build(BalloonStage.KIND, c, 3, Vector3.ZERO, 0.0) == "Not enough materials", "the stage checks the pack")
	Save.give(Base.price(BalloonStage.KIND, 0))
	world.base.build(BalloonStage.KIND, c, 3, Vector3.ZERO, 0.0)
	await wait(0.3)
	dock = world.base.piece_in(Base.key(c, 1))
	check(dock != null and Save.pack.is_empty(), "paid for and built")
	if dock == null:
		return
	face(ShipDock.control_at(dock))
	await wait(0.15)
	check(me().hands.prompt == "E  Build the Dandelion", "its post says what it's for (%s)" % me().hands.prompt)
	Save.give(Ship.KINDS.balloon.cost)
	yard.buy(dock.id, "build", Ship.KINDS.balloon.cost)
	await wait(0.3)
	ship = yard.moored(dock.id) as Balloon
	check(ship != null and Save.pack.is_empty() and ship.title == "Dandelion" and ship.crew.size() == 4, "and it's built there for what it costs")
	if ship == null:
		return
	ship.build_left = 0.05
	await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 3.0)
	await wait(0.3)
	for hit in ship.get_world_3d().direct_space_state.intersect_shape(ship.hull_at(ship.global_position), 4):
		print("  touches %s %s shape %d at %s" % [hit.collider, hit.collider.get_meta_list(), hit.shape, hit.collider.global_position - ship.global_position])
	check(ship.fits(ship.global_position), "it stands free on its stage")
	check(absf(ship.global_position.y - BalloonStage.held_at(dock).y) < 0.01, "on the boards")
	# Its looks.
	for part_: Array in ShipLooks.parts(Ship.BALLOON):
		for pick: int in [1, ShipLooks.choices(Ship.BALLOON, part_[0]) - 1]:
			Save.give(ShipLooks.price(Ship.BALLOON, part_[0], pick))
			var cost := ShipLooks.price(Ship.BALLOON, part_[0], pick)
			if ShipLooks.pick_of(ship.looks, part_[0]) == pick:
				continue
			if cost.is_empty():
				yard.order(ship.id, "looks", {"part": part_[0], "pick": pick})
			else:
				yard.buy(ship.id, "looks", cost, {"part": part_[0], "pick": pick})
			await wait(0.25)
			check(ShipLooks.pick_of(ship.looks, part_[0]) == pick, "%s: %s" % [part_[1], ShipLooks.choice_name(Ship.BALLOON, part_[0], pick)])
	check(ship._model.bunting.visible, "bunting hangs round it")


func ship_limit() -> float:
	return Winds.PACE.y + Balloon.NUDGE_FAST + 0.6


func Pieces_tris(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var a := (mesh as ArrayMesh).surface_get_arrays(s) if mesh is ArrayMesh else []
		if a.is_empty():
			continue
		n += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return n


func _fly() -> void:
	if not await _build():
		return
	me().teleport(ship.global_position + Vector3(2.6, 1.0, 1.2))
	await wait(1.0)                              # down on our feet first
	face(ship.global_position + Vector3.UP * 0.6)
	await wait(0.15)
	check(me().hands.prompt.begins_with("E  Climb into Dandelion"), "looking at it offers to climb in (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return ship.crew[0] == me().id, 2.0), "and we're at the burner")
	await wait(0.2)
	check(me().hands.prompt == "E  Step out" and me().hands.keys.begins_with("Space  Up and away"), "it says how to leave and how to go (%s, %s)" % [me().hands.prompt, me().hands.keys])
	await tap("up")
	check(await until(func() -> bool: return ship.berth == Ship.Berth.FREE, 2.0), "Space lets go")
	var from := ship.global_position
	press("up")
	await wait(3.0)
	var rose := ship.global_position.y - from.y
	check(rose > 4.0 and rose < 9.0 and ship.burning, "holding Space the flame burns and it rises, %.1f m in 3 s" % rose)
	check(not me().deck.up and me().global_position.distance_to(ship.seat_pose(0).origin) < 0.05, "with us in it")
	await until(func() -> bool: return ship.global_position.y > 34.0, 20.0)
	press("up", false)
	await wait(2.0)
	var high := ship.global_position.y
	from = ship.global_position
	await wait(4.0)
	var went := Vector2(ship.global_position.x - from.x, ship.global_position.z - from.z)
	var wind := Winds.at(high)
	check(absf(ship.global_position.y - high) < 0.4, "let go, it stays at that height (%.2f m)" % (ship.global_position.y - high))
	check(went.length() > 12.0 and went.normalized().dot(wind.normalized()) > 0.97, "and goes with the wind there (%.1f m in 4 s)" % went.length())
	# Another height, another way.
	press("down")
	await until(func() -> bool: return ship.global_position.y < 17.0, 20.0)
	press("down", false)
	await wait(2.0)
	from = ship.global_position
	await wait(3.0)
	var other := Vector2(ship.global_position.x - from.x, ship.global_position.z - from.z)
	check(other.normalized().dot(went.normalized()) < 0.4, "lower down it blows another way")
	# A nudge across the wind.
	me().yaw = atan2(-other.y, other.x)
	press("forward")
	await wait(3.0)
	press("forward", false)
	var across := ship.basis * Vector3.ZERO + Vector3(ship.motion.x, 0, ship.motion.z)
	check((Basis(Vector3.UP, me().yaw) * Vector3.FORWARD).dot(across) > 1.4, "W nudges it across (%.1f m/s)" % (Basis(Vector3.UP, me().yaw) * Vector3.FORWARD).dot(across))
	# Letting go of the burner.
	await wait(0.2)
	check(me().hands.prompt == "E  Let go of the burner", "E lets go of the burner (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(4.0)
	from = ship.global_position
	await wait(2.0)
	check(me().deck.up and ship.global_position.distance_to(from) < 0.05, "then it hangs still (%.3f m)" % ship.global_position.distance_to(from))
	# About the basket with every key.
	var worst := 0.0
	for way: String in ["left", "forward", "right", "back", "left"]:
		press(way)
		press("sprint", way == "back")
		for i in 40:
			await get_tree().physics_frame
			worst = maxf(worst, Vector2(me().deck.at.x, me().deck.at.z).length())
		press(way, false)
	press("sprint", false)
	check(worst < BalloonModel.FLOOR_R and me().deck.up, "the rim holds everywhere (%.2f m out)" % worst)
	var packed := DeckWalk.new()
	packed.read(me().deck.pack())
	packed.fit(ship)
	check(packed.at.distance_to(me().deck.at) < 0.08, "others see where we stand")
	me().deck.at = Vector3(0, 0, -0.5)
	await wait(0.1)
	face(ship.global_transform * BalloonModel.HANDLE)
	await wait(0.15)
	print("  up %s, angler %d, held %s, crew %s, frozen %s menu %s" % [me().deck.up, me().angler.state, me().held, ship.crew, me().frozen, Controls.menu_open])
	check(me().hands.prompt == "E  Take the burner", "looking at the handle takes it again (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(not me().deck.up and ship.flown(), "and we fly on")
	# Home on its stage.
	var seconds := await _go_to(BalloonStage.held_at(dock), 200.0, true)
	check(seconds > 0.0, "back to the stage in %.0f s" % seconds)
	if ship.berth == Ship.Berth.FREE:
		await until(func() -> bool: return me().hands.prompt == "E  Land on the stage", 2.0)
		check(me().hands.prompt == "E  Land on the stage", "near its stage it offers to land (%s)" % me().hands.prompt)
		await tap("interact")
	check(await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 25.0), "and comes down onto it by itself")
	check(ship.global_position.distance_to(BalloonStage.held_at(dock)) < 0.02, "right on the boards")
	await wait(0.4)
	await tap("interact")
	await until(func() -> bool: return yard.aboard(me().id) == null, 2.0)
	await wait(0.6)
	check(yard.aboard(me().id) == null and me().is_on_floor() and not me().swimming, "E steps out beside it (%v)" % (me().global_position - ship.global_position))
	# And by the bell from anywhere.
	yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	yard._snap(ship, Vector3(120, 44, 60), 1.0)
	await wait(0.3)
	me().teleport(ShipDock.control_at(dock) + Vector3(0.9, 0.4, 0.0))
	await wait(0.4)
	yard.order(dock.id, "bell")
	check(await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 2.0), "the bell brings it home from high up")


## With the keys, to everybody who lives out there and home again.
func _islands() -> void:
	if not await _build():
		return
	var goals := {}
	for isle in world.isles.land.plans.size():
		goals[str(world.isles.land.plans[isle].get("name", isle))] = [world.isles.land.center(isle), float(world.isles.land.plans[isle].radius)]
	goals["Lighthouse Isle"] = [Vector2(-300, -62), 34.0]
	var home := BalloonStage.held_at(dock)
	var most := 0.0
	var sum := 0.0
	for day in (2 if OS.has_environment("SKY_LONG") else 1):
		Clock.now = Clock.DAY * (1.12 + day * 3)
		for name_: String in goals:
			if OS.has_environment("SKY_TO") and name_ != OS.get_environment("SKY_TO"):
				continue
			Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 0.12)
			await _fly_at(home + Vector3.UP * 5.0)
			var to := _beach(goals[name_][0], goals[name_][1])
			if not to.is_finite():
				check(false, "%s has a flat place for the basket" % name_)
				continue
			var there := await _go_to(to)
			var off := Vector2(ship.global_position.x - to.x, ship.global_position.z - to.z).length()
			check(there > 0.0 and ship.landed and off < 12.0 and ship.global_position.y > 0.3, "to %s in %.0f s, and down on dry land (%.1f m off, %.1f m high)" % [name_, there, off, ship.global_position.y])
			if day == 0:
				var out := ship.way_out(0)
				check(out.is_finite() and out.y > 0.0, "with a dry way out (%v)" % (out - ship.global_position))
			var back := await _go_to(home)
			check(back > 0.0, "and home in %.0f s" % back)
			most = maxf(most, maxf(there, back))
			sum += there + back
	check(most < 130.0, "no way takes longer than %.0f s, %.0f on average" % [most, sum / (goals.size() * (4 if OS.has_environment("SKY_LONG") else 2))])


## Comes down by itself anywhere, and never stays in a tree, a house or a hill.
func _settle() -> void:
	ship = yard._new_ship(yard._next_id, Vector3(0, 30, -90), 0.0, Ship.BALLOON) as Balloon
	ship.berth = Ship.Berth.FREE
	await wait(0.2)
	var spots := {"the sea": Vector3(20, 18, -90), "the shop": Vector3(Scenery.SHOP.x, 20, Scenery.SHOP.z), "the lighthouse": Vector3(Scenery.LIGHTHOUSE.x + 0.4, 52, Scenery.LIGHTHOUSE.z), "the pier": Vector3(0, 14, -50), "the hill": Vector3(-285, 34, -40)}
	var trees := 0
	for i in world.harvest.kinds.size():
		if world.harvest.kinds[i] in ["palm", "pine"] and trees < 14 and i % 5 == 0:
			var at: Vector3 = world.harvest.spots[i]
			if at.is_finite():
				trees += 1
				spots["a %s at %.0f, %.0f" % [world.harvest.kinds[i], at.x, at.z]] = at + Vector3(0.3, 16.0, 0.2)
	# A little house with a roof.
	var c := Vector3i(5, 1, 3)
	for x in 2:
		for z in 2:
			world.base._add(9000 + x * 2 + z, "floor", c + Vector3i(x, 0, z), 0, Vector3.ZERO, 0.0, {}, false)
			world.base._add(9010 + x * 2 + z, "roof", c + Vector3i(x, 1, z), 0, Vector3.ZERO, 0.0, {}, false)
	spots["a roof"] = Pieces.center(c) + Vector3(1.0, 20.0, 1.2)
	await wait(0.3)
	for name_: String in spots:
		var from: Vector3 = spots[name_]
		yard._snap(ship, from, 0.0)
		ship.landed = false
		ship._still = 0.0
		var time := 0.0
		while time < 90.0 and not (ship.landed and ship._still > 2.0):
			await get_tree().physics_frame
			time += get_physics_process_delta_time()
		var firm := ship.landed and ship.gap < 0.75
		if not firm or not ship.fits(ship.global_position + Vector3.UP * 0.15) and ship.global_position.y > 0.6:
			print("  landed %s, gap %.2f, at %s, going %s, wedged %.1f" % [ship.landed, ship.gap, ship.global_position, ship.motion, ship._wedged])
			for hit in ship.get_world_3d().direct_space_state.intersect_shape(ship.hull_at(ship.global_position + Vector3.UP * 0.15), 4):
				print("  touches %s %s at %s" % [hit.collider, hit.collider.get_meta_list(), hit.collider.global_position - ship.global_position])
		check(firm and (ship.fits(ship.global_position + Vector3.UP * 0.15) or ship.global_position.y < 0.6), "over %s it comes down and stands free after %.0f s, %.1f m to the side" % [name_, time, Vector2(ship.global_position.x - from.x, ship.global_position.z - from.z).length()])
	# Somebody walls it in: up it goes, out of there.
	yard._snap(ship, Pieces.center(Vector3i(5, 0, -5)) + Vector3.UP * 3.0, 0.0)
	await wait(4.0)
	var stood := ship.global_position
	world.base._add(9100, "roof", Pieces.cell_of(stood + Vector3.UP * 5.0), 0, Vector3.ZERO, 0.0, {}, false)
	await wait(0.3)
	await _aboard(0)
	press("up")
	var free := await until(func() -> bool: return ship.global_position.y > stood.y + 14.0 and ship.fits(ship.global_position), 30.0)
	press("up", false)
	check(free, "something built into it can't hold it (%.1f m up)" % (ship.global_position.y - stood.y))
	# Straight into the crown of a palm, and nobody at the flame.
	for name_: String in spots:
		if not name_.begins_with("a palm"):
			continue
		var palm: Vector3 = spots[name_] - Vector3(0.3, 16.0, 0.2)
		var start_ := Vector3(palm.x, palm.y + 3.0, palm.z + 9.0)
		if not ship.fits(start_):
			continue
		await _fly_at(start_)
		me().yaw = 0.0
		press("forward")
		press("sprint")
		var over := await until(func() -> bool: return ship.global_position.z < palm.z - 3.0, 40.0)
		_keys_off()
		check(over, "pushed into %s it goes round or over it (%.1f m up, %.1f m past)" % [name_, ship.global_position.y - start_.y, palm.z - ship.global_position.z])


func _over_the_side() -> void:
	await _fly_at(Vector3(20, 32, -84))
	me().deck.stand(Vector3(0, 0, 1.0), ship)
	await wait(0.3)
	# Leaning out we see what's right below.
	me().yaw = ship.rotation.y + PI
	me().pitch = -1.4
	await wait(1.0)
	var out := me().camera.global_position - ship.global_transform * Vector3(me().deck.at.x, Player.EYE, me().deck.at.z)
	check(Vector2(out.x, out.z).length() > 0.2, "leaning over the rim our eyes go out (%.2f m)" % Vector2(out.x, out.z).length())
	check(me().hands.prompt == "E  Drop a sandbag", "and there's a sandbag to drop (%s)" % me().hands.prompt)
	var before := ship.global_position.y
	await tap("interact")
	check(await until(func() -> bool: return ship.bags == Balloon.BAGS - 1, 1.0), "E drops one")
	check(world.aloft._falls.size() == 1, "down it goes")
	await wait(3.0)
	check(ship.global_position.y > before + 0.8 and ship.global_position.y < before + 5.0, "and lighter by one the balloon hops up %.1f m" % (ship.global_position.y - before))
	check(await until(func() -> bool: return world.aloft._falls.is_empty(), 10.0), "it lands")
	for i in 7:
		if ship.bags > 0 or not Controls.block():    # there the same click would cast
			await tap("interact")
		await wait(0.6)
	check(ship.bags == 0 and me().hands.prompt.begins_with("The sandbags are gone"), "six and no more (%s)" % me().hands.prompt)
	# Off we hop.
	await wait(2.0)
	me().pitch = 0.0
	press("forward")
	await wait(0.3)
	await tap("up")
	var off := await until(func() -> bool: return me().boat() == null, 2.0)
	press("forward", false)
	check(off, "a hop against the rim goes over it")
	await wait(1.0)
	var fast := -me().velocity.y
	check(world.aloft._seeds.has(me().id) and fast > 2.0 and fast < 4.2, "and we float down under a dandelion at %.1f m/s" % fast)
	check(me().hands.keys.contains("Drift"), "it says what the keys do (%s)" % me().hands.keys)
	press("down")
	await wait(1.0)
	check(-me().velocity.y > 5.5, "Ctrl goes quicker (%.1f m/s)" % -me().velocity.y)
	press("down", false)
	check(await until(func() -> bool: return me().swimming, 20.0), "into the sea")
	await wait(0.3)
	check(world.aloft._seeds.is_empty(), "where the dandelion lets go")
	check(not me().frozen, "nobody gets hurt")
	# Empty, it comes down by itself, and gets its sand back.
	check(await until(func() -> bool: return ship.landed, 60.0), "the empty balloon comes down onto the water by itself")
	await wait(1.0)
	check(ship.bags == Balloon.BAGS, "and has its sandbags again (%d)" % ship.bags)
	me().teleport(ship.global_position + Vector3(2.4, -0.9, 0))
	me().swimming = true
	await wait(0.5)
	face(ship.global_position + Vector3.UP * 0.5)
	await wait(0.2)
	check(me().hands.prompt.begins_with("E  Climb into"), "we climb in again from the water (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return yard.aboard(me().id) == ship, 2.0), "and we're in")


func _fishing() -> void:
	world.shoal.set_physics_process(true)
	await _fly_at(Vector3(8, 34, -92))
	me().pick(0)
	await wait(0.3)
	check(not me().can_fish_aboard(), "with both paws on the burner there's no fishing")
	me().deck.stand(Vector3(0, 0, -1.0), ship)
	await until(func() -> bool: return ship.motion.length() < 0.3, 6.0)
	await wait(0.3)
	check(me().can_fish_aboard() and me().hands.keys.contains("LMB  Cast"), "hanging still we can cast (%s)" % me().hands.keys)
	var caught := 0
	var tries := 0
	me().yaw = 0.0
	me().pitch = -0.5
	while caught < 2 and tries < 8:
		tries += 1
		me().yaw = 0.5 * tries
		me().pitch = -0.4
		if not await cast_to(0.35, 9.0):
			print("  cast ended: %s" % [said.slice(-1)])
			continue
		if tries == 1:
			check(me().bobber.y < 0.6 and me().global_position.y - me().bobber.y > 30.0, "the line goes all the way down, %.0f m" % (me().global_position.y - me().bobber.y))
		var how := await fish_once(70.0)
		print("  %s (%s)" % [how, said.slice(-1)])
		if how == "caught":
			caught += 1
	check(caught >= 1, "and fish come up all that way (%d in %d casts)" % [caught, tries])
	# When it sails off the line comes in.
	if await cast_to(0.35, 6.0):
		me().take_bench(ship, 0)
		await wait(0.6)
		check(me().angler.state == Angler.State.IDLE, "at the burner the line comes in")


func _weather() -> void:
	Net.set_rule("rain", 2.0)
	Clock.now = Clock.DAY * 1.3
	var t := Clock.now
	while Weather.intensity(t) < 0.6 and t < Clock.DAY * 20.0:
		t += 5.0
	await _fly_at(Vector3(20, 40, -110))
	Clock.now = t
	await wait(0.2)
	check(Balloon.wet(), "it rains")
	check(me().hands.prompt.begins_with("It stays low until the rain stops"), "and it says so (%s)" % me().hands.prompt)
	press("up")
	var least := 0.0
	var from := ship.global_position.y
	for i in 60 * 26:
		await get_tree().physics_frame
		Clock.now = t
		least = minf(least, ship.motion.y)
	press("up", false)
	check(ship.gap < 8.0 and ship.gap > 1.0, "in the rain it comes down from %.0f to %.1f m, whatever we do" % [from, ship.gap])
	check(least > -2.0, "gently (%.1f m/s)" % -least)
	Net.set_rule("rain", 0.0)
	press("up")
	await wait(4.0)
	press("up", false)
	check(ship.gap > 9.0, "and up again when it's dry (%.0f m)" % ship.gap)


func _keeps() -> void:
	await _fly_at(Vector3(-120, 47, 88))
	ship.title = "Puff"
	ship.looks = {"quilt": 3, "hull": 5}
	ship.bags = 4
	me().deck.stand(Vector3(0.7, 0, 0.6), ship)
	await wait(0.5)
	var at := ship.global_position
	Net.leave()
	await wait(0.5)
	check(yard.ships.is_empty(), "we leave the game up in the air")
	Net.play_solo()
	await wait(0.8)
	ship = yard.ships.values()[0] as Balloon if not yard.ships.is_empty() else null
	check(ship != null and ship.title == "Puff" and ship.looks == {"quilt": 3, "hull": 5} and ship.bags == 4, "it's the same balloon when we come back")
	if ship == null:
		return
	check(ship.global_position.distance_to(at) < 0.5, "where it was, %.0f m up (%.2f m off)" % [ship.global_position.y, ship.global_position.distance_to(at)])
	check(yard.aboard(me().id) == ship and me().deck.up and me().deck.at.distance_to(Vector3(0.7, 0, 0.6)) < 0.15, "and we stand in the basket where we stood (%v)" % me().deck.at)
	check(me().global_position.y > 40.0 and not me().swimming, "not in the sea")
	# At the burner too.
	me().take_bench(ship, 0)
	await wait(0.4)
	check(ship.flown(), "we take the burner")
	Net.leave()
	await wait(0.5)
	Net.play_solo()
	await wait(0.8)
	ship = yard.ships.values()[0] as Balloon
	check(ship != null and ship.crew[0] == me().id and not me().deck.up, "left at the burner, back at the burner")
	# A card from a stranger can't break anything.
	yard.load_state([{"id": 5, "kind": "balloon", "at": Vector3(0, 5000, 0), "yaw": 0.0}, {"id": 6, "kind": "balloon", "at": Vector3(10, 60, 10), "yaw": 0.0, "bags": 99, "kept": {"Moss": Vector3(900, 9, INF), 4: 2, "Clover": Vector3(80, 0, -80)}}])
	await wait(0.2)
	var odd := yard.ships.get(6) as Balloon
	check(yard.ships.size() == 1 and odd != null and odd.bags == Balloon.BAGS and odd.kept.size() == 1 and odd.kept.Clover.length() < 2.0, "odd numbers in a save are put right (%s)" % [odd.kept if odd != null else {}])


## Music and a sea friend while we're up there, and no kite through the cloth.
func _company() -> void:
	me().teleport(Vector3(20, -3, -90))
	me().set_companion(Companion.tidy({"kind": "manta", "pet_id": "0123456789abcdef01234567"}), Vector3(22, -4, -92), Vector3.FORWARD)
	await wait(0.5)
	await _fly_at(Vector3(20, 30, -90))
	var highest := -99.0
	for i in 60 * 12:
		await get_tree().physics_frame
		highest = maxf(highest, me().companion.global_position.y)
	check(highest < 0.6, "a manta swims along down there, and never through the air (%.1f m)" % highest)
	var far := Vector2(me().companion.global_position.x - ship.global_position.x, me().companion.global_position.z - ship.global_position.z).length()
	print("  the manta is %.0f m off after 12 s" % far)
	Save.give({PlayThings.FLUTE: 1, PlayThings.KITE: 1})
	me().hold_item(PlayThings.FLUTE)
	await wait(0.2)
	check(world.play.band.why_not(me()) == "Both paws are at the helm", "no flute at the burner")
	me().deck.stand(Vector3(0, 0, 0.9), ship)
	await wait(0.2)
	check(world.play.band.why_not(me()).is_empty(), "but anywhere else in the basket")
	press("reel")
	await wait(1.0)
	check(world.play.band.playing(me().id), "it plays")
	press("reel", false)
	check(world.play.kites.why_not(me()) == "The balloon is in the way of the string", "a kite would be in the cloth (%s)" % world.play.kites.why_not(me()))


## On a server with nobody at it.
func _server() -> void:
	await until(func() -> bool: return Net.active, 20.0)
	check(Net.dedicated and world.me == null, "a server with nobody at it")
	ship = yard._new_ship(yard._next_id, Vector3(30, 26, -120), 0.0, Ship.BALLOON) as Balloon
	ship.kept = {"Moss": Vector3(0.5, 0, 0.5)}
	check(await until(func() -> bool: return ship.landed, 60.0), "an empty balloon comes down by itself there too")
	world.stars.names = {7: {"name": "Ada", "by": "Moss", "day": 1, "token": "t"}}
	check(world.save_world(), "it saves")
	world.stars.names = {}
	yard.reset()
	world.load_world()
	var back := yard.ships.values()[0] as Balloon if not yard.ships.is_empty() else null
	check(back != null and back.kept.has("Moss") and world.stars.names.get(7, {}).get("name") == "Ada", "and has the balloon, who was in it and the star after a restart")
	Clock.now = Clock.DAY * 2.85
	await wait(2.0)


## Every line the balloon shows fits a small window.
func _words() -> void:
	await _fly_at(Vector3(30, 30, -100))
	var hud: Hud = main.hud
	var worst := 0.0
	var lines: Array[String] = []
	var font: Font = hud._build_hint.get_theme_font("font")
	var size := hud._build_hint.get_theme_font_size("font_size")
	await wait(0.2)
	lines.append(me().hands.keys)
	ship.berth = Ship.Berth.HELD
	lines.append(BalloonHands.keys(me().hands, ship))
	ship.berth = Ship.Berth.FREE
	me().deck.stand(Vector3(0, 0, 0.9), ship)
	me().pick(0)
	await wait(4.0)
	lines.append(me().hands.keys)
	for line in lines:
		worst = maxf(worst, font.get_string_size(Controls.say(line), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
		print("  ", line)
	check(worst < 860.0, "the keys fit on a small window (%.0f px)" % worst)
	for info: Dictionary in [Ideas.LIST.balloon, Pieces.LIST[BalloonStage.KIND], Ship.KINDS.balloon]:
		check(not info.about.contains("!") and not info.about.contains("—") and info.about.length() < 120, info.about)


# ------------------------------------------------------------------ the stars

## A clear night, some hours in.
func _night(day := 2, part_ := 0.84) -> void:
	Clock.now = Clock.DAY * (day + part_)
	await wait(0.7)


func _look_to(to: Vector3) -> void:
	me().yaw = atan2(-to.x, -to.z)
	me().pitch = asin(clampf(to.y, -1.0, 1.0))


func _stars() -> void:
	var all := StarData.PICTURES
	var ids := {}
	var close := 999.0
	var ok := true
	for i in all.size():
		ids[all[i].id] = true
		for stroke: Array in all[i].strokes:
			for p: Variant in stroke:
				ok = ok and (p is Vector2 or p is int and p >= 0 and p < all[i].stars.size())
		for star: Vector3 in all[i].stars:
			ok = ok and Vector2(star.x, star.y).length() < StarData.REACH + 3.0 and star.z > 0.0 and star.z <= 1.0
		for j in i:
			close = minf(close, rad_to_deg(StarSky.where(i, 0.0).angle_to(StarSky.where(j, 0.0))))
		check(not String(all[i].line).contains("!") and String(all[i].line).length() < 44, "%s. %s" % [all[i].name, all[i].line])
	check(all.size() == 12 and ids.size() == 12 and ok, "twelve pictures, each line runs between its own stars")
	check(close > StarData.REACH * 2.0, "none lies over another (%.0f degrees apart at least)" % close)
	# The turning: slowly through the night, without a jump, and back where it was after a year.
	var worst := 0.0
	var before := StarSky.where(0, Clock.DAY * 3.69)
	for step in 300:
		var now := StarSky.where(0, Clock.DAY * (3.69 + 0.001 * step))
		worst = maxf(worst, rad_to_deg(now.angle_to(before)))
		before = now
	check(worst < 0.2, "the sky turns softly all night (%.2f degrees in a second at most)" % worst)
	var night_ := rad_to_deg(StarSky.where(4, Clock.DAY * 3.69).angle_to(StarSky.where(4, Clock.DAY * 3.99)))
	check(night_ > 20.0 and night_ < 45.0, "a good piece of the way from dusk to dawn (%.0f degrees)" % night_)
	check(StarSky.where(3, Clock.DAY * 5.8).distance_to(StarSky.where(3, Clock.DAY * 33.8)) < 0.001, "a year later they're where they were")
	var seen := {}
	for season in 4:
		var up := PackedStringArray()
		for i in all.size():
			if StarSky.where(i, Clock.DAY * (season * 7 + 3.82)).y > 0.36:
				up.append(all[i].id)
				seen[i] = true
		check(up.size() >= 3 and up.size() < 9, "on a %s evening %d are well up: %s" % [["spring", "summer", "autumn", "winter"][season], up.size(), ", ".join(up)])
	check(seen.size() == all.size(), "and each of them in some season")
	check(StarData.named().size() > 130, "%d stars can have a name" % StarData.named().size())
	var tris := StarData.field().surface_get_array_len(0) / 3
	check(tris < 2200, "all the stars are one mesh of %d triangles" % tris)


func _telescope() -> void:
	Save.stars = StarSky.fresh()
	Save.pack = {}
	Save.give(Pieces.LIST[StarScope.KIND].cost)
	Net.set_rule("free_building", false)
	me().teleport(Vector3(0, 1.4, -50))
	await wait(0.3)
	var why := world.base.build(StarScope.KIND, Vector3i.ZERO, 0, Vector3(0.0, 1.3, -52.0), 0.0)
	await wait(0.4)
	var mine: Array = world.base.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == StarScope.KIND)
	check(why.is_empty() and mine.size() == 1 and Save.pack.is_empty(), "a telescope on the pier for its copper and glass (%s)" % why)
	if mine.is_empty():
		return
	var scope: Base.Piece = mine[0]
	Clock.now = Clock.DAY * 2.3
	await wait(0.8)
	me().teleport(Vector3(0, 1.4, -51.0))
	await wait(0.2)
	face(scope.pos + Vector3.UP * 1.05)
	await wait(0.2)
	check(me().hands.prompt == "E  Look through the telescope", "by day too (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.8)
	check(world.stars.looking() and me().camera.fov < 24.0, "E looks through it (%.0f degrees)" % me().camera.fov)
	check(me().hands.keys == "Space  Step back" and me().hands.prompt.is_empty(), "and says how to stop (%s)" % me().hands.keys)
	var at := me().global_position
	await tap("up")
	await wait(0.7)
	check(not world.stars.looking() and me().camera.fov > 60.0 and me().global_position.distance_to(at) < 0.5, "Space steps back")
	# At night.
	await _night()
	face(scope.pos + Vector3.UP * 1.05)
	await wait(0.7)
	var up := world.stars.still_up()
	check(me().hands.prompt.contains("%d star pictures are up tonight" % up.size()), "at night it says what's up (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.8)
	# Away from all of them nothing is found.
	var none := 0
	_look_to(Vector3(0.0, 0.05, 1.0))
	await wait(2.0)
	none = Save.stars.found.size()
	check(none == 0, "nothing is found by looking at the sea")
	check(world.stars.glint.length() > 0.2, "a glint on the rim shows which way to turn")
	# Following the glint, like somebody who has never seen them.
	var turns := 0.0
	while Save.stars.found.is_empty() and turns < 30.0:
		var by := world.stars.glint
		me().yaw -= by.x * 0.010
		me().pitch = clampf(me().pitch + by.y * 0.010, -1.2, 1.4)
		await get_tree().physics_frame
		turns += get_physics_process_delta_time()
	check(Save.stars.found.size() == 1, "and it leads to one in %.0f s: %s" % [turns, Save.stars.found])
	check(Save.count(StarCard.KIND) == 1, "the first one brings a card for the wall")
	check(world.stars.told.begins_with("1 of 12. A star card"), "it says so (%s)" % world.stars.told)
	for i in world.stars.still_up():
		_look_to(StarSky.where(i))
		await until(func() -> bool: return StarSky.found(i), 3.0)
	check(world.stars.still_up().is_empty() and Save.stars.found.size() == up.size(), "all that are up tonight are found (%d)" % Save.stars.found.size())
	check(Save.count(StarCard.KIND) == 1, "but there's one card")
	await _naming()
	# Rain.
	Net.set_rule("rain", 2.0)
	var t := Clock.DAY * 2.7
	while (Weather.intensity(t) < 0.5 or fposmod(t / Clock.DAY, 1.0) < 0.75) and t < Clock.DAY * 60.0:
		t += 4.0
	Clock.now = t
	await wait(0.8)
	check(me().hands.prompt.begins_with("Clouds"), "in the rain there's nothing to see (%s)" % me().hands.prompt)
	Net.set_rule("rain", 0.0)
	await tap("up")
	await wait(0.5)
	await _card()


func _naming() -> void:
	await _night(4)
	var sky := world.stars
	var star := -1
	for i in StarData.named().size():
		if (StarData.turn() * (StarData.named()[i][0] as Vector3)).y > 0.6:
			star = i
			break
	_look_to(StarData.turn() * (StarData.named()[star][0] as Vector3))
	await wait(0.3)
	check(sky.pointing == star and me().hands.prompt == "E  Name this star", "a star in the middle can have a name (%s)" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(main.hud.panels.kind == "star", "E opens the little window")
	main.hud.panels.close()
	await wait(0.3)
	sky.call_it(star, "   Aunt  Ottilie\n of the far side of the bay ")
	await wait(0.8)
	check(sky.names.has(star) and String(sky.names[star].name).length() <= StarSky.NAME_MOST and String(sky.names[star].name).begins_with("Aunt Ottilie"), "it's called %s now" % [sky.names.get(star, {}).get("name", "")])
	_look_to(StarData.turn() * (StarData.named()[star][0] as Vector3))
	await wait(0.3)
	check(me().hands.prompt.begins_with("Aunt Ottilie") and me().hands.prompt.contains("Named by"), "and says so (%s)" % me().hands.prompt.replace("\n", " / "))
	var before := sky.names.size()
	sky.call_it(star, "Mine")
	await wait(0.8)
	check(String(sky.names[star].name).begins_with("Aunt") and heard("It's called Aunt Ottilie"), "nobody can take its name away")
	sky.call_it(star + 1, "Moss")
	await wait(0.8)
	check(sky.names.size() == before and heard("One star every 3 days"), "one every few days")
	await _night(7)
	sky.call_it(star + 1, "Moss")
	await wait(0.8)
	check(sky.names.size() == before + 1, "three days later another one")
	for bad: Array in [[-1, "x"], [99999, "x"], [star + 2, "\n\t  "]]:
		sky._ask_name.rpc_id(1, bad[0], bad[1])
		await wait(0.7)
	check(sky.names.size() == before + 1, "and no nonsense")
	# In the save.
	var kept := sky.save_state()
	sky.load_state({"names": {star: {"name": "Ada", "by": "Hazel", "day": 3, "token": "t"}, "a": 3, 5: {"name": 7}, 99999: {"name": "x", "by": "y", "day": 1, "token": "z"}}})
	check(sky.names.size() == 1 and sky.names[star].name == "Ada", "an odd save is put right")
	sky.load_state(kept)
	check(sky.names.size() == before + 1, "names are kept")
	check(StarSky.tidy({"found": ["acorn", "acorn", "nonsense", 5], "owed": 3}) == {"found": ["acorn"], "owed": false}, "and so is what we found")


func _card() -> void:
	Net.set_rule("free_building", true)
	await _night(4)
	me().teleport(Vector3(6.0, 1.4, -42.0))
	for c: Array in [["floor", Vector3i(1, 0, -14)], ["floor", Vector3i(2, 0, -14)], ["wall", Vector3i(2, 0, -14)]]:
		world.base.build(c[0], c[1], 0, Vector3.ZERO, 0.0)
		await wait(0.2)
	me().teleport(Vector3(6.0, 1.35, -42.0))
	await wait(0.3)
	me().hold_item(StarCard.KIND)
	await wait(0.2)
	face(Vector3(7.5, 2.7, -42.0))
	await wait(0.3)
	check(me().hands.builder.why.is_empty(), "the card hangs on a wall (%s)" % me().hands.builder.why)
	await tap("reel")
	await wait(0.5)
	var hung: Array = world.base.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == StarCard.KIND)
	check(hung.size() == 1 and Save.count(StarCard.KIND) == 0, "there it is")
	if hung.is_empty():
		return
	var card: Base.Piece = hung[0]
	check(StarCard.many(card.data.get("found", 0)) == Save.stars.found.size(), "with what we've found drawn on it (%d)" % StarCard.many(card.data.get("found", 0)))
	Save.stars.found.append(StarData.PICTURES.filter(func(p: Dictionary) -> bool: return not Save.stars.found.has(p.id))[0].id)
	me().pick(2)
	face(card.pos + Vector3.UP * 0.28)
	await wait(0.3)
	check(me().hands.prompt.begins_with("E  Draw in the one you found"), "a new one can be drawn in (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.5)
	check(StarCard.many(card.data.found) == Save.stars.found.size(), "and it is")
	await wait(0.3)
	check(me().hands.prompt.contains("%d of 12 star pictures" % Save.stars.found.size()), "it counts them (%s)" % me().hands.prompt.replace("\n", " / "))


## With bare eyes from a blanket, and from the basket of a balloon.
func _gazing() -> void:
	Save.stars = StarSky.fresh()
	await _night(3)
	me().teleport(Vector3(12, 1.6, -26))
	await wait(0.3)
	var at := Vector3(12, world.terrain.height(12, -24), -24)
	world.base._add(9300, Picnic.KIND, Vector3i.ZERO, 0, at, 0.0, {}, false)
	await wait(0.3)
	var i := world.stars.still_up()[0]
	_look_to(StarSky.where(i))
	await wait(4.0)
	check(Save.stars.found.is_empty(), "standing about nobody finds one with bare eyes")
	me().sit(world.base.pieces[9300])
	await wait(0.4)
	check(me().sitting, "down on the blanket")
	_look_to(StarSky.where(i))
	check(await until(func() -> bool: return StarSky.found(i), 6.0), "looking up from a blanket for a while they join up (%s)" % [Save.stars.found])
	me().stand_up()
	await _fly_at(Vector3(20, 40, -110))
	me().deck.stand(Vector3(0, 0, 0.7), ship)
	await until(func() -> bool: return ship.motion.length() < 0.05, 8.0)
	for j in world.stars.still_up():
		if StarSky.where(j).y < 0.75:
			_look_to(StarSky.where(j))
			check(await until(func() -> bool: return StarSky.found(j), 6.0), "and from the basket (%s)" % StarData.PICTURES[j].name)
			break
	# The telescope on its rim.
	face(ship.drawn() * StarScope.RIM)
	await wait(0.3)
	check(me().hands.prompt.begins_with("E  Look through the telescope"), "there's a telescope on the rim (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.6)
	check(world.stars.looking() and world.stars.scope_id == -ship.id, "and it works up there")
	await tap("up")
	await wait(0.4)
	check(not world.stars.looking() and me().deck.up and yard.aboard(me().id) == ship, "Space steps back, not over the rim")


# ------------------------------------------------------------------ with a friend

func _flag(what: String) -> void:
	var f := FileAccess.open(sync.path_join(role + "_" + what), FileAccess.WRITE)
	if f != null:
		f.close()


func _heard_flag(what: String, seconds := 40.0) -> bool:
	var other := "guest" if role == "host" else "host"
	return await until(func() -> bool: return FileAccess.file_exists(sync.path_join(other + "_" + what)), seconds)


func _friend() -> Player:
	for p: Player in world.players.values():
		if not p.local:
			return p
	return null


func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT)}) == "", "Hazel opens her world")
	_rules()
	await wait(0.3)
	await _fly_at(Vector3(16, 30, -90))
	ship.title = "Puff"
	yard._publish(ship)
	world.stars.look_through(ship._model.scope, -ship.id)
	world.stars.call_it(40, "Ada")
	await wait(0.6)
	check(world.stars.names.has(40), "she names a star from up there")
	world.stars.step_back()
	await wait(0.4)
	_flag("open")
	check(await _heard_flag("in", 60.0), "Moss joins while she's up in the air")
	var moss := _friend()
	check(moss != null and yard.aboard(moss.id) == null, "he's down there")
	check(await _heard_flag("under"), "right below, on the water")
	# Over the rim with a sandbag, and with a flower.
	me().deck.stand(Vector3(0, 0, 1.0), ship)
	me().yaw = PI
	me().pitch = -1.3
	await until(func() -> bool: return ship.motion.length() < 0.02, 6.0)
	await until(func() -> bool: return world.aloft.below(ship, world.aloft.lands(ship, world.aloft.out_from(me()))) == moss, 5.0)
	await wait(0.3)
	check(me().hands.prompt == "E  Drop a sandbag on Moss", "leaning out it's Moss below (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return heard("Right on Moss's head"), 12.0), "right on his head")
	check(await _heard_flag("bagged"), "")
	Save.pack = {}
	Save.give({"poppy": 2, CoupleThings.NOTE: 2})
	me().hold_item("poppy")
	await wait(0.5)
	check(me().hands.prompt.begins_with("LMB  Let Poppy down to Moss"), "a flower can go down to him (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	check(await until(func() -> bool: return Save.count("poppy") == 1, 6.0), "it leaves her paw")
	check(await _heard_flag("flower", 25.0), "and he has it")
	check(await until(func() -> bool: return world.together.hand_over.journal.is_empty(), 6.0), "the book is closed (%s)" % [world.together.hand_over.journal])
	world.aloft.send_note(moss.id, "Look up,  it's me")
	check(await _heard_flag("note", 25.0), "a note goes down too")
	check(Save.count(CoupleThings.NOTE) == 1, "for one sheet of paper")
	# Down to fetch him.
	_flag("dropped")
	me().take_bench(ship, 0)
	await wait(0.3)
	press("down")
	await until(func() -> bool: return ship.gap < 1.0, 30.0)
	press("down", false)
	_flag("low")
	check(await until(func() -> bool: return yard.aboard(moss.id) == ship, 30.0), "she comes down and he climbs in")
	await wait(0.5)
	check(moss.deck.up and moss.global_position.distance_to(ship.deck_pose(moss.deck._seen).origin) < 0.3, "on his feet in the basket")
	press("up")
	await until(func() -> bool: return ship.global_position.y > 26.0, 20.0)
	press("up", false)
	_flag("high")
	# He takes the burner over.
	await wait(1.0)
	me().deck.stand(Vector3(0.7, 0, 0.7), ship)
	check(await until(func() -> bool: return ship.crew[0] == moss.id, 20.0), "he takes the burner")
	var from := ship.global_position
	check(await _heard_flag("flown", 40.0), "")
	var there := ship.global_position
	check(there.y > from.y + 8.0 and Vector2(there.x - from.x, there.z - from.z).length() > 8.0, "and flies them on, %.0f m up and %.0f m along" % [there.y - from.y, Vector2(there.x - from.x, there.z - from.z).length()])
	check(me().deck.at.distance_to(Vector3(0.7, 0, 0.7)) < 0.02 and me().global_position.distance_to(ship.deck_pose(me().deck.at).origin) < 0.6, "with her standing where she stood")
	check(await _heard_flag("cheated", 20.0), "")
	check(ship.global_position.y < Balloon.MOST and ship.global_position.distance_to(there) < 40.0, "a message from far off moves nothing (%.0f m)" % ship.global_position.distance_to(there))
	# He's gone, up there, and comes back.
	_flag("go")
	check(await until(func() -> bool: return _friend() == null, 30.0), "he leaves the game up in the air")
	await wait(0.5)
	check(ship.kept.has("Moss") and ship.crew.count(0) == 3, "his place is remembered (%s)" % [ship.kept])
	var high := ship.global_position.y
	await wait(1.5)
	check(absf(ship.global_position.y - high) < 1.0, "and with Hazel in it it hangs still")
	_flag("alone")
	check(await until(func() -> bool: return _friend() != null and yard.aboard(_friend().id) == ship, 40.0), "he comes back into the basket")
	moss = _friend()
	check(await _heard_flag("back", 20.0), "")
	# Then he hops off.
	check(await until(func() -> bool: return _friend() != null and yard.aboard(_friend().id) == null, 30.0), "he hops off")
	moss = _friend()
	if moss == null:
		return
	check(await until(func() -> bool: return world.aloft._seeds.has(moss.id), 3.0), "and Hazel sees his dandelion")
	check(await until(func() -> bool: return not world.aloft._seeds.has(moss.id), 40.0), "until he's down")
	await _heard_flag("done", 40.0)
	await _stars_with_moss()
	await wait(0.5)


## A clear night on the pier, with names, a find and a card for both.
func _stars_with_moss() -> void:
	yard._clear_seat(ship, me().id)
	me().teleport(Vector3(0.8, 1.4, -50))
	world.clock._set_now.rpc(Clock.DAY * 3.80)
	world.base._add.rpc(9500, StarScope.KIND, Vector3i.ZERO, 0, Vector3(0.0, 1.3, -53.0), 0.0, {}, false)
	world.base._add.rpc(9501, StarCard.KIND, Vector3i.ZERO, 0, Vector3(-1.0, 1.3, -51.0), 0.0, {"found": 0}, false)
	await wait(0.6)
	_flag("night")
	check(await _heard_flag("named", 40.0), "")
	check(world.stars.names.size() == 2 and world.stars.names[41].name == "Pebble" and world.stars.names[41].by == "Moss" and not String(world.stars.names[41].token).is_empty(), "Moss gave a star a name (%s)" % [world.stars.names.get(41, {}).get("name")])
	check(heard("Moss named a star Pebble"), "and Hazel hears about it")
	check(world.stars.names[41].name == "Pebble", "it keeps it")
	var moss := _friend()
	check(world.stars.at_scopes.get(moss.id, 0) == 9500, "he's at the telescope")
	check(await _heard_flag("found", 40.0), "")
	check(await until(func() -> bool: return heard("Moss found the"), 5.0), "and finds a picture (%s)" % said.slice(-1))
	check(await _heard_flag("drawn", 40.0), "")
	check(StarCard.many(world.base.pieces[9501].data.found) == 1, "which he draws on her card")
	await _heard_flag("end", 20.0)


func _guest() -> void:
	Save.player_name = "Moss"
	check(await _heard_flag("open", 60.0), "")
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return Net.active and me() != null and world.players.size() == 2, 30.0), "Moss is in Hazel's world")
	me().angler.message.connect(func(words: String) -> void: said.append(words))
	await until(func() -> bool: return not yard.ships.is_empty(), 5.0)
	ship = yard.ships.values()[0] as Balloon
	var hazel := _friend()
	check(ship != null and ship.title == "Puff" and yard.aboard(hazel.id) == ship and ship.global_position.y > 20.0, "he sees her balloon, high up, with her in it")
	await wait(0.5)
	check(hazel.global_position.distance_to(ship.seat_pose(0).origin) < 0.3, "at the burner")
	check(world.stars.names.size() == 1 and world.stars.names[40].name == "Ada" and not world.stars.names[40].has("token"), "and the star she named before he came")
	_flag("in")
	# On the water right below, and he stays under it.
	var under := func() -> void:
		var at := ship.global_position + Vector3(0, 0, 1.9)
		me().teleport(Vector3(at.x, -1.0, at.z))
		me().swimming = true
	under.call()
	await wait(2.5)
	under.call()
	_flag("under")
	var till := 40.0
	while till > 0.0 and not heard("dropped a sandbag on you"):
		if Vector2(me().global_position.x - ship.global_position.x, me().global_position.z - ship.global_position.z - 1.9).length() > 2.0:
			under.call()
		await get_tree().physics_frame
		till -= get_physics_process_delta_time()
	check(heard("Hazel dropped a sandbag on you"), "a sandbag lands on his head, softly")
	check(not me().frozen, "and he's fine")
	_flag("bagged")
	Save.pack = {}
	check(await until(func() -> bool: return Save.count("poppy") == 1, 30.0), "a poppy comes down on a handkerchief")
	check(heard("Look up. Hazel lets something down to you") and heard("Poppy from Hazel"), "from Hazel")
	_flag("flower")
	check(await until(func() -> bool: return Save.love_notes.size() == 1, 30.0) and Save.love_notes[0].text == "Look up, it's me" and Save.love_notes[0].from == "Hazel", "and a note he can read and keep")
	_flag("note")
	check(await _heard_flag("low", 60.0), "")
	till = 20.0
	while till > 0.0 and yard.aboard(me().id) != ship:
		under.call()
		await wait(0.4)
		face(ship.global_position + Vector3.UP * 0.5)
		await wait(0.15)
		await tap("interact")
		await wait(0.4)
		till -= 1.0
	check(yard.aboard(me().id) == ship, "he climbs in from the water (%s)" % me().hands.prompt)
	await wait(0.3)
	check(me().deck.up and me().deck.at.length() < BalloonModel.FLOOR_R, "onto his feet beside her")
	check(await _heard_flag("high", 60.0), "")
	var off := 0.0
	for i in 120:
		await get_tree().physics_frame
		off = maxf(off, me().global_position.distance_to(ship.deck_pose(me().deck.at).origin))
	check(off < 0.1 and me().global_position.y > 20.0, "up they go and he stands still in it (%.2f m)" % off)
	# He leans out too.
	me().deck.at = Vector3(-1.1, 0, 0)
	me().yaw = ship.rotation.y + PI / 2
	me().pitch = -1.3
	await wait(0.6)
	check(me().hands.prompt == "E  Drop a sandbag", "whoever rides along can drop one as well (%s)" % me().hands.prompt)
	var bags := ship.bags
	await tap("interact")
	check(await until(func() -> bool: return ship.bags == bags - 1, 3.0), "and it falls")
	me().pitch = 0.0
	await until(func() -> bool: return _friend().deck.up, 10.0)
	me().take_bench(ship, 0)
	check(await until(func() -> bool: return ship.crew[0] == me().id and not me().deck.up, 5.0), "he takes the burner")
	var from := ship.global_position
	var jolt := 0.0
	var last := ship.global_position
	me().yaw = 0.6
	press("up")
	press("forward")
	for i in 420:
		await get_tree().physics_frame
		jolt = maxf(jolt, ship.global_position.distance_to(last))
		last = ship.global_position
	press("up", false)
	press("forward", false)
	check(ship.global_position.y > from.y + 8.0 and jolt < 0.45, "and flies: %.0f m up without a jolt (%.2f m a step at most)" % [ship.global_position.y - from.y, jolt])
	await wait(0.6)
	_flag("flown")
	# A few tricks: far away in one step, and things that aren't his to do.
	yard._sail.rpc_id(1, ship.id, ship.lease, ship.sent + 1, Vector3(300, 60, 300), 0.0, false)
	yard._sail.rpc_id(1, ship.id, ship.lease, ship.sent + 2, Vector3(ship.global_position.x, 4000, 0), 0.0, false)
	var left := ship.bags
	world.aloft._ask_bag.rpc_id(1, ship.id)                          # with both paws on the burner
	world.aloft._ask_lower.rpc_id(1, _friend().id)
	world.aloft._ask_note.rpc_id(1, 1, "x")
	await wait(1.0)
	check(ship.bags == left, "no sandbag falls while he holds the flame (%d)" % ship.bags)
	_flag("cheated")
	check(await _heard_flag("go", 30.0), "")
	me().deck.stand(Vector3(-0.8, 0, 0.5), ship)
	await wait(0.6)
	Net.leave()
	await wait(0.5)
	check(await _heard_flag("alone", 30.0), "")
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return Net.active and me() != null and world.players.size() == 2, 30.0), "Moss is back")
	await until(func() -> bool: return yard.aboard(me().id) != null, 5.0)
	await wait(0.4)
	ship = yard.ships.values()[0] as Balloon
	check(yard.aboard(me().id) == ship and me().deck.up and me().deck.at.distance_to(Vector3(-0.8, 0, 0.5)) < 0.2 and me().global_position.y > 20.0, "in the basket, where he stood (%v)" % me().deck.at)
	_flag("back")
	await wait(0.5)
	me().yaw = PI / 2
	press("forward")
	await wait(0.4)
	await tap("up")
	check(await until(func() -> bool: return me().boat() == null, 3.0), "he hops over the rim")
	press("forward", false)
	await wait(1.0)
	check(world.aloft._seeds.has(me().id) and me().velocity.y > -4.5, "and floats down (%.1f m/s)" % -me().velocity.y)
	press("down")
	check(await until(func() -> bool: return me().swimming or me().is_on_floor(), 40.0), "all the way")
	press("down", false)
	_flag("done")
	await wait(1.0)
	# The night, a star, a find.
	check(await _heard_flag("night", 40.0), "")
	Save.stars = StarSky.fresh()
	Save.pack = {}
	me().teleport(Vector3(0, 1.4, -52.0))
	await wait(1.2)
	world.stars.call_it(41, "Pebble")
	await wait(1.0)
	check(not world.stars.names.has(41) and heard("You need a telescope"), "no name without a telescope")
	face(Vector3(0.0, 2.35, -53.0))
	await wait(0.8)
	check(me().hands.prompt.begins_with("E  Look through the telescope"), "the telescope she put up (%s)" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(1.0)
	world.stars.call_it(41, "Pebble")
	check(await until(func() -> bool: return world.stars.names.has(41), 5.0) and world.stars.names[41].by == "Moss", "he names a star")
	await wait(0.8)                                                  # the host takes one request every 0.6 s
	world.stars._ask_name.rpc_id(1, 42, "Another")
	await wait(1.0)
	check(not world.stars.names.has(42) and heard("One star every 3 days"), "but not two in one night")
	world.stars._ask_name.rpc_id(1, 40, "Mine")
	await wait(0.9)
	check(world.stars.names[40].name == "Ada", "and hers stays hers")
	_flag("named")
	await wait(1.5)
	var i := world.stars.still_up()[0]
	_look_to(StarSky.where(i))
	check(await until(func() -> bool: return StarSky.found(i), 5.0), "he finds %s" % StarData.PICTURES[i].name)
	await wait(0.8)
	_flag("found")
	await tap("up")
	await wait(0.6)
	me().teleport(Vector3(-0.6, 1.4, -52.0))
	await wait(0.8)
	world.stars._draw_in.rpc_id(1, 9501, StarSky.bits() | 1 << 30)
	check(await until(func() -> bool: return StarCard.many(world.base.pieces[9501].data.get("found", 0)) == 1, 5.0), "and draws it on the card")
	_flag("drawn")
	await wait(1.0)
	_flag("end")
	await wait(1.0)

