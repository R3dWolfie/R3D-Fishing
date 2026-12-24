extends Bot
## tools/test.sh scoop: the ice cream and juice counter on the beach and the dinner show. Alone it
## goes through every part with real keys, then a host and a guest share a counter and a stage.
## --part=name runs one part. "econ" measures a day at the counter, for docs/SCOOP.md.

const PORT := 24961
const PARTS := ["things", "words", "way", "making", "swimmers", "patience", "trouble", "treats", "seasons", "down"]

var base: Base
var scoop: Scoop
var bar: Base.Piece
var said: Array[String] = []
var _role := ""
var _sync := ""
var _part := ""
var _next := 0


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
	scoop = world.scoop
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
			for part: String in PARTS + ["econ", "probe", "speed"]:
				if _part == part or _part.is_empty() and part in PARTS:
					print("-- ", part)
					await call("_" + part)
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


# ------------------------------------------------------------------ helpers

## A fresh beach with a counter on it, at a time of day.
func _beach(part := 0.25, day := 8.0, at := Vector3(6.0, 0.0, -21.0), yaw := PI) -> void:
	scoop.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * (day + part)
	_next = 1
	if at.y == 0.0:
		at.y = world.terrain.height(at.x, at.z)
	base.load_state([[1, ScoopData.BAR, Vector3i.ZERO, 0, at, yaw, {}]])
	base.kitchen.send_to(1)
	bar = base.pieces[1]
	said.clear()
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	me().teleport(bar.node.to_global(Vector3(0, 0, -1.7)) + Vector3.UP * 0.1)
	await wait(0.4)


func _hold(item: String, n := 1) -> void:
	Save.give({item: n})
	me().hold_item(item)
	await get_tree().physics_frame


func _empty_paws() -> void:
	for i in Hotbar.SIZE:
		if Save.hotbar[i] == "":
			me().pick(i)
			return


## Stand behind the counter and look at one of its parts.
func _at(part: int) -> void:
	var to: Vector3 = bar.node.to_global(ScoopLooks.PARTS[part])
	var out := (to - bar.pos).slide(Vector3.UP).normalized()
	var spot := bar.pos + out * 1.75
	spot.y = world.terrain.height(spot.x, spot.z) if not base.slots.has(Base.key(NeighbourRoom.cell_at(spot), 0)) else bar.pos.y
	me().teleport(spot + Vector3.UP * 0.05)
	face(to)
	await wait(0.14)
	face(to)
	await wait(0.05)


func _press() -> Dictionary:
	return ScoopData.press(bar)


func _tub(i: int) -> Dictionary:
	return ScoopData.tubs(bar)[i - 1]


func _one(phase: String, seconds: float) -> Dictionary:
	var out := [{}]
	await until(func() -> bool:
		for v: Dictionary in scoop.swimmers.values():
			if v.phase == phase and (phase != "queue" or not String(v.want).is_empty()):
				out[0] = v
				return true
		return false, seconds)
	return out[0]


func _face_swimmer(v: Dictionary) -> void:
	var head := scoop.head_of(v)
	var away := (bar.pos - head).slide(Vector3.UP).normalized()
	var at := head + away.rotated(Vector3.UP, 0.9) * 2.0
	me().teleport(Vector3(at.x, maxf(world.terrain.height(at.x, at.z), bar.pos.y if base.slots.size() > 0 else -9.0) + 0.05, at.z))
	face(head - Vector3.UP * 0.25)
	await wait(0.1)
	face(head - Vector3.UP * 0.25)
	await wait(0.05)


# ------------------------------------------------------------------ the parts

func _probe() -> void:
	for z in range(-34, 40, 4):
		var row := PackedStringArray()
		for x in range(-60, 61, 6):
			row.append("%5.1f" % world.terrain.height(x, z))
		print("Z %4d " % z, " ".join(row))
	for spot: Vector3 in [Vector3(6, 0, -21), Vector3(12, 0, -20), Vector3(-6, 0, -22), Vector3(20, 0, -10), Vector3(-22, 0, -8), Vector3(0, 1.3, -40), Vector3(0, 1.3, -55)]:
		await _beach(0.25, 8.0, spot)
		var w := scoop.way(bar)
		if not w.why.is_empty():
			for i in 24:
				var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0)
				for step in range(1, 40):
					var q := bar.pos + dir * step * 0.9
					var h := world.terrain.height(q.x, q.z)
					if h > 0.10:
						continue
					var dry := Vector3.INF
					for back in range(1, 14):
						var sand := q - dir * back * 0.4
						dry = w._foot(Vector3(sand.x, world.terrain.height(sand.x, sand.z), sand.z))
						if dry.is_finite():
							break
					print("  dir ", i, " at ", q, " sea ", w._open_sea(Vector3(q.x, 0, q.z), dir), " dry ", dry, " open ", w._open(dry, w._front(bar)) if dry.is_finite() else "-", " walk ", w._walk(dry, w._front(bar)).size(), " front ", w._front(bar), " route ", world.neighbours.walk.route(dry, w._front(bar)).get("points", []).size())
					break
		print(spot, " why='", w.why, "' land=", w.land, " out=", w.out, " far=", w.far, " hop=", w.hop, " spots=", w.spots)


