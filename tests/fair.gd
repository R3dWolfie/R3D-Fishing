extends Bot
## The ferris wheel and the arcade corner, with and without sparks, and with people who pay.
## Alone, then a host and a guest: tools/test.sh fair [--solo|--coop]. PART=ride for one of them,
## PART=econ measures a day (ECON=hand, alone, arcade or mine; SEED=3).

const PARTS := ["said", "data", "place", "turn", "people", "alone", "ride", "down", "games", "play", "crabs", "diners", "saved"]
const SPOT := Vector3(9.0, 0.0, -19.0)

var _role := "solo"
var _sync := ""
var b: Base
var fair: Fair
var said: Array[String] = []
var wheel: Base.Piece
var jar: Base.Piece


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
	fair = world.fair
	b.said.connect(func(words: String) -> void: said.append(words))
	match _role:
		"solo": await _solo()
		"host": await _host()
		"guest": await _guest()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _solo() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	Net.play_solo()
	Controls.set_menu_open(false)
	var only := OS.get_environment("PART")
	for part: String in PARTS + ["econ"]:
		if part in only.split(",") or only.is_empty() and part != "econ":
			print("NOTE  -- ", part)
			await call("_" + part)


func _write(what: String, words := "x") -> void:
	var f := FileAccess.open(_sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(words)
	f.close()
	DirAccess.rename_absolute(_sync.path_join(what + ".tmp"), _sync.path_join(what))


func _read(what: String, seconds := 60.0) -> String:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)
	return FileAccess.get_file_as_string(_sync.path_join(what))


# ------------------------------------------------------------------ helpers

## The wheel by the sea with a big jar of sparks beside it. Nobody comes unless `people`.
func _beach(part := 0.3, people := false, sparks := 3000.0, more: Array = []) -> void:
	fair.reset()
	world.scoop.reset()
	world.neighbours.reset()
	Save.pack.clear()
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	me().pick(1)
	if me().sitting:
		me().sitting = false
	Clock.now = Clock.DAY * (8.0 + part)
	var at := Vector3(SPOT.x, world.terrain.height(SPOT.x, SPOT.z), SPOT.z)
	var rows: Array = [[1, FairData.WHEEL, Vector3i.ZERO, 0, at, PI, {}], [2, "granny_jar", Vector3i.ZERO, 0, at + Vector3(-4.6, 0, 1.5), 0.0, {"sparks": sparks}]]
	rows.append_array(more)
	b.load_state(rows)
	b.kitchen.send_to(1)
	wheel = b.pieces[1]
	jar = b.pieces[2]
	fair.crowd._bar(1).wait = 0.5 if people else 1e9
	said.clear()
	me().teleport(FairWheel.out(wheel, Vector3(1.9, 0.3, 4.2)))
	await wait(0.8)


func _at_lever() -> void:
	var spot := FairWheel.out(wheel, Vector3(2.35, 0, 3.5))
	spot.y = world.terrain.height(spot.x, spot.z) + 0.05
	me().teleport(spot)
	face(FairWheel.out(wheel, FairWheel.LEVER + Vector3.UP * 0.9))
	await wait(0.2)


func _at_gate() -> void:
	me().teleport(FairWheel.out(wheel, Vector3(0, FairWheel.DECK + 0.05, 1.7)))
	face(FairWheel.out(wheel, Vector3(0, 1.3, 0.2)))
	await wait(0.2)


func _prompt() -> String:
	return (me().hands.prompt + " / " + me().hands.keys).replace("\n", " / ")


func _someone(test: Callable, seconds := 60.0) -> Dictionary:
	var out := [{}]
	await until(func() -> bool:
		for v: Dictionary in fair.crowd.swimmers.values():
			if test.call(v):
				out[0] = v
				return true
		return false, seconds)
	return out[0]


func _dark() -> void:
	jar.data.sparks = 0.0
	b.power.invalidate()


func _bright() -> void:
	jar.data.sparks = 3000.0
	b.power.invalidate()


## Somebody in the queue right now.
func _queue(i: int, who: String, mate := 0) -> Dictionary:
	var c := fair.crowd
	var w := c.way(wheel)
	c._serial += 1
	var plan := NeighbourPose.still(w.spots[i], NeighbourPose.WAIT, 0, w.heads[i])
	plan["wet"] = Vector2(-2, -1)
	plan["hop"] = Vector2(-2, -1)
	var v := {"id": c._serial, "bar": wheel.id, "who": who, "phase": "queue", "plan": plan, "want": "ride", "got": "", "at": Clock.now, "spot": i, "wide": 0.0, "t": 9.0, "wait": 5.0, "said": 0.0,
		"seat": -1, "slot": -1, "from": 0.0, "rounds": 1, "views": 0, "mate": mate}
	v["came"] = Scoop._plan(w.way_in(i, 0.0), w.heads[i])
	c.swimmers[v.id] = v
	c._publish(v)
	return v


# ------------------------------------------------------------------ the parts

func _data() -> void:
	for row: Array in [[FairData.BIG, 7500, Vector2i(3, 3)], [FairData.ARCADE, 2000, Vector2i(2, 3)]]:
		var idea: Dictionary = Ideas.LIST[row[0]]
		check(idea.branch == "Big plans" and idea.price == row[1] and idea.card == row[2] and idea.about.to_lower().contains("sparks"), "%s is a big plan for $%d and says it wants sparks" % [idea.name, idea.price])
		check(Ideas.comes_along(row[0]).size() > 0 and Topics.IDEAS.has(row[0]), "its first piece comes along")
	var cards := {}
	for id: String in Ideas.LIST:
		if Ideas.LIST[id].branch == "Big plans":
			cards[Ideas.LIST[id].card] = int(cards.get(Ideas.LIST[id].card, 0)) + 1
	check(cards.values().max() == 1, "no two cards lie on each other")
	for kind: String in FairData.KINDS:
		var info: Dictionary = Pieces.LIST[kind]
		var mesh := Pieces.sample(kind)
		var box := mesh.get_aabb()
		if kind == FairData.WHEEL:
			for part: Array in [["frame", WheelLooks.frame], ["stand", WheelLooks.stand], ["spokes", WheelLooks.spokes], ["acorn", WheelLooks.acorn.bind(0)], ["bulbs", WheelLooks.bulbs]]:
				print("NOTE     %s %d" % [part[0], WheelLooks._once(part[0], part[1]).surface_get_array_len(0) / 3])
			print("NOTE  the lighthouse: %d" % (Pieces.sample(GrandData.TOWER).surface_get_array_len(0) / 3))
		print("NOTE  %s: %d triangles, %.2v from %.2v" % [info.name, mesh.surface_get_array_len(0) / 3, box.size, box.position])
		check(Ideas.for_piece(kind) in [FairData.BIG, FairData.ARCADE] and info.cost.keys().all(func(id: String) -> bool: return Items.LIST.has(id)), "%s belongs to an idea and is made of things there are" % info.name)
		check(kind == FairData.WHEEL or box.size.x < info.size.x + 0.12 and box.size.z < info.size.z + 0.12 and box.size.y < info.size.y + 0.12 and box.position.y > -0.03, "%s is as big as it looks (%.2v in %.2v)" % [info.name, box.size, info.size])
		check(not Cabin.allowed(kind).is_empty(), "%s stays ashore: %s" % [info.name, Cabin.allowed(kind)])
	check(FairData.TURNS <= Power.KINDS.turbine.make * 0.7 and FairData.SCREEN * 2.0 + FairData.TURNS <= Power.KINDS.turbine.make, "a wind turbine turns the wheel and runs both cabinets")
	for line: String in FairPeople.all_lines():
		if line.length() > 46 or line.contains("!") or line.contains("—"):
			check(false, "too long or too loud: %s" % line)
	# The turning itself, as a line: no jump, no faster than it should be.
	var p := Base.Piece.new()
	p.kind = FairData.WHEEL
	p.data = {"spin": {"a": 0.4, "at": 100.0, "v0": 0.0, "v1": FairWheel.FAST, "t1": 100.0, "r": FairWheel.RAMP}}
	var worst := 0.0
	var was := FairWheel.total(p, 99.0)
	for i in 2000:
		var now := FairWheel.total(p, 99.0 + i * 0.01)
		worst = maxf(worst, absf(now - was))
		was = now
	check(worst <= FairWheel.FAST * 0.0101 and was > 0.4 + FairWheel.FAST * 15.0, "it gets going softly (%.5f)" % worst)
	check(FairWheel.FAST * FairWheel.R < 0.7, "and stays slow: %.2f m/s, a round in %d s" % [FairWheel.FAST * FairWheel.R, roundi(TAU / FairWheel.FAST)])


