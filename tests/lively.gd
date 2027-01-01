extends Bot
## Evenings in a restaurant: the sushi train, popcorn, a neon sign, the jukebox, a dishwasher and a
## big fridge, with and without sparks. Alone, then a host and a guest:
## tools/test.sh lively [--solo|--coop]. PART=train for one of them, PART=econ measures a day.

const Fixture := preload("res://tests/lively_fixture.gd")
const PARTS := ["said", "money", "rails", "train", "table", "popcorn", "neon", "juke", "wash", "fridge", "fresh", "saved", "bad", "crew"]

var _role := "solo"
var _sync := ""
var b: Base
var cafe: Cafe
var said: Array[String] = []
var at := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
	Engine.max_fps = 0 if _role == "solo" else 90
	await start()
	Settings.now.pause = 0
	world.lurker.set_physics_process(false)
	b = world.base
	cafe = world.cafe
	b.said.connect(func(words: String) -> void: said.append(words))
	match _role:
		"solo": await _solo()
		"host": await _host()
		"guest": await _guest()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _write(what: String, words := "x") -> void:
	var f := FileAccess.open(_sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(words)
	f.close()
	DirAccess.rename_absolute(_sync.path_join(what + ".tmp"), _sync.path_join(what))


func _read(what: String, seconds := 60.0) -> String:
	await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)
	return FileAccess.get_file_as_string(_sync.path_join(what))


func _solo() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	Net.play_solo()
	Controls.set_menu_open(false)
	var only := OS.get_environment("PART")
	for part: String in PARTS + ["econ"]:
		if part in only.split(",") or only.is_empty() and part != "econ":
			await call("_" + part)


# ------------------------------------------------------------------ helpers

func _room(part := 0.3, with := LivelyData.MACHINES, menu := ["crab_cakes", "tide_skewers", "garden_soup"], open := false) -> void:
	Save.pack.clear()
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	cafe.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * (7.0 + part)
	var f := Fixture.new()
	at = f.lively(with)
	b.load_state(f.rows)
	b.kitchen.send_to(1)
	me().teleport(Vector3(8.0, 1.35, -39.0))
	await wait(1.3)
	var rec: Dictionary = cafe.places[at.sign]
	rec.hearts = 500.0
	rec.served = 5
	rec.owner = Cafe.my_key()
	rec.menu = menu.map(func(d: String) -> Dictionary: return {"dish": d, "name": "", "price": 1})
	rec.open = open
	rec.wait = 0.5
	cafe.tell(at.sign)


func _p(key: String) -> Base.Piece:
	return b.pieces.get(at[key])


## Stands `far` in front of a piece and looks at a spot of it.
func _aim(p: Base.Piece, high := 0.9, far := 1.5) -> void:
	var to := p.node.to_global(Vector3(0, high, 0.2))
	var from := p.node.to_global(Vector3(0, 0, float(Pieces.LIST[p.kind].size.z) * 0.5 + far - 0.4))
	me().teleport(Vector3(from.x, p.pos.y + 0.05, from.z))
	face(to)
	await wait(0.17)
	face(to)
	await wait(0.05)


func _paws(item := "") -> void:
	if not item.is_empty():
		if Save.count(item) <= 0:
			Save.give({item: 1})
		me().hold_item(item)
		return
	for i in Hotbar.SIZE:
		if Save.hotbar[i] == "":
			me().pick(i)
			return
	Hotbar.put(Save.hot, "")
	me().pick(Save.hot)


func _use(p: Base.Piece, item := "", key := "reel", high := 0.9) -> void:
	_paws(item)
	await _aim(p, high)
	await tap(key)
	await wait(0.25)


func _prompt() -> String:
	return (me().hands.prompt + " / " + me().hands.keys).replace("\n", " / ")


## The first guest that passes the test. With `near` whoever waits further from it than that goes home,
## so there's always a chair for somebody new.
func _seat(test: Callable, seconds := 60.0, near := Vector3.INF, reach := 7.0) -> Dictionary:
	var out := [{}]
	await until(func() -> bool:
		cafe.places[at.sign].wait = minf(cafe.places[at.sign].wait, 1.0)
		for v: Dictionary in cafe.visits.values() if near.is_finite() else []:
			if v.phase == "waiting" and cafe.guests.head_of(v).distance_to(near) > reach:
				cafe.guests._drop(v)
		for v: Dictionary in cafe.visits.values():
			if test.call(v):
				out[0] = v
				return true
		return false, seconds)
	return out[0]


func _drain() -> void:
	_p("jar").data.sparks = 0.0


# ------------------------------------------------------------------ the parts

func _money() -> void:
	for row: Array in [[LivelyData.LIVELY, 3000, Vector2i(1, 2)], [LivelyData.EASY, 1800, Vector2i(2, 2)]]:
		var idea: Dictionary = Ideas.LIST[row[0]]
		check(idea.branch == "Big plans" and idea.price == row[1] and idea.needs == "cafe" and idea.card == row[2] and idea.about.contains("sparks"), "%s is a big plan for $%d and says it wants sparks" % [idea.name, idea.price])
		check(Ideas.comes_along(row[0]).size() > 0 and Topics.IDEAS.has(row[0]), "its first piece comes along")
	var cards := {}
	for id: String in Ideas.LIST:
		if Ideas.LIST[id].branch == "Big plans":
			cards[Ideas.LIST[id].card] = int(cards.get(Ideas.LIST[id].card, 0)) + 1
	check(cards.values().max() == 1, "no two cards lie on each other")
	for kind: String in LivelyData.KINDS:
		var info: Dictionary = Pieces.LIST[kind]
		var box := Pieces.sample(kind).get_aabb()
		check(Ideas.for_piece(kind) in [LivelyData.LIVELY, LivelyData.EASY] and info.cost.keys().all(func(id: String) -> bool: return Items.LIST.has(id)), "%s belongs to an idea and is made of things there are" % info.name)
		check(box.size.x < info.size.x + 0.12 and box.size.z < info.size.z + 0.12 and box.size.y < info.size.y + 0.12 and box.position.y > -0.03, "%s is as big as it looks (%.2v in %.2v)" % [info.name, box.size, info.size])
		check(not Cabin.allowed(kind).is_empty(), "%s stays ashore: %s" % [info.name, Cabin.allowed(kind)])
	var all: float = LivelyData.DRAW.train_station + LivelyData.DRAW.jukebox + LivelyData.DRAW.neon_sign
	check(all <= Power.KINDS.turbine.make * 0.5 and all + LivelyData.DRAW.popcorn_cart + LivelyData.DRAW.dishwasher + LivelyData.DRAW.big_fridge <= Power.KINDS.turbine.make, "a wind turbine runs the train, the jukebox and the sign together, %.1f of 9" % all)
	Ideas.bought.clear()
	await _room()
	check(b.why_not("jukebox", Vector3i.ZERO, 0, Vector3(13, 1.3, -43.8)).contains("Lights and music") and b.why_not("big_fridge", Vector3i.ZERO, 0, Vector3(13, 1.3, -43.8)).contains("Easy evenings"), "without the ideas none can be built")
	Ideas.grant(LivelyData.LIVELY)
	Ideas.grant(LivelyData.EASY)
	Save.give(Pieces.cost_of("popcorn_cart", 0))
	me().teleport(Vector3(12.0, 1.4, -43.8))
	await wait(0.2)
	var why := b.build("popcorn_cart", Vector3i.ZERO, 0, Vector3(13.4, 1.3, -43.8), 0.0)
	await wait(0.4)
	var mine := b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "popcorn_cart" and p.id != at.popcorn)
	check(why.is_empty() and mine.size() == 1 and Save.count("glass") == 0, "a cart is built for what it costs (%s, %s)" % [why, said.slice(-2)])
	if not mine.is_empty():
		mine[0].data["pop"] = {"corn": 2, "bags": 4}
		b.take_down(mine[0].id)
		await wait(0.3)
		check(Save.count("glass") == 4 and Save.count("sweetcorn") == 2 and Save.count("popcorn") == 4, "and comes back with its corn")


