extends Bot
## Ship looks: every choice on both ships, prices and refusals, saves, old worlds and the dock page.

const PORT := 24731
const SLIP_CELL := Vector3i(-1, 0, -17)
const HOUSE_CELL := Vector3i(1, 0, -18)
const LONG_NAME := "WWWWWWWWWWWWWWWWWWWWWWWW"

var yard: Shipyard
var role := ""
var _sync := ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	await start()
	yard = world.shipyard
	yard.said.connect(func(words: String) -> void: print("NOTE ", words))
	if role == "host":
		await _host()
	elif role == "guest":
		await _guest()
	else:
		await _solo()
	finish()


func _calm() -> void:
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("rain", 0)
	Net.set_rule("free_ideas", true)
	world.lurker.set_physics_process(false)


## A dock with its ship finished and held, paid for like a player would.
func _dock_and_ship(kind: String) -> Ship:
	var slip := kind == Ship.ACORN
	var cell := SLIP_CELL if slip else HOUSE_CELL
	var dock_kind := ShipDock.SLIP if slip else ShipDock.HOUSE
	me().teleport(Vector3(-0.6, 1.34, -51) if slip else Vector3(0.67, 1.34, -54))
	await wait(0.25)
	Save.give(Base.price(dock_kind, 0))
	var why := world.base.build(dock_kind, cell, 0 if slip else 2, Vector3.ZERO, 0.0)
	await wait(0.25)
	var dock := world.base.piece_in(Base.key(cell, 1))
	check(why.is_empty() and dock != null, "built a dock for the %s (%s)" % [kind, why])
	if dock == null:
		return null
	Save.give(Ship.KINDS[kind].cost)
	why = yard.buy(dock.id, "build", Shipyard.price(Ship.KINDS[kind].cost))
	await wait(0.25)
	var ship := yard.moored(dock.id)
	if ship == null:
		check(false, "the %s is being built (%s)" % [kind, why])
		return null
	if multiplayer.is_server():
		ship.build_left = 0.05
	await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 6.0)
	check(ship.berth == Ship.Berth.HELD and ship.looks.is_empty(), "the %s waits in its dock, as it was built" % kind)
	return ship


func _triangles(ship: Ship) -> int:
	var n := 0
	for node: Node in ship._body.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.visible and mi.mesh is ArrayMesh:
			n += (mi.mesh as ArrayMesh).surface_get_array_len(0) / 3
	return n


## Asks for one change the way the dock page does, paying with what's needed.
func _change(ship: Ship, part: String, pick: int, give := true) -> String:
	var cost := ShipLooks.price(ship.kind, part, pick)
	if give:
		Save.give(cost)
	var why := ""
	if cost.is_empty():
		yard.order(ship.id, "looks", {"part": part, "pick": pick})
	else:
		why = yard.buy(ship.id, "looks", cost, {"part": part, "pick": pick})
	await wait(0.2)
	return why


func _every_choice(ship: Ship) -> void:
	var ok := true
	var paid := true
	var meshes := {}
	for spec: Array in ShipLooks.parts(ship.kind):
		var part: String = spec[0]
		var count := ShipLooks.choices(ship.kind, part)
		var picks: Array = range(1, count) if spec[2] is Array else [1, 12, count - 1]
		picks.append(0)
		for pick: int in picks:
			var before := Save.pack.duplicate()
			var cost := ShipLooks.price(ship.kind, part, pick)
			var back := ShipLooks.price(ship.kind, part, ShipLooks.pick_of(ship.looks, part)) if part == "figure" else {}
			var why := await _change(ship, part, pick)
			if not why.is_empty() or ShipLooks.pick_of(ship.looks, part) != pick:
				ok = false
				print("NOTE could not put %s %d on: %s" % [part, pick, why])
			# What was given for it is gone, and only that.
			for item: String in cost:
				if Save.count(item) != int(before.get(item, 0)) + int(back.get(item, 0)):
					paid = false
					print("NOTE %s left %d of %s" % [part, Save.count(item), item])
			meshes[ship._model.get("worn", "")] = true
	check(ok, "every %s choice goes on and comes off again" % ship.kind)
	check(paid, "every %s part takes exactly its price" % ship.kind)
	check(meshes.size() > 20, "the %s's model is rebuilt for its choices (%d looks)" % [ship.kind, meshes.size()])


