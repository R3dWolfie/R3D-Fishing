extends Bot
## tools/test.sh own_plants: plants people grow themselves. The number that says what one is, who
## takes after whom, a night in the bed, the sign and the name, picking, cooking, selling, the
## islanders' beds, sitting on a big one, sixty kinds, odd names, saving, then a host and a guest.

const PORT := 24983
const BED_A := Vector3(0.0, 1.3, -40.0)          # on the pier
const BED_B := Vector3(0.0, 1.3, -44.0)

var b: Base
var g: OwnGarden
var sync := ""


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	b = world.base
	g = b.own_plants
	match role:
		"host":
			await _host()
		"guest":
			await _guest()
		_:
			await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


static func row(id: int, kind: String, at: Vector3, data := {}, yaw := 0.0) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, yaw, data]


static func bed(crops: Array, grown := 1.0, extra := {}) -> Dictionary:
	var plots: Array = []
	for crop: String in crops:
		if crop.is_empty():
			plots.append(Garden.empty())
		elif crop == "firm":
			plots.append(Garden.empty(0, true))
		else:
			plots.append(Garden.plant(crop, 0, grown, grown * 0.9))
	var d := {"plots": plots, "moisture": 0.6, "rich": 0}
	d.merge(extra)
	return d


static func own(base: String, shape := 0, color := 0, color2 := 0, pattern := 0, quirk := 0) -> String:
	return OwnPlants.id_of({"base": base, "shape": shape, "color": color, "color2": color2, "pattern": pattern, "quirk": quirk})


func _calm() -> void:
	world.lurker.set_physics_process(false)
	Save.food = 60
	Save.drink = 60
	Controls.set_menu_open(false)


## To the other side of the next sunrise, as sleeping does.
func _night() -> void:
	var skipped := world.clock.sleep()
	b._run(skipped, true)


func _stand_by(p: Base.Piece, side := Vector3(0, 0.06, 1.3)) -> void:
	me().teleport(p.pos + side)
	await wait(0.25)


func _solo() -> void:
	Net.play_solo()
	await wait(0.2)
	_calm()
	Save.tools = ["rod", "axe", "can", "hoe", "hammer"]
	Save.pack = {}
	b.load_state([])
	Clock.now = Clock.DAY * 8.3
	_numbers()
	_children()
	_nights()
	await _by_hand()
	_words()
	_looks()
	await _seat()
	_kitchen()
	_selling()
	_abroad()
	_names()
	await _sixty()
	await _reload()


# ------------------------------------------------------------------ what the number says

func _numbers() -> void:
	var seen := {}
	var whole := true
	var longest := 0
	for base: String in OwnPlants.BASES:
		for shape in OwnPlants.SHAPES.size():
			for color in OwnPlants.COLORS.size():
				for quirk in OwnPlants.QUIRKS.size():
					var id := own(base, shape, color, 3, 2 if color % 3 == 0 else 0, quirk)
					if id.is_empty():
						continue
					var it := OwnPlants.genes(id)
					whole = whole and not it.is_empty() and OwnPlants.id_of(it) == id and OwnPlants.is_own(id)
					longest = maxi(longest, id.length())
					seen[id] = true
	check(whole and seen.size() > 5000, "every plant has one number and comes back out of it (%d of them)" % seen.size())
	check(longest <= 12, "no id is longer than 12 (%d)" % longest)
	var bad := ["own_", "own_0", "own_1", "own_-5", "own_007", "own_99999999", "own_21504000", "own_12x", "own_s.lemon.mussel", "carrot", "seed_own_", "own_4.5", "own_ 41", ""]
	check(not bad.any(func(id: String) -> bool: return OwnPlants.is_own(id) or OwnPlants.is_item(id)), "nothing else passes for one")
	check(not OwnPlants.is_item(5) and not OwnPlants.is_item(null) and not OwnPlants.is_item(["own_41"]), "nor anything that isn't even a word")
	check(own("tomato", OwnPlants.Shape.ROUND, 1).is_empty() and own("carrot", OwnPlants.Shape.LONG, 2).is_empty(), "a round red tomato is a tomato")
	check(OwnDish.is_key("own_s.lemon.mussel") and not OwnPlants.is_own("own_s.lemon.mussel") and not OwnDish.is_key(own("carrot", 2)), "dishes and plants don't get mixed up")


