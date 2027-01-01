extends Bot
## Real casts and keys, then many more seeded fights through the same simulation.

const PORT := 24764
const PIER := Vector3(0, Scenery.DECK + 0.1, -59)
const NAMES := ["Relaxed", "Normal", "Tricky"]
const STOCK := [["sprat", 0.36, 4.0], ["grumpfish", 5.6, 18.0], ["echo", 60.0, 48.0]]

var _observed := 0.0


func _ready() -> void:
	seed(401)
	await start()
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	if role == "host":
		await _host()
	elif role == "friend":
		await _friend()
	else:
		Net.play_solo()
		await wait(0.25)
		world.lurker.mode = Lurker.Mode.LEAVE
		world.lurker._timer = 9999.0
		await _casts_first()
		await _real_keys()
		_trials()
		_baits()
		_make_lures()
		_purchases()
		await _pages()
	finish()


## With a rod in the paws a click casts, whatever lies out there: a moored boat, its dock, the lanterns
## at the end of the pier. They take Shift, and the line says so. The old keys have one for each anyway.
func _casts_first() -> void:
	var was: String = Settings.now.key_set
	var b := world.base
	Net.set_rule("free_building", true)
	me().teleport(Vector3(-0.6, 1.34, -51))
	await wait(0.2)
	var no := b.build(ShipDock.SLIP, Vector3i(-1, 0, -17), 0, Vector3.ZERO, 0.0)
	await wait(0.3)
	var slip := b.piece_in(Base.key(Vector3i(-1, 0, -17), 1))
	no += world.shipyard.buy(slip.id, "build", {}) if slip != null else "no dock"
	await wait(0.3)
	var boat := world.shipyard.moored(slip.id) if slip != null else null
	if boat == null:
		check(false, "a boat at the pier (%s)" % no)
		return
	boat.build_left = 0.1
	await until(func() -> bool: return boat.berth == Ship.Berth.HELD, 5.0)
	me().hold("rod")
	for keys: String in ["block", "classic"]:
		Settings.put("key_set", keys)
		for what: String in ["lanterns", "boat", "dock"]:
			me().angler.cancel()
			if what == "lanterns":
				Clock.now = Clock.DAY * 10.9
				world.festivals._tick = 0.0
				me().teleport(PIER)
				await wait(0.3)
				face(Festivals.BASKET_AT + Vector3.UP * 0.4)
			else:
				var at: Vector3 = boat.global_position if what == "boat" else slip.node.global_position
				me().teleport(Vector3(-0.9, 1.34, at.z))
				await wait(0.3)
				face(at + Vector3.UP * 0.35)
				if what == "dock":
					for i in 40:                       # somewhere on its frame
						face(slip.at() + Vector3(1.6 - 0.08 * i, -0.3, 1.2))
						await get_tree().physics_frame
						await get_tree().physics_frame
						if me().hands.prompt.contains("Boat dock"):
							break
			await wait(0.1)
			var line := Controls.say_now(me().hands.prompt + "    " + me().hands.keys)
			var offers := me().hands.prompt.contains({"lanterns": "paper lantern", "boat": "Board", "dock": "Boat dock"}[what])
			Input.action_press("use" if keys == "block" else "reel")
			await wait(0.15)
			var casts := me().angler.state == Angler.State.CHARGE
			Input.action_release("use" if keys == "block" else "reel")
			await wait(0.1)
			me().angler.cancel()
			check(offers and casts and main.hud.panels.kind.is_empty() and me().boat() == null, "%s keys, rod in the paws, looking at the %s: a click casts (%s)" % [keys, what, line.replace("\n", " / ")])
			check(line.contains("RMB  Cast" if keys == "block" else "LMB  Cast") and (keys == "classic" or line.contains("Shift+RMB")), "and the line names both keys")
	Settings.put("key_set", "block")
	await wait(0.1)
	Input.action_press("down")
	Input.action_press("use")
	await wait(0.15)
	Input.action_release("use")
	Input.action_release("down")
	check(main.hud.panels.kind == "dock", "with Shift it's the dock's window")
	main.hud.panels.close()
	Settings.put("key_set", was)
	world.shipyard.reset()
	b.load_state([])
	Net.set_rule("free_building", false)
	Clock.now = Clock.DAY * 0.3


