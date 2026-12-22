extends "res://tests/base.gd"
## Workshop, flowers, paint, seats, menus and floors on uneven ground:
##   tools/test.sh workshop


func _ready() -> void:
	await start()
	b = world.base
	Net.play_solo()
	open_test_ideas()
	await wait(0.5)
	world.lurker.set_physics_process(false)
	await _slope()
	await _power()
	await _make()
	_rounded()
	await _decorate()
	await _cute()
	await _castle()
	await _menus()
	await _again()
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
	me().teleport(Vector3(3.0, 1.4, -44.5))
	await wait(1.0)
	check(b.power.speed(printer) == 1.0, "the printer works by hand with someone nearby")
	stock({"filament": 9, "plank": 20, "copper": 9, "gear": 6, "crystal": 3, "fibre": 60, "rope": 4, "glass": 4})
	b.queue_up(printer.id, recipe("printer", "tugboat"), 1)
	await wait(2.0)
	check(printer.data.left > 12.5 and printer.data.left < 14.5, "hand printing keeps the original speed")
	Save.give({"plank": 12, "gear": 4, "copper": 4})
	var mill := await stand("turbine", Vector3(12.0, 1.3, -55.5))
	check(mill != null, "built a wind turbine for the workshop")
	me().teleport(Vector3(0, 1.4, -56))
	await wait(1.1)
	check(b.power.speed(printer) > 1.0, "wind power runs the printer faster without anyone at it")
	await wait(13.0)
	check(printer.data.get("out", {}).get("tugboat", 0) == 1, "printed a little tugboat")
	for id: int in [printer.id, cnc.id, lathe.id, winder.id, mill.id]:
		b.pieces[id].node.name = b.pieces[id].kind
	check(b.take_down(mill.id) == "", "took the turbine down")
	await wait(1.1)
	check(b.power.speed(printer) == 0.0, "an unattended printer rests when the power goes out")


func _make() -> void:
	# Every recipe in the game has to work at the station it names.
	Save.tools = ["rod", "hammer", "pick", "axe", "big_pack"]
	await stand("turbine", Vector3(12.0, 1.3, -55.5))
	me().teleport(Vector3(4.5, 1.4, -51.5))
	var made := 0
	var bad := PackedStringArray()
	for i in Items.RECIPES.size():
		var r: Dictionary = Items.RECIPES[i]
		if not r.has("seconds") or not Base.is_machine(r.at) or r.at in ["kiln", "sawbench", "campfire", "sunfurnace"]:
			continue
		var at: Array = b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == r.at)
		if at.is_empty():
			bad.append("Missing station for %s" % r.gives)
			continue
		var station: Base.Piece = at[0]
		me().teleport(station.pos + Vector3(0, 0.3, 0.7))
		stock(r.cost)
		var why := b.queue_up(at[0].id, i, 1)
		await wait(0.1)
		b.power.step(1.0, Clock.now)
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


## The rounded models keep their old footprints, stand on the floor and seat people where
## they always sat. The saw's log still has room to roll over the top.
func _rounded() -> void:
	var bad := PackedStringArray()
	for kind: String in RoundLooks.KINDS:
		if not Pieces.LIST.has(kind):
			continue
		var size: Vector3 = Pieces.LIST[kind].size
		var box := Pieces.plain(kind).get_aabb()
		var tall: float = {"trap": 2.8, "sign": 1.75}.get(kind, size.y + 0.08)
		if box.position.y < -0.005 or box.position.y > 0.03 or box.end.y > tall:
			bad.append("%s stands %.2f to %.2f" % [kind, box.position.y, box.end.y])
		# The CNC's tray for finished things has always hung off its side.
		var wide := size * (0.75 if kind == "cnc" else 0.6)
		if -box.position.x > wide.x or box.end.x > wide.x or -box.position.z > wide.z or box.end.z > wide.z:
			bad.append("%s spreads to %v" % [kind, box.size])
	for seat: Array in [["chair", 0.0], ["rocking_chair", 0.0], ["bench", 0.07], ["stool", 0.0]]:
		var kind: String = seat[0]
		var top := _top_at(Pieces.plain(kind), 0.0, seat[1], 0.75)
		var want: float = Pieces.LIST[kind].seat
		if top < want - 0.01 or top > want + 0.09:
			bad.append("%s seat at %.2f, sat at %.2f" % [kind, top, want])
	var saw := Pieces.plain("sawbench")
	for x: float in [-0.5, -0.25, 0.25, 0.5]:
		for z: float in [-0.15, -0.035, 0.08]:
			var under := _top_at(saw, x, z, 1.3)
			if under > 0.86:
				bad.append("the saw's log hits something at %.2f, %.2f (%.2f)" % [x, z, under])
	if absf(_top_at(saw, 0.6, 0.33, 1.3) - 0.982) > 0.02:
		bad.append("new planks don't sit on their rest")
	var glass := Pieces.plain("tank_water").get_aabb()
	if glass.position.y > 0.8 or glass.end.y < 0.95 or glass.size.x < 0.6:
		bad.append("the tank's water doesn't hold the fish's swim %s" % glass)
	check(bad.is_empty(), "rounded pieces keep their size, seats and work spots %s" % bad)


