extends Bot
## tools/test.sh surprises [--part=pick,raft,snail]: the days that are different, each one played
## alone, left alone, and opened again in the middle. With --coop a host and a guest who leaves and
## comes back, with --server a guest on a server where somebody is up at any hour.

const PORT := 57001
const PARTS := ["pick", "things", "words", "raft", "snail", "sprats", "crate", "tide", "market", "whale", "far", "saves", "old"]

var s: Surprises
var sync := ""
var parts: Array = []
var told: Array[String] = []


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
		if arg.begins_with("--part="):
			parts = arg.trim_prefix("--part=").split(",")
	await start()
	world.surprises.set_process(true)
	s = world.surprises
	s.said.connect(func(line: String) -> void: told.append(line))
	world.lurker.set_physics_process(false)
	match role:
		"host": await _host()
		"guest": await _guest()
		"visitor": await _visitor()
		_: await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _solo() -> void:
	Save.player_name = "Clover"
	Net.play_solo()
	await wait(0.4)
	Controls.set_menu_open(false)
	world.neighbours.set_process(false)
	for part: String in PARTS:
		if parts.is_empty() or part in parts:
			print("--- ", part)
			await call("_" + part)


# ------------------------------------------------------------------ helpers

## A dry day in that season on which this one fits, and it's morning.
func _day_for(kind: String, first := 10) -> int:
	for day in range(first, first + 400):
		if Seasons.of(day) == Seasons.of(first) and Seasons.festival(day) < 0 and Surprises.kinds()[kind].fits(world, day):
			var dry := true
			for i in 40:
				dry = dry and Weather.intensity((day - 1 + i / 40.0) * Clock.DAY) < 0.01
			if dry:
				return day
	return -1


func _begin(kind: String, part := 0.03, first := 10) -> Surprise:
	var day := _day_for(kind, first)
	check(day > 0, "%s has its days" % kind)
	Clock.now = (day - 1 + part) * Clock.DAY
	world.seasons._tick()
	s._picked = day
	s.start(kind)
	await wait(0.1)
	return s.node


## The clock runs on to that part of the day, and the host does all that belongs to it.
func _to(part: float) -> void:
	var n := 0
	while Clock.part() < part and s.node != null:
		Clock.now += 0.25
		s.node.tick(0.25)
		n += 1
		if n % 60 == 0:
			await get_tree().physics_frame
	await wait(0.1)


func _pack(items: Dictionary) -> void:
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	Save.hot = 0
	Save.give(items)
	me().pick(0)


func _hold(item: String) -> void:
	Save.hotbar[1] = item
	me().pick(1)


## Stands there, looks at that, and waits for the words.
func _look(from: Vector3, at: Vector3, words: String) -> bool:
	await wait(0.25)                                   # nobody is that quick
	me().teleport(from)
	face(at)
	var seen := await until(func() -> bool:
		face(at)
		return words in me().hands.prompt, 1.5)
	if not seen:
		print("NOTE  wanted \"%s\", it says \"%s\"" % [words, me().hands.prompt])
	return seen


## Puts the world away and opens it again, the same day at the same hour.
func _again() -> void:
	world.save_world()
	var data := s.save_state()
	Net.leave()
	await wait(0.2)
	Net.play_solo()
	await wait(0.4)
	Controls.set_menu_open(false)
	world.neighbours.set_process(false)
	check(str(s.save_state().log) == str(data.log) and s.seed_ == data.seed, "the world still knows what was here and when")


# ------------------------------------------------------------------ which one, and when

func _pick() -> void:
	var worst := 0
	var twice := 0
	var fests := 0
	var early := 0
	var count := {}
	var days := 0
	var none := 0
	for from in range(1, 40):
		s.seed_ = from * 7919
		s.log_ = {}
		var row := 0
		for day in range(1, 197):
			var quiet := Surprises.quiet(s.seed_, day)
			var one := ""
			if not quiet:
				# As if nobody had built anything: only the season counts here, the rest is asked below.
				var all := s.order(day).filter(func(k: String) -> bool: return Seasons.of(day) in Surprises.SEASONS.get(k, [0, 1, 2, 3]))
				one = all[0] if not all.is_empty() else ""
			if one:
				twice += int(s.log_.has(one) and day - int(s.log_[one]) < Surprises.AGAIN)
				s.log_[one] = day
				count[one] = int(count.get(one, 0)) + 1
				fests += int(Seasons.festival(day) >= 0)
				early += int(day < Surprises.FROM_DAY)
				days += 1
				row = 0
			else:
				none += int(not quiet)
				row += 1
				if day > 3:
					worst = maxi(worst, row)
	var share := days / float(39 * 196)
	print("NOTE  %d%% of days, %s" % [roundi(share * 100), count])
	var all_of_them := Surprises.LEFT_OUT.is_empty()            # with fewer of them there are more ordinary days
	check(share > (0.46 if all_of_them else 0.10) and share < 0.60, "about every second day: %d%%" % roundi(share * 100))
	check(worst <= 3 or not all_of_them, "and never a long time without (%d days at most)" % worst)
	check(twice == 0 and fests == 0 and early == 0, "never the same within ten days, never on a festival, not on the first two days")
	check(none < days * 0.06 or not all_of_them, "there's nearly always one left to choose (%d days without)" % none)
	# The same world and the same day bring the same.
	s.log_ = {"raft": 12, "snail": 3}
	s.seed_ = 4711
	var day := 24
	while Surprises.quiet(s.seed_, day):
		day += 1
	check(s.choose(day) == s.choose(day) and s.choose(day) != "", "asked twice it's the same one")
	s.reset()
	s.begin()


func _things() -> void:
	open_test_ideas()
	for kind: String in OddThings.LIST:
		check(Items.LIST.has(kind) and Pieces.LIST.has(kind) and Hotbar.fits(kind), "%s can be held and put down" % Items.name_of(kind))
		check(str(Items.LIST[kind].about).length() < 90, "what's written about it fits")
		check(OddThings.shape(kind).get_surface_count() == 1, "and it can be seen")
		var size: Vector3 = Pieces.LIST[kind].size
		var box := OddThings.shape(kind).get_aabb()
		check(box.position.y > -0.02 and box.end.y <= size.y + 0.02 and box.size.x <= size.x + 0.05 and box.size.z <= size.z + 0.05, "it's as big as it says: %v in %v" % [box.size, size])


## Whatever they say fits in one breath, or the bubble leaves words out.
func _words() -> void:
	var long: Array = []
	var many := 0
	for kind: String in Surprises.kinds():
		for line: String in Surprises.lines(kind):
			many += 1
			for who: String in NeighbourPeople.PEOPLE:
				if Talk.phrase(line, NeighbourPeople.outfit(who)).skimmed or "!" in line or "—" in line:
					long.append(line)
					break
	check(long.is_empty() and many > 30, "%d lines, each in one breath %s" % [many, long])


# ------------------------------------------------------------------ the raft

func _egg() -> Vector3:
	return s.node._swing.to_global(OddLooks.EGG + Vector3(0, 0.08, 0))


