extends "res://tests/base.gd"
## Sparks for a home on the sea floor: tools/test.sh seapower [--solo]

const PORT := 24717
const HOME := Vector3i(17, -5, 24)            # pods beside the Teacup spring

var grid: Power
var role := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	await start()
	b = world.base
	grid = b.power
	if role == "host":
		await _host()
		finish()
		return
	if role == "guest":
		await _guest()
		finish()
		return
	Net.play_solo()
	open_test_ideas()
	await wait(0.3)
	world.lurker.set_physics_process(false)
	b.set_physics_process(false)
	Net.set_rule("rain", 0.0)
	_sun()
	await _springs()
	await _walls()
	await _pot()
	_short()
	_runs_itself()
	await _jars()
	_dial()
	await _placing()
	await _new_player()
	await _air()
	await _bubbles()
	await _words_fit()
	await _saves()
	_speed()
	finish()


func _row(id: int, kind: String, at: Vector3, data := {}, yaw := 0.0) -> Array:
	return [id, kind, Pieces.cell_of(at + Vector3.UP * 0.1), 0, at, yaw, data]


func _pod(id: int, c: Vector3i) -> Array:
	return [id, "pod", c, 0, Vector3.ZERO, 0.0, {}]


func _in(c: Vector3i, x := 0.0, z := 0.0) -> Vector3:
	return Pieces.center(c) + Vector3(x, 0, z)


func _bed(x: float, z: float) -> Vector3:
	return Vector3(x, world.terrain.height(x, z), z)


func _load(list: Array) -> void:
	b.load_state(list.duplicate(true))


func _noon() -> float:
	return Clock.DAY * (3.0 + Clock.NIGHT_AT * 0.5)


func _night() -> float:
	return Clock.DAY * 3.85


func _made(id: int) -> float:
	return grid._last_made.get(id, 0.0)


# ------------------------------------------------------------------ the sun

func _sun() -> void:
	check(SeaPower.light_at(0.0) == 1.0 and SeaPower.light_at(5.0) > SeaPower.light_at(12.0) and SeaPower.light_at(12.0) > 0.25 and SeaPower.light_at(40.0) == 0.0, "light fades with depth and is gone at 40 m under a leaf's line")
	var shallow := _bed(44, 74 + 9)
	var deep := Vector3(-220, world.terrain.height(-220, 164), 164)
	_load([_row(1, "sun_leaf", shallow), _row(2, "sun_leaf", deep), _row(3, "sunflower_panel", _bed(-20, 6))])
	grid.step(1.0, _noon())
	var top := _made(1)
	check(top > 5.5 and top <= 7.0 and _made(2) > 0.5 and _made(2) < top * 0.5, "a leaf over %d m of water makes %.1f at noon, over %d m %.1f" % [-shallow.y, top, -deep.y, _made(2)])
	check(is_equal_approx(_made(3), 8.0), "the sun flower on land still makes its 8")
	var wind := 0.0
	var sunny := 0.0
	for i in 168:
		wind += Power.wind_at(Vector3(0, 3.5, -45), i * Clock.DAY / 42.0) / 168.0
		sunny += maxf(0.0, Clock.sun(i * Clock.DAY / 42.0)) / 168.0
	print("SEAPOWER over four days: a sail wheel makes %.1f on average, a sun flower %.1f, a leaf in full sun %.1f" % [wind * 9.0, sunny * 8.0, sunny * 7.0])
	grid.step(1.0, _night())
	check(_made(1) == 0.0 and _made(2) == 0.0, "leaves make nothing at night")
	b._add(9, "floor", Pieces.cell_of(Vector3(shallow.x, 1.4, shallow.z)), 0, Vector3.ZERO, 0.0, {}, false)
	grid.step(1.0, _noon())
	check(_made(1) == 0.0 and SeaWords.why_dark(b, shallow) == "something shades it", "a deck over the leaf shades it, and it says so")
	b._remove(9)
	b._add(9, "pod", Pieces.cell_of(shallow + Vector3.UP * 5.0), 0, Vector3.ZERO, 0.0, {}, false)
	grid.step(1.0, _noon())
	check(_made(1) == 0.0 and SeaWords.why_dark(b, shallow) == "a room is in the way of its line" and b.why_not("sun_leaf", Vector3i.ZERO, 0, shallow + Vector3(0.0, 0, 0.0), 0.0) != "", "its line never goes through a room")
	check(SeaPower.clear_above(b, shallow, 12.0) < 5.2 and SeaPower.clear_above(b, shallow + Vector3(6, 0, 0), 12.0) == 12.0, "what rises stops under the floor")
	b._remove(9)


# ------------------------------------------------------------------ warm springs

func _springs() -> void:
	var springs := world.springs
	var fair := springs.spots.size() == WarmSprings.LIST.size()
	var depths := [INF, -INF]
	for i in springs.spots.size():
		var at := springs.spots[i]
		fair = fair and at.y < -8.0 and absf(at.y - world.terrain.height(at.x, at.z)) < 0.01 and world.terrain.slope(at.x, at.z) < 0.35 and not world.terrain.is_cut(at.x, at.z)
		fair = fair and not world.harvest.covers(at, 1.6) and not world.isles.blocks(at, Vector3.ONE * 2.0)
		depths = [minf(depths[0], -at.y), maxf(depths[1], -at.y)]
	check(fair and depths[0] < 15.0 and depths[1] > 95.0, "%d springs on flat open ground, from %d to %d m" % [springs.spots.size(), roundi(depths[0]), roundi(depths[1])])
	var steepest := 0.0
	for at in springs.spots:
		steepest = maxf(steepest, world.terrain.slope(at.x, at.z))
	print("SEAPOWER the steepest spot of a spring has a slope of %.2f" % steepest)
	var warmer := true
	for i in WarmSprings.LIST.size():
		for j in WarmSprings.LIST.size():
			if WarmSprings.LIST[i][2] < WarmSprings.LIST[j][2]:
				warmer = warmer and springs.spots[i].y > springs.spots[j].y - 1.0
	check(warmer, "deeper springs are never colder")
	_load([])
	stock({"copper": 40, "glass": 20, "gear": 10, "stone": 20})
	var cap := springs.spots[0]
	me().teleport(cap + Vector3(2.0, 0.6, 1.0))
	await wait(0.2)
	check(Save.springs_found.has("Teacup") or await until(func() -> bool: return Save.springs_found.has("Teacup"), 2.0), "swimming up to a spring puts it on your map")
	me().hold("rod")
	face(cap + Vector3.UP * 0.25)
	await wait(0.2)
	check(me().hands.prompt == "Teacup, a lukewarm spring" and me().hands.power_hint == "A spring cap here lights a small home, day and night", "looking at a spring says how warm it is and what it is good for: %s | %s" % [me().hands.prompt, me().hands.power_hint])
	check(b.build("spring_cap", Vector3i.ZERO, 0, _bed(48, 80), 0.0) == "Look for a warm spring on the sea floor", "a cap only goes on a spring")
	check(b.build("spring_cap", Vector3i.ZERO, 0, cap, 0.4).is_empty(), "a cap goes on the spring")
	await wait(0.3)
	check(b.pieces.size() == 1 and b.build("spring_cap", Vector3i.ZERO, 0, cap, 0.0) == "This spring has a cap already", "one cap for each spring")
	check(b.build("chest", Vector3i.ZERO, 0, cap + Vector3(0.8, 0, 0), 0.0) != "", "nothing else stands in the spring")
	var id: int = b.pieces.keys()[0]
	grid.step(1.0, _noon())
	var day := _made(id)
	grid.step(1.0, _night())
	check(day == 5.0 and _made(id) == 5.0, "the Teacup gives 5 sparks a second by day and by night")
	var hottest := 0.0
	for i in springs.spots.size():
		hottest = maxf(hottest, springs.power_at(springs.spots[i]))
	check(hottest == 18.0, "the hottest springs give 18")
	check(springs.warmth(cap + Vector3.UP * 2.0) > 0.5 and springs.warmth(cap + Vector3(6, 2, 0)) == 0.0, "the water is warm over the mouth and not six metres away")


