extends Bot
## tools/shots.sh /folder tidy[:name,name]: the wind-up crab at its jobs, the driftwood cradle,
## a basket line with shells on it, signs on chests, putting away, finding things, the windows.

const VIEWS := ["crab", "face", "nap", "jobs", "bed", "kelp", "cradle", "signs", "line", "line2", "home", "keep", "barrel", "prompt", "away", "find", "hang", "sign", "window", "station", "build", "ideas"]
const PIER := Vector3(0.6, 1.34, -48.0)

var out := ""
var only := ""
var shot := Camera3D.new()
var lamp := OmniLight3D.new()
var _id := 1
var dry := false                 # --dry: no pictures, only whether a player could build all of it


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		if arg == "--dry":
			dry = true
	if out.is_empty():
		get_tree().quit(1)
		return
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.pixels = 0
	Settings.now.fov = 68.0
	Settings.now.tips = false
	main._fit_pixels()
	get_viewport().msaa_3d = Viewport.MSAA_2X
	Settings.now.shake = 0.0
	Settings.now.shadows = 1
	Net.play_solo()
	for rule: String in ["hunger", "thirst"]:
		Net.set_rule(rule, 0.0)
	Net.set_rule("scary", false)
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	Clock.now = Clock.DAY * 4.3          # a day without a festival: no garlands in the way
	Save.tools = ["rod", "axe", "pick", "hammer", "can", "big_pack"]
	await wait(0.3)
	world.add_child(shot)
	shot.far = 400.0
	lamp.light_color = Color("fff1cf")
	lamp.omni_range = 14.0
	lamp.light_energy = 1.1
	lamp.position = Vector3(1.2, 1.4, 0.4)
	shot.add_child(lamp)
	for view: String in VIEWS:
		if only and view not in only.split(","):
			continue
		world.base.load_state([])
		_id = 1
		main.hud.panels.close()
		_mine(false)
		await call("_" + view)
		if dry:
			continue
		for f in 5:
			await RenderingServer.frame_post_draw
		var path := out.path_join(view + ".png")
		print("PICTURE  %s (%s)" % [path, error_string(get_viewport().get_texture().get_image().save_png(path))])
	Net.leave()
	finish()


## Through the player's own eyes with everything on screen, or the camera's.
func _mine(on: bool) -> void:
	Controls.clean = not on
	main.hud.set_process(on)
	main.hud._root.visible = on
	me().visible = on
	lamp.visible = not on
	me().set_physics_process(on)
	if on:
		me().camera.make_current()
	else:
		shot.make_current()


func _look(at: Vector3, to: Vector3, fov := 55.0) -> void:
	shot.position = at
	shot.look_at(to)
	shot.fov = fov
	me().global_position = at + Vector3(0, -1.35, 0)
	me().under = at.y < 0.0
	await wait(0.5)


## Nothing goes where a player couldn't put it, so a picture never shows what the game won't.
func _put(kind: String, pos: Vector3, yaw := 0.0, data := {}) -> Base.Piece:
	var why := world.base.why_not(kind, Vector3i.ZERO, 0, pos, yaw)
	check(why.is_empty(), "%s at %s can really stand there%s" % [kind, pos.snapped(Vector3.ONE * 0.01), ": " + why if why else ""])
	if kind in [TidyData.CRAB, TidyData.CRADLE]:
		data = {"out": {}, "pace": 1}.merged(data, true)
	world.base._add(_id, kind, Vector3i.ZERO, 0, pos, yaw, data, false)
	_id += 1
	return world.base.pieces[_id - 1]


func _cell(kind: String, c: Vector3i) -> void:
	var why := world.base.why_not(kind, c, 0)
	check(why.is_empty(), "%s in %s can really be built%s" % [kind, c, ": " + why if why else ""])
	world.base._add(_id, kind, c, 0, Vector3.ZERO, 0.0, {}, false)
	_id += 1


## The pier is 3 m wide, so anything bigger stands on a deck around it.
func _deck() -> void:
	for x: int in [-1, 1]:
		for z in range(-17, -14):
			_cell("floor", Vector3i(x, 0, z))


func _node(kind: String, to: Vector3) -> int:
	var h := world.harvest
	var best := -1
	for i in h.spots.size():
		if h.kinds[i] == kind and h.is_there(i) and (best < 0 or h.spots[i].distance_to(to) < h.spots[best].distance_to(to)):
			best = i
	return best


## A crab beside a thing in the world, on the side of `from`.
func _crab_at(node: int, from: float, data := {}) -> Base.Piece:
	var spot := world.harvest.spots[node]
	var away: float = TidyData.WORK[world.harvest.kinds[node]].away
	var pos := spot + Vector3(sin(from), 0, cos(from)) * away
	pos.y = world.ground_at(pos + Vector3.UP * 1.0)
	return _put(TidyData.CRAB, pos, from + PI, data)