func _place() -> void:
	Ideas.bought.clear()
	await _beach()
	var at := wheel.pos
	check(b.why_not(FairData.WHEEL, Vector3i.ZERO, 0, at + Vector3(30, 0, 0), 0.0).contains("Ferris wheel"), "without the idea it can't be built")
	Ideas.grant(FairData.BIG)
	Ideas.grant(FairData.ARCADE)
	check(b.why_not(FairData.WHEEL, Vector3i.ZERO, 0, at + Vector3(30, 0, 0), 0.0).contains("One"), "one is enough")
	var aside := FairWheel.out(wheel, Vector3(4.4, 0, -0.7))
	aside.y = world.terrain.height(aside.x, aside.z)
	check(b.why_not("parasol", Vector3i.ZERO, 0, aside, 0.0).contains("turns here"), "nothing tall goes where the acorns come by (%s)" % b.why_not("parasol", Vector3i.ZERO, 0, aside, 0.0))
	check(b.why_not("floor", Pieces.cell_of(wheel.pos + Vector3(0, 5.0, 0)), 0).contains("turns here"), "and no floor")
	wheel.data["jar"] = 12
	check(b.why_keep(1).contains("coins"), "with coins in the jar it stays (%s)" % b.why_keep(1))
	wheel.data.erase("jar")
	b.take_down(1)
	await wait(0.4)
	check(not b.pieces.has(1) and Save.count("plank") == 50 and Save.count("gear") == 8, "taken down it gives everything back")
	# A bit to the side of the one in these tests, where no bush grows.
	var fits := 0
	for x in range(-24, 25):
		for z in range(-26, 20):
			var spot := Vector3(x, world.terrain.height(x, z), z)
			if spot.y > 0.2 and b.why_not(FairData.WHEEL, Vector3i.ZERO, 0, spot, PI).is_empty():
				fits += 1
				if spot.distance_to(SPOT) < at.distance_to(SPOT) or fits == 1:
					at = spot
	check(fits > 20, "it fits on the home island in %d places, at %v" % [fits, at])
	me().teleport(at + Vector3(0, 0.5, -3.5))
	await wait(0.3)
	var why := b.build(FairData.WHEEL, Vector3i.ZERO, 0, at, PI)
	await wait(0.5)
	check(why.is_empty() and fair.pieces(FairData.WHEEL).size() == 1 and Save.count("plank") == 0, "and is built for what it costs (%s, %s)" % [why, said.slice(-2)])
	var steep := Vector3(0, 0, 0)
	for x in range(-40, 40, 4):
		var h := world.terrain.height(x, 6)
		if h > 0.5 and absf(world.terrain.height(x + 3, 6) - h) > 1.2:
			steep = Vector3(x, h, 6)
	b.load_state([])
	await wait(0.2)
	check(b.why_not(FairData.WHEEL, Vector3i.ZERO, 0, steep, 0.0).contains("level ground"), "not on a slope (%s)" % b.why_not(FairData.WHEEL, Vector3i.ZERO, 0, steep, 0.0))
	# On a deck of three by two over the sea.
	var rows: Array = []
	var cell := Vector3i(3, 0, -13)
	for x in 3:
		for z in 2:
			rows.append([10 + x * 2 + z, "floor", cell + Vector3i(x, 0, z), 0, Vector3.ZERO, 0.0, {}])
	b.load_state(rows)
	await wait(0.3)
	var middle := Pieces.center(cell + Vector3i(1, 0, 0)) + Vector3(0, 0, 1.5)
	why = b.why_not(FairData.WHEEL, Vector3i.ZERO, 0, middle, 0.0)
	check(why.is_empty(), "a deck of three by two carries it (%s)" % why)
	b._add.rpc(40, FairData.WHEEL, Vector3i.ZERO, 0, middle, 0.0, {}, false)
	await wait(0.3)
	check(b.why_keep(10).contains("standing on it") or b.why_keep(12).contains("standing on it"), "and stays as long as the wheel does (%s)" % b.why_keep(12))
	check(b.why_not("wall", cell + Vector3i(1, 0, 1), 1).contains("turns here") or b.why_not("roof", cell + Vector3i(1, 1, 0), 0).contains("turns here"), "no roof over it")


## Every action with the key the line names, in both sets.
func _said() -> void:
	var was: String = Settings.now.key_set
	for keys: String in ["classic", "block"]:
		Settings.put("key_set", keys)
		await _beach()
		for rod: bool in [false, true]:
			me().hold("rod") if rod else me().pick(1)
			var with := "%s keys%s" % [keys, ", rod in the paws" if rod else ""]
			await _at_lever()
			check(await tap_said("Let it turn") and await until(func() -> bool: return float(FairWheel.spin(wheel).v1) > 0.0, 2.0), "%s: the lever lets it turn" % with)
			await wait(1.0)
			check(await tap_said("Stop at") and await until(func() -> bool: return FairWheel.still(wheel), 30.0), "%s: and stops it" % with)
			_dark()
			await wait(2.5)
			check(await tap_said("Hold to turn", 1.5) and FairWheel.speed(wheel, Clock.now) > 0.0, "%s: by hand without sparks" % with)
			_bright()
			await until(func() -> bool: return FairWheel.still(wheel) and FairWheel.at_deck(wheel) >= 0, 30.0)
			await wait(1.0)
			wheel.data["jar"] = {}
		await _at_gate()
		check(await tap_said("Get in") and await until(func() -> bool: return me().sitting, 2.0), "%s keys: into an acorn" % keys)
		await wait(0.5)
		check(await tap_said("Get off") and await until(func() -> bool: return not me().sitting, 30.0), "%s keys: and out" % keys)
	Settings.put("key_set", was)


func _turn() -> void:
	await _beach()
	check(FairWheel.still(wheel) and FairWheel.at_deck(wheel) == 0, "new, it stands still with an acorn at the platform")
	await _at_lever()
	check(_prompt().contains("LMB  Let it turn"), "the lever says what it does (%s)" % _prompt())
	await tap("reel")
	await wait(0.4)
	check(float(FairWheel.spin(wheel).v1) > 0.0, "a click and it turns")
	await wait(3.5)
	check(absf(FairWheel.speed(wheel, Clock.now) - FairWheel.FAST) < 0.001, "at its full pace")
	check(_prompt().contains("Stop"), "now it stops it (%s)" % _prompt())
	await tap("reel")
	var was := FairWheel.total(wheel, Clock.now)
	var worst := 0.0
	var ok := false
	for i in 1200:
		await get_tree().physics_frame
		var now := FairWheel.total(wheel, Clock.now)
		worst = maxf(worst, absf(now - was))
		was = now
		if FairWheel.still(wheel):
			ok = true
			break
	check(ok and FairWheel.at_deck(wheel) >= 0, "it stops with an acorn right at the platform (%d)" % FairWheel.at_deck(wheel))
	check(worst < FairWheel.FAST / 60.0 * 1.6, "without a jolt (%.5f)" % worst)
	await wait(1.0)
	check(FairWheel.still(wheel), "and stays there while somebody stands by the lever")
	# Without sparks.
	_dark()
	await wait(2.5)
	check(_prompt().contains("sparks") and _prompt().contains("by hand"), "without sparks it says why (%s)" % _prompt())
	press("reel")
	await wait(3.0)
	check(FairWheel.speed(wheel, Clock.now) > 0.0 and FairWheel.speed(wheel, Clock.now) <= FairWheel.BY_HAND + 0.001, "holding the lever turns it by hand, slowly (%.3f)" % FairWheel.speed(wheel, Clock.now))
	press("reel", false)
	check(await until(func() -> bool: return FairWheel.still(wheel) and FairWheel.at_deck(wheel) >= 0, 30.0), "let go, and it stops at the next acorn")
	_bright()
	# A clock that jumps, as in a night slept through.
	wheel.data["spin"] = {"a": 2.0, "at": Clock.now + 900.0, "v0": 0.1, "v1": 0.1, "t1": Clock.now + 900.0, "r": 2.0}
	await wait(1.2)
	check(FairWheel.still(wheel) and FairWheel.at_deck(wheel) == 0, "a time that hasn't come yet doesn't hold it up for good")
	# Lights.
	Clock.now = Clock.DAY * 9.8
	await wait(1.2)
	check(fair.wheel.lit(wheel), "its lights are on at night")
	_dark()
	await wait(2.5)
	check(not fair.wheel.lit(wheel), "and not without sparks")


