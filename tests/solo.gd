extends Bot
## godot --headless --path . res://tests/solo.tscn -- --save=/some/new/file.json


func _ready() -> void:
	await start()
	Net.play_solo()
	await wait(1.0)
	_map()
	if not OS.get_cmdline_user_args().has("--only-lurker"):
		await _fishing()
		await _shop()
		await _diving()
		await _air()
	await _lurker()
	finish()


func _map() -> void:
	var t := world.terrain
	print("ground: pier end %.1f, 10 m out %.1f, 20 m out %.1f, trench %.1f, beach %.1f" % [t.height(0, -60), t.height(0, -70), t.height(0, -80), t.height(0, -105), t.height(0, 40)])
	check(me().is_on_floor() and absf(me().global_position.y - Scenery.DECK) < 0.2, "spawn stands on the pier (y %.2f)" % me().global_position.y)
	check(t.height(0, -60) < -3.0 and t.height(0, -82) < -35.0, "deep water within a cast of the pier end")
	var want := 29
	check(world.beds.spots.size() == want, "bait beds placed: %d of %d" % [world.beds.spots.size(), want])
	var bad := 0
	for f: Shoal.Fish in world.shoal.fish.values():
		if f.species != 6 and (f.pos.y > -0.5 or f.pos.y < t.height(f.pos.x, f.pos.z) - 1.0):
			bad += 1
	check(bad == 0, "fish in water: %d of %d misplaced" % [bad, world.shoal.fish.size()])
	var shop := world.scenery.shop_spot
	check(t.height(shop.x, shop.z) > 0.3, "shop front is on land (%.1f)" % t.height(shop.x, shop.z))


func _fishing() -> void:
	const TRIES := 5
	Save.gear.box = 3
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -59))
	await wait(0.5)
	for plan: Array in [[0, 4.0, false], [1, 18.0, false], [2, 28.0, false], [2, 42.0, true], [2, 55.0, true]]:
		Save.line_level = plan[0]
		Save.glow_bait = 20
		me().angler.want_glow = plan[2]
		var tally := {}
		var waited := 0.0
		var names := {}
		for i in TRIES:
			world.lurker.mode = Lurker.Mode.LEAVE       # keep it out of this one
			world.lurker._timer = 999.0
			me().yaw = randf_range(-0.4, 0.4)
			me().pitch = -0.02
			if not await cast_to(0.93, plan[1]):
				tally["bad cast"] = tally.get("bad cast", 0) + 1
				continue
			var began := Engine.get_physics_frames()
			var r := await fish_once(60.0)
			waited += (Engine.get_physics_frames() - began) / 60.0
			tally[r] = tally.get(r, 0) + 1
			if r == "caught":
				var n: String = FishDB.get_species(Save.bag[-1].species).name
				names[n] = names.get(n, 0) + 1
		print("hook %d m glow=%s: %s, %.0f s each, %s" % [plan[1], plan[2], tally, waited / TRIES, names])
		check(tally.get("caught", 0) >= 3, "a decent player lands most fish at %d m" % plan[1])
	me().angler.want_glow = false


func _shop() -> void:
	Save.line_level = 0
	Save.tank_level = 0
	Save.money = 0
	var worth := Save.bag_value()
	me().teleport(world.scenery.shop_spot + Vector3(0, 1.0, 0))
	face(Scenery.SHOP + Vector3.UP * 1.5)
	await wait(0.6)
	await tap("interact")
	check(main.hud.panels.kind == "shop" and Controls.menu_open, "E opens the shop")
	Save.sell_all()
	check(Save.money == worth and Save.bag.is_empty() and worth > 0, "selling pays $%d" % worth)
	Save.money = 100
	check(Save.buy_line() and Save.money == 20 and Save.line_length() == 35.0, "line upgrade costs $80")
	check(not Save.buy_tank() and Save.money == 20, "can't buy what you can't afford")
	main.hud.panels.close()
	var copy := {"money": Save.money, "line": Save.line_level, "log": Save.log_book.size()}
	Save.store()
	Save.money = 0
	Save.line_level = 0
	Save.log_book = {}
	Save.load_file()
	check(Save.money == copy.money and Save.line_level == copy.line and Save.log_book.size() == copy.log, "save and load")


