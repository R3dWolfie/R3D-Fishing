extends Bot

const PIER := Vector3(0, Scenery.DECK + 0.1, -59)
const PORT := 24783
const BELL := Vector3(26, 0, -73)
const COURSE := [Vector3(32, 0, -73), Vector3(38, 0, -73), Vector3(44, 0, -73)]
const POLL := 12.0
const OTHER := Vector3(0, 0, -36)

var sync := ""


func _ready() -> void:
	seed(702)
	await start()
	var role := "solo"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	if role == "host":
		await _host()
	elif role == "guest":
		await _guest()
	else:
		await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _quiet() -> void:
	world.lurker.mode = Lurker.Mode.LEAVE
	world.lurker._timer = 9999.0
	Net.set_rule("free_ideas", true)
	Net.set_rule("scary", false)


func _day(kind: int, night := false) -> void:
	# On Blossom day the board holds a flower show, so that contest moves a week on.
	var week := 7 if Seasons.festival(kind + 1) == Seasons.SPRING else 0
	Clock.now = (kind + week + (0.75 if night else 0.15)) * Clock.DAY
	world.contest._roll()


func _solo() -> void:
	Net.play_solo()
	await wait(0.35)
	_quiet()
	var cards := Ideas.LIST.values().filter(func(idea: Dictionary) -> bool: return idea.branch == "Sea" and idea.card == Vector2i(0, 2))
	check(cards.size() == 1 and cards[0] == Ideas.LIST.races and cards[0].price == 45, "the race idea has its own Sea card at $45")
	_notice_site()
	await _contests()
	await _courses()
	await _built()
	await _trophies()
	await _saves()
	_load_cost()


func _notice_site() -> void:
	var previous := world.contest.board.position
	var old := Base.Piece.new()
	old.id = 1999
	old.kind = "stool"
	old.pos = previous
	world.base.pieces[old.id] = old
	world.contest.refresh_site()
	check(world.contest.board.position.distance_to(previous) > 1.8, "the notice board leaves an old pier build alone")
	world.base.pieces.erase(old.id)
	world.contest.refresh_site()


