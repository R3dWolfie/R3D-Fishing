extends Bot

const Fixture := preload("res://tests/neighbour_fixture.gd")
const HOME := Vector3i(1, 0, -15)
const OLD_AT := Vector3(12, 3.8, -18)

var _role := "solo"
var _sync := ""
var n: Neighbours
var info: Dictionary
var _lines: PackedStringArray = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	Engine.max_fps = 90
	await start()
	n = world.neighbours
	n.notice.connect(func(words: String) -> void: _lines.append(words))
	Settings.now.pause = 0
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.bubbles = true
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)
	if _role == "guest":
		await _guest()
	else:
		await _host()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _host() -> void:
	_old()
	Save.world_rules[0] = {"rain": 0, "free_building": true, "hunger": 0.0, "thirst": 0.0}
	if _role == "solo":
		Net.play_solo()
	else:
		Net.profile_folder = _sync.path_join("packs")
		DirAccess.make_dir_recursive_absolute(Net.profile_folder)
		var port := coop_port(18994)
		var result := Net.host({"port": port, "keep_packs": "server"})
		check(result.is_empty(), "host opened the test world")
		if not result.is_empty():
			return
		_write("port", str(port))
	check(n.homes.is_empty() and world.base.pieces.has(91) and world.base.pieces[91].data.items.wood == 7,
		"old world has no neighbours and keeps its original chest")
	_catalog()
	n.set_process(false)
	if _role == "solo":
		_shapes()
		await _narrow()
		await _round_the_fire()
		await _close_in_front()
	var fixture := Fixture.new()
	info = fixture.room(HOME, 2)
	var path_cell := HOME + Vector3i(0, 0, 1)
	fixture.put("floor", Vector3i(0, 0, -17))
	fixture.put("floor", Vector3i(0, 0, -16))
	fixture.put("floor", path_cell)
	fixture.put("floor", path_cell + Vector3i(0, 0, 1))
	fixture.prop("campfire", Vector3(-0.85, 1.3, -41.25))
	fixture.prop("bench", Vector3(0.88, 1.3, -49.05), PI)
	var first_planter := fixture.prop("planter", Vector3(-0.84, 1.3, -47.8), PI / 2, _dry_plot())
	var second_planter := fixture.prop("planter", Vector3(-0.84, 1.3, -43.52), PI / 2, _dry_plot())
	fixture.prop("aquarium", Vector3(3.77, 1.3, -38.75))
	fixture.prop("flower_bed", Vector3(3.0, 1.3, -40.2))
	world.base.load_state(fixture.rows)
	n.rooms.index()
	await wait(0.16)
	var room := n.check_room(info.mat)
	check(room.why.is_empty() and int(room.windows) == 1 and room.bed == info.bed, "enclosed room sees its actual window and bed")
	if room.why:
		print("ROOM ", room)
		return
	var mat: Base.Piece = world.base.pieces[info.mat]
	await _point(mat.pos, Vector3(0.0, 0, 1.10))
	check(me().hands.aimed_piece() == mat, "flat mat can be aimed at with the hands ray")
	if _role == "solo":
		await tap("pick_piece")
		var dialog := main.hud._root.get_node("IslandTalk") as IsleDialog
		check(n.talk.panel.picks.size() == 3 and dialog.visible and get_viewport().get_visible_rect().encloses(dialog._box.get_global_rect()),
			"right mouse opens three choices within the small answer panel")
		var pick: Dictionary = n.talk.panel.picks[0]
		await wait(0.34)
		n.talk.answer(0)
		check(n.invitations[info.mat].who == pick.value, "invitation is kept on the mat")
	else:
		n.invite(info.mat, n.offers(info.mat)[0])
	var chosen: String = n.invitations[info.mat].who
	n._check_queue = [int(info.mat)]
	n._admit()
	check(n.homes.is_empty(), "a furnished room waits through the first day")
	Clock.now = Clock.DAY * 1.052
	n._admit()
	if not n.homes.has(info.mat):
		check(false, "next morning arrival exists")
		return
	var record: Dictionary = n.homes[info.mat]
	check(record.who == chosen and record.plan.job == NeighbourPose.BOAT, "chosen neighbour rows to the pier at the next sunrise")
	var row_times: PackedFloat32Array = record.plan.times
	Clock.now += row_times[-1] + 0.08
	n._step(info.mat)
	var plan: Dictionary = record.plan
	check(plan.job == NeighbourPose.ARRIVE and (plan.points[-1] as Vector3).distance_to(mat.pos) < 2.6, "arrival walks from the pier to the mat")
	# And inside, to look around.
	var through := n.walk.route(plan.points[-1], n.walk.stand(HOME))
	record.phase = ""
	n._set_plan(info.mat, NeighbourPose.make(through, NeighbourPose.ARRIVE, 0, Vector3.FORWARD, 1.5))
	record.phase = "arriving"
	plan = record.plan
	check(plan.doors.has(info.door), "the way in goes through the door")
	if plan.doors.has(info.door):
		Clock.now = (float(plan.start) + (float(plan.doors[info.door]) - 0.95) / float(plan.day_seconds)) * Clock.DAY
		n._step(info.mat)
		check(world.base.pieces[info.door].data.get("open", false), "closed door opens ahead of the resident")
	await _point(Vector3(0, 1.3, -39), Vector3.ZERO)
	_settle(info.mat)
	await wait(0.04)
	n._service_doors()
	check(not world.base.pieces[info.door].data.get("open", false), "door closes again when the opening clears")
	check(record.plan.job == NeighbourPose.STRETCH and record.welcome.contains("painted"), "arrival notices room paint and starts a morning stretch")
	check(not record.parcel.is_empty(), "a small parcel is left on the welcome mat")
	if _role == "host":
		await _with_guest(record)
		return
	await _mat_build(record)
	await _life(record, first_planter, second_planter)