## Tiles that touch end to end are one line, whichever way they lie.
func _rails() -> void:
	await _room()
	var train := cafe.lively.train
	var row := train.way(_p("train"))
	var track: RailTrack = row.track
	check(track.loop and track.segs.size() == 10 and track.loose.is_empty(), "ten tiles make a ring (%d, %.1f m)" % [track.segs.size(), track.length])
	var worst := 0.0
	var bent := 0.0
	for i in 400:
		var here := track.at(track.length * i / 400.0)
		var next := track.at(track.length * (i + 1) / 400.0)
		worst = maxf(worst, here.origin.distance_to(next.origin))
		bent = maxf(bent, here.basis.z.angle_to(next.basis.z))
	check(worst < track.length / 400.0 * 1.1 and bent < 0.07, "without a jump or a kink anywhere (%.3f m, %.3f)" % [worst, bent])
	check(row.lead and row.stop < INF and row.seats.size() == 5, "it stops at the pass and goes by five seats %s" % [row.seats])
	# A line with a bend, built by hand: every tile snaps to the last one.
	b.load_state([])
	var f := Fixture.new()
	for x in range(1, 6):
		for z in range(-17, -11):
			f.put("floor", Vector3i(x, 0, z))
	var id := f.rail(LivelyData.STATION, Vector3(6, 1.3, -45))
	f.prop("granny_jar", Vector3(6, 1.3, -48), 0.0, {"sparks": 3000.0})
	b.load_state(f.rows)
	await wait(0.3)
	check(train.way(b.pieces[id]).track.segs.size() == 1 and not train.way(b.pieces[id]).track.loop, "one station alone is a short line")
	var aim := Vector3(7.4, 1.3, -44.8)
	var lefts := [1.0, 0.0]
	for step: Array in [[LivelyData.RAIL, 0], [LivelyData.CORNER, 0], [LivelyData.RAIL, 0], [LivelyData.CORNER, 1]]:
		var spot := RailTrack.lay(b, step[0], aim, 0.3, step[1])
		var no := b.why_not(step[0], Vector3i.ZERO, 0, spot[0], spot[1])
		if not no.is_empty() and not no.contains("Idea"):
			check(false, "%s at %s: %s" % [step[0], spot, no])
		b._add.rpc(b._next_id, step[0], Vector3i.ZERO, 0, spot[0], spot[1], {}, false)
		await wait(0.1)
		var open: Array = train.way(b.pieces[id]).track.loose
		aim = open[0][0] + open[0][1] * 0.6
	track = train.way(b.pieces[id]).track
	check(track.segs.size() == 5 and not track.loop, "four more tiles, each where the last one ends (%d)" % track.segs.size())
	var most := 0.0
	var least := INF
	for i in 1200:
		var s: float = train.place(train.way(b.pieces[id]), i * 0.1).s
		most = maxf(most, s)
		least = minf(least, s)
	check(most > track.length - 0.1 and least < SushiTrain.LONG + 0.2 and least >= SushiTrain.LONG, "it goes up and down it and never over the end (%.2f to %.2f of %.2f m)" % [least, most, track.length])
	# Two trains on the same rails.
	var two := f.next + 20
	var end: Array = track.loose[0]
	var spot := RailTrack.lay(b, LivelyData.STATION, end[0] + end[1] * 0.6, 0.0, 0)
	b._add.rpc(two, LivelyData.STATION, Vector3i.ZERO, 0, spot[0], spot[1], {}, false)
	await wait(0.2)
	check(train.way(b.pieces[id]).lead and not train.way(b.pieces[two]).lead and train.of_rail(b.pieces[two]) == b.pieces[id], "with a second station there's still one train")


func _train() -> void:
	await _room(0.3, LivelyData.MACHINES, ["crab_cakes", "tide_skewers", "garden_soup"], true)
	var train := cafe.lively.train
	var p := _p("train")
	check(await until(func() -> bool: return SushiTrain.runs(p), 4.0), "with sparks and guests to come it sets off by itself")
	var from := SushiTrain.run_time(p)
	await wait(2.0)
	check(absf(SushiTrain.run_time(p) - from - 2.0) < 0.15, "by the shared clock")
	# By hand.
	p.data.off = true
	await wait(0.8)
	check(not SushiTrain.runs(p), "switched off it stands")
	var wagon := train.wagon_at(p, 1).origin
	me().teleport(Vector3(wagon.x, 1.35, wagon.z) + (Vector3(wagon.x, 0, wagon.z) - Vector3(8.25, 0, -43.5)).normalized() * 1.3)
	_paws(CafeMenu.sample("crab_cakes", 3))
	face(wagon)
	await wait(0.25)
	check(_prompt().contains("on a wagon"), "a plate in the paws goes on a wagon (%s)" % _prompt())
	await tap("reel")
	await wait(0.3)
	check(SushiTrain.loaded(p) and Save.count(CafeMenu.sample("crab_cakes", 3)) == 0, "and there it is")
	check(b.why_keep(p.id).contains("wagons"), "with a plate on it the station can't be taken down")
	_paws()
	var n: int = SushiTrain.ride(p).find_custom(CafeBelt.full)
	face(train.wagon_at(p, n).origin)
	await wait(0.2)
	check(_prompt().begins_with("E  Take crab cakes"), "it can be taken off again (%s)" % _prompt())
	await tap("interact")
	await wait(0.3)
	check(not SushiTrain.loaded(p) and Save.count(CafeMenu.sample("crab_cakes", 3)) == 1, "back in the paws")
	# From the pass to whoever sits there.
	p.data.off = false
	Save.pack.clear()
	me().teleport(Vector3(13.0, 1.35, -43.4))
	for dish: String in ["crab_cakes", "tide_skewers", "garden_soup"]:
		for i in 2:
			CafePass.put(_p("pass_"), CafeMenu.sample(dish, 3), -1, Cafe.my_key(), "Hazel")
	b._tell(_p("pass_"))
	check(await until(func() -> bool: return SushiTrain.loaded(p), 45.0), "it stops at the pass and takes plates along")
	check(SushiTrain.ride(p).filter(CafeBelt.full).size() < SushiTrain.WAGONS, "one wagon stays free for what somebody asks for")
	var v := await _seat(func(o: Dictionary) -> bool: return o.get("server", "") == SushiTrain.BY, 120.0)
	check(not v.is_empty() and train.way(p).seats.has(v.key), "somebody beside the rails takes a plate as it comes by")
	if not v.is_empty():
		await until(func() -> bool: return not v.has("bill") or int(v.bill.get("tip", 0)) > 0 or not cafe.visits.has(v.id), 40.0)
		var row: Array = cafe.left.values().filter(func(r: Dictionary) -> bool: return r.who == v.who)
		var full := roundi(int(row[0].pay) * float(CafeData.TIPS[int(v.hearts)])) if not row.is_empty() else 0
		check(not row.is_empty() and int(row[0].tip) == ceili(full * CafeBelt.TIP), "and leaves a quarter of the tip, as at the belt ($%d of $%d)" % [row[0].tip if not row.is_empty() else 0, full])
	var s := cafe.site(at.sign)
	check(train.serves(s) and cafe.staff._duty(at.sign, "serve").is_empty(), "with a train the place can feed people while nobody carries")
	# The sparks go.
	cafe.places[at.sign].wait = 9999.0
	for o: Dictionary in cafe.visits.values():
		cafe.guests._drop(o)
	p.data.ride = [{"item": CafeMenu.sample("crab_cakes", 2), "by": "x", "name": "", "trim": "", "at": Clock.now}, {}, {}]
	_drain()
	check(await until(func() -> bool: return not SushiTrain.runs(p), 6.0), "without sparks it stands still")
	var stood: float = train.now(p).s
	await wait(3.0)
	check(train.now(p).s == stood and CafeBelt.full(SushiTrain.ride(p)[0]), "and the plate on it is safe")
	check(not train.serves(s), "and nobody counts on it")
	p.data.ride = [{}, {}, {}]
	_paws()
	await _aim(p, 0.8)
	check(_prompt().contains("sparks"), "it says why (%s)" % _prompt())
	_p("jar").data.sparks = 3000.0
	b.power.invalidate()
	check(await until(func() -> bool: return SushiTrain.runs(p), 12.0), "and goes on when they're back")


