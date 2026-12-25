extends "res://tests/base.gd"
## tools/test.sh power

const PAD := Vector3(0, Pieces.DATUM, -45)
const PORT := 24631

var grid: Power
var role := ""
var port := PORT


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--port="):
			port = arg.trim_prefix("--port=").to_int()
	await start()
	b = world.base
	grid = b.power
	if role:
		Save.player_name = role.capitalize()
		if role == "host":
			await _host()
		else:
			await _guest()
		finish()
		return
	Net.play_solo()
	open_test_ideas()
	await wait(0.2)
	world.lurker.set_physics_process(false)
	b.set_physics_process(false)
	await _topology()
	_balance_days()
	await _ground_and_words()
	_machines_and_pump()
	_dock()
	await _power_picker()
	_benchmark()
	finish()


func _row(id: int, kind: String, at: Vector3, data := {}) -> Array:
	return [id, kind, Pieces.cell_of(at + Vector3.UP * 0.1), 0, at, 0.0, data]


func _floor(id: int, x: int, z := -15) -> Array:
	return _row(id, "floor", Pieces.center(Vector3i(x, 0, z)))


func _at(x: float, z := 0.0) -> Vector3:
	return PAD + Vector3(x, 0, z)


func _topology() -> void:
	var scene := [
		_floor(1, -1), _floor(2, 2),
		_row(3, "spark_jar", _at(-3), {"sparks": 117.5}),
		_row(4, "spark_jar", _at(6)), _row(5, "petal_lamp", _at(5.2, -0.55)),
		_floor(6, 7), _row(7, "wire_post", _at(21)),
		_row(8, "unknown_from_a_mod", _at(0)),
	]
	b.load_state(scene.duplicate(true))
	check(grid._grids.size() == 3, "nearby pieces on separate decks are separate grids")
	b._add(9, "floor", Vector3i(1, 0, -15), 0, Vector3.ZERO, 0.0, {}, false)
	grid.rebuild()
	check(grid._grids.size() == 3, "a deck may touch another deck while the appliances are still out of reach")
	b._add(10, "wire_post", Vector3i.ZERO, 0, _at(0, -1.0), 0.0, {}, false)
	grid.rebuild()
	check(grid._grids.size() == 2, "a post extends the grid across touching floors")
	b._remove(9)
	grid.rebuild()
	check(grid._grids.size() == 3, "taking the joining floor down splits the grid")
	me().teleport(_at(-10))
	check(grid.connect_ends(3, 4) != "", "the player must be within reach of both cable ends")
	me().teleport(_at(1.5))
	check(grid.connect_ends(3, 7) != "", "a cable cannot span more than 16 m")
	grid._wire(3, 4, false, {"stone": 999}, {})
	check(not b.pieces[3].data.has("power_links"), "the host rejects an invalid payment")
	stock({"rope": 2, "copper": 4})
	Save.tools.append("hammer")
	me().hold("hammer")
	me().hands.builder.choose("power_cable")
	me().teleport(_at(1.15, 0.70) + Vector3.UP * 0.15)
	await wait(0.2)
	face(Power.pin(b.pieces[3]))
	await tap("reel")
	check(me().hands.builder._wire_from == 3, "the first cable click selects its post")
	face(Power.pin(b.pieces[4]))
	await wait(0.1)
	var look: CablePreview = me().hands.builder._cable_look
	check(look.visible and look._line.visible and me().hands.prompt.begins_with("LMB  Hang cable, ") and look._rings.multimesh.instance_count >= 2, "a cable follows the aim from the first end, rings mark the ends, and the prompt says how long")
	check(look.run(b, 3, b.pieces[7], Vector3.ZERO, me().eye(), 0.0).begins_with("Too far, 24 m of 16"), "a cable to an end out of reach says how far it is")
	await tap("reel")
	grid.rebuild()
	var wire := Vector2i(3, 4)
	check(me().hands.builder._wire_from == 0 and grid.wires.has(wire), "the second cable click hangs the cable")
	me().hands.builder.choose("")
	await wait(0.05)
	check(not look.visible, "the cable preview goes away with the cable")
	check(grid.wires.has(wire) and grid._grids.size() == 2 and Save.count("copper") == 2, "the cable joins the decks and costs the right materials")
	grid.step(1.0, Clock.DAY * 0.9)
	check(grid._flow.get(wire, 0) > 0 and grid._rate[5] == 1.0, "the cable glows when the far lamp draws from the jar")
	world.save_world()
	var charge: float = b.pieces[3].data.sparks
	b.reset()
	world.load_world()
	check(grid.wires.has(wire) and is_equal_approx(charge, b.pieces[3].data.sparks) and b.strangers.size() == 1, "world save restores cable, charge and unknown pieces")
	grid._elapsed += 1.0
	check(grid.connect_ends(3, 4).is_empty(), "picking the same ends takes the cable down")
	grid.rebuild()
	check(grid.wires.is_empty() and grid._grids.size() == 3 and Save.count("copper") == 4, "unhanging splits the grid and returns the copper")


