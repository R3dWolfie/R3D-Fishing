extends Bot
## The shop's printer: sparks, the first layer turned by paw, spaghetti, the bucket, a better one, and what comes
## off it. Alone with real keys, part by part, then a host and a guest: tools/test.sh printing [--solo|--coop]

const Fixture := preload("res://tests/neighbour_fixture.gd")
const PARTS := ["rules", "sparks", "print", "stars", "loose", "bucket", "better", "kept", "bad"]
const AT := Vector3(6.0, 1.3, -36.0)

var base: Base
var pr: Printers
var said: Array[String] = []
var _role := "solo"
var _sync := ""
var _part := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
		if arg.begins_with("--part="):
			_part = arg.trim_prefix("--part=")
	Engine.max_fps = 0 if _role == "solo" else 90
	await start()
	base = world.base
	pr = world.printers
	base.said.connect(func(words: String) -> void: said.append(words))
	Settings.now.pause = 0
	world.lurker.set_physics_process(false)
	Save.world_rules[0] = {"rain": 0, "free_building": true, "free_ideas": true, "hunger": 0.0, "thirst": 0.0}
	match _role:
		"guest":
			await _guest()
		"host":
			await _host()
		_:
			Net.play_solo()
			for part: String in PARTS:
				if _part in ["", part]:
					print("-- ", part)
					await call("_" + part)
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


# ------------------------------------------------------------------ helpers

func _write(what: String, words: String) -> void:
	var f := FileAccess.open(_sync.path_join(what), FileAccess.WRITE)
	f.store_string(words)


func _read(what: String, seconds := 60.0) -> String:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)
	await wait(0.1)
	return FileAccess.get_file_as_string(_sync.path_join(what))


## A deck with the printer and a jar of sparks on it. Gives the printer.
func _deck(data := {}, sparks := 180.0) -> Base.Piece:
	var f := Fixture.new()
	for z in range(-14, -10):
		for x in [1, 2, 3]:
			f.put("floor", Vector3i(x, 0, z))
	f.prop("spark_jar", AT + Vector3(-2.2, 0, 0), 0.0, {"sparks": sparks})
	var id := f.prop(PrintData.PRINTER, AT, 0.0, data)
	Clock.now = Clock.DAY * 3.2
	base.load_state(f.rows)
	said.clear()
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	me().pick(0)
	await _stand()
	await wait(1.6)                      # the grid has told everybody how it does
	return base.pieces[id]


func _stand(side := -0.1) -> void:
	me().teleport(AT + Vector3(side, 0.05, 1.25))
	face(AT + Vector3(-0.1, 0.62, 0.1))
	await wait(0.2)


func _jar() -> Base.Piece:
	return base.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "spark_jar")[0]


func _line() -> String:
	var h := me().hands
	check(not h.prompt.contains("\n"), "one line: %s" % h.prompt.replace("\n", " / ")) if h.prompt.contains("\n") else null
	return "%s | %s" % [h.prompt, h.keys]


## Turns the knob with the mouse until the first layer is done. `off` says how far from just right to stay, by bit.
func _layer(p: Base.Piece, off: Callable, limit := 20.0) -> float:
	var since := Clock.now
	press("reel")
	await wait(0.1)
	while PrintWork.step(p) == "first" and Clock.now - since < limit:
		var j := PrintWork.job(p)
		var want := clampf(PrintWork.want(j, minf(float(j.t) + 0.08, PrintWork.FIRST), PrintWork.level(p)) + float(off.call((j.line as Array).size())), -1.0, 1.0)
		var e := InputEventMouseMotion.new()
		e.relative = Vector2(0, (pr.hands.value - want) / ((0.0006 + 0.0038 * float(Settings.now.sensitivity)) * PrintHands.PER_PIXEL))
		me()._unhandled_input(e)
		await get_tree().physics_frame
	press("reel", false)
	await wait(0.1)
	return Clock.now - since