## Guests at an ordinary table are served too when the rails go by it.
func _table() -> void:
	await _room()
	var f := Fixture.new()
	f.next = 500
	var table := f.prop("table", Vector3(8.2, 1.3, -40.95))
	var stool := f.prop("stool", Vector3(9.35, 1.3, -40.8))
	for row: Array in f.rows:
		b._add.rpc(row[0], row[1], row[2], row[3], row[4], row[5], row[6], false)
	for q: Base.Piece in b.pieces.values():
		if q.kind == "stool" and q.id != stool and q.pos.distance_to(Vector3(8.2, 1.3, -40.95)) < 1.5:
			b._remove.rpc(q.id)
	await wait(0.4)
	var s := cafe.site(at.sign)
	var keys: Array = s.places.filter(func(row: Dictionary) -> bool: return row.table == table).map(func(row: Dictionary) -> String: return row.key)
	check(keys.size() == 1 and cafe.lively.train.way(_p("train")).seats.has(keys[0]), "a seat at a table beside the rails is one it passes %s" % [keys])


func _popcorn() -> void:
	# No jukebox here: its coins go in the same till.
	await _room(0.3, LivelyData.MACHINES.filter(func(kind: String) -> bool: return kind != LivelyData.JUKEBOX), ["crab_cakes"], true)
	var p := _p("popcorn")
	_paws()
	await _aim(p, 1.0)
	check(_prompt().contains("empty") and _prompt().contains("sweetcorn"), "it says what goes in (%s)" % _prompt())
	await _use(p, "sweetcorn", "reel", 1.0)
	check(Popcorn.cobs(p) == 1 and Save.count("sweetcorn") == 0, "a cob goes in")
	check(await until(func() -> bool: return Popcorn.state(p).get("on", false), 3.0), "and pops on sparks")
	check(await until(func() -> bool: return Popcorn.bags(p) == Popcorn.EACH, 12.0) and Popcorn.cobs(p) == 0, "three bags out of one cob")
	await _use(p, "", "reel", 1.0)
	check(Save.count("popcorn") == 1 and me().held_item == "popcorn" and Popcorn.bags(p) == 2, "a click fills a bag (%s)" % _prompt())
	# Throwing and catching.
	me().teleport(Vector3(12.4, 1.35, -43.4))
	face(Vector3(12.4, 4.0, -46.0))
	await wait(0.3)
	said.clear()
	await tap("pick_piece")
	await wait(Popcorn.CATCH.x + 0.08)
	await tap("pick_piece")
	await wait(0.1)
	check(cafe.lively.popcorn._row == 1, "a piece thrown up and caught")
	await wait(1.2)
	await tap("pick_piece")
	await wait(2.4)
	await tap("pick_piece")
	await wait(0.2)
	check(cafe.lively.popcorn._row == 0, "and one that wasn't")
	var hungry := Save.food
	Save.food = 40.0
	await wait(1.2)
	face(Vector3(12.4, 3.4, -46.0))
	await tap("reel")
	await wait(0.2)
	check(Save.count("popcorn") == 0 and Save.food > 45.0, "eaten (%s)" % Save.food)
	Save.food = hungry
	# By the crank.
	_drain()
	p.data.pop = {"corn": 1, "bags": 0}
	await wait(2.2)
	_paws()
	await _aim(p, 1.0)
	check(_prompt().contains("crank"), "without sparks there's the crank (%s)" % _prompt())
	for i in 8:
		await tap("reel")
		await wait(0.2)
	check(Popcorn.cobs(p) == 0 and Popcorn.bags(p) > 0, "eight turns make a cob (%d)" % Popcorn.bags(p))
	# Guests.
	_p("jar").data.sparks = 3000.0
	b.power.invalidate()
	p.data.pop = {"corn": 0, "bags": 12, "by": Cafe.my_key()}
	var rec: Dictionary = cafe.places[at.sign]
	var had := int(rec.today["in"])
	var old: Array = cafe.visits.values().filter(func(o: Dictionary) -> bool: return o.has("corn")).map(func(o: Dictionary) -> int: return o.id)
	var v := await _seat(func(o: Dictionary) -> bool: return o.has("corn") and not o.id in old, 240.0, p.pos)
	check(not v.is_empty() and Popcorn.bags(p) < 12, "somebody who waits near it gets a bag")
	if not v.is_empty():
		var sold: int = 12 - Popcorn.bags(p)
		var paid := int(rec.today["in"]) - had
		check(paid >= 3 * sold and paid <= 5 * sold, "for $3 to $5 ($%d for %d)" % [paid, sold])
		check(cafe.lively.patience(v) > 1.5 and cafe.lively.patience({}) == 1.0, "and is patient longer")
		v.wait = CafeGuests.PATIENT[0] + 10.0
		v.phase = "waiting"
		await wait(0.6)
		check(int(v.mood) == 0, "no yawn when others would")
	var w := await _seat(func(o: Dictionary) -> bool: return Popcorn.wants(o), 90.0, p.pos)
	p.data.pop.bags = 0
	if not w.is_empty():
		var before := int(rec.today["in"])
		check(cafe.lively.popcorn.by_hand(1, w).is_empty() and int(rec.today["in"]) == before + 5 and not cafe.lively.popcorn.by_hand(1, w).is_empty(), "a bag from your paws brings $5, once")
	check(Works.accepts(p, "sweetcorn") == 3 and Works.accepts(p, "potato") == 0 and Works.put(p, "sweetcorn", 5) == 3, "a basket line may bring corn, as much as fits")