func _contests() -> void:
	Settings.now.fishing = 0
	Save.line_level = 3
	Save.give({"bread_bead": 1})
	me().hold("rod")
	world.shoal.clear()
	# Four of them are about today's fish, see ShopDay. The rest take any.
	var species := ["sprat", "lampion", "butterbelly", "beadle", "grumpfish", "nightbloom", "butterbelly"]
	var depths := [4.0, 5.0, 5.0, 13.0, 15.0, 7.0, 5.0]
	var share := FishingContest.token(1)
	for i in species.size():
		if i == 5:
			_day(i - 1, true)
		else:
			_day(i)
		me().teleport(PIER)
		me().yaw = 0.0
		me().pitch = -0.06
		Save.bag.clear()
		Save.pick_bait("bread_bead" if i == 6 else "")
		world.shoal.clear()                  # or one that came back since takes the hook first
		await wait(0.22)
		var bag_before := Save.bag.size()
		var f := await _cast(FishDB.ids().find(species[i]), depths[i])
		check(f != null and i == world.contest.card.kind, "day offers %s" % FishingContest.TITLES[i])
		if f == null:
			continue
		await tap("reel")
		world.shoal.request_land.rpc_id(1, f.id)
		var erased_early := not world.shoal.fish.has(f.id)
		press("reel")
		var landed := await until(func() -> bool: return Save.bag.size() > bag_before, 68.0)
		press("reel", false)
		var row: Dictionary = world.contest.entries.get(share, {})
		var ranked := not row.is_empty() and is_finite(float(row.score))
		check(not erased_early and landed and ranked and world.contest.card.kind == i, "%s counts a real cast, fight and verified landing" % FishingContest.TITLES[i])
		if ranked and i == 2:
			check(row.score > 0.0 and row.score <= f.fight_age, "fight time comes from the shoal")
		if ranked and i == 3:
			check(is_equal_approx(row.score, f.contest_depth) and row.score > 10.0, "deep catch uses the take depth")
		var in_bag := Save.bag.size()        # a sprat may have brought its friends
		world.shoal.request_land.rpc_id(1, f.id)
		check(not world.shoal.fish.has(f.id) and Save.bag.size() == in_bag, "replaying a scoop does not count twice")
		me().angler.cancel()
		await wait(0.35)
	Clock.now = (6.0 + Clock.NIGHT_AT + 0.001) * Clock.DAY
	await wait(0.15)
	var money := Save.money
	var receipts := Save.contest_receipts.duplicate(true)
	world.contest.deliver(1)
	world.contest.deliver(1)
	check(receipts == Save.contest_receipts and Save.money == money and money >= 21, "sunset prizes pay once, including participation")
	var early := FishingContest.islander(FishingContest.event_for(1), 0.40, 1)
	var late := FishingContest.islander(FishingContest.event_for(1), 1.00, 1)
	check(early.is_empty() and late.has("score"), "islanders add results as the day goes on")
	# The ones that come along on the same line count too, and everybody finds their own line on the board.
	_day(0)
	await wait(0.2)
	var event := FishingContest.event_for(world.contest.contest_day, world)
	var kind := FishDB.ids().find(event.fish)
	world.contest.records.erase(event.fish)
	world.contest.entries.erase(share)
	world.contest.record(1, kind, 0.12, 4.0, 8.0, 0, 0.0, world.contest.contest_day, PackedFloat32Array([0.10, 0.18]))
	check(event.kind == 0 and is_equal_approx(world.contest.entries[share].weight, 0.18) and is_equal_approx(world.contest.records[event.fish].kg, 0.18), "the heaviest of a whole catch counts")
	world.contest.recent = {}            # last night's prizes stand there for a moment
	world.contest._publish(world.contest._rank(event, 1.0))
	check(world.contest.words.text.contains("  You  180 g"), "below the first three we find our own line (%s)" % world.contest.words.text.replace("\n", " / "))


func _cast(species: int, depth: float) -> Shoal.Fish:
	if not await cast_to(0.94, depth):
		return null
	if not await until(func() -> bool: return me().hook.y < -depth + 0.28, 10.0):
		return null
	# Place a fish by the actual lure. Attraction, hooking and landing still run normally.
	return await _offer_fish(me(), species, me().hook)


func _offer_fish(player: Player, species: int, at: Vector3) -> Shoal.Fish:
	var f := Shoal.Fish.new()
	var shoal := world.shoal
	f.id = shoal._next_id
	shoal._next_id += 1
	f.species = species
	var weights: Vector2 = FishDB.get_species(species).weight
	f.weight = lerpf(weights.x, weights.y, 0.86)
	f.pos = at
	f.home = f.pos
	f.goal = f.pos
	f.goal_left = 90.0
	shoal.fish[f.id] = f
	shoal._spawn.rpc(f.id, species, f.weight, f.pos)
	if not await until(func() -> bool: return player.line == Player.Line.BITE, 18.0):
		return null
	return f