func _things() -> void:
	check(Pieces.sample(ScoopData.BAR).get_aabb().size.y > 2.0 and not String(Pieces.LIST[ScoopData.BAR].about).is_empty(), "the counter has a shape and says what it's for")
	Ideas.bought.clear()
	check(base.why_not(ScoopData.BAR, Vector3i.ZERO, 0, Vector3(6, 1.7, -21)).begins_with("Idea: Ice cream and juice"), "it has an idea of its own")
	Ideas.grant("scoop")
	check(Ideas.has("scoop") and Ideas.needs("scoop").is_empty(), "that needs no other")
	var n := 0
	var fine := true
	for id: String in Items.LIST:
		if not ScoopData.treat(id):
			continue
		n += 1
		var info: Dictionary = Items.LIST[id]
		if Items.mesh_of(id).get_aabb().size.length() < 0.6 or ScoopData.price(id) <= 0 or not info.has("about") or not Items.BUFFS.has(info.buff) or PackOrder.kind_of(id) != PackOrder.FOOD or id.length() > 48:
			print("  odd: ", id, " ", info)
			fine = false
	check(fine and n >= 60, "%d treats have a shape, a price and say what they do" % n)
	check(ScoopData.flavour("lavender_honey") == "honey" and ScoopData.flavour("cherry") == "cherry" and ScoopData.flavour("crab").is_empty(), "any honey is honey, and a crab isn't fruit")
	check(ScoopData.same("cone_cherry.honey", "cone_honey.cherry") and not ScoopData.same("cone_cherry", "cone_cherry.cherry"), "which scoop is on top doesn't matter, how many does")
	check(Items.name_of("cone_cherry.honey") == "Cherry and honey cone" and Items.name_of("juice_sea_grapes") == "Sea grape juice" and Items.name_of("cone_kettle_mint") == "Mint cone", "they're called what they are")
	# Nobody gets rich by carrying fruit to the farm stand in a glass.
	var least := 99
	for id: String in ScoopData.FLAVOURS:
		if ScoopData.juicy(id):
			least = mini(least, FarmStand.price_of(id) + 3 - ScoopData.EACH * FarmStand.price_of("juice_" + id))
	check(least >= 0, "what comes out of a fruit brings, at the farm stand, about what the fruit does (%d)" % least)
	# A strange save doesn't break it.
	var odd := {"press": {"fruit": "plank", "whole": 90}, "tubs": [{"id": "cherry", "n": 400}, 7]}
	ScoopData.tidy(odd)
	check(not odd.has("press") and odd.tubs[0].n == ScoopData.TUB and odd.tubs[1].n == 0, "a counter with nonsense in it is tidied up")
	check(not Cabin.allowed(ScoopData.BAR).is_empty(), "it stays ashore")


func _words() -> void:
	var long: Array = []
	for line: String in ScoopPeople.all_lines():
		for who: String in ["hob", "dot", "bram", "tess"]:
			if Talk.phrase(line, ScoopPeople.look(who)).skimmed:
				long.append(line)
				break
		if line.contains("!") or line.contains("\u2014"):
			long.append(line)
	for line: String in long:
		print("  too long: ", line)
	check(long.is_empty(), "%d lines, and each fits in one breath" % ScoopPeople.all_lines().size())
	var faces := true
	for who: String in ScoopPeople.SWIMMERS:
		var look := ScoopPeople.look(who)
		faces = faces and look == Wardrobe.tidy(look) and ScoopData.FLAVOURS.has(ScoopPeople.SWIMMERS[who].likes) and not CafePeople.TRAVELLERS.has(who) and not NeighbourPeople.PEOPLE.has(who)
		for part: String in ScoopPeople.SWIMMERS[who].wear:
			faces = faces and Wardrobe.CLOTHES.get(ScoopPeople.SWIMMERS[who].wear[part][0], {}).get("slot", "") == part
	check(faces and ScoopPeople.SWIMMERS.size() >= 12, "%d swimmers with a face, a ring and something they like" % ScoopPeople.SWIMMERS.size())


## Rocks, slopes, stairs, furniture: wherever the counter stands, the queue is on dry ground, nobody
## stands in anybody, and nobody comes up through the pier.
func _way() -> void:
	for row: Array in [["the beach", Vector3(6, 0, -21), 3], ["the east beach", Vector3(20, 0, -10), 3], ["the west beach", Vector3(-22, 0, -8), 3], ["the pier", Vector3(0, 1.3, -40), 2], ["the end of the pier", Vector3(0, 1.3, -55), 2]]:
		for yaw: float in [PI, 0.0, PI * 0.5]:
			await _beach(0.25, 8.0, row[1], yaw)
			_check_way("%s, turned %.1f" % [row[0], yaw], row[2])
	# Far inland there's no swimming.
	await _beach(0.25, 8.0, Vector3(0, 0, 4))
	check(not scoop.way(bar).why.is_empty(), "far from the sea it says so: %s" % scoop.way(bar).why)
	# A deck over the water: they pop up over its edge. With a rail all round they can't.
	var rows: Array = []
	var id := 2
	for x in range(4, 8):
		for z in range(-15, -12):
			rows.append([id, "floor", Vector3i(x, 0, z), 0, Vector3.ZERO, 0.0, {}])
			id += 1
	scoop.reset()
	base.load_state(rows + [[1, ScoopData.BAR, Vector3i.ZERO, 0, Vector3(16.5, 1.3, -42.0), 0.0, {}]])
	bar = base.pieces[1]
	await wait(0.2)
	_check_way("a deck", 2)
	check(scoop.way(bar).hop.is_finite(), "they come up over the edge")
	for x in range(4, 8):
		for z in range(-15, -12):
			for d in 4:
				var side := Vector3i(x, 0, z) + Pieces.DIRS[d]
				if side.x < 4 or side.x > 7 or side.z < -15 or side.z > -13:
					rows.append([id, "rail", Vector3i(x, 0, z), d, Vector3.ZERO, 0.0, {}])
					id += 1
	scoop.reset()
	base.load_state(rows + [[1, ScoopData.BAR, Vector3i.ZERO, 0, Vector3(16.5, 1.3, -42.0), 0.0, {}]])
	bar = base.pieces[1]
	await wait(0.2)
	check(not scoop.way(bar).why.is_empty(), "with a rail all round nobody gets in")
	# Furniture in the way of the queue: it goes round, or gets shorter.
	await _beach(0.25)
	var w := scoop.way(bar)
	var had := w.spots.size()
	var second := w.spots[1]
	base._put(50, "chest", Vector3i.ZERO, 0, second, 0.0, {"items": {}})
	base._model(base.pieces[50])
	world.neighbours.built(base.pieces[50])
	while Time.get_ticks_msec() < w.looked + 520:
		await get_tree().physics_frame
	w = scoop.way(bar)
	check(w.why.is_empty() and w.spots.size() >= 2 and Array(w.spots).all(func(at: Vector3) -> bool: return at.distance_to(second) > 0.7), "a chest in the queue: it goes round it (%d, was %d)" % [w.spots.size(), had])