func _mat_build(record: Dictionary) -> void:
	var at := Pieces.center(HOME) - Vector3.RIGHT * 0.82
	await _point(at, Vector3(0.0, 0.0, 0.9))
	Net.set_rule("free_building", false)
	Save.give({"fibre": 3})
	var before := Save.count("fibre")
	var id := world.base._next_id
	var result := world.base.build(NeighbourPeople.MAT, Vector3i.ZERO, 0, at, PI / 2)
	check(result.is_empty() and world.base.pieces.has(id) and Save.count("fibre") == before - 3,
		"the hammer builds a mat for fibre without an idea")
	if world.base.pieces.has(id):
		check(n.check_room(id).why.is_empty() and not n.invite(id, record.who), "nobody can be asked twice")
		world.base.take_down(id)
		var back := Save.count(PieceItems.id(NeighbourPeople.MAT)) == 1 if Controls.block() else Save.count("fibre") == before      # there the mat itself
		check(not world.base.pieces.has(id) and back, "taking a mat up returns its exact build cost")
	Net.set_rule("free_building", true)


func _old() -> void:
	var f := FileAccess.open(World.world_path(Save.world_slot), FileAccess.WRITE)
	f.store_var({"version": 1, "now": 0.08 * Clock.DAY, "day_length": Clock.DAY, "pieces": [
		[91, "chest", Vector3i.ZERO, 0, OLD_AT, 0.0, {"items": {"wood": 7}}],
	], "gone": {}, "goal": {}, "ideas": ["windows"]})
	f.close()


func _catalog() -> void:
	var good := NeighbourPeople.PEOPLE.size() == 16
	var animals := {}
	for who: String in NeighbourPeople.PEOPLE:
		var row: Dictionary = NeighbourPeople.PEOPLE[who]
		var look := NeighbourPeople.outfit(who)
		animals[look.animal] = true
		var lines := 0
		for pair: Array in NeighbourWords.LINES[who].values():
			lines += pair.size()
			for words: String in pair:
				good = good and not ("!" in words or "—" in words)
		good = good and lines >= 30 and row.likes.size() == 3 and Items.LIST.has(row.dislike) and Items.LIST.has(row.parcel)
		for item: String in row.likes:
			good = good and Items.LIST.has(item)
	check(good and animals.size() == Wardrobe.ANIMALS.size() - 1, "16 residents cover all 12 animals and have 32 lines and valid preferences each")


func _shapes() -> void:
	var f := Fixture.new()
	var open := f.room(HOME, 2, true, 1, 3)
	var no_roof := f.room(Vector3i(-2, 0, -15), 0, false)
	var upper := f.room(Vector3i(1, 1, -12), 2)
	var pod := f.pod(Vector3i(3, -1, -16))
	var a := f.room(Vector3i(3, 0, -13), 3)
	var b := f.room(Vector3i(4, 0, -13), 3)
	var big := f.room(Vector3i(-4, 0, -19), 0, true, 2)
	var l_room_cell := Vector3i(-4, 0, -18)
	var wing := l_room_cell + Vector3i(-1, 0, 0)
	# Turn two parallel squares into an L with a gate at its main entrance.
	var removed: int = f.edges[Base.edge_key(l_room_cell, 2)]
	f.rows = f.rows.filter(func(row: Array) -> bool: return row[0] != removed)
	f.put("floor", wing)
	f.put("skylight", wing + Vector3i.UP)
	for d in [1, 2, 3]:
		f.put("wall", wing, d)
	for row: Array in f.rows:
		if row[0] == big.door:
			row[1] = "gate"
	var stair := Vector3i(0, 0, -13)
	f.put("ramp", stair, 1)
	world.base.load_state(f.rows)
	var seen := func(id: int) -> Dictionary: return n.rooms.inspect(world.base.pieces[id])
	check(seen.call(open.mat).why.contains("wall"), "an open wall is found")
	check(seen.call(no_roof.mat).why == "It needs a roof over the bed", "missing roof is explained at the bed")
	check(n.check_room(open.mat).why.is_empty() and n.check_room(open.mat).yard, "and a mat in front of it brings somebody all the same")
	check(n.check_room(upper.mat).why.is_empty(), "the upper storey is a valid separate room")
	var up_path := n.walk.route(Pieces.center(stair + Pieces.DIRS[3]), Pieces.center(stair + Pieces.DIRS[1] + Vector3i.UP))
	check(not up_path.is_empty(), "the grid route follows a ramp to the upper storey")
	check(n.check_room(pod.mat).why.is_empty() and n.check_room(pod.mat).pod, "underwater pod is found through its entry hatch")
	var ladder := n.walk.route(Pieces.center(Vector3i(3, -1, -16)) + Vector3(0, 0, 0.3), Pieces.center(Vector3i(3, 0, -16)) + Vector3(0.99, 0, 0))
	check(not ladder.is_empty(), "a route uses the pod hatch between levels")
	var one := n.check_room(a.mat)
	var two := n.check_room(b.mat)
	check(one.why.is_empty() and two.why.is_empty() and one.bed != two.bed and one.cells.size() == 1 and two.cells.size() == 1,
		"two houses sharing a wall keep their own furnishings")
	var lr := n.check_room(big.mat)
	check(lr.why.is_empty() and lr.cells.size() == 3, "L-shaped home with a gate and skylight")
	_cave_shape()


