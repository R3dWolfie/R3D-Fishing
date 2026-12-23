extends "res://tests/shots.gd"
## tools/shots.sh /folder deck[:name,name]: one home on the water with a deck and a pier, built the
## way a player would, by day, at dusk, in the rain and in the snow. `old_...` uses only what there
## was before decks and piers had pieces of their own.

var _folder := ""
var _names := PackedStringArray()
var _cam := Camera3D.new()

const HOME := Vector3(13.5, 1.3, -48.0)


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only=") and arg != "--only=":
			_names = arg.trim_prefix("--only=").split(",")
	if _folder.is_empty():
		get_tree().quit(1)
		return
	seed(18)
	await start()
	b = world.base
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 2
	Settings.now.wildlife = false
	get_window().content_scale_size = Vector2i(900, 600)
	Net.play_solo()
	open_test_ideas()
	Net.set_rule("free_building", true)
	Save.tools = ["rod", "hammer", "brush", "big_pack"]
	await wait(0.2)
	world.lurker.set_physics_process(false)
	world.add_child(_cam)
	_cam.far = 1500.0
	_cam.fov = 58.0
	_cam.make_current()
	me().set_physics_process(false)
	Controls.clean = true
	main.hud.visible = false
	if not Array(_names).any(func(t: String) -> bool: return t.begins_with("old_")):
		world.racing.hide()                       # the race sign floats right in front of the lens
	me().teleport(Vector3(0, 1.4, -40))
	if _wants("old") or Array(_names).any(func(t: String) -> bool: return t.begins_with("old_")):
		_home()
		_old_things()
		await wait(0.3)
		await _cost()
		await _look("old_", _wants)
	elif Array(_names).any(func(t: String) -> bool: return t.begins_with("sheet_")):
		await _sheets()
	elif Array(_names).any(func(t: String) -> bool: return t.begins_with("dress")):
		await _dress()
	else:
		_home()
		if _wants("crowd"):
			await _crowd()
		_new_things()
		await wait(0.3)
		await _cost()
		await _look("", _wants)
	finish()


func _wants(title: String) -> bool:
	return _names.is_empty() and not title.begins_with("old") or title in _names


## A quick little house, a deck round it and a pier: only floors, walls, rails and roofs.
func _home() -> void:
	for x in range(1, 7):
		for z in range(-18, -13):
			add("floor", Vector3i(x, 0, z))
	for x in [4, 5]:
		for z in [-15, -14]:
			add("wall" if x == 4 else "window", Vector3i(x, 0, -15), 3) if z == -15 else add("window" if x == 4 else "wall", Vector3i(x, 0, -14), 1)
	for z in [-15, -14]:
		add("door" if z == -15 else "window", Vector3i(4, 0, z), 2)
		add("window", Vector3i(5, 0, z), 0)
	for x in [4, 5]:
		for z in [-15, -14]:
			add("roof", Vector3i(x, 1, z))
	# The pier: one row of floors out over the water.
	for x in range(7, 13):
		add("floor", Vector3i(x, 0, -18))
	add("floor", Vector3i(12, 0, -19))
	add("floor", Vector3i(12, 0, -17))


func _old_things() -> void:
	for x in range(1, 7):
		add("rail", Vector3i(x, 0, -18), 3)
	for z in range(-17, -13):
		add("rail", Vector3i(6, 0, z), 0)
	for x in range(7, 12):
		add("rail", Vector3i(x, 0, -18), 3)
	stand("parasol", Vector3(6.0, 1.3, -50.0))
	stand("deck_chair", Vector3(7.5, 1.3, -50.0), 0.4)
	stand("deck_chair", Vector3(4.5, 1.3, -50.0), -0.3)
	stand("table", Vector3(10.0, 1.3, -50.5))
	stand("stool", Vector3(10.0, 1.3, -49.5))
	stand("stool", Vector3(10.0, 1.3, -51.5))
	stand("barrel", Vector3(17.0, 1.3, -52.0), 0.0, {"water": 9})
	stand("planter", Vector3(17.5, 1.3, -47.5), PI / 2, {"crop": "tomato", "grown": 1.0, "water": 100.0})
	stand("lamp", Vector3(35.0, 1.3, -57.5), 0.0, {"on": true})
	stand("stool", Vector3(36.5, 1.3, -55.0))
	stand("bunting", Vector3(8.0, 1.3, -52.5), 0.0)