func _courses() -> void:
	for id: int in [RaceCourses.HOME, RaceCourses.LIGHT, RaceCourses.ARCHES]:
		if not world.racing.courses.has(id):
			check(false, "ready course %d exists" % id)
			continue
		var course: Dictionary = world.racing.courses[id]
		var dive: bool = course.dive
		if dive:
			check(course.gates.size() >= 7, "the dive course passes through two arches")
		var from: Vector3 = course.at
		var ship := world.shipyard._new_ship(1000 - id, from, 0.0, Ship.WALNUT if dive else Ship.ACORN)
		var clean := true
		for gate: Dictionary in course.gates:
			var to: Vector3 = gate.target
			var take := _pilot_leg(ship, from, to, gate)
			if not take:
				print("BLOCK  %s %s -> %s" % [course.name, from, to])
				clean = false
			from = to
		check(clean, "%s simple pilot clears ground, reef and the island patches" % course.name)
		check(world.racing.standings(id, "swim").size() == 10, "%s has islander times" % course.name)
		world.shipyard.ships.erase(ship.id)
		ship.queue_free()
	var beside_old_sites := true
	for course: Dictionary in world.racing.courses.values():
		var from: Vector3 = course.at
		for gate: Dictionary in course.gates:
			for isle in world.isles.land.plans.size():
				var plan: Dictionary = world.isles.land.plans[isle]
				for variant in plan.sites.size():
					var near := world.isles.land.center(isle, variant)
					var point := Geometry2D.get_closest_point_to_segment(near, Vector2(from.x, from.z), Vector2(gate.target.x, gate.target.z))
					beside_old_sites = beside_old_sites and point.distance_to(near) > plan.radius + 3.0
			from = gate.target
	check(beside_old_sites, "ready courses also clear the alternate sites for all five islands")
	var gate := {"at": Vector3.ZERO, "side": Vector3.RIGHT, "reach": 6.0}
	check(not RaceCourses.passed(gate, Vector3(-2, 0, -4), Vector3(-2, 0, 4)), "wrong side of a buoy never counts")
	check(not RaceCourses.passed(gate, Vector3(2, -8, -4), Vector3(2, -8, 4)), "a submarine too far below a buoy misses it")


func _pilot_leg(ship: Ship, from: Vector3, to: Vector3, gate: Dictionary) -> bool:
	var direction := to - from
	ship.rotation.y = atan2(-direction.x, -direction.z)
	var at := from
	var n := maxi(1, ceili(direction.length() / 0.65))
	for i in range(1, n + 1):
		var next := from.lerp(to, float(i) / n)
		var step := next - at
		var arrived := ship.sweep(at, step)
		if arrived.distance_squared_to(next) > 0.004:
			print("COLLISION at ", next, " ground ", world.terrain.height(next.x, next.z))
			return false
		at = arrived
		ship.global_position = at
	return RaceCourses.passed(gate, from, at)


func _place(kind: String, at: Vector3, yaw := 0.0) -> int:
	me().teleport(at + Vector3(0, -1.25, 2.0))
	await wait(0.28)
	var next := world.base._next_id
	var why := world.base.build(kind, Vector3i.ZERO, 0, at, yaw)
	if not why.is_empty():
		print("REFUSED  ", kind, " ", at, " ", why)
	await wait(0.28)
	return next if world.base.pieces.has(next) else 0