## The highest point of the mesh straight above (x, z), below `under`.
func _top_at(mesh: Mesh, x: float, z: float, under: float) -> float:
	var v: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var best := -INF
	var p := Vector2(x, z)
	for i in range(0, v.size(), 3):
		var a := Vector2(v[i].x, v[i].z)
		var b2 := Vector2(v[i + 1].x, v[i + 1].z)
		var c := Vector2(v[i + 2].x, v[i + 2].z)
		var d := (b2 - a).cross(c - a)
		if absf(d) < 1e-9:
			continue
		var u := (p - a).cross(c - a) / d
		var w := (b2 - a).cross(p - a) / d
		if u < 0.0 or w < 0.0 or u + w > 1.0:
			continue
		var y := v[i].y + (v[i + 1].y - v[i].y) * u + (v[i + 2].y - v[i].y) * w
		if y < under:
			best = maxf(best, y)
	return best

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
		me().teleport(planter.pos + Vector3(0, 0.1, 1.4))
		await wait(0.2)
		me().hands.garden.order(planter, 4, "plant", "sunflower")
		await wait(0.25)
		for i in 6:
			planter.data.moisture = 0.42
			b._run(Clock.DAY * 0.12, true)
		me().hands.garden.order(planter, 4, "pick")
		await wait(0.15)
	check(Save.count("sunflower") >= paid + 2, "one sunflower grew into several")


func _menus() -> void:
	var panels: Panels = main.hud.panels
	var sizes := {}
	var spill := PackedStringArray()
	stock({"plank": 64, "stone": 30, "copper": 40, "gear": 20, "circuit": 9, "glass": 33, "rope": 12, "fibre": 44})
	var ids := {}
	for p: Base.Piece in b.pieces.values():
		ids[p.kind] = p.id
	var shows: Array = [["pack", 0], ["build", 0], ["shop", 0], ["log", 0], ["goal", 0], ["map", 0], ["paint", 0], ["workbench", 0], ["station", ids.printer], ["station", ids.cnc], ["vase", ids.pot], ["sign", ids.sign], ["planter", ids.planter], ["aquarium", ids.aquarium], ["rod", 0], ["sand", 0], ["station", ids.sunfurnace]]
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


func _cute() -> void:
	stock({"plank": 60, "copper": 12, "glass": 20, "sand": 12, "charm_star": 1, "charm_otter": 1, "poppy": 3})
	me().teleport(Vector3(4.5, 1.4, -54.0))
	Clock.now = Clock.DAY * 0.3
	var furnace := await stand("sunfurnace", Vector3(3.0, 1.3, -53.0))
	b.queue_up(furnace.id, recipe("sunfurnace", "glass"), 3)
	await wait(8.6)
	check(furnace.data.get("out", {}).get("glass", 0) == 1, "sunlight melts sand into glass")
	Clock.now = Clock.DAY * 0.8
	await wait(9.0)
	check(furnace.data.out.glass == 1 and b.idle(furnace).contains("sun"), "not at night: %s" % b.idle(furnace))
	Clock.now = Clock.DAY * 0.3
	var tank := await stand("aquarium", Vector3(6.0, 1.3, -57.0))
	if tank == null:
		tank = await stand("aquarium", Vector3(6.0, 1.3, -54.75))
	Save.bag = [{"species": 1, "weight": 1.2, "value": 12}, {"species": 0, "weight": 0.2, "value": 5}]
	b.ask(tank.id, "shape", {"shape": 3, "w": 2.6, "h": 1.4, "plants": [0, 1, 3, 5, 99], "decor": [0, 1], "sand": 2})
	await wait(0.1)
	check(int(tank.data.shape) == 3 and is_equal_approx(tank.data.w, 2.6) and tank.data.plants.size() == 5 and int(tank.data.plants[4]) < Cute.PLANTS.size(), "half-moon aquarium, 2.6 m wide, planted")
	b.ask(tank.id, "shape", {"w": 999.0})
	await wait(0.1)
	check(tank.data.w <= Cute.MAX_SIZE.x, "and it can't swallow the house (%.1f m)" % tank.data.w)
	me().teleport(tank.pos + Vector3(0, 0.3, 1))
	b.display_fish(tank.id, "fish_in", Save.bag[0])
	b.display_fish(tank.id, "fish_in", Save.bag[0])
	await wait(0.2)
	check(tank.data.fish.size() == 2 and tank.parts.swimmers.size() == 2, "two fish moved in")
	check(b.why_keep(tank.id).contains("fish"), "so it stays put")
	var had := Save.bag.size()
	b.ask(tank.id, "fish_out", {"fish_id": tank.data.fish[0].id})
	await wait(0.2)
	check(tank.data.fish.size() == 1 and Save.bag.size() == had + 1, "and you can take one back")
	for shape in Cute.SHAPES.size():
		b.ask(tank.id, "shape", {"shape": shape, "w": 1.6})
		await wait(0.05)
		check(tank.parts.glass.mesh.get_surface_count() == 1, "%s aquarium builds" % Cute.SHAPES[shape]) if tank.parts.glass.mesh.get_surface_count() != 1 else null
	var board := await stand("trophy", Vector3(9.0, 1.3, -55.5))
	Save.receive_fish(2, 6.4)
	b.display_fish(board.id, "show", Save.bag[-1])
	await wait(0.1)
	check(board.parts.words.text.contains("Grumpfish") and board.parts.words.text.contains(Save.player_name), "trophy board reads '%s'" % board.parts.words.text)
	Save.charms = ["charm_star", "charm_otter"]
	Save.rod_paint = ["poppy", ""]
	me()._dress_rod()
	me().hold("rod")
	await wait(0.4)
	check(me().view_rod._charms.size() == 2, "charms hang off the rod")