# ------------------------------------------------------------------ through a room's wall

func _walls() -> void:
	var c := HOME
	var near := _bed(_in(c).x + 1.0, _in(c).z - 4.2)
	var far := _bed(_in(c).x + 1.0, _in(c).z - 19.0)
	_load([_pod(1, c), _row(2, "shell_lamp", _in(c, 0, -0.6)), _row(3, "spark_jar", _in(c, 0.9, 0.9)), _row(4, "sun_leaf", near), _row(5, "tide_wheel", far)])
	grid.rebuild()
	check(grid._grid_of[2] == grid._grid_of[4] and grid._grid_of[3] == grid._grid_of[4], "a leaf outside shares with the lamp and jar inside the pod")
	check(grid._grid_of[5] != grid._grid_of[4], "19 m away is too far")
	grid.step(1.0, _noon())
	check(b.pieces[3].data.sparks > 3.0 and grid._rate[2] == 1.0, "the leaf lights the pod and fills its jar")
	# A world from before: a tide wheel stood beside the pod and never reached it.
	_load([_pod(1, c), _row(2, "petal_lamp", _in(c)), _row(5, "tide_wheel", near)])
	grid.step(1.0, _night())
	check(grid._rate[2] == 1.0, "in an old world the tide wheel outside now lights the pod")
	# On land nothing changes: a deck and the ground stay apart.
	var sand := Vector3(-24, world.terrain.height(-24, 12), 12)
	var deck := Pieces.cell_of(sand + Vector3.UP * 3.2)
	_load([[1, "floor", deck, 0, Vector3.ZERO, 0.0, {}], _row(2, "shell_lamp", Pieces.center(deck)), _row(3, "hand_crank", sand)])
	grid.rebuild()
	check(grid._grid_of[2] != grid._grid_of[3], "on land a deck and the ground under it are still two grids")
	await wait(0.05)


# ------------------------------------------------------------------ the pot

func _pot() -> void:
	var c := HOME
	_load([_pod(1, c), _pod(20, c + Vector3i(1, 0, 0)), _row(2, "scrap_pot", _in(c, 0.4, -0.4)), _row(3, "spark_jar", _in(c, 1.6, 0.6), {"sparks": 0.0})])
	var pot: Base.Piece = b.pieces[2]
	me().set_physics_process(true)
	me().teleport(_in(c, -0.6, 1.0) + Vector3(0, 0.1, 0))
	Save.bag.clear()
	stock({"weed": 3, "plank": 2, "pumpkin": 1})
	me().hold_item("weed")
	await wait(0.35)
	face(pot.pos + Vector3.UP * 0.7)
	await wait(0.2)
	var said := me().hands.prompt
	check(said == "Scrap pot, hungry for weeds, spare crops and small fish\nLMB  Feed it weed" and me().hands.power_hint.is_empty(), "the pot says it's hungry, and what a click gives it: %s" % said.replace("\n", " | "))
	await tap("reel")
	await wait(0.2)
	check(ScrapPot.belly(pot) == ["weed"] and Save.count("weed") == 2 and b._use_pending.is_empty(), "a click feeds it one weed")
	b._send_paid_use(2, "sea_feed", {"item": "plank"}, b._hold_payment({"plank": 1}, []))
	Save.take({"plank": 1})
	await wait(0.2)
	check(ScrapPot.belly(pot).size() == 1 and Save.count("plank") == 2, "it doesn't eat planks, and the plank comes back")
	var sum := 0.0
	for i in 60:
		var before: float = b.pieces[3].data.sparks
		grid.step(1.0, _night() + i, false)
		sum += b.pieces[3].data.sparks - before + 0.2 * minf(1.0, grid._rate[1])       # two rooms use a little
	check(absf(sum - 135.0) < 1.5 and ScrapPot.belly(pot).is_empty(), "one weed gives its 135 sparks, no more: %.1f" % sum)
	# It naps while the jars are full enough, and the food keeps.
	pot.data.belly = ["potato", "potato"]
	b.pieces[3].data.sparks = 170.0
	for i in 30:
		grid.step(1.0, _night() + i, false)
	check(pot.data.belly.size() == 2 and not pot.data.has("left") and _made(2) == 0.0, "with full jars it naps and nothing is wasted")
	b.pieces[3].data.sparks = 60.0
	grid.step(1.0, _night(), true)
	check(_made(2) == 4.0 and ScrapPot.title(grid, pot).begins_with("Scrap pot, eating for "), "it wakes when they run low: %s" % ScrapPot.title(grid, pot))
	pot.data.belly = []
	pot.data.erase("left")
	stock({})
	me().hold("rod")
	Save.bag = [{"species": 0, "weight": 0.6, "value": 9}, {"species": 0, "weight": 0.5, "value": 4}]
	grid._elapsed += 1.0
	await wait(0.2)
	await tap("interact")
	await wait(0.2)
	check(ScrapPot.belly(pot) == ["fish:0"] and Save.bag.size() == 1 and Save.bag[0].value == 9, "with nothing else in the pack E feeds it the smallest fish")
	var gives := b._refund_cost(pot)
	check(not gives.has("fish:0"), "a fish it swallowed doesn't come back as an item")
	pot.data.belly = ["pumpkin", "weed"]
	pot.data["left"] = 3.0
	gives = b._refund_cost(pot)
	check(gives.get("weed") == 1 and not gives.has("pumpkin"), "taking it down gives back what it hasn't started on")
	var all_fine := true
	for item: String in Items.LIST:
		var m := ScrapPot.meal(item)
		if m != Vector2.ZERO:
			all_fine = all_fine and m.x >= 3.0 and m.x <= 9.0 and m.y >= 30.0 and m.y <= 240.0
	check(all_fine and ScrapPot.meal("plank") == Vector2.ZERO and ScrapPot.meal("copper") == Vector2.ZERO and ScrapPot.meal("spoiled_fish").x > ScrapPot.meal("weed").x, "everything it eats burns between 3 and 9 a second")