func _built() -> void:
	Save.give({"wood": 72, "rope": 30, "plank": 20, "copper": 20})
	var bell := await _place("start_bell", BELL)
	var marks: Array[int] = []
	for at: Vector3 in COURSE:
		marks.append(await _place("race_buoy", at))
	var numbered := bell > 0 and not marks.has(0) and world.racing.count_buoys(bell) == 3
	if numbered:
		for i in marks.size():
			var piece: Base.Piece = world.base.pieces[marks[i]]
			numbered = numbered and piece.parts.race_number.text == str(i + 1)
	check(numbered, "three floats associate and number themselves")
	if bell == 0 or marks.has(0):
		return
	var other_at := BELL + OTHER
	var other := await _place("start_bell", other_at)
	for at: Vector3 in COURSE:
		await _place("race_buoy", at + OTHER)
	var before := Save.count("rope")
	var paid := {"wood": 2, "rope": 1}
	Save.take(paid)
	var ticket := world.base._hold_payment(paid, [])
	world.racing._request_piece.rpc_id(1, "race_buoy", BELL + Vector3(98, 0, 0), 0.0, paid, {}, ticket, "")
	world.racing._request_piece.rpc_id(1, "race_buoy", BELL + OTHER + Vector3(8, 0, -3), 0.0, paid, {}, ticket, "")
	check(world.racing.count_buoys(bell) == 3 and world.racing.count_buoys(other) == 3 and Save.count("rope") == before, "far and repeated build requests change neither course nor pack")
	me().teleport(BELL + Vector3(0, -1.25, 1))
	await wait(0.30)
	await _ring(bell)
	check(world.racing.sessions.has(bell) and not world.racing.view.is_empty(), "ringing admits a nearby swimmer")
	if not world.racing.sessions.has(bell):
		return
	await wait(3.20)
	await _swim(COURSE[2] + Vector3(2.35, -1.25, 0))
	var key := world.racing._key(bell, "swim")
	var ghost := world.racing._ghost_key(bell, "swim")
	check(world.racing.records.has(key) and Save.race_bests.has(ghost), "passing the gates in order records a time and ghost")
	if Save.race_bests.has(ghost):
		var path: String = Save.race_bests[ghost].path
		check(path.length() <= 1024 and RaceProfile.points(path).size() > 3, "ghost is a sparse trace at most 1 kB")
	await _sail_gate_course(bell)
	me().teleport(BELL + Vector3(0, -1.25, 1))
	await wait(0.8)
	await _ring(bell)
	check(world.racing._ghost != null, "the same course brings back the personal ghost")
	# Change a different course first, then the course with the pending run.
	var unrelated: Dictionary = world.racing.courses.get(other, {})
	if not unrelated.is_empty() and not unrelated.gates.is_empty():
		var mark: int = world.racing.built[other].keys()[0]
		world.base._remove.rpc(mark)
		check(world.racing.sessions.has(bell), "editing a second course leaves the first countdown running")
	world.base._remove.rpc(marks[0])
	check(not world.racing.sessions.has(bell) and world.racing.view.is_empty(), "taking down a buoy cancels its race cleanly")
	var replacement := await _place("race_buoy", COURSE[0])
	check(replacement > marks[-1] and world.racing.count_buoys(bell) == 3
		and world.base.pieces[replacement].parts.race_number.text == "3", "a new buoy goes at the end of the order")


func _sail_gate_course(bell: int) -> void:
	var boat := world.shipyard._new_ship(1800, BELL + Vector3(0, 0, 1), -PI * 0.5, Ship.ACORN)
	boat.crew[0] = me().id
	world.shipyard.riders[me().id] = boat
	await wait(0.85)
	await _ring(bell)
	var starts: bool = world.racing.view.get("kind", "") == Ship.ACORN
	if starts:
		await wait(3.15)
		me().yaw = -PI * 0.5
		me().pitch = 0.0
		press("forward")
		await until(func() -> bool: return world.racing.records.has(world.racing._key(bell, Ship.ACORN)), 9.0)
		press("forward", false)
	check(starts and world.racing.records.has(world.racing._key(bell, Ship.ACORN)), "the Acorn sails the same route into its own list")
	world.shipyard.riders.erase(me().id)
	world.shipyard.ships.erase(boat.id)
	boat.queue_free()