func _diving() -> void:
	Save.food = 100.0
	Save.glow_bait = 0
	Save.tank_level = 0
	world.lurker._calm = 999.0
	me().teleport(Vector3(3.5, -1.0, -62))
	me().oxygen = Save.tank_seconds()
	await wait(1.5)
	check(me().swimming and not me().under, "floats with eyes above water (depth %.2f)" % me().depth)
	var spot := -1
	for i in world.beds.spots.size():
		if spot < 0 or world.beds.spots[i].distance_to(me().eye()) < world.beds.spots[spot].distance_to(me().eye()):
			spot = i
	var at := world.beds.spots[spot] + Vector3(0, 0.8, 0)
	var got := await swim_to(at, 2.0)
	print("bait at %.0f m deep, %.0f m away, air left %.0f of %.0f" % [-at.y, at.distance_to(Vector3(3.5, 0, -62)), me().oxygen, Save.tank_seconds()])
	await wait(0.1)
	await tap("interact")
	await wait(0.2)
	check(got and me().haul == 1 and Save.glow_bait == 0, "picked up bait, not banked yet")
	var ladder: Vector2 = Scenery.LADDERS[0][0]
	await swim_to(Vector3(ladder.x + 0.6, 0.2, ladder.y), 1.0)
	await wait(0.5)
	check(Save.glow_bait == 1 and me().haul == 0, "bait banked on surfacing, air left %.0f" % me().oxygen)
	me().yaw = PI / 2
	me().pitch = 0.0
	press("forward")
	var up := await until(func() -> bool: return me().is_on_floor() and me().global_position.y > Scenery.DECK - 0.2, 6.0)
	press("forward", false)
	check(up, "climbed the ladder (at %v)" % me().global_position)
	# And walking out of the water up the beach.
	me().teleport(Vector3(0, -1.0, 45))
	await wait(0.5)
	me().yaw = 0.0
	me().pitch = 0.0
	press("forward")
	var ashore := await until(func() -> bool: return me().is_on_floor() and me().global_position.y > 0.4 and not me().swimming, 20.0)
	press("forward", false)
	check(ashore, "walked up the beach")


func _air() -> void:
	Save.food = 100.0
	me().teleport(Vector3(0, -30, -85))
	me().oxygen = Save.tank_seconds()
	me().haul = 2
	var began := Engine.get_physics_frames()
	await until(func() -> bool: return me().frozen, 60.0)
	print("40 s tank lasts %.0f s at 30 m" % ((Engine.get_physics_frames() - began) / 60.0))
	var back := await until(func() -> bool: return not me().frozen and me().is_on_floor(), 15.0)
	check(back and me().haul == 0 and Save.glow_bait == 1, "blackout puts you on the pier without this dive's bait")


