extends "res://tests/base.gd"
## Save and co-op regressions. Run with tools/test.sh fixes.

const PROFILE_PORT := 24683


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	Settings.now.updates = 2
	await start()
	b = world.base
	if not role.is_empty():
		await _window_close(role)
		finish()
		return
	var berries := Mods.read("res://examples/mods/strawberry_bay")
	var cookies := Mods.read("res://examples/mods/cookies")
	_fish_save(berries)
	Net.play_solo()
	open_test_ideas()
	Net.set_rule("free_building", true)
	b.set_physics_process(false)
	world.lurker.set_physics_process(false)
	_jobs(berries, cookies)
	_fish_payments()
	_beds()
	_shoal_snapshot()
	_castle()
	_basket(berries)
	_build_refunds()
	_cable_refunds()
	_chat_names()
	_unanswered_payments()
	_resume_rules()
	_web_join()
	_first_steps()
	_further_steps()
	_shop_day()
	_bay_records()
	await _lens_reach()
	finish()


func _fish_save(berries: Dictionary) -> void:
	Mods.use([berries])
	var kind := FishDB.ids().find("berry_bream")
	Save.add_fish(kind, 1.25)
	Save.add_fish(0, 0.2)
	Save.give({"strawberry": 3})
	Save.strangers["strawberry"] = 2
	Save.store(false)
	Mods.use([])
	Save.load_file()
	check(Save.bag.size() == 1 and Save.log_book.size() == 1, "only known species are available before mods load")
	Save.store(false)
	Save.load_file()
	Mods.use([berries])
	check(Save.bag.size() == 2 and Save.bag.any(func(f: Dictionary) -> bool: return f.species == kind and f.weight == 1.25), "Berry Bream survives a restart and a save without its mod")
	check(Save.log_book.get(str(kind), {}).get("best", 0.0) == 1.25, "Berry Bream catch log comes back too")
	check(Save.count("strawberry") == 5 and not Save.strangers.has("strawberry"), "saved strawberries return to the pack with the mod")
	Mods.use([])


func _piece(kind: String, data: Dictionary) -> Base.Piece:
	var at := Vector3(0, Scenery.DECK, -50)
	me().teleport(at + Vector3(0, 0.2, 1))
	var id := b._next_id
	b._add(id, kind, Vector3i.ZERO, 0, at, 0.0, data, false)
	return b.pieces[id]


func _jobs(berries: Dictionary, cookies: Dictionary) -> void:
	Mods.use([cookies])
	var fire := _piece("campfire", {})
	var cookie := recipe("campfire", "cookie")
	Save.give({"pumpkin": 1})
	check(b.queue_up(fire.id, cookie, 1).is_empty() and Save.count("pumpkin") == 0, "paid for one cookie")
	var saved := b.save_state().duplicate(true)
	check(saved[0][6].queue[0] is String, "paid jobs are saved by recipe ID")
	Mods.use([])
	b.load_state(saved.duplicate(true))
	fire = b.pieces[fire.id]
	b._advance(fire, 20.0)
	check(fire.data.queue.size() == 1 and fire.data.left == 8.0, "missing cookie waits with its time intact")
	Mods.use([berries])
	b.load_state(saved.duplicate(true))
	fire = b.pieces[fire.id]
	b._advance(fire, 20.0)
	check(fire.data.queue.size() == 1 and fire.data.get("out", {}).is_empty(), "Strawberry Bay cannot turn a paid cookie into cake")
	var waiting := b.save_state().duplicate(true)
	Mods.use([berries, cookies])
	b.load_state(waiting)
	fire = b.pieces[fire.id]
	b._advance(fire, 20.0)
	check(fire.data.get("out", {}).get("cookie", 0) == 1, "cookie finishes once its mod returns in a different order")
	var grilled := recipe("campfire", "grilled_fish")
	b.load_state([[fire.id, fire.kind, fire.cell, fire.dir, fire.pos, fire.yaw, {"queue": [float(grilled)], "left": 1.0}]])
	fire = b.pieces[fire.id]
	b._advance(fire, 2.0)
	check(fire.data.get("out", {}).get("grilled_fish", 0) == 1, "old numeric jobs still finish")

	Mods.use([])
	b.load_state([[fire.id, fire.kind, fire.cell, fire.dir, fire.pos, fire.yaw, {"queue": [cookie], "left": 1.0}]])
	fire = b.pieces[fire.id]
	b._advance(fire, 2.0)
	check(fire.data.queue.size() == 1, "an old index outside today's recipe list survives a save")
	var old := b.save_state().duplicate(true)
	Mods.use([cookies])
	b.load_state(old)
	fire = b.pieces[fire.id]
	b._advance(fire, 2.0)
	check(fire.data.get("out", {}).get("cookie", 0) == 1, "an old index resolves when today's order has its recipe again")
	b.reset()
	Mods.use([])