func _balance_days() -> void:
	b.load_state([
		_row(1, "sunflower_panel", _at(-0.6, -1.4)),
		_row(2, "spark_jar", _at(0.8, -2.2)),
		_row(3, "petal_lamp", _at(0.2, 1.9)),
		_row(4, "dusk_sensor", _at(0.0, 3.1)),
	])
	var filled := false
	var dim := false
	var resumed := false
	var bounded := true
	var lamp_off_in_sun := true
	for i in int(Clock.DAY * 4.0):
		grid.step(1.0, i, false)
		var charge: float = b.pieces[2].data.sparks
		var rate: float = grid._rate[3]
		bounded = bounded and charge >= 0.0 and charge <= 180.0
		filled = filled or is_equal_approx(charge, 180.0)
		var sun := Clock.sun(i)
		if sun < -0.2:
			dim = dim or rate < 0.95
			resumed = resumed or (dim and rate >= 0.95)
		elif sun > 0.2:
			lamp_off_in_sun = lamp_off_in_sun and rate == 0.0
	check(filled and dim and resumed and bounded, "four days: jar fills, drains, and lights come back, with charge in bounds")
	check(lamp_off_in_sun, "the dusk sensor keeps lights off in the sun")
	var roof := Vector3i(0, 1, -15)
	b._add(5, "roof", roof, 0, Vector3.ZERO, 0.0, {}, false)
	grid.rebuild()
	grid.step(1.0, Clock.DAY * 0.34)
	check(grid._meters[1].x == 0, "a roof over the solar flower shades it")
	check(Power.tide_at(Vector3.ZERO, 15.0) > Power.tide_at(Vector3.ZERO, 3.0) and Power.tide_at(Vector3(480, 0, 0), 3.0) > Power.tide_at(Vector3.ZERO, 3.0), "the tide wheel benefits from depth and the outer current")