func _raft() -> void:
	var today: RaftDay = await _begin("raft", 0.03)
	check(today.where().distance_to(Vector3(0, 0, Scenery.PIER_END)) < 22.0, "in the morning it's in sight of the pier's end")
	await _to(0.20)
	_pack({})
	var on := today._raft.global_position + Vector3(0, 0.45, 0) + today._raft.global_basis * Vector3(0.95, 0, 1.15)
	me().teleport(on)
	await wait(0.6)
	check(me().is_on_floor() and me().global_position.y < 1.0, "one can stand on it")
	var was := me().global_position
	await wait(2.0)
	check(me().global_position.distance_to(today._raft.global_position) < 2.4 and not me().swimming, "and drifts along")
	var face_: Vector3 = today._finch.head.global_position
	check(await _look(on + Vector3(-1.5, 0.1, -0.2), face_, "E  Wake him up"), "he can be woken: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return today.awake(), 1.0), "and is up")
	await wait(RaftDay.LOOKS + RaftDay.WALKS + 0.5)
	check(today._finch.sitting and today._finch.position.distance_to(OddLooks.HIS) < 0.3, "he has sat down at the table")
	check(today._line(1) != today._line(1), "and has more than one thing to say")
	check(await _look(on, _egg(), "E  Have breakfast with him"), "there's breakfast: %s" % me().hands.prompt)
	Save.food = 40.0
	await tap("interact")
	check(await until(func() -> bool: return Save.count(RaftDay.CUP) == 1, 1.0) and today.state.egg == "shared" and Save.food > 50.0, "half an egg, and an egg cup to keep: %s" % [told.slice(-1)])
	await wait(0.4)
	s.ask("share")
	await wait(0.4)
	check(Save.count(RaftDay.CUP) == 1, "only one cup each")
	# Eaten without asking.
	today = await _begin("raft", 0.20)
	_pack({"carrot": 2, "wood": 1})
	on = today._raft.global_position + Vector3(0, 0.45, 0) + today._raft.global_basis * Vector3(0.95, 0, 1.15)
	check(await _look(on, _egg(), "E  Eat his egg"), "his egg lies there: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return today.state.egg == "eaten", 1.0) and today.awake(), "gone, and he's awake at once")
	_hold("carrot")
	await wait(RaftDay.LOOKS + RaftDay.WALKS + 0.5)
	check(await _look(on + Vector3(-0.4, 0.05, 0.2), today._finch.head.global_position + Vector3.UP * 0.1, "LMB  Give him the carrot"), "he'd have a carrot: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	check(await until(func() -> bool: return Save.count(RaftDay.CUP) == 1, 1.0) and Save.count("carrot") == 1 and s._pays.is_empty(), "one carrot for an egg cup")
	s.pay("carrot", 1, "feed")
	await wait(0.4)
	check(Save.count("carrot") == 1, "he has had enough, the second one comes back")
	s.pay("wood", 1, "feed")
	await wait(0.4)
	check(Save.count("wood") == 1, "and he doesn't eat wood")
	# Left alone.
	today = await _begin("raft", 0.20)
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -50))
	await _to(0.45)
	check(today.state.egg == "gull" and today._gull.visible, "nobody came: a gull has sat down to it")
	await _to(0.779)
	check(s.node == null or today.where().x < -60.0, "and in the evening it's far off")
	await until(func() -> bool:
		Clock.now += 1.0
		return s.node == null, 6.0)
	check(s.node == null, "by night it's gone")
	# It drifts into a boat that lies there: the boat can leave.
	today = await _begin("raft", 0.20)
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -40))
	var boat := world.shipyard._new_ship(1900, today.where() * Vector3(1, 0, 1), 0.0, Ship.ACORN)
	check(await until(func() -> bool: return today._raft.collision_layer == 0 and boat.fits(boat.global_position), 2.0), "a boat the raft has drifted into isn't stuck")
	boat.global_position += Vector3(0, 0, -14)
	check(await until(func() -> bool: return today._raft.collision_layer == 1, 2.0), "and once it's away the raft is solid again")
	check(Surprise.no_ship(world, boat.global_position, 3.0) == false and not Surprise.open_sea(world, boat.global_position, 2.0), "nothing begins on top of a boat")
	world.shipyard.ships.erase(boat.id)
	boat.queue_free()
	# Somebody has built at the end of the pier: it passes further out.
	var before := RaftDay._room(world)
	world.base._add.rpc(world.base._next_id, "floor", NeighbourRoom.cell_at(Vector3(0, 0.8, -65.0)), 0, Vector3.ZERO, 0.0, {}, false)
	await wait(0.2)
	check(before == 0.0 and RaftDay._room(world) > 4.0, "round a deck at the end of the pier it goes further out: %.0f m" % RaftDay._room(world))
	for id: int in world.base.pieces.keys():
		world.base._remove.rpc(id)
	await wait(0.2)


# ------------------------------------------------------------------ the snail

func _beside() -> Vector3:
	return s.node.place(0).origin + Vector3(-1.5, 0.1, -0.4)


func _mid() -> Vector3:
	return s.node.place(0) * Vector3(0, 0.45, -0.1)


