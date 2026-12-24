extends Bot
## Pictures of the ice cream counter and of the dinner show: tools/shots.sh /folder scoop[:beach,treats]

var _out := ""
var _only: PackedStringArray = []
var _cam := Camera3D.new()
var _fill := OmniLight3D.new()
var base: Base
var scoop: Scoop
var bar: Base.Piece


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
	Save.look_of_me = Wardrobe.of_animal("otter")
	Net.play_solo()
	base = world.base
	scoop = world.scoop
	world.lurker.set_physics_process(false)
	world.add_child(_cam)
	_cam.far = 610.0
	_fill.omni_range = 7.0
	_fill.light_color = Color("ffe1bc")
	_fill.light_energy = 0.0
	world.add_child(_fill)
	Controls.clean = false
	for scene: String in _scenes():
		if _only.is_empty() or scene in _only:
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _scenes() -> Array:
	return ["counter", "inside", "treats", "rings", "swim", "queue", "lick", "winter", "pier", "rabbit", "friends", "give", "wood",
		"play_press", "play_tub", "play_serve", "play_paw", "play_want", "ideas",
		"show_piece", "show_closed", "show_one", "show_band", "show_clap", "show_faces", "show_mine", "show_look", "show_act", "show_beach"]


func _snap(name_: String) -> void:
	main.hud._note_left = 0.0
	world.me.visible = main.hud._root.visible
	for frame in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_webp(_out.path_join(name_ + ".webp"), true, 0.91)
	image.save_png(_out.path_join(name_ + ".png"))
	print("PICTURE ", name_)


func _look(from: Vector3, to: Vector3, fov := 45.0, fill := 0.0) -> void:
	_cam.make_current()
	_cam.position = from
	_cam.look_at(to)
	_cam.fov = fov
	_cam.reset_physics_interpolation()
	_fill.position = from.lerp(to, 0.4) + Vector3.UP * 0.3
	_fill.light_energy = fill


func _settle(frames := 14) -> void:
	for i in frames:
		await get_tree().process_frame


func _freeze(on := true) -> void:
	scoop.set_physics_process(not on)
	world.clock.set_process(not on)


## Full jar, two tubs, at a good time of day. `fill` says what's in it.
func _beach(part := 0.25, day := 8.0, at := Vector3(6.0, 0.0, -21.0), yaw := PI, press := ["cherry", 2, 4], tubs := [["coconut", 5], ["honey", 4]], more: Array = []) -> void:
	scoop.reset()
	world.neighbours.reset()
	Controls.clean = false
	_freeze(false)
	Clock.now = Clock.DAY * (day + part)
	if at.y == 0.0:
		at.y = world.terrain.height(at.x, at.z)
	var data := {"press": {"fruit": press[0], "whole": press[1], "glasses": press[2]}, "tubs": [{"id": tubs[0][0], "n": tubs[0][1]}, {"id": tubs[1][0], "n": tubs[1][1]}]}
	var rows: Array = [[1, ScoopData.BAR, Vector3i.ZERO, 0, at, yaw, data]]
	rows.append_array(more)
	base.load_state(rows)
	base.kitchen.send_to(1)
	bar = base.pieces[1]
	main.hud._root.hide()
	me().teleport(bar.pos + Vector3(-14, 1.0, 6))
	await _settle(24)


func _p(x: float, y: float, z: float) -> Vector3:
	return bar.node.to_global(Vector3(x, y, z))


## Somebody already in the queue.
func _wait_here(i: int, who: String, want: String, got := "", since := 0.0) -> Dictionary:
	var w := scoop.way(bar)
	scoop._serial += 1
	var plan := NeighbourPose.still(w.spots[i], NeighbourPose.WAIT, 0, w.heads[i])
	plan.start = float(plan.start) - 40.0 / Clock.DAY
	plan["wet"] = Vector2(-2, -1)
	plan["hop"] = Vector2(-2, -1)
	var v := {"id": scoop._serial, "bar": bar.id, "who": who, "phase": "queue", "plan": plan, "want": want, "got": got, "at": Clock.now - since, "spot": i, "wide": 0.0, "t": 9.0, "wait": 5.0, "said": 0.0}
	scoop.swimmers[v.id] = v
	scoop._publish(v)
	scoop.view._wet_until[v.id] = Clock.now + 9.0
	return v