func _machines_and_pump() -> void:
	var job := recipe_at("printer", "tugboat")
	b.load_state([
		_row(1, "printer", _at(-0.2), {"queue": [job], "left": 16.0}),
		_row(2, "spark_bank", _at(0.45, -2.8)),
		_row(3, "garden_pump", _at(0.30, 3.9)),
		_row(4, "barrel", _at(0.55, 5.6), {"water": 2}),
		_row(5, "planter", _at(0.0, 2.0), {"crop": "potato", "grown": 0.1, "water": 0.0}),
		_row(6, "power_switch", _at(-0.32, 1.0)),
		_row(7, "music_box", _at(0.45, -1.4)),
	])
	var printer: Base.Piece = b.pieces[1]
	me().teleport(_at(-0.5, 1.7))
	grid.step(1.0, Clock.DAY * 0.92)
	b._advance(printer, 2.0)
	check(is_equal_approx(printer.data.left, 14.0), "an empty grid pauses the boost, and the printer runs by hand at its old speed")
	me().teleport(_at(0.5, 12.0))
	grid.step(1.0, Clock.DAY * 0.92)
	b._advance(printer, 2.0)
	check(is_equal_approx(printer.data.left, 14.0), "an unattended unpowered printer keeps the whole job in its queue")
	b.pieces[2].data.sparks = 360.0
	for i in 7:
		grid.step(1.0, Clock.DAY * 0.92 + i)
		if b._advance(printer, 1.0):
			b._tell(printer)
	check(printer.data.get("out", {}).get("tugboat") == 1, "a powered unattended printer finishes at twice the hand speed")
	check(b.pieces[4].data.water == 1 and absf(b.pieces[5].data.moisture - Garden.AUTO_WATER) < 0.01, "the pump waters a dry crop and uses a barrel measure")
	me().teleport(_at(-0.46, -1.3))
	b.ask(7, "power_toggle")
	grid.step(1.0, Clock.DAY * 0.92)
	var box: Base.Piece = b.pieces[7]
	PowerLooks.music(box, grid._rate[7], me().camera)
	var tune: AudioStreamPlayer3D = box.parts.get("spark_music")
	check(tune != null and tune.playing and tune.stream.get_length() > 6.0, "the powered music box plays its generated loop with the dummy driver")
	grid._elapsed += 1.0
	me().teleport(_at(-0.6, 1.6))
	b.ask(6, "power_toggle")
	grid.step(1.0, Clock.DAY * 0.92)
	check(not b.pieces[6].data.power_on and grid._rate[3] == 0.0, "the switch turns off appliances without emptying the jar")


## A flat bit of beach, away from the pier.
func _sand() -> Vector3:
	for a in 600:
		var at := Vector3(cos(a * 0.05) * (26.0 + a * 0.02), 0, sin(a * 0.05) * (26.0 + a * 0.02))
		at.y = world.terrain.height(at.x, at.z)
		if at.y > 0.6 and at.y < 4.0 and world.terrain.slope(at.x, at.z) < 0.25 and not world.terrain.is_cut(at.x, at.z) and b._surface_under(at) == world.ground_at(at + Vector3.UP * 0.6):
			return at
	return Vector3.INF


func _on_sand(sand: Vector3, x: float, z: float) -> Vector3:
	var at := sand + Vector3(x, 0, z)
	at.y = world.terrain.height(at.x, at.z)
	return at


