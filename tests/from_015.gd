extends "res://tests/from_012.gd"
## A world, a pack that's full to the last place, a hotbar with pieces on it and keys moved about,
## all written by 0.15.0 itself, opened for the first time with the new keys and with pieces that
## are things in the pack. Nothing may be missing, and all of it still works.


func _ready() -> void:
	check(OS.get_environment("R3D_KEYS").is_empty() and Settings.ask_keys and Settings.now.key_set == "block" and Settings.now.show_all and is_equal_approx(Settings.now.fov, 90.0), "somebody who played before is asked about the keys and sees everything they knew")
	check(Controls.keys_of("forward") == ["E"] and Controls.keys_of("map") == ["N"] and not Controls.keys_of("log").is_empty() and Settings.keys.interact == ["Mouse2"], "keys they had moved are where they put them (pack on %s)" % [Controls.keys_of("log")])
	await start()
	check(main.menu._page == "keys", "the question is the first thing on the screen")
	var f := FileAccess.open(Save.path.get_basename() + "_was.bin", FileAccess.READ)
	was = f.get_var()
	f.close()
	check(Save.pack == was.pack and Save.money == was.money and Save.hotbar == was.hotbar and Save.trophies == was.trophies, "pack, money, hotbar and achievements (%s)" % [Save.hotbar])
	Settings.choose_keys("block")
	Net.play_solo()
	await wait(0.4)
	world.lurker.set_physics_process(false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("thirst", 0.0)
	Net.set_rule("free_building", false)          # that world was put together with free building
	var b: Base = world.base
	check(b.pieces.size() == was.pieces.size() and b.strangers.is_empty(), "all %d pieces are there" % was.pieces.size())
	var changed := differ(was.pieces, now_rows())
	check(not Array(changed).any(func(line: String) -> bool: return " is gone" in line or " kind:" in line or " cell:" in line or " pos:" in line), "each where it was")
	await wait(1.2)
	check(main.hud.deeds._card == null and main.hud.deeds._next.is_empty() and world.deeds.is_done("ten") and world.deeds.is_done("roof"), "what they reached is in the tree, without a single card")
	check(Save.pack == was.pack and Save.hotbar == was.hotbar, "and playing on changes nothing by itself (%s)" % [Save.hotbar])
	await _hold(b)
	await _full(b)
	await _one_of_each(b)
	# Saved and opened again
	var pack := Save.pack.duplicate()
	var rows := now_rows()
	Save.store()
	world.save_world()
	Net.leave()
	await wait(0.4)
	Net.play_solo()
	await wait(0.6)
	check(Save.pack == pack and not Array(differ(rows, now_rows())).any(func(line: String) -> bool: return " is gone" in line), "saved and opened again it's all the same")
	Net.leave()
	await get_tree().process_frame
	finish()


## A wall from the old hotbar, in the hand and put up, with no hammer in it.
func _hold(b: Base) -> void:
	var plot := Vector3i.ZERO
	for x in range(-30, 30):
		for z in range(-40, 0):
			var alone := func() -> bool: return b.pieces.values().all(func(p: Base.Piece) -> bool: return p.at().distance_to(Pieces.center(Vector3i(x, 0, z))) > 9.0)
			if plot == Vector3i.ZERO and b.why_not("floor", Vector3i(x, 0, z), 0).is_empty() and alone.call():
				plot = Vector3i(x, 0, z)
	me().pick(4)
	await wait(0.3)
	check(me().held_item == "piece:floor" and me().hands.builder.kind == "floor", "the floor on the hotbar is in the hand (%s, %s)" % [me().held, me().held_item])
	var planks := Save.count("plank")
	me().teleport(Pieces.center(plot) + Vector3(0, 1.0, 2.4))
	await get_tree().physics_frame
	var no := b.build("floor", plot, 0, Vector3.ZERO, 0.0)
	check(no == "" and Save.count("plank") == planks - 3, "and it's paid with planks as before (%s, %s)" % [no, plot])
	await wait(0.2)
	var id: int = b.slots[Base.key(plot, 0)]
	no = b.take_down(id)
	check(no == "", "taken down again (%s, %d of %d, %s, %s)" % [no, Save.slots_used(Save.pack), Save.slots(), b._refund_cost(b.pieces[id]) if b.pieces.has(id) else {}, Save.pack])
	await wait(0.2)
	check(Save.count("plank") + 3 * PieceItems.count("floor") == planks, "nothing lost with a full pack (%d planks, %d floors)" % [Save.count("plank"), PieceItems.count("floor")])


## Not one place free: things come back as material as long as that fits, and otherwise stay.
func _full(b: Base) -> void:
	Save.pack = {}
	for i in Save.slots():
		Save.pack[["wood", "stone", "plank"][i % 3]] = int(Save.pack.get(["wood", "stone", "plank"][i % 3], 0)) + Items.STACK
	var before := Save.pack.duplicate()
	var at := world.scenery.shop_spot + Vector3(5, 0, 5)
	b._add(9001, "stool", Vector3i.ZERO, 0, at, 0.0, {"build_cost": {"plank": 1}}, false)
	me().teleport(at + Vector3(0, 0.6, 1.2))
	await wait(0.2)
	var walls: Array = [b.pieces[9001]]
	var no := b.take_down(walls[0].id)
	check(no == "Your pack is full" and Save.pack == before and b.pieces.has(walls[0].id), "with a full pack it stays where it is (%s, %d of %d, %s)" % [no, Save.slots_used(Save.pack), Save.slots(), b._refund_cost(walls[0])])
	Save.pack["plank"] -= 5
	check(b.take_down(walls[0].id) == "", "with room for its plank it comes down")
	await wait(0.2)
	check(Save.count("plank") == int(before.plank) - 4 and PieceItems.count("stool") == 0, "as a plank, since there's no place for a stool")


## Everything in that world that can come down does, and what comes back is worth what it was.
func _one_of_each(b: Base) -> void:
	var seen := {}
	var bad := PackedStringArray()
	var n := 0
	for p: Base.Piece in b.pieces.values():
		if seen.has(p.kind) or not PieceItems.fits(p.kind) or ShipDock.is_dock(p.kind) or AnimalHome.managed(p.kind) or not b.why_keep(p.id).is_empty():
			continue
		seen[p.kind] = true
		Save.pack = {}
		Save.tools = ["rod", "hammer"]
		me().teleport(p.at() + Vector3(0, 0.6, 1.2))
		await get_tree().physics_frame
		await get_tree().physics_frame
		await wait(0.22)
		var due := b._refund_cost(p)
		if not b.take_down(p.id).is_empty():
			continue
		await wait(0.06)
		if b.pieces.has(p.id):
			continue                         # too far away, or somebody's standing on it
		n += 1
		var got := {}
		for item: String in Save.pack:
			var one := PieceItems.worth(PieceItems.kind_of(item), int(Save.pack[item])) if PieceItems.is_one(item) else {item: Save.pack[item]}
			for m: String in one:
				got[m] = int(got.get(m, 0)) + int(one[m])
		if got != due:
			bad.append("%s: %s, not %s" % [p.kind, got, due])
	check(n > 120 and bad.is_empty(), "%d kinds of pieces taken down, each worth what it was built for %s" % [n, bad.slice(0, 12)])