func _own_eyes(from: Vector3, to: Vector3) -> void:
	Controls.clean = false
	main.hud._root.show()
	UiKit.clear(main.hud._feed)
	me().visible = true
	me().camera.make_current()
	var ground := world.terrain.height(from.x, from.z)
	if from.y < ground:
		from.y = ground + 0.05                  # the beach slopes
	me().teleport(from)
	await get_tree().physics_frame
	face(to)
	await _settle(10)
	face(to)
	await _settle(8)


func _hold(item: String) -> void:
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	Save.give({item: 2})
	me().hold_item(item)
	await _settle(4)


# ------------------------------------------------------------------ the counter itself

func _counter() -> void:
	await _beach(0.24)
	_look(_p(2.6, 2.1, 4.0), _p(0, 1.15, 0), 42.0)
	await _settle(20)
	await _snap("counter_front")
	_look(_p(-2.4, 2.2, -3.6), _p(0, 1.15, 0), 42.0)
	await _settle(10)
	await _snap("counter_back")


func _inside() -> void:
	await _beach(0.24)
	_look(_p(0.0, 1.95, -1.7), _p(0, 0.92, -0.1), 58.0)
	await _settle(12)
	await _snap("inside_back")
	_look(_p(-1.75, 1.65, -0.35), _p(-0.5, 1.2, 0.05), 45.0)
	await _settle(12)
	await _snap("inside_press")
	scoop.view._pulled[bar.id] = Clock.now - 0.22
	_freeze()
	await _settle(3)
	scoop.view._pulled[bar.id] = Clock.now - 0.22
	await _snap("inside_press_down")


## Every kind of treat in a row on a plank.
func _treats() -> void:
	await _beach(0.24)
	var root := Node3D.new()
	world.add_child(root)
	var list := ["cone_coconut", "cone_cherry", "cone_apple.lemon", "cone_honey.chocolate", "cone_kettle_mint.cherry", "cone_chocolate.kettle_mint", "juice_cherry", "juice_lemon", "juice_apple", "juice_tomato", "juice_carrot", "juice_sea_grapes", "juice_coconut", "warm_cherry", "warm_apple"]
	for i in list.size():
		var m := MeshInstance3D.new()
		m.mesh = ScoopLooks.treat(list[i])
		m.material_override = Scenery.material()
		m.scale = Vector3.ONE * 0.5
		m.position = bar.pos + Vector3(-2.2 + (i % 8) * 0.62, 4.6 - 0.95 * (i / 8), 0)
		root.add_child(m)
	_look(bar.pos + Vector3(0, 4.35, -4.4), bar.pos + Vector3(0, 4.1, 0), 50.0)
	await _settle(8)
	await _snap("treats")
	root.queue_free()


func _rings() -> void:
	await _beach(0.24)
	_freeze()
	var w := scoop.way(bar)
	var names := ScoopPeople.SWIMMERS.keys()
	for half in 2:
		for i in 7:
			var v := _wait_here(0, names[half * 7 + i], "")
			v.plan.points = PackedVector3Array([bar.pos + Vector3(-4.6 + i * 1.5, 0.0, -4.4)])
			v.plan.points[0].y = world.terrain.height(v.plan.points[0].x, v.plan.points[0].z)
			v.plan.face = Vector3(0, 0, -1)
			scoop._publish(v)
		_look(bar.pos + Vector3(0, 1.0, -11.5), bar.pos + Vector3(0, 0.0, -4.4), 46.0)
		await _settle(30)
		await _snap("rings_%d" % half)
		for v: Dictionary in scoop.swimmers.values():
			scoop._drop(v)
	if w.spots.is_empty():
		print("no way")