func _children() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var parents := ["carrot", "tomato", "pumpkin", "potato", "pea", "sweetcorn", "radish", "kale", "melon", "daisy", "poppy", "bluebell", "lavender", "cocoa", "kettle_mint", own("carrot", 2, 5, 0, 0, 1), own("melon", 5, 7, 8, 2)]
	var fine := true
	var kinds := {}
	var from_one := true
	for i in 3000:
		var a: String = parents[rng.randi() % parents.size()]
		var c: String = parents[rng.randi() % parents.size()]
		var rolls: Array = []
		for j in 8:
			rolls.append(rng.randf())
		var kid := OwnPlants.child(a, c, [OwnPlants.Quirk.GLOWS] if i % 3 == 0 else [], rolls)
		if not OwnPlants.pair(a, c):
			fine = fine and kid.is_empty()
			continue
		fine = fine and OwnPlants.is_own(kid) and kid != a and kid != c
		from_one = from_one and OwnPlants.genes(kid).get("base", "") in [OwnPlants.base_of(a), OwnPlants.base_of(c)]
		kinds[kid] = true
	check(fine and from_one, "a child is always something new, and one of the two (%d kinds out of 3000 nights)" % kinds.size())
	check(not OwnPlants.pair("daisy", "poppy") and not OwnPlants.pair("carrot", "carrot") and OwnPlants.pair("carrot", "daisy"), "flowers keep their own crosses, and two of the same stay what they are")
	# What rubs off is what one sees beside it.
	var half := [0.9, 0.1, 0.1, 0.9, 0.5, 0.7, 0.5, 0.5]
	var kid := OwnPlants.genes(OwnPlants.child("melon", "potato", [], half))
	check(kid.shape == OwnPlants.Shape.SQUARE and kid.base == "melon", "a melon beside a potato turns square (%s)" % OwnPlants.auto_name(OwnPlants.id_of(kid)))
	kid = OwnPlants.genes(OwnPlants.child("carrot", "bluebell", [], half))
	check(kid.color == 5 and kid.base == "carrot", "a carrot beside a bluebell turns blue")
	kid = OwnPlants.genes(OwnPlants.child("tomato", "pumpkin", [], half))
	check(kid.shape == OwnPlants.Shape.CHAIR and kid.base == "tomato", "a tomato beside a pumpkin gets as big as a chair")
	half[5] = 0.2
	kid = OwnPlants.genes(OwnPlants.child("carrot", "poppy", [OwnPlants.Quirk.GLOWS], half))
	check(kid.quirk == OwnPlants.Quirk.GLOWS, "a lamp beside the bed makes it glow")


# ------------------------------------------------------------------ a night in the bed

func _nights() -> void:
	b.load_state([row(1, "planter", BED_A, bed(["carrot", "", "tomato", "", "", ""]))])
	var p: Base.Piece = b.pieces[1]
	Clock.now = Clock.DAY * 8.3
	_night()
	var fresh: Array = p.data.plots.filter(func(plot: Dictionary) -> bool: return plot.has("born"))
	check(fresh.size() == 1 and OwnPlants.is_own(p.data.plots[1].get("crop", "")), "a free place between two ripe ones has something new in the morning (%s)" % OwnPlants.auto_name(p.data.plots[1].get("crop", "")))
	check(p.data.plots[0].crop == "carrot" and p.data.plots[2].crop == "tomato" and float(p.data.plots[0].grown) >= 1.0, "the two themselves stay")
	var before := _count(p)
	b._run(Clock.DAY * 0.3, true)
	Clock.now += Clock.DAY * 0.3
	check(_count(p) == before, "one a night, not one a look")
	# What doesn't: too young, weeds, hard earth, no room, planted by a toy.
	for what: Array in [["too young", ["carrot", "", "tomato", "", "", ""], 0.6], ["firm earth", ["carrot", "firm", "tomato", "firm", "firm", "firm"], 1.0], ["far apart", ["carrot", "firm", "firm", "firm", "", "tomato"], 1.0], ["the same twice", ["carrot", "", "carrot", "", "", ""], 1.0]]:
		b.load_state([row(1, "planter", BED_A, bed(what[1], what[2]))])
		p = b.pieces[1]
		p.data.moisture = 0.0                  # so they don't ripen in the meantime
		_night()
		check(_count(p) == 0, "nothing new: %s" % what[0])
	b.load_state([row(1, "planter", BED_A, bed(["carrot", "", "tomato", "", "", ""]))])
	b.pieces[1].data.plots[0]["toy"] = true
	_night()
	check(_count(b.pieces[1]) == 0, "nothing new where a toy did the planting")
	# Six nights away: at most one a night, and never more than there's room for.
	b.load_state([row(1, "planter", BED_A, bed(["carrot", "", "tomato", "", "", ""]))])
	for i in 6:
		_night()
	check(_count(b.pieces[1]) <= 4, "a bed never holds more than its six places")
	b.load_state([row(1, "planter", BED_A, bed(["carrot", "", "tomato", "", "", ""])), row(2, "lamp", BED_A + Vector3(1.6, 0, 0)), row(3, "scarecrow", BED_A + Vector3(-1.9, 0, 0)), row(4, "compost_bin", BED_A + Vector3(0, 0, 9))])
	check(g.beside(b.pieces[1]) == [OwnPlants.Quirk.GLOWS, OwnPlants.Quirk.HAT], "a lamp and a scarecrow beside the bed rub off, a bin far away doesn't")


