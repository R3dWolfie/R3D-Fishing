extends Bot
## Pictures of a restaurant: tools/shots.sh /folder cafe[:evening,order,...]

const Fixture := preload("res://tests/cafe_fixture.gd")

var _out := ""
var _only: PackedStringArray = []
var _cam := Camera3D.new()
var _fill := OmniLight3D.new()
var cafe: Cafe
var base: Base
var at := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",", false)
	if _out.is_empty():
		get_tree().quit(1)
		return
	seed(4179)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.tips = false
	Settings.now.pixels = 0
	Settings.now.shadows = 2
	Settings.now.bubbles = true
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	Save.player_name = "Hazel"
	Net.play_solo()
	cafe = world.cafe
	base = world.base
	world.lurker.set_physics_process(false)
	world.add_child(_cam)
	_cam.far = 610.0
	_fill.omni_range = 7.0
	_fill.light_color = Color("ffe1bc")
	_fill.light_energy = 0.35
	world.add_child(_fill)
	Controls.clean = false
	for scene: String in _scenes():
		if _only.is_empty() or scene in _only:
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _scenes() -> Array:
	return ["first", "pieces", "sign", "board", "pass", "evening", "order", "serving", "enjoy", "boats", "kitchen", "range", "help", "greeter", "tables", "dishes", "under", "ideas", "play_guest", "play_board", "play_pass", "play_sign", "play_till", "play_hire"]


func _plan(f: Fixture, homes: bool) -> Dictionary:
	return f.hut(homes)


func _hut(part := 0.60, day := 9.0, homes := true) -> void:
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	cafe.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * (day + part)
	var f := Fixture.new()
	at = _plan(f, homes)
	_decorate(f)
	base.load_state(f.rows)
	cafe.places.clear()
	await get_tree().physics_frame
	cafe._mind_signs()
	var rec := _rec()
	rec.name = "The Salty Paw"
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "moon_chowder", "name": "Moonlight chowder", "price": 2},
		{"dish": "tide_skewers", "name": "", "price": 0}, {"dish": "bake:fish_pie", "name": "", "price": 1}, {"dish": "honey_custard", "name": "", "price": 1}]
	rec.hearts = 140.0
	rec.open = true
	rec.wait = 9999.0
	world.me.teleport(Vector3(7.6, 1.35, -43.6))
	world.me.set_physics_process(true)
	cafe.tell(at.sign)
	_put_on_pass("crab_cakes", 3, 2, "lemon")
	_put_on_pass("moon_chowder", 3, 1)
	_put_on_pass("tide_skewers", 2, 3)
	await _settle()


## What a place looks like once somebody has lived in it for a while.
func _decorate(f: Fixture) -> void:
	var y := 1.3
	f.prop("cafe_lantern", Vector3(8.0, y, -38.2), 0.4)
	f.prop("cafe_lantern", Vector3(2.2, y, -43.4), 1.2)
	f.prop("cafe_lantern", Vector3(12.9, y, -42.9), PI)
	f.prop("cafe_lantern", Vector3(7.4, y, -35.2), 2.4)
	f.prop("bookshelf", Vector3(12.6, y, -37.9), PI)
	f.prop("rug", Vector3(10.2, y, -40.6), 0.0, {"color": 1})
	f.prop("pot", Vector3(1.95, y, -38.0), 0.0, {"flower": "sunflower"})
	f.prop("pot", Vector3(2.35, y, -38.25), 0.0, {"flower": "poppy"})
	f.prop("pot", Vector3(8.6, y, -36.9), 0.0, {"flower": "tulip"})
	f.prop("pot", Vector3(9.1, y, -36.9), 0.0, {"flower": "bluebell"})
	f.prop("pot", Vector3(12.9, y, -47.0), 0.0, {"flower": "lavender"})
	f.prop("bunting", Vector3(4.6, y, -37.85), 0.0)
	f.prop("curtains", Vector3(13.2, y, -39.0), -PI / 2)
	for row: Array in f.rows:
		var c: Vector3i = row[2]
		if row[1] in ["wall", "round_window", "window", "door"] and c.x >= 1:
			var paper := RoomFinishes.pack(23, Vector3i(10, 11, 4))
			row[6]["paper0"] = Vector2i(paper, -1)
			row[6]["paper1"] = Vector2i(paper, -1)