func _people() -> void:
	await _beach(0.3, true)
	var w := fair.crowd.way(wheel)
	check(w.why.is_empty() and w.spots.size() >= 4, "swimmers find a way here and %d of them can queue (%s)" % [w.spots.size(), w.why])
	check(w.spots[0].distance_to(FairWheel.out(wheel, FairWheel.WAIT_AT)) < 0.8, "the first one by the ticket stand")
	var v := await _someone(func(o: Dictionary) -> bool:
		fair.wheel.mind(1).hand = Clock.now             # as if somebody just had the lever
		return o.phase == "queue" and NeighbourPose.finished(o.plan), 60.0)
	check(not v.is_empty(), "somebody comes out of the sea and queues")
	if v.is_empty():
		return
	fair.crowd._bar(1).wait = 1e9
	await until(func() -> bool:
		fair.wheel.mind(1).hand = Clock.now
		return fair.crowd.swimmers.values().all(func(o: Dictionary) -> bool: return o.phase == "queue"), 30.0)
	await wait(0.3)
	var head := fair.crowd.head_of(fair.crowd.ready(1)[0])
	me().teleport(head + (head - wheel.pos).slide(Vector3.UP).normalized() * 1.9 - Vector3.UP * 0.7)
	await wait(0.3)
	face(head - Vector3.UP * 0.2)
	await wait(0.1)
	check(_prompt().contains("a ride") and _prompt().contains("LMB  Let them in"), "looking at them does as well (%s)" % _prompt())
	await _at_gate()
	check(_prompt().contains("a ride") and _prompt().contains("LMB  Let them in") and _prompt().contains("E  Get in"), "at the gate you let them in (%s)" % _prompt())
	var had := Save.money
	var n := fair.crowd.ready(1).size()
	await tap("reel")
	await wait(0.3)
	check(v.phase == "boarding" and int(v.seat) / 2 == FairWheel.at_deck(wheel) and Save.money == had + FairData.TICKET * n, "they climb in and pay, $%d for %d" % [Save.money - had, n])
	await _at_lever()
	await tap("reel")
	await wait(0.2)
	check(FairWheel.still(wheel) and said.any(func(s: String) -> bool: return s.contains("climbing")), "the lever waits until they sit")
	check(await until(func() -> bool: return v.phase == "riding" and not fair.crowd.moving_at(1), 10.0), "they sit")
	for o: Dictionary in fair.crowd.aboard(1):
		o.rounds = 1
	await tap("reel")
	await wait(3.0)
	var body: NeighbourActor = fair.crowd.view.actors[v.id]
	check(body.position.distance_to(FairWheel.seat(wheel, v.seat)) < 0.02 and body.critter.sitting, "and are drawn in their acorn")
	check(not (fair.crowd.view._rings[v.id] as Node3D).visible and (fair.crowd.view as FairView)._posted.has(v.id), "their ring waits on the post")
	# Stop with them at the top.
	var g := int(v.seat) / 2
	await until(func() -> bool: return absf(angle_difference(g * FairWheel.STEP + FairWheel.total(wheel, Clock.now), PI - 0.35)) < 0.1, 60.0)
	await tap("reel")
	await until(func() -> bool: return FairWheel.still(wheel), 20.0)
	await wait(2.2)
	check(int(v.views) == 1 and FairWheel.seat(wheel, v.seat).y > wheel.pos.y + 7.0, "a stop at the top is a view (%.1f m up)" % (FairWheel.seat(wheel, v.seat).y - wheel.pos.y))
	await tap("reel")
	await until(func() -> bool: return FairWheel.total(wheel, Clock.now) - float(v.from) > TAU * 0.9, 60.0)
	had = Save.money
	await tap("reel")
	check(await until(func() -> bool: return v.phase == "going", 30.0) and FairWheel.at_deck(wheel) == g, "after a round the lever stops it for them, and they get out")
	await wait(0.3)
	var tips := Save.money - had
	check(tips >= FairData.TIPS[1] * n and tips <= FairData.TIPS[4] * n, "and give something for it ($%d from %d)" % [tips, n])
	await wait(1.5)
	check((fair.crowd.view._rings[v.id] as Node3D).visible, "with their ring back on")
	var id: int = v.id
	check(await until(func() -> bool: return not fair.crowd.swimmers.has(id), 60.0), "and swim home")


## Left to itself it lets people in, stops for them, and keeps the coins in the jar.
func _alone() -> void:
	await _beach(0.3, true)
	me().teleport(FairWheel.out(wheel, Vector3(8.0, 0.5, 16.0)))
	var spot := me().global_position
	me().teleport(Vector3(spot.x, maxf(world.terrain.height(spot.x, spot.z), 0.0) + 0.3, spot.z))
	check(await until(func() -> bool: return fair.crowd.aboard(1).any(func(o: Dictionary) -> bool: return o.phase == "riding"), 90.0), "with nobody there it lets people in by itself")
	check(FairWheel.jar(wheel) >= FairData.TICKET, "the tickets are in the jar ($%d)" % FairWheel.jar(wheel))
	check(await until(func() -> bool: return FairWheel.speed(wheel, Clock.now) > 0.1, 20.0), "and turns")
	var v: Dictionary = fair.crowd.aboard(1)[0]
	check(await until(func() -> bool: return v.phase == "going", 140.0), "and stops for them when they've had their round")
	fair.crowd._bar(1).wait = 1e9
	check(await until(func() -> bool: return fair.crowd.swimmers.is_empty() and FairWheel.still(wheel), 260.0), "with nobody left it stands still")
	var n := FairWheel.jar(wheel)
	check(n % FairData.TICKET == 0, "nobody tips a wheel ($%d)" % n)
	var had := Save.money
	me().teleport(FairWheel.out(wheel, Vector3(-2.45, 0.1, 3.3)))
	face(FairWheel.out(wheel, FairWheel.STAND + Vector3.UP * 0.9))
	await wait(0.25)
	check(_prompt().contains("$%d" % n), "the jar says what's in it (%s)" % _prompt())
	await tap("reel")
	await wait(0.3)
	check(Save.money == had + n and FairWheel.jar(wheel) == 0, "and it's yours with a click")
	check(_prompt().contains("$%d" % FairData.TICKET), "then it says what a ride costs (%s)" % _prompt())
	# Nobody earns from far away.
	fair.crowd._bar(1).wait = 0.5
	me().teleport(Vector3(-30.0, world.terrain.height(-30.0, 10.0) + 0.3, 10.0))
	await wait(20.0)
	check(fair.crowd.swimmers.is_empty() == (me().global_position.distance_to(wheel.pos) > FairData.NEAR), "nobody comes while you're far away (%.0f m)" % me().global_position.distance_to(wheel.pos))