# ------------------------------------------------------------------ when it runs short

func _short() -> void:
	var c := HOME
	var job := recipe_at("printer", "tugboat")
	_load([_pod(1, c), _pod(2, c + Vector3i(1, 0, 0)), _pod(3, c + Vector3i(2, 0, 0)), _row(4, "spark_jar", _in(c), {"sparks": 60.0}), _row(5, "printer", _in(c, 1.5, 0), {"queue": [job], "left": 900.0}),
		_row(6, "shell_lamp", _in(c, 0.9, -0.9)), _row(7, "warm_basket", _in(c, 3.0, 0.8)), _row(8, "music_box", _in(c, 3.0, -0.9), {"power_on": true})])
	me().teleport(_in(c, 0, 0.9))
	var heard: Array[String] = []
	var listen := func(line: String) -> void: heard.append(line)
	b.said.connect(listen)
	var rested := false
	var lit := true
	var warm := true
	for i in 12:
		grid.step(1.0, _night() + i)
		lit = lit and grid._rate[6] == 1.0
		warm = warm and grid._rate[7] == 1.0
		rested = rested or grid._rate[5] == 0.0
	b.said.disconnect(listen)
	check(heard == ["Few sparks left. The machines rest so the lamps last"], "whoever is at home hears it once: %s" % [heard])
	check(rested and lit and warm and grid._rate[8] == 0.0, "when the jar runs low the printer and the music rest and the lamp and basket stay on")
	check(PowerWords.station(grid, b.pieces[5]).ends_with("It rests so the lamps last"), "the printer says why: %s" % PowerWords.station(grid, b.pieces[5]))
	b.pieces[4].data.sparks = 150.0
	grid.step(1.0, _night())
	check(grid._rate[5] == 1.0, "with sparks again it carries on")
	me().teleport(Vector3(0, 2, -34))
	# Without anything to light, machines may use the jar to the last spark, as before.
	var sand := Vector3(-24, world.terrain.height(-24, 12), 12)
	_load([_row(4, "spark_jar", sand, {"sparks": 20.0}), _row(5, "printer", Vector3(-22, world.terrain.height(-22, 12), 12), {"queue": [job], "left": 900.0})])
	for i in 5:
		grid.step(1.0, _night() + i, false)
	check(b.pieces[4].data.sparks == 0.0, "a grid with only machines still empties its jar for them")


## A home of four rooms in the bay with what its people can afford by then: two leaves, the
## Teacup's cap, a granny jar and a pot for bad days. Three days, and nobody touches it.
func _runs_itself() -> void:
	var c := HOME
	var job := recipe_at("printer", "tugboat")
	var long_job: Array = []
	for i in 20:
		long_job.append(job)
	var list: Array = [_row(20, "sun_leaf", _bed(_in(c).x + 1.0, _in(c).z - 4.2)), _row(21, "sun_leaf", _bed(_in(c).x + 5.0, _in(c).z - 4.2)), _row(22, "spring_cap", world.springs.spots[0]),
		_row(23, "granny_jar", _in(c, 0, 3.0), {"sparks": 300.0}), _row(24, "scrap_pot", _in(c, 3.0, 3.0), {"belly": ["weed", "potato", "spoiled_fish", "pumpkin"]}), _row(25, "warm_basket", _in(c, 0.9, 0.8)),
		_row(26, "printer", _in(c, 3.0, -0.4), {"queue": long_job, "left": 900.0}), _row(27, "jelly_lamp", _bed(_in(c).x, _in(c).z + 7.0)), _row(28, "dusk_sensor", _in(c, -0.9, 0.9))]
	for i in 4:
		list.append(_pod(1 + i, c + Vector3i(i % 2, 0, i / 2)))
		list.append(_row(10 + i, "shell_lamp" if i % 2 else "petal_lamp", _in(c + Vector3i(i % 2, 0, i / 2), -0.9 if i < 2 else 0.9, -0.9)))
	_load(list)
	me().teleport(Vector3(0, 2, -34))
	var dark := 0
	var low := INF
	var worked := 0.0
	var t := Clock.DAY * 5.1
	while t < Clock.DAY * 8.1:
		grid.step(5.0, t, false)
		if Clock.sun(t) < -0.05:
			for i in 4:
				dark += int(grid._rate[10 + i] < 0.99)
			dark += int(grid._rate[25] < 0.99)
		low = minf(low, b.pieces[23].data.sparks)
		worked += 5.0 * grid._rate[26]
		t += 5.0
	print("SEAPOWER a home of four rooms, three days alone: jar never under %d, printer ran %d%% of the time, %d things left in the pot" % [low, roundi(worked / (Clock.DAY * 3.0) * 100.0), ScrapPot.belly(b.pieces[24]).size()])
	check(dark == 0 and worked > Clock.DAY, "it runs itself: lamps and basket on every night, and the printer most days")


func recipe_at(kind: String, item: String) -> int:
	for i in Items.RECIPES.size():
		if Items.RECIPES[i].at == kind and Items.RECIPES[i].gives == item:
			return i
	return -1


# ------------------------------------------------------------------ jars

