extends Bot
## The island cable: the house, the trip with the drum, lamps at night, what's left over and what it brings.
## Alone, then a host and a guest: tools/test.sh island_cable [--solo|--coop]. PART=trip for one of them,
## PART=econ measures days with small and big power plants.

const Fixture := preload("res://tests/neighbour_fixture.gd")
const PARTS := ["data", "build", "spare", "trip", "waits", "night", "money", "saved", "bad", "said"]
const TUCK := 4

var _role := "solo"
var _sync := ""
var b: Base
var c: IslandCable
var said: Array[String] = []
var at := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	Engine.max_fps = 0 if _role == "solo" else 90
	await start()
	Settings.now.pause = 0
	world.lurker.set_physics_process(false)
	b = world.base
	c = world.island_cable
	b.said.connect(func(words: String) -> void: said.append(words))
	match _role:
		"solo": await _solo()
		"host": await _host()
		"guest": await _guest()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _write(what: String, words := "x") -> void:
	var f := FileAccess.open(_sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(words)
	f.close()
	DirAccess.rename_absolute(_sync.path_join(what + ".tmp"), _sync.path_join(what))


func _read(what: String, seconds := 60.0) -> String:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)
	return FileAccess.get_file_as_string(_sync.path_join(what))


func _solo() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	Net.play_solo()
	Controls.set_menu_open(false)
	var only := OS.get_environment("PART")
	for part: String in PARTS + ["econ"]:
		if part in only.split(",") or only.is_empty() and part != "econ":
			await call("_" + part)


func _p() -> Base.Piece:
	return b.pieces.get(at.get("house", 0))


func _line(isle: int) -> Dictionary:
	return CableData.lines(_p()).get(isle, {})


## A deck beside the pier with the cable house on it and whatever else. extra: [[kind, x, z, data], ...]
func _home(extra := [], part := 0.3, data := {}) -> void:
	world.shipyard.reset()
	c.reset()
	var f := Fixture.new()
	for z in range(-15, -10):
		for x in range(1, 6):
			f.put("floor", Vector3i(x, 0, z))
	at = {"house": f.prop(CableData.HOUSE, Vector3(6.4, 1.3, -37.0), 0.0, CableData.fresh(Cafe.my_key(), "Hazel").merged(data, true))}
	for row: Array in extra:
		at[row[0] + (str(row[4]) if row.size() > 4 else "")] = f.prop(row[0], Vector3(row[1], 1.3, row[2]), 0.0, (row[3] as Dictionary).duplicate(true))
	Clock.now = Clock.DAY * (3.0 + part)
	b.load_state(f.rows)
	_p().data.day = Clock.day()
	me().teleport(Vector3(6.4, 1.4, -35.2))
	await wait(0.4)


## The power's own steps, one after the other, as while you sleep.
func _run(seconds: float, step := 1.0) -> void:
	var done := 0.0
	while done < seconds:
		Clock.now += step
		b.power.step(step, Clock.now)
		if c._left < 90.0 and posmod(int(done), 5) == 0:
			c.tick(0.2)
		done += step


func _wired(isle: int, by := "") -> void:
	var end := c.post_at(isle)
	_p().data.lines[isle] = CableData.line(PackedVector2Array([Vector2(6.4, -37), Vector2(end.x, end.z)]), by)
	if not isle in _p().data.order:
		_p().data.order.append(isle)
	b._tell(_p())


func _prompt() -> String:
	return me().hands.prompt.replace("\n", " / ")


func _look(to: Vector3) -> void:
	face(to)
	await wait(0.12)
	face(to)
	await wait(0.08)


func _at_house() -> void:
	me().teleport(_p().pos + Vector3(0, 0.1, 1.9))
	await wait(0.1)
	await _look(_p().pos + Vector3.UP * 0.8)


func _spread(rows: Array) -> bool:
	return rows.all(func(line: String) -> bool: return line.length() <= 76)


# ------------------------------------------------------------------ the parts

func _data() -> void:
	var idea: Dictionary = Ideas.LIST[CableData.IDEA]
	check(idea.price == 4000 and idea.needs == "first_sparks" and idea.branch == "Power" and idea.card == Vector2i(2, 1), "Island cable is $4000, after First sparks")
	var cards := Ideas.LIST.values().filter(func(i: Dictionary) -> bool: return i.branch == "Power").map(func(i: Dictionary) -> Vector2i: return i.card)
	check(cards.size() == cards.reduce(func(seen: Dictionary, i: Vector2i) -> Dictionary: seen[i] = true; return seen, {}).size(), "no two cards lie on each other")
	check(Topics.IDEAS.has(CableData.IDEA) and Ideas.for_piece(CableData.HOUSE) == CableData.IDEA, "it shows once sparks are known")
	var info: Dictionary = Pieces.LIST[CableData.HOUSE]
	var box := Pieces.sample(CableData.HOUSE).get_aabb()
	check(box.size.x < info.size.x + 0.12 and box.size.z < info.size.z + 0.12 and box.end.y < info.size.y + 0.12 and box.position.y > -0.35, "as big as it looks (%.2v in %.2v)" % [box.size, info.size])
	check(not Cabin.allowed(CableData.HOUSE).is_empty(), "it stays ashore: %s" % Cabin.allowed(CableData.HOUSE))
	check(info.cost.keys().all(func(id: String) -> bool: return Items.LIST.has(id)), "made of things there are")
	# A way: points, back along it, and fewer of them.
	var way := PackedVector2Array([Vector2.ZERO])
	for i in 40:
		var spot := Vector2(i * 2.0, 0)
		var keeps := CableData.go_on(way, spot)
		if keeps >= 0:
			IslandCable._wound(way, keeps, spot)
	check(way.size() == 20 and is_equal_approx(CableData.length(way), 76.0), "a point every four metres (%d, %.0f m)" % [way.size(), CableData.length(way)])
	for i in 30:
		var spot := Vector2(78.0 - i * 2.0, 1.0)
		var keeps := CableData.go_on(way, spot)
		if keeps >= 0:
			IslandCable._wound(way, keeps, spot)
	check(way.size() < 9 and CableData.length(way) < 30.0, "turning round winds it in again (%d, %.0f m)" % [way.size(), CableData.length(way)])
	check(CableData.thinned(PackedVector2Array([Vector2.ZERO, Vector2(4, 0.1), Vector2(8, 0), Vector2(8, 6)])) == PackedVector2Array([Vector2.ZERO, Vector2(8, 0), Vector2(8, 6)]), "straight bits need no points")
	var moved := CableData.from_new(PackedVector2Array([Vector2.ZERO, Vector2(50, 0), Vector2(100, 0)]), Vector2(60, 10))
	check(moved == PackedVector2Array([Vector2(60, 10), Vector2(50, 0), Vector2(100, 0)]), "a house somewhere else joins where it's closest")
	var sum := 0
	var wants := 0.0
	for isle: int in world.isles.sites:
		var pays := CableData.full_night(isle, world.isles.sites[isle].center)
		print("NOTE  %s: %d sparks a night, $%.2f for a hundred, $%d" % [CableWords.isle_name(isle), CableData.WANTS[isle], CableData.rate(world.isles.sites[isle].center), pays])
		sum += pays
		wants += CableData.WANTS[isle]
	check(world.isles.sites.size() == 5 and CableData.WANTS.reduce(func(seen: Dictionary, i: float) -> Dictionary: seen[i] = true; return seen, {}).size() == 5, "each wants another amount")
	check(CableData.rate(world.isles.sites[3].center) > CableData.rate(world.isles.sites[4].center) * 1.15, "further away pays a bit more")
	check(4000.0 / sum > 6.0 and 4000.0 / sum < 8.0, "all five, all night: $%d for %d sparks, $4000 in %.1f days" % [sum, wants, 4000.0 / sum])
	for isle in 5:
		for words: String in CableWords.LINES[isle]:
			if words.contains("!") or words.contains("—") or words.length() > 90:
				check(false, "a plain line: %s" % words)