func _rec() -> Dictionary:
	return cafe.places[at.sign]


func _put_on_pass(dish: String, stars: int, n: int, trim := "") -> void:
	var p: Base.Piece = base.pieces[at.pass_]
	for i in n:
		CafePass.put(p, CafeMenu.sample(dish, stars), -1, Cafe.my_key(), "Hazel")
	if trim:
		CafePass.hot(p)[CafePass.find(p, dish)].trim = trim
	base._tell(p)


func _settle(frames := 14) -> void:
	for i in frames:
		await get_tree().process_frame


## Somebody already at their table.
func _sit(who: String, n: int, phase: String, dish := "", item := "", home := 0) -> Dictionary:
	var s := cafe.site(at.sign)
	var row: Dictionary = s.places[n]
	var v: Dictionary = cafe.guests._new_visit(at.sign, who, row)
	v.home = home
	v.way = {"kind": "foot", "land": row.rest, "dock": row.rest, "sea": row.rest}
	var plan := NeighbourPose.still(row.rest, NeighbourPose.SIT, row.seat, row.face)
	plan.start = float(plan.start) - 3.0 / Clock.DAY
	plan["rest"] = row.rest
	v.dish = dish
	v.asked = Clock.now
	if not item.is_empty():
		v.plate = item
		v.plate_at = Clock.now - 5.0
		v.bill = {"place": at.sign, "pay": 30, "tip": 0, "by": "", "server": "", "gift": ""}
		v.server = ""
	v.hearts = 5 if phase == "enjoying" else 0
	cafe.guests._go(v, phase, plan)
	return v


func _stand(who: String, pos: Vector3, look: Vector3, phase := "walking") -> Dictionary:
	var s := cafe.site(at.sign)
	var v: Dictionary = cafe.guests._new_visit(at.sign, who, s.places[8])
	v.way = {"kind": "foot", "land": pos, "dock": pos, "sea": pos}
	cafe.guests._go(v, phase, NeighbourPose.still(pos, NeighbourPose.WAIT, 0, look))
	return v


func _freeze(on := true) -> void:
	cafe.set_physics_process(not on)
	world.clock.set_process(not on)


func _look(from: Vector3, to: Vector3, fov := 50.0, fill := 0.35) -> void:
	_cam.make_current()
	_cam.position = from
	_cam.look_at(to)
	_cam.fov = fov
	_cam.reset_physics_interpolation()
	_fill.position = from.lerp(to, 0.4) + Vector3.UP * 0.3
	_fill.light_energy = fill


func _snap(name_: String, notes := false) -> void:
	if not notes:
		main.hud._note_left = 0.0
	world.me.visible = main.hud._root.visible
	for frame in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := _out.path_join(name_ + ".webp")
	if image.save_webp(path, true, 0.91) == OK:
		print("PICTURE ", path)
	else:
		check(false, "could not save " + path)
	image.save_png(_out.path_join(name_ + ".png"))


func _pieces() -> void:
	await _hut(0.3)
	_freeze()
	main.hud._root.visible = false
	var x := 0.0
	var root := Node3D.new()
	root.position = Vector3(30, 40, -60)
	world.add_child(root)
	for kind: String in CafeData.KINDS:
		var m := MeshInstance3D.new()
		m.mesh = Pieces.sample(kind)
		m.material_override = Scenery.material()
		m.position.x = x
		root.add_child(m)
		x += 1.9
	for id: String in CafeData.ITEMS:
		var m := MeshInstance3D.new()
		m.mesh = Items.mesh_of(id)
		m.material_override = Scenery.material()
		m.position = Vector3(x - 1.0, 0.6, 0.6)
		root.add_child(m)
		x += 1.1
	_look(root.position + Vector3(4.6, 2.3, 8.6), root.position + Vector3(4.9, 0.8, 0), 52.0, 0.0)
	await _settle()
	await _snap("pieces_a")
	_look(root.position + Vector3(11.4, 2.1, 5.6), root.position + Vector3(11.0, 0.7, 0), 50.0, 0.0)
	await _snap("pieces_b")
	root.queue_free()
	_freeze(false)
	main.hud._root.visible = true