func _castle() -> void:
	# With the real bucket, on the real beach.
	Save.tools.append("bucket")
	var spot := Vector3(-18, 0, -27)
	for a in 60:
		var p := Vector3(cos(a * 0.21) * 33.0, 0, sin(a * 0.21) * 33.0)
		p.y = world.terrain.height(p.x, p.z)
		if p.y > 0.6 and p.y < 1.3 and world.terrain.slope(p.x, p.z) < 0.25 and not world.terrain.is_cut(p.x, p.z) and not world.harvest.covers(p, 3.0) and absf(p.x) > 6.0:
			spot = p
			break
	me().teleport(spot + Vector3(0, 0.4, 1.8))
	me().hold("bucket")
	await wait(0.6)
	face(spot)
	await wait(0.1)
	await tap("reel")
	await wait(0.3)
	var found: Array = b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "castle")
	check(found.size() == 1, "started a sand castle (%s)" % me().hands.prompt)
	if found.is_empty():
		return
	var castle: Base.Piece = found[0]
	me().hands.sand = 1
	for i in 3:
		face(castle.pos + Vector3(0, Cute.BIT * (castle.data.bits.size()) - 0.03, 0))
		await wait(0.3)
		await tap("reel")
		await wait(0.2)
	check(castle.data.bits.has(Vector3i(0, 1, 0)), "stacked a tower on it: %s" % [castle.data.bits.keys()])
	var n: int = castle.data.bits.size()
	b.ask(castle.id, "mold", {"at": Vector3i(5, 6, 5), "shape": 0})
	await wait(0.1)
	check(castle.data.bits.size() == n, "sand doesn't float")
	for x in range(-3, 4):
		for z in range(-3, 4):
			if absi(x) == 3 or absi(z) == 3:
				b.ask(castle.id, "mold", {"at": Vector3i(x, 0, z), "shape": 3 if (x + z) % 2 else 0})
	await wait(0.3)
	check(castle.data.bits.size() == n + 24, "a wall all the way round, %d shapes" % castle.data.bits.size())
	b.ask(castle.id, "scoop", {"at": Vector3i(3, 0, 3)})
	await wait(0.1)
	check(castle.data.bits.size() == n + 23, "scooped one away")
	await _sticking(castle)