func _trophies() -> void:
	var ribbon := ""
	for kind: String in RacePieces.RIBBONS:
		if Save.count(kind) > 0:
			ribbon = kind
			break
	check(not ribbon.is_empty(), "a winning catch earns a ribbon in the pack")
	if ribbon.is_empty():
		return
	var at := Vector3(0, Scenery.DECK, -38)
	me().teleport(at + Vector3(0, 0.10, 2.4))
	await wait(0.3)
	var shelf := world.base._next_id
	var why := world.base.build("trophy_shelf", Vector3i.ZERO, 0, at, 0.0)
	await wait(0.35)
	var model := world.base._next_id
	var label := RacePieces.inscription(ribbon)
	var count := Save.count(ribbon)
	var ribbon_at := at + Vector3.UP * float(RacePieces.SHELVES.back())
	if why.is_empty():
		why = world.base.build(ribbon, Vector3i.ZERO, 0, ribbon_at, 0.0)
	if not why.is_empty():
		print("TROPHY placement ", why)
	await wait(0.35)
	var hung: Base.Piece = world.base.pieces.get(model)
	check(world.base.pieces.has(shelf) and hung != null and hung.data.inscription == label and Save.count(ribbon) == count - 1,
		"the shelf holds a ribbon with its own contest and day")
	if hung != null:
		world.base.take_down(model)
		await wait(0.15)
		var tags: Array = Save.contest_ribbons.get(ribbon, [])
		check(Save.count(ribbon) == count and tags.has(label), "taking down a ribbon returns the piece and its inscription")
	Save.give({"race_cup": 1})
	var cup := world.base._next_id
	var cup_at := at + Vector3.UP * float(RacePieces.SHELVES[1])
	var cup_why := world.base.build("race_cup", Vector3i.ZERO, 0, cup_at, 0.0)
	await wait(0.35)
	check(cup_why.is_empty() and world.base.pieces.has(cup) and Save.count("race_cup") == 0, "the middle shelf holds a small cup")


func _ring(bell: int) -> void:
	var at: Vector3 = world.racing.courses[bell].at
	face(at + Vector3.UP * 1.1)
	await wait(0.18)
	await tap("interact")


func _swim(to: Vector3) -> void:
	press("forward")
	await until(func() -> bool:
		var flat := Vector2(to.x - me().global_position.x, to.z - me().global_position.z)
		if flat.length() < 0.75:
			return true
		me().yaw = atan2(-flat.x, -flat.y)
		me().pitch = 0.0
		return false, 14.0)
	press("forward", false)


func _saves() -> void:
	var key := world.racing._key(RaceCourses.HOME, Ship.ACORN)
	world.racing.records[key] = [{"id": FishingContest.token(1), "name": "Red", "seconds": 61.0}]
	var state := world.contest.save_state().duplicate(true)
	var best := Save.race_bests.duplicate(true)
	var money := Save.money
	var pieces := world.base.save_state().size()
	var slot := World.world_path(Save.world_slot)
	world.save_world()
	Save.store()
	Net.leave()
	await wait(0.25)
	Save.race_bests.clear()
	Save.load_file()
	Net.play_solo()
	await wait(0.35)
	check(Save.race_bests.size() == best.size() and best.keys().all(func(key: String) -> bool:
		var restored: Dictionary = Save.race_bests.get(key, {})
		return not restored.is_empty() and restored.path == best[key].path and absf(restored.seconds - best[key].seconds) < 0.001),
		"player reload keeps ghost path and time")
	check(world.contest.prizes == state.prizes and Save.money == money, "saved sunset prizes do not pay again")
	check(world.base.save_state().size() == pieces and world.racing.records.has(key) and world.racing.records[key][0].seconds == 61.0,
		"world reload keeps the floats and times")
	var f := FileAccess.open(slot, FileAccess.READ)
	var old: Dictionary = f.get_var()
	f.close()
	Net.leave()
	old.erase("contest")
	old.erase("race_times")
	f = FileAccess.open(slot, FileAccess.WRITE)
	f.store_var(old)
	f.close()
	Net.play_solo()
	await wait(0.35)
	check(world.contest.contest_day > 0 and world.base.save_state().size() == pieces and world.racing.courses.has(RaceCourses.HOME), "old world opens with the same pieces and ready courses")