## From an empty bed to a print that grows by itself.
func _begin(p: Base.Piece, model := "star", colors := [PrintData.PLAIN], off := func(_i: int) -> float: return 0.0) -> void:
	_jar().data.sparks = 180.0
	await wait(1.2)
	Save.give({"filament": PrintWork.takes(model)})
	for c: String in colors:
		if c != PrintData.PLAIN:
			Save.give({c: 1})
	var why := pr.start(p, model, colors)
	check(why.is_empty(), "it starts a %s %s" % [model, why])
	await until(func() -> bool: return PrintWork.step(p) == "first", 6.0)
	await _layer(p, off)


# ------------------------------------------------------------------ the rules

func _rules() -> void:
	for model: String in PrintData.MODELS:
		var item := PrintData.id(model, 2, ["poppy", "daisy"])
		check(PrintLooks.learn(item) and Items.name_of(item) == "Red and white " + String(PrintData.MODELS[model].name).to_lower(), Items.name_of(item))
		var box := Items.mesh_of(item).get_aabb()
		var long := box.get_longest_axis_size()
		var big := int(PrintData.MODELS[model].big)
		check(absf(box.position.y) < 0.004 and Vector2(box.get_center().x, box.get_center().z).length() < 0.05 and long > [0, 0.24, 0.33, 0.5][big] and long < [0, 0.34, 0.45, 0.62][big], "%s stands on its foot, %.2f m" % [model, long])
		var g := PrintView.ground(model)
		check(box.size.x * 0.5 < float(PrinterLooks.HALF[big]) + 0.03 and g.x < float(PrinterLooks.HALF[big]), "and fits on the bed of printer %d" % big)
		check(Items.LIST[item].worth == PrintData.price(model, 2, ["poppy", "daisy"]) and Items.LIST[item].about.begins_with("★★ "), "it knows its price and stars")
	check(not PrintLooks.learn("print:boat:1:plain") and not PrintLooks.learn("print:duck:4:plain") and not PrintLooks.learn("noodles:9:poppy") and not PrintLooks.learn("noodles:1:mud") and not PrintLooks.learn(7), "nothing strange is learned")
	check(PrintWork.cost(1, "duck", ["poppy"]) == {"filament": 1, "poppy": 1}, "a red duck is a filament and a poppy")
	check(PrintWork.cost(3, "whale", ["poppy", "poppy"]) == {"filament": 4, "poppy": 2}, "twice the same is two flowers")
	check(PrintWork.cost(1, "whale", ["plain"]).is_empty() and PrintWork.cost(1, "duck", ["plain", "poppy"]).is_empty() and PrintWork.cost(3, "duck", []).is_empty() and PrintWork.cost(3, "duck", ["mud"]).is_empty() and PrintWork.cost(3, 4, "x").is_empty(), "a small printer has small beds and one colour")
	for lvl in 3:
		var still := 0.0
		for s in 40:
			var line: Array = []
			for i in PrintWork.BITS:
				line.append(PrintWork.lies(-PrintWork.want({"seed": s * 97}, (i + 1.0) / PrintWork.BITS * PrintWork.FIRST, lvl + 1)))
			still += PrintWork.stars(line) / 40.0
		print("NOTE  printer %d, knob never touched: %.2f stars" % [lvl + 1, still])
		check(still < 2.6, "holding still isn't enough for three stars on printer %d" % (lvl + 1))
	for model: String in PrintData.MODELS:
		print("NOTE  %-9s %s s" % [model, [1, 2, 3].filter(func(l: int) -> bool: return int(PrintData.LEVELS[l].most) >= int(PrintData.MODELS[model].big)).map(func(l: int) -> int: return roundi(PrintWork.seconds(model, l)))])
	await wait(0.1)


# ------------------------------------------------------------------ no sparks, no print