func _made(kind: String, at: Vector3, yaw := 0.0, data := {}) -> void:
	stand(kind, at, yaw, data)


## The same home after an afternoon with the Deck tab.
func _new_things() -> void:
	# The pier: rails with life in them, ropes at the head, somewhere to fish from.
	for x in range(7, 12):
		add(["rope_rail", "buoy_rail"][x % 2], Vector3i(x, 0, -18), 3)
		if x > 7:
			add(["buoy_rail", "rope_rail"][x % 2], Vector3i(x, 0, -18), 1)
	add("landing", Vector3i(13, 0, -17), 2)
	_made("pier_lamp", Vector3(37.25, 1.3, -58.25), PI)
	_made("rod_holder", Vector3(37.25, 1.3, -55.0), PI / 2)
	_made("rod_holder", Vector3(37.25, 1.3, -53.5), PI / 2)
	_made("cove_chair", Vector3(36.0, 1.3, -54.75), -PI / 2 - 0.15)
	_made("cove_stool", Vector3(35.0, 1.3, -53.25), 0.0)
	_made("bait_hut", Vector3(35.4, 1.3, -57.2), PI)
	_made("pier_bell", Vector3(34.9, 1.3, -55.3), 0.4)
	_made("crate_stack", Vector3(35.4, 1.3, -50.4), 0.2, {"look": 1})
	_made("flag_post", Vector3(37.2, 1.3, -49.8), 0.0, {"look": 0})
	_made("drying_rack", Vector3(31.0, 1.3, -53.2), 0.0, {"fish": [[0, 0.3, 1.0], [1, 1.4, 0.6], [0, 0.3, 0.4], [2, 3.0, 0.1], [1, 1.1, 0.0]]})
	for x in range(1, 7):
		add("flower_rail" if x % 2 == 1 else "rail", Vector3i(x, 0, -18), 3)
	for z in range(-17, -13):
		add("rail", Vector3i(6, 0, z), 0)
	# The deck: a corner to sit in, a corner to lie in, things along the edges.
	var rose := {"w": 4.0, "d": 3.0, "look": 0}
	_made("deck_rug", Vector3(7.25, 1.3, -49.5), 0.0, rose)
	_made("umbrella_shell", Vector3(6.0, 1.3, -49.75))
	_made("cove_chair", Vector3(7.5, 1.3, -50.4), PI + 0.4)
	_made("cove_chair", Vector3(8.6, 1.3, -49.2), PI * 0.5 + 0.3)
	_made("cove_table", Vector3(7.4, 1.3, -49.1))
	_made("cove_stool", Vector3(6.6, 1.3, -48.4))
	_made("sun_sail", Vector3(11.5, 1.3, -50.5), 0.3)
	_made("deck_rug", Vector3(11.5, 1.3, -50.5), 0.0, {"w": 2.5, "d": 3.0, "look": 3})
	_made("deck_bed", Vector3(11.4, 1.3, -50.4), 0.3)
	_made("floor_cushions", Vector3(9.75, 1.3, -52.25), 0.8)
	_made("cove_picnic", Vector3(15.6, 1.3, -50.6), 0.1)
	_made("umbrella_petal", Vector3(17.2, 1.3, -52.0))
	_made("crate_stack", Vector3(18.1, 1.3, -47.2), -PI / 2, {"look": 0})
	_made("net_rack", Vector3(18.6, 1.3, -44.6), -PI / 2, {"look": 0})
	_made("pot_group", Vector3(9.4, 1.3, -47.0), 0.3, {"look": 0})
	_made("pot_group", Vector3(17.6, 1.3, -41.4), 0.0, {"look": 1})
	_made("hanging_pot", Vector3(10.4, 1.3, -46.9), 0.2, {"look": 0})
	_made("surfboard", Vector3(12.9, 1.3, -47.0), 0.2, {"look": 0})
	_made("deck_lanterns", Vector3(4.6, 1.3, -52.6), 0.3)
	_made("deck_lanterns", Vector3(13.6, 1.3, -52.8), 0.8)
	for x: float in [3.2, 8.4, 13.6, 18.8]:
		_made("flag_post", Vector3(x, 1.3, -54.9))
	_made("barrel", Vector3(2.4, 1.3, -47.0), 0.0, {"water": 9})
	_made("deck_rug", Vector3(4.5, 1.3, -44.0), 0.0, {"w": 1.5, "d": 6.0, "look": 2})