func _check_way(where: String, least: int) -> void:
	var w := scoop.way(bar)
	if not w.why.is_empty():
		check(false, "%s: %s" % [where, w.why])
		return
	var good := w.spots.size() >= least
	for i in w.spots.size():
		var at := w.spots[i]
		good = good and at.distance_to(bar.pos) > ScoopWay.FIRST_AT - 0.1 and not base.is_wet(at + Vector3.UP * 0.1)
		for j in i:
			good = good and at.distance_to(w.spots[j]) > 1.1
		for wide: float in [-1.0, 0.0, 1.0]:
			var trail := w.way_in(i, wide)
			if trail.is_empty():
				print("  no way in to ", at, " from ", w.land, " hop ", w.hop, " open ", w._open(w.land, at), " route ", world.neighbours.walk.route(w.land, at))
				good = false
				continue
			var back := w.way_out(at, i, wide)
			good = good and not trail.is_empty() and _dry_or_deep(trail) and _dry_or_deep(back)
			for k in range(1, trail.times.size()):
				good = good and trail.times[k] > trail.times[k - 1]
			for k in range(1, back.times.size()):
				good = good and back.times[k] > back.times[k - 1]
	check(good, "%s: a queue of %d, a way in and a way out" % [where, w.spots.size()])


## Never under the planks, never through the ground, and out of the counter's way.
func _dry_or_deep(trail: Dictionary) -> bool:
	for i in range(1, trail.points.size()):
		var a: Vector3 = trail.points[i - 1]
		var b: Vector3 = trail.points[i]
		for k in 5:
			var at := a.lerp(b, k / 5.0)
			var t: float = lerpf(trail.times[i - 1], trail.times[i], k / 5.0)
			if (at - bar.pos).slide(Vector3.UP).length() < 1.2:
				print("  through the counter at ", at)
				return false
			if t >= trail.wet.x and t <= trail.wet.y and absf(at.x) < 1.6 and at.z < -29.0 and at.z > -61.0:
				print("  under the pier at ", at)
				return false
	return true


## Fruit in, press, pour; honey in, scoop, scoop. All of it with the real keys.
func _making() -> void:
	await _beach()
	await _hold("cherry", 3)
	await _at(0)
	check(me().hands.prompt.begins_with("LMB  Put") and me().hands.prompt.contains("cherries in the press"), "the press asks for the cherries: %s" % me().hands.prompt.get_slice("\n", 0))
	await tap("reel")
	await until(func() -> bool: return int(_press().whole) == 1, 1.5)
	check(int(_press().whole) == 1 and Save.count("cherry") == 2, "a click puts one in, and it's gone from the pack")
	await _at(0)
	check(me().hands.prompt.begins_with("E  Press the cherries") and me().hands.keys.begins_with("LMB"), "now E presses, a click puts in more")
	await tap("interact")
	await until(func() -> bool: return int(_press().glasses) == ScoopData.EACH, 1.5)
	check(int(_press().glasses) == ScoopData.EACH and int(_press().whole) == 0, "one press, %d glasses in the jar" % ScoopData.EACH)
	await _at(0)
	check(me().hands.prompt.begins_with("E  Pour a glass of cherry juice"), me().hands.prompt.get_slice("\n", 0))
	await tap("interact")
	await until(func() -> bool: return Save.count("juice_cherry") == 1, 1.5)
	check(Save.count("juice_cherry") == 1 and me().held_item == "juice_cherry" and int(_press().glasses) == ScoopData.EACH - 1, "E pours one, and it's in the paw")
	# The wrong fruit has to wait.
	await _hold("lemon")
	await _at(0)
	if not Controls.block():                       # there the right button pours a glass instead, and says so
		await tap("reel")
	await wait(0.4)
	check(Save.count("lemon") == 1 and _press().fruit == "cherry" and me().hands.keys.contains("still cherry"), "a lemon doesn't go in with the cherries: %s" % me().hands.keys)
	await _hold("honey", 1)
	await _at(0)
	check(me().hands.prompt.begins_with("E  Pour"), "honey isn't for the press")
	# A tub.
	await _at(1)
	check(me().hands.prompt.begins_with("LMB  Make honey ice cream"), me().hands.prompt.get_slice("\n", 0))
	await tap("reel")
	await until(func() -> bool: return int(_tub(1).n) == ScoopData.EACH, 1.5)
	check(int(_tub(1).n) == ScoopData.EACH and Save.count("honey") == 0, "honey becomes %d scoops" % ScoopData.EACH)
	await _hold("cherry")
	await _at(2)
	await tap("reel")
	await until(func() -> bool: return int(_tub(2).n) == ScoopData.EACH, 1.5)
	_empty_paws()
	await _at(1)
	check(me().hands.prompt.begins_with("E  A scoop of honey on a cone"), me().hands.prompt.get_slice("\n", 0))
	await tap("interact")
	await until(func() -> bool: return me().held_item == "cone_honey", 1.5)
	await _at(2)
	check(me().hands.prompt.begins_with("E  Another scoop on top, cherry"), me().hands.prompt.get_slice("\n", 0))
	await tap("interact")
	await until(func() -> bool: return me().held_item == "cone_honey.cherry", 1.5)
	check(me().held_item == "cone_honey.cherry" and Save.count("cone_honey") == 0 and int(_tub(1).n) == ScoopData.EACH - 1 and int(_tub(2).n) == ScoopData.EACH - 1, "scoop, scoop: a cone with both")
	await _at(1)
	await tap("interact")
	await until(func() -> bool: return me().held_item == "cone_honey", 1.5)
	check(Save.count("cone_honey.cherry") == 1 and Save.count("cone_honey") == 1, "a third scoop goes on a new cone")
	# Eating it: cool for a while, and thirst comes half as fast.
	me().teleport(bar.pos + Vector3(-6, 0.3, -1))
	face(me().eye() + Vector3(-3, 1.0, 3))
	await wait(0.2)
	check(me().hands.keys == "LMB  Lick it", "in the paw it says: %s" % me().hands.keys)
	Save.food = 40.0
	Save.drink = 40.0
	await tap("reel")
	await wait(0.2)
	check(Save.buffs.has(ScoopData.COOL) and Save.drink > 45.0 and Save.food > 45.0 and Save.count("cone_honey") == 0, "a lick cools down")
	Rules.now.thirst = 1.0
	Save.drink = 50.0
	await wait(3.0)
	var cool := 50.0 - Save.drink
	Save.buffs.clear()
	Save.drink = 50.0
	await wait(3.0)
	Rules.now.thirst = 0.0
	check(cool > 0.0 and cool < (50.0 - Save.drink) * 0.6, "and you get thirsty half as fast (%.3f against %.3f)" % [cool, 50.0 - Save.drink])
	# A full pack.
	await _at(0)
	Save.pack = {}
	var i := 0
	for id: String in ["wood", "stone", "fibre", "plank", "rope", "sand", "glass", "copper", "scrap", "crystal", "gear", "circuit", "filament", "daisy", "poppy", "tulip", "bluebell", "lavender", "potato", "carrot", "pea", "pumpkin", "tomato", "charcoal", "sea_salt", "egg", "weed", "compost", "coconut", "candle", "rug", "sign", "pot", "vase", "chair", "bench"]:
		if i < Save.slots():
			Save.pack[id] = Items.STACK
			i += 1
	var left := int(_tub(1).n)
	said.clear()
	await _at(1)
	await tap("interact")
	await wait(0.5)
	check(int(_tub(1).n) == left and not said.is_empty() and said[-1].contains("full"), "with a full pack nothing gets lost: %s" % (said[-1] if not said.is_empty() else ""))