func _sparks() -> void:
	var p := await _deck({}, 0.0)
	check(PrintWork.level(p) == 1, "a new one is the wobbly one")
	check(me().hands.prompt == "Wobbly printer, needs sparks", "it says so: %s" % _line())
	Save.pack = {"filament": 3}
	check(pr.start(p, "duck", ["plain"]) == "It needs sparks" and Save.count("filament") == 3, "without sparks nothing starts")
	base.ask(p.id, "shop_print", {"model": "duck", "colors": ["plain"], "paid": {"filament": 1}, "from": {}})
	await wait(0.2)
	check(PrintWork.job(p).is_empty(), "nor when it's asked straight away")
	_jar().data.sparks = 180.0
	check(await until(func() -> bool: return me().hands.prompt == "E  Print something", 4.0), "with sparks: %s" % _line())
	# They run out in the middle.
	await _begin(p)
	await until(func() -> bool: return float(PrintWork.job(p).get("done", 0.0)) > 0.1, 12.0)
	_jar().data.sparks = 0.0
	await wait(2.0)
	var had := float(PrintWork.job(p).done)
	check(me().hands.prompt == "Wobbly printer, waits for sparks", "sparks gone: %s" % _line())
	await wait(4.0)
	check(is_equal_approx(float(PrintWork.job(p).done), had) and PrintWork.step(p) in ["grow", "loose"], "it waits at %.2f" % had)
	_jar().data.sparks = 180.0
	PrintWork.job(p).loose_at = -1.0
	check(await until(func() -> bool: return float(PrintWork.job(p).get("done", 0.0)) > had + 0.05, 6.0), "and goes on from there")
	# Between two turns of the knob.
	p.data.erase("job")
	base._tell(p)
	Save.pack = {"filament": 1}
	pr.start(p, "star", ["plain"])
	await until(func() -> bool: return PrintWork.step(p) == "first", 6.0)
	_jar().data.sparks = 0.0
	await wait(2.0)
	press("reel")
	await wait(1.5)
	press("reel", false)
	check(PrintWork.step(p) == "first" and (PrintWork.job(p).line as Array).is_empty(), "the knob does nothing without them")


# ------------------------------------------------------------------ one print, with the keys

func _print() -> void:
	var p := await _deck()
	Save.pack = {"filament": 2, "poppy": 1}
	await tap("interact")
	await wait(0.4)
	var panels: Panels = main.hud.panels
	check(panels.kind == PrintPage.KIND, "E opens the window")
	check(panels.find_children("Model_*", "Button", true, false).size() == 4, "with the four small ones on it")
	(panels.find_child("Model_tugboat", true, false) as Button).pressed.emit()
	await wait(0.1)
	(panels.find_child("Paint0_poppy", true, false) as Button).pressed.emit()
	await wait(0.1)
	check(not (panels.find_child("Go", true, false) as Button).disabled, "a red tugboat can be had: %s" % panels._info.text)
	(panels.find_child("Go", true, false) as Button).pressed.emit()
	await wait(0.3)
	check(panels.kind == "" and PrintWork.step(p) == "squirt" and Save.count("filament") == 1 and Save.count("poppy") == 0, "paid and begun: %s" % _line())
	await wait(0.4)
	check(pr.start(p, "duck", ["plain"]).is_empty(), "somebody asks for another")
	await wait(0.3)
	check(Save.count("filament") == 1 and PrintWork.job(p).model == "tugboat", "one at a time, and it comes back: %s" % [said])
	check(await until(func() -> bool: return PrintWork.step(p) == "first", 4.0), "a small squirt first")
	check(PrintWork.bucket(p) == ["poppy"], "and it lies in the bucket")
	await wait(0.2)
	check(_line().contains("Hold LMB") and _line().begins_with("The first layer"), _line())
	await wait(2.0)
	check((PrintWork.job(p).line as Array).is_empty(), "nothing happens until somebody turns")
	var hot := Save.hot
	var took := await _layer(p, func(_i: int) -> float: return 0.0)
	print("NOTE  the first layer took %.1f s" % took)
	check(took > 5.0 and took < 8.5 and int(PrintWork.job(p).get("stars", 0)) == 3, "%.1f s of turning, %d stars %s" % [took, PrintWork.job(p).get("stars", 0), PrintWork.job(p).line])
	check(Save.hot == hot, "the hotbar stayed where it was")
	PrintWork.job(p).loose_at = -1.0
	await wait(1.0)
	check(me().hands.prompt.begins_with("E  Red tugboat, ") and me().hands.prompt.ends_with("seconds to go"), _line())
	var row: Dictionary = pr.view._rows.get(p.id, {})
	check(not row.is_empty() and row.model.visible, "and it's there to see")
	var from := Clock.now
	check(await until(func() -> bool: return PrintWork.step(p) == "done", 60.0), "done after %.0f s" % (Clock.now - from))
	check(absf(Clock.now - from + 1.0 - PrintWork.seconds("tugboat", 1)) < 3.0, "as long as it should, %.0f" % PrintWork.seconds("tugboat", 1))
	await wait(0.2)
	check(me().hands.prompt == "E  Take the red tugboat  ★★★", _line())
	await tap("interact")
	await wait(0.3)
	var item := PrintData.id("tugboat", 3, ["poppy"])
	check(Save.count(item) == 1 and PrintWork.job(p).is_empty(), "in the pack: %s" % [Save.pack])
	# In the paw, and down as decoration.
	check(me().hold_item(item) and me().held_item == item, "it's something to hold")
	me().teleport(AT + Vector3(-1.4, 0.05, 2.6))
	face(AT + Vector3(-1.4, 0.0, 1.2))
	await wait(0.3)
	check(me().hands.builder.kind == PrintLooks.KIND and me().hands.builder.why.is_empty(), "there's room for it: %s" % me().hands.builder.why)
	await tap("reel")
	await wait(0.4)
	var stands: Array = base.pieces.values().filter(func(q: Base.Piece) -> bool: return q.kind == PrintLooks.KIND)
	check(stands.size() == 1 and stands[0].data.item == item and Save.count(item) == 0, "down it goes")
	if stands.size() == 1:
		await wait(0.3)
		face(stands[0].pos + Vector3.UP * 0.12)
		await wait(0.2)
		check(me().hands.prompt.begins_with("Red tugboat"), "it says what it is: %s" % _line())
		base.take_down(stands[0].id)
		await wait(0.3)
		check(Save.count(item) == 1, "and comes back the same")