func _neon() -> void:
	await _room(0.4)
	var p := _p("neon")
	check(p.parts.hung and not _p("neon2").parts.hung, "one hangs on the wall, one stands on its feet")
	check(not NeonSign.evening() and not p.data.get("lit", false), "dark by day")
	var dots := NeonSign.blank()
	NeonSign.line(dots, Vector2i(2, 2), Vector2i(15, 9), 3)
	check(NeonSign.fits(dots) and NeonSign.dot(dots, 2, 2) == 3 and NeonSign.dot(dots, 15, 9) == 3 and dots.size() == 132, "a drawing is %d bytes" % dots.size())
	_paws()
	await _aim(p, 1.4)
	check(_prompt().contains("dusk"), "it says when it goes on (%s)" % _prompt())
	await tap("reel")
	await wait(0.4)
	var panels: Panels = main.hud.panels
	check(panels.kind == NeonPage.KIND, "a click opens the board to draw on")
	var board: Control = panels.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c is NeonPage.Board)[0]
	for row: Array in [[Vector2(100, 100), true], [Vector2(300, 100), true], [Vector2(300, 200), false]]:
		var move := InputEventMouseMotion.new()
		move.position = row[0]
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = row[0]
		click.pressed = row[1]
		board._gui_input(click if row[0].x < 200 else move)
	check(not NeonSign.empty(NeonPage._dots) and NeonSign.dot(NeonPage._dots, 8, 3) == 1, "a line drawn with the mouse")
	var drawn := NeonPage._dots.duplicate()
	var done: Button = panels.find_children("*", "Button", true, false).filter(func(c: Button) -> bool: return c.text == "Light it")[0]
	done.pressed.emit()
	await wait(0.4)
	check(p.data.get("neon") == drawn and p.data.by == Cafe.my_key() and p.parts.dots == drawn, "and it's on the sign")
	Clock.now = Clock.DAY * 7.55
	check(await until(func() -> bool: return p.data.get("lit", false), 4.0), "at dusk it goes on")
	var seen: Array = range(12).map(func(i: int) -> float: return NeonSign.strength(i * 0.1))
	check(seen.min() < 0.2 and seen.max() > 0.9 and NeonSign.strength(1.5) > 0.9, "with a flicker first")
	Settings.now.flashes = false
	check(range(20).all(func(i: int) -> bool: return NeonSign.strength(i * 0.1) >= NeonSign.strength(maxf(0.0, i - 1) * 0.1)), "without one for whoever turned blinking off")
	Settings.now.flashes = true
	var s := cafe.site(at.sign)
	check(cafe.lively.pull(s) < 0.95, "guests come a bit sooner by its light")
	for choice: Array in [[0, false], [1, true], [2, true]]:
		Settings.now.labels = choice[0]
		check((NeonSign.shown(p) == drawn) == choice[1], "Labels at %d: my own drawing is %s" % [choice[0], "there" if choice[1] else "a plain fish"])
	p.data.by = "somebody else"
	Settings.now.labels = 1
	check(NeonSign.shown(p) == NeonSign.fish(), "somebody else's is a fish for whoever wants only their own")
	Settings.now.labels = 2
	check(NeonSign.shown(p) == drawn, "and theirs for everybody else")
	_paws()
	await _use(p, "", "interact", 1.4)
	await wait(0.6)
	check(not p.data.get("lit", false) and p.data.off, "E turns it off")
	_p("neon2").data.off = true
	await wait(0.7)
	check(cafe.lively.pull(s) == 1.0, "and then it brings nobody")
	await _use(p, "", "interact", 1.4)
	_drain()
	b.power.invalidate()
	await wait(3.0)
	check(not p.data.get("lit", false), "no sparks, no light")


## Every action with the key the line names, in both sets, whatever is in the paws.
func _said() -> void:
	await _room(0.4)
	Ideas.bought[LivelyData.LIVELY] = true
	var was: String = Settings.now.key_set
	var juke := _p("jukebox")
	var neon := _p("neon")
	juke.parts["next"] = Clock.now + 1000.0
	for keys: String in ["classic", "block"]:
		Settings.put("key_set", keys)
		for item: String in ["", "rod", "tomato"]:
			var with := "%s keys, %s in the paws" % [keys, item if item else "nothing"]
			if item == "rod":
				me().hold("rod")
			else:
				_paws(item)
			await _aim(juke, 0.8)
			var jb := cafe.lively.jukebox
			var first := jb.pick
			check(await tap_said("Another song") and jb.pick != first, "%s: another song" % with)
			check(await tap_said("Play ") and await until(func() -> bool: return Jukebox.playing(juke), 2.0), "%s: it plays" % with)
			await wait(0.3)
			check(await tap_said("Stop it") and await until(func() -> bool: return not Jukebox.playing(juke), 2.0), "%s: it stops" % with)
			await _aim(neon, 1.4)
			check(await tap_said("Turn it off") and await until(func() -> bool: return neon.data.get("off", false), 2.0), "%s: the sign is off" % with)
			await wait(0.3)
			check(await tap_said("Turn it on") and await until(func() -> bool: return not neon.data.get("off", false), 2.0), "%s: and on" % with)
			await wait(0.3)
			check(await tap_said("Draw it") and await until(func() -> bool: return main.hud.panels.kind == NeonPage.KIND, 2.0), "%s: and drawn" % with)
			main.hud.panels.close()
			await wait(0.3)
	check(me().angler.state == Angler.State.IDLE and Save.count("tomato") > 0, "no click casts or eats on the way")
	Settings.put("key_set", was)


func _juke() -> void:
	await _room(0.45, LivelyData.MACHINES, ["crab_cakes"], true)
	var p := _p("jukebox")
	var band := world.play.band
	var jb := cafe.lively.jukebox
	p.parts["next"] = Clock.now + 100.0
	_paws()
	await _aim(p, 0.8)
	check(_prompt().contains("LMB  Play “"), "one click plays a song (%s)" % _prompt())
	jb.pick = 3
	await wait(0.1)
	await tap("reel")
	await wait(0.4)
	check(Jukebox.playing(p) and int(Jukebox.state(p).song) == 3 and band.on.size() == 4, "Barefoot, with four instruments")
	check(band.on.values().all(func(it: Band.Player_) -> bool: return it.song == 3 and it.since == float(p.data.juke.since) and band.where(it).distance_to(p.pos) < 1.0), "all in one bar, all out of the jukebox")
	await wait(0.6)
	check(band.near and world.together.gifts.record_near == false, "records and the world's own music wait")
	check(band.on.values().all(func(it: Band.Player_) -> bool: return it.key < -1000), "nobody of them is a player")
	# Somebody plays along.
	Save.give({PlayThings.FLUTE: 1})
	me().hold_item(PlayThings.FLUTE)
	me().teleport(Vector3(4.0, 1.35, -41.2))
	face(Vector3(4.0, 3.0, -39.0))
	await wait(0.2)
	press("reel")
	await wait(0.8)
	var mine: Band.Player_ = band.on.get(1)
	check(mine != null and mine.song == 3 and mine.since == float(p.data.juke.since), "a flute falls into the same song")
	await tap("pick_piece")
	await wait(1.0)
	check(mine != null and band.on.get(1) != null and int(p.data.juke.song) == band.on[1].song and band.on[1].song != 3, "and takes it along to the next")
	press("reel", false)
	await wait(0.6)
	await _use(p, "", "interact", 0.8)
	await wait(0.4)
	check(not Jukebox.playing(p) and band.on.is_empty(), "E stops it (%s)" % [band.on.keys()])
	# Never over somebody who plays.
	band._plays.rpc(1, PlayThings.FLUTE, 0, Clock.now, -1)
	me().hold_item(PlayThings.FLUTE)
	await wait(0.1)
	check(jb.choose(p, 2) == "Somebody is playing already", "it doesn't start over a flute")
	band._stops.rpc(1)
	check(jb.choose(p, 99) == "-" and jb.choose(p, NAN) == "-" and jb.choose(p, "x") == "-", "only songs there are")
	# A coin, and dancing.
	me().teleport(Vector3(13.0, 1.35, -43.4))
	var v := await _seat(func(o: Dictionary) -> bool: return o.phase == "waiting" and o.plan.has("rest") and cafe.guests.head_of(o).distance_to(p.pos) < Jukebox.DANCES, 120.0, p.pos, Jukebox.DANCES)
	check(not v.is_empty(), "a guest waits near it")
	var rec: Dictionary = cafe.places[at.sign]
	var had := int(rec.today["in"])
	p.parts["next"] = Clock.now
	check(await until(func() -> bool: return Jukebox.playing(p), 8.0) and int(rec.today["in"]) - had in [1, 2], "a guest puts a coin in and a song plays ($%d)" % (int(rec.today["in"]) - had))
	await wait(0.4)
	check(cafe.lively.hearts(v) > 0.0 and cafe.lively.hearts({"plan": NeighbourPose.still(Vector3(60, 0, 60), "wait"), "id": -5, "place": 0}) == 0.0, "music with dinner makes it a bit nicer")
	me().teleport(Vector3(4.4, 1.35, -41.4))
	world.together.gestures.ask(Gestures.DANCE)
	await wait(3.2)
	print("NOTE dancing %d, of %s" % [jb.dancing(), cafe.visits.values().map(func(o: Dictionary) -> String: return o.phase)])
	check(jb.dancing() >= 1, "when a player dances they get up and join in (%d)" % jb.dancing())
	if jb._dancers.has(v.id):
		var spot: Vector3 = jb._dancers[v.id].spot
		check(cafe.guests.head_of(v).slide(Vector3.UP).distance_to(spot.slide(Vector3.UP)) < 0.3 and not cafe.view._body(v).critter.sitting, "on their feet beside the chair, and that's where one looks at them")
	await tap("forward")
	await wait(0.2)
	v.plate = CafeMenu.sample("crab_cakes", 3)
	cafe.guests.serve(v, v.plate, Cafe.my_key(), Cafe.my_key(), "")
	await wait(1.5)
	check(not jb._dancers.has(v.id) and cafe.view._body(v).critter.sitting, "and sit down when the plate is there")
	_drain()
	check(await until(func() -> bool: return not Jukebox.playing(p), 6.0), "without sparks the song ends")
	check(jb.choose(p, 1).contains("sparks"), "and it says why")