func _real_keys() -> void:
	Save.line_level = 4
	Save.gear.box = 1
	Save.glow_bait = 20
	world.shoal.clear()
	me().teleport(PIER)
	await wait(0.35)
	var a := me().angler
	a.set_depth = 4.0
	await tap("line_down")
	var idle_depth := a.set_depth
	me().hold("rod")
	await wait(0.1)
	var afloat := await cast_to(0.9, 4.0)
	await tap("line_down")
	check(afloat and idle_depth == 4.0 and a.set_depth == 5.0, "the wheel sets depth with a float out and leaves it alone at idle")
	a.cancel()
	var caught_ids: Array[int] = []
	world.shoal.caught.connect(func(kind: int, _weight: float) -> void: caught_ids.append(kind))
	for mode in 3:
		for plan: Array in STOCK:
			var kind := FishDB.ids().find(plan[0])
			Settings.now.fishing = mode
			Settings.now.reel_tap = mode == 2 and kind == 2
			me().angler.drag = FishFight.START_DRAG
			var f := await _bite_for(kind, plan[1], plan[2])
			if f == null:
				check(false, "%s casts for %s" % [NAMES[mode], plan[0]])
				continue
			var depth := -me().hook.y
			var now := Engine.get_physics_frames()
			var before := caught_ids.size()
			await tap("reel")
			if mode == 0:
				press("reel")
				await until(func() -> bool: return me().angler.state != Angler.State.FIGHT, 155.0)
				press("reel", false)
			else:
				await play_fish(func() -> bool: return caught_ids.size() == before, true, 155.0, Settings.now.reel_tap)
			var seconds := (Engine.get_physics_frames() - now) / 60.0
			var landed := caught_ids.size() == before + 1 and caught_ids[-1] == kind
			check(landed, "%s lands %s with keys from %.0f m in %.1f s" % [NAMES[mode], plan[0], depth, seconds])
			if landed and mode == 0 and kind == 0:
				check(Save.bag.any(func(row: Dictionary) -> bool: return is_equal_approx(row.weight, plan[1]) and row.value > FishDB.value_of(kind, plan[1])), "a clean first scoop adds a little value")
			me().angler.cancel()
	Settings.now.reel_tap = false
	Settings.now.fishing = 1
	me().angler.want_glow = false
	await _miss_then_land()
	await _near_the_beach()


## A leap carries it against the beach, and a trick drops it behind the first rocks: it's in the water again.
func _near_the_beach() -> void:
	var f := await _bite_for(0, 0.25, 4.0)
	await tap("reel")
	var a := me().angler
	check(f != null and a.state == Angler.State.FIGHT, "a fish near the beach")
	a.fight.power = 5.0
	# The water's edge west of the pier, going in.
	var edge := Vector3.ZERO
	for i in 400:
		edge = Vector3(-8.0, 0, -40.0 + i * 0.1)
		if world.terrain.height(edge.x, edge.z) > -0.45:
			break
	var deep := func(at: Vector3) -> bool: return world.terrain.height(at.x, at.z) < Ocean.height(at.x, at.z) - 0.5
	me().hook = edge + Vector3(0, -0.3, -1.0)
	a.fight.move = FishFight.Move.JUMP
	a.fight.phase_left = 1.2
	a.fight.duration = 1.2
	var out := 0
	for i in 70:
		a.fight.direction = Vector3.BACK
		a.fight.drift = Vector3(0, a.fight.drift.y, 5.0)
		await get_tree().physics_frame
		if a.state != Angler.State.FIGHT:
			break
		out += int(me().hook.z > edge.z + 0.5)
	check(out == 0 and a.state == Angler.State.FIGHT, "it leaps at the beach and not up on it (%d frames on land)" % out)
	me().hook = edge + Vector3(0, 2.4, 4.0)
	check(not deep.call(me().hook), "a trick let go of it over the land")
	a.fight.move = FishFight.Move.REST
	var back := await until(func() -> bool: return a.state == Angler.State.FIGHT and deep.call(me().hook) and me().hook.y < 0.3, 4.0)
	check(back, "it comes down in the water again (%.2v, edge %.2v)" % [me().hook, edge])
	a.cancel()