# ------------------------------------------------------------------ how well the first layer went

func _stars() -> void:
	var p := await _deck({"level": 3})
	var ways := {3: func(_i: int) -> float: return 0.0, 2: func(i: int) -> float: return 0.0 if i % 9 < 4 else 0.62, 1: func(_i: int) -> float: return 0.7}
	for want: int in ways:
		p.data.erase("job")
		base._tell(p)
		await wait(0.2)
		await _begin(p, "star", ["plain"], ways[want])
		var line: Array = PrintWork.job(p).get("line", [])
		check(int(PrintWork.job(p).get("stars", 0)) == want and line.size() == PrintWork.BITS, "%d stars: %s" % [want, line])
		PrintWork.job(p).loose_at = -1.0
		await until(func() -> bool: return PrintWork.step(p) == "done", 20.0)
		await wait(0.2)
		await tap("interact")
		await wait(0.3)
		check(Save.count(PrintData.id("star", want, ["plain"])) == 1, "and so says the star")
	# Two colours, only on this one.
	p.data.erase("job")
	base._tell(p)
	get_window().content_scale_size = Vector2i(900, 600)
	for lvl in [1, 2, 3]:
		p.data["level"] = lvl
		base._tell(p)
		PrintPage._model = ["", "cup", "mushroom", "castle"][lvl]
		PrintPage._colors = ["lavender", "peachbloom"]
		main.hud.panels.open(PrintPage.KIND, p.id)
		await wait(0.3)
		var card: Control = main.hud.panels.get_child(0).get_child(0)
		check(card.size.x <= 901.0 and card.size.y <= 601.0, "its window fits in 900x600 on printer %d (%v)" % [lvl, card.size])
		main.hud.panels.close()
	await _begin(p, "whale", ["bluebell", "daisy"])
	check(PrintWork.job(p).get("colors", []) == ["bluebell", "daisy"], "a blue and white whale")


# ------------------------------------------------------------------ spaghetti