func _fish_payments() -> void:
	var fire := _piece("campfire", {})
	var grilled := recipe("campfire", "grilled_fish")
	var catch_record := {"species": 1, "weight": 1.037, "value": 123, "mark": "my catch"}
	Save.bag = [catch_record]
	var fill := func() -> void:
		var full: Array = []
		full.resize(Base.QUEUE)
		full.fill(grilled)
		fire.data["queue"] = full
		fire.data["left"] = 6.0
	Save.changed.connect(fill, CONNECT_ONE_SHOT)
	b.queue_up(fire.id, grilled, 1)
	check(Save.bag == [catch_record] and not Save.pack.has("fish:any") and not Save.strangers.has("fish:any"), "a full campfire returns the exact fish")

	Save.bag = [catch_record]
	var tank := _piece("aquarium", Cute.fresh_tank())
	var panels: Panels = main.hud.panels
	panels.open("aquarium", tank.id)
	var add := _buttons(panels, "Add")[0]
	Save.changed.connect(func() -> void: b._remove(tank.id), CONNECT_ONE_SHOT)
	add.pressed.emit()
	check(Save.bag == [catch_record], "a demolished aquarium returns the exact fish")
	panels.close()

	var board := _piece("trophy", {"species": -1})
	Save.changed.connect(func() -> void: b._remove(board.id), CONNECT_ONE_SHOT)
	b.display_fish(board.id, "show", catch_record)
	check(Save.bag == [catch_record], "a demolished trophy board returns the exact fish")

	Save.bag.clear()
	var stocked := Cute.fresh_tank()
	stocked.fish = [{"species": 0, "weight": 0.2}, {"species": 0, "weight": 0.2}]
	tank = _piece("aquarium", stocked)
	panels.open("aquarium", tank.id)
	var take := _buttons(panels, "Take")[0]
	take.pressed.emit()
	take.pressed.emit()
	check(tank.data.fish.size() == 1 and Save.bag.size() == 1, "two takes from one aquarium row return only one fish, even with identical catches")
	panels.close()


func _buttons(panel: Control, title: String) -> Array[Button]:
	var found: Array[Button] = []
	for node: Node in panel.find_children("*", "Button", true, false):
		if node.text == title:
			found.append(node)
	return found


func _beds() -> void:
	var first := _piece("bed", {})
	var second := _piece("bed", {})
	second.pos.x += 2.0
	b.ask(first.id, "sleep")
	b.ask(second.id, "sleep")
	check(not first.data.has("who") and world._spawn_point(me().id).x == second.pos.x, "claiming another bed moves the respawn")

	Net.roster[2] = {"name": "Awake", "color": 0}
	world._sync_players()
	Clock.now = Clock.DAY * 0.8
	me().asleep = true
	b.ask(second.id, "sleep", {"nap": true})
	Net.roster.erase(2)
	world._sync_players()
	check(not me().asleep and not Clock.is_night(), "sleep ends when the last awake player leaves")

	Net.roster[2] = {"name": "Awake", "color": 0}
	world._sync_players()
	world.clock._set_now((Clock.day() - 0.1) * Clock.DAY)
	me().asleep = true
	b.ask(second.id, "sleep", {"nap": true})
	world.clock._set_now(Clock.day() * Clock.DAY)
	check(not me().asleep and b.sleepers.is_empty(), "natural dawn wakes sleepers with someone still awake")
	Net.roster.erase(2)
	world._sync_players()


