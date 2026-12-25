extends Bot
## Little achievements: the table, the page behind Tab, the card, what shows up when, and who
## did it first. tools/test.sh deeds, and --coop with a guest.

var hud: Hud
var b: Base
var role := "solo"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	await start()
	hud = main.hud
	b = world.base
	if role != "solo":
		await _pair()
		return
	_table()
	Settings.put("show_all", false)
	Settings.put("tips", true)
	Net.play_solo()
	await wait(0.6)
	world.lurker.set_physics_process(false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("thirst", 0.0)
	await _first_line()
	await _cards()
	await _page()
	await _topics()
	await _known_before()
	finish()


func _table() -> void:
	var bad := PackedStringArray()
	var ids := {}
	for one: Dictionary in DeedList.LIST:
		ids[one.id] = true
	for one: Dictionary in DeedList.LIST:
		if one.id not in BookPage.TRUNK and BookPage.kind_of(one.id).is_empty():
			bad.append("%s has no place in the book" % one.id)
		if one.up and not ids.has(one.up):
			bad.append("%s hangs on nothing" % one.id)
		if DeedList.title(one).is_empty() or DeedList.title(one).length() > 22 or DeedList.title(one).contains("!") or DeedList.title(one).ends_with("."):
			bad.append("%s is called \"%s\"" % [one.id, DeedList.title(one)])
		var words := DeedList.words(one)
		if words.contains("{") or words.contains("!") or words.length() > 90 or words.ends_with("."):
			bad.append("%s says \"%s\"" % [one.id, words])
		if one.has("idea") and not Ideas.LIST.has(one.idea):
			bad.append("%s wants an idea that isn't there" % one.id)
		var pic: String = one.pic
		if pic.begins_with("piece:") and not Pieces.LIST.has(pic.trim_prefix("piece:")) or pic.begins_with("ship:") and not Ship.KINDS.has(pic.trim_prefix("ship:")) or pic.begins_with("@") and not pic.trim_prefix("@") in FishDB.ids() or not pic.contains(":") and not pic.begins_with("@") and pic not in ["$", "lens"] and not Items.LIST.has(pic) and not Items.TOOLS.has(pic):
			bad.append("%s has no picture \"%s\"" % [one.id, pic])
		if one.has("trophy") and not Wardrobe.TROPHIES.has(one.trophy):
			bad.append("%s is no achievement" % one.id)
	for id: String in Wardrobe.TROPHIES:
		if not DeedList.LIST.any(func(one: Dictionary) -> bool: return one.get("trophy", "") == id):
			bad.append("the achievement %s isn't in the table" % id)
	check(bad.is_empty(), "%d little achievements, each with a place in the book, a picture and plain words %s" % [DeedList.LIST.size(), bad])
	bad.clear()
	for table: Dictionary in [Topics.IDEAS, Topics.PIECES, Topics.MAKES]:
		for key: String in table:
			if not table[key].is_empty() and not ids.has(table[key][0]):
				bad.append(key)
	for key: String in Topics.IDEAS:
		if not Ideas.LIST.has(key):
			bad.append("no idea " + key)
	for key: String in Ideas.LIST:
		if not Topics.IDEAS.has(key):
			bad.append("idea %s has no topic" % key)
	for key: String in Topics.PIECES:
		if not Pieces.LIST.has(key):
			bad.append("no piece " + key)
	check(bad.is_empty(), "every idea belongs somewhere %s" % [bad])


func _names() -> Array:
	return DeedList.LIST.filter(func(one: Dictionary) -> bool: return world.deeds.in_sight(one.id) and not world.deeds.is_done(one.id)).map(func(one: Dictionary) -> String: return one.id)


## One line, until the first fish.
func _first_line() -> void:
	me().teleport(Vector3(0.0, Scenery.DECK + 0.2, -58.0))
	me().yaw = 0.0
	me().pitch = -0.25
	hud.note("", 0.0)
	await wait(0.5)
	check(hud.first_line.visible and hud.first_line.text.contains(Controls.key("reel")) and hud.first_line.text.contains("cast"), "somebody new reads one line (%s)" % hud.first_line.text)
	check(_names() == ["fish"], "and there is one thing to do (%s)" % [_names()])
	check(await cast_to(0.5, 4.0), "the line works: a cast")
	hud.note("", 0.0)
	await wait(0.2)
	check(hud.first_line.text.contains("float"), "then it says what to wait for (%s)" % hud.first_line.text)
	var got := await fish_once()
	for i in 9:
		if got == "caught":
			break
		print("NOTE  ", got)
		await cast_to(0.5, 4.0)
		got = await fish_once()
	check(got == "caught", "the first fish")
	await wait(1.0)
	check(not hud.first_line.visible, "the line is gone for good")


func _cards() -> void:
	check(await until(func() -> bool: return hud.deeds._card != null, 8.0), "a card slides in")
	var words := _card_words()
	check(words[0] == "First fish", "it says what happened (%s)" % [words])
	await wait(1.0)
	check(hud.deeds._card != null and get_viewport().get_visible_rect().encloses(hud.deeds._card.get_global_rect()), "on the screen, at the top right (%s)" % [hud.deeds._card.get_global_rect() if hud.deeds._card != null else null])
	check(_names() == ["sell", "ten", "wood"], "three things are next (%s)" % [_names()])
	hud.panels.open("pack")
	await wait(0.2)
	var left := hud.deeds._left
	await wait(0.6)
	check(not hud.deeds._card.visible and hud.deeds._left == left, "it waits behind a window")
	hud.panels.close()
	await wait(0.4)
	Save.give({"wood": 3})
	Save.sell_all()
	await wait(1.0)
	check(hud.deeds.get_child_count() == 1 and _card_words()[0] == "First fish", "never two at once")
	check(hud._feed.offset_top > 100.0, "the lines on the right make room")
	var began := Time.get_ticks_msec()
	check(await until(func() -> bool: return hud.deeds._card != null and _card_words()[0] != "First fish", 9.0), "the next one comes after it (%s)" % [_card_words()])
	hud.note("Something to read", 1.5)
	check(await until(func() -> bool: return hud.deeds._card == null and hud.deeds._next.is_empty(), 20.0), "and then they're gone")
	check(hud.deeds.height == 0.0, "with the room they took")
	Save.tally["planted"] = 14.0
	Save.trophies.erase("gardener")
	Save.tally_up("planted")
	check(await until(func() -> bool: return hud.deeds._card != null and _card_words().has("Fifteen planted") or hud.deeds._card != null and _card_words().has("First seeds"), 6.0), "an achievement of old is one of them")
	hud.deeds.clear()


func _card_words() -> Array:
	if hud.deeds._card == null:
		return [""]
	return hud.deeds._card.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)