func _sign() -> void:
	await _hut(0.35)
	main.hud._root.visible = false
	_stand("tilly", Vector3(4.3, 1.3, -35.9), Vector3(0.1, 0, -1), "reading")
	await _settle(20)
	_look(Vector3(0.4, 3.0, -32.0), Vector3(3.5, 2.15, -36.4), 48.0)
	await _settle(6)
	await _snap("sign")
	main.hud._root.visible = true


func _board() -> void:
	await _hut(0.35)
	main.hud._root.visible = false
	await _settle(20)
	_look(Vector3(4.75, 2.45, -34.95), Vector3(4.5, 2.12, -37.0), 50.0)
	await _settle(6)
	await _snap("board")
	main.hud._root.visible = true


func _pass() -> void:
	await _hut(0.55)
	main.hud._root.visible = false
	await _settle(20)
	_look(Vector3(4.3, 3.2, -47.6), Vector3(5.2, 2.3, -45.1), 50.0, 0.5)
	await _settle(6)
	await _snap("pass")
	main.hud._root.visible = true


func _company() -> void:
	_sit("barnaby", 2, "waiting", "crab_cakes")
	_sit("tilly", 0, "eating", "honey_custard", Cookbook.meal("honey_custard", 3))
	_sit("minnow", 1, "enjoying", "tide_skewers", Cookbook.meal("tide_skewers", 3))
	_sit("oskar", 4, "waiting", "moon_chowder")
	_sit("juno", 6, "eating", "bake:fish_pie", Baking.slice_item("fish_pie", 3))
	_sit("gus", 7, "waiting", "bake:fish_pie")
	cafe.left[900] = {"id": 900, "place": at.sign, "key": "x", "table": at.table, "at": cafe.site(at.sign).places[5].plate, "pay": 32, "tip": 6, "by": "", "server": "", "t": 0.0, "gift": "honey", "who": "pip"}
	cafe._left.rpc(900, cafe.left[900])


func _evening() -> void:
	await _hut(0.70)
	main.hud._root.visible = false
	_company()
	_stand("pip", Vector3(6.2, 1.3, -43.0), Vector3(1, 0, 0.4), "walking")
	await _settle(24)
	_look(Vector3(2.2, 3.45, -45.4), Vector3(9.4, 1.7, -41.6), 62.0, 0.3)
	await _settle(4)
	await _snap("evening")
	_look(Vector3(13.2, 3.5, -38.1), Vector3(7.4, 1.6, -43.6), 62.0, 0.3)
	await _settle(4)
	await _snap("evening_b")
	main.hud._root.visible = true


func _order() -> void:
	await _hut(0.5)
	main.hud._root.visible = false
	_company()
	await _settle(24)
	_look(Vector3(7.7, 2.75, -38.7), Vector3(9.9, 2.1, -41.3), 48.0, 0.4)
	await _settle(4)
	await _snap("order")
	main.hud._root.visible = true


func _enjoy() -> void:
	await _hut(0.5)
	main.hud._root.visible = false
	var v := _sit("minnow", 3, "enjoying", "tide_skewers", Cookbook.meal("tide_skewers", 3))
	_sit("rolo", 0, "eating", "honey_custard", Cookbook.meal("honey_custard", 3))
	await _settle(16)
	_look(Vector3(9.3, 2.5, -43.0), Vector3(9.5, 2.0, -40.4), 46.0, 0.4)
	await _settle(4)
	cafe.view.burst(cafe.guests.head_of(v), 5)
	await _settle(16)
	await _snap("enjoy")
	main.hud._root.visible = true


func _tables() -> void:
	await _hut(0.45)
	main.hud._root.visible = false
	_company()
	await _settle(24)
	_look(Vector3(7.4, 2.7, -42.6), Vector3(5.7, 2.05, -40.6), 46.0, 0.4)
	await _settle(4)
	await _snap("tables")
	main.hud._root.visible = true