func _jars() -> void:
	var c := HOME
	_load([_pod(1, c), _pod(2, c + Vector3i(1, 0, 0)), _row(3, "granny_jar", _in(c, -0.4, -0.4), {"sparks": 1000.0}), _row(4, "workbench", _in(c, 3.2, -0.6))])
	grid.rebuild()
	grid.step(1.0, _night())
	check(grid.stock(3) == Vector2(1000, 3000) and grid.title(b.pieces[3]) == "Granny jar, a quarter full", "a granny jar holds 3000 and says how full it is")
	me().set_physics_process(true)
	me().teleport(_in(c, 1.4, 0.9) + Vector3(0, 0.1, 0))
	await wait(0.3)
	stock({"glass": 3, "copper": 2, "rope": 1})
	var made := b.craft(recipe_at("workbench", "pocket_jar"))
	await wait(0.2)
	check(made.is_empty() and Save.count("pocket_jar") == 1 and PocketJars.held() == 0.0, "a pocket jar is made at the workbench, empty")
	me().hold_item("pocket_jar")
	face(b.pieces[3].pos + Vector3.UP * 0.8)
	await wait(0.25)
	check(me().hands.prompt.contains("E  Fill your jar"), "looking at a jar with sparks offers to fill it: %s" % me().hands.prompt.replace("\n", " | "))
	await tap("reel")
	await wait(0.25)
	check(is_equal_approx(PocketJars.held(), 120.0) and absf(b.pieces[3].data.sparks - 880.0) < 1.0, "a click fills it from the big jar")
	b._add(40, "spark_bank", Vector3i.ZERO, 0, _in(c, 2.0, 0.9), 0.0, {"sparks": 700.0}, false)
	grid.rebuild()
	grid.step(1.0, _night())
	face(b.pieces[40].pos + Vector3.UP * 0.6)
	await wait(0.25)
	check(me().hands.prompt.contains("LMB  Pour your jar in"), "any jar takes them back, the old ones too: %s" % me().hands.prompt.replace("\n", " | "))
	b._remove(40)
	Save.store()
	var kept: Array = JSON.parse_string(FileAccess.get_file_as_string(Save.path)).pocket_jars
	check(kept.size() == 1 and is_equal_approx(kept[0], 120.0), "what's in it is kept with the player")
	# Out on the sea floor, away from everything.
	var camp := _bed(30, 92)
	me().teleport(camp + Vector3(0.0, 0.8, 1.6))
	await wait(0.2)
	b._add(30, "jelly_lamp", Vector3i.ZERO, 0, camp + Vector3(1.6, 0, 0), 0.0, {}, false)
	check(b.build("pocket_jar", Vector3i.ZERO, 0, camp, 0.0).is_empty(), "it can be set down on the sea floor")
	await wait(0.3)
	var jar: Base.Piece = b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "pocket_jar")[0]
	check(jar.data.sparks == 120.0 and Save.count("pocket_jar") == 0 and PocketJars.on_the_way.is_empty(), "its sparks go down with it")
	for i in 10:
		grid.step(1.0, _night() + i)
	check(is_equal_approx(jar.data.sparks, 112.0) and grid._rate[30] == 1.0, "and light a lamp there")
	me().hold("rod")
	face(jar.pos + Vector3.UP * 0.25)
	await wait(0.25)
	check(me().hands.prompt == "Pocket jar, nearly full\nE  Pick up", "it says how full it is and how to take it: %s" % me().hands.prompt.replace("\n", " | "))
	await tap("interact")
	await wait(0.25)
	check(Save.count("pocket_jar") == 1 and is_equal_approx(PocketJars.held(), 112.0) and not b.pieces.has(jar.id), "E picks it up again with what's left")
	# A build the host refuses brings the jar and its sparks back.
	grid._elapsed += 1.0
	b.rpc_id(1, &"_request_build", "pocket_jar", Vector3i.ZERO, PocketJars.set_down(), camp + Vector3(40, 0, 0), 0.0, {"pocket_jar": 1}, {})
	Save.take({"pocket_jar": 1})
	await wait(0.2)
	check(Save.count("pocket_jar") == 1 and is_equal_approx(PocketJars.held(), 112.0), "a refused jar comes back as full as it was")
	# For ships and docks.
	check(absf(Power.give(3, 5000.0) - 2120.0) < 6.0 and is_equal_approx(b.pieces[3].data.sparks, 3000.0), "give() fills the jars of a grid and says how much fitted")
	check(is_equal_approx(grid.draw_off(3, 400.0), 400.0) and is_equal_approx(b.pieces[3].data.sparks, 2600.0) and grid.draw_off(3, NAN) == 0.0 and Power.give(3, -4.0) == 0.0, "draw_off() takes them out again")
	Save.pocket_jars = [NAN, 900.0, "x", 30.0]
	stock({"pocket_jar": 2})
	check(PocketJars.mine() == [30.0, 120.0], "odd numbers in a save are put right")
	stock({})


# ------------------------------------------------------------------ the dial

func _dial() -> void:
	var c := HOME
	var was := Clock.now
	Clock.now = _noon()
	var lamps: Array = [_pod(1, c), _pod(2, c + Vector3i(1, 0, 0)), _row(3, "home_dial", _in(c, 0, -1.28)), _row(5, "shell_lamp", _in(c, 0.6, 0.5)), _row(6, "petal_lamp", _in(c, 1.6, 0.4))]
	_load(lamps + [_row(4, "granny_jar", _in(c, 3.0, 0), {"sparks": 2000.0})])
	grid.step(1.0, Clock.now)
	HomeDial.forget()
	var dial: Base.Piece = b.pieces[3]
	check(grid.title(dial) == HomeDial.SAYS[HomeDial.HAPPY] and HomeDial.table(grid, dial, grid._grid_of[3]).is_empty(), "with sparks for the night the dial is happy, and says no more: %s" % grid.title(dial))
	HomeDial._looked = [3, Time.get_ticks_msec() - 5000, Time.get_ticks_msec()]
	var said := HomeDial.table(grid, dial, grid._grid_of[3])
	check(said == "Makes 0 sparks a second\nUses 2.2: petal lamp 1.2, shell lamp 0.8, 2 pods 0.2", "whoever keeps looking gets the sums: %s" % said.replace("\n", " | "))
	b.pieces[4].data.sparks = 900.0
	grid.step(1.0, Clock.now)
	HomeDial.forget()
	var o := HomeDial.outlook(grid, grid._grid_of[3])
	check(o.dry > 0.12 and o.dry < 0.95 and grid.title(dial) == HomeDial.SAYS[HomeDial.SLEEPY], "it's sleepy when they won't last till morning: %s" % grid.title(dial))
	b.pieces[4].data.sparks = 0.0
	grid.step(1.0, Clock.now)
	HomeDial.forget()
	check(grid.title(dial) == HomeDial.SAYS[HomeDial.HUNGRY], "and hungry when there are none: %s" % grid.title(dial))
	b.pieces[4].data.sparks = 900.0
	grid.step(1.0, Clock.now)
	HomeDial.forget()
	o = HomeDial.outlook(grid, grid._grid_of[3])
	# Believe it: run the night and see where the jar really runs dry.
	var ran := -1.0
	var t := Clock.now
	while t < Clock.DAY * 4.0:
		grid.step(4.0, t, false)
		if ran < 0.0 and grid._rate[5] < 1.0:
			ran = (t / Clock.DAY - 3.0 - Clock.NIGHT_AT) / (1.0 - Clock.NIGHT_AT)
		t += 4.0
	check(absf(ran - o.dry) < 0.08, "what it foretells is what happens: %.2f and %.2f of the night" % [o.dry, ran])
	_load(lamps)
	grid.step(1.0, Clock.now)
	HomeDial.forget()
	check(grid.title(b.pieces[3]).begins_with("Asleep"), "with nothing that makes sparks it sleeps")
	Clock.now = was


# ------------------------------------------------------------------ placing with the hammer