func _lurker() -> void:
	await _friend()
	Rules.now.scary = true
	world.lurker._dress()
	Save.food = 100.0
	var l := world.lurker
	# Steals a fish that is slow to come up.
	Save.line_level = 2
	me().teleport(Vector3(0, Scenery.DECK + 0.1, -59))
	await wait(0.5)
	var stolen := false
	for i in 6:
		l.mode = Lurker.Mode.PATROL
		l._odds = 1.0
		me().yaw = 0.0
		me().pitch = -0.02
		await cast_to(0.93, 30.0)
		if not await until(func() -> bool: return me().line == Player.Line.BITE, 60.0):
			continue
		await tap("reel")
		# Never reels, so it always has time.
		await until(func() -> bool: return me().angler.state != Angler.State.FIGHT, 40.0)
		if l.mode == Lurker.Mode.LEAVE:
			stolen = true
			break
	check(stolen, "it takes a fish off the line")
	# Try both an open head start and a fish hooked right under its nose.
	var robbed := 0
	var landed := 0
	var tried := 0
	for i in 12:
		tried += 1
		var close := i % 2 == 1
		Save.glow_bait = 9
		me().angler.want_glow = close
		l.mode = Lurker.Mode.PATROL
		l._odds = 1.0
		me().yaw = 0.0
		me().pitch = -0.02
		var place_lurker := func(_peer: int, id: int, _depth: float) -> void:
			var f: Shoal.Fish = world.shoal.fish.get(id)
			if f != null and l.mode == Lurker.Mode.STALK_FISH and l._target_fish == id:
				l.head = f.pos + (Vector3(0.3, -3.2, -0.6) if close else Vector3(46.0, -7.0, -16.0))
				if close:
					l._delay = 0.30
		world.shoal.fish_hooked.connect(place_lurker)
		await cast_to(0.93, 46.0 if close else 30.0)
		var r := await fish_once(60.0)
		world.shoal.fish_hooked.disconnect(place_lurker)
		print("  trench race %s: %s" % ["near" if close else "far", r])
		robbed += int(r == "stolen")
		landed += int(r == "caught")
		if landed >= 4 and robbed >= 3:
			break
	print("trench race: %d landed anyway, %d stolen, of %d" % [landed, robbed, tried])
	me().angler.want_glow = false
	check(landed >= 4 and robbed >= 3, "the race for the fish can go either way")
	# Hunts a diver.
	l._leave(0.0)
	await wait(0.2)
	l._calm = 0.0
	l.mode = Lurker.Mode.PATROL
	Save.tank_level = 2
	me().oxygen = 140.0
	me().teleport(Vector3(0, -40, -100))
	l.head = Vector3(12, -44, -100)
	var warned := await until(func() -> bool: return l.mode == Lurker.Mode.WARN, 5.0)
	var bitten := await until(func() -> bool: return me().frozen, 15.0)
	check(warned and bitten, "warns, then bites a diver who stays")
	await until(func() -> bool: return not me().frozen and me().is_on_floor(), 15.0)
	# Running straight away.
	var escaped := 0
	for i in 12:
		var deep := i % 2 == 1
		Save.food = 100.0
		Save.drink = 100.0
		l._calm = 0.0
		l.mode = Lurker.Mode.PATROL
		me().oxygen = 140.0
		me().teleport(Vector3(0, -55, -100) if deep else Vector3(0, -38, -88))
		l.head = me().global_position + Vector3(13, -4, -4)
		await until(func() -> bool: return l.mode == Lurker.Mode.WARN, 5.0)
		await wait(0.6)
		press("sprint")
		await swim_to(Vector3(0, -1, -66), 4.0, 25.0)
		press("sprint", false)
		escaped += int(not me().frozen)
		print('  run from %d m: %s' % [55 if deep else 38, 'bitten' if me().frozen else 'away'])
		await until(func() -> bool: return not me().frozen, 15.0)
	print("swimming away at the roar: escaped %d of 12" % escaped)
	check(escaped >= 6, "you can get away if you go at once")


func _friend() -> void:
	## By default it comes to say hello, and its bubbles are air.
	var l := world.lurker
	l.reset()
	l._calm = 0.0
	me().teleport(Vector3(0, -40, -100))
	me().oxygen = 20.0
	l.head = Vector3(14, -44, -100)
	check(await until(func() -> bool: return l.mode == Lurker.Mode.VISIT, 5.0), "the big one comes over to visit")
	await wait(12.0)
	check(not me().frozen and me().oxygen > 12.0, "and you can breathe next to it (air %.0f)" % me().oxygen)
	l._leave(0.0)
	await wait(0.5)