## Opens the book and looks for words over words and anything off its pages.
func _look_at_book(what: String) -> void:
	hud.panels.open("tree")
	await wait(0.25)
	var book: BookPage = hud.panels.find_children("*", "BookPage", true, false)[0]
	var bad := PackedStringArray()
	var rects: Array = []
	for l: Node in book.get_children():
		if l is Label:
			if l.get_combined_minimum_size().y > l.size.y + 1.0 or l.get_line_count() > maxi(1, l.max_lines_visible) and l.max_lines_visible > 0:
				bad.append("\"%s\" is cut off" % l.text)
			var wide: float = l.size.x if l.autowrap_mode != TextServer.AUTOWRAP_OFF else UiKit.FONT.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			rects.append([l.text.left(24), Rect2(l.position, Vector2(wide, l.size.y))])
	for i in rects.size():
		var half: float = BookPage.SIZE.x * 0.5
		if not Rect2(Vector2.ZERO, BookPage.SIZE).encloses(rects[i][1]) or rects[i][1].position.x < half and rects[i][1].end.x > half:
			bad.append("%s runs off its page %s" % rects[i])
		for k in i:
			if rects[i][1].grow(-2.0).intersects(rects[k][1].grow(-2.0)):
				bad.append("%s over %s" % [rects[i][0], rects[k][0]])
	var window: Control = hud.panels.get_child(0).get_child(0)
	check(bad.is_empty() and window.size.x <= 901 and window.size.y <= 601, "the book, %s: three things to try are %s %s" % [what, BookPage.three(world).map(func(one: Dictionary) -> String: return one.id), bad])
	hud.panels.close()