func _full_dress(ship: Ship) -> void:
	var looks := {"hull": 11, "trim": 18, "pattern": 5}
	if ship.kind == Ship.ACORN:
		looks.merge({"leaf": 2, "leaf_tint": 3, "figure": 6, "flag": 4, "flag_main": 12, "flag_trim": 2, "flowers": 1, "bunting": 1, "bell": 1, "cushions": 7, "lantern": 1})
	else:
		looks.merge({"porthole": 3, "fins": 6, "periscope": 2, "nose": 3})
	for part: String in looks:
		await _change(ship, part, looks[part])
	check(ship.looks == looks, "the %s wears everything at once" % ship.kind)
	var limit := 14000 if ship.kind == Ship.ACORN else 6300          # the name board on its nose is part of it
	var n := _triangles(ship)
	check(n <= limit, "a fully dressed %s has %d triangles" % [ship.kind, n])
	ship.lamp = true
	ship.look_finished()
	check(ship._model.wick.visible and ship._model.wick.mesh != WalnutModel._meshes.get("acorn_wick" if ship.kind == Ship.ACORN else "wick"), "its own lamp lights up at night")
	ship.lamp = false
	ship.look_finished()


func _refusals(ship: Ship) -> void:
	var before := Save.pack.duplicate()
	var looks := ship.looks.duplicate()
	yard.order(ship.id, "looks", {"part": "keel", "pick": 1})
	await wait(0.2)
	yard.order(ship.id, "looks", {"part": "hull", "pick": 99})
	await wait(0.2)
	yard.order(ship.id, "looks", {"part": "hull", "pick": "3"})
	await wait(0.2)
	yard.order(ship.id, "looks", {"part": 4, "pick": 2})
	await wait(0.2)
	yard.order(ship.id + 50, "looks", {"part": "hull", "pick": 2})
	await wait(0.2)
	check(ship.looks == looks, "unknown parts, numbers and ships are turned down")
	# Paying for something free gets the payment back.
	Save.give({"plank": 2})
	yard.buy(ship.id, "looks", {"plank": 2}, {"part": "hull", "pick": 4})
	await wait(0.25)
	check(Save.count("plank") == int(before.get("plank", 0)) + 2 and ship.looks == looks, "a payment for a free colour comes back")
	# The same thing again is refused and refunded.
	await _change(ship, "pattern", 3)
	var pots := Save.count("paint_pot")
	Save.give({"paint_pot": 1})
	yard.buy(ship.id, "looks", {"paint_pot": 1}, {"part": "pattern", "pick": 3})
	await wait(0.25)
	check(Save.count("paint_pot") == pots + 1 and ShipLooks.pick_of(ship.looks, "pattern") == 3, "asking twice costs nothing")
	# Too little paid.
	yard.buy(ship.id, "looks", {"paint_pot": 1}, {"part": "leaf" if ship.kind == Ship.ACORN else "periscope", "pick": 2})
	await wait(0.25)
	check(Save.count("paint_pot") == pots + 1, "the wrong materials come back")
	# Nothing to pay with.
	Save.pack.erase("paint_pot")
	Save.pack.erase("fibre")
	var why := await _change(ship, "pattern", 4, false)
	check(why == "Not enough materials" and ShipLooks.pick_of(ship.looks, "pattern") == 3, "a pattern needs a pot of paint")
	# Away from the dock.
	var at := me().global_position
	me().teleport(at + Vector3(0, 0, 25))
	await wait(0.25)
	Save.give({"paint_pot": 1})
	yard.buy(ship.id, "looks", {"paint_pot": 1}, {"part": "pattern", "pick": 5})
	await wait(0.3)
	check(Save.count("paint_pot") == 1 and ShipLooks.pick_of(ship.looks, "pattern") == 3, "too far from the dock, and the paint comes back")
	me().teleport(at)
	await wait(0.25)


