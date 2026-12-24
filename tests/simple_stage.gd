extends Bot
## tools/shots.sh /folder simple[:name,name]: what somebody new sees and presses: the question
## about the keys, the settings page, prompts, taking apart, putting down, the pack and the
## page behind Tab. With R3D_KEYS=classic the same on the old keys.

const SCENES := ["question", "keys_page", "keys_list", "pause", "prompt_shop", "prompt_bench", "crack_wall", "crack_bench", "crack_done", "bundle", "book", "ways", "letters", "card_drawn", "card", "first_line", "ideas_new", "pack", "make_new", "make_many", "make_sizes", "make_bench", "floor_line", "house", "house_up", "drawn", "timing"]
const PAD := Vector3(0, 1.32, -51.0)

var folder := ""
var only := ""
var b: Base


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if folder.is_empty():
		finish()
		return
	seed(9)
	Sketcher.always = true
	await start()
	Save.player_name = "Moss"
	Settings.now.drawings = false
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.tips = true
	if _wants("question"):
		await _question()
	Net.play_solo()
	await wait(0.3)
	b = world.base
	world.lurker.set_physics_process(false)
	Net.set_rule("rain", 0)
	Clock.now = Clock.DAY * 0.3
	Save.money = 64
	Save.tools = ["rod", "axe", "hammer"]
	Save.food = 70.0
	Save.log_book = {"0": {"count": 3, "best": 0.4}}
	Save.tally = {"sold": 12.0, "caught": 3.0}
	Save.drink = 95.0
	await wait(3.0)
	main.hud.deeds.clear()
	main.hud.note("", 0.0)
	for scene: String in SCENES:
		if scene != "question" and _wants(scene):
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _wants(scene: String) -> bool:
	return only.is_empty() or scene in only.split(",")


func _snap(name_: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var at := folder.path_join("%s.png" % name_)
	check(get_viewport().get_texture().get_image().save_png(at) == OK, "picture %s" % name_)
	print("PICTURE ", at)


func _question() -> void:
	main.menu._new_keys()
	await wait(0.6)
	await _snap("question")
	main.menu._title()
	await wait(0.6)
	await _snap("title")


func _settings_at(name_: String, down: int) -> void:
	SettingsPage.page = "Controls"
	main.menu._settings()
	await wait(0.4)
	var page: SettingsPage = main.menu._root.find_children("*", "SettingsPage", true, false)[0]
	page._scroll.scroll_vertical = down
	await wait(0.2)
	await _snap(name_)
	main.menu.close()


func _keys_page() -> void:
	await _settings_at("keys_page", 0)


func _keys_list() -> void:
	await _settings_at("keys_list", 900)


func _pause() -> void:
	main.menu._pause()
	await wait(0.4)
	await _snap("pause")
	main.menu.close()


func _prompt_shop() -> void:
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.4, 0))
	face(world.scenery.shopkeeper.global_position + Vector3.UP * 1.2)
	await wait(1.0)
	await _snap("prompt_shop")


## A little room beside the pier with the things of the first days in it.
func _room() -> Vector3:
	var at := Vector3i(1, 0, -17)
	var list: Array = []
	var id := 1
	for x in 2:
		for z in 2:
			list.append([id, "floor", at + Vector3i(x, 0, z), 0, Vector3.ZERO, 0.0, {}])
			id += 1
	for z in 2:
		list.append([id, "wall", at + Vector3i(1, 0, z), 0, Vector3.ZERO, 0.0, {}])
		id += 1
	list.append([id, "window", at + Vector3i(0, 0, 1), 1, Vector3.ZERO, 0.0, {}])
	list.append([id + 1, "door", at + Vector3i(1, 0, 1), 1, Vector3.ZERO, 0.0, {}])
	b.load_state(list)
	return Pieces.center(at) + Vector3(1.5, 0.1, 1.5)


func _put_free(kind: String, at: Vector3, yaw := 0.0, data := {}) -> Base.Piece:
	var id := b._next_id
	b._next_id += 1
	b._add(id, kind, Vector3i.ZERO, 0, at, yaw, data, false)
	return b.pieces[id]