## Under water, two pods with a round door between them and a dome behind: nobody stops in the ways between.
func _narrow() -> void:
	var f := Fixture.new()
	var c := Vector3i(2, -4, 30)
	f.put("pod", c)
	f.put("pod", c + Vector3i(1, 0, 0))
	f.put(ReefHome.DOME, c + Vector3i(3, 0, 0))
	f.put("door", c, 0)
	world.base.load_state(f.rows)
	n.rooms.index()
	n.walk.clear()
	await get_tree().physics_frame
	var at := Pieces.center(c)
	var port := at + Vector3(4.5, 0, 0)
	check(n.walk.in_way(at + Vector3(1.4, 0, 0.1)) and n.walk.in_way(port) and not n.walk.in_way(at) and not n.walk.in_way(port + Vector3(2, 0, 0)), "a round door and the way into a dome are ways, the middle of a room is not")
	var bad := 0
	for i in 60:
		var from := at + Vector3(i * 0.12, 0, 0.15)
		var to := n.walk.aside(from)
		bad += int(n.walk.in_way(to) or to.distance_to(from) > 2.1 or n.walk.in_way(from) == to.is_equal_approx(from))
	check(bad == 0, "from everywhere in there a spot beside it is near (%d without)" % bad)
	# Walking behind us they'd stop right in the way into the dome.
	var lead := n.company.lead
	var me_at := port + Vector3(NeighbourLead.GAP, 0, 0)
	me().teleport(me_at + Vector3.UP * 0.06)
	await wait(0.2)
	var steps := PackedVector3Array()
	for i in 9:
		steps.append(at.lerp(me_at, i / 8.0))
	lead.trails[me().id] = steps
	var plan := lead.follow(me(), at, 0, {}, NeighbourPose.FOLLOW)
	var ends: Vector3 = plan.points[-1] if not plan.is_empty() else port
	check(not n.walk.in_way(ends) and ends.distance_to(port) < 2.2, "a companion waits beside the way in, not in it (%.2f m off)" % ends.distance_to(port))
	plan.start = -9.0
	lead.trails[me().id] = steps
	var more := lead.follow(me(), ends, 0, plan, NeighbourPose.FOLLOW)
	check(more.is_empty() or (more.points[-1] as Vector3).distance_to(ends) < 0.1, "and stays there")
	var stuck := NeighbourPose.still(port, NeighbourPose.FOLLOW)
	stuck.start = -9.0
	lead.trails[me().id] = steps
	var off := lead.follow(me(), port, 0, stuck, NeighbourPose.FOLLOW)
	check(not off.is_empty() and not n.walk.in_way(off.points[-1]), "one who stands in it already steps out of it")
	lead.reset()
	# What they pick by themselves.
	for job: String in ["visit", "seat", "work_one"]:
		n.homes[999] = {"who": "reed", "mat": 0, "at": port, "plan": NeighbourPose.still(at, NeighbourPose.WAIT), "phase": "", "leaving": false, "watered": [0, 0], "lights": []}
		n._choose(999, n.homes[999], {"why": "", "entry_cell": c, "entry": port, "seat": 0, "cells": {}}, job, at)
		check(not n.walk.in_way(n.homes[999].plan.points[-1]), "%s: they stand clear of the ways" % job)
	n.homes.erase(999)
	n._receive(999, {})


## A counter in the middle of its cell, and its front at the very edge of it: people come in from the next one.
func _close_in_front() -> void:
	var f := Fixture.new()
	for x in range(1, 4):
		for z in range(-16, -12):
			f.put("floor", Vector3i(x, 0, z))
	f.prop(PrintData.COUNTER, Vector3(6.4, 1.3, -42.6), 0.0)
	world.base.load_state(f.rows)
	n.rooms.index()
	n.walk.clear()
	await get_tree().physics_frame
	var to := Vector3(6.0, 1.3, -43.46)
	check(not n.walk.route(Vector3(3.2, 1.3, -47.5), to).is_empty() and not n.walk.route(to, Vector3(3.2, 1.3, -47.5)).is_empty(), "there's a way to the front of a counter that fills its cell, and back")


## Everybody at one campfire in the evening: each in a place of their own.
func _round_the_fire() -> void:
	var f := Fixture.new()
	for x in range(1, 5):
		for z in range(-16, -12):
			f.put("floor", Vector3i(x, 0, z))
	var fire := Vector3(7.5, 1.3, -43.5)
	f.prop("campfire", fire, 0.0, {"on": true})
	world.base.load_state(f.rows)
	n.rooms.index()
	n.walk.clear()
	await get_tree().physics_frame
	var ids: Array[int] = []
	for i in 7:
		var from := Vector3(3.5 + i, 1.3, -38.5)
		ids.append(990 + i)
		n.homes[990 + i] = {"who": NeighbourPeople.PEOPLE.keys()[i], "mat": 0, "at": from, "plan": NeighbourPose.still(from, NeighbourPose.WAIT), "phase": "", "leaving": false, "watered": [], "lights": []}
		n._choose(990 + i, n.homes[990 + i], {"why": "", "entry_cell": NeighbourRoom.cell_at(from), "entry": from, "seat": 0, "cells": {}}, "fire", from)
	var least := INF
	for i in ids.size():
		for j in i:
			least = minf(least, (n.homes[ids[i]].plan.points[-1] as Vector3).distance_to(n.homes[ids[j]].plan.points[-1]))
	check(least > 0.6 and ids.all(func(id: int) -> bool: return n.homes[id].plan.job == NeighbourPose.FIRE), "seven round one fire, nobody in anybody (%.2f m)" % least)
	for id in ids:
		n._receive(id, {})


func _cave_shape() -> void:
	var f := Fixture.new()
	var cell := Vector3i(7, -1, -7)
	var next := cell + Vector3i.UP
	f.put("dug", cell)
	f.put("hatch", next)
	var at := Pieces.center(cell)
	var mat := f.prop("welcome_mat", Pieces.center(next) + Vector3(0.97, 0, 0))
	f.prop("bed", at + Vector3(0.76, 0, 0))
	f.prop("stool", at + Vector3(-0.78, 0, -1.04))
	f.prop("lamp", at + Vector3(-0.78, 0, 1.08))
	world.base.load_state(f.rows)
	var room := n.check_room(mat)
	check(room.why.is_empty() and room.cave, "a dug cave room has its own furnished interior")


func _dry_plot() -> Dictionary:
	var plot := Garden.plant("carrot", 0, 0.18, 0.18)
	return {"moisture": 0.13, "rich": 0, "plots": [plot, Garden.empty(), Garden.empty(), Garden.empty(), Garden.empty(), Garden.empty()]}


func _set_part(part: float) -> void:
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + part)


func _settle(id: int) -> void:
	var current: Dictionary = n.homes[id].plan
	var times: PackedFloat32Array = current.times
	Clock.now = maxf(Clock.now, (float(current.start) * Clock.DAY) + float(times[-1]) + 1.75)
	n._step(id)
	var next: Dictionary = n.homes[id].plan
	times = next.times
	Clock.now = maxf(Clock.now, (float(next.start) * Clock.DAY) + float(times[-1]) + 1.75)
	n._step(id)