func _ride() -> void:
	await _beach()
	await _at_gate()
	check(_prompt().contains("An acorn for two") and _prompt().contains("E  Get in"), "an acorn stands at the platform (%s)" % _prompt())
	await tap("interact")
	await wait(0.4)
	check(me().sitting and fair.wheel.ridden(me()) == wheel and me().global_position.distance_to(FairWheel.seat(wheel, world.together.snug.side_of(1))) < 0.03, "E and we sit in it")
	check(_prompt().contains("E  Get off"), "and could get off again (%s)" % _prompt())
	check(await until(func() -> bool: return FairWheel.speed(wheel, Clock.now) > 0.1, 12.0), "with nobody at the lever it sets off by itself")
	# What the eyes do: every frame the same small step, and never a hop.
	var last := me().camera.global_position
	var step := Vector3.ZERO
	var worst := 0.0
	var fast := 0.0
	var apart := 0.0
	for i in 900:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw if false else get_tree().physics_frame
		var now := me().camera.global_position
		var d := now - last
		if i > 2:
			worst = maxf(worst, (d - step).length())
			fast = maxf(fast, d.length())
		step = d
		last = now
		apart = maxf(apart, now.distance_to(FairWheel.seat(wheel, world.together.snug.side_of(1)) + Vector3.UP * Player.EYE))
		if i == 300:
			world.clock._set_now(Clock.now + 0.05)          # the host's word on the time, as it comes every five seconds
	check(worst < 0.006 and fast < 0.04, "our eyes glide, %.4f m in a frame at most and never a jolt (%.4f)" % [fast, worst])
	check(apart < 0.03, "and are always where the acorn is (%.3f)" % apart)
	var look := me().yaw
	me().yaw += 1.4
	me().pitch = 0.5
	await wait(0.3)
	check(absf(angle_difference(me().yaw, look + 1.4)) < 0.01, "we can look about")
	# Getting off in the middle of the air.
	await until(func() -> bool: return me().global_position.y > wheel.pos.y + 6.0, 60.0)
	check(_prompt().contains("at the bottom"), "high up it says so (%s)" % _prompt())
	await tap("interact")
	await wait(0.2)
	check(me().sitting and _prompt().contains("It stops for you"), "nobody falls out (%s)" % _prompt())
	var high := me().global_position.y
	press("forward")
	await wait(0.3)
	press("forward", false)
	check(me().sitting and absf(me().global_position.y - high) < 0.6, "not with other keys either")
	check(await until(func() -> bool: return not me().sitting, 60.0), "it stops at the bottom and we get off")
	await wait(0.6)
	check(me().is_on_floor() and absf(me().global_position.y - wheel.pos.y - FairWheel.DECK) < 0.15, "on the platform (%v)" % (me().global_position - wheel.pos))
	var ok := me().global_position
	press("forward")
	await wait(0.2)
	press("forward", false)
	me().yaw = wheel.yaw + PI
	press("forward")
	await wait(1.0)
	press("forward", false)
	check(me().global_position.distance_to(ok) > 1.5 and me().is_on_floor(), "and walk down the steps")
	# A passing wheel can be stopped from the platform.
	await _at_lever()
	await tap("reel")
	await wait(4.0)
	await _at_gate()
	check(_prompt().contains("E  Stop it here"), "while it turns, E calls the next acorn (%s)" % _prompt())
	await tap("interact")
	check(await until(func() -> bool: return FairWheel.at_deck(wheel) >= 0, 30.0), "and it stops")
	await wait(0.2)
	await tap("interact")
	await wait(0.3)
	check(me().sitting, "in again")


## The power goes, and somebody takes the wheel away, while we're at the top.
func _down() -> void:
	await _beach()
	await _at_gate()
	await tap("interact")
	await until(func() -> bool: return me().global_position.y > wheel.pos.y + 7.5, 60.0)
	_dark()
	await wait(8.0)
	check(me().sitting and FairWheel.speed(wheel, Clock.now) > 0.0 and FairWheel.speed(wheel, Clock.now) <= FairWheel.BY_HAND, "without sparks it goes on slowly (%.3f)" % FairWheel.speed(wheel, Clock.now))
	check(_prompt().contains("No sparks"), "and says so (%s)" % _prompt())
	check(await until(func() -> bool: return FairWheel.at_deck(wheel) >= 0, 160.0) and me().global_position.y < wheel.pos.y + 1.0, "down to the platform")
	await tap("interact")
	await wait(0.4)
	check(not me().sitting and me().is_on_floor(), "and we get off")
	_bright()
	await wait(3.0)
	await _at_gate()
	await tap("interact")
	check(await until(func() -> bool: return me().global_position.y > wheel.pos.y + 7.5, 60.0), "up again")
	check(world.whereabouts._now.has(1) and (world.whereabouts._now[1][0] as Vector3).y < wheel.pos.y + 1.0, "whoever leaves the game up here comes back on the platform")
	var foot := wheel.pos
	b._remove.rpc(1)
	await wait(0.8)
	check(not me().sitting and me().is_on_floor() and absf(me().global_position.y - world.terrain.height(me().global_position.x, me().global_position.z)) < 0.25 and me().global_position.distance_to(foot) < 9.0, "taken down under us, we stand on the ground (%v)" % (me().global_position - foot))
	check(not b.is_wet(me().global_position + Vector3.UP * 0.5), "with dry feet")
	# The same with people in it.
	await _beach()
	var v := _queue(0, "dot")
	await wait(0.3)
	check(fair.wheel.let_in(wheel, 1).is_empty() and await until(func() -> bool: return v.phase == "riding", 8.0), "Dot is in")
	await _at_lever()
	await tap("reel")
	await wait(12.0)
	b._remove.rpc(1)
	await wait(0.6)
	check(v.phase == "going" and (NeighbourPose.read(v.plan).at as Vector3).y < foot.y + 1.0, "they walk home too")
	var id: int = v.id
	check(await until(func() -> bool: return not fair.crowd.swimmers.has(id), 60.0), "and are gone")


## The same seed and the same keys, and everything else is the same.
func _games() -> void:
	for kind: String in FairData.CABINETS:
		var name_: String = Pieces.LIST[kind].name
		var took := Time.get_ticks_usec()
		var sums: Array = []
		for skill in 4:
			var sum := 0
			for seed_ in 6:
				var run := ArcadeRun.new(kind, seed_ * 991 + 7, [skill, 1])
				run.known(0, 0, 0, ArcadeGame.BRAIN)
				run.known(1, 0, 0, ArcadeGame.BRAIN)
				run.run_to(ArcadeGame.TOTAL, 99999)
				sum += run.game.score[0]
			sums.append(sum / 6.0)
		took = (Time.get_ticks_usec() - took) / 24
		if kind == FairData.CRABS:
			var alone := 0
			var both := [0, 0]
			for seed_ in 12:
				var g := CrabGame.new()
				g.begin(seed_ * 31 + 5, [3, 0])
				while g.tick < ArcadeGame.TOTAL:
					var was := g.score.duplicate()
					var out := [g.crabs[0][8], g.crabs[1][8]]
					g.step([-1, -1])
					for i in 2:
						if g.score[1 - i] > was[1 - i] and out[i] == 0:
							alone += 1
				both[0] += g.score[0]
				both[1] += g.score[1]
			print("NOTE  the best against the worst: %.1f to %.1f, and %.1f falls that nobody pushed" % [both[0] / 12.0, both[1] / 12.0, alone / 12.0])
		print("NOTE  %s: a whole game in %.0f ms, what the four kinds of people score: %s" % [name_, took / 1000.0, sums])
		check(sums[3] > sums[0] and sums[0] > 0.0, "%s: who's good at it gets more" % name_)
		# Keys that come late change nothing in the end.
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var keys: Array = []
		var t := 0
		while t < ArcadeGame.TOTAL - 30:
			t += rng.randi_range(4, 30)
			keys.append([t, rng.randi_range(0, 31)])
		var one := ArcadeRun.new(kind, 77, [1, 1])
		var two := ArcadeRun.new(kind, 77, [1, 1])
		for run: ArcadeRun in [one, two]:
			run.known(1, 0, 0, ArcadeGame.BRAIN)
		for i in keys.size():
			one.known(0, i, keys[i][0], keys[i][1])
		one.run_to(ArcadeGame.TOTAL, 99999)
		var n := 0
		for step in range(0, ArcadeGame.TOTAL + 1, 3):
			while n < keys.size() and keys[n][0] + 12 <= step:        # they arrive twelve steps late
				two.known(0, n, keys[n][0], keys[n][1])
				n += 1
			two.run_to(step)
		while n < keys.size():
			two.known(0, n, keys[n][0], keys[n][1])
			n += 1
		two.run_to(ArcadeGame.TOTAL, 99999)
		check(one.game.state() == two.game.state() and one.game.score == two.game.score, "%s: with keys that come late it ends the same (%s, %s)" % [name_, one.game.score, two.game.score])
		var img := Image.create_empty(ArcadeGame.W, ArcadeGame.H, false, Image.FORMAT_RGBA8)
		took = Time.get_ticks_usec()
		for i in 20:
			one.game.draw(img)
		took = (Time.get_ticks_usec() - took) / 20
		var cols := {}
		for x in range(0, ArcadeGame.W, 3):
			for y in range(0, ArcadeGame.H, 3):
				cols[img.get_pixel(x, y)] = true
		check(cols.size() > 7, "%s: there's a picture (%d colours, %d us)" % [name_, cols.size(), took])
	check(Pixels.plain("Zoë 42!") == "ZO 42" and Pixels.wide("ABC") == 11, "names are written with the letters it has")


