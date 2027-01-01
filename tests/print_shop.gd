extends Bot
## The print shop: who comes, what they ask, the shelf, prints handed over, passers-by, a big order, somebody who
## helps, closing the game, strange requests, and what a day brings.
## Alone, part by part, then a host and a guest: tools/test.sh print_shop [--solo|--coop]

const Fixture := preload("res://tests/neighbour_fixture.gd")
const AT := Vector3(6.6, 1.3, -37.2)

var _role := "solo"
var _sync := ""
var _part := ""
var _said: Array[String] = []
var s: PrintShop
var counter := 0
var printers: Array = []
var rooms: Array = []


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
	s = world.print_shop
	Settings.now.pause = 0
	world.lurker.set_physics_process(false)
	world.base.said.connect(func(words: String) -> void: _said.append(words))
	if _role == "guest":
		await _guest()
	else:
		await _host()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _write(what: String, words: String) -> void:
	var f := FileAccess.open(_sync.path_join(what), FileAccess.WRITE)
	f.store_string(words)


func _read(what: String, seconds := 60.0) -> String:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)
	await wait(0.1)
	return FileAccess.get_file_as_string(_sync.path_join(what))


func _p() -> Base.Piece:
	return world.base.pieces.get(counter)


func _printer(i := 0) -> Base.Piece:
	return world.base.pieces.get(printers[i])


## A deck beside the pier with the counter, printers behind it and two neighbours' rooms across the pier.
func _deck(levels := [1], part := 1.06, data := {}, with_rooms := false) -> void:
	s.reset()
	world.cafe.reset()
	var f := Fixture.new()
	for z in range(-16, -10):
		for x in [1, 2, 3, 4]:
			f.put("floor", Vector3i(x, 0, z))
	counter = f.prop(PrintData.COUNTER, AT, 0.0, data)
	printers = []
	for i: int in levels.size():
		printers.append(f.prop(PrintData.PRINTER, Vector3(4.0 + 1.5 * i, 1.3, -33.0), 0.0, {"level": levels[i]}))
	rooms = [f.room(Vector3i(-2, 0, -14), 0), f.room(Vector3i(-2, 0, -17), 0)] if with_rooms else []
	Clock.now = Clock.DAY * part
	world.base.load_state(f.rows)
	world.neighbours.rooms.index()
	world.neighbours.layout_changed()
	world.base.kitchen.send_to(1)
	me().teleport(Vector3(5.2, 1.5, -34.6))
	await wait(0.4)


func _host() -> void:
	Save.world_rules[0] = {"rain": 0, "free_building": true, "hunger": 0.0, "thirst": 0.0}
	if _role == "solo":
		Net.play_solo()
	else:
		Net.profile_folder = _sync.path_join("packs")
		DirAccess.make_dir_recursive_absolute(Net.profile_folder)
		var port := coop_port(18997)
		check(Net.host({"port": port, "keep_packs": "server"}).is_empty(), "host opened")
		_write("port", str(port))
		await _with_guest()
		return
	for part: Array in [["orders", _orders], ["hand", _hand], ["passer", _passer], ["big", _big], ["helper", _helper], ["kept", _kept], ["bad", _bad], ["under", _under], ["ideas", _ideas]]:
		if _part in ["", part[0]]:
			@warning_ignore("redundant_await")
			await (part[1] as Callable).call()
	if _part.begins_with("money"):
		await _money(_part.trim_prefix("money"))
	if _part.begins_with("beside"):
		await _beside(_part == "beside_shop")


var _beats := 0

## Time goes by in quarter seconds, only for the shop and the restaurant: a day in a few seconds.
func _beat(restaurant := false) -> void:
	Clock.now += 0.25
	s.tick(0.25)
	if restaurant:
		world.cafe._physics_process(0.25)
	_beats += 1
	if _beats % 60 == 0:
		await get_tree().process_frame


func _by_hand() -> void:
	s.set_physics_process(false)
	world.cafe.set_physics_process(false)


func _some(phase: String, kind := "order") -> Dictionary:
	for v: Dictionary in s.visits.values():
		if v.kind == kind and v.phase == phase:
			return v
	return {}


func _print(model: String, colors: Array, stars := 2) -> String:
	var item := PrintData.id(model, stars, colors)
	PrintLooks.learn(item)
	return item


## A finished print on this printer.
func _done(i: int, item: String) -> void:
	var it := PrintData.read(item)
	_printer(i).data["job"] = {"model": it.model, "colors": it.colors, "by": Cafe.my_key(), "step": "done", "t": 0.0, "done": 1.0, "loose_at": -1.0, "stars": it.stars, "seed": 1, "line": [], "rate": 0.0, "stamp": Clock.now}


# ------------------------------------------------------------------ asked, and filled from the shelf