func _life(record: Dictionary, first_planter: int, second_planter: int) -> void:
	var id: int = info.mat
	var who: String = record.who
	var jobs := []
	for part: float in [0.13, 0.211, 0.302, 0.386, 0.472, 0.593]:
		_set_part(part)
		n._step(id)
		_settle(id)
		jobs.append(record.plan.job)
	check(record.watered.size() == 2 and world.base.pieces[first_planter].data.moisture >= Garden.AUTO_WATER
		and world.base.pieces[second_planter].data.moisture >= Garden.AUTO_WATER, "neighbour waters two dry planted beds over a whole day")
	check(NeighbourPose.SIT in jobs and NeighbourPose.TANK in jobs and NeighbourPose.FIRE in jobs, "day includes a real seat, aquarium and fire: %s" % str(jobs))
	await _goes_home(id, record)
	Net.set_rule("rain", 2.0)
	var rain_at := _rain_sample()
	Clock.now = rain_at
	n._step(id)
	_settle(id)
	var renewed := n.home_room(record)
	check(world.weather.is_raining() and record.phase == "rain" and renewed.cells.has(NeighbourRoom.cell_at(NeighbourPose.read(record.plan).at)),
		"rain sends them inside")
	Net.set_rule("rain", 0.0)
	var bed: Base.Piece = world.base.pieces[info.bed]
	world.base._remove(bed.id)
	n.rooms.index()
	n._step(id)
	_settle(id)
	check(n.homes.has(id) and record.phase != "waiting" and n.home_room(record).why.is_empty(), "nobody needs a bed here")
	world.base._add(bed.id, bed.kind, bed.cell, bed.dir, bed.pos, bed.yaw, bed.data, false)
	n.rooms.index()
	check(n.home_room(record).why.is_empty(), "with or without it")
	await _social(id, who, false)
	await _company(id, who)
	var before: Dictionary = Save.neighbour_book.duplicate()
	var saved := n.save_state().duplicate(true)
	world.save_world()
	Save.store()
	n.reset()
	world.load_world()
	check(n.homes.has(id) and n.homes[id].who == saved.homes[id].who and n.known == _key_set(saved.plans), "world saves and reloads its neighbours, plans and house")
	Save.load_file()
	check(Save.neighbour_book == before, "the player's hearts reload with their own pack")
	n.talk.join(1, Save.neighbour_book)
	await _leave_from_mat(id)
	await _cost()


## Dusk: back to the boat, home to their own house, and over again in the morning.
func _goes_home(id: int, record: Dictionary) -> void:
	var h := n.houses
	var who: String = record.who
	check(record.plan.has("moored") and (record.plan.moored as Vector3).is_equal_approx(record.dock), "their boat stays tied up all day")
	check(h.met.has(who) and h.stage(who) == 0 and not h.at_home(who), "a house is begun on the day they come, and nobody's there")
	_set_part(0.71)
	n._step(id)
	check(record.phase == "to_boat" and (record.plan.points[-1] as Vector3).is_equal_approx(record.dock), "when it gets dark they walk to their boat")
	_settle(id)
	check(record.out and n.actors[id].plan.get("away", false) and h.at_home(who), "and row home")
	_set_part(0.80)
	n._step(id)
	check(record.out, "where they stay for the night")
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 1.05)
	n._step(id)
	check(not record.out and record.plan.job == NeighbourPose.BOAT and h.stage(who) == 1 and record.who == who, "in the morning they row over again, and the house has grown")
	for i in 4:
		_settle(id)
	check(NeighbourPose.read(record.plan).at.distance_to(record.at) < 6.0, "they're back at the mat (%.1f m)" % NeighbourPose.read(record.plan).at.distance_to(record.at))
	await _at_their_house(id, record)


## We sail over while they're at home.
func _at_their_house(id: int, record: Dictionary) -> void:
	var h := n.houses
	var who: String = record.who
	var back := me().global_position
	var now := Clock.now
	var home := h.place(who)
	check(world.isles.blocks(home + Vector3(2, 0, 2), Vector3(3, 2.5, 3)), "nobody builds on their ground")
	record.out = true
	Clock.now = Clock.DAY * (floorf(now / Clock.DAY) + 3.30)
	h.met[who][0] = Clock.day() - 3
	var out := Vector3.BACK.rotated(Vector3.UP, h.yaw(who))
	var spot := h.step(who)
	me().teleport(spot + out * 2.2 + Vector3.UP * 0.3)
	h.set_process(true)
	check(await until(func() -> bool: return h._actors.has(who) and h._houses.has(who), 4.0), "on their island there's a house with somebody in front of it")
	check(h.done(who) and h._houses[who].stage == BoatHouse.DAYS, "done after three days")
	await _point(h._actors[who].position, out * 1.6, 0.78)
	check(me().hands.prompt.contains("Talk to %s" % NeighbourPeople.PEOPLE[who].name), "we can talk to them there: %s" % me().hands.prompt)
	var before: int = Save.neighbour_book.get(who, 0)
	var last: int = n.talk._peers[1].days.get(who, {}).get("talk", 0)
	await tap("interact")
	await wait(0.4)
	check(h._actors[who].speech.busy() if h._actors[who].speech.has_method("busy") else true, "and they answer")
	check(Save.neighbour_book.get(who, 0) == before + int(last != Clock.day()), "the first word of the day is worth a heart")
	await wait(0.8)
	await tap("interact")
	await wait(0.4)
	check(Save.neighbour_book.get(who, 0) == before + int(last != Clock.day()), "the second isn't")
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 0.75)
	h._tick = 0.0
	await wait(0.2)
	check(not h._actors.has(who) and h._houses[who].lit.visible, "at night they're inside and the window is lit")
	record.out = false
	h.met[who][0] = Clock.day()
	n.talk._peers[1].days.erase(who)
	n.talk._peers[1].hearts.erase(who)
	Save.neighbour_book.erase(who)
	Clock.now = now
	me().teleport(back)
	await wait(0.2)