func _load_cost() -> void:
	var at := Vector3(12, -1.7, -81)
	var runs := {}
	var swimmers: Array[Player] = []
	for n in 32:
		var swimmer := Player.new()
		swimmer.setup(n + 100, false, world)
		world.add_child(swimmer)
		swimmer.position = at
		swimmer.net_position = at
		world.players[swimmer.id] = swimmer
		swimmers.append(swimmer)
		var run := RaceMeet.Run.new()
		run.kind = "swim"
		run.last = at
		runs[swimmer.id] = run
		world.racing.entries[swimmer.id] = RaceCourses.HOME
	var pieces := world.base.pieces.duplicate()
	for n in Base.MAX_PIECES - pieces.size():
		world.base.pieces[2000 + n] = Base.Piece.new()
	world.racing.sessions[RaceCourses.HOME] = {"runs": runs, "elapsed": 1.0}
	var peak := 0
	var start_us := Time.get_ticks_usec()
	for frame in 120:
		for swimmer in swimmers:
			swimmer.net_position.x = at.x + float(frame) * 0.038
		var step := Time.get_ticks_usec()
		world.racing._physics_process(1.0 / 60.0)
		peak = maxi(peak, Time.get_ticks_usec() - step)
	var cost := float(Time.get_ticks_usec() - start_us) / 120.0
	print("MEASURE 32 swimmers and 2000 pieces, %.1f us/frame average, %d us peak race tick" % [cost, peak])
	check(cost < 1400.0 and runs.size() == 32, "the active race tick stays bounded with 32 swimmers")
	world.base.pieces = pieces
	world.racing.sessions.erase(RaceCourses.HOME)
	for swimmer in swimmers:
		world.racing.entries.erase(swimmer.id)
		world.players.erase(swimmer.id)
		swimmer.queue_free()


func _signal(label: String) -> void:
	FileAccess.open(sync.path_join(label), FileAccess.WRITE).store_8(1)


func _seen(label: String) -> bool:
	return FileAccess.file_exists(sync.path_join(label))


func _host() -> void:
	var fail := Net.host({"port": coop_port(PORT)})
	check(fail.is_empty(), "host opens a race world")
	_quiet()
	Save.give({"wood": 40, "rope": 30, "plank": 20, "copper": 20})
	var bell := await _place("start_bell", BELL)
	for at: Vector3 in COURSE:
		await _place("race_buoy", at)
	var other := await _place("start_bell", BELL + OTHER)
	for at: Vector3 in COURSE:
		await _place("race_buoy", at + OTHER)
	_signal("ready")
	var joined := await until(func() -> bool: return world.players.size() == 2 and _seen("positioned"), POLL)
	check(joined and bell > 0 and other > 0, "guest receives both built courses")
	if not joined or bell == 0 or other == 0:
		return
	var guest := multiplayer.get_peers()[0]
	me().teleport(BELL + OTHER + Vector3(0, -1.25, 1))
	await wait(0.25)
	var good := await until(func() -> bool: return world.racing.entries.has(guest), POLL)
	check(good and world.racing.entries.get(guest) == bell, "host approves the guest bell and assigns the run")
	if good:
		await _ring(other)
		check(world.racing.sessions.size() == 2 and world.racing.entries.get(1) == other, "two courses time independent groups")
		await wait(3.2)
		await _swim(COURSE[2] + OTHER + Vector3(2.35, -1.25, 0))
		var key := world.racing._key(bell, "swim")
		var own := world.racing._key(other, "swim")
		var finished := await until(func() -> bool: return world.racing.records.has(key), 13.0)
		check(finished and world.racing.records[key][0].id == FishingContest.token(guest),
			"host awards the guest time from observed swimmer positions")
		check(world.racing.records.has(own) and world.racing.records[own][0].id == FishingContest.token(1),
			"the other course records the host time separately")

	world.shoal.clear()
	_day(0)
	_signal("finished")
	var player: Player = world.players.get(guest)
	var cast := await until(func() -> bool: return player.line == Player.Line.OUT and player.hook.y < -3.7, 15.0)
	if cast:
		await _offer_fish(player, FishDB.ids().find("sprat"), player.hook)
		var token := FishingContest.token(guest)
		var landed := await until(func() -> bool:
			return is_finite(float(world.contest.entries.get(token, {}).get("score", -INF))), 23.0)
		check(landed, "host judges a guest's landed sprat")
		Clock.now = Clock.DAY * (Clock.NIGHT_AT + 0.002)
		await wait(0.3)
		var receipt: Dictionary = world.contest.prizes.get(token, {})
		check(not receipt.is_empty() and receipt.count == 1, "host saves one guest prize")
		world.contest.deliver(guest)
	else:
		check(false, "guest casts on the host")
	me().teleport(BELL + Vector3(0, -1.25, 1))
	await wait(0.3)
	_signal("rejoin")
	var racing := await until(func() -> bool: return world.racing.entries.has(guest), 10.0)
	var gone := racing and await until(func() -> bool: return not world.players.has(guest), 10.0)
	check(gone and not world.racing.entries.has(guest) and world.racing.entries.has(1),
		"a leaving racer drops out while the other racer keeps going")
	var done := await until(func() -> bool: return _seen("done"), 15.0)
	check(done, "guest confirms the saved prize and rejoins to watch")