## The same ribbons in the same places on every page, the map's key works in the open book, and no name
## on the map lies on another.
func _one_book() -> void:
	var first: Array = []
	var bad := PackedStringArray()
	for page: String in ["tree", "map", "log", "letters"]:
		hud.panels.open(page)
		await wait(0.15)
		var book: BookPage = hud.panels.find_children("*", "BookPage", true, false)[0]
		var row := book.get_children().filter(func(n: Node) -> bool: return n is Button and n.position.y == 0.0 and n.position.x < 420.0)
		row.sort_custom(func(a: Button, c: Button) -> bool: return a.position.x < c.position.x)
		var now := row.map(func(b: Button) -> Array: return [b.text, b.position])
		if first.is_empty():
			first = now
		var here := row.filter(func(b: Button) -> bool: return b.has_meta("here")).map(func(b: Button) -> String: return b.text)
		if now != first or here != [{"tree": "What's next", "map": "Map", "log": "Fish", "letters": "Letters"}[page]]:
			bad.append("%s: %s %s" % [page, now, here])
		var window: Control = hud.panels.get_child(0).get_child(0)
		if window.size.x > 901 or window.size.y > 601:
			bad.append("%s is too large" % page)
	check(bad.is_empty() and first.size() == 4, "one book, the same ribbons on all of its pages %s" % bad)
	for step: Array in [["log", "map"], ["map", ""]]:
		if hud.panels.kind != step[0]:
			hud.panels.open(step[0])
		while Time.get_ticks_msec() - hud.panels._opened_at < 140:
			await get_tree().process_frame
		var key := Controls.event_for("M") as InputEventKey
		key.keycode = KEY_M
		key.pressed = true
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await wait(0.1)
		key.pressed = false
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		check(hud.panels.kind == step[1], "M on the page %s goes to \"%s\"" % step)
	hud.panels.close()
	var kept := [Save.halls, Save.springs_found, Save.crumpet.met]
	Save.halls = world.caves.halls.map(func(h: Dictionary) -> String: return h.name)
	Save.springs_found = WarmSprings.LIST.map(func(r: Array) -> String: return r[0])
	Save.crumpet.met = true
	for person: Dictionary in IsleStories.PEOPLE:
		world.isles.quests.local_book().seen[person.id] = true
	hud.panels.open("map")
	await wait(0.2)
	var chart: MapPage.Chart = hud.panels.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n is MapPage.Chart)[0]
	var over := PackedStringArray()
	for a: String in chart.names:
		for c: String in chart.names:
			if a < c and (chart.names[a] as Rect2).intersects(chart.names[c]):
				over.append("%s over %s" % [a, c])
	check(over.is_empty() and ["Home", "Lighthouse", "Coral Steps", "Smoker Field", "The Well"].all(func(n: String) -> bool: return chart.names.has(n)), "%d names on a full map, none on another %s" % [chart.names.size(), over])
	hud.panels.close()
	Save.halls = kept[0]
	Save.springs_found = kept[1]
	Save.crumpet.met = kept[2]
	world.isles.quests.local_book().seen.clear()