func _count(p: Base.Piece) -> int:
	return p.data.plots.filter(func(plot: Dictionary) -> bool: return OwnPlants.is_own(plot.get("crop", ""))).size()


# ------------------------------------------------------------------ the sign, the name, the harvest

func _by_hand() -> void:
	OwnPlants.known.clear()
	var id := own("carrot", 0, 5, 0, 0, OwnPlants.Quirk.GLOWS)
	b.load_state([row(1, "planter", BED_A, bed(["firm", "", "firm", "firm", id, "firm"]))])
	await wait(0.2)
	var p: Base.Piece = b.pieces[1]
	check(p.parts.has(OwnPlantDress.SIGN) and p.parts.has(OwnPlantDress.LIGHT), "a ripe one without a name has its sign, and it glows")
	await _stand_by(p)
	face(Garden.at(p, 4) + Vector3.UP * 0.1)
	await wait(0.25)
	check(me().hands.prompt.count("\n") <= 1, "never more than two lines at a bed (%s)" % me().hands.prompt.replace("\n", " / "))
	var want := "Pick a name for it"
	check(me().hands.prompt.contains(want), "looking at it asks for a name (%s)" % me().hands.prompt.get_slice("\n", 0))
	tap("interact")
	check(await until(func() -> bool: return main.hud.panels.kind == OwnPlantPage.KIND, 2.0), "and that opens the plant book at its page")
	await wait(0.2)
	var field := _field()
	check(field != null and field.has_focus() and field.placeholder_text == OwnPlants.auto_name(id), "with a line to write in, and what one sees as the suggestion (%s)" % (field.placeholder_text if field != null else "none"))
	_fits()
	field.text = "Moonstick"
	field.text_submitted.emit(field.text)
	check(await until(func() -> bool: return OwnPlants.title(id) == "Moonstick", 2.0), "it has its name")
	check(main.hud.panels.kind.is_empty() and not p.parts.has(OwnPlantDress.SIGN), "the book closes and the sign is gone")
	check(Items.LIST[id].name == "Moonstick" and Items.LIST[OwnPlants.seed_of(id)].name == "Moonstick seeds", "in the pack it's called that too")
	check(Save.plant_names.get(id) == "Moonstick", "and the player remembers it for other worlds")
	world.deeds.look()
	check(world.deeds.is_done("own_plant"), "that's a small achievement")
	await wait(0.4)
	face(Garden.at(p, 4) + Vector3.UP * 0.1)
	await wait(0.25)
	tap("interact")
	check(await until(func() -> bool: return Save.count(id) > 0, 2.0), "now it can be picked (%d)" % Save.count(id))
	check(Save.count(OwnPlants.seed_of(id)) == 3, "with a seed for every star, so there can be more of them (%d)" % Save.count(OwnPlants.seed_of(id)))
	# Its seeds grow like any others.
	me().hold_item(OwnPlants.seed_of(id))
	await wait(0.2)
	face(Garden.at(p, 1))
	await wait(0.25)
	check(me().hands.prompt.to_lower().contains("plant moonstick seeds"), "its seeds are planted like any (%s)" % me().hands.prompt.get_slice("\n", 0))
	tap("reel")
	check(await until(func() -> bool: return p.data.plots[1].get("crop", "") == id, 2.0), "and it grows")
	p.data.plots[1].grown = 1.0
	b._tell(p)
	await wait(0.2)
	check(not p.parts.has(OwnPlantDress.SIGN), "a second one needs no sign")
	me().put_away() if me().has_method("put_away") else null