func _loose() -> void:
	var p := await _deck({"level": 2})
	await _begin(p, "octopus", ["tulip"])
	PrintWork.job(p).loose_at = 0.2
	check(await until(func() -> bool: return PrintWork.step(p) == "loose", 20.0), "it comes loose")
	await wait(1.0)
	var at := float(PrintWork.job(p).done)
	check(me().hands.prompt == "E  Put it back in place", _line())
	check(pr.view._rows[p.id].tilt > 0.05, "and wobbles")
	await wait(1.0)
	check(is_equal_approx(float(PrintWork.job(p).done), at), "it doesn't get on meanwhile")
	await tap("interact")
	await wait(0.2)
	check(PrintWork.step(p) == "grow", "a press and it stands")
	check(await until(func() -> bool: return float(PrintWork.job(p).get("done", 0.0)) > at + 0.08 or PrintWork.step(p) == "done", 12.0) and PrintWork.step(p) == "grow", "and grows on")
	# Nobody comes.
	PrintWork.job(p).loose_at = float(PrintWork.job(p).done) + 0.02
	await until(func() -> bool: return PrintWork.step(p) == "loose", 10.0)
	var since := Clock.now
	check(await until(func() -> bool: return PrintWork.step(p) == "noodles", 15.0) and Clock.now - since > 8.0, "after %.0f s it goes" % (Clock.now - since))
	await wait(PrintWork.PILE + 1.0)
	check(not PrintWork.busy(p) and pr.view._rows[p.id].noodles.visible, "noodles, and then it rests")
	check(me().hands.prompt == "E  Take the noodles", _line())
	await tap("interact")
	await wait(0.3)
	var blob := PrintWork.noodles(2, "tulip")
	check(Save.count(blob) == 1 and Items.name_of(blob) == "Noodle blob", "a blob in the pack")
	check(FarmStand.sellable(blob) and FarmStand.price_of(blob) == PrintWork.NOODLE_WORTH[2] and FarmStand.price_of(blob) < 10, "a farm stand sells it for $%d" % FarmStand.price_of(blob))
	check(not FarmStand.sellable(PrintData.id("duck", 3, ["plain"])), "but no prints, those go over the shop's counter")
	check(base.why_not(PrintLooks.KIND, Vector3i.ZERO, 0, AT + Vector3(-1.4, 0, 1.4)).is_empty(), "it can stand about")
	# Or it goes back into the printer.
	p.data["bucket"] = []
	me().hold_item(blob)
	await wait(0.3)
	check(_line().contains("Melt the noodles"), _line())
	await tap("reel")
	await wait(0.4)
	check(Save.count(blob) == 0 and Save.count("filament") == 1 and PrintWork.bucket(p).is_empty(), "two filaments of noodles make one: %s" % [Save.pack])
	PrintLooks.learn(PrintWork.noodles(1, "poppy"))
	Save.pack = {PrintWork.noodles(1, "poppy"): 1}
	me().hold_item(PrintWork.noodles(1, "poppy"))
	await wait(0.3)
	await tap("reel")
	await wait(0.4)
	check(Save.count("filament") == 0 and PrintWork.bucket(p).size() == 5, "a small one fills half the bucket")


# ------------------------------------------------------------------ the bucket

func _bucket() -> void:
	var p := await _deck({"bucket": ["poppy", "poppy", "daisy", "tulip", "plain", "plain", "plain", "poppy", "daisy"]})
	base.ask(p.id, "shop_print_bucket")
	await wait(0.2)
	check(PrintWork.bucket(p).size() == 9 and Save.count("filament") == 0, "nine aren't enough: %s" % [said])
	await _begin(p)
	check(PrintWork.bucket(p).size() == 10, "the tenth squirt fills it")
	p.data.erase("job")
	base._tell(p)
	await wait(0.3)
	check(_line().contains("RMB  Melt the full bucket"), _line())
	await tap("pick_piece")
	await wait(0.4)
	check(PrintWork.bucket(p).is_empty() and Save.count("filament") == 1, "and it's a filament again")


# ------------------------------------------------------------------ a better one

