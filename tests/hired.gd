extends Bot
## Hired hands: asked at a chest, paid ahead, out all day, asleep in a bunk at night.
## Alone (a whole day and a night), then a host and a guest who hires: tools/test.sh hired [--solo]

const Fixture := preload("res://tests/neighbour_fixture.gd")

var _role := "solo"
var _sync := ""
var _part := ""
var h: Hired
var n: Neighbours
var _said: Array[String] = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
		if arg.begins_with("--part="):
			_part = arg.trim_prefix("--part=")
	Engine.max_fps = 0 if _role == "solo" else 90
	await start()
	n = world.neighbours
	h = world.hired
	n.notice.connect(func(words: String) -> void: _said.append(words))
	Settings.now.pause = 0
	world.lurker.set_physics_process(false)
	if _role == "guest":
		await _guest()
	else:
		await _host()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _write(what: String, words: String) -> void:
	var f := FileAccess.open(_sync.path_join(what), FileAccess.WRITE)
	f.store_string(words)


func _read(what: String, seconds := 60.0) -> String:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)
	await wait(0.1)
	return FileAccess.get_file_as_string(_sync.path_join(what))


func _chest(id: int) -> Base.Piece:
	return world.base.pieces[id]


func _host() -> void:
	Save.world_rules[0] = {"rain": 0, "free_building": true, "hunger": 0.0, "thirst": 0.0}
	if _role == "solo":
		Net.play_solo()
	else:
		Net.profile_folder = _sync.path_join("packs")
		DirAccess.make_dir_recursive_absolute(Net.profile_folder)
		var port := coop_port(18996)
		check(Net.host({"port": port, "keep_packs": "server"}).is_empty(), "host opened")
		_write("port", str(port))
	var f := Fixture.new()
	var rooms := [f.room(Vector3i(2, 0, -14), 2), f.room(Vector3i(-2, 0, -14), 0), f.room(Vector3i(2, 0, -11), 2)]
	for z in range(-15, -9):
		for x in [-1, 0, 1]:
			f.put("floor", Vector3i(x, 0, z))
	var box := f.prop("chest", Vector3(-1.2, 1.3, -30.2), PI / 2, {"items": {}})
	var other := f.prop("chest", Vector3(-1.2, 1.3, -32.6), PI / 2, {"items": {}})
	var bunk := f.prop(HiredData.BUNK, Vector3(-2.7, 1.3, -36.2), 0.0)
	Clock.now = Clock.DAY * 1.05
	world.base.load_state(f.rows)
	n.rooms.index()
	await wait(0.3)
	var ids: Array = []
	for r: Dictionary in rooms:
		var who: String = n.offers(r.mat)[0]
		n._arrive(r.mat, who, n._around(world.base.pieces[r.mat], true))
		ids.append(r.mat)
		# Here already.
		n.homes[r.mat].phase = ""
		n._set_plan(r.mat, NeighbourPose.still(n.walk.stand(NeighbourRoom.cell_at(world.base.pieces[r.mat].pos)), NeighbourPose.WAIT))
	if _role == "host":
		show_home()
		await _with_guest(box, ids)
		return
	me().teleport(Vector3(0, 1.5, -33))
	await wait(0.2)
	if not _part in ["swim", "fish"]:
		await _asking(box, other, ids)
	if _part in ["", "day"]:
		await _day(box, other, bunk, ids)
	if _part in ["", "later"]:
		await _saves(box, ids)
	if _part in ["", "fish"]:
		await _fishing(box, ids)
	if _part in ["", "swim"]:
		await _by_swimming()


