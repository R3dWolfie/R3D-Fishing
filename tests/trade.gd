extends Bot
## tools/test.sh trade [--part=name]: goods made by paw, the label, letters that order things, the company
## growing. Alone with real keys, part by part; with --coop a host and a guest at one pot.

const PORT := 24981
const PARTS := ["works", "ids", "jam", "pickles", "candles", "label", "round", "grows", "letters"]

var base: Base
var trade: Trade
var said: Array[String] = []
var _role := ""
var _sync := ""
var _part := ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
		elif arg.begins_with("--part="):
			_part = arg.trim_prefix("--part=")
	await start()
	base = world.base
	trade = world.trade
	base.said.connect(func(words: String) -> void: said.append(words))
	Settings.now.pause = 0
	Save.player_name = "Hazel"
	world.lurker.set_physics_process(false)
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	match _role:
		"host":
			await _host()
		"guest":
			await _guest()
		_:
			Net.play_solo()
			for part: String in PARTS:
				if _part == part or _part.is_empty():
					print("-- ", part)
					await call("_" + part)
			if _part == "money":           # takes long, so only when it's asked for
				await _money()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


# ------------------------------------------------------------------ helpers

## An empty beach with these pieces on it: [kind, data], a few metres apart. The first one's number is 1.
func _beach(kinds: Array, day := 8.0) -> void:
	trade.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * (day + 0.25)
	var rows: Array = []
	for i in kinds.size():
		var at := Vector3(6.0 - 4.5 * i, 0, -20.0)
		at.y = world.terrain.height(at.x, at.z)
		rows.append([i + 1, kinds[i][0], Vector3i.ZERO, 0, at, PI, kinds[i][1] if kinds[i].size() > 1 else {}])
	base.load_state(rows)
	base.kitchen.send_to(1)
	said.clear()
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	await wait(0.3)


func _at(p: Base.Piece, spot: Vector3, from := Vector3(0, 0, 1.35)) -> void:
	var stand := p.node.to_global(Vector3(spot.x, 0, 0) + from)
	stand.y = world.terrain.height(stand.x, stand.z)
	me().teleport(stand + Vector3.UP * 0.05)
	face(p.node.to_global(spot))
	await wait(0.15)
	face(p.node.to_global(spot))
	await wait(0.1)


func _hold(item: String, n: int) -> void:
	Save.give({item: n})
	me().hold_item(item)
	await wait(0.05)


## What the game says right now, one line of it and one of keys. Never more.
func _line() -> String:
	var h := me().hands
	if h.prompt.contains("\n"):
		check(false, "more than one line: " + h.prompt.replace("\n", " / "))
	return "%s | %s" % [h.prompt, h.keys]


## Pushes down whatever sticks out, one after the other.
func _push_all(p: Base.Piece, rest := 0.1, limit := 40.0) -> float:
	var since := Clock.now
	while Clock.now - since < limit and not GoodsWork.work(p).is_empty() and GoodsWork.done(p) < 1.0:
		var up: Array = GoodsWork.work(p).get("up", []).filter(func(one: Array) -> bool: return Clock.now > float(one[1]) + rest and trade.hands.pushed(p.id, int(one[0])) < float(one[1]))
		if up.is_empty():
			await get_tree().physics_frame
			continue
		face(p.node.to_global(Pickles.place(int(up[randi() % up.size()][0])) + Vector3.UP * 0.22))
		await wait(0.12)
		await tap("reel")
	return Clock.now - since


## In, out, and as long as it drips `rest`.
func _dip_all(p: Base.Piece, rest := 1.2, limit := 40.0) -> float:
	var since := Clock.now
	while Clock.now - since < limit and not GoodsWork.work(p).is_empty() and GoodsWork.done(p) < 1.0:
		press("reel")
		await wait(0.35)
		press("reel", false)
		await wait(rest)
	return Clock.now - since


## Moves the mouse in circles with the button down, the way a hand does, until it's done.
func _stir(p: Base.Piece, turns_a_second := 1.1, limit := 40.0) -> float:
	press("reel")
	await wait(TradeHands.TAP + 0.05)
	var a := 0.0
	var left := limit
	var since := Clock.now
	while left > 0.0 and not GoodsWork.work(p).is_empty() and GoodsWork.done(p) < 1.0:
		var dt := get_physics_process_delta_time()
		left -= dt
		a += dt * TAU * turns_a_second
		var want := Vector2.from_angle(a) * 31.0
		var e := InputEventMouseMotion.new()
		e.relative = want - trade.hands._phase
		me()._unhandled_input(e)
		await get_tree().physics_frame
	press("reel", false)
	await wait(0.1)
	return Clock.now - since


# ------------------------------------------------------------------ the common face

func _works() -> void:
	await _beach([[Goods.POT]])
	var pot: Base.Piece = base.pieces[1]
	check(Works.has(pot) and Works.kinds().has(Goods.POT), "the pot has the common face")
	check(Works.accepts(pot, "tomato") == 3 and Works.accepts(pot, "beeswax") == 3 and Works.accepts(pot, "plank") == 0 and Works.accepts(pot, "nonsense") == 0, "an empty pot takes three tomatoes or three beeswax, and no planks")
	check(Works.put(pot, "tomato", 2) == 2 and Works.accepts(pot, "tomato") == 1 and Works.accepts(pot, "cherry") == 0, "with two tomatoes in it takes one more, and no cherry")
	check(Works.put(pot, "tomato", 9) == 1 and Works.accepts(pot, "tomato") == 0, "it never takes more than it holds")
	check(Works.out(pot).is_empty() and Works.take(pot, "tomato", 1) == 0, "nothing comes out before somebody has cooked")
	pot.data.work.done = 0.5
	check(Works.put(pot, "tomato", 1) == 0, "and nothing goes in once somebody has begun")
	pot.data.work.done = 1.0
	check(await until(func() -> bool: return GoodsWork.bare(pot) == 6, 3.0) and Works.out(pot).is_empty(), "what's cooked stands on the steps, six jars, and stays there without a label")
	for i in 6:
		check(GoodsWork.label(pot, i, "").is_empty() or i < 0, "label %d goes on" % (i + 1))
	var jam: String = Works.out(pot).keys()[0]
	check(Works.out(pot) == {jam: 6} and Goods.read(jam).raw == "tomato", "with a label they may go: " + str(Works.out(pot)))
	check(Works.take(pot, jam, 4) == 4 and Works.out(pot) == {jam: 2} and GoodsWork.bench(pot).count(jam) == 2, "four taken, two left, and the steps show it")
	pot.data.out = {}
	await wait(0.7)
	check(GoodsWork.bench(pot).count(jam) == 0, "a basket line that takes straight from `out` clears the steps too")
	Works.join("chest", Works.Face.new())
	var chest := Base.Piece.new()
	chest.kind = "chest"
	chest.data = {"out": {"egg": 3}}
	check(Works.accepts(chest, "egg") == 0 and Works.out(chest) == {"egg": 3} and Works.take(chest, "egg", 5) == 3, "another kind joins with one line, and gives what lies in its `out`")
	Works._faces.erase("chest")
	check(not Works.has(null) and Works.accepts(chest, "egg") == 0 and Works.put(chest, "egg", 1) == 0 and Works.out(chest).is_empty(), "a piece without the face takes and gives nothing")