func _build() -> void:
	Ideas.bought.clear()
	await _home()
	b.load_state(b.save_state().filter(func(row: Array) -> bool: return row[1] != CableData.HOUSE))
	await wait(0.5)
	var spot := Vector3(6.4, 1.3, -37.0)
	me().teleport(Vector3(6.4, 1.4, -35.2))
	await wait(0.2)
	check(b.why_not(CableData.HOUSE, Vector3i.ZERO, 0, spot, 0.0).contains("Island cable"), "without the idea there's none")
	Ideas.grant(CableData.IDEA)
	Save.give(Pieces.cost_of(CableData.HOUSE, 0))
	var why := b.build(CableData.HOUSE, Vector3i.ZERO, 0, spot, 0.0)
	await wait(0.6)
	check(why.is_empty() and c.house() != null and Save.count("gear") == 0, "built for what it costs (%s)" % [why])
	at.house = c.house().id
	check(_p().data.owner == Cafe.my_key() and not _p().data.owner_name.is_empty(), "and it's mine")
	check(b.why_not(CableData.HOUSE, Vector3i.ZERO, 0, spot + Vector3(4, 0, 0), 0.0).begins_with("You have one"), "one is enough")
	_wired(TUCK, "somebody")
	_wired(1, Cafe.my_key())
	_p().data.lines[TUCK].jar = 900.0
	_p().data.tin = {Cafe.my_key(): 70, "somebody": 5}
	b._tell(_p())
	await wait(0.3)
	var had := Save.money
	b.take_down(at.house)
	await wait(0.7)
	check(c.house() == null and Save.count("gear") == 2 and Save.count("glass") == 4, "taken down it gives everything back")
	check(Save.money == had + 70 and int(world.cafe.earned.get("somebody", 0)) == 5, "and the money goes to whoever it's for")
	check(c.kept.get("lines", {}).size() == 2, "the cables stay in the sea")
	var saved: Dictionary = c.save_state().duplicate(true)
	c.reset()
	c.load_state(saved)
	why = b.build(CableData.HOUSE, Vector3i.ZERO, 0, Vector3(14.0, 1.3, -41.0), 0.0) if Save.room_for({}) else ""
	me().teleport(Vector3(14.0, 1.4, -39.4))
	await wait(0.2)
	if c.house() == null:
		why = b.build(CableData.HOUSE, Vector3i.ZERO, 0, Vector3(14.0, 1.3, -41.0), 0.0)
	await wait(0.9)
	at.house = c.house().id if c.house() != null else 0
	check(_p() != null and CableData.lines(_p()).size() == 2 and _p().data.order == [TUCK, 1] and is_equal_approx(_line(TUCK).jar, 900.0), "a new house has them again (%s)" % why)
	check(_line(TUCK).way[0] == Vector2(14, -41) and c.kept.is_empty(), "from where it stands now")
	Save.pack.clear()