func _wash() -> void:
	await _room(0.3, LivelyData.MACHINES, ["crab_cakes", "tide_skewers"], true)
	var p := _p("washer")
	var washer := cafe.lively.washer
	check(washer.working(at.sign) == p, "the restaurant has a dishwasher")
	# Three plates on one table.
	var s := cafe.site(at.sign)
	var keys: Array = s.places.filter(func(row: Dictionary) -> bool: return row.table == at.round)
	for i in 3:
		cafe.left[900 + i] = {"id": 900 + i, "place": at.sign, "key": keys[i].key, "table": at.round, "at": keys[i].plate, "t": 5.0, "who": "minnow", "plate": "", "pay": 20, "tip": 3, "by": "", "server": "", "gift": ""}
		cafe._left.rpc(900 + i, cafe.left[900 + i])
	_paws()
	me().teleport(Vector3(12.2, 1.35, -41.6))
	face(keys[0].plate)
	for row: Dictionary in keys:
		if row.plate.distance_to(me().eye()) < 3.0:
			face(row.plate)
			await wait(0.25)
			if _prompt().contains("table"):
				break
	check(_prompt().contains("whole table"), "one press for the whole table, without a cloth (%s)" % _prompt())
	await tap("interact")
	await wait(0.4)
	check(cafe.left.is_empty() and washer.mine() == 3, "three plates in the paws, and the table is free (%d)" % washer.mine())
	await _aim(p, 0.6)
	check(_prompt().contains("Put in 3 plates"), "they go in the dishwasher (%s)" % _prompt())
	await tap("reel")
	await wait(0.4)
	check(washer.mine() == 0 and Washer.has(p, "dirty") == 3, "all of them")
	check(await until(func() -> bool: return Washer.state(p).get("on", false), 9.0), "it starts by itself")
	check(await until(func() -> bool: return Washer.has(p, "clean") == 3, 20.0) and Washer.has(p, "inside") == 0, "and is done after a while: three clean plates")
	check(cafe.hands.tray_room() == 4 and washer.spend(at.sign) and Washer.has(p, "clean") == 2, "with a clean plate one more fits on a tray")
	p.data.dish = {"dirty": 0, "inside": 0, "clean": 0}
	check(cafe.hands.tray_room() == 3, "and without one it's three as always")
	_drain()
	b.power.invalidate()
	await wait(3.0)
	check(washer.working(at.sign) == null, "without sparks clearing is what it was")
	cafe.left[950] = {"id": 950, "place": at.sign, "key": keys[0].key, "table": at.round, "at": keys[0].plate, "t": 5.0, "who": "minnow", "plate": "", "pay": 20, "tip": 3, "by": "", "server": "", "gift": ""}
	cafe._do(1, me(), at.sign, "clear", {"left": 950})
	await wait(0.2)
	check(washer.mine() == 0, "and no plates in the paws")


func _fridge() -> void:
	await _room()
	var p := _p("fridge")
	check(await until(func() -> bool: return p.data.get("chill", false), 3.0), "cold on sparks")
	check(Base.room_in(p) == 72 and Base.room_in(_p("pass_")) == 24, "three times an icebox")
	var many := {"stone": 1000, "wood": 200}
	p.data.items = Base.store_put({}, many, Base.room_in(p))
	check(p.data.items.size() == 2 and Base.store_put(p.data.items, {"copper": 20 * 13}, Base.room_in(p)).is_empty(), "what's over 72 stacks doesn't go in")
	p.data.items = {}
	Save.give({"crab": 7})
	b.ask(p.id, "put", {"paid": {"crab": 5}})
	Save.take({"crab": 5})
	await wait(0.3)
	check(int(p.data.items.get("crab", 0)) == 5, "a chest like any other")
	var s := cafe.site(at.sign)
	check(StockNeeds.larder(s, "potato") == p and StockNeeds.fish_box(s) == p and StockNeeds.stock(s).get("crab", 0) == 5, "the kitchen knows it as its icebox")
	_paws()
	await _aim(p, 1.1)
	check(_prompt().contains("Big fridge") and _prompt().contains("1/72"), "it says how full it is (%s)" % _prompt())
	await tap("interact")
	await wait(0.4)
	check(main.hud.panels.kind == "chest" and main.hud.panels._pw.store_room() == 72, "72 places in its window")
	main.hud.panels.close()
	check(BigFridge.show_list({"crab": 5, "egg": 1}).size() == 6 and BigFridge.show_list({"crab": 500}).size() == 5 and p.parts.food.get_child_count() == 5, "and all of it stands on the shelves")
	_drain()
	check(await until(func() -> bool: return not p.data.get("chill", false), 5.0), "without sparks it's a cupboard")
	await _aim(p, 1.1)
	check(_prompt().contains("cupboard") and int(p.data.items.crab) == 5, "it says so, and nothing is lost (%s)" % _prompt())