func _prompt_bench() -> void:
	var mid := _room()
	var bench := _put_free("workbench", mid + Vector3(1.6, 0, 0.4), -PI / 2)
	me().teleport(mid + Vector3(-1.0, 0.2, 0.4))
	me().hold("rod")
	await wait(0.6)
	face(bench.pos + Vector3.UP * 0.7)
	await wait(0.6)
	await _snap("prompt_bench")


func _crack(p: Base.Piece, up: float, part: float, name_: String) -> void:
	face(p.at() + Vector3.UP * up)
	await wait(0.4)
	press("hit")
	await until(func() -> bool: return me().hands.apart._time >= TakeApart.seconds(p.kind) * part, 3.0)
	me().hands.apart.set_process(false)
	get_tree().paused = true
	await _snap(name_)
	get_tree().paused = false
	press("hit", false)
	await wait(0.3)


func _crack_wall() -> void:
	var mid := _room()
	me().teleport(mid + Vector3(-1.2, 0.2, 0.0))
	me().hold("rod")
	await wait(0.5)
	for p: Base.Piece in b.pieces.values():
		if p.kind == "wall":
			me().teleport(p.at() + Vector3(-0.9, 0.2, 0.2))
			await wait(0.4)
			await _crack(p, 1.2, 0.75, "crack_wall")
			return


func _crack_bench() -> void:
	var mid := _room()
	var bench := _put_free("workbench", mid + Vector3(1.6, 0, 0.4), -PI / 2)
	me().teleport(mid + Vector3(-0.8, 0.2, 0.4))
	me().hold("rod")
	await wait(0.5)
	await _crack(bench, 0.6, 0.6, "crack_bench")


func _crack_done() -> void:
	var mid := _room()
	var bench := _put_free("workbench", mid + Vector3(1.6, 0, 0.4), -PI / 2)
	Save.pack = {}
	me().teleport(mid + Vector3(-0.8, 0.2, 0.4))
	me().hold("rod")
	await wait(0.5)
	face(bench.pos + Vector3.UP * 0.6)
	await wait(0.4)
	press("hit")
	await until(func() -> bool: return not b.pieces.has(bench.id), 3.0)
	press("hit", false)
	await wait(0.4)
	check(not b.pieces.has(bench.id), "a workbench comes down by holding the left button")
	await _snap("crack_done")


func _bundle() -> void:
	var mid := _room()
	Save.pack = {"coconut": 5, "plank": 4}
	me().teleport(mid + Vector3(-0.8, 0.2, 0.4))
	await wait(0.5)
	me().hold_item("coconut")
	me().yaw = -PI / 2
	me().pitch = -0.6
	await wait(0.3)
	for i in 3:
		await tap("drop")
		await wait(0.4)
	me().hold("rod")
	await wait(0.4)
	for p: Base.Piece in b.pieces.values():
		if p.kind == Bundles.KIND:
			face(p.pos + Vector3.UP * 0.1)
	await wait(0.5)
	await _snap("bundle")


func _pack() -> void:
	me().teleport(PAD)
	Save.pack = {"plank": 12, "fibre": 6, "fish_stew": 2, "tomato": 3, "wood": 9, "stone": 5}
	main.hud.panels.open("pack")
	await wait(0.6)
	await _snap("pack")
	main.hud.panels.close()


func _make_as(name_: String, kind: String, group: String) -> void:
	MakePage.group = group
	main.hud.panels.open(kind)
	await wait(1.6)
	for x: Button in main.hud.panels.find_children("*", "Button", true, false):
		if x.get_meta("makes", "") == "piece:wall":
			x.mouse_entered.emit()
	await wait(0.4)
	await _snap(name_)
	main.hud.panels.close()


func _make_new() -> void:
	world.deeds._done = {"fish": true, "sell": true, "wood": true, "tool": true, "bench": true}
	world.deeds.set_physics_process(false)
	me().teleport(PAD)
	Save.pack = {"wood": 12, "stone": 6, "fibre": 9, "plank": 8}
	await _make_as("make_new", "pack", "All")
	world.deeds.set_physics_process(true)