func _asking(box: int, other: int, ids: Array) -> void:
	Save.money = 800
	check(h.free_hands(_chest(box)).size() == 3, "all three have time")
	h.ask(box, "hire", {"want": ["wood", "stone", "sand", "crystal", "gold"], "home": ids[0], "pay": 0})
	var row := func() -> Dictionary: return HiredData.row_of(_chest(box))
	check(row.call().want == ["wood", "stone", "sand"], "three sorts at most, and only what there is")
	await wait(0.6)
	check(row.call().why == "pay" and not h.busy(ids[0]), "nobody starts before they're paid")
	check(HiredData.words(_chest(box)).contains("waits to be paid"), "and the chest says so: %s" % HiredData.words(_chest(box)).strip_edges())
	h.ask(box, "pay", {"pay": 120})
	check(Save.money == 680 and int(row.call().pay) == 120, "three days paid ahead")
	h.ask(other, "hire", {"want": ["copper_ore"], "home": ids[0], "pay": 80})
	check(Save.money == 680 and not _chest(other).data.has("hired"), "one chest each, and the money comes back: %s" % [_said])
	h.ask(other, "hire", {"want": ["copper_ore"], "home": ids[1], "pay": 160})
	check(Save.money == 520 and int(_chest(other).data.hired.home) == int(ids[1]), "the second chest has somebody else")
	h.ask(other, "pay", {"pay": 1000})
	check(Save.money == 520, "nobody pays what they don't have")
	check(h.free_hands(_chest(box)).size() == 2 and int(ids[2]) in h.free_hands(_chest(box)), "the third is still free")
	await until(func() -> bool: return h.busy(ids[0]) and h.busy(ids[1]), 40.0)      # they say hello first
	check(h.busy(ids[0]) and h.busy(ids[1]) and int(row.call().pay) == 80, "both set off, and today's wage is out of the tin")
	h.ask(box, "want", {"want": ["crystal"]})
	check(int(row.call().pay) == 40 and row.call().want == ["crystal"], "crystal costs more from today on")
	h.ask(box, "want", {"want": ["wood", "stone", "sand"]})
	h.ask(box, "want", {"want": ["crystal"]})
	check(int(row.call().pay) == 40, "and only once a day")
	h.ask(box, "want", {"want": ["wood", "stone", "sand"]})
	check(world.cafe.staff.hire(1, 0, ids[0], "cafe_tray", {}).length() > 0, "the restaurant can't take them")
	# The window.
	main.hud.panels.open(HiredPage.KIND, box)
	await wait(0.2)
	check(main.hud.panels.kind == HiredPage.KIND, "the window opens")
	main.hud.panels.close()


func _day(box: int, other: int, bunk: int, ids: Array) -> void:
	var steps := {}
	var hidden := false
	var worst := 0.0
	var last := {}
	var stuck := {}
	var t := 0.0
	var home_at := {}
	while Clock.part() < 0.86 or Clock.day() < 2:
		await wait(0.25)
		t += 0.25
		for home: int in ids.slice(0, 2):
			var c: Dictionary = h.crew.get(home, {})
			if not c.is_empty():
				steps[c.step] = int(steps.get(c.step, 0)) + 1
			var plan: Dictionary = n.homes[home].plan
			hidden = hidden or plan.get("away", false)
			var at: Vector3 = NeighbourPose.read(plan).at
			if last.has(home) and not plan.get("away", false):
				worst = maxf(worst, at.distance_to(last[home]))
			last[home] = at
			if not c.is_empty() and home_at.get(home) == [c.step, at]:
				stuck[home] = maxf(float(stuck.get(home, 0.0)), t - float(c.get("_since", t)))
			else:
				home_at[home] = [c.get("step", ""), at]
				if not c.is_empty():
					c["_since"] = t
		if t > 900.0:
			break
	print("NOTE  steps %s, biggest step in 0.25 s %.2f m, longest still %s s" % [steps, worst, stuck])
	print("NOTE  chests %s and %s" % [_chest(box).data.items, _chest(other).data.items])
	var got: Dictionary = _chest(box).data.items
	check(int(got.get("wood", 0)) >= 12 and int(got.get("stone", 0)) >= 12 and int(got.get("sand", 0)) >= 12, "a day's wood, stone and sand is in the chest")
	var most := maxi(got.wood, maxi(got.stone, got.sand)) - mini(got.wood, mini(got.stone, got.sand))
	check(most <= 14, "about the same of each")
	check(int(_chest(other).data.items.get("copper_ore", 0)) >= 16, "and copper in the other")
	check(_chest(other).data.items.size() == 1, "nothing they weren't asked for")
	check(steps.has("hit") and steps.has("row") and steps.has("back") and hidden, "they work ashore, and row out for what's in the sea")
	check(worst < 2.5, "nobody jumps")
	for i in 2:
		var plan: Dictionary = n.homes[ids[i]].plan
		check(plan.job == NeighbourPose.SLEEP and int(plan.target) == bunk and not n.homes[ids[i]].get("out", false), "%s sleeps in the bunk bed" % n.homes[ids[i]].who)
	check(int(n.homes[ids[0]].plan.lie) != int(n.homes[ids[1]].plan.lie), "one above and one below")
	check(n.homes[ids[2]].get("out", false) or n.homes[ids[2]].phase in ["to_boat", "rowing_home"], "whoever has no job rows home as before")
	check(not h.busy(ids[0]) and not h.busy(ids[1]), "nobody works at night")