func _figure_swap(ship: Ship) -> void:
	Save.pack.erase("figure_duck")
	Save.pack.erase("figure_frog")
	await _change(ship, "figure", 1)
	check(ShipLooks.pick_of(ship.looks, "figure") == 1 and Save.count("figure_duck") == 0, "the duck goes on the bow")
	await _change(ship, "figure", 5)
	check(ShipLooks.pick_of(ship.looks, "figure") == 5 and Save.count("figure_duck") == 1 and Save.count("figure_frog") == 0, "a frog takes its place and the duck comes back")
	await _change(ship, "figure", 0)
	check(not ship.looks.has("figure") and Save.count("figure_frog") == 1, "taking it off gives the frog back")


func _page(ship: Ship, dock_id: int) -> void:
	var title := ship.title
	yard.order(ship.id, "write", {"text": LONG_NAME})
	await wait(0.2)
	var panels: Panels = main.hud.panels
	get_window().content_scale_size = Vector2i(900, 600)
	panels.open("dock", dock_id)
	await wait(0.15)
	var tabs := panels.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Looks")
	check(tabs.size() == 1, "the %s's dock has a Looks tab" % ship.kind)
	if tabs.size() == 1:
		(tabs[0] as Button).pressed.emit()
	await wait(0.3)
	check(panels.kind == "ship_looks", "the Looks page opens")
	var inside := true
	var card: Control = panels.get_child(0).get_child(0)
	var screen := card.get_global_rect().grow(1.0)
	inside = card.size.x <= 901 and card.size.y <= 601
	for node: Node in card.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.get_parent() is ScrollContainer or _in_scroll(c):
			continue
		if not screen.encloses(c.get_global_rect()):
			inside = false
			print("NOTE outside the window: %s %s" % [c.name, c.get_global_rect()])
	check(inside, "the %s's Looks page fits 900 x 600 with a long name" % ship.kind)
	var views := panels.find_children("*", "SubViewport", true, false)
	check(views.size() == 1 and (views[0] as SubViewport).find_children("*", "MeshInstance3D", true, false).size() > 3, "it shows the ship turning")
	var swatches := panels.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.accessibility_name == "%s, Moss" % ShipLooks.part_spec(ship.kind, "hull")[1])
	check(swatches.size() == 1, "every colour has a swatch with its name")
	if swatches.size() == 1:
		(swatches[0] as Button).pressed.emit()
		await wait(0.3)
		check(ShipLooks.pick_of(ship.looks, "hull") == 14, "clicking a swatch paints the hull")
	panels.close()
	yard.order(ship.id, "write", {"text": title})
	await wait(0.2)


func _in_scroll(c: Control) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _save_and_load(acorn: Ship, walnut: Ship) -> void:
	var acorn_id := acorn.id
	var walnut_id := walnut.id
	var keep := {acorn_id: acorn.looks.duplicate(), walnut_id: walnut.looks.duplicate()}
	world.save_world()
	world.load_world()
	await wait(0.3)
	var same := true
	for id: int in keep:
		var loaded: Ship = yard.ships.get(id)
		same = same and loaded != null and loaded.looks == keep[id] and str(loaded._model.get("worn", "")).contains(var_to_str(keep[id]))
	check(same, "saving and loading keeps the looks of both ships")
	# A world from before looks, and one with nonsense in it.
	var path := World.world_path(Save.world_slot)
	var read := FileAccess.open(path, FileAccess.READ)
	var old: Dictionary = read.get_var()
	read.close()
	for card: Dictionary in old.walnuts:
		if card.kind == Ship.ACORN:
			card.erase("looks")
		else:
			card.looks = {"hull": 99, "nose": -1, "fins": "red", "sail": 2, 7: 1, "porthole": 3}
	var write := FileAccess.open(path, FileAccess.WRITE)
	write.store_var(old)
	write.close()
	world.load_world()
	await wait(0.3)
	var a: Ship = yard.ships.get(acorn_id)
	var w: Ship = yard.ships.get(walnut_id)
	check(a != null and a.looks.is_empty() and a._model.fixed.mesh == WalnutModel._meshes["acorn_fittings"] and a._model.sail.mesh == WalnutModel._meshes["acorn_sail"] and not a._model.extras.visible, "an Acorn from an older world looks just as it did")
	check(w != null and w.looks == {"porthole": 3}, "broken looks in a save are dropped, good ones kept")