func _better() -> void:
	var p := await _deck({}, 180.0)
	await _begin(p, "star", ["plain"])
	PrintWork.job(p).loose_at = -1.0
	await wait(2.0)
	var done := float(PrintWork.job(p).done)
	Save.money = 1000
	check(pr.upgrade(p) == "Not enough money" and Save.money == 1000, "it has its price")
	Save.money = 1500
	await tap("interact")
	await wait(0.4)
	(main.hud.panels.find_child("Better", true, false) as Button).pressed.emit()
	await wait(0.5)
	check(PrintWork.level(p) == 2 and Save.money == 300, "a good printer for $1200")
	check(int(p.parts.level) == 2 and PrintWork.step(p) == "grow" and float(PrintWork.job(p).done) >= done, "and the star on it goes on")
	Save.money = 9000
	pr.rpc_id(1, &"_upgrade", p.id, 3, 1200, 77)
	pr.rpc_id(1, &"_upgrade", p.id, 2, 1200, 78)
	await wait(0.3)
	check(PrintWork.level(p) == 2 and Save.money == 9000, "never for the wrong price")
	pr.upgrade(p)
	pr.upgrade(p)
	await wait(0.4)
	check(PrintWork.level(p) == 3 and Save.money == 5000, "clicked twice it's paid once: %d" % Save.money)
	check(pr.upgrade(p) == "It can't get any better", "that's the best one")
	check(is_equal_approx(PrintWork.draw(p), float(PrintData.LEVELS[3].draw)), "it draws what the big one draws")
	await until(func() -> bool: return PrintWork.step(p) == "done", 20.0)
	Save.pack = {}
	Save.room_for({"wood": 1})
	base.take_down(p.id)
	await wait(0.4)
	check(not base.pieces.has(p.id) and Save.money == 10200 and Save.count(PrintData.id("star", 3, ["plain"])) == 1, "taken down the coins and the star come along: %d %s" % [Save.money, Save.pack])


# ------------------------------------------------------------------ closing the game

func _kept() -> void:
	var p := await _deck({"level": 2, "bucket": ["poppy", "tulip"]})
	await _begin(p, "snail", ["lavender"])
	PrintWork.job(p).loose_at = -1.0
	await wait(4.0)
	var rows := base.save_state().duplicate(true)
	var bytes := var_to_bytes(rows)
	var was := PrintWork.job(p).duplicate(true)
	base.load_state(bytes_to_var(bytes))
	await wait(0.3)
	p = base.pieces[p.id]
	var j := PrintWork.job(p)
	check(PrintWork.level(p) == 2 and PrintWork.bucket(p).size() == 3 and j.model == "snail" and j.line == was.line and j.stars == was.stars and float(j.done) >= float(was.done) - 0.001, "the same print at %.2f" % float(j.done))
	check(await until(func() -> bool: return float(PrintWork.job(p).done) > float(was.done) + 0.05, 10.0), "and it goes on")
	for odd: Variant in [{"level": 99, "bucket": 7, "job": 3}, {"level": "x", "bucket": ["poppy", 3, "mud"], "job": {"step": "grow"}}, {"job": {"step": "first", "model": "duck", "colors": ["plain"], "line": ["a", 9, -9, INF], "t": NAN, "seed": "x"}}, {"job": {"step": "done", "model": "duck", "colors": ["plain"], "stars": 40}}]:
		p = await _deck(odd)
		check(base.pieces.has(p.id) and PrintWork.level(p) in [1, 2, 3], "a strange save opens: %s" % [p.data])
	check(PrintWork.item_of(p) == PrintData.id("duck", 3, ["plain"]), "with at most three stars")
	# A night goes by.
	p = await _deck({"level": 1})
	await _begin(p, "cup", ["plain"])
	PrintWork.job(p).loose_at = 0.5
	base._run(400.0, true, true)
	check(PrintWork.step(p) == "done", "slept through, and it's done: %s" % PrintWork.step(p))


# ------------------------------------------------------------------ things nobody should send