func _guest() -> void:
	var ready := await until(func() -> bool: return _seen("ready"), POLL)
	if not ready:
		check(false, "host becomes ready")
		return
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	var joined := await until(func() -> bool: return me() != null and world.racing.bells.size() == 2, POLL)
	check(joined, "guest sees the host's bells and buoys")
	if not joined:
		return
	var bell: int = world.racing.bells.keys()[0]
	world.racing.ring.rpc_id(1, bell)
	await wait(0.4)
	check(world.racing.view.is_empty(), "distant guest cannot ring the bell")
	me().teleport(BELL + Vector3(0, -1.25, 1))
	await wait(0.8)
	_signal("positioned")
	await wait(0.8)
	await _ring(bell)
	var starts := await until(func() -> bool: return not world.racing.view.is_empty(), POLL)
	check(starts, "guest sees the host countdown")
	if starts:
		await wait(3.25)
		await _swim(COURSE[2] + Vector3(2.35, -1.25, 0))
		var kept := await until(func() -> bool: return not Save.race_bests.is_empty(), 7.0)
		check(kept and world.racing.view.is_empty(), "guest gets a timed finish and saves its trace")

	var settled := await until(func() -> bool: return _seen("finished"), 10.0)
	if settled:
		Settings.now.fishing = 0
		me().teleport(PIER)
		me().yaw = 0.0
		me().pitch = -0.06
		me().hold("rod")
		await wait(0.4)
		var before := Save.money
		var cast := await cast_to(0.94, 4.0)
		var bite := cast and await until(func() -> bool: return me().line == Player.Line.BITE, 17.0)
		if bite:
			await tap("reel")
			press("reel")
			await until(func() -> bool: return not Save.bag.is_empty(), 22.0)
			press("reel", false)
		check(bite and not Save.bag.is_empty(), "guest lands the contest fish with normal controls")
		var paid := await until(func() -> bool: return Save.money > before, 9.0)
		await wait(0.5)
		check(paid and Save.contest_receipts.size() == 1 and Save.contest_receipts.values()[0][0] == 1,
			"repeat prize delivery pays the guest once (paid %s, %s)" % [paid, Save.contest_receipts])
	if await until(func() -> bool: return _seen("rejoin"), 7.0):
		me().teleport(BELL + Vector3(0.1, -1.25, 1))
		await wait(0.65)
		await _ring(bell)
		var entered := await until(func() -> bool: return not world.racing.view.is_empty(), 5.0)
		check(entered, "guest enters the second countdown")
		Net.leave()
		await wait(0.8)
		Net.join("127.0.0.1:%d" % coop_port(PORT))
		var watching := await until(func() -> bool: return Net.active and world.racing._watch.has(bell), 9.0)
		check(watching and world.racing.view.is_empty(), "late guest can watch the run without joining it")
	_signal("done")