func _saves(box: int, ids: Array) -> void:
	# The next morning, after closing the game in the night.
	var pieces: Array = world.base.save_state()
	check(not pieces.is_empty() and _chest(box).data.has("hired"), "kept with the chest")
	Clock.now = Clock.DAY * 2.06
	await wait(8.0)
	check(h.busy(ids[0]) or n.homes[ids[0]].plan.job != NeighbourPose.SLEEP, "up in the morning")
	await wait(20.0)
	var row := func() -> Dictionary: return HiredData.row_of(_chest(box))
	check(row.call().why == "" and int(row.call().worked) == 3 and int(row.call().pay) == 0, "the second day is paid from the tin: %s" % [row.call()])
	# A full chest.
	_chest(box).data.items = {"wood": 100000}
	var ok := await until(func() -> bool: return row.call().why == "full", 240.0)
	check(ok, "a full chest says it's full: %s" % HiredData.words(_chest(box)).strip_edges())
	_chest(box).data.items = {"wood": 5}
	check(await until(func() -> bool: return row.call().why == "", 200.0), "and they go on when there's room")
	# In the evening it goes on as it was, and on the third day nobody has paid.
	Clock.now = Clock.DAY * 3.06
	check(await until(func() -> bool: return row.call().why == "pay", 200.0), "no money, no work")
	var before := Save.money
	h.ask(box, "pay", {"pay": 120})
	var tin := int(row.call().pay)
	h.ask(box, "let_go")
	check(not _chest(box).data.has("hired") and Save.money == before - 120 + tin, "let go, and the rest of the pay is back")
	await wait(2.0)
	check(not h.busy(ids[0]) and h.chest_of(ids[0]) == 0, "and free again")


## Out in the boat with a line, and home with cleaned fish.
func _fishing(box: int, ids: Array) -> void:
	Save.money = 400
	h.ask(box, "hire", {"want": ["fish"], "home": ids[2], "pay": 240})
	check(HiredData.row_of(_chest(box)).get("want", []) == ["fish"] and HiredData.wage(["fish"]) == 120, "hired to fish")
	var out := false
	while Clock.part() < 0.70:
		await wait(0.25)
		out = out or n.homes[ids[2]].plan.job == NeighbourPose.AFLOAT and not n.homes[ids[2]].plan.has("moored")
	var items: Dictionary = _chest(box).data.items
	print("NOTE  a day's fish: %d of %d kinds, %s" % [HiredData.count(items, "fish"), items.size(), items])
	check(out, "they sit out there in their boat with a line")
	check(HiredData.count(items, "fish") in range(10, 31) and items.keys().all(func(id: String) -> bool: return HiredData.is_fish(id)), "and bring cleaned fish, nothing else")
	check(HiredData.words(_chest(box)).contains("brings fish"), HiredData.words(_chest(box)).strip_edges())
	_chest(box).data.items = {"chopped_sprat": HiredData.FISH_MOST}
	Clock.now = Clock.DAY * (Clock.day() + 0.06)
	check(await until(func() -> bool: return HiredData.row_of(_chest(box)).why == "enough", 400.0), "with plenty in it they wait: %s" % HiredData.words(_chest(box)).strip_edges())
	h.ask(box, "let_go")