## The same window on bigger screens.
func _make_sizes() -> void:
	Settings.put("show_all", true)
	Save.pack = {"wood": 40, "stone": 40, "fibre": 30, "plank": 60, "piece:wall": 6, "tomato": 4}
	for size_: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		get_window().size = size_
		get_window().content_scale_size = Vector2i(1280, 720)
		await wait(0.6)
		me().teleport(PAD)
		main.hud.panels.open("pack")
		await wait(1.6)
		for x: Button in main.hud.panels.find_children("*", "Button", true, false):
			if x.get_meta("makes", "") == "piece:campfire":
				var at := x.get_global_rect().get_center()
				var ev := InputEventMouseMotion.new()
				ev.position = get_viewport().get_screen_transform() * at
				ev.global_position = ev.position
				Input.parse_input_event(ev)
				Input.warp_mouse(ev.position)
		await wait(0.5)
		await _snap("make_%d" % size_.x)
		main.hud.panels.close()
	get_window().size = Vector2i(900, 600)
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.put("show_all", false)
	await wait(0.4)


func _make_many() -> void:
	Settings.put("show_all", true)
	Save.pack = {"wood": 40, "stone": 40, "fibre": 30, "plank": 60, "glass": 9, "piece:wall": 6, "piece:floor": 4, "piece:roof": 2, "tomato": 4}
	await _make_as("make_many", "pack", "All")
	await _make_as("make_home", "pack", "Home")
	Settings.put("show_all", false)


func _make_bench() -> void:
	var mid := _room()
	var bench := _put_free("workbench", mid + Vector3(1.6, 0, 0.4), -PI / 2)
	Settings.put("show_all", true)
	main.hud.panels.open("workbench", bench.id)
	await wait(1.6)
	await _snap("make_bench")
	main.hud.panels.close()
	Settings.put("show_all", false)


func _floor_line() -> void:
	b.load_state([])
	Save.pack = {"piece:floor": 9, "plank": 5}
	me().teleport(Vector3(0.4, Scenery.DECK + 0.1, -49.5))
	await wait(0.3)
	me().hold_item("piece:floor")
	face(Vector3(3.0, 1.3, -48.0))
	await wait(0.6)
	await _snap("floor_hold")
	press("reel")
	await wait(0.4)
	for z in 3:
		me().teleport(Vector3(0.4, Scenery.DECK + 0.1, -49.5 + z * 3.0))
		face(Vector3(3.2, 1.3, -48.0 + z * 3.0))
		await wait(0.9)
	press("reel", false)
	face(Vector3(3.0, 1.3, -50.0))
	await wait(0.4)
	await _snap("floor_laid")


func _house() -> void:
	var mid := _room()
	Save.pack = {"piece:wall": 5, "plank": 20, "glass": 4, "wood": 10}
	Save.hotbar = ["rod", "axe", "piece:wall", "", "", "", "", "", ""]
	me().teleport(mid + Vector3(1.3, 0.2, -1.6))
	await wait(0.4)
	me().hold_item("piece:wall")
	me().hold_item("piece:wall") if Controls.block() else me().hands.builder.choose("wall")
	face(mid + Vector3(-1.5, 1.2, 0.0))
	await wait(0.6)
	await _snap("house")


func _house_up() -> void:
	var mid := _room()
	for c: Array in [[Vector3i(1, 0, -17), 2], [Vector3i(1, 0, -16), 2], [Vector3i(1, 0, -17), 3], [Vector3i(2, 0, -17), 3]]:
		b._add(b._next_id, "wall", c[0], c[1], Vector3.ZERO, 0.0, {}, false)
	Save.pack = {"piece:roof": 4, "plank": 20}
	me().teleport(mid + Vector3(1.2, 0.2, 1.2))
	await wait(0.4)
	me().hold_item("piece:roof")
	face(mid + Vector3(-1.2, 2.6, -1.2))
	await wait(0.6)
	await _snap("house_up")


func _card() -> void:
	me().teleport(Vector3(0.0, Scenery.DECK + 0.2, -58.0))
	me().yaw = 0.0
	me().pitch = -0.1
	await wait(0.5)
	main.hud.note("", 0.0)
	main.hud.deeds.add("boat", "Hazel")
	main.hud.feed("Hazel caught a Grumpfish, 1.4 kg")
	await wait(1.4)
	await _snap("card")
	main.hud.deeds.clear()
	await wait(0.2)
	main.hud.deeds.add("ten", "")
	await wait(1.4)
	await _snap("card_wear")
	main.hud.deeds.clear()


