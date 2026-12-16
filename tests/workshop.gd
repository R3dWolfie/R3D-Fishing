extends "res://tests/base.gd"
## Workshop, flowers, paint, seats, menus and floors on uneven ground:
##   tools/test.sh workshop


func _ready() -> void:
	await start()
	b = world.base
	Net.play_solo()
	await wait(0.5)
	world.lurker.set_physics_process(false)
	await _slope()
	await _power()
	await _make()
	await _decorate()
	await _menus()
	finish()


func _slope() -> void:
	# Red's spot: beside the pier on the beach, where one corner of grass is too high.
	stock({"plank": 200, "stone": 40})
	var first := 99
	for z in range(-10, -5):
		for x: int in [-1, 1]:
			var why := b.why_not("floor", Vector3i(x, 0, z), 0)
			var g := b._ground_max(Pieces.center(Vector3i(x, 0, z)), 1.45) - Scenery.DECK
			print("  floor %d,%d: ground %+.2f m over it, %s" % [x, z, g, why if why else "fine"])
			if why.is_empty() and g > 0.15:
				first = z
	check(first != 99, "floors go into ground that's a bit too high")
	var x := 1 if b.why_not("floor", Vector3i(1, 0, first), 0) == "" and b._ground_max(Pieces.center(Vector3i(1, 0, first)), 1.45) > Scenery.DECK + 0.15 else -1
	var c := Vector3i(x, 0, first)
	check(await put("floor", c) == "" and b.cleared.has(c), "and the ground is cleared off it")
	var at := Pieces.center(c)
	me().teleport(at + Vector3(0, 0.3, 0))
	await wait(0.5)
	check(absf(me().global_position.y - at.y) < 0.1 and me().is_on_floor(), "you stand on the boards, not the dirt (y %.2f)" % me().global_position.y)
	var ok := true
	for d in 4:
		me().teleport(at + Vector3(0, 0.1, 0))
		await wait(0.2)
		var to := at + Vector3(Pieces.DIRS[d]) * 2.6
		press("up")
		ok = await walk_to(to, 2.5) and ok
		press("up", false)
		await wait(0.4)
		var g := world.terrain.height(me().global_position.x, me().global_position.z)
		if me().global_position.y < g - 0.3 and not b.in_dug(me().global_position) and me().global_position.y < Scenery.DECK - 0.2:
			ok = false
			print("  fell into the ground going %v: %v, ground %.2f" % [Pieces.DIRS[d], me().global_position, g])
	check(ok, "and can step off every side")


func _power() -> void:
	me().teleport(Vector3(0, 1.4, -50))
	stock({"plank": 260, "stone": 20})
	for x in range(1, 5):
		for z in range(-19, -14):
			await put("floor", Vector3i(x, 0, z))
	stock({"plank": 60, "gear": 30, "copper": 60, "circuit": 10, "glass": 12, "stone": 12})
	var printer := await stand("printer", Vector3(3.0, 1.3, -46.0))
	var cnc := await stand("cnc", Vector3(6.0, 1.3, -46.0))
	var lathe := await stand("lathe", Vector3(9.5, 1.3, -46.0))
	var winder := await stand("winder", Vector3(3.0, 1.3, -49.0))
	var bench := await stand("solder_bench", Vector3(6.0, 1.3, -49.0))
	var sew := await stand("sewing", Vector3(9.5, 1.3, -49.0))
	check(printer != null and cnc != null and lathe != null and winder != null and bench != null and sew != null, "a full workshop fits on a deck")
	check(b.unpowered.size() == 4 and not b.unpowered.has(bench.id), "four machines want power")
	stock({"filament": 9, "plank": 20, "copper": 9, "gear": 6, "crystal": 3, "fibre": 60, "rope": 4, "glass": 4})
	b.queue_up(printer.id, recipe("printer", "tugboat"), 1)
	await wait(2.0)
	check(printer.data.left > 15.9, "nothing prints without it")
	Save.give({"plank": 12, "gear": 4, "copper": 4})
	var mill := await stand("turbine", Vector3(12.0, 1.3, -55.5))
	check(mill != null and b.unpowered.is_empty(), "one wind turbine runs them all")
	await wait(17.0)
	check(printer.data.get("out", {}).get("tugboat", 0) == 1, "printed a little tugboat")
	for id: int in [printer.id, cnc.id, lathe.id, winder.id, mill.id]:
		b.pieces[id].node.name = b.pieces[id].kind
	check(b.take_down(mill.id) == "", "took the turbine down")
	await wait(0.2)
	check(b.unpowered.size() == 4, "and they stop")


func _make() -> void:
	# Every recipe in the game has to work at the station it names.
	Save.tools = ["rod", "hammer", "pick", "axe", "big_pack"]
	await stand("turbine", Vector3(12.0, 1.3, -55.5))
	me().teleport(Vector3(4.5, 1.4, -51.5))
	var made := 0
	var bad := PackedStringArray()
	for i in Items.RECIPES.size():
		var r: Dictionary = Items.RECIPES[i]
		if not r.has("seconds") or r.at in ["kiln", "sawbench", "campfire"]:
			continue
		var at: Array = b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == r.at)
		stock(r.cost)
		var why := b.queue_up(at[0].id, i, 1)
		await wait(0.1)
		b._run(r.seconds + 1.0, true)
		await wait(0.1)
		if why or at[0].data.get("out", {}).get(r.gives, 0) < r.get("count", 1):
			bad.append("%s at %s: %s" % [r.gives, r.at, why])
		b.ask(at[0].id, "collect", {"items": {r.gives: 99}})
		await wait(0.1)
		made += 1
	check(bad.is_empty(), "all %d machine recipes work %s" % [made, bad])
	check(Save.tools.has("lure") and Save.tools.has("turned_rod"), "lure and turned rod are worn at once")
	for id: String in Items.LIST:
		if Items.mesh_of(id).get_surface_count() == 0:
			bad.append(id)
	for k: String in Pieces.LIST:
		if Pieces.sample(k).get_surface_count() == 0:
			bad.append(k)
		for item: String in Pieces.LIST[k].cost:
			if not Items.LIST.has(item):
				bad.append("%s costs unknown %s" % [k, item])
	check(bad.is_empty(), "everything has a picture %s" % bad)