func _placing() -> void:
	var c := HOME
	_load([_pod(1, c), _pod(2, c + Vector3i(1, 0, 0)), _row(3, "spark_jar", _in(c, 3.6, -0.9))])
	me().set_physics_process(true)
	me().teleport(_in(c, 0, 0.6) + Vector3(0, 0.1, 0))
	Net.set_rule("free_building", true)
	await wait(0.3)
	var builder := me().hands.builder
	Save.tools.append("hammer")
	grid._elapsed += 1.0
	builder.choose("home_dial")
	face(_in(c, 0, -1.45) + Vector3.UP * 1.4)
	await wait(0.4)
	check(builder.why.is_empty() and absf(builder._pos.z - (_in(c).z - 1.28)) < 0.06 and absf(builder._pos.y - _in(c).y) < 0.01, "the dial snaps flat to the glass side of a pod: %s %v" % [builder.why, builder._pos - _in(c)])
	await tap("reel")
	await wait(0.3)
	check(b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == "home_dial"), "and a click hangs it")
	check(b.why_not("home_dial", Vector3i.ZERO, 0, _in(c), 0.0) == "Hang it on a wall", "in the middle of the room it can't hang")
	check(b.why_not("table", Vector3i.ZERO, 0, _in(c, 0, -0.85), 0.0).is_empty() and b.why_not("bookshelf", Vector3i.ZERO, 0, _in(c, 0, -1.1), 0.0) == "The home dial is in the way", "a table fits under it, a tall shelf doesn't")
	face(_in(c, 3.0, 0.4))
	builder.choose("scrap_pot")
	await wait(0.3)
	check(builder.why.is_empty(), "the pot stands in a pod: %s" % builder.why)
	builder.choose("spring_cap")
	me().teleport(world.springs.spots[0] + Vector3(2.4, 1.0, 1.6))
	await wait(0.2)
	face(world.springs.spots[0] + Vector3(0.6, 0.0, 0.5))
	await wait(0.4)
	check(builder.why.is_empty() and builder._pos == world.springs.spots[0], "the cap jumps onto a spring close to where you look")
	check(me().hands.power_hint == "A spring cap here lights a small home, day and night", "and says what it's good for: %s" % me().hands.power_hint)
	builder.choose("sun_leaf")
	face(world.springs.spots[0] + Vector3(3.4, 0.0, -3.5))
	await wait(0.4)
	check(builder.why.is_empty() and me().hands.power_hint == "Full sun here", "a leaf tells how much sun there is before you build it: %s %s" % [builder.why, me().hands.power_hint])
	Net.set_rule("free_building", false)
	stock({"plank": 4, "copper": 2})
	grid._elapsed += 1.0
	check(b.build("wire_post", Vector3i.ZERO, 0, _bed(50.0, 80.0), 0.0).is_empty(), "a cable post goes anywhere")
	await wait(0.2)
	builder.choose("")
	me().hold("rod")
	Net.set_rule("free_building", false)


## "It's dark in here", with real presses: from the hammer on the belt to light. The idea is
## bought, and there's what it takes in the pack.
func _new_player() -> void:
	var c := HOME
	_load([_pod(1, c), _pod(2, c + Vector3i(1, 0, 0)), _pod(3, c + Vector3i(2, 0, 0))])
	Save.tools = ["rod", "hammer"]
	Save.hotbar = ["rod", "hammer", "", "", "", "", "", "", ""]
	Net.set_rule("free_building", false)
	stock({"stone": 10, "copper": 4, "glass": 1, "weed": 3})
	Save.bag.clear()
	me().set_physics_process(true)
	me().pick(0)
	me().teleport(_in(c, -0.6, 0.6) + Vector3(0, 0.1, 0))
	face(_in(c, 0.7, -0.5))
	await wait(0.4)
	grid.step(1.0, _night())
	check(grid._rate[1] == 0.0 and grid._rate[3] == 0.0, "three rooms in the dark")
	var presses := 0
	var panels: Panels = main.hud.panels
	panels.tab = "Structure"
	await tap("slot2")
	presses += 1
	await tap("pick_piece")
	presses += 1
	await wait(0.2)
	for words: String in ["Power", "Scrap pot"]:
		var button: Button
		for b2: Button in panels.find_children("*", "Button", true, false):
			if b2.text == words or b2.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == words):
				button = b2
				break
		check(button != null, "the picker has %s" % words)
		button.pressed.emit()
		presses += 1
		await wait(0.2)
	grid._elapsed += 1.0
	await tap("reel")
	presses += 1
	await wait(0.4)
	var pots := b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "scrap_pot")
	check(pots.size() == 1, "the pot stands (%s)" % me().hands.builder.why)
	if pots.is_empty():
		return
	face(pots[0].pos + Vector3.UP * 0.6)
	await wait(0.3)
	grid._elapsed += 1.0
	await tap("interact")
	presses += 1
	await wait(0.2)
	grid.step(1.0, _night())
	print("SEAPOWER from dark to light with the pot: %d presses, no cable, no bench, nothing to hold" % presses)
	check(presses <= 6 and grid._rate[1] == 1.0 and grid._rate[2] == 1.0 and grid._rate[3] == 1.0, "one pot and one weed light all three rooms")
	check(await until(func() -> bool: return b.reef.on_sparks(3), 3.0), "and you see it: their own lights shine brighter")
	# The same with a leaf outside, by day.
	_load([_pod(1, c), _pod(2, c + Vector3i(1, 0, 0)), _pod(3, c + Vector3i(2, 0, 0))])
	stock({"plank": 2, "copper": 6, "glass": 6, "rope": 4})
	var spot := _bed(_in(c).x, _in(c).z - 7.0)
	me().teleport(spot + Vector3(0.0, 1.2, 2.4))
	me().hands.builder.choose("")
	me().pick(0)
	await wait(0.3)
	face(spot)
	presses = 0
	await tap("slot2")
	await tap("pick_piece")
	presses += 2
	await wait(0.2)
	for b2: Button in panels.find_children("*", "Button", true, false):
		if b2.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Sun leaf"):
			b2.pressed.emit()
			presses += 1
			break
	await wait(0.3)
	grid._elapsed += 1.0
	await tap("reel")
	presses += 1
	await wait(0.3)
	grid.step(1.0, _noon())
	print("SEAPOWER from dark to light with a leaf outside: %d presses once the picker shows Power" % presses)
	check(presses <= 4 and grid._rate[1] == 1.0 and grid._rate[3] == 1.0, "one leaf seven metres outside lights the whole home (%s)" % me().hands.builder.why)
	me().hands.builder.choose("")
	me().hold("rod")