## One comes out of the sea, asks, gets it, pays and swims off.
func _swimmers() -> void:
	await _beach(0.20)
	Save.money = 100
	bar.data["press"] = {"fruit": "cherry", "whole": 2, "glasses": 0}
	bar.data["tubs"] = [{"id": "coconut", "n": 6}, {"id": "honey", "n": 6}]
	base._tell(bar)
	await wait(3.0)
	check(scoop.swimmers.is_empty(), "nobody comes to a counter nobody has touched")
	_empty_paws()
	await _at(0)
	await tap("interact")
	var v := await _one("coming", 6.0)
	check(not v.is_empty(), "press once, and somebody has seen it")
	if v.is_empty():
		return
	check(Scoop.in_water(v), "%s comes out of the sea" % ScoopPeople.name_of(v.who))
	var began := Clock.now
	v = await _one("queue", 45.0)
	check(not v.is_empty() and ScoopData.treat(v.want), "and asks for %s after %.0f s" % [ScoopData.one(v.want) if not v.is_empty() else "nothing", Clock.now - began])
	if v.is_empty():
		return
	scoop._bar(bar.id).wait = 9999.0
	# What they don't want stays ours.
	var wrong := "juice_cherry" if v.want != "juice_cherry" else "cone_honey"
	await _hold(wrong)
	await _face_swimmer(v)
	check(me().hands.prompt.contains("would like"), me().hands.prompt.get_slice("\n", 0))
	await tap("reel")
	await wait(0.4)
	check(Save.count(wrong) == 1 and v.phase == "queue", "a click with the wrong one gives nothing away")
	base.kitchen.exchange(bar, "serve", "swim", wrong, v.id)
	await wait(0.5)
	check(Save.count(wrong) == 1 and Save.money == 100, "and if it's sent anyway, it comes back")
	await _hold(v.want)
	await _face_swimmer(v)
	check(me().hands.prompt.begins_with("LMB  Hand it to"), me().hands.prompt.get_slice("\n", 0))
	var price := ScoopData.price(v.want)
	var want: String = v.want
	await tap("reel")
	await until(func() -> bool: return Save.money > 100, 2.0)
	check(Save.money == 100 + price and Save.count(want) == 0 and v.got == want, "they pay $%d at once" % price)
	check(v.phase == "going", "and walk back to the sea with it")
	var gone := await until(func() -> bool: return not scoop.swimmers.has(v.id), 60.0)
	check(gone, "and swim off")
	base.kitchen.exchange(bar, "serve", "swim", wrong, v.id)
	await wait(0.5)
	check(Save.count(wrong) >= 1 and Save.money == 100 + price, "once is once")
	# A whole queue: nobody stands in anybody, and when the first leaves the others move up.
	scoop._bar(bar.id).wait = 0.0
	scoop._bar(bar.id).touched = Clock.now
	var close := [99.0]
	var full := await until(func() -> bool:
		scoop._bar(bar.id).touched = Clock.now
		scoop._bar(bar.id).wait = minf(scoop._bar(bar.id).wait, 1.5)
		var list: Array = scoop.swimmers.values()
		for a in list.size():
			for b in a:
				var p: Vector3 = NeighbourPose.read(list[a].plan).at
				var q: Vector3 = NeighbourPose.read(list[b].plan).at
				close[0] = minf(close[0], p.distance_to(q))
		return scoop.queue_of(bar.id).filter(func(o: Dictionary) -> bool: return o.phase == "queue").size() >= 4, 90.0)
	check(full, "four in the queue")
	check(close[0] > 0.8, "nobody closer than %.2f m to anybody on the way" % close[0])
	scoop._bar(bar.id).wait = 9999.0
	var line := scoop.queue_of(bar.id)
	var second: Dictionary = line[1]
	scoop._leave(line[0], scoop.way(bar))
	var near := [99.0]
	await until(func() -> bool:
		for o: Dictionary in line.slice(1):
			near[0] = minf(near[0], (NeighbourPose.read(o.plan).at as Vector3).distance_to(NeighbourPose.read(line[0].plan).at))
		return line[0].phase == "gone", 8.0)
	check((NeighbourPose.read(second.plan).at as Vector3).distance_to(scoop.way(bar).spots[0]) < 0.2, "the next one moves up")
	check(near[0] > 0.8, "whoever leaves goes round the others (%.2f m)" % near[0])