func _shoal_snapshot() -> void:
	var shoal := world.shoal
	var fish := Shoal.Fish.new()
	fish.id = 60000
	fish.pos = Vector3(-469, -152, -390)
	shoal.fish[fish.id] = fish
	shoal._spawn(fish.id, 0, 0.2, Vector3.ZERO)
	shoal._send_snapshot()
	check(shoal.views[fish.id].target.distance_to(fish.pos) < 0.02, "shoal snapshots reach The Well and the map edge")
	shoal.fish.erase(fish.id)
	shoal._remove(fish.id)


func _castle() -> void:
	var at := Vector3(0, Scenery.DECK, -54)
	var stairs := Cute.bit(4, 3, true)
	check(b.build("castle", Vector3i.ZERO, stairs, at, 0.0).is_empty(), "placed the first castle piece")
	var castle: Base.Piece = b.pieces.values()[-1]
	check(castle.data.get("bits", {}).get(Vector3i.ZERO) == stairs and castle.dir == 0, "first castle piece keeps its stairs, turn and flip")


func _unanswered_payments() -> void:
	Save.money = 0
	Save.pack = {}
	world._idea_payments["test"] = 80
	world.shipyard._pending[1] = {"plank": 14}
	Net.leave()
	Save.load_file()
	check(Save.money == 80, "unanswered idea payment is refunded before the pack is saved")
	check(Save.count("plank") == 14, "unanswered Walnut payment is refunded before the pack is saved")


func _basket(berries: Dictionary) -> void:
	var yard := world.shipyard
	var info := {"id": 1, "at": Vector3(0, 0, -70), "yaw": 0.0, "items": {"plank": 4, "strawberry": 5}}
	yard.load_state([info])
	var ship: Ship = yard.ships[1]
	check(ship.items.get("plank", 0) == 4 and not ship.items.has("strawberry"), "the Walnut shows ordinary cargo while a mod is off")
	var saved := yard.save_state()
	Mods.use([berries])
	yard.load_state(saved)
	ship = yard.ships[1]
	check(ship.items == info.items, "the Walnut recovers unavailable cargo when its mod returns")
	yard.reset()
	Mods.use([])


func _build_refunds() -> void:
	b.reset()
	var at := Vector3(0, Scenery.DECK, -50)
	me().teleport(at + Vector3(0, 0.2, 1.5))
	Net.set_rule("free_building", false)
	stock({"wood": 20})
	check(b.build("workbench", Vector3i.ZERO, 0, at, 0.0).is_empty() and Save.count("wood") < 20, "paid wood for a workbench")
	var paid: Base.Piece = b.pieces.values()[-1]
	Net.set_rule("free_building", true)
	b.take_down(paid.id)
	check(Save.count("wood") == 20, "Free Building does not erase the workbench's paid wood")
	stock({"wood": 20})
	b.build("workbench", Vector3i.ZERO, 0, at, 0.0)
	var free: Base.Piece = b.pieces.values()[-1]
	Net.set_rule("free_building", false)
	b.take_down(free.id)
	check(Save.count("wood") == 20, "a workbench built for free gives back no wood")


func _cable_refunds() -> void:
	open_test_ideas()
	var first := _piece("wire_post", {"build_cost": {}})
	var last := _piece("wire_post", {"build_cost": {}})
	last.pos.x += 3.0
	var cost := Pieces.cost_of("power_cable", 0)
	stock(cost)
	check(b.power.connect_ends(first.id, last.id).is_empty() and Save.pack.is_empty(), "paid for a spark cable")
	Net.set_rule("free_building", true)
	b.take_down(last.id)
	check(Save.pack == cost, "tearing down a wired post returns the cable's paid materials")
	Net.set_rule("free_building", false)


func _chat_names() -> void:
	Net.roster[1].name = "Test Angler"
	Net.roster[2] = {"name": "Alice", "color": 0}
	Net.roster[3] = {"name": "Alice 2", "color": 0}
	world._sync_players()
	world.players[2].position = Vector3(10, 5, -20)
	world.players[3].position = Vector3(30, 5, -20)
	Chat.say('/tp "Test Angler" "Alice 2"')
	check(me().position.x == 30.0, "quoted teleport finds the player with a space in their name")
	Chat.say("/tp 1 Alice 2")
	check(me().position.x == 30.0, "ambiguous teleport leaves the player in place")
	Save.pack = {}
	Chat.say('/give "Test Angler" plank 3')
	check(Save.count("plank") == 3, "quoted give finds the player with a space in their name")
	Net.roster.erase(2)
	Net.roster.erase(3)
	world._sync_players()