func _miss_then_land() -> void:
	var f := await _bite_for(0, 0.25, 4.0)
	if f == null:
		check(false, "starts the second-pass test")
		return
	await tap("reel")
	world.shoal.request_land.rpc_id(1, f.id)
	check(world.shoal.fish.has(f.id), "host refuses a scoop before the landing pass")
	me().angler.fight.power = FishFight.LITTLE          # one that wants a click of its own at the net
	press("reel")
	var first := await until(func() -> bool: return me().angler.can_scoop(), 16.0)
	var second := await until(func() -> bool:
		var fight := me().angler.fight
		return fight != null and fight.passes >= 2 and me().angler.can_scoop(), 9.0)
	press("reel", false)
	var left := me().hook
	await tap("interact")
	check(first and second and not world.shoal.fish.has(f.id), "a missed scoop brings the fish back for another pass")
	# Out of the water in an arc, and into the paws.
	var from := FishFlight.start(me().id)
	var held: Array = world.together.gestures.fish.get(me().id, [])
	check(from.is_finite() and from.distance_to(left) < 1.2 and held.size() == 5 and held[4] == from and float(held[2]) - Clock.now > float(Gestures.TIMES[Gestures.CHEER]),
		"it flies out from where it was scooped before it's held up (%v)" % from)
	var to := me().global_position + Vector3.UP * 1.6
	var top := -9.0
	for i in 21:
		top = maxf(top, FishFlight.way(from, to, i / 20.0).y)
	check(FishFlight.way(from, to, 0.0).is_equal_approx(from) and FishFlight.way(from, to, 1.0).is_equal_approx(to) and top > to.y + 0.2, "over the head and down into the paws (%.1f m high)" % top)
	var turned := Basis(Vector3.UP, 1.2)
	check(FishFlight.turn(from, to, 1.0, turned).is_equal_approx(turned), "and it lands the way it will be held")
	Clock.now += FishFlight.FRESH + 1.0
	check(not FishFlight.start(me().id).is_finite(), "the next fish doesn't start from there")
	f = await _bite_for(0, 0.25, 4.0)
	await tap("reel")
	press("reel")
	check(f != null and await until(func() -> bool: return not world.shoal.fish.has(f.id), 20.0) and me().angler.state != Angler.State.FIGHT, "a little one goes into the net while you just keep reeling")
	press("reel", false)


func _bite_for(kind: int, weight: float, depth: float) -> Shoal.Fish:
	me().yaw = 0.0
	me().pitch = -0.06
	me().angler.want_glow = FishDB.get_species(kind).glow
	if not await cast_to(0.94, depth):
		return null
	if not await until(func() -> bool:
		return -me().hook.y > minf(depth - 0.2, me().bobber.y - world.ground_at(me().bobber) - 0.8), 12.0):
		me().angler.cancel()
		return null
	var h := world.shoal
	# Stage the bite at the actual hook to make the fights repeatable.
	var f := Shoal.Fish.new()
	f.id = h._next_id
	h._next_id += 1
	f.species = kind
	f.weight = weight
	f.pos = me().hook
	f.mode = Shoal.Mode.BITE
	f.timer = Shoal.BITE_GRACE
	f.peer = me().id
	h.fish[f.id] = f
	h._spawn.rpc(f.id, kind, weight, f.pos)
	h._bite.rpc_id(me().id, f.id, kind, weight)
	return f