## A bare deck, then what a new player makes of it with a counted number of presses.
func _dress() -> void:
	_home()
	var fine := _clear(1, 0.3)
	var eye := Vector3(1.6, 4.9, -60.6)
	var to := Vector3(9.6, 1.0, -49.4)
	await _shoot("dress_before", fine, eye, to)
	me().set_physics_process(true)
	Clock.now = fine
	var player: RefCounted = preload("res://tests/deck_player.gd").new(self)
	get_tree().root.disable_3d = true            # nobody looks until it's done
	var things: int = await player.dress()
	get_tree().root.disable_3d = false
	me().set_physics_process(false)
	Controls.clean = true
	main.hud.visible = false
	for line: String in player.log:
		print("  ", line)
	print("DRESSED  %d things with %d presses" % [things, player.presses])
	await _cost()
	await _shoot("dress_after", fine, eye, to)
	await _shoot("dress_eye", fine, Vector3(2.2, 2.9, -53.4), Vector3(12.0, 1.7, -49.6))
	await _shoot("dress_dusk", _clear(1, 0.69), eye, to)


## Every piece on its own bit of deck, a page at a time.
func _sheets() -> void:
	for x in range(1, 7):
		for z in range(-19, -13):
			add("floor", Vector3i(x, 0, z))
	var pages := {
		"sheet_pier": [["rod_holder"], ["pier_lamp"], ["bait_hut", 0.0, {"bait": 200.0}], ["pier_bell"], ["drying_rack", 0.0, {"fish": [[0, 0.3, 1.0], [1, 1.4, 0.6], [2, 3.0, 0.2]]}], ["flag_post", 0.0, {"look": 0}], ["net_rack"], ["net_rack", 0.0, {"look": 1}]],
		"sheet_seats": [["cove_chair"], ["cove_stool"], ["cove_table"], ["cove_picnic"], ["deck_bed"], ["floor_cushions"], ["cove_chair", PI], ["surfboard"], ["surfboard", 0.0, {"look": 2}]],
		"sheet_shade": [["umbrella_shell"], ["umbrella_straw"], ["umbrella_petal"], ["umbrella_shell", 0.0, {"shut": true, "at": 1.0}], ["umbrella_straw", 0.0, {"shut": true, "at": 1.0}], ["umbrella_petal", 0.0, {"shut": true, "at": 1.0}], ["sun_sail"], ["flag_post", 0.0, {"look": 1}], ["deck_lanterns"]],
		"sheet_clutter": [["crate_stack", 0.0, {"look": 0}], ["crate_stack", 0.0, {"look": 1}], ["crate_stack", 0.0, {"look": 2}], ["crate_stack", 0.0, {"look": 3}], ["crate_stack", 0.0, {"look": 4}], ["crate_stack", 0.0, {"look": 5}], ["crate_stack", 0.0, {"look": 6}], ["crate_stack", 0.0, {"look": 7}], ["hanging_pot"]],
		"sheet_pots": [["pot_group", 0.0, {"look": 0}], ["pot_group", 0.0, {"look": 1}], ["pot_group", 0.0, {"look": 2}], ["pot_group", 0.0, {"look": 3}], ["pot_group", 0.0, {"look": 4}], ["pot_group", 0.0, {"look": 5}], ["hanging_pot", 0.0, {"look": 1}], ["hanging_pot", 0.0, {"look": 2}], ["hanging_pot", 0.0, {"look": 3}]],
	}
	var fine := _clear(1, 0.3)
	for page: String in pages:
		if not _wants(page):
			continue
		var made: Array[int] = []
		for i in pages[page].size():
			var one: Array = pages[page][i]
			var big: bool = one[0] in ["cove_picnic", "deck_bed", "bait_hut", "sun_sail"] or str(one[0]).begins_with("umbrella")
			var gap := 3.1 if page in ["sheet_shade"] else 2.3
			made.append(b._next_id)
			stand(one[0], Vector3(snappedf(6.5 + (i % 3) * gap, 0.01), 1.3, -53.0 + (i / 3) * gap * (1.0 if big else 1.0)), one[1] if one.size() > 1 else 0.0, one[2] if one.size() > 2 else {})
		var far := 1.35 if page == "sheet_shade" else 1.0
		await _shoot(page, fine, Vector3(8.8, 1.3 + 4.3 * far, -53.0 - 5.6 * far), Vector3(8.8 + (far - 1.0) * 2.0, 1.75, -51.0 + (far - 1.0) * 2.0))
		for id in made:
			b._remove(id)
	if _wants("sheet_menu"):
		main.hud.visible = true
		Controls.clean = false
		me().teleport(Vector3(7.5, 1.4, -50))
		main.hud.panels.tab = "Deck"
		main.hud.panels.open("build", 0)
		await wait(0.6)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/sheet_menu.png" % _folder)
		main.hud.panels._scroll.scroll_vertical = 640
		await wait(0.3)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/sheet_menu2.png" % _folder)
		main.hud.panels.close()
		main.hud.visible = false
		Controls.clean = true
	for page in 2:
		if _wants("sheet_sets%d" % (page + 1)):
			var made: Array[int] = []
			for i in 5:
				var kind: String = DeckSets.LIST.keys()[i]
				var at: Vector3 = [Vector3(5.0, 1.3, -57.2), Vector3(4.6, 1.3, -52.4), Vector3(9.4, 1.3, -52.4), Vector3(9.4, 1.3, -56.6), Vector3(13.8, 1.3, -54.4)][i]
				for part: Array in DeckSets.parts(kind, i + page * 3):
					var one := DeckSets.placed(part, at, PI if kind == "set_fishing" else 0.0)
					made.append(b._next_id)
					b._add(b._next_id, one[0], Vector3i.ZERO, 0, one[1], one[2], one[3].duplicate(), false)
			await _shoot("sheet_sets%d" % (page + 1), fine, Vector3(9.0, 6.4, -63.2), Vector3(9.0, 1.3, -53.2))
			for id in made:
				b._remove(id)
	if _wants("sheet_roofs"):
		for i in 5:
			var paint := {"paint": [-1, 0, 4, 1, 5][i]} if i > 0 else {}
			b._add(b._next_id, "roof", Vector3i(1 + i, 0, -17), 0, Vector3.ZERO, 0.0, paint, false) if i % 2 == 0 else null
			b._add(b._next_id, "floor", Vector3i(1 + i, 0, -20), 0, Vector3.ZERO, 0.0, paint, false)
		await _shoot("sheet_roofs", fine, Vector3(9.0, 6.0, -64.0), Vector3(9.0, 1.3, -53.5))
	if _wants("sheet_floors"):
		for i in 3:
			for z in 3:
				var p: Base.Piece = b.piece_in(Base.key(Vector3i(1 + i * 2, 0, -18 + z), 0))
				var q: Base.Piece = b.piece_in(Base.key(Vector3i(2 + i * 2, 0, -18 + z), 0))
				for one: Base.Piece in [p, q]:
					one.data["paper0"] = Vector2i(RoomFinishes.pack(28 + i, RoomFinishes.PALETTES[28 + i]), -1)
					b._dress(one)
		await _shoot("sheet_floors", fine, Vector3(10.5, 7.0, -62.0), Vector3(10.5, 1.3, -51.5))
	if _wants("sheet_walk"):
		for c: Vector3i in [Vector3i(7, 0, -17), Vector3i(8, 0, -17), Vector3i(9, 0, -17), Vector3i(9, 0, -18), Vector3i(9, 0, -19), Vector3i(10, 0, -17), Vector3i(11, 0, -17)]:
			add("walkway", c)
		add("landing", Vector3i(8, 0, -18), 1)
		await _shoot("sheet_walk", fine, Vector3(21.0, 5.2, -63.5), Vector3(26.5, 0.6, -52.5))
	if _wants("sheet_rails"):
		for i in 6:
			add(["rail", "rope_rail", "buoy_rail", "flower_rail", "buoy_rail", "flower_rail"][i], Vector3i(1 + i, 0, -19), 3)
		await _shoot("sheet_rails", fine, Vector3(9.0, 3.6, -62.5), Vector3(9.0, 1.4, -57.5))