func _boats() -> void:
	await _hut(0.56, 9.0, false)
	main.hud._root.visible = false
	var rec := _rec()
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}]
	var s := cafe.site(at.sign)
	cafe.guests._party(at.sign, rec, s, cafe.guests._free_places(at.sign, s))
	var solo: Dictionary = cafe.guests._new_visit(at.sign, "ida", s.places[6])
	var ways := cafe.ways.of(s, base.pieces[s.places[6].seat], s.layout)
	var boat: Dictionary = cafe.boats.values()[0]
	for way: Dictionary in ways:
		if way.dock.distance_to(boat.way.dock) > 4.0 and signf(way.dock.x) == signf(boat.way.dock.x):
			solo.way = way
			break
	if solo.way.is_empty():
		solo.way = ways[0]
	cafe.guests._go(solo, "rowing", CafeGuests._row(solo.way.sea, solo.way.dock))
	Clock.now += 10.0
	await _settle(30)
	var where: Vector3 = NeighbourPose.read(boat.plan).at
	var side := signf(where.x)
	_look(where + Vector3(side * 3.2, 2.4, 5.2), where + Vector3(-side * 0.6, 1.1, -0.2), 52.0, 0.4)
	await _settle(4)
	await _snap("boats")
	main.hud._root.visible = true


func _live_in(n: int, who: String, job: String, tool: String, xp := 30) -> int:
	var nb := world.neighbours
	var mat: int = at.homes[n].mat
	nb.rooms.index()
	nb._arrive(mat, who, nb.rooms.inspect(base.pieces[mat], true))
	var record: Dictionary = nb.homes[mat]
	record.phase = "seat"
	record.plan = NeighbourPose.still(base.pieces[mat].pos + Vector3(0.4, 0, 0), NeighbourPose.WAIT)
	nb.publish(mat)
	_rec().staff[mat] = {"who": who, "job": job, "tool": tool, "xp": {job: xp}, "owed": 0, "thanked": 0, "since": 1, "worked": 0}
	return mat


## Put somebody at work in a spot, doing one thing.
func _work(home: int, pos: Vector3, look: Vector3, act: String, carry := []) -> void:
	cafe.staff.crew[home] = {"home": home, "place": at.sign, "who": world.neighbours.homes[home].who, "job": _rec().staff[home].job, "step": "x", "t": 0.0, "carry": carry, "visit": 0, "task": {}, "act": act}
	world.neighbours._set_plan(home, NeighbourPose.still(pos, NeighbourPose.WAIT, 0, look))
	cafe.staff._tell(cafe.staff.crew[home])


func _kitchen() -> void:
	await _hut(0.52)
	main.hud._root.visible = false
	base.pieces[at.icebox].data.items = {"crab": 8, "egg": 8, "wood": 5}
	var fig := _live_in(0, "fig", "cook", Cookbook.PREP_PAN)
	var tansy := _live_in(1, "tansy", "serve", CafeData.TRAY)
	_sit("barnaby", 2, "waiting", "crab_cakes")
	_sit("oskar", 4, "waiting", "bake:fish_pie")
	var v := _sit("gus", 7, "waiting", "honey_custard")
	_sit("ida", 1, "waiting", "honey_custard")
	v.cook = "Hazel"
	cafe.guests.publish(v)
	var p: Base.Piece = base.pieces[at.pass_]
	p.data.hot = [{}, {}, {}, {}, {}, {}]
	_put_on_pass("tide_skewers", 3, 2)
	var stove: Base.Piece = base.pieces[at.stove]
	KitchenRules.refuel(stove, "charcoal")
	KitchenRules.add(stove, "pan", "crab", true)
	KitchenRules.add(stove, "pan", "egg", false)
	KitchenRules.add(stove, "pot", "egg", false)
	KitchenRules.add(stove, "pot", "coconut", true)
	base._tell(stove)
	_freeze()
	_work(fig, stove.pos + Vector3(0.15, 0, 1.12), Vector3(-0.1, 0, -1), "fry")
	_work(tansy, Vector3(2.4, 1.3, -46.3), Vector3(-0.3, 0, -1), "carry", [Cookbook.meal("tide_skewers", 3)])
	Clock.now += 2.0
	await _settle(26)
	_look(Vector3(6.0, 3.15, -46.2), Vector3(4.0, 2.2, -48.7), 66.0, 0.5)
	await _settle(4)
	await _snap("kitchen")
	_look(Vector3(4.9, 3.05, -47.2), Vector3(3.7, 2.62, -48.95), 58.0, 0.5)
	await _settle(4)
	await _snap("cards")
	main.hud._root.visible = true
	_freeze(false)