func _trials() -> void:
	var careful_total := 0
	var careless_total := 0
	for how in 3:
		var careful := 0
		var careless := 0
		var seconds := 0.0
		for n in 30:
			var plan: Array = STOCK[n % STOCK.size()]
			var kind := FishDB.ids().find(plan[0])
			var range_of_weight: Vector2 = FishDB.get_species(kind).weight
			var weight := lerpf(range_of_weight.x, range_of_weight.y, (n * 17 % 31) / 30.0)
			careful += int(_trial(kind, weight, 91 + n, how, true, plan[2]))
			seconds += _observed
			careless += int(_trial(kind, weight, 91 + n, how, false, plan[2]))
		careful_total += careful
		careless_total += careless
		print("%s over 30 per style: careful %d landed, %d lost, careless %d landed, %d lost (careful %.0f s on average)" %
			[NAMES[how], careful, 30 - careful, careless, 30 - careless, seconds / 30.0])
	check(careful_total >= 88 and careless_total < careful_total and careless_total >= 54, "careful play almost always lands fish, careless play loses some")


func _trial(kind: int, weight: float, id: int, how: int, careful: bool, depth: float) -> bool:
	var fight := FishFight.new()
	fight.begin(kind, weight, id, Rods.LIST[Rods.FIRST], how)
	var at := Vector3(2.0, -depth, -20.0)
	var goal := Vector3(0, -0.28, 0)
	var dt := 1.0 / 20.0
	var saved_clock := Clock.now
	var hands := TrickPlayer.new()
	hands.good = careful
	hands.luck = id
	var lifted := false
	while fight.elapsed < 165.0 and not fight.snapped:
		Clock.now += dt
		var jump := fight.move == FishFight.Move.JUMP and at.y > -1.2
		var lift := careful and (fight.move == FishFight.Move.SULK or fight.move == FishFight.Move.DIVE and fposmod(fight.elapsed, 2.1) < 0.99)
		if how != 0:
			fight.drag = (1 if jump or fight.tension > 0.76 else (3 if fight.power > 1.5 else 4)) if careful else (6 if id % 6 == 2 else (5 if id % 4 == 0 else 3))
		var aim := fight.direction if not careful else (fight.direction * Vector3(-1, 0, -1)).normalized()
		var bottom := -depth - 4.0
		var rock := 1.0 - smoothstep(0.6, 4.4, at.y - bottom)
		var reel := not careful or not (jump or lift)
		var does := hands.answer(fight, dt)
		if not does.is_empty():
			reel = does.get("reel", reel) or how == 0
			lift = does.get("lift", lift)
			if does.has("drag") and how != 0:
				fight.drag = does.drag
			aim = Vector3(at.x - goal.x, 0, at.z - goal.z).normalized().rotated(Vector3.UP, -float(does.get("look", 0.0)))
		at = fight.step(dt, at, goal, aim, bottom, -0.25, rock, reel, lift, lift and (does.is_empty() or not lifted),
			false, 91.0, true)
		lifted = lift
		if fight.trick == null or not fight.trick.flies():
			at.y = clampf(at.y, bottom, 2.2 if fight.move == FishFight.Move.JUMP else -0.25)
		if fight.move == FishFight.Move.NET:
			break
	_observed = fight.elapsed
	Clock.now = saved_clock
	return fight.move == FishFight.Move.NET