func _ground_and_words() -> void:
	var sand := _sand()
	check(sand.is_finite(), "found a flat bit of beach for ground pieces")
	if not sand.is_finite():
		return
	var copper := recipe_at("kiln", "copper")
	b.load_state([
		_row(1, "hand_crank", _on_sand(sand, 0, 0)),
		_row(2, "shell_lamp", _on_sand(sand, 2.4, 0)),
		_row(3, "kiln", _on_sand(sand, -2.6, 1.0), {"queue": [copper], "left": 9.0}),
		_row(4, "spark_jar", _on_sand(sand, 0, 2.4), {"sparks": 90.0}),
		_row(5, "wire_post", _on_sand(sand, 0.4, -2.2)),
	])
	grid.rebuild()
	var one: Power.Grid = grid._grid_of[1]
	check(grid._grid_of[2] == one and grid._grid_of[3] == one and grid._grid_of[4] == one, "a crank, lamp, kiln and jar on the sand share one grid")
	grid.step(1.0, Clock.DAY * 0.92)
	var kiln: Base.Piece = b.pieces[3]
	check(PowerWords.station(grid, kiln) == "On sparks, 1.75× as fast", "a kiln drawing from the jar says it runs on sparks and how much faster")
	check(Making.prompt(kiln, b) == "Kiln, copper, on sparks, 1.75× as fast", "and so does one look at it, in one line: %s" % Making.prompt(kiln, b))
	check(grid.title(b.pieces[4]).begins_with("Spark jar, ") and grid.title(b.pieces[4]).contains(" of 180 sparks, ") and grid.title(b.pieces[4]).ends_with(" s left"), "a jar says how full it is, and how long that lasts: %s" % grid.title(b.pieces[4]))
	check(grid.title(b.pieces[5]) == "Cable post, no cable on it yet", "a post without a cable says so")
	_wrong_first(sand)
	check(kiln.parts.has("spark_bulb") and kiln.parts.spark_bulb.visible, "a station on a grid wears its spark bulb")
	check(grid.trouble(b.pieces[1]).is_empty() and grid.trouble(b.pieces[2]).is_empty(), "a crank and a lamp with nothing wrong only have their keys")
	var panels: Panels = main.hud.panels
	panels.open("station", 3)
	await wait(0.15)
	var frame: Control = panels.get_child(0).get_child(0)
	var lines := panels.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree())
	var spark: Array = lines.filter(func(l: Label) -> bool: return l is PowerWords.Line)
	var timed: Array = lines.filter(func(l: Label) -> bool: return l.text.ends_with(" s") and l.text.strip_edges().is_valid_int() == false and l.text.strip_edges().trim_suffix(" s").is_valid_int())
	var inside: bool = not spark.is_empty() and frame.get_global_rect().encloses(spark[0].get_global_rect())
	check(inside and spark[0].text.begins_with("On sparks") and not timed.is_empty() and timed[0].text.strip_edges() == "6 s" and frame.size == Vector2(900, 600), "the station window says it runs on sparks and how long a job takes now")
	panels.close()
	b.load_state([
		_row(1, "kiln", _on_sand(sand, 0, 0), {"queue": [copper], "left": 9.0}),
		_row(2, "printer", _on_sand(sand, 3.0, 0), {"queue": [recipe_at("printer", "tugboat")], "left": 16.0}),
		_row(3, "shell_lamp", _on_sand(sand, 0, 3.0)),
	])
	me().teleport(sand + Vector3(0, 0, 30))
	grid.step(1.0, Clock.DAY * 0.92)
	check(PowerWords.station(grid, b.pieces[1]) == "By hand. Sparks would make it 1.75× as fast", "a kiln with no grid says what sparks would do")
	check(PowerWords.station(grid, b.pieces[2]) == "Paused till someone comes close. Sparks would run it by itself, 2× as fast", "a printer left alone says why it stopped: %s" % PowerWords.station(grid, b.pieces[2]))
	check(Making.prompt(b.pieces[2], b) == "3D printer, little tugboat, paused till someone comes close", "in one line too: %s" % Making.prompt(b.pieces[2], b))
	check(grid.trouble(b.pieces[3]) == PowerWords.NO_GRID, "a lamp with nothing to draw from says how to fix it")
	check(not b.pieces[1].parts.spark_bulb.visible, "a station with no sparks near has no bulb")
	var night := 0.0
	while Clock.sun(night) > -0.1:
		night += 5.0
	var was := Clock.now
	Clock.now = night
	b.load_state([_row(1, "sunflower_panel", _on_sand(sand, 0, 0))])
	grid.step(1.0, night)
	check(grid.title(b.pieces[1]) == "Sun flower, folded up for the night", "a sun flower at night says it's asleep")
	Clock.now = was


func recipe_at(kind: String, item: String) -> int:
	for i in Items.RECIPES.size():
		if Items.RECIPES[i].at == kind and Items.RECIPES[i].gives == item:
			return i
	return -1


func _dock() -> void:
	Power.KINDS["table"] = {"draw": 3.0, "external": true}
	b.load_state([
		_row(1, "table", _at(0)),
		_row(2, "spark_jar", _at(0, -3.0), {"sparks": 4.0}),
	])
	grid.step(1.0, Clock.now)
	var first := Power.take(1, 2.0)
	var next := Power.take(1, 100.0)
	grid.step(1.0, Clock.now + 1.0)
	var last := Power.take(1, 100.0)
	check(first == 2.0 and next == 1.0 and last == 1.0 and b.pieces[2].data.sparks == 0.0, "a code consumer gets only what exists and cannot go over its rate")
	Power.KINDS.erase("table")
	grid.invalidate()