func _help() -> void:
	await _hut(0.42)
	main.hud._root.visible = false
	_company()
	var who := [_live_in(0, "brisk", "serve", CafeData.TRAY), _live_in(1, "dew", "clear", CafeData.CLOTH)]
	_freeze()
	_work(who[0], Vector3(7.9, 1.3, -42.6), Vector3(1, 0, 0.5), "carry", [Cookbook.meal("crab_cakes", 3)])
	_work(who[1], Vector3(6.9, 1.3, -39.5), Vector3(-1, 0, -0.6), "wipe")
	await _settle(26)
	_look(Vector3(10.6, 2.9, -44.4), Vector3(7.4, 1.95, -41.0), 54.0, 0.4)
	await _settle(4)
	await _snap("help")
	main.hud._root.visible = true
	_freeze(false)


func _greeter() -> void:
	await _hut(0.42)
	main.hud._root.visible = false
	var kip := _live_in(0, "kip", "greet", CafeData.BELL)
	_freeze()
	_work(kip, Vector3(3.3, 1.3, -34.6), Vector3(0.7, 0, 0.7), "ring")
	_stand("birdie", Vector3(5.6, 1.3, -35.0), Vector3(-1, 0, 0.1), "walking")
	await _settle(26)
	_look(Vector3(4.6, 2.5, -31.2), Vector3(4.0, 2.0, -35.6), 50.0, 0.4)
	await _settle(4)
	await _snap("greeter")
	main.hud._root.visible = true
	_freeze(false)


func _under() -> void:
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	cafe.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * 9.71
	var f := Fixture.new()
	at = f.reef()
	base.load_state(f.rows)
	await get_tree().physics_frame
	cafe._mind_signs()
	var rec := _rec()
	rec.name = "The Salty Paw"
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "ice_plate", "name": "", "price": 2}, {"dish": "shore_platter", "name": "", "price": 1}, {"dish": "berry_shell", "name": "", "price": 1}]
	rec.hearts = 130.0
	rec.open = true
	rec.wait = 9999.0
	main.hud._root.visible = false
	var y := Pieces.level_y(-3)
	world.me.teleport(Vector3(17.6, y + 0.1, -60.2))
	_put_on_pass("ice_plate", 3, 1)
	_put_on_pass("shore_platter", 3, 1)
	_sit("minnow", 0, "waiting", "shore_platter")
	_sit("juno", 2, "eating", "ice_plate", Cookbook.meal("ice_plate", 3))
	_sit("ida", 4, "waiting", "berry_shell")
	await _settle(30)
	_look(Vector3(15.6, y + 2.05, -61.9), Vector3(22.0, y + 0.75, -58.0), 66.0, 0.6)
	await _settle(4)
	await _snap("under")
	_look(Vector3(8.5, y + 4.4, -48.0), Vector3(19.5, y + 0.6, -59.5), 56.0, 0.0)
	await _settle(4)
	await _snap("under_out")
	main.hud._root.visible = true


# ------------------------------------------------------------------ as a player sees it

func _mine(at_pos: Vector3, to: Vector3) -> void:
	Controls.clean = false
	main.hud._root.visible = true
	world.me.camera.make_current()
	_fill.light_energy = 0.0
	world.me.teleport(at_pos)
	face(to)
	for i in 10:
		await get_tree().process_frame
		face(to)
	await _settle(8)


func _dish_in_paw(item: String) -> void:
	Save.give({item: 1})
	world.me.hold_item(item)


func _serving() -> void:
	await _hut(0.6)
	_company()
	Save.give({Cookbook.meal("crab_cakes", 3): 1, Cookbook.meal("moon_chowder", 3): 1, CafeData.TRAY: 1})
	Save.cafe_tray = [Cookbook.meal("crab_cakes", 3), Cookbook.meal("moon_chowder", 3)]
	world.me.hold_item(CafeData.TRAY)
	await _settle(20)
	var v: Dictionary = cafe.visits.values().filter(func(x: Dictionary) -> bool: return x.who == "barnaby")[0]
	var head := cafe.guests.head_of(v)
	await _mine(head + Vector3(-1.9, -0.95, 0.9), head - Vector3.UP * 0.12)
	await _snap("serving")


func _play_guest() -> void:
	await _hut(0.6)
	_company()
	await _settle(20)
	var v: Dictionary = cafe.visits.values().filter(func(x: Dictionary) -> bool: return x.who == "oskar")[0]
	var head := cafe.guests.head_of(v)
	cafe.guests.hello(v)
	await _mine(head + Vector3(1.2, -0.95, -2.2), head - Vector3.UP * 0.2)
	await _snap("play_guest")