func _items() -> void:
	var made := {}
	for r: Dictionary in Items.RECIPES:
		if ShipLooks.ITEMS.has(r.gives):
			made[r.gives] = r.at
	check(made.get("paint_pot") == "workbench" and made.get("figure_duck") == "lathe" and made.get("figure_star") == "cnc", "paint at the workbench, figureheads at the lathe and CNC")
	var drawn := true
	for id: String in ShipLooks.ITEMS:
		var mesh := Items.mesh_of(id)
		drawn = drawn and mesh != null and mesh.get_aabb().size.length() > 0.3 and mesh.get_aabb().size.length() < 3.0
	check(drawn, "every new item has a picture")
	var found := {}
	for n in 40:
		world.finds.treasure_count = n
		for item: String in world.finds._treasure({"chart": 0, "spot": 3}).items:
			if ShipLooks.ITEMS.has(item):
				found[item] = true
	check(found.has("figure_bird") and found.has("paint_pot"), "buried chests hold the lantern bird and paint now and then")
	world.finds.treasure_count = 0


## Every leaf hangs from the mast tip in front of the frame, and stays clear of the frame's twigs
## turned as far as the wind turns it, in a gust too.
func _leaves_clear() -> void:
	var foot := AcornModel._inside(-0.80 / AcornModel.LONG, 0.48, 1.0)
	var twigs: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		for i in 121:
			var t := i / 120.0
			twigs.append(Vector3(side * AcornModel._twig_out(foot.x, t), lerpf(AcornModel.FLOOR, 3.47, t), -0.80))
	for shape in ShipLooks.LEAVES.size():
		var mesh := AcornModel.sail_mesh(shape, 0)
		var arrays := mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var moves: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		var touching := 0
		var above := 0
		var behind := 0
		var closest := INF
		for v in verts.size():
			var rest := verts[v]
			above += int(rest.y > 0.13)
			behind += int(rest.y < -0.15 and rest.z > 0.06)
			var gust := rest + (Vector3(moves[v * 4], moves[v * 4 + 1], moves[v * 4 + 2]) if moves[v * 4 + 3] > 0.0 else Vector3.ZERO)
			for at: Vector3 in [rest, gust]:
				for turn: float in [-0.30, 0.0, 0.30]:
					var p := Basis(Vector3.UP, turn) * at + AcornModel.SAIL_AT
					if p.y > 3.22:
						continue
					for twig: Vector3 in twigs:
						var near := p.distance_squared_to(twig)
						closest = minf(closest, near)
						if near < 0.075 * 0.075:
							touching += 1
							break
		check(touching == 0 and above == 0 and behind == 0, "the %s sail hangs from the mast tip in front of the frame, %.2f m from its twigs at the closest (%d, %d, %d)" % [ShipLooks.LEAVES[shape], sqrt(closest), touching, above, behind])


