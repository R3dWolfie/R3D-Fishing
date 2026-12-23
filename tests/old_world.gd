extends "res://tests/all_parts.gd"
## Writes a world and a save with one of everything the hammer builds, for the from_... test of the
## next version. Run it with the code of the version that wrote such worlds:
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/old_world.tscn -- --save=/some/folder/s.json
## and put s.json, s_world1.sav and s_was.bin into tests/from_XXX of the new one.

const WIDE := 18
var rows: Array = []
var next := 1000


func row(kind: String, cell: Vector3i, dir: int, pos: Vector3, yaw: float, data := {}) -> int:
	next += 1
	rows.append([next, kind, cell, dir, pos, yaw, data])
	return next


func _ready() -> void:
	quiet = true
	await start()
	b = world.base
	Save.player_name = "Hazel"
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_building": true, "free_ideas": true}
	Net.play_solo()
	await wait(0.5)
	world.lurker.set_physics_process(false)
	Clock.now = Clock.DAY * 9.4
	begin_watch()
	# The home on the sea floor, built with the hammer.
	await home()
	await make("chute", "splash_chute", C + Vector3i(2, 0, 0), 0.0, 3, Pieces.center(C + Vector3i(2, 0, 0)))
	print("BASKET '%s'" % b.tidy.hang(ids.rope, ids.icebox))
	rows = b.save_state().duplicate(true)
	next = b._next_id + 10
	var have := {}
	for r: Array in rows:
		have[r[1]] = true
	# One of everything else on a wide deck, where the water isn't too deep for its legs.
	var cells := _shallow()
	for c in cells:
		row("floor", c, 0, Vector3.ZERO, 0.0)
	have["floor"] = true
	var docks := {"boat_dock": [Vector3i(-1, 0, -17), 0], "hazel_branch": [Vector3i(1, 0, -19), 2], "boathouse": [Vector3i(-14, 0, -17), 0], "walnut_pool": [Vector3i(-14, 0, -24), 0], "houseboat_dock": [Vector3i(-14, 0, -30), 0]}
	var i := 0
	for kind: String in Pieces.LIST:
		var slot: String = Pieces.LIST[kind].slot
		if have.has(kind) or slot == "cable" or kind in docks or ShipDock.is_dock(kind) or DeckSets.LIST.has(kind) or kind in ["pod", "big_dome", "dug", "sea_door", "splash_chute", "bubble_window"]:
			continue
		var c := cells[i]
		i += 1
		if slot == "edge":
			row(kind, c, 0, Vector3.ZERO, 0.0)
		elif slot == "volume":
			row("wall", c, 0, Vector3.ZERO, 0.0)
			row(kind, c + Vector3i(0, 1, 0), 0, Vector3.ZERO, 0.0)
		elif slot == "plane":
			rows = rows.filter(func(r: Array) -> bool: return r[1] != "floor" or r[2] != c)
			row(kind, c, 0, Vector3.ZERO, 0.0)
		else:
			row(kind, Vector3i.ZERO, 0, Pieces.center(c) + Vector3(0, 0.02, 0), 0.4 * (i % 5), _fill(kind))
	print("PLACED %d kinds on %d cells" % [i, cells.size()])
	for kind: String in docks:
		row(kind, docks[kind][0], docks[kind][1], Vector3.ZERO, 0.0)
	b.load_state(rows)
	await wait(1.0)
	var y := world.shipyard
	var nut_home := 0
	var big_home := 0
	for p: Base.Piece in b.pieces.values():
		if p.kind == "hazel_branch":
			nut_home = p.id
		if p.kind == "boat_dock":
			big_home = p.id
	var blank := {"yaw": 0.3, "paint": 2, "reserved": 0, "scuffed": false, "lamp": true, "jar": 0.6, "home": 0, "dock": 0, "berth": 0, "left": 0.0, "looks": {}, "tools": {"held": {}, "fish": []}}
	var ships: Array = []
	for s: Dictionary in [
			{"id": 1, "kind": "hazelnut", "at": Vector3(3, -1, -58), "title": "Pip", "items": {"kelp": 3}, "fits": ["shell", "jar", "echo", "moss"], "home": nut_home, "dock": nut_home, "berth": Ship.Berth.HELD},
			{"id": 2, "kind": "walnut", "at": Vector3(-3, 0, -51), "title": "Old friend", "items": {"plank": 3, "copper": 4}, "fits": ["shell", "hearth", "bright", "roomy", "arm", "drill", "bowl", "jar"], "home": big_home, "dock": big_home, "berth": Ship.Berth.HELD, "tools": {"held": {}, "fish": [{"species": 0, "weight": 0.2}]}},
			{"id": 3, "kind": "acorn", "at": Vector3(50, -0.1, -100), "title": "Sail", "items": {}, "fits": ["sail", "bright"]},
			{"id": 4, "kind": "willow", "at": Vector3(70, -0.1, -112), "title": "Moss house", "items": {"rope": 2}, "fits": ["bright", "roomy"]}]:
		var card := blank.duplicate(true)
		card.merge(s, true)
		ships.append(card)
	y.load_state(ships)
	await wait(0.5)
	var cabin: Cabin = y.ships[4].cabin
	for x in 2:
		cabin.add("wall", Vector3i(x, 0, 3), Vector3.ZERO, 0.0)
	cabin.add("door", Vector3i(0, 1, 3), Vector3.ZERO, 0.0, {"open": true})
	var deck_y: float = WillowModel.DECK_Y
	cabin.add("bed", Vector3i(-1, -1, 0), Vector3(-0.8, deck_y, 1.0), 0.0, {"color": 2})
	cabin.add("chest", Vector3i(-1, -1, 0), Vector3(0.9, deck_y, 1.6), 0.0, {"items": {"plank": 9, "seed_carrot": 2}})
	cabin.add("lamp", Vector3i(-1, -1, 0), Vector3(0.9, deck_y, -0.4), 0.0, {})
	# People.
	Save.token = "5".repeat(64)
	var me_ := Pairs.my_token()
	var other := "6".repeat(64)
	var tie := {"id": "a1b2c3d4e5f6a1b2c3d4e5f6", "a": me_, "b": other, "an": "Hazel", "bn": "Moss", "ga": "woven_bracelet", "gb": "heart_locket", "word": 0, "since": 1766000000, "ok": true}
	world.together.pairs.load_state({"book": {tie.id: tie}, "over": []})
	Save.pair = world.together.pairs.book[tie.id].duplicate(true)
	Save.love_notes = [{"from": "Moss", "text": "The kettle is on", "day": 1766100000}]
	var sign_id: int = ids.sign
	var rec := world.cafe.fresh()
	rec.merge({"name": "The Snug Whelk", "open": true, "owner": me_, "owner_name": "Hazel", "menu": [{"dish": "grilled_fish", "price": 1, "name": "Hot plate"}], "hearts": 41.0, "served": 23, "share": {me_: 37}, "wait": 900.0}, true)
	world.cafe.places[sign_id] = rec
	var mat := 0
	for p: Base.Piece in b.pieces.values():
		if p.kind == "welcome_mat":
			mat = p.id
	print("MAT ", mat)
	# Everything a pack can hold.
	Save.pack = {}
	Save.money = 4321
	for id: String in Items.LIST:
		Save.pack[id] = 1 + Save.pack.size() % 3
	Save.tools = ["rod", "hammer", "axe", "pick", "can", "hoe"]
	Save.hotbar = ["rod", "grilled_fish", "fibre", "", "", "", "", "", ""]
	Save.rods["willow"] = {"charms": [], "paint": ["", ""], "catches": 12} if Rods.LIST.has("willow") else Save.rods.values()[0]
	for f in 12:
		Save.add_fish(f, 0.4 + f * 0.3)
	Save.springs_found = []
	await wait(2.0)
	world.save_world()
	Save.store()
	var pieces: Array = []
	for p: Base.Piece in b.pieces.values():
		pieces.append([p.id, p.kind, p.cell, p.dir, p.pos, p.yaw, p.data.duplicate(true)])
	var loose: Array = []
	for k: Vector4i in b.slots:
		if not b.strength.has(k):
			loose.append(b.kind_in(k))
	print("HANGING ", loose)
	var missing: Array = Pieces.LIST.keys().filter(func(k: String) -> bool: return Pieces.LIST[k].slot != "cable" and not pieces.any(func(r: Array) -> bool: return r[1] == k))
	print("NOT IN ", missing)
	print("STRANGERS ", b.strangers.map(func(r: Array) -> String: return r[1]))
	var out := FileAccess.open(Save.path.get_basename() + "_was.bin", FileAccess.WRITE)
	out.store_var({"pieces": pieces, "ships": y.save_state(), "money": Save.money, "pack": Save.pack.duplicate(), "bag": Save.bag.duplicate(true), "pair": Save.pair.duplicate(true), "notes": Save.love_notes.duplicate(true),
		"cafe": world.cafe.save_state().duplicate(true), "together": world.together.save_state().duplicate(true), "tidy": b.tidy.line_count(ids.rope), "kinds": Pieces.LIST.keys()})
	out.close()
	print("WROTE %d pieces, %d ships, pack %d" % [pieces.size(), y.ships.size(), Save.pack.size()])
	Net.leave()
	await get_tree().process_frame
	finish()