func _field(node: Node = null) -> LineEdit:
	var at: Node = main.hud.panels if node == null else node
	if at is LineEdit:
		return at
	for child in at.get_children():
		var found := _field(child)
		if found != null:
			return found
	return null


## Nothing in the open book sticks out of it.
func _fits() -> void:
	var panels: Control = main.hud.panels
	var bad := PackedStringArray()
	var book: Control = panels.find_children("*", "BookPage", true, false)[0] if not panels.find_children("*", "BookPage", true, false).is_empty() else null
	if book == null:
		check(false, "the book is open")
		return
	var frame := book.get_global_rect().grow(2.0)
	for l: Node in book.find_children("*", "Label", true, false):
		var r := (l as Control).get_global_rect()
		if (l as Control).is_visible_in_tree() and not frame.encloses(r) and not (l as Label).text.is_empty():
			bad.append((l as Label).text)
	for l: Node in book.find_children("*", "LineEdit", true, false):
		if not frame.encloses((l as Control).get_global_rect()):
			bad.append("the name")
	check(bad.is_empty(), "everything on the page fits (%s)" % ", ".join(bad))


func _words() -> void:
	var longest := 0
	for base: String in OwnPlants.BASES:
		for shape in OwnPlants.SHAPES.size():
			for color in OwnPlants.COLORS.size():
				for pattern in OwnPlants.PATTERNS.size():
					var id := own(base, shape, color, 8, pattern, (shape + color) % 9)
					if not id.is_empty():
						longest = maxi(longest, OwnPlants.auto_name(id).length())
	check(longest <= OwnPlants.NAME_MOST, "what one sees fits where a name fits (%d)" % longest)
	b.load_state([row(1, "planter", BED_A, bed(["carrot", "", "tomato", "", "", ""]))])
	Save.tally.erase("told_cross")
	check(g.hint(b.pieces[1], 0) and g.hint(b.pieces[1], 2) and not g.hint(b.pieces[1], 1), "two ripe ones with room between them have something to say")
	Save.tally["told_cross"] = OwnGarden.TOLD_MOST
	check(not g.hint(b.pieces[1], 0), "but only the first three times ever")
	Save.tally.erase("told_cross")
	b.load_state([row(1, "planter", BED_A, bed(["carrot", "tomato", "firm", "firm", "firm", "firm"]))])
	check(not g.hint(b.pieces[1], 0), "without room there's nothing to say")
	var fresh := bed([own("carrot", 2), own("melon", 2), "", "", "", ""], 0.5)
	b.load_state([row(1, "planter", BED_A, fresh)])
	OwnPlants.known.clear()
	check(BedWords.line(b, b.pieces[1], 0) == "Something new", "until it's ripe nobody knows what it is (%s)" % BedWords.line(b, b.pieces[1], 0))


func _looks() -> void:
	var fine := true
	var worst := 0
	for base: String in OwnPlants.BASES:
		for shape in OwnPlants.SHAPES.size():
			var most := 0
			for quirk: int in [0, 4, 8]:
				var id := own(base, shape, 6, 8, shape % 6, quirk)
				for step in 5:
					var mesh := OwnPlantLooks.plant(id, step)
					var box := mesh.get_aabb()
					most = maxi(most, mesh.surface_get_array_len(0) / 3)
					if not box.position.is_finite() or not box.size.is_finite() or box.size.y < 0.03 or box.size.x > 0.86 or box.size.z > 0.86:
						fine = false
						print("NOTE  %s step %d is %s" % [OwnPlants.auto_name(id), step, box.size])
			worst = maxi(worst, most)
			if most >= 13500:
				print("NOTE  %s %s has %d triangles" % [OwnPlants.SHAPES[shape], base, most])
	check(fine, "every shape of every crop has a size that fits its place")
	check(worst < 13500, "none is a heavy model (%d triangles)" % worst)