func _cabinets(people := false) -> Array:
	fair.reset()
	world.scoop.reset()
	world.neighbours.reset()
	Save.pack.clear()
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	me().pick(1)
	Clock.now = Clock.DAY * 8.3
	var at := Vector3(9.0, 0, -19.5)
	at.y = world.terrain.height(at.x, at.z)
	var two := Vector3(12.0, world.terrain.height(12.0, -19.5), -19.5)
	b.load_state([[1, FairData.HOOK, Vector3i.ZERO, 0, at, PI, {}], [2, "granny_jar", Vector3i.ZERO, 0, at + Vector3(1.5, 0, 2.0), 0.0, {"sparks": 3000.0}], [3, FairData.CRABS, Vector3i.ZERO, 0, two, PI, {}]])
	b.kitchen.send_to(1)
	jar = b.pieces[2]
	for id in [1, 3]:
		fair.crowd._bar(id).wait = 0.5 if people else 1e9
	said.clear()
	me().teleport(at + Vector3(0, 0.1, -1.6))
	await wait(1.2)
	return [b.pieces[1], b.pieces[3]]


func _before(p: Base.Piece, far := 1.5) -> void:
	var spot := p.pos + Vector3(0, 0, far).rotated(Vector3.UP, p.yaw)
	me().teleport(Vector3(spot.x, maxf(world.terrain.height(spot.x, spot.z), p.pos.y) + 0.05, spot.z))
	face(p.pos + Vector3.UP * 1.0)
	await wait(0.25)


func _play() -> void:
	var p: Base.Piece = (await _cabinets())[0]
	await _before(p)
	check(_prompt().contains("Deep hook") and _prompt().contains("E  Play"), "the cabinet says what it is (%s)" % _prompt())
	await tap("interact")
	await wait(0.4)
	check(fair.arcade.at(1) == 1 and fair.arcade.sessions[1].state == "on", "E starts a game")
	await wait(0.8)
	var screen := p.node.global_transform * ArcadeLooks.screen_at(p.kind)
	check(me().camera.global_position.distance_to(screen.origin) < 0.9 and me().camera.global_basis.z.dot(screen.basis.z) > 0.98, "our eyes go close to the screen (%.2f m)" % me().camera.global_position.distance_to(screen.origin))
	check(_prompt().contains("Space  Hold to let the hook down"), "and the keys are on the screen (%s)" % _prompt())
	var run: ArcadeRun = fair.arcade._runs[1]
	await until(func() -> bool: return run.game.tick > ArcadeGame.INTRO + 5, 6.0)
	var stood := me().global_position
	var game: HookGame = run.game
	var boat := game.boat
	press("right")
	press("reel")
	var deepest := 0
	for i in 42:
		await get_tree().physics_frame
		deepest = maxi(deepest, game.deep)
	check(game.boat > boat + 100 and deepest > 24 * 16, "keys steer the boat and the button lowers the hook (%d, %d)" % [game.boat / 16, deepest / 16])
	press("right", false)
	press("reel", false)
	check(me().global_position.distance_to(stood) < 0.05 and me().angler.state == Angler.State.IDLE, "our feet stay, and the rod too")
	# A player with the eyes of the cabinet's own people.
	var brain := HookGame.new()
	while run.game.tick < ArcadeGame.TOTAL - 5:
		brain.restore(run.game.state())
		brain._dice = randi() & 0xffffff | 1
		brain.skill = [3, 3]
		var what := brain._think(0)
		press("left", what & ArcadeGame.LEFT != 0)
		press("right", what & ArcadeGame.RIGHT != 0)
		press("up", what & ArcadeGame.BUTTON != 0)
		await get_tree().physics_frame
	let_go()
	var seen: int = run.game.score[0]
	check(await until(func() -> bool: return fair.arcade.sessions.get(1, {}).get("state", "") == "over", 6.0), "after a minute it's over")
	var s: Dictionary = fair.arcade.sessions[1]
	check(s.score[0] >= seen and s.score[0] > 8, "and the score is the one we saw (%d, %d)" % [s.score[0], seen])
	check(FairData.best(p).size() == 1 and FairData.best(p)[0][0] == s.score[0] and FairData.best(p)[0][1] == Net.name_of(1), "our name is on the list")
	check(_prompt().contains("best one yet") and _prompt().contains("Space  Once more"), "it says so (%s)" % _prompt())
	await wait(1.0)
	await tap("reel")
	await wait(0.4)
	check(fair.arcade.sessions[1].state == "on" and fair.arcade.at(1) == 1, "once more")
	await tap("interact")
	await wait(0.4)
	check(fair.arcade.at(1) == 0 and not fair.arcade.sessions.has(1), "E stops it")
	var from := me().global_position
	press("back")
	await wait(0.7)
	press("back", false)
	check(me().global_position.distance_to(from) > 1.0, "and our feet are our own again")
	# Coins: nobody pays at their own cabinet, somebody from the sea does.
	check(FairData.coins(p) == 0, "we don't pay for our own")
	fair.crowd._bar(1).wait = 0.5
	var v := await _someone(func(o: Dictionary) -> bool: return o.phase == "playing", 90.0)
	check(not v.is_empty() and FairData.coins(p) == FairData.COIN, "somebody from the sea puts a coin in and plays ($%d)" % FairData.coins(p))
	if not v.is_empty():
		await wait(8.0)
		await _before(p, 2.0)
		check(_prompt().contains("plays") and not _prompt().contains("E  Play"), "you see who plays (%s)" % _prompt())
		run = fair.arcade._runs[1]
		var step: int = run.game.tick
		await wait(2.0)
		check(run.game.tick > step + 50 and run.game.thought.size() == 2, "and their game goes on")
		check(await until(func() -> bool: return v.phase == "going", 70.0), "then they go")
		check(FairData.best(p).any(func(row: Array) -> bool: return row[1] == ScoopPeople.name_of(v.who)) or fair.arcade.sessions[1].score[0] == 0, "with their name on the list")
	fair.crowd._bar(1).wait = 1e9
	await until(func() -> bool: return fair.arcade.sessions.is_empty(), 90.0)
	check(b.why_keep(1).contains("coin box"), "with coins in it, it stays (%s)" % b.why_keep(1))
	await _before(p)
	var had := Save.money
	var n := FairData.coins(p)
	check(_prompt().contains("$%d" % n), "the box says what's in it (%s)" % _prompt())
	await tap("reel")
	await wait(0.3)
	check(Save.money == had + n and FairData.coins(p) == 0, "and a click empties it")
	p.data.coins = FairData.BOX
	check(fair.arcade.full(p), "a full box takes no more")
	p.data.erase("coins")
	for o: Dictionary in fair.crowd.swimmers.values():
		fair.crowd._drop(o)
	fair.arcade._end(1)
	await wait(0.3)
	await tap("interact")
	await wait(1.0)
	check(fair.arcade.at(1) == 1, "a game begins")
	_dark()
	await wait(3.5)
	check(fair.arcade.at(1) == 0 and said.any(func(w: String) -> bool: return w.contains("ran out")), "without sparks a game ends and says why")
	check(_prompt().contains("sparks") and not _prompt().contains("E  Play"), "without sparks it says why (%s)" % _prompt())