## Residents come over to say hello once a day, walk along when asked and pair up on visits.
func _company(id: int, who: String) -> void:
	var c := n.company
	var record: Dictionary = n.homes[id]
	_set_part(0.33)
	await _at_pier(id)
	await tap("interact")
	if not await until(func() -> bool: return not n.talk.panel.is_empty(), 2.0):
		check(false, "E opens the talk card before a walk")
		return
	var dialog := main.hud._root.get_node("IslandTalk") as IsleDialog
	await wait(0.1)
	check(_button("follow") >= 0 and get_viewport().get_visible_rect().encloses(dialog._box.get_global_rect()),
		"the talk card offers a walk and still fits a small window")
	await _answer(_button("follow"))
	check(c.walking.has(id) and n.talk.panel.is_empty() and _lines.has("%s walks with you" % NeighbourPeople.PEOPLE[who].name),
		"come along starts a walk and closes the card")
	# Up the pier towards the shore, clear of the fixture's planters and bench.
	var start := Vector3(0.45, 1.3, -42.6)
	for i in 16:
		me().teleport(start + Vector3(0, 0, 0.7 * (i + 1)))
		Clock.now += 0.25
		c.tick(0.25)
	for i in 3:
		Clock.now += 3.0
		c.tick(0.25)
	var at: Vector3 = NeighbourPose.read(record.plan).at
	var gap := at.distance_to(me().global_position)
	check(int(record.plan.get("lead", 0)) == me().id and gap > 1.0 and gap < 3.0 and at.z < me().global_position.z
		and not world.base.is_wet(at + Vector3.UP * 0.3), "they keep a step behind on the path you took (%.1f m)" % gap)
	var points: PackedVector3Array = record.plan.points
	check(points.size() >= 2 or NeighbourPose.finished(record.plan), "the walk is a short timed path everybody can play")
	n._step(id)
	check(c.walking.has(id) and int(record.plan.get("lead", 0)) == me().id, "the day's routine waits while they walk with you")
	me().teleport(start + Vector3(0, 0, 60))
	Clock.now += 0.3
	c.tick(0.3)
	check(not c.walking.has(id) and record.phase == "", "too far away and they head home")
	# Once a day they walk over to say hello.
	record.phase = "fire"
	var porch := Vector3(0.4, 1.3, -40.0)
	n._set_plan(id, NeighbourPose.still(porch, NeighbourPose.STRETCH))
	c._greeted.clear()
	me().teleport(Vector3(0.45, 1.3, -32.0))
	c._notice()
	var hello: Dictionary = record.plan
	var ends: PackedVector3Array = hello.points
	check(c.greeting.has(id) and ends[-1].distance_to(me().global_position) < 2.2,
		"a resident nearby comes over to say hello (route %s)" % str(not n.walk.route(porch, me().global_position).is_empty()))
	Clock.now += float(hello.times[-1]) + 0.2
	c.tick(0.1)
	check(not c.greeting.has(id) and Clock.now / Clock.DAY < float(record.get("chat_until", 0.0)), "they stop beside you and stay a moment")
	record.phase = "fire"
	c._notice()
	check(not c.greeting.has(id), "but only once a day")
	record.erase("chat_until")
	# Somebody already on their way over is waited for.
	var guest_at := Vector3(0.4, 1.3, -50.0)
	var host_at: Vector3 = NeighbourPose.read(record.plan).at
	n.homes[999] = {"who": "fig", "mat": 0, "at": guest_at, "phase": "visit", "leaving": false, "visit_to": id,
		"plan": NeighbourPose.make({"points": PackedVector3Array([guest_at, host_at + Vector3(0, 0, 1.2)]), "doors": {}}, NeighbourPose.VISIT, 0, Vector3.FORWARD)}
	n._choose(id, record, n.home_room(record), "visit", host_at)
	var stay: PackedVector3Array = record.plan.points
	var turn: Vector3 = record.plan.face
	check(record.plan.job == NeighbourPose.VISIT and stay[-1].distance_to(host_at) < 0.3 and turn.dot(Vector3.BACK) > 0.7,
		"a neighbour being visited stays put and turns to the visitor")
	var taken := n._pier_seat(1000)
	n.homes[999].plan = NeighbourPose.still(taken, NeighbourPose.FISH)
	check(n._pier_seat(1000).distance_to(taken) > 0.5, "two anglers never share one spot on the pier")
	n.homes.erase(999)
	# Asked along, then thanked.
	check(c.come_along(id, me()), "a resident can be asked along directly")
	await _at_pier(id)
	c.walking[id].peer = me().id
	await tap("interact")
	await until(func() -> bool: return not n.talk.panel.is_empty(), 2.0)
	await _answer(_button("part"))
	check(not c.walking.has(id) and record.phase == "", "that's all, thanks sends them back to their day")
	n.talk.close()


func _rain_sample() -> float:
	var day := floori(Clock.now / Clock.DAY) + 1
	for d in range(day, day + 12):
		for part in range(16, 60):
			var probe := Clock.DAY * (d + part / 100.0)
			if Weather.intensity(probe) > 0.25:
				return probe
	return Clock.now


func _point(at: Vector3, offset: Vector3, height := 0.12) -> void:
	me().teleport(at + offset)
	me().velocity = Vector3.ZERO
	me().frozen = false
	me().asleep = false
	me().swimming = false
	Controls.set_menu_open(false)
	face(at + Vector3.UP * height)
	await wait(0.18)
	face(at + Vector3.UP * height)


func _at_pier(id: int) -> void:
	if world.hosting:
		n.homes[id].phase = "fire"
		n._set_plan(id, NeighbourPose.still(Vector3(0.1, 1.3, -44), NeighbourPose.FIRE))
	await _point(Vector3(0.1, 1.3, -44), Vector3(0.0, 0.0, 1.42), 0.78)


func _social(id: int, who: String, guest: bool) -> void:
	var person: Dictionary = NeighbourPeople.PEOPLE[who]
	var gift: String = person.likes[0]
	Save.give({gift: 3, person.dislike: 1})
	Save.store()
	await _at_pier(id)
	await wait(0.16 if guest else 0.03)
	await tap("interact")
	if not await until(func() -> bool: return not n.talk.panel.is_empty(), 2.0):
		check(false, "E opens resident dialogue, prompt was %s" % me().hands.prompt)
		return
	var before := int(Save.neighbour_book.get(who, 0))
	check(before == 1 and n.talk.panel.hearts == before, "a first talk gives just this player one heart")
	var gift_button := _button("gifts")
	await _answer(gift_button)
	if not guest:
		# The choice was legitimate when opened. It must still refund after moving out of range.
		me().teleport(Vector3(0, 1.3, -52.0))
		await _answer(_present(gift))
		check(Save.count(gift) == 3 and int(Save.neighbour_book.get(who, 0)) == before and Save.neighbour_payment.is_empty(),
			"a refused present is refunded when the player leaves reach")
		n.talk.close()
		await _at_pier(id)
		await tap("interact")
		await _answer(_button("gifts"))
	var serial: int = n.talk.panel.get("serial", 0)
	var choice := _present(gift)
	await _answer(choice)
	check(int(Save.neighbour_book.get(who, 0)) == before + 2 and Save.count(gift) == 2,
		"a favourite present costs exactly one item and gives two hearts")
	n.talk._answer.rpc_id(1, serial, choice, "1234567890abcdef12345678")
	await wait(0.35)
	check(Save.count(gift) == 2 and int(Save.neighbour_book.get(who, 0)) == before + 2,
		"replayed replies cannot pay or grant a heart twice")
	check(n.knows(NeighbourPeople.PORTRAIT + who) and not n.knows(NeighbourPeople.PLAN + who), "picture unlocks before the piece")
	n.talk.close()
	if not guest:
		await _wishes_and_gifts(id, who, person)
	await _collect(id, person.parcel)