## Shells hold on to something, stairs join at corners, anything can be upside down.
func _sticking(castle: Base.Piece) -> void:
	var top := Vector3i(3, 1, 0)
	for at: Array in [[top, 0], [Vector3i(4, 1, 0), Cute.bit(9, 0, false, 2)], [Vector3i(5, 1, 0), Cute.bit(10, 0, false, 2)]]:
		b.ask(castle.id, "mold", {"at": at[0], "shape": at[1]})
	await wait(0.2)
	var bits: Dictionary = castle.data.bits
	check(bits.has(Vector3i(4, 1, 0)) and not bits.has(Vector3i(5, 1, 0)), "a shell sticks to a wall, but nothing sticks to a shell")
	var f := Cute.loose_frame(bits[Vector3i(4, 1, 0)], bits, Vector3i(4, 1, 0))
	check(is_equal_approx(f.origin.x, -Cute.BIT * 0.5) and f.basis.y.is_equal_approx(Vector3.RIGHT), "flat against it, facing out")
	# One from before they could stick: it stood in the air with nothing under it.
	f = Cute.loose_frame(9 + 64, bits, Vector3i(4, 1, 0))
	check(is_equal_approx(f.origin.x, -Cute.BIT * 0.5), "old ones hanging in the air move to the wall too")
	b.ask(castle.id, "scoop", {"at": top})
	await wait(0.2)
	check(not castle.data.bits.has(top) and not castle.data.bits.has(Vector3i(4, 1, 0)), "take the wall away and the shell comes off")
	# Pointing at things with the bucket.
	b.ask(castle.id, "mold", {"at": Vector3i(-3, 1, 0), "shape": 0})
	await wait(0.3)
	me().hands.sand = 9
	me().hands._sand_turn = 0
	me().teleport(castle.pos + Vector3(-4.2, 0.3, 0).rotated(Vector3.UP, castle.yaw))
	await wait(0.3)
	var wall := castle.pos + (Vector3(-3.5, 1.5, 0) * Cute.BIT).rotated(Vector3.UP, castle.yaw)
	face(wall)
	await wait(0.15)
	await tap("reel")
	await wait(0.4)
	var shell := Vector3i(-4, 1, 0)
	check(int(castle.data.bits.get(shell, -1)) == Cute.bit(9, 0, false, 1), "click a wall with a shell and it goes on the wall (%s)" % [castle.data.bits.get(shell, -1)])
	face(wall)
	await wait(0.15)
	await tap("take_down")
	await wait(0.3)
	check(not castle.data.bits.has(shell) and castle.data.bits.has(Vector3i(-3, 1, 0)), "scooping takes the shell, not the wall behind it")
	me().hands.sand = 4
	await tap("flip")
	face(wall)
	await wait(0.15)
	await tap("reel")
	await wait(0.3)
	check(int(castle.data.bits.get(shell, 0)) / 128 == 1, "stairs upside down")
	await tap("flip")
	# Corners, the way they climb: 0 is away (-z), 1 is left (-x), 2 is towards us, 3 is right.
	var two := func(turn: int, at: Vector3i, other: int) -> int: return Cute.joins({Vector3i.ZERO: Cute.bit(4, turn), at: Cute.bit(4, other)}, Vector3i.ZERO, Cute.bit(4, turn))[0]
	check(two.call(0, Vector3i(0, 0, -1), 3) == 1 and two.call(0, Vector3i(0, 0, 1), 3) == 2 and two.call(0, Vector3i(1, 0, 0), 0) == 0 and two.call(0, Vector3i(0, 0, -1), 2) == 0, "stairs meet at outer and inner corners, and stay straight in a row")
	check(Cute.joins({Vector3i(0, 0, -1): Cute.bit(4, 3, true)}, Vector3i.ZERO, Cute.bit(4, 0))[0] == 0, "upside down ones don't join with upright ones")
	for v in [-5, 31, 4095, 99999]:
		var clean := Cute.clean_bit(v)
		if clean % 32 >= Cute.BITS.size() or clean / 256 >= Cute.SIDES.size() or clean < 0:
			check(false, "a made-up shape gets through: %d became %d" % [v, clean])
	# The first shape of a castle is the one you picked.
	var inland := castle.pos - Vector3(castle.pos.x, 0, castle.pos.z).normalized() * 2.2
	inland.y = world.terrain.height(inland.x, inland.z)
	var why := b.build("castle", Vector3i.ZERO, Cute.bit(1), inland, 0.0)
	await wait(0.3)
	var newest: Base.Piece = b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "castle")[-1]
	check(why == "" and newest.id != castle.id and newest.data.bits == {Vector3i.ZERO: 1}, "a castle starts with the shape you picked %s" % why)
	if newest.id != castle.id:
		b.take_down(newest.id)
		await wait(0.3)


func _again() -> void:
	var before := b.pieces.size()
	var bits: int = b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "castle")[0].data.bits.size()
	Net.leave()
	await wait(0.3)
	Net.play_solo()
	await wait(0.5)
	var castle: Array = b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "castle")
	check(b.pieces.size() == before and castle[0].data.bits.size() == bits, "all of it survives a restart")
	# Red's own world, as it was the last time it was saved.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--old-world="):
			Net.leave()
			await wait(0.2)
			DirAccess.copy_absolute(arg.trim_prefix("--old-world="), World.world_path(3))
			Save.world_slot = 3
			Net.play_solo()
			await wait(0.5)
			var kinds := {}
			for p: Base.Piece in b.pieces.values():
				kinds[p.kind] = kinds.get(p.kind, 0) + 1
			check(not b.pieces.is_empty() and b.strength.size() == b.slots.size(), "Red's world opens: %s, day %d" % [kinds, Clock.day()])