func _first_line() -> void:
	var log_ := Save.log_book
	Save.log_book = {}
	me().teleport(Vector3(0.0, Scenery.DECK + 0.2, -58.0))
	me().hold("rod")
	me().yaw = 0.0
	me().pitch = -0.2
	await wait(0.6)
	main.hud.note("", 0.0)
	await wait(0.4)
	await _snap("first_line")
	Save.log_book = log_


func _ideas_new() -> void:
	world.deeds._done = {"fish": true, "sell": true, "wood": true, "tool": true, "bench": true}
	world.deeds.set_physics_process(false)
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.4, 0))
	await wait(0.4)
	main.hud.panels.open_idea()
	await wait(0.6)
	await _snap("ideas_new")
	main.hud.panels.close()
	world.deeds.set_physics_process(true)


## Pictures from a folder, drawn by the game: R3D_PICTURES=/folder
func _drawn() -> void:
	Sketcher.always = true
	var pen := Sketcher.new()
	add_child(pen)
	var from := OS.get_environment("R3D_PICTURES")
	for file: String in DirAccess.get_files_at(from) if from else PackedStringArray():
		var picture := Image.load_from_file(from.path_join(file))
		var began := Time.get_ticks_msec()
		var out := await pen.draw(picture)
		print("NOTE  %s drawn in %d ms, %s" % [file, Time.get_ticks_msec() - began, out.get_size()])
		out.save_png(folder.path_join("drawn_" + file.get_basename() + ".png"))


## The moment drawn, waiting for it like the game does.
func _draw_one(id: String, another_day := true) -> void:
	if another_day:                              # or it would only be drawn here once
		for row: Dictionary in Album.rows():
			row.at = []
	var one := DeedList.row(id) if id != "photo" else {"id": "photo"}
	var before := Album.rows().size()
	await main.hud.moments._take(one)
	print("NOTE  %s: %d drawings, %s" % [id, Album.rows().size(), "new" if Album.rows().size() > before else "none"])


func _open_book(name_: String) -> void:
	main.hud.panels.open("tree")
	await wait(3.0)
	await _snap(name_)
	main.hud.panels.close()


## The book with nothing in it, with two and with thirty drawings.
func _book() -> void:
	Sketcher.always = true
	world.deeds.set_physics_process(false)
	world.deeds._done = {"fish": true, "sell": true, "wood": true, "tool": true}
	me().teleport(PAD)
	await _open_book("book_0")
	Settings.now.drawings = true
	var at := Vector3(0.0, Scenery.DECK + 0.2, -56.0)
	me().teleport(at)
	me().yaw = 0.6
	Save.bag = [{"species": 1, "weight": 0.9, "value": 12}]
	await wait(0.6)
	await _draw_one("fish")
	var mid := _room()
	var bench := _put_free("workbench", mid + Vector3(1.6, 0, 0.4), -PI / 2)
	me().teleport(mid + Vector3(0.3, 0.2, 1.0))
	me().yaw = 0.9
	await wait(0.6)
	face(bench.pos + Vector3.UP * 0.8)
	await wait(0.3)
	await _draw_one("bench")
	await _open_book("book_2")
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.4, 0))
	face(world.scenery.shopkeeper.global_position + Vector3.UP * 1.0)
	await wait(0.6)
	await _draw_one("sell")
	me().teleport(at)
	me().yaw = 0.2
	me().pitch = -0.1
	await wait(0.4)
	await _draw_one("photo")
	await _draw_one("tool")
	var dock := Vector3i(1, 0, -16)
	b.load_state([[1, "boat_dock", dock, 0, Vector3.ZERO, 0.0, {}]])
	world.shipyard.free_build(1) if world.shipyard.has_method("free_build") else null
	await _draw_one("lens")
	me().teleport(Vector3(0.0, Scenery.DECK + 0.2, -40.0))
	me().yaw = PI + 0.3
	await wait(0.5)
	await _draw_one("big_one")
	for row: Dictionary in Album.rows():
		print("NOTE  %s %s" % [Album.file_of(row.id), row])
		DirAccess.copy_absolute(ProjectSettings.globalize_path(Album.file_of(row.id)), folder.path_join("moment_%s_%d.jpg" % [row.deed, row.id]))
	var some := Album.rows().duplicate()
	for i in 24:
		Album.add(Album.image(some[i % some.size()].id), ["Second day", "Rain", "Too much soup", "Moss was late"][i % 4])
	world.deeds._done.merge({"idea": true, "tank": true, "bench": true, "roof": true, "ten": true, "farm": true, "cook": true, "boat": true})
	await _open_book("book_30")
	main.hud.panels.open("drawing", int(Album.rows()[0].id))
	await wait(0.6)
	await _snap("drawing")
	main.hud.panels.close()
	world.deeds.set_physics_process(true)