func _ids() -> void:
	var id := Goods.id("jam", "cherry", 3, "4f9a2c")
	check(id == "goods:jam:3:4f9a2c:cherry" and Goods.read(id) == {"good": "jam", "stars": 3, "company": "4f9a2c", "raw": "cherry"}, "a jar says itself what it is")
	check(Items.name_of(id) == "Cherry jam" and Items.LIST[id].food > 0 and Goods.price_of(id) > Goods.price_of(Goods.id("jam", "cherry", 1)), "it has a name, can be eaten, and stars are worth something")
	for odd: Variant in ["goods:jam:4:0:cherry", "goods:jam:3:XYZ123:cherry", "goods:jam:3:0:plank", "goods:gold:3:0:cherry", "goods:jam:3:0", "goods:jam:3:0:", "goods:candle:3:0:cherry", "goods:jam:3:4F9A2C:cherry", 7, null, "goods:" + "x".repeat(200)]:
		check(Goods.read(odd).is_empty() and not Goods.learn(odd), "not one of ours: " + str(odd).left(40))
	var n := 0
	for kind: String in Goods.MACHINES:
		for raw: String in Items.LIST.keys():
			var good := Goods.made_of(kind, raw)
			if good.is_empty():
				continue
			n += 1
			var one := Goods.id(good, raw, 2, "4f9a2c")
			if not Goods.learn(one) or Items.name_of(one).length() > 30 or one.length() > 64 or Items.mesh_of(one).get_aabb().size.length() < 0.5:
				check(false, "odd: %s %s" % [one, Items.LIST.get(one)])
	check(n >= 20, "%d things to make, each with a name and a shape" % n)


# ------------------------------------------------------------------ jam