## Fish somebody caught counts a day longer, as many as lie in the fridge, and only once.
func _fresh() -> void:
	await _room(0.5)
	var p := _p("fridge")
	await until(func() -> bool: return p.data.get("chill", false), 3.0)
	p.data.items = {"chopped_sprat": 3}
	var sprat := FishDB.ids().find("sprat")
	for i in 5:
		cafe.caught.landed(1, sprat)
	cafe.caught.tick()
	check(cafe.caught.caught.get("sprat", []).size() == 5, "five sprats caught today")
	Clock.now += Clock.DAY * 0.6
	cafe.caught.tick()
	var kept: Array = cafe.caught.caught.get("sprat", [])
	check(kept.size() == 3 and CafeFresh.words(kept[0]).contains("yesterday"), "three lay in the fridge and count the next day too (%d, %s)" % [kept.size(), CafeFresh.words(kept[0]) if not kept.is_empty() else ""])
	Clock.now += Clock.DAY
	cafe.caught.tick()
	check(not cafe.caught.caught.has("sprat"), "but not for ever")
	for i in 2:
		cafe.caught.landed(1, sprat)
	p.data.chill = false
	_drain()
	Clock.now += Clock.DAY
	cafe.caught.tick()
	check(not cafe.caught.caught.has("sprat"), "and not in a warm one")


func _saved() -> void:
	await _room(0.55, LivelyData.MACHINES, ["crab_cakes"], true)
	await until(func() -> bool: return SushiTrain.runs(_p("train")), 4.0)
	_p("train").data.ride = [{"item": CafeMenu.sample("crab_cakes", 2), "by": "x", "name": "", "trim": "", "at": Clock.now}, {}, {}]
	_p("popcorn").data.pop = {"corn": 1, "bags": 4, "t": 3.0, "at": Clock.now, "on": false, "by": "x"}
	cafe.lively.jukebox.start(_p("jukebox"), 1)
	_p("washer").data.dish = {"dirty": 0, "inside": 4, "clean": 2, "t": 5.0, "at": Clock.now, "on": false}
	var dots := NeonSign.blank()
	NeonSign.line(dots, Vector2i(1, 1), Vector2i(9, 9), 5)
	_p("neon").data.neon = dots
	_p("fridge").data.items = {"crab": 3}
	await wait(1.6)
	var rows: Array = bytes_to_var(var_to_bytes(b.save_state()))
	var was := [SushiTrain.run_time(_p("train")), Popcorn.age(_p("popcorn")), Washer.age(_p("washer"))]
	b.load_state(rows)
	await wait(0.1)
	check(CafeBelt.full(SushiTrain.ride(_p("train"))[0]) and absf(SushiTrain.run_time(_p("train")) - was[0]) < 0.4, "after loading the train is where it was, with its plate")
	check(absf(Popcorn.age(_p("popcorn")) - was[1]) < 0.4 and Popcorn.bags(_p("popcorn")) == 4, "the corn pops on (%.1f)" % was[1])
	check(Jukebox.playing(_p("jukebox")) and _p("neon").data.neon == dots and int(_p("fridge").data.items.crab) == 3, "the song, the drawing and the food too")
	check(absf(Washer.age(_p("washer")) - was[2]) < 0.4 and Washer.has(_p("washer"), "clean") == 2, "and the plates turn on")
	b.kitchen.shift_times(b.save_state(), 1000.0)
	Clock.now += 1000.0
	check(absf(SushiTrain.run_time(_p("train")) - was[0]) < 0.6 and Jukebox.playing(_p("jukebox")) and absf(Popcorn.age(_p("popcorn")) - was[1]) < 0.6, "a new length of the day moves their times along")


## Words no honest game sends.
func _bad() -> void:
	await _room(0.3)
	var lively := cafe.lively
	var p := _p("neon")
	me().teleport(p.pos + Vector3(1.4, 0.1, 0))
	await wait(0.3)
	for data: Variant in [null, 5, NAN, "x".repeat(4000), PackedByteArray([1, 2, 3]), [], {"a": 1}, _bytes(0x77), _bytes(0xff)]:
		lively.ask(p.id, "neon", data)
		await wait(0.15)
	check(not p.data.has("neon"), "nothing but a drawing gets on a sign")
	lively.ask(p.id, "neon", NeonSign.blank())
	await wait(0.2)
	check(not p.data.has("neon"), "and no empty one")
	for row: Array in [[p.id, "song", 2], [p.id, "crank", null], [p.id, "wash", null], [at.fridge, "switch", null], [-5, "switch", null], [999999, "neon", null], [p.id, "nonsense", null], [at.sign, "switch", null]]:
		lively.ask(row[0], row[1], row[2])
		await wait(0.15)
	check(not _p("fridge").data.has("off") and not _p("sign").data.has("off") and not p.data.has("juke"), "every word only where it belongs")
	me().teleport(Vector3(13.0, 1.35, -39.0))
	await wait(0.3)
	lively.ask(p.id, "switch")
	await wait(0.2)
	check(not p.data.get("off", false), "and not from the other end of the room")
	var reply := {}
	for row: Array in [["serve", "wagon", "stone", 0], ["serve", "wagon", "crystal", 7], ["take", "wagon", "crystal", -1], ["take", "corn", "crystal", 0], ["serve", "corn", "potato", 0], ["take", "corn", "popcorn", 0]]:
		var q := _p("train") if row[1] == "wagon" else _p("popcorn")
		me().held_item = row[2]
		var why := lively.apply(1, q, row[0], row[1], row[2], row[3], reply)
		check(not why.is_empty() and not reply.has("give"), "%s: %s" % [row, why])
	check(not lively.near(1, _p("train"), "wagon", 99) and not lively.near(1, _p("pass_"), "corn", 0) and not lively.near(77, _p("popcorn"), "corn", 0), "no wagon that isn't there, no other piece, nobody who isn't here")


func _bytes(fill: int) -> PackedByteArray:
	var out := NeonSign.blank()
	out.fill(fill)
	return out


# ------------------------------------------------------------------ people who work here

func _move_in(n: int) -> int:
	var nb := world.neighbours
	var mat: int = at.homes[n].mat
	nb.rooms.index()
	var who: String = nb.offers(mat)[0]
	nb._arrive(mat, who, nb.rooms.inspect(b.pieces[mat], true))
	var record: Dictionary = nb.homes[mat]
	record.phase = "seat"
	record.plan = NeighbourPose.still(b.pieces[mat].pos + Vector3(0.4, 0, 0), NeighbourPose.WAIT)
	nb.publish(mat)
	return mat


func _hire(home: int, tool: String) -> void:
	var job: String = CafeStaff.JOBS[tool]
	cafe.places[at.sign].staff[home] = {"who": world.neighbours.homes[home].who, "job": job, "tool": tool, "xp": {job: 30}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}


func _crew() -> void:
	await _room(0.2, [LivelyData.WASHER, LivelyData.FRIDGE], ["crab_cakes", "tide_skewers"], true)
	_hire(_move_in(0), CafeData.TRAY)
	var p := _p("washer")
	var rec: Dictionary = cafe.places[at.sign]
	var seen := {"two": false, "pile": 0, "loaded": 0}
	me().teleport(Vector3(0, 1.35, -30))
	await until(func() -> bool:
		rec.wait = minf(rec.wait, 2.0)
		for dish: String in ["crab_cakes", "tide_skewers"]:
			if CafePass.count(_p("pass_"), dish) < 3:
				CafePass.put(_p("pass_"), CafeMenu.sample(dish, 2), -1, "x", "Hazel")
		for c: Dictionary in cafe.staff.crew.values():
			seen.two = seen.two or c.has("more")
			seen.pile = maxi(seen.pile, int(c.get("pile", 0)))
		seen.loaded = maxi(seen.loaded, Washer.has(p, "dirty") + Washer.has(p, "inside") + Washer.has(p, "clean"))
		return seen.two and seen.pile >= 2 and seen.loaded >= 3, 300.0)
	print("NOTE crew %s, %s" % [seen, cafe.staff.crew.values().map(func(c: Dictionary) -> String: return "%s %s" % [c.job, c.step])])
	check(seen.pile >= 2 and seen.loaded >= 3, "whoever serves clears tables on the way, several on one round (%d)" % seen.pile)
	check(seen.two, "and takes a second dish along on a clean plate")
	check(int(rec.today.guests) >= 3 and int(rec.today["in"]) > 0, "and people are fed (%d)" % rec.today.guests)


