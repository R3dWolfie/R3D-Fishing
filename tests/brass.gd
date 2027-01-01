extends Bot
## Things made by hand on the lathe and the router, what people order of them, what they do at home, and the claw
## machine. Alone with real keys, part by part, then a host and a guest: tools/test.sh brass [--solo|--coop]
## PART=turn for one of them. PART=money measures a day of the shop with and without, PART=claw_money the claw machine.

const Fixture := preload("res://tests/neighbour_fixture.gd")
const AT := Vector3(6.6, 1.3, -37.2)
const PARTS := ["rules", "turn", "carve", "orders", "toys", "kept", "bad", "claw_rules", "claw_said", "claw_play", "claw_people", "claw_guests", "claw_kept", "ideas"]

var base: Base
var s: PrintShop
var said: Array[String] = []
var ids := {}
var _role := "solo"
var _sync := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	Engine.max_fps = 0 if _role == "solo" else 90
	await start()
	base = world.base
	s = world.print_shop
	base.said.connect(func(words: String) -> void: said.append(words))
	Settings.now.pause = 0
	world.lurker.set_physics_process(false)
	Save.world_rules[0] = {"rain": 0, "free_building": true, "free_ideas": true, "hunger": 0.0, "thirst": 0.0}
	match _role:
		"guest": await _guest()
		"host": await _host()
		_:
			Net.play_solo()
			Controls.set_menu_open(false)
			var only := OS.get_environment("PART")
			for part: String in PARTS + ["money", "claw_money", "claw_cafe_money"]:
				if part in only.split(",") or only.is_empty() and not part.ends_with("money"):
					print("-- ", part)
					await call("_" + part)
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


# ------------------------------------------------------------------ helpers

func _write(what: String, words := "x") -> void:
	var f := FileAccess.open(_sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(words)
	f.close()
	DirAccess.rename_absolute(_sync.path_join(what + ".tmp"), _sync.path_join(what))


func _read(what: String, seconds := 60.0) -> String:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)
	return FileAccess.get_file_as_string(_sync.path_join(what))


func _p(key: String) -> Base.Piece:
	return base.pieces.get(ids.get(key, -1))


## A deck beside the pier. `with` says what stands on it: counter, printer, lathe, router, claw, jar. data by name.
func _deck(with: Array, part := 1.06, data := {}, more: Array = []) -> void:
	s.reset()
	world.cafe.reset()
	world.claw.reset()
	world.neighbours.reset()
	var f := Fixture.new()
	for z in range(-16, -10):
		for x in [1, 2, 3, 4]:
			f.put("floor", Vector3i(x, 0, z))
	var where := {"counter": [PrintData.COUNTER, AT, 0.0], "printer": [PrintData.PRINTER, Vector3(6.4, 1.3, -32.0), 0.0], "lathe": ["lathe", Vector3(3.8, 1.3, -33.0), PI],
		"router": ["cnc", Vector3(9.6, 1.3, -33.0), PI], "claw": [ClawData.KIND, Vector3(10.6, 1.3, -38.6), PI], "jar": ["granny_jar", Vector3(6.6, 1.3, -34.6), 0.0]}
	ids = {}
	for key: String in with:
		ids[key] = f.prop(where[key][0], where[key][1], where[key][2], data.get(key, {"sparks": 3000.0} if key == "jar" else {}))
	for row: Array in more:
		ids[row[0]] = f.prop(row[1], row[2], 0.0, row[3])
	Clock.now = Clock.DAY * part
	base.load_state(f.rows)
	world.neighbours.rooms.index()
	world.neighbours.layout_changed()
	base.kitchen.send_to(1)
	said.clear()
	Save.pack = {}
	Save.cafe_paid.clear()                  # the host has just forgotten what it paid too
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	me().pick(0)
	me().teleport(Vector3(5.2, 1.5, -34.6))
	await wait(1.5)


## Stands in front of a piece and looks at a spot of it.
func _stand(p: Base.Piece, high := 1.0, far := 1.2, side := 0.0) -> void:
	me().teleport(p.node.to_global(Vector3(side, 0.05, far)))
	face(p.node.to_global(Vector3(side * 0.5, high, 0)))
	await wait(0.2)
	face(p.node.to_global(Vector3(side * 0.5, high, 0)))
	await wait(0.1)