func _wishes_and_gifts(id: int, who: String, person: Dictionary) -> void:
	Clock.now += Clock.DAY
	while n.talk._wish_index(who) < 0:
		Clock.now += Clock.DAY
	_set_part(0.57)
	await _at_pier(id)
	await tap("interact")
	check(int(Save.neighbour_book.get(who, 0)) == 4 and Save.can_wear(NeighbourPeople.clothing(who)), "four hearts gives the resident's clothes")
	await _answer(_button("gifts"))
	var disliked: String = person.dislike
	var disliked_index := _present(disliked)
	await _answer(disliked_index)
	check(disliked_index >= 0 and Save.count(disliked) == 1 and int(Save.neighbour_book.get(who, 0)) == 4,
		"disliked present is politely refused without taking it")
	var wish := n.talk._wish_index(who)
	await _answer(_button("wish"))
	var result := n.wish_done(n.homes[id], wish)
	if not result:
		await _answer(_button("wish"))
		check(int(Save.neighbour_book.get(who, 0)) == 4, "an unbuilt wish gives no credit")
		var at := Vector3(0, 1.3, -45)
		var kinds := ["stool", "flower_bed", "tank", "lamp"]
		world.base._add(770, kinds[wish], Vector3i.ZERO, 0, at, PI, {}, false)
		n.rooms.index()
	await _answer(_button("wish"))
	check(_button("wish") == -1 and n.wish_done(n.homes[id], wish) and int(Save.neighbour_book.get(who, 0)) == 6 and n.knows(NeighbourPeople.PLAN + who),
		"checked wish completes once and teaches their piece at six hearts")
	n.talk.close()


func _collect(id: int, item: String) -> void:
	var mat: Base.Piece = world.base.pieces[id]
	var before := Save.count(item)
	await _point(mat.pos, Vector3(0, 0, 1.10))
	await tap("interact")
	await wait(0.35)
	check(Save.count(item) == before + 1 and n.homes[id].parcel.is_empty(), "collecting the mat parcel adds exactly one item")


func _button(action: String) -> int:
	var picks: Array = n.talk.panel.get("picks", [])
	for i in picks.size():
		if picks[i].action == action:
			return i
	return -1


func _present(item: String) -> int:
	for i in n.talk.panel.picks.size():
		if n.talk.panel.picks[i].value == item:
			return i
	return -1


func _answer(index: int) -> void:
	await wait(0.35)
	n.talk.answer(index)
	await wait(0.12)


func _leave_from_mat(id: int) -> void:
	var mat: Base.Piece = world.base.pieces[id]
	await _point(mat.pos, Vector3(0, 0, 1.10))
	await tap("pick_piece")
	var dialog := main.hud._root.get_node("IslandTalk") as IsleDialog
	await wait(0.35)
	var asked := dialog.number_of(_button("leave"))
	dialog._buttons[_button("leave")].pressed.emit()
	await wait(0.35)
	check(dialog.number_of(_button("farewell")) != asked and _button("farewell") >= 0, "the same number twice sends nobody away")
	await _answer(_button("farewell"))
	check(n.homes.has(id) and n.homes[id].leaving, "farewell requires a second answer at the mat")
	if n.homes.has(id):
		var who: String = n.homes[id].who
		var plan: Dictionary = n.homes[id].plan
		var points: PackedVector3Array = plan.points
		var far := points[-1] + Vector3(0, 0, -33)
		await _point(far, Vector3.ZERO)
		Clock.now += 120.0
		n._step(id)
		n._step(id)
		Clock.now += 60.0
		n._step(id)
		check(not n.homes.has(id) and n.houses.met.has(who), "then they stop coming by, and their house stays")


func _key_set(keys: Array) -> Dictionary:
	var out := {}
	for key: String in keys:
		out[key] = true
	return out


func _cost() -> void:
	var fixture := Fixture.new()
	for i in 8:
		var entry := fixture.room(Vector3i(20 + i * 2, 0, -13), 2)
		for row: Array in fixture.rows:
			if row[0] == entry.mat:
				row[4] = Pieces.center(Vector3i(20 + i * 2, 0, -13)) + Vector3(-2.1, 0, 0)
	# Add the rest as grid data. The eight visible actors and their models are real.
	world.base.load_state(fixture.rows)
	n.reset()
	for i in 1700:
		world.base._put(1000 + i, "floor", Vector3i(i % 50, 2, 50 + i / 50), 0, Vector3.ZERO, 0.0, {})
	n.rooms.index()
	var names := NeighbourPeople.PEOPLE.keys()
	var counter := 0
	_set_part(0.58)
	for p: Base.Piece in n.rooms.kinds["welcome_mat"]:
		var at := Vector3(counter * 0.48 - 1.8, 1.3, -46.2)
		var plan := NeighbourPose.make({"points": PackedVector3Array([at, at + Vector3.FORWARD * 8]), "doors": {}},
			NeighbourPose.FIRE, 0, Vector3.FORWARD)
		n._receive(p.id, {"who": names[counter], "mat": p.id, "at": p.pos, "plan": plan,
			"phase": "fire", "day": Clock.day(), "watered": [], "light": 0, "leaving": false, "parcel": ""})
		counter += 1
	n._index_dirty = false
	n._round = 0
	n._tick = 0.0
	await _point(Vector3(0, 1.3, -43), Vector3.ZERO, 1.0)
	for peer in range(2, 33):
		world.players[peer] = me()
	for i in 8:
		n._process(Neighbours.STEP)
	var elapsed := PackedInt64Array()
	var average := 0.0
	for frame in 360:
		Clock.now += 1.0 / 60.0
		var begin := Time.get_ticks_usec()
		n._process(1.0 / 60.0)
		for actor: NeighbourActor in n.actors.values():
			actor._process(1.0 / 60.0)
			actor.critter._process(1.0 / 60.0)
		var us := Time.get_ticks_usec() - begin
		elapsed.append(us)
		average += float(us)
	elapsed.sort()
	var p95: int = elapsed[int(elapsed.size() * 0.95)]
	check(n.homes.size() == 8 and world.players.size() == 32 and average / elapsed.size() < 1000.0 and p95 < 1000,
		"8 neighbours, 32 player records, %d pieces, host average %.3f ms, p95 %.3f ms, max %.3f ms" %
		[world.base.pieces.size(), average / elapsed.size() / 1000.0, p95 / 1000.0, elapsed[-1] / 1000.0])
	for peer in range(2, 33):
		world.players.erase(peer)