func _baits() -> void:
	Rules.now.rain = 0.0             # rain makes fish bite sooner, with or without a lure
	var before := world.shoal.fish
	var clock := Clock.now
	var p := me()
	var recipes := true
	var differences := true
	for id: String in Baits.LIST:
		var spec: Array = Baits.LIST[id]
		recipes = recipes and Items.recipes_at(spec[2]).any(func(r: Dictionary) -> bool: return r.gives == id)
		var kind := FishDB.ids().find(spec[5][0])
		var band: Vector2 = spec[6]
		var habitat: Vector2 = FishDB.get_species(kind).depth
		var depth := (maxf(band.x, habitat.x) + minf(band.y, habitat.y)) * 0.5
		# Bait trials use a fixed, open patch, with the cave fish tested via its eels.
		p.teleport(PIER)
		p.line = Player.Line.OUT
		p.hook = Vector3(0, -depth, -96)
		p.bobber = Vector3(0, 0, -96)
		p.glow_bait = true
		p.lure = false
		p.rod_id = Rods.FIRST
		Clock.now = Clock.DAY * (0.85 if spec[7] == "night" else 0.07)
		var bare := _attraction(p, kind, 0)
		var baited := _attraction(p, kind, Baits.code(id))
		var off := true
		if spec[7] != "any":
			Clock.now = Clock.DAY * 0.41
			off = is_equal_approx(_attraction(p, kind, Baits.code(id)), bare)
		differences = differences and baited < bare and off
		print("%s at %.0f m: %.1f s bare, %.1f s with lure%s" % [spec[0], depth, bare, baited, ", no bonus at noon" if spec[7] != "any" and off else ""])
	Rules.now.rain = 1.0
	check(recipes and differences, "all eight recipes draw their stated fish sooner, with both time gates")
	p.fishing_bait = 0
	p.glow_bait = false
	p.line = Player.Line.NONE
	world.shoal.fish = before
	world.shoal._waits.clear()
	world.shoal.rng.randomize()
	Clock.now = clock


func _attraction(p: Player, kind: int, bait: int) -> float:
	var h := world.shoal
	var total := 0.0
	p.fishing_bait = bait
	for run in 30:
		var fish := Shoal.Fish.new()
		fish.species = kind
		fish.pos = p.hook + Vector3.RIGHT * (10.0 + (run % 6) * 0.75)
		h.fish = {1: fish}
		h._waits[p.id] = 0.0
		h._hook_was[p.id] = p.hook.y
		h.rng.seed = 1181 + run
		for step in 49:
			h._lure(p)
			if fish.mode == Shoal.Mode.LURED or step == 48:
				total += step * 0.5
				break
	return total / 30.0


func _make_lures() -> void:
	var base := world.base
	var at := me().global_position + Vector3.RIGHT
	var made := 0
	var stations := {"lathe": 701, "printer": 702}
	for station: String in stations:
		base._add.rpc(stations[station], station, Pieces.cell_of(at), 0, at, 0.0, {}, false)
		base.unpowered.erase(stations[station])
	var queue_safe := true
	for id: String in Baits.LIST:
		var recipe := Items.RECIPES.find_custom(func(row: Dictionary) -> bool: return row.gives == id)
		if recipe < 0:
			continue
		var r: Dictionary = Items.RECIPES[recipe]
		Save.give(r.cost)
		if r.at == "workbench":
			if base.craft(recipe) == "" and Save.tools.has(id):
				made += 1
			continue
		var machine: Base.Piece = base.pieces[stations[r.at]]
		if base.queue_up(machine.id, recipe, 1) != "":
			continue
		queue_safe = queue_safe and machine.data.queue == [StationJobs.id_of(r)]
		base.power.step(1.0, Clock.now)
		base._advance(machine, r.seconds + 0.1)
		base.ask(machine.id, "collect", {"items": {id: 1}})
		made += int(Save.tools.has(id))
	check(made == Baits.LIST.size() and queue_safe, "%d lures crafted, and machine jobs keep their lure if recipe numbers change" % made)
	for station: int in stations.values():
		base._remove.rpc(station)