func _crabs() -> void:
	var p: Base.Piece = (await _cabinets())[1]
	await _before(p)
	await tap("interact")
	await wait(0.4)
	var s: Dictionary = fair.arcade.sessions[3]
	check(s.state == "wait" and _prompt().contains("other crab"), "it waits for a second one (%s)" % _prompt())
	await tap("reel")
	await wait(0.4)
	s = fair.arcade.sessions[3]
	check(s.state == "on" and s.who[1].has("box") and s.who[0].get("peer", 0) == 1, "or you play the cabinet")
	var run: ArcadeRun = fair.arcade._runs[3]
	await until(func() -> bool: return run.game.tick > ArcadeGame.INTRO + 4, 6.0)
	var brain := CrabGame.new()
	while run.game.tick < ArcadeGame.TOTAL - 5:
		brain.restore(run.game.state())
		brain._dice = randi() & 0xffffff | 1
		brain.skill = [3, 3]
		var what := brain._think(0)
		press("left", what & ArcadeGame.LEFT != 0)
		press("right", what & ArcadeGame.RIGHT != 0)
		press("forward", what & ArcadeGame.UP != 0)
		press("up", what & ArcadeGame.BUTTON != 0)
		await get_tree().physics_frame
	let_go()
	check(await until(func() -> bool: return fair.arcade.sessions.get(3, {}).get("state", "") == "over", 6.0), "a minute later it's over")
	s = fair.arcade.sessions[3]
	check(int(s.score[0]) + int(s.score[1]) >= 3 and _prompt().contains("%d to %d" % [s.score[0], s.score[1]]), "and somebody fell in now and then (%s)" % _prompt())
	# Somebody from the sea against us.
	await tap("interact")
	await wait(0.5)
	fair.crowd._bar(3).wait = 0.5
	fair.crowd._bar(3).group = 0
	check(await until(func() -> bool: return not fair.crowd.ready(3).is_empty() or fair.arcade.sessions.has(3), 60.0), "somebody comes to play")
	fair.crowd._bar(3).wait = 1e9
	if fair.arcade.sessions.has(3):
		check(fair.arcade.sessions[3].who[0].has("visit") and not fair.arcade.sessions[3].who[1].is_empty(), "and plays a friend or the cabinet")
		await until(func() -> bool: return not fair.arcade.sessions.has(3), 90.0)
	p.data.erase("coins")
	for o: Dictionary in fair.crowd.swimmers.values():
		fair.crowd._drop(o)
	await wait(0.5)
	# A player waits there first, then a visitor comes up.
	await _before(p)
	await tap("interact")
	await wait(0.3)
	var v := _queue_at(p, "hob")
	check(await until(func() -> bool: return fair.arcade.sessions[3].state == "on" and fair.arcade.sessions[3].who[1].has("visit"), 6.0) and v.phase == "playing", "whoever waits in the queue takes the other crab")
	check(FairData.coins(p) == FairData.COIN, "and pays")
	run = fair.arcade._runs[3]
	run.game.tick = ArcadeGame.TOTAL - 30                         # a short one
	fair.arcade.sessions[3].start = Clock.now - (ArcadeGame.TOTAL - 30) / 30.0
	check(await until(func() -> bool: return fair.arcade.sessions.get(3, {}).get("state", "") == "over", 8.0) and FairData.coins(p) == FairData.COIN + FairData.GOOD, "with a bit more for a game against you ($%d)" % FairData.coins(p))
	check(fair.arcade.keen(p), "and others want to play too")
	# Going away in the middle.
	await wait(1.0)
	await tap("reel")
	await wait(0.3)
	check(fair.arcade.sessions[3].state == "wait", "once more, and it waits again")
	me().teleport(p.pos + Vector3(8, 1, 0))
	await wait(1.0)
	check(fair.arcade.at(1) == 0 and me().global_position.distance_to(p.pos) > 5.0, "whoever is taken away doesn't play any more")


func _queue_at(p: Base.Piece, who: String) -> Dictionary:
	wheel = p
	var v := _queue(0, who)
	v.want = "play"
	return v


## A guest of the restaurant who has paid goes past a cabinet.
func _diners() -> void:
	var f := preload("res://tests/lively_fixture.gd").new()
	fair.reset()
	world.cafe.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * 7.3
	var at := f.lively([], false)
	f.prop(FairData.HOOK, Vector3(14.9, 1.3, -50.9), 0.0)
	b.load_state(f.rows)
	b.kitchen.send_to(1)
	me().teleport(Vector3(9.0, 1.35, -46.0))
	await wait(1.3)
	var p: Base.Piece = fair.pieces(FairData.HOOK)[0]
	check(fair.arcade.on(p) and not fair.crowd.way(p).why.is_empty(), "a cabinet in the restaurant has sparks, and no swimmers come in (%s)" % fair.crowd.way(p).why)
	var cafe := world.cafe
	var rec: Dictionary = cafe.places[at.sign]
	rec.hearts = 300.0
	rec.served = 5
	rec.owner = Cafe.my_key()
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}]
	rec.open = true
	rec.wait = 0.5
	cafe.tell(at.sign)
	var v := [{}]
	var seen := {}
	await until(func() -> bool:
		rec.wait = minf(rec.wait, 1.0)
		for o: Dictionary in cafe.visits.values():
			if o.phase == "waiting" and CafeMenu.exists(o.dish):
				cafe.guests.serve(o, CafeMenu.sample(o.dish, 3), Cafe.my_key(), "", "")
			if o.phase == "arcade":
				v[0] = o
				return true
		return false, 400.0)
	check(not v[0].is_empty(), "somebody who has eaten stops at the cabinet")
	if v[0].is_empty():
		return
	rec.open = false
	check(await until(func() -> bool: return fair.arcade.sessions.has(p.id), 40.0), "puts a coin in")
	check(FairData.coins(p) == FairData.COIN and str(fair.arcade.sessions[p.id].who[0].visit) == "v%d" % v[0].id, "$%d" % FairData.coins(p))
	check(await until(func() -> bool: return v[0].phase in ["going", "out"], 90.0), "and goes home after the game")
	var id: int = v[0].id
	check(await until(func() -> bool: return not cafe.visits.has(id), 90.0), "all the way")


## What an old or a strange save says.
func _saved() -> void:
	await _beach()
	wheel.data = {"spin": {"a": NAN, "at": "x", "v0": 9.0, "v1": -3.0, "t1": INF, "r": 0.0}, "jar": "many", "on": true, "low": true}
	await wait(1.0)
	check(FairWheel.still(wheel) and FairWheel.at_deck(wheel) >= 0 or FairWheel.speed(wheel, Clock.now) <= FairWheel.FAST + 0.001, "a strange wheel stands or turns as any other")
	check(FairWheel.jar(wheel) == 0, "with nothing in its jar")
	wheel.data["spin"] = [1, 2, 3]
	await wait(0.6)
	check(is_finite(FairWheel.total(wheel, Clock.now)), "whatever it was")
	var pair := await _cabinets()
	var p: Base.Piece = pair[0]
	p.data = {"top": [["x", 1], [99999999, "a".repeat(400)], 7, [3.0, "Dot"]], "coins": -5}
	check(FairData.best(p).size() == 2 and FairData.best(p)[0][0] == 9999 and FairData.best(p)[0][1].length() == FairData.NAME_MOST and FairData.coins(p) == 0, "a strange list is cut to what it can be (%s)" % [FairData.best(p)[1]])
	p.data = {"top": [[42, "Hazel"]], "coins": 16}
	await _before(p)
	check(_prompt().contains("Hazel, 42"), "the best one is in the line (%s)" % _prompt())
	var state := b.save_state()
	b.load_state(state)
	await wait(0.4)
	p = b.pieces[1]
	check(FairData.best(p) == [[42, "Hazel"]] and FairData.coins(p) == 16, "the list and the coins are there after loading")


