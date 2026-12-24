extends Newcomer
## A world and a save written by 0.12.0 itself, opened here: everything still stands and works,
## and a second save and load changes nothing. Give it a copy with --save=.

const TRY := ["chest", "bed", "kiln", "workbench", "sofa", "bench", "aquarium", "hatch", "trap", "planter", "hammock", "hot_tub", "sign", "door", "spark_jar", "boathouse", "music_box"]
const TAKE := ["wall", "window", "sofa", "deck_chair", "crystal_lamp", "glass_wall", "roof", "parasol"]
var was := {}


func rows_of(list: Array) -> Dictionary:
	var out := {}
	for r: Array in list:
		out[int(r[0])] = r
	return out


func now_rows() -> Array:
	var out: Array = []
	for p: Base.Piece in world.base.pieces.values():
		out.append([p.id, p.kind, p.cell, p.dir, p.pos, p.yaw, p.data.duplicate(true)])
	return out


func short(v: Variant) -> String:
	return var_to_str(v).replace("\n", "").left(90)


func differ(a: Array, b: Array) -> PackedStringArray:
	var one := rows_of(a)
	var two := rows_of(b)
	var out := PackedStringArray()
	for id: int in one:
		if not two.has(id):
			out.append("%d %s is gone" % [id, one[id][1]])
			continue
		for i in range(1, 6):
			var x: Variant = one[id][i]
			var y: Variant = two[id][i]
			var same: bool = (x as Vector3).distance_to(y) < 0.001 if x is Vector3 else x == y
			if not same:
				out.append("%d %s %s: %s -> %s" % [id, one[id][1], ["", "kind", "cell", "dir", "pos", "yaw"][i], x, y])
		var had: Dictionary = one[id][6]
		var has: Dictionary = two[id][6]
		for key: String in had:
			if var_to_str(had[key]) != var_to_str(has.get(key)):
				out.append("%d %s data %s: %s -> %s" % [id, one[id][1], key, short(had[key]), short(has.get(key))])
		for key: String in has:
			if not had.has(key):
				out.append("%d %s data %s is new: %s" % [id, one[id][1], key, short(has[key])])
	for id: int in two:
		if not one.has(id):
			out.append("%d %s is new" % [id, two[id][1]])
	return out


func first(kind: String) -> Base.Piece:
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == kind:
			return p
	return null