func _resume_rules() -> void:
	Save.world_slot = 1
	Save.last_played = {"how": "alone", "slot": 1}
	var menu: Menu = main.menu
	menu._play()
	var before := menu._last_place()
	_buttons(menu._root, "Rules")[1].pressed.emit()
	check(not before.is_empty() and Save.world_slot == 1 and menu._last_place() == before, "viewing World 2's Rules keeps Resume on World 1")
	var found := false
	for label: Label in menu._root.find_children("*", "Label", true, false):
		if label.text.contains('For everyone in "World 2"'):
			found = true
	check(found, "the Rules page still edits World 2")


func _web_join() -> void:
	var house := TCPServer.new()
	check(house.listen(PROFILE_PORT, "127.0.0.1") == OK, "opened a local listener for a slow web join")
	check(Net.join("ws://127.0.0.1:%d/play" % PROFILE_PORT).is_empty() and Net._door != null, "web join is pending")
	Net.play_solo()
	check(Net.active and Net._door == null, "starting solo cancels the pending web join")
	Net.leave()
	house.stop()


func _window_close(role: String) -> void:
	var ready := Save.path.get_base_dir().path_join("display_race")
	if role == "profile_host":
		Net.profile_folder = Save.path.get_base_dir()
		check(Net.host({"port": PROFILE_PORT, "keep_packs": "server"}) == "", "host opens with server-kept packs")
		var queue: Array = []
		queue.resize(Base.QUEUE - 1)
		var grilled := recipe("campfire", "grilled_fish")
		queue.fill(StationJobs.id_of(Items.RECIPES[grilled]))
		var fire := _piece("campfire", {"queue": queue, "left": 60.0})
		var empty := _piece("aquarium", Cute.fresh_tank())
		var stocked := Cute.fresh_tank()
		stocked.fish = [{"species": 0, "weight": 0.2}, {"species": 0, "weight": 0.2}]
		var tank := _piece("aquarium", stocked)
		if not await until(func() -> bool: return Net.people.size() == 1, 20.0):
			check(false, "guest joins the server")
			return
		var peer: int = Net.people.keys()[0]
		var token: String = Net.people[peer].token
		if not await until(func() -> bool: return b.power._near(peer, fire, 5.0), 20.0):
			check(false, "guest approaches the displays")
			return
		# The host has processed the other player's actions. The guest still sees the old state.
		fire.data.queue.append(fire.data.queue[0])
		b._remove(empty.id)
		tank.data.fish.pop_front()
		FileAccess.open(ready, FileAccess.WRITE).store_string("ready")
		check(await until(func() -> bool: return Net.people.is_empty(), 20.0), "guest closes and disconnects")
		check(fire.data.queue.size() == Base.QUEUE and tank.data.fish.size() == 1, "host keeps the full queue and the other aquarium fish")
		var saved: Variant = Net._read_profile(token)
		check(saved is Dictionary and saved.bag.size() == 1 and saved.bag[0].weight == 1.25, "the host writes the latest catch before window close")
	else:
		await wait(0.5)
		check(Net.join("127.0.0.1:%d" % PROFILE_PORT).is_empty(), "guest starts the join")
		if not await until(func() -> bool: return Net.active and Save.guest, 20.0):
			check(false, "guest got a borrowed pack")
			return
		if not await until(func() -> bool: return b.pieces.has(3), 20.0):
			check(false, "guest sees the workshop and tanks")
			return
		me().teleport(Vector3(0, Scenery.DECK + 0.3, -48.5))
		if not await until(func() -> bool: return FileAccess.file_exists(ready), 20.0):
			check(false, "host processed the competing actions")
			return
		await _guest_fish_orders()
		Save.bag.clear()
		Save.add_fish(0, 1.25)
		print("PASS  caught a fish and requested window close before the next upload")
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
		await wait(0.8)
		check(false, "window close should finish after saving the profile")


