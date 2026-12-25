extends "res://tests/from_012.gd"
## tools/test.sh join: the parts that were joined in 0.15.0, seen from an old world. Somebody who
## had bought everything opens a world of 0.13.0: gear that got cheaper pays back once, ideas that
## are gone left something in their place, and the doubles that left the menu stand, move and pay
## back. Then sparks beside a sprinkler, sails on a turbine and salt from the sun.

const PAD := Vector3(0, Pieces.DATUM, -45)
var b: Base


func _ready() -> void:
	await start()
	quiet = true
	b = world.base
	_an_old_pack()
	_an_old_world()
	Net.play_solo()
	await wait(0.3)
	world.lurker.set_physics_process(false)
	begin_watch()
	await _paid_back()
	_ideas()
	await _doubles()
	await _again()
	await _sprinkler()
	await _turbine()
	_salt()
	Net.leave()
	await get_tree().process_frame
	finish()


## The pack of 0.13.0, as if they had bought the whole line and every first tool in Gear.
func _an_old_pack() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/from_013/s.json"))
	data.merge({"money": 100, "line_level": 8, "gear": {"fins": 3, "pack": 1, "axe": 2, "pick": 1}, "world_rules": [{}, {}, {}]}, true)
	data.hotbar = ["rod", "piece:music_box", "piece:wall", "", "", "", "", "", ""]
	data.erase("gear_deal")
	var file := FileAccess.open(Save.path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	Save.load_file()


func _an_old_world() -> void:
	var at := World.world_path(Save.world_slot)
	var file := FileAccess.open(at, FileAccess.READ)
	var data: Dictionary = file.get_var()
	file.close()
	data.ideas = ["windows", "saw", "first_sparks", "sun_sparks", "wind_sparks", "tide_sparks", "home_sparks", "kettle_water", "flippers", "copper_tools", "storage"]
	data.old_ideas = false
	file = FileAccess.open(at, FileAccess.WRITE)
	file.store_var(data)
	file.close()


func _paid_back() -> void:
	var back := 13530 + 70 + 100 + 85 + 95
	check(Save.money == 100 + back and Save.line_length() == 95.0, "the longest line is 95 m now, and $%d of what was paid came back ($%d)" % [back, Save.money])
	check(Save.gear_level("fins") == 3 and Save.slots() == 22 and Save.gear_level("axe") == 2 and Save.gear_level("pick") == 1, "every other step is still there")
	check(await until(func() -> bool: return Array(seen.keys()).any(func(k: String) -> bool: return "You got $%d back" % back in k), 3.0) and Save.gear_deal.back == 0, "one line says so, once (%d, %s)" % [Save.gear_deal.back, main.hud._note.text])


func _ideas() -> void:
	check(Ideas.has("wind") and Ideas.has("sprinkler") and Ideas.has("flowers") and Ideas.has("cosy_corners") and Ideas.has("tide_sparks") and not Ideas.has("lathe"), "a world with sails, a pump and a kettle still has wind power, the sprinkler and cosy corners instead")
	for old: String in Ideas.MOVED:
		check(not Ideas.bought.has(old) and not Ideas.LIST.has(old) and Ideas.MOVED[old].all(func(id: String) -> bool: return Ideas.LIST.has(id)), "%s is gone for good" % old)
	for kind: String in Pieces.OLD:
		check(Pieces.LIST.has(kind) and not Pieces.LIST[kind].has("tab") and Ideas.for_piece(kind).is_empty(), "the hammer doesn't offer a %s" % Pieces.LIST[kind].name.to_lower())
	check(Save.hotbar[1] == "piece:music_box", "but one that was on the hotbar stays there")


## Each of the doubles stands where it stood, works, comes down for what it cost and can be put up again.
func _doubles() -> void:
	var works := {"garden_pump": "E  Turn", "sail_wheel": "Sail wheel", "string_lights": "E  Turn", "music_box": "E  Play music", "kettle_still": "Kettle still", "tall_clock": "in the "}
	Save.pack = {}
	for kind: String in works:
		var p := first(kind)
		check(p != null, "the %s from 0.13.0 still stands" % kind)
		if p == null:
			continue
		var at := p.pos
		var yaw := p.yaw
		var words := ""
		me().hold("rod")
		for side: Vector3 in [Vector3(0.9, 0.3, 1.5), Vector3(-0.9, 0.3, 1.5), Vector3(0.9, 0.3, -1.5), Vector3(-1.5, 0.3, 0.3)]:
			me().teleport(p.at() + side)
			await wait(0.12)
			for part: Vector3 in [Vector3(0, 0.55, 0), Vector3(1.42, 0.9, 0), Vector3(-1.42, 0.9, 0)]:
				face(p.node.to_global(part))
				await wait(0.12)
				words = me().hands.prompt
				if words.contains(works[kind]):
					break
			if words.contains(works[kind]):
				break
		check(words.contains(works[kind]), "and works: %s" % words.replace("\n", " / "))
		if kind == "kettle_still":
			p.data.salt = 0
		Save.pack = {}
		var cost := b._refund_cost(p)
		me().hold("hammer")
		me().hands.builder.choose("")
		await wait(0.25)
		if me().hands.builder.target != p.id:
			print("  (%s is behind something, taken down by hand)" % kind)
			b.take_down(p.id)
			me().hands.builder.choose(kind)
		else:
			await tap("take_down")
		check(await until(func() -> bool: return not b.pieces.has(p.id), 2.0), "X takes it down")
		await wait(0.2)
		if Controls.block() and Save.count(PieceItems.id(kind)) == 1:
			check(PieceItems.apart(kind) == "" and Save.pack == cost, "as itself, worth what it cost: %s" % Items.list_text(Save.pack))
		else:
			check(Save.pack == cost, "for what it cost: %s" % Items.list_text(Save.pack))
			check(me().hands.builder.kind == kind or Controls.block(), "and the hammer holds it")
		if cost.is_empty():
			Save.pack = Pieces.LIST[kind].cost.duplicate()        # this one was built where building is free
		var why := b.build(kind, Vector3i.ZERO, 0, at, yaw)
		if why.contains("in the way"):             # it hung into something in the old world already
			at = Vector3(0, Scenery.DECK, -56)
			me().teleport(at + Vector3(0, 0.1, 3.0))
			await wait(0.2)
			why = b.build(kind, Vector3i.ZERO, 0, at, yaw)
		await wait(0.2)
		check(why.is_empty() and first(kind) != null and first(kind).pos.distance_to(at) < 0.1, "so it can stand again (%s, %s)" % [why, first(kind).pos - at if first(kind) != null else Vector3.INF])
		me().hold("rod")


func _again() -> void:
	var money := Save.money
	world.save_world()
	Save.store(false)
	Net.leave()
	await wait(0.2)
	Save.load_file()
	Net.play_solo()
	await wait(0.3)
	world.lurker.set_physics_process(false)
	check(Save.money == money and Save.gear_deal.back == 0 and Ideas.has("wind") and not Ideas.bought.has("wind_sparks"), "opened again, nothing is paid twice and the ideas stay")


func _bed_row(id: int, z: float) -> Array:
	return _row(id, "planter", z, {"crop": "potato", "grown": 0.1, "water": 0.0})


func _row(id: int, kind: String, z: float, data := {}) -> Array:
	var at := PAD + Vector3(0, 0, z)
	return [id, kind, Pieces.cell_of(at + Vector3.UP * 0.1), 0, at, 0.0, data]


## Put sparks beside it and it gets better.
func _sprinkler() -> void:
	b.set_physics_process(false)
	var rows := [_row(1, "sprinkler", 0), _row(2, "barrel", -1.4, {"water": 20}), _bed_row(3, 3.0), _bed_row(4, 7.5), _bed_row(5, -10.5)]
	b.load_state(rows.duplicate(true))
	b.power.rebuild()
	b.power.step(1.0, Clock.now)
	b._run(0.5, false)
	check(b.pieces[3].data.moisture > 0.4 and b.pieces[4].data.moisture < 0.2, "by itself a sprinkler waters 4.5 m round it")
	me().hold("rod")
	me().teleport(PAD + Vector3(1.3, 0.1, 0.6))
	b.set_physics_process(true)
	await wait(0.2)
	b.set_physics_process(false)
	face(b.pieces[1].pos + Vector3.UP * 0.3)
	await wait(0.15)
	var alone := me().hands.prompt
	check(alone.contains("or 9 m with sparks"), "it says what sparks would do: %s" % alone)
	b.load_state(rows.duplicate(true) + [_row(6, "spark_jar", 1.2, {"sparks": 100.0})])
	b.power.rebuild()
	for i in 4:
		b.power.step(1.0, Clock.now + i)
		b._run(0.5, false)
	check(b.pieces[4].data.moisture > 0.4 and b.pieces[5].data.moisture < 0.2, "with a jar beside it 9 m, and no further (%.2f, %.2f)" % [b.pieces[4].data.moisture, b.pieces[5].data.moisture])
	var used: float = 100.0 - b.pieces[6].data.sparks
	check(used > 0.4 and used < 1.6, "for %.1f sparks" % used)
	check(PowerWords.sprinkler(b, b.pieces[1]) == "Sprinkler on sparks, reaches 9 m", "and says so: %s" % PowerWords.sprinkler(b, b.pieces[1]))
	b._remove(2)
	await wait(0.05)
	check(PowerWords.sprinkler(b, b.pieces[1]).contains("needs a barrel or a still within 9 m"), "without water it says what it needs")


## One wind piece, two looks.
func _turbine() -> void:
	b.load_state([_row(1, "turbine", 0), _row(2, "spark_jar", 2.0, {"sparks": 10.0})])
	b.power.rebuild()
	await wait(0.1)
	var p: Base.Piece = b.pieces[1]
	me().hold("rod")
	me().teleport(PAD + Vector3(0.2, 0.1, 1.7))
	await wait(0.2)
	face(p.pos + Vector3.UP * 1.2)
	await wait(0.2)
	check(me().hands.prompt.contains("E  Change to cloth sails"), "the wind turbine offers its other look: %s" % me().hands.prompt.replace("\n", " / "))
	var before := b.power.wind_at(p.at(), Clock.now)
	await tap("interact")
	await wait(0.2)
	check(p.data.get("sails", false) and p.parts.has("spark_detail") and p.node.get_child_count() > 2 and me().hands.prompt.contains("E  Change to blades"), "E puts sails on: %s" % me().hands.prompt.replace("\n", " / "))
	b.power.step(1.0, Clock.now)
	check(before <= 0.0 or b.power._meters.get(1, Vector4i.ZERO).x > 0, "and it makes what it made")
	await wait(0.6)
	await tap("interact")
	await wait(0.2)
	check(not p.data.get("sails", true) and not p.parts.has("spark_detail"), "and off again")


## The sun still leaves the salt the kettle still used to be needed for.
func _salt() -> void:
	b.load_state([_row(1, "sun_still", 0, {"water": 0, "brine": 16.0}), _row(2, "water_tank", 3.0, {"water": 0})])
	for i in 400:
		b.water.step(1.0, Clock.DAY * 0.28, false)
	var still: Base.Piece = b.pieces[1]
	check(int(still.data.get("salt", 0)) == 2 and Waterworks.fills(b.pieces[2]) + Waterworks.fills(still) >= 15, "sixteen fills in the sun: fresh water and %d sea salt" % int(still.data.get("salt", 0)))
	me().teleport(PAD + Vector3(0, 0.1, 1.6))
	Save.pack = {}
	b.water.ask(1, "salt")
	check(Save.count("sea_salt") == 2 and int(still.data.salt) == 0, "and E takes it")