func _snail() -> void:
	var today: SnailDay = await _begin("snail", 0.03)
	var before := today.along(0)
	await _to(0.12)
	check(today.along(0) > before + 3.0 and today.along(0) < 9.0, "it has done %.1f m by itself" % today.along(0))
	check(today.state.folk.has("by"), "somebody has bet on it")
	_pack({"fibre": 3, "can": 1})
	check(await _look(_beside(), _mid(), "E  Pet it") and "m to go" in me().hands.prompt, "it says where it's going: %s" % me().hands.prompt.replace("\n", " / "))
	_hold("fibre")
	check(await _look(_beside(), _mid(), "LMB  Give it the fibre"), "it eats grass: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await until(func() -> bool: return float(today.state.go[2]) == SnailDay.FAST, 1.5)
	check(Save.count("fibre") == 2 and float(today.state.go[2]) == SnailDay.FAST, "one bunch, and it's faster: %s, %d left" % [today.state.go, Save.count("fibre")])
	me().pick(0)
	_hold("can")
	me().can_water = 3
	me().can_salt = true
	check(await _look(_beside(), _mid(), "not salt"), "no salt water: %s" % me().hands.prompt.replace("\n", " / "))
	me().can_salt = false
	check(await _look(_beside(), _mid(), "LMB  Pour water in front of it"), "fresh water does it: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await until(func() -> bool: return float(today.state.go[2]) == SnailDay.WET, 1.5)
	check(me().can_water == 2 and float(today.state.go[2]) == SnailDay.WET, "on wet boards it glides: %s" % [today.state.go])
	# Helped along, it gets there while the other one is still waiting.
	for i in 12:
		if today.state.met == 0.0:
			today._glide = Clock.now + 20.0
			await _to(Clock.part() + 0.02)
	check(today.state.met > 0.0 and not today.left_(), "in time: they've met at %d%% of the day" % roundi(Clock.part() * 100))
	Clock.now += 5.0
	await wait(0.2)
	me().pick(0)
	check(await _look(today._box_at() + Vector3(1.3, -0.9, 0.3), today._box_at() + Vector3.UP * 0.12, "E  Look in the parcel"), "the parcel is open: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return Save.count(SnailDay.HOUSE) == 1, 1.0), "a spare house: %s" % [told.slice(-1)])
	await wait(0.3)
	s.ask("house")
	await wait(0.3)
	check(Save.count(SnailDay.HOUSE) == 1, "one each")
	# Left alone they go past each other.
	today = await _begin("snail", 0.03)
	me().teleport(Vector3(-6, world.terrain.height(-6, -20) + 0.1, -20))
	await _to(0.42)
	check(today.left_() and today.along(1) > today.along(0), "the other one got tired of waiting and set off")
	await _to(0.55)
	check(today.along(1) < today.along(0) and today.state.met == 0.0, "and they've gone past each other")
	await _to(0.66)
	check(today.along(0) >= today._long - 0.1 and today.along(1) <= 0.1, "each is where the other one was")
	# Turned round in time.
	today = await _begin("snail", 0.03)
	await _to(0.425)
	var gap := absf(today.along(0) - today.along(1))
	check(gap < SnailDay.NEAR, "near the middle of the day they're close: %.1f m" % gap)
	check(await _look(_beside(), _mid(), "E  Turn it round"), "then it can be turned round: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return today.state.met > 0.0, 1.0), "and they see each other")
	Clock.now += 5.0
	await wait(0.2)
	check(today._there(), "at once, nearly")
	var a := today.place(0)
	var b := today.place(1)
	check(a.origin.distance_to(b.origin) < 1.6 and (-a.basis.z).dot(b.origin - a.origin) > 0.0 and (-b.basis.z).dot(a.origin - b.origin) > 0.0, "head to head, %.2f m apart" % a.origin.distance_to(b.origin))
	# Whoever has bet on it doesn't walk through them to have a look.
	var near := 99.0
	for i in 24:
		await wait(0.25)
		if today.actors.has("by"):
			for who in 2:
				near = minf(near, (today.actors.by.position - today.place(who).origin).length())
	check(near > 0.85, "and the one who watches stays out of their way: %.2f m" % near)
	check(not SnailDay.fits(world, 23), "none in winter")


# ------------------------------------------------------------------ sprats

func _sprats() -> void:
	var today: SpratDay = await _begin("sprats", 0.03)
	var land := range(int(today.state.many)).filter(func(n: int) -> bool: return today.dry(n)).size()
	check(land > 25 and int(today.state.wood) == 2, "%d of %d come down on dry ground, %d of them wooden" % [land, today.state.many, today.state.wood])
	check(range(int(today.state.many)).all(func(n: int) -> bool: return not today.is_wood(n) or today.dry(n)), "the wooden ones never fall into the sea")
	var n0 := range(int(today.state.many)).filter(func(n: int) -> bool: return today.dry(n) and not today.is_wood(n) and absf(today.spot(n)[0].x) < 1.4)[0] as int
	s.ask("take", n0)
	await wait(0.3)
	check(today.state.gone.is_empty(), "nobody picks one out of the cloud")
	await _to(0.17)
	_pack({})
	Save.bag.clear()
	var at: Vector3 = today.spot(n0)[0]
	check(await _look(at + Vector3(0.9, 0.1, 0.9), at + Vector3.UP * 0.08, "E  Pick up the sprat"), "one lies there: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return Save.bag.size() == 1, 1.0) and today.state.gone.size() == 1, "it's in the tackle box")
	s.ask("take", today.state.gone[0])
	await wait(0.3)
	check(Save.bag.size() == 1, "not twice")
	var w := int(today.state.many) - 1
	at = today.spot(w)[0]
	check(await _look(at + Vector3(0.0, 0.1, 1.2), at + Vector3.UP * 0.08, "E  Pick up the wooden one"), "one is made of wood: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return Save.count(SpratDay.KEEP) == 1, 1.0), "to keep: %s" % [told.slice(-1)])
	await wait(0.3)
	s.ask("take", w - 1)
	await wait(0.3)
	check(Save.count(SpratDay.KEEP) == 1 and not (w - 1) in today.state.gone, "the other one is for somebody else")
	Save.bag.resize(int(Save.gear_value("box")))
	Save.bag.fill({"species": 0, "weight": 0.2, "value": 4})
	await _to(0.54)
	var had: Array = today.state.gulls.map(func(one: Array) -> int: return one[3])
	check(had.size() == SpratDay.GULLS and had.min() >= SpratDay.ROUND, "the gulls had %s" % [had])
	for i in SpratDay.PUSHES:
		var g: Vector3 = today.where(today.state.gulls[0]) + Vector3.UP * 0.3
		check(await _look(g + Vector3(0.3, -0.2, 1.3 if g.z < -31.0 else -1.3), g, "E  Give it a push"), "push %d: %s" % [i + 1, me().hands.prompt.replace("\n", " / ")])
		await tap("interact")
		await wait(2.4)
	check(int(today.state.gulls[0][4]) == SpratDay.PUSHES, "after the third it's off")
	await _to(0.60)
	var walk: Array = today.state.gulls.filter(func(one: Array) -> bool: return one[1] == null)
	check(walk.size() == SpratDay.GULLS - 1, "the others walk home")
	Save.bag.clear()
	check(SpratDay.forecast().begins_with("It says:"), "the wooden one: %s" % SpratDay.forecast())
	check(not SpratDay.fits(world, 23), "none in winter")
	# An umbrella throws them off.
	for i in 5:
		world.base._add.rpc(world.base._next_id, "umbrella_shell", Vector3i.ZERO, 0, Vector3(0, Scenery.DECK, -40 - 4 * i), 0.0, {}, false)
	await wait(0.3)
	today = await _begin("sprats", 0.03)
	var off := range(int(today.state.many)).filter(func(n: int) -> bool: return (today.spot(n)[1] as Vector3).is_finite())
	check(not off.is_empty() and off.all(func(n: int) -> bool: return (today.spot(n)[0] as Vector3).y < Scenery.DECK + 1.0), "%d of them hit the umbrella and slide off it" % off.size())
	for id: int in world.base.pieces.keys():
		world.base._remove.rpc(id)
	await wait(0.2)


# ------------------------------------------------------------------ the crate

func _crate() -> void:
	var today: CrateDay = await _begin("crate", 0.03)
	_pack({})
	await _to(0.06)
	var box := today.box() + Vector3(0, 0.55, 0)
	check(await _look(box + Vector3(0.7, -0.45, 1.5), box, "E  Open it"), "it ticks: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return today.many() == 12, 1.0), "twelve of them come out")
	Clock.now += 14.0
	await wait(0.2)
	var walks := range(12).filter(func(i: int) -> bool: return today.where(i)[2] == "walk")
	check(walks.size() >= 7, "%d walk down the pier" % walks.size())
	for n in 4:
		var i: int = range(12).filter(func(k: int) -> bool: return today.state.pen[k][0] == 0 and today.out_there(k))[0]
		var at: Vector3 = today.where(i)[0]
		check(await _look(at + Vector3(-0.8, 0.1, -1.0), today.where(i)[0] + Vector3.UP * 0.22, "E  Pick it up"), "one in the arms: %s" % me().hands.prompt.replace("\n", " / "))
		face(today.where(i)[0] + Vector3.UP * 0.22)
		await tap("interact")
		await wait(0.3)
	check(today.in_arms(1) == 4, "four of them")
	var more: int = range(12).filter(func(k: int) -> bool: return today.state.pen[k][0] == 0 and today.out_there(k))[0]
	me().teleport(today.where(more)[0] + Vector3(-0.8, 0.1, -0.8))
	s.ask("take", more)
	await wait(0.4)
	check(today.in_arms(1) == 4, "and no more than that")
	check(await _look(box + Vector3(0.7, -0.45, 1.5), box, "E  Put all 4 back in"), "back with them: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return today.inside() == 4, 1.0) and today.in_arms(1) == 0, "four are in")
	s.ask("keep")
	await wait(0.3)
	check(Save.count(CrateDay.KEEP) == 0, "none to keep before they're all in")
	Clock.now += 60.0
	await wait(0.3)
	var swims := range(12).filter(func(k: int) -> bool: return today.state.pen[k][0] == 0 and today.where(k)[2] == "swim")
	check(swims.size() == 8, "the others are in the water: %d" % swims.size())
	me().teleport((today.where(swims[0])[0] as Vector3) + Vector3(0.6, -1.3, 0.8))
	await wait(0.5)
	s.ask("take", swims[0])
	await wait(0.3)
	check(today.in_arms(1) == 1, "one can fetch them out of the water")
	me().asleep = true
	await wait(0.4)
	me().asleep = false
	check(today.in_arms(1) == 0, "whoever falls asleep lets go of it")
	for k in 12:
		today.state.pen[k] = [2]
	s.share({"pen": today.state.pen})
	check(await _look(box + Vector3(0.7, -0.45, 1.5), box, "E  Take one for yourself"), "all in: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return Save.count(CrateDay.KEEP) == 1, 1.0), "one is over: %s" % [told.slice(-1)])
	s.ask("keep")
	await wait(0.3)
	check(Save.count(CrateDay.KEEP) == 1, "one each")
	# Left alone.
	today = await _begin("crate", 0.03)
	me().teleport(Vector3(-6, world.terrain.height(-6, -20) + 0.1, -20))
	await _to(0.33)
	check(today.many() == 0, "it ticks all morning")
	await _to(0.45)
	check(today.many() == 12 and range(12).all(func(k: int) -> bool: return today.where(k)[2] == "swim"), "it goes off at noon, and into the sea they go")
	await _to(0.70)
	check(range(12).all(func(k: int) -> bool: return (today.where(k)[0] as Vector3).z < -100.0), "in the evening they swim off")


# ------------------------------------------------------------------ low tide

func _tide() -> void:
	var today: TideDay = await _begin("tide", 0.0)
	check(absf(Ocean.level.x) < 0.2, "at sunrise the sea is where it always is")
	await _to(0.06)
	_pack({})
	var low := float(today.state.low)
	check(absf(Ocean.level.x + low) < 0.05, "then it's %.1f m further down" % -Ocean.level.x)
	var spot := today.ground(4.0, -37.0)
	me().teleport(spot + Vector3.UP * 0.1)
	await wait(0.5)
	check(spot.y < -1.4 and not me().swimming and me().is_on_floor(), "one stands on the sea floor, dry, at %.1f m" % spot.y)
	check(world.shoal.fish.values().all(func(f: Shoal.Fish) -> bool: return f.pos.y < Ocean.level.x or f.mode == Shoal.Mode.HOOKED or FishDB.get_species(f.species).get("cave", false)), "no fish swims in the air")
	check(today.state.pools.size() >= 4, "%d fish lie in pools" % today.state.pools.size())
	var at: Vector3 = today.state.pools[0][0]
	check(await _look(at + Vector3(0.7, 0.2, 1.0), at + Vector3.UP * 0.12, "E  Carry it back to the sea"), "one looks at us: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return today.state.pools[0][1] == 1, 1.0), "in our arms")
	s.ask("lift", 1)
	await wait(0.4)
	check(today.state.pools[1][1] == 0, "one at a time")
	me().teleport(today.ground(at.x, -47.0) + Vector3.UP * 0.2)
	check(await until(func() -> bool: return today.state.pools[0][1] == 2, 3.0), "in the water it swims off")
	# From the pier the water is far down now. A fish can be landed all the same.
	var tail := world.shoal.fish.size()
	world.shoal.clear()
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -59.0))
	me().yaw = 0.0
	me().pitch = -0.06
	me().hold("rod")
	await wait(0.3)
	var in_net := me().angler.surfacing_point()
	check(in_net.y < -3.0 and world.shoal._can_net(me(), in_net, Save.gear_value("net") + 1.55), "a net gets down to it, %.1f m under the boards (%d fish before)" % [Scenery.DECK - in_net.y, tail])
	check(not world.shoal._can_net(me(), in_net - Vector3.UP * 4.0, Save.gear_value("net") + 1.55), "but no further than that")
	# The buoy.
	var b := today.berth_at()
	var from := b + Vector3(-signf(b.x) * 2.4, 0.4, 0.6)
	for i in TideDay.PUSHES:
		check(await _look(from, today.buoy_pose().origin, "E  Push it upright"), "push %d: %s" % [i + 1, me().hands.prompt.replace("\n", " / ")])
		await tap("interact")
		await wait(0.6)
	check(today.upright(), "it stands")
	await wait(0.4)
	check(await _look(from, today.buoy_pose().origin, "E  Take the spare key"), "and there's a key: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return Save.count(TideDay.KEEP) == 1, 1.0), "to keep: %s" % [told.slice(-1)])
	# The ruler.
	at = today.state.ruler[1]
	check(await _look(at + Vector3(0.6, 0.2, 0.9), at + Vector3.UP * 0.05, "E  Pick up the yellow ruler"), "there's something yellow: %s" % me().hands.prompt)
	await tap("interact")
	await wait(0.4)
	var juno: Vector3 = today.actors.by.position
	check(await _look(juno + Vector3(0.4, 0.2, 1.7), juno + Vector3.UP * 0.9, "the ruler"), "for %s: %s" % [today.title("by"), me().hands.prompt])
	await tap("interact")
	check(await until(func() -> bool: return today.state.ruler[0] == 2, 1.0), "it has shrunk, or grown")
	# And back it comes.
	me().teleport(today.ground(4.0, -37.0) + Vector3.UP * 0.1)
	told.clear()
	await _to(0.352)
	await wait(0.3)
	check("The sea is coming back" in told, "one is told: %s" % [told])
	await _to(0.40)
	check(Ocean.level.x > -low and Ocean.level.x < -0.3, "slowly: %.1f m" % Ocean.level.x)
	await _to(0.48)
	check(absf(Ocean.level.x) < 0.05 and me().swimming, "it's all back and we swim")
	check(today._on_top.visible and today.buoy_pose().basis.y.y > 0.9, "Bubba is on his roof")
	# Left alone.
	today = await _begin("tide", 0.05)
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -40))
	await _to(0.52)
	check(today.buoy_pose().basis.y.y < -0.9 and today._on_top.visible, "nobody pushed: it came up the wrong way round, and he sits on it")
	check(today.state.pools.all(func(one: Array) -> bool: return one[1] == 2), "the fish have gone by themselves")
	s._stop()
	await wait(0.2)
	check(Ocean.level.x == 0.0, "the sea stays where it belongs")
	today = await _begin("tide", 0.12)
	await get_tree().physics_frame
	check(Ocean.level.x < -2.0, "once more")
	Clock.now += Clock.DAY * 0.9
	s._stop()                                       # in the middle of a step, not between two pictures
	for i in 3:
		await get_tree().physics_frame
	check(Ocean.level.x == 0.0, "whenever it ends")
	# A dock in shallow water: then it doesn't go out so far, or not at all.
	var id := world.base._next_id
	world.base._add.rpc(id, ShipDock.SLIP, NeighbourRoom.cell_at(Vector3(7.5, 0.8, -41.0)), 0, Vector3.ZERO, 0.0, {}, false)
	await wait(0.2)
	check(TideDay._low(world) == 0.0, "no tide while a dock stands in the shallows")
	world.base._remove.rpc(id)
	await wait(0.2)


# ------------------------------------------------------------------ the market

func _market() -> void:
	world.bay.step = 3
	var today: MarketDay = await _begin("market", 0.03)
	check(today.state.plank and MarketDay._spot(world) == 0, "a plank reaches the end of the pier")
	await _to(0.06)
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -61.0))
	me().yaw = 0.0
	await wait(0.3)
	await press("forward")
	await until(func() -> bool: return me().global_position.z < -65.0, 4.0)
	await press("forward", false)
	await wait(0.4)
	check(me().global_position.z < -64.0 and not me().swimming and me().is_on_floor(), "one walks over it onto the float: %v" % me().global_position)
	# From something ordinary all the way to the piano.
	var first: Array = []
	for thing: String in MarketDay.THINGS:
		if not today.state.wants[thing][0] in MarketDay.THINGS:
			first = today.state.wants[thing]
	_pack({first[0]: int(first[1]) + 2})
	var have := ""
	for n in 5:
		var next := ""
		for thing: String in MarketDay.THINGS:
			if today.state.wants[thing][0] == (first[0] if n == 0 else have):
				next = thing
		var i: int = today.goods().find(next)
		var boat := today._boats[i].global_transform
		var out := (boat.origin - (today.state.spot as Vector3)).normalized()
		check(await _look((today.state.spot as Vector3) + out * 1.2 + Vector3.UP * 0.6, boat * (MarketLooks.SHELF + Vector3(0, 0.15, 0)), "E  Swap "), "%d: %s" % [n + 1, me().hands.prompt])
		await tap("interact")
		check(await until(func() -> bool: return Save.count(next) == 1, 1.0), "%s it is" % Items.name_of(next))
		if n > 0:
			check(Save.count(have) == 0, "and the other one is gone")
		have = next
	check(have == "odd_piano" and Save.count(first[0]) == 2, "at the end there's a piano, for %d %s" % [first[1], Items.name_of(first[0]).to_lower()])
	Save.give({"odd_jumper": 1})
	s.pay(today.state.wants["odd_jumper"][0], 1, "swap", "odd_jumper")
	await wait(0.4)
	check(Save.count("odd_jumper") == 1, "everything once")
	s.pay("odd_jumper", 1, "swap", "odd_piano")
	await wait(0.4)
	check(Save.count("odd_jumper") == 1 and s._pays.is_empty(), "the wrong thing comes back")
	# Left alone.
	var was := today.goods()
	await _to(0.59)
	var now_ := today.goods()
	check(int(today.state.swaps[0]) == 5 and now_ != was and range(5).all(func(k: int) -> bool: return now_.has(MarketDay.THINGS[k])), "in the afternoon they swap with each other: %s" % [now_])
	await _to(0.63)
	check(today._people[0].global_position.distance_to(today._boats[1].global_position) < 1.5 and today._people[4].global_position.distance_to(today._boats[0].global_position) < 1.5, "and everybody rows home in another boat")
	await _to(0.69)
	check(today._boats[0].global_position.distance_to(today.state.spot) > 40.0, "far off by night")
	# A deck in front of the pier.
	world.base._add.rpc(world.base._next_id, "floor", NeighbourRoom.cell_at(Vector3(0, 0.8, -64.0)), 0, Vector3.ZERO, 0.0, {}, false)
	await wait(0.2)
	check(MarketDay._spot(world) > 0, "with a deck there they tie up further out")
	for id: int in world.base.pieces.keys():
		world.base._remove.rpc(id)
	world.bay.step = 0
	check(not MarketDay.fits(world, 10), "nobody comes to an empty pier")
	world.bay.step = 3
	await wait(0.2)


# ------------------------------------------------------------------ the small whale

func _whale() -> void:
	var today: WhaleDay = await _begin("whale", 0.05)
	_pack({})
	await _to(0.08)
	check(today.calf_at().distance_to(WhaleDay.HOME) < 16.0, "it goes round before the pier")
	check(today.mother_pose().origin.distance_to(Vector3(0, 0, -61)) > 70.0, "and she's far out")
	var near := await until(func() -> bool:
		me().teleport(s.node._calf.global_position + Vector3(1.8, -1.2, 1.6))
		face(s.node._calf.global_position + Vector3.UP * 0.25)
		return "E  Stroke it" in me().hands.prompt, 3.0)
	check(near, "one can stroke it: %s" % me().hands.prompt.replace("\n", " / "))
	me().lamp = false
	await wait(0.3)
	# With a lamp it comes along, all the way to her.
	me().lamp = true
	var start := today.calf_at()
	for i in 700:
		var to := (today.mother_pose() * Vector3(0, 0, -WhaleDay.HALF)) * Vector3(1, 0, 1)
		var here := me().global_position
		me().teleport(here + ((to - here) * Vector3(1, 0, 1)).limit_length(0.62) + Vector3(0, -1.2 - here.y, 0))
		Clock.now += 0.25
		today.tick(0.25)
		if i % 20 == 0:
			await get_tree().physics_frame
		if today.state.met > 0.0:
			break
	check(today.state.met > 0.0 and today.calf_at().distance_to(start) > 50.0, "it swam %.0f m after the lamp, and there she is" % today.calf_at().distance_to(start))
	me().lamp = false
	Clock.now += 9.0
	await wait(0.4)
	check(await _look(today.duck_at() + Vector3(0.9, -1.35, 0.9), today.duck_at() + Vector3.UP * 0.12, "E  Take the bath duck"), "something came out with her breath: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return Save.count(WhaleDay.KEEP) == 1, 1.0), "to keep: %s" % [told.slice(-1)])
	s.ask("duck")
	await wait(0.4)
	check(Save.count(WhaleDay.KEEP) == 1, "one each")
	Clock.now += 60.0
	await wait(0.2)
	check(today.gone() and not today._mother.visible, "and off they went")
	# Nobody leads it any more.
	today = await _begin("whale", 0.05)
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -50))
	s.share({"calf": [Vector3(-10, 0, -118), Vector3.ZERO, Clock.now]})
	await _to(0.16)
	check(today.calf_at().distance_to(WhaleDay.HOME) < 24.0, "alone it comes back to the pier")
	# Left alone she comes herself.
	await _to(0.44)
	check(today.state.fetches > 0.0 and today.state.met == 0.0, "at noon she sets off")
	await _to(0.48)
	check(today.state.met > 0.0 and absf(today.duck_at().y - Scenery.DECK) < 0.01, "she has been at the pier, and left a duck there")
	await _to(0.60)
	check(today.gone(), "home, both of them")
	for b in world.sealife.beasts:
		if b.kind == "whale":
			check(await until(func() -> bool: return not b.node.visible, 0.5), "there's only one of her")
	s._stop()
	await wait(0.2)
	for b in world.sealife.beasts:
		if b.kind == "whale":
			check(b.node.visible, "and she's back on her round")


# ------------------------------------------------------------------ opened again

## The evening before a day on which nothing but this one can come.
func _evening_before(kind: String) -> void:
	var day := 10
	while day < 400 and (Surprises.quiet(s.seed_, day + 1) or not Surprises.kinds()[kind].fits(world, day + 1)):
		day += 1
	s.log_ = {}
	for other: String in Surprises.kinds():
		if other != kind:
			s.log_[other] = day
	s._picked = day
	s._heard = 0
	world.clock._set_now.rpc((day - 1 + Surprises.FAR + 0.005) * Clock.DAY)


## What comes from the sea is heard far out, once, and whoever listens is told which one it is.
func _far() -> void:
	s._stop()
	world.bay.step = 3
	var told_of: Array[String] = []
	var heard: Array[String] = []
	var tell := func(what: String) -> void: told_of.append(what)
	var hear := func(what: String) -> void: heard.append(what)
	s.far.connect(tell)
	Sfx.captioned.connect(hear)
	var captions: Variant = Settings.now.captions
	Settings.now.captions = true
	for kind: String in Surprises.kinds():
		for later: bool in [false, true]:
			world.great.done = later
			told_of.clear()
			heard.clear()
			_evening_before(kind)
			await wait(1.0)
			var wants: Array[String] = []
			if Surprises.SEA.has(kind) and kind not in Surprises.LEFT_OUT:
				wants.append(kind)
			check(told_of == wants, "%s, the evening before: %s" % [kind, told_of])
			var out := heard.filter(func(line: String) -> bool: return line.ends_with("far out")).size()
			check(out == (0 if later else wants.size()), "heard at once: %d" % out)
			if later and not wants.is_empty():
				await wait(5.0)
				check(not heard.any(func(line: String) -> bool: return line.ends_with("far out")), "not yet after six seconds")
				await wait(1.6)
				check(heard.filter(func(line: String) -> bool: return line.ends_with("far out")).size() == 1 and told_of.size() == 1, "but after seven, once")
	world.great.done = false
	Settings.now.captions = captions
	s.far.disconnect(tell)
	Sfx.captioned.disconnect(hear)


func _saves() -> void:
	world.bay.step = 3
	for kind: String in Surprises.kinds():
		var today := await _begin(kind, 0.03, 24 if Surprises.SEASONS.get(kind, []) == [3] else 10)
		await _to(0.3)
		if s.node == null:
			check(false, "%s is still there at 0.3" % kind)
			continue
		var state := today.state.duplicate(true)
		await _again()
		world.bay.step = 3
		var same: bool = s.node != null and s.kind == kind
		for key: String in state:
			# What moves on by itself has moved on meanwhile.
			same = same and (key in ["calf", "folk", "go", "gulls"] or str(s.node.state.get(key)) == str(state[key]))
		check(same, "%s goes on where it was" % kind)
	# A world that never heard of it.
	s.load_state(null)
	check(s.kind == "" or s.node != null, "a world from before opens")
	s.load_state({"seed": "x", "kind": 7, "log": [1], "day": 1.5, "state": 3})
	check(s.seed_ == 0 and s.log_.is_empty(), "and nonsense is no surprise")


## Piers that people really built, in worlds from before this.
func _old() -> void:
	for from: String in ["from_013", "from_015"]:
		Net.leave()
		await wait(0.2)
		DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/%s/s_world1.sav" % from), World.world_path(1))
		Net.play_solo()
		await wait(1.0)
		Controls.set_menu_open(false)
		world.neighbours.set_process(false)
		check(s.node == null and s.log_.is_empty(), "%s: day %d, and nothing was here yet" % [from, Clock.day()])
		for one: String in Surprises.kinds():
			var good := range(8, 22).filter(func(day: int) -> bool: return Surprises.kinds()[one].fits(world, day)).size()
			check(good > 3, "with %d pieces there: %s on %d days of 14" % [world.base.pieces.size(), one, good])
		var something := 0
		var asked := 0
		for day in range(10, 94):
			if Surprises.quiet(s.seed_, day):
				continue
			asked += 1
			var one := s.choose(day)
			if one:
				something += 1
				s.log_[one] = day
		check(something > asked * (0.85 if Surprises.LEFT_OUT.is_empty() else 0.15), "%d of %d days get something at that pier" % [something, asked])


# ------------------------------------------------------------------ two of them

func _mark(name_: String) -> void:
	FileAccess.open(sync.path_join(name_), FileAccess.WRITE).store_8(1)


func _until_mark(name_: String, seconds := 60.0) -> bool:
	var there := await until(func() -> bool: return FileAccess.file_exists(sync.path_join(name_)), seconds)
	if not there:
		check(false, "waited for the other one: %s" % name_)
	return there


func _calm() -> void:
	Controls.set_menu_open(false)
	world.neighbours.set_process(false)


## The same day for both, without anything the host would do by itself in the meantime.
func _host_day(kind: String, part: float) -> Surprise:
	var day := _day_for(kind)
	s._picked = day
	world.clock._set_now.rpc((day - 1 + part) * Clock.DAY)
	s.start(kind)
	await wait(0.6)
	return s.node


func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT), "max_players": 4}).is_empty(), "the world opens")
	await wait(0.4)
	_calm()
	world.bay.step = 3
	world.bay._settle()
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -48))
	if not await until(func() -> bool: return world.players.size() == 2, 90.0):
		check(false, "a friend joins")
		return
	var guest: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	await wait(1.0)

	# The crate: she opens it, both carry, she leaves with one in her arms and comes back.
	var crate: CrateDay = await _host_day("crate", 0.05)
	_mark("crate")
	check(await until(func() -> bool: return crate.many() > 0, 20.0) and crate.many() == 15, "Moss opens the crate: %d for two" % crate.many())
	check(await until(func() -> bool: return crate.in_arms(guest.id) == 2, 20.0), "she has two in her arms, and Hazel sees it")
	_mark("crate_seen")
	var her := guest.id
	check(await until(func() -> bool: return not world.players.has(her), 20.0), "she leaves")
	check(await until(func() -> bool: return crate.state.pen.all(func(one: Array) -> bool: return one[0] != 1), 3.0), "and lets go of them")
	check(await until(func() -> bool: return world.players.size() == 2, 60.0), "and comes back")
	guest = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	await _until_mark("crate_again")
	for i in crate.many():
		crate.state.pen[i] = [2]
	s.share({"pen": crate.state.pen})
	_mark("crate_full")
	await _until_mark("crate_mine")
	guest = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]

	# Tricks: from too far, twice, and with nonsense.
	await _until_mark("tricks", 40.0)
	await wait(0.4)
	check(crate.many() == 15 and crate.inside() == 15 and s.kind == "crate", "nothing she makes up changes anything")

	# The snail: both do something for it.
	var snail: SnailDay = await _host_day("snail", 0.10)
	_mark("snail")
	check(await until(func() -> bool: return snail._quick > Clock.now, 20.0), "Moss feeds the snail")
	check(await until(func() -> bool: return float(snail.state.go[2]) == SnailDay.FAST, 2.0), "and it hurries")
	_mark("snail_fed")
	await _until_mark("snail_seen")

	# Sprats: each finds a wooden one, and nobody gets the same fish twice.
	var sprats: SpratDay = await _host_day("sprats", 0.16)
	check(int(sprats.state.wood) == 3, "a wooden one for everybody, and one over: %d" % int(sprats.state.wood))
	var w := int(sprats.state.many) - 1
	me().teleport((sprats.spot(w)[0] as Vector3) + Vector3(0.0, 0.1, 1.2))
	await wait(0.5)
	s.ask("take", w)
	check(await until(func() -> bool: return Save.count(SpratDay.KEEP) == 1, 3.0), "Hazel has hers")
	me().teleport(Vector3(-6, world.terrain.height(-6, -20) + 0.1, -20))
	await wait(0.6)
	_mark("sprats")
	check(await until(func() -> bool: return (w - 1) in sprats.state.gone, 20.0), "Moss has another")
	await _until_mark("sprats_done")

	# The sea goes out for both.
	await _host_day("tide", 0.10)
	me().teleport(s.node.ground(4.0, -37.0) + Vector3.UP * 0.2)
	await wait(1.0)
	check(not me().swimming and Ocean.level.x < -3.0, "Hazel stands on the sea floor")
	_mark("tide")
	check(await until(func() -> bool: return int(s.node.state.push[0]) > 0, 20.0), "Moss pushes")
	await wait(0.4)
	me().teleport(s.node.berth_at() + Vector3(-signf(s.node.state.berth.x) * 2.4, 0.3, 0.9))
	await wait(0.6)
	check(await until(func() -> bool:
		s.ask("push")
		return s.node.upright(), 12.0), "and Hazel does, and it stands")
	_mark("tide_up")
	await _until_mark("tide_done")

	# The market: everybody swaps for themselves.
	var market: MarketDay = await _host_day("market", 0.08)
	_mark("market")
	await _until_mark("market_done")
	check(market.goods().size() == 5, "all five things are still there")

	# The raft: breakfast for two.
	var raft: RaftDay = await _host_day("raft", 0.20)
	raft.state.up = Clock.now + 200.0
	s.share({"up": Clock.now + 200.0, "woke": Clock.now - 30.0})
	me().teleport(raft._raft.global_position + Vector3(0.95, 0.5, 1.15))
	_mark("raft")
	await wait(0.6)
	s.ask("share")
	check(await until(func() -> bool: return Save.count(RaftDay.CUP) == 1, 3.0), "Hazel gets an egg cup")
	await _until_mark("raft_done")

	# The whale goes after her lamp.
	var whale: WhaleDay = await _host_day("whale", 0.10)
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -40))
	_mark("whale")
	await _until_mark("whale_led", 60.0)
	check(whale.calf_at().distance_to(world.isles.player_pos(guest)) < 9.0, "the small whale swims after Moss: %.1f m" % whale.calf_at().distance_to(world.isles.player_pos(guest)))
	_mark("whale_seen")
	# In the evening something is heard far out, and both are told once what it was.
	var told_of: Array[String] = []
	s.far.connect(func(what: String) -> void: told_of.append(what))
	var which: Array = Surprises.SEA.keys().filter(func(one: String) -> bool: return one not in Surprises.LEFT_OUT)
	_evening_before(which[-1])
	await wait(1.2)
	check(told_of == ([which[-1]] as Array[String]), "the host is told of what's far out, once: %s" % [told_of])
	_mark("far")
	await _until_mark("far_too")
	# She sleeps, he doesn't, and the next day comes for both.
	var day := Clock.day()
	world.clock._set_now.rpc((day + 0.01) * Clock.DAY)
	check(await until(func() -> bool: return s.day != day or s.node == null, 3.0), "in the morning yesterday's is gone")
	_mark("next")
	await _until_mark("guest_done", 60.0)