func _crab() -> void:
	var node := _node("copper", Vector3(-20, -7, -60))
	var p := _crab_at(node, 0.6, {"out": {"copper_ore": 9}, "pace": 3, "wound": 300.0})
	var side := Vector3(sin(1.75), 0, cos(1.75))
	await _look(p.pos + side * 2.0 + Vector3(0, 0.95, 0), p.pos + Vector3(0, 0.38, 0) - side * 0.1, 48.0)


func _face() -> void:
	var node := _node("copper", Vector3(-20, -7, -60))
	var p := _crab_at(node, 0.6, {"out": {"copper_ore": 8}, "pace": 1})
	var side := Basis(Vector3.UP, p.yaw) * Vector3(-1.9, 0, 0.75)
	await _look(p.pos + side + Vector3(0, 0.75, 0), p.pos + Vector3(0, 0.42, 0), 40.0)


func _nap() -> void:
	var node := _node("boulder", Vector3(5.5, 1, -30))
	var p := _crab_at(node, 0.5, {"out": {"stone": 20}, "pace": 0})
	var side := Basis(Vector3.UP, p.yaw) * Vector3(0.9, 0, 1.0)
	await _look(p.pos + side.normalized() * 1.7 + Vector3(0, 0.9, 0), p.pos + Vector3(0, 0.45, 0), 46.0)


func _bed() -> void:
	var plots: Array[Dictionary] = []
	for i in 6:
		plots.append(Garden.plant(["carrot", "tomato", "carrot", "pea", "carrot", "pea"][i], 1, [1.0, 0.7, 0.2, 1.0, 1.0, 0.5][i], 0.9))
	var at := PIER + Vector3(-0.3, -0.04, -2.2)
	_put("planter", at, 0.0, {"plots": plots, "moisture": 0.6, "rich": 0})
	_put(TidyData.CRAB, at + Vector3(0.2, 0, 1.0), PI, {"out": {"carrot": 9, "seed_pea": 1, "pea": 4}, "pace": 1})
	await _look(at + Vector3(2.0, 1.35, 2.0), at + Vector3(0.1, 0.45, 0.4), 50.0)


func _kelp() -> void:
	var node := _node("kelp", Vector3(33, -5, -43))
	var p := _crab_at(node, 0.4, {"out": {"fibre": 11, "kelp": 2}, "pace": 2, "wound": 200.0})
	await _look(p.pos + Vector3(2.0, 1.1, 1.6), p.pos + Vector3(-0.1, 0.55, -0.2), 55.0)


func _keep() -> void:
	_deck()
	var at := PIER + Vector3(-0.9, -0.04, -2.6)
	var kiln := _put("kiln", at, 0.3, {"wants": "glass", "queue": ["kiln:glass"], "left": 5.0})
	var box := _put("chest", at + Vector3(2.0, 0, 0.2), -0.2, {"items": {"sand": 12, "wood": 8}, "wants": "kind:5"})
	_join(kiln, box)
	world.base.tidy.fresh()
	world.base.tidy._send(kiln.id, box.id, {"glass": 4}, [])
	await _look(PIER + Vector3(0.7, 1.1, 1.0), PIER + Vector3(0.05, 0.85, -2.6), 58.0)


func _station() -> void:
	_deck()
	_put("kiln", PIER + Vector3(0, -0.04, -2.6), 0.0, {"wants": "glass"})
	_put("chest", PIER + Vector3(-1.5, -0.04, -2.6), 0.0, {"items": {"copper_ore": 12, "wood": 8}})
	await _stand(PIER, PIER + Vector3(0, 0.8, -2.6))
	main.hud.panels.open("station", 7)
	await wait(0.4)


func _jobs() -> void:
	# On land: a boulder with a pick, and beside it two of the other tools.
	var node := _node("boulder", Vector3(5.5, 1, -30))
	var spot := world.harvest.spots[node]
	_crab_at(node, 0.5, {"out": {"stone": 5}, "pace": 2, "wound": 300.0})
	# And one a little way off on open sand, raking up pebbles, with its back to us.
	var open := spot + Vector3(-2.2, 0, 3.4)
	open.y = world.ground_at(open + Vector3.UP * 2.0)
	_put(TidyData.CRAB, open, 2.6, {"out": {"stone": 3, "sand": 1}, "pace": 1})
	await _look(spot + Vector3(3.4, 2.0, 5.2), spot + Vector3(-0.4, 0.3, 1.6), 56.0)