func _spare() -> void:
	# Nothing makes sparks.
	await _home()
	check(CableWords.reading(c, _p()) == "No island has a cable yet", CableWords.reading(c, _p()))
	_wired(TUCK)
	await wait(0.3)
	check(CableWords.reading(c, _p()).begins_with("No sparks here yet"), CableWords.reading(c, _p()))
	# A warm kettle makes 5, day and night. A lamp takes 0.8, a machine 4, and a jar the rest.
	await _home([["warm_kettle", 9.0, -39.0, {}], ["shell_lamp", 9.0, -41.5, {}], ["spark_jar", 12.0, -40.0, {"sparks": 0.0}], ["printer", 12.5, -43.5, {"queue": []}]])
	_wired(TUCK)
	await wait(0.2)
	c._left = 1e6
	_run(20.0)
	check(float(_p().data.lines[TUCK].jar) == 0.0 and is_equal_approx(float(b.pieces[at.spark_jar].data.sparks), 20.0 * 4.2), "while your jar isn't full it gets everything (%.1f)" % b.pieces[at.spark_jar].data.sparks)
	c._left = 0.0
	await wait(2.4)
	check(CableWords.reading(c, _p()).begins_with("You have no sparks left over"), CableWords.reading(c, _p()))
	c._left = 1e6
	b.pieces[at.spark_jar].data.sparks = 180.0
	_run(1.0)
	var was: float = _p().data.lines[TUCK].jar
	_run(20.0)
	check(is_equal_approx(float(_p().data.lines[TUCK].jar) - was, 20.0 * 4.2), "once it's full the rest goes out: 5 made, 0.8 for the lamp, %.2f sold" % ((float(_p().data.lines[TUCK].jar) - was) / 20.0))
	check(is_equal_approx(float(b.pieces[at.spark_jar].data.sparks), 180.0), "and the jar stays full")
	HomeDial.forget()
	var dial := HomeDial.outlook(b.power, b.power._grid_of[at.house])
	check(dial.dry >= 1.0, "what goes to the islands doesn't worry the home dial")
	# Somebody else asks: first come your own things, whoever asks when.
	was = _p().data.lines[TUCK].jar
	var got := 0.0
	b.pieces[at.printer].kind = "scooter_stand"      # takes 2 a second when asked
	b.power.invalidate()
	_run(1.0)
	was = _p().data.lines[TUCK].jar
	for i in 20:
		_run(1.0)
		got += Power.take(at.printer, 2.0)
	b.power.step(1.0, Clock.now)
	check(is_equal_approx(got, 40.0) and absf(float(_p().data.lines[TUCK].jar) - was - 21.0 * 4.2 + 40.0) < 2.3, "a stand that takes 2 gets its %.0f, the island %.1f of what's left" % [got, float(_p().data.lines[TUCK].jar) - was])
	check(float(b.pieces[at.spark_jar].data.sparks) > 179.0, "and not from your jar (%.1f)" % b.pieces[at.spark_jar].data.sparks)
	b.pieces[at.printer].kind = "printer"
	# More used than made: nothing goes out, and never a spark from a jar.
	b.load_state(b.save_state())
	for i in 8:
		b._add.rpc(600 + i, "warm_basket", Vector3i.ZERO, 0, Vector3(4.0 + i * 1.3, 1.3, -45.6), 0.0, {}, false)
	b.power.rebuild()
	_run(1.0)
	was = _p().data.lines[TUCK].jar
	var jar := float(b.pieces[at.spark_jar].data.sparks)
	_run(15.0)
	check(float(_p().data.lines[TUCK].jar) == was and float(b.pieces[at.spark_jar].data.sparks) < jar - 50.0, "short of sparks at home the islands get none (%.1f from the jar for the home)" % (jar - float(b.pieces[at.spark_jar].data.sparks)))
	# Every spark is counted once.
	await _home([["warm_kettle", 9.0, -39.0, {}], ["warm_kettle", 11.0, -39.0, {}, 2]])
	for isle: int in [2, TUCK, 0]:
		_wired(isle)
	await wait(0.1)
	c._left = 1e6
	_p().data.lines[2].jar = CableData.WANTS[2] - 55.0
	_run(1.0)
	_run(40.0)
	var sum: float = _p().data.lines[2].jar - CableData.WANTS[2] + 55.0 + _p().data.lines[TUCK].jar + _p().data.lines[0].jar
	check(absf(sum - 40.0 * 10.0) < 0.5 and float(_p().data.lines[2].jar) == CableData.WANTS[2] and float(_p().data.lines[0].jar) == 0.0, "the first island first, then the next: %.0f of 400" % sum)
	# The switch.
	b._add.rpc(700, "power_switch", Vector3i.ZERO, 0, Vector3(9.0, 1.3, -36.5), 0.0, {"power_on": false}, false)
	await wait(0.1)
	_run(1.0)
	was = _p().data.lines[TUCK].jar
	_run(5.0)
	check(float(_p().data.lines[TUCK].jar) == was and CableWords.why_not(c, _p()) == "The switch has this grid off", "switched off: %s" % CableWords.why_not(c, _p()))
	# Everybody has enough.
	b.pieces[700].data.power_on = true
	for isle: int in [2, TUCK, 0]:
		_p().data.lines[isle].jar = CableData.WANTS[isle]
	c._left = 0.0
	await wait(2.6)
	check(CableWords.reading(c, _p()).begins_with("The islands have enough") and c.sends == 0.0, CableWords.reading(c, _p()))
	check(not world.base.power.title(b.pieces[at.warm_kettle]).contains("nothing uses"), "a generator knows it has something to do: %s" % world.base.power.title(b.pieces[at.warm_kettle]))


## Steers the boat we're in to somewhere, as a player would.
func _sail_to(ship: Ship, to: Vector3, near: float, seconds := 90.0) -> bool:
	var stuck := [0.0, 0.0]
	var ok := await until(func() -> bool:
		var off := (to - ship.global_position).slide(Vector3.UP)
		if off.length() < near:
			return true
		var turn := angle_difference(ship.rotation.y, atan2(-off.x, -off.z))
		if ship.motion.length() < 0.5:
			stuck[0] = float(stuck[0]) + get_physics_process_delta_time()
			if float(stuck[0]) > 3.0:
				stuck[0] = 0.0
				stuck[1] = 2.5
		else:
			stuck[0] = 0.0
		stuck[1] = float(stuck[1]) - get_physics_process_delta_time()
		if float(stuck[1]) > 0.0:
			press("forward", false)
			press("back")
			press("left")
			return false
		press("back", false)
		press("left", turn > 0.06)
		press("right", turn < -0.06)
		press("forward", absf(turn) < 1.2)
		return false, seconds)
	let_go()
	return ok