func _play_board() -> void:
	await _hut(0.35)
	_dish_in_paw(Cookbook.meal("garden_soup", 3))
	var p: Base.Piece = base.pieces[at.board]
	await _mine(p.pos + Vector3(0.1, 0.05, 1.45), p.node.to_global(Vector3(0, CafeLooks.LINE_TOP - CafeLooks.LINE_STEP, 0.1)))
	await _snap("play_board")


func _play_pass() -> void:
	await _hut(0.5)
	_company()
	_dish_in_paw("lemon")
	var p: Base.Piece = base.pieces[at.pass_]
	await _mine(p.node.to_global(Vector3(0.0, 0.05, 1.35)), p.node.to_global(CafePass.SPOTS[2]))
	await _snap("play_pass")


func _play_sign() -> void:
	await _hut(0.35)
	var p: Base.Piece = base.pieces[at.sign]
	await _mine(p.pos + Vector3(0.2, 0.05, 1.9), p.node.to_global(CafeLooks.SIGN_FACE))
	await _snap("play_sign")


func _play_till() -> void:
	await _hut(0.5)
	var rec := _rec()
	rec.share = {Cafe.my_key(): 184}
	rec.today = {"day": Clock.day(), "guests": 9, "in": 262, "tips": 41, "wages": 33, "food": 48, "hearts": 31}
	var p: Base.Piece = base.pieces[at.pass_]
	await _mine(p.node.to_global(Vector3(0.6, 0.05, 1.35)), p.node.to_global(CafePass.TILL))
	await _snap("play_till")
	rec.book = {"pip": [4, 5], "gus": [2, 4], "ida": [1, 3]}
	await _mine(p.node.to_global(Vector3(0.6, 0.05, 1.15)), p.node.to_global(CafePass.BOOK))
	await _snap("play_book")


func _play_hire() -> void:
	await _hut(0.35)
	var nb := world.neighbours
	var mat: int = at.homes[0].mat
	nb.rooms.index()
	nb._arrive(mat, "fig", nb.rooms.inspect(base.pieces[mat], true))
	nb.homes[mat].phase = "seat"
	nb.homes[mat].plan = NeighbourPose.still(Vector3(-0.6, 1.3, -40.0), NeighbourPose.WAIT, 0, Vector3(0, 0, 1))
	nb.publish(mat)
	_dish_in_paw(Cookbook.PREP_PAN)
	await _settle(10)
	await _mine(Vector3(-0.4, 1.35, -37.9), Vector3(-0.6, 2.05, -40.0))
	await _snap("play_hire")


## The first five minutes on the beach: the sign asks, the hammer has it ready, and somebody comes.
func _first() -> void:
	await _hut(0.32)
	var mid := Vector3(9, 0, -22)
	for ring in 90:
		var spot := Vector3(9, 0, -22) + Vector3(ring * 0.25, 0, 0).rotated(Vector3.UP, ring * 0.9)
		var y := world.terrain.height(spot.x, spot.z)
		var flat := y > 0.6
		for x: float in [-3.5, 0.0, 3.5]:
			for z: float in [-3.5, 0.0, 3.5]:
				flat = flat and absf(world.terrain.height(spot.x + x, spot.z + z) - y) < 0.6
		if flat:
			mid = spot
			break
	var down := func(x: float, z: float) -> Vector3: return Vector3(mid.x + x, world.terrain.height(mid.x + x, mid.z + z), mid.z + z)
	cafe.reset()
	var f := Fixture.new()
	at = {"sign": f.prop("cafe_sign", down.call(-2.0, -1.6))}
	base.load_state(f.rows)
	await _settle(6)
	Save.tools = ["rod", "hammer"]
	Save.give({"plank": 12, "wood": 6, "stone": 8})
	world.me.hold("hammer")
	world.me.hands.builder.choose("cafe_sign")
	cafe._guided.clear()
	await _mine(down.call(-0.9, 3.0), down.call(-0.6, 0.3))
	await _settle(16)
	cafe._lead("Put a table next to the sign", "table")
	await _settle(4)
	await _snap("first_table", true)
	f.prop("table", down.call(0.2, 0.6))
	f.prop("stool", down.call(0.0, 1.62))
	f.prop("campfire", down.call(3.0, 0.2))
	base.load_state(f.rows)
	await _settle(6)
	var rec := _rec()
	rec.menu = [{"dish": "grilled_fish", "name": "", "price": 1}]
	rec.open = true
	rec.wait = 9999.0
	cafe.tell(at.sign)
	var v := _sit("pip", 0, "waiting", "grilled_fish")
	_dish_in_paw("grilled_fish")
	await _settle(16)
	var head := cafe.guests.head_of(v)
	await _mine(down.call(1.7, 3.0), head - Vector3.UP * 0.12)
	await _snap("first_guest")
	main.hud._root.visible = false
	_look(down.call(4.6, 5.4) + Vector3.UP * 2.3, down.call(-0.2, 0.0) + Vector3.UP * 0.7, 52.0, 0.3)
	await _settle(6)
	await _snap("first_beach")
	main.hud._root.visible = true