func _cradle() -> void:
	var at := Vector3(-24.0, 0, -52.0)
	at.y = world.terrain.height(at.x, at.z)
	_put(TidyData.CRADLE, at, 0.4, {"out": {"wood": 7, "fibre": 3, "coconut": 1, "seed_carrot": 1}})
	await _look(at + Vector3(2.5, 1.9, 2.4), at + Vector3(0, 0.85, 0), 52.0)


func _signs() -> void:
	_deck()
	var wants := ["plank", "kind:2", "kind:5", "copper_ore", ""]
	for i in wants.size():
		_put("chest", PIER + Vector3(-2.6 + i * 1.32, -0.04, -1.8), 0.0, {"items": {}, "wants": wants[i]} if wants[i] else {"items": {}})
	_put("parts_shelf", PIER + Vector3(-1.5, -0.04, -3.4), 0.0, {"items": {}, "wants": "kind:3"})
	_put("chest", PIER + Vector3(1.0, -0.04, -3.4), 0.0, {"items": {}, "wants": "kind:7"})
	await _look(PIER + Vector3(0.2, 1.35, 2.1), PIER + Vector3(0.05, 0.65, -2.0), 62.0)


## A line from two crabs outside over a post into a glass room with chests.
func _sea_home(shells := true) -> Vector3:
	var node := _node("sandpile", Vector3(20, -5, -50))
	var spot := world.harvest.spots[node]
	var cell := Pieces.cell_of(spot + Vector3(9.0, 3.0, 2.0))
	for c: Vector3i in [cell, cell + Vector3i(1, 0, 0)]:
		_cell("pod", c)
	var floor_ := Pieces.center(cell)
	var crab := _crab_at(node, 1.1, {"out": {"sand": 6}, "pace": 3, "wound": 200.0})
	var post_at := spot + Vector3(4.2, 0, 2.6)
	post_at.y = world.ground_at(post_at + Vector3.UP * 2.0)
	var post := _put(TidyData.POST, post_at)
	var ore := _put("chest", floor_ + Vector3(-0.7, 0.0, -0.9), 0.0, {"items": {"sand": 31}, "wants": "sand"})
	var things := _put("chest", floor_ + Vector3(0.75, 0.0, -0.9), 0.0, {"items": {"wood": 12}, "wants": "kind:5"})
	var seeds := _put("chest", floor_ + Vector3(3.0, 0.0, -0.9), 0.0, {"items": {"seed_pea": 4}, "wants": "kind:2"})
	var cradle_at := spot + Vector3(3.4, 0, -3.4)
	cradle_at.y = world.ground_at(cradle_at + Vector3.UP * 2.0)
	var cradle := _put(TidyData.CRADLE, cradle_at, 0.2, {"out": {"wood": 9}})
	for pair: Array in [[crab, post], [cradle, post], [post, ore], [ore, things], [things, seeds]]:
		_join(pair[0], pair[1])
	world.base.tidy.invalidate()
	world.base.tidy.fresh()
	if shells:
		var t := world.base.tidy
		t._send(crab.id, ore.id, {"sand": 4}, [])
		await wait(1.1)
		t._send(cradle.id, things.id, {"wood": 5}, [])
		await wait(1.0)
		t._send(crab.id, ore.id, {"sand": 4}, [])
		await wait(0.9)
		t._send(cradle.id, seeds.id, {"seed_carrot": 1}, [])
		await wait(0.8)
	return floor_


func _join(a: Base.Piece, b: Base.Piece) -> void:
	var first := a if a.id < b.id else b
	var last := b if a.id < b.id else a
	var links: PackedInt32Array = first.data.get("line_links", PackedInt32Array())
	links.append(last.id)
	first.data["line_links"] = links
	world.base._tell(first)


func _line() -> void:
	var middle := await _sea_home()
	await _look(middle + Vector3(-5.6, 1.7, 3.6), middle + Vector3(-0.6, 0.35, -0.9), 72.0)


func _line2() -> void:
	var middle := await _sea_home()
	await _look(middle + Vector3(0.9, 1.65, 1.0), middle + Vector3(-5.0, 0.2, -1.4), 74.0)


func _home() -> void:
	var middle := await _sea_home()
	await _look(middle + Vector3(3.6, 1.55, 1.1), middle + Vector3(0.2, 0.75, -1.0), 72.0)


func _barrel() -> void:
	var fish: Array = []
	for i in 8:
		fish.append({"species": [0, 1, 2, 0, 3, 1, 0, 2][i], "weight": 1.0})
	_put(TidyData.BARREL, PIER + Vector3(0, -0.04, -2.0), 0.0, {"fish": fish})
	await _look(PIER + Vector3(0.9, 0.95, 0.1), PIER + Vector3(0, 0.68, -2.0), 52.0)