func _trip() -> void:
	await _home([["warm_kettle", 9.0, -39.0, {}]])
	await _at_house()
	check(_prompt().begins_with("E  Take the cable drum"), _prompt())
	check(_spread(me().hands.prompt.split("\n")), "two lines that fit")
	await tap("interact")
	await wait(0.4)
	check(c.carrier() == 1 and said.back().contains("on a boat"), "the drum is on my back: %s" % said.back())
	await _look(_p().pos + Vector3.UP * 0.8)
	check(_prompt().begins_with("E  Put the drum back"), _prompt())
	check(c.marks(me()).size() == 1 and c.marks(me())[0][2] == CableWords.isle_name(c.nearest(me().global_position)[0]), "the compass shows the way to %s" % c.marks(me())[0][2])
	var yard := world.shipyard
	var ship := yard._new_ship(yard._next_id, Vector3(5.5, 0.0, -66.0), 0.0, Ship.ACORN)
	me().teleport(Vector3(5.5, 1.3, -60.0))
	await wait(0.5)
	yard.order(ship.id, "board")
	await wait(0.2)
	if yard.aboard(1) == null:                       # too far from the pier's end, so from beside it
		me().teleport(ship.global_position + Vector3(0, 0.6, 2.6))
		await wait(0.2)
		yard.order(ship.id, "board")
		await wait(0.4)
	check(yard.aboard(1) == ship and ship.crew[0] == 1 and c.carrier() == 1, "aboard with it")
	await wait(0.3)
	var to := c.nearest(ship.global_position)
	check(_prompt().contains("The post on %s, %d m" % [CableWords.isle_name(to[0]), roundi(to[1])]), _prompt())
	var goal := c.post_at(TUCK)
	var began := Clock.now
	var ok := await _sail_to(ship, goal + Vector3(-3.4, 0, 6.5), 3.0, 120.0)
	var took := Clock.now - began
	check(ok, "sailed to Bobbin Hill in %.0f seconds (%.0f m off)" % [took, ship.global_position.distance_to(goal)])
	var way: PackedVector2Array = CableData.lay(_p()).way
	check(way.size() > 25 and way.size() < CableData.MOST and way[-1].distance_to(Vector2(ship.global_position.x, ship.global_position.z)) < 8.0, "the cable lies behind us, %d points, %.0f m" % [way.size(), CableData.length(way)])
	check(c.view._live.size() == ceili((way.size() - 1) / 10.0), "drawn in %d pieces" % c.view._live.size())
	ok = await _sail_to(ship, goal + Vector3(-2.9, 0, 1.5), 2.2, 30.0)
	await wait(0.8)
	if ship.global_position.distance_to(goal) > 4.6:
		yard.order(ship.id, "leave")
		await wait(0.3)
		me().teleport(goal + Vector3(0.9, 0.2, 1.2))
		await wait(0.3)
	check(c.carrier() == 1, "the drum comes along off the boat too")
	await _look(goal + Vector3.UP * 0.85)
	check(_prompt() == "E  Plug in the cable", _prompt())
	await tap("interact")
	await wait(0.4)
	check(CableData.lines(_p()).has(TUCK) and not _p().data.has("lay") and _p().data.order == [TUCK], "it's in")
	check(_line(TUCK).way.size() < way.size() and _line(TUCK).by == Cafe.my_key() and _line(TUCK).way[-1].distance_to(Vector2(goal.x, goal.z)) < 0.1, "%d corners are left of it" % _line(TUCK).way.size())
	check(await until(func() -> bool: return said.any(func(s: String) -> bool: return s.begins_with("Bobbin Hill has a cable")), 10.0), "a light comes along it: %s" % said.back())
	var lights: IsleLights = c.view._isles[TUCK]
	check(await until(func() -> bool: return lights.since > IsleLights.ALL_ON, 8.0) and lights.lit(), "and the lamps show what they can do")
	check(await until(func() -> bool: return not lights.lit(), 14.0), "then it's day again")
	if yard.aboard(1) != null:
		yard.order(ship.id, "leave")
		await wait(0.4)
	me().teleport(goal + Vector3(0.9, 0.2, 1.4))
	await wait(0.3)
	await _look(goal + Vector3.UP * 0.85)
	check(_prompt().begins_with("Bobbin Hill has"), _prompt())
	# Somewhere without a cable.
	me().teleport(c.post_at(0) + Vector3(0.9, 0.2, 1.4))
	await wait(0.4)
	await _look(c.post_at(0) + Vector3.UP * 0.85)
	check(_prompt() == "A socket for a cable from your cable house", _prompt())


## It can't be lost: whatever happens it waits, and the house winds it in.
## Every action of the house with the key the line names, in both sets.
func _said() -> void:
	var was: String = Settings.now.key_set
	for keys: String in ["classic", "block"]:
		Settings.put("key_set", keys)
		for item: String in ["", "rod"]:
			var with := "%s keys%s" % [keys, ", rod in the paws" if item else ""]
			await _home([], 0.3, {"tin": {Cafe.my_key(): 12}})
			me().hold("rod") if item else me().pick(5)
			await _at_house()
			var money := Save.money
			check(await tap_said("Take $12") and await until(func() -> bool: return Save.money == money + 12, 2.0), "%s: the coins out of the tin" % with)
			await wait(0.4)
			check(await tap_said("Take the cable drum") and await until(func() -> bool: return c.carrier() == 1, 2.0), "%s: the drum out" % with)
			await wait(0.4)
			check(await tap_said("Put the drum back") and await until(func() -> bool: return c.carrier() == 0 and not _p().data.has("lay"), 2.0), "%s: and back in" % with)
	Settings.put("key_set", was)