func _solo() -> void:
	Net.play_solo()
	await wait(0.25)
	_calm()
	_items()
	_leaves_clear()
	var acorn := await _dock_and_ship(Ship.ACORN)
	var walnut := await _dock_and_ship(Ship.WALNUT)
	if acorn == null or walnut == null:
		return
	var plain := _triangles(acorn)
	me().teleport(Vector3(-0.6, 1.34, -51))
	await wait(0.25)
	await _every_choice(acorn)
	await _full_dress(acorn)
	await _figure_swap(acorn)
	await _refusals(acorn)
	await _page(acorn, acorn.dock)
	me().teleport(Vector3(0.67, 1.34, -54))
	await wait(0.25)
	await _every_choice(walnut)
	await _full_dress(walnut)
	await _refusals(walnut)
	await _page(walnut, walnut.dock)
	check(plain > 1000, "an undressed Acorn draws %d triangles" % plain)
	await _save_and_load(acorn, walnut)


func _host() -> void:
	check(Net.host({"port": coop_port(PORT)}) == "", "host starts")
	await wait(0.2)
	_calm()
	var ship := await _dock_and_ship(Ship.ACORN)
	if ship == null:
		return
	_mark("ready")
	check(await until(func() -> bool: return _marked("guest_done"), 40.0), "the guest finishes")
	check(ship.looks == {"hull": 6, "pattern": 2, "figure": 3}, "the host keeps what the guest chose (%s)" % ship.looks)
	world.save_world()
	_mark("host_done")
	await wait(0.3)


func _guest() -> void:
	if not await until(func() -> bool: return _marked("ready"), 40.0):
		check(false, "the host gets ready")
		return
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest joins")
	if not await until(func() -> bool: return me() != null and yard.ships.size() == 1, 14.0):
		check(false, "the guest sees the ship")
		return
	var ship: Ship = yard.ships.values()[0]
	me().teleport(Vector3(-0.6, 1.34, -51))
	await wait(0.4)
	await _change(ship, "hull", 6)
	check(await until(func() -> bool: return ShipLooks.pick_of(ship.looks, "hull") == 6, 2.0), "a guest paints the hull and sees it come back from the host")
	var why := await _change(ship, "pattern", 2)
	check(why.is_empty() and await until(func() -> bool: return ShipLooks.pick_of(ship.looks, "pattern") == 2, 2.0) and Save.count("paint_pot") == 0, "a guest pays a pot of paint for dots")
	Save.give({"paint_pot": 1})
	yard.buy(ship.id, "looks", {"paint_pot": 1}, {"part": "pattern", "pick": 2})
	await wait(0.5)
	check(Save.count("paint_pot") == 1, "the same request twice gives the paint back")
	yard.order(ship.id, "looks", {"part": "figure", "pick": 3})
	await wait(0.5)
	check(not ship.looks.has("figure"), "a figurehead can't go on without paying for it")
	Save.give({"figure_star": 1})
	await _change(ship, "figure", 3, false)
	check(await until(func() -> bool: return ShipLooks.pick_of(ship.looks, "figure") == 3, 2.0) and Save.count("figure_star") == 0, "a guest's carved star goes on the bow")
	me().teleport(Vector3(-0.6, 1.34, -21))
	await wait(0.4)
	yard.buy(ship.id, "looks", {"paint_pot": 1}, {"part": "pattern", "pick": 4})
	await wait(0.5)
	check(Save.count("paint_pot") == 1 and ShipLooks.pick_of(ship.looks, "pattern") == 2, "from far away the host refuses and the paint comes back")
	await _page_guest(ship)
	_mark("guest_done")
	await until(func() -> bool: return _marked("host_done"), 10.0)


func _page_guest(ship: Ship) -> void:
	me().teleport(Vector3(-0.6, 1.34, -51))
	await wait(0.3)
	get_window().content_scale_size = Vector2i(900, 600)
	main.hud.panels.open("ship_looks", ship.dock)
	await wait(0.3)
	check(main.hud.panels.kind == "ship_looks" and main.hud.panels.find_children("*", "SubViewport", true, false).size() == 1, "the guest's dock page shows the Looks")
	main.hud.panels.close()


func _mark(word: String) -> void:
	var file := FileAccess.open(_sync.path_join(word), FileAccess.WRITE)
	file.store_8(1)


func _marked(word: String) -> bool:
	return FileAccess.file_exists(_sync.path_join(word))