func _bad() -> void:
	var p := await _deck({"level": 1})
	for with: Dictionary in [{}, {"model": 4}, {"model": "duck"}, {"model": "duck", "colors": "plain", "paid": {}, "from": {}}, {"model": "duck", "colors": ["plain"], "paid": 7, "from": []},
			{"model": "duck", "colors": ["plain"], "paid": {}, "from": {}}, {"model": "duck", "colors": ["plain"], "paid": {"filament": -1}, "from": {"filament": 2}},
			{"model": "duck", "colors": ["plain"], "paid": {}, "from": {"filament": 1}}, {"model": "whale", "colors": ["plain"], "paid": {"filament": 4}, "from": {}},
			{"model": "duck", "colors": ["poppy"], "paid": {"filament": 1}, "from": {}}, {"model": "duck", "colors": [[]], "paid": {"filament": 1}, "from": {}}]:
		base.ask(p.id, "shop_print", with)
		await wait(0.15)
	check(PrintWork.job(p).is_empty(), "no odd order starts anything")
	for with: Dictionary in [{}, {"paid": 3}, {"paid": {"noodles:9:poppy": 1}}, {"paid": {"noodles:5:poppy": 9}}, {"paid": {"wood": 1}}, {"paid": {4: 1}}]:
		base.ask(p.id, "shop_noodles", with)
		await wait(0.15)
	check(PrintWork.bucket(p).is_empty() and Save.count("filament") == 0, "nor melts")
	for what: String in ["shop_print_take", "shop_print_settle", "shop_print_bucket"]:
		base.ask(p.id, what)
		base.ask(9999, what)
	await wait(0.3)
	check(Save.pack.is_empty(), "an empty bed gives nothing")
	Save.pack = {"filament": 1}
	pr.start(p, "duck", ["plain"])
	await until(func() -> bool: return PrintWork.step(p) == "first", 6.0)
	for value: float in [NAN, INF, -INF, 2.0, -9.0]:
		pr.turn(p, value)
		await wait(0.12)
	check(not PrintWork.job(p).has("knob") and (PrintWork.job(p).line as Array).is_empty(), "no knob turns that far")
	for i in 60:
		pr.turn(p, 0.0)
	check(float(PrintWork.job(p).t) < 0.5, "turning a hundred times a second is no faster")
	me().teleport(AT + Vector3(0, 0.05, 9.0))
	await wait(0.2)
	var t := float(PrintWork.job(p).t)
	for i in 6:
		pr.turn(p, 0.0)
		await wait(0.12)
	check(is_equal_approx(float(PrintWork.job(p).t), t), "nor from far away")
	pr.rpc_id(1, &"_set_down", "print:duck:9:plain", AT, 0.0)
	pr.rpc_id(1, &"_set_down", PrintData.id("duck", 1, ["plain"]), Vector3(NAN, 0, 0), 0.0)
	pr.rpc_id(1, &"_set_down", "wood", AT, 0.0)
	base._request_build(PrintLooks.KIND, Vector3i.ZERO, 0, AT + Vector3(-1, 0, 8), 0.0, {}, {})
	await wait(0.3)
	check(base.pieces.values().all(func(q: Base.Piece) -> bool: return q.kind != PrintLooks.KIND), "nothing odd stands about")


# ------------------------------------------------------------------ two of us

func _host() -> void:
	Net.profile_folder = _sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(18996)
	check(Net.host({"port": port, "keep_packs": "server"}).is_empty(), "host opened")
	var p := await _deck({"level": 2, "bucket": ["poppy"]})
	# Half a first layer lies there before anybody else comes.
	Save.pack = {"filament": 2}
	pr.start(p, "octopus", ["plain"])
	await until(func() -> bool: return PrintWork.step(p) == "first", 6.0)
	press("reel")
	await until(func() -> bool: return (PrintWork.job(p).line as Array).size() >= 10, 10.0)
	press("reel", false)
	await wait(0.3)
	_write("line", JSON.stringify(PrintWork.job(p).line))
	_write("printer", str(p.id))
	_write("port", str(port))
	await _read("here")
	# Our paw on the knob, and the guest wants it too.
	press("reel")
	await wait(0.3)
	_write("mine", "1")
	await _read("tried")
	check(PrintWork.holds(p) == 1, "the host's paw stays on it")
	press("reel", false)
	_write("yours", "1")
	check(await until(func() -> bool: return PrintWork.step(p) == "grow", 30.0), "the guest finishes the first layer")
	PrintWork.job(p).loose_at = float(PrintWork.job(p).done) + 0.02
	check(await until(func() -> bool: return PrintWork.step(p) == "loose", 20.0), "it comes loose")
	base._tell(p)
	check(await until(func() -> bool: return PrintWork.step(p) == "grow", 9.0), "and the guest saves it")
	check(await until(func() -> bool: return PrintWork.level(p) == 3, 20.0), "the guest buys the big one")
	check(PrintWork.step(p) in ["grow", "done"], "the print stays on it")
	PrintWork.job(p).loose_at = -1.0
	check(await until(func() -> bool:
		_jar().data.sparks = 180.0                 # the big one drinks a jar in half a minute
		return PrintWork.job(p).is_empty(), 60.0), "and takes the octopus")
	check(await until(func() -> bool: return base.pieces.values().any(func(q: Base.Piece) -> bool: return q.kind == PrintLooks.KIND), 20.0), "and sets it down")
	await _read("done", 30.0)