func _letters() -> void:
	world.together.gifts.people["a".sha256_text()] = ["Hazel", 1]
	world.together.gifts.people["b".sha256_text()] = ["Clover", 1]
	var pics: Array = Album.rows().slice(0, 2).map(func(row: Dictionary) -> PackedByteArray: return Post.pack(int(row.id)))
	print("NOTE  packed %s bytes" % [pics.map(func(p: PackedByteArray) -> int: return p.size())])
	Post.keep({"key": "x:1", "from": "Hazel", "text": "the balloon works. I got off too early.\nCome and get me, I am on the small island\nwith the two palms. Bring a sandwich.", "day": 6, "words": ["", "Me and the search party"], "read": false}, pics)
	Post.keep({"key": "y:2", "from": "Clover", "text": "There is a duck in your bed. I did not put it there.", "day": 4, "words": [], "read": true}, [])
	Post.keep({"key": "y:3", "from": "Hazel", "text": "Dinner at six", "day": 5, "words": [""], "read": true}, pics.slice(0, 1))
	Post._mine.sort_custom(func(m: Dictionary, n: Dictionary) -> bool: return m.day < n.day)
	var book := world.isles.quests.local_book()
	for i in 2:
		book.hearts[IsleStories.PEOPLE[i].id] = 5 - i * 2
		book.letters[IsleStories.PEOPLE[i].id] = 3 - i * 2
	main.hud.panels.open("letters")
	await wait(1.6)
	await _snap("letters")
	LetterPage._open = "x:1"
	main.hud.panels.open("read_letter")
	await wait(0.6)
	await _snap("letter")
	LetterPage._text = "I found the first lens piece.\nIt was under the coral, not in it."
	LetterPage._taped = [int(Album.rows()[0].id)] if not Album.rows().is_empty() else []
	main.hud.panels.open("write_letter")
	await wait(0.6)
	await _snap("write")
	main.hud.panels.close()


## The card at the top right, once its drawing is there.
func _card_drawn() -> void:
	me().teleport(Vector3(0.0, Scenery.DECK + 0.2, -56.0))
	me().yaw = 0.3
	me().pitch = -0.1
	await wait(0.5)
	main.hud.note("", 0.0)
	main.hud.deeds.clear()
	main.hud.deeds.add("wood", "")
	await wait(0.6)
	await main.hud.moments._take(DeedList.row("wood"))
	await wait(0.4)
	await _snap("card_drawn")
	main.hud.deeds.clear()