# ------------------------------------------------------------------ one as big as a chair

func _seat() -> void:
	var id := own("tomato", OwnPlants.Shape.CHAIR)
	OwnPlants.learn(id)
	check(OwnPlants.genes(id).shape == OwnPlants.Shape.CHAIR and Items.CROPS[id].gives[id] == 1, "only one grows on a plant that big")
	b.load_state([])
	Save.pack = {}
	Save.give({id: 1})
	me().teleport(BED_A + Vector3(0, 0.06, 0))
	me().hold_item(id)
	await wait(0.2)
	face(BED_A + Vector3(0, 0, -1.6))
	await wait(0.3)
	tap("reel")
	check(await until(func() -> bool: return b.pieces.values().any(func(q: Base.Piece) -> bool: return q.kind == OwnSeat.KIND), 2.0) and Save.count(id) == 0, "it can be set down (%s)" % str(me().hands.builder.why))
	var seat: Base.Piece = null
	for q: Base.Piece in b.pieces.values():
		seat = q if q.kind == OwnSeat.KIND else seat
	if seat == null:
		return
	me().hold("") if me().held != "" else null
	await wait(0.2)
	face(seat.pos + Vector3.UP * 0.25)
	await wait(0.3)
	check(me().hands.prompt.contains("Sit"), "and sat on (%s)" % me().hands.prompt)
	tap("interact")
	check(await until(func() -> bool: return me().sitting, 2.0), "sitting on a tomato")
	me().stand_up()
	await wait(0.3)
	check(b.take_down(seat.id).is_empty(), "it can be taken up again")
	check(await until(func() -> bool: return Save.count(id) == 1, 2.0), "and is back in the pack")


# ------------------------------------------------------------------ cooking and selling

func _kitchen() -> void:
	var id := own("carrot", 0, 5, 0, 0, OwnPlants.Quirk.GLOWS)
	check(Cookbook.food_color(id).is_equal_approx(OwnPlants.COLORS[5][1]), "it brings its colour to the pot")
	var key := OwnDish.key_for("pot", [id, "mussel"])
	check(OwnDish.is_key(key) and OwnDish.needs(key).has(id), "it goes into dishes of one's own (%s, %s)" % [key, OwnDish.title(key)])
	check(OwnDish.row(key)[3] == "eyes", "a glowing one lets you see in the dark")
	var four := OwnDish.key_for("pan", [own("kale", 8, 14, 3, 5, 8), own("melon", 8, 14, 3, 5, 8), own("radish", 8, 14, 3, 5, 8), own("sweetcorn", 8, 14, 13, 5, 8)])
	check(OwnDish.is_key(four) and OwnDish.key_in("meal_%s_3" % four) == four, "four of the longest still make a dish (%d letters)" % ("meal_%s_3" % four).length())


func _selling() -> void:
	OwnPlants.known.clear()
	var plain := own("carrot", 0, 5)
	var odd := own("carrot", 5, 5, 3, 2, 1)
	OwnPlants.learn(plain)
	OwnPlants.learn(odd)
	check(FarmStand.price_of(odd) > FarmStand.price_of(plain) and FarmStand.price_of(plain) > FarmStand.price_of("carrot"), "the odder the dearer ($%d, $%d, $%d)" % [FarmStand.price_of("carrot"), FarmStand.price_of(plain), FarmStand.price_of(odd)])
	check(FarmStand.sellable(odd) and FarmStand.sellable(OwnPlants.seed_of(odd)) and not FarmStand.sellable("seed_carrot"), "the stall takes them and their seeds")
	OwnPlants.known[odd] = {"name": "", "by": "Hazel", "key": "", "n": 1, "sold": 0.0, "at": Clock.now}
	var first := OwnPlants.price(odd)
	g.sold(odd, 24)
	var after := OwnPlants.price(odd)
	check(after < first * 0.6, "when everybody has one it fetches less ($%d, then $%d)" % [first, after])
	Clock.now += Clock.DAY * 25.0
	check(OwnPlants.price(odd) >= first - 1, "and later it goes up again ($%d)" % OwnPlants.price(odd))