func _patience() -> void:
	await _beach(0.20)
	bar.data["tubs"] = [{"id": "coconut", "n": 6}, {"id": "", "n": 0}]
	base._tell(bar)
	scoop.touched(1, bar)
	var v := await _one("queue", 50.0)
	scoop._bar(bar.id).wait = 9999.0
	check(not v.is_empty(), "somebody waits")
	v.wait = ScoopData.PATIENT - 1.0
	check(await until(func() -> bool: return v.phase == "going", 4.0), "somebody who waited long goes for a swim, nothing more")
	# The last scoop goes to somebody else: they choose again.
	await _beach(0.20)
	bar.data["tubs"] = [{"id": "coconut", "n": 6}, {"id": "", "n": 0}]
	base._tell(bar)
	scoop.touched(1, bar)
	v = await _one("queue", 50.0)
	scoop._bar(bar.id).wait = 9999.0
	bar.data["tubs"] = [{"id": "", "n": 0}, {"id": "honey", "n": 4}]
	base._tell(bar)
	check(await until(func() -> bool: return String(v.want).begins_with("cone_honey"), 12.0), "with the coconut gone they take honey")
	bar.data["tubs"] = [{"id": "", "n": 0}, {"id": "", "n": 0}]
	base._tell(bar)
	check(await until(func() -> bool: return v.phase == "going", 40.0), "and with nothing left they swim another round")
	# At night there's nobody.
	await _beach(0.75)
	bar.data["tubs"] = [{"id": "coconut", "n": 6}, {"id": "", "n": 0}]
	scoop.touched(1, bar)
	await wait(5.0)
	check(scoop.swimmers.is_empty() and scoop.hands.why_nobody(bar).contains("night"), "at night it says: %s" % scoop.hands.why_nobody(bar))
	# Nor while nobody is there.
	await _beach(0.20)
	bar.data["tubs"] = [{"id": "coconut", "n": 6}, {"id": "", "n": 0}]
	scoop.touched(1, bar)
	me().teleport(Vector3(0, 12.6, 14))
	await wait(6.0)
	check(scoop.swimmers.is_empty(), "nobody comes while you're away")


## Taken away in the middle, built in the way, a ship over their heads.
func _trouble() -> void:
	await _beach(0.20)
	bar.data["tubs"] = [{"id": "coconut", "n": 6}, {"id": "honey", "n": 6}]
	base._tell(bar)
	scoop.touched(1, bar)
	await until(func() -> bool:
		scoop._bar(bar.id).touched = Clock.now
		scoop._bar(bar.id).wait = minf(scoop._bar(bar.id).wait, 1.5)
		return scoop.swimmers.size() >= 3 and scoop.queue_of(bar.id).any(func(o: Dictionary) -> bool: return o.phase == "queue"), 60.0)
	check(scoop.swimmers.size() >= 3, "three on their way or here")
	base._remove(bar.id)
	await wait(1.0)
	check(scoop.swimmers.values().all(func(o: Dictionary) -> bool: return o.phase == "going"), "the counter is taken away: they turn round")
	check(await until(func() -> bool: return scoop.swimmers.is_empty(), 70.0), "and all swim home")
	# Something built where they stand.
	await _beach(0.20)
	bar.data["tubs"] = [{"id": "coconut", "n": 6}, {"id": "honey", "n": 6}]
	base._tell(bar)
	scoop.touched(1, bar)
	var v := await _one("queue", 50.0)
	scoop._bar(bar.id).wait = 9999.0
	var at := scoop.way(bar).spots[0]
	base._put(60, "chest", Vector3i.ZERO, 0, at + Vector3(0.2, 0, 0), 0.0, {"items": {}})
	base._model(base.pieces[60])
	world.neighbours.built(base.pieces[60])
	await wait(4.0)
	check(v.phase == "queue" and (NeighbourPose.read(v.plan).at as Vector3).distance_to(at) > 0.6, "a chest on their feet: they stand somewhere else")
	# The host doesn't believe everything.
	Save.money = 0
	scoop._squeeze.rpc_id(1, 60)
	base.kitchen.exchange(bar, "take", "scoop", "cone_cherry", 1)
	await wait(0.5)
	check(Save.count("cone_cherry") == 0, "no cherry in the tub, no cherry cone")
	base.kitchen.exchange(bar, "take", "scoop", "juice_cherry", 0)
	await wait(0.5)
	check(Save.count("juice_cherry") == 0, "and no juice from an empty jar")
	me().teleport(bar.pos + Vector3(12, 1, 0))
	await wait(0.2)
	base.kitchen.exchange(bar, "take", "scoop", "cone_coconut", 1)
	await wait(0.5)
	check(Save.count("cone_coconut") == 0, "nor from twelve metres away")