func _shallow() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for z in range(-70, 70):
		for x in range(-70, 70):
			var c := Vector3i(x, 0, z)
			var at := Pieces.center(c)
			var h: float = world.terrain.height(at.x, at.z)
			if h > -5.0 and h < 0.8:
				out.append(c)
	var mid := Vector3i(5, 0, -12)
	out.sort_custom(func(one: Vector3i, two: Vector3i) -> bool: return (one - mid).length_squared() < (two - mid).length_squared())
	print("DECK of ", mini(out.size(), WIDE * WIDE), " from ", out[0], " to ", out[mini(out.size(), WIDE * WIDE) - 1])
	return out.slice(0, WIDE * WIDE)


func _fill(kind: String) -> Dictionary:
	if kind in ["chest"]:
		return {"items": {"plank": 20, "copper": 7, "seed_carrot": 3}}
	if kind == "sea_chest" or kind == "parts_shelf":
		return {"items": {"gear": 4}}
	if Garden.bed(kind):
		var d := {}
		Garden.prepare(d)
		d.plots[0] = Garden.plant("kelp" if kind == SeaCrops.BED else "carrot", 1, 0.55, 0.5)
		return d
	if kind == "castle":
		return {"bits": {Vector3i.ZERO: 0, Vector3i(1, 0, 0): 1}}
	if kind == "kiln":
		return {"out": {"glass": 2}, "queue": []}
	if kind == "sign":
		return {"text": "Hello"}
	if kind in ["sofa", "bed", "rug"]:
		return {"color": 3}
	return {}