func _waits() -> void:
	await _home()
	c.ask("drum")
	await wait(0.4)
	me().teleport(Vector3(6.4, 1.4, -31.0))
	await wait(0.4)
	me().teleport(Vector3(0, 1.4, -58.0))
	await wait(0.5)
	check(c.carrier() == 1, "walking and a hop are fine")
	me().teleport(c.post_at(2) + Vector3(0.9, 0.3, 0))
	await wait(0.5)
	check(c.carrier() == 0 and c.left_at().distance_to(Vector3(0, 1.4, -58.0)) < 2.0, "carried off in no time the drum stays where it was: %s" % c.left_at())
	check(c.marks(me())[0][2] == "Cable drum", "and it's on the compass")
	c.ask("take")
	c.ask("plug", 2)
	await wait(0.5)
	check(c.carrier() == 0 and CableData.lines(_p()).is_empty(), "from far away nobody takes it or plugs it in")
	me().teleport(c.left_at() + Vector3(0, 0.1, 2.0))
	await wait(0.5)
	await _look(c.view.drum_at())
	check(_prompt() == "E  Take the cable drum", _prompt())
	await tap("interact")
	await wait(0.4)
	check(c.carrier() == 1, "and on again")
	# Into the water with it, and to bed.
	me().teleport(Vector3(14.0, -0.6, -70.0))
	await wait(1.0)
	check(c.carrier() == 1, "it swims along")
	me().asleep = true
	await wait(0.5)
	me().asleep = false
	check(c.carrier() == 0 and c.afloat(c.left_at()), "who sleeps lets go, and it floats")
	check(said.back() == "The cable drum waits on the water", said.back())
	# The game closes and opens again.
	var rows := b.save_state().duplicate(true)
	c.reset()
	b.load_state(rows)
	await wait(0.6)
	check(c.left_at().is_finite() and CableData.lay(_p()).way.size() > 3, "after closing the game it still waits")
	# A balloon is no boat.
	me().teleport(c.left_at() + Vector3(1.5, 0.2, 0))
	await wait(0.3)
	c.ask("take")
	await wait(0.4)
	check(c.carrier() == 1, "taken again")
	var yard := world.shipyard
	var up := yard._new_ship(yard._next_id, me().global_position + Vector3(1, 0, 1), 0.0, Ship.BALLOON)
	up.crew[0] = 1
	yard.riders[1] = up
	await wait(0.5)
	check(c.carrier() == 0, "a balloon leaves it behind")
	yard.reset()
	# Home from anywhere.
	await _at_house()
	check(_prompt().begins_with("E  Wind the cable in again"), _prompt())
	await tap("interact")
	await wait(0.4)
	check(not _p().data.has("lay") and c.view.drum_at() == Vector3.INF, "the house winds it in")
	# A very long way round.
	c.ask("drum")
	await wait(0.3)
	var turn := 0.0
	var most := 0
	while turn < 6000.0:
		turn += 3.0
		var row := int(turn / 300.0)
		var along := fmod(turn, 300.0)
		var spot := Vector3(-150.0 + (along if row % 2 == 0 else 300.0 - along), 0.4, -400.0 + row * 9.0)
		_p().data.lay.at = spot
		me().global_position = spot
		c._carry(_p(), 0.2)
		most = maxi(most, CableData.lay(_p()).way.size())
	check(most <= CableData.MOST and most > 100 and c.carrier() == 1, "however far you go the cable is long enough (%d points at most)" % most)
	c.ask("drum")


func _night() -> void:
	await _home([["warm_kettle", 9.0, -39.0, {}]], 0.60)
	for isle: int in [TUCK, 1, 0]:
		_wired(isle)
	_p().data.lines[TUCK].jar = CableData.WANTS[TUCK]
	_p().data.lines[1].jar = CableData.WANTS[1] * 0.5
	_p().data.lines[0].jar = CableData.WANTS[0] * 0.05
	b._tell(_p())
	await wait(0.5)
	check(not _line(TUCK).on and not c.view._isles[TUCK].lit(), "by day they're off")
	var tuck: IsleResident = world.isles.sites[TUCK].actor
	var usual := tuck.day_pose(Clock.DAY * 3.80)
	Clock.now = Clock.DAY * 3.677
	check(await until(func() -> bool: return _line(TUCK).on and _line(1).on, 10.0), "at dusk they come on")
	check(not _line(0).on, "with next to nothing in the jar it stays dark there")
	check(await until(func() -> bool: return c.view._isles[TUCK].since > IsleLights.ALL_ON, 8.0), "one after the other")
	var most := 0
	for isle: int in [TUCK, 1, 0]:
		most = maxi(most, c.view._isles[isle]._string.mesh.surface_get_array_len(0) / 3)
	var bits: Array = c.view._laid[0].meshes
	check(most < 9000 and bits.size() < 8 and bits[0].mesh.surface_get_array_index_len(0) / 3 < 400, "cheap: an island's lamps are %d triangles in one mesh, a cable %d bits of %d" % [most, bits.size(), bits[0].mesh.surface_get_array_index_len(0) / 3])
	check(c.view._isles[TUCK]._dots.visible and c.view._isles[TUCK].lamps.size() > 20, "%d lamps, to see from home" % c.view._isles[TUCK].lamps.size())
	var late := tuck.day_pose(Clock.DAY * 3.80)
	check(usual.job == 4 and late.job == 2 and late.at.distance_to(IsleLights.seat(tuck.site)) < 0.1, "Tuck fishes under the lamp instead of sleeping")
	check(world.isles.sites[1].actor.day_pose(Clock.DAY * 3.80).job == 3 and world.isles.sites[0].actor.day_pose(Clock.DAY * 3.80).job == 4, "Marm stays by the fire, Purl sleeps as always")
	check(tuck.day_pose(Clock.DAY * 3.95).job == 4 and tuck.day_pose(Clock.DAY * 4.5).job == 2, "late they go to bed after all")
	var step := tuck.day_pose(Clock.DAY * 3.7025)
	check(step.at.y > world.terrain.height(step.at.x, step.at.z) - 0.01, "and walks there on the ground")
	# The rest of the night.
	c._left = 1e6
	var made: float = _p().data.lines[1].jar
	_run(Clock.DAY * 0.12)
	c.tick(0.2)
	check(_line(TUCK).on and (_line(1).on or float(_line(1).jar) < 1.0), "half way through the night")
	_run(Clock.DAY * 0.14)
	c.tick(0.2)
	check(_line(TUCK).on and not _line(1).on, "what had half a jar is dark after half the night")
	_run(Clock.DAY * 0.072)
	check(not _line(TUCK).on, "in the morning they're off")
	c._left = 0.0
	await wait(0.6)
	var rate := CableData.rate(world.isles.sites[TUCK].center)
	check(Clock.day() == 5 and absf(CableData.in_tin(_p()) - (CableData.full_night(TUCK, world.isles.sites[TUCK].center) + CableData.full_night(1, world.isles.sites[1].center) * 0.5)) < 30.0, "and they paid $%d, $%.2f for a hundred sparks" % [CableData.in_tin(_p()), rate])
	check(int(_p().data.last.isles) == 2 and CableWords.reading(c, _p()).contains("Yesterday brought $%d" % _p().data.last.sum), CableWords.reading(c, _p()))
	check(_spread([CableWords.reading(c, _p())]), "in one line")
	# Asleep through it.
	_p().data.tin = {}
	_p().data.lines[TUCK].jar = CableData.WANTS[TUCK]
	_p().data.lines[1].jar = 0.0
	Clock.now = Clock.DAY * 5.70
	await wait(0.5)
	b.sleepers[1] = true
	b._check_sleep()
	await wait(0.5)
	check(Clock.day() == 7 or Clock.day() == 6, "slept until day %d" % Clock.day())
	check(CableData.in_tin(_p()) >= CableData.full_night(TUCK, world.isles.sites[TUCK].center) * 0.85 and CableData.in_tin(_p()) < CableData.full_night(TUCK, world.isles.sites[TUCK].center) * 1.5, "a night asleep pays like any other: $%d" % CableData.in_tin(_p()))
	# The clock put back, or a day nobody was there.
	var tin := CableData.in_tin(_p())
	Clock.now = Clock.DAY * 2.3
	await wait(0.5)
	check(CableData.in_tin(_p()) == tin and int(_p().data.day) == 3, "turning back the clock brings nothing")
	Clock.now = Clock.DAY * 9.3
	await wait(0.5)
	check(CableData.in_tin(_p()) == tin and int(_p().data.last.sum) == 0, "nor does skipping days")
	check(CableWords.reading(c, _p()).contains("Nothing yesterday"), CableWords.reading(c, _p()))