# ------------------------------------------------------------------ people

func _busy() -> void:
	_wait_here(0, "hob", "cone_coconut.honey")
	_wait_here(1, "dot", "juice_cherry")
	_wait_here(2, "lotte", "cone_honey")
	_wait_here(3, "otis", "juice_cherry")


func _queue() -> void:
	await _beach(0.24)
	_freeze()
	_busy()
	_look(_p(4.6, 2.3, 4.6), _p(0.2, 0.75, 1.9), 48.0)
	await _settle(30)
	await _snap("queue")
	_look(_p(-2.6, 1.5, 5.4), _p(0.1, 0.7, 2.6), 48.0)
	await _settle(10)
	await _snap("queue_low")


func _swim() -> void:
	await _beach(0.24)
	_freeze()
	_wait_here(0, "hob", "cone_coconut.honey")
	var w := scoop.way(bar)
	var ways := [["dot", 1, 0.0, 6.0], ["lotte", 2, 0.9, 8.5], ["otis", 3, -1.0, 11.0], ["gil", 4, 0.4, 13.3]]
	for row: Array in ways:
		scoop._serial += 1
		var trail := w.way_in(row[1], row[2])
		var plan := Scoop._plan(trail, w.heads[row[1]])
		plan.start = float(plan.start) - float(row[3]) / Clock.DAY
		var v := {"id": scoop._serial, "bar": bar.id, "who": row[0], "phase": "coming", "plan": plan, "want": "", "got": "", "at": 0.0, "spot": row[1], "wide": row[2], "t": 0.0, "wait": 0.0, "said": 0.0}
		scoop.swimmers[v.id] = v
		scoop._publish(v)
	_look(_p(3.8, 1.5, 6.6), _p(-0.6, -0.9, 12.5), 50.0)
	await _settle(40)
	await _snap("swim")


func _lick() -> void:
	await _beach(0.24)
	_freeze()
	var who := [["dot", "cone_cherry.honey"], ["hob", "cone_coconut"], ["lotte", "juice_cherry"], ["gil", "cone_chocolate.kettle_mint"], ["pom", "juice_lemon"], ["mabel", "cone_lemon"]]
	for i in who.size():
		var v := _wait_here(0, who[i][0], "", who[i][1], 2.6 + 0.35 * i)
		v.phase = "going"
		v.plan.points = PackedVector3Array([bar.pos + Vector3(-3.6 + i * 1.45, 0.0, -4.6)])
		v.plan.points[0].y = world.terrain.height(v.plan.points[0].x, v.plan.points[0].z)
		v.plan.face = Vector3(0.0, 0, -1)
		scoop._publish(v)
	_look(bar.pos + Vector3(0.4, 0.75, -10.5), bar.pos + Vector3(0.0, -0.10, -4.6), 44.0)
	await _settle(30)
	await _snap("lick_front")
	_look(bar.pos + Vector3(-7.2, 0.9, -6.4), bar.pos + Vector3(-1.6, 0.0, -4.6), 40.0)
	await _settle(10)
	await _snap("lick_side")


func _winter() -> void:
	await _beach(0.24, 24.0, Vector3(6.0, 0.0, -21.0), PI, ["apple", 1, 3], [["honey", 4], ["chocolate", 5]])
	_freeze()
	_wait_here(0, "wilma", "warm_apple")
	_look(_p(2.9, 1.9, -2.6), _p(0, 1.05, 0.3), 48.0)
	await _settle(30)
	await _snap("winter")