func _air() -> void:
	var c := HOME
	var fish := _bed(_in(c).x, _in(c).z + 5.0)
	_load([_pod(1, c), _pod(2, c + Vector3i(0, 0, 1)), _row(3, "spark_jar", _in(c, 0, 1.0), {"sparks": 180.0}), _row(4, "bubble_fish", fish)])
	me().set_physics_process(true)
	me().teleport(Vector3(0, 2, -34))
	await wait(0.2)
	grid.step(1.0, _night())
	check(grid._rate[4] == 0.0 and grid.trouble(b.pieces[4]).begins_with("Sleeps till somebody swims by"), "the bubble fish sleeps while nobody is near")
	me().teleport(fish + Vector3(2.0, 1.0, 2.0))
	me().oxygen = 12.0
	await wait(0.3)
	grid.step(1.0, _night())
	check(grid._rate[4] == 1.0, "and blows when somebody swims by")
	await wait(2.5)
	check(me().oxygen > 30.0, "your lungs fill beside it: %d s" % roundi(me().oxygen))
	b.pieces[3].data.sparks = 0.0
	grid.step(1.0, _night())
	await wait(0.7)
	var before := me().oxygen
	await wait(1.0)
	check(me().oxygen < before, "without sparks it's quiet again")


## Seconds of the tank gained in one second at a spot, holding still.
func _breath_at(at: Vector3, from_air := 14.0) -> float:
	me().teleport(at - Vector3.UP * Player.EYE)
	me().set_physics_process(true)
	await wait(0.25)
	me().oxygen = from_air
	for i in 30:
		me().global_position = at - Vector3.UP * Player.EYE
		me().velocity = Vector3.ZERO
		await get_tree().physics_frame
	return (me().oxygen - from_air) / 0.5


func _bubbles() -> void:
	_load([])
	var air := world.air
	var streams: Array = world.reef.bubble_streams()
	var shallow := []
	var deep := []
	for row: Array in streams:
		if row[0].y > -16.0 and row[0].y < -7.0:
			shallow.append(row)
		elif row[0].y < -40.0:
			deep.append(row)
	print("SEAPOWER %d streams between the corals (%d in 7 to 16 m, %d below 40 m), %d with the springs and smokers" % [streams.size(), shallow.size(), deep.size(), air.wild_count()])
	check(shallow.size() >= 6 and air.wild_count() >= streams.size() + 15, "bubbles rise all over the reef")
	Save.tally.erase(SeaAir.FIRST)
	var heard: Array[String] = []
	var listen := func(line: String) -> void: heard.append(line)
	me().angler.message.connect(listen)
	var foot: Vector3 = shallow[0][0]
	var in_it := await _breath_at(foot + Vector3(0.4, 2.0, 0.2))
	check(in_it > 5.0 and in_it < SeaPower.KINDS.bubble_fish.draw * 8.0, "in a stream the tank fills by %.1f a second, slower than beside a bubble fish" % in_it)
	check(heard.count("Bubbles are air. Where they rise, you can breathe") == 1 and air.filling > 0.5, "and the first time says why")
	var beside := await _breath_at(foot + Vector3(3.2, 2.0, 0.0))
	check(beside < 0.0, "three metres beside it air runs out as always (%.1f)" % beside)
	await _breath_at(foot + Vector3(0.0, 2.6, 0.3))
	check(heard.count("Bubbles are air. Where they rise, you can breathe") == 1, "the line comes only once")
	me().angler.message.disconnect(listen)
	var spring := world.springs.spots[0]
	check(await _breath_at(spring + Vector3(0.2, 6.0, 0.0)) > 5.0, "the bubbles over a warm spring are air too")
	b._add(90, "spring_cap", Vector3i.ZERO, 0, spring, 0.0, {}, false)
	check(await _breath_at(spring + Vector3(0.2, 6.0, 0.0)) > 5.0, "also with a cap on it")
	b._remove(90)
	b._add(91, "chest", Vector3i.ZERO, 0, foot, 0.0, {"items": {}}, false)
	check(await _breath_at(foot + Vector3(0.4, 2.0, 0.2)) < 0.0, "a stream somebody built on is gone")
	b._remove(91)
	# Hanging on to a friend's ring: whoever pulls you, the bubbles are the same.
	me().dive.gripping = true
	check(await _breath_at(foot + Vector3(0.4, 2.0, 0.2)) > 5.0, "holding on to somebody you breathe there as well")
	me().dive.gripping = false
	# Kelp you could gather doesn't grow into a room, and comes back when the room goes.
	b.set_physics_process(false)
	var kelp := -1
	for i in world.harvest.spots.size():
		if world.harvest.kinds[i] == "kelp" and world.harvest.is_there(i) and world.harvest.spots[i].y < -9.0:
			kelp = i
			break
	var by := world.harvest.spots[kelp]
	b._add(92, "pod", Pieces.cell_of(by + Vector3(0.9, 2.0, 0)), 0, Vector3.ZERO, 0.0, {}, false)
	await wait(0.15)
	var gone := not world.harvest.is_there(kelp)
	world.harvest.skip(200.0)
	var stays := not world.harvest.is_there(kelp)
	b._remove(92)
	await wait(0.15)
	world.harvest.skip(200.0)
	check(gone and stays and world.harvest.is_there(kelp), "kelp makes room for a pod beside it, and grows back when the pod is gone %s" % [[gone, stays, world.harvest.is_there(kelp)]])
	# What a second of it is worth at the bottom.
	var plume := world.deep.plumes[0]
	var down := await _breath_at(plume + Vector3(0.0, 3.0, 0.0), 5.0)
	var worth := down / DepthWords.air_rate(-plume.y)
	check(down > 5.0 and worth < in_it * 0.3, "at %d m a second in warm bubbles is worth %.1f s, on the reef %.1f" % [-plume.y, worth, in_it / DepthWords.air_rate(-foot.y)])
	# Gear still counts. From the stream nearest to each deep lens piece, there and back:
	# too far on what wild bubbles put in the first tank.
	for i in [2, 3]:
		var lens: Vector3 = world.goal._nodes[i].position
		var nearest_one: SeaAir.Stream
		for cell: Vector2i in air._wild:
			for s: SeaAir.Stream in air._wild[cell]:
				if nearest_one == null or s.gap(lens) < nearest_one.gap(lens):
					nearest_one = s
		var gap := nearest_one.gap(lens)
		var trip := DepthWords.swim(gap * 2.0, -lens.y, -lens.y).y
		var first := 40.0 * SeaAir.fills_to(-lens.y)
		var best := 140.0 * SeaAir.fills_to(-lens.y)
		print("SEAPOWER lens %d at %d m: the nearest bubbles are %.0f m off, there and back takes %.0f, they put %.0f in the first tank and %.0f in a big one" % [i + 1, -lens.y, gap, trip, first, best])
		check(trip > first, "bubbles alone don't get the first tank to lens %d" % [i + 1])
	me().teleport(plume + Vector3(0.0, 3.0 - Player.EYE, 0.0))
	me().oxygen = 14.0
	for i in 420:
		me().global_position = plume + Vector3(0.0, 3.0 - Player.EYE, 0.0)
		await get_tree().physics_frame
	check(absf(me().oxygen - Save.tank_seconds() * SeaAir.fills_to(me().depth)) < 0.6, "at %d m warm bubbles fill %.0f of %.0f, and hold it there" % [me().depth, me().oxygen, Save.tank_seconds()])
	# The gauge.
	me().teleport(foot + Vector3(14.0, 0.5, 0.0))
	me().under = true
	air._around_left = 0.0
	me().depth = -me().eye().y
	var way := air.nearest(me().eye())
	check(not way.is_empty() and way.to == "to the bubbles" and way.gap < 14.0, "the gauge knows the nearest stream, %.0f m" % way.get("gap", -1.0))
	var deep_foot: Vector3 = deep[0][0]
	me().set_physics_process(false)
	me().global_position = deep_foot + Vector3(26.0, 1.0, 0.0)
	me().depth = -me().eye().y
	air._around_left = 0.0
	var back := DepthWords.way_back(me())
	check(back.to == "to the bubbles" and DepthWords.back_words(back, 0).ends_with(" s to the bubbles"), "deep down it says: %s %s" % [DepthWords.back_words(back, 0), back])
	me().set_physics_process(true)
	# A submarine's fitting uses the same call.
	air.put("test", deep_foot + Vector3(30, 5, 0), 1.0, 3.0, SeaAir.MAKER, "to the Hazelnut")
	check(air.stream_at(deep_foot + Vector3(32, 5, 0)) != null and air.stream_at(deep_foot + Vector3(32, 5, 0)).each == SeaAir.MAKER, "something that blows bubbles can say so")
	air.drop("test")
	check(air.stream_at(deep_foot + Vector3(32, 5, 0)) == null, "and stop")
	var start_us := Time.get_ticks_usec()
	for i in 1000:
		air.fills(me(), 0.016)
		air.nearest(me().eye())
	var us := (Time.get_ticks_usec() - start_us) / 1000.0
	print("SEAPOWER air costs %.1f microseconds a frame" % us)
	check(us < 120.0, "looking for bubbles costs next to nothing")


