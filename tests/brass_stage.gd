extends Bot
## Pictures of things made by hand at the lathe and the router, and of the claw machine:
## gpurun2.sh godot --path . --display-driver wayland ... res://tests/brass_stage.tscn -- --out=/folder [--only=things,claw]

const Fixture := preload("res://tests/neighbour_fixture.gd")
const AT := Vector3(6.6, 1.3, -37.2)

var _out := ""
var _only: PackedStringArray = []
var _cam := Camera3D.new()
var ids := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",", false)
	if _out.is_empty():
		get_tree().quit(1)
		return
	seed(41)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.tips = false
	Settings.now.pixels = 0
	Settings.now.shadows = 2
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().msaa_3d = Viewport.MSAA_4X
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true, "free_building": true}
	Save.player_name = "Hazel"
	Save.look_of_me = Wardrobe.of_animal("otter")
	Net.play_solo()
	world.lurker.set_physics_process(false)
	world.add_child(_cam)
	for scene: String in ["things", "toys", "lathe", "router", "page", "claw", "play", "visitor", "night", "counter", "small", "ideas", "eyes"]:
		if _only.is_empty() or scene in _only:
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _snap(name_: String) -> void:
	main.hud._note_left = 0.0
	for frame in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name_ + ".png"))
	print("PICTURE ", name_)


func _look(from: Vector3, to: Vector3, fov := 45.0) -> void:
	_cam.make_current()
	_cam.position = from
	_cam.look_at(to)
	_cam.fov = fov
	_cam.reset_physics_interpolation()
	main.hud._root.hide()
	me().visible = true


func _own_eyes(at: Vector3, to: Vector3) -> void:
	main.hud._root.show()
	me().camera.make_current()
	me().teleport(at)
	face(to)
	await wait(0.3)
	face(to)
	await wait(0.2)


func _p(key: String) -> Base.Piece:
	return world.base.pieces.get(ids[key])


func _deck(part := 0.3, extra := {}) -> void:
	world.print_shop.reset()
	world.claw.reset()
	var f := Fixture.new()
	for z in range(-16, -10):
		for x in [1, 2, 3, 4]:
			f.put("floor", Vector3i(x, 0, z))
	ids.counter = f.prop(PrintData.COUNTER, AT, 0.0, extra.get("counter", {}))
	ids.lathe = f.prop("lathe", Vector3(4.4, 1.3, -33.2), PI, extra.get("lathe", {}))
	ids.router = f.prop("cnc", Vector3(8.0, 1.3, -32.9), PI, extra.get("router", {}))
	ids.claw = f.prop(ClawData.KIND, Vector3(10.6, 1.3, -38.4), PI, extra.get("claw", {}))
	ids.jar = f.prop("granny_jar", Vector3(10.6, 1.3, -34.6), 0.0, {"sparks": 3000.0})
	for row: Array in extra.get("more", []):
		f.prop(row[0], row[1], row[2], row[3])
	Clock.now = Clock.DAY * (6.0 + part)
	world.base.load_state(f.rows)
	world.neighbours.rooms.index()
	world.neighbours.layout_changed()
	world.base.kitchen.send_to(1)
	me().teleport(Vector3(2.5, 1.5, -44.0))
	await wait(1.8)


func _fill(n := 14) -> Dictionary:
	var list: Array = []
	var items := ["print:duck:3:sunflower", "made:top:3:poppy", "print:octopus:2:bluebell", "made:bell:3:plain", "print:tugboat:2:poppy", "made:rocker:3:sunflower", "print:snail:3:tulip", "print:star:2:lavender", "made:pawn:2:plain",
		"print:mushroom:3:poppy", "made:box:3:bluebell", "print:duck:1:plain", "print:whale:3:bluebell+daisy", "made:eggcup:3:tulip"]
	for i in ClawData.MOST:
		list.append({"item": items[i], "by": "", "r": sin(i * 2.2) * 0.6} if i < n else {})
	return {"slots": list}


# ------------------------------------------------------------------ the things

func _things() -> void:
	var more: Array = []
	var i := 0
	for model: String in BrassData.THINGS:
		for c: String in ["plain"] if BrassData.metal(model) else ["plain", ["poppy", "bluebell", "sunflower", "tulip"][i % 4]]:
			more.append([PrintLooks.KIND, Vector3(3.4 + 0.5 * (i % 9), 1.3, -42.0 + 0.6 * (i / 9)), 0.0, {"item": PrintData.id(model, 3, [c])}])
			i += 1
	await _deck(0.3, {"more": more})
	_look(Vector3(5.4, 2.7, -38.7), Vector3(5.4, 1.35, -41.7), 48.0)
	await wait(0.5)
	await _snap("things")
	_look(Vector3(4.2, 1.9, -39.9), Vector3(4.2, 1.42, -41.7), 48.0)
	await _snap("things_left")
	_look(Vector3(6.4, 1.9, -39.9), Vector3(6.4, 1.42, -41.7), 48.0)
	await _snap("things_right")
	_look(Vector3(5.4, 1.9, -44.4), Vector3(5.4, 1.4, -41.7), 48.0)
	await _snap("things_back")