func _pier() -> void:
	await _beach(0.24, 8.0, Vector3(0.0, 1.3, -40.0), PI, ["lemon", 1, 4], [["cherry", 5], ["kettle_mint", 4]])
	_freeze()
	_wait_here(0, "bram", "cone_kettle_mint.cherry")
	_wait_here(1, "suki", "juice_lemon")
	var w := scoop.way(bar)
	scoop._serial += 1
	var trail := w.way_in(2, 0.0)
	var plan := Scoop._plan(trail, w.heads[2])
	plan.start = float(plan.start) - (float(trail.hop.x) + 0.30) / Clock.DAY
	var v := {"id": scoop._serial, "bar": bar.id, "who": "bix", "phase": "coming", "plan": plan, "want": "", "got": "", "at": 0.0, "spot": 2, "wide": 0.0, "t": 0.0, "wait": 0.0, "said": 0.0}
	scoop.swimmers[v.id] = v
	scoop._publish(v)
	_look(Vector3(6.8, 3.4, -47.5), Vector3(0.0, 1.6, -42.2), 48.0)
	await _settle(24)
	await _snap("pier")


func _rabbit() -> void:
	await _beach(0.24)
	_freeze()
	_wait_here(0, "lotte", "cone_honey")
	_wait_here(1, "bix", "juice_cherry")
	_look(_p(1.9, 1.35, 1.1), _p(0, 1.25, 1.5), 60.0)
	await _settle(30)
	await _snap("rabbit")


