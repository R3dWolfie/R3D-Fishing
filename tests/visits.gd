extends Bot
## Somebody rows over: beside your boat at sea, and to the pier when you're home.

const Fixture := preload("res://tests/neighbour_fixture.gd")

var _role := "solo"
var _sync := ""
var v: BoatVisits
var _got := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	Engine.max_fps = 90
	await start()
	v = world.neighbours.visits
	Settings.now.pause = 0
	Settings.now.bubbles = true
	world.lurker.set_physics_process(false)
	world.base.gave.connect(func(items: Dictionary) -> void: _got.merge(items, true))
	if _role == "guest":
		await _guest()
	else:
		await _home_and_sea()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _mark(what: String) -> void:
	FileAccess.open(_sync.path_join(what), FileAccess.WRITE).close()


func _seen(what: String) -> bool:
	return FileAccess.file_exists(_sync.path_join(what))


func _phase(what: String, seconds: float) -> bool:
	return await until(func() -> bool: return v.visit.get("phase", "") == what, seconds)


func _home_and_sea() -> void:
	Save.world_rules[0] = {"rain": 0, "free_building": true, "hunger": 0.0, "thirst": 0.0}
	if _role == "solo":
		Net.play_solo()
	else:
		var port := coop_port(18996)
		check(Net.host({"port": port}).is_empty(), "host opened the world")
	Clock.now = Clock.DAY * 0.2
	var fixture := Fixture.new()
	for x in 3:
		for z in 3:
			fixture.put("floor", Vector3i(1 + x, 0, -15 + z))
	fixture.prop("campfire", Vector3(9.0, 1.3, -38.0))
	world.base.load_state(fixture.rows)
	show_home()
	world.neighbours.rooms.index()
	if _role == "host":
		_mark("ready")
		check(await until(func() -> bool: return world.players.size() == 2, 20.0), "a guest came")
	await wait(0.3)
	await _at_sea()
	if _role == "solo":
		await _at_home()


func _at_sea() -> void:
	var yard := world.shipyard
	var at := Vector3(20, 0, -78)
	var boat := yard._new_ship(40, Vector3(at.x, Ocean.height(at.x, at.z), at.z), 0.4, Ship.ACORN)
	boat.look_finished()
	yard._publish(boat)
	me().teleport(at + Vector3(1.6, -0.4, 0.3))
	await wait(0.4)
	yard.order(boat.id, "board")
	check(await until(func() -> bool: return boat.rider(me().id) == 0, 2.0), "aboard, out at sea")
	if _role == "host":
		_mark("at_sea")
		await until(func() -> bool: return _seen("guest_aboard"), 12.0)
	v.next = 0.0
	await wait(2.0)
	check(v.visit.is_empty(), "nobody comes the moment you stop")
	check(await until(func() -> bool:
		v.next = minf(v.next, 0.0)
		return v.visit.get("phase", "") == "rowing", 14.0), "somebody rows over while the boat lies still")
	if v.visit.is_empty():
		return
	var from: Vector3 = NeighbourPose.read(v.visit.plan).at
	check(from.distance_to(boat.global_position) > 35.0 and world.terrain.height(from.x, from.z) < -0.6, "from %.0f m off, over water" % from.distance_to(boat.global_position))
	check(v.actor != null and v.actor.who == v.visit.who, "and %s can be seen coming" % v.visit.who)
	check(await _phase("beside", 24.0), "they come alongside")
	await wait(0.4)
	var off := v.actor.global_position.distance_to(boat.global_position)
	check(off > 2.6 and off < 6.0 and absf(v.actor.global_position.y - Ocean.height(v.actor.global_position.x, v.actor.global_position.z)) < 0.4, "%.1f m beside the boat, on the water" % off)
	check(v.actor._boat.visible and v.actor._gear.rod.visible and v.actor.critter.sitting, "sitting in their boat with a line out")
	check(v.actor.speech._line != null, "they say hello")
	face(v.actor.global_position + Vector3.UP * 0.9)
	await wait(0.15)
	check(me().hands.prompt.begins_with("E  Talk to"), "you can talk from your seat (%s)" % me().hands.prompt)
	var gift: String = NeighbourPeople.PEOPLE[v.visit.who].parcel
	var had := Save.count(gift)
	await tap("interact")
	check(await until(func() -> bool: return Save.count(gift) == had + 1, 2.0), "a present: %s" % gift)
	check(boat.rider(me().id) == 0, "talking doesn't put you in the water")
	for i in 3:
		await wait(0.8)
		await tap("interact")
	check(Save.count(gift) == had + 1, "one present is enough")
	if _role == "host":
		_mark("beside")
		await until(func() -> bool: return _seen("guest_saw"), 8.0)
	v.visit.until = Clock.now
	check(await _phase("leaving", 3.0), "and off home they go")
	check(await until(func() -> bool: return v.visit.is_empty() and v.actor == null, 30.0), "out of sight, out of the world")
	if _role == "host":
		await until(func() -> bool: return _seen("guest_done"), 5.0)
		return
	# Sail off in the middle of a visit.
	check(await until(func() -> bool:
		v.next = minf(v.next, 0.0)
		return v.visit.get("phase", "") == "rowing", 14.0), "another day, another visitor")
	boat.global_position += Vector3(14, 0, 0)
	check(await _phase("leaving", 2.0), "sailing off sends them home kindly")
	await until(func() -> bool: return v.visit.is_empty(), 30.0)
	yard.order(boat.id, "leave")
	await wait(0.4)