func _orders() -> void:
	await _deck()
	check(s.quiet(_p()).is_empty(), "nothing stands in the way of people: %s" % s.quiet(_p()))
	check(await until(func() -> bool: return not s.visits.is_empty(), 20.0), "somebody sets out")
	check(await until(func() -> bool: return not PrintShopData.slips(_p()).is_empty(), 70.0), "and says what they'd like")
	var slip: Dictionary = PrintShopData.slips(_p())[0]
	print("NOTE  %s: %s" % [slip.who, PrintWords.ask(slip)])
	check(PrintData.MODELS[slip.model].big == 1 and slip.colors == ["plain"], "something small in cream to begin with")
	check(await until(func() -> bool: return not _some("waiting").is_empty(), 20.0), "they wait near by")
	var v := _some("waiting")
	check(s.at_of(v).distance_to(_p().pos) > 1.3 and s.at_of(v).distance_to(_p().pos) < 6.0, "not in front of the counter, %.1f m off" % s.at_of(v).distance_to(_p().pos))
	var item := _print(slip.model, slip.colors, 3)
	Save.pack = {item: 1}
	me().hold_item(item)
	await wait(0.4)
	me().teleport(AT + Vector3(-0.2, 0.2, 1.4))
	face(AT + Vector3(-0.5, 0.8, 0))
	await wait(0.4)
	check(me().hands.prompt.contains("Put it on the shelf") and me().hands.prompt.contains("asked for it"), "the counter says who it's for: %s" % me().hands.prompt.replace("\n", " / "))
	var had := Save.money
	await tap("reel")
	check(await until(func() -> bool: return PrintShopData.find(_p(), slip) >= 0, 3.0) and Save.count(item) == 0, "on the shelf %s" % [_said])
	check(await until(func() -> bool: return Save.money > had, 20.0), "they come and take it")
	check(Save.money == had + PrintShopData.price(item), "and pay $%d for three stars" % (Save.money - had))
	check(PrintShopData.slips(_p()).all(func(o: Dictionary) -> bool: return o.id != slip.id) and PrintShopData.filled(_p()) == 0, "the slip is gone, the shelf empty")
	check(v.phase == "holding" and v.got == item, "they look at it")
	check(await until(func() -> bool: return not s.visits.has(v.id), 90.0), "and go home")
	# Nobody makes it: they come by again, and nobody is cross.
	check(await until(func() -> bool: return PrintShopData.slips(_p()).any(func(o: Dictionary) -> bool: return float(o.back) > 0.0), 260.0), "who waited long comes back later")
	check(PrintShopData.slips(_p()).size() <= PrintShopData.most_slips(), "no more than %d slips" % PrintShopData.most_slips())
	var later: Dictionary = PrintShopData.slips(_p()).filter(func(o: Dictionary) -> bool: return float(o.back) > 0.0)[0]
	await until(func() -> bool: return not s._here(later.id), 60.0)
	s.put(_p(), _print(later.model, later.colors, 1), Cafe.my_key())
	had = Save.money
	check(await until(func() -> bool: return PrintShopData.slips(_p()).all(func(o: Dictionary) -> bool: return o.id != later.id), 90.0) and Save.money > had, "with their print on the shelf they come for it soon")
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 0.68)
	check(await until(func() -> bool: return s.visits.is_empty(), 100.0), "in the evening all go home")
	await wait(10.0)
	check(s.visits.is_empty() and s.quiet(_p()).contains("morning"), "and nobody comes at night: %s" % s.quiet(_p()))
	# What people ask for.
	var odd := []
	var cream := 0
	_p().data["asked"] = 0
	for i in PrintShopData.EASY:
		var w := s.wish(_p(), "pip")
		cream += int(w.colors == ["plain"])
		if PrintData.MODELS[w.model].big > 1 or w.colors.size() > 1 or not w.colors.all(func(c: String) -> bool: return c == "plain" or c in PrintShopData.WILD):
			odd.append(w)
	check(odd.is_empty() and cream * 2 >= PrintShopData.EASY, "the first dozen are small and easy, %d in cream %s" % [cream, odd])
	_printer().data["level"] = 3
	_p().data["slips"] = []
	var models := {}
	for i in 200:
		var w := s.wish(_p(), "pip")
		models[w.model] = int(models.get(w.model, 0)) + 1
		if w.colors.any(func(c: String) -> bool: return c in ["peachbloom", "plum_bell", "honey_spire"]):
			odd.append(w)
	check(models.size() == PrintData.MODELS.size() and odd.is_empty(), "with a rainbow printer they want everything, in colours one can get: %s" % [models])


# ------------------------------------------------------------------ by hand, and the wrong one