func _with_guest(record: Dictionary) -> void:
	var id: int = info.mat
	var who: String = record.who
	await _at_pier(id)
	var walking := NeighbourPose.make({"points": PackedVector3Array([Vector3(0.1, 1.3, -45), Vector3(0.1, 1.3, -43)]),
		"doors": {}}, NeighbourPose.FIRE, 0, Vector3.BACK, 1.0)
	Clock.now += 1.0
	n._set_plan(id, walking)
	world.clock._set_now.rpc(Clock.now)
	_write("ready", "%d %s" % [id, who])
	var token := ""
	if await until(func() -> bool: return FileAccess.file_exists(_sync.path_join("guest-done")), 20.0):
		token = FileAccess.get_file_as_string(_sync.path_join("guest-done")).strip_edges()
	var row: Dictionary = n.talk.journal.get(token, {})
	check(row.get("hearts", {}).get(who, 0) == 3 and Save.neighbour_book.get(who, 0) == 0,
		"guest earned hearts while the host's hearts stayed at zero")
	check(row.has("gift"), "host kept the accepted gift receipt in the world")
	_write("host-checked", "yes")
	check(await until(func() -> bool: return FileAccess.file_exists(_sync.path_join("rejoined")), 18.0),
		"guest rejoined and verified its new server-kept pack")
	await _guest_walks(record)


func _guest() -> void:
	var running := await until(func() -> bool: return FileAccess.file_exists(_sync.path_join("ready")), 26.0)
	check(running, "host staged a resident")
	if not running:
		return
	var parts := FileAccess.get_file_as_string(_sync.path_join("ready")).strip_edges().split(" ")
	var id := int(parts[0])
	var who := parts[1]
	var address := "127.0.0.1:" + FileAccess.get_file_as_string(_sync.path_join("port")).strip_edges()
	check(Net.join(address).is_empty(), "guest joined over ENet")
	var loaded := await until(func() -> bool: return world.me != null and n.homes.has(id), 16.0)
	check(loaded, "late guest got the world resident and its plan")
	if not loaded:
		return
	var record: Dictionary = n.homes[id]
	var shared := NeighbourPose.read(record.plan)
	check(record.who == who and shared.at.distance_to(Vector3(0.1, 1.3, -44)) < 0.03
		and shared.moving and n.actors.has(id), "both copies use the same shared position and job")
	await _social(id, who, true)
	var row: Dictionary = NeighbourPeople.PEOPLE[who]
	var item: String = row.likes[0]
	_write("guest-done", Save.token.left(64).sha256_text())
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join("host-checked")), 8.0)
	Net.leave()
	await wait(0.5)
	Net.join(address)
	var returned := await until(func() -> bool: return Net.active and n.homes.has(id) and Save.neighbour_book.get(who, 0) == 3, 10.0)
	var payment_clear := Save.neighbour_payment.is_empty()
	var parcel_serial: int = Save.neighbour_deliveries.get(world.isles.world_id, {}).get("serial", 0)
	var exact_count := 2 + int(row.parcel == item)
	check(returned and Save.count(item) == exact_count and payment_clear and parcel_serial == 1,
		"server-kept hearts and the exact pack survive reconnect (%d of %s, parcel receipt %d)" % [Save.count(item), item, parcel_serial])
	# Where we left is the last thing the host sends, and it takes us back there: only then do we walk.
	check(await until(func() -> bool: return world.whereabouts._to.is_finite() and world.whereabouts._hold <= 0, 5.0),
		"and the guest stands where they left")
	_write("rejoined", "yes")
	await _guest_walk(id, address)


## Host side of a guest's walk: world time runs, the host keeps the companion going and
## checks it agrees with what the guest sees.
func _guest_walks(record: Dictionary) -> void:
	var c := n.company
	var id: int = info.mat
	var name_: String = NeighbourPeople.PEOPLE[record.who].name
	n.visits.set_process(false)
	world.clock.set_process(true)
	var guest := _guest_id()
	for peer: int in [1, guest]:
		c._greeted["%d:%d" % [id, peer]] = Clock.day()
	# Late in the afternoon they stay by the fire, however long the guest takes to get here.
	_set_part(0.57)
	world.clock._set_now.rpc(Clock.now)
	record.phase = "fire"
	n._set_plan(id, NeighbourPose.still(Vector3(0.1, 1.3, -44), NeighbourPose.FIRE))
	me().teleport(Vector3(-1.0, 1.3, -54.0))
	_write("walk-ready", "")
	check(await _ticking(func() -> bool: return _seen("walk-walked"), 30.0) and int(c.walking.get(id, {}).get("peer", 0)) == guest,
		"the host has %s walking with the guest" % name_)
	var theirs: Vector3 = str_to_var(_read("walk-walked"))
	var ours: Vector3 = NeighbourPose.read(record.plan).at
	var you: Vector3 = world.players[guest].net_position
	check(theirs.distance_to(ours) < 0.3 and ours.distance_to(you) < 3.2,
		"host and guest agree where the companion is (%.2f m apart), close behind the guest (%.1f m)" % [theirs.distance_to(ours), ours.distance_to(you)])
	_write("walk-agreed", "")
	check(await _ticking(func() -> bool: return _seen("walk-sat") and world.players[guest].sitting, 10.0), "a guest's sitting reaches the host")
	for i in 30:
		c.tick(1.0)
	ours = NeighbourPose.read(record.plan).at
	check(c.walking.has(id) and ours.distance_to(world.players[guest].net_position) < 3.4,
		"the companion waits beside the seated guest past the time it would give up elsewhere")
	_write("walk-sat-ok", "")
	await _ticking(func() -> bool: return _seen("walk-on"), 30.0)
	check(await _ticking(func() -> bool: return _seen("walk-leaving") and not world.players.has(guest), 20.0), "the guest left in the middle of the walk")
	await _ticking(func() -> bool: return false, 0.4)
	check(not c.walking.has(id) and record.phase == "" and n.homes.has(id), "the companion goes home when the guest leaves")
	_write("walk-left-ok", "")
	check(await _ticking(func() -> bool: return _seen("walk-again"), 30.0) and int(c.walking.get(id, {}).get("peer", 0)) == _guest_id(),
		"after rejoining the guest can ask again")
	c.send_home(id)
	# Both ask at once.
	await _at_pier(id)
	await tap("interact")
	await until(func() -> bool: return not n.talk.panel.is_empty(), 2.0)
	var ask := _button("follow")
	_write("contest-ready", "")
	await _ticking(func() -> bool: return _seen("contest-open"), 20.0)
	_write("contest-go", "")
	if ask >= 0:
		n.talk.answer(ask)
	await _ticking(func() -> bool: return _seen("contest-guest"), 10.0)
	var winner := int(c.walking.get(id, {}).get("peer", 0))
	var told := _read("contest-guest") if winner == 1 else "\n".join(_lines)
	check(ask >= 0 and winner in [1, _guest_id()] and told.contains("%s is already walking with " % name_),
		"two ask at once: one gets %s, the other hears who has them (%s)" % [name_, told.get_slice("\n", told.get_slice_count("\n") - 1)])
	n.talk.close()
	c.send_home(id)
	world.clock.set_process(false)