# ------------------------------------------------------------------ words, saves, speed

func _words_fit() -> void:
	var font := UiKit.FONT
	var long := PackedStringArray()
	for kind: String in SeaPower.PIECES:
		var about: String = SeaPower.PIECES[kind].about
		if about.contains("!") or about.contains("\u2014"):
			long.append(about)
	for key: String in SeaPower.IDEAS:
		check(Ideas.LIST.has(key), "the %s idea is on the board" % key)
	var cards := {}
	for key: String in Ideas.LIST:
		var spot := "%s %s" % [Ideas.LIST[key].branch, Ideas.LIST[key].card]
		if cards.has(spot):
			long.append("%s sits on %s" % [key, cards[spot]])
		cards[spot] = key
	me().teleport(Vector3(0.67, 1.34, -54))
	await wait(0.2)
	var panels: Panels = main.hud.panels
	panels.tab = "Power"
	panels.open("build")
	await wait(0.2)
	var room: Label = panels._info
	for kind: String in SeaPower.PIECES:
		if not SeaPower.PIECES[kind].has("tab"):
			continue
		room.text = SeaPower.PIECES[kind].about
		await get_tree().process_frame
		var lines := room.get_line_count()
		if lines > room.get_visible_line_count() or room.get_theme_font("font").get_string_size(room.text, HORIZONTAL_ALIGNMENT_LEFT, -1, room.get_theme_font_size("font_size")).x > room.size.x * maxf(1.0, room.get_visible_line_count()):
			long.append(kind)
	panels.close()
	# The line under the crosshair fits, and the card on the right is never taller than its place.
	var c := HOME
	_load([_pod(1, c), _pod(2, c + Vector3i(1, 0, 0)), _row(3, "scrap_pot", _in(c), {"belly": ["pumpkin", "spoiled_fish", "weed"]}), _row(4, "granny_jar", _in(c, 3.0, 0), {"sparks": 1200.0}), _row(5, "home_dial", _in(c, 0, -1.28)),
		_row(6, "sun_leaf", _bed(_in(c).x, _in(c).z - 4.0)), _row(7, "kiln", _in(c, 1.4, 0.8), {"queue": [recipe_at("kiln", "copper")], "left": 9.0}), _row(8, "petal_lamp", _in(c, 1.4, -0.8)), _row(9, "string_lights", _in(c, 0.2, 1.0)),
		_row(10, "spring_cap", world.springs.spots[0]), _row(11, "sun_leaf", _bed(_in(c).x + 4.0, _in(c).z - 4.0))])
	grid.step(1.0, _noon())
	HomeDial.forget()
	for id in range(3, 12):
		var head := grid.title(b.pieces[id])
		if font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x > 700.0:
			long.append(head)
		var side: Label = main.hud._side
		side.text = HomeDial.table(grid, b.pieces[id], grid._grid_of[id]) if b.pieces[id].kind == "home_dial" else grid.trouble(b.pieces[id])
		await get_tree().process_frame
		if side.get_line_count() * side.get_line_height() > 230 or side.get_global_rect().position.y < 170.0:
			long.append("%d lines on %s" % [side.get_line_count(), b.pieces[id].kind])
	# One short sentence for each piece, and no numbers to compare.
	for kind: String in SeaPower.PIECES:
		var about: String = SeaPower.PIECES[kind].about
		if about.length() > 56 or about.contains(". ") or RegEx.create_from_string("[0-9]").search(about) != null:
			long.append(about)
	check(long.is_empty(), "every word fits a 900 by 600 window %s" % [long])


func _saves() -> void:
	var c := HOME
	_load([_pod(1, c), _pod(2, c + Vector3i(1, 0, 0)), _row(3, "scrap_pot", _in(c), {"belly": ["pumpkin", "weed"], "left": 70.0}), _row(4, "granny_jar", _in(c, 3.0, 0), {"sparks": 1234.0}),
		_row(5, "sun_leaf", _bed(_in(c).x, _in(c).z - 4.0)), _row(7, "spring_cap", world.springs.spots[0]), _row(8, "warm_basket", _in(c, 1.4, 0.8))])
	world.save_world()
	b.reset()
	world.load_world()
	check(b.pieces.size() == 7 and b.pieces[3].data.belly == ["pumpkin", "weed"] and b.pieces[3].data.left == 70.0 and is_equal_approx(b.pieces[4].data.sparks, 1234.0), "a saved home comes back as it was")
	Save.springs_found = ["Teacup", "Nowhere", 4]
	check(WarmSprings.tidy(Save.springs_found) == ["Teacup"], "only real springs stay on the map")
	var bed: Base.Piece = b.pieces[3]
	check(world.springs.warms(_in(c)) and not world.springs.warms(_in(c) + Vector3(40, 0, 0)), "a room close to a spring is warmed by it")
	check("fire" in Cosy.given("warm_basket", {}) and "light" in Cosy.given("jelly_lamp", {}) and bed != null, "a warm basket is a fire and a jelly lamp a light for a cosy room")
	await wait(0.05)