func _decorate() -> void:
	me().teleport(Vector3(6.0, 1.4, -53.0))
	Save.log_book = {"0": {"count": 1, "best": 0.1}, "4": {"count": 1, "best": 9.0}}
	stock({"plank": 20, "pot": 2, "figurine": 1, "chair": 1, "sign": 1, "rug": 1, "poppy": 5, "bluebell": 3, "fence": 2, "candle": 1, "plush": 1})
	var rug := await stand("rug", Vector3(6.0, 1.3, -52.5))
	var table := await stand("table", Vector3(6.0, 1.3, -52.5))
	check(rug != null and table != null, "a table stands on a rug")
	var top := Base.top_of(table)
	var pot := await stand("pot", Vector3(5.7, top, -52.5))
	var fig := await stand("figurine", Vector3(6.3, top, -52.5))
	check(pot != null and fig != null, "small things stand on the table")
	check(b.why_keep(table.id).contains("standing on it"), "so the table stays: %s" % b.why_keep(table.id))
	b.ask(pot.id, "flower", {"flower": "poppy", "paid": {"poppy": 1}})
	b.ask(fig.id, "fish", {"species": 4})
	await wait(0.1)
	check(pot.data.flower == "poppy" and pot.parts.has("plants") and fig.data.species == 4, "poppies in the pot, a Lantern Gob on the stand")
	Save.tools.append("brush")
	me().hold("brush")
	me().hands.paint = "bluebell"
	me().teleport(Vector3(6.0, 1.4, -50.9))
	await wait(0.3)
	face(table.pos + Vector3(0, 0.6, 0))
	await wait(0.1)
	var blue := Save.count("bluebell")
	press("reel")
	await wait(0.2)
	press("reel", false)
	check(table.data.get("paint", -1) == 4 and Save.count("bluebell") == blue - 1, "painted the table blue for one bluebell")
	var chair := await stand("chair", Vector3(9.0, 1.3, -52.5))
	me().hold("hammer")
	me().sit(chair)
	await wait(0.3)
	check(me().sitting and me().global_position.distance_to(chair.pos) < 0.6, "sat down")
	press("forward")
	await wait(0.3)
	press("forward", false)
	await wait(0.4)
	check(not me().sitting and me().is_on_floor(), "and got up again (%v)" % me().global_position)
	var sign := await stand("sign", Vector3(3.0, 1.3, -55.5))
	b.ask(sign.id, "write", {"text": "Red's boathouse"})
	await wait(0.1)
	check(sign.data.text == "Red's boathouse" and sign.parts.words.text == sign.data.text, "the sign says what you wrote")
	check(await put("fence", Vector3i(1, 0, -19), 3) == "", "a picket fence on the edge")
	var paid := Save.count("sunflower")
	Save.give({"sunflower": 1})
	var planter := await stand("planter", Vector3(10.5, 1.3, -52.75))
	if planter != null:
		b.ask(planter.id, "plant", {"crop": "sunflower", "paid": {"sunflower": 1}})
		Save.take({"sunflower": 1})
		await wait(0.1)
		b.ask(planter.id, "water")
		b._run(230.0, true)
		await wait(0.1)
		b.ask(planter.id, "harvest")
		await wait(0.1)
	check(Save.count("sunflower") == paid + 4, "one sunflower grew into four")


func _menus() -> void:
	var panels: Panels = main.hud.panels
	var sizes := {}
	var spill := PackedStringArray()
	stock({"plank": 64, "stone": 30, "copper": 40, "gear": 20, "circuit": 9, "glass": 33, "rope": 12, "fibre": 44})
	var ids := {}
	for p: Base.Piece in b.pieces.values():
		ids[p.kind] = p.id
	var shows: Array = [["pack", 0], ["build", 0], ["shop", 0], ["log", 0], ["goal", 0], ["map", 0], ["paint", 0], ["workbench", 0], ["station", ids.printer], ["station", ids.cnc], ["vase", ids.pot], ["sign", ids.sign], ["planter", ids.planter]]
	for t: String in Pieces.TABS:
		shows.append(["build", 0, t])
	for show: Array in shows:
		if show.size() > 2:
			panels.tab = show[2]
		panels.open(show[0], show[1])
		await wait(0.15)
		var frame: Control = panels.get_child(0).get_child(0)
		sizes.get_or_add(frame.size, []).append(show[0])
		for card: Control in panels.find_children("*", "Button", true, false):
			for inner: Control in card.find_children("*", "Label", true, false):
				if inner.get_global_rect().end.x > card.get_global_rect().end.x + 1.0 or inner.get_global_rect().end.y > card.get_global_rect().end.y + 1.0:
					spill.append("%s %s: %s" % [show[0], panels.tab, inner.text])
		if frame.get_global_rect().size.y > 700.0:
			spill.append("%s is too tall" % show[0])
		panels.close()
		await wait(0.05)
	check(sizes.size() == 1, "every window is the same size: %s" % [sizes.keys() if sizes.size() == 1 else sizes])
	check(spill.is_empty(), "and nothing spills out of its box %s" % spill)