func _power_picker() -> void:
	var heard: Array[String] = []
	var listen := func(line: String) -> void: heard.append(line)
	world.idea_message.connect(listen)
	world._set_ideas(Ideas.bought.keys(), "first_sparks", Net.my_id())
	world.idea_message.disconnect(listen)
	check(heard.size() == 2 and heard[1].begins_with("In your pack: ") and heard[1].contains("hand crank by your workbench"), "buying First sparks brings the first piece and says what to do with it (%s)" % [heard])
	var panels: Panels = main.hud.panels
	panels.open_idea("first_sparks")
	await wait(0.15)
	for id: String in Ideas.LIST:
		var tip: String = Ideas.LIST[id].get("tip", "")
		if tip:
			panels._tell(tip)
			var room: Label = panels._info
			var wide := room.get_theme_font("font").get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, room.get_theme_font_size("font_size")).x
			check(wide <= room.size.x, "the %s tip fits the ideas window" % id)
	panels.close()
	panels.tab = "Power"
	panels.open("build")
	await wait(0.15)
	var frame: Control = panels.get_child(0).get_child(0)
	var names := {}
	var spills := PackedStringArray()
	for card: Button in panels.find_children("*", "Button", true, false):
		for words: Label in card.find_children("*", "Label", true, false):
			names[words.text] = true
			var width := words.get_theme_font("font").get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, words.get_theme_font_size("font_size")).x
			if not card.get_global_rect().grow(1).encloses(words.get_global_rect()) or width > words.size.x + 1:
				spills.append(words.text)
	var all := true
	for kind: String in PowerLooks.NEW:
		if Pieces.LIST[kind].has("tab"):          # the old big jar only stands in older worlds
			all = all and names.has(Pieces.LIST[kind].name)
	check(frame.size == Vector2(900, 600) and all and spills.is_empty(), "all power cards fit the 900×600 picker %s" % [spills])
	panels.close()


func _benchmark() -> void:
	b.reset()
	var id := 1
	for x in 20:
		for z in 14:
			b._put(id, "floor", Vector3i(x + 18, 0, z - 25), 0, Vector3.ZERO, 0.0, {})
			id += 1
	var job := recipe_at("printer", "tugboat")
	for i in 120:
		var at := Pieces.center(Vector3i(18 + i / 14, 0, -25 + i % 14))
		var kind := "spark_bank" if i >= 100 else "printer"
		var data := {"sparks": 700.0} if i >= 100 else {"queue": [job], "left": 16.0}
		b._put(id, kind, Vector3i.ZERO, 0, at, 0.0, data)
		id += 1
	var start_us := Time.get_ticks_usec()
	grid.rebuild()
	var rebuild_us := Time.get_ticks_usec() - start_us
	start_us = Time.get_ticks_usec()
	grid.step(1.0, Clock.now, false)
	var step_us := Time.get_ticks_usec() - start_us
	check(b.pieces.size() == 400 and grid.devices.size() == 120 and grid._rate[281] == 1.0, "400 pieces with 100 loaded machines share a grid")
	print("POWER 400 pieces, 100 machines: rebuild %.3f ms, step %.3f ms" % [rebuild_us * 0.001, step_us * 0.001])
	check(rebuild_us < 50000 and step_us < 12000, "rebuild under 50 ms and one power step under 12 ms")