func _page() -> void:
	var kept := world.deeds._done.duplicate()
	world.deeds.set_physics_process(false)
	var steps := [["with a fish", ["fish"], ["sell", "wood", "ten"]], ["with an axe", ["sell", "wood", "tool"], ["idea", "bench", "ten"]], ["with a bench", ["bench", "idea"], ["tank", "ten", "roof"]],
		["a few days in", ["roof", "ten", "farm", "cook", "boat"], []], ["halfway", ["tank", "harvest", "bed", "cafe", "hazelnut", "ribbon", "helper", "line", "kinds", "reef", "friend", "lens"], []]]
	world.deeds._done = {}
	for step: Array in steps:
		for id: String in step[1]:
			world.deeds._done[id] = true
		var three := BookPage.three(world).map(func(one: Dictionary) -> String: return one.id)
		var same := three.map(func(id: String) -> String: return BookPage.kind_of(id))
		if not step[2].is_empty():
			check(three == step[2], "%s it's %s" % [step[0], three])
		check(three.size() == 3 and three[0] in BookPage.TRUNK and same[1] != same[2] and not same.slice(1).has(""), "the lighthouse first, then two different ones")
		await _look_at_book(step[0])
	# The longest sentences of all, whichever comes up.
	var long := DeedList.LIST.duplicate()
	long.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return DeedList.words(a).length() > DeedList.words(c).length())
	for one: Dictionary in DeedList.LIST:
		if BookPage.kind_of(one.id).is_empty() and one.id not in BookPage.TRUNK:
			check(false, "%s has no kind, so the book never shows it" % one.id)
		world.deeds._done[one.id] = true
	world.deeds._done.erase(long[0].id)
	await _look_at_book("one left, the longest")
	world.deeds._done[long[0].id] = true
	await _look_at_book("everything done")
	check(BookPage.trunk_done(world) == 9, "nine steps to the lamp")
	world.deeds._done = kept
	world.deeds.set_physics_process(true)
	# Drawings: kept beside the save, the oldest unnamed one goes, and pages turn.
	var picture := Image.create(900, 600, false, Image.FORMAT_RGB8)
	picture.fill(Color("4a8fb0"))
	check(Album.rows().is_empty(), "no drawings at first")
	for i in 2:
		while Time.get_ticks_msec() - hud.panels._opened_at < 140:
			await get_tree().process_frame
		var tab := Controls.event_for("Tab") as InputEventKey
		tab.keycode = KEY_TAB
		tab.pressed = true
		Input.parse_input_event(tab)
		Input.flush_buffered_events()
		await wait(0.1)
		tab.pressed = false
		Input.parse_input_event(tab)
		Input.flush_buffered_events()
		await wait(0.4)
		if Controls.block():
			check(hud.panels.kind == ("tree" if i == 0 else ""), "Tab %s the book (%s)" % ["opens" if i == 0 else "closes", hud.panels.kind])
	await _one_book()
	hud.panels.open("tree")
	await wait(0.2)
	check(hud.panels.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains("gets drawn here")), "and a line that says how it fills")
	hud.panels.close()
	for i in 6:
		Album.add(picture, "Number %d" % i, {"deed": "fish"})
	Album.rename(Album.rows()[0].id, "  Mine\n")
	check(Album.rows().size() == 6 and Album.rows()[0].words == "Mine" and Album.image(Album.rows()[5].id).get_size() == Album.SIZE, "six drawings, one with a name")
	BookPage.page = 0
	hud.panels.open("tree")
	await wait(0.2)
	var shown := hud.panels.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n is BookPage.Taped)
	check(shown.size() == 4 and shown[0].row.words == "Number 5", "four on a page, the newest first")
	BookPage.page = 1
	hud.panels._show()
	await wait(0.1)
	shown = hud.panels.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n is BookPage.Taped)
	check(shown.size() == 2 and shown[1].row.words == "Mine", "and the older ones on the next")
	shown[1].clicked.emit()
	await wait(0.2)
	check(hud.panels.kind == "drawing", "a click makes one big")
	hud.panels.close()
	BookPage.page = 0
	Album._of = ""
	check(Album.rows().size() == 6 and Album.rows()[0].named, "they're all there the next time")
	for i in Album.MOST:
		Album._rows.append({"id": 1000 + i, "words": "x", "day": 1, "deed": "", "named": false, "with": ""})
	Album.add(picture, "The newest")
	check(Album.rows().size() == Album.MOST and Album.rows()[0].words == "Mine" and Album.rows()[-1].words == "The newest", "with too many the oldest go, but not one with a name")
	for row: Dictionary in Album.rows().duplicate():
		Album.remove(row.id)
	await _camera()
	_sentences()
	_not_twice()
	await _what_it_takes()
	_letter_rules()


## Where the camera stands: seen from the front, nothing in between, not in a wall, not under the ground.
func _camera() -> void:
	var found := 0
	var bad := PackedStringArray()
	var spots := [Vector3(0.0, Scenery.DECK + 0.2, -56.0), Scenery.SPAWN + Vector3(0, 0.6, 0), world.scenery.shop_spot + Vector3(0, 0.4, 0), Vector3(0.0, Scenery.DECK + 0.2, -47.0)]
	for i in 24:
		me().teleport(spots[i % spots.size()])
		me().yaw = TAU * i / 24.0
		await get_tree().physics_frame
		await get_tree().physics_frame
		var some := Moments.places(world, me(), [], Moments.thing(me(), "sell"), Moments.WAYS.keys()[i % Moments.WAYS.size()], i % 2 == 0, 3)
		if some.is_empty():
			continue
		var at: Transform3D = some[0]
		found += 1
		var eye := me().eye()
		if at.origin.y < world.ground_at(at.origin) + 0.2 or not Geometry3D.segment_intersects_sphere(at.origin, eye, eye, 0.01).size() > 0 or (at.basis * Vector3.FORWARD).angle_to(eye - at.origin) > deg_to_rad(Moments.LENS * 0.5) or at.origin.distance_to(eye) > 14.0:
			bad.append("%s from %s" % [eye, at.origin])
	check(found >= 20 and bad.is_empty(), "the camera finds a place %d times out of 24 and has us in the picture %s" % [found, bad])