func _abroad() -> void:
	g.abroad.reset()
	var ids: Array = []
	for color in range(1, 9):
		ids.append(own("melon", 2, color))
	for id: String in ids:
		if not id.is_empty():
			g.sold(OwnPlants.seed_of(id))
	var much := 0
	for isle: int in g.abroad.rows:
		much += g.abroad.rows[isle].size()
	check(much == 8 and g.abroad.rows.values().all(func(list: Array) -> bool: return list.size() <= OwnAbroad.MOST), "seeds that were sold come up in the islanders' beds (%d)" % much)
	var isle: int = g.abroad.rows.keys()[0]
	var seen := {}
	check(g.abroad.line(isle, seen).is_empty(), "nobody talks about a seedling")
	Clock.now += Clock.DAY * 2.0
	var line := g.abroad.line(isle, seen)
	check(line.length() > 10 and not line.contains("%"), "once it's up they have something to say about it (%s)" % line)
	var spots := 0
	for i: int in world.isles.sites:
		spots += int(OwnAbroad.spot(world.isles.sites[i]).is_finite())
	check(spots == world.isles.sites.size() and spots == 5, "every island has room for a bed (%d of %d)" % [spots, world.isles.sites.size()])
	for i in OwnAbroad.LINES.size():
		for words: String in OwnAbroad.LINES[i]:
			check(words.length() < 100 and not words.contains("!"), "a line fits one breath: %s" % words) if words.length() >= 100 or words.contains("!") else null


# ------------------------------------------------------------------ names, sixty kinds, saving

func _names() -> void:
	for pair: Array in [["  Bob\n", "Bob"], ["a".repeat(500), "a".repeat(OwnPlants.NAME_MOST)], ["\u202eevil\u200b", "evil"], ["\t \n", ""], ["Möhre 🥕", "Möhre 🥕"], ["%s %d", "%s %d"], [7, ""], [null, ""]]:
		check(OwnGarden.tidy_name(pair[0]) == pair[1], "the name %s becomes \"%s\"" % [str(pair[0]).left(14).c_escape(), OwnGarden.tidy_name(pair[0])])


func _sixty() -> void:
	OwnPlants.known.clear()
	var many: Array = []
	for base: String in OwnPlants.BASES:
		for color in range(1, 14):
			var id := own(base, 2, color)
			if not id.is_empty() and many.size() < 64:
				many.append(id)
	for id: String in many:
		b.load_state([row(1, "planter", BED_A, bed([id, "firm", "firm", "firm", "firm", "firm"]))])
		me().teleport(BED_A + Vector3(0, 0.06, 1.3))
		g._asked.clear()
		g.ask("name", id, "Kind %d" % (many.find(id) + 1))
	check(OwnPlants.known.size() == OwnGarden.MOST, "sixty kinds in a world and no more (%d)" % OwnPlants.known.size())
	check(not OwnGarden.wants_name(many[62]), "after that a new one can be picked without a name")
	b.load_state([row(1, "planter", BED_A, bed(["carrot", "", "tomato", "", "", ""]))])
	_night()
	check(_count(b.pieces[1]) == 0 and not g.hint(b.pieces[1], 0), "with a full book nothing new comes up")
	var wire := var_to_bytes(OwnPlants.known).size()
	check(wire < 12000, "the whole book is small on the wire (%d bytes)" % wire)
	g._asked.clear()
	g.ask("let_go", many[3])
	check(OwnPlants.known.size() == OwnGarden.MOST - 1, "one can be let go to make room")
	main.hud.panels.open(OwnPlantPage.KIND)
	await wait(0.3)
	_fits()
	main.hud.panels.close()