# ------------------------------------------------------------------ measuring

## A whole day of a five shell place, for the table in the docs: without, with the lights and music,
## with the dishwasher and the fridge. One pair of paws at the tables with every plate handed to it,
## then the same with a cook and somebody who serves, and a cook with only the train to carry.
func _econ() -> void:
	var a := [LivelyData.STATION, LivelyData.POPCORN, LivelyData.NEON, LivelyData.JUKEBOX]
	var easy := [LivelyData.WASHER, LivelyData.FRIDGE]
	for plan: Array in [["paws none", [], false], ["paws A", a, false], ["paws B", easy, false], ["crew none", [], true], ["crew A", a, true], ["crew B", easy, true], ["cook A", a, true]]:
		if not OS.get_environment("ECON").is_empty() and OS.get_environment("ECON") != plan[0]:
			continue
		var number := int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 5
		seed(number)
		await _room(0.06, plan[1], ["salt_sprat", "crab_cakes", "tide_skewers", "grump_hash"] if not plan[2] else ["crab_cakes", "garden_soup", "tide_skewers"], true)
		cafe.guests._rng.seed = number
		var rec: Dictionary = cafe.places[at.sign]
		var paws: bool = not plan[2]
		if plan[2]:
			_hire(_move_in(0), Cookbook.PREP_PAN)
			if plan[0].begins_with("crew"):
				_hire(_move_in(1), CafeData.TRAY)
			var store := _p("fridge") if at.has("fridge") else _p("icebox")
			store.data.items = {"crab": 90, "egg": 90, "pea": 90, "carrot": 90, "shrimp": 90, "tomato": 90, "wood": 90}
			var isle: IsleSite = world.isles.sites.values()[0]
			me().teleport(isle.home + Vector3(3, 1.0, 3) if plan[0].begins_with("cook") else Vector3(0, 1.35, -30))      # away, or by the pier where guests like to see you
		else:
			me().teleport(Vector3(12.6, 1.35, -43.4))
			# Eight sprats a day are caught, half of them after the last boat was fed the day before.
			var sprat := FishDB.ids().find("sprat")
			for i in 6:
				cafe.caught.landed(1, sprat)
			if LivelyData.FRIDGE in plan[1]:
				_p("fridge").data.items = {"chopped_sprat": 6}
				await until(func() -> bool: return _p("fridge").data.get("chill", false), 3.0)
				for i in 6:                    # yesterday's, that lay cold
					cafe.caught.caught.get_or_add("sprat", []).append(["Hazel", Clock.day(), false, true])
		await wait(2.0)
		for key: String in ["train", "popcorn", "jukebox", "washer", "fridge"]:
			if at.has(key) and not Lively.why(b.power, _p(key)).is_empty():
				check(false, "%s has its sparks (%s)" % [key, Lively.why(b.power, _p(key))])
		var sum := {"worth": 0, "corn": 0, "seen": {}, "train": 0, "coins": 0, "song": 0.0}
		await until(func() -> bool:
			_p("jar").data.sparks = 3000.0
			if at.has("popcorn") and Popcorn.cobs(_p("popcorn")) == 0 and Popcorn.bags(_p("popcorn")) < 6:
				_p("popcorn").data["pop"] = {"corn": 2, "bags": Popcorn.bags(_p("popcorn")), "by": Cafe.my_key()}
				sum.worth += 2 * 5
			if at.has("jukebox") and float(_p("jukebox").data.get("juke", {}).get("since", 0.0)) != sum.song:
				sum.song = float(_p("jukebox").data.juke.since)
				sum.coins += 1
			for v: Dictionary in cafe.visits.values():
				if v.has("corn") and not sum.seen.has(v.id):
					sum.seen[v.id] = true
					sum.corn += 1
				if v.get("server", "") == SushiTrain.BY and not v.has("counted"):
					v["counted"] = true
					sum.train += 1
				if paws and v.phase == "waiting" and v.wait > 14.0:
					sum.worth += CafeMenu.worth(v.dish)
					cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
			if paws:
				for id: int in cafe.left.keys():
					if cafe.left[id].t > 6.0:
						cafe.settle(id)
			return Clock.now > Clock.DAY * 7.83, 900.0)
		var t: Dictionary = rec.last if not rec.last.is_empty() and int(rec.today.guests) == 0 else rec.today
		var all := int(t["in"]) + int(t.tips)
		print("NOTE  ECON %d %s: %d guests, $%d in, $%d tips, $%d wages, %d bags, %d songs, %d by train. $%.0f a minute, $%.0f after wages, $%.1f a guest" % [number, plan[0], t.guests, t["in"], t.tips, t.wages, sum.corn, sum.coins, sum.train, all / 14.0, (all - int(t.wages)) / 14.0, float(all) / maxi(1, int(t.guests))])


# ------------------------------------------------------------------ together

func _host() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	check(Net.host({"port": coop_port(24590), "keep_packs": "server"}).is_empty(), "host opened")
	Controls.set_menu_open(false)
	await wait(0.4)
	await _room(0.55, LivelyData.MACHINES, ["crab_cakes", "tide_skewers"], true)
	cafe.places[at.sign].wait = 9999.0
	var p := _p("train")
	p.data.ride = [{"item": CafeMenu.sample("crab_cakes", 3), "by": "x", "name": "", "trim": "", "at": Clock.now}, {}, {}]
	b._tell(p)
	_p("popcorn").data.pop = {"corn": 1, "bags": 3, "t": 0.0, "at": Clock.now, "on": false, "by": "x"}
	b._tell(_p("popcorn"))
	var dots := NeonSign.blank()
	NeonSign.line(dots, Vector2i(1, 1), Vector2i(12, 9), 4)
	_p("neon").data.neon = dots
	_p("neon").data.by = Cafe.my_key()
	b._tell(_p("neon"))
	await until(func() -> bool: return SushiTrain.runs(p) and _p("neon").data.get("lit", false), 5.0)
	cafe.lively.jukebox.start(_p("jukebox"), 1)
	b._tell(_p("jukebox"))
	_write("ready", JSON.stringify(at))
	check(await until(func() -> bool: return multiplayer.get_peers().size() == 1, 60.0), "a friend comes")
	show_home()
	await _read("saw", 60.0)
	for i in 6:
		var words := "%f %f" % [Clock.now, cafe.lively.train.now(p).s]
		_write("where%d" % i, words)
		await wait(0.5)
	check(await until(func() -> bool: return not SushiTrain.loaded(p), 40.0), "the friend took the plate off the wagon")
	check(await until(func() -> bool: return SushiTrain.loaded(p), 30.0), "and put one on")
	check(await until(func() -> bool: return Popcorn.bags(_p("popcorn")) < 3 or Popcorn.cobs(_p("popcorn")) == 0 and Popcorn.bags(_p("popcorn")) == 5, 40.0), "they filled a bag")
	check(await until(func() -> bool: return int(Jukebox.state(_p("jukebox")).get("song", -1)) == 4, 40.0), "and chose a song")
	check(await until(func() -> bool: return _p("neon2").data.has("neon"), 40.0) and _p("neon2").data.by != Cafe.my_key(), "and drew a sign of their own")
	_write("drawn", (_p("neon2").data.get("neon", PackedByteArray()) as PackedByteArray).hex_encode())
	# A table to clear.
	var s := cafe.site(at.sign)
	var row: Dictionary = s.places.filter(func(r: Dictionary) -> bool: return r.table == at.round)[0]
	cafe.left[900] = {"id": 900, "place": at.sign, "key": row.key, "table": at.round, "at": row.plate, "t": 5.0, "who": "minnow", "plate": "", "pay": 20, "tip": 3, "by": "", "server": "", "gift": ""}
	cafe._left.rpc(900, cafe.left[900])
	_write("table", "%f %f %f" % [row.plate.x, row.plate.y, row.plate.z])
	check(await until(func() -> bool: return cafe.lively.washer.carried.values().any(func(r: Array) -> bool: return r[0] == 1), 40.0), "they carry the plate")
	check(await until(func() -> bool: return Washer.has(_p("washer"), "dirty") + Washer.has(_p("washer"), "inside") == 1 and cafe.lively.washer.carried.is_empty(), 40.0), "and it's in the dishwasher")
	var had := str(_p("neon").data.neon)
	await _read("bad", 60.0)
	check(str(_p("neon").data.neon) == had and not _p("fridge").data.has("off") and int(_p("popcorn").data.pop.bags) >= 0, "nothing came of the words a cheater sends")
	_write("end")
	await until(func() -> bool: return multiplayer.get_peers().is_empty(), 30.0)