## Two drawings of one moment: the second is the thing itself instead.
func _not_twice() -> void:
	var picture := Image.create(90, 60, false, Image.FORMAT_RGB8)
	var here := Vector3(4, 1, -30)
	var id := Album.add(picture, "First sale", {"with": "Hazel, Clover", "at": [4.0, -30.0]})
	Album._of = ""                                 # as after a new start
	check(Album.has_today(here + Vector3(2, 0, 1), "Clover, Hazel") and not Album.has_today(here, "Hazel") and not Album.has_today(here + Vector3(20, 0, 0), "Hazel, Clover"), "the same place with the same people isn't drawn twice in a day")
	var was := Clock.now
	Clock.now += Clock.DAY
	check(not Album.has_today(here, "Hazel, Clover"), "the next day it is")
	Clock.now = was
	Album.remove(id)
	check(Album._place("x").is_empty() and Album._place([1, "y"]).is_empty() and Album._place([1, NAN]).is_empty(), "nonsense for a place is no place")


## Every sentence of the book in two lines at most.
func _sentences() -> void:
	var long := PackedStringArray()
	Net.set_rule("free_ideas", true)
	for one: Dictionary in DeedList.LIST:
		var tall := UiKit.FONT.get_multiline_string_size(DeedList.words(one), HORIZONTAL_ALIGNMENT_LEFT, 284.0, 20).y
		if tall > UiKit.FONT.get_height(20) * 2.4:
			long.append(DeedList.words(one))
	Net.set_rule("free_ideas", false)
	check(long.is_empty(), "every sentence in the book fits in two lines %s" % [long])


## What a drawing asks of the game's own thread. Drawing itself is the graphics card's.
func _what_it_takes() -> void:
	var m: Moments = hud.moments
	var took := {}
	var clock := func(what: String, act: Callable) -> Variant:
		var from := Time.get_ticks_usec()
		var out: Variant = act.call()
		took[what] = maxf(took.get(what, 0.0), (Time.get_ticks_usec() - from) / 1000.0)
		return out
	me().teleport(Vector3(0.0, Scenery.DECK + 0.2, -56.0))
	await wait(0.4)
	for i in 5:
		for way: String in Moments.WAYS:
			clock.call("a place, " + way, func() -> void: Moments.places(world, me(), [], [], way, false, Moments.TRIES))
		var c: Critter = clock.call("ourselves", func() -> Critter: return m._ourselves(me(), me().eye() + Vector3(2, 0, 2), DeedList.row("fish")))
		c.queue_free()
		await get_tree().process_frame
	var picture := Image.create(900, 600, false, Image.FORMAT_RGBA8)
	var bytes: PackedByteArray = clock.call("the file, on another thread", func() -> PackedByteArray: return Album.press(picture))
	clock.call("writing it down", func() -> int: return Album.add(picture, "A test", {}, bytes))
	Album.remove(Album.rows().back().id)
	print("NOTE  a drawing, longest in ms: %s" % [took])


func _letter_rules() -> void:
	var picture := Image.create(480, 320, false, Image.FORMAT_RGB8)
	picture.fill(Color("4a8fb0"))
	var good := picture.save_jpg_to_buffer(0.8)
	var big := Image.create(2000, 1400, false, Image.FORMAT_RGB8).save_jpg_to_buffer(0.3)
	var cut := good.slice(0, 260)
	var png := picture.save_png_to_buffer()
	var heavy := good.duplicate()
	heavy.resize(Post.PICTURE + 1)
	check(Post.fits(good) and not Post.fits(big) and not Post.fits(png) and not Post.fits(heavy) and not Post.fits(PackedByteArray()) and not Post.fits("x"), "a picture is a small jpg or it isn't let in (%d bytes)" % good.size())
	check(Post.unpack(good) != null and Post.unpack(cut) == null or not Post.fits(cut), "and half a one shows nothing")
	# A letter that waits goes through the world's file and comes back whole, and a spoiled one stays out.
	var row := {"id": 4, "to": "x", "by": "y", "name": "Moss", "text": "Hi", "day": 3, "pics": [good], "words": ["A fire"]}
	var spoiled := row.duplicate(true)
	spoiled.pics = [heavy]
	world.post.load_state(bytes_to_var(var_to_bytes({"bags": [row, spoiled, {"id": 5}, 7], "sent": {}, "next": 9})))
	check(world.post.bags.size() == 1 and world.post.bags[0].pics[0] == good and world.post._next == 9, "a waiting letter is kept in the world's file, a spoiled one isn't (%d)" % world.post.bags.size())
	world.post.reset()
	check(Post.clean("a\tb\n\n" + "x".repeat(900)).length() <= Post.LONG and Post.clean("one\ntwo\nthree\nfour\nfive\nsix\nseven").count("\n") == Post.LINES - 1 and Post.clean(7) == "", "words are kept to what fits on the paper")


