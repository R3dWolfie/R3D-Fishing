extends Bot
## tools/test.sh couple: paw in paw, noses, two on a seat, a dance, belonging together and what two
## people leave for each other: alone first, then a host, a guest and a third who comes later.

const Alive := preload("res://tests/alive.gd")
const PORT := 24963
const PIER := Vector3(0.0, 1.35, -48.0)
const DAY := 86400

var t: Together
var s: Sweet
var sync := ""
var noted: Array[String] = []


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	t = world.together
	s = t.sweet
	t.noted.connect(func(line: String) -> void: noted.append(line))
	match role:
		"host": await _host()
		"guest": await _guest()
		"late": await _late()
		_: await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _mark(name_: String) -> void:
	FileAccess.open(sync.path_join(name_), FileAccess.WRITE).store_8(1)


func _until_mark(name_: String, seconds := 30.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(sync.path_join(name_)), seconds)


func _calm() -> void:
	world.lurker.set_physics_process(false)
	world.neighbours.set_physics_process(false)
	Controls.set_menu_open(false)


func _named(who: String) -> Player:
	for p: Player in world.players.values():
		if Net.name_of(p.id) == who:
			return p
	return null


## Letters in the air over a bed.
static func _zeds(bed: Base.Piece) -> int:
	return bed.parts.dream.get_children().filter(func(z: Node3D) -> bool: return z.visible).size() if bed.parts.has("dream") else 0


func _look_at(p: Player) -> void:
	face(Together.chest(p))


func _prompt(words: String, seconds := 4.0) -> bool:
	return await until(func() -> bool: return me().hands.prompt.contains(words), seconds)


## Looks at somebody until the words are there: they move a little.
func _prompt_at(p: Player, words: String, seconds := 5.0) -> bool:
	return await until(func() -> bool:
		_look_at(p)
		return me().hands.prompt.contains(words), seconds)


func _empty_hand() -> void:
	Save.hotbar[Save.hot] = ""
	me()._take_up()


func _gap(q: Player) -> float:
	return Vector2(q.global_position.x - me().global_position.x, q.global_position.z - me().global_position.z).length()


func _kind(peer: int) -> int:
	var tie := s.tie_of(peer)
	return tie.kind if tie != null else Sweet.NONE


# ------------------------------------------------------------------ alone

func _solo() -> void:
	Save.player_name = "Clover"
	_calendar()
	_papers()
	_flowers()
	_bodies()
	Net.play_solo()
	await wait(0.4)
	_calm()
	me().teleport(PIER)
	await wait(0.3)
	check(CoupleThings.RECIPES.all(func(r: Dictionary) -> bool: return r in Items.RECIPES), "everything two people give each other can be made")
	check(not Settings.row("close").is_empty() and Settings.now.close == Sweet.EVERYONE, "there's a setting for who may ask")
	await _edge()
	await _coming_along()
	await _seats()
	await _room_for_words()
	await _close_together()
	await _on_the_ground()
	await _alone_things()
	await _keeping()


func _calendar() -> void:
	var from := int(Time.get_unix_time_from_datetime_string("2026-01-31T12:00:00")) - Pairs._zone()
	check(Pairs.days(from, from + 100) == 0 and Pairs.days(from, from + DAY) == 1 and Pairs.days(from, from + 23 * DAY) == 23, "days are counted by the calendar")
	check(Pairs.day_words(0) == "since today" and Pairs.day_words(1) == "for a day" and Pairs.day_words(12) == "for 12 days", "and said like a person would")
	var said := {}
	for n in range(1, 760):
		var line := Pairs.occasion(from, from + n * DAY)
		if line:
			said[n] = line
	check(said.get(7, "") == "A week together today" and said.get(100, "") == "100 days together today", "a week and a hundred days are something")
	check(said.get(28, "") == "A month together today" and said.get(59, "") == "2 months together today", "the 31st falls on the last day of a shorter month: %s" % [said.keys().slice(0, 5)])
	check(said.get(365, "") == "A year together today" and said.get(730, "") == "2 years together today" and said.size() < 30, "a year is a year, and most days are just days: %d of 760" % said.size())
	check(Pairs.date(from) == "31 January 2026", "the date reads plainly: %s" % Pairs.date(from))


func _papers() -> void:
	var good := {"id": "ab".repeat(12), "a": "1".repeat(64), "b": "2".repeat(64), "an": "Clover", "bn": "Hazel", "word": 1.0, "since": 1.7e9}
	var clean := Pairs.tidy(good)
	check(clean.word == 1 and clean.since is int and clean.ga == "woven_bracelet", "a pair out of a file is whole again")
	var bad: Array = [null, 4, {}, [], {"id": 3}]
	for change: Array in [["a", "short"], ["b", good.a], ["since", INF], ["since", "today"], ["word", NAN], ["id", "zz".repeat(12)]]:
		var one := good.duplicate()
		one[change[0]] = change[1]
		bad.append(one)
	check(bad.all(func(b: Variant) -> bool: return Pairs.tidy(b).is_empty()), "nonsense isn't a pair")
	var long := good.duplicate()
	long.an = "x".repeat(80) + "\n"
	long.word = 77
	check(Pairs.tidy(long).an.length() == 16 and Pairs.tidy(long).word == 2, "names and words are kept in bounds")
	check(LoveNotes.clean("  hi\n\n    E  do this\t ") == "hi E do this", "a note is one quiet line: '%s'" % LoveNotes.clean("  hi\n\n    E  do this\t "))
	check(LoveNotes.clean("x".repeat(900)).length() == LoveNotes.LONG and LoveNotes.clean("[b]%s{0}[/b]") == "[b]%s{0}[/b]", "short, and nothing in it means anything")
	check(Pairs.tidy_notes([4, {"text": " "}, {"text": "hello", "from": "Moss"}]).size() == 1, "kept notes are tidied too")


func _flowers() -> void:
	var was := Save.pack.duplicate()
	Save.pack = {"daisy": 3, "poppy": 4}
	check(CoupleThings.tie("daisy") == "bouquet_daisy" and Save.count("daisy") == 0 and Save.count("poppy") == 2 and Save.count("bouquet_daisy") == 1, "five flowers make a bunch, first the one in the paw")
	Save.pack = {"daisy": 2, "poppy": 2, "tulip": 1}
	check(CoupleThings.tie("tulip") == "bouquet" and Save.count("bouquet") == 1, "a mixed one is a mixed one")
	Save.pack = {"daisy": 4}
	check(CoupleThings.tie("daisy") == "" and Save.count("daisy") == 4, "four aren't enough, and stay flowers")
	check(HandOver.givable("bouquet_daisy") and Hotbar.fits("bouquet") and Items.LIST.bouquet_daisy.place == "jug_of_daisy" and Pieces.LIST.has("jug_of_daisy"), "a bunch can be given, and stands in a jug")
	for id: String in CoupleThings.ITEMS.keys() + ["bouquet", "bouquet_plum_bell"]:
		var mesh := Items.mesh_of(id)
		check(mesh != null and mesh.get_surface_count() > 0 and Items.LIST[id].has("about"), "%s has a shape and says what it's for" % id)
	Save.pack = was


## Every size, hat and pair of wings: noses reach each other and paws meet.
func _bodies() -> void:
	var looks: Array = []
	for animal: String in Wardrobe.ANIMALS:
		looks.append(Wardrobe.of_animal(animal))
	for body: String in Wardrobe.SHAPES.body:
		var one := Wardrobe.of_animal("cat")
		one.body = body
		one.wear = {"hat": ["witch_hat", 6], "back": ["moth_wings", 5], "top": ["big_hoodie", 9]}
		looks.append(one)
	var critters: Array[Critter] = []
	for look: Dictionary in looks:
		var c := Critter.new()
		c.look = Wardrobe.tidy(look)
		add_child(c)
		critters.append(c)
	var nose_ok := true
	var paws_ok := true
	var worst := 0.0
	for c in critters:
		var size := ClosePose.size_of(c)
		if (size.nose as Vector3).z > -0.38 or (size.nose as Vector3).z < -0.80 or ClosePose.half(c) < 0.5 or ClosePose.half(c) > 0.8:
			print("NOTE ", c.look.animal, " ", c.look.body, " ", size)
		nose_ok = nose_ok and (size.nose as Vector3).z < -0.38 and (size.nose as Vector3).z > -0.80 and ClosePose.half(c) >= 0.5 and ClosePose.half(c) < 0.80
		c._process(0.016)
		for i in 2:
			var to := c.global_position + Vector3(0.55 * (-1.0 if i == 0 else 1.0), 0.52, -0.08)
			ClosePose.arm_to(c, i, to, 1.0)
			var paw: Vector3 = c._arms[i].global_transform * (c.fig.hands[i] * 1.06)
			worst = maxf(worst, paw.distance_to(to))
			paws_ok = paws_ok and paw.distance_to(to) < 0.03
		ClosePose.shut_eyes(c, 1.0)
		ClosePose.let_be(c)
		paws_ok = paws_ok and c._eyes.visible and c._arms[0].basis.is_equal_approx(Basis.IDENTITY)
	check(nose_ok, "everybody has a nose where a nose should be, %d looks" % critters.size())
	check(paws_ok, "every paw ends where the other one is, %.3f m off at most" % worst)
	for c in critters:
		c.queue_free()


func _edge() -> void:
	_empty_hand()
	me().teleport(Vector3(1.25, Scenery.DECK + 0.05, -55.0))
	await wait(0.3)
	me().yaw = -PI * 0.5
	me().pitch = -0.2
	await wait(0.3)
	check(not me().hands.prompt.contains("Sit"), "looking out to sea there's no word about sitting")
	me().pitch = -0.95
	check(await _prompt("E  Sit on the edge"), "looking down over the edge you can sit there")
	await tap("interact")
	await wait(0.3)
	check(me().sitting and t.snug.edges.has(1) and absf(me().global_position.y - (Scenery.DECK - Snug.EDGE_LOW)) < 0.08, "with the legs over it")
	await tap("up")
	await wait(0.3)
	check(not me().sitting and not t.snug.edges.has(1) and me().is_on_floor(), "and up again, on the pier")