func _toys() -> void:
	var more: Array = []
	for i in 5:
		more.append([PrintLooks.KIND, Vector3(4.2 + 0.55 * i, 1.3, -42.0), 0.0, {"item": ["made:top:3:poppy", "made:bell:3:plain", "made:rocker:3:sunflower", "made:holder:3:plain", "made:box:3:bluebell"][i]}])
	await _deck(0.3, {"more": more})
	me().teleport(Vector3(5.2, 1.5, -40.6))
	_look(Vector3(5.3, 1.95, -40.0), Vector3(5.3, 1.45, -41.9), 52.0)
	me().visible = false
	await wait(0.4)
	for p: Base.Piece in world.base.pieces.values():
		if p.kind == PrintLooks.KIND:
			world.base.ask(p.id, "made_play")
			await wait(0.15)
	await _snap("toys_now")
	await wait(1.5)
	await _snap("toys_later")
	await wait(8.0)
	await _snap("toys_top")


# ------------------------------------------------------------------ by hand

func _lathe() -> void:
	await _deck()
	var p := _p("lathe")
	Save.give({"plank": 5, "copper": 5})
	me().pick(0)
	await _own_eyes(p.node.to_global(Vector3(-0.05, 0.05, 1.25)), p.node.to_global(Vector3(-0.1, 1.0, 0)))
	await _snap("lathe_before")
	BrassWork.start(p, "pawn", ["plain"])
	world.base._tell(p)
	await wait(0.6)
	await _snap("lathe_start")
	press("reel")
	await wait(0.1)
	for shot in 3:
		var t := Clock.now
		while BrassWork.step(p) == "turn" and Clock.now - t < 2.9:
			var j := BrassWork.job(p)
			var run := float(world.benches.view._rows[p.id].get("run", 0.0))
			world.benches.hands.value = BrassWork.want(j.model, run / BrassWork.TURN) + (0.20 * sin(Clock.now * 2.0) if shot == 1 else 0.0)
			await get_tree().physics_frame
		await _snap("lathe_%d" % shot)
	while BrassWork.step(p) == "turn":
		await get_tree().physics_frame
	press("reel", false)
	await wait(1.0)
	await _snap("lathe_done")


func _router() -> void:
	await _deck()
	var p := _p("router")
	me().pick(0)
	BrassWork.start(p, "rocker", ["sunflower"])
	world.base._tell(p)
	await _own_eyes(p.node.to_global(Vector3(0, 0.05, 1.35)), p.node.to_global(Vector3(0, 0.92, 0)))
	await wait(0.6)
	await _snap("router_start")
	for i in 2:
		press("reel")
		await until(func() -> bool: return world.benches.hands.value > 0.5 and world.benches.hands.busy(), 3.0)
		await _snap("router_clamp%d" % i)
		await until(func() -> bool: return world.benches.hands.value > BrassWork.SNUG - 0.02, 3.0)
		press("reel", false)
		await wait(0.5)
	await wait(4.0)
	await _snap("router_carve")
	p.data.made.done = 0.97
	await until(func() -> bool: return BrassWork.step(p) == "dust", 20.0)
	await wait(1.5)
	await _snap("router_dust")
	press("reel")
	await wait(0.2)
	for i in 40:
		world.benches.hands.brush = Vector2(-0.28 + 0.56 * (i % 20) / 19.0, -0.05 if i < 20 else 0.10)
		await wait(0.03)
	await _snap("router_brush")
	for row in 5:
		for i in 20:
			world.benches.hands.brush = Vector2(-0.3 + 0.6 * i / 19.0, -0.18 + 0.09 * row)
			await wait(0.05)
			if BrassWork.step(p) != "dust":
				break
	press("reel", false)
	await wait(1.2)
	await _snap("router_done")


func _page() -> void:
	await _deck()
	Save.give({"plank": 5, "copper": 5, "poppy": 3})
	await _own_eyes(_p("lathe").node.to_global(Vector3(0, 0.05, 1.3)), _p("lathe").node.to_global(Vector3(0, 1, 0)))
	for key: String in ["lathe", "router"]:
		main.hud.panels.open(BrassPage.KIND, ids[key])
		await wait(0.6)
		await _snap("page_" + key)
		main.hud.panels.close()


# ------------------------------------------------------------------ the claw

func _claw() -> void:
	await _deck(0.3, {"claw": _fill()})
	var n := _p("claw").node
	_look(n.to_global(Vector3(0.9, 1.5, 2.6)), n.to_global(Vector3(0, 0.95, 0)), 42.0)
	await wait(1.0)
	await _snap("claw")
	_look(n.to_global(Vector3(0.0, 1.35, 1.9)), n.to_global(Vector3(0, 0.95, 0)), 42.0)
	await _snap("claw_front")
	_look(n.to_global(Vector3(-2.2, 1.6, -1.8)), n.to_global(Vector3(0, 0.95, 0)), 42.0)
	await _snap("claw_back")