## A bare deck, then the same deck with 150 things on it: what that costs to draw.
func _crowd() -> void:
	await wait(0.3)
	await _cost()
	var kinds := ["cove_chair", "cove_stool", "crate_stack", "pot_group", "umbrella_shell", "cove_table", "deck_lanterns", "flag_post", "hanging_pot", "floor_cushions"]
	var before := b._next_id
	var n := 0
	for z in 15:
		for x in 10:
			var kind: String = kinds[(x + z * 3) % kinds.size()]
			var at := Vector3(2.4 + x * 1.75, 1.3, -54.6 + z * 0.98)
			if b._surface_under(at) > 1.0:
				b._add(b._next_id, kind, Vector3i.ZERO, 0, at, n * 0.7, {}, false)
				n += 1
	await wait(0.4)
	print("CROWD  %d more things" % n)
	await _cost()
	await _shoot("crowd", _clear(1, 0.3), Vector3(1.2, 8.6, -64.0), Vector3(10.5, 1.2, -49.0))
	for id in range(before, b._next_id):
		b._remove(id)


## What the camera has to draw with all of it in view.
func _cost() -> void:
	_cam.global_position = Vector3(24.0, 24.0, -88.0)
	_cam.look_at(Vector3(15.0, 0.0, -50.0))
	Clock.now = _clear(1, 0.3)
	for i in 6:
		await get_tree().process_frame
	print("COST  %d pieces, %d draws, %d triangles, %d nodes" % [b.pieces.size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), b.find_children("*", "", true, false).size()])