# ------------------------------------------------------------------ what it brings in

## A whole day, from morning until nobody comes any more.
func _econ() -> void:
	var how := OS.get_environment("ECON")
	seed(OS.get_environment("SEED").to_int() + 11)
	if how in ["arcade", "mine"]:
		await _econ_arcade(how == "mine")
		return
	await _beach(0.03, true, 99999.0)
	fair.crowd._rng.seed = OS.get_environment("SEED").to_int() + 5
	Save.money = 0
	var people := {}
	var liked := [0, 0, 0, 0, 0]
	var from := Clock.now
	if how != "hand":
		me().teleport(FairWheel.out(wheel, Vector3(6.5, 0.5, 9.0)))
	await _at_lever()
	while Clock.part() < FairData.LAST + 0.02 and Clock.now - from < Clock.DAY * 0.9:
		for id: int in fair.crowd.swimmers:
			people[id] = true
		jar.data.sparks = 9000.0
		if how == "hand":
			# Somebody at the lever who needs a second for each thing.
			if FairWheel.still(wheel):
				if not fair.crowd.moving_at(1):
					if fair.wheel.let_in(wheel, 1).is_empty():
						fair.wheel._touched(1, wheel, fair.wheel.mind(1))
						await wait(1.0)
					elif not fair.crowd.aboard(1).is_empty():
						await wait(1.0)
						fair.wheel.ask(1, wheel, "lever")
			elif float(FairWheel.spin(wheel).v1) > 0.0 and not fair.wheel.mind(1).stop:
				var due := fair.crowd.aboard(1).any(func(v: Dictionary) -> bool: return v.phase == "riding" and FairWheel.total(wheel, Clock.now) - float(v.from) > TAU * float(v.rounds) - 0.9)
				if due or not fair.crowd.ready(1).is_empty() and fair.crowd.aboard(1).size() < 12:
					fair.wheel.ask(1, wheel, "lever")
		await wait(0.5)
	var minutes := (Clock.now - from) / 60.0
	print("NOTE  wheel, %s: $%d in the purse, $%d in the jar, %d people, %.1f minutes, $%.0f a minute" % [how, Save.money, FairWheel.jar(wheel), people.size(), minutes, (Save.money + FairWheel.jar(wheel)) / minutes])


func _econ_arcade(mine: bool) -> void:
	var pair := await _cabinets(true)
	Clock.now = Clock.DAY * 8.03
	Save.money = 0
	var from := Clock.now
	var people := {}
	while Clock.part() < FairData.LAST + 0.02 and Clock.now - from < Clock.DAY * 0.9:
		jar.data.sparks = 9000.0
		for id: int in fair.crowd.swimmers:
			people[id] = true
		for p: Base.Piece in pair:
			if FairData.coins(p) > 60:
				fair.arcade.ask(1, p, "coins")
		if mine and not fair.arcade.plays(1) and not fair.arcade.sessions.has(3):
			await _before(pair[1])
			fair.arcade.ask(1, pair[1], "play")
		await wait(0.5)
	var minutes := (Clock.now - from) / 60.0
	var left := FairData.coins(pair[0]) + FairData.coins(pair[1])
	print("NOTE  arcade, %s: $%d, %d people, %.1f minutes, $%.0f a minute" % ["you play too" if mine else "left to itself", Save.money + left, people.size(), minutes, (Save.money + left) / minutes])


# ------------------------------------------------------------------ two of them

func _host() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	check(Net.host({"port": coop_port(24590), "keep_packs": "server"}).is_empty(), "host opened")
	Controls.set_menu_open(false)
	await wait(0.4)
	var at := Vector3(SPOT.x - 9.0, 0, SPOT.z - 1.5)
	at.y = world.terrain.height(at.x, at.z)
	var two := Vector3(at.x - 2.6, world.terrain.height(at.x - 2.6, at.z), at.z)
	await _beach(0.3, false, 9000.0, [[3, FairData.HOOK, Vector3i.ZERO, 0, at, PI, {}], [4, FairData.CRABS, Vector3i.ZERO, 0, two, PI, {}], [5, "granny_jar", Vector3i.ZERO, 0, at + Vector3(-1.2, 0, 2.2), 0.0, {"sparks": 9000.0}]])
	fair.crowd._bar(3).wait = 1e9
	fair.crowd._bar(4).wait = 1e9
	wheel.data["on"] = true
	fair.wheel._turn(wheel, FairWheel.FAST)
	var v := _queue(0, "dot")
	v.seat = 9
	fair.crowd._rides(v, wheel)
	v.rounds = 99
	_write("ready")
	check(await until(func() -> bool: return multiplayer.get_peers().size() == 1, 60.0), "a friend comes")
	show_home()
	await _read("saw", 60.0)
	var guest: int = multiplayer.get_peers()[0]
	for i in 5:
		fair.wheel.mind(1).hand = Clock.now
		_write("where%d" % i, "%f %f" % [Clock.now, FairWheel.total(wheel, Clock.now)])
		await wait(0.5)
	# Both in one acorn.
	await _at_gate()
	await tap("interact")
	check(await until(func() -> bool: return FairWheel.at_deck(wheel) >= 0 and fair.crowd.in_acorn(1, FairWheel.at_deck(wheel)).is_empty(), 60.0), "the wheel stops for us")
	await wait(0.3)
	await tap("interact")
	await wait(0.4)
	check(me().sitting, "the host gets in")
	_write("in")
	var snug := world.together.snug
	check(await until(func() -> bool: return snug.neighbour(1) == guest, 30.0), "and the friend beside them")
	var friend: Player = world.players[guest]
	check(await until(func() -> bool: return friend.sitting and FairWheel.speed(wheel, Clock.now) > 0.05, 20.0), "off we go")
	var worst := 0.0
	for i in 200:
		await get_tree().process_frame
		worst = maxf(worst, friend.global_position.distance_to(FairWheel.seat(wheel, snug.side_of(guest))))
	check(worst < 0.02, "the friend is drawn right in the acorn, all the way (%.4f)" % worst)
	check(await until(func() -> bool: return world.together.sweet.asked_us(guest) == Sweet.LEAN, 30.0), "they ask to lean on us")
	await tap("interact")
	check(await until(func() -> bool: return world.together.sweet.tie_of(1) != null, 5.0), "and we do, paw in paw")
	_write("leaning")
	await until(func() -> bool: return me().global_position.y > wheel.pos.y + 7.5, 60.0)
	_write("top")
	await _read("top_too", 20.0)
	var foot := wheel.pos
	b._remove.rpc(1)
	await wait(1.2)
	check(not me().sitting and me().is_on_floor() and me().global_position.y < foot.y + 1.0, "taken down with both at the top: the host stands on the ground (%v)" % (me().global_position - foot))
	var fell := (await _read("fell", 20.0)).split(" ")
	check(fell[0] == "ok", "and so does the friend (%s)" % fell)
	check(world.together.snug.rows.is_empty(), "nobody sits there any more")
	# The friend plays, we look over their shoulder.
	_write("arcade")
	check(await until(func() -> bool: return fair.arcade.sessions.has(3) and fair.arcade.sessions[3].state == "on", 40.0), "the friend plays the hook game")
	me().teleport(b.pieces[3].node.to_global(Vector3(1.5, 0.1, 1.3)))
	face(b.pieces[3].node.to_global(Vector3(0.3, 1.0, 0.1)))
	await wait(0.3)
	check(_prompt().contains("plays"), "we see who it is (%s)" % _prompt())
	check(await until(func() -> bool: return fair.arcade.sessions.get(3, {}).get("state", "") == "over", 80.0), "a minute later it's over")
	var s: Dictionary = fair.arcade.sessions.get(3, {"score": [0, 0]})
	_write("score", str(s.score[0]))
	check(s.score[0] > 0 and FairData.best(b.pieces[3]).any(func(row: Array) -> bool: return row[0] == s.score[0] and row[1] == Net.name_of(guest)), "their name is on the list with %d" % s.score[0])
	# Two at one cabinet.
	await _read("crabs", 40.0)
	await _before(b.pieces[4])
	await wait(0.3)
	check(_prompt().contains("E  Be the other crab"), "the friend waits for a second crab (%s)" % _prompt())
	await tap("interact")
	check(await until(func() -> bool: return fair.arcade.sessions[4].state == "on" and fair.arcade.sessions[4].who[1].get("peer", 0) == 1, 5.0), "two players at one cabinet")
	await _play_crabs(4, 1)
	check(await until(func() -> bool: return fair.arcade.sessions.get(4, {}).get("state", "") == "over", 12.0), "over")
	s = fair.arcade.sessions.get(4, {"score": [0, 0]})
	_write("crab_score", "%d %d" % [s.score[0], s.score[1]])
	print("NOTE  the host saw %s" % [s.score])
	await tap("interact")
	await _read("bad", 60.0)
	check(FairData.coins(b.pieces[3]) == 0 and FairData.best(b.pieces[3]).size() <= 2 and not fair.arcade.sessions.has(3), "nothing came of what a cheater sends (%s)" % [FairData.best(b.pieces[3])])
	_write("end")
	await until(func() -> bool: return multiplayer.get_peers().is_empty(), 30.0)