## The camera's different ways, each for a moment it suits. Files only, for looking at.
func _ways() -> void:
	world.deeds.set_physics_process(false)
	for row: Dictionary in Album.rows().duplicate():
		Album.remove(row.id)
	Settings.now.drawings = true
	Save.bag = [{"species": 1, "weight": 0.9, "value": 12}]
	var at := Vector3(0.0, Scenery.DECK + 0.2, -56.0)
	me().teleport(at)
	me().yaw = 0.6
	await wait(0.5)
	await _draw_one("fish")
	var mid := _room()
	for c: Array in [[Vector3i(1, 0, -17), 2], [Vector3i(1, 0, -16), 2], [Vector3i(1, 0, -17), 3], [Vector3i(2, 0, -17), 3]]:
		b._add(b._next_id, "wall", c[0], c[1], Vector3.ZERO, 0.0, {}, false)
	for x in 2:
		for z in 2:
			b._add(b._next_id, "roof", Vector3i(1 + x, 0, -17 + z), 0, Vector3.ZERO, 0.0, {}, false)
	me().teleport(Vector3(0.4, Scenery.DECK + 0.2, -48.4))
	await wait(0.6)
	face(Vector3(3.5, Scenery.DECK + 1.4, -48.6))
	await _draw_one("roof")
	mid = _room()
	var bench := _put_free("workbench", mid + Vector3(1.6, 0, 0.4), -PI / 2)
	me().teleport(mid + Vector3(0.3, 0.2, 1.0))
	await wait(0.4)
	face(bench.pos + Vector3.UP * 0.8)
	await _draw_one("bench")
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.4, 0))
	face(world.scenery.shopkeeper.global_position + Vector3.UP * 1.0)
	await wait(0.6)
	for deed: String in ["sell", "idea", "tank"]:
		await _draw_one(deed, false)                # the first is us at the shop, the others the things themselves
	b.load_state([])
	var bed := _put_free("bed", Vector3(1.6, Scenery.DECK, -47.5), 0.0)
	me().teleport(Vector3(-0.2, Scenery.DECK + 0.2, -47.0))
	await wait(0.4)
	face(bed.pos)
	await _draw_one("bed")
	world.shipyard.load_state([{"id": 1, "at": Vector3(5.2, 0, -45), "yaw": 0.3, "kind": Ship.ACORN, "home": 1, "dock": 1}])
	me().teleport(Vector3(1.4, Scenery.DECK + 0.2, -46.0))
	await wait(0.6)
	face(Vector3(5.2, 0.5, -45))
	await _draw_one("boat")
	Net.roster[99] = {"name": "Hazel", "color": 4, "look": {"animal": "rabbit", "charms": ["charm_heart"]}}
	Net.roster_changed.emit()
	await wait(0.3)
	world._sync_players()
	var pal: Player = world.players.get(99)
	print("NOTE  a friend beside us: %s" % (pal != null))
	me().teleport(at)
	me().yaw = 0.4
	if pal != null:
		pal.set_physics_process(false)
		pal.global_position = me().global_position + Vector3(1.05, 0, -0.35)
		pal.net_position = pal.global_position
		pal.yaw = 0.7
	await wait(0.6)
	await _draw_one("present")
	await _draw_one("ten")
	Net.roster.erase(99)
	Net.roster_changed.emit()
	await wait(0.4)
	await _draw_one("line")
	await _draw_one("treasure")
	for row: Dictionary in Album.rows():
		DirAccess.copy_absolute(ProjectSettings.globalize_path(Album.file_of(row.id)), folder.path_join("way_%02d_%s.jpg" % [row.id, row.deed]))
	Settings.now.drawings = false


## How long a drawing takes, on every look, and how much of it is felt: every frame longer than the
## longest one before it is said, with what was being done. Three in a row, so the first one is told
## apart. The camera is another one each time, as in the game.
func _timing() -> void:
	var at := Vector3(0.0, Scenery.DECK + 0.2, -56.0)
	me().teleport(at)
	Settings.now.drawings = true
	Settings.put("vsync", 0)
	Save.bag = [{"species": 1, "weight": 0.9, "value": 12}]
	var looks := OS.get_environment("R3D_LOOKS")
	for look: String in looks.split(",") if looks else PackedStringArray(Settings.LOOKS.keys()):
		for key: String in Settings.LOOKS[look]:
			Settings.put(key, Settings.LOOKS[look][key])
		await wait(2.5)
		var plain := 0.0
		for i in 120:
			plain = maxf(plain, await _one_frame())
		for n in 3:
			me().yaw = 0.6 + n * 2.1
			for row: Dictionary in Album.rows():
				row.at = []
			await wait(0.6)
			Sketcher.diary = []
			var began := Time.get_ticks_msec()
			var state := [false]
			var job := func() -> void:
				await main.hud.moments._take(DeedList.row(["fish", "bench", "treasure"][n]))
				state[0] = true
			job.call()
			var frames := 0
			var most := 0.0
			var slow := PackedStringArray()
			while not state[0]:
				var had: int = Sketcher.diary.size()
				var took: float = await _one_frame()
				most = maxf(most, took)
				if took > plain * 1.25:
					slow.append("%.0f ms in frame %d (%s)" % [took, frames, ", ".join(Sketcher.diary.slice(maxi(0, had - 1)))])
				frames += 1
			print("NOTE  timing %s, drawing %d: %d ms over %d frames, longest frame %.1f ms with, %.1f without. %s" % [look, n + 1, Time.get_ticks_msec() - began, frames, most, plain, "; ".join(slow)])


func _one_frame() -> float:
	var from := Time.get_ticks_usec()
	await get_tree().process_frame
	return (Time.get_ticks_usec() - from) / 1000.0