## The same eyes for before and after.
func _look(prefix: String, wants: Callable) -> void:
	var fine := _clear(1, 0.3)
	var wet := _find(func(t: float) -> bool: return Weather.intensity(t) > 0.75 and Clock.sun(t) > 0.45 and Seasons.of(int(t / Clock.DAY) + 1) != Seasons.WINTER)
	var white := _find(func(t: float) -> bool: return Seasons.snowing(t) and Weather.intensity(t) > 0.7 and Clock.sun(t) > 0.45)
	for shot: Array in [
		["deck", fine, Vector3(1.2, 4.6, -60.0), Vector3(9.5, 1.2, -49.0)],
		["deck_near", fine, Vector3(3.2, 2.9, -54.6), Vector3(8.2, 1.6, -49.2)],
		["pier", fine, Vector3(25.0, 4.2, -62.5), Vector3(31.0, 1.0, -54.0)],
		["pier_eye", fine, Vector3(21.0, 2.95, -54.0), Vector3(37.0, 1.6, -54.4)],
		["far", fine, Vector3(24.0, 24.0, -88.0), Vector3(15.0, 0.0, -50.0)],
		["dusk", _clear(1, 0.665), Vector3(1.2, 4.6, -60.0), Vector3(9.5, 1.2, -49.0)],
		["dusk_pier", _clear(1, 0.67), Vector3(25.0, 4.2, -62.5), Vector3(31.0, 1.0, -54.0)],
		["wood", fine, Vector3(3.4, 3.1, -55.2), Vector3(5.2, 1.2, -52.2)],
		["roof", fine, Vector3(7.0, 5.6, -51.5), Vector3(12.5, 4.2, -44.0)],
		["sitting", fine, Vector3(4.6, 2.75, -52.6), Vector3(9.4, 1.5, -49.0)],
		["fishing", fine, Vector3(33.4, 3.0, -52.2), Vector3(37.0, 1.5, -55.8)],
		["night", _clear(1, 0.8), Vector3(22.0, 4.6, -63.0), Vector3(15.5, 1.2, -51.0)],
		["rain", wet, Vector3(1.2, 4.6, -60.0), Vector3(9.5, 1.2, -49.0)],
		["snow", white, Vector3(1.2, 4.6, -60.0), Vector3(9.5, 1.2, -49.0)],
	]:
		if wants.call(prefix + shot[0]):
			await _shoot(prefix + shot[0], shot[1], shot[2], shot[3])


func _shoot(title: String, at: float, from: Vector3, to: Vector3, settle := 0.7) -> void:
	Clock.now = at
	_cam.global_position = from
	_cam.look_at(to)
	me().teleport(from + Vector3(0, -1.6, 0) if from.y < 3.2 else Vector3(0, 1.4, -40))
	await wait(settle)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, title])
	print("took ", title)


func _clear(first: int, part: float) -> float:
	for day in range(first, first + 28):
		var t := (day + part) * Clock.DAY
		if Weather.intensity(t) < 0.01 and Weather.intensity(t - 60.0) < 0.01 and Seasons.fog_bank(t, 1.0) < 0.02:
			return t
	return (first + part) * Clock.DAY


func _find(good: Callable) -> float:
	for i in 28 * 60:
		var t := i * Clock.DAY / 60.0
		if good.call(t):
			return t
	print("FAIL  no such weather")
	return Clock.DAY * 0.3