func _seats() -> void:
	world.base._add(500, "sofa", Vector3i.ZERO, 0, PIER + Vector3(0, -0.05, -3), 0.0, {}, false)
	world.base._add(501, "stool", Vector3i.ZERO, 0, PIER + Vector3(1.4, -0.05, -3), 0.0, {}, false)
	world.base._add(502, Picnic.KIND, Vector3i.ZERO, 0, PIER + Vector3(0, -0.05, 3.5), 0.0, {}, false)
	world.base._add(503, Bedding.TWO, Vector3i.ZERO, 0, PIER + Vector3(0, -0.05, -7), 0.0, {}, false)
	me().teleport(PIER)
	await wait(0.2)
	var sofa: Base.Piece = world.base.pieces[500]
	me().sit(sofa)
	await wait(0.5)
	check(me().sitting and t.snug.rows.get(500, []).has(1) and _off_middle(sofa) < 0.05, "alone you sit in the middle of a sofa")
	t.snug._row(500, [77, 1])
	await wait(1.2)
	check(absf(_off_middle(sofa) - 0.60) < 0.05, "with somebody beside you, you scoot over: %.2f" % _off_middle(sofa))
	t.snug._row(500, [0, 1])
	await wait(1.4)
	check(_off_middle(sofa) < 0.05, "and back to the middle when they get up")
	me().stand_up()
	await wait(0.3)
	check(not me().sitting and not t.snug.rows.has(500), "standing up leaves it free")
	t.snug.rows[501] = [77, 0]
	me().sit(world.base.pieces[501])
	check(not me().sitting, "a stool is for one")
	t.snug.rows.clear()
	t.snug.rows[500] = [77, 78]
	me().sit(sofa)
	check(not me().sitting, "and a sofa for two")
	t.snug.rows.clear()
	# A picnic for one is a picnic.
	me().teleport(PIER + Vector3(0.4, 0, 1.0))
	var picnic: Base.Piece = world.base.pieces[502]
	picnic.data["plates"] = {1: _dish()}
	world.base._tell(picnic)
	await wait(0.2)
	me().sit(picnic)
	await wait(0.8)
	var spot := picnic.node.to_global(Picnic.spots(picnic)[1 if t.snug._side == 1 else 0])
	if t.snug._side == 0:
		picnic.data.plates = {0: _dish()}
		world.base._tell(picnic)
	face(spot)
	Save.food = 30.0
	check(await _prompt("E  Eat"), "sitting on the blanket you can reach your plate: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return picnic.data.get("plates", {}).is_empty(), 3.0) and Save.food > 30.0 and me().sitting, "and eat without getting up")
	await tap("up")
	await wait(0.2)
	check(not me().sitting, "Space stands up from there as well")
	# The bed for two, on our own.
	world.clock.jump(0.85)
	me().teleport(PIER + Vector3(1.6, 0, -5.4))
	await wait(0.2)
	var bed: Base.Piece = world.base.pieces[503]
	face(bed.pos + Vector3(0.3, 0.5, 0))
	check(await _prompt("E  Sleep"), "a bed for two is a bed")
	var day := Clock.day()
	Bedding.unseen = false
	await tap("interact")
	check(await until(func() -> bool: return Clock.day() == day + 1, 5.0) and bed.data.get("who", "") == Net.name_of(1), "you sleep in it, and wake up there from now on")
	await wait(0.3)
	check(not me().asleep and not t.snug.rows.has(503), "nobody is in it in the morning")
	t.snug.rows[503] = [1, 0]                 # the same again, slowly enough to see it
	me().asleep = true
	await wait(0.3)
	check(_zeds(bed) > 0, "letters drift up from whoever sleeps (%d)" % _zeds(bed))
	me().asleep = false
	t.snug.rows.erase(503)
	await wait(0.1)
	check(bed.parts.has("dream") and _zeds(bed) == 0, "and they are gone when they got up (%d)" % _zeds(bed))
	Bedding.unseen = true
	var data := {"who": "Moss", "who2": "Hazel"}
	var fake := Base.Piece.new()
	fake.kind = Bedding.TWO
	fake.data = data
	Bedding.claim(fake, "Hazel")
	check(data == {"who": "Moss", "who2": "Hazel"}, "two names fit on it")
	Bedding.claim(fake, "Clover")
	check(data == {"who": "Hazel", "who2": "Clover"} and Bedding.owned(data, "Hazel") and not Bedding.owned(data, "Moss"), "and a third takes the place of the first")
	Bedding.disown(data, "Hazel")
	check(data == {"who2": "Clover"} and world._spawn_point(1).distance_to(bed.pos) < 1.4, "each has a side to wake up on")


## What the slip of paper at the side says.
func _slip() -> String:
	if t.notes._card == null or not t.notes._card.visible:
		return ""
	return " / ".join(t.notes._sheet.get_child(0).get_children().filter(func(l: Label) -> bool: return l.visible).map(func(l: Label) -> String: return l.text))


func _dish() -> String:
	for id: String in Items.LIST:
		if Cookbook.serving(id) and not Baking.whole(id):
			return id
	return ""


func _off_middle(p: Base.Piece) -> float:
	return absf((me().global_position - p.pos).rotated(Vector3.UP, -p.yaw).x)


## Where the words of a label really are: they stand in the middle of a line as wide as the window.
func _words_of(l: Label) -> Rect2:
	if l.text.is_empty() or not l.is_visible_in_tree():
		return Rect2()
	var box := l.get_global_rect()
	var font := l.get_theme_font("font")
	var size := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, box.size.x if l.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0, l.get_theme_font_size("font_size"))
	var x := box.position.x + (box.size.x - size.x) * 0.5 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else box.position.x
	return Rect2(Vector2(x, box.position.y), Vector2(size.x, maxf(size.y, box.size.y)))