## A home on the sea floor with nothing but a pool to come up through.
func _by_swimming() -> void:
	n.reset()
	h.reset()
	var f := preload("res://tests/cafe_fixture.gd").new()
	var y := Pieces.level_y(-3)
	f.reef()
	var mat := f.prop("welcome_mat", Vector3(18.0, y, -62.6))
	var box := f.prop("chest", Vector3(16.6, y, -63.2), 0.0, {"items": {}})
	Clock.now = Clock.DAY * 5.1
	world.base.load_state(f.rows)
	n.rooms.index()
	n.layout_changed()
	await wait(0.5)
	n._arrive(mat, "sol", n._around(world.base.pieces[mat], true))
	n.homes[mat].phase = ""
	n.homes[mat].erase("dock")
	n._set_plan(mat, NeighbourPose.still(n.walk.stand(NeighbourRoom.cell_at(world.base.pieces[mat].pos)), NeighbourPose.WAIT))
	me().teleport(Vector3(0, 1.5, -33))
	Save.money = 400
	h.ask(box, "hire", {"want": ["crystal"], "home": mat, "pay": 240})
	var swam := false
	var worst := 0.0
	var last := Vector3.INF
	var t := 0.0
	while t < 300.0 and int(_chest(box).data.items.get("crystal", 0)) < 4:
		await wait(0.25)
		t += 0.25
		var c: Dictionary = h.crew.get(mat, {})
		swam = swam or c.get("way", {}).get("kind", "") == "swim"
		var at: Vector3 = NeighbourPose.read(n.homes[mat].plan).at
		if last.is_finite():
			worst = maxf(worst, at.distance_to(last))
		last = at
	check(swam and int(_chest(box).data.items.get("crystal", 0)) == 4, "from a home under the sea they swim out and bring crystal: %s, %s" % [_chest(box).data.items, HiredData.words(_chest(box)).strip_edges()])
	check(worst < 2.5, "without a jump: %.2f m" % worst)


func _with_guest(box: int, ids: Array) -> void:
	_write("chest", "%d %d" % [box, ids[0]])
	check(await until(func() -> bool: return _chest(box).data.has("hired"), 60.0), "the guest hired somebody")
	check(await until(func() -> bool: return int(_chest(box).data.get("items", {}).get("stone", 0)) > 0, 200.0), "stone comes in")
	_write("stone", "1")
	await _read("done", 60.0)
	check(not _chest(box).data.has("hired"), "and the guest let them go")


func _guest() -> void:
	var port := await _read("port")
	Net.join("127.0.0.1:%s" % port)
	await until(func() -> bool: return Net.active and world.me != null, 30.0)
	var ids := (await _read("chest")).split(" ")
	var box := ids[0].to_int()
	await until(func() -> bool: return world.base.pieces.has(box) and n.homes.has(ids[1].to_int()), 20.0)
	Save.money = 200
	me().teleport(Vector3(0.6, 1.5, -30.2))
	await wait(1.0)
	check(ids[1].to_int() in h.free_hands(_chest(box)), "a guest sees who has time")
	h.ask(box, "hire", {"want": ["stone"], "home": ids[1].to_int(), "pay": 120})
	check(await until(func() -> bool: return int(HiredData.row_of(_chest(box)).get("home", 0)) == ids[1].to_int(), 10.0), "the chest says who")
	check(Save.money == 80, "paid from their own pocket")
	var tool := false
	var sack := false
	var t := 0.0
	while t < 200.0 and not FileAccess.file_exists(_sync.path_join("stone")):
		await wait(0.1)
		t += 0.1
		var a: NeighbourActor = n.actors.get(ids[1].to_int())
		if a != null and a.critter != null:
			tool = tool or a.plan.get("gear", "") == "pick" or a.plan.job == NeighbourPose.WORK
			sack = sack or a._sack != null and a._sack.visible
	check(tool and sack, "seen at work and with a sack")
	h.ask(box, "let_go")
	check(await until(func() -> bool: return not _chest(box).data.has("hired"), 10.0), "let go")
	check(await until(func() -> bool: return Save.money == 160, 5.0), "what wasn't used comes back: $%d" % Save.money)
	_write("done", "1")
	await wait(0.5)