func _host() -> void:
	check(Net.host({"port": port, "rules": {"free_ideas": true}}).is_empty(), "opened power test world")
	world.lurker.set_physics_process(false)
	me().teleport(_at(-0.7, 1.8))
	stock({"plank": 20, "copper": 12, "gear": 4, "glass": 8, "rope": 5, "wood": 6})
	check(b.why_not("hand_crank", Vector3i.ZERO, 0, _at(0), 0.0).is_empty(), "a crank goes anywhere, no bench needed")
	check(b.build("workbench", Vector3i.ZERO, 0, _at(0, -4.0), 0.0).is_empty(), "host builds a bench")
	check(b.build("hand_crank", Vector3i.ZERO, 0, _at(0), 0.0).is_empty(), "host builds a crank")
	await wait(0.45)
	check(b.build("spark_jar", Vector3i.ZERO, 0, _at(0, -2.0), 0.0).is_empty(), "host builds a jar")
	check(grid.connect_ends(2, 3).is_empty(), "host hangs a cable before the guest joins")
	check(await until(func() -> bool: return world.players.size() == 2, 25.0), "guest joins with power support")
	await wait(0.5)
	var peer := 0
	for id: int in world.players:
		if id != 1:
			peer = id
	check(Net.people.get(peer, {}).get("power", false), "host knows the guest supports power")
	check(await until(func() -> bool: return b.pieces.size() == 4, 12.0), "host sees a new lamp placed by the guest")
	var crank: Base.Piece = b.pieces[2]
	var jar: Base.Piece = b.pieces[3]
	me().teleport(_at(-0.65, -1.6))
	face(crank.pos + Vector3.UP * 0.7)
	press("interact")
	check(await until(func() -> bool: return grid._meters.get(crank.id, Vector4i.ZERO).x == 120, 10.0), "two players together make twelve sparks per second")
	check(jar.data.sparks > 0.0, "the host charges the jar from the two cranks")
	press("interact", false)
	check(await until(func() -> bool: return grid._meters.get(crank.id, Vector4i.ZERO).x == 60, 8.0), "letting go leaves only the guest cranking")
	check(await until(func() -> bool: return grid._meters.get(crank.id, Vector4i.ZERO).x == 0, 12.0), "generation stops when the second player lets go")
	check(await until(func() -> bool: return world.players.size() == 1, 10.0), "power guest leaves cleanly")


## What's wrong with a grid wins over how much there is.
func _wrong_first(sand: Vector3) -> void:
	var was := b.save_state()
	for row: Array in [
		[[_row(1, "spark_jar", _on_sand(sand, 0, 0), {"sparks": 0.0})], "Spark jar, nothing makes sparks close by yet"],
		[[_row(1, "spark_jar", _on_sand(sand, 0, 0), {"sparks": 60.0})], "Spark jar, nothing uses its sparks yet"],
		[[_row(1, "spark_jar", _on_sand(sand, 0, 0), {"sparks": 60.0}), _row(2, "shell_lamp", _on_sand(sand, 2.4, 0)), _row(3, "power_switch", _on_sand(sand, 0, 2.4), {"power_on": false})], "Spark jar, switched off"],
		[[_row(1, "spark_jar", _on_sand(sand, 0, 0), {"sparks": 0.0}), _row(2, "shell_lamp", _on_sand(sand, 2.4, 0)), _row(3, "hand_crank", _on_sand(sand, 0, 2.4))], "Spark jar, out of sparks"],
	]:
		b.load_state(row[0])
		grid.rebuild()
		grid.step(0.1, Clock.DAY * 0.92)
		check(grid.title(b.pieces[1]) == row[1], "%s" % grid.title(b.pieces[1]))
	b.load_state(was)
	grid.rebuild()
	grid.step(1.0, Clock.DAY * 0.92)


func _guest() -> void:
	await wait(3.0)
	check(Net.join("127.0.0.1:%d" % port).is_empty(), "connected to the power host")
	check(await until(func() -> bool: return b.pieces.size() == 3, 20.0), "guest receives the crank and jar in the world snapshot")
	if b.pieces.size() != 3:
		return
	check(grid.wires.has(Vector2i(2, 3)), "guest receives the host's cable")
	var crank: Base.Piece = b.pieces[2]
	me().teleport(_at(0.65, 1.8))
	await wait(0.4)
	stock({"plank": 3, "copper": 2, "glass": 2})
	check(b.build("shell_lamp", Vector3i.ZERO, 0, _at(0, 3.0), 0.0).is_empty(), "guest requests a lamp")
	check(await until(func() -> bool: return b.pieces.size() == 4, 6.0), "guest receives the host-approved lamp")
	face(crank.pos + Vector3.UP * 0.7)
	press("interact")
	check(await until(func() -> bool: return grid._meters.get(crank.id, Vector4i.ZERO).x == 120, 9.0), "guest sees the same twelve-spark reading")
	check(grid._meters.get(4, Vector4i.ZERO).y == 100 and grid.trouble(crank) == "12 sparks a second", "guest sees the lit lamp and what the two of them make")
	await wait(3.0)
	press("interact", false)
	await wait(2.5)
	Net.leave()
	await wait(0.4)