func _reload() -> void:
	var id: String = OwnPlants.known.keys()[5]
	var called := OwnPlants.title(id)
	Save.pack = {}
	Save.give({id: 3, OwnPlants.seed_of(id): 2})
	b.load_state([row(1, "planter", BED_A, bed([id, "firm", "firm", "firm", "firm", "firm"])), row(2, OwnSeat.KIND, BED_B, OwnSeat.fresh(own("melon", 8, 3)))])
	var isles := g.abroad.rows.duplicate(true)
	var state := g.save_state()
	var bytes := bytes_to_var(var_to_bytes(state)) as Dictionary
	OwnPlants.known.clear()
	for item: String in Items.LIST.keys():
		if OwnPlants.is_item(item):
			Items.LIST.erase(item)
	Items.CROPS.erase(id)
	OwnPlants.forget()
	Present.meet(Save.pack)
	check(Items.LIST.has(id) and Items.LIST.has(OwnPlants.seed_of(id)) and Items.CROPS.has(id), "the pack alone says what it holds")
	check(OwnPlants.title(id) == OwnPlants.auto_name(id), "in a world that never saw it, it's called what one sees")
	g.load_state(bytes)
	check(OwnPlants.title(id) == called and OwnPlants.known.size() == OwnGarden.MOST - 1 and g.abroad.rows == isles, "after loading every name and every island's bed is back")
	for junk: Variant in [null, 5, [], {"kinds": 7}, {"kinds": {"own_41": 3, 5: {}, "carrot": {"name": "x"}}}, {"kinds": {own("carrot", 2): {"name": 5, "sold": "x"}}, "abroad": {9: [], 0: [["own_x", 1.0], 3]}}]:
		g.load_state(junk)
	check(OwnPlants.known.size() <= 1, "a damaged save does no harm")
	g.load_state(bytes)
	# An old world has none of this.
	g.load_state(null)
	check(OwnPlants.known.is_empty() and g.abroad.rows.is_empty(), "an old world starts with an empty plant book")
	# Out of the world and in again, and then into another one.
	g.load_state(bytes)
	b.load_state([row(1, "planter", BED_A, bed([id, "firm", "firm", "firm", "firm", "firm"]))])
	check(world.save_world(), "the world is saved")
	Net.leave()
	await wait(0.4)
	Net.play_solo()
	await wait(0.4)
	_calm()
	check(OwnPlants.title(id) == called and g.abroad.rows == isles, "back in the world the names and the islands' beds are there (%s)" % OwnPlants.title(id))
	check(b.pieces.has(1) and b.pieces[1].data.plots[0].get("crop", "") == id and Items.CROPS.has(id), "and the plant stands in its bed")
	Net.leave()
	await wait(0.4)
	Save.world_slot = 2
	Net.play_solo()
	await wait(0.4)
	check(OwnPlants.known.is_empty() and OwnPlants.title(id) == OwnPlants.auto_name(id), "another world has its own plant book")
	check(Save.plant_names.is_empty() or Save.plant_names.size() <= OwnPlants.NAMES_MOST, "a player remembers a sensible number of names")


# ------------------------------------------------------------------ a host and a guest

func _seen(name: String) -> bool:
	return FileAccess.file_exists(sync.path_join(name))


func _signal(name: String, words := "") -> void:
	var f := FileAccess.open(sync.path_join(name + ".part"), FileAccess.WRITE)
	f.store_string(words)
	f.close()
	DirAccess.rename_absolute(sync.path_join(name + ".part"), sync.path_join(name))


func _await_signal(name: String, seconds := 60.0) -> bool:
	return await until(func() -> bool: return _seen(name), seconds)


func _host() -> void:
	Net.profile_folder = sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(PORT)
	check(Net.host({"port": port}).is_empty(), "opened a host with a garden")
	await wait(0.3)
	_calm()
	Clock.now = Clock.DAY * 8.3
	var known := own("melon", 2, 7)
	b.load_state([row(1, "planter", BED_A, bed(["carrot", "", "tomato", "firm", "firm", "firm"])), row(2, "planter", BED_B, bed([own("radish", 5, 5), "firm", "firm", "firm", "firm", "firm"]))])
	OwnPlants.known[known] = {"name": "Boxmelon", "by": "Hazel", "key": "0", "n": 3, "sold": 0.0, "at": 0.0}
	g._next = 4
	OwnPlants.learn(known)
	_signal("port", str(port))
	if not await _await_signal("guest-in"):
		check(false, "the guest never came")
		return
	_night()
	var p: Base.Piece = b.pieces[1]
	var id: String = p.data.plots[1].get("crop", "")
	check(OwnPlants.is_own(id), "something new came up in the night (%s)" % OwnPlants.auto_name(id))
	p.data.plots[1].grown = 1.0
	b._tell(p)
	_signal("ripe", id)
	if not await _await_signal("guest-named"):
		check(false, "the guest never named it")
		return
	check(OwnPlants.title(id) == "Clover's Best", "the guest's name is the world's (%s)" % OwnPlants.title(id))
	check(OwnPlants.known[id].by == Net.name_of(multiplayer.get_peers()[0]).left(16), "with who grew it beside it (%s)" % OwnPlants.known[id].by)
	check(not p.parts.has(OwnPlantDress.SIGN), "the sign is gone here too")
	if not await _await_signal("guest-tried"):
		check(false, "the guest never tried the rest")
		return
	check(not OwnPlants.known.has(own("kale", 6, 6)), "nobody names a plant that isn't there")
	check(OwnPlants.known[known].name == "Boxmelon" or OwnPlants.known[known].name == "Mine", "only somebody who's gone loses a name")
	check(not b.pieces.values().any(func(q: Base.Piece) -> bool: return q.kind == OwnSeat.KIND and q.pos.distance_to(BED_A) > 8.0), "nothing was set down far away")
	check(b.pieces.values().filter(func(q: Base.Piece) -> bool: return q.kind == OwnSeat.KIND).size() == 1, "the guest's big tomato stands here")
	_signal("host-seen")
	await _await_signal("guest-done")
	_signal("host-done")