func _hand() -> void:
	await _deck()
	check(await until(func() -> bool: return not _some("waiting").is_empty(), 90.0), "somebody waits")
	var v := _some("waiting")
	var slip := s.slip_of(v)
	var wrong := _print(slip.model, ["bluebell"], 3)
	var other := _print("star" if slip.model != "star" else "duck", slip.colors, 3)
	var right := _print(slip.model, slip.colors, 3)
	Save.pack = {wrong: 1, other: 1, right: 1}
	var had := Save.money
	for item: String in [wrong, other]:
		me().hold_item(item)
		me().teleport(s.at_of(v) + (AT - s.at_of(v)).slide(Vector3.UP).normalized() * 1.5 + Vector3.UP * 0.2)
		await wait(0.3)
		face(s.head_of(v) - Vector3.UP * 0.2)
		await wait(0.3)
		check(me().hands.prompt.begins_with("LMB  Hand it to") and me().hands.prompt.contains("asked for"), "it says what they asked for: %s" % me().hands.prompt.replace("\n", " / "))
		await tap("reel")
		await wait(0.4)
	check(Save.count(wrong) == 1 and Save.count(other) == 1 and Save.money == had and String(v.got).is_empty(), "the wrong colour and the wrong thing come back")
	me().hold_item(right)
	await wait(0.3)
	face(s.head_of(v) - Vector3.UP * 0.2)
	await wait(0.2)
	check(not me().hands.prompt.contains("\n"), "with the right one there's one thing to do: %s" % me().hands.prompt)
	await tap("reel")
	check(await until(func() -> bool: return Save.money > had, 3.0), "the right one is taken at once")
	var price := PrintShopData.price(right)
	check(Save.money == had + price + ceili(price * PrintShopData.TIPS[3]) and Save.count(right) == 0, "with a tip: $%d for $%d" % [Save.money - had, price])
	await wait(0.6)
	check(s.view._held.has(v.id), "it's in their paws")
	# On the shelf a wrong colour isn't taken as that order.
	await until(func() -> bool: return not _some("waiting").is_empty(), 120.0)
	v = _some("waiting")
	slip = s.slip_of(v)
	s.put(_p(), _print(slip.model, ["plum_bell"], 3), Cafe.my_key())
	await wait(12.0)
	check(not s.slip_of(v).is_empty() and String(v.got).is_empty(), "nor does anybody take the wrong colour off the shelf for theirs")


# ------------------------------------------------------------------ somebody passing by