func _at_home() -> void:
	me().teleport(Vector3(6.0, 1.4, -42.0))
	await wait(0.5)
	check(await until(func() -> bool:
		v.next = minf(v.next, 0.0)
		return v.visit.get("phase", "") == "landing", 6.0), "somebody rows to the pier")
	if v.visit.is_empty():
		return
	check(await _phase("walking", 26.0), "ties up and climbs out")
	await wait(0.3)
	check(v.actor._boat.visible and v.actor._boat.top_level and v.actor._boat.global_position.distance_to(v.visit.dock) < 1.0, "the boat waits at the pier")
	check(await _phase("ashore", 30.0), "and walks over")
	await wait(0.3)
	var gap := v.actor.global_position.distance_to(me().global_position)
	check(gap > 0.7 and gap < 5.0, "%.1f m from where you stand (%v)" % [gap, v.actor.global_position])
	face(v.actor.global_position + Vector3.UP * 0.9)
	await wait(0.15)
	var gift: String = NeighbourPeople.PEOPLE[v.visit.who].parcel
	var had := Save.count(gift)
	check(me().hands.prompt.begins_with("E  Talk to"), "you can talk (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return Save.count(gift) == had + 1, 2.0), "another present: %s" % gift)
	# Walk off across the deck: they come along instead of waiting where you were.
	me().teleport(Vector3(3.3, 1.4, -38.8))
	check(await until(func() -> bool:
		var points: PackedVector3Array = v.visit.plan.points
		return v.visit.get("phase", "") == "ashore" and points[-1].distance_to(me().global_position) < 3.0, 6.0), "they come along when you move off")
	var caught := await until(func() -> bool: return v.actor.global_position.distance_to(me().global_position) < 2.7, 9.0)
	var plan_end: PackedVector3Array = v.visit.plan.points
	check(caught, "and catch up (%.1f m, plan ends %.1f m away, %s)" % [v.actor.global_position.distance_to(me().global_position),
		plan_end[-1].distance_to(me().global_position), v.visit.phase])
	check(v.visit.plan.get("moored", Vector3.INF) == v.visit.dock, "their boat stays tied up meanwhile")
	check(v._about_home(me()).size() >= 4 and v._about_home(me()).all(func(l: String) -> bool: return not "%" in l), "they have something to say about the place")
	var lines := {}
	for i in 40:
		v.visit.turn += 1
		for cue: String in ["intro", "idle", "work", "day", "evening"]:
			lines[NeighbourWords.line(v.visit.who, cue, "", i)] = true
	check(lines.size() >= 10, "%d lines of their own" % lines.size())
	v.visit.until = Clock.now
	check(await _phase("back", 2.0), "says goodbye")
	check(await _phase("leaving", 30.0), "walks back to the boat")
	check(v.actor._boat.visible and not v.actor._boat.top_level or await until(func() -> bool: return not v.actor._boat.top_level, 1.0), "and gets in")
	check(await until(func() -> bool: return v.visit.is_empty(), 30.0), "rows home")
	Clock.now = floorf(Clock.now / Clock.DAY) * Clock.DAY + Clock.DAY * 0.8
	v.next = 0.0
	await wait(2.0)
	check(v.visit.is_empty(), "nobody comes at night")


func _guest() -> void:
	if not await until(func() -> bool: return _seen("ready"), 20.0):
		check(false, "found the host")
		return
	check(Net.join("127.0.0.1:%d" % coop_port(18996)).is_empty(), "guest joins")
	check(await until(func() -> bool: return _seen("at_sea") and world.shipyard.ships.has(40), 20.0), "guest sees the boat")
	var boat: Ship = world.shipyard.ships[40]
	me().teleport(boat.global_position + Vector3(1.6, -0.4, 0.2))
	await wait(0.4)
	world.shipyard.order(40, "board")
	check(await until(func() -> bool: return boat.rider(me().id) == 1, 3.0), "guest boards too")
	_mark("guest_aboard")
	check(await until(func() -> bool: return v.actor != null, 30.0), "guest sees the visitor coming")
	check(await until(func() -> bool: return _seen("beside"), 40.0), "and arriving")
	await wait(0.2)
	check(v.actor != null and v.actor.global_position.distance_to(boat.global_position) < 6.5 and v.actor._gear.rod.visible, "in the same place (%s)" % ("nobody" if v.actor == null else "%v, boat %v, %s" % [v.actor.global_position, boat.global_position, v.actor.plan.job]))
	if v.actor != null:
		face(v.actor.global_position + Vector3.UP * 0.9)
		await wait(0.2)
		var gift: String = NeighbourPeople.PEOPLE[v.actor.who].parcel
		var had := Save.count(gift)
		await tap("interact")
		check(await until(func() -> bool: return Save.count(gift) == had + 1, 3.0), "guest gets a present of their own")
	_mark("guest_saw")
	check(await until(func() -> bool: return v.actor == null, 60.0), "and sees them go")
	_mark("guest_done")