## Everything a list shows right now: things to make, to build and to buy.
func _count() -> Dictionary:
	var out := {}
	out["by hand"] = Items.RECIPES.filter(func(r: Dictionary) -> bool: return r.at == "hand" and not (Items.is_gear(r.gives) and Save.tools.has(r.gives)) and Topics.recipe(world, r.gives)).size()
	out["workbench"] = Items.RECIPES.filter(func(r: Dictionary) -> bool: return r.at == "workbench" and Topics.recipe(world, r.gives) and not SubFittings.hidden(world, r.gives)).size()
	out["to build"] = Pieces.LIST.keys().filter(func(k: String) -> bool: return Pieces.LIST[k].has("tab") and Topics.piece(world, k) and world.neighbours.knows(k) and world.cafe.need_shells(k).is_empty()).size()
	out["ideas"] = Ideas.LIST.keys().filter(func(k: String) -> bool: return Topics.idea(world, k)).size()
	out["seeds"] = Items.SEED_PRICES.keys().filter(func(k: String) -> bool: return Topics.seed(world, k)).size()
	return out


func _sum(of: Dictionary) -> int:
	return of.values().reduce(func(a: int, c: int) -> int: return a + c, 0)


func _topics() -> void:
	Net.set_rule("free_ideas", false)
	Ideas.bought = {}
	Save.pack = {"wood": 3}
	Save.tools = ["rod"]
	Save.trophies = []
	Save.tally = {"sold": 12.0}
	b.load_state([])
	world.deeds.reset()
	world.deeds.look()
	Settings.put("show_all", true)
	var before := _count()
	Settings.put("show_all", false)
	var after := _count()
	check(_sum(after) * 3 <= _sum(before), "in the first ten minutes %d things are in the lists, not %d (%s, not %s)" % [_sum(after), _sum(before), after, before])
	check(not Topics.piece(world, "sprinkler") and not Topics.idea(world, "first_sparks") and not Topics.idea(world, "cafe") and Topics.piece(world, "planter"), "no sparks and no restaurant yet, but a planter")
	hud.panels.tab = "Structure"
	hud.panels.open("ideas")
	await wait(0.2)
	var cards := hud.panels.find_children("*", "Button", true, false).size()
	check(cards < 14, "the ideas window is a short one (%d buttons)" % cards)
	hud.panels.close()
	# What somebody has, has bought or can see standing is never hidden.
	Save.pack = {"seed_wheat": 1, "crab_pot": 1}
	check(Topics.seed(world, "seed_wheat") and Topics.recipe(world, "crab_pot"), "what's in the pack stays in the lists")
	Ideas.bought = {"sun_sparks": true}
	check(Topics.piece(world, "sunflower_panel"), "and what an idea brought")
	Ideas.bought = {}
	var at := world.scenery.shop_spot + Vector3(6, 0, 6)
	b.load_state([[1, "kiln", Vector3i.ZERO, 0, at, 0.0, {}], [2, "scarecrow", Vector3i.ZERO, 0, at + Vector3(3, 0, 0), 0.0, {}]])
	world.deeds.look()
	check(Topics.piece(world, "scarecrow") and Topics.piece(world, "kiln"), "and what stands in this world")
	b.load_state([])
	world.deeds.reset()
	for id: String in ["tool", "bench", "idea", "cook"]:
		world.deeds._done[id] = true
	check(Topics.idea(world, "cafe") and Topics.idea(world, "kitchen_craft") and not Topics.idea(world, "cafe_help"), "a campfire leads to a kitchen and a restaurant")
	Net.set_rule("free_ideas", true)
	check(_sum(_count()) >= _sum(before) - 2, "with free ideas everything is there")
	Net.set_rule("free_ideas", false)