## Two friends at work: ears and hats under the awning, a cone and a glass in their paws.
func _friends() -> void:
	await _beach(0.24)
	Controls.clean = true
	_freeze()
	_busy()
	var who := [[2, "rabbit", {"top": ["overalls", 11]}, Vector3(-1.02, 0, -1.05), "cone_cherry.honey"], [3, "sheep", {"hat": ["straw_hat", 10]}, Vector3(1.05, 0, -1.0), "juice_cherry"], [4, "dragon", {"top": ["cafe_apron", 14]}, Vector3(-1.62, 0, 0.25), "cherry"]]
	for row: Array in who:
		var look := Wardrobe.of_animal(row[1])
		look.wear = row[2]
		look = Wardrobe.tidy(look)
		Net.roster[row[0]] = {"name": "Moss", "color": look.fur, "look": {"character": look, "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
		Net.people[row[0]] = {"token": str(row[0]).sha256_text()}
		Net.roster_changed.emit()
		var p: Player = world.players[row[0]]
		p._critter.dress(look)
		p.held = "item"
		p.held_item = row[4]
		var at := bar.node.to_global(row[3])
		at.y = world.terrain.height(at.x, at.z)
		p.global_position = at
		p.net_position = at
		var to := bar.pos - at
		p.yaw = atan2(-to.x, -to.z)
		p.rotation.y = p.yaw
		p.pitch = -0.15
	_look(_p(-2.6, 2.0, -3.6), _p(0.0, 1.05, -0.1), 50.0)
	await _settle(30)
	await _snap("friends")
	_look(_p(3.4, 1.7, -2.6), _p(0.1, 1.05, -0.3), 46.0)
	await _settle(8)
	await _snap("friends_side")
	_nobody()


## A neighbour by her door with a cone somebody brought.
func _give() -> void:
	var f := preload("res://tests/neighbour_fixture.gd").new()
	f.next = 2
	var home: Dictionary = f.room(Vector3i(-2, 0, -14), 0)
	await _beach(0.30, 8.0, Vector3(6.0, 0.0, -21.0), PI, ["cherry", 1, 3], [["coconut", 4], ["honey", 4]], f.rows)
	var nb := world.neighbours
	nb.rooms.index()
	nb._arrive(home.mat, "fig", nb.rooms.inspect(base.pieces[home.mat], true))
	nb.homes[home.mat].phase = "seat"
	nb.homes[home.mat].plan = NeighbourPose.still(base.pieces[home.mat].pos + Vector3(0.5, 0, 0), NeighbourPose.WAIT, 0, Vector3(1, 0, 0.4))
	nb.publish(home.mat)
	nb.set_physics_process(false)
	_freeze()
	await _settle(20)
	scoop.view.took(home.mat, "cone_cherry.honey", "Thanks. I'll hold it out of the wind.")
	scoop.view._given[home.mat].at = Clock.now - 2.6
	var at: Vector3 = nb.homes[home.mat].plan.points[0]
	_look(at + Vector3(2.6, 1.0, 1.7), at + Vector3(0, 0.85, 0), 44.0)
	await _settle(16)
	await _snap("give")
	nb.set_physics_process(true)


## On a deck over the water in the evening, beside a hut with a roof.
func _wood() -> void:
	var rows: Array = []
	var id := 2
	for x in range(3, 7):
		for z in range(-16, -12):
			rows.append([id, "floor", Vector3i(x, 0, z), 0, Vector3.ZERO, 0.0, {}])
			id += 1
	for row: Array in [["wall", Vector3i(3, 0, -16), 3], ["window", Vector3i(4, 0, -16), 3], ["wall", Vector3i(3, 0, -16), 2], ["roof", Vector3i(3, 1, -16), 0], ["roof", Vector3i(4, 1, -16), 0], ["rail", Vector3i(6, 0, -16), 0], ["rail", Vector3i(6, 0, -15), 0]]:
		rows.append([id, row[0], row[1], row[2], Vector3.ZERO, 0.0, {}])
		id += 1
	await _beach(0.60, 8.0, Vector3(13.4, 1.3, -44.0), 0.4, ["sea_grapes", 1, 4], [["cherry", 5], ["lemon", 3]], rows)
	_freeze()
	_wait_here(0, "mabel", "cone_cherry.lemon")
	_wait_here(1, "ned", "juice_sea_grapes")
	_look(Vector3(21.5, 3.6, -36.0), Vector3(13.6, 1.9, -43.4), 46.0)
	await _settle(24)
	await _snap("wood")


# ------------------------------------------------------------------ through your own eyes

func _play_press() -> void:
	await _beach(0.24)
	_freeze()
	_busy()
	await _hold("cherry")
	await _own_eyes(_p(-1.15, 0.05, -1.35), _p(-0.5, 1.18, 0.05))
	await _snap("play_press")


func _play_tub() -> void:
	await _beach(0.24)
	_freeze()
	_busy()
	await _hold("cone_coconut")
	await _own_eyes(_p(0.4, 0.05, -1.75), _p(0.29, 0.98, -0.47))
	await _snap("play_tub")


func _play_serve() -> void:
	await _beach(0.24)
	_freeze()
	_busy()
	await _hold("juice_cherry")
	var v: Dictionary = scoop.queue_of(bar.id)[1]
	await _own_eyes(_p(1.7, 0.05, 1.0), scoop.head_of(v) - Vector3.UP * 0.25)
	await _snap("play_serve")


func _play_want() -> void:
	await _beach(0.24)
	_freeze()
	_busy()
	await _hold("cone_honey")
	var v: Dictionary = scoop.queue_of(bar.id)[0]
	await _own_eyes(_p(1.6, 0.05, 0.2), scoop.head_of(v) - Vector3.UP * 0.25)
	await _snap("play_want")


func _play_paw() -> void:
	await _beach(0.24)
	for item: String in ["cone_cherry.honey", "cone_chocolate", "juice_lemon", "warm_cherry"]:
		await _hold(item)
		await _own_eyes(_p(-3.5, 0.6, 2.0), _p(-9.0, 1.2, 7.0))
		await _snap("paw_" + item.replace(".", "_"))


func _ideas() -> void:
	await _beach(0.24)
	Net.set_rule("free_ideas", false)
	Ideas.grant("kitchen_craft")
	Save.money = 400
	main.hud._root.show()
	main.hud.panels._ideas_tab = "Ideas"
	main.hud.panels.open_idea("scoop")
	await _settle(20)
	await _snap("ideas")
	main.hud.panels.close()
	Net.set_rule("free_ideas", true)


# ------------------------------------------------------------------ the dinner show

const FLOOR := 1.3
var stage: Base.Piece
var sign_id := 0


## A long room with four tables, and the stage at the far end of it.
func _room(part := 0.58, day := 9.0) -> void:
	scoop.reset()
	world.cafe.reset()
	world.neighbours.reset()
	_freeze(false)
	world.cafe.set_physics_process(true)
	world.neighbours.set_physics_process(true)
	Clock.now = Clock.DAY * (day + part)
	var f := preload("res://tests/neighbour_fixture.gd").new()
	for x in range(1, 6):
		for z in range(-16, -12):
			f.put("floor", Vector3i(x, 0, z))
			f.put("roof", Vector3i(x, 1, z), 0, Vector3.ZERO, 0.0, {"color": 1})
			if z == -16:
				f.put("wall" if x != 3 else "round_window", Vector3i(x, 0, z), 3)
			if z == -13:
				f.put("round_window" if x != 2 else "door", Vector3i(x, 0, z), 1)
			if x == 5:
				f.put("wall", Vector3i(x, 0, z), 0)
			if x == 1:
				f.put("door" if z == -14 else "wall", Vector3i(x, 0, z), 2)
	for x in range(1, 6):
		f.put("floor", Vector3i(x, 0, -12))
	Controls.clean = true                    # no names over their heads
	sign_id = f.prop("cafe_sign", Vector3(2.55, FLOOR, -36.75), 0.0)
	f.prop(CafeShow.KIND, Vector3(14.4, FLOOR, -43.5), -PI * 0.5)
	for at: Vector3 in [Vector3(10.2, FLOOR, -40.7), Vector3(10.2, FLOOR, -46.4), Vector3(5.6, FLOOR, -46.4)]:
		f.prop("dinner_table", at)
		for i in 4:
			var a := i * PI / 2.0 + PI / 4.0
			f.prop("chair", at + Vector3(sin(a) * 1.38, 0, cos(a) * 1.38), a)
	f.prop("table", Vector3(5.6, FLOOR, -40.6))
	f.prop("stool", Vector3(5.15, FLOOR, -39.62))
	f.prop("stool", Vector3(6.05, FLOOR, -41.60))
	f.prop("wall_lantern", Vector3(6.6, FLOOR, -49.2), 0.0, {"on": true})
	f.prop("wall_lantern", Vector3(12.3, FLOOR, -49.2), 0.0, {"on": true})
	f.prop("lamp", Vector3(2.4, FLOOR, -48.6), 0.0, {"on": true})
	f.prop("rug", Vector3(8.0, FLOOR, -43.6), PI / 2, {"color": 2})
	f.prop("bookshelf", Vector3(2.0, FLOOR, -45.2), PI / 2)
	base.load_state(f.rows)
	base.kitchen.send_to(1)
	stage = base.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == CafeShow.KIND)[0]
	main.hud._root.hide()
	me().teleport(Vector3(7.6, 1.35, -36.0))
	await _settle(10)
	world.cafe._mind_signs()
	var rec: Dictionary = world.cafe.places[sign_id]
	rec.name = "The Salty Paw"
	rec.hearts = 60.0
	rec.open = true
	rec.wait = 9999.0
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}]
	world.cafe.tell(sign_id)
	await _settle(10)