func _dishes() -> void:
	await _hut(0.4)
	_freeze()
	main.hud._root.visible = false
	var root := Node3D.new()
	root.position = Vector3(30, 40, -60)
	world.add_child(root)
	var i := 0
	for dish: String in ["shore_platter", "harbour_skewers", "bread_bowl", "ice_plate", "berry_shell"]:
		var m := MeshInstance3D.new()
		m.mesh = DishLooks.mesh(dish)
		m.material_override = Scenery.material()
		m.position = Vector3((i % 3) * 1.1 + (0.55 if i > 2 else 0.0), 0, (i / 3) * 0.95)
		root.add_child(m)
		i += 1
	_look(root.position + Vector3(1.1, 1.95, 2.6), root.position + Vector3(1.1, 0.0, 0.45), 48.0, 0.0)
	await _settle()
	await _snap("dishes")
	root.queue_free()
	_freeze(false)


func _ideas() -> void:
	await _hut(0.4)
	Net.set_rule("free_ideas", false)
	Ideas.grant("kitchen_craft")
	Save.money = 400
	Controls.clean = false
	main.hud.panels._ideas_tab = "Ideas"
	main.hud.panels.open_idea("cafe")
	await _settle(20)
	await _snap("ideas")
	main.hud.panels.close()
	Net.set_rule("free_ideas", true)
	main.hud.panels.open("cafe_name", at.sign)
	await _settle(12)
	await _snap("name")
	main.hud.panels.close()


## The long stove on a busy day, with two people cooking.
func _range() -> void:
	await _hut(0.5)
	main.hud._root.visible = false
	base._remove(at.stove)
	base._add(9000, "long_stove", Vector3i.ZERO, 0, Vector3(3.4, 1.3, -48.4), 0.0, {}, false)
	at.stove = 9000
	await _settle(4)
	var stove: Base.Piece = base.pieces[9000]
	KitchenRules.refuel(stove, "charcoal")
	for row: Array in [["pan", ["crab", "egg"]], ["pan2", ["shrimp", "tomato"]], ["pot", ["egg", "honey", "coconut"]], ["pot2", ["pea", "carrot"]]]:
		for id: String in row[1]:
			KitchenRules.add(stove, row[0], id, true)
	base._tell(stove)
	base.pieces[at.pass_].data.hot = []
	base._tell(base.pieces[at.pass_])
	for row: Array in [["barnaby", 2, "crab_cakes"], ["oskar", 4, "tide_skewers"], ["gus", 7, "honey_custard"], ["ida", 1, "moon_chowder"], ["tilly", 6, "honey_custard"]]:
		_sit(row[0], row[1], "waiting", row[2])
	var fig := _live_in(0, "fig", "cook", Cookbook.PREP_PAN)
	var mica := _live_in(1, "mica", "cook", Cookbook.PREP_PAN)
	_freeze()
	_work(fig, stove.pos + Vector3(-0.98, 0, 1.12), Vector3(0.1, 0, -1), "fry")
	_work(mica, stove.pos + Vector3(1.0, 0, 1.12), Vector3(-0.1, 0, -1), "stir")
	Clock.now += 3.0
	await _settle(26)
	_look(Vector3(6.6, 3.1, -45.5), Vector3(3.6, 2.15, -48.6), 58.0, 0.5)
	await _settle(4)
	await _snap("range")
	main.hud._root.visible = true
	_freeze(false)