func _guest() -> void:
	var port := await _read("port")
	Net.join("127.0.0.1:%s" % port)
	await until(func() -> bool: return Net.active and world.me != null, 30.0)
	var id := (await _read("printer")).to_int()
	check(await until(func() -> bool: return base.pieces.has(id), 20.0), "the printer is there")
	var p: Base.Piece = base.pieces[id]
	await _stand(0.5)
	await wait(1.5)
	var j := PrintWork.job(p)
	check(PrintWork.step(p) == "first" and JSON.stringify(j.line) == await _read("line") and PrintWork.level(p) == 2 and PrintWork.bucket(p).size() == 2, "who comes late sees the same: %s" % [j.get("line")])
	check(PrintWork.sparks(base, p) > 0.0, "and that there are sparks")
	check(pr.view._rows.has(id) and pr.view._rows[id].line.mesh != null, "half a layer lies on the bed")
	_write("here", "1")
	await _read("mine")
	await wait(0.3)
	check(me().hands.prompt.ends_with("has the knob"), "one paw at a time: %s" % me().hands.prompt)
	for i in 5:
		pr.turn(p, 1.0)
		await wait(0.1)
	_write("tried", "1")
	await _read("yours")
	await until(func() -> bool: return PrintWork.holds(p) == 0, 5.0)
	await wait(0.2)
	await _layer(p, func(_i: int) -> float: return 0.0)
	check(PrintWork.step(p) == "grow", "the rest of it is ours, %d stars %s" % [PrintWork.job(p).get("stars", 0), PrintWork.job(p).line])
	check(await until(func() -> bool: return PrintWork.step(p) == "loose", 25.0), "it wobbles here too")
	await wait(1.0)
	check(me().hands.prompt == "E  Put it back in place", me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return PrintWork.step(p) == "grow", 4.0), "we save it")
	Save.money = 5000
	check(pr.upgrade(p).is_empty(), "we pay for a better one")
	check(await until(func() -> bool: return PrintWork.level(p) == 3, 5.0) and Save.money == 1000 and int(p.parts.level) == 3, "and there it stands")
	check(await until(func() -> bool: return PrintWork.step(p) == "done", 60.0), "the octopus is done")
	await wait(0.4)
	await tap("interact")
	check(await until(func() -> bool: return Save.pack.keys().any(func(item: String) -> bool: return item.begins_with("print:octopus:")), 5.0), "and it's ours")
	var item: String = str((Save.pack.keys().filter(func(one: String) -> bool: return one.begins_with("print:")) + [""])[0])
	check(Items.LIST.has(item), "a guest knows what it is")
	me().hold_item(item)
	me().teleport(AT + Vector3(-1.4, 0.05, 2.6))
	face(AT + Vector3(-1.4, 0.0, 1.2))
	await wait(0.6)
	await tap("reel")
	check(await until(func() -> bool: return base.pieces.values().any(func(q: Base.Piece) -> bool: return q.kind == PrintLooks.KIND), 5.0) and Save.count(item) == 0, "it stands on the deck")
	_write("done", "1")
	await wait(0.5)