## What was done before there was a tree is there without a single card.
func _known_before() -> void:
	hud.deeds.clear()
	Save.trophies = ["first_ten", "deep", "friend"]
	Save.log_book = {"0": {"count": 12, "best": 0.4}}
	Save.tally = {"sold": 90.0, "planted": 4.0}
	Save.tools = ["rod", "axe", "hammer"]
	world.goal.have = [true, true, false, false]
	Ideas.bought = {"acorn": true}
	b.load_state([[1, "workbench", Vector3i.ZERO, 0, world.scenery.shop_spot + Vector3(6, 0, 6), 0.0, {}]])
	world.deeds.reset()
	await wait(1.6)
	var has := ["fish", "sell", "idea", "lens", "lens2", "ten", "deep", "friend", "farm", "wood", "tool", "bench"]
	check(has.all(func(id: String) -> bool: return world.deeds.is_done(id)) and hud.deeds._card == null and hud.deeds._next.is_empty(), "an older save has all it reached, without a card (%s)" % [has.filter(func(id: String) -> bool: return not world.deeds.is_done(id))])
	await _look_at_book("an older save")
	# And who did it stays with the world.
	world.deeds.first["boat"] = ["Hazel", 3]
	var kept: Variant = JSON.parse_string(JSON.stringify(world.deeds.save_state()))
	world.deeds.load_state(kept)
	check(world.deeds.by("boat") == "Hazel, day 3", "who did it first and when is kept (%s)" % world.deeds.by("boat"))
	world.deeds.load_state({"x": 3, "boat": ["a"], "roof": [1, 2]})
	check(world.deeds.first.is_empty(), "nonsense in a file is left out")


# ------------------------------------------------------------------ two players