func _mouse(motion: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = motion
	me()._unhandled_input(e)


func _look_speed() -> float:
	return 0.0006 + 0.0038 * float(Settings.now.sensitivity)


## Follows the curve with the mouse. off: how far beside it, by bit.
func _turned(p: Base.Piece, off: Callable) -> void:
	var h := world.benches.hands
	var since := Clock.now
	press("reel")
	await wait(0.1)
	while BrassWork.step(p) == "turn" and Clock.now - since < 25.0:
		var j := BrassWork.job(p)
		var want := clampf(BrassWork.want(j.model, minf(float(j.t) + 0.08, BrassWork.TURN) / BrassWork.TURN) + float(off.call((j.line as Array).size())), 0.0, 1.05)
		_mouse(Vector2(0, (h.value - want) / (_look_speed() * BrassHands.PER_PIXEL)))
		await get_tree().physics_frame
	press("reel", false)
	await wait(0.2)


func _clamped(tight := BrassWork.SNUG) -> void:
	press("reel")
	await until(func() -> bool: return world.benches.hands.busy() and world.benches.hands.value >= tight - 0.01, 4.0)
	press("reel", false)
	await wait(0.3)


func _brushed(p: Base.Piece) -> void:
	press("reel")
	await wait(0.15)
	var h := world.benches.hands
	var since := Clock.now
	var row := 0
	while BrassWork.step(p) == "dust" and Clock.now - since < 25.0:
		var to := Vector2((0.29 if row % 2 == 0 else -0.29), -0.17 + 0.085 * (row % 5))
		var way := (to - h.brush).limit_length(0.02)
		if way.length() < 0.004:
			row += 1
		var turned := Vector3(way.x, 0, way.y).rotated(Vector3.UP, p.yaw - me().yaw) / (_look_speed() * BrassHands.BRUSH)
		_mouse(Vector2(turned.x, turned.z))
		await get_tree().physics_frame
	press("reel", false)
	await wait(0.2)


func _item(model: String, colors := ["plain"], stars := 2) -> String:
	var item := PrintData.id(model, stars, colors)
	PrintLooks.learn(item)
	return item


# ------------------------------------------------------------------ the rules

func _rules() -> void:
	for model: String in BrassData.THINGS:
		var info: Dictionary = BrassData.THINGS[model]
		for colors: Array in [["plain"], ["poppy"]]:
			if BrassData.metal(model) and colors[0] != "plain":
				check(BrassData.cost(info.at, model, colors).is_empty(), "nobody paints a %s" % info.name)
				continue
			var item := PrintData.id(model, 3, colors)
			var it := PrintData.read(item)
			check(item.begins_with("made:") and it.model == model and it.colors == colors and PrintLooks.learn(item), "%s: %s" % [item, Items.name_of(item)])
			var box := Items.mesh_of(item).get_aabb()
			check(absf(box.position.y) < 0.004 and box.get_longest_axis_size() > 0.18 and box.get_longest_axis_size() < 0.42, "it stands on its foot, %.2f m" % box.get_longest_axis_size())
			var tris: int = Items.mesh_of(item).surface_get_array_len(0) / 3
			check(tris < 6500, "%d triangles" % tris)
			check(not BrassData.cost(info.at, model, colors).is_empty() and BrassData.cost("lathe" if info.at == "cnc" else "cnc", model, colors).is_empty(), "made at the %s and nowhere else" % info.at)
			check(PrintShopData.price(item) > 0 and Present.known(item), "worth $%d" % PrintShopData.price(item))
	for bad: Variant in ["made:duck:3:plain", "print:top:3:plain", "made:top:4:plain", "made:top:3:mud", "made:top:3", "made:", 5, null, "made:top:3:plain:x"]:
		check(PrintData.read(bad).is_empty(), "%s is nothing" % [bad])
	check(PrintData.words("top", ["plain"]) == "a wooden spinning top" and PrintData.words("bell", ["plain"]) == "a brass bell" and PrintData.words("eggcup", ["poppy"]) == "a red egg cup", "what they're called")
	check(PrintShopData.big_words({"model": "pawn", "n": 8, "colors": ["plain"]}) == "8 chess pieces, plain wood", PrintShopData.big_words({"model": "pawn", "n": 8, "colors": ["plain"]}))
	for model: String in BrassData.at("lathe"):
		var fast := 0.0
		for i in 90:
			fast = maxf(fast, absf(BrassWork.want(model, (i + 1) / 90.0) - BrassWork.want(model, i / 90.0)) * 90.0 / BrassWork.TURN)
		check(fast < 0.50, "a paw can follow the %s: %.2f of its thickness a second" % [model, fast])
	check(BrassWork.stars(range(36).map(func(i: int) -> int: return int(i > 26))) == 3 and BrassWork.stars(range(36).map(func(i: int) -> int: return int(i > 17))) == 2 and BrassWork.stars(range(36).map(func(_i: int) -> int: return 2)) == 1, "stars for the lathe")
	check(BrassWork.grip(0.66) == 2 and BrassWork.grip(0.5) == 1 and BrassWork.grip(0.2) == 0 and BrassWork.grip(1.0) == 0, "and for a clamp")
	check(BrassWork.patches(BrassWork.ALL) == 40 and BrassWork.patches(BrassWork.swept(BrassWork.ALL, Vector2(-0.3, 0), Vector2(0.3, 0))) == 16, "one stroke clears three rows")
	var odd := PrintWords.all_lines().filter(func(l: String) -> bool: return l.length() > 76 or l.contains("!") or l.contains(char(0x2014)) or l.contains("  "))
	odd += ClawWords.all_lines().filter(func(l: String) -> bool: return l.length() > 64 or l.contains("!") or l.contains(char(0x2014)))
	check(odd.is_empty(), "nobody shouts or talks for long: %s" % [odd])


# ------------------------------------------------------------------ the lathe, with real keys

func _turn() -> void:
	await _deck(["lathe"])
	var p := _p("lathe")
	Save.give({"plank": 4, "copper": 6, "poppy": 1})
	await _stand(p)
	check(me().hands.keys.contains("Make something by hand") and me().hands.prompt.contains("Lathe"), "the lathe offers it: %s | %s" % [me().hands.prompt, me().hands.keys])
	await tap("pick_piece")
	await wait(0.4)
	check(main.hud.panels.kind == BrassPage.KIND, "a window opens")
	var go: Button = main.hud.panels.find_child("Go", true, false)
	check(go != null and not go.disabled and main.hud.panels.find_child("Thing_bell", true, false) != null and main.hud.panels.find_child("Thing_box", true, false) == null, "with what a lathe can make")
	BrassPage._flower = "poppy"
	main.hud.panels._show()
	await wait(0.1)
	(main.hud.panels.find_child("Go", true, false) as Button).pressed.emit()
	BrassPage._flower = "plain"
	check(await until(func() -> bool: return BrassWork.step(p) == "turn", 3.0) and Save.count("plank") == 3 and Save.count("poppy") == 0, "a plank and a poppy are on it")
	await wait(0.4)
	check(me().hands.prompt.contains("dots") and me().hands.keys.begins_with("Hold LMB"), "%s | %s" % [me().hands.prompt, me().hands.keys])
	var t := Clock.now
	await _turned(p, func(_i: int) -> float: return 0.0)
	check(BrassWork.step(p) == "done" and int(p.data.made.stars) == 3, "followed closely: three stars, %.1f s, %s" % [Clock.now - t, p.data.get("made", {}).get("line", [])])
	await _stand(p)
	check(me().hands.prompt == "E  Take the red spinning top  ★★★", me().hands.prompt)
	await tap("interact")
	var item := "made:top:3:poppy"
	check(await until(func() -> bool: return Save.count(item) == 1, 3.0) and not p.data.has("made"), "it's in the pack")
	# Badly: too thick all along, then too thin.
	for row: Array in [[0.24, 1], [-0.2, 1], [0.0, 2]]:
		BrassWork.start(p, "holder", ["plain"])
		base._tell(p)
		await _stand(p)
		await _turned(p, func(i: int) -> float: return row[0] if row[0] != 0.0 else (0.22 if i % 2 == 0 and i < 30 or i < 8 else 0.0))
		var line: Array = BrassWork.job(p).line
		check(int(BrassWork.job(p).stars) <= row[1] and line.size() == BrassWork.BITS, "%.2f beside it: %d star(s) %s" % [row[0], BrassWork.job(p).stars, line])
		p.data.erase("made")
	# Let go and it waits, for anybody.
	BrassWork.start(p, "pawn", ["plain"])
	base._tell(p)
	await _stand(p)
	press("reel")
	await wait(1.5)
	press("reel", false)
	await wait(0.3)
	var at := float(BrassWork.job(p).t)
	await wait(1.5)
	check(at > 0.8 and is_equal_approx(float(BrassWork.job(p).t), at), "let go and it waits, at %.1f s" % at)
	Save.pack = {}
	await tap("pick_piece")
	check(await until(func() -> bool: return not p.data.has("made"), 3.0) and Save.count("plank") == 1, "taken off again, the plank is back")
	# By the queue: it waits while something is made by hand.
	p.data["queue"] = [Items.RECIPES.find(Items.recipes_at("lathe")[0])]
	StationJobs.load_queue(p.data, "lathe")
	BrassWork.start(p, "pawn", ["plain"])
	base._tell(p)
	var left := float(p.data.get("left", -1.0))
	await wait(3.0)
	check(is_equal_approx(float(p.data.get("left", -1.0)), left) and not base._making.stations.has(p.id), "what it made by itself waits meanwhile")
	p.data.erase("made")
	base._tell(p)
	check(await until(func() -> bool: return int(p.data.get("out", {}).values().reduce(func(a: int, b: int) -> int: return a + b, 0)) > 0, 25.0), "and goes on afterwards")


# ------------------------------------------------------------------ the router, with real keys

func _carve() -> void:
	await _deck(["router", "jar"])
	var p := _p("router")
	Save.give({"plank": 4, "copper": 4})
	await _stand(p, 0.9, 1.35)
	check(world.benches.start(p, "box", ["plain"]).is_empty(), "three planks")
	check(await until(func() -> bool: return BrassWork.step(p) == "clamp", 3.0) and Save.count("plank") == 1, "the board lies there")
	await wait(0.3)
	check(me().hands.prompt.contains("1 of 2") and me().hands.prompt.length() <= 76, me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(0.3)
	check((BrassWork.job(p).grips as Array).is_empty(), "only a tap doesn't count: %s" % [said])
	await _clamped()
	check((BrassWork.job(p).grips as Array).size() == 1 and int(BrassWork.job(p).grips[0][0]) == 2, "the first one is snug: %s" % [BrassWork.job(p).grips])
	await _clamped()
	check(BrassWork.step(p) == "carve" and int(BrassWork.job(p).stars) == 3, "both snug, it starts: %s" % [BrassWork.job(p)])
	await wait(1.2)
	check(me().hands.prompt.begins_with("It carves the button box"), me().hands.prompt)
	var rate := float(BrassWork.job(p).rate)
	check(rate > 1.5 / BrassWork.seconds("box"), "on sparks it's faster, %.1f times" % (rate * BrassWork.seconds("box")))
	# Away from it, it goes on with sparks and stands still without.
	me().teleport(Vector3(0, 1.4, -75))
	await wait(1.5)
	check(float(BrassWork.job(p).rate) > 0.0, "with sparks it goes on alone")
	_p("jar").data.sparks = 0.0
	await wait(2.5)
	var at := float(BrassWork.job(p).done)
	await wait(2.0)
	check(BrassWork.step(p) == "carve" and is_equal_approx(float(BrassWork.job(p).done), at), "without it waits for somebody, at %.2f" % at)
	await _stand(p, 0.9, 1.35)
	await wait(1.5)
	check(float(BrassWork.job(p).done) > at, "who stands there keeps it going: %s" % me().hands.prompt)
	_p("jar").data.sparks = 3000.0
	check(await until(func() -> bool: return BrassWork.step(p) == "dust", 45.0), "done carving, dust all over it")
	await wait(0.4)
	check(me().hands.prompt == "Brush the dust away", me().hands.prompt)
	var t := Clock.now
	await _brushed(p)
	check(BrassWork.step(p) == "done", "brushed clean in %.1f s" % (Clock.now - t))
	await _stand(p, 0.9, 1.35)
	await tap("interact")
	check(await until(func() -> bool: return Save.count("made:box:3:plain") == 1, 3.0), "and taken off: %s" % [Save.pack])
	# Clamped badly.
	for row: Array in [[0.3, 0.98, 1], [0.66, 0.5, 2]]:
		BrassWork.start(p, "number", ["plain"])
		base._tell(p)
		await wait(0.3)
		await _clamped(row[0])
		await _clamped(row[1])
		check(BrassWork.step(p) == "carve" and int(BrassWork.job(p).stars) == row[2], "clamped at %.2f and %.2f: %d star(s)" % [row[0], row[1], BrassWork.job(p).get("stars", 0)])
		p.data.erase("made")
		base._tell(p)
		await wait(0.2)


# ------------------------------------------------------------------ what people ask for

func _orders() -> void:
	await _deck(["counter", "jar"])
	check(s.quiet(_p("counter")).contains("printer"), "with nothing to make things on nobody comes: %s" % s.quiet(_p("counter")))
	await _deck(["counter", "lathe"])
	check(s.quiet(_p("counter")).is_empty() and BrassData.able(world).size() == 6, "a lathe alone will do")
	var seen := {}
	_p("counter").data["asked"] = 40
	for i in 300:
		var w := s.wish(_p("counter"), "pip")
		seen[w.model] = int(seen.get(w.model, 0)) + 1
		if BrassData.THINGS[w.model].at != "lathe" or BrassData.metal(w.model) and w.colors != ["plain"] or w.colors.size() != 1:
			check(false, "nobody asks for %s" % [w])
	check(seen.size() == 6, "only what a lathe can make: %s" % [seen])
	await _deck(["counter", "lathe", "router", "printer"], 1.06, {"printer": {"level": 2}})
	_p("counter").data["asked"] = 40
	seen = {}
	var made := 0
	for i in 600:
		var w := s.wish(_p("counter"), "pip")
		made += int(BrassData.THINGS.has(w.model))
		seen[w.model] = true
	check(seen.size() == 7 + 10 and made > 180 and made < 360, "with all three they want all of it, %d of 600 wood or brass" % made)
	check(await until(func() -> bool: return not PrintShopData.slips(_p("counter")).is_empty(), 90.0), "somebody asks")
	s.reset()                                    # whoever is on the way may be the one we want
	_p("counter").data["slips"] = [{"id": 900, "who": "fern", "model": "bell", "colors": ["plain"], "day": Clock.day(), "back": Clock.now - 1.0}]
	base._tell(_p("counter"))
	var had := Save.money
	s.put(_p("counter"), _item("bell", ["plain"], 3), Cafe.my_key())
	base._tell(_p("counter"))
	check(await until(func() -> bool: return Save.money > had, 150.0) and Save.money - had == PrintShopData.price("made:bell:3:plain"), "a bell off the shelf brings $%d" % (Save.money - had))
	# A big order.
	var letters := PrintWords.letters()
	check(letters.size() == PrintWords.BIG.size() + BrassWords.BIG.size(), "%d letters" % letters.size())
	_p("counter").data.erase("big")
	s.write_big(_p("counter"), letters.size() - 3)
	check(PrintShopData.big(_p("counter")).model == "bell" and s.into_box(_p("counter"), _item("top"), "").contains("3 bells, brass"), PrintShopData.big_words(PrintShopData.big(_p("counter"))))
	check(s.into_box(_p("counter"), _item("bell"), "").is_empty(), "a bell goes in")
	# Whoever helps takes them off the lathe.
	_p("lathe").data["made"] = {"model": "pawn", "colors": ["plain"], "by": Cafe.my_key(), "step": "done", "stars": 2, "line": [], "grips": [], "t": 0.0, "dust": 0, "done": 0.0}
	check(PrintLink.makers(world).any(func(o: Base.Piece) -> bool: return not PrintLink.finished_print(o).is_empty() and PrintLink.finished_print(o).item == "made:pawn:2:plain"), "whoever helps sees the finished one")
	var row := PrintLink.take_print(_p("lathe"))
	check(row.by == Cafe.my_key() and not _p("lathe").data.has("made"), "and takes it off, it's still whose it was")
	# Without the idea nobody thinks of it.
	Net.set_rule("free_ideas", false)
	Net.set_rule("free_building", false)
	Ideas.bought = {"print_shop": true, "lathe": true}
	check(BrassData.able(world).is_empty(), "without the idea a lathe is only a lathe")
	await _stand(_p("lathe"))
	check(not me().hands.keys.contains("by hand"), "and says nothing of it: %s" % me().hands.keys)
	Net.set_rule("free_ideas", true)
	Net.set_rule("free_building", true)
	Ideas.bought.clear()


# ------------------------------------------------------------------ at home

func _toys() -> void:
	var more: Array = []
	for i in 5:
		more.append([["top", "bell", "rocker", "holder", "box"][i], PrintLooks.KIND, Vector3(3.2 + i * 1.2, 1.3, -41.0), {"item": _item(["top", "bell", "rocker", "holder", "box"][i], ["plain"], 3)}])
	await _deck([], 1.3, {}, more)
	var words := {"top": "Spin it", "bell": "Ring it", "rocker": "Give it a push", "holder": "Light it", "box": "Open it"}
	for key: String in words:
		var p := _p(key)
		me().teleport(p.pos + Vector3(0, 0.1, 1.3))
		face(p.pos + Vector3(0, 0.12, 0))
		await wait(0.3)
		check(me().hands.prompt.ends_with(words[key]), me().hands.prompt.replace("\n", " / "))
		await tap("interact")
		await wait(0.35)
		if BrassToys.LASTS.has(BrassToys.does(p)):
			check(absf(Clock.now - float(p.data.play)) < 1.0 and not p.parts.turn.transform.is_equal_approx(Transform3D.IDENTITY), "the %s moves" % key)
		else:
			check(p.data.on and (p.parts.flame.visible if key == "holder" else p.parts.toy_lid.rotation.x < -0.5), "the %s is %s" % [key, "lit" if key == "holder" else "open"])
			check(me().hands.prompt.ends_with("Blow it out" if key == "holder" else "Close it"), me().hands.prompt.replace("\n", " / "))
			await tap("interact")
			await wait(0.3)
			check(not p.data.on, "and off again")
	await wait(3.0)
	check(_p("bell").parts.turn.transform.is_equal_approx(Transform3D.IDENTITY), "the bell stands still again")
	check(await until(func() -> bool: return world.benches.toys._live.is_empty(), 20.0), "and so does all the rest, in the end")
	# Put down by hand and taken up again.
	Save.pack = {_item("fishsign", ["poppy"]): 1}
	me().hold_item("made:fishsign:2:poppy")
	var n := base.pieces.size()
	await wait(0.4)
	var why := world.printers.set_down(Vector3(5.0, 1.3, -38.6), 0.0)
	me().teleport(Vector3(5.0, 1.4, -37.4))
	check(why.is_empty(), "a sign is put down %s" % why)
	check(await until(func() -> bool: return base.pieces.size() == n + 1, 3.0) and Save.count("made:fishsign:2:poppy") == 0, "it stands there")
	var last: int = base.pieces.keys().max()
	base._request_remove(last)
	check(await until(func() -> bool: return Save.count("made:fishsign:2:poppy") == 1, 3.0), "and comes back whole")


# ------------------------------------------------------------------ saves

func _kept() -> void:
	await _deck(["lathe", "router", "jar"])
	BrassWork.start(_p("lathe"), "bowl", ["tulip"], "me")
	_p("lathe").data.made.line = [0, 0, 1, -1, 0, 0, 0, 0, 0]
	_p("lathe").data.made.t = 2.25
	BrassWork.start(_p("router"), "rocker", ["plain"])
	_p("router").data.made.step = "dust"
	_p("router").data.made.dust = 12345
	var rows: Array = bytes_to_var(var_to_bytes(base.save_state()))
	base.load_state(rows)
	await wait(0.5)
	check(BrassWork.job(_p("lathe")).line.size() == 9 and is_equal_approx(float(BrassWork.job(_p("lathe")).t), 2.25) and BrassWork.step(_p("lathe")) == "turn", "the bowl is as far as it was")
	check(int(BrassWork.job(_p("router")).dust) == 12345, "and so is the dust")
	# Taken down: it all comes back.
	Save.pack = {}
	base._request_remove(ids.lathe)
	await wait(0.4)
	check(Save.count("plank") >= 2 and Save.count("tulip") == 1, "the bowl's planks and its tulip come back with the lathe: %s" % [Save.pack])
	_p("router").data.made.step = "done"
	_p("router").data.made.stars = 3
	base._request_remove(ids.router)
	await wait(0.4)
	check(Save.count("made:rocker:3:plain") == 1, "what's done comes along as it is")
	for bad: Variant in [5, {}, {"step": "turn"}, {"step": "turn", "model": "box", "colors": ["plain"]}, {"step": "clamp", "model": "top", "colors": ["plain"]}, {"step": "done", "model": "bell", "colors": ["poppy"]}, {"step": "turn", "model": "top", "colors": "x"}]:
		var d := {"made": bad}
		BrassWork.tidy(d, "lathe")
		check(not d.has("made"), "%s is thrown out" % [bad])
	var d := {"made": {"step": "turn", "model": "top", "colors": ["plain"], "line": [9, "x", -7, 0.0], "t": INF, "stars": 50, "grips": "no", "dust": "much", "by": 7, "paw": [1, 2, 3, 4]}}
	BrassWork.tidy(d, "lathe")
	check(d.made.line == [3, -3, 0] and float(d.made.t) < 1.0 and d.made.stars == 3 and not d.made.has("paw"), "a strange one is made plain: %s" % [d.made])


func _bad() -> void:
	await _deck(["lathe", "router", "jar"])
	var b := world.benches
	var p := _p("lathe")
	await _stand(p)
	for row: Array in [["made_start", {}], ["made_start", {"model": "top", "colors": ["plain"], "paid": {"plank": 1}, "from": {}}], ["made_start", {"model": "box", "colors": ["plain"], "paid": {"plank": 3}, "from": {}}], ["made_take", {}], ["made_off", {}], ["made_clamp", {"value": 0.66}], ["made_play", {}]]:
		var why := b._request(1, p, me(), row[0], row[1])
		if row[0] == "made_start" and row[1].get("model", "") == "top":
			check(why.is_empty(), "a good one is fine")
			p.data.erase("made")
		else:
			check(not why.is_empty() and not p.data.has("made"), "%s: %s" % [row, why])
	BrassWork.start(p, "top", ["plain"])
	var mem := {}
	for v: float in [NAN, INF, 99.0, -5.0]:
		check(not BrassWork.turn(p, 1, v, mem, Clock.now), "the chisel isn't at %s" % v)
	check(BrassWork.turn(p, 1, 0.5, mem, 10.0) and not BrassWork.turn(p, 1, 0.5, mem, 10.01) and not BrassWork.turn(p, 2, 0.5, {}, 11.0), "one paw at a time, and not faster than time")
	for i in 400:
		BrassWork.turn(p, 1, 0.5, mem, 10.1 + i * 0.08)
	check(BrassWork.step(p) == "done", "nine seconds of it are nine seconds")
	me().teleport(Vector3(0, 1.4, -75))
	await wait(0.2)
	check(not b._request(1, p, me(), "made_take", {}).is_empty() and p.data.has("made"), "nobody takes it from far away")
	p.data.erase("made")
	for v: Variant in ["x", NAN, 3.0, -1.0, null, 0.02]:
		BrassWork.start(_p("router"), "box", ["plain"])
		check(not BrassWork.clamp_down(_p("router"), v).is_empty(), "a clamp can't be at %s" % [v])


# ------------------------------------------------------------------ the claw machine: the rules

const GOOD := ["print:duck:3:sunflower", "made:top:3:poppy", "print:octopus:2:bluebell", "made:bell:3:plain", "print:tugboat:2:poppy", "made:rocker:3:sunflower", "print:snail:3:tulip", "print:star:2:lavender", "made:pawn:2:plain", "print:mushroom:3:poppy", "made:box:3:bluebell", "print:duck:1:plain", "print:cup:3:poppy", "made:eggcup:3:tulip"]

func _full(n := 14, items := GOOD) -> Dictionary:
	var list: Array = []
	for i in ClawData.MOST:
		list.append({"item": items[i % items.size()], "by": Cafe.my_key(), "r": 0.1 * i} if i < n else {})
	return {"slots": list}


func _claw_rules() -> void:
	await _deck(["claw", "jar"], 1.06, {"claw": _full()})
	var p := _p("claw")
	var near := INF
	for i in ClawData.MOST:
		var at := ClawData.spot(i)
		check(absf(at.x) <= ClawData.HALF.x and absf(at.y) <= ClawData.HALF.y and at.distance_to(ClawData.HOME) > 0.15, "place %d is where the claw gets to" % i) if absf(at.x) > ClawData.HALF.x or absf(at.y) > ClawData.HALF.y or at.distance_to(ClawData.HOME) < 0.15 else null
		for o in i:
			near = minf(near, at.distance_to(ClawData.spot(o)))
	check(near > 0.16, "nothing lies in anything else, %.2f m" % near)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for row: Array in [["right on it", 0.0, 0, 0.55, 0.78], ["a bit beside", 0.07, 0, 0.25, 0.55], ["at its edge", 0.125, 0, 0.0, 0.3], ["right on it, third try", 0.0, 2, 0.8, 1.0], ["at its edge after four misses", 0.125, 4, 1.0, 1.0]]:
		var won := 0
		for i in 400:
			won += int(ClawRules.decide(p, ClawData.spot(7) + Vector2(0, row[1]), row[2], rng).out == "win")
		check(won / 400.0 >= row[3] and won / 400.0 <= row[4], "%s: %d%%" % [row[0], won / 4])
	p.data.slots[7] = {}
	for i: int in [2, 6, 8, 11, 12]:
		p.data.slots[i] = {}
	check(ClawRules.decide(p, ClawData.spot(7), 4, rng).out == "miss", "where nothing lies it takes nothing")
	var moved := 0
	for i in 200:
		var d := ClawRules.decide(p, ClawData.spot(9), 0, rng)
		if d.out == "slip":
			moved += int(d.to != d.hit)
			check(p.data.slots[d.to].is_empty() or d.to == d.hit, "it never falls into another") if not (p.data.slots[d.to].is_empty() or d.to == d.hit) else null
	check(moved > 10, "what slips often lies nearer to the hole then, %d times" % moved)
	check(ClawData.price(p) >= ClawData.CHEAP and ClawData.price(p) <= ClawData.DEAR, "$%d a go" % ClawData.price(p))
	# The picture of a go never jumps.
	for out: String in ["win", "slip", "miss"]:
		var play := {"who": 0, "visit": 1, "phase": "drop", "at": 100.0, "go": 1.8, "x": 0.2, "z": -0.2, "hit": 3 if out != "miss" else -1, "out": out, "slip": 0.7, "to": 3}
		var last := ClawData.HOME
		var far := 0.0
		for i in 400:
			var pose := ClawRules.pose(play, 100.0 + i * 0.02)
			far = maxf(far, last.distance_to(pose.at))
			last = pose.at
		check(far < 0.05 and last.distance_to(ClawData.HOME) < 0.01, "%s: smooth, and back over the hole" % out)


# ------------------------------------------------------------------ a player has a go

func _steer_to(at: Vector2, seconds := 6.0) -> void:
	var h := world.claw.hands
	var p := _p("claw")
	press("reel")
	await until(func() -> bool: return ClawData.play(p).get("phase", "") == "move", 2.0)
	var since := Clock.now
	while Clock.now - since < seconds and (h.at.distance_to(at) > 0.004 or h.sway.length() > 0.006):
		var way := at - h.aim
		var turned := Vector3(way.x, 0, way.y).rotated(Vector3.UP, p.yaw - me().yaw) / (_look_speed() * ClawHands.PER_PIXEL)
		_mouse(Vector2(turned.x, turned.z))
		await get_tree().physics_frame


## The same with the keys the line names, in both sets.
func _claw_said() -> void:
	var was: String = Settings.now.key_set
	for keys: String in ["classic", "block"]:
		Settings.put("key_set", keys)
		await _deck(["claw", "jar"], 0.9, {"claw": _full()})
		var p := _p("claw")
		await until(func() -> bool: return p.data.get("lit", false), 8.0)
		for rod: bool in [false, true]:
			me().hold("rod") if rod else me().pick(5)
			await _stand(p, 1.0, 1.35)
			var n := ClawData.filled(p).size()
			var line := Controls.say_now(me().hands.shown_keys())
			check(line.contains("Hold %s and move the mouse" % ("RMB" if keys == "block" else "LMB")), "%s keys: %s" % [keys, line])
			_real("use" if keys == "block" else "reel", true)
			check(await until(func() -> bool: return ClawData.play(p).get("phase", "") == "move", 2.0), "%s keys: that plays" % keys)
			_real("use" if keys == "block" else "reel", false)
			check(await until(func() -> bool: return ClawData.play(p).is_empty(), 15.0), "%s keys: and letting go ends it" % keys)
			await wait(0.5)
			n = ClawData.filled(p).size()
			check(await tap_said("Take one out") and await until(func() -> bool: return ClawData.filled(p).size() == n - 1, 2.0), "%s keys: one out again" % keys)
	Settings.put("key_set", was)


func _claw_play() -> void:
	await _deck(["claw"], 0.9, {"claw": {}})
	var p := _p("claw")
	await _stand(p, 1.0, 1.35)
	check(me().hands.prompt == "Put some prints in, then people come to try", me().hands.prompt)
	var duck := "print:duck:3:poppy"
	PrintLooks.learn(duck)
	Save.pack = {duck: 2, "made:bell:3:plain": 1}
	for item: String in [duck, duck, "made:bell:3:plain"]:
		me().hold_item(item)
		await wait(0.3)
		check(me().hands.prompt.contains("Put it in"), me().hands.prompt)
		await tap("reel")
		await wait(0.4)
	check(ClawData.filled(p).size() == 3 and Save.count(duck) == 0, "three things in it: %s" % [said])
	me().pick(0)
	await wait(0.3)
	check(me().hands.prompt.contains("sparks"), "without sparks it says why: %s" % me().hands.prompt)
	await _deck(["claw", "jar"], 0.9, {"claw": _full()})
	p = _p("claw")
	check(await until(func() -> bool: return p.data.get("lit", false), 8.0), "with sparks it lights up")
	await _stand(p, 1.0, 1.35)
	check(me().hands.keys.begins_with("Hold LMB"), "%s | %s" % [me().hands.prompt, me().hands.keys])
	var money := Save.money
	# Only a tap: nothing happens.
	await tap("reel")
	await wait(0.5)
	check(ClawData.play(p).is_empty() and ClawData.filled(p).size() == 14, "only a tap is nothing: %s" % [ClawData.play(p)])
	# Until something comes out. It gets kinder, so that never takes long.
	var goes := 0
	var got := ""
	while got.is_empty() and goes < 7:
		goes += 1
		var all := ClawData.filled(p)
		await _steer_to(ClawData.spot(all[all.size() / 2]))
		press("reel", false)
		await wait(0.2)
		check(ClawData.play(p).get("phase", "") == "drop", "let go and it comes down (%s)" % ClawData.play(p).get("out", ""))
		await until(func() -> bool: return ClawData.play(p).is_empty(), 12.0)
		await wait(0.3)
		for item: String in Save.pack:
			if PrintData.is_one(item):
				got = item
		await _stand(p, 1.0, 1.35)
	check(not got.is_empty() and goes <= 5 and ClawData.filled(p).size() == 13, "after %d goes: %s" % [goes, got])
	check(Save.money == money, "and it cost nothing")
	check(p.data.misses.is_empty(), "the next one isn't any kinder")
	# It swings: let go at full speed and it lands beside.
	press("reel")
	await until(func() -> bool: return ClawData.play(p).get("phase", "") == "move", 2.0)
	var h := world.claw.hands
	for i in 40:
		_mouse(Vector2(60.0, 0))
		await get_tree().physics_frame
	var swing := h.sway.length()
	var where := h.at
	press("reel", false)
	await wait(0.2)
	var lands := Vector2(ClawData.play(p).get("x", 9.0), ClawData.play(p).get("z", 9.0))
	check(swing > 0.01 and lands.distance_to(where) > 0.008 and lands.distance_to(where) < 0.16, "on the move it swings %.3f m and lands %.3f m beside" % [swing, lands.distance_to(where)])
	await until(func() -> bool: return ClawData.play(p).is_empty(), 12.0)
	# Away in the middle of it: it comes down by itself.
	await _stand(p, 1.0, 1.35)
	await _steer_to(ClawData.spot(4), 1.0)
	world.claw.hands._on = 0
	press("reel", false)
	await wait(0.1)
	if ClawData.play(p).get("phase", "") == "move":
		check(await until(func() -> bool: return ClawData.play(p).get("phase", "") == "drop", 9.0), "who walks off lets it come down")
	await until(func() -> bool: return ClawData.play(p).is_empty(), 12.0)
	# Out again by paw.
	var n := ClawData.filled(p).size()
	Save.pack = {}
	await _stand(p, 1.0, 1.35)
	await tap("pick_piece")
	check(await until(func() -> bool: return ClawData.filled(p).size() == n - 1, 3.0) and Save.pack.size() == 1, "one can also just take something out")


# ------------------------------------------------------------------ visitors

func _claw_people() -> void:
	await _deck(["counter", "claw", "jar"], 1.06, {"claw": _full()})
	var p := _p("claw")
	check(await until(func() -> bool: return s.visits.values().any(func(v: Dictionary) -> bool: return v.kind == "claw"), 40.0), "somebody sets out for it")
	var v: Dictionary = s.visits.values().filter(func(o: Dictionary) -> bool: return o.kind == "claw")[0]
	var had := Save.money
	check(await until(func() -> bool: return ClawData.play(p).get("visit", 0) == v.id, 90.0), "they get there and try")
	check(s.at_of(v).distance_to(p.node.to_global(Vector3(0.3, 0, 0.9))) < 0.7, "in front of it: %s" % p.node.to_local(s.at_of(v)))
	check(Save.money - had == ClawData.price(p) and ClawData.price(p) <= 6, "for $%d" % (Save.money - had))
	await wait(1.6)
	var c: Critter = s.view.actors[v.id].critter
	check(c.rotation.x < -0.05, "they lean in")
	_p("claw").data.misses = {}
	v["missed"] = 9
	v["goes"] = 8
	check(await until(func() -> bool: return not String(v.got).is_empty() or v.phase in ["going", "out"], 90.0), "in the end: %s, %s" % [v.got, v.phase])
	check(not String(v.got).is_empty() and ClawData.filled(p).size() == 13, "they carry off %s" % v.got)
	await wait(0.6)
	check(s.view._held.has(v.id), "in their paws")
	check(await until(func() -> bool: return not s.visits.has(v.id) or v.phase in ["going", "out"], 20.0), "and go home")
	await wait(0.3)
	check(c == null or not is_instance_valid(c) or absf(c.rotation.x) < 0.02, "standing up straight")
	# The counter's customers aren't fewer for it.
	check(s._here_for(_p("counter")) <= s.visits.size(), "who plays isn't in the shop's way")
	# No sparks: who comes finds it asleep.
	_p("jar").data.sparks = 0.0
	check(await until(func() -> bool: return not p.data.get("lit", true), 12.0), "without sparks it goes dark")
	check(await until(func() -> bool: return ClawData.play(p).is_empty(), 15.0), "a go that had begun is finished")
	var n := ClawData.filled(p).size()
	await wait(8.0)
	check(ClawData.play(p).is_empty() and ClawData.filled(p).size() == n, "nobody tries, nothing is lost: %s" % world.claw.quiet(p))
	# In the evening nobody new comes.
	_p("jar").data.sparks = 3000.0
	Clock.now = Clock.DAY * 1.7
	await wait(6.0)
	check(s.visits.values().all(func(o: Dictionary) -> bool: return o.kind != "claw" or o.phase in ["going", "out", "playing", "holding"]), "and nobody at night")


## Guests of a restaurant have a go on the way out.
func _beside(items := GOOD) -> Dictionary:
	s.reset()
	world.claw.reset()
	var g := preload("res://tests/cafe_fixture.gd").new()
	var hut := g.hut(false)
	for x in [-1, -2, -3]:
		for z in [-13, -12, -11]:
			g.put("floor", Vector3i(x, 0, z))
	ids = {"claw": g.prop(ClawData.KIND, Vector3(-5.0, 1.3, -35.0), 0.0, _full(14, items)), "jar": g.prop("granny_jar", Vector3(-8.4, 1.3, -33.0), 0.0, {"sparks": 3000.0})}
	Clock.now = Clock.DAY * 1.1
	base.load_state(g.rows)
	world.neighbours.rooms.index()
	world.neighbours.layout_changed()
	me().teleport(Vector3(2.4, 1.5, -39.6))
	await wait(1.6)
	var rec: Dictionary = world.cafe.places[hut.sign]
	rec.menu = [{"dish": "salt_sprat", "name": "", "price": 1}]
	rec.hearts = 400.0
	rec.served = 30
	rec.open = true
	rec.wait = 1.0
	return rec


func _claw_guests() -> void:
	var rec := await _beside()
	world.claw._next[ids.claw] = Clock.now + 250.0           # only guests for now
	var came := {}
	var end := Clock.now + 240.0
	var ate := 0
	while Clock.now < end and came.is_empty():
		for v: Dictionary in world.cafe.visits.values():
			if v.phase == "waiting" and v.t > 2.0:
				world.cafe.guests.serve(v, Cookbook.meal(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
				ate += 1
		for id: int in world.cafe.left.keys():
			world.cafe.settle(id)
		for v: Dictionary in s.visits.values():
			if v.kind == "claw":
				came[v.id] = v
		await wait(0.1)
	check(not came.is_empty(), "%d of %d guests have a go on the way out" % [came.size(), ate])
	if came.is_empty():
		return
	var v: Dictionary = came.values()[0]
	check(not world.cafe.visits.values().any(func(o: Dictionary) -> bool: return o.who == v.who), "nobody is in two places")
	check(await until(func() -> bool: return ClawData.play(_p("claw")).get("visit", 0) == v.id, 60.0), "they try")
	check(await until(func() -> bool: return not s.visits.has(v.id), 150.0), "and get home from there")
	rec.open = false


func _claw_kept() -> void:
	await _deck(["counter", "claw", "jar"], 1.06, {"claw": _full(5)})
	var p := _p("claw")
	p.data["play"] = {"who": 1, "visit": 0, "phase": "drop", "at": Clock.now, "x": 0.0, "z": 0.0, "hit": 1, "out": "win", "slip": 1.0, "to": 1, "go": 0.0}
	p.data["misses"] = {"me": 2}
	var rows: Array = bytes_to_var(var_to_bytes(base.save_state()))
	base.load_state(rows)
	await wait(0.6)
	p = _p("claw")
	check(ClawData.filled(p).size() == 5 and ClawData.play(p).is_empty() and p.data.misses == {"me": 2}, "what lies in it is kept, a go in the middle isn't")
	var bad := {"slots": [{"item": "wood"}, 5, {"item": GOOD[0], "by": 3, "r": "x"}], "play": 7, "misses": [1], "today": "x", "lit": "yes"}
	ClawData.tidy(bad)
	check(bad.slots.size() == 14 and bad.slots[0].is_empty() and bad.slots[2].item == GOOD[0] and bad.misses.is_empty() and bad.today.sum == 0 and not bad.has("play"), "a strange save is made plain")
	Save.pack = {}
	base._request_remove(ids.claw)
	await wait(0.4)
	var got := 0
	for thing: String in Save.pack:
		got += int(Save.pack[thing]) if PrintData.is_one(thing) else 0
	check(_p("claw") == null and got == 5, "taken down it gives back all %d" % got)
	# Strange requests.
	await _deck(["claw", "jar"], 1.06, {"claw": _full()})
	p = _p("claw")
	await until(func() -> bool: return p.data.get("lit", false), 8.0)
	check(world.claw.put(1, p, "take", GOOD[0], {}).length() > 0 and world.claw.put(1, p, "serve", GOOD[0], {}) == "It's full", "nobody takes through the glass, and full is full")
	world.claw._do(1, p, "drop", Vector2(0.2, 0.2))
	check(ClawData.play(p).is_empty(), "no claw comes down for who didn't begin")
	world.claw._do(1, p, "start", Vector2.ZERO)
	world.claw._do(1, p, "drop", Vector2(5.0, -9.0))
	check(ClawData.play(p).get("phase", "") in ["", "drop"] and Vector2(float(ClawData.play(p).get("x", -0.4)), float(ClawData.play(p).get("z", 0.22))).distance_to(ClawData.HOME) < 0.3, "and nobody's claw is faster than it is: %s" % [ClawData.play(p)])
	check(world.claw.why_not(ClawData.KIND).begins_with("You have one"), "one is enough")


func _ideas() -> void:
	Net.set_rule("free_building", false)
	Net.set_rule("free_ideas", false)
	Ideas.bought = {"print_shop": true, "first_sparks": true}
	check(Ideas.LIST.wood_and_brass.needs == "print_shop" and Ideas.LIST.claw_machine.needs == "print_shop" and Ideas.LIST.wood_and_brass.price == 2000 and Ideas.LIST.claw_machine.price == 1500, "both after the print shop")
	check(not Ideas.has(Ideas.for_piece("lathe")) and not Ideas.has(Ideas.for_piece("cnc")), "no lathe yet")
	Ideas.bought["wood_and_brass"] = true
	check(Ideas.has(Ideas.for_piece("lathe")) and Ideas.has(Ideas.for_piece("cnc")), "Wood and brass orders brings the lathe and the router")
	check(Ideas.comes_along("wood_and_brass").size() > 0 and Ideas.comes_along("claw_machine").size() > 0 and Topics.IDEAS.has("wood_and_brass") and Topics.IDEAS.has("claw_machine"), "and something comes along")
	check(Power.KINDS.has(ClawData.KIND) and Pieces.LIST.has(ClawData.KIND), "the claw machine is a piece that takes sparks")
	var tris: int = Pieces.sample(ClawData.KIND).surface_get_array_len(0) / 3
	check(tris < 32000, "%d triangles" % tris)
	Ideas.bought.clear()
	Net.set_rule("free_building", true)
	Net.set_rule("free_ideas", true)


# ------------------------------------------------------------------ what it brings in

var _beats := 0

func _beat() -> void:
	Clock.now += 0.25
	s.tick(0.25)
	_beats += 1
	if _beats % 2 == 0 and _p("claw") != null:
		_p("claw").data["lit"] = not ClawData.filled(_p("claw")).is_empty()
	if _p("claw") != null:
		world.claw.tick()
	if _beats % 60 == 0:
		await get_tree().process_frame


## Ten days of 14 minutes with one pair of paws, like the print shop's own measure: a printer at its pace, and the
## lathe or router when somebody asks for something of theirs. HOW="2 both" SEED=7
func _money() -> void:
	for how: String in (OS.get_environment("HOW").split(",") if OS.has_environment("HOW") else ["0 both", "1", "1 both", "2", "2 lathe", "2 both", "3", "3 both"]):
		seed(OS.get_environment("SEED").to_int() + 7)
		var level := how.left(1).to_int()
		var with := ["counter"] + (["printer"] if level > 0 else []) + (["lathe"] if how.contains("lathe") or how.contains("both") else []) + (["router"] if how.contains("both") else [])
		Ideas.bought = {"print_shop": true, "first_sparks": true, "wood_and_brass": true}
		await _deck(with, 1.02, {"printer": {"level": level}, "counter": {"asked": 40, "big_at": 1.9}})
		s._rng.seed = OS.get_environment("SEED").to_int() + 7
		s.set_physics_process(false)
		var c := _p("counter")
		var free := {"printer": 0.0, "lathe": 0.0, "router": 0.0}
		var making := {}
		var paws := 0.0
		var had := Save.money
		var end := Clock.now + Clock.DAY * 10
		while Clock.now < end:
			await _beat()
			paws -= 0.25
			for m: String in making.keys():
				if Clock.now < float(making[m].until) or paws > 0.0:
					continue
				var item: String = making[m].item
				var who: Array = s.visits.values().filter(func(v: Dictionary) -> bool: return v.phase == "waiting" and PrintShopData.fits(item, s.slip_of(v)))
				if not who.is_empty():
					s._give(c, Cafe.my_key(), item, who[0], {})
				elif not s.into_box(c, item, Cafe.my_key()).is_empty() and not s.put(c, item, Cafe.my_key()).is_empty():
					continue
				making.erase(m)
			if paws > 0.0:
				continue
			for m: String in with.slice(1):
				if making.has(m) or paws > 0.0:
					continue
				var next := _next_for(c, m, level, making)
				if next.is_empty():
					continue
				var secs := 14.0                     # the lathe: pick it, turn it, take it off
				var alone := 0.0
				if m == "printer":
					secs = 12.0
					alone = PrintWork.seconds(next.model, level)
				elif m == "router":
					secs = 16.0
					alone = BrassWork.seconds(next.model) / 2.0
				paws = secs
				making[m] = {"item": _item(next.model, next.colors, [1, 2, 2, 3, 3][randi() % 5]), "until": Clock.now + secs + alone}
		var day := (Save.money - had) / 10.0
		print("NOTE  money %-8s $%d a day, $%.0f a minute, %.1f sold a day" % [how, day, day / (Clock.DAY / 60.0), int(c.data.sold) / 10.0])
		s.set_physics_process(true)
	Ideas.bought.clear()
	check(true, "measured")


func _next_for(c: Base.Piece, m: String, level: int, making: Dictionary) -> Dictionary:
	var doing: Array = making.values().map(func(b: Dictionary) -> String: return b.item)
	var can := func(model: String) -> bool:
		if m == "printer":
			return PrintData.MODELS.has(model) and int(PrintData.MODELS[model].big) <= int(PrintData.LEVELS[level].most)
		return BrassData.THINGS.get(model, {}).get("at", "") == ("lathe" if m == "lathe" else "cnc")
	for slip: Dictionary in PrintShopData.slips(c):
		if can.call(slip.model) and PrintShopData.find(c, slip) < 0 and not doing.any(func(it: String) -> bool: return PrintShopData.fits(it, slip)):
			return slip
	var b := PrintShopData.big(c)
	if not b.is_empty() and can.call(b.model) and b.got.size() + doing.filter(func(it: String) -> bool: return PrintShopData.fits(it, b)).size() < int(b.n):
		return {"model": b.model, "colors": b.colors if not b.colors.is_empty() else ["poppy"]}
	if PrintShopData.filled(c) + doing.size() >= 6:
		return {}
	var able: Array = (PrintData.MODELS.keys() + BrassData.THINGS.keys()).filter(can)
	if m == "printer" and level < 3:
		able = able.filter(func(x: String) -> bool: return int(PrintData.MODELS[x].big) == level)
	var model: String = able[randi() % able.size()]
	return {"model": model, "colors": ["plain"] if BrassData.metal(model) else [(["plain"] + PrintShopData.WILD)[randi() % 7]]}


## The same beside a busy restaurant, for three days: guests have a go on the way out.
func _claw_cafe_money() -> void:
	var rec := await _beside()
	var p := _p("claw")
	seed(11)
	s._rng.seed = 11
	world.claw._rng.seed = 11
	world.cafe.guests._rng.seed = 11
	s.set_physics_process(false)
	world.claw.set_physics_process(false)
	world.cafe.set_physics_process(false)
	var goes := 0
	var sum := 0
	var won := 0
	var people := {}
	for day in 3:
		Clock.now = Clock.DAY * (3 + day + 0.04)
		p.data["today"] = {}
		rec.open = true
		while Clock.part() < 0.9:
			await _beat()
			world.cafe._physics_process(0.25)
			for v: Dictionary in world.cafe.visits.values():
				if v.phase == "waiting" and v.t > 6.0:
					world.cafe.guests.serve(v, Cookbook.meal(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
			for id: int in world.cafe.left.keys():
				world.cafe.settle(id)
			for v: Dictionary in s.visits.values():
				people[v.id] = true
			for i in ClawData.MOST:
				if p.data.slots[i].is_empty() and ClawData.play(p).is_empty():
					p.data.slots[i] = {"item": GOOD[randi() % GOOD.size()], "by": Cafe.my_key(), "r": 0.0}
					won += 1
		goes += int(p.data.today.get("tries", 0))
		sum += int(p.data.today.get("sum", 0))
	print("NOTE  claw beside a restaurant: $%d a day, %.1f people, %.1f goes, %.1f won a day" % [sum / 3.0, people.size() / 3.0, goes / 3.0, won / 3.0])
	check(sum > 0, "measured")
	for n: Node in [s, world.claw, world.cafe]:
		n.set_physics_process(true)
	rec.open = false


## The claw machine for ten days, filled up again with the same kind of things. What the things in it would have
## brought at the counter is counted too.
func _claw_money() -> void:
	for how: String in (OS.get_environment("HOW").split(",") if OS.has_environment("HOW") else ["small", "mix", "dear"]):
		seed(OS.get_environment("SEED").to_int() + 5)
		var items: Array = {"small": ["print:duck:2:poppy", "print:star:2:plain", "print:tugboat:1:plain", "print:cup:2:bluebell"], "mix": GOOD, "dear": ["print:dragon:3:poppy+daisy", "print:castle:3:tulip+daisy", "print:whale:3:bluebell+daisy"]}[how]
		for i: String in items:
			PrintLooks.learn(i)
		await _deck(["counter", "claw"], 1.02, {"claw": _full(14, items)})
		var p := _p("claw")
		s._rng.seed = OS.get_environment("SEED").to_int() + 5
		world.claw._rng.seed = OS.get_environment("SEED").to_int() + 5
		s.set_physics_process(false)
		world.claw.set_physics_process(false)
		var had := Save.money
		var won := 0
		var worth := 0
		var tries := 0
		var people := {}
		var last := 0
		var end := Clock.now + Clock.DAY * 10
		while Clock.now < end:
			await _beat()
			for v: Dictionary in s.visits.values():
				people[v.id] = true
			var day: Dictionary = p.data.today
			if int(day.tries) != last:
				tries += 1 if int(day.tries) > last or int(day.tries) == 1 else 0
				last = int(day.tries)
			for i in ClawData.MOST:
				if p.data.slots[i].is_empty() and ClawData.play(p).is_empty():
					var item: String = items[randi() % items.size()]
					p.data.slots[i] = {"item": item, "by": Cafe.my_key(), "r": 0.0}
					won += 1
					worth += PrintShopData.price(item)
		var day := (Save.money - had) / 10.0
		print("NOTE  claw %-5s $%d a go, $%d a day, %.1f people, %.1f goes, %.1f won a day, worth $%d at the counter, $%d to passers-by" % [how, ClawData.price(p), day, people.size() / 10.0, tries / 10.0, won / 10.0, worth / 10.0, worth * 0.08])
		check(day < worth / 10.0 * 1.15, "it doesn't beat the counter by far")
		s.set_physics_process(true)
		world.claw.set_physics_process(true)


# ------------------------------------------------------------------ two of us

func _host() -> void:
	Net.profile_folder = _sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(18611)
	check(Net.host({"port": port, "keep_packs": "server"}).is_empty(), "host opened")
	await _deck(["counter", "lathe", "router", "claw", "jar"], 1.06, {"claw": _full(13)})
	_write("home", var_to_str(ids))
	_write("port", str(port))
	check(await until(func() -> bool: return world.players.size() == 2, 90.0), "a guest is here")
	show_home()
	world.claw._next[ids.claw] = Clock.now + 290.0
	await _read("turning", 60.0)
	await wait(1.0)
	check(BrassWork.holds(_p("lathe")) > 1 and BrassWork.step(_p("lathe")) == "turn", "the guest has the chisel")
	await _stand(_p("lathe"))
	check(me().hands.prompt.contains("is working on it"), "and the host sees who: %s" % me().hands.prompt)
	await _read("turned", 60.0)
	check(_p("lathe").data.get("made", {}).is_empty(), "the guest took it off")
	# The claw: the guest plays, the host watches.
	await _stand(_p("claw"), 1.0, 1.5, 0.6)
	_write("watch")
	check(await until(func() -> bool: return ClawData.play(_p("claw")).get("phase", "") == "move", 120.0), "the guest has a go")
	await wait(1.2)
	check(me().hands.prompt.ends_with("is trying"), me().hands.prompt)
	check(world.claw.view._rows[ids.claw].at.distance_to(ClawData.HOME) > 0.1, "the host sees the claw move")
	check(world.claw._do(1, _p("claw"), "start", Vector2.ZERO) == "Somebody is trying right now", "one at a time")
	_write("seen")
	await _read("done", 120.0)
	check(ClawData.filled(_p("claw")).size() == 13, "one thing in, one thing out")


func _guest() -> void:
	var port := await _read("port", 90.0)
	ids = str_to_var(await _read("home"))
	Net.join("127.0.0.1:%s" % port)
	await until(func() -> bool: return Net.active and world.me != null, 40.0)
	check(await until(func() -> bool: return _p("claw") != null and _p("lathe") != null, 30.0), "all of it is here")
	await wait(1.5)
	Controls.set_menu_open(false)
	Save.pack = {"plank": 2, "bluebell": 1}
	var p := _p("lathe")
	await _stand(p)
	check(world.benches.start(p, "eggcup", ["bluebell"]).is_empty(), "a plank and a bluebell")
	check(await until(func() -> bool: return BrassWork.step(p) == "turn", 8.0) and Save.count("plank") == 1, "the host says yes")
	_write("turning")
	await _turned(p, func(_i: int) -> float: return 0.0)
	await until(func() -> bool: return BrassWork.step(p) == "done", 4.0)
	check(int(p.data.get("made", {}).get("stars", 0)) >= 2, "turned by a guest: %s" % [p.data.get("made", {})])
	await _stand(p)
	await tap("interact")
	check(await until(func() -> bool: return Save.pack.keys().any(func(i: String) -> bool: return i.begins_with("made:eggcup")), 8.0), "in the guest's pack")
	await wait(0.4)
	_write("turned")
	# The router, by a guest.
	p = _p("router")
	Save.give({"copper": 2})
	await _stand(p, 0.9, 1.35)
	check(world.benches.start(p, "number", ["plain"]).is_empty(), "two copper for a door number")
	await until(func() -> bool: return BrassWork.step(p) == "clamp", 8.0)
	await wait(0.5)
	for i in 2:
		await _clamped()
		await wait(0.8)
	check(await until(func() -> bool: return BrassWork.step(p) in ["carve", "dust"], 8.0), "clamped by a guest: %s" % [p.data.get("made", {}).get("grips", [])])
	check(await until(func() -> bool: return BrassWork.step(p) == "dust", 40.0), "carved")
	await wait(0.5)
	await _brushed(p)
	check(await until(func() -> bool: return BrassWork.step(p) == "done", 6.0), "brushed clean by a guest")
	await _stand(p, 0.9, 1.35)
	await tap("interact")
	check(await until(func() -> bool: return Save.pack.keys().any(func(i: String) -> bool: return i.begins_with("made:number")), 8.0), "and taken off")
	var cup: String = Save.pack.keys().filter(func(i: String) -> bool: return i.begins_with("made:eggcup"))[0]
	p = _p("claw")
	await _read("watch", 60.0)
	await _stand(p, 1.0, 1.35)
	me().hold_item(cup)
	await wait(0.8)
	await tap("reel")
	check(await until(func() -> bool: return ClawData.filled(p).size() == 14, 8.0) and Save.count(cup) == 0, "the egg cup goes into the claw machine %s" % [said])
	me().pick(0)
	await wait(0.5)
	var goes := 0
	while ClawData.filled(p).size() == 14 and goes < 7:
		goes += 1
		await _stand(p, 1.0, 1.35)
		await _steer_to(ClawData.spot(7), 4.0)
		if goes == 1:
			await _read("seen", 30.0)
		press("reel", false)
		await until(func() -> bool: return ClawData.play(p).get("phase", "") == "drop", 4.0)
		await until(func() -> bool: return ClawData.play(p).is_empty(), 15.0)
		await wait(0.5)
	check(ClawData.filled(p).size() == 13 and Save.pack.keys().any(func(i: String) -> bool: return PrintData.is_one(i)), "after %d goes the guest has %s" % [goes, Save.pack])
	_write("done")
	await wait(1.0)