## The smallest window, the longest names, the longest note, a full chat: nothing over anything.
func _room_for_words() -> void:
	get_window().size = Vector2i(900, 600)
	get_window().content_scale_size = Vector2i(900, 600)
	await wait(0.2)
	var long := "Wilhelminamarigo"
	Net.roster[2] = {"name": long, "color": 4, "look": {"character": Wardrobe.of_animal("fox"), "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
	Net.roster_changed.emit()
	await wait(0.2)
	for i in 8:
		Chat.heard.emit(2, long, "a long word about the weather and the fish and the soup we had " .repeat(1 if i % 3 else 2))
	main.hud.note("%s left you a note, on the bed for two" % long, 60.0)
	t.notes.seen = {1: {"piece": 500, "at": Vector3.ZERO, "n": Vector3.UP, "from": long, "name": long, "text": ("Meet me by the third palm when the moon is up, and bring the blanket and all of the bis").left(LoveNotes.LONG), "day": Pairs.now(), "mine": false, "yours": true}}
	var asked: Array[String] = []
	for what: int in Sweet.ASKED:
		asked.append(str(Sweet.ASKED[what][1]) % long)
		asked.append(str(Sweet.MINE[what]) % long)
	asked.append_array(["Paw up to %s, for a high five or a hug" % long, "%s asks: best friends?\nTo say yes, give something back: 4 fibre make a bracelet" % long,
		"%s asks: sweethearts?\nE  Yes, and give them your own bracelet, woven now" % long, "%s belongs with somebody of your name\nE  It's me" % long,
		"%s and %s, best friends\nTogether for 1200 days" % [long, long], "Leaning on %s\nE  Fold the blanket away" % long])
	var keys: Array[String] = ["RMB  Something else    X  Put it down", "RMB  A kiss on the cheek    X  Sit up    Space  Stand up", "LMB  Leave a note for %s" % long, "R  Another word    RMB  Just give it away", "E  Keep it"]
	var bad: Array[String] = []
	me().hands.set_physics_process(false)
	t.notes.set_physics_process(false)
	asked.push_front("")            # a note is read with nothing else to say
	keys.append("A note for %s, from %s" % [long, long])
	for i in asked.size():
		me().hands.prompt = asked[i]
		me().hands.keys = keys[i % keys.size()] if i > 0 else "E  Keep it"
		t.notes._reading = 1 if i == 0 else 0
		for frame in (8 if i == 0 else 2):
			await get_tree().process_frame
		var hud: Hud = main.hud
		var rects := {"prompt": _words_of(hud._prompt), "keys": _words_of(hud._build_hint), "note": _words_of(hud._note), "slip": t.notes._sheet.get_global_rect() if t.notes._card.visible else Rect2(), "hotbar": hud._hotbar.get_global_rect()}
		for l: Node in hud.chat._lines.get_children():
			if l is Control and (l as Control).is_visible_in_tree():
				rects["chat %d" % l.get_index()] = (l as Control).get_global_rect()
		for a: String in rects:
			var one: Rect2 = rects[a]
			if one.size == Vector2.ZERO:
				continue
			if not Rect2(0, 0, 900, 600).encloses(one):
				bad.append("%s out of the window %s" % [a, one])
			for b: String in rects:
				if a < b and not (a.begins_with("chat") and b.begins_with("chat")) and one.grow(-1.0).intersects(rects[b]):
					bad.append("%s %s over %s %s" % [a, one, b, rects[b]])
		if i == 0:
			print("NOTE words: ", rects)
	var once := {}
	for line in bad:
		once[line] = true
	check(bad.is_empty(), "at 900x600 nothing runs into anything, with a full chat and the longest note: %s" % ["\n".join(once.keys().slice(0, 12))])
	me().hands.set_physics_process(true)
	t.notes._reading = 0
	t.notes._gone(1)
	UiKit.clear(main.hud.chat._lines)
	Net.roster.erase(2)
	Net.roster_changed.emit()
	main.hud._note_left = 0.0
	await wait(0.2)


# ------------------------------------------------------------------ what goes into what

## How far anything on one head goes into the other's skull, in metres.
func _into(a: Critter, b: Critter) -> float:
	var deep := 0.0
	var into := b.head.global_transform.affine_inverse()
	for part: Node3D in [a.head] + a._ears:
		for mi in ClosePose._worn_on(a, part):
			var way := into * mi.global_transform
			var points: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for i in range(0, points.size(), 7):
				var p := way * points[i] - Figure.HEAD
				var far := (p / b.fig.skull).length()
				if far < 1.0:
					deep = maxf(deep, (1.0 - far) * p.length() / maxf(far, 0.05) * Critter.SCALE if far > 0.05 else 0.4)
	return deep


## How far an ear crosses to the other's side of the middle.
func _ears_over(a: Critter, b: Critter) -> float:
	var middle := ClosePose.between(a, b)
	var over := 0.0
	for i in 2:
		for p in ClosePose._ear_points(a, i):
			over = maxf(over, (a._ears[i].global_transform * p - (middle[0] as Vector3)).dot(middle[1]))
	return over


func _dress_two(a: Dictionary, b: Dictionary) -> void:
	Net.roster[2] = {"name": "Hazel", "color": 4, "look": {"character": Wardrobe.tidy(a), "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
	Net.roster[3] = {"name": "Moss", "color": 4, "look": {"character": Wardrobe.tidy(b), "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
	Net.roster_changed.emit()


func _stand_two(a: Vector3, b: Vector3, ya: float, yb: float) -> void:
	for row: Array in [[2, a, ya], [3, b, yb]]:
		var p: Player = world.players[row[0]]
		p.held = "hand"
		p.global_position = row[1]
		p.net_position = row[1]
		p.yaw = row[2]
		p.rotation.y = row[2]
		p.sitting = false
		p.asleep = false
		p.swimming = false


## Every kind of ear, horn, hair and hat, in every pose where two heads are close: nobody's ear
## goes through the other's head, and heads only squash a little where they lean.
func _close_together() -> void:
	var looks: Array = []
	for ears: String in Wardrobe.SHAPES.ears:
		var one := Wardrobe.of_animal("cat")
		one.ears = ears
		looks.append(one)
	for horns: String in Wardrobe.SHAPES.horns:
		if horns not in ["own", "none"]:
			var one := Wardrobe.of_animal("sheep")
			one.horns = horns
			looks.append(one)
	for hair: String in ["twin", "mane", "curls", "spiky"]:
		var one := Wardrobe.of_animal("human")
		one.hair = hair
		looks.append(one)
	for hat: String in Wardrobe.CLOTHES:
		if Wardrobe.CLOTHES[hat].slot == "hat":
			var one := Wardrobe.of_animal("rabbit" if looks.size() % 2 else "fox")
			one.wear = {"hat": [hat, 6]}
			looks.append(one)
	for animal: String in Wardrobe.ANIMALS:
		looks.append(Wardrobe.of_animal(animal))
	var worst := {}
	var faces := true
	var necks := PackedStringArray()
	_dress_two(looks[0], looks[1])
	await wait(0.2)
	var spot := PIER + Vector3(0, 0, -20)
	for n in looks.size():
		var other: Dictionary = looks[(n * 7 + 3) % looks.size()]
		_dress_two(looks[n], other)
		await get_tree().process_frame
		var hazel: Player = world.players[2]
		var moss: Player = world.players[3]
		for pose: String in ["walk", "kiss", "hug", "dance", "lean", "float", "bed"]:
			s.ties.clear()
			s.fading.clear()
			t.gestures.acts.clear()
			t.snug.rows.clear()
			ClosePose.let_be(hazel._critter)
			ClosePose.let_be(moss._critter)
			_stand_two(spot + Vector3(-0.62, 0, 0), spot + Vector3(0.62, 0, 0), -PI * 0.5, PI * 0.5)
			var ago := 1.0
			match pose:
				"walk": s._tied([Sweet.WALK, 2, 3, Clock.now, 1.0, 0.0, spot, false])
				"float":                   # on their backs in the water, like otters
					s._tied([Sweet.WALK, 2, 3, Clock.now, 1.0, 0.0, spot, false])
					hazel.swimming = true
					moss.swimming = true
				"kiss": s._tied([Sweet.KISS, 2, 3, Clock.now - 1.0, -1.0, -PI * 0.5, spot, false])
				"dance": s._tied([Sweet.DANCE, 2, 3, Clock.now, -1.0, -PI * 0.5, spot, false])
				"hug":
					var at := t.gestures.hug_at(hazel, moss)
					var dir := Vector3(0, 0, -1)
					_stand_two(spot, spot + dir.cross(Vector3.UP) * at.x + dir * at.y, 0.0, PI)
					t.gestures._show(2, Gestures.HUG, 3, Vector3.ZERO, Clock.now - 1.0)
					t.gestures._show(3, Gestures.HUG, 2, Vector3.ZERO, Clock.now - 1.0)
				"lean":
					t.snug.rows[500] = [2, 3]
					var sofa: Base.Piece = world.base.pieces[500]
					var seat := Homely.seat_pose(sofa, world)
					var wide := Snug.half_for("sofa", hazel._critter, moss._critter)
					_stand_two(seat + Vector3(-wide, 0, 0), seat + Vector3(wide, 0, 0), PI, PI)
					hazel.sitting = true
					moss.sitting = true
					s._tied([Sweet.LEAN, 2, 3, Clock.now, -1.0, PI, spot, false])
				"bed":
					t.snug.rows[503] = [2, 3]
					hazel.asleep = true
					moss.asleep = true
			for tie: Sweet.Tie in s.ties:
				tie.on = 1.0
				if pose == "float":
					tie.set_meta("float", 1.0)
			for i in (24 if pose == "hug" else 5):
				await get_tree().process_frame
				for tie: Sweet.Tie in s.ties:
					if tie.kind == Sweet.KISS:
						tie.began = Clock.now - 1.15
			await get_tree().physics_frame
			var deep := maxf(_into(hazel._critter, moss._critter), _into(moss._critter, hazel._critter))
			if pose == "kiss":                  # whichever way each of them breathes just then
				for both: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
					_breathe(hazel._critter, both.x)
					_breathe(moss._critter, both.y)
					await get_tree().process_frame
					for tie: Sweet.Tie in s.ties:
						tie.began = Clock.now - 1.15
					deep = maxf(deep, maxf(_into(hazel._critter, moss._critter), _into(moss._critter, hazel._critter)))
			var over := maxf(_ears_over(hazel._critter, moss._critter), _ears_over(moss._critter, hazel._critter)) if pose != "bed" else 0.0
			var row: Array = worst.get_or_add(pose, [0.0, "", 0.0, ""])
			var who := "%s and %s" % [_called(looks[n]), _called(other)]
			if deep > row[0]:
				row[0] = deep
				row[1] = who
			if over > row[2]:
				row[2] = over
				row[3] = who
			if pose != "bed" and not (Alive.joined(hazel._critter) and Alive.joined(moss._critter)):
				necks.append("%s: %s" % [pose, who])
			if pose == "lean":
				_under_the_wool(hazel, moss, worst, who)
			if pose == "bed":
				var na := hazel._critter.head.global_transform * (ClosePose.size_of(hazel._critter).nose as Vector3)
				var nb := moss._critter.head.global_transform * (ClosePose.size_of(moss._critter).nose as Vector3)
				var ha := hazel._critter.head.global_transform * Figure.HEAD
				var hb := moss._critter.head.global_transform * Figure.HEAD
				faces = faces and na.distance_to(nb) < ha.distance_to(hb) - 0.4 and na.y > ha.y
				_in_bed(hazel._critter, worst, who)
				_in_bed(moss._critter, worst, who)
	s.ties.clear()
	t.gestures.acts.clear()
	t.snug.rows.clear()
	check(necks.is_empty(), "every head stays on its neck %s" % [necks.slice(0, 5)])
	for pose: String in worst:
		print("NOTE %s: %.3f m into a head (%s), an ear %.3f m over the middle (%s)" % ([pose] + worst[pose]))
	for pose: String in ["walk", "kiss", "hug", "dance", "lean", "bed"]:
		check(worst[pose][0] < 0.075 and worst[pose][2] < 0.09, "%s: with every ear, horn, hair and hat, heads stay out of each other" % pose)
	check(faces, "two in a bed look at each other")
	check(worst["wool"][0] < 0.02, "under a blanket no paw comes through it")
	check(worst["held"][0] < 0.03, "and the two held ones lie on it")
	check(worst["board"][0] < 0.03, "and nobody sleeps through the headboard")
	await _against_the_back()
	Net.roster.erase(2)
	Net.roster.erase(3)
	Net.roster_changed.emit()
	await wait(0.2)


## All the way in (1) or out (-1) on the next frame.
static func _breathe(c: Critter, way: float) -> void:
	c._phase = way * PI * 0.5 - c._clock * c._breath


func _called(look: Dictionary) -> String:
	return "%s %s ears %s horns %s hair %s" % [look.animal, look.wear.get("hat", ["bare"])[0], look.ears, look.horns, look.hair]


## How far a sleeper reaches into the headboard, and out over the side of the bed.
## Leaning, with the blanket over them: how far a tucked paw or a foot sticks out through the wool, and
## how far the two held paws sink into it.
func _under_the_wool(a: Player, b: Player, worst: Dictionary, who: String) -> void:
	var tie := s.tie_of(a.id)
	tie.set_meta("cover", Clock.now - 5.0)
	tie.set_meta("under", 1.0)
	t.snug.draw_lean(tie, a, b, 1.0, 0.0)
	var turn := t.snug.pair_turn(a, b)
	var pa := Sweet.seen_at(a)
	var pb := Sweet.seen_at(b)
	var a_left := (pa - pb).dot(Vector3.RIGHT.rotated(Vector3.UP, turn)) < 0.0
	var two: Array[Critter] = [a._critter if a_left else b._critter, b._critter if a_left else a._critter]
	var wool := Bedding.blanket(two[0], two[1], Vector2(pb.x - pa.x, pb.z - pa.z).length())
	var shape := (wool.get_child(0) as MeshInstance3D).mesh.generate_triangle_mesh()
	var into := Transform3D(Basis(Vector3.UP, turn), (pa + pb) * 0.5).affine_inverse()
	for i in 2:
		var c := two[i]
		for limb in 2:
			# On the left it's the left arm that is tucked in and the right one that holds.
			var held := limb != i
			var row: Array = worst.get_or_add("held" if held else "wool", [0.0, "", 0.0, ""])
			for mi in ClosePose._worn_on(c, c._arms[limb]):
				var points: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				for n in range(0, points.size(), 5):
					var p := into * (mi.global_transform * points[n])
					if held:
						# Only the paw: the arm comes from under the rim.
						if absf(p.x) > 0.09:
							continue
						var up := shape.intersect_ray(p, Vector3.UP)
						if not up.is_empty() and up.position.y - p.y < 0.2 and up.position.y - p.y > row[0]:
							row[0] = up.position.y - p.y
							row[1] = who
					elif shape.intersect_ray(p, Vector3.FORWARD).is_empty():
						var behind := shape.intersect_ray(p, Vector3.BACK)
						if not behind.is_empty() and p.distance_to(behind.position) > row[0]:
							row[0] = p.distance_to(behind.position)
							row[1] = who
	wool.free()
	tie.remove_meta("cover")
	tie.set_meta("under", 0.0)


## Everybody on every seat for two: how far a tail, wings or a cape come out through the back of it.
func _against_the_back() -> void:
	var looks: Array[Dictionary] = []
	for animal: String in Wardrobe.ANIMALS:
		looks.append(Wardrobe.of_animal(animal))
	for item: String in Wardrobe.CLOTHES:
		if Wardrobe.CLOTHES[item].slot == "back":
			var one := Wardrobe.of_animal("fox")
			one.wear = {"back": [item, 5]}
			looks.append(one)
	for size: String in Figure.SIZES:
		var one := Wardrobe.of_animal("dog")
		one.body = size
		looks.append(one)
	var feet := INF
	var id := 900
	for kind: String in Snug.WIDE:
		if not Pieces.LIST.has(kind) or kind in [ReefHome.WINDOW, GrandData.PIANO]:      # the window's back is the open room (tests/gifts_stage.gd bubble), and a piano bench has none
			continue
		world.base._add(id, kind, Vector3i.ZERO, 0, PIER + Vector3(0, 0, -20), 0.0, {}, false)
		await wait(0.1)
		var piece: Base.Piece = world.base.pieces[id]
		# The game turns them the way the seat goes: a bench has its back at +Z, a sofa at -Z.
		var behind := signf(-Vector3.FORWARD.rotated(Vector3.UP, world.together.snug.piece_turn(piece)).z)
		var back := 0.0
		for node: Node in piece.node.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.mesh != null and mi.is_visible_in_tree():
				var box := piece.node.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_aabb()
				back = maxf(back, box.end.z if behind > 0.0 else -box.position.z)
		var worst := 0.0
		var whose := ""
		for look: Dictionary in looks:
			_dress_two(look, looks[0])
			await get_tree().process_frame
			var p: Player = world.players[2]
			t.snug.rows[id] = [2, 0]
			var seat := Homely.seat_pose(piece, world)
			_stand_two(seat + Vector3(-Snug.WIDE[kind], 0, 0), PIER + Vector3(0, 0, 8), PI, PI)
			p.sitting = true
			for i in 4:
				await get_tree().process_frame
			var c := p._critter
			if kind == "sofa":
				if look == looks[0]:
					await wait(0.8)
				# The cushion ends 0.475 in front of the middle.
				for leg in c._legs:
					var out := 0.0
					for mi in ClosePose._worn_on(c, leg):
						for v in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
							out = maxf(out, (piece.node.global_transform.affine_inverse() * (mi.global_transform * v)).z)
					feet = minf(feet, out)
			for on: Node3D in [c._tail, c._body, c._back]:
				for mi in ClosePose._worn_on(c, on):
					if not mi.is_visible_in_tree():
						continue
					var points: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					for n in range(0, points.size(), 7):
						var at := mi.global_transform * points[n]
						var deep := (piece.node.global_transform.affine_inverse() * at).z * behind - back
						if deep > worst:
							worst = deep
							whose = _called(look) + str(look.wear.get("back", ""))
		print("NOTE against %s: %.3f m through it (%s)" % [kind, worst, whose])
		check(worst < 0.12, "no tail, wings or cape come out through the %s, only a round back may touch it, %.2f m" % [Pieces.LIST[kind].name.to_lower(), worst])
		t.snug.rows.erase(id)
		world.base._remove(id)
		id += 1
	check(feet > 0.50, "everybody's feet stick out past the cushion of a sofa, %.2f m from the middle at least, it ends at 0.48" % feet)


func _in_bed(c: Critter, worst: Dictionary, who: String) -> void:
	var bed: Base.Piece = world.base.pieces[503]
	var into := Transform3D(Basis(Vector3.UP, bed.yaw), bed.pos).affine_inverse()
	var row: Array = worst.get_or_add("board", [0.0, "", 0.0, ""])
	for part: Node3D in [c.head] + c._ears:
		for mi in ClosePose._worn_on(c, part):
			var points: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for i in range(0, points.size(), 7):
				var p := into * (mi.global_transform * points[i])
				if p.y < 1.25 and -p.z - float(Bedding.BOARD[Bedding.TWO]) > row[0]:
					row[0] = -p.z - float(Bedding.BOARD[Bedding.TWO])
					row[1] = who


## We're the one who's taken along, at the very edge of the pier on either side, also when we begin
## on the side where there's only water. We keep up, stay dry and end up beside them.
func _coming_along() -> void:
	_dress_two(Wardrobe.of_animal("fox"), Wardrobe.of_animal("cat"))
	await wait(0.2)
	Net.roster.erase(3)
	Net.roster_changed.emit()
	_empty_hand()
	var deck := PIER.y
	for walk: Array in [
			["along the left edge", [Vector3(-1.05, deck, -44), Vector3(-1.05, deck, -59)], 1.0],
			["along the right edge", [Vector3(1.05, deck, -44), Vector3(1.05, deck, -59)], -1.0],
			["back in the middle", [Vector3(0.1, deck, -59), Vector3(0.1, deck, -45)], -1.0],
			["on the left edge with no ground on our side", [Vector3(-1.05, deck, -44), Vector3(-1.05, deck, -59)], -1.0],
			["suddenly on the left edge", [Vector3(-1.05, deck, -47), Vector3(-1.05, deck, -58)], -1.0],
			["suddenly on the right edge", [Vector3(1.05, deck, -47), Vector3(1.05, deck, -58)], 1.0],
			["behind them past the ladder", [Vector3(-1.05, deck, -47), Vector3(-1.05, deck, -58)], -1.0],
			["down the pier, a little to the left", [Vector3(-0.256, deck, -48.7), Vector3(-0.256, deck, -57.62)], -1.0],
			["on the right edge with no ground on our side", [Vector3(1.05, deck, -44), Vector3(1.05, deck, -59)], 1.0]]:
		await _taken_along(walk[0], walk[1], walk[2])
	Net.roster.erase(2)
	Net.roster_changed.emit()
	await wait(0.2)


func _taken_along(what: String, way: Array, side: float) -> void:
	var a: Player = world.players[2]
	var from: Vector3 = way[0]
	var to: Vector3 = way[1]
	var dir := (to - from).normalized()
	var turn := atan2(-dir.x, -dir.z)
	a.held = "hand"
	a.global_position = from
	a.net_position = from
	me().teleport(Vector3(0.0, from.y + 0.05, from.z) - dir * 0.8)
	await wait(0.3)
	s.ties.clear()
	s._tied([Sweet.WALK, 2, 1, Clock.now, side, turn, from, false])
	await wait(0.8)
	if what.begins_with("suddenly"):
		# They were in the middle a moment ago.
		a.global_position = Vector3(0, from.y, from.z)
		a.net_position = a.global_position
		await wait(0.8)
		a.net_position = from
		await wait(0.6)
	var low := INF
	var most := 0.0
	var seconds := from.distance_to(to) / 4.4
	while seconds > 0.0:
		var dt := get_physics_process_delta_time()
		seconds -= dt
		a.net_position += dir * 4.4 * dt
		if what.begins_with("behind") and s.tie_of(1) != null:
			s.tie_of(1).tuck = true
			s._hush = 1.0
		a.yaw = turn
		await get_tree().physics_frame
		low = minf(low, me().global_position.y)
		most = maxf(most, _gap(a))
	# They stop, and so do we: beside them, without running on or circling.
	var past := 0.0
	for i in 100:
		await get_tree().physics_frame
		past = maxf(past, (me().global_position - a.net_position).dot(dir))
	check(past < 0.6, "%s: we stop when they do, %.2f m past them at most" % [what, past])
	var tie := s.tie_of(1)
	check(tie != null and low > minf(from.y, to.y) - 0.35 and most < 2.6 and _gap(a) < 1.5, "%s: we keep up (%.2f m at most, %.2f m at the end), and never fall (%.2f m)" % [what, most, _gap(a), low])
	s.ties.clear()
	me().take_up_again()
	await wait(0.1)


## A picnic on uneven sand: the cloth touches the ground everywhere and lets nothing through, and
## whoever sits there sits on it.
func _on_the_ground() -> void:
	var spots: Array[Vector3] = []
	for x in range(-30, 31, 5):
		for z in range(-34, 0, 5):
			var h := world.terrain.height(x, z)
			if h > 0.5 and h < 7.0 and Vector2(world.terrain.height(x + 1.2, z) - world.terrain.height(x - 1.2, z), world.terrain.height(x, z + 1.0) - world.terrain.height(x, z - 1.0)).length() < 1.1:
				spots.append(Vector3(x + 0.3, 0, z + 0.4))
	check(spots.size() > 8, "there are places on the island for a picnic, %d" % spots.size())
	var through := 0.0
	var hover := 0.0
	var seats := 0.0
	var n := 700
	for at in spots:
		at.y = world.terrain.height(at.x, at.z)
		world.base._add(n, Picnic.KIND, Vector3i.ZERO, 0, at, n * 0.7, {}, false)
		var p: Base.Piece = world.base.pieces[n]
		for node: Node in p.node.find_children("*", "MeshInstance3D", true, false):
			var points: PackedVector3Array = (node as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			# The cloth is what comes first in the mesh: 22 by 26 squares, seen from both sides.
			for i in range(0, 22 * 26 * 12, 3):
				var middle := p.node.to_global((points[i] + points[i + 1] + points[i + 2]) / 3.0)
				var gap := middle.y - world.terrain.height(middle.x, middle.z)
				through = minf(through, gap)
				hover = maxf(hover, gap)
			break
		for side: float in [-1.0, 1.0]:
			var seat := p.pos + Picnic.seat(p, side * Picnic.SIDE)
			seats = maxf(seats, absf(seat.y + 0.125 - world.terrain.height(seat.x, seat.z) - Picnic.THICK))
		world.base._remove(n)
		n += 1
	check(through > -0.004 and hover < 0.13, "the cloth lies on the ground: %.3f m through it at worst, %.3f m over it" % [-through, hover])
	check(seats < 0.14, "and whoever sits there sits on the cloth, %.3f m off at most" % seats)
	await wait(0.1)


func _alone_things() -> void:
	world.base._add(510, "chest", Vector3i.ZERO, 0, PIER + Vector3(0, -0.05, -1.7), 0.0, {"items": {}}, false)
	me().teleport(PIER)
	Save.give({"note_paper": 2})
	me().hold_item("note_paper")
	face(PIER + Vector3(0, 0.3, -1.4))
	check(await until(func() -> bool: return me().hands.keys.contains("LMB  Leave a note for whoever finds it"), 3.0), "with note paper a chest is a place for a note: %s" % me().hands.keys)
	await tap("reel")
	check(main.hud.panels.kind == "note", "left mouse opens a page to write on")
	var spot := t.notes._spot.duplicate()
	main.hud.panels.close()
	t.notes.leave(spot, "  The key is\nunder the pot ")
	await wait(0.6)
	check(t.notes.notes.size() == 1 and Save.count("note_paper") == 1 and t.notes.seen.values()[0].text == "The key is under the pot", "it hangs there")
	_empty_hand()
	check(await until(func() -> bool: return _slip().begins_with("Your note for whoever finds it / The key is under the pot"), 3.0) and me().hands.keys == "E  Take it back", "look at it to read it: %s" % _slip())
	t.notes.leave(spot, "   ")
	check(Save.count("note_paper") == 1, "an empty note stays paper")
	t.notes._stick.rpc_id(1, 510, Vector3(NAN, 0, 0), Vector3.UP, "hm")
	t.notes._stick.rpc_id(1, 99999, Vector3.ZERO, Vector3.UP, "hm")
	await wait(0.2)
	check(t.notes.notes.size() == 1, "nonsense doesn't stick")
	# No pair yet: nothing to carve, and an empty jar.
	world.base._add(511, CoupleThings.HEARTS, Vector3i.ZERO, 0, PIER + Vector3(1.0, -0.05, -1.4), 0.0, {}, false)
	face(PIER + Vector3(1.0, 0.25, -1.4))
	check(await _prompt("An empty jar"), "a jar of days says what it waits for")
	# Lanterns only at night, and only onto water.
	Save.give({"lantern_pair": 1})
	me().hold_item("lantern_pair")
	world.clock.jump(0.3)
	await wait(0.2)
	check(me().hands.keys == "They wait for the dark", "lanterns wait for the dark")
	world.clock.jump(0.85)
	me().teleport(Vector3(1.2, Scenery.DECK + 0.05, -56.0))
	face(Vector3(4.5, 0.0, -56.0))
	check(await until(func() -> bool: return me().hands.keys.contains("let them go"), 3.0), "at night, by the water, they can go")
	await tap("reel")
	await wait(0.3)
	check(t.lanterns.afloat.size() == 1 and Save.count("lantern_pair") == 0 and noted.has("Make a wish"), "and off they float")
	var entry: Array = t.lanterns.afloat[0]
	var far := WishLanterns.float_at(entry, false, Clock.now + 60.0)
	check(far.distance_to(entry[0]) > 7.0 and far.distance_to(WishLanterns.float_at(entry, true, Clock.now + 60.0)) < 0.9 and far.x > 6.0, "side by side, out to sea")
	world.clock.jump(0.3)


## What belongs to two people survives a save, another world, and being asked twice.
func _keeping() -> void:
	var p := t.pairs
	var other := "9".repeat(64)
	var row := {"id": "cd".repeat(12), "a": Pairs.my_token(), "b": other, "an": Net.name_of(1), "bn": "Hazel", "ga": "woven_bracelet", "gb": "heart_locket", "word": 0, "since": Pairs.now() - 5 * DAY}
	Save.give({"woven_bracelet": 2})
	p._yours(row)
	check(Save.pair == Pairs.tidy(row) and Save.count("woven_bracelet") == 1, "what you gave is gone from the pack")
	p._yours(row)
	check(Save.count("woven_bracelet") == 1, "once, however often the world says so")
	check(Save.can_wear("pair_bracelet") and Save.can_wear("pair_locket") and Save.look_of_me.wear.neck[0] == "pair_locket", "what they gave is yours to wear, and you do")
	var stranger := row.duplicate()
	stranger.a = "8".repeat(64)
	stranger.id = "ef".repeat(12)
	p._yours(stranger)
	check(Save.pair.id == row.id, "somebody else's pair isn't ours")
	Save.store()
	Save.load_file()
	check(Save.pair == Pairs.tidy(row) and Save.pairs_paid == [row.id] and Save.pair.since is int, "a save keeps it")
	# This world doesn't know yet. It takes our word for us, not for the other one.
	p._my_book(Save.pair, [])
	await wait(0.6)
	check(p.book.has(row.id) and not p.book[row.id].ok and p._of(other).is_empty() and not p._of(Pairs.my_token(), false).is_empty(), "one side alone doesn't speak for both")
	face(PIER)
	me().teleport(PIER)
	face(PIER + Vector3(1.0, 0.25, -1.4))
	_empty_hand()
	check(await _prompt("LMB  Put your first heart in"), "the jar is ready for the first heart")
	await tap("interact")
	check(await _prompt("Together for 5 days"), "and counts the days: %s" % me().hands.prompt.replace("\n", " / "))
	check(world.base.pieces[511].parts.hearts.multimesh.visible_instance_count == 6, "one paper heart for each")
	# Two names in a palm.
	Save.tools.append("axe")
	me().hold("axe")
	var woods := world.harvest
	var palm := -1
	for i in woods.kinds.size():
		if woods.kinds[i] == "palm" and woods.is_there(i) and world.terrain.height(woods.spots[i].x, woods.spots[i].z) > 0.4 and (palm < 0 or woods.spots[i].distance_to(PIER) < woods.spots[palm].distance_to(PIER)):
			palm = i
	var foot := woods.spots[palm]
	await _stand_by_tree(foot)
	check(me().hands.keys == "RMB  Carve your two names", "an axe can be gentle: '%s'" % me().hands.keys)
	await tap("pick_piece")
	await wait(0.4)
	check(t.carvings.cut.size() == 1 and t.carvings.cut.values()[0].names == [Net.name_of(1), "Hazel"], "two names in a palm")
	_carving_shows("h%d" % palm, "palm")
	# The same in a pine.
	var pine := -1
	for i in woods.kinds.size():
		if woods.kinds[i] == "pine" and woods.is_there(i) and world.terrain.height(woods.spots[i].x, woods.spots[i].z) > 0.4 and (pine < 0 or woods.spots[i].distance_to(PIER) < woods.spots[pine].distance_to(PIER)):
			pine = i
	if pine >= 0:
		await _stand_by_tree(woods.spots[pine])
		var tree: String = t.carvings._aim.get("key", "")
		await wait(1.0)
		await tap("pick_piece")
		await wait(1.2)
		_carving_shows(tree, "pine")
		t.carvings._cut(tree, {})
	t.carvings._carve.rpc_id(1, "h%d" % palm, foot + Vector3(0, 900, 0), Vector3.RIGHT)
	t.carvings._carve.rpc_id(1, "h99999", foot, Vector3.RIGHT)
	t.carvings._carve.rpc_id(1, "x", foot, Vector3.RIGHT)
	await wait(0.2)
	check(t.carvings.cut.size() == 1, "and nowhere else")
	var state := t.save_state()
	world.save_world()
	Save.store()
	Net.leave()
	await wait(0.3)
	Net.play_solo()
	await wait(0.8)
	check(t.pairs.book.has(row.id) and t.notes.notes.size() == 1 and t.carvings.cut.size() == 1 and t.save_state().notes == state.notes, "the world remembers notes, names and who belongs together")
	woods = world.harvest
	woods._set_there(palm, false)
	await wait(1.3)
	check(t.carvings.cut.is_empty(), "when the tree goes, so do the names")
	woods._set_there(palm, true)
	world.base.take_down(510)
	await wait(0.8)
	check(t.notes.notes.is_empty(), "and a note goes with its chest")
	# Another world has never heard of them. Theirs comes along.
	Net.leave()
	await wait(0.2)
	Save.world_slot = 2
	Net.play_solo()
	await wait(0.6)
	check(t.pairs.book.has(row.id) and t.notes.notes.is_empty() and t.carvings.cut.is_empty(), "you bring your own half to another world, and only that")
	t.pairs.part()
	await wait(0.3)
	check(Save.pair.is_empty() and row.id in Save.pairs_over and t.pairs.book.is_empty() and Save.can_wear("pair_locket"), "ending it takes one word, and the gifts stay")
	Net.leave()
	await wait(0.2)
	Save.world_slot = 1
	Net.play_solo()
	await wait(0.6)
	check(t.pairs.book.is_empty() and world.base.pieces[511].data.is_empty(), "the first world hears of it when you're back, and the jar is empty")
	t.load_state({"pairs": {"book": {"x": 3, row.id: {"id": row.id}}, "over": "no"}, "notes": {1: 4, "x": {}}, "carvings": {"h1": {"names": 3}}})
	check(t.pairs.book.is_empty() and t.notes.notes.is_empty() and t.carvings.cut.is_empty(), "a damaged world loads without them")
	t.load_state(null)


# ------------------------------------------------------------------ host

func _stand_by_tree(foot: Vector3) -> void:
	for turn in 8:
		var out := Vector3(1.6, 0, 0).rotated(Vector3.UP, turn * PI / 4.0)
		me().teleport(Vector3(foot.x + out.x, world.terrain.height(foot.x + out.x, foot.z + out.z) + 0.1, foot.z + out.z))
		await wait(0.25)
		face(foot + Vector3.UP * 1.25)
		await wait(0.15)
		if me().hands.keys == "RMB  Carve your two names":
			return


## Seen from where it was cut, nothing of the trunk is in front of the names and the heart. Not on a
## still day and not in a gale: it is measured with the same sums the shader bends a tree with.
func _carving_shows(key: String, what: String) -> void:
	var cut: MeshInstance3D = t.carvings._nodes.get(key)
	check(cut != null, "there's something to see on the %s" % what)
	if cut == null:
		return
	var trunk: MeshInstance3D = cut.get_parent()
	check(cut.global_transform.is_equal_approx(trunk.global_transform), "it's part of the trunk")
	var row: Dictionary = t.carvings.cut[key]
	var eye := me().eye()
	check((row.n as Vector3).dot((eye - row.at).normalized()) > 0.7, "and it faces whoever cut it")
	var arrays := cut.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var own: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var into := Transform3D(Basis.looking_at(row.n, Vector3.UP, true), row.at).affine_inverse() * trunk.global_transform
	var faces := trunk.mesh.get_faces()
	# A few steps back, on the same side, they can still be read.
	var back: Vector3 = (eye - row.at) * Vector3(1, 0, 1)
	var far: Vector3 = row.at + back.normalized() * 3.4
	far.y = world.terrain.height(far.x, far.z) + eye.y - me().global_position.y
	for way: Array in [["no wind", 0.0, eye], ["a gale towards us", 1.0, eye], ["a gale away from us", -1.0, eye], ["no wind, from a few steps back", 0.0, far]]:
		var gale: float = way[1]
		# How far a spot moves towards us, by how high up it is.
		var push := trunk.global_basis.inverse() * (row.n as Vector3) * trunk.global_basis.get_scale().x * gale
		var bent := PackedVector3Array()
		var near := PackedVector3Array()
		for i in range(0, faces.size(), 3):
			var middle := into * ((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0)
			# Only what's drawn: a tree has no inside, and we may well stand in its needles.
			var drawn := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).dot(trunk.global_transform.affine_inverse() * (way[2] as Vector3) - faces[i]) > 0.0
			if drawn and Vector2(middle.x, middle.y).length() < 1.6 and middle.z > -1.2 or drawn and middle.z > 0.0:
				for j in 3:
					var v := faces[i + j]
					var tall := clampf(v.y / (5.1 if what == "palm" else 7.65), 0.0, 1.05)
					near.append(v + push * tall * tall * (1.48 if what == "palm" else 1.05))
		var shape := TriangleMesh.new()
		shape.create_from_faces(near)
		var from: Vector3 = trunk.global_transform.affine_inverse() * (way[2] as Vector3)
		var hidden := 0
		var asked := 0
		var words := 0
		var wrong := 0
		for i in range(0, points.size(), 3):
			var spot := (points[i] + points[i + 1] + points[i + 2]) / 3.0
			if paint[i].is_equal_approx(Color("6f4a34")):
				continue                  # the rim goes back into the bark
			words += int(paint[i].is_equal_approx(Color("7a3f30")))
			var moved := Vector3.ZERO
			for j in 3:
				var tall := own[(i + j) * 4 + 1] / 5.1
				moved += (points[i + j] + push * tall * tall * 1.48) / 3.0
			var hit := shape.intersect_ray(from, (moved - from).normalized())
			asked += 1
			if not hit.is_empty() and from.distance_to(hit.position) < from.distance_to(moved) - 0.001:
				hidden += 1
			var n := (points[i + 2] - points[i]).cross(points[i + 1] - points[i])
			wrong += int(n.dot(from - spot) < 0.0)
		check(wrong == 0, "every bit of it faces us, %d don't" % wrong)
		check(words > 40 and hidden == 0, "in %s all of it shows on the %s: %d of %d spots hidden, %d of letters" % [way[0], what, hidden, asked, words])


func _host() -> void:
	Save.player_name = "Clover"
	check(Net.host({"port": coop_port(PORT), "max_players": 4}) == "", "host starts")
	await wait(0.3)
	_calm()
	me().teleport(PIER)
	_empty_hand()
	_mark("world")
	check(await until(func() -> bool: return _named("Hazel") != null, 25.0), "Hazel joins")
	var hazel := _named("Hazel")
	if hazel == null:
		return
	await _until_mark("guest_here")
	await wait(0.4)

	# It begins with a paw, and one thing leads to the next. All of it is E.
	check(await _prompt_at(hazel, "E  Hold up a paw to Hazel"), "it begins with a paw")
	await tap("interact")
	check(await _prompt_at(hazel, "Paw up to Hazel"), "with one up you see what it's for: %s" % me().hands.prompt)
	check(me().hands.keys == "X  Put it down", "and there's nothing to choose from: %s" % me().hands.keys)
	_mark("paw_up")
	check(await until(func() -> bool: return t.gestures.kind_of(1) == Gestures.HUG, 8.0), "Hazel makes it a hug")
	check(await _prompt("E  Walk paw in paw with Hazel"), "after a hug comes a walk, without looking for it: %s" % me().hands.prompt)
	await wait(0.6)
	check(me().hands.prompt == "E  Walk paw in paw with Hazel", "and it stays there: %s" % me().hands.prompt)

	# Turned down, without fuss.
	await tap("interact")
	check(await until(func() -> bool: return s.asking(1) == Sweet.WALK, 3.0) and me().hands.keys == "X  Never mind", "a paw held out, and one key to take it back")
	_mark("asked_no")
	check(await until(func() -> bool: return s.asking(1) == Sweet.NONE, 8.0) and _kind(1) == Sweet.NONE, "not now is an answer")
	await _until_mark("said_no")
	check(await _prompt_at(hazel, "E  Hold up a paw to Hazel"), "and then a paw is just a paw again")

	# Paw in paw, down the pier and back.
	me().hold("rod")
	await wait(0.3)
	s.ask(Sweet.WALK, hazel.id)
	_mark("asked_walk")
	check(await until(func() -> bool: return _kind(1) == Sweet.WALK, 8.0), "Hazel takes the paw")
	check(me().held == "hand", "the rod is put away for it")
	_mark("walking")
	await wait(1.2)
	check(_gap(hazel) > 0.95 and _gap(hazel) < 1.5, "they stand beside each other, %.2f m" % _gap(hazel))
	me().yaw = 0.0
	me().pitch = 0.0
	var from := me().global_position
	press("forward")
	var most := 0.0
	for i in 12:
		await wait(0.15)
		most = maxf(most, hazel.net_position.distance_to(me().global_position))
	press("forward", false)
	check(me().global_position.distance_to(from) > 5.0 and most < 2.9 and _kind(1) == Sweet.WALK, "and walk %.1f m together, never more than %.2f m apart" % [me().global_position.distance_to(from), most])
	await wait(0.4)
	var beside := func() -> Vector3: return (hazel.net_position - me().global_position).rotated(Vector3.UP, -me().yaw)
	check(await until(func() -> bool: return absf(beside.call().x) > 0.85 and absf(beside.call().z) < 0.45, 2.5), "side by side at the end: %s, we at %s" % [beside.call(), me().global_position])
	check(_paws_meet(), "with both paws in the same place")
	# Running, too.
	me().yaw = PI
	press("sprint")
	press("forward")
	await wait(1.4)
	press("forward", false)
	press("sprint", false)
	await wait(0.6)
	check(_kind(1) == Sweet.WALK and _gap(hazel) < 1.6, "a run doesn't part them")
	_mark("your_lead")
	from = me().global_position
	check(await until(func() -> bool: return s.tie_of(1) != null and s.tie_of(1).a == hazel.id, 6.0), "whoever walks goes ahead")
	await _until_mark("led")
	await until(func() -> bool: return _gap(hazel) < 1.5, 3.0)
	check(me().global_position.distance_to(from) > 2.0 and _gap(hazel) < 1.6, "and we're taken along, %.1f m" % me().global_position.distance_to(from))
	# Along the very edge of the pier, on Hazel's side: nobody falls in.
	s.let_go()
	await until(func() -> bool: return _kind(1) == Sweet.NONE, 3.0)
	me().teleport(PIER + Vector3(0, 0, 1))
	_mark("edge_walk")
	await _until_mark("edge_ready")
	await wait(0.4)
	s.ask(Sweet.WALK, hazel.id)
	_mark("asked_edge")
	check(await until(func() -> bool: return _kind(1) == Sweet.WALK, 8.0), "paw in paw once more")
	await wait(1.0)
	me().teleport(Vector3(-1.05, PIER.y, PIER.z + 1.0))
	await wait(0.6)
	me().yaw = 0.0
	press("forward")
	var wet := [false]
	for i in 14:
		await wait(0.15)
		wet[0] = wet[0] or hazel.net_position.y < 0.8 or me().global_position.y < 0.8
	press("forward", false)
	await wait(1.0)
	check(not wet[0] and _kind(1) == Sweet.WALK and hazel.net_position.y > 1.0, "along the edge of the pier nobody falls in, Hazel is at %s, we at %s" % [hazel.net_position, me().global_position])
	# A kiss on the way, and on they go.
	check(await _prompt_at(hazel, "E  Kiss Hazel's cheek"), "while walking, a look is enough for a kiss: %s" % me().hands.prompt)
	check(me().hands.keys == "X  Let go", "and X still lets go: %s" % me().hands.keys)
	await tap("interact")
	_mark("asked_on_the_way")
	check(await until(func() -> bool: return _kind(1) == Sweet.KISS, 6.0), "a kiss, in the middle of a walk")
	await wait(1.3)
	var nose := s._nose_gap(s.tie_of(1)) if _kind(1) == Sweet.KISS else 0.0
	check(absf(_gap(hazel) - nose) < 0.12, "exactly as close as a nose and a cheek: %.2f of %.2f" % [_gap(hazel), nose])
	check(await until(func() -> bool: return _kind(1) == Sweet.WALK, 4.0), "then the paws find each other again")
	_mark("walked_on")
	await _until_mark("late_ready", 60.0)
	check(await until(func() -> bool: return _kind(1) == Sweet.NONE, 6.0), "Hazel lets go")
	await wait(0.3)
	check(me().held == "rod", "the rod is back in the paw")

	# Through a door for one.
	for i in 3:
		world.base._add.rpc(600 + i, "wall" if i != 1 else "door", Vector3i(i - 1, 0, -14), 1, Vector3.ZERO, 0.0, {"open": true} if i == 1 else {}, false)
	_mark("door_up")
	var middle := Pieces.center(Vector3i(0, 0, -14)) + Vector3(0, 0.1, 3.4)
	me().teleport(middle)
	await _until_mark("door_ready")
	await wait(0.5)
	s.ask(Sweet.WALK, hazel.id)
	_mark("asked_walk2")
	await until(func() -> bool: return _kind(1) == Sweet.WALK, 6.0)
	await wait(0.8)
	me().yaw = 0.0
	press("forward")
	var tucked := [false]
	await until(func() -> bool:
		tucked[0] = tucked[0] or s.tie_of(1) != null and s.tie_of(1).tuck
		return me().global_position.z < middle.z - 5.6, 5.0)
	press("forward", false)
	await wait(1.4)
	var through := hazel.net_position.z < middle.z - 2.2
	print("NOTE door: tucked %s, still holding %s, Hazel through %s, %.2f m apart" % [tucked[0], _kind(1) == Sweet.WALK, through, _gap(hazel)])
	check(tucked[0] and _kind(1) == Sweet.WALK and through and _gap(hazel) < 1.8, "through a narrow door one behind the other, and side by side again after it")
	s.let_go()
	await wait(0.3)
	for i in 3:
		world.base._remove.rpc(600 + i)
	# Running off.
	me().teleport(PIER)
	_mark("run_off")
	await _until_mark("run_ready")
	s.ask(Sweet.WALK, hazel.id)
	_mark("asked_walk3")
	await until(func() -> bool: return _kind(1) == Sweet.WALK, 6.0)
	await wait(0.6)
	me().teleport(PIER + Vector3(0, 0, -7))
	check(await until(func() -> bool: return _kind(1) == Sweet.NONE, 4.0), "nobody is dragged along when one is suddenly far away")

	# A kiss on the cheek.
	me().teleport(PIER)
	_mark("kiss")
	await _until_mark("asked_kiss")
	check(await until(func() -> bool: return s.asked_us(hazel.id) == Sweet.KISS, 4.0) and noted.has("Hazel would like to kiss your cheek"), "you hear what somebody would like")
	check(await _prompt_at(hazel, "E  Let Hazel kiss your cheek"), "and can say yes")
	await tap("interact")
	check(await until(func() -> bool: return _kind(1) == Sweet.KISS, 3.0), "a kiss on the cheek")
	check(await until(func() -> bool: return _kind(1) == Sweet.NONE, 5.0), "over in a moment")
	check(me().global_position.y > 1.0 and absf(me().global_position.x) < 1.2, "and nobody was pushed off the pier for it, %s" % me().global_position)
	_mark("kissed")

	# The sofa.
	world.base._add.rpc(620, "sofa", Vector3i.ZERO, 0, PIER + Vector3(0, -0.05, -3), 0.0, {}, false)
	world.base._add.rpc(621, Bedding.TWO, Vector3i.ZERO, 0, PIER + Vector3(0, -0.05, -8), 0.0, {}, false)
	await wait(0.3)
	me().sit(world.base.pieces[620])
	_mark("sofa")
	await _until_mark("beside")
	await wait(0.8)
	check(t.snug.neighbour(1) == hazel.id and _gap(hazel) > 1.0 and _gap(hazel) < 1.3, "two on a sofa, %.2f m apart" % _gap(hazel))
	await _until_mark("third_tried")
	check(t.snug.rows[620].has(1) and t.snug.rows[620].has(hazel.id), "and no third")
	check(await _prompt_at(hazel, "E  Lean on Hazel"), "look at them, and you can lean: %s" % me().hands.prompt)
	await tap("interact")
	if not await until(func() -> bool: return s.asking(1) == Sweet.LEAN, 1.5):
		print("NOTE no ask: rows %s, neighbour %s, may %s, prompt %s, wait %.2f, close %s, sits %s %s" % [t.snug.rows, t.snug.neighbour(1), s.may(1, hazel.id), me().hands.prompt, s._wait, s._close(me(), hazel), me().sitting, hazel.sitting])
	_mark("asked_lean")
	check(await until(func() -> bool: return _kind(1) == Sweet.LEAN, 6.0), "they lean on each other")
	check(await _prompt("E  Share a blanket"), "there's a blanket")
	await tap("interact")
	check(await until(func() -> bool: return s.tie_of(1) != null and s.tie_of(1).has_meta("cover"), 3.0), "over both of them")
	check(await _prompt("E  Kiss Hazel's cheek"), "and then there's one more thing: %s" % me().hands.prompt.replace("\n", " / "))
	_mark("covered")
	await _until_mark("late_saw_lean")
	await tap("up")
	check(await until(func() -> bool: return _kind(1) == Sweet.NONE and not me().sitting, 3.0), "standing up ends it")
	_mark("stood")

	# The bed.
	world.clock.jump(0.85)
	me().teleport(PIER + Vector3(-1.7, 0, -7))
	await wait(0.4)
	face(PIER + Vector3(-0.5, 0.4, -8))
	check(await _prompt("E  Sleep"), "a bed for two at night")
	_mark("bedtime")
	await tap("interact")
	await _until_mark("in_bed")
	check(await until(func() -> bool: return t.snug.rows.get(621, []) == [1, hazel.id], 4.0), "a side each: %s" % [t.snug.rows.get(621, [])])
	Bedding.unseen = false
	await wait(0.6)
	check(_zeds(world.base.pieces[621]) > 0, "letters in the air over the bed")
	check(me().asleep and hazel.asleep and me().global_position.distance_to(hazel.net_position) < 1.4, "tucked up next to each other")
	_mark("both_in_bed")
	check(await until(func() -> bool: return not me().asleep, 12.0) and not Clock.is_night(), "and a new morning")
	check(await until(func() -> bool: return not hazel.asleep, 3.0) and await until(func() -> bool: return _zeds(world.base.pieces[621]) == 0, 0.5), "no letters left over the empty bed (%d)" % _zeds(world.base.pieces[621]))
	check(world.base.pieces[621].data.values().has("Clover") and world.base.pieces[621].data.values().has("Hazel"), "they both wake up there from now on")

	# A dance by the fire, when the sun is low.
	me().teleport(PIER + Vector3(0, 0, 3))
	_empty_hand()
	_mark("dance")
	await _until_mark("dance_ready")
	await wait(0.4)
	check(await _prompt_at(hazel, "E  Hold up a paw to Hazel"), "in the morning a paw is a paw")
	world.base._add.rpc(640, "campfire", Vector3i.ZERO, 0, PIER + Vector3(0, -0.05, 6.4), 0.0, {}, false)
	world.clock.jump(0.66)
	check(await _prompt_at(hazel, "E  Ask Hazel to dance"), "by a fire in the evening it's a dance: %s" % me().hands.prompt)
	await tap("interact")
	_mark("asked_dance")
	check(await until(func() -> bool: return _kind(1) == Sweet.DANCE, 6.0), "Hazel would like to dance")
	await wait(1.6)
	var first := hazel.net_position - me().global_position
	var yaw := me().yaw
	await wait(3.0)
	var turned := absf(angle_difference(atan2(first.x, first.z), atan2(hazel.net_position.x - me().global_position.x, hazel.net_position.z - me().global_position.z)))
	check(turned > 0.8 and turned < 1.7 and absf(_gap(hazel) - s.dance_gap(s.tie_of(1))) < 0.25, "round and round: %.2f turned, %.2f m apart" % [turned, _gap(hazel)])
	check(absf(angle_difference(yaw, me().yaw)) > 0.8, "and the view turns with it")
	await tap("reel")
	check(await until(func() -> bool: return Clock.now - s.tie_of(1).twirl < 1.0, 2.0), "a twirl")
	_mark("twirled")
	await tap("take_down")
	check(await until(func() -> bool: return _kind(1) == Sweet.NONE, 3.0), "and it ends when either wants")
	check(await _prompt_at(hazel, "E  Walk paw in paw with Hazel"), "then home, paw in paw: %s" % me().hands.prompt)
	world.base._remove.rpc(640)

	# Not everybody wants to be asked.
	_mark("shy")
	check(await until(func() -> bool: return not s.may(1, hazel.id), 5.0), "Hazel would rather not, says a setting")
	s.ask(Sweet.WALK, hazel.id)
	await wait(0.5)
	check(s.asking(1) == Sweet.NONE, "then nobody can ask")
	_empty_hand()
	await _prompt_at(hazel, "Hold up a paw to Hazel")
	await tap("interact")
	check(await _prompt_at(hazel, "Paw up to Hazel"), "and a paw up is just a paw up")
	await tap("take_down")
	_mark("shy_done")
	await until(func() -> bool: return s.may(1, hazel.id), 5.0)

	# Things a made-up guest could say.
	check(await _until_mark("nonsense_done"), "Hazel's odd requests are in")
	await wait(0.3)
	check(s.ties.is_empty() and t.snug.rows.is_empty() and not s.asks.has(hazel.id) and t.pairs.book.is_empty(), "and none of them did anything")

	await _belong(hazel)
	_mark("end")
	await wait(0.6)


## Both held paws end in the same place, on this computer.
func _paws_meet() -> bool:
	var tie := s.tie_of(me().id)
	if tie == null or not tie.has_meta("hold"):
		return false
	var at: Array[Vector3] = []
	for i in 2:
		var c := Sweet.body_of(world.players[[tie.a, tie.b][i]])
		at.append(c._arms[tie.paws[i]].global_transform * (c.fig.hands[tie.paws[i]] * 1.06))
	return at[0].distance_to(at[1]) < 0.14


func _belong(hazel: Player) -> void:
	Save.give({"heart_locket": 1, "note_paper": 3})
	me().teleport(PIER + Vector3(0, 0, 3))
	_mark("belong")
	await _until_mark("belong_ready")
	await wait(0.4)
	me().hold_item("heart_locket")
	check(await _prompt_at(hazel, "E  Ask Hazel to be sweethearts"), "a locket in the paw is a question: %s" % me().hands.prompt)
	await tap("turn")
	check(await _prompt_at(hazel, "to be partners"), "the word is theirs")
	await tap("turn")
	await tap("turn")
	await _prompt_at(hazel, "to be sweethearts")
	await tap("interact")
	_mark("asked_keep")
	check(await until(func() -> bool: return not Save.pair.is_empty(), 10.0), "Hazel says yes")
	await wait(0.5)
	check(t.pairs.are(1, hazel.id) and Pairs.mate_name() == "Hazel" and Save.count("heart_locket") == 0, "they belong together, and each gave something")
	check(Save.look_of_me.wear.get("hands", [""])[0] == "pair_bracelet", "Hazel's bracelet is on: %s" % [Save.look_of_me.wear])
	_mark("belonging")
	# A note only the two of them can read.
	world.base._add.rpc(630, "chest", Vector3i.ZERO, 0, PIER + Vector3(0, -0.05, 5.2), 0.0, {"items": {}}, false)
	await wait(0.3)
	t.notes._stick.rpc_id(1, 630, Vector3(0, 0.4, -0.36), Vector3(0, 0, -1), "Soup is on the stove")
	await wait(0.3)
	check(t.notes.notes.size() == 1 and t.notes.notes.values()[0].name == "Hazel", "a note for Hazel")
	_mark("note_left")
	check(await until(func() -> bool: return t.notes.notes.is_empty(), 15.0), "Hazel finds it")
	# Another word.
	Save.give({"heart_locket": 1})
	me().hold_item("heart_locket")
	check(await _prompt_at(hazel, "E  Ask Hazel to call it"), "they can call it something else")
	t.sweet.ask(Sweet.KEEP, hazel.id, "heart_locket|2")
	_mark("asked_word")
	check(await until(func() -> bool: return Save.pair.word == 2, 8.0) and Save.count("heart_locket") == 1, "best friends, then, and it costs nothing")
	var id: String = Save.pair.id
	var since: int = Save.pair.since
	# Hazel leaves, and comes back as they were.
	_mark("go")
	check(await until(func() -> bool: return _named("Hazel") == null, 15.0), "Hazel leaves")
	check(t.pairs.mate() == 0 and Save.pair.id == id, "still together")
	_mark("back")
	check(await until(func() -> bool: return _named("Hazel") != null and t.pairs.mate() != 0, 20.0), "and is known again")
	_mark("known")
	t.notes._stick.rpc_id(1, 630, Vector3(0.2, 0.4, -0.36), Vector3(0, 0, -1), "Still here")
	await wait(0.2)
	# Then Hazel's save is lost: a new token, the same name.
	check(await until(func() -> bool: return _named("Hazel") == null, 15.0), "Hazel loses everything")
	_mark("new_start")
	check(await until(func() -> bool: return _named("Hazel") != null, 20.0), "and starts over")
	hazel = _named("Hazel")
	await _until_mark("new_here")
	await wait(0.6)
	check(t.pairs.mate() == 0 and t.pairs.lost_me(hazel.id), "a stranger with a name we know")
	check(await _prompt_at(hazel, "E  Ask Hazel whether it's them"), "so we can ask: %s" % me().hands.prompt)
	await tap("interact")
	_mark("asked_again")
	check(await until(func() -> bool: return t.pairs.mate() == hazel.id, 10.0), "it's them")
	check(Save.pair.id == id and Save.pair.since == since and Save.pair.word == 2, "and nothing they had is lost")
	# Whoever wants to, can go.
	_mark("part")
	check(await until(func() -> bool: return Save.pair.is_empty(), 10.0) and t.pairs.mate() == 0, "one word from one of them ends it")
	check(noted.any(func(l: String) -> bool: return l.begins_with("You and Hazel go your own ways")), "kindly")
	check(id in t.pairs.over and Save.can_wear("pair_bracelet"), "and the bracelet stays")


# ------------------------------------------------------------------ guest

func _join() -> bool:
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest connects")
	return await until(func() -> bool: return Net.active and me() != null and world.players.has(1), 16.0)


func _yes_to(who: Player, words: String) -> bool:
	if not await _prompt_at(who, words, 8.0):
		return false
	await tap("interact")
	return true


func _guest() -> void:
	Save.player_name = "Hazel"
	await _until_mark("world", 25.0)
	if not await _join():
		check(false, "guest is in")
		return
	_calm()
	_empty_hand()
	var beside := PIER + Vector3(0, 0, -1.7)
	me().teleport(beside)
	var clover: Player = world.players[1]
	await wait(0.5)
	_mark("guest_here")

	await _until_mark("paw_up", 30.0)
	check(await _prompt_at(clover, "E  High five Clover\nHold it for a hug"), "a paw says what E does")
	press("interact")
	await wait(0.6)
	press("interact", false)
	await _until_mark("asked_no", 60.0)
	check(await _prompt_at(clover, "E  Take Clover's paw"), "guest is asked: %s" % me().hands.prompt)
	check(me().hands.keys == "X  Not now", "and can say no")
	await tap("take_down")
	await wait(0.3)
	check(s.tie_of(me().id) == null, "which is fine")
	_mark("said_no")

	await _until_mark("asked_walk")
	check(await _yes_to(clover, "E  Take Clover's paw"), "guest takes the paw")
	check(await until(func() -> bool: return _kind(me().id) == Sweet.WALK, 4.0), "paw in paw here too")
	check(await until(func() -> bool: return me().hands.keys == "X  Let go", 3.0), "it says how to let go")
	await _until_mark("your_lead", 40.0)
	await wait(0.4)
	me().yaw = 0.0
	press("forward")
	check(await until(func() -> bool: return s.tie_of(me().id) != null and s.tie_of(me().id).a == me().id, 4.0), "walking off takes the lead")
	await wait(1.0)
	press("forward", false)
	await wait(0.4)
	_mark("led")
	await _until_mark("edge_walk")
	me().teleport(PIER + Vector3(0, 0, -0.7))
	await wait(0.3)
	_mark("edge_ready")
	await _until_mark("asked_edge")
	await _yes_to(clover, "E  Take Clover's paw")
	await _until_mark("asked_on_the_way", 40.0)
	check(await _yes_to(clover, "E  Let Clover kiss your cheek"), "guest doesn't mind")
	check(await until(func() -> bool: return _kind(me().id) == Sweet.KISS, 3.0), "a kiss, and then on")
	await _until_mark("walked_on")
	await _until_mark("late_ready", 60.0)
	await wait(1.0)
	await tap("take_down")
	check(await until(func() -> bool: return _kind(me().id) == Sweet.NONE, 3.0), "X lets go")

	await _until_mark("door_up")
	me().teleport(Pieces.center(Vector3i(0, 0, -14)) + Vector3(0, 0.1, 2.0))
	await wait(0.4)
	_mark("door_ready")
	await _until_mark("asked_walk2")
	await _yes_to(clover, "E  Take Clover's paw")
	await _until_mark("run_off", 40.0)
	me().teleport(beside)
	await wait(0.4)
	_mark("run_ready")
	await _until_mark("asked_walk3")
	await _yes_to(clover, "E  Take Clover's paw")
	await _until_mark("kiss", 30.0)
	me().teleport(beside)
	await wait(0.6)
	await until(func() -> bool: return _kind(me().id) == Sweet.NONE, 4.0)
	s.ask(Sweet.KISS, 1)
	_mark("asked_kiss")
	check(await until(func() -> bool: return _kind(me().id) == Sweet.KISS, 9.0), "guest may")
	await _until_mark("kissed")
	check(Save.tally.get("kissed", 0) == 2 or DisplayServer.get_name() == "headless", "it's remembered")

	await _until_mark("sofa")
	await wait(0.4)
	me().teleport(PIER + Vector3(0.8, 0, -1.6))
	await wait(0.3)
	me().sit(world.base.pieces[620])
	await wait(0.6)
	check(me().sitting and t.snug.neighbour(me().id) == 1, "guest sits down beside Clover")
	_mark("beside")
	await _until_mark("asked_lean", 40.0)
	check(await _prompt("E  Lean on Clover too"), "guest is asked without looking round")
	await tap("interact")
	check(await until(func() -> bool: return _kind(me().id) == Sweet.LEAN, 4.0), "and leans too")
	await _until_mark("stood", 30.0)
	await wait(0.4)
	if me().sitting:
		me().stand_up()
	await _until_mark("bedtime")
	me().teleport(PIER + Vector3(1.7, 0, -7))
	await wait(0.6)
	face(PIER + Vector3(0.5, 0.4, -8))
	await _prompt("E  Sleep")
	await tap("interact")
	check(await until(func() -> bool: return me().asleep and t.snug.rows.get(621, []) == [1, me().id], 4.0), "guest has the other side")
	_mark("in_bed")
	Bedding.unseen = false
	await until(func() -> bool: return not me().asleep, 15.0)
	check(await until(func() -> bool: return not clover.asleep, 3.0) and await until(func() -> bool: return _zeds(world.base.pieces[621]) == 0, 0.5), "no letters left over the empty bed for the guest (%d)" % _zeds(world.base.pieces[621]))
	await _until_mark("dance", 30.0)
	me().teleport(PIER + Vector3(0, 0, 1.5))
	await wait(0.5)
	_mark("dance_ready")
	await _until_mark("asked_dance")
	check(await _yes_to(clover, "E  Dance with Clover"), "guest dances")
	await _until_mark("twirled", 30.0)
	await _until_mark("shy")
	Settings.now.close = Sweet.NOBODY
	await _until_mark("shy_done", 30.0)
	Settings.now.close = Sweet.EVERYONE
	await until(func() -> bool: return s.may(1, me().id), 4.0)

	# What nobody should get away with.
	s._answer.rpc_id(1, 1, true, "")
	s._ask_for.rpc_id(1, 99, 1, "")
	s._ask_for.rpc_id(1, Sweet.LEAN, 1, "")
	s._ask_for.rpc_id(1, Sweet.WALK, 777, "")
	s._ask_for.rpc_id(1, Sweet.KEEP, 1, "crown|9")
	s._lead.rpc_id(1)
	s._twirl.rpc_id(1)
	t.snug._sit.rpc_id(1, 620, 7)
	t.snug._sit.rpc_id(1, 424242, 0)
	t.snug._sit_edge.rpc_id(1, Vector3(NAN, 0, 0), 0.0)
	t.pairs._part.rpc_id(1, "ab".repeat(12))
	t.pairs._my_book.rpc_id(1, {"id": "ab".repeat(12), "a": "1".repeat(64), "b": "2".repeat(64), "an": "x", "bn": "y", "word": 0, "since": 5}, [3, "x"])
	await wait(0.4)
	me().teleport(PIER + Vector3(0, 0, -14))
	await wait(0.4)
	s._ask_for.rpc_id(1, Sweet.WALK, 1, "")
	await wait(0.4)
	_mark("nonsense_done")

	await _until_mark("belong", 30.0)
	me().teleport(PIER + Vector3(0, 0, 1.4))
	Save.pack = {"fibre": 6}
	_empty_hand()
	await wait(0.5)
	_mark("belong_ready")
	await _until_mark("asked_keep", 30.0)
	check(await _prompt_at(clover, "Clover asks: sweethearts?"), "guest is asked: %s" % me().hands.prompt.replace("\n", " / "))
	check(me().hands.prompt.contains("own bracelet, woven now"), "with fibre enough for a bracelet of their own")
	await tap("interact")
	check(await until(func() -> bool: return Pairs.mate_name() == "Clover", 5.0) and Save.count("fibre") == 2, "guest belongs with Clover, for four fibre")
	check(Save.look_of_me.wear.get("neck", [""])[0] == "pair_locket", "and wears the locket")
	await _until_mark("note_left", 20.0)
	check(await until(func() -> bool: return noted.any(func(l: String) -> bool: return l.begins_with("Clover left you a note, on the chest")), 5.0), "guest hears there's a note: %s" % [noted.slice(-3)])
	face(world.base.pieces[630].pos + Vector3(0, 0.4, -0.36))
	me().teleport(PIER + Vector3(0, 0, 3.4))
	await wait(0.2)
	face(world.base.pieces[630].pos + Vector3(0, 0.4, -0.36))
	check(await until(func() -> bool: return _slip().begins_with("Clover wrote / Soup is on the stove"), 4.0), "and reads it: %s" % _slip())
	await tap("interact")
	check(await until(func() -> bool: return Save.love_notes.size() == 1, 4.0) and Save.love_notes[0].from == "Clover", "and keeps it")
	me().teleport(PIER + Vector3(0, 0, 1.4))
	await _until_mark("asked_word", 20.0)
	check(await _yes_to(clover, "would like to call you two best friends"), "guest agrees on another word")
	check(await until(func() -> bool: return Save.pair.get("word", 0) == 2 and Save.count("fibre") == 2, 4.0), "best friends")
	await _until_mark("go", 20.0)
	var had := Save.pair.duplicate()
	Net.leave()
	await _until_mark("back", 20.0)
	await _join()
	check(await until(func() -> bool: return t.pairs.mate() == 1, 6.0) and Save.pair == had and Save.count("fibre") == 2, "guest is back and nothing was paid twice")
	await _until_mark("known", 20.0)
	await wait(0.3)
	Net.leave()
	await wait(0.2)
	Save.token = Crypto.new().generate_random_bytes(24).hex_encode()
	Save.pair = {}
	Save.pairs_paid = []
	Save.owned = []
	Save.look_of_me = Wardrobe.plain()
	Save.pack = {"fibre": 1}
	await _until_mark("new_start", 20.0)
	await _join()
	await wait(0.8)                               # they're put back where they left first
	_calm()
	me().teleport(PIER + Vector3(0, 0, 1.4))
	clover = world.players[1]
	await wait(0.5)
	check(t.pairs.mate() == 0 and Save.pair.is_empty(), "a new start knows nothing")
	_mark("new_here")
	await _until_mark("asked_again", 20.0)
	check(await _yes_to(clover, "E  It's me"), "but Clover asks")
	check(await until(func() -> bool: return Save.pair.get("id", "") == had.id and Save.pair.since == had.since, 5.0), "and it's all there again")
	check(Save.can_wear("pair_locket"), "the locket too")
	check(await until(func() -> bool: return t.notes.seen.values().any(func(n: Dictionary) -> bool: return n.yours and n.text == "Still here"), 4.0), "and the note that waited")
	await _until_mark("part", 20.0)
	await wait(0.4)
	t.pairs.part()
	check(Save.pair.is_empty(), "guest goes their own way")
	await _until_mark("end", 20.0)


# ------------------------------------------------------------------ the third

func _late() -> void:
	Save.player_name = "Moss"
	await _until_mark("walked_on", 90.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "third connects")
	if not await until(func() -> bool: return Net.active and world.players.size() == 3 and me() != null, 16.0):
		check(false, "third is in")
		_mark("late_ready")
		return
	_calm()
	_empty_hand()
	me().teleport(PIER + Vector3(1.2, 0, 7))
	await wait(0.8)
	var hazel := _named("Hazel")
	check(_kind(1) == Sweet.WALK and _kind(hazel.id) == Sweet.WALK, "who comes later sees them paw in paw")
	check(_paws_meet_between(1), "really joined")
	_mark("late_ready")
	await _until_mark("beside", 90.0)
	await wait(0.4)
	me().teleport(PIER + Vector3(0, 0, -1.4))
	await wait(0.4)
	me().sit(world.base.pieces[620])
	t.snug._sit.rpc_id(1, 620, 0)
	await wait(0.6)
	check(not me().sitting and not t.snug.rows[620].has(me().id), "there's no room for a third")
	me().teleport(PIER + Vector3(1.2, 0, 7))
	_mark("third_tried")
	await _until_mark("covered", 40.0)
	check(await until(func() -> bool: return _kind(1) == Sweet.LEAN and s.tie_of(1).has_meta("cover"), 4.0), "a third sees them under their blanket")
	_mark("late_saw_lean")
	await _until_mark("bedtime", 30.0)
	await _until_mark("both_in_bed", 30.0)
	# The night passes when everybody sleeps, so the third leaves the two to it.
	Net.leave()
	await wait(0.3)
	await _until_mark("belonging", 120.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "third comes back")
	await until(func() -> bool: return Net.active and world.players.size() == 3 and me() != null, 16.0)
	_calm()
	me().teleport(PIER + Vector3(1.2, 0, 7))
	hazel = _named("Hazel")
	check(await until(func() -> bool: return hazel != null and t.pairs.are(1, hazel.id), 5.0), "a third knows who belongs together")
	if await until(func() -> bool: return not t.notes.seen.is_empty(), 12.0):
		var note: Dictionary = t.notes.seen.values()[0]
		check(note.text == "" and note.name == "Hazel" and not note.yours, "and sees a note, but not what's in it: %s" % note)
	else:
		check(false, "the third sees the note")
	# Saying so in one's own save is not enough to have two names up where everybody reads them.
	Save.pair = {"id": "77".repeat(12), "a": Pairs.my_token(), "b": "5".repeat(64), "an": "Moss", "bn": "Clover", "ga": "woven_bracelet", "gb": "woven_bracelet", "word": 0, "since": 1700000000}
	await wait(1.0)                   # we told the world about ourselves a moment ago, one at a time
	t.pairs._my_book.rpc_id(1, Save.pair, [])
	await wait(0.6)
	noted.clear()
	t.carvings._carve.rpc_id(1, "h1", me().global_position + Vector3.UP, Vector3.RIGHT)
	check(await until(func() -> bool: return noted.any(func(l: String) -> bool: return l.begins_with("That waits until Clover")), 3.0) and t.pairs.mate() == 0 and t.carvings.cut.is_empty(), "a third can't claim somebody for everyone to read")
	Save.pair = {}
	await _until_mark("end", 90.0)


func _paws_meet_between(a: int) -> bool:
	var tie := s.tie_of(a)
	if tie == null or not tie.has_meta("hold"):
		return false
	var at: Array[Vector3] = []
	for i in 2:
		var c := Sweet.body_of(world.players[[tie.a, tie.b][i]])
		at.append(c._arms[tie.paws[i]].global_transform * (c.fig.hands[tie.paws[i]] * 1.06))
	return at[0].distance_to(at[1]) < 0.14