func _money() -> void:
	await _home([["warm_kettle", 9.0, -39.0, {}]], 0.3, {"tin": {Cafe.my_key(): 120, "friend": 24}})
	_wired(TUCK, "friend")
	await _at_house()
	check(_prompt().begins_with("E  Take $120 from the tin"), _prompt())
	var had := Save.money
	c.ask("tin")
	c.ask("tin")
	await wait(0.5)
	check(Save.money == had + 120 and CableData.in_tin(_p()) == 24, "taken once, and what's for a friend stays")
	await _look(_p().pos + Vector3.UP * 0.8)
	c.ask("tin")
	await wait(0.4)
	check(Save.money == had + 120 and said.back().contains("for"), "%s" % said.back())
	# Who brought the cable there gets a fifth.
	_p().data.tin = {}
	_p().data.lines[TUCK].used = CableData.WANTS[TUCK]
	_p().data.day = Clock.day() - 1
	await wait(0.5)
	var full := CableData.full_night(TUCK, world.isles.sites[TUCK].center)
	check(CableData.in_tin(_p(), "friend") == roundi(full * 0.2) and CableData.in_tin(_p()) == full, "$%d: $%d for whoever laid it, the rest is the owner's" % [full, CableData.in_tin(_p(), "friend")])
	# Nobody looks in it.
	for day in 8:
		_p().data.lines[TUCK].used = CableData.WANTS[TUCK]
		_p().data.day = Clock.day() - 1
		if CableData.rests(_p()):
			_p().data.lines[TUCK].used = 0.0
		await wait(0.3)
	check(CableData.rests(_p()) and CableData.in_tin(_p()) == full * CableData.KEEPS, "after %d days it's full: $%d" % [CableData.KEEPS, CableData.in_tin(_p())])
	_p().data.lines[TUCK].jar = 0.0
	c._left = 1e6
	_run(5.0)
	check(float(_p().data.lines[TUCK].jar) == 0.0 and CableWords.reading(c, _p()).begins_with("The tin is full"), CableWords.reading(c, _p()))
	c._left = 0.0
	# Somebody else's, and they haven't been here for days.
	_p().data.owner = "gone"
	_p().data.owner_name = "Bramble"
	_p().data.tin = {"gone": 600}
	b._tell(_p())
	await _at_house()
	check(_prompt().begins_with("E  Look after it while Bramble is away"), _prompt())
	await tap("interact")
	await wait(0.5)
	check(_p().data.owner == Cafe.my_key() and int(world.cafe.earned.get("gone", 0)) == 600 and not CableData.rests(_p()), "it's mine now, and Bramble has their $600 when they're back")
	# A house that isn't in trouble can't be taken.
	_p().data.owner = "there"
	_p().data.tin = {"there": 50}
	c.ask("mind")
	c.ask("tin")
	await wait(0.5)
	check(_p().data.owner == "there" and CableData.in_tin(_p()) == 50, "otherwise it stays theirs")


func _saved() -> void:
	await _home([], 0.3, {"tin": {"x": 12}, "unpaid": 2})
	_wired(3, "x")
	_p().data.lines[3].jar = 444.0
	c.ask("drum")
	await wait(0.5)
	var want := _p().data.duplicate(true)
	check(world.save_world(), "saved")
	c.reset()
	b.load_state([])
	world.load_world()
	await wait(0.6)
	check(_p() != null and _p().data.lines[3].way == want.lines[3].way and float(_p().data.lines[3].jar) == 444.0 and _p().data.tin == {"x": 12} and _p().data.order == [3], "and it's all there again")
	check(_p().data.has("lay"), "the drum as well")
	# Before there was such a thing.
	var path := World.world_path(Save.world_slot)
	var f := FileAccess.open(path, FileAccess.READ)
	var state: Dictionary = f.get_var()
	f.close()
	state.erase("island_cable")
	state.pieces = state.pieces.filter(func(row: Array) -> bool: return row[1] != CableData.HOUSE)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_var(state)
	f.close()
	c.reset()
	world.load_world()
	await wait(0.5)
	check(c.house() == null and c.kept.is_empty() and b.pieces.size() > 5, "an older world opens as before")