## One for a neighbour, and one for an islander.
func _treats() -> void:
	await _beach(0.30)
	var f := preload("res://tests/neighbour_fixture.gd").new()
	f.next = 2
	var home: Dictionary = f.room(Vector3i(-2, 0, -14), 0)
	base.load_state([[1, ScoopData.BAR, Vector3i.ZERO, 0, bar.pos, PI, {}]] + f.rows)
	bar = base.pieces[1]
	base.kitchen.send_to(1)
	await wait(0.3)
	var nb := world.neighbours
	var mat: int = home.mat
	nb.rooms.index()
	nb._arrive(mat, "fig", nb.rooms.inspect(base.pieces[mat], true))
	nb.homes[mat].phase = "seat"
	nb.homes[mat].plan = NeighbourPose.still(base.pieces[mat].pos + Vector3(0.4, 0, 0), NeighbourPose.WAIT)
	nb.publish(mat)
	nb.talk.join(1, {})
	Save.neighbour_book = {}
	await wait(0.5)
	await _hold("cone_cherry", 2)
	var where := scoop.taker_at(mat)
	check(where.is_finite(), "Fig stands by the door")
	me().teleport(where + Vector3(1.9, 0.05, 0))
	face(where + Vector3.UP * 0.75)
	await wait(0.15)
	face(where + Vector3.UP * 0.75)
	await wait(0.1)
	check(me().hands.prompt.begins_with("LMB  Give Fig the cone") and me().hands.prompt.contains("E  Talk to Fig"), "%s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(0.6)
	check(Save.count("cone_cherry") == 1 and int(Save.neighbour_book.get("fig", 0)) == 1, "Fig takes it, and likes you a bit more")
	await tap("reel")
	await wait(0.6)
	check(Save.count("cone_cherry") == 1 and said[-1].contains("today"), "one a day: %s" % said[-1])
	# An islander, on their island.
	var site: IsleSite = world.isles.sites.values()[0]
	var spot := -1 - site.index
	check(not scoop.taker(spot).is_empty() and scoop.taker_at(spot).is_finite(), "%s could have one too" % scoop.taker_name(spot))
	me().teleport(scoop.taker_at(spot) + Vector3(1.8, 0.4, 0))
	await wait(0.4)
	base.kitchen.exchange(bar, "serve", "treat", "cone_cherry", spot)
	await wait(0.6)
	check(Save.count("cone_cherry") == 0 and world.isles.quests.day_seen(world.isles.quests._books[1], "given", scoop.taker(spot)), "%s takes it as a present" % scoop.taker_name(spot))


func _seasons() -> void:
	var gaps: Array = []
	for season in 4:
		await _beach(0.30, season * Seasons.LENGTH + 2.0)
		gaps.append(scoop.gap())
	print("  seconds between swimmers at noon, spring to winter: ", gaps)
	check(gaps[1] < gaps[0] and gaps[0] < gaps[2] and gaps[2] < gaps[3], "most of them in summer, few in winter")
	check(Scoop.cold_out(), "it's winter")
	bar.data["press"] = {"fruit": "apple", "whole": 0, "glasses": 3}
	base._tell(bar)
	check(ScoopData.menu(bar, true) == ["warm_apple"], "then they ask for warm juice")
	await _hold("juice_apple")
	await _at(3)
	check(me().hands.prompt.begins_with("E  Warm it up"), me().hands.prompt.get_slice("\n", 0))
	await tap("interact")
	await until(func() -> bool: return me().held_item == "warm_apple", 1.5)
	check(me().held_item == "warm_apple" and Save.count("juice_apple") == 0, "the copper plate warms it")
	me().teleport(bar.pos + Vector3(-6, 0.3, -1))
	face(me().eye() + Vector3(-3, 1.0, 3))
	await wait(0.2)
	Save.drink = 30.0
	await tap("reel")
	await wait(0.2)
	check(Save.buffs.has("warm"), "and warms whoever drinks it")
	await _beach(0.30, 9.0)
	await _hold("juice_apple")
	check(me().hands != null and scoop.hands.part(me().hands, bar) < 3, "in summer there's no warm plate")


## Taking it down: everything that was in it comes along.
func _down() -> void:
	await _beach()
	Ideas.grant("scoop")
	bar.data["press"] = {"fruit": "cherry", "whole": 2, "glasses": 3}
	bar.data["tubs"] = [{"id": "honey", "n": 4}, {"id": "honey", "n": 1}]
	base._tell(bar)
	await wait(0.2)
	Save.pack = {}
	var why := base.take_down(bar.id)
	await until(func() -> bool: return not base.pieces.has(1), 2.0)
	check(why.is_empty() and (Save.count("plank") == 6 or Save.count("piece:scoop_bar") == 1) and Save.count("cherry") == 2 and Save.count("juice_cherry") == 3 and Save.count("cone_honey") == 5, "all of it comes back: %s" % Save.pack)
	# And up again by hand, with the hammer.
	Save.give({"plank": 6, "glass": 2, "fibre": 4})
	var at := Vector3(6.0, world.terrain.height(6.0, -21.0), -21.0)
	me().teleport(at + Vector3(0, 0.2, 3.0))
	await wait(0.3)
	check(base.build(ScoopData.BAR, Vector3i.ZERO, 0, at, PI).is_empty(), "and it goes up again")
	await until(func() -> bool: return base.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == ScoopData.BAR), 2.0)
	check(base.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == ScoopData.BAR), "the host agrees")
	# A save written and read again.
	for p: Base.Piece in base.pieces.values():
		if p.kind == ScoopData.BAR:
			p.data["tubs"] = [{"id": "lemon", "n": 3}, {"id": "", "n": 0}]
	world.save_world()
	base.load_state([])
	world.load_world()
	await wait(0.2)
	check(base.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == ScoopData.BAR and int(ScoopData.tubs(p)[0].n) == 3), "what's in it is still in it after a night's sleep")


## A whole day at the counter for one pair of paws: how many come, what they pay, and what the
## fruit in it is worth at the shop. Every move takes the bot a second, about what it takes a person.
func _econ() -> void:
	for row: Array in [["a spring day", 0, 0.0], ["a summer day", 1, 0.0], ["a winter day", 3, 0.0], ["summer, an hour before noon only", 1, 0.17]]:
		await _beach(0.03 if row[2] == 0.0 else 0.25, row[1] * Seasons.LENGTH + 2.0)
		Save.money = 0
		var used := 0
		var guests := 0
		var busy := 0.0
		var day := Clock.day()
		var from := Clock.now
		var stop := Clock.DAY * (day - 1 + 0.72) if row[2] == 0.0 else from + 180.0
		me().teleport(bar.node.to_global(Vector3(1.6, 0.1, 1.0)))
		scoop.touched(1, bar)
		while Clock.now < stop:
			me().teleport(bar.node.to_global(Vector3(1.6, 0.1, 1.0)))
			var pr := ScoopData.press(bar)
			var need := ""
			var spot := 0
			if int(pr.whole) == 0:
				need = "cherry"
			elif int(_tub(1).n) <= 2:
				need = "honey"
				spot = 1
			elif int(_tub(2).n) <= 2:
				need = "lemon"
				spot = 2
			if not need.is_empty():
				await _hold(need)
				used += CafeMenu.value_of(need)
				base.kitchen.exchange(bar, "serve", "scoop", need, spot)
				busy += 1.0
				await wait(1.0)
				continue
			var list := scoop.queue_of(bar.id).filter(func(o: Dictionary) -> bool: return o.phase == "queue" and not String(o.want).is_empty())
			if list.is_empty():
				await wait(0.5)
				if Clock.now - float(scoop._bar(bar.id).touched) > 60.0:
					scoop.touched(1, bar)           # a look into the jar now and then
				continue
			var v: Dictionary = list[0]
			var want: String = v.want
			var began := Clock.now
			await _make(want)
			if v.phase == "queue" and Save.count(want) > 0:
				me().hold_item(want)
				await get_tree().physics_frame
				base.kitchen.exchange(bar, "serve", "swim", want, v.id)
				await wait(1.0)
				guests += 1
			busy += Clock.now - began
		var minutes := (Clock.now - from) / 60.0
		print("  %s: %d swimmers, $%d in %.1f min of daylight, $%.0f a minute of a 14 minute day, $%d of it fruit, %.0f s of work, %.1f s each, $%.0f for a minute of work" % [row[0], guests, Save.money, minutes, Save.money / (14.0 if row[2] == 0.0 else minutes), used, busy, busy / maxf(1.0, guests), Save.money / maxf(0.1, busy / 60.0)])