## Plays for as long as the game goes on, the way the cabinet itself would.
func _play_crabs(id: int, slot: int) -> void:
	var n: int = fair.arcade.sessions[id].n
	var brain := ArcadeGame.of(b.pieces[id].kind)
	while fair.arcade.sessions.has(id) and fair.arcade.sessions[id].state == "on" and fair.arcade.sessions[id].n == n:
		var run: ArcadeRun = fair.arcade._runs[id]
		if run.game.tick >= ArcadeGame.TOTAL - 4:
			break
		if run.game.tick > ArcadeGame.INTRO:
			brain.restore(run.game.state())
			brain._dice = randi() & 0xffffff | 1
			brain.skill = [2, 2]
			var what := brain._think(slot)
			press("left", what & ArcadeGame.LEFT != 0)
			press("right", what & ArcadeGame.RIGHT != 0)
			press("forward", what & ArcadeGame.UP != 0)
			press("up", what & ArcadeGame.BUTTON != 0)
		await get_tree().physics_frame
	let_go()


func _guest() -> void:
	await _read("ready", 60.0)
	Net.join("127.0.0.1:%d" % coop_port(24590))
	check(await until(func() -> bool: return Net.active and me() != null and b.pieces.has(5) and b.kitchen._next > 0, 60.0), "in their world")
	Controls.set_menu_open(false)
	await wait(1.5)
	wheel = b.pieces[1]
	check(FairWheel.speed(wheel, Clock.now) > 0.1, "late, and the wheel turns")
	check(fair.crowd.swimmers.values().any(func(o: Dictionary) -> bool: return o.phase == "riding" and int(o.seat) == 9), "with Dot in it")
	_write("saw")
	var off := 0.0
	for i in 5:
		var words := (await _read("where%d" % i, 20.0)).split(" ")
		off = maxf(off, absf(FairWheel.total(wheel, words[0].to_float()) - words[1].to_float()))
	check(off < 0.01, "it has turned as far on both screens (%.4f)" % off)
	await _read("in", 90.0)
	await _at_gate()
	check(_prompt().contains("sits in this one") and _prompt().contains("E  Get in"), "a friend sits there, with room beside them (%s)" % _prompt())
	await tap("interact")
	check(await until(func() -> bool: return me().sitting and world.together.snug.neighbour(me().id) == 1, 6.0), "in beside them")
	check(await until(func() -> bool: return FairWheel.speed(wheel, Clock.now) > 0.1, 30.0), "and it sets off")
	# What a guest's eyes do while the host's clock is set right now and then.
	var last := me().camera.global_position
	var worst := 0.0
	var t := Time.get_ticks_usec()
	var before := 0.0                               # a slow frame moves us in the one after it
	for i in 500:
		await get_tree().process_frame
		var now := me().camera.global_position
		var u := Time.get_ticks_usec()
		var took := (u - t) / 1000000.0
		var most := FairWheel.FAST * FairWheel.R * maxf(maxf(took, before), 0.011)
		before = took
		worst = maxf(worst, now.distance_to(last) - most)
		last = now
		t = u
	check(worst < 0.012, "a guest's eyes glide too (%.4f m more than the pace at most)" % worst)
	var host: Player = world.players[1]
	face(host.global_position + Vector3.UP * 0.9)
	await wait(0.3)
	check(_prompt().contains("E  Lean on") and _prompt().contains("Get off at the bottom"), "looking at them, E leans on them (%s)" % _prompt())
	await tap("interact")
	await _read("leaning", 30.0)
	check(await until(func() -> bool: return world.together.sweet.tie_of(me().id) != null, 5.0), "paw in paw")
	await _read("top", 90.0)
	check(me().global_position.y > wheel.pos.y + 7.0, "at the top together")
	var foot := wheel.pos
	_write("top_too")
	await until(func() -> bool: return not b.pieces.has(1), 10.0)
	await wait(1.0)
	var ok := not me().sitting and me().is_on_floor() and me().global_position.y < foot.y + 1.0
	check(ok, "the wheel is gone and we stand on the ground (%v)" % (me().global_position - foot))
	_write("fell", "%s %v" % ["ok" if ok else "no", me().global_position - foot])
	await _read("arcade", 20.0)
	await _before(b.pieces[3])
	await tap("interact")
	check(await until(func() -> bool: return fair.arcade.at(me().id) == 3, 5.0), "a game at the cabinet")
	await _play_crabs(3, 0)
	var mine: int = fair.arcade._runs[3].game.score[0] if fair.arcade._runs.has(3) else -1
	var words := await _read("score", 20.0)
	check(words.to_int() >= mine and words.to_int() - mine < 12 and mine > 0, "the host counts what we saw (%d, %s)" % [mine, words])
	await tap("interact")
	await wait(0.5)
	await _before(b.pieces[4])
	await tap("interact")
	check(await until(func() -> bool: return fair.arcade.sessions.has(4) and fair.arcade.sessions[4].state == "wait", 5.0), "waiting for a second crab")
	_write("crabs")
	check(await until(func() -> bool: return fair.arcade.sessions.get(4, {}).get("state", "") == "on" and fair.arcade.sessions[4].who[1].get("peer", 0) == 1, 20.0), "the host is the other one")
	await _play_crabs(4, 0)
	await until(func() -> bool: return fair.arcade.sessions.get(4, {}).get("state", "") == "over", 10.0)
	var run: ArcadeRun = fair.arcade._runs.get(4)
	var score := (await _read("crab_score", 20.0)).split(" ")
	check(run != null and absi(run.game.score[0] - score[0].to_int()) <= 1 and absi(run.game.score[1] - score[1].to_int()) <= 1, "both saw the same game (%s, %s)" % [run.game.score if run != null else [], score])
	await tap("interact")
	await wait(1.0)
	# What a cheater sends.
	await _before(b.pieces[3])
	for row: Array in [[3, "coins"], [3, "start"], [3, "nonsense"], [-4, "play"], [3, "x".repeat(4000)], [5, "play"], [3, "lever"]]:
		fair._ask.rpc_id(1, row[0], row[1])
		await wait(0.15)
	for row: Array in [[3, 1, 0, 5, 3], [4, 99, 0, -500, 77], [3, 2, 999999, 5, -9]]:
		fair.arcade._key.rpc_id(1, row[0], row[1], row[2], row[3], row[4])
	world.together.snug._sit.rpc_id(1, 3, 15)
	await wait(0.6)
	_write("bad")
	await _read("end", 20.0)