func _jam() -> void:
	await _beach([[Goods.POT]])
	var pot: Base.Piece = base.pieces[1]
	var deep := GoodsLooks.POT_AT + Vector3(0, 0.62, 0)
	await _at(pot, deep)
	check(me().hands.keys.contains("Hold fruit") and me().hands.prompt == "Big pot", "an empty pot says what it wants: " + _line())
	await _hold("cherry", 5)
	await wait(0.1)
	check(me().hands.prompt.contains("Put in 3 cherries"), "with cherries in the paw: " + me().hands.prompt)
	await tap("reel")
	await wait(0.3)
	check(GoodsWork.work(pot).get("n", 0) == 3 and Save.count("cherry") == 2, "one click and three are in, two stay in the pack")
	check(me().hands.keys.contains("circle to stir") and me().hands.prompt.contains("6 jars"), "it says what to do now: " + _line())
	var took := await _stir(pot)
	check(took > 3.0 and took < 14.0, "stirring took %.1f s" % took)
	check(await until(func() -> bool: return GoodsWork.bare(pot) == 6, 2.0), "six jars stand on the steps")
	var stars: int = Goods.read(String(GoodsWork.bench(pot)[0]).trim_prefix("?")).stars
	check(stars == 3, "a spoon that goes round pops the bubbles: %d stars" % stars)
	await _at(pot, GoodsLooks.STEPS[1] + Vector3.UP * 0.1)
	check(me().hands.keys.contains("Stick your label on") and me().hands.prompt == "6 to go", "they want labels: " + _line())
	press("reel")
	check(await until(func() -> bool: return GoodsWork.bare(pot) == 0, 5.0), "the button held down puts one on after the other")
	press("reel", false)
	await wait(0.1)
	check(me().hands.prompt.contains("Take 6 jars of cherry jam"), me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(Save.count(Goods.id("jam", "cherry", stars)) == 6 and GoodsWork.finished(pot) == 0, "and six jars are in the pack")


# ------------------------------------------------------------------ pickles, and candles in the pot

func _pickles() -> void:
	await _beach([[Goods.BARREL]])
	var tub: Base.Piece = base.pieces[1]
	check(Works.has(tub) and Works.accepts(tub, "radish") == 3 and Works.accepts(tub, "cherry") == 0 and Works.accepts(tub, "beeswax") == 0, "three radishes go into the tub, cherries and wax don't")
	await _at(tub, Vector3(0, 0.6, 0), Vector3(0, 0, 1.0))
	check(me().hands.prompt == "Pickle tub" and me().hands.keys.contains("vegetables"), "an empty tub: " + _line())
	await _hold("radish", 3)
	await wait(0.1)
	check(me().hands.prompt.contains("Put in 3 radishes"), _line())
	await tap("reel")
	await wait(0.7)
	check(GoodsWork.work(tub).get("n", 0) == 3 and GoodsWork.work(tub).up.size() == 1 and me().hands.keys.contains("Push it down"), "three in, and one comes up again: " + _line())
	var w := GoodsWork.work(tub)
	var jar := int(w.up[0][0])
	check(not GoodsWork.beat(tub, "push", (jar + 1) % 6, {}, 0.0) and int(w.get("hits", 0)) == 0, "a jar where nothing sticks out can't be pushed")
	check(not GoodsWork.beat(tub, "stir", 1.0, {}, 0.0) and not GoodsWork.beat(tub, "dip", 0.0, {}, 0.0) and not GoodsWork.beat(tub, "push", INF, {}, 0.0), "nobody stirs or dips here")
	var two := [false]
	var watch := func() -> void: two[0] = two[0] or GoodsWork.work(tub).get("up", []).size() == 2
	get_tree().physics_frame.connect(watch)
	var took := await _push_all(tub)
	get_tree().physics_frame.disconnect(watch)
	check(took > 2.5 and took < 14.0 and two[0], "fourteen pushes took %.1f s, later on two at once" % took)
	check(await until(func() -> bool: return GoodsWork.bare(tub) == 6, 2.0) and Works.accepts(tub, "radish") == 0, "six jars with their lids on, and nothing else goes in before they're gone")
	var stars: int = Goods.read(String(GoodsWork.bench(tub)[0]).trim_prefix("?")).stars
	check(stars == 3, "quick paws: %d stars" % stars)
	press("reel")
	check(await until(func() -> bool: return GoodsWork.bare(tub) == 0, 5.0), "six labels")
	press("reel", false)
	await wait(0.1)
	check(me().hands.prompt.contains("Take 6 jars of pickled radishes"), _line())
	await tap("interact")
	await wait(0.3)
	check(Save.count(Goods.id("pickles", "radish", 3)) == 6 and Works.accepts(tub, "radish") == 3, "six in the pack, and the tub is free again")
	# Somebody who dawdles, and a save in the middle of it.
	Works.put(tub, "carrot", 1)
	await wait(0.6)
	for i in 6:
		w = GoodsWork.work(tub)
		if w.get("up", []).is_empty():
			break
		w.up[0][1] = Clock.now - 5.0
		GoodsWork.beat(tub, "push", int(w.up[0][0]), {}, 0.0)
		if i == 2:
			tub.data["push"] = [1, 5.0, 1]
			GoodsWork.tidy(tub.data, tub.kind)
			check(int(w.hits) == 3 and w.up.is_empty() and not tub.data.has("push"), "closed in the middle of it, and three of six pushes are kept")
			await wait(0.7)
	check(await until(func() -> bool: return GoodsWork.bare(tub) == 2, 2.0) and Goods.read(String(GoodsWork.bench(tub)[0]).trim_prefix("?")).stars == 1, "slow paws: two jars, one star")


func _candles() -> void:
	await _beach([[Goods.POT]])
	var pot: Base.Piece = base.pieces[1]
	await _at(pot, GoodsLooks.POT_AT + Vector3(0, 0.75, 0))
	await _hold("beeswax", 3)
	await wait(0.1)
	check(me().hands.prompt.contains("Put in 3 lumps of beeswax"), _line())
	await tap("reel")
	await wait(0.3)
	check(me().hands.prompt.contains("that's 6 candles") and me().hands.keys.contains("to dip"), _line())
	press("reel")
	await wait(0.35)
	press("reel", false)
	await wait(0.2)
	check(int(GoodsWork.work(pot).all) == 1 and me().hands.prompt == "Let it drip", "once in and out: " + _line())
	await wait(1.1)
	check(me().hands.prompt == "Once more", _line())
	var took := await _dip_all(pot)
	check(took > 4.0 and took < 12.0, "four more took %.1f s" % took)
	check(await until(func() -> bool: return GoodsWork.bare(pot) == 6, 3.0) and Goods.read(String(GoodsWork.bench(pot)[0]).trim_prefix("?")) == {"good": "candle", "stars": 3, "company": "0", "raw": "beeswax"}, "six candles without a lump: " + str(GoodsWork.bench(pot)[0]))
	pot.data.erase("bench")
	Works.put(pot, "beeswax", 3)
	await wait(0.3)
	took = await _dip_all(pot, 0.35)
	check(await until(func() -> bool: return GoodsWork.bare(pot) == 6, 3.0) and Goods.read(String(GoodsWork.bench(pot)[0]).trim_prefix("?")).stars == 1, "dipped without waiting (%.1f s): lumps, and one star" % took)
	var w := {"raw": "beeswax", "n": 3, "done": 0.0, "good": 0, "all": 0}
	var mem := {}
	check(not Candles.dip(pot, w, false, mem, 1.0) and Candles.dip(pot, w, true, mem, 1.0) and Candles.dip(pot, w, false, mem, 1.05) and int(w.all) == 0, "hardly wet doesn't count, nor coming up without going down")


# ------------------------------------------------------------------ the label

func _label() -> void:
	var d := GoodsLabel.blank()
	check(GoodsLabel.fits(d) and GoodsLabel.empty(d) and d.size() == 288, "a bare label is 288 bytes")
	GoodsLabel.set_dot(d, 12, 12, 3)
	GoodsLabel.set_dot(d, 13, 12, 8)
	check(GoodsLabel.dot(d, 12, 12) == 3 and GoodsLabel.dot(d, 13, 12) == 8 and GoodsLabel.dot(d, 11, 12) == 0, "two dots in one byte stay apart")
	GoodsLabel.set_dot(d, 0, 0, 5)
	check(GoodsLabel.dot(d, 0, 0) == 0, "nothing is painted beside the paper")
	var odd := d.duplicate()
	odd[40] = 0x9A
	var long := d.duplicate()
	long.resize(4000)
	for bad: Variant in [odd, long, PackedByteArray(), PackedByteArray([1, 2, 3]), "paint", null, 7]:
		check(not GoodsLabel.fits(bad), "not a label: %s" % str(bad).left(24))
	check(not Companies.why_not("Jam & Co", GoodsLabel.blank()).is_empty() and not Companies.why_not("   ", d).is_empty() and Companies.why_not("Jam & Co", d).is_empty(), "a company needs a name and something on the label")
	check(Companies.clean("  Two\nlines\tand far too many letters for one sign ").length() <= Companies.NAME_MOST and not Companies.clean("a\nb").contains("\n"), "a name is one line")
	# Drawing it.
	var p := GoodsLabel.blank()
	CompanyPage.line(p, Vector2(4, 12), Vector2(20, 12), 3)
	CompanyPage.pour(p, 12, 4, 7)
	check(GoodsLabel.dot(p, 12, 3) == 7 and GoodsLabel.dot(p, 12, 12) == 3, "the pot of paint fills one colour")
	for animal: String in Wardrobe.ANIMALS:
		var f := GoodsLabel.blank()
		CompanyPage.stamp(f, Vector2i(12, 13), 2, 3, Wardrobe.of_animal(animal))
		var n := 0
		for i in 576:
			n += int(GoodsLabel.dot(f, i % 24, i / 24) > 0)
		if n < 60 or not GoodsLabel.fits(f):
			check(false, "the stamp of a %s has %d dots" % [animal, n])
	check(GoodsLabel.cuts(p).size() < 260, "a label is few patches: %d" % GoodsLabel.cuts(p).size())
	# What somebody else might send, asked of the host itself.
	await _beach([[Goods.SIGN]])
	for bad: Array in [["", d], ["Jam", odd], ["Jam", long], ["Jam", GoodsLabel.blank()]]:
		trade.write(1, bad[0], bad[1])
		await wait(0.9)
	check(Companies.list.is_empty() and base.pieces[1].data.get("company", "") == "", "the host takes none of these")


# ------------------------------------------------------------------ from a bare sign to a thank-you letter

func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await get_tree().process_frame


func _button(words: String) -> Button:
	for b: Button in main.hud.panels.find_children("*", "Button", true, false):
		if b.text == words and b.is_visible_in_tree():
			return b
	return null


func _window(kind: Variant) -> Control:
	for c: Node in main.hud.panels.find_children("*", "Control", true, false):
		if is_instance_of(c, kind):
			return c
	return null


func _choice(what: String, paint := -1) -> Control:
	for c: Node in main.hud.panels.find_children("*", "Control", true, false):
		if c is CompanyPage.Choice and c.what == what and (paint < 0 or c.paint == paint):
			return c
	return null


func _round() -> void:
	await _beach([[Goods.SIGN], [Goods.POT]])
	var sign: Base.Piece = base.pieces[1]
	var pot: Base.Piece = base.pieces[2]
	var money := Save.money
	await _at(sign, Vector3(0, 0.95, 0), Vector3(0, 0, 1.6))
	check(me().hands.prompt.contains("a name and a label"), "a bare sign: " + me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(main.hud.panels.kind == CompanyPage.KIND, "its window opens")
	_button("Hang it up").pressed.emit()
	await wait(0.2)
	check(main.hud.panels.kind == CompanyPage.KIND and Companies.list.is_empty(), "without a name it stays open: " + main.hud.panels._info.text)
	var field: LineEdit = main.hud.panels.find_children("*", "LineEdit", true, false)[0]
	field.text = "Hazel & Sons"
	field.text_changed.emit(field.text)
	var paper: Control = _window(CompanyPage.Paper)
	_choice("Heart").pressed.emit()
	await _click(paper.global_position + paper.size * 0.5)
	check(GoodsLabel.dot(CompanyPage._dots, 12, 12) == 3, "one click stamps a red heart")
	_button("Undo").pressed.emit()
	check(GoodsLabel.empty(CompanyPage._dots), "undo takes it off")
	await _click(paper.global_position + paper.size * 0.5)
	_button("Hang it up").pressed.emit()
	await wait(0.3)
	var code: String = sign.data.get("company", "")
	check(Goods.code(code) and Companies.title(code) == "Hazel & Sons" and Companies.mine() == code, "the sign hangs: %s" % Companies.title(code))
	await _at(sign, Vector3(0, 0.95, 0), Vector3(0, 0, 1.6))
	check(me().hands.prompt.contains("People will write"), _line())
	check(await until(func() -> bool: return not OrderMail.waiting(trade).is_empty(), 12.0), "soon there's a letter")
	await wait(0.2)
	check(Post.unread() > 0 and me().hands.keys.contains("Read Marm's letter") and me().hands.prompt.contains("6 jars of jam"), _line())
	await tap("interact")
	await wait(0.3)
	check(main.hud.panels.kind == "read_letter" and _button("We'll do it") != null, "it can be read at the sign")
	_button("We'll do it").pressed.emit()
	await wait(0.3)
	check(trade.orders.of(code, ["open"]).size() == 1 and main.hud.panels.kind == "", "said yes, and there's a crate")
	# The jam.
	await _at(pot, GoodsLooks.POT_AT + Vector3(0, 0.7, 0))
	await _hold("cherry", 3)
	await wait(0.1)
	await tap("reel")
	await wait(0.3)
	await _stir(pot)
	await until(func() -> bool: return GoodsWork.bare(pot) == 6, 3.0)
	await _at(pot, GoodsLooks.STEPS[1] + Vector3.UP * 0.1)
	press("reel")
	await until(func() -> bool: return GoodsWork.bare(pot) == 0, 6.0)
	press("reel", false)
	await wait(0.2)
	await tap("interact")
	await wait(0.3)
	var jam := Save.pack.keys().filter(func(id: String) -> bool: return Goods.is_one(id))
	check(jam.size() == 1 and Goods.read(jam[0]).company == code, "six jars with our own label: " + str(jam))
	# The pier.
	var crate := Orders.crate_at(0)
	me().teleport(crate + Vector3(-1.35, 0.05, 0))
	face(crate + Vector3.UP * 0.25)
	await wait(0.2)
	check(me().hands.prompt.contains("For Marm: 6 jars of jam"), "the crate says what it's for: " + _line())
	me().hold_item(jam[0])
	await wait(0.1)
	check(me().hands.keys.contains("Put in 6 jars of cherry jam"), _line())
	await tap("reel")
	await wait(0.4)
	check(Save.count(jam[0]) == 0 and trade.orders.list[0].state == "full", "one click and it's full")
	check(trade.orders.waiting().is_empty() and me().hands.prompt.contains("Put the lid on"), "it wants its lid: " + me().hands.prompt)
	await tap("reel")
	check(await until(func() -> bool: return trade.orders.list[0].state == "packed", 2.0), "and gets it")
	check(await until(func() -> bool: return trade.orders.list[0].state == "aboard", 60.0), "the market boat comes and takes it")
	await wait(0.3)
	check(Save.money - money >= 45 and Save.money - money <= 60 and Companies.row(code).sent == 6, "$%d came in, 6 sent off" % (Save.money - money))
	check(await until(func() -> bool: return OrderMail.has(OrderMail.letter_key(world, 1, true)), Orders.BACK_AFTER + 20.0), "and later they write how it went")
	# Saved, closed and opened again.
	world.save_world()
	var before := trade.save_state()
	Net.leave()
	await wait(0.3)
	Net.play_solo()
	await wait(0.5)
	check(Companies.title(code) == "Hazel & Sons" and Companies.row(code).dots == before.companies[code].dots and trade.orders.done_by(code) == 1, "all of it is there after closing the world")
	check(Post.mine().filter(func(row: Dictionary) -> bool: return String(row.key).begins_with(OrderMail.MARK)).size() == 2, "and no letter comes twice")


# ------------------------------------------------------------------ bigger and bigger, and what people write

func _company(orders := 0) -> String:
	Companies.list["4f9a2c"] = {"name": "Hazel & Sons", "dots": _heart(), "version": 1, "members": {FarmStand.my_key(): "Hazel"}, "sent": 0, "earned": 0, "day": 3, "orders": orders}
	trade.orders._done["4f9a2c"] = []
	for i in orders:
		trade.orders._done["4f9a2c"].append(OrderLetters.LIST.keys()[i % OrderLetters.LIST.size()])
	return "4f9a2c"


## Asks the host for a piece the way the hammer does, and gives the piece or what they said instead.
func _raise(kind: String, at: Vector3, yaw := 0.0) -> Variant:
	var cost := Pieces.cost_of(kind, 0)
	Save.pack = cost.duplicate()
	me().teleport(at + Vector3(2.4, 0.1, 0) if kind != Goods.GATE else at + Vector3(0, 0.1, 2.4))
	await wait(0.2)
	said.clear()
	var had: Array = base.pieces.keys()
	Save.take(cost)
	base._request_build.rpc_id(1, kind, Vector3i.ZERO, 0, at, yaw, cost, {})
	await wait(0.3)
	for id: int in base.pieces:
		if not id in had:
			return base.pieces[id]
	return said[-1] if not said.is_empty() else "nothing said"


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, world.terrain.height(x, z), z)


func _grows() -> void:
	await _beach([[Goods.SIGN]])
	open_test_ideas()
	var shed := _ground(1.6, -15.6)
	check(str(await _raise(Goods.WORKSHOP, shed)).contains("company"), "without a company there's no workshop: " + str(said))
	var code := _company(2)
	base.pieces[1].data["company"] = code
	await _at(base.pieces[1], Vector3(0, 0.95, 0), Vector3(0, 0, 1.6))
	trade.orders._left = 9999.0
	check(me().hands.prompt == "One more order, and you can build a workshop", _line())
	var no: Variant = await _raise(Goods.WORKSHOP, shed)
	check(no is String and no == "Send off one more order first" and Save.count("plank") > 0, "%s, and the planks come back" % no)
	Companies.list[code].orders = 3
	await _at(base.pieces[1], Vector3(0, 0.95, 0), Vector3(0, 0, 1.6))
	check(me().hands.prompt == "You can build a workshop now", _line())
	var hall: Variant = await _raise(Goods.WORKSHOP, shed)
	check(hall is Base.Piece and hall.data.company == code and trade.stands(code, Goods.WORKSHOP), "after three orders it stands: " + str(hall))
	if hall is Base.Piece:
		var pot: Variant = await _raise(Goods.POT, hall.pos)
		check(pot is Base.Piece, "and the pot stands under it: " + str(pot))
	check(str(await _raise(Goods.WAREHOUSE, _ground(8.0, -18.0))) == "Send off 3 more orders first", "the warehouse wants six: " + str(said))
	Companies.list[code].orders = 8
	var ware: Variant = await _raise(Goods.WAREHOUSE, _ground(8.0, -18.0))
	check(ware is Base.Piece, "there it is: " + str(ware))
	check(str(await _raise(Goods.GATE, _ground(10.0, -20.0))).contains("across the pier"), "a gate on the grass: " + str(said))
	check(str(await _raise(Goods.GATE, Vector3(0, Scenery.DECK, -30.5))).contains("fishing notice"), "a gate right at the board: " + str(said))
	check(str(await _raise(Goods.GATE, Vector3(0, Scenery.DECK, -37.0))).contains("crates"), "a gate where the crates stand: " + str(said))
	check(str(await _raise(Goods.GATE, Vector3(0, Scenery.DECK, -33.0), PI / 2)).contains("across the pier"), "a gate along the pier: " + str(said))
	var gate: Variant = await _raise(Goods.GATE, Vector3(0, Scenery.DECK, -33.0))
	check(gate is Base.Piece, "a gate across the pier: " + str(gate))
	# One walks through it.
	me().teleport(Vector3(0.0, Scenery.DECK + 0.05, -31.0))
	face(Vector3(0, Scenery.DECK + 1.0, -40.0))
	press("forward")
	await wait(1.6)
	press("forward", false)
	check(me().global_position.z < -34.0, "one walks through it: %.1f" % me().global_position.z)
	await _at(base.pieces[1], Vector3(0, 0.95, 0), Vector3(0, 0, 1.6))
	check(me().hands.prompt == "8 orders sent off so far", _line())


func _letters() -> void:
	var good := {}
	var made := RegEx.create_from_string("[!\u2014\u2013]")
	for kind: String in OrderLetters.LIST:
		var spec := OrderLetters.spec(kind)
		good[spec.good] = int(good.get(spec.good, 0)) + 1
		for text: String in [spec.ask, spec.thanks, spec.get("late", ""), spec.get("words", "")]:
			if made.search(text) != null or Post.clean(text) != text or text.split("\n").size() > 4:
				check(false, "%s: %s" % [kind, text])
		check(Goods.MADE.has(spec.good) and int(spec.n) > 0 and OrderLetters.name_of(kind).length() > 2 and not OrderPicture.look_of(spec.who).is_empty(), "%s wants %s, about $%d" % [OrderLetters.name_of(kind), OrderLetters.wants(kind), OrderMail.about({"kind": kind, "n": spec.n})])
	check(OrderLetters.LIST.size() == 10 and good.size() == 3, "ten letters: " + str(good))
	# All ten in a row, the way a company gets them.
	await _beach([[Goods.SIGN]])
	var code := _company(0)
	base.pieces[1].data["company"] = code
	var order: Array = []
	for i in 14:
		var kind := trade.orders.next_kind(code)
		if kind.is_empty():
			break
		order.append(kind)
		trade.orders._done[code].append(kind)
	check(not "pim_wedding" in order and not "nell_gran" in order and order[0] == "marm_jam" and order.size() == 14, "without a warehouse nobody asks for forty, and it never stops: " + str(order))
	trade.orders._done[code] = order.slice(0, 6)
	var rows: Array = base.save_state()
	rows.append([7, Goods.WAREHOUSE, Vector3i.ZERO, 0, _ground(1.6, -15.6), 0.0, {"company": code}])
	base.load_state(rows)
	await wait(0.2)
	check(trade.orders.next_kind(code) == "pim_wedding", "with one, somebody gets married")
	rows.append([8, Goods.GATE, Vector3i.ZERO, 0, Vector3(0, Scenery.DECK, -33.0), 0.0, {"company": code}])
	base.load_state(rows)
	await wait(0.2)
	trade.orders._done[code] = OrderLetters.LIST.keys().filter(func(k: String) -> bool: return k != "nell_gran")
	check(trade.orders.next_kind(code) == "nell_gran", "and with the gate, Nell's gran wants a hundred candles")
	# A big one, brought in many goes, with different things and one that isn't theirs.
	trade.orders.list.append({"id": 90, "kind": "pim_wedding", "company": code, "raw": "", "n": 40, "got": {}, "by": {}, "state": "open", "day": 3, "until": Clock.day() + 4, "spot": 0, "at": Clock.now, "late": false})
	var r: Dictionary = trade.orders.list[0]
	check(trade.orders.bring(1, r, Goods.id("jam", "cherry", 3, code), 6).is_empty() and r.raw == "cherry", "six red ones")
	check(trade.orders.bring(1, r, Goods.id("jam", "lemon", 3, code), 6) == "They all have to be cherry" and trade.orders.bring(1, r, Goods.id("jam", "cherry", 3, "aaaaaa"), 1).contains("label on it"), "no yellow ones, and nobody else's")
	check(trade.orders.bring(1, r, Goods.id("pickles", "carrot", 3, code), 6).begins_with("This is for"), "and no pickles")
	check(trade.orders.bring(1, r, Goods.id("jam", "cherry", 2, code), 35).contains("more than") and trade.orders.bring(1, r, Goods.id("jam", "cherry", 2, code), 34).is_empty() and r.state == "full", "forty, and not one more")


# ------------------------------------------------------------------ what it brings in

## One batch for an order, from what's handed to us: made, labelled, taken. Gives what it cost at shop prices.
func _batch(kind: String, raw: String, n: int) -> int:
	var at: Base.Piece = base.pieces[2] if Goods.MADE[OrderLetters.LIST[kind].good].at == Goods.POT else base.pieces[3]
	Save.give({raw: n})
	me().hold_item(raw)
	await _at(at, GoodsLooks.POT_AT + Vector3(0, 0.72, 0) if at.kind == Goods.POT else Vector3(0, 0.6, 0), Vector3(0, 0, 1.25 if at.kind == Goods.POT else 1.0))
	await wait(0.6)
	await tap("reel")
	await until(func() -> bool: return not GoodsWork.work(at).is_empty(), 2.0)
	await wait(0.3)
	match GoodsWork.good(at):
		"jam": await _stir(at, 0.9)
		"candle": await _dip_all(at, 1.2)
		"pickles": await _push_all(at, 0.35)
	await until(func() -> bool: return GoodsWork.bare(at) == n * 2, 3.0)
	if at.kind == Goods.POT:
		await _at(at, GoodsLooks.STEPS[1] + Vector3.UP * 0.1)
	await wait(0.6)
	press("reel")
	await until(func() -> bool: return GoodsWork.bare(at) == 0, 6.0)
	press("reel", false)
	await wait(0.3)
	await tap("interact")
	await wait(0.4)
	return CafeMenu.value_of(raw) * n


## Whole days of making and sending, with one pair of paws that does nothing else.
func _money() -> void:
	open_test_ideas()
	var raws := {"jam": "cherry", "candle": "beeswax", "pickles": "carrot"}
	for plan: Array in [["only the table", 0, []], ["with a workshop", 3, [Goods.WORKSHOP]], ["with all of it", 9, [Goods.WORKSHOP, Goods.WAREHOUSE, Goods.GATE]]]:
		if not OS.get_environment("ECON").is_empty() and OS.get_environment("ECON") not in plan[0]:
			continue
		await _beach([[Goods.SIGN], [Goods.POT], [Goods.BARREL]])
		var code := _company(plan[1])
		if plan[1] == 9:
			trade.orders._done[code].erase("pim_wedding")
			trade.orders._done[code].append("marm_jam")
		base.pieces[1].data["company"] = code
		var rows: Array = base.save_state()
		for i: int in plan[2].size():
			rows.append([10 + i, plan[2][i], Vector3i.ZERO, 0, _ground(12.0 + i * 5.0, -12.0), 0.0, {"company": code}])
		base.load_state(rows)
		Clock.now = Clock.DAY * 9.0
		var began := Clock.now
		var money := Save.money
		var spent := 0
		var busy := 0.0
		var sent := 0
		var goods := 0
		while Clock.now - began < Clock.DAY:
			var asked := OrderMail.waiting(trade)
			if not asked.is_empty():
				await _at(base.pieces[1], Vector3(0, 0.95, 0), Vector3(0, 0, 1.6))
				await wait(6.0)                       # reads it
				base.ask(0, "trade_answer", {"order": asked.id, "yes": true})
				await wait(0.5)
				busy += 6.5
				continue
			var open := trade.orders.of(code, ["open"])
			if open.is_empty():
				await wait(1.0)
				continue
			var since := Clock.now
			var r: Dictionary = open[0]
			var raw: String = raws[OrderLetters.LIST[r.kind].good]
			var missing := int(r.n) - Orders.filled(r)
			while missing > 0:
				var n := mini(3, ceili(missing / 2.0))
				spent += await _batch(r.kind, raw, n)
				missing -= n * 2
			await wait(5.0)                           # over to the pier
			me().teleport(Orders.crate_at(r.spot) + Vector3(-1.35, 0.05, 0))
			face(Orders.crate_at(r.spot) + Vector3.UP * 0.25)
			await wait(0.3)
			for item: String in Save.pack.keys().filter(func(id: String) -> bool: return Orders.why_not(r, id).is_empty()):
				me().hold_item(item)
				await wait(0.3)
				await tap("reel")
				await wait(0.8)
			if r.state == "full":
				await tap("reel")
				await wait(1.0)
				sent += 1
				goods += int(r.n)
			else:
				check(false, "the crate isn't full: %s, pack %s, %s, said %s, at %.2f, %s, menu %s, bench %s" % [str(r).left(200), Save.pack, _line(), said.slice(-4), Clock.part(), me().global_position, Controls.menu_open, GoodsWork.bench(base.pieces[2])])
				return
			await wait(4.0)
			busy += Clock.now - since
		await wait(30.0)
		var minutes := Clock.DAY / 60.0
		print("NOTE  ECON %s: %d orders, %d goods, $%d in, $%d of raw things at shop prices. $%.0f a minute of the day, paws busy for %.1f of %.0f minutes, $%.0f for each of those" % [plan[0], sent, goods, Save.money - money, spent, (Save.money - money) / minutes, busy / 60.0, minutes, (Save.money - money) / (busy / 60.0)])


# ------------------------------------------------------------------ two at one pot

func _signal(what: String, value := "ready") -> void:
	var f := FileAccess.open(_sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(value)
	f.close()
	DirAccess.rename_absolute(_sync.path_join(what + ".tmp"), _sync.path_join(what))


func _await_signal(what: String, seconds := 60.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)


func _word(what: String) -> String:
	return FileAccess.get_file_as_string(_sync.path_join(what))


static func _heart() -> PackedByteArray:
	var d := GoodsLabel.blank()
	CompanyPage.stamp(d, Vector2i(12, 12), 1, 3, {})
	return d


func _jars() -> int:
	var n := 0
	for item: String in Save.pack:
		n += int(Save.pack[item]) if Goods.is_one(item) else 0
	return n


func _host() -> void:
	Net.profile_folder = _sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(PORT)
	check(Net.host({"port": port, "keep_packs": "server"}).is_empty(), "opened a world")
	await _beach([[Goods.SIGN], [Goods.POT], [Goods.BARREL]])
	var pot: Base.Piece = base.pieces[2]
	await _at(base.pieces[1], Vector3(0, 0.95, 0), Vector3(0, 0, 1.6))
	trade.write(1, "Hazel & Sons", _heart())
	check(await until(func() -> bool: return not Companies.mine().is_empty(), 5.0), "a company with a heart on its label")
	var code := Companies.mine()
	trade.orders._left = 9999.0              # no letters yet
	_signal("code", code)
	_signal("port", str(port))
	check(await until(func() -> bool: return world.players.size() == 2, 60.0), "a friend joined")
	check(await _await_signal("signed") and Companies.row(code).members.size() == 2, "Moss signs, and it's theirs too: " + str(Companies.row(code).members.values()))
	check(await _await_signal("bad_done") and Companies.title(code) == "Hazel & Sons" and Companies.row(code).dots == _heart() and Companies.list.size() == 1, "nothing odd they sent got through")
	# Two spoons.
	await _at(pot, GoodsLooks.POT_AT + Vector3(0, 0.7, 0), Vector3(-0.35, 0, 1.25))
	Works.put(pot, "cherry", 3)
	base._tell(pot)
	await wait(0.6)
	_signal("go_stir")
	var took := await _stir(pot, 1.0)
	check(took < 6.5, "two spoons, %.1f s" % took)
	check(await _await_signal("saw_spoons") and _word("saw_spoons") == "2", "both saw both spoons: " + _word("saw_spoons"))
	check(await until(func() -> bool: return GoodsWork.bare(pot) == 6 or GoodsWork.finished(pot) == 6, 5.0), "six jars")
	# One makes the next lot while the other does the labels.
	Works.put(pot, "lemon", 3)
	base._tell(pot)
	await wait(0.3)
	_signal("go_label")
	await _stir(pot, 1.0)
	check(await _await_signal("labelled") and GoodsWork.finished(pot) == 6, "Moss put six labels on while I stirred")
	check(GoodsWork.done(pot) >= 1.0 and GoodsWork.bare(pot) == 0, "the lemon jam waits until there's room")
	# Both reach for the same six.
	Save.pack = {}
	var six := Works.out(pot).duplicate()
	_signal("go_take", JSON.stringify(six))
	base.ask(pot.id, "trade_take", {"items": six})
	await wait(1.2)
	_signal("i_have", str(_jars()))
	check(await _await_signal("they_have") and _word("they_have").to_int() + _jars() == 6, "six jars between us: %d and %s" % [_jars(), _word("they_have")])
	check(await until(func() -> bool: return GoodsWork.bare(pot) == 6, 4.0), "and now the lemon jam is poured")
	# Two sticks in the wax, and four paws at the tub.
	Works.put(pot, "beeswax", 3)
	base._tell(pot)
	await _at(pot, GoodsLooks.POT_AT + Vector3(0, 0.75, 0), Vector3(-0.35, 0, 1.25))
	_signal("go_dip")
	took = await _dip_all(pot)
	check(took < 6.5 and await _await_signal("saw_dips") and _word("saw_dips") == "2", "two sticks, %.1f s, both seen by both: %s" % [took, _word("saw_dips")])
	var tub: Base.Piece = base.pieces[3]
	Works.put(tub, "radish", 3)
	base._tell(tub)
	await _at(tub, Vector3(0, 0.6, 0), Vector3(-0.5, 0, 0.9))
	_signal("go_push")
	var pushed := {}
	var watch := func() -> void:
		if tub.data.has("push"):
			pushed[int(tub.data.push[2])] = true
	get_tree().physics_frame.connect(watch)
	await until(func() -> bool: return not pushed.is_empty(), 8.0)          # they go first, or we might push them all
	took = await _push_all(tub, 0.25)
	get_tree().physics_frame.disconnect(watch)
	check(await until(func() -> bool: return GoodsWork.bare(tub) == 6, 3.0), "%.1f s, and there are six jars of pickles, and none has a label from a late push: %d bare, %d finished" % [took, GoodsWork.bare(tub), GoodsWork.finished(tub)])
	check(pushed.size() == 2, "both of us pushed: %d" % pushed.size())
	await _await_signal("pushed")
	# One crate, two who fill it.
	Save.pack = {}
	Save.money = 0
	trade.orders._left = 0.0
	check(await until(func() -> bool: return not OrderMail.waiting(trade).is_empty(), 15.0), "a letter")
	_signal("letter")
	check(await _await_signal("said_yes") and trade.orders.of(code, ["open"]).size() == 1, "Moss answers it for both of us")
	var jam := Goods.id("jam", "cherry", 3, code)
	Save.give({jam: 4})
	me().hold_item(jam)
	me().teleport(Orders.crate_at(0) + Vector3(-1.35, 0.05, 0.5))
	await wait(0.6)
	trade.pay_crate(trade.orders.list[0], jam, 4)
	check(await until(func() -> bool: return Orders.filled(trade.orders.list[0]) == 4, 5.0), "four from me")
	_signal("four_in")
	check(await until(func() -> bool: return trade.orders.list[0].state == "full", 30.0), "two from Moss, and it's full")
	await wait(0.3)
	base.ask(0, "trade_lid", {"order": trade.orders.list[0].id})
	check(await until(func() -> bool: return trade.orders.list[0].state == "packed", 4.0), "I put the lid on")
	check(await _await_signal("left"), "Moss leaves before the boat is here")
	check(await until(func() -> bool: return trade.orders.list[0].state == "aboard", 90.0), "the boat takes it")
	await wait(0.4)
	check(Save.money > 0 and trade.orders.owed.size() == 1, "$%d for me, $%d wait for Moss" % [Save.money, trade.orders.owed.values()[0] if trade.orders.owed.size() == 1 else -1])
	_signal("paid", str(trade.orders.owed.values()[0] if trade.orders.owed.size() == 1 else -1))
	check(await _await_signal("back", 90.0) and trade.orders.owed.is_empty(), "Moss is back and has been paid")
	await _await_signal("guest_done")


func _guest() -> void:
	Save.player_name = "Moss"
	if not await _await_signal("port", 120.0):
		check(false, "the host never opened")
		return
	var address := "127.0.0.1:" + _word("port")
	var code := _word("code")
	check(Net.join(address).is_empty(), "joining")
	check(await until(func() -> bool: return is_instance_valid(me()) and base.pieces.has(2) and Companies.list.has(code), 60.0), "the sign, the pot and the company are there")
	Controls.set_menu_open(false)
	check(Companies.title(code) == "Hazel & Sons" and Companies.dots(code) == _heart(), "with its name and its label")
	var pot: Base.Piece = base.pieces[2]
	var sign: Base.Piece = base.pieces[1]
	await _at(sign, Vector3(0, 0.95, 0), Vector3(0.3, 0, 1.6))
	await wait(0.5)
	check(me().hands.keys.contains("Sign it") and me().hands.prompt == "Hazel & Sons", _line())
	# Before signing, their label isn't ours to change.
	trade.write(1, "Moss was here", _heart())
	await wait(1.2)
	await tap("interact")
	check(await until(func() -> bool: return Companies.mine() == code, 6.0), "signed")
	_signal("signed")
	# Labels nobody should get through.
	var odd := _heart()
	odd[7] = 0xFF
	var long := _heart()
	long.resize(60000)
	for bad: Array in [["", _heart()], ["A", odd], ["B", long], ["C", GoodsLabel.blank()], ["D", PackedByteArray()]]:
		trade.write(1, bad[0], bad[1])
		await wait(0.9)
	trade._write.rpc_id(1, 77, "E", _heart())
	trade._write.rpc_id(1, 2, "F", _heart())
	base._request_use.rpc_id(1, 2, "trade_label", {"spot": 99})
	base._request_use.rpc_id(1, 2, "trade_label", {"spot": "x"})
	base._request_use.rpc_id(1, 2, "trade_fill", {"paid": {"cherry": -4}})
	base._request_use.rpc_id(1, 2, "trade_fill", {"paid": {"plank": 3}})
	base._request_use.rpc_id(1, 2, "trade_take", {"items": {"goods:jam:3:0:cherry": 5}})
	base._request_use.rpc_id(1, 0, "trade_crate", {"order": 55, "paid": {"cherry": 1}})
	base._request_use.rpc_id(1, 0, "trade_answer", {"order": "all", "yes": 3})
	trade._beat.rpc_id(1, 2, "stir", NAN, 5000)
	trade._beat.rpc_id(1, 2, "pop", 1e30, 5001)
	await wait(1.0)
	check(_jars() == 0 and GoodsWork.work(pot).is_empty(), "nothing came of all that")
	trade._pulse = 5001
	_signal("bad_done")
	await _at(pot, GoodsLooks.POT_AT + Vector3(0, 0.7, 0), Vector3(0.35, 0, 1.25))
	await _await_signal("go_stir")
	await until(func() -> bool: return GoodsWork.room(pot, "cherry") == 0 and not GoodsWork.work(pot).is_empty(), 5.0)
	var most := [0]
	var watch := func() -> void: most[0] = maxi(most[0], pot.data.get("spoons", {}).size())
	get_tree().physics_frame.connect(watch)
	await _stir(pot, 1.0)
	get_tree().physics_frame.disconnect(watch)
	_signal("saw_spoons", str(most[0]))
	await _await_signal("go_label")
	await _at(pot, GoodsLooks.STEPS[1] + Vector3.UP * 0.1, Vector3(0.2, 0, 1.25))
	check(me().hands.keys.contains("tick your label on"), _line())
	press("reel")
	check(await until(func() -> bool: return GoodsWork.bare(pot) == 0 and GoodsWork.finished(pot) == 6, 12.0), "six labels")
	press("reel", false)
	check(Goods.read(Works.out(pot).keys()[0]).company == code, "our company's")
	_signal("labelled")
	Save.pack = {}
	await _await_signal("go_take")
	var six := {}
	var asked: Dictionary = JSON.parse_string(_word("go_take"))
	for item: String in asked:
		six[item] = int(asked[item])
	base.ask(pot.id, "trade_take", {"items": six})
	await _await_signal("i_have")
	await wait(0.4)
	_signal("they_have", str(_jars()))
	check(_jars() + _word("i_have").to_int() == 6, "six between us")
	Save.pack = {}
	await _await_signal("go_dip")
	await _at(pot, GoodsLooks.POT_AT + Vector3(0, 0.75, 0), Vector3(0.35, 0, 1.25))
	await until(func() -> bool: return GoodsWork.good(pot) == "candle", 5.0)
	most[0] = 0
	watch = func() -> void: most[0] = maxi(most[0], pot.data.get("dips", {}).size())
	get_tree().physics_frame.connect(watch)
	await _dip_all(pot)
	get_tree().physics_frame.disconnect(watch)
	_signal("saw_dips", str(most[0]))
	var tub: Base.Piece = base.pieces[3]
	await _await_signal("go_push")
	await _at(tub, Vector3(0, 0.6, 0), Vector3(0.5, 0, 0.9))
	await until(func() -> bool: return not GoodsWork.work(tub).is_empty(), 5.0)
	await _push_all(tub, 0.25)
	check(await until(func() -> bool: return GoodsWork.bare(tub) == 6, 4.0), "six jars of pickles, seen from here too")
	_signal("pushed")
	await _await_signal("letter")
	check(await until(func() -> bool: return not OrderMail.waiting(trade).is_empty() and Post.unread() > 0, 8.0), "the letter is in my book too")
	base.ask(0, "trade_answer", {"order": OrderMail.waiting(trade).id, "yes": true})
	check(await until(func() -> bool: return trade.orders.of(code, ["open"]).size() == 1, 6.0), "yes")
	_signal("said_yes")
	await _await_signal("four_in")
	var jam := Goods.id("jam", "lemon", 2, code)
	Save.give({jam: 5})
	Save.money = 0
	me().hold_item(jam)
	me().teleport(Orders.crate_at(0) + Vector3(-1.35, 0.05, -0.4))
	await wait(0.8)
	var r: Dictionary = trade.orders.list[0]
	trade.pay_crate(r, jam, 5)
	await wait(1.0)
	check(Save.count(jam) == 5, "five are too many, and all five come back")
	trade.pay_crate(r, jam, 2)
	check(await until(func() -> bool: return not trade.orders.list[0].state in ["asked", "open"], 6.0) and Save.count(jam) == 3, "two go in, three stay")
	Net.leave()
	await wait(1.0)
	check(Companies.list.is_empty(), "outside that world there's no company")
	_signal("left")
	await _await_signal("paid", 120.0)
	check(Net.join(address).is_empty(), "back again")
	check(await until(func() -> bool: return is_instance_valid(me()) and Companies.mine() == code, 60.0), "still our company, with its label")
	check(await until(func() -> bool: return Save.money == _word("paid").to_int(), 8.0), "and my part of the crate: $%d" % Save.money)
	_signal("back")
	check(await until(func() -> bool: return OrderMail.has(OrderMail.letter_key(world, r.id, true)), 90.0), "the thank-you letter comes to me as well")
	_signal("guest_done")