func _passer() -> void:
	await _deck()
	_p().data["slips"] = []
	for i in 3:
		_p().data.slips.append({"id": 900 + i, "who": ["fern", "ida", "cosmo"][i], "model": "tugboat", "colors": ["lavender"], "day": Clock.day(), "back": Clock.now + 200.0})
	var item := _print("duck", ["poppy"], 3)
	s.put(_p(), item, Cafe.my_key())
	var had := Save.money
	check(await until(func() -> bool: return Save.money > had, 120.0), "a duck nobody ordered is bought by somebody passing by")
	check(Save.money - had == roundi(PrintShopData.price(item) * PrintShopData.PASSER) and PrintShopData.slips(_p()).size() >= 3, "for a bit less, $%d instead of $%d" % [Save.money - had, PrintShopData.price(item)])
	# Out again by hand.
	s.put(_p(), item, Cafe.my_key(), 2)
	world.base._tell(_p())
	Save.pack = {}
	me().hold("rod")
	me().teleport(AT + Vector3(0.6, 0.2, 1.3))
	face(_p().node.to_global(PrintCounter.spot(2) + Vector3.UP * 0.12))
	await wait(0.4)
	check(me().hands.prompt.begins_with("E  Take the red duck"), "a print can be taken off again: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return Save.count(item) == 1, 3.0) and PrintShopData.filled(_p()) == 0, "and is in the pack")


# ------------------------------------------------------------------ a big order

func _big() -> void:
	await _deck([1])
	s._letters(_p())
	check(PrintShopData.big(_p()).is_empty() and not _p().data.has("big_at"), "no letters with a wobbly printer")
	_printer().data["level"] = 2
	s._letters(_p())
	_p().data["big_at"] = Clock.now / Clock.DAY - 0.01
	var lines: Array = []
	world.cafe.stock.side.connect(func(words: String) -> void: lines.append(words))
	s._letters(_p())
	check(not PrintShopData.big(_p()).is_empty() and lines.any(func(l: String) -> bool: return l.begins_with("A letter")), "with a good one a letter comes: %s" % [lines])
	s.write_big(_p(), 0)
	var b := PrintShopData.big(_p())
	check(b.model == "duck" and int(b.n) == 6 and b.colors.is_empty(), PrintShopData.big_words(b))
	check(s.into_box(_p(), _print("star", ["plain"]), "").contains("6 ducks"), "a star doesn't go in the box")
	var red := _print("duck", ["poppy"], 2)
	Save.pack = {red: 1}
	me().hold_item(red)
	me().teleport(AT + Vector3(-0.2, 0.2, 1.4))
	face(AT + Vector3(-0.5, 0.8, 0))
	await wait(0.5)
	check(me().hands.prompt.contains("E  Put it in the box, 1 of 6"), "a duck does: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return b.got.size() == 1 or PrintShopData.big(_p()).got.size() == 1, 3.0), "one in")
	for c: String in ["plain", "daisy", "tulip", "poppy", "bluebell"]:
		s.into_box(_p(), _print("duck", [c], 2), Cafe.my_key())
	world.base._tell(_p())
	check(PrintShopData.big_full(_p()) and s.into_box(_p(), red, "") == "The box is full", "six and no more")
	var due := 0
	for row: Dictionary in PrintShopData.big(_p()).got:
		due += roundi(PrintShopData.price(row.item) * PrintShopData.BIG_MORE)
	var had := Save.money
	check(await until(func() -> bool: return PrintShopData.big(_p()).is_empty(), 120.0), "somebody comes for the box")
	await wait(0.5)
	check(Save.money - had >= due and int(_p().data.sold) >= 6, "and pays more than for single ones: $%d" % due)
	check(float(_p().data.big_at) > Clock.now / Clock.DAY + 1.0, "the next letter takes a while")
	s.write_big(_p(), 1)
	s.into_box(_p(), _print("snail", ["plain"]), Cafe.my_key())
	world.base._tell(_p())
	await wait(0.3)
	s.ask("no_big", PrintShopData.big(_p()).id)
	await wait(0.3)
	check(PrintShopData.big(_p()).is_empty() and PrintShopData.filled(_p()) == 1, "one can say no, and what was in the box is on the shelf")


# ------------------------------------------------------------------ somebody who helps

func _move_in() -> Array:
	var n := world.neighbours
	var ids: Array = []
	for r: Dictionary in rooms:
		n._arrive(r.mat, n.offers(r.mat)[0], n._around(world.base.pieces[r.mat], true))
		ids.append(r.mat)
		n.homes[r.mat].phase = ""
		n._set_plan(r.mat, NeighbourPose.still(n.walk.stand(NeighbourRoom.cell_at(world.base.pieces[r.mat].pos)), NeighbourPose.WAIT))
	return ids


func _helper() -> void:
	await _deck([2, 1], 1.06, {}, true)
	var ids := _move_in()
	Save.money = 500
	check(world.hired.free_hands(_p()).size() == 2, "two neighbours have time")
	world.hired.ask(counter, "hire", {"home": ids[0], "pay": 0})
	await wait(0.4)
	check(_p().data.hired.want == [PrintShopData.JOB] and not world.hired.busy(ids[0]) and _p().data.hired.why == "pay", "nobody starts before they're paid")
	world.hired.ask(counter, "pay", {"pay": 120})
	check(Save.money == 380, "two days, $%d each" % PrintShopData.WAGE)
	check(await until(func() -> bool: return world.hired.busy(ids[0]), 40.0) and int(_p().data.hired.pay) == 60, "they start, and today's wage is out")
	check(world.cafe.staff.hire(1, 0, ids[0], "cafe_tray", {}).length() > 0, "and can't work in the restaurant as well")
	check(await until(func() -> bool: return s.helper.at_counter(_p()), 40.0), "they stand at the counter")
	check(world.hired._at(world.hired.crew[ids[0]]).z > AT.z + 0.5, "behind it")
	var item := _print("snail", ["poppy"], 2)
	_done(0, item)
	check(await until(func() -> bool: return _p().data.hired.has("print"), 40.0) and PrintLink.finished_print(_printer(0)).is_empty(), "they take a finished print off")
	await wait(0.4)
	check(s.view._aprons.get(ids[0], {}).get("item", "") == item, "and carry it, in an apron")
	check(await until(func() -> bool: return PrintShopData.shelf(_p()).any(func(r: Dictionary) -> bool: return r.get("item", "") == item), 40.0) and not _p().data.hired.has("print"), "it's on the shelf")
	check(PrintShopData.shelf(_p()).filter(func(r: Dictionary) -> bool: return r.get("item", "") == item)[0].by == Cafe.my_key(), "and still whose it was")
	_printer(1).data["job"] = {"model": "duck", "colors": ["plain"], "by": "", "step": "loose", "t": -90.0, "done": 0.5, "loose_at": 0.5, "stars": 2, "seed": 1, "line": [], "rate": 1.0, "stamp": Clock.now}
	check(await until(func() -> bool: return not PrintLink.is_loose(_printer(1)), 40.0), "a loose one is held down")
	s.write_big(_p(), 0)
	_done(1, _print("duck", ["tulip"], 1))
	_p().data["slips"] = []
	check(await until(func() -> bool: return PrintShopData.big(_p()).got.size() == 1, 60.0), "what the big order wants goes in the box")
	# Nobody waits where a neighbour stands.
	var shop := s._shop(_p())
	world.neighbours._set_plan(ids[1], NeighbourPose.still(shop.spots[0], NeighbourPose.WAIT))
	check(s._free_spot({"id": -1, "home": 0}, shop) != 0, "whoever waits doesn't stand in a neighbour")
	# While everybody is away.
	me().teleport(Vector3(0, 1.4, -140))
	check(s.somebody_there(_p()), "with somebody there the shop is open while you're away")
	me().teleport(Vector3(5.2, 1.5, -34.6))
	# Let go with a print in their paws.
	_done(0, _print("cup", ["tulip"], 1))
	await until(func() -> bool: return _p().data.hired.has("print"), 40.0)
	var full := PrintShopData.filled(_p())
	world.hired.ask(counter, "let_go")
	await wait(0.4)
	check(not _p().data.has("hired") and Save.money >= 440 and PrintShopData.filled(_p()) == full + 1, "let go: the unused day comes back, and what they carried is on the shelf")
	check(await until(func() -> bool: return not s.view._aprons.has(ids[0]), 3.0), "the apron is off")


# ------------------------------------------------------------------ closing the game

func _kept() -> void:
	await _deck([2], 1.06, {}, true)
	var item := _print("duck", ["poppy", "daisy"], 3)
	check(await until(func() -> bool: return not _some("waiting").is_empty(), 90.0), "somebody waits")
	s.put(_p(), item, Cafe.my_key(), 5)
	s.write_big(_p(), 0)
	s.into_box(_p(), _print("duck", ["plain"]), Cafe.my_key())
	var slip := s.slip_of(_some("waiting"))
	world.save_world()
	var rows: Array = bytes_to_var(var_to_bytes(world.base.save_state()))
	s.reset()
	world.base.load_state(rows)
	world.neighbours.layout_changed()
	await wait(0.5)
	check(PrintShopData.shelf(_p())[5].item == item and PrintShopData.big(_p()).got.size() == 1, "the shelf and the box are as they were")
	check(PrintShopData.slips(_p()).any(func(o: Dictionary) -> bool: return o.id == slip.id and o.who == slip.who and o.colors == slip.colors), "and so is the slip")
	s.put(_p(), _print(slip.model, slip.colors, 2), Cafe.my_key())
	var had := Save.money
	check(await until(func() -> bool: return Save.money > had, 90.0), "they come back for it after loading")
	var strange := PrintData.id("cup", 1, ["plum_bell"])
	check(not Items.LIST.has(strange) and Present.known(strange) and Items.name_of(strange) == "Plum pencil cup", "a print out of an old pack or chest says what it is")
	# Rubbish in a save.
	var bad := {"shelf": [{"item": "print:nothing:9:x"}, 5, {"item": item, "by": 7}], "slips": [{"model": "duck"}, 3, {"id": 4, "who": "pip", "model": "duck", "colors": ["mud"]}, {"id": 5, "who": "pip", "model": "duck", "colors": ["poppy"]}], "big": {"model": 5}}
	PrintShopData.tidy(bad)
	check(bad.shelf.size() == PrintShopData.SHELF and bad.shelf[2].item == item and bad.shelf[0].is_empty() and bad.slips.size() == 1 and not bad.has("big"), "only what belongs there is kept")
	# Taken down: every print comes along.
	Save.pack = {}
	var n: int = PrintShopData.filled(_p()) + PrintShopData.big(_p()).got.size()
	world.base._request_remove(counter)
	await wait(0.4)
	var got := 0
	for thing: String in Save.pack:
		got += int(Save.pack[thing]) if PrintData.is_one(thing) else 0
	check(_p() == null and got == n and n > 0, "taken down it gives back all %d prints" % n)
	check(await until(func() -> bool: return s.visits.is_empty(), 120.0), "and whoever was there goes home")


# ------------------------------------------------------------------ strange requests

func _bad() -> void:
	await _deck()
	await until(func() -> bool: return not _some("waiting").is_empty(), 90.0)
	var had := Save.money
	var before := hash([PrintShopData.shelf(_p()), PrintShopData.slips(_p())])
	var item := _print("duck", ["plain"])
	for row: Array in [["", 0], ["dropdropdropdrop", 1], ["drop", -5], ["no_big", 77], ["hello", 999], ["what", 0]]:
		s.ask(row[0], row[1])
		await wait(0.2)
	var reply := {}
	for row: Array in [["take", "pr_shelf", item, 0], ["take", "pr_shelf", item, -1], ["take", "pr_shelf", item, 999], ["serve", "pr_shelf", "wood", 0], ["serve", "pr_shelf", "print:duck:9:plain", 0], ["serve", "pr_shelf", item, 0],
			["take", "pr_box", item, 0], ["eat", "pr_shelf", item, 0], ["serve", "pr_box", item, 0]]:
		reply = {}
		var why := s.apply(1, _p(), row[0], row[1], row[2], row[3], reply)
		check(not why.is_empty() and reply.is_empty(), "%s: %s" % [row, why])
	check(not s.near(1, _p(), "pr_give", 12345) and not s.near(77, _p(), "pr_shelf", 0), "nobody hands a print to nobody")
	me().teleport(Vector3(0, 1.4, -70))
	await wait(0.2)
	check(not s.near(1, _p(), "pr_shelf", 0), "nor from far away")
	_said.clear()
	s.ask("drop", PrintShopData.slips(_p())[0].id)
	await wait(0.3)
	check(hash([PrintShopData.shelf(_p()), PrintShopData.slips(_p())]) == before and Save.money == had, "nothing changed: %s" % [_said])
	me().teleport(Vector3(5.2, 1.5, -34.6))
	await wait(0.3)
	var v := _some("waiting")
	s.ask("drop", PrintShopData.slips(_p())[0].id)
	await wait(0.6)
	check(PrintShopData.slips(_p()).all(func(o: Dictionary) -> bool: return o.id != v.get("slip", 0)), "from close by a slip can be taken down")
	check(await until(func() -> bool: return not s.visits.has(v.get("id", 0)) or v.phase in ["going", "out"], 5.0), "and they go home")


## A shop in glass rooms on the sea floor, and one up on the sand with nothing round it.
func _under() -> void:
	for wet: bool in [true, false]:
		s.reset()
		var g := preload("res://tests/cafe_fixture.gd").new()
		var at := Vector3(19.4, Pieces.level_y(-3), -60.0)
		if wet:
			for x in range(5, 9):
				for z in range(-21, -18):
					g.put("pod", Vector3i(x, -3, z))
			g.put("hatch", Vector3i(5, -3, -21))
		else:
			at = Neighbours.BEACH
			at.y = world.terrain.height(at.x, at.z)
		counter = g.prop(PrintData.COUNTER, at, 0.0)
		printers = [g.prop(PrintData.PRINTER, at + Vector3(-1.5, 0, 2.6) if wet else at + Vector3(0, 0, 3.0), 0.0, {"level": 1})]
		Clock.now = Clock.DAY * 1.06
		world.base.load_state(g.rows)
		world.neighbours.rooms.index()
		world.neighbours.layout_changed()
		me().teleport(at + Vector3(0, 0.3, 1.6))
		var where := "under the sea" if wet else "on the beach"
		check(await until(func() -> bool: return not s.slip_of(_some("waiting")).is_empty() if not _some("waiting").is_empty() else false, 110.0), "somebody comes and waits %s (%s)" % [where, s.quiet(_p())])
		var v := _some("waiting")
		if v.is_empty():
			continue
		check(absf(s.at_of(v).y - at.y) < 1.2, "on the same floor")
		var slip := s.slip_of(v)
		s.put(_p(), _print(slip.model, slip.colors), Cafe.my_key())
		check(await until(func() -> bool: return not String(v.got).is_empty(), 40.0), "takes the print")
		check(await until(func() -> bool: return not s.visits.has(v.id), 100.0), "and gets home %s" % where)


func _ideas() -> void:
	Net.set_rule("free_building", false)
	Ideas.bought.clear()
	check(Ideas.for_piece("winder") == "printing" and Ideas.LIST.print_shop.needs == "first_sparks", "the winder comes with 3D printing")
	Ideas.bought["print_shop"] = true
	check(Ideas.for_piece("winder") == "print_shop" and Ideas.has(Ideas.for_piece("winder")) and not Ideas.has(Ideas.for_piece("printer")), "or with the print shop, and the other printer doesn't")
	Ideas.bought["printing"] = true
	Ideas.bought.erase("print_shop")
	check(Ideas.for_piece("winder") == "printing" and not Ideas.has(Ideas.for_piece(PrintData.PRINTER)), "either will do")
	Ideas.bought["print_shop"] = true
	await _deck([1, 1])
	check(s.why_not(PrintData.PRINTER).contains("Printer wall") and s.why_not(PrintData.COUNTER).begins_with("You have one"), "two printers, one counter: %s" % s.why_not(PrintData.PRINTER))
	check(PrintShopData.most_slips() == 3 and s.most_here() == 3, "three slips")
	Ideas.bought["printer_wall"] = true
	check(s.why_not(PrintData.PRINTER).is_empty() and PrintShopData.most_slips() == 5, "with the wall there's room for more")
	await _deck([1, 1, 1, 1, 1, 1])
	check(s.why_not(PrintData.PRINTER).begins_with("Six"), "six and no more")
	Ideas.bought.clear()
	Net.set_rule("free_building", true)
	# What people say.
	var odd := PrintWords.all_lines().filter(func(l: String) -> bool: return l.length() > 74 or l.contains("!") or l.contains(char(0x2014)) or l.contains("  "))
	check(odd.is_empty(), "nobody shouts or talks for long: %s" % [odd])


# ------------------------------------------------------------------ what a day brings

## One pair of paws that makes prints at the pace of the printers. Somebody who gets on: two stars and a bit.
## how: "1", "2", "3wall" (what's on the slips first), or with "dear": only the dearest things for whoever passes by.
func _money(how: String) -> void:
	seed(7)
	var level := how.left(1).to_int()
	var wall := how.contains("wall")
	var levels: Array = [level]
	if wall:
		levels = [3, 2, 2, 2, 2, 2] if not how.contains("all3") else [3, 3, 3, 3, 3, 3]
	Net.set_rule("free_building", false)
	Ideas.bought = {"print_shop": true, "first_sparks": true}
	if wall:
		Ideas.bought["printer_wall"] = true
	await _deck(levels, 1.02)
	s._rng.seed = 7
	_p().data["asked"] = 40
	_p().data["big_at"] = 1.9 if not how.contains("nobig") else 99.0
	var busy: Array = levels.map(func(_l: int) -> Dictionary: return {})
	var paws := 0.0
	var made := 0
	var tips := 0
	var had := Save.money
	var days := 10
	var end := Clock.now + Clock.DAY * days
	_by_hand()
	while Clock.now < end:
		await _beat()
		paws -= 0.25
		for i in levels.size():
			if busy[i].has("until") and Clock.now >= float(busy[i].until) and paws <= 0.0:
				var item: String = busy[i].item
				# In somebody's paws if they stand there, else on the shelf or in the box.
				var who: Array = s.visits.values().filter(func(v: Dictionary) -> bool: return v.phase == "waiting" and PrintShopData.fits(item, s.slip_of(v)))
				if not who.is_empty():
					s._give(_p(), Cafe.my_key(), item, who[0], {})
					tips += 1
				elif not s.into_box(_p(), item, Cafe.my_key()).is_empty() and not s.put(_p(), item, Cafe.my_key()).is_empty():
					continue
				world.base._tell(_p())
				busy[i] = {}
				made += 1
			if not busy[i].has("until") and paws <= 0.0:
				var next := _next_print(levels[i], busy, how.contains("dear"))
				if next.is_empty():
					continue
				paws = 12.0
				busy[i] = {"until": Clock.now + 12.0 + float(PrintData.MODELS[next.model].seconds) * float(PrintData.LEVELS[levels[i]].slow), "item": _print(next.model, next.colors, [1, 2, 2, 3, 3][randi() % 5]), "model": next.model}
	var today := (Save.money - had) / float(days)
	print("NOTE  money %s: $%d a day, $%.0f a minute, %d prints made, %d sold, %d by hand, %d left on the shelf" % [how, today, today / (Clock.DAY / 60.0), made, _p().data.get("sold", 0), tips, PrintShopData.filled(_p())])
	var range_: Array = {"1": [250, 350], "2": [620, 900], "3wall": [1800, 2300]}.get(how, [0, 3300])
	check(today >= range_[0] and today <= range_[1], "$%d a day is between $%d and $%d" % ([today] + range_))
	Net.set_rule("free_building", true)


func _next_print(level: int, busy: Array, dear: bool) -> Dictionary:
	var doing: Array = busy.filter(func(b: Dictionary) -> bool: return b.has("item")).map(func(b: Dictionary) -> String: return b.item)
	var most := int(PrintData.LEVELS[level].most)
	var colors := int(PrintData.LEVELS[level].colors)
	if not dear:
		for slip: Dictionary in PrintShopData.slips(_p()):
			if PrintData.MODELS[slip.model].big <= most and slip.colors.size() <= colors and PrintShopData.find(_p(), slip) < 0 and not doing.any(func(it: String) -> bool: return PrintShopData.fits(it, slip)):
				return slip
	var b := PrintShopData.big(_p())
	if not b.is_empty() and PrintData.MODELS[b.model].big <= most and b.colors.size() <= colors and b.got.size() + doing.filter(func(it: String) -> bool: return PrintShopData.fits(it, b)).size() < int(b.n):
		return {"model": b.model, "colors": b.colors if not b.colors.is_empty() else ["poppy"]}
	if PrintShopData.filled(_p()) + doing.size() >= (PrintShopData.SHELF if dear else 6):
		return {}
	var able: Array = PrintData.MODELS.keys().filter(func(m: String) -> bool: return PrintData.MODELS[m].big <= most)
	if dear:
		return {"model": able[-1], "colors": ["poppy", "daisy"].slice(0, colors)}
	able = able.filter(func(m: String) -> bool: return PrintData.MODELS[m].big == most or most == 3)      # something that brings a bit
	return {"model": able[randi() % able.size()], "colors": [(["plain"] + PrintShopData.WILD)[randi() % 7]]}


# ------------------------------------------------------------------ next to a restaurant

## A busy restaurant with five shells and one pier for both. Counts who comes to eat, with a shop and without.
func _beside(shop: bool) -> void:
	seed(11)
	s.reset()
	var g := preload("res://tests/cafe_fixture.gd").new()
	var hut := g.hut(false)
	for x in [-1, -2, -3]:
		for z in [-13, -12, -11]:
			g.put("floor", Vector3i(x, 0, z))
	if shop:
		counter = g.prop(PrintData.COUNTER, Vector3(-5.6, 1.3, -35.6), 0.0)
		printers = [g.prop(PrintData.PRINTER, Vector3(-8.4, 1.3, -33.0), 0.0, {"level": 2})]
	Clock.now = Clock.DAY * 1.04
	world.base.load_state(g.rows)
	world.neighbours.rooms.index()
	world.neighbours.layout_changed()
	me().teleport(Vector3(2.4, 1.5, -39.6))
	await wait(0.6)
	var rec: Dictionary = world.cafe.places[hut.sign]
	rec.menu = [{"dish": "salt_sprat", "name": "", "price": 1}, {"dish": "garden_soup", "name": "", "price": 1}]
	rec.hearts = 400.0
	rec.served = 30
	rec.open = true
	rec.wait = 1.0
	s._rng.seed = 11
	world.cafe.guests._rng.seed = 11
	var guests := {}
	var shoppers := {}
	var end := Clock.DAY * 1.72
	_by_hand()
	while Clock.now < end:
		await _beat(true)
		for v: Dictionary in world.cafe.visits.values():
			if v.phase == "waiting" and v.t > 6.0:
				world.cafe.guests.serve(v, Cookbook.meal(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
			if v.phase == "eating":
				guests[v.id] = true
		for id: int in world.cafe.left.keys():
			world.cafe.settle(id)
		if shop:
			for v: Dictionary in s.visits.values():
				shoppers[v.id] = true
				if v.phase == "waiting" and not s.slip_of(v).is_empty():
					s._give(_p(), Cafe.my_key(), _print(s.slip_of(v).model, s.slip_of(v).colors, 2), v, {})
	print("NOTE  beside a restaurant, shop %s: %d came to eat, %d to the shop" % [shop, guests.size(), shoppers.size()])
	check(guests.size() >= 18, "%d people came to eat" % guests.size())
	check(not shop or shoppers.size() >= 8, "and %d to the shop" % shoppers.size())


# ------------------------------------------------------------------ two of us

func _with_guest() -> void:
	show_home()
	await _deck([1], 1.06)
	_write("home", var_to_str([counter, printers]))
	check(await until(func() -> bool: return world.players.size() == 2, 60.0), "a guest is here")
	for peer: int in multiplayer.get_peers():
		world.base.send_to(peer)
	check(await until(func() -> bool: return not _some("waiting").is_empty(), 90.0), "somebody waits")
	var v := _some("waiting")
	var slip := s.slip_of(v)
	_write("slip", var_to_str(slip))
	# The host's print goes on the shelf, the guest takes it and hands it over.
	check(await until(func() -> bool: return FileAccess.file_exists(_sync.path_join("ready")), 60.0), "the guest sees the slip")
	var had := Save.money
	s.put(_p(), _print(slip.model, slip.colors, 3), Cafe.my_key())
	world.base._tell(_p())
	v.front = true                               # nobody goes to the front for the moment
	_write("put", "1")
	var price := PrintShopData.price(_print(slip.model, slip.colors, 3))
	check(await until(func() -> bool: return Save.money > had, 60.0), "the host is paid for the print")
	check(Save.money == had + price, "just the print, $%d" % (Save.money - had))
	check((await _read("tip")).to_int() == ceili(price * PrintShopData.TIPS[3]), "and the guest has the tip")
	await _read("done", 90.0)
	check(PrintShopData.shelf(_p()).any(func(r: Dictionary) -> bool: return r.get("item", "") == PrintData.id("star", 1, ["honey_spire"]) and r.by != Cafe.my_key()), "the guest's own print is the guest's")


func _guest() -> void:
	var port := await _read("port")
	var home: Array = str_to_var(await _read("home"))
	Net.join("127.0.0.1:%s" % port)
	await until(func() -> bool: return Net.active and world.me != null, 30.0)
	counter = home[0]
	check(await until(func() -> bool: return _p() != null, 20.0), "the counter is here for a late joiner")
	me().teleport(Vector3(5.2, 1.5, -34.6))
	var slip: Dictionary = str_to_var(await _read("slip", 120.0))
	check(await until(func() -> bool: return PrintShopData.slips(_p()).any(func(o: Dictionary) -> bool: return o.id == slip.id), 10.0) and not s.visits.is_empty(), "with its slips and people")
	Save.pack = {}
	Save.money = 0
	_write("ready", "1")
	await _read("put")
	var item := PrintData.id(slip.model, 3, slip.colors)
	check(await until(func() -> bool: return PrintShopData.find(_p(), slip) >= 0, 10.0), "a print on the shelf")
	me().teleport(AT + Vector3(0.6, 0.2, 1.3))
	await wait(0.8)
	world.base.kitchen.exchange(_p(), "take", "pr_shelf", item, PrintShopData.find(_p(), slip))
	check(await until(func() -> bool: return Save.count(item) == 1, 10.0), "in the guest's paws")
	var v: Dictionary = {}
	for o: Dictionary in s.visits.values():
		if int(o.slip) == int(slip.id):
			v = o
	var at := s.at_of(v)
	me().teleport(at + (AT - at).slide(Vector3.UP).normalized() * 1.4 + Vector3.UP * 0.2)
	me().hold_item(item)
	await wait(1.0)
	world.base.kitchen.exchange(_p(), "serve", "pr_give", item, v.id)
	check(await until(func() -> bool: return Save.money > 0, 10.0) and Save.count(item) == 0, "handed over, and a tip: $%d" % Save.money)
	_write("tip", str(Save.money))
	await wait(1.0)
	check(s.view._held.has(v.id), "the guest sees it in their paws")
	var own := _print("star", ["honey_spire"], 1)             # one the host has never seen
	Save.pack = {own: 1}
	me().teleport(AT + Vector3(0.0, 0.2, 1.4))
	me().hold_item(own)
	await wait(1.0)
	world.base.kitchen.exchange(_p(), "serve", "pr_shelf", own, 7)
	check(await until(func() -> bool: return PrintShopData.shelf(_p())[7].get("item", "") == own, 10.0), "a print of their own on the shelf %s %s" % [_said, PrintShopData.shelf(_p())])
	# From far away nothing happens.
	me().teleport(Vector3(0, 1.4, -75))
	await wait(1.2)
	s.ask("drop", PrintShopData.slips(_p())[0].id if not PrintShopData.slips(_p()).is_empty() else 1)
	world.base.kitchen.exchange(_p(), "take", "pr_shelf", own, 7)
	await wait(1.5)
	check(Save.count(own) == 0 and not PrintShopData.shelf(_p())[7].is_empty(), "nobody takes a print from far away")
	_write("done", "1")
	await wait(0.5)