## Whatever it takes to have this in the paw, a second for each move.
func _make(item: String) -> void:
	var parts := ScoopData.parts(item)
	if ScoopData.kind_of(item) != "cone":
		if int(_press().glasses) == 0:
			await wait(0.2)
			scoop.squeeze(bar)
			await wait(1.0)
		base.kitchen.exchange(bar, "take", "scoop", "juice_" + parts[0], 0)
		await wait(1.0)
		if ScoopData.kind_of(item) == "warm":
			base.kitchen.exchange(bar, "serve", "scoop", "juice_" + parts[0], 3)
			await wait(1.0)
		return
	var tub := 1 if _tub(1).id == parts[0] else 2
	base.kitchen.exchange(bar, "take", "scoop", "cone_" + parts[0], tub)
	await wait(1.0)
	if parts.size() == 2:
		base.kitchen.exchange(bar, "serve", "scoop", "cone_" + parts[0], 1 if _tub(1).id == parts[1] else 2)
		await wait(1.0)


## What it costs with 32 players and two full queues. Not a test, --part=speed.
func _speed() -> void:
	await _beach(0.25)
	var other := base._next_id
	base._add(other, ScoopData.BAR, Vector3i.ZERO, 0, Vector3(14.0, world.terrain.height(14.0, -20.0), -20.0), PI, {}, true)
	for i in 31:
		Net.roster[40 + i] = {"name": "Moss", "color": 3, "look": {"character": Wardrobe.of_animal("fox"), "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
		Net.people[40 + i] = {"token": str(40 + i).sha256_text()}
	Net.roster_changed.emit()
	await wait(0.5)
	var began := Time.get_ticks_usec()
	for i in 10:
		scoop._ways.clear()
		scoop.way(bar)
	print("  finding the way: %.2f ms" % ((Time.get_ticks_usec() - began) / 10000.0))
	for p: Base.Piece in [bar, base.pieces[other]]:
		bar = p
		p.data["press"] = {"fruit": "cherry", "whole": 2, "glasses": 6}
		p.data["tubs"] = [{"id": "honey", "n": 6}, {"id": "lemon", "n": 6}]
		var names := ScoopPeople.SWIMMERS.keys()
		for i in mini(5, scoop.way(p).spots.size()):
			_stands(i, names[(i + p.id * 5) % names.size()], "cone_honey.lemon")
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.look_at_from_position(bar.pos + Vector3(-4, 3, -14), bar.pos)
	cam.make_current()
	await wait(1.0)
	for row: Array in [["drawing", scoop.view._process], ["looking around", func(_d: float) -> void: scoop.view._look_around(cam.global_position)], ["the host's tick", func(_d: float) -> void:
			scoop._tick = 0.0
			scoop._physics_process(0.25)], ["the show without a stage", world.cafe.show._process]]:
		began = Time.get_ticks_usec()
		for i in 200:
			row[1].call(1.0 / 60.0)
		print("  %s: %.3f ms (%d swimmers)" % [row[0], (Time.get_ticks_usec() - began) / 200000.0, scoop.swimmers.size()])
	for id: int in Net.roster.keys():
		if id != Net.my_id():
			Net.roster.erase(id)
	Net.roster_changed.emit()


# ------------------------------------------------------------------ with a friend

func _signal(what: String, value := "ready") -> void:
	var f := FileAccess.open(_sync.path_join(what + ".tmp"), FileAccess.WRITE)
	f.store_string(value)
	f.close()
	DirAccess.rename_absolute(_sync.path_join(what + ".tmp"), _sync.path_join(what))


func _await_signal(what: String, seconds := 40.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(_sync.path_join(what)), seconds)


func _word(what: String) -> String:
	return FileAccess.get_file_as_string(_sync.path_join(what))


## Somebody who already stands in the queue and wants this.
func _stands(i: int, who: String, want: String) -> Dictionary:
	var w := scoop.way(bar)
	scoop._serial += 1
	var plan := Scoop._plan({"points": PackedVector3Array([w.spots[i]]), "times": PackedFloat32Array([0.0])}, w.heads[i])
	var v := {"id": scoop._serial, "bar": bar.id, "who": who, "phase": "queue", "plan": plan, "came": Scoop._plan(w.way_in(i, 0.0), w.heads[i]), "want": want, "got": "", "at": Clock.now, "spot": i, "wide": 0.0, "t": 0.0, "wait": -900.0, "said": -900.0}
	scoop.swimmers[v.id] = v
	scoop._publish(v)
	return v


func _host() -> void:
	Net.profile_folder = _sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(PORT)
	var error := Net.host({"port": port, "keep_packs": "server"})
	check(error.is_empty(), "opened a world")
	if not error.is_empty():
		_signal("failed")
		return
	await _beach(0.12)
	bar.data["press"] = {"fruit": "cherry", "whole": 0, "glasses": 1}
	bar.data["tubs"] = [{"id": "honey", "n": 3}, {"id": "", "n": 0}]
	base._tell(bar)
	scoop._bar(1).wait = 99999.0
	var first := _stands(0, "hob", "cone_honey")
	var second := _stands(1, "dot", "juice_cherry")
	_signal("ids", JSON.stringify({"first": first.id, "second": second.id}))
	_signal("port", str(port))
	check(await until(func() -> bool: return world.players.size() == 2, 40.0), "a friend joined")
	me().teleport(bar.node.to_global(Vector3(-1.7, 0.1, 0.6)))
	# One glass left, and two paws.
	check(await _await_signal("ready_last", 40.0), "Moss wants the last glass too")
	Save.pack = {}
	_signal("go_last")
	base.kitchen.exchange(bar, "take", "scoop", "juice_cherry", 0)
	await wait(1.2)
	_signal("mine", str(Save.count("juice_cherry")))
	check(await _await_signal("last", 20.0) and _word("last").to_int() + Save.count("juice_cherry") == 1 and int(_press().glasses) == 0, "one glass, one paw: %d for me, %s for Moss" % [Save.count("juice_cherry"), _word("last")])
	# Moss puts the fruit in, I press, Moss pours.
	check(await until(func() -> bool: return int(_press().whole) == 1, 20.0), "Moss put a cherry in")
	scoop.squeeze(bar)
	check(await until(func() -> bool: return int(_press().glasses) == ScoopData.EACH, 4.0), "I press it")
	_signal("pressed")
	# Both of us hold what Hob wants.
	check(await _await_signal("both", 30.0), "Moss has a cone for Hob")
	Save.pack = {}
	Save.money = 0
	await _hold("cone_honey")
	await wait(0.4)
	_signal("go_serve")
	base.kitchen.exchange(bar, "serve", "swim", "cone_honey", first.id)
	await wait(1.4)
	_signal("served", str(Save.count("cone_honey")))
	check(await _await_signal("served_too", 20.0) and _word("served_too").to_int() + Save.count("cone_honey") == 1, "Hob takes one of them, the other stays whose it was (%d and %s)" % [Save.count("cone_honey"), _word("served_too")])
	check(Save.money == 3 and first.phase == "going", "we both worked, so we both get a part: $%d" % Save.money)
	check(await _await_signal("juice", 30.0) and second.phase == "going", "Moss hands Dot her juice")
	# Somebody who comes back sees who stands there.
	var third := _stands(0, "otis", "cone_honey")
	_signal("third", str(third.id))
	check(await _await_signal("left", 60.0) and await until(func() -> bool: return world.players.size() == 1, 15.0), "Moss leaves")
	check(await _await_signal("back", 60.0), "and comes back")
	_signal("done")
	await _await_signal("guest_done", 20.0)


func _guest() -> void:
	Save.player_name = "Moss"
	if not await _await_signal("port", 120.0):
		check(false, "the host never opened")
		return
	var ids: Dictionary = JSON.parse_string(_word("ids"))
	var first := int(ids.first)
	var second := int(ids.second)
	var address := "127.0.0.1:" + _word("port")
	check(Net.join(address).is_empty(), "joining")
	check(await until(func() -> bool: return is_instance_valid(me()) and base.kitchen._next > 0 and base.pieces.has(1) and scoop.swimmers.has(second), 40.0), "the counter and its queue are there")
	Controls.set_menu_open(false)
	bar = base.pieces[1]
	check(scoop.swimmers[first].want == "cone_honey" and scoop.view.actors.has(first) and scoop.view._bubbles.has(first), "Hob would like a honey cone, everybody can see it")
	check(int(_press().glasses) == 1 and int(_tub(1).n) == 3, "one glass and three scoops")
	me().teleport(bar.node.to_global(Vector3(1.7, 0.1, 0.9)))
	await wait(0.8)
	_signal("ready_last")
	await _await_signal("go_last", 30.0)
	base.kitchen.exchange(bar, "take", "scoop", "juice_cherry", 0)
	await _await_signal("mine", 20.0)
	await wait(0.6)
	check(Save.count("juice_cherry") + _word("mine").to_int() == 1, "the last glass: %d for me" % Save.count("juice_cherry"))
	_signal("last", str(Save.count("juice_cherry")))
	await wait(0.6)
	Save.pack.erase("juice_cherry")
	await _hold("cherry")
	await wait(0.5)
	base.kitchen.exchange(bar, "serve", "scoop", "cherry", 0)
	check(await _await_signal("pressed", 30.0), "Hazel pressed it")
	check(await until(func() -> bool: return int(_press().glasses) == ScoopData.EACH, 5.0), "and I see the glasses")
	await wait(0.4)
	base.kitchen.exchange(bar, "take", "scoop", "juice_cherry", 0)
	check(await until(func() -> bool: return Save.count("juice_cherry") == 1, 5.0), "I pour one %s" % str(said.slice(-3)))
	await wait(0.4)
	base.kitchen.exchange(bar, "take", "scoop", "cone_honey", 1)
	check(await until(func() -> bool: return Save.count("cone_honey") == 1 and int(_tub(1).n) == 2, 5.0), "and a scoop of honey")
	Save.money = 0
	me().hold_item("cone_honey")
	await wait(0.6)
	_signal("both")
	await _await_signal("go_serve", 20.0)
	base.kitchen.exchange(bar, "serve", "swim", "cone_honey", first)
	await _await_signal("served", 20.0)
	await wait(0.6)
	_signal("served_too", str(Save.count("cone_honey")))
	check(Save.count("cone_honey") + _word("served").to_int() == 1 and Save.money == 3, "one cone for Hob, and my part of what he paid: $%d" % Save.money)
	# The same request again, as after a bad line.
	base.kitchen._exchange.rpc_id(1, 1, "serve", "swim", "cone_honey", first, base.kitchen._next - 1, "ab".repeat(12), {})
	await wait(0.6)
	check(Save.money == 3, "asking twice pays once")
	me().hold_item("juice_cherry")
	await wait(0.6)
	base.kitchen.exchange(bar, "serve", "swim", "juice_cherry", second)
	check(await until(func() -> bool: return Save.count("juice_cherry") == 0 and Save.money == 7, 5.0), "a juice for Dot ($%d now)" % Save.money)
	check(await until(func() -> bool: return scoop.view._treats.has(second), 5.0), "and she drinks it on the way")
	_signal("juice")
	await _await_signal("third", 20.0)
	var third := _word("third").to_int()
	check(await until(func() -> bool: return scoop.swimmers.has(third), 5.0), "Otis comes")
	Net.leave()
	await wait(1.0)
	_signal("left")
	await wait(1.5)
	check(Net.join(address).is_empty(), "back again")
	check(await until(func() -> bool: return is_instance_valid(me()) and base.kitchen._next > 0 and base.pieces.has(1) and scoop.swimmers.has(third) and scoop.view.actors.has(third), 40.0), "Otis still waits for his cone")
	check(Save.money == 7, "and my money is what it was: $%d" % Save.money)
	_signal("back")
	await _await_signal("done", 20.0)
	_signal("guest_done")