func _guest_fish_orders() -> void:
	var grilled := recipe("campfire", "grilled_fish")
	var cook := {"species": 0, "weight": 0.357, "value": 10}
	var show := {"species": 1, "weight": 1.123, "value": 50}
	Save.bag = [cook, show]
	var replies: Array[String] = []
	b.said.connect(func(line: String) -> void: replies.append(line))
	check(b.queue_up(1, grilled, 1).is_empty(), "guest pays for the last visible campfire slot")
	b.display_fish(2, "fish_in", show)
	b.ask(3, "fish_out", {"fish_id": b.pieces[3].data.fish[0].id})
	check(await until(func() -> bool: return replies.size() >= 3, 5.0), "host replies to all three stale requests")
	check(replies.has("It can't take any more") and Save.bag.has(cook), "the network refund returns the exact cooking fish")
	check(replies.has("It's gone") and Save.bag.has(show), "the network refund returns the exact display fish")
	check(replies.has("That fish is gone") and Save.bag.size() == 2, "the stale row never takes the other fish")


## The first-hour steps read only what a save already has, and a tip outranks a place name.
func _first_steps() -> void:
	var kept := [Save.log_book.duplicate(true), Save.tally.duplicate(true), Save.tools.duplicate(), Ideas.bought.duplicate(), world.goal.have.duplicate(), world.base.save_state()]
	var hud: Hud = main.hud
	Save.log_book = {}
	Save.tally.erase("sold")
	Save.tools = ["rod"]
	Ideas.bought = {}
	world.goal.have = [false, false, false, false]
	world.base.load_state([])
	check(FirstSteps.current(world) == 0, "someone new starts at the first step")
	Save.log_book = {"0": {"count": 1, "best": 0.4}}
	check(FirstSteps.current(world) == 1, "a fish in the log moves on to selling")
	Save.log_book = {}
	Save.tools = ["rod", "hammer"]
	check(FirstSteps.current(world) == 3, "an older save with a hammer skips the steps before it")
	Ideas.bought = {"windows": true}
	check(FirstSteps.current(world) == 5, "a world with ideas bought is past the first steps, so the further ones start before any lens piece")
	check(not FurtherSteps.done(world, "lens"), "the first lens piece is a further step")
	world.goal.have = [true, false, false, false]
	check(FirstSteps.current(world) == FirstSteps.STEPS.size(), "a lens piece found means no more first steps")
	check(FurtherSteps.done(world, "lens"), "and ticks the further one")
	var col := VBoxContainer.new()
	FirstSteps.fill(col, world)
	check(col.get_child_count() > 0 and col.get_child(0) is Label and (col.get_child(0) as Label).text.begins_with("What's next") and col.get_child_count() == 4, "once the first steps are done, the Lighthouse window says what's next, three things")
	col.free()
	check(FirstSteps.tip(0).contains(Controls.key("reel")), "the casting tip names the player's own key")
	hud.tip("Hold to cast", 5.0)
	world.zone_entered.emit("Kelp Shelf")
	check(hud._note.text == "Hold to cast", "a place name waits while a tip is up")
	hud.drop_tip("Hold to cast")
	check(hud._note_left <= 0.4, "a tip for a step just done fades away")
	hud.note("", 0.0)
	Save.log_book = kept[0]
	Save.tally = kept[1]
	Save.tools = kept[2]
	Ideas.bought = kept[3]
	world.goal.have = kept[4]
	world.base.load_state(kept[5])