func _play() -> void:
	await _deck(0.3, {"claw": _fill()})
	var p := _p("claw")
	me().pick(0)
	world.claw._rng.seed = 5
	await _own_eyes(p.node.to_global(Vector3(0.1, 0.05, 1.35)), p.node.to_global(Vector3(0, 0.95, 0)))
	await wait(0.5)
	await _snap("play_before")
	press("reel")
	await wait(0.2)
	world.claw.hands.aim = ClawData.spot(7)
	await wait(0.6)
	await _snap("play_steer")
	await wait(1.6)
	p.data["misses"] = {Cafe.my_key(): 9}
	press("reel", false)
	for i in 5:
		await wait([0.8, 0.9, 1.2, 1.3, 0.5][i])
		await _snap("play_%d" % i)
	await wait(1.0)
	await _snap("play_won")


func _visitor() -> void:
	await _deck(0.3, {"claw": _fill()})
	var p := _p("claw")
	me().teleport(Vector3(6.0, 1.5, -41.0))
	for who: String in ["fern", "pip", "cosmo"]:
		if world.print_shop._set_out(p, "claw", who, 0):
			break
	_look(p.node.to_global(Vector3(-2.1, 1.35, 0.75)), p.node.to_global(Vector3(0.1, 0.95, 0.45)), 52.0)
	me().visible = false
	await until(func() -> bool: return not ClawData.play(p).is_empty(), 80.0)
	await wait(2.0)
	await _snap("visitor_steer")
	await wait(2.4)
	await _snap("visitor_hope")
	await until(func() -> bool: return ClawData.play(p).is_empty(), 20.0)
	await wait(0.7)
	await _snap("visitor_after")
	p.data.slots = ClawData.slots(p)
	for v: Dictionary in world.print_shop.visits.values():
		v["missed"] = 9
		v["goes"] = 2
	await until(func() -> bool: return world.print_shop.visits.values().any(func(v: Dictionary) -> bool: return not String(v.got).is_empty()), 40.0)
	await wait(2.0)
	await _snap("visitor_won")


func _night() -> void:
	await _deck(0.8, {"claw": _fill(), "more": [[PrintLooks.KIND, Vector3(8.6, 1.3, -40.4), 0.0, {"item": "made:holder:3:plain", "on": true}]]})
	var n := _p("claw").node
	_look(n.to_global(Vector3(1.2, 1.5, 3.2)), n.to_global(Vector3(0.2, 0.9, 0)), 46.0)
	await wait(1.0)
	await _snap("night_claw")


func _counter() -> void:
	var shelf: Array = []
	for item: String in ["made:pawn:3:plain", "made:bell:2:plain", "print:duck:3:poppy", "made:rocker:3:sunflower", "made:top:3:bluebell", "made:number:2:plain", "made:fishsign:3:poppy", "made:bowl:1:plain"]:
		shelf.append({"item": item, "by": "", "name": ""})
	var slips: Array = []
	for i in 3:
		slips.append({"id": 50 + i, "who": ["fern", "pip", "cosmo"][i], "model": ["box", "holder", "eggcup"][i], "colors": [["bluebell"], ["plain"], ["tulip"]][i], "day": 7, "back": Clock.DAY * 99.0})
	await _deck(0.3, {"counter": {"shelf": shelf, "slips": slips}})
	_look(AT + Vector3(0.3, 1.9, 2.3), AT + Vector3(0.1, 1.2, 0), 50.0)
	await wait(0.6)
	await _snap("counter")
	await _own_eyes(AT + Vector3(0, 0.1, 1.5), AT + Vector3(0, 0.9, 0))
	main.hud.panels.open(PrintShopPage.KIND, ids.counter)
	await wait(0.6)
	await _snap("counter_page")
	main.hud.panels.close()


## The windows on the smallest screen with the biggest letters.
func _small() -> void:
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.ui_size = 1.15
	Settings.changed.emit("ui_size")
	await _page()
	await wait(0.2)
	Settings.now.ui_size = 1.0
	Settings.changed.emit("ui_size")


func _ideas() -> void:
	await _deck()
	Net.set_rule("free_ideas", false)
	Net.set_rule("free_building", false)
	Ideas.bought = {"cafe": true, "print_shop": true, "first_sparks": true, "hired_hands": true}
	Save.money = 5000
	main.hud._root.show()
	me().camera.make_current()
	main.hud.panels.open("ideas")
	await wait(0.6)
	var scroll: ScrollContainer = main.hud.panels._scroll
	if scroll != null:
		scroll.scroll_vertical = 100000
	await wait(0.4)
	await _snap("ideas")
	main.hud.panels.close()


## What a friend sees of somebody at the lathe and at the claw.
func _eyes() -> void:
	await _deck(0.3, {"claw": _fill()})
	var p := _p("claw")
	await _own_eyes(p.node.to_global(Vector3(0.1, 0.05, 1.3)), p.node.to_global(Vector3(0, 1.0, 0)))
	_look(p.node.to_global(Vector3(2.0, 1.7, 1.7)), p.node.to_global(Vector3(0, 0.9, 0.4)), 50.0)
	await wait(0.5)
	await _snap("eyes_claw")