func _bad() -> void:
	var junk := [
		{}, {"lines": 5, "order": "x", "tin": [1], "lay": 3, "last": "y", "unpaid": NAN, "day": INF, "owner": 7},
		{"lines": {9: {}, 1: {"way": [Vector2(NAN, 1), "a", Vector2(1, 1), Vector2(2, 2)], "jar": 1e12, "used": -5.0, "on": 4, "night": "z", "by": {}}, "2": 1}, "order": [1, 1, 8, "q", 3], "tin": {"a": -4, 5: 6, "b": 1e30}},
		{"lay": {"way": [], "at": Vector3.ZERO}}, {"lay": {"way": [Vector2.ZERO], "at": Vector3(NAN, 0, 0), "who": -3}},
		{"lay": {"way": PackedVector2Array([Vector2(1, 2)]), "at": Vector3(5, 0, 5), "who": "me"}, "lines": {0: {"way": PackedVector2Array([Vector2.ZERO, Vector2.ONE])}}},
	]
	for i in junk.size():
		await _home([["warm_kettle", 9.0, -39.0, {}]])
		var rows := b.save_state().duplicate(true)
		for row: Array in rows:
			if row[1] == CableData.HOUSE:
				row[6] = (junk[i] as Dictionary).duplicate(true)
		c.reset()
		b.load_state(rows)
		await wait(0.3)
		_run(3.0)
		c.tick(0.2)
		check(_p() != null and _p().data.lines is Dictionary and not CableWords.reading(c, _p()).is_empty(), "nonsense %d still makes a house: %d cables, %s" % [i, _p().data.lines.size(), CableWords.reading(c, _p())])
	check(_p().data.lines.size() == 1 and c.left_at() == Vector3(5, 0, 5), "what was good in it is kept")
	for raw: Variant in [5, [], {"lines": 4}, {"lines": {1: 3}}]:
		c.load_state(raw)
		check(c.kept.is_empty(), "a bad row of cables is none")


# ------------------------------------------------------------------ what it earns

## Ten days of 14 minutes with each, all five islands on the cable. The home has two jelly lamps and a
## room's worth of lamps that come on at dusk, 4 sparks a second in the dark.
func _econ() -> void:
	var lamps := [["dusk_sensor", 3.0, -38.0, {}], ["shell_lamp", 3.0, -40.0, {}], ["shell_lamp", 3.0, -42.0, {}, 2], ["petal_lamp", 3.0, -44.0, {}], ["petal_lamp", 5.0, -44.0, {}, 2]]
	var turbine := func(n: int) -> Array: return range(n).map(func(i: int) -> Array: return ["turbine", 9.0 + 2.2 * i, -40.0, {}, i])
	var flowers := func(n: int) -> Array: return range(n).map(func(i: int) -> Array: return ["sunflower_panel", 9.0 + 1.6 * i, -36.0, {}, i])
	var jar := [["granny_jar", 6.0, -42.0, {"sparks": 1500.0}]]
	# Tide wheels and leaves stand on the sea floor: here a warm kettle stands in for one wheel, 5 a second.
	var wheel := func(n: int) -> Array: return range(n).map(func(i: int) -> Array: return ["warm_kettle", 9.0 + 1.5 * i, -43.5, {}, i])
	var plans := {
		"one turbine and nothing else": turbine.call(1),
		"one turbine, a spark jar and lamps": turbine.call(1) + lamps + [["spark_jar", 6.0, -42.0, {"sparks": 0.0}]],
		"two turbines, two flowers, lamps": turbine.call(2) + flowers.call(2) + lamps + jar,
		"two turbines, two wheels, two flowers, a granny jar, lamps": turbine.call(2) + wheel.call(2) + flowers.call(2) + lamps + jar,
		"three turbines, three wheels, two flowers, a granny jar, lamps": turbine.call(3) + wheel.call(3) + flowers.call(2) + lamps + jar,
	}
	for what: String in plans:
		await _home(plans[what], 0.05)
		for isle: int in [4, 0, 1, 2, 3]:
			_wired(isle, Cafe.my_key())
		await wait(0.2)
		c._left = 1e6
		c.set_process(false)
		var days := 10
		var made := 0.0
		var dark := 0
		for i in days * int(Clock.DAY):
			Clock.now += 1.0
			b.power.step(1.0, Clock.now)
			for grid: Power.Grid in b.power._grids.values():
				made += grid.made
			if i % 5 == 0:
				c.tick(1.0)
				_p().data.unpaid = 0
				if Clock.sun() < 0.0:
					var s: Vector2 = b.power.stock(at.get("granny_jar", at.get("spark_jar", 0)))
					dark += int(at.has("granny_jar") and s.x < 10.0)
		c._left = 0.0
		c.set_process(true)
		var a_day := float(CableData.in_tin(_p())) / days
		print("NOTE  ECON %s: makes %.1f a second, $%.0f a day, $4000 in %.0f days, %d looks with an empty jar" % [what, made / days / Clock.DAY, a_day, 4000.0 / maxf(a_day, 0.01), dark])


# ------------------------------------------------------------------ together