func _guest(who: String, n: int, phase := "eating", item := "crab_cakes") -> Dictionary:
	var cafe := world.cafe
	var row: Dictionary = cafe.site(sign_id).places[n]
	var v: Dictionary = cafe.guests._new_visit(sign_id, who, row)
	v.way = {"kind": "foot", "land": row.rest, "dock": row.rest, "sea": row.rest}
	var plan := NeighbourPose.still(row.rest, NeighbourPose.SIT, row.seat, row.face)
	plan.start = float(plan.start) - 3.0 / Clock.DAY
	plan["rest"] = row.rest
	v.dish = item
	v.asked = Clock.now
	if phase != "waiting":
		v.plate = CafeMenu.sample(item, 3)
		v.plate_at = Clock.now - 6.0
		v.bill = {"place": sign_id, "pay": 30, "tip": 0, "by": "", "server": "", "gift": ""}
		v.server = ""
	cafe.guests._go(v, phase, plan)
	return v


func _full_house() -> void:
	var who := ["gus", "juno", "tilly", "pip", "oskar", "ida", "rolo", "cosmo", "birdie"]
	var places: Array = world.cafe.site(sign_id).places
	for n in mini(who.size(), places.size()):
		_guest(who[n], n, "listening" if n % 3 else "eating")


## A friend with an instrument, on the stage or beside it.
func _plays(id: int, animal: String, wear: Dictionary, item: String, local: Vector3, yaw := 0.0) -> void:
	var look := Wardrobe.of_animal(animal)
	look.wear = wear
	look = Wardrobe.tidy(look)
	if not Net.roster.has(id):
		Net.roster[id] = {"name": ["Hazel", "Moss", "Clover"][id % 3], "color": look.fur, "look": {"character": look, "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
		Net.people[id] = {"token": str(id).sha256_text()}
		Net.roster_changed.emit()
	var p: Player = world.players[id]
	p._critter.dress(look)
	p.held = "item"
	p.held_item = item
	var at := stage.node.to_global(local)
	p.global_position = at
	p.net_position = at
	p.yaw = stage.yaw + PI + yaw
	p.rotation.y = p.yaw
	p.pitch = 0.0
	world.play.band._plays(id, item, 3, _since, Band.NONE)


var _since := 0.0


func _nobody() -> void:
	for id: int in Net.roster.keys():
		if id != Net.my_id():
			Net.roster.erase(id)
	Net.roster_changed.emit()
	world.play.band.on.clear()


func _s(x: float, y: float, z: float) -> Vector3:
	return stage.node.to_global(Vector3(x, y, z))


func _show_piece() -> void:
	await _room(0.3)
	var root := Node3D.new()
	root.position = Vector3(30, 40, -60)
	world.add_child(root)
	var m := MeshInstance3D.new()
	m.mesh = Pieces.sample(CafeShow.KIND)
	m.material_override = Scenery.material()
	root.add_child(m)
	_look(root.position + Vector3(1.6, 2.2, 4.6), root.position + Vector3(0, 1.1, 0), 44.0)
	await _settle(8)
	await _snap("show_piece")
	root.queue_free()


func _show_closed() -> void:
	await _room(0.45)
	_nobody()
	_guest("gus", 0)
	await _settle(30)
	_look(_s(1.7, 1.7, 4.4), _s(0, 1.15, 0), 50.0, 0.3)
	await _settle(10)
	await _snap("show_closed")


func _show_one() -> void:
	await _room(0.58)
	_nobody()
	_full_house()
	_since = Clock.now - 7.0
	_plays(2, "fox", {"neck": ["scarf", 4], "top": ["overalls", 13]}, PlayThings.GUITAR, Vector3(0, ShowLooks.HIGH, 0.1))
	await _settle(70)
	_look(_s(-1.9, 1.75, 5.6), _s(0.1, 1.05, 0.2), 50.0)
	await _settle(6)
	await _snap("show_one")
	_look(_s(0.9, 1.15, 2.7), _s(0.0, 0.95, 0), 48.0)
	await _settle(6)
	await _snap("show_one_near")


func _show_band() -> void:
	await _room(0.60)
	_nobody()
	_full_house()
	_since = Clock.now - 9.0
	_plays(2, "fox", {"neck": ["scarf", 4], "top": ["overalls", 13]}, PlayThings.GUITAR, Vector3(-0.45, ShowLooks.HIGH, 0.28), 0.2)
	_plays(3, "rabbit", {"top": ["striped_shirt", 1]}, PlayThings.FLUTE, Vector3(0.50, ShowLooks.HIGH, 0.20), -0.2)
	_plays(4, "sheep", {"hat": ["beret", 1]}, PlayThings.DRUM, Vector3(0.0, ShowLooks.HIGH, -0.45))
	_plays(5, "otter", {"hat": ["straw_hat", 10]}, PlayThings.RATTLE, Vector3(1.75, 0.0, 0.75), -0.4)
	await _settle(80)
	_look(_s(-2.3, 2.0, 5.8), _s(0.2, 1.05, 0.2), 50.0)
	await _settle(6)
	await _snap("show_band")
	_look(_s(0.6, 1.3, 3.6), _s(0.2, 1.05, 0), 52.0)
	await _settle(6)
	await _snap("show_band_near")


## From the stage: heads that turn, and paws that clap.
func _show_faces() -> void:
	await _room(0.58)
	_nobody()
	_full_house()
	_since = Clock.now - 7.0
	_plays(2, "fox", {}, PlayThings.GUITAR, Vector3(0, ShowLooks.HIGH, 0.1))
	await _settle(70)
	_look(_s(0.5, 2.1, 0.6), _s(-0.2, 0.75, 4.6), 66.0, 0.5)
	await _settle(6)
	await _snap("show_faces")


func _show_clap() -> void:
	await _room(0.58)
	_nobody()
	_full_house()
	_since = Clock.now - 7.0
	_plays(2, "fox", {}, PlayThings.GUITAR, Vector3(0, ShowLooks.HIGH, 0.1))
	await _settle(70)
	world.play.band.on.clear()
	var ids := PackedInt32Array()
	for v: Dictionary in world.cafe.visits.values():
		ids.append(int(v.id))
	world.cafe.show._applaud(stage.id, ids)
	_look(_s(0.5, 2.0, 0.8), _s(-0.2, 0.75, 4.6), 62.0, 0.5)
	await _settle(18)
	await _snap("show_clap")


## Through our own eyes: up there with a guitar.
func _show_mine() -> void:
	await _room(0.58)
	_nobody()
	_full_house()
	await _hold(PlayThings.GUITAR)
	await _own_eyes(_s(0, ShowLooks.HIGH + 0.05, -0.1), _s(0, 1.1, 5.0))
	await _snap("show_mine_before")
	press("reel")
	await _settle(60)
	await _snap("show_mine")
	press("reel", false)
	await _settle(4)


func _show_look() -> void:
	await _room(0.45)
	_nobody()
	stage.data["hat"] = {"day": Clock.day(), "sum": 23}
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	me().pick(1)
	await _own_eyes(_s(0.4, 0.05, 2.6), _s(0.4, 0.3, 0.9))
	await _snap("show_look")


## A neighbour who got up from his supper.
func _show_act() -> void:
	await _room(0.56)
	_nobody()
	_guest("gus", 0, "listening")
	_guest("juno", 1)
	_guest("tilly", 5, "listening")
	_since = Clock.now - 7.0
	_plays(6, "dog", {"top": ["raincoat", 10]}, PlayThings.RATTLE, Vector3(0, ShowLooks.HIGH, 0.1))
	await _settle(60)
	_look(_s(-3.4, 1.5, 3.4), _s(0.0, 1.0, 0.6), 50.0)
	await _settle(6)
	await _snap("show_act")


## Without a restaurant, on the beach by day.
func _show_beach() -> void:
	var y := world.terrain.height(6.0, -20.0)
	await _beach(0.30, 8.0, Vector3(9.5, 0.0, -22.0), PI, ["cherry", 2, 4], [["coconut", 5], ["honey", 4]], [[7, CafeShow.KIND, Vector3i.ZERO, 0, Vector3(4.6, world.terrain.height(4.6, -22.0), -22.0), PI, {}]])
	_nobody()
	stage = base.pieces[7]
	_wait_here(0, "hob", "cone_coconut.honey")
	_wait_here(1, "dot", "juice_cherry")
	_since = Clock.now - 7.0
	_plays(2, "fox", {"neck": ["scarf", 4]}, PlayThings.FLUTE, Vector3(0, ShowLooks.HIGH, 0.1))
	await _settle(60)
	_look(Vector3(4.0, y + 1.9, -29.8), Vector3(6.6, y + 0.7, -22.0), 52.0)
	await _settle(8)
	await _snap("show_beach")
	_nobody()