func _further_steps() -> void:
	var kept := [Save.line_level, Save.log_book.duplicate(true), Save.tally.duplicate(true), Save.contest_ribbons.duplicate(true), world.goal.have.duplicate(), world.goal.burning]
	world.goal.have = [true, false, false, false]
	Save.line_level = 0
	Save.tally.erase("friend")
	Save.tally.erase("ribbons")
	Save.contest_ribbons = {}
	Save.log_book = {}
	world.goal.have = [false, false, false, false]
	check(_next_up() == ["cafe", "lens", "line"], "after the first steps: a restaurant, a lens piece and a longer line (%s)" % [_next_up()])
	Save.line_level = 1
	check(FurtherSteps.done(world, "line") and _next_up() == ["cafe", "lens", "helper"], "with the longer line, the crab takes its place (%s)" % [_next_up()])
	var served := Save.cafe_served
	Save.cafe_served = 1
	check(_next_up() == ["kinds", "lens", "helper"], "with a guest fed, the next one is about the kitchen again (%s)" % [_next_up()])
	world.goal.have = [true, false, false, false]
	check(_next_up() == ["kinds", "lens2", "helper"], "with a lens piece back, the next one is about the lens again (%s)" % [_next_up()])
	world.goal.have = [true, true, true, true]
	world.goal.burning = true
	check(_next_up().size() == 3 and FurtherSteps.done(world, "lens2"), "with the lamp burning there are still three (%s)" % [_next_up()])
	world.goal.burning = false
	world.goal.have = [true, false, false, false]
	Save.cafe_served = served
	for i in FurtherSteps.KINDS:
		Save.log_book[str(i)] = {"count": 1, "best": 1.0}
	check(FurtherSteps.done(world, "kinds"), "eight kinds in the log tick the kinds step")
	check(not FurtherSteps.done(world, "ribbon"), "no ribbon yet")
	Save.contest_ribbons = {"ribbon_gold": ["Day 3\nBiggest fish"]}
	check(FurtherSteps.done(world, "ribbon"), "a ribbon in the pack ticks the ribbon step")
	Save.contest_ribbons = {}
	Save.tally["ribbons"] = 1.0
	check(FurtherSteps.done(world, "ribbon"), "a ribbon already hung up still counts")
	world.goal.have = [true, true, false, false]
	check(FurtherSteps.done(world, "lens2") and not FurtherSteps.done(world, "lamp"), "two pieces back tick the lens step but not the lamp")
	var pieces := world.base.save_state()
	var near := Scenery.SPAWN + Vector3(4, 0, 4)
	near.y = world.terrain.height(near.x, near.z)
	var kiln := [9001, "kiln", Vector3i.ZERO, 0, near, 0.0, {}]
	world.base.load_state([kiln])
	world.base.power.rebuild()
	check(not FurtherSteps.done(world, "sparks"), "a kiln with nothing to give it sparks doesn't count")
	world.base.load_state([kiln, [9002, "spark_jar", Vector3i.ZERO, 0, near + Vector3(2, 0, 0), 0.0, {"sparks": 40.0}]])
	world.base.power.rebuild()
	check(FurtherSteps.done(world, "sparks"), "a kiln beside a spark jar ticks Run a machine on sparks")
	world.base.load_state([[9003, SparkMill.KIND, Vector3i.ZERO, 0, near, 0.0, {}], [9004, "hand_crank", Vector3i.ZERO, 0, near + Vector3(1.5, 0, 0), 0.0, {}]])
	world.base.power.rebuild()
	check(FurtherSteps.done(world, "sparks"), "so does a spark mill beside a crank")
	world.base.load_state(pieces)
	for i in FurtherSteps.STEPS.size():
		var words := FurtherSteps.tip(i)
		check(not words.contains("{") and not words.contains("!"), "further tip %d has its keys filled in and stays calm" % i)
	var later := VBoxContainer.new()
	FurtherSteps._still_out_there(later)
	check(later.get_child_count() >= 2 or Save.trophies.size() == Wardrobe.TROPHIES.size(), "with the list done, the window names achievements still to win")
	later.free()
	var font := UiKit.FONT
	for step: Dictionary in FurtherSteps.STEPS:
		check(font.get_string_size(step.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x < 380.0, "%s fits its column" % step.name)
	Save.line_level = kept[0]
	Save.log_book = kept[1]
	Save.tally = kept[2]
	Save.contest_ribbons = kept[3]
	world.goal.have = kept[4]
	world.goal.burning = kept[5]


func _next_up() -> Array:
	return FurtherSteps.next(world).map(func(i: int) -> String: return FurtherSteps.STEPS[i].id)


func _shop_day() -> void:
	var kept := [Save.bag.duplicate(true), Save.money, Save.tally.duplicate(true), world.goal.burning, Clock.now]
	var seen := {}
	for day in range(1, 29):
		var want := ShopDay.wanted(world, day)
		check(want >= 0 and ShopDay.lives_here(world, want), "day %d has a fish the shop wants that lives here" % day)
		seen[want] = true
	check(seen.size() >= 8, "the shop asks for many kinds over four seasons")
	check(ShopDay.wanted(world, 22) == ShopDay.wanted(world, 22) and ShopDay.wanted(world, 1) != ShopDay.wanted(world, 2), "the wish follows the day and changes from day to day")
	var star := FishDB.ids().find(FestivalLooks.STAR_FISH_ID)
	check(star < 0 or ShopDay.wanted(world, 25) == star, "on the star festival the shop wants star minnows")
	Clock.now = Clock.DAY * 4.5
	var want := ShopDay.wanted(world)
	var other := 0 if want != 0 else 1
	world.goal.burning = false
	Save.bag = [{"species": want, "weight": 1.0, "value": 20}, {"species": other, "weight": 1.0, "value": 10}]
	check(ShopDay.extra(world, Save.bag) == 10, "the wanted kind sells for half again, the rest as usual")
	world.goal.burning = true
	check(ShopDay.extra(world, Save.bag) == 13, "with the light burning, every fish fetches a tenth more on top")
	check(ShopDay.extra(world, [{"species": "x"}, 7, {"value": -5}]) == 0, "odd bag entries add nothing")
	Save.money = 0
	Save.tally.erase("sold")
	var got := Save.sell_all(ShopDay.extra(world, Save.bag))
	check(got == 43 and Save.money == 43 and Save.bag.is_empty() and float(Save.tally.sold) == 43.0, "selling pays the extra and counts it as earned")
	check(Save.sell_all(50) == 0 and Save.money == 43, "an empty box earns nothing, whatever the extra")
	var cave := FishDB.ids().find("blind_loach")
	check(FishNotes.where(world, cave).begins_with("Only in the caves"), "the log sends cave fish hunters to the caves")
	var isle := FishDB.ids().find("seam_fin")
	check(isle < 0 or FishNotes.where(world, isle).begins_with("In the shallows by"), "island fish are found by an island")
	check(FishNotes.uses(FishDB.ids().find("grumpfish"))[0].begins_with("Cooks into Grumpfish hash"), "the log says what a grumpfish cooks into")
	check(FishNotes.kinds_text().ends_with("of %d kinds" % FishDB.LIST.size()), "the log counts every kind")
	Save.bag = kept[0]
	Save.money = kept[1]
	Save.tally = kept[2]
	world.goal.burning = kept[3]
	Clock.now = kept[4]


func _lens_reach() -> void:
	Net.play_solo()
	await until(func() -> bool: return world.me != null, 10.0)
	check(world.me != null, "a solo world to walk about in")
	if world.me == null:
		return
	var g := world.goal
	var kept := [g.have.duplicate(), g.burning, me().global_position]
	g._apply([false, false, false, false], false)
	me().teleport(Vector3(0, 3, -20))
	g.request_lens(0)
	check(not g.have[0], "a lens piece out of reach can't be taken")
	me().teleport(g._nodes[0].position + Vector3(0, -0.5, 1.5))
	g.request_lens(0)
	check(g.have[0], "a lens piece within reach comes back")
	g._apply([true, true, true, true], false)
	g.request_light()
	check(not g.burning, "the lamp is lit at the lighthouse, not from anywhere")
	me().teleport(world.scenery.light_door + Vector3(0, 0.5, 1.0))
	g.request_light()
	check(g.burning, "at the lighthouse with four pieces, the lamp lights")
	g._apply(kept[0], kept[1])
	me().teleport(kept[2])
	Net.leave()


func _bay_records() -> void:
	var c := world.contest
	var kept := c.records.duplicate(true)
	c.records = {}
	var grump := FishDB.ids().find("grumpfish")
	c.record(1, grump, 3.5, 12.0, 8.0, 0, 0.3, FishingContest.day_at())
	check(float(c.records.grumpfish.kg) == 3.5, "the first grumpfish sets the bay record")
	c.record(1, grump, 2.0, 12.0, 8.0, 0, 0.3, FishingContest.day_at())
	check(float(c.records.grumpfish.kg) == 3.5, "a lighter one leaves it")
	c.record(1, grump, 5.25, 12.0, 8.0, 0, 0.3, FishingContest.day_at())
	check(float(c.records.grumpfish.kg) == 5.25, "a heavier one takes it")
	var saved := c.save_state()
	c.records = {}
	c.load_state(saved)
	check(float(c.records.get("grumpfish", {}).get("kg", 0)) == 5.25, "bay records are kept with the world")
	check(FishingContest.tidy_records({"grumpfish": {"name": 4, "kg": 2}, "x": {"name": "Bo", "kg": INF}, "eel": {"name": "Bo", "kg": 3}}).keys() == ["eel"], "odd records are dropped on load")
	c.records = kept