func _speed() -> void:
	var heavy := PackedStringArray()
	for kind: String in SeaPower.PIECES:
		var corners: int = SeaLooks.sample(kind).surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
		if corners > 60000:
			heavy.append("%s %d" % [kind, corners / 3])
		print("SEAPOWER %s: %d triangles" % [kind, corners / 3])
	check(heavy.is_empty(), "no piece has more than 20000 triangles %s" % [heavy])
	var list: Array = []
	var id := 1
	for x in 20:
		for z in 10:
			list.append(_pod(id, HOME + Vector3i(x, 0, z)))
			id += 1
	for x in 20:
		for z in 10:
			var kind: String = ["jelly_lamp", "scrap_pot", "warm_basket", "granny_jar", "bubble_fish"][(x + z) % 5]
			list.append(_row(id, kind, _in(HOME + Vector3i(x, 0, z)), {"belly": ["weed", "weed"]} if kind == "scrap_pot" else {}))
			id += 1
	_load(list)
	var start_us := Time.get_ticks_usec()
	grid.rebuild()
	var rebuild_us := Time.get_ticks_usec() - start_us
	start_us = Time.get_ticks_usec()
	for i in 10:
		grid.step(1.0, _night() + i, false)
	var step_us := (Time.get_ticks_usec() - start_us) / 10
	print("SEAPOWER 200 pods, 200 pieces: rebuild %.2f ms, step %.2f ms" % [rebuild_us * 0.001, step_us * 0.001])
	check(rebuild_us < 60000 and step_us < 12000, "a big home rebuilds under 60 ms and steps under 12 ms")
	b.reset()


# ------------------------------------------------------------------ two of them

func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT), "rules": {"free_ideas": true, "rain": 0.0}}).is_empty(), "opened a world for two")
	world.lurker.set_physics_process(false)
	var c := HOME
	_load([_pod(1, c), _pod(2, c + Vector3i(1, 0, 0)), _row(3, "scrap_pot", _in(c, 0.3, -0.5)), _row(4, "granny_jar", _in(c, 3.2, -0.3), {"sparks": 300.0}), _row(5, "shell_lamp", _in(c, 1.6, 1.0)), _row(6, "home_dial", _in(c, 0, -1.28))])
	Clock.now = _night()
	me().teleport(_in(c, 1.2, 0.9) + Vector3(0, 0.1, 0))
	check(await until(func() -> bool: return world.players.size() == 2, 30.0), "the guest comes")
	var pot: Base.Piece = b.pieces[3]
	check(await until(func() -> bool: return ScrapPot.belly(pot).size() == 1, 25.0), "the guest feeds the pot")
	check(await until(func() -> bool: return b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == "pocket_jar"), 25.0), "the guest sets a jar down")
	var jar: Base.Piece = b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "pocket_jar")[0]
	check(float(jar.data.sparks) > 100.0 and b.pieces[4].data.sparks < 300.0, "with sparks that came out of the big jar")
	check(await until(func() -> bool: return world.players.size() == 1, 40.0), "the guest leaves")


func _guest() -> void:
	Save.player_name = "Moss"
	await wait(3.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)).is_empty(), "joined")
	check(await until(func() -> bool: return b.pieces.size() == 6, 20.0), "sees the home")
	var c := HOME
	stock({"weed": 2, "plank": 1, "pocket_jar": 1})
	me().teleport(_in(c, -0.7, 0.8) + Vector3(0, 0.1, 0))
	await wait(1.4)
	check(grid.stock(4).y == 3000.0 and grid.stock(4).x > 100.0, "reads the big jar: %s" % grid.stock(4))
	b._send_paid_use(3, "sea_feed", {"item": "weed"}, b._hold_payment({"weed": 1}, []))
	Save.take({"weed": 1})
	check(await until(func() -> bool: return ScrapPot.belly(b.pieces[3]).size() == 1, 5.0), "its weed is in the pot")
	await wait(0.4)
	b._send_paid_use(3, "sea_feed", {"item": "plank"}, b._hold_payment({"plank": 1}, []))
	Save.take({"plank": 1})
	check(await until(func() -> bool: return Save.count("plank") == 1, 5.0), "a plank is refused and comes back")
	check(await until(func() -> bool: return ScrapPot.title(grid, b.pieces[3]).contains("eating for"), 6.0), "sees it burning: %s" % ScrapPot.title(grid, b.pieces[3]))
	check(grid.title(b.pieces[6]) in HomeDial.SAYS, "the dial has a face for a guest too: %s" % grid.title(b.pieces[6]))
	check(await until(func() -> bool: return b.reef.on_sparks(1), 3.0), "and the rooms shine for a guest")
	me().teleport(_in(c, 1.9, 0.6) + Vector3(0, 0.1, 0))
	await wait(0.6)
	b.ask(4, "sea_fill", {"room": 99999.0})
	check(await until(func() -> bool: return PocketJars.held() > 100.0, 5.0) and PocketJars.held() <= 120.0, "fills a pocket jar, never more than it holds: %.0f" % PocketJars.held())
	var full := PocketJars.held()
	check(b.build("pocket_jar", Vector3i.ZERO, 0, _in(c, 0.2, 1.0), 0.0).is_empty(), "asks to set it down")
	check(await until(func() -> bool: return b.pieces.size() == 7, 5.0), "and there it stands")
	await wait(0.5)
	check(Save.count("pocket_jar") == 0 and PocketJars.on_the_way.is_empty(), "nothing left in the pack")
	var jar: Base.Piece = b.pieces.values()[-1]
	b.ask(jar.id, "sea_lift")
	b.ask(jar.id, "sea_lift")
	check(await until(func() -> bool: return Save.count("pocket_jar") >= 1, 5.0), "picks it up")
	await wait(0.6)
	check(Save.count("pocket_jar") == 1 and PocketJars.held() <= full + 0.5, "asking twice gives one jar")
	# Air is each player's own business, so a guest breathes from bubbles like a host does.
	var spring := world.springs.spots[0] + Vector3(0.2, 5.0, 0.2)
	me().teleport(spring - Vector3.UP * Player.EYE)
	await wait(0.3)
	me().oxygen = 10.0
	await until(func() -> bool:
		me().global_position = spring - Vector3.UP * Player.EYE
		return me().oxygen > 16.0, 3.0)
	check(me().oxygen > 16.0, "a guest breathes from the bubbles over a spring: %.0f" % me().oxygen)
	Net.leave()
	await wait(0.4)