func _guest() -> void:
	Save.player_name = "Moss"
	var seen: Array[String] = []
	s.began.connect(func(id: String) -> void: seen.append(id))
	var told_of: Array[String] = []
	s.far.connect(func(what: String) -> void: told_of.append(what))
	await wait(1.2)
	if not await _get_in(coop_port(PORT)):
		check(false, "she gets in")
		return
	await _until_mark("crate")
	var crate := func() -> CrateDay: return s.node as CrateDay
	check(s.today().get("id") == "crate" and not s.today().sea and "crate" in seen, "she knows what's on today: %s" % s.today())
	_pack({})
	var box := (s.node as CrateDay).box() + Vector3(0, 0.55, 0)
	check(await _look(box + Vector3(0.7, -0.45, 1.5), box, "E  Open it"), "it ticks for her too: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return crate.call().many() == 15, 4.0), "out they come")
	await wait(4.0)
	for n in 2:
		var free := range(15).filter(func(k: int) -> bool: return crate.call().state.pen[k][0] == 0 and crate.call().out_there(k))
		me().teleport(crate.call().where(free[0])[0] + Vector3(-0.8, 0.1, -0.9))
		await wait(0.35)
		s.ask("take", free[0])
		await wait(0.5)
	check(crate.call().in_arms(me().id) == 2, "two in her arms")
	await _until_mark("crate_seen")
	Net.leave()
	await wait(1.0)
	check(s.node == null and Ocean.level.x == 0.0, "at home nothing of it is left")
	check(await _get_in(coop_port(PORT)), "back again")
	check(await until(func() -> bool: return s.kind == "crate", 5.0) and crate.call().many() == 15 and crate.call().state.open > 0.0, "she sees it as it is now")
	_mark("crate_again")
	await _until_mark("crate_full")
	await wait(0.4)
	check(await _look(box + Vector3(0.7, -0.45, 1.5), box, "E  Take one for yourself"), "one for her: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return Save.count(CrateDay.KEEP) == 1, 3.0), "a tin penguin")
	Net.leave()
	await wait(0.8)
	check(await _get_in(coop_port(PORT)), "out and in once more")
	await until(func() -> bool: return s.kind == "crate", 5.0)
	await wait(0.4)
	check(s.mine.get("tin", false) == true, "they remember that she has hers")
	me().teleport(box + Vector3(0.7, -0.45, 1.5))
	await wait(0.4)
	s.ask("keep")
	await wait(0.6)
	check(Save.count(CrateDay.KEEP) == 1, "so there's no second one")
	_mark("crate_mine")

	# What a stranger's program could send.
	me().teleport(Vector3(30, 5, 20))
	await wait(0.5)
	for one: Array in [["open", null], ["take", 3], ["take", -1], ["take", 99], ["take", "x"], ["take", Vector3.INF], ["back", {}], ["keep", NAN], ["nonsense", null], ["a very long word that nobody has ever used here", null], ["talk", ["by"]], ["talk", 7]]:
		s._ask.rpc_id(1, s.day, one[0], one[1])
		await wait(0.26)
	s._ask.rpc_id(1, 3, "open", null)
	for one: Array in [["wood", 1, "feed", null], ["odd_penguin", 1, "swap", "odd_piano"], ["not a thing", 1, "swap", 0], ["wood", -4, "feed", null], ["wood", 5000, "feed", null]]:
		s._paid.rpc_id(1, s.day, 500 + randi() % 99, one[0], one[1], one[2], one[3])
		await wait(0.26)
	_pack({"wood": 2})
	s.pay("wood", 1, "feed")
	await wait(0.5)
	check(Save.count("wood") == 2 and s._pays.is_empty(), "what the host doesn't want comes back")
	_mark("tricks")

	await _until_mark("snail")
	await until(func() -> bool: return s.kind == "snail", 3.0)
	_pack({"fibre": 2})
	_hold("fibre")
	check(await _look(_beside(), _mid(), "LMB  Give it the fibre"), "for the snail: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	check(await until(func() -> bool: return Save.count("fibre") == 1, 3.0), "one bunch")
	await _until_mark("snail_fed")
	check(await until(func() -> bool: return float(s.node.state.go[2]) == SnailDay.FAST, 3.0), "it's as fast on her screen")
	_mark("snail_seen")

	await _until_mark("sprats")
	await until(func() -> bool: return s.kind == "sprats", 3.0)
	var sprats := s.node as SpratDay
	_pack({})
	var w := int(sprats.state.many) - 1
	var at: Vector3 = sprats.spot(w)[0]
	me().teleport(at + Vector3(0, 0.1, 1.2))
	await wait(0.5)
	s.ask("take", w)
	await wait(0.6)
	check(Save.count(SpratDay.KEEP) == 0, "his is gone, it lies on the same spot for both")
	at = sprats.spot(w - 1)[0]
	check(await _look(at + Vector3(0, 0.1, 1.2), at + Vector3.UP * 0.08, "E  Pick up the wooden one"), "another: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return Save.count(SpratDay.KEEP) == 1, 3.0), "that one is hers")
	_mark("sprats_done")

	await _until_mark("tide")
	await until(func() -> bool: return s.kind == "tide", 3.0)
	var tide := s.node as TideDay
	await wait(0.5)
	check(Ocean.level.x < -3.0, "the sea is as low for her")
	var b := tide.berth_at()
	check(await _look(b + Vector3(-signf(b.x) * 2.4, 0.4, 0.6), tide.buoy_pose().origin, "E  Push it upright"), "she can push: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await _until_mark("tide_up")
	check(await until(func() -> bool: return tide.upright(), 3.0), "it stands for her too")
	s.ask("key")
	check(await until(func() -> bool: return Save.count(TideDay.KEEP) == 1, 3.0), "and she gets a key")
	_mark("tide_done")

	await _until_mark("market")
	await until(func() -> bool: return s.kind == "market", 3.0)
	var market := s.node as MarketDay
	check(Ocean.level.x == 0.0, "the sea is back")
	for thing: String in MarketDay.THINGS:
		var price: Array = market.state.wants[thing]
		if price[0] in MarketDay.THINGS:
			continue
		_pack({price[0]: int(price[1])})
		var boat := market._boats[market.goods().find(thing)].global_transform
		me().teleport((market.state.spot as Vector3) + (boat.origin - (market.state.spot as Vector3)).normalized() * 1.2 + Vector3.UP * 0.6)
		await wait(0.5)
		s.pay(price[0], int(price[1]), "swap", thing)
		check(await until(func() -> bool: return Save.count(thing) == 1 and Save.count(price[0]) == 0, 3.0), "%s for %d %s" % [Items.name_of(thing), price[1], price[0]])
	_mark("market_done")

	await _until_mark("raft")
	await until(func() -> bool: return s.kind == "raft", 3.0)
	me().teleport((s.node as RaftDay)._raft.global_position + Vector3(0.4, 0.5, 1.2))
	await wait(1.4)
	s.ask("share")
	check(await until(func() -> bool: return Save.count(RaftDay.CUP) == 1, 3.0), "there's enough egg for her as well")
	_mark("raft_done")

	await _until_mark("whale")
	await until(func() -> bool: return s.kind == "whale", 3.0)
	var whale := s.node as WhaleDay
	me().teleport(whale.calf_at() + Vector3(4, -1.2, 3))
	me().lamp = true
	await wait(0.5)
	for i in 60:
		me().teleport(me().global_position + Vector3(0.25, -1.2 - me().global_position.y, -0.35))
		await wait(0.1)
	_mark("whale_led")
	await _until_mark("whale_seen")
	me().lamp = false
	await _until_mark("far")
	await wait(0.6)
	check(told_of.size() == 1 and Surprises.SEA.has(told_of[0]), "and so is she, once in all this time: %s" % [told_of])
	_mark("far_too")
	await _until_mark("next")
	await wait(0.6)
	check(s.node == null or s.day == Clock.day(), "a new day for her as well")
	_mark("guest_done")


func _get_in(port: int, others := 2) -> bool:
	for tries in 30:
		if not Net.active:
			Net.join("127.0.0.1:%d" % port)
		if await until(func() -> bool: return Net.active and world.players.size() >= others and me() != null, 3.0):
			await wait(0.6)
			_calm()
			return true
	return false


# ------------------------------------------------------------------ on a server

## Somebody is up at any hour there: she comes in the middle of a day, sees what's on, and goes on
## through the next mornings.
func _visitor() -> void:
	Save.player_name = "Moss"
	await wait(4.0)
	if not await _get_in(PORT + 2, 1):
		check(false, "in through the server's door")
		return
	check(true, "on a server, in a world from before, day %d" % Clock.day())
	var met := {}
	var empty := 0
	var before := Clock.day()
	for n in 9:
		_mark("next%d" % n)
		if not await until(func() -> bool: return Clock.day() > before, 10.0):
			check(false, "the next morning comes")
			break
		before = Clock.day()
		await wait(1.6)
		if s.node == null:
			empty += 1
			continue
		check(not met.has(s.kind) and s.today().id == s.kind, "day %d: %s" % [before, s.kind])
		met[s.kind] = before
		if met.size() == 1:
			# Out and in again: the same one, as it is.
			var was := s.kind
			Net.leave()
			await wait(1.0)
			check(await _get_in(PORT + 2, 1) and await until(func() -> bool: return s.kind == was, 4.0), "whoever comes later sees the same: %s" % s.kind)
	check(met.size() >= 2 and empty >= 2, "%d mornings with something, %d without" % [met.size(), empty])
	_mark("done")
	await wait(1.0)