func _ready() -> void:
	await start()
	var f := FileAccess.open(Save.path.get_basename() + "_was.bin", FileAccess.READ)
	was = f.get_var()
	f.close()
	quiet = true
	check(Save.money == was.money + Save.gear_deal.back and Save.pack == was.pack, "money and pack came along ($%d, $%d of it back for gear)" % [Save.money, Save.gear_deal.back])
	Net.play_solo()
	await wait(0.2)
	world.lurker.set_physics_process(false)
	begin_watch()
	var b: Base = world.base
	check(b.pieces.size() == was.pieces.size() and b.strangers.is_empty(), "all %d pieces are there (%d, strangers %s)" % [was.pieces.size(), b.pieces.size(), b.strangers.map(func(r: Array) -> String: return r[1])])
	for line: String in differ(was.pieces, now_rows()):
		print("   ", line)
	var loose := PackedStringArray()
	for k: Vector4i in b.slots:
		if not b.strength.has(k):
			loose.append("%s %s" % [b.kind_in(k), k])
	check(loose.is_empty(), "nothing hangs in the air %s" % [loose.slice(0, 5)])
	for p: Base.Piece in b.pieces.values():
		if p.node == null or p.node.get_child_count() == 0:
			print("   no model: ", p.kind)
	var shut_in := b.rooms.keys().filter(func(c: Vector3i) -> bool: return b.rooms[c] == "pod" and not b.reef.can_get_in(c))
	var pods := b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "pod").size()
	check(pods >= 7 and shut_in.is_empty(), "%d old rooms under water, all with a way in (%d without)" % [pods, shut_in.size()])
	for bed: Base.Piece in b.pieces.values():
		if bed.kind == "bed" and bed.pos.y < 0.0:
			check(not b.is_wet(bed.pos + Vector3.UP * 0.4), "the bed down there is dry")
	for ship: Ship in world.shipyard.ships.values():
		print("  ship %s '%s' berth %d fits %s items %s fish %s safe %d" % [ship.kind, ship.title, ship.berth, ship.fitted, ship.items, ship.rig.fish if ship.rig != null else [], int(ship.depth_limit()) if ship.dives() else 0])
	print("  ideas ", Ideas.bought.keys())
	var roofs := b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "roof").size()
	check(roofs == 6, "the roof is on the house of two storeys (%d)" % roofs)
	print("  cables at the jar ", b.power.wire_count(first("spark_jar").id))
	print("  done ", DeedList.LIST.filter(func(one: Dictionary) -> bool: return DeedList.done(world, one.id)).map(func(one: Dictionary) -> String: return one.id))
	if not folder.is_empty():
		await _look()
		finish()
		return
	for kind: String in TRY:
		var p := first(kind)
		if p == null:
			continue
		me().teleport(p.at() + Vector3(0.9, 0.3, 1.5))
		await wait(0.25)
		face(p.at() + Vector3.UP * 0.45)
		await wait(0.2)
		print("  %s: %s" % [kind, me().hands.prompt.replace("\n", " / ")])
	Save.pack = {}
	for kind: String in TAKE:
		var p := first(kind)
		if p == null:
			continue
		me().teleport(p.at() + Vector3(0.9, 0.3, 1.0))
		await wait(0.2)
		var before := Tidy.held(Save.pack)
		var why := b.take_down(p.id)
		await wait(0.2)
		print("  take down %s: '%s' gives %d back" % [kind, why, Tidy.held(Save.pack) - before])
	await wait(0.5)
	world.save_world()
	var one := now_rows()
	var ships := world.shipyard.save_state()
	Net.leave()
	await wait(0.3)
	Net.play_solo()
	await get_tree().physics_frame
	var again := differ(one, now_rows())
	for line: String in again.slice(0, 20):
		print("   again: ", line)
	check(again.is_empty(), "saved and opened again, nothing changed")
	var two := world.shipyard.save_state()
	for i in ships.size():
		for key: String in ships[i]:
			if var_to_str(ships[i][key]) != var_to_str(two[i].get(key)):
				print("   again, ship %s: %s -> %s" % [key, short(ships[i][key]), short(two[i].get(key))])
	Net.leave()
	await get_tree().process_frame
	finish()


## The old deck, the old rooms and the old ships, as they look now.
func _look() -> void:
	main.hud._root.visible = false
	me().hold("rod")
	for shot_: Array in [["deck", Vector3(26, 13, -34), Vector3(32, 1, -52)], ["deck_close", Vector3(22, 3.6, -46), Vector3(31, 1.2, -55)], ["house", Vector3(13, 5.2, -1.0), Vector3(21, 3.0, -10.5)],
			["ships", Vector3(-3, 4.0, -43), Vector3(-1, 0.6, -52)], ["rooms_out", Vector3(25, -3.6, -69), Vector3(17, -5.4, -61)]]:
		me().teleport(shot_[1])
		me().set_physics_process(false)
		face(shot_[2])
		me()._process(0.016)
		await get_tree().process_frame
		await picture(shot_[0])
	me().set_physics_process(true)
	for spot: Array in [["room_bed", Vector3i(6, -3, -20), Vector3(-1.1, 0.1, -1.0), Vector3(0.6, 0.4, 0.3)], ["room_hall", Vector3i(5, -3, -21), Vector3(0.9, 0.1, 1.0), Vector3(6, 0.8, 0.5)]]:
		me().teleport(Pieces.center(spot[1]) + spot[2])
		await wait(0.4)
		face(Pieces.center(spot[1]) + spot[3])
		await wait(0.2)
		await picture(spot[0])