## The guest asks along, walks, sits, walks on, leaves and comes back.
func _guest_walk(id: int, address: String) -> void:
	if not await until(func() -> bool: return _seen("walk-ready"), 30.0):
		check(false, "host got ready for a walk")
		return
	world.clock.set_process(true)
	var record: Dictionary = n.homes[id]
	await _point(Vector3(0.1, 1.3, -44), Vector3(0.0, 0.0, 1.42), 0.78)
	await tap("interact")
	await until(func() -> bool: return not n.talk.panel.is_empty(), 2.0)
	await _answer(_button("follow"))
	check(await until(func() -> bool: return int(n.homes[id].plan.get("lead", 0)) == me().id, 3.0),
		"the guest's copy sees the resident get up to come along")
	var start := Vector3(0.45, 1.3, -42.6)
	for i in 16:
		me().teleport(start + Vector3(0, 0, 0.7 * (i + 1)))
		await wait(0.25)
	await wait(3.0)
	record = n.homes[id]
	var at: Vector3 = NeighbourPose.read(record.plan).at
	var gap := at.distance_to(me().global_position)
	check(gap > 1.0 and gap < 3.2 and at.z < me().global_position.z and n.actors[id].position.distance_to(at) < 0.3,
		"on the guest's own copy the companion ends close behind (%.1f m)" % gap)
	_write("walk-walked", var_to_str(at))
	await until(func() -> bool: return _seen("walk-agreed"), 10.0)
	var seat := me().global_position
	me().sit_at(seat + Vector3.UP * 0.45, me().yaw, seat)
	_write("walk-sat", "")
	await until(func() -> bool: return _seen("walk-sat-ok"), 20.0)
	me().stand_up()
	# Back the way we came, past the companion.
	var turn := me().global_position
	for i in 9:
		me().teleport(turn + Vector3(0, 0, -0.7 * (i + 1)))
		await wait(0.25)
	await wait(3.5)
	at = NeighbourPose.read(n.homes[id].plan).at
	gap = at.distance_to(me().global_position)
	check(int(n.homes[id].plan.get("lead", 0)) == me().id and gap > 1.0 and gap < 3.2,
		"after the guest stands up and walks on, the companion follows again (%.1f m)" % gap)
	_write("walk-on", "")
	for i in 3:
		me().teleport(me().global_position + Vector3(0, 0, -0.7))
		await wait(0.25)
	_write("walk-leaving", "")
	Net.leave()
	await wait(0.4)
	await until(func() -> bool: return _seen("walk-left-ok"), 20.0)
	Net.join(address)
	if not await until(func() -> bool: return Net.active and world.me != null and n.homes.has(id), 16.0):
		check(false, "the guest came back")
		return
	world.clock.set_process(true)
	await wait(0.3)
	var standing: Vector3 = NeighbourPose.read(n.homes[id].plan).at
	await _point(standing, Vector3(0.0, 0.0, 1.42), 0.78)
	await tap("interact")
	await until(func() -> bool: return not n.talk.panel.is_empty(), 2.0)
	await _answer(_button("follow"))
	check(await until(func() -> bool: return int(n.homes[id].plan.get("lead", 0)) == me().id, 3.0), "the guest asks again and they come")
	_write("walk-again", "")
	await until(func() -> bool: return _seen("contest-ready"), 20.0)
	await _point(Vector3(0.1, 1.3, -44), Vector3(0.0, 0.0, -1.42), 0.78)
	await tap("interact")
	await until(func() -> bool: return not n.talk.panel.is_empty(), 2.0)
	var ask := _button("follow")
	# Past the talk rate limit, so the answer is judged on who asked first.
	await wait(0.32)
	_write("contest-open", "")
	await until(func() -> bool: return _seen("contest-go"), 10.0)
	if ask >= 0:
		n.talk.answer(ask)
	await wait(1.2)
	_write("contest-guest", "\n".join(_lines))
	n.talk.close()


func _guest_id() -> int:
	for peer: int in world.players:
		if peer != 1:
			return peer
	return 0


## Wait, keeping the host's companions going on world time.
func _ticking(done: Callable, seconds: float) -> bool:
	return await until(func() -> bool:
		n.company.tick(get_physics_process_delta_time())
		return done.call(), seconds)


func _seen(key: String) -> bool:
	return FileAccess.file_exists(_sync.path_join(key))


func _read(key: String) -> String:
	return FileAccess.get_file_as_string(_sync.path_join(key))


func _write(key: String, value: String) -> void:
	var f := FileAccess.open(_sync.path_join(key), FileAccess.WRITE)
	f.store_string(value)
	f.close()