# Through the player's eyes

func _stand(at: Vector3, to: Vector3) -> void:
	_mine(true)
	me().teleport(at)
	await wait(0.4)
	face(to)
	await wait(0.5)


func _prompt() -> void:
	var node := _node("boulder", Vector3(5.5, 1, -30))
	var p := _crab_at(node, 0.5, {"out": {"stone": 7}, "pace": 2, "wound": 90.0})
	Save.hotbar = ["rod", "axe", "pick", "hammer", "", "", "", "", ""]
	Save.hot = 4
	await _stand(p.pos + Vector3(1.7, 0.4, 1.4), p.pos + Vector3(0, 0.35, 0))


func _pier_chests() -> void:
	_deck()
	_put("chest", PIER + Vector3(-1.6, -0.04, -2.6), 0.2, {"items": {"plank": 40}, "wants": "kind:5"})
	_put("chest", PIER + Vector3(0.2, -0.04, -3.0), 0.0, {"items": {"seed_pea": 6}, "wants": "kind:2"})
	_put("chest", PIER + Vector3(1.9, -0.04, -2.5), -0.3, {"items": {"carrot": 3, "plank": 7}})
	world.base.tidy.greet(1)
	Save.pack = {"wood": 34, "plank": 12, "stone": 28, "rope": 4, "seed_carrot": 5, "seed_tomato": 3, "carrot": 6, "grilled_fish": 2, "glass": 8}
	Save.pack_slots = []


func _away() -> void:
	_pier_chests()
	Save.hotbar = ["rod", "axe", "pick", "hammer", "grilled_fish", "", "", "", ""]
	Save.hot = 5
	await _stand(PIER + Vector3(0.1, 0, 0.6), PIER + Vector3(0.1, 0.4, -2.6))
	await tap("put_away")
	await wait(0.62)


func _find() -> void:
	_pier_chests()
	_put("chest", PIER + Vector3(-1.4, -0.04, 5.2), PI, {"items": {"plank": 13}})
	Save.hotbar = ["rod", "axe", "pick", "hammer", "", "", "", "", ""]
	Save.hot = 4
	await _stand(PIER + Vector3(0.1, 0, 0.8), PIER + Vector3(0.1, 0.5, -2.6))
	me().hold_item("plank")
	await wait(0.7)


func _hang() -> void:
	var node := _node("boulder", Vector3(5.5, 1, -30))
	var p := _crab_at(node, 0.5, {"out": {"stone": 7}, "pace": 1})
	var at := p.pos + Vector3(4.2, 0, 1.0)
	at.y = world.ground_at(at + Vector3.UP * 2.0)
	var q := _put("chest", at, -0.6, {"items": {}, "wants": "stone"})
	Save.hotbar = ["rod", "axe", "pick", "piece:basket_line", "", "", "", "", ""]
	Save.hot = 3
	await _stand((p.pos + q.pos) * 0.5 + Vector3(0.4, 0.4, 3.6), p.pos + Vector3(0, 1.0, 0))
	await tap("reel")
	face(TidyData.pin(q) - Vector3(0, 0.3, 0))
	await wait(0.4)


func _sign() -> void:
	_pier_chests()
	Save.hotbar = ["rod", "axe", "pick", "hammer", "", "", "", "", ""]
	Save.hot = 4
	await _stand(PIER + Vector3(1.5, 0, -0.6), PIER + Vector3(1.9, 0.35, -2.5))
	me().hold_item("glass")
	await wait(0.4)
	await tap("reel")
	await wait(0.7)


func _window() -> void:
	_pier_chests()
	await _stand(PIER, PIER + Vector3(0, 0.4, -2.6))
	main.hud.panels.open("pack")
	await wait(0.4)
	for b: Button in main.hud.panels.find_children("*", "Button", true, false):
		if b.has_meta("item") and b.get_meta("item") == "plank":
			b.mouse_entered.emit()


func _build() -> void:
	await _stand(PIER, PIER + Vector3(0, 0.4, -2.6))
	main.hud.panels.tab = "Work"
	main.hud.panels.open("build")
	await wait(0.5)
	main.hud.panels._scroll.scroll_vertical = 700
	await wait(0.3)


func _ideas() -> void:
	Net.set_rule("free_building", false)
	Ideas.bought = {"saw": true, "sun": true}
	Save.money = 400
	await _stand(PIER, PIER + Vector3(0, 0.4, -2.6))
	main.hud.panels.open("ideas")
	await wait(0.3)
	main.hud.panels._idea_hint("little_helpers")
	main.hud.panels._scroll.scroll_vertical = 330
	await wait(0.3)
	Net.set_rule("free_building", true)