func _purchases() -> void:
	var home := Save.profile()
	var old_m := [15.0, 35.0, 65.0]
	var old_s := [40.0, 80.0, 140.0]
	var retained := true
	var legacy: FileAccess
	for line in 3:
		for tank in 3:
			legacy = FileAccess.open(Save.path + ".old", FileAccess.WRITE)
			legacy.store_string(JSON.stringify({"line_level": line, "tank_level": tank, "tools": ["rod", "copper_axe", "flippers", "big_pack"],
				"fish_ids": FishDB.ids(), "bag": [{"species": 0, "weight": 0.3, "value": 6}]}))
			legacy.close()
			var loaded: Node = Save.get_script().new()
			loaded.path = Save.path + ".old"
			loaded.load_file()
			retained = retained and loaded.line_length() >= old_m[line] and loaded.tank_seconds() >= old_s[tank] and loaded.slots() >= 26
			retained = retained and loaded.gear_value("axe") >= 2 and loaded.gear_value("fins") >= 120 and loaded.bag.size() == 1
			loaded.free()
	check(retained, "nine old line and tank combinations keep their depth, air, craft gear and fish")
	_paid_back()
	Save.gear.clear()
	Save.line_level = 0
	Save.tank_level = 0
	Save.tools = ["rod"]
	Save.money = 0
	var all := not Save.buy_gear("invented") and not Save.buy_gear("line")
	var paid := 0
	var expected := 0
	for id: String in GearSteps.LIST:
		var steps := GearSteps.steps(id)
		expected += steps.size() - 1
		for i in range(1, steps.size()):
			var step: Array = steps[i]
			var cost := GearSteps.parts(step)
			Save.money = int(step[1])
			Save.pack = {}
			if not cost.is_empty():
				all = not Save.buy_gear(id) and Save.money == int(step[1]) and all
			Save.give(cost)
			var bought := Save.buy_gear(id)
			all = bought and Save.gear_level(id) == i and Save.money == 0 and Save.pack.is_empty() and all
			paid += int(bought)
		Save.money = 100000
		all = not Save.buy_gear(id) and all
	Save.tools.erase("prism_fry")
	Save.pick_bait("prism_fry")
	all = Save.fishing_bait.is_empty() and all
	Save.give({"prism_fry": 1})
	Save.pick_bait("prism_fry")
	Save.store()
	var latest: Node = Save.get_script().new()
	latest.path = Save.path
	latest.load_file()
	check(all and paid == expected and latest.line_length() == 95.0 and latest.tank_seconds() == 315.0
		and latest.gear == Save.gear and latest.fishing_bait == "prism_fry", "%d gear steps charge once, require parts, stop at the end and reload" % paid)
	latest.free()
	Save._take_in(home)


## Saves from before gear got cheaper: the line still reaches as far as there are fish, and what
## was paid more comes back once.
func _paid_back() -> void:
	var was := [15, 35, 65, 74, 83, 92, 101, 110, 120]
	var paid := [0, 80, 400, 1080, 2180, 3930, 6630, 10630, 16530]
	var cost := [0, 80, 400, 1300, 3100]
	var fair := true
	for level in was.size():
		var old: Node = _old_save({"line_level": level, "money": 10})
		fair = fair and old.line_length() >= mini(was[level], 92) and old.money - 10 >= maxi(0, paid[level] - cost[old.line_level]) and old.money - 10 == old.gear_deal.back
		var kept: int = old.money
		old.store(false)
		old.load_file()
		fair = fair and old.money == kept and old.gear_deal.back == kept - 10
		old.free()
	check(fair, "each of the nine old lines reaches as far as before, or past the last fish, and pays back once")
	var tools: Node = _old_save({"gear": {"fins": 2, "pack": 1, "axe": 1, "pick": 2}, "money": 0})
	check(tools.money == 70 + 100 + 85 + 95 and tools.gear_level("fins") == 2 and tools.slots() == 22, "flippers, pack, axe and pickaxe from Gear pay back their difference (%d)" % tools.money)
	tools.free()
	var made: Node = _old_save({"tools": ["rod", "copper_axe", "flippers", "big_pack"], "money": 5})
	check(made.money == 5 and made.slots() == 26 and made.gear_level("fins") == 1, "tools somebody made stay as good as they were")
	GearSteps.settle_ideas(made, ["windows", "flippers", "copper_tools"])
	check(made.money == 55, "a world with the old ideas pays for the pickaxe that was never made (%d)" % made.money)
	GearSteps.settle_ideas(made, ["windows", "flippers", "copper_tools"])
	check(made.money == 55, "and only once")
	made.free()