func _host() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	check(Net.host({"port": coop_port(24690), "keep_packs": "server"}).is_empty(), "host opened")
	Controls.set_menu_open(false)
	await wait(0.4)
	await _home([["warm_kettle", 9.0, -39.0, {}]], 0.3)
	_wired(1, Cafe.my_key())
	_p().data.lines[1].jar = CableData.WANTS[1]
	b._tell(_p())
	var yard := world.shipyard
	var ship := yard._new_ship(yard._next_id, Vector3(6.0, 0.0, -66.0), 0.0, Ship.ACORN)
	_write("ready", JSON.stringify(at.merged({"ship": ship.id})))
	check(await until(func() -> bool: return multiplayer.get_peers().size() == 1, 60.0), "a friend comes")
	show_home()
	var peer: int = multiplayer.get_peers()[0]
	check(await until(func() -> bool: return c.carrier() == peer, 60.0), "they take the drum")
	c.ask("back")
	await wait(0.4)
	check(c.carrier() == peer, "nobody takes it off them: %s" % said.back())
	# We steer, they have the drum.
	me().teleport(ship.global_position + Vector3(0, 0.6, 2.4))
	await wait(0.4)
	yard.order(ship.id, "board")
	check(await until(func() -> bool: return yard.aboard(1) == ship and ship.crew[0] == 1, 5.0), "I take the helm")
	_write("board")
	check(await until(func() -> bool: return yard.aboard(peer) == ship, 30.0), "they sit in the boat with it")
	await wait(0.4)
	check(_prompt().contains("The post on"), "and I see where to: %s" % _prompt())
	var goal := c.post_at(TUCK)
	check(await _sail_to(ship, goal + Vector3(-3.4, 0, 6.5), 3.0, 120.0), "over to Bobbin Hill together")
	var way: PackedVector2Array = CableData.lay(_p()).way
	_write("there", "%d %f" % [way.size(), CableData.length(way)])
	check(await until(func() -> bool: return CableData.lines(_p()).has(TUCK), 60.0), "they plug it in")
	check(_line(TUCK).by == Cafe.key_of(peer), "and it's written down who did")
	# The night, and the morning.
	_p().data.lines[TUCK].jar = CableData.WANTS[TUCK]
	_p().data.lines[1].jar = CableData.WANTS[1]
	world.clock.jump(0.6785)
	check(await until(func() -> bool: return _line(TUCK).on and _line(1).on, 15.0), "lights on two islands")
	_write("dusk")
	await _read("lit", 40.0)
	c._left = 1e6
	while Clock.part() > 0.5:
		Clock.now += 5.0
		b.power.step(5.0, Clock.now)
	c._left = 0.0
	world.clock._set_now.rpc(Clock.now)
	check(await until(func() -> bool: return CableData.in_tin(_p()) > 100, 10.0), "the islands paid $%d" % CableData.in_tin(_p()))
	var theirs := CableData.in_tin(_p(), Cafe.key_of(peer))
	check(absf(theirs - CableData.full_night(TUCK, world.isles.sites[TUCK].center) * 0.2) < 3.0, "$%d of it is for my friend" % theirs)
	_write("paid", str(theirs))
	await _read("took", 40.0)
	check(CableData.in_tin(_p(), Cafe.key_of(peer)) == 0 and CableData.in_tin(_p(), Cafe.my_key()) > 50, "they took theirs and mine is still in it")
	await _read("bad", 40.0)
	check(CableData.in_tin(_p(), Cafe.my_key()) > 50 and _p().data.owner == Cafe.my_key() and CableData.lines(_p()).size() == 2, "nothing came of what a cheater sends")
	# They leave with the drum on their back.
	check(await until(func() -> bool: return c.carrier() == peer, 30.0), "they take it once more")
	_write("go")
	await until(func() -> bool: return multiplayer.get_peers().is_empty(), 30.0)
	await wait(0.6)
	check(c.carrier() == 0 and c.left_at().is_finite(), "gone, and the drum waits for anybody")


func _guest() -> void:
	at = JSON.parse_string(await _read("ready", 60.0))
	for key: String in at:
		at[key] = int(at[key])
	Net.join("127.0.0.1:%d" % coop_port(24690))
	check(await until(func() -> bool: return Net.active and me() != null and _p() != null and world.shipyard.ships.has(at.ship) and world.isles.sites.size() == 5, 60.0), "in their world")
	Controls.set_menu_open(false)
	await wait(1.0)
	check(CableData.lines(_p()).has(1) and c.view._isles.size() == 5 and c.view._isles[1]._string != null, "their island has its lamps up")
	check(await until(func() -> bool: return float(c.jars.get(1, 0.0)) > 0.95, 5.0), "and I know how full its jar is")
	await _at_house()
	await wait(0.3)
	check(_prompt().begins_with("E  Take the cable drum"), _prompt())
	await tap("interact")
	check(await until(func() -> bool: return c.carrier() == me().id, 5.0), "the drum is on my back")
	await _read("board", 60.0)
	var ship: Ship = world.shipyard.ships[at.ship]
	me().teleport(ship.global_position + Vector3(0.4, 0.6, 2.4))
	await wait(0.5)
	world.shipyard.order(ship.id, "board")
	check(await until(func() -> bool: return world.shipyard.aboard(me().id) == ship, 6.0), "in the boat")
	var words := (await _read("there", 130.0)).split(" ")
	await wait(0.5)
	var way: PackedVector2Array = CableData.lay(_p()).way
	check(absi(way.size() - words[0].to_int()) <= 1 and absf(CableData.length(way) - words[1].to_float()) < 6.0, "I see the same cable: %d points, %.0f m" % [way.size(), CableData.length(way)])
	world.shipyard.order(ship.id, "leave")
	await wait(0.5)
	var goal := c.post_at(TUCK)
	me().teleport(goal + Vector3(0.9, 0.2, 1.2))
	await wait(0.8)
	await _look(goal + Vector3.UP * 0.85)
	await wait(0.2)
	check(_prompt() == "E  Plug in the cable", _prompt())
	await tap("interact")
	check(await until(func() -> bool: return CableData.lines(_p()).has(TUCK), 6.0), "in it goes")
	check(await until(func() -> bool: return c.view._isles[TUCK].lit(), 12.0), "and the lamps come on")
	await _read("dusk", 60.0)
	check(await until(func() -> bool: return _line(TUCK).on and _line(1).on and c.view._isles[1].lit(), 10.0), "at dusk they're lit for me too")
	check(world.isles.sites[TUCK].actor.day_pose((floorf(Clock.now / Clock.DAY) + 0.8) * Clock.DAY).job == 2, "and Tuck fishes under the lamp")
	_write("lit")
	var mine := (await _read("paid", 60.0)).to_int()
	await wait(0.8)
	await _at_house()
	await wait(0.4)
	check(_prompt().begins_with("E  Take $%d from the tin" % mine), _prompt())
	var had := Save.money
	await tap("interact")
	check(await until(func() -> bool: return Save.money == had + mine, 6.0), "my fifth, $%d" % mine)
	await wait(0.5)
	_write("took")
	# What a cheater sends.
	for row: Array in [["tin", -1], ["mind", 0], ["plug", 2], ["plug", 77], ["take", 0], ["sing", 1]]:
		c.ask(row[0], row[1])
		await wait(0.3)
	check(Save.money == had + mine, "no more than that")
	_write("bad")
	c.ask("drum")
	check(await until(func() -> bool: return c.carrier() == me().id, 6.0), "off again")
	await _read("go", 30.0)