func _pair() -> void:
	Settings.put("show_all", false)
	var came := []
	world.deeds.came.connect(func(id: String, who: String) -> void: came.append([id, who]))
	if role == "host":
		Save.player_name = "Hazel"
		check(Net.host({"port": coop_port(24911), "max_players": 4}) == "", "host opens the port")
		await until(func() -> bool: return world.players.size() == 2, 60.0)
		await wait(2.0)
		Net.set_rule("free_building", true)
		await wait(0.5)
		check(await until(func() -> bool: return world.deeds.is_done("cook"), 40.0), "the guest built a campfire")
		check(world.deeds.first.get("cook", ["", 0])[0] == "Moss", "and the world knows who (%s)" % [world.deeds.first.get("cook")])
		check(came.any(func(row: Array) -> bool: return row == ["cook", "Moss"]), "the host's card says so, too (%s)" % [came])
		check(await until(func() -> bool: return world.deeds.first.has("wood"), 20.0) and world.deeds.first.wood[0] == "Moss" and not world.deeds.is_done("wood"), "the guest's own first wood is theirs, the host still has it to do")
		check(await until(func() -> bool: return Post.unread() == 1, 30.0), "a letter from Moss")
		if not Post.mine().is_empty():
			var row: Dictionary = Post.mine()[0]
			check(row.from == "Moss" and row.text == "Come and look.\nI built a fire." and Post.pictures(row).size() == 1, "with what they wrote and a drawing (%s)" % row)
		check(world.post.bags.is_empty(), "the host doesn't keep it any longer")
		await until(func() -> bool: return world.players.size() == 1, 60.0)
		var rubbish: Array = Post.mine().filter(func(r: Dictionary) -> bool: return r.text == "rubbish inside")
		check(rubbish.size() == 1 and Post.pictures(rubbish[0]).is_empty(), "a letter with rubbish for a picture comes without one (%d letters)" % Post.mine().size())
		if not rubbish.is_empty():
			LetterPage._open = rubbish[0].key
			hud.panels.open("read_letter")
			await wait(0.3)
			check(hud.panels.kind == "read_letter" and Post.mine().all(func(r: Dictionary) -> bool: return r.text not in ["three bytes", "too heavy", "too large", "a png", "three of them", "not a picture", "nothing"]), "it can be read, and none of the others came")
			hud.panels.close()
		var moss := ""
		for token: String in world.together.gifts.people:
			if world.together.gifts.people[token][0] == "Moss":
				moss = token
		check(world.post.send(moss, "You left your coconut here", []) == "", "one for Moss, who has gone home")
		await wait(0.5)
		check(world.post.bags.size() == 1, "it waits")
		check(await until(func() -> bool: return world.players.size() == 2, 50.0), "Moss comes back")
		check(await until(func() -> bool: return world.post.bags.is_empty(), 10.0), "and has it")
		await until(func() -> bool: return world.players.size() == 1, 40.0)
	else:
		Save.player_name = "Moss"
		await wait(3.0)
		check(Net.join("127.0.0.1:%d" % coop_port(24911)) == "", "guest connects")
		check(await until(func() -> bool: return world.me != null and world.players.size() == 2, 40.0), "the guest is in")
		await wait(4.0)
		var at := _flat()
		me().teleport(at + Vector3(0, 0.6, 2.2))
		await wait(1.0)
		var why := b.build("campfire", Vector3i.ZERO, 0, at, 0.0)
		check(why.is_empty(), "a campfire (%s)" % why)
		check(await until(func() -> bool: return came.has(["cook", "Moss"]), 10.0), "the card says it was us (%s)" % [came])
		Save.give({"wood": 2})
		check(await until(func() -> bool: return came.any(func(row: Array) -> bool: return row[0] == "wood"), 6.0), "and our own first wood")
		await wait(1.0)
		var picture := Image.create(900, 600, false, Image.FORMAT_RGB8)
		picture.fill(Color("cf6f5a"))
		Album.add(picture, "A fire")
		var hazel := world.post.people()
		check(hazel.size() == 1 and hazel[0][1] == "Hazel", "Hazel can be written to (%s)" % [hazel])
		var said := []
		b.said.connect(func(t: String) -> void: said.append(t))
		check(world.post.send(hazel[0][0], "Come and look.\nI built a fire.", [Album.rows()[0].id]) == "", "a letter with a drawing")
		check(await until(func() -> bool: return said.has("Your letter is on its way"), 6.0), "it's on its way (%s)" % [said])
		# Pictures nobody should be able to send: they're turned away at the host, unopened.
		var plain := Image.create(480, 320, false, Image.FORMAT_RGB8)
		var good := plain.save_jpg_to_buffer(0.8)
		var heavy := good.duplicate()
		heavy.resize(900000)
		var huge := Image.create(4000, 3000, false, Image.FORMAT_RGB8).save_jpg_to_buffer(0.1).slice(0, 50000)
		var lies := good.duplicate()                       # says it's small, and the rest is rubbish
		for i in range(300, lies.size()):
			lies[i] = i * 37 % 251
		for bad: Array in [["three bytes", [PackedByteArray([1, 2, 3])]], ["too heavy", [heavy]], ["too large", [huge]], ["a png", [plain.save_png_to_buffer()]], ["three of them", [good, good, good]], ["not a picture", ["x"]], ["nothing", [null]]]:
			var had := said.size()
			world.post._post.rpc_id(1, 99, hazel[0][0], bad[0], bad[1], [])
			await wait(1.2)
			check(not said.slice(had).has("Your letter is on its way"), "%s is turned away (%s)" % [bad[0], said.slice(had)])
		world.post._post.rpc_id(1, 99, hazel[0][0], "rubbish inside", [lies], ["x"])
		await wait(1.5)
		for i in 7:
			world.post.send(hazel[0][0], "again", [])
			await wait(1.15)
		check(said.has("That's enough letters for today"), "and not without end (%s)" % [said.slice(-2)])
		Net.leave()
		await wait(3.0)
		check(Net.join("127.0.0.1:%d" % coop_port(24911)) == "", "we come back")
		check(await until(func() -> bool: return Post.mine().any(func(row: Dictionary) -> bool: return row.text == "You left your coconut here"), 40.0), "and a letter was waiting")
		await wait(1.0)
		Net.leave()
	await wait(0.5)
	finish()


func _flat() -> Vector3:
	for r in range(6, 40, 2):
		for i in 16:
			var a := i * TAU / 16.0
			var at := Vector3(Scenery.SPAWN.x + cos(a) * r, 0, -20.0 + sin(a) * r)
			at.y = world.terrain.height(at.x, at.z)
			if at.y > 0.8 and at.y < 3.0 and b.why_not("campfire", Vector3i.ZERO, 0, at, 0.0).is_empty():
				return at
	return Vector3.INF