func _old_save(data: Dictionary) -> Node:
	var file := FileAccess.open(Save.path + ".old", FileAccess.WRITE)
	file.store_string(JSON.stringify({"tools": ["rod"], "fish_ids": FishDB.ids()}.merged(data, true)))
	file.close()
	var loaded: Node = Save.get_script().new()
	loaded.path = Save.path + ".old"
	loaded.load_file()
	return loaded


func _pages() -> void:
	var page: Panels = main.hud.panels
	me().teleport(world.scenery.shop_spot + Vector3.UP * 0.15)
	await wait(0.25)
	await _first_visit(page)
	page.open_idea()
	page._ideas_tab = "Gear"
	var fits := true
	for group: String in GearSteps.GROUPS:
		page.gear_group = group
		page._show()
		await wait(0.05)
		fits = _fits(page) and fits
	page.close()
	page.open("rod")
	page._rod_tab = "Bait"
	page._show()
	await wait(0.05)
	check(fits and _fits(page), "all three gear groups and the bait page fit 900 by 600")
	page.close()


## Somebody new sees one page with a few things. All that can be paid is always there, what was
## bought stays, and a better axe waits for an axe.
func _first_visit(page: Panels) -> void:
	var kept := [Save.money, Save.tally.duplicate(), Save.gear.duplicate(), Save.line_level, Save.tank_level, Save.tools.duplicate(), Settings.now.show_all]
	Settings.now.show_all = false
	Save.gear = {}
	Save.line_level = 0
	Save.tank_level = 0
	Save.tools = ["rod"]
	Save.tally = {}
	Save.money = 43
	page.open_idea()
	page._ideas_tab = "Gear"
	page._show()
	await wait(0.05)
	var words := page.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	check(page._gear_order["new things"] == ["pack", "fins", "line", "sinker", "tank", "boots"] and not words.has("Tackle") and _fits(page), "with $43 there are six things on one page: %s" % page._gear_order)
	var before := page._gear_order.duplicate(true)
	Save.buy_gear("pack")
	page._show()
	await wait(0.05)
	check(page._gear_order == before and Save.gear_level("pack") == 1, "buying one moves nothing")
	await _take_back(page)
	Save.money = 149
	var pays := GearPage.useful().filter(func(id: String) -> bool: return GearPage.price(id) <= 149)
	check(pays.all(func(id: String) -> bool: return id in GearPage.first()) and "pack" in GearPage.first(), "all that can be paid is there, and what was bought")
	page.open_idea()
	page._ideas_tab = "Gear"
	page._show()
	await wait(0.05)
	check(_fits(page), "and it fits (%d)" % page._gear_order["new things"].size())
	Save.money = 5000
	check(not GearPage._is_new() and not GearPage.useful().has("axe") and GearPage.useful().has("suit"), "with more money everything has its page, but the axe")
	Save.tools = ["rod", "axe"]
	check(GearPage.useful().has("axe") and not GearPage.useful().has("can"), "and that comes with the first axe")
	Save.tools = ["rod"]
	Save.gear = {"can": 1}
	check(GearPage.useful().has("can"), "a can that was made better stays")
	page.close()
	Save.money = kept[0]
	Save.tally = kept[1]
	Save.gear = kept[2]
	Save.line_level = kept[3]
	Save.tank_level = kept[4]
	Save.tools = kept[5]
	Settings.now.show_all = kept[6]