func _guest() -> void:
	at = JSON.parse_string(await _read("ready", 60.0))
	at.erase("homes")
	for key: String in at:
		at[key] = int(at[key])
	Net.join("127.0.0.1:%d" % coop_port(24590))
	check(await until(func() -> bool: return Net.active and me() != null and b.pieces.has(at.jar) and b.kitchen._next > 0, 60.0), "in their restaurant")
	Controls.set_menu_open(false)
	await wait(1.5)
	var p := _p("train")
	var train := cafe.lively.train
	check(SushiTrain.runs(p) and CafeBelt.full(SushiTrain.ride(p)[0]) and train.way(p).track.loop, "late, and the train runs with its plate")
	check(_p("neon").data.get("lit", false) and not NeonSign.empty(NeonSign.shown(_p("neon"))) and NeonSign.shown(_p("neon")) != NeonSign.fish(), "their drawing glows")
	var parts: Array = world.play.band.on.values().filter(func(it: Band.Player_) -> bool: return Jukebox.is_key(it.key))
	check(Jukebox.playing(_p("jukebox")) and parts.size() == 3 and parts.all(func(it: Band.Player_) -> bool: return it.song == 1), "and I hear the song that's on (%s)" % [world.play.band.on.keys()])
	_write("saw")
	var off := 0.0
	for i in 6:
		var words := (await _read("where%d" % i, 20.0)).split(" ")
		var row := train.way(p)
		var t := SushiTrain.run_time(p) + words[0].to_float() - Clock.now
		var gap := absf(train.place(row, t).s - words[1].to_float())
		off = maxf(off, minf(gap, absf(row.track.length - gap)))
	check(off < 0.06, "it's at the same place on both screens (%.3f m)" % off)
	# The plate on the wagon.
	_paws()
	var got := await until(func() -> bool:
		if not SushiTrain.loaded(p):
			return Save.count(CafeMenu.sample("crab_cakes", 3)) > 0
		var wagon := train.wagon_at(p, 0).origin
		var away := (wagon - Vector3(8.25, wagon.y, -43.5)).slide(Vector3.UP).normalized()
		if Engine.get_physics_frames() % 40 == 0 and me().global_position.distance_to(wagon) > 2.0:
			me().teleport(Vector3(wagon.x, 1.35, wagon.z) + away * 1.35 + (train.way(p).track.at(train.now(p).s + 0.4).origin - train.way(p).track.at(train.now(p).s).origin))
		face(wagon)
		if Engine.get_physics_frames() % 25 == 0 and _prompt().begins_with("E  Take"):
			tap("interact")
		return false, 35.0)
	check(got, "a plate off a moving wagon (%s)" % _prompt())
	me().hold_item(CafeMenu.sample("crab_cakes", 3))
	me().teleport(Vector3(8.0, 1.35, -40.6))
	face(Vector3(8.0, 2.1, -42.0))
	var put := await until(func() -> bool:
		if Engine.get_physics_frames() % 25 == 0 and _prompt().contains("on a wagon"):
			tap("reel")
		return SushiTrain.loaded(p), 25.0)
	check(put, "and one on again (%s)" % _prompt())
	_paws()
	await _use(_p("popcorn"), "", "interact" if Popcorn.ready(_p("popcorn")) else "reel", 1.0)
	check(await until(func() -> bool: return Save.count("popcorn") == 1, 6.0), "a bag of popcorn (%s)" % _prompt())
	cafe.lively.jukebox.pick = 4
	_paws()
	await _use(_p("jukebox"), "", "reel", 0.8)
	check(await until(func() -> bool: return int(Jukebox.state(_p("jukebox")).song) == 4, 6.0), "my song")
	await wait(0.4)
	var mine := NeonSign.blank()
	NeonSign.line(mine, Vector2i(3, 3), Vector2i(18, 3), 2)
	await _aim(_p("neon2"), 1.4)
	cafe.lively.ask(at.neon2, "neon", mine)
	check((await _read("drawn", 40.0)) == mine.hex_encode() and await until(func() -> bool: return _p("neon2").data.get("neon") == mine, 5.0), "my drawing is the same on both screens")
	var words := (await _read("table", 40.0)).split(" ")
	var plate := Vector3(words[0].to_float(), words[1].to_float(), words[2].to_float())
	_paws()
	me().teleport(Vector3(plate.x, 1.35, plate.z) + (plate - _p("round").pos).slide(Vector3.UP).normalized().rotated(Vector3.UP, 0.7) * 1.5)
	face(plate)
	await wait(0.5)
	face(plate)
	await wait(0.1)
	check(_prompt().contains("whole table"), "their table (%s)" % _prompt())
	await tap("interact")
	check(await until(func() -> bool: return cafe.lively.washer.mine() == 1, 6.0), "the plate is in my paws")
	await _use(_p("washer"), "", "reel", 0.6)
	check(await until(func() -> bool: return cafe.lively.washer.mine() == 0, 6.0), "and in the dishwasher")
	# What a cheater sends.
	var lively := cafe.lively
	me().teleport(_p("neon").pos + Vector3(1.3, 0.1, 0.4))
	await wait(0.5)
	for row: Array in [[at.neon, "neon", _bytes(0xff)], [at.neon, "neon", "x".repeat(9000)], [at.fridge, "switch", null], [at.popcorn, "crank", INF], [at.jukebox, "song", -3], [-1, "wash", null], [at.neon, "nonsensical", null]]:
		lively.ask(row[0], row[1], row[2])
		await wait(0.2)
	b.kitchen._exchange.rpc_id(1, at.popcorn, "take", "corn", "crystal", -1, b.kitchen._next, "f".repeat(24), {})
	await wait(0.6)
	check(Save.count("crystal") == 0, "nothing out of nothing")
	_write("bad")
	await _read("end", 30.0)