func _guest() -> void:
	if not await _await_signal("port"):
		check(false, "no host port")
		return
	check(Net.join("127.0.0.1:" + FileAccess.get_file_as_string(sync.path_join("port"))).is_empty(), "joined the host")
	if not await until(func() -> bool: return world.me != null and b.pieces.has(2), 40.0):
		check(false, "the world never came")
		return
	_calm()
	var known := own("melon", 2, 7)
	check(await until(func() -> bool: return OwnPlants.title(known) == "Boxmelon", 5.0), "the plant book came along (%s)" % OwnPlants.title(known))
	check(b.pieces[2].parts.has(OwnPlantDress.SIGN), "a sign stands by the one nobody has named")
	me().teleport(BED_A + Vector3(0, 0.06, 1.3))
	await wait(0.4)
	_signal("guest-in")
	if not await _await_signal("ripe"):
		check(false, "nothing got ripe")
		return
	var id := FileAccess.get_file_as_string(sync.path_join("ripe"))
	var p: Base.Piece = b.pieces[1]
	check(await until(func() -> bool: return p.parts.has(OwnPlantDress.SIGN) and p.data.plots[1].get("crop", "") == id, 5.0), "the new one and its sign are here too")
	face(Garden.at(p, 1) + Vector3.UP * 0.1)
	await wait(0.4)
	tap("interact")
	check(await until(func() -> bool: return main.hud.panels.kind == OwnPlantPage.KIND, 3.0), "a guest can name it as well")
	await wait(0.2)
	var field := _field()
	if field != null:
		field.text_submitted.emit("Clover's Best")
	check(await until(func() -> bool: return OwnPlants.title(id) == "Clover's Best", 5.0), "and it's called that")
	_signal("guest-named")
	await wait(0.6)
	face(Garden.at(p, 1) + Vector3.UP * 0.1)
	await wait(0.4)
	tap("interact")
	check(await until(func() -> bool: return Save.count(id) > 0 and Save.count(OwnPlants.seed_of(id)) > 0, 5.0), "picked, with its seeds")
	# What the host mustn't believe.
	g.ask("name", own("kale", 6, 6), "Nowhere")
	await wait(0.4)
	g.ask("name", "own_s.lemon.mussel", "Soup")
	await wait(0.4)
	g._ask.rpc_id(1, "let_go", known, "")
	await wait(0.4)
	var big := own("tomato", OwnPlants.Shape.CHAIR, 5)
	OwnPlants.learn(big)
	Save.give({big: 1})
	g._set_down.rpc_id(1, big, BED_A + Vector3(0, 0, -30), 0.0)
	await wait(0.5)
	check(Save.count(big) == 2 and not b.pieces.values().any(func(q: Base.Piece) -> bool: return q.kind == OwnSeat.KIND), "refused things come back to whoever sent them")
	Save.take({big: 1})
	me().hold_item(big)
	face(BED_A + Vector3(0, 0, 3.2))
	await wait(0.5)
	tap("reel")
	check(await until(func() -> bool: return b.pieces.values().any(func(q: Base.Piece) -> bool: return q.kind == OwnSeat.KIND), 5.0) and Save.count(big) == 0, "set down by the bed (%s)" % str(me().hands.builder.why))
	_signal("guest-tried")
	await _await_signal("host-seen")
	_signal("guest-done")
	await _await_signal("host-done", 20.0)