## The row beside the one you meant, or one click too many: as long as the shop is open it goes back.
func _take_back(page: Panels) -> void:
	var press := func(words: String) -> bool:
		for one: Button in page.find_children("*", "Button", true, false):
			if one.text == words and not one.disabled:
				one.pressed.emit()
				return true
		return false
	var tally := Save.tally.duplicate()
	Save.money = 400
	page._show()
	await wait(0.05)
	var had := [Save.money, Save.gear.duplicate(), Save.line_level, Save.tools.duplicate(), Save.pack.duplicate()]
	check(not press.call("Take it back"), "nothing to take back before you buy")
	var first := "$%d" % GearPage.price("line")
	var tall := func() -> Array: return page.find_children("*", "GridContainer", true, false)[0].get_children().map(func(c: Control) -> Rect2: return c.get_rect())
	var cards: Array = tall.call()
	check(press.call(first), "the line for %s" % first)
	await wait(0.05)
	check(tall.call() == cards, "and no card moves under the mouse")
	var second := GearPage.price("line")
	check(Save.line_level == had[2] + 1 and press.call("$%d" % second), "and the next one by a second click")
	await wait(0.05)
	check(_fits(page), "the page still fits")
	check(Save.line_level == had[2] + 2 and press.call("Take it back"), "that goes back")
	await wait(0.05)
	check(Save.line_level == had[2] + 1 and press.call("Take it back"), "and the first one too")
	await wait(0.05)
	check([Save.money, Save.gear, Save.line_level, Save.tools, Save.pack] == had and not press.call("Take it back"), "for the same money, and then there's nothing left to give back ($%d)" % Save.money)
	press.call(first)
	await wait(0.05)
	page.close()
	page.open_idea()
	page._ideas_tab = "Gear"
	page._show()
	await wait(0.05)
	check(not press.call("Take it back"), "once the shop was closed it's yours")
	Save.line_level = had[2]
	Save.tally = tally


func _fits(page: Panels) -> bool:
	var frame: Control = page.get_child(0).get_child(0)
	if frame.size != Panels.SIZE:
		print("frame size: ", frame.size)
		return false
	for label: Label in frame.find_children("*", "Label", true, false):
		if not frame.get_global_rect().encloses(label.get_global_rect()) or label.get_visible_line_count() != label.get_line_count():
			print("clipped label: ", label.text, " ", label.size)
			return false
	return true


func _host() -> void:
	check(Net.host({"port": coop_port(PORT)}) == "", "host started for friend scoop")
	world.lurker._calm = 9999.0
	world.shoal.clear()
	me().teleport(PIER)
	await until(func() -> bool: return world.players.size() == 2, 20.0)
	if world.players.size() != 2:
		check(false, "friend joins")
		return
	var f := await _bite_for(0, 0.35, 4.0)
	if f == null:
		check(false, "starts a shared fight")
		return
	Settings.now.fishing = 1
	await tap("reel")
	press("reel")
	var landed := await until(func() -> bool: return Save.bag.size() >= 1, 45.0)       # its friends may have come along
	press("reel", false)
	check(landed and not world.shoal.fish.has(f.id), "friend scoops and only the angler keeps the fish")
	await wait(0.55)


func _friend() -> void:
	await wait(1.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "friend connects")
	if not await until(func() -> bool: return Net.active and world.players.size() == 2, 16.0):
		check(false, "friend enters the bay")
		return
	var host: Player = world.players[1]
	var heard: Array[String] = []
	world.shoal.someone_caught.connect(func(who: String, _kind: int, _weight: float) -> void: heard.append(who))
	me().teleport(PIER + Vector3(0.65, 0, 0.3))
	var ready_now := await until(func() -> bool:
		face(host.hook)
		return world.shoal.net_target(me()) >= 0, 30.0)
	check(ready_now, "friend sees the landing pass and can reach it")
	if ready_now:
		await tap("interact")
	check(await until(func() -> bool: return heard.size() == 1, 5.0) and Save.bag.is_empty(), "E scoops the host's fish without taking it")
